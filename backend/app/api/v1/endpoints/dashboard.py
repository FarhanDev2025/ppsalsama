"""
Pesantren AI System - Dashboard Endpoints
"""
from datetime import date
from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, and_
from app.core.database import get_db
from app.core.security import allow_admin
from app.models.models import (
    Santri, Guru, Kelas, KameraCCTV, User, Perizinan,
    AbsensiSantri, AbsensiGuru, StatusKehadiran, StatusKamera, UserStatus, Role,
)
from app.schemas.schemas import DashboardResponse

router = APIRouter()


@router.get("/", response_model=DashboardResponse)
@router.get("", response_model=DashboardResponse)
@router.get("/stats", response_model=DashboardResponse)
@router.get("/summary", response_model=DashboardResponse)
@router.get("/reports/dashboard-summary", response_model=DashboardResponse)
async def get_dashboard(
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Get admin dashboard statistics directly from PostgreSQL."""
    today = date.today()

    total_santri = (await db.execute(
        select(func.count()).select_from(Santri)
        .outerjoin(User, Santri.user_id == User.id)
        .where(
            Santri.is_active == True,
            or_(Santri.user_id == None, User.status.notin_([UserStatus.REJECTED, UserStatus.SUSPENDED])),
        )
    )).scalar() or 0
    total_guru = (await db.execute(
        select(func.count()).select_from(Guru)
        .outerjoin(User, Guru.user_id == User.id)
        .where(
            Guru.is_active == True,
            or_(Guru.user_id == None, User.status.notin_([UserStatus.REJECTED, UserStatus.SUSPENDED])),
        )
    )).scalar() or 0
    total_kelas = (await db.execute(select(func.count()).where(Kelas.is_active == True))).scalar() or 0
    total_kamera = (await db.execute(select(func.count()).where(KameraCCTV.is_active == True))).scalar() or 0


    santri_hadir = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal == today,
            AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
            Santri.is_active == True,
        )
    )).scalar() or 0

    santri_izin_sakit = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal == today,
            AbsensiSantri.status.in_([StatusKehadiran.IZIN, StatusKehadiran.SAKIT]),
            Santri.is_active == True,
        )
    )).scalar() or 0

    santri_alpa = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal == today,
            AbsensiSantri.status == StatusKehadiran.TIDAK_HADIR,
            Santri.is_active == True,
        )
    )).scalar() or 0

    guru_hadir = (await db.execute(
        select(func.count()).select_from(AbsensiGuru)
        .join(Guru, AbsensiGuru.guru_id == Guru.id)
        .where(
            AbsensiGuru.tanggal == today,
            Guru.is_active == True,
        )
    )).scalar() or 0

    kamera_aktif = (await db.execute(
        select(func.count()).where(
            KameraCCTV.status == StatusKamera.ACTIVE,
            KameraCCTV.is_active == True,
        )
    )).scalar() or 0

    kamera_error = (await db.execute(
        select(func.count()).where(
            KameraCCTV.status == StatusKamera.ERROR,
            KameraCCTV.is_active == True,
        )
    )).scalar() or 0

    akun_pending = (await db.execute(
        select(func.count()).where(
            or_(
                User.status == UserStatus.PENDING,
                and_(User.is_approved == False, User.status.notin_([UserStatus.REJECTED, UserStatus.SUSPENDED])),
            )
        )
    )).scalar() or 0

    izin_pending = (await db.execute(
        select(func.count()).select_from(Perizinan)
        .join(Santri, Perizinan.santri_id == Santri.id)
        .where(
            Perizinan.status == "pending",
            Santri.is_active == True,
        )
    )).scalar() or 0

    # Rekap Kehadiran Bulan Berjalan (100% dinamis dari DB)
    start_of_month = today.replace(day=1)
    total_presensi_month = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal >= start_of_month,
            Santri.is_active == True,
        )
    )).scalar() or 0

    hadir_month = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal >= start_of_month,
            AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
            Santri.is_active == True,
        )
    )).scalar() or 0

    izin_month = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal >= start_of_month,
            AbsensiSantri.status.in_([StatusKehadiran.IZIN, StatusKehadiran.SAKIT]),
            Santri.is_active == True,
        )
    )).scalar() or 0

    alfa_month = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(
            AbsensiSantri.tanggal >= start_of_month,
            AbsensiSantri.status == StatusKehadiran.TIDAK_HADIR,
            Santri.is_active == True,
        )
    )).scalar() or 0

    if total_presensi_month > 0:
        persen_hadir = round((hadir_month / total_presensi_month) * 100, 1)
        persen_izin = round((izin_month / total_presensi_month) * 100, 1)
        persen_alfa = round((alfa_month / total_presensi_month) * 100, 1)
    else:
        persen_hadir = 0.0
        persen_izin = 0.0
        persen_alfa = 0.0

    persentase_kehadiran = round((santri_hadir / total_santri) * 100, 1) if total_santri > 0 else 0.0

    return DashboardResponse(
        total_santri=total_santri,
        total_guru=total_guru,
        total_kelas=total_kelas,
        total_kamera=total_kamera,
        santri_hadir_hari_ini=santri_hadir,
        santri_hadir=santri_hadir,
        santri_tidak_hadir_hari_ini=max(0, total_santri - santri_hadir),
        guru_hadir_hari_ini=guru_hadir,
        guru_hadir=guru_hadir,
        guru_tidak_hadir_hari_ini=max(0, total_guru - guru_hadir),
        kamera_aktif=kamera_aktif,
        kamera_error=kamera_error,
        akun_menunggu_verifikasi=akun_pending,
        izin_pending=izin_pending,
        persen_hadir=persen_hadir,
        persen_izin=persen_izin,
        persen_alfa=persen_alfa,
        santri_izin_sakit=santri_izin_sakit,
        santri_alpa=santri_alpa,
        persentase_kehadiran=persentase_kehadiran,
    )

