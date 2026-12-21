"""
Pesantren AI System - Presensi Santri Endpoints
AI engine attendance recording, manual teacher entry, instant parent notifications, and recap.
"""
from datetime import date, datetime, time
from typing import Optional, List
from pydantic import BaseModel
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, or_
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all
from app.core.config import settings
from app.services.schedule_validator import (
    get_wib_now,
    validate_santri_attendance_prerequisites,
)
from app.models.models import (
    AbsensiSantri, Santri, Kelas, KameraCCTV, Wali, Guru, Jadwal,
    StatusKehadiran, Notifikasi, NotifikasiTipe, User, AuditLog,
    RecognitionEvent,
)
from app.schemas.schemas import (
    AbsensiSantriResponse, AbsensiSantriCreateRequest,
    AbsensiSantriManualRequest, AbsensiSantriUpdateStatusRequest, BaseResponse,
    RecognitionEventResponse,
)
from app.api.v1.endpoints.dashboard import (
    resolve_monitoring_period_bounds,
    parse_attendance_status,
    _clean_optional_str,
    _parse_optional_iso_date,
)

router = APIRouter()


def build_absensi_response(a: AbsensiSantri) -> AbsensiSantriResponse:
    """Format AbsensiSantri model with joined santri, kelas, jadwal, and kamera info."""
    resp = AbsensiSantriResponse.model_validate(a)
    if a.santri:
        resp.santri_nama = a.santri.nama_lengkap
        resp.santri_nis = a.santri.nis
        if a.santri.kelas:
            resp.kelas_nama = a.santri.kelas.nama_kelas
    if getattr(a, "jadwal", None):
        if a.jadwal.mata_pelajaran:
            resp.mata_pelajaran_nama = a.jadwal.mata_pelajaran.nama
        if a.jadwal.guru:
            resp.guru_nama = a.jadwal.guru.nama_lengkap
    if a.kamera and not resp.lokasi_kamera:
        resp.lokasi_kamera = a.kamera.lokasi
    return resp


@router.get("/", response_model=dict)
@router.get("/riwayat", response_model=dict)
async def list_presensi_santri(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(20, ge=1, le=200, description="Jumlah data per halaman"),
    period: Optional[str] = Query(None, description="Rentang waktu: today, this_week, this_month, this_year, all"),
    tanggal: Optional[date] = Query(None, description="Filter tanggal spesifik"),
    date_param: Optional[str] = Query(None, alias="date", description="Alias filter tanggal YYYY-MM-DD"),
    tanggal_mulai: Optional[date] = Query(None, description="Filter rentang tanggal awal"),
    tanggal_selesai: Optional[date] = Query(None, description="Filter rentang tanggal akhir"),
    kelas_id: Optional[int] = Query(None, description="Filter ID Kelas"),
    santri_id: Optional[int] = Query(None, description="Filter ID Santri"),
    status: Optional[str] = Query(None, description="Filter status kehadiran"),
    search: Optional[str] = Query(None, description="Pencarian nama santri, NIS, atau kelas"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Daftar riwayat presensi santri dengan penyaringan berbasis peran (RBAC) & rentang waktu dinamis:
    - Admin: Seluruh data / seluruh kelas.
    - Guru: HANYA melihat data pada kelas dan jadwal yang benar-benar diajarnya.
    - Santri: Otomatis dibatasi HANYA melihat data kehadiran dirinya sendiri.
    - Wali Santri: Otomatis dibatasi HANYA melihat data kehadiran anak asuhnya.
    """
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    period_key, period_label, period_start, period_end = resolve_monitoring_period_bounds(period)
    effective_tanggal = tanggal or _parse_optional_iso_date(date_param)
    parsed_status = parse_attendance_status(status)
    search_clean = _clean_optional_str(search)

    query = (
        select(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .outerjoin(Kelas, Santri.kelas_id == Kelas.id)
        .options(
            joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
            joinedload(AbsensiSantri.jadwal).joinedload(Jadwal.mata_pelajaran),
            joinedload(AbsensiSantri.jadwal).joinedload(Jadwal.guru),
            joinedload(AbsensiSantri.kamera),
        )
    )

    # Proteksi hak akses per Role
    if role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not g:
            return {"success": True, "period": period_key, "period_label": period_label, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        guru_kelas_ids = (await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == g.id))).scalars().all()
        if not guru_kelas_ids:
            return {"success": True, "period": period_key, "period_label": period_label, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        
        if kelas_id is not None:
            if kelas_id not in guru_kelas_ids:
                raise HTTPException(status_code=403, detail="Anda hanya berhak melihat presensi kelas yang Anda ampu.")
            query = query.where(AbsensiSantri.kelas_id == kelas_id)
        else:
            query = query.where(AbsensiSantri.kelas_id.in_(guru_kelas_ids))
    elif role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if not child_ids:
            return {
                "success": True,
                "period": period_key,
                "period_label": period_label,
                "data": [],
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        query = query.where(AbsensiSantri.santri_id.in_(child_ids))
    elif role in ("santri", "santri_putra", "santri_putri"):
        santri_obj = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not santri_obj:
            user_obj = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if user_obj:
                santri_obj = (await db.execute(select(Santri).where(func.lower(Santri.nis) == user_obj.username.lower()))).scalar_one_or_none()
        if not santri_obj:
            return {
                "success": True,
                "period": period_key,
                "period_label": period_label,
                "data": [],
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        query = query.where(AbsensiSantri.santri_id == santri_obj.id)
    elif role != "admin":
        raise HTTPException(status_code=403, detail="Akses ditolak untuk role ini")

    # Filter rentang waktu & tanggal
    if period_start is not None and period_end is not None:
        query = query.where(AbsensiSantri.tanggal >= period_start, AbsensiSantri.tanggal <= period_end)
    if effective_tanggal:
        query = query.where(AbsensiSantri.tanggal == effective_tanggal)
    if tanggal_mulai:
        query = query.where(AbsensiSantri.tanggal >= tanggal_mulai)
    if tanggal_selesai:
        query = query.where(AbsensiSantri.tanggal <= tanggal_selesai)

    # Filter entitas (untuk admin atau filter lanjutan)
    if role == "admin" and kelas_id is not None:
        query = query.where(AbsensiSantri.kelas_id == kelas_id)
    if santri_id is not None:
        if role in ("wali", "wali_santri") and santri_id not in child_ids:
            return {
                "success": True,
                "period": period_key,
                "period_label": period_label,
                "data": [],
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        query = query.where(AbsensiSantri.santri_id == santri_id)
    if parsed_status is not None:
        query = query.where(AbsensiSantri.status == parsed_status)
    if search_clean:
        pattern = f"%{search_clean}%"
        query = query.where(
            or_(
                Santri.nama_lengkap.ilike(pattern),
                Santri.nis.ilike(pattern),
                Kelas.nama_kelas.ilike(pattern),
            )
        )

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    query = (
        query.order_by(
            AbsensiSantri.tanggal.desc(),
            AbsensiSantri.waktu_masuk.desc().nulls_last(),
            AbsensiSantri.id.desc(),
        )
        .offset((page - 1) * per_page)
        .limit(per_page)
    )
    result = await db.execute(query)
    items = result.scalars().all()

    responses = [build_absensi_response(a) for a in items]

    return {
        "success": True,
        "period": period_key,
        "period_label": period_label,
        "start_date": period_start.isoformat() if period_start else None,
        "end_date": period_end.isoformat() if period_end else None,
        "data": responses,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.post("/", response_model=dict, status_code=status.HTTP_200_OK)
async def record_ai_attendance(
    req: AbsensiSantriCreateRequest,
    db: AsyncSession = Depends(get_db),
):
    """
    Endpoint Ingest Presensi Otomatis oleh AI Engine (YOLOv8 + Deep SORT + ArcFace).
    - Jika STRICT_SCHEDULE_ATTENDANCE=true, wajib memvalidasi:
      1) Santri terdaftar pada kelas aktif
      2) Ada jadwal pembelajaran aktif pada hari & jam WIB saat ini (toleransi buka 15 menit)
      3) Guru pengampu dan mata pelajaran jadwal valid & aktif
    - Jika prasyarat belum terpenuhi: tidak mencatat AbsensiSantri dan mengembalikan 200 OK {recorded: false, reason: "..."}.
    - Menghitung status (hadir vs terlambat) berdasarkan jam_mulai jadwal aktif.
    - Idempoten per jadwal/sesi pada tanggal hari ini.
    """
    # 1. Validasi santri
    santri = (
        await db.execute(
            select(Santri).options(joinedload(Santri.kelas)).where(Santri.id == req.santri_id)
        )
    ).scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Santri tidak ditemukan")

    now_dt = get_wib_now()
    today = now_dt.date()

    # 2. Validasi kamera_id agar tidak memicu ForeignKeyViolationError jika ID berbeda/kosong
    resolved_kamera_id = None
    lokasi_kamera = req.lokasi_kamera
    kamera = None
    if req.kamera_id is not None:
        kamera = (await db.execute(select(KameraCCTV).where(KameraCCTV.id == req.kamera_id))).scalar_one_or_none()
    if kamera is None:
        kamera = (
            await db.execute(
                select(KameraCCTV).where(KameraCCTV.is_active == True).order_by(KameraCCTV.id.asc())
            )
        ).scalars().first()
    if kamera is not None:
        resolved_kamera_id = kamera.id
        if not lokasi_kamera:
            lokasi_kamera = kamera.lokasi

    track_id_val = req.track_id or f"TRK-{santri.id}"
    strict_mode = bool(getattr(settings, "STRICT_SCHEDULE_ATTENDANCE", True))

    # 3. Validasi prasyarat akademik (Kelas, Guru, Mapel, Jadwal aktif WIB)
    matched_jadwal: Optional[Jadwal] = None
    attendance_status = StatusKehadiran.HADIR

    if strict_mode:
        check = await validate_santri_attendance_prerequisites(db, santri, now_wib=now_dt)
        if not check.allowed:
            rec_event = RecognitionEvent(
                santri_id=santri.id,
                track_id=track_id_val,
                kamera_id=resolved_kamera_id,
                confidence_score=req.confidence_score,
                similarity_score=req.similarity_score,
                is_matched=True,
                event_type=f"rejected_{check.code.lower()}",
                reason=check.reason,
                lokasi_kamera=lokasi_kamera,
                created_at=now_dt,
            )
            db.add(rec_event)
            await db.commit()
            logger.info(
                f"AI Recognition diterima tetapi presensi ditolak ({check.code}): "
                f"Santri ID {santri.id} ({santri.nama_lengkap}) - {check.reason}"
            )
            return {
                "success": True,
                "recorded": False,
                "already_recorded": False,
                "code": check.code,
                "reason": check.reason,
                "santri_id": santri.id,
                "santri_nama": santri.nama_lengkap,
                "santri_nis": santri.nis,
                "kelas_id": santri.kelas_id,
                "kelas_nama": santri.kelas.nama_kelas if santri.kelas else None,
                "jadwal_id": None,
                "mata_pelajaran_nama": None,
                "guru_nama": None,
                "data": None,
            }
        matched_jadwal = check.jadwal
        attendance_status = check.attendance_status
    else:
        # Mode non-ketat: tetap hubungkan jadwal jika ada, fallback ke toleransi jam masuk
        if santri.kelas_id:
            soft_check = await validate_santri_attendance_prerequisites(db, santri, now_wib=now_dt)
            if soft_check.allowed and soft_check.jadwal is not None:
                matched_jadwal = soft_check.jadwal
                attendance_status = soft_check.attendance_status
        if matched_jadwal is None:
            toleransi_parts = [int(p) for p in settings.JAM_MASUK_TOLERANSI.split(":")]
            toleransi_time = time(
                toleransi_parts[0],
                toleransi_parts[1],
                toleransi_parts[2] if len(toleransi_parts) > 2 else 0,
            )
            attendance_status = (
                StatusKehadiran.TERLAMBAT if now_dt.time() > toleransi_time else StatusKehadiran.HADIR
            )

    matched_jadwal_id = matched_jadwal.id if matched_jadwal is not None else None

    # 4. Anti-duplikasi per jadwal/sesi pada tanggal hari ini
    existing_stmt = (
        select(AbsensiSantri)
        .options(
            joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
            joinedload(AbsensiSantri.jadwal).joinedload(Jadwal.mata_pelajaran),
            joinedload(AbsensiSantri.jadwal).joinedload(Jadwal.guru),
            joinedload(AbsensiSantri.kamera),
        )
        .where(
            AbsensiSantri.santri_id == req.santri_id,
            AbsensiSantri.tanggal == today,
        )
    )
    if matched_jadwal_id is not None:
        existing_stmt = existing_stmt.where(AbsensiSantri.jadwal_id == matched_jadwal_id)
    else:
        existing_stmt = existing_stmt.where(AbsensiSantri.jadwal_id.is_(None))

    existing = (await db.execute(existing_stmt)).scalar_one_or_none()

    if existing:
        # Rekam peristiwa AI recheck / checkout ke recognition_events
        ev_type = "recheck"
        delta_sec = (now_dt - existing.waktu_masuk).total_seconds() if existing.waktu_masuk else 0

        # Jika sudah lewat minimal 15 menit dan belum check-out, catat waktu kepulangan
        if delta_sec >= 900 and not existing.waktu_keluar:
            existing.waktu_keluar = now_dt
            ev_type = "attendance_out"

            # Kirim Notifikasi Kepulangan ke Wali Santri
            waktu_keluar_str = now_dt.strftime("%H:%M")
            wali_records = (await db.execute(select(Wali).where(Wali.santri_id == santri.id))).scalars().all()
            for w in wali_records:
                notif = Notifikasi(
                    user_id=w.user_id,
                    tipe=NotifikasiTipe.ANAK_PULANG,
                    judul="Anak Pulang / Check-Out",
                    pesan=(
                        f"Ananda {santri.nama_lengkap} telah terdeteksi meninggalkan area KBM/pondok "
                        f"pada pukul {waktu_keluar_str} WIB melalui AI CCTV."
                    ),
                    data_json={
                        "santri_id": santri.id,
                        "absensi_id": existing.id,
                        "jadwal_id": matched_jadwal_id,
                        "waktu": waktu_keluar_str,
                        "similarity_score": req.similarity_score,
                    },
                )
                db.add(notif)
            logger.info(f"AI Attendance updated checkout: Santri ID {santri.id} at {now_dt}")

        reason_recheck = (
            f"Presensi pada jadwal {matched_jadwal.mata_pelajaran.nama} sudah tercatat hari ini"
            if matched_jadwal and matched_jadwal.mata_pelajaran
            else "Presensi hari ini sudah tercatat sebelumnya"
        )
        rec_event = RecognitionEvent(
            santri_id=santri.id,
            track_id=track_id_val,
            kamera_id=resolved_kamera_id,
            confidence_score=req.confidence_score,
            similarity_score=req.similarity_score,
            is_matched=True,
            event_type=ev_type,
            reason=reason_recheck,
            lokasi_kamera=lokasi_kamera,
            created_at=now_dt,
        )
        db.add(rec_event)
        await db.flush()
        await db.commit()

        existing_payload = build_absensi_response(existing).model_dump()
        return {
            "success": True,
            "recorded": True,
            "already_recorded": True,
            "event_type": ev_type,
            "code": "ALREADY_RECORDED",
            "reason": reason_recheck,
            **existing_payload,
            "data": existing_payload,
        }

    # 5. Buat entri presensi baru yang terhubung ke jadwal_id
    absensi = AbsensiSantri(
        santri_id=santri.id,
        kelas_id=santri.kelas_id,
        jadwal_id=matched_jadwal_id,
        kamera_id=resolved_kamera_id,
        tanggal=today,
        waktu_masuk=now_dt,
        status=attendance_status,
        confidence_score=req.confidence_score,
        similarity_score=req.similarity_score,
        lokasi_kamera=lokasi_kamera,
    )
    db.add(absensi)

    mapel_nama = (
        matched_jadwal.mata_pelajaran.nama
        if matched_jadwal and matched_jadwal.mata_pelajaran
        else None
    )
    guru_nama = (
        matched_jadwal.guru.nama_lengkap
        if matched_jadwal and matched_jadwal.guru
        else None
    )
    reason_ok = (
        f"Presensi tercatat pada jadwal {mapel_nama} ({guru_nama or 'Guru'})"
        if mapel_nama
        else "Presensi berhasil dicatat"
    )

    # 6. Catat peristiwa pengenalan ke recognition_events
    rec_event = RecognitionEvent(
        santri_id=santri.id,
        track_id=track_id_val,
        kamera_id=resolved_kamera_id,
        confidence_score=req.confidence_score,
        similarity_score=req.similarity_score,
        is_matched=True,
        event_type="attendance_in",
        reason=reason_ok,
        lokasi_kamera=lokasi_kamera,
        created_at=now_dt,
    )
    db.add(rec_event)
    await db.flush()

    # 7. PENGIRIMAN NOTIFIKASI INSTAN KE WALI SANTRI
    kelas_nama = santri.kelas.nama_kelas if santri.kelas else "Santri"
    status_label = "Tepat Waktu" if attendance_status == StatusKehadiran.HADIR else "Terlambat"
    waktu_str = now_dt.strftime("%H:%M")

    wali_records = (await db.execute(select(Wali).where(Wali.santri_id == santri.id))).scalars().all()
    for w in wali_records:
        notif = Notifikasi(
            user_id=w.user_id,
            tipe=NotifikasiTipe.ANAK_MASUK,
            judul=f"Anak Hadir ({status_label})",
            pesan=(
                f"Alhamdulillah, ananda {santri.nama_lengkap} ({kelas_nama}) telah terdeteksi hadir "
                f"{f'pada pelajaran {mapel_nama} ' if mapel_nama else ''}"
                f"melalui AI CCTV pada pukul {waktu_str} WIB (Status: {status_label})."
            ),
            data_json={
                "santri_id": santri.id,
                "absensi_id": absensi.id,
                "jadwal_id": matched_jadwal_id,
                "waktu": waktu_str,
                "status": attendance_status.value,
                "confidence_score": req.confidence_score,
                "similarity_score": req.similarity_score,
            },
        )
        db.add(notif)

    # 8. Audit Log
    db.add(AuditLog(
        action="AI_ABSENSI_SANTRI",
        entity_type="absensi_santri",
        entity_id=absensi.id,
        detail=(
            f"AI mendeteksi kehadiran {santri.nama_lengkap} (NIS: {santri.nis}, Jadwal ID: {matched_jadwal_id or '-'}) "
            f"dengan skor kesamaan {req.similarity_score or 0:.2f}. Status: {attendance_status.value}"
        ),
    ))

    logger.info(
        f"AI Attendance logged: Santri {santri.nama_lengkap} "
        f"(Jadwal ID: {matched_jadwal_id}, Status: {attendance_status.value})"
    )

    await db.commit()

    # Reload with joined relations
    reloaded = (
        await db.execute(
            select(AbsensiSantri)
            .options(
                joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
                joinedload(AbsensiSantri.jadwal).joinedload(Jadwal.mata_pelajaran),
                joinedload(AbsensiSantri.jadwal).joinedload(Jadwal.guru),
                joinedload(AbsensiSantri.kamera),
            )
            .where(AbsensiSantri.id == absensi.id)
        )
    ).scalar_one()

    payload_out = build_absensi_response(reloaded).model_dump()
    return {
        "success": True,
        "recorded": True,
        "already_recorded": False,
        "event_type": "attendance_in",
        "code": "RECORDED",
        "reason": reason_ok,
        **payload_out,
        "data": payload_out,
    }


@router.post("/manual", response_model=AbsensiSantriResponse)
async def record_manual_attendance(
    req: AbsensiSantriManualRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Pencatatan / pembaruan presensi santri secara manual oleh Guru atau Admin.
    (Misal: Santri Izin, Sakit, atau Alpa/Tidak Hadir).
    """
    santri = (
        await db.execute(
            select(Santri).options(joinedload(Santri.kelas)).where(Santri.id == req.santri_id)
        )
    ).scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Santri tidak ditemukan")

    target_date = req.tanggal or date.today()
    target_status = StatusKehadiran(req.status.lower())

    # Cek apakah sudah ada rekaman pada tanggal tersebut
    existing = (
        await db.execute(
            select(AbsensiSantri).where(
                AbsensiSantri.santri_id == req.santri_id,
                AbsensiSantri.tanggal == target_date,
            )
        )
    ).scalar_one_or_none()

    caller_role = (payload.get("role") or "").lower()
    caller_id = int(payload["sub"])
    now_dt = datetime.now()

    # Batasan ketat: Guru HANYA BISA mengabsen manual pada kelas yang diampu
    if caller_role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == caller_id))).scalar_one_or_none()
        if not g:
            raise HTTPException(status_code=403, detail="Profil guru pengampu tidak ditemukan")
        guru_kelas_ids = (await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == g.id))).scalars().all()
        if not santri.kelas_id or santri.kelas_id not in guru_kelas_ids:
            raise HTTPException(
                status_code=403,
                detail="Guru hanya berhak mengabsen atau mengoreksi presensi pada kelas yang diampu."
            )

    if existing:
        existing.status = target_status
        existing.catatan = req.catatan
        if target_status in (StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT) and not existing.waktu_masuk:
            existing.waktu_masuk = now_dt
        absensi = existing
    else:
        absensi = AbsensiSantri(
            santri_id=santri.id,
            kelas_id=santri.kelas_id,
            tanggal=target_date,
            waktu_masuk=now_dt if target_status in (StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT) else None,
            status=target_status,
            catatan=req.catatan,
        )
        db.add(absensi)

    await db.flush()

    # Beri notifikasi ke wali jika status sakit, izin, atau tidak hadir
    if target_status in (StatusKehadiran.SAKIT, StatusKehadiran.IZIN, StatusKehadiran.TIDAK_HADIR):
        wali_records = (await db.execute(select(Wali).where(Wali.santri_id == santri.id))).scalars().all()
        for w in wali_records:
            db.add(Notifikasi(
                user_id=w.user_id,
                tipe=NotifikasiTipe.ABSENSI,
                judul=f"Update Status Kehadiran Ananda: {target_status.value.upper()}",
                pesan=f"Status kehadiran {santri.nama_lengkap} pada {target_date.strftime('%d-%m-%Y')} dicatat sebagai '{target_status.value}'. Catatan: {req.catatan or '-'}",
                data_json={"santri_id": santri.id, "status": target_status.value, "tanggal": str(target_date)},
            ))

    # Audit log
    db.add(AuditLog(
        user_id=caller_id,
        action="MANUAL_ABSENSI_SANTRI",
        entity_type="absensi_santri",
        entity_id=absensi.id,
        detail=f"User {caller_id} mencatat manual santri {santri.nama_lengkap} status: {target_status.value} ({target_date})",
    ))

    await db.commit()

    # Reload
    reloaded = (
        await db.execute(
            select(AbsensiSantri)
            .options(
                joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
                joinedload(AbsensiSantri.kamera),
            )
            .where(AbsensiSantri.id == absensi.id)
        )
    ).scalar_one()

    return build_absensi_response(reloaded)


@router.get("/rekap", response_model=dict)
async def get_rekap_presensi_santri(
    tanggal: Optional[date] = Query(None, description="Tanggal rekap (default hari ini)"),
    kelas_id: Optional[int] = Query(None, description="Filter kelas tertentu"),
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Rekapitulasi statistik kehadiran santri per hari/kelas.
    Dapat diakses oleh: Admin & Guru.
    """
    target_date = tanggal or date.today()

    # Base query santri aktif
    santri_query = select(Santri).where(Santri.is_active == True)
    if kelas_id is not None:
        santri_query = santri_query.where(Santri.kelas_id == kelas_id)

    total_santri = (await db.execute(select(func.count()).select_from(santri_query.subquery()))).scalar() or 0

    # Query absensi pada tanggal tersebut
    abs_query = select(AbsensiSantri).where(AbsensiSantri.tanggal == target_date)
    if kelas_id is not None:
        abs_query = abs_query.where(AbsensiSantri.kelas_id == kelas_id)

    records = (await db.execute(abs_query)).scalars().all()

    hadir_count = sum(1 for r in records if r.status == StatusKehadiran.HADIR)
    terlambat_count = sum(1 for r in records if r.status == StatusKehadiran.TERLAMBAT)
    izin_count = sum(1 for r in records if r.status == StatusKehadiran.IZIN)
    sakit_count = sum(1 for r in records if r.status == StatusKehadiran.SAKIT)
    alpa_recorded = sum(1 for r in records if r.status == StatusKehadiran.TIDAK_HADIR)

    # Santri yang belum ada catatannya dianggap belum hadir / alpa
    belum_tercatat = max(0, total_santri - len(records))
    total_tidak_hadir = alpa_recorded + belum_tercatat

    total_masuk = hadir_count + terlambat_count
    persentase = round((total_masuk / total_santri * 100), 1) if total_santri > 0 else 0.0

    return {
        "success": True,
        "tanggal": target_date,
        "kelas_id": kelas_id,
        "total_santri": total_santri,
        "hadir": hadir_count,
        "terlambat": terlambat_count,
        "izin": izin_count,
        "sakit": sakit_count,
        "tidak_hadir": total_tidak_hadir,
        "total_kehadiran": total_masuk,
        "persentase_kehadiran": persentase,
    }


@router.put("/{absensi_id}/status", response_model=BaseResponse)
async def update_attendance_status(
    absensi_id: int,
    req: AbsensiSantriUpdateStatusRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """Perbarui status absensi santri (Admin & Guru)."""
    result = await db.execute(select(AbsensiSantri).where(AbsensiSantri.id == absensi_id))
    absensi = result.scalar_one_or_none()
    if not absensi:
        raise HTTPException(status_code=404, detail="Data absensi tidak ditemukan")

    caller_role = (payload.get("role") or "").lower()
    caller_id = int(payload["sub"])

    # Batasan ketat: Guru hanya boleh mengubah status presensi pada kelas yang diampu
    if caller_role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == caller_id))).scalar_one_or_none()
        if not g:
            raise HTTPException(status_code=403, detail="Profil guru pengampu tidak ditemukan")
        guru_kelas_ids = (await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == g.id))).scalars().all()
        if not absensi.kelas_id or absensi.kelas_id not in guru_kelas_ids:
            raise HTTPException(
                status_code=403,
                detail="Guru hanya berhak mengubah status absensi pada kelas yang diampu."
            )

    absensi.status = StatusKehadiran(req.status.lower())
    if req.catatan is not None:
        absensi.catatan = req.catatan

    db.add(AuditLog(
        user_id=caller_id,
        action="UPDATE_STATUS_ABSENSI_SANTRI",
        entity_type="absensi_santri",
        entity_id=absensi.id,
        detail=f"User {caller_id} mengubah status absensi ID {absensi_id} menjadi {req.status}",
    ))

    return BaseResponse(message="Status absensi berhasil diperbarui")


class UnrecognizedEventRequest(BaseModel):
    track_id: Optional[str] = None
    kamera_id: Optional[int] = None
    confidence_score: Optional[float] = None
    similarity_score: Optional[float] = None
    lokasi_kamera: Optional[str] = None
    snapshot_path: Optional[str] = None


@router.post("/unrecognized", response_model=BaseResponse)
async def record_unrecognized_event(
    req: UnrecognizedEventRequest,
    db: AsyncSession = Depends(get_db),
):
    """Mencatat deteksi wajah tidak dikenal (unknown face / below similarity threshold) ke recognition_events."""
    rec_event = RecognitionEvent(
        santri_id=None,
        track_id=req.track_id or "TRK-UNKNOWN",
        kamera_id=req.kamera_id,
        confidence_score=req.confidence_score,
        similarity_score=req.similarity_score,
        is_matched=False,
        event_type="unknown",
        lokasi_kamera=req.lokasi_kamera,
        snapshot_path=req.snapshot_path,
        created_at=datetime.now(),
    )
    db.add(rec_event)
    await db.commit()
    return BaseResponse(message="Peristiwa unknown face berhasil dicatat ke recognition_events")


@router.get("/recognition-events", response_model=dict)
async def list_recognition_events(
    page: int = Query(1, ge=1),
    per_page: int = Query(20, ge=1, le=100),
    is_matched: Optional[bool] = Query(None),
    kamera_id: Optional[int] = Query(None),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Daftar rekaman deteksi biometrik & pelacakan AI CCTV (recognition_events) dengan RBAC."""
    from app.api.v1.endpoints.kamera import resolve_guru_allowed_cameras

    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    stmt = (
        select(RecognitionEvent)
        .outerjoin(Santri, RecognitionEvent.santri_id == Santri.id)
        .options(
            joinedload(RecognitionEvent.santri),
            joinedload(RecognitionEvent.kamera),
        )
    )
    if role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not g:
            return {"success": True, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        allowed_cam_map = await resolve_guru_allowed_cameras(db, user_id)
        allowed_cam_ids = list(allowed_cam_map.keys())
        if kamera_id is not None and kamera_id not in allowed_cam_ids:
            raise HTTPException(status_code=403, detail="Anda tidak memiliki akses ke log deteksi kamera kelas lain.")
        guru_kelas_ids = (
            await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == g.id, Jadwal.is_active == True).distinct())
        ).scalars().all()
        if not guru_kelas_ids and not allowed_cam_ids:
            return {"success": True, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        conds = []
        if guru_kelas_ids:
            conds.append(Santri.kelas_id.in_(guru_kelas_ids))
        if allowed_cam_ids:
            conds.append(and_(RecognitionEvent.santri_id.is_(None), RecognitionEvent.kamera_id.in_(allowed_cam_ids)))
        stmt = stmt.where(or_(*conds))
    elif role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        stmt = stmt.where(RecognitionEvent.santri_id.in_(child_ids))
    elif role in ("santri", "santri_putra", "santri_putri"):
        santri_obj = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if santri_obj:
            stmt = stmt.where(RecognitionEvent.santri_id == santri_obj.id)
    if kamera_id is not None:
        stmt = stmt.where(RecognitionEvent.kamera_id == kamera_id)
    if is_matched is not None:
        stmt = stmt.where(RecognitionEvent.is_matched == is_matched)

    count_stmt = select(func.count()).select_from(stmt.subquery())
    total = (await db.execute(count_stmt)).scalar() or 0

    stmt = stmt.order_by(RecognitionEvent.created_at.desc()).offset((page - 1) * per_page).limit(per_page)
    items = (await db.execute(stmt)).scalars().all()

    data = []
    for it in items:
        data.append({
            "id": it.id,
            "santri_id": it.santri_id,
            "santri_nama": it.santri.nama_lengkap if it.santri else "Wajah Tidak Dikenal (Unknown)",
            "santri_nis": it.santri.nis if it.santri else None,
            "track_id": it.track_id,
            "kamera_id": it.kamera_id,
            "lokasi_kamera": it.lokasi_kamera or (it.kamera.lokasi if it.kamera else "-"),
            "confidence_score": it.confidence_score,
            "similarity_score": it.similarity_score,
            "is_matched": it.is_matched,
            "event_type": it.event_type,
            "reason": it.reason,
            "snapshot_path": it.snapshot_path,
            "created_at": it.created_at,
        })

    return {
        "success": True,
        "data": data,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }
