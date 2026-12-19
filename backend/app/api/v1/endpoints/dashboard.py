"""
Pesantren AI System - Dashboard Endpoints
Dynamic multi-period attendance statistics and interactive category drill-down details.
"""
import calendar
from datetime import date, timedelta
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, and_, case
from sqlalchemy.orm import joinedload

from app.core.database import get_db
from app.core.security import allow_all
from app.api.v1.endpoints.kamera import (
    is_cv_lab_camera,
    probe_cv_lab_live_status,
    resolve_effective_kamera_status,
)
from app.models.models import (
    Santri, Guru, Kelas, KameraCCTV, User, Perizinan, Wali, Jadwal,
    AbsensiSantri, AbsensiGuru, StatusKehadiran, StatusKamera, UserStatus,
)
from app.schemas.schemas import (
    DashboardResponse,
    RekapKategoriStat,
    RekapAbsensiSummary,
    AttendanceDetailItem,
    AttendanceDetailsResponse,
    RecentActivityItem,
    RecentActivitiesResponse,
    AbsensiSantriResponse,
    AbsensiGuruResponse,
)

router = APIRouter()

BULAN_INDONESIA = {
    1: "Januari",
    2: "Februari",
    3: "Maret",
    4: "April",
    5: "Mei",
    6: "Juni",
    7: "Juli",
    8: "Agustus",
    9: "September",
    10: "Oktober",
    11: "November",
    12: "Desember",
}

HARI_INDONESIA = {
    0: "Senin",
    1: "Selasa",
    2: "Rabu",
    3: "Kamis",
    4: "Jumat",
    5: "Sabtu",
    6: "Ahad",
}

PERIOD_ALIASES = {
    "daily": ("daily", "Harian"),
    "harian": ("daily", "Harian"),
    "hari_ini": ("daily", "Harian"),
    "today": ("daily", "Harian"),
    "weekly": ("weekly", "Mingguan"),
    "mingguan": ("weekly", "Mingguan"),
    "week": ("weekly", "Mingguan"),
    "monthly": ("monthly", "Bulanan"),
    "bulanan": ("monthly", "Bulanan"),
    "month": ("monthly", "Bulanan"),
    "yearly": ("yearly", "Tahunan"),
    "tahunan": ("yearly", "Tahunan"),
    "year": ("yearly", "Tahunan"),
}

MONITORING_PERIOD_ALIASES = {
    "today": ("today", "Hari Ini"),
    "hari_ini": ("today", "Hari Ini"),
    "daily": ("today", "Hari Ini"),
    "harian": ("today", "Hari Ini"),
    "this_week": ("this_week", "Minggu Ini"),
    "minggu_ini": ("this_week", "Minggu Ini"),
    "weekly": ("this_week", "Minggu Ini"),
    "mingguan": ("this_week", "Minggu Ini"),
    "week": ("this_week", "Minggu Ini"),
    "this_month": ("this_month", "Bulan Ini"),
    "bulan_ini": ("this_month", "Bulan Ini"),
    "monthly": ("this_month", "Bulan Ini"),
    "bulanan": ("this_month", "Bulan Ini"),
    "month": ("this_month", "Bulan Ini"),
    "this_year": ("this_year", "Tahun Ini"),
    "tahun_ini": ("this_year", "Tahun Ini"),
    "yearly": ("this_year", "Tahun Ini"),
    "tahunan": ("this_year", "Tahun Ini"),
    "year": ("this_year", "Tahun Ini"),
    "all": ("all", "Semua Waktu"),
    "semua": ("all", "Semua Waktu"),
    "semua_waktu": ("all", "Semua Waktu"),
}


def resolve_monitoring_period_bounds(
    period: Optional[str],
    reference_date: Optional[date] = None,
) -> tuple[Optional[str], Optional[str], Optional[date], Optional[date]]:
    """Normalize monitoring time-range query param into (period_key, label, start_date, end_date)."""
    cleaned = _clean_optional_str(period)
    if cleaned is None:
        return None, None, None, None
    raw = cleaned.lower()
    if raw not in MONITORING_PERIOD_ALIASES:
        raise HTTPException(
            status_code=400,
            detail="Parameter period tidak valid. Gunakan: today, this_week, this_month, this_year, atau all.",
        )
    period_key, period_label = MONITORING_PERIOD_ALIASES[raw]
    if period_key == "all":
        return "all", period_label, None, None

    today = reference_date or date.today()
    if period_key == "today":
        start_date = today
    elif period_key == "this_week":
        start_date = today - timedelta(days=today.weekday())
    elif period_key == "this_month":
        start_date = today.replace(day=1)
    else:  # this_year
        start_date = today.replace(month=1, day=1)

    return period_key, period_label, start_date, today


def parse_attendance_status(status_param: Optional[str]) -> Optional[StatusKehadiran]:
    """Parse status query filter safely including Indonesian aliases ('alfa'/'alpa' -> tidak_hadir)."""
    cleaned = _clean_optional_str(status_param)
    if cleaned is None:
        return None
    raw = cleaned.lower()
    if raw in ("alpa", "alfa", "tidak_hadir"):
        return StatusKehadiran.TIDAK_HADIR
    try:
        return StatusKehadiran(raw)
    except ValueError:
        return None


def _format_status_label(raw_status: str) -> str:
    s = (raw_status or "").lower()
    if s == "hadir":
        return "Hadir Tepat Waktu"
    if s == "terlambat":
        return "Terlambat"
    if s == "izin":
        return "Izin"
    if s == "sakit":
        return "Sakit"
    if s in ("tidak_hadir", "alpa", "alfa"):
        return "Alfa / Tidak Hadir"
    return s.upper() if s else "-"

CATEGORY_ALIASES = {
    "hadir": ("hadir", "Hadir", [StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
    "rekap_hadir": ("hadir", "Hadir", [StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
    "terlambat": ("hadir", "Hadir", [StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
    "izin": ("izin", "Izin", [StatusKehadiran.IZIN]),
    "rekap_izin": ("izin", "Izin", [StatusKehadiran.IZIN]),
    "alfa": ("alfa", "Alfa", [StatusKehadiran.TIDAK_HADIR]),
    "alpa": ("alfa", "Alfa", [StatusKehadiran.TIDAK_HADIR]),
    "tidak_hadir": ("alfa", "Alfa", [StatusKehadiran.TIDAK_HADIR]),
    "rekap_alfa": ("alfa", "Alfa", [StatusKehadiran.TIDAK_HADIR]),
    "sakit": ("sakit", "Sakit", [StatusKehadiran.SAKIT]),
    "rekap_sakit": ("sakit", "Sakit", [StatusKehadiran.SAKIT]),
}


def resolve_period_range(period: Optional[str], reference_date: Optional[date] = None) -> tuple[str, str, date, date]:
    """Normalize period query param and return (period_key, period_label, start_date, end_date)."""
    today = reference_date or date.today()
    raw = (period or "monthly").strip().lower()
    if raw not in PERIOD_ALIASES:
        raise HTTPException(
            status_code=400,
            detail="Parameter period tidak valid. Gunakan: daily, weekly, monthly, atau yearly.",
        )
    period_key, period_label = PERIOD_ALIASES[raw]

    if period_key == "daily":
        start_date = today
    elif period_key == "weekly":
        start_date = today - timedelta(days=today.weekday())
    elif period_key == "monthly":
        start_date = today.replace(day=1)
    else:  # yearly
        start_date = today.replace(month=1, day=1)

    return period_key, period_label, start_date, today


def resolve_semester(target_date: date) -> tuple[str, str, str]:
    """Derive academic semester in Indonesian academic calendar from date.
    Juli-Desember -> Ganjil (YYYY/YYYY+1), Januari-Juni -> Genap (YYYY-1/YYYY).
    """
    if target_date.month >= 7:
        semester_nama = "Ganjil"
        tahun_ajaran = f"{target_date.year}/{target_date.year + 1}"
    else:
        semester_nama = "Genap"
        tahun_ajaran = f"{target_date.year - 1}/{target_date.year}"
    return f"Semester {semester_nama} ({tahun_ajaran})", semester_nama, tahun_ajaran


def _clean_optional_str(value: Optional[str]) -> Optional[str]:
    if value is None:
        return None
    cleaned = value.strip()
    if cleaned.lower() in ("", "null", "none", "undefined", "all", "semua"):
        return None
    return cleaned


def _parse_optional_iso_date(date_param: Optional[str]) -> Optional[date]:
    cleaned = _clean_optional_str(date_param)
    if cleaned is None:
        return None
    date_part = cleaned.split("T")[0] if "T" in cleaned else cleaned
    try:
        return date.fromisoformat(date_part)
    except ValueError as exc:
        raise HTTPException(
            status_code=400,
            detail="Format parameter date tidak valid. Gunakan format YYYY-MM-DD.",
        ) from exc


def _normalize_semester_key(semester_param: Optional[str]) -> Optional[str]:
    cleaned = _clean_optional_str(semester_param)
    if cleaned is None:
        return None
    raw = cleaned.lower()
    if raw in ("ganjil", "1", "odd", "gasal", "semester ganjil"):
        return "ganjil"
    if raw in ("genap", "2", "even", "semester genap"):
        return "genap"
    raise HTTPException(
        status_code=400,
        detail="Parameter semester tidak valid. Gunakan: ganjil atau genap.",
    )


def _parse_academic_year(academic_year_param: Optional[str]) -> tuple[Optional[int], Optional[int]]:
    cleaned = _clean_optional_str(academic_year_param)
    if cleaned is None:
        return None, None
    normalized = cleaned.replace("-", "/")
    parts = [p.strip() for p in normalized.split("/") if p.strip()]
    if len(parts) != 2 or not (parts[0].isdigit() and parts[1].isdigit()):
        raise HTTPException(
            status_code=400,
            detail="Format parameter tahun_ajaran tidak valid. Gunakan format YYYY/YYYY (contoh: 2025/2026).",
        )
    ay_start, ay_end = int(parts[0]), int(parts[1])
    if not (1990 <= ay_start <= 2100) or ay_end != ay_start + 1:
        raise HTTPException(
            status_code=400,
            detail="Rentang tahun_ajaran tidak valid. Contoh yang benar: 2025/2026.",
        )
    return ay_start, ay_end


def resolve_dynamic_period_and_filters(
    period: Optional[str] = "monthly",
    date_param: Optional[str] = None,
    month: Optional[int] = None,
    year: Optional[int] = None,
    semester: Optional[str] = None,
    academic_year: Optional[str] = None,
    reference_today: Optional[date] = None,
) -> dict:
    """
    Resolve dynamic filter parameters (period, date, month, year, semester, tahun_ajaran)
    into concrete PostgreSQL query bounds and human-readable Indonesian metadata.
    """
    today = reference_today or date.today()
    raw_period = (period or "monthly").strip().lower()
    if raw_period not in PERIOD_ALIASES:
        raise HTTPException(
            status_code=400,
            detail="Parameter period tidak valid. Gunakan: daily, weekly, monthly, atau yearly.",
        )
    period_key, period_label = PERIOD_ALIASES[raw_period]

    parsed_date = _parse_optional_iso_date(date_param)
    sem_key = _normalize_semester_key(semester)
    ay_start, ay_end = _parse_academic_year(academic_year)

    has_custom = any(x is not None for x in (parsed_date, month, year, sem_key, ay_start))
    filter_empty = False

    if not has_custom:
        _, _, period_start, period_end = resolve_period_range(period_key, today)
        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(period_end)
        sem_out_key = sem_nama.lower()
        tahun_val = period_end.year
        if period_key == "yearly":
            bulan_label = (
                f"Januari - {BULAN_INDONESIA.get(period_end.month, str(period_end.month))}"
                if period_end.month > 1
                else "Januari"
            )
            sem_full = f"Tahun {tahun_val} (Genap & Ganjil)"
            tahun_ajaran_str = f"{tahun_val - 1}/{tahun_val} & {tahun_val}/{tahun_val + 1}"
            sem_out_key = "all"
        else:
            bulan_label = BULAN_INDONESIA.get(period_end.month, str(period_end.month))

    elif parsed_date is not None:
        if period_key == "weekly":
            period_start = parsed_date - timedelta(days=parsed_date.weekday())
            period_end = period_start + timedelta(days=6)
        else:
            period_key = "daily"
            period_label = "Harian"
            period_start = parsed_date
            period_end = parsed_date

        # Intersect weekly range with explicit constraints when provided
        if month is not None:
            ref_y = year or (ay_start if month >= 7 else ay_end) if (year is not None or ay_start is not None) else parsed_date.year
            m_start = date(ref_y, month, 1)
            m_end = date(ref_y, month, calendar.monthrange(ref_y, month)[1])
            period_start = max(period_start, m_start)
            period_end = min(period_end, m_end)

        if year is not None:
            y_start = date(year, 1, 1)
            y_end = date(year, 12, 31)
            period_start = max(period_start, y_start)
            period_end = min(period_end, y_end)

        if sem_key is not None:
            sem_year = year or parsed_date.year
            s_start = date(sem_year, 7, 1) if sem_key == "ganjil" else date(sem_year, 1, 1)
            s_end = date(sem_year, 12, 31) if sem_key == "ganjil" else date(sem_year, 6, 30)
            period_start = max(period_start, s_start)
            period_end = min(period_end, s_end)

        if ay_start is not None and ay_end is not None:
            period_start = max(period_start, date(ay_start, 7, 1))
            period_end = min(period_end, date(ay_end, 6, 30))

        if period_start > period_end:
            filter_empty = True
            period_start = parsed_date
            period_end = parsed_date

        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(parsed_date)
        sem_out_key = sem_nama.lower()
        bulan_label = BULAN_INDONESIA.get(parsed_date.month, str(parsed_date.month))
        tahun_val = parsed_date.year

        if filter_empty and sem_key is not None:
            sem_label = "Ganjil" if sem_key == "ganjil" else "Genap"
            sem_out_key = sem_key
            sem_full = f"Semester {sem_label} ({tahun_ajaran_str})"

    elif month is not None:
        if year is not None:
            target_year = year
        elif ay_start is not None and ay_end is not None:
            target_year = ay_start if month >= 7 else ay_end
        else:
            target_year = today.year

        last_day = calendar.monthrange(target_year, month)[1]
        period_start = date(target_year, month, 1)
        period_end = date(target_year, month, last_day)
        period_key = "monthly"
        period_label = "Bulanan"
        bulan_label = BULAN_INDONESIA.get(month, str(month))
        tahun_val = target_year
        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(period_start)
        sem_out_key = sem_nama.lower()

        if sem_key == "ganjil" and month < 7:
            filter_empty = True
            sem_out_key = "ganjil"
            sem_full = f"Semester Ganjil (Tidak cocok dengan bulan {bulan_label})"
        elif sem_key == "genap" and month > 6:
            filter_empty = True
            sem_out_key = "genap"
            sem_full = f"Semester Genap (Tidak cocok dengan bulan {bulan_label})"

        if ay_start is not None and ay_end is not None:
            expected_year = ay_start if month >= 7 else ay_end
            if target_year != expected_year:
                filter_empty = True

    elif sem_key is not None:
        if year is not None:
            target_year = year
        elif ay_start is not None and ay_end is not None:
            target_year = ay_start if sem_key == "ganjil" else ay_end
        else:
            target_year = today.year

        if ay_start is not None and ay_end is not None:
            expected_year = ay_start if sem_key == "ganjil" else ay_end
            if target_year != expected_year:
                filter_empty = True

        period_key = "yearly"
        tahun_val = target_year
        sem_out_key = sem_key
        if sem_key == "ganjil":
            period_start = date(target_year, 7, 1)
            period_end = date(target_year, 12, 31)
            bulan_label = "Juli - Desember"
            tahun_ajaran_str = f"{target_year}/{target_year + 1}"
            sem_full = f"Semester Ganjil ({tahun_ajaran_str})"
            period_label = "Semester Ganjil"
        else:
            period_start = date(target_year, 1, 1)
            period_end = date(target_year, 6, 30)
            bulan_label = "Januari - Juni"
            tahun_ajaran_str = f"{target_year - 1}/{target_year}"
            sem_full = f"Semester Genap ({tahun_ajaran_str})"
            period_label = "Semester Genap"

    elif ay_start is not None and ay_end is not None:
        period_start = date(ay_start, 7, 1)
        period_end = date(ay_end, 6, 30)
        period_key = "yearly"
        tahun_ajaran_str = f"{ay_start}/{ay_end}"
        period_label = f"TA {tahun_ajaran_str}"
        bulan_label = f"Juli {ay_start} - Juni {ay_end}"
        tahun_val = year or ay_start
        sem_full = f"TA {tahun_ajaran_str} (Ganjil & Genap)"
        sem_out_key = "all"

        if year is not None:
            if year == ay_start:
                period_end = date(ay_start, 12, 31)
                bulan_label = "Juli - Desember"
                sem_full = f"Semester Ganjil ({tahun_ajaran_str})"
                sem_out_key = "ganjil"
            elif year == ay_end:
                period_start = date(ay_end, 1, 1)
                bulan_label = "Januari - Juni"
                sem_full = f"Semester Genap ({tahun_ajaran_str})"
                sem_out_key = "genap"
            else:
                filter_empty = True

    else:
        # Only `year` is specified
        target_year = year or today.year
        period_start = date(target_year, 1, 1)
        period_end = date(target_year, 12, 31)
        period_key = "yearly"
        period_label = "Tahunan"
        bulan_label = "Januari - Desember"
        tahun_val = target_year
        tahun_ajaran_str = f"{target_year - 1}/{target_year} & {target_year}/{target_year + 1}"
        sem_full = f"Tahun {target_year} (Genap & Ganjil)"
        sem_out_key = "all"

    return {
        "period_key": period_key,
        "period_label": period_label,
        "period_start": period_start,
        "period_end": period_end,
        "bulan_label": bulan_label,
        "tahun_val": tahun_val,
        "semester_full": sem_full,
        "semester_key": sem_out_key,
        "tahun_ajaran": tahun_ajaran_str,
        "filter_empty": filter_empty,
    }


async def _resolve_scoped_santri_ids(payload: dict, db: AsyncSession) -> Optional[List[int]]:
    """Return scoped santri_ids for santri/wali roles, or None for full global admin/guru view."""
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    if role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        return [w.santri_id for w in wali_records if w.santri_id]
    if role in ("santri", "santri_putra", "santri_putri"):
        santri_obj = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not santri_obj:
            user_obj = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if user_obj:
                santri_obj = (
                    await db.execute(select(Santri).where(func.lower(Santri.nis) == user_obj.username.lower()))
                ).scalar_one_or_none()
        return [santri_obj.id] if santri_obj else []
    return None


@router.get("/", response_model=DashboardResponse)
@router.get("", response_model=DashboardResponse)
@router.get("/stats", response_model=DashboardResponse)
@router.get("/summary", response_model=DashboardResponse)
@router.get("/reports/dashboard-summary", response_model=DashboardResponse)
async def get_dashboard(
    period: str = Query("monthly", description="Periode rekap: daily, weekly, monthly, yearly"),
    date_param: Optional[str] = Query(None, alias="date", description="Tanggal spesifik (YYYY-MM-DD)"),
    month: Optional[int] = Query(None, ge=1, le=12, description="Filter bulan (1-12)"),
    year: Optional[int] = Query(None, ge=1990, le=2100, description="Filter tahun (YYYY)"),
    semester: Optional[str] = Query(None, description="Filter semester: ganjil atau genap"),
    tahun_ajaran: Optional[str] = Query(None, description="Opsional tahun ajaran (contoh: 2025/2026)"),
    academic_year: Optional[str] = Query(None, description="Alias tahun_ajaran"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Get dashboard statistics from PostgreSQL with dynamic time/date/month/year/semester aggregation."""
    today = date.today()
    resolved = resolve_dynamic_period_and_filters(
        period=period,
        date_param=date_param,
        month=month,
        year=year,
        semester=semester,
        academic_year=tahun_ajaran or academic_year,
        reference_today=today,
    )
    period_key = resolved["period_key"]
    period_label = resolved["period_label"]
    period_start = resolved["period_start"]
    period_end = resolved["period_end"]
    bulan_nama = resolved["bulan_label"]
    tahun_val = resolved["tahun_val"]
    semester_full = resolved["semester_full"]
    semester_key = resolved["semester_key"]
    tahun_ajaran_str = resolved["tahun_ajaran"]
    filter_empty = resolved["filter_empty"]
    scoped_santri_ids = await _resolve_scoped_santri_ids(payload, db)

    # Master Entity Totals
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

    # Today's KPI Counts (Hari Ini)
    today_base = [
        AbsensiSantri.tanggal == today,
        Santri.is_active == True,
    ]
    if scoped_santri_ids is not None:
        if not scoped_santri_ids:
            today_base.append(AbsensiSantri.santri_id == -1)
        else:
            today_base.append(AbsensiSantri.santri_id.in_(scoped_santri_ids))

    santri_hadir = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*today_base, AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]))
    )).scalar() or 0

    santri_izin = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*today_base, AbsensiSantri.status == StatusKehadiran.IZIN)
    )).scalar() or 0

    santri_sakit = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*today_base, AbsensiSantri.status == StatusKehadiran.SAKIT)
    )).scalar() or 0

    santri_izin_sakit = santri_izin + santri_sakit

    santri_alpa = (await db.execute(
        select(func.count()).select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*today_base, AbsensiSantri.status == StatusKehadiran.TIDAK_HADIR)
    )).scalar() or 0

    guru_hadir = (await db.execute(
        select(func.count()).select_from(AbsensiGuru)
        .join(Guru, AbsensiGuru.guru_id == Guru.id)
        .where(
            AbsensiGuru.tanggal == today,
            Guru.is_active == True,
        )
    )).scalar() or 0

    active_kameras = (
        await db.execute(select(KameraCCTV).where(KameraCCTV.is_active == True))
    ).scalars().all()
    has_cv_lab_kam = any(is_cv_lab_camera(k.stream_url) for k in active_kameras)
    cv_status = await probe_cv_lab_live_status() if has_cv_lab_kam else None

    kamera_aktif = 0
    kamera_error = 0
    for cam in active_kameras:
        eff_status = resolve_effective_kamera_status(cam, cv_status)
        if eff_status == StatusKamera.ACTIVE.value:
            kamera_aktif += 1
        elif eff_status == StatusKamera.ERROR.value:
            kamera_error += 1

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
            Perizinan.status.in_(["pending", "menunggu"]),
            Santri.is_active == True,
        )
    )).scalar() or 0

    # Dynamic Period Attendance Recap (4 Separate Categories: Hadir, Izin, Alfa, Sakit)
    category_expr = case(
        (AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]), "hadir"),
        (AbsensiSantri.status == StatusKehadiran.IZIN, "izin"),
        (AbsensiSantri.status == StatusKehadiran.SAKIT, "sakit"),
        (AbsensiSantri.status == StatusKehadiran.TIDAK_HADIR, "alfa"),
        else_="other",
    )

    period_filters = [
        AbsensiSantri.tanggal >= period_start,
        AbsensiSantri.tanggal <= period_end,
        Santri.is_active == True,
    ]
    if filter_empty:
        period_filters.append(AbsensiSantri.id == -1)
    if scoped_santri_ids is not None:
        if not scoped_santri_ids:
            period_filters.append(AbsensiSantri.santri_id == -1)
        else:
            period_filters.append(AbsensiSantri.santri_id.in_(scoped_santri_ids))

    rekap_rows = (await db.execute(
        select(
            category_expr.label("kategori"),
            func.count(AbsensiSantri.id).label("total_records"),
            func.count(func.distinct(AbsensiSantri.santri_id)).label("unique_santri"),
        )
        .select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*period_filters)
        .group_by(category_expr)
    )).all()

    counts_map = {"hadir": (0, 0), "izin": (0, 0), "alfa": (0, 0), "sakit": (0, 0)}
    for row in rekap_rows:
        if row.kategori in counts_map:
            counts_map[row.kategori] = (int(row.total_records or 0), int(row.unique_santri or 0))

    total_unique_santri_period = (await db.execute(
        select(func.count(func.distinct(AbsensiSantri.santri_id)))
        .select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*period_filters)
    )).scalar() or 0

    hadir_count, hadir_unique = counts_map["hadir"]
    izin_count, izin_unique = counts_map["izin"]
    alfa_count, alfa_unique = counts_map["alfa"]
    sakit_count, sakit_unique = counts_map["sakit"]

    total_rekap = hadir_count + izin_count + alfa_count + sakit_count

    if total_rekap > 0:
        persen_hadir = round((hadir_count / total_rekap) * 100, 1)
        persen_izin = round((izin_count / total_rekap) * 100, 1)
        persen_alfa = round((alfa_count / total_rekap) * 100, 1)
        persen_sakit = round((sakit_count / total_rekap) * 100, 1)
    else:
        persen_hadir = 0.0
        persen_izin = 0.0
        persen_alfa = 0.0
        persen_sakit = 0.0

    persentase_kehadiran = round((santri_hadir / total_santri) * 100, 1) if total_santri > 0 else 0.0

    rekap_summary = RekapAbsensiSummary(
        period=period_key,
        period_label=period_label,
        start_date=period_start.isoformat(),
        end_date=period_end.isoformat(),
        bulan=bulan_nama,
        tahun=tahun_val,
        semester=semester_full,
        semester_key=semester_key,
        tahun_ajaran=tahun_ajaran_str,
        total=total_rekap,
        unique_santri=int(total_unique_santri_period),
        hadir=RekapKategoriStat(count=hadir_count, unique_santri=hadir_unique, percentage=persen_hadir),
        izin=RekapKategoriStat(count=izin_count, unique_santri=izin_unique, percentage=persen_izin),
        alfa=RekapKategoriStat(count=alfa_count, unique_santri=alfa_unique, percentage=persen_alfa),
        sakit=RekapKategoriStat(count=sakit_count, unique_santri=sakit_unique, percentage=persen_sakit),
    )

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
        persen_sakit=persen_sakit,
        santri_izin_sakit=santri_izin_sakit,
        santri_izin=santri_izin,
        santri_sakit=santri_sakit,
        santri_alpa=santri_alpa,
        persentase_kehadiran=persentase_kehadiran,
        period=period_key,
        period_label=period_label,
        period_start=period_start.isoformat(),
        period_end=period_end.isoformat(),
        bulan=bulan_nama,
        tahun=tahun_val,
        semester=semester_full,
        semester_key=semester_key,
        tahun_ajaran=tahun_ajaran_str,
        rekap_hadir=hadir_count,
        rekap_izin=izin_count,
        rekap_alfa=alfa_count,
        rekap_sakit=sakit_count,
        rekap_total=total_rekap,
        rekap_absensi=rekap_summary,
    )


@router.get("/attendance-details", response_model=AttendanceDetailsResponse)
async def get_attendance_details(
    category: str = Query("hadir", description="Kategori absensi: hadir, izin, alfa, sakit"),
    period: str = Query("monthly", description="Periode filter: daily, weekly, monthly, yearly"),
    date_param: Optional[str] = Query(None, alias="date", description="Tanggal spesifik (YYYY-MM-DD)"),
    month: Optional[int] = Query(None, ge=1, le=12, description="Filter bulan (1-12)"),
    year: Optional[int] = Query(None, ge=1990, le=2100, description="Filter tahun (YYYY)"),
    semester: Optional[str] = Query(None, description="Filter semester: ganjil atau genap"),
    tahun_ajaran: Optional[str] = Query(None, description="Opsional tahun ajaran (contoh: 2025/2026)"),
    academic_year: Optional[str] = Query(None, description="Alias tahun_ajaran"),
    limit: int = Query(200, ge=1, le=500, description="Maksimum jumlah rincian data"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Ambil rincian data absensi per kategori (Hadir, Izin, Alfa, Sakit) dengan filter waktu dinamis
    lengkap dengan info Tanggal, Bulan, Tahun, dan Semester.
    """
    cat_raw = (category or "").strip().lower()
    if cat_raw not in CATEGORY_ALIASES:
        raise HTTPException(
            status_code=400,
            detail="Parameter category tidak valid. Gunakan: hadir, izin, alfa, atau sakit.",
        )
    cat_key, cat_label, status_list = CATEGORY_ALIASES[cat_raw]

    today = date.today()
    resolved = resolve_dynamic_period_and_filters(
        period=period,
        date_param=date_param,
        month=month,
        year=year,
        semester=semester,
        academic_year=tahun_ajaran or academic_year,
        reference_today=today,
    )
    period_key = resolved["period_key"]
    period_label = resolved["period_label"]
    period_start = resolved["period_start"]
    period_end = resolved["period_end"]
    bulan_header = resolved["bulan_label"]
    tahun_header = resolved["tahun_val"]
    semester_header = resolved["semester_full"]
    semester_key = resolved["semester_key"]
    tahun_ajaran_str = resolved["tahun_ajaran"]
    filter_empty = resolved["filter_empty"]
    scoped_santri_ids = await _resolve_scoped_santri_ids(payload, db)

    filters = [
        AbsensiSantri.tanggal >= period_start,
        AbsensiSantri.tanggal <= period_end,
        AbsensiSantri.status.in_(status_list),
        Santri.is_active == True,
    ]
    if filter_empty:
        filters.append(AbsensiSantri.id == -1)
    if scoped_santri_ids is not None:
        if not scoped_santri_ids:
            filters.append(AbsensiSantri.santri_id == -1)
        else:
            filters.append(AbsensiSantri.santri_id.in_(scoped_santri_ids))

    total = (await db.execute(
        select(func.count(AbsensiSantri.id))
        .select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*filters)
    )).scalar() or 0

    unique_santri = (await db.execute(
        select(func.count(func.distinct(AbsensiSantri.santri_id)))
        .select_from(AbsensiSantri)
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*filters)
    )).scalar() or 0

    rows = (await db.execute(
        select(AbsensiSantri)
        .options(
            joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
            joinedload(AbsensiSantri.kamera),
        )
        .join(Santri, AbsensiSantri.santri_id == Santri.id)
        .where(*filters)
        .order_by(
            AbsensiSantri.tanggal.desc(),
            AbsensiSantri.waktu_masuk.desc().nulls_last(),
            AbsensiSantri.id.desc(),
        )
        .limit(limit)
    )).scalars().all()

    items: List[AttendanceDetailItem] = []
    for r in rows:
        tgl = r.tanggal
        bulan_nama = BULAN_INDONESIA.get(tgl.month, str(tgl.month))
        hari_nama = HARI_INDONESIA.get(tgl.weekday(), "-")
        sem_full, sem_nama, tahun_ajaran = resolve_semester(tgl)
        tgl_formatted = f"{tgl.day:02d} {bulan_nama} {tgl.year}"

        raw_status = r.status.value if hasattr(r.status, "value") else str(r.status)
        if raw_status == "hadir":
            status_label = "Hadir Tepat Waktu"
        elif raw_status == "terlambat":
            status_label = "Hadir (Terlambat)"
        elif raw_status == "izin":
            status_label = "Izin"
        elif raw_status == "sakit":
            status_label = "Sakit"
        elif raw_status == "tidak_hadir":
            status_label = "Alfa / Tanpa Keterangan"
        else:
            status_label = raw_status.upper()

        lokasi = r.lokasi_kamera or (r.kamera.lokasi if r.kamera else None)

        items.append(
            AttendanceDetailItem(
                id=r.id,
                santri_id=r.santri_id,
                santri_nama=r.santri.nama_lengkap if r.santri else f"Santri #{r.santri_id}",
                santri_nis=r.santri.nis if r.santri else "-",
                kelas_nama=(r.santri.kelas.nama_kelas if (r.santri and r.santri.kelas) else "-"),
                status=raw_status,
                status_label=status_label,
                kategori=cat_key,
                tanggal=tgl.isoformat(),
                tanggal_formatted=tgl_formatted,
                hari=hari_nama,
                bulan=bulan_nama,
                bulan_angka=tgl.month,
                tahun=tgl.year,
                semester=sem_full,
                semester_nama=sem_nama,
                tahun_ajaran=tahun_ajaran,
                waktu_masuk=r.waktu_masuk.strftime("%H:%M") if r.waktu_masuk else None,
                waktu_keluar=r.waktu_keluar.strftime("%H:%M") if r.waktu_keluar else None,
                lokasi_kamera=lokasi,
                catatan=r.catatan,
            )
        )

    return AttendanceDetailsResponse(
        success=True,
        category=cat_key,
        category_label=cat_label,
        period=period_key,
        period_label=period_label,
        start_date=period_start.isoformat(),
        end_date=period_end.isoformat(),
        bulan=bulan_header,
        tahun=tahun_header,
        semester=semester_header,
        semester_key=semester_key,
        tahun_ajaran=tahun_ajaran_str,
        total=int(total),
        unique_santri=int(unique_santri),
        data=items,
    )


def _normalize_target_role(role_param: Optional[str]) -> str:
    raw = (role_param or "santri").strip().lower()
    if raw in ("santri", "siswa"):
        return "santri"
    if raw in ("guru", "dewan_guru", "ustadz", "asatidz"):
        return "guru"
    raise HTTPException(
        status_code=400,
        detail="Parameter role tidak valid. Gunakan: santri atau guru.",
    )


@router.get("/recent-activities", response_model=RecentActivitiesResponse)
@router.get("/aktivitas-terkini", response_model=RecentActivitiesResponse)
async def get_recent_activities(
    role: str = Query("santri", description="Target aktivitas: santri atau guru"),
    date_param: Optional[str] = Query(None, alias="date", description="Tanggal YYYY-MM-DD (default: hari ini)"),
    limit: int = Query(10, ge=1, le=50, description="Jumlah data maksimal"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Ambil aktivitas presensi terkini HANYA untuk hari ini secara default (`date=today`).
    Mendukung filter `role=santri` atau `role=guru` agar seragam antara Web dan Mobile.
    """
    target_role = _normalize_target_role(role)
    target_date = _parse_optional_iso_date(date_param) or date.today()
    caller_role = (payload.get("role") or "").lower()
    caller_id = int(payload["sub"])

    if target_role == "santri":
        filters = [
            AbsensiSantri.tanggal == target_date,
            Santri.is_active == True,
        ]
        if caller_role in ("wali", "wali_santri", "santri", "santri_putra", "santri_putri"):
            scoped_ids = await _resolve_scoped_santri_ids(payload, db)
            if not scoped_ids:
                return RecentActivitiesResponse(
                    success=True,
                    role="santri",
                    date=target_date.isoformat(),
                    total=0,
                    data=[],
                )
            filters.append(AbsensiSantri.santri_id.in_(scoped_ids))
        elif caller_role in ("guru", "dewan_guru"):
            guru_obj = (await db.execute(select(Guru).where(Guru.user_id == caller_id))).scalar_one_or_none()
            if not guru_obj:
                return RecentActivitiesResponse(
                    success=True,
                    role="santri",
                    date=target_date.isoformat(),
                    total=0,
                    data=[],
                )
            guru_kelas_ids = (
                await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == guru_obj.id))
            ).scalars().all()
            if not guru_kelas_ids:
                return RecentActivitiesResponse(
                    success=True,
                    role="santri",
                    date=target_date.isoformat(),
                    total=0,
                    data=[],
                )
            filters.append(AbsensiSantri.kelas_id.in_(guru_kelas_ids))

        total_count = (
            await db.execute(
                select(func.count(AbsensiSantri.id))
                .select_from(AbsensiSantri)
                .join(Santri, AbsensiSantri.santri_id == Santri.id)
                .where(*filters)
            )
        ).scalar() or 0

        rows = (
            await db.execute(
                select(AbsensiSantri)
                .options(
                    joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
                    joinedload(AbsensiSantri.kamera),
                )
                .join(Santri, AbsensiSantri.santri_id == Santri.id)
                .where(*filters)
                .order_by(
                    AbsensiSantri.waktu_masuk.desc().nulls_last(),
                    AbsensiSantri.created_at.desc(),
                    AbsensiSantri.id.desc(),
                )
                .limit(limit)
            )
        ).scalars().all()

        items: List[RecentActivityItem] = []
        for r in rows:
            raw_status = r.status.value if hasattr(r.status, "value") else str(r.status)
            santri_obj = r.santri
            nama = santri_obj.nama_lengkap if santri_obj else f"Santri #{r.santri_id}"
            nis = santri_obj.nis if santri_obj else "-"
            kelas_nama = santri_obj.kelas.nama_kelas if (santri_obj and santri_obj.kelas) else "-"
            is_ai = r.similarity_score is not None or r.kamera_id is not None
            metode = "AI CCTV" if is_ai else "Input Manual"
            lokasi = r.lokasi_kamera or (r.kamera.lokasi if r.kamera else None) or (
                "Kamera Gerbang" if is_ai else "Input Manual"
            )
            items.append(
                RecentActivityItem(
                    id=r.id,
                    role="santri",
                    entity_id=r.santri_id,
                    santri_id=r.santri_id,
                    nama=nama,
                    santri_nama=nama,
                    santri_nis=nis,
                    kelas_nama=kelas_nama,
                    sub_info=f"{nis} • {kelas_nama} • {lokasi}",
                    tanggal=r.tanggal.isoformat(),
                    waktu=r.waktu_masuk or r.created_at,
                    waktu_masuk=r.waktu_masuk,
                    waktu_keluar=r.waktu_keluar,
                    status=raw_status,
                    status_label=_format_status_label(raw_status),
                    confidence_score=r.confidence_score,
                    similarity_score=r.similarity_score,
                    lokasi_kamera=lokasi,
                    metode=metode,
                    catatan=r.catatan,
                )
            )

        return RecentActivitiesResponse(
            success=True,
            role="santri",
            date=target_date.isoformat(),
            total=int(total_count),
            data=items,
        )

    # target_role == "guru"
    if caller_role in ("wali", "wali_santri", "santri", "santri_putra", "santri_putri"):
        return RecentActivitiesResponse(
            success=True,
            role="guru",
            date=target_date.isoformat(),
            total=0,
            data=[],
        )

    guru_filters = [
        AbsensiGuru.tanggal == target_date,
        Guru.is_active == True,
    ]
    if caller_role in ("guru", "dewan_guru"):
        guru_obj = (await db.execute(select(Guru).where(Guru.user_id == caller_id))).scalar_one_or_none()
        if not guru_obj:
            return RecentActivitiesResponse(
                success=True,
                role="guru",
                date=target_date.isoformat(),
                total=0,
                data=[],
            )
        guru_filters.append(AbsensiGuru.guru_id == guru_obj.id)

    total_count = (
        await db.execute(
            select(func.count(AbsensiGuru.id))
            .select_from(AbsensiGuru)
            .join(Guru, AbsensiGuru.guru_id == Guru.id)
            .where(*guru_filters)
        )
    ).scalar() or 0

    rows = (
        await db.execute(
            select(AbsensiGuru)
            .options(joinedload(AbsensiGuru.guru))
            .join(Guru, AbsensiGuru.guru_id == Guru.id)
            .where(*guru_filters)
            .order_by(AbsensiGuru.waktu.desc(), AbsensiGuru.created_at.desc(), AbsensiGuru.id.desc())
            .limit(limit)
        )
    ).scalars().all()

    items: List[RecentActivityItem] = []
    for r in rows:
        raw_status = r.status.value if hasattr(r.status, "value") else str(r.status)
        g_obj = r.guru
        nama = g_obj.nama_lengkap if g_obj else f"Guru #{r.guru_id}"
        nip = g_obj.nip if (g_obj and g_obj.nip) else "-"
        bidang = g_obj.bidang_studi if (g_obj and g_obj.bidang_studi) else "Dewan Guru"
        has_gps = r.latitude is not None and r.longitude is not None
        is_manual_catatan = bool(r.catatan and ("manual" in r.catatan.lower() or "koreksi" in r.catatan.lower()))
        metode = "Input Manual" if is_manual_catatan and not r.foto_path else ("GPS Geofence" if has_gps else "Input Manual")
        lokasi = f"GPS Geofence ({r.latitude:.4f}, {r.longitude:.4f})" if (has_gps and metode == "GPS Geofence") else "Input Manual Admin"
        items.append(
            RecentActivityItem(
                id=r.id,
                role="guru",
                entity_id=r.guru_id,
                guru_id=r.guru_id,
                nama=nama,
                guru_nama=nama,
                nip=nip,
                bidang_studi=bidang,
                sub_info=f"{nip} • {bidang} • {metode}",
                tanggal=r.tanggal.isoformat(),
                waktu=r.waktu or r.created_at,
                waktu_masuk=r.waktu,
                status=raw_status,
                status_label=_format_status_label(raw_status),
                lokasi_kamera=lokasi,
                latitude=r.latitude,
                longitude=r.longitude,
                metode=metode,
                catatan=r.catatan,
            )
        )

    return RecentActivitiesResponse(
        success=True,
        role="guru",
        date=target_date.isoformat(),
        total=int(total_count),
        data=items,
    )


@router.get("/logs", response_model=dict)
async def get_attendance_logs(
    role: str = Query("santri", description="Target log presensi: santri atau guru"),
    period: Optional[str] = Query(None, description="Rentang waktu: today, this_week, this_month, this_year, all"),
    tanggal: Optional[date] = Query(None, description="Filter tanggal spesifik (YYYY-MM-DD)"),
    date_param: Optional[str] = Query(None, alias="date", description="Alias tanggal YYYY-MM-DD"),
    tanggal_mulai: Optional[date] = Query(None, description="Filter rentang awal"),
    tanggal_selesai: Optional[date] = Query(None, description="Filter rentang akhir"),
    kelas_id: Optional[int] = Query(None, description="Filter ID Kelas (Santri)"),
    santri_id: Optional[int] = Query(None, description="Filter ID Santri"),
    guru_id: Optional[int] = Query(None, description="Filter ID Guru"),
    status: Optional[str] = Query(None, description="Filter status kehadiran"),
    search: Optional[str] = Query(None, description="Pencarian nama, NIS/NIP, atau kelas"),
    page: int = Query(1, ge=1),
    per_page: int = Query(20, ge=1, le=200),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Endpoint terpadu log monitoring presensi Santri & Guru (`/api/v1/attendance/logs` & `/api/v1/dashboard/logs`).
    Mendukung filter rentang waktu (`today`, `this_week`, `this_month`, `this_year`, `all`) beserta tanggal spesifik.
    """
    target_role = _normalize_target_role(role)
    period_key, period_label, period_start, period_end = resolve_monitoring_period_bounds(period)
    effective_tanggal = tanggal or _parse_optional_iso_date(date_param)
    parsed_status = parse_attendance_status(status)
    search_clean = _clean_optional_str(search)

    caller_role = (payload.get("role") or "").lower()
    caller_id = int(payload["sub"])

    if target_role == "santri":
        stmt = (
            select(AbsensiSantri)
            .join(Santri, AbsensiSantri.santri_id == Santri.id)
            .outerjoin(Kelas, Santri.kelas_id == Kelas.id)
            .options(
                joinedload(AbsensiSantri.santri).joinedload(Santri.kelas),
                joinedload(AbsensiSantri.kamera),
            )
        )

        if caller_role in ("guru", "dewan_guru"):
            g = (await db.execute(select(Guru).where(Guru.user_id == caller_id))).scalar_one_or_none()
            if not g:
                return {"success": True, "role": "santri", "period": period_key, "period_label": period_label, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
            guru_kelas_ids = (await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == g.id))).scalars().all()
            if not guru_kelas_ids:
                return {"success": True, "role": "santri", "period": period_key, "period_label": period_label, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
            if kelas_id is not None:
                if kelas_id not in guru_kelas_ids:
                    raise HTTPException(status_code=403, detail="Anda hanya berhak melihat presensi kelas yang Anda ampu.")
                stmt = stmt.where(AbsensiSantri.kelas_id == kelas_id)
            else:
                stmt = stmt.where(AbsensiSantri.kelas_id.in_(guru_kelas_ids))
        elif caller_role in ("wali", "wali_santri", "santri", "santri_putra", "santri_putri"):
            scoped_ids = await _resolve_scoped_santri_ids(payload, db)
            if not scoped_ids:
                return {"success": True, "role": "santri", "period": period_key, "period_label": period_label, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
            stmt = stmt.where(AbsensiSantri.santri_id.in_(scoped_ids))
        elif caller_role == "admin":
            if kelas_id is not None:
                stmt = stmt.where(AbsensiSantri.kelas_id == kelas_id)
        else:
            raise HTTPException(status_code=403, detail="Akses ditolak untuk role ini")

        if period_start is not None and period_end is not None:
            stmt = stmt.where(AbsensiSantri.tanggal >= period_start, AbsensiSantri.tanggal <= period_end)
        if effective_tanggal:
            stmt = stmt.where(AbsensiSantri.tanggal == effective_tanggal)
        if tanggal_mulai:
            stmt = stmt.where(AbsensiSantri.tanggal >= tanggal_mulai)
        if tanggal_selesai:
            stmt = stmt.where(AbsensiSantri.tanggal <= tanggal_selesai)
        if santri_id is not None:
            stmt = stmt.where(AbsensiSantri.santri_id == santri_id)
        if parsed_status is not None:
            stmt = stmt.where(AbsensiSantri.status == parsed_status)
        if search_clean:
            pattern = f"%{search_clean}%"
            stmt = stmt.where(
                or_(
                    Santri.nama_lengkap.ilike(pattern),
                    Santri.nis.ilike(pattern),
                    Kelas.nama_kelas.ilike(pattern),
                )
            )

        total = (await db.execute(select(func.count()).select_from(stmt.subquery()))).scalar() or 0
        rows = (
            await db.execute(
                stmt.order_by(
                    AbsensiSantri.tanggal.desc(),
                    AbsensiSantri.waktu_masuk.desc().nulls_last(),
                    AbsensiSantri.id.desc(),
                )
                .offset((page - 1) * per_page)
                .limit(per_page)
            )
        ).scalars().all()

        data = []
        for a in rows:
            resp = AbsensiSantriResponse.model_validate(a)
            if a.santri:
                resp.santri_nama = a.santri.nama_lengkap
                resp.santri_nis = a.santri.nis
                if a.santri.kelas:
                    resp.kelas_nama = a.santri.kelas.nama_kelas
            if a.kamera and not resp.lokasi_kamera:
                resp.lokasi_kamera = a.kamera.lokasi
            data.append(resp)

        return {
            "success": True,
            "role": "santri",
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

    # target_role == "guru"
    if caller_role not in ("admin", "guru", "dewan_guru"):
        raise HTTPException(status_code=403, detail="Hanya Admin atau Guru yang dapat melihat log presensi guru.")

    stmt = (
        select(AbsensiGuru)
        .join(Guru, AbsensiGuru.guru_id == Guru.id)
        .options(joinedload(AbsensiGuru.guru))
    )
    if caller_role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == caller_id))).scalar_one_or_none()
        if not g:
            return {"success": True, "role": "guru", "period": period_key, "period_label": period_label, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        stmt = stmt.where(AbsensiGuru.guru_id == g.id)
    elif guru_id is not None:
        stmt = stmt.where(AbsensiGuru.guru_id == guru_id)

    if period_start is not None and period_end is not None:
        stmt = stmt.where(AbsensiGuru.tanggal >= period_start, AbsensiGuru.tanggal <= period_end)
    if effective_tanggal:
        stmt = stmt.where(AbsensiGuru.tanggal == effective_tanggal)
    if tanggal_mulai:
        stmt = stmt.where(AbsensiGuru.tanggal >= tanggal_mulai)
    if tanggal_selesai:
        stmt = stmt.where(AbsensiGuru.tanggal <= tanggal_selesai)
    if parsed_status is not None:
        stmt = stmt.where(AbsensiGuru.status == parsed_status)
    if search_clean:
        pattern = f"%{search_clean}%"
        stmt = stmt.where(
            or_(
                Guru.nama_lengkap.ilike(pattern),
                Guru.nip.ilike(pattern),
                Guru.bidang_studi.ilike(pattern),
            )
        )

    total = (await db.execute(select(func.count()).select_from(stmt.subquery()))).scalar() or 0
    rows = (
        await db.execute(
            stmt.order_by(AbsensiGuru.tanggal.desc(), AbsensiGuru.waktu.desc(), AbsensiGuru.id.desc())
            .offset((page - 1) * per_page)
            .limit(per_page)
        )
    ).scalars().all()

    data = []
    for a in rows:
        resp = AbsensiGuruResponse.model_validate(a)
        if a.guru:
            resp.guru_nama = a.guru.nama_lengkap
            resp.guru_nip = a.guru.nip
            resp.bidang_studi = a.guru.bidang_studi
        data.append(resp)

    return {
        "success": True,
        "role": "guru",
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
