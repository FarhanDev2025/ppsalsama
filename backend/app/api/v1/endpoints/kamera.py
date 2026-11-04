"""
Pesantren AI System - Kamera CCTV Endpoints
Configuration, stream management, and non-blocking connectivity testing for CCTV/IP cameras.
"""
from datetime import datetime
from typing import Optional
import asyncio
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru
from app.models.models import (
    KameraCCTV, StatusKamera,
    AuditLog, Notifikasi, NotifikasiTipe, User, Role, UserStatus,
)
from app.schemas.schemas import (
    KameraCreateRequest, KameraUpdateRequest, KameraResponse,
    KameraTestResponse, BaseResponse,
)

router = APIRouter()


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
    Dapat diakses oleh: Admin dan Guru (untuk pantauan presensi santri).
    """
    query = select(KameraCCTV)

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

    return {
        "success": True,
        "data": [KameraResponse.model_validate(k) for k in items],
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
    kamera_data["tipe"] = req.tipe.lower()
    kamera_data["protokol"] = req.protokol.lower()
    kamera_data["status"] = StatusKamera.INACTIVE

    kamera = KameraCCTV(**kamera_data)
    db.add(kamera)
    await db.flush()

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_KAMERA",
        entity_type="kamera_cctv",
        entity_id=kamera.id,
        detail=f"Admin ID {admin_id} menambahkan kamera: {kamera.nama} di {kamera.lokasi} (URL: {kamera.stream_url})",
    ))

    logger.info(f"Kamera created: ID {kamera.id}, Nama: {kamera.nama}, Stream: {kamera.stream_url}")
    return KameraResponse.model_validate(kamera)


@router.get("/{kamera_id}", response_model=KameraResponse)
async def get_kamera(
    kamera_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail konfigurasi kamera CCTV berdasarkan ID.
    Dapat diakses oleh: Admin dan Guru.
    """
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

    await db.flush()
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

    await db.flush()
    return KameraTestResponse(
        connected=connected,
        message=msg,
        fps=fps if fps and fps > 0 else None,
    )


@router.get("/{kamera_id}/status", response_model=dict)
async def get_kamera_status(
    kamera_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan status terkini dan waktu koneksi terakhir kamera CCTV.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(KameraCCTV).where(KameraCCTV.id == kamera_id))
    kamera = result.scalar_one_or_none()
    if not kamera:
        raise HTTPException(status_code=404, detail="Kamera tidak ditemukan")

    return {
        "id": kamera.id,
        "nama": kamera.nama,
        "lokasi": kamera.lokasi,
        "tipe": kamera.tipe.value if hasattr(kamera.tipe, 'value') else kamera.tipe,
        "protokol": kamera.protokol.value if hasattr(kamera.protokol, 'value') else kamera.protokol,
        "status": kamera.status.value if hasattr(kamera.status, 'value') else kamera.status,
        "is_active": kamera.is_active,
        "last_connected": kamera.last_connected,
        "last_error": kamera.last_error,
    }
