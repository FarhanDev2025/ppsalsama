"""
Pesantren AI System - Kamera CCTV Endpoints
Configuration, stream management, and non-blocking connectivity testing for CCTV/IP cameras.
"""
from datetime import datetime, timedelta
from typing import Optional
import asyncio
import os
import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from fastapi.responses import StreamingResponse
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_
from sqlalchemy.orm import joinedload
from pydantic import BaseModel, Field
from loguru import logger

from app.core.config import settings
from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all, decode_token
from app.services.schedule_validator import get_active_schedules_snapshot, get_wib_now


class CvLabModeRequest(BaseModel):
    mode: str = Field(..., description="Mode CV Lab: lab_active atau monitoring")
from app.models.models import (
    KameraCCTV, StatusKamera, Guru, Jadwal,
    AuditLog, Notifikasi, NotifikasiTipe, User, Role, UserStatus,
)
from app.schemas.schemas import (
    KameraCreateRequest, KameraUpdateRequest, KameraResponse,
    KameraTestResponse, BaseResponse,
)

router = APIRouter()


_HARI_BY_WEEKDAY = ["senin", "selasa", "rabu", "kamis", "jumat", "sabtu", "minggu"]


def _normalize_room_text(val: Optional[str]) -> str:
    return " ".join((val or "").strip().lower().split())


def _camera_matches_schedule(kamera: KameraCCTV, jadwal: Jadwal) -> bool:
    """Cocokkan kamera dengan jadwal/kelas via config_json atau kesamaan nama ruangan/lokasi."""
    cfg = kamera.config_json if isinstance(kamera.config_json, dict) else {}
    cfg_kelas_id = cfg.get("kelas_id")
    if cfg_kelas_id is not None and int(cfg_kelas_id) == jadwal.kelas_id:
        return True
    cfg_kelas_ids = cfg.get("kelas_ids") or []
    if isinstance(cfg_kelas_ids, list) and jadwal.kelas_id in [int(x) for x in cfg_kelas_ids if str(x).isdigit()]:
        return True

    cam_loc = _normalize_room_text(kamera.lokasi)
    cam_name = _normalize_room_text(kamera.nama)
    candidates = [
        _normalize_room_text(jadwal.ruangan),
        _normalize_room_text(jadwal.kelas.ruangan if jadwal.kelas else None),
        _normalize_room_text(jadwal.kelas.nama_kelas if jadwal.kelas else None),
    ]
    for cand in candidates:
        if len(cand) >= 3:
            if (cam_loc and (cand in cam_loc or cam_loc in cand)) or (cam_name and (cand in cam_name or cam_name in cand)):
                return True
    return False


async def resolve_guru_allowed_cameras(db: AsyncSession, user_id: int) -> dict[int, str]:
    """
    Kembalikan mapping {kamera_id: access_reason} yang diizinkan untuk akun Guru:
    1. 'Sedang Mengajar': jadwal aktif hari ini pada rentang jam_mulai..jam_selesai (+-15 menit).
    2. 'Kelas Binaan': kamera memiliki penugasan wali_guru_id / guru_ids pada config_json.
    """
    guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
    if not guru:
        return {}

    cams = (await db.execute(select(KameraCCTV).where(KameraCCTV.is_active == True))).scalars().all()
    jadwals = (
        await db.execute(
            select(Jadwal)
            .options(joinedload(Jadwal.kelas))
            .where(Jadwal.guru_id == guru.id, Jadwal.is_active == True)
        )
    ).scalars().all()

    now_wib = get_wib_now()
    today_hari = _HARI_BY_WEEKDAY[now_wib.weekday()]
    today_date = now_wib.date()
    tolerance = timedelta(minutes=15)

    active_jadwals = []
    for j in jadwals:
        j_hari = j.hari.value if hasattr(j.hari, "value") else str(j.hari).lower()
        if j_hari != today_hari or not j.jam_mulai or not j.jam_selesai:
            continue
        start_dt = datetime.combine(today_date, j.jam_mulai) - tolerance
        end_dt = datetime.combine(today_date, j.jam_selesai) + tolerance
        if start_dt <= now_wib.replace(tzinfo=None) <= end_dt:
            active_jadwals.append(j)

    allowed: dict[int, str] = {}
    for cam in cams:
        if any(_camera_matches_schedule(cam, j) for j in active_jadwals):
            allowed[cam.id] = "Sedang Mengajar"
            continue
        cfg = cam.config_json if isinstance(cam.config_json, dict) else {}
        wali_guru_id = cfg.get("wali_guru_id")
        guru_ids = cfg.get("guru_ids") or []
        if (wali_guru_id is not None and int(wali_guru_id) == guru.id) or (
            isinstance(guru_ids, list) and guru.id in [int(x) for x in guru_ids if str(x).isdigit()]
        ):
            allowed[cam.id] = "Kelas Binaan"
    return allowed


def _extract_stream_payload(request: Request, token: Optional[str] = None) -> dict:
    """Validasi JWT dari header Authorization atau query ?token=... untuk endpoint MJPEG stream."""
    auth_header = request.headers.get("authorization") or ""
    raw_token = None
    if auth_header.lower().startswith("bearer "):
        raw_token = auth_header.split(" ", 1)[1].strip()
    elif token:
        raw_token = token.strip()
    if not raw_token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token autentikasi diperlukan untuk mengakses stream kamera.",
        )
    payload = decode_token(raw_token)
    role = (payload.get("role") or "").lower()
    if role not in ("admin", "guru", "dewan_guru"):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akses stream kamera hanya untuk Admin atau Guru.",
        )
    return payload


def is_cv_lab_camera(stream_url: Optional[str]) -> bool:
    """Return True when stream_url targets the local CV Lab service (port 8765) or preview endpoint."""
    url = (stream_url or "").strip().lower()
    return (
        ":8765" in url
        or "/api/preview.mjpg" in url
        or url in ("0", "cv_lab", "webcam")
    )


async def probe_cv_lab_live_status(timeout_seconds: float = 1.5) -> dict:
    """Query CV Lab /api/status (port 8765) non-blockingly to determine real runtime camera state."""
    base_url = os.environ.get("CV_LAB_URL") or getattr(settings, "CV_LAB_URL", "http://127.0.0.1:8765")
    status_url = f"{base_url.rstrip('/')}/api/status"
    try:
        async with httpx.AsyncClient(timeout=timeout_seconds) as client:
            resp = await client.get(status_url)
        if resp.status_code != 200:
            return {"reachable": False, "running": False, "state": "unreachable"}
        data = resp.json() if isinstance(resp.json(), dict) else {}
        cam_state = str(data.get("state") or "").strip().lower()
        return {
            "reachable": True,
            "running": cam_state == "running",
            "state": cam_state or "unknown",
            "mode": data.get("mode"),
            "backend": data.get("backend"),
            "preview_fps": data.get("preview_fps"),
            "ai_fps": data.get("ai_fps"),
            "error": data.get("error"),
        }
    except Exception:
        return {"reachable": False, "running": False, "state": "unreachable"}


async def _call_cv_lab_post(path: str, json_body: Optional[dict] = None, timeout_seconds: float = 5.0) -> dict:
    """Acquire local CV Lab session token and forward POST control command cleanly."""
    base_url = (os.environ.get("CV_LAB_URL") or getattr(settings, "CV_LAB_URL", "http://127.0.0.1:8765")).rstrip("/")
    try:
        async with httpx.AsyncClient(timeout=timeout_seconds) as client:
            sess_resp = await client.get(f"{base_url}/api/session")
            if sess_resp.status_code != 200:
                raise HTTPException(
                    status_code=503,
                    detail=f"Layanan CV Lab ({base_url}) tidak mengembalikan sesi kontrol yang valid.",
                )
            token = (sess_resp.json() or {}).get("token", "")
            if not token:
                raise HTTPException(
                    status_code=503,
                    detail="Token sesi CV Lab tidak tersedia.",
                )
            post_kwargs: dict = {"headers": {"x-lab-token": token}}
            if json_body is not None:
                post_kwargs["json"] = json_body
            resp = await client.post(f"{base_url}{path}", **post_kwargs)
    except HTTPException:
        raise
    except Exception as exc:
        logger.warning(f"CV Lab control call {path} failed: {exc}")
        raise HTTPException(
            status_code=503,
            detail=f"Layanan CV Lab (port 8765) tidak aktif atau tidak dapat dihubungi.",
        ) from exc

    if resp.status_code >= 400:
        try:
            detail = (resp.json() or {}).get("detail") or resp.text
        except Exception:
            detail = resp.text
        raise HTTPException(status_code=resp.status_code, detail=detail or "Perintah kontrol CV Lab gagal.")

    try:
        return resp.json() if resp.content else {}
    except Exception:
        return {}


def resolve_effective_kamera_status(kamera: KameraCCTV, cv_status: Optional[dict]) -> str:
    """Compute effective camera status combining static DB field with live CV Lab status."""
    raw_status = kamera.status.value if hasattr(kamera.status, "value") else str(kamera.status)
    if not kamera.is_active:
        return StatusKamera.INACTIVE.value
    if is_cv_lab_camera(kamera.stream_url) and cv_status is not None:
        if cv_status.get("running"):
            return StatusKamera.ACTIVE.value
        if cv_status.get("reachable"):
            return StatusKamera.INACTIVE.value
        return StatusKamera.ERROR.value
    return raw_status


@router.get("/", response_model=dict)
async def list_kamera(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(20, ge=1, le=100, description="Jumlah data per halaman"),
    search: Optional[str] = Query(None, description="Pencarian nama atau lokasi kamera"),
    lokasi: Optional[str] = Query(None, description="Filter lokasi kamera"),
    tipe: Optional[str] = Query(None, description="Filter tipe: ip_camera, webcam, rtsp"),
    status_filter: Optional[str] = Query(None, alias="status", description="Filter status: active, inactive, error"),
    is_active: Optional[bool] = Query(None, description="Filter status aktif"),
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Daftar konfigurasi kamera CCTV / IP Camera.
    - Admin: melihat seluruh kamera.
    - Guru: hanya melihat kamera yang sedang dipakai mengajar atau kelas binaan.
    """
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    allowed_map: Optional[dict[int, str]] = None

    query = select(KameraCCTV)

    if role in ("guru", "dewan_guru"):
        allowed_map = await resolve_guru_allowed_cameras(db, user_id)
        if not allowed_map:
            return {
                "success": True,
                "data": [],
                "message": "Saat ini tidak ada jadwal mengajar aktif atau kelas binaan dengan kamera yang tersedia.",
                "cv_lab_live": None,
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        query = query.where(KameraCCTV.id.in_(list(allowed_map.keys())))

    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                KameraCCTV.nama.ilike(search_term),
                KameraCCTV.lokasi.ilike(search_term),
                KameraCCTV.stream_url.ilike(search_term),
            )
        )
    if lokasi:
        query = query.where(KameraCCTV.lokasi.ilike(f"%{lokasi}%"))
    if tipe:
        query = query.where(KameraCCTV.tipe.ilike(f"%{tipe}%"))
    if status_filter:
        try:
            query = query.where(KameraCCTV.status == StatusKamera(status_filter.lower()))
        except ValueError:
            pass
    if is_active is not None:
        query = query.where(KameraCCTV.is_active == is_active)

    # Total count
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    query = query.order_by(KameraCCTV.id.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    has_cv_lab = any(is_cv_lab_camera(k.stream_url) and k.is_active for k in items)
    cv_status = await probe_cv_lab_live_status() if has_cv_lab else None

    serialized = []
    for k in items:
        item_resp = KameraResponse.model_validate(k).model_dump()
        if is_cv_lab_camera(k.stream_url) and k.is_active and cv_status is not None:
            item_resp["status"] = resolve_effective_kamera_status(k, cv_status)
            if cv_status.get("running") and cv_status.get("preview_fps"):
                item_resp["fps"] = int(round(float(cv_status["preview_fps"])))
            if cv_status.get("running"):
                item_resp["last_error"] = None
        if allowed_map is not None:
            item_resp["access_reason"] = allowed_map.get(k.id, "Kelas Binaan")
        serialized.append(item_resp)

    return {
        "success": True,
        "data": serialized,
        "cv_lab_live": cv_status,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.post("/", response_model=KameraResponse, status_code=status.HTTP_201_CREATED)
async def create_kamera(
    req: KameraCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Tambah konfigurasi kamera baru (IP Camera / CCTV / RTSP).
    Dapat diakses oleh: Admin saja.
    """
    kamera_data = req.model_dump()
    kamera_data["tipe"] = (req.tipe or "ip_camera").lower()
    kamera_data["protokol"] = (req.protokol or "http").lower()
    kamera_data["status"] = StatusKamera.ACTIVE if req.is_active else StatusKamera.INACTIVE

    kamera = KameraCCTV(**kamera_data)
    db.add(kamera)
    await db.commit()
    await db.refresh(kamera)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_KAMERA",
        entity_type="kamera_cctv",
        entity_id=kamera.id,
        detail=f"Admin ID {admin_id} menambahkan kamera: {kamera.nama} di {kamera.lokasi} (URL: {kamera.stream_url})",
    ))
    await db.commit()

    logger.info(f"Kamera created: ID {kamera.id}, Nama: {kamera.nama}, Stream: {kamera.stream_url}")
    return KameraResponse.model_validate(kamera)


async def _proxy_cv_lab_mjpeg_response(
    request: Request,
    camera_label: str,
) -> StreamingResponse:
    """Proxy MJPEG stream from consolidated CV Lab service (port 8765) without opening local webcam."""
    base_url = os.environ.get("CV_LAB_URL") or getattr(settings, "CV_LAB_URL", "http://127.0.0.1:8765")
    preview_url = f"{base_url.rstrip('/')}/api/preview.mjpg"

    client = httpx.AsyncClient(timeout=httpx.Timeout(connect=5.0, read=None, write=5.0, pool=5.0))
    req = client.build_request("GET", preview_url)
    try:
        upstream = await client.send(req, stream=True)
    except Exception as exc:
        await client.aclose()
        logger.warning(f"CV Lab MJPEG stream unreachable for {camera_label}: {exc}")
        raise HTTPException(
            status_code=503,
            detail=f"Layanan CV Lab ({base_url}) tidak dapat dihubungi untuk stream kamera.",
        ) from exc

    if upstream.status_code != 200:
        err_body = (await upstream.aread()).decode("utf-8", errors="ignore")
        await upstream.aclose()
        await client.aclose()
        raise HTTPException(
            status_code=upstream.status_code if upstream.status_code in (409, 503) else 503,
            detail=err_body or "Preview kamera CV Lab belum aktif (tekan Mulai Kamera di dashboard CV Lab).",
        )

    content_type = upstream.headers.get("content-type", "multipart/x-mixed-replace; boundary=frame")

    async def stream_chunks():
        try:
            async for chunk in upstream.aiter_raw():
                if await request.is_disconnected():
                    break
                if chunk:
                    yield chunk
        finally:
            await upstream.aclose()
            await client.aclose()

    return StreamingResponse(stream_chunks(), media_type=content_type)


@router.get("/cv-lab/status", response_model=dict)
async def get_cv_lab_control_status(
    payload: dict = Depends(allow_admin),
):
    """Membaca status aktual kamera (`running`/`stopped`) dan mode (`lab_active`/`monitoring`) dari CV Lab."""
    cv_status = await probe_cv_lab_live_status(timeout_seconds=2.5)
    if not cv_status.get("reachable"):
        raise HTTPException(
            status_code=503,
            detail="Layanan CV Lab (port 8765) tidak aktif atau tidak dapat dihubungi.",
        )
    return {
        "success": True,
        "state": cv_status.get("state") or "unknown",
        "running": bool(cv_status.get("running")),
        "mode": cv_status.get("mode") or "monitoring",
        "backend": cv_status.get("backend"),
        "preview_fps": cv_status.get("preview_fps"),
        "ai_fps": cv_status.get("ai_fps"),
        "error": cv_status.get("error"),
    }


@router.post("/cv-lab/start", response_model=dict)
async def start_cv_lab_camera(
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Menyalakan kamera CV Lab melalui proxy Backend (khusus Admin)."""
    cur = await probe_cv_lab_live_status(timeout_seconds=2.0)
    if not cur.get("reachable"):
        raise HTTPException(
            status_code=503,
            detail="Layanan CV Lab (port 8765) tidak aktif atau tidak dapat dihubungi.",
        )

    if not cur.get("running") and cur.get("state") != "opening":
        await _call_cv_lab_post(
            "/api/camera/start",
            json_body={"index": 0, "width": 1920, "height": 1080, "fps": 30},
            timeout_seconds=8.0,
        )

    # Tunggu singkat transisi 'opening' -> 'running' agar UI langsung sinkron
    latest = await probe_cv_lab_live_status(timeout_seconds=2.5)
    for _ in range(10):
        if latest.get("running") or latest.get("error"):
            break
        await asyncio.sleep(0.3)
        latest = await probe_cv_lab_live_status(timeout_seconds=2.0)

    # Sinkronkan status DB kamera CV Lab bila ada
    cams = (await db.execute(select(KameraCCTV).where(KameraCCTV.is_active == True))).scalars().all()
    for cam in cams:
        if is_cv_lab_camera(cam.stream_url):
            cam.status = StatusKamera.ACTIVE if latest.get("running") else StatusKamera.ERROR
            cam.last_connected = datetime.now() if latest.get("running") else cam.last_connected
            cam.last_error = latest.get("error")
    await db.commit()

    return {
        "success": True,
        "message": "Kamera CV Lab berhasil dinyalakan." if latest.get("running") else "Perintah menyalakan kamera telah dikirim ke CV Lab.",
        "state": latest.get("state") or "opening",
        "running": bool(latest.get("running")),
        "mode": latest.get("mode") or "monitoring",
        "error": latest.get("error"),
    }


@router.post("/cv-lab/stop", response_model=dict)
async def stop_cv_lab_camera(
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Menghentikan kamera CV Lab melalui proxy Backend (khusus Admin)."""
    cur = await probe_cv_lab_live_status(timeout_seconds=2.0)
    if not cur.get("reachable"):
        raise HTTPException(
            status_code=503,
            detail="Layanan CV Lab (port 8765) tidak aktif atau tidak dapat dihubungi.",
        )

    if cur.get("running") or cur.get("state") in ("opening", "reconnecting"):
        await _call_cv_lab_post("/api/camera/stop", timeout_seconds=8.0)

    latest = await probe_cv_lab_live_status(timeout_seconds=2.0)

    cams = (await db.execute(select(KameraCCTV).where(KameraCCTV.is_active == True))).scalars().all()
    for cam in cams:
        if is_cv_lab_camera(cam.stream_url):
            cam.status = StatusKamera.INACTIVE
            cam.last_error = None
    await db.commit()

    return {
        "success": True,
        "message": "Kamera CV Lab berhasil dimatikan.",
        "state": latest.get("state") or "stopped",
        "running": bool(latest.get("running")),
        "mode": latest.get("mode") or "monitoring",
    }


@router.post("/cv-lab/mode", response_model=dict)
async def set_cv_lab_mode(
    req: CvLabModeRequest,
    payload: dict = Depends(allow_admin),
):
    """Mengubah mode operasi CV Lab (`lab_active` atau `monitoring`, khusus Admin)."""
    target_mode = (req.mode or "").strip().lower()
    if target_mode not in ("lab_active", "monitoring"):
        raise HTTPException(
            status_code=422,
            detail="Mode tidak valid. Gunakan 'lab_active' atau 'monitoring'.",
        )

    res = await _call_cv_lab_post(
        "/api/mode",
        json_body={"mode": target_mode},
        timeout_seconds=5.0,
    )
    latest = await probe_cv_lab_live_status(timeout_seconds=2.0)
    active_mode = res.get("mode") or latest.get("mode") or target_mode
    return {
        "success": True,
        "message": f"Mode CV Lab berhasil diubah ke {'Lab Aktif' if active_mode == 'lab_active' else 'Monitoring'}.",
        "mode": active_mode,
        "state": latest.get("state") or "unknown",
        "running": bool(latest.get("running")),
    }


@router.get("/live-status", response_model=dict)
async def get_all_kamera_live_status(
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """Status ringkas kamera termasuk status live aktual CV Lab (terfilter RBAC untuk Guru)."""
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    allowed_map: Optional[dict[int, str]] = None
    cam_stmt = select(KameraCCTV).where(KameraCCTV.is_active == True).order_by(KameraCCTV.id.asc())

    if role in ("guru", "dewan_guru"):
        allowed_map = await resolve_guru_allowed_cameras(db, user_id)
        if not allowed_map:
            return {
                "success": True,
                "total_kamera": 0,
                "kamera_aktif": 0,
                "cv_lab": None,
                "schedule_status": {"strict_schedule_attendance": True, "active_schedules_count": 0, "active_schedules": []},
                "cameras": [],
                "message": "Saat ini tidak ada jadwal mengajar aktif atau kelas binaan dengan kamera yang tersedia.",
            }
        cam_stmt = cam_stmt.where(KameraCCTV.id.in_(list(allowed_map.keys())))

    cams = (await db.execute(cam_stmt)).scalars().all()
    has_cv_lab = any(is_cv_lab_camera(k.stream_url) for k in cams)
    cv_status = await probe_cv_lab_live_status() if has_cv_lab else None

    kamera_items = []
    online_count = 0
    for k in cams:
        eff_status = resolve_effective_kamera_status(k, cv_status)
        is_online = eff_status == StatusKamera.ACTIVE.value
        if is_online:
            online_count += 1
        fps_val = k.fps
        if is_cv_lab_camera(k.stream_url) and cv_status and cv_status.get("running") and cv_status.get("preview_fps"):
            fps_val = int(round(float(cv_status["preview_fps"])))
        kamera_items.append({
            "id": k.id,
            "nama": k.nama,
            "lokasi": k.lokasi,
            "status": eff_status,
            "online": is_online,
            "fps": fps_val,
            "is_cv_lab": is_cv_lab_camera(k.stream_url),
            "access_reason": allowed_map.get(k.id) if allowed_map is not None else "Admin",
        })

    schedule_status = await get_active_schedules_snapshot(db)
    if role in ("guru", "dewan_guru"):
        guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if guru and isinstance(schedule_status, dict):
            filtered_sched = [s for s in schedule_status.get("active_schedules", []) if s.get("guru_nama") == guru.nama_lengkap]
            schedule_status["active_schedules"] = filtered_sched
            schedule_status["active_schedules_count"] = len(filtered_sched)

    return {
        "success": True,
        "total_kamera": len(cams),
        "kamera_aktif": online_count,
        "cv_lab": cv_status,
        "schedule_status": schedule_status,
        "cameras": kamera_items,
    }


@router.get("/live-feed")
async def get_default_kamera_live_feed(
    request: Request,
    skip_frames: int = Query(2, ge=1, le=10, description="Parameter kompatibilitas UI (inferensi dikelola oleh CV Lab)"),
    conf: float = Query(0.50, ge=0.10, le=0.95, description="Parameter kompatibilitas UI (threshold dikelola oleh CV Lab)"),
    token: Optional[str] = Query(None, description="JWT token untuk tag <img> MJPEG"),
    db: AsyncSession = Depends(get_db),
):
    """
    Streaming MJPEG default yang diproxy dari CV Lab (port 8765) dengan proteksi RBAC Admin/Guru.
    """
    payload = _extract_stream_payload(request, token)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    if role in ("guru", "dewan_guru"):
        allowed_map = await resolve_guru_allowed_cameras(db, user_id)
        if not allowed_map:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Saat ini tidak ada jadwal mengajar aktif atau kelas binaan dengan kamera yang tersedia.",
            )
        result = await db.execute(
            select(KameraCCTV)
            .where(KameraCCTV.is_active == True, KameraCCTV.id.in_(list(allowed_map.keys())))
            .order_by(KameraCCTV.id.asc())
        )
        kamera = result.scalars().first()
    else:
        result = await db.execute(
            select(KameraCCTV).where(KameraCCTV.is_active == True).order_by(KameraCCTV.id.asc())
        )
        kamera = result.scalars().first()
        if not kamera:
            result = await db.execute(select(KameraCCTV).order_by(KameraCCTV.id.asc()))
            kamera = result.scalars().first()

    cam_label = kamera.nama if kamera else "Default CCTV / Webcam"
    return await _proxy_cv_lab_mjpeg_response(request, cam_label)


@router.get("/{kamera_id}", response_model=KameraResponse)
async def get_kamera(
    kamera_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail konfigurasi kamera CCTV berdasarkan ID (terproteksi RBAC untuk Guru).
    """
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    if role in ("guru", "dewan_guru"):
        allowed_map = await resolve_guru_allowed_cameras(db, user_id)
        if kamera_id not in allowed_map:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda tidak memiliki akses ke kamera kelas lain.")

    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")
    return KameraResponse.model_validate(kamera)


@router.put("/{kamera_id}", response_model=KameraResponse)
async def update_kamera(
    kamera_id: int,
    req: KameraUpdateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui data konfigurasi kamera CCTV.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")

    update_data = req.model_dump(exclude_unset=True)

    for key, value in update_data.items():
        if key in ("tipe", "protokol") and value is not None:
            setattr(kamera, key, value.lower())
        else:
            setattr(kamera, key, value)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_KAMERA",
        entity_type="kamera_cctv",
        entity_id=kamera.id,
        detail=f"Admin ID {admin_id} memperbarui konfigurasi kamera ID {kamera.id}",
    ))

    await db.commit()
    await db.refresh(kamera)
    return KameraResponse.model_validate(kamera)


@router.delete("/{kamera_id}", response_model=BaseResponse)
async def delete_kamera(
    kamera_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus konfigurasi kamera dari sistem.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")

    nama = kamera.nama
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_KAMERA",
        entity_type="kamera_cctv",
        entity_id=kamera_id,
        detail=f"Admin ID {admin_id} menghapus kamera ID {kamera_id} ({nama})",
    ))

    await db.delete(kamera)
    await db.commit()
    return BaseResponse(message=f"Kamera '{nama}' berhasil dihapus")


def _sync_test_opencv_stream(stream_url: str):
    """Sync worker to probe camera stream via OpenCV with safe timeout."""
    try:
        import cv2
        import os
        cleaned = stream_url.strip()
        source = int(cleaned) if cleaned.isdigit() else cleaned
        cap = cv2.VideoCapture(source)
        if not cap.isOpened():
            return False, f"Gagal membuka sumber kamera ({stream_url})", None
        ret, frame = cap.read()
        fps = cap.get(cv2.CAP_PROP_FPS) or 15.0
        cap.release()
        if ret and frame is not None:
            return True, f"Kamera berhasil terhubung ({frame.shape[1]}x{frame.shape[0]} px)", round(fps, 1)
        return False, "Stream terbuka tetapi belum dapat membaca frame video", None
    except ImportError:
        return False, "Library OpenCV (cv2) belum terpasang di sistem", None
    except Exception as e:
        return False, f"Error koneksi kamera: {str(e)}", None


@router.post("/{kamera_id}/test", response_model=KameraTestResponse)
async def test_kamera(
    kamera_id: int,
    timeout_seconds: float = Query(5.0, description="Batas waktu uji koneksi (detik)"),
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Uji koneksi kamera CCTV secara asynchronous dan non-blocking (aman tanpa freeze).
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")

    if is_cv_lab_camera(kamera.stream_url):
        cv_status = await probe_cv_lab_live_status(timeout_seconds=min(float(timeout_seconds), 3.0))
        connected = bool(cv_status.get("running"))
        if connected:
            fps = round(float(cv_status.get("preview_fps") or 15.0), 1)
            msg = f"Kamera CV Lab aktif (state=running, mode={cv_status.get('mode')}, FPS={fps})"
        elif cv_status.get("reachable"):
            fps = None
            msg = f"CV Lab port 8765 merespons tetapi kamera dalam keadaan {cv_status.get('state', 'stopped')}"
        else:
            fps = None
            msg = "Layanan CV Lab (port 8765) belum dapat dihubungi."
    else:
        try:
            # Jalankan probe OpenCV di background worker thread dengan timeout
            connected, msg, fps = await asyncio.wait_for(
                asyncio.to_thread(_sync_test_opencv_stream, kamera.stream_url),
                timeout=timeout_seconds,
            )
        except asyncio.TimeoutError:
            connected = False
            msg = f"Koneksi kamera timeout setelah {timeout_seconds} detik"
            fps = None
        except Exception as e:
            connected = False
            msg = f"Gagal menguji kamera: {str(e)}"
            fps = None

    if connected:
        kamera.status = StatusKamera.ACTIVE
        kamera.last_connected = datetime.now()
        kamera.last_error = None
    else:
        kamera.status = StatusKamera.ERROR
        kamera.last_error = msg

        # Kirim notifikasi error kamera ke admin
        admin_result = await db.execute(
            select(User).join(Role).where(Role.nama == "admin", User.status == UserStatus.ACTIVE)
        )
        for admin in admin_result.scalars().all():
            db.add(Notifikasi(
                user_id=admin.id,
                tipe=NotifikasiTipe.KAMERA_ERROR,
                judul="Peringatan Kamera CCTV",
                pesan=f"Kamera '{kamera.nama}' di {kamera.lokasi} tidak dapat dihubungi: {msg}",
                data_json={"kamera_id": kamera.id, "error": msg},
            ))

    await db.commit()
    await db.refresh(kamera)
    return KameraTestResponse(
        connected=connected,
        message=msg,
        fps=fps if fps and fps > 0 else None,
    )


@router.get("/{kamera_id}/live-feed")
async def get_kamera_live_feed(
    kamera_id: int,
    request: Request,
    skip_frames: int = Query(2, ge=1, le=10, description="Parameter kompatibilitas UI (inferensi dikelola oleh CV Lab)"),
    conf: float = Query(0.50, ge=0.10, le=0.95, description="Parameter kompatibilitas UI (threshold dikelola oleh CV Lab)"),
    token: Optional[str] = Query(None, description="JWT token untuk tag <img> MJPEG"),
    db: AsyncSession = Depends(get_db),
):
    """
    Streaming MJPEG proxy dari CV Lab (port 8765) untuk kamera terdaftar dengan proteksi RBAC.
    """
    payload = _extract_stream_payload(request, token)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    if role in ("guru", "dewan_guru"):
        allowed_map = await resolve_guru_allowed_cameras(db, user_id)
        if kamera_id not in allowed_map:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda tidak memiliki akses ke stream kamera kelas lain.")

    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")

    return await _proxy_cv_lab_mjpeg_response(request, kamera.nama)


@router.get("/{kamera_id}/status", response_model=dict)
async def get_kamera_status(
    kamera_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan status terkini (termasuk probe live CV Lab 8765) kamera CCTV (terproteksi RBAC untuk Guru).
    """
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    if role in ("guru", "dewan_guru"):
        allowed_map = await resolve_guru_allowed_cameras(db, user_id)
        if kamera_id not in allowed_map:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda tidak memiliki akses ke status kamera kelas lain.")
    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")

    cv_status = await probe_cv_lab_live_status() if is_cv_lab_camera(kamera.stream_url) else None
    eff_status = resolve_effective_kamera_status(kamera, cv_status)

    return {
        "id": kamera.id,
        "nama": kamera.nama,
        "lokasi": kamera.lokasi,
        "tipe": kamera.tipe.value if hasattr(kamera.tipe, 'value') else kamera.tipe,
        "protokol": kamera.protokol.value if hasattr(kamera.protokol, 'value') else kamera.protokol,
        "status": eff_status,
        "online": eff_status == StatusKamera.ACTIVE.value,
        "live_state": cv_status.get("state") if cv_status else eff_status,
        "cv_lab": cv_status,
        "is_active": kamera.is_active,
        "last_connected": kamera.last_connected,
        "last_error": None if eff_status == StatusKamera.ACTIVE.value else kamera.last_error,
    }
