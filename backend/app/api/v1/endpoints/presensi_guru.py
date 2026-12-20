"""
Pesantren AI System - Presensi Guru Endpoints
GPS Geofencing validation with Haversine formula, photo capture, and timing evaluation.
"""
import math
import os
from datetime import date, datetime, time
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile, File, Form, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, or_
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all
from app.core.config import settings
from app.models.models import AbsensiGuru, Guru, StatusKehadiran, AuditLog
from app.schemas.schemas import (
    AbsensiGuruResponse, AbsensiGuruCreateRequest, AbsensiGuruManualRequest, BaseResponse,
)
from app.api.v1.endpoints.dashboard import (
    resolve_monitoring_period_bounds,
    parse_attendance_status,
    _clean_optional_str,
    _parse_optional_iso_date,
)

router = APIRouter()


def calculate_haversine_distance(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """
    Hitung jarak garis lurus (lingkaran besar) antara dua titik koordinat di bumi (dalam meter).
    Menggunakan rumus Haversine formula tanpa dependensi eksternal.
    """
    R = 6371000.0  # Radius bumi dalam meter
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lon2 - lon1)

    a = (
        math.sin(delta_phi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(delta_lambda / 2.0) ** 2
    )
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))
    return R * c


def evaluate_attendance_status(now_dt: datetime) -> StatusKehadiran:
    """Tentukan status kehadiran pengajar (tepat waktu vs terlambat)."""
    toleransi_parts = [int(p) for p in settings.JAM_MASUK_TOLERANSI.split(":")]
    toleransi_time = time(toleransi_parts[0], toleransi_parts[1], toleransi_parts[2] if len(toleransi_parts) > 2 else 0)
    return StatusKehadiran.TERLAMBAT if now_dt.time() > toleransi_time else StatusKehadiran.HADIR


@router.post("/", response_model=AbsensiGuruResponse, status_code=status.HTTP_201_CREATED)
async def record_guru_attendance_json(
    req: AbsensiGuruCreateRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Pencatatan presensi guru berbasis GPS Geofencing (JSON request).
    - Memvalidasi radius lokasi guru terhadap titik koordinat pesantren via Haversine Formula.
    - Menentukan status (HADIR vs TERLAMBAT).
    - Idempoten per tanggal hari ini.
    """
    user_id = int(payload["sub"])
    role = payload.get("role", "")

    # Temukan profil guru berdasarkan user yang sedang login
    guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
    if not guru:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profil guru Anda tidak ditemukan dalam sistem",
        )

    # 1. VALIDASI GEOFENCING (GPS CHECK)
    distance_meters = calculate_haversine_distance(
        req.latitude, req.longitude,
        settings.PESANTREN_LATITUDE, settings.PESANTREN_LONGITUDE,
    )

    if distance_meters > settings.GEOFENCE_RADIUS_METERS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Presensi ditolak: Anda berada di luar radius pesantren "
                f"({round(distance_meters, 1)} m dari lokasi, batas maksimal: {settings.GEOFENCE_RADIUS_METERS} m)"
            ),
        )

    today = date.today()
    now_dt = datetime.now()

    # 2. Cek apakah sudah pernah presensi hari ini
    existing = (
        await db.execute(
            select(AbsensiGuru).where(
                AbsensiGuru.guru_id == guru.id,
                AbsensiGuru.tanggal == today,
            )
        )
    ).scalar_one_or_none()

    if existing:
        resp = AbsensiGuruResponse.model_validate(existing)
        resp.guru_nama = guru.nama_lengkap
        return resp

    # 3. Tentukan status
    attendance_status = evaluate_attendance_status(now_dt)

    absensi = AbsensiGuru(
        guru_id=guru.id,
        tanggal=today,
        waktu=now_dt,
        latitude=req.latitude,
        longitude=req.longitude,
        foto_path=req.foto,
        status=attendance_status,
        catatan=req.catatan,
    )
    db.add(absensi)
    await db.flush()

    # Audit log
    db.add(AuditLog(
        user_id=user_id,
        action="ABSENSI_GURU_GPS",
        entity_type="absensi_guru",
        entity_id=absensi.id,
        detail=(
            f"Guru {guru.nama_lengkap} presensi via GPS (jarak: {round(distance_meters, 1)} m). "
            f"Status: {attendance_status.value}"
        ),
    ))

    logger.info(f"Guru attendance: ID {guru.id}, {guru.nama_lengkap} ({attendance_status.value})")

    resp = AbsensiGuruResponse.model_validate(absensi)
    resp.guru_nama = guru.nama_lengkap
    return resp


@router.post("/absen", response_model=AbsensiGuruResponse, status_code=status.HTTP_201_CREATED)
@router.post("/check-in-photo", response_model=AbsensiGuruResponse, status_code=status.HTTP_201_CREATED)
async def record_guru_attendance_multipart(
    latitude: float = Form(..., description="GPS Latitude"),
    longitude: float = Form(..., description="GPS Longitude"),
    catatan: Optional[str] = Form(None),
    foto: Optional[UploadFile] = File(None),
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Pencatatan presensi guru via mobile app dengan unggahan foto selfie dan koordinat GPS.
    """
    user_id = int(payload["sub"])
    guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
    if not guru:
        raise HTTPException(status_code=404, detail="Profil guru tidak ditemukan")

    # Geofence check
    distance_meters = calculate_haversine_distance(
        latitude, longitude,
        settings.PESANTREN_LATITUDE, settings.PESANTREN_LONGITUDE,
    )
    if distance_meters > settings.GEOFENCE_RADIUS_METERS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Presensi ditolak: Anda berada di luar radius pesantren "
                f"({round(distance_meters, 1)} m dari lokasi, batas maksimal: {settings.GEOFENCE_RADIUS_METERS} m)"
            ),
        )

    # Simpan foto jika ada
    foto_path = None
    if foto:
        att_dir = os.path.join(settings.UPLOAD_DIR, "attendance", "guru", str(guru.id))
        os.makedirs(att_dir, exist_ok=True)
        filename = f"{date.today().isoformat()}_{datetime.now().strftime('%H%M%S')}.jpg"
        foto_path = os.path.join(att_dir, filename)
        contents = await foto.read()
        with open(foto_path, "wb") as f:
            f.write(contents)

    today = date.today()
    now_dt = datetime.now()

    existing = (
        await db.execute(
            select(AbsensiGuru).where(
                AbsensiGuru.guru_id == guru.id,
                AbsensiGuru.tanggal == today,
            )
        )
    ).scalar_one_or_none()

    if existing:
        resp = AbsensiGuruResponse.model_validate(existing)
        resp.guru_nama = guru.nama_lengkap
        return resp

    attendance_status = evaluate_attendance_status(now_dt)

    absensi = AbsensiGuru(
        guru_id=guru.id,
        tanggal=today,
        waktu=now_dt,
        latitude=latitude,
        longitude=longitude,
        foto_path=foto_path,
        status=attendance_status,
        catatan=catatan,
    )
    db.add(absensi)
    await db.flush()

    resp = AbsensiGuruResponse.model_validate(absensi)
    resp.guru_nama = guru.nama_lengkap
    return resp


@router.post("/manual", response_model=AbsensiGuruResponse)
async def record_manual_guru_attendance(
    req: AbsensiGuruManualRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Pencatatan / koreksi presensi pengajar secara manual oleh Admin ber-audit trail.
    """
    guru = (await db.execute(select(Guru).where(Guru.id == req.guru_id))).scalar_one_or_none()
    if not guru:
        raise HTTPException(404, "Guru tidak ditemukan")

    target_date = req.tanggal or date.today()
    target_status = StatusKehadiran(req.status.lower())
    caller_id = int(payload["sub"])
    now_dt = datetime.now()

    existing = (
        await db.execute(
            select(AbsensiGuru).where(
                AbsensiGuru.guru_id == req.guru_id,
                AbsensiGuru.tanggal == target_date,
            )
        )
    ).scalar_one_or_none()

    if existing:
        existing.status = target_status
        existing.catatan = req.catatan
        absensi = existing
    else:
        absensi = AbsensiGuru(
            guru_id=guru.id,
            tanggal=target_date,
            waktu=now_dt,
            latitude=settings.PESANTREN_LATITUDE,
            longitude=settings.PESANTREN_LONGITUDE,
            status=target_status,
            catatan=req.catatan,
        )
        db.add(absensi)

    await db.flush()

    db.add(AuditLog(
        user_id=caller_id,
        action="KOREKSI_PRESENSI_GURU",
        entity_type="absensi_guru",
        entity_id=absensi.id,
        detail=f"Admin ID {caller_id} mencatat koreksi presensi asatidz {guru.nama_lengkap} tanggal {target_date} menjadi '{target_status.value}' (Catatan: {req.catatan or '-'})",
    ))

    resp = AbsensiGuruResponse.model_validate(absensi)
    resp.guru_nama = guru.nama_lengkap
    return resp


@router.get("/", response_model=dict)
@router.get("/riwayat", response_model=dict)
async def list_presensi_guru(
    page: int = Query(1, ge=1),
    per_page: int = Query(20, ge=1, le=200),
    period: Optional[str] = Query(None, description="Rentang waktu: today, this_week, this_month, this_year, all"),
    tanggal: Optional[date] = Query(None),
    date_param: Optional[str] = Query(None, alias="date", description="Alias filter tanggal YYYY-MM-DD"),
    tanggal_mulai: Optional[date] = Query(None),
    tanggal_selesai: Optional[date] = Query(None),
    guru_id: Optional[int] = Query(None),
    status: Optional[str] = Query(None),
    search: Optional[str] = Query(None, description="Pencarian nama, NIP, atau bidang studi"),
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Daftar riwayat presensi pengajar (Admin melihat semua, Guru melihat miliknya sendiri)
    dengan dukungan filter rentang waktu (`today`, `this_week`, `this_month`, `this_year`, `all`).
    """
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    period_key, period_label, period_start, period_end = resolve_monitoring_period_bounds(period)
    effective_tanggal = tanggal or _parse_optional_iso_date(date_param)
    parsed_status = parse_attendance_status(status)
    search_clean = _clean_optional_str(search)

    query = (
        select(AbsensiGuru)
        .join(Guru, AbsensiGuru.guru_id == Guru.id)
        .options(joinedload(AbsensiGuru.guru))
    )

    if role in ("guru", "dewan_guru"):
        guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not guru:
            return {
                "success": True,
                "period": period_key,
                "period_label": period_label,
                "data": [],
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        query = query.where(AbsensiGuru.guru_id == guru.id)
    elif role == "admin":
        if guru_id is not None:
            query = query.where(AbsensiGuru.guru_id == guru_id)

    if period_start is not None and period_end is not None:
        query = query.where(AbsensiGuru.tanggal >= period_start, AbsensiGuru.tanggal <= period_end)
    if effective_tanggal:
        query = query.where(AbsensiGuru.tanggal == effective_tanggal)
    if tanggal_mulai:
        query = query.where(AbsensiGuru.tanggal >= tanggal_mulai)
    if tanggal_selesai:
        query = query.where(AbsensiGuru.tanggal <= tanggal_selesai)
    if parsed_status is not None:
        query = query.where(AbsensiGuru.status == parsed_status)
    if search_clean:
        pattern = f"%{search_clean}%"
        query = query.where(
            or_(
                Guru.nama_lengkap.ilike(pattern),
                Guru.nip.ilike(pattern),
                Guru.bidang_studi.ilike(pattern),
            )
        )

    total = (await db.execute(select(func.count()).select_from(query.subquery()))).scalar() or 0
    query = (
        query.order_by(AbsensiGuru.tanggal.desc(), AbsensiGuru.waktu.desc(), AbsensiGuru.id.desc())
        .offset((page - 1) * per_page)
        .limit(per_page)
    )
    result = await db.execute(query)
    items = result.scalars().all()

    data = []
    for a in items:
        resp = AbsensiGuruResponse.model_validate(a)
        if a.guru:
            resp.guru_nama = a.guru.nama_lengkap
            resp.guru_nip = a.guru.nip
            resp.bidang_studi = a.guru.bidang_studi
        data.append(resp)

    return {
        "success": True,
        "period": period_key,
        "period_label": period_label,
        "start_date": period_start.isoformat() if period_start else None,
        "end_date": period_end.isoformat() if period_end else None,
        "data": data,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.get("/rekap", response_model=dict)
async def get_rekap_presensi_guru(
    tanggal: Optional[date] = Query(None, description="Tanggal rekap"),
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """Rekapitulasi kehadiran guru/pengajar pada hari tertentu."""
    target_date = tanggal or date.today()

    total_guru = (await db.execute(select(func.count(Guru.id)).where(Guru.is_active == True))).scalar() or 0
    records = (await db.execute(select(AbsensiGuru).where(AbsensiGuru.tanggal == target_date))).scalars().all()

    hadir = sum(1 for r in records if r.status == StatusKehadiran.HADIR)
    terlambat = sum(1 for r in records if r.status == StatusKehadiran.TERLAMBAT)
    izin = sum(1 for r in records if r.status == StatusKehadiran.IZIN)
    sakit = sum(1 for r in records if r.status == StatusKehadiran.SAKIT)
    alpa = sum(1 for r in records if r.status == StatusKehadiran.TIDAK_HADIR)
    belum_absen = max(0, total_guru - len(records))

    total_kehadiran = hadir + terlambat
    persentase = round((total_kehadiran / total_guru * 100), 1) if total_guru > 0 else 0.0

    return {
        "success": True,
        "tanggal": target_date,
        "total_guru": total_guru,
        "hadir": hadir,
        "terlambat": terlambat,
        "izin": izin,
        "sakit": sakit,
        "tidak_hadir": alpa + belum_absen,
        "total_kehadiran": total_kehadiran,
        "persentase_kehadiran": persentase,
    }
