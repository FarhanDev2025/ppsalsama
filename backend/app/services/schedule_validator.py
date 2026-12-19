"""
Pesantren AI System - Academic Schedule Validator
Validasi prasyarat akademik (Kelas, Guru, Mata Pelajaran, dan Jadwal Aktif WIB)
sebelum sistem presensi AI mencatat kehadiran santri.
"""
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Optional, List, Dict, Any
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from app.core.config import settings
from app.models.models import (
    Guru,
    HariEnum,
    Jadwal,
    Kelas,
    MataPelajaran,
    Santri,
    StatusKehadiran,
)

HARI_BY_WEEKDAY: Dict[int, HariEnum] = {
    0: HariEnum.SENIN,
    1: HariEnum.SELASA,
    2: HariEnum.RABU,
    3: HariEnum.KAMIS,
    4: HariEnum.JUMAT,
    5: HariEnum.SABTU,
    6: HariEnum.MINGGU,
}


def get_wib_now() -> datetime:
    """Return naive current local datetime in configured Asia/Jakarta (WIB) timezone."""
    tz_name = getattr(settings, "TIMEZONE", "Asia/Jakarta") or "Asia/Jakarta"
    try:
        tz = ZoneInfo(tz_name)
    except Exception:
        tz = timezone(timedelta(hours=7))
    return datetime.now(tz).replace(tzinfo=None)


@dataclass
class ScheduleCheckResult:
    allowed: bool
    code: str
    reason: str
    jadwal: Optional[Jadwal] = None
    attendance_status: StatusKehadiran = StatusKehadiran.HADIR


def _match_jadwal_for_timestamp(
    schedules: List[Jadwal],
    now_wib: datetime,
    early_minutes: int,
) -> Optional[Jadwal]:
    """Find the best matching Jadwal within [jam_mulai - early_minutes, jam_selesai]."""
    today_date = now_wib.date()
    candidates: List[tuple[int, float, Jadwal]] = []
    for j in schedules:
        start_dt = datetime.combine(today_date, j.jam_mulai)
        end_dt = datetime.combine(today_date, j.jam_selesai)
        if end_dt <= start_dt:
            continue
        open_dt = start_dt - timedelta(minutes=max(0, early_minutes))
        if open_dt <= now_wib <= end_dt:
            # Prefer a session that has already started (0) over one in its early check-in window (1)
            started_rank = 0 if now_wib >= start_dt else 1
            distance_sec = abs((now_wib - start_dt).total_seconds())
            candidates.append((started_rank, distance_sec, j))
    if not candidates:
        return None
    candidates.sort(key=lambda item: (item[0], item[1], item[2].id))
    return candidates[0][2]


async def validate_santri_attendance_prerequisites(
    db: AsyncSession,
    santri: Santri,
    now_wib: Optional[datetime] = None,
) -> ScheduleCheckResult:
    """
    Validate sequential academic prerequisites before creating AbsensiSantri:
    1. Santri active & assigned to an active Kelas.
    2. Active Jadwal exists for that Kelas on current WIB day & [jam_mulai - toleransi, jam_selesai].
    3. Valid active Guru pengampu & MataPelajaran attached to that Jadwal.
    """
    ref_now = now_wib or get_wib_now()

    if not santri.is_active:
        return ScheduleCheckResult(
            allowed=False,
            code="SANTRI_INACTIVE",
            reason="Status santri sedang nonaktif",
        )

    if not santri.kelas_id or not santri.kelas:
        return ScheduleCheckResult(
            allowed=False,
            code="NO_CLASS",
            reason="Santri belum terdaftar di kelas",
        )

    if not santri.kelas.is_active:
        return ScheduleCheckResult(
            allowed=False,
            code="CLASS_INACTIVE",
            reason=f"Kelas '{santri.kelas.nama_kelas}' sedang nonaktif",
        )

    today_hari = HARI_BY_WEEKDAY[ref_now.date().weekday()]
    early_mins = max(0, int(getattr(settings, "SCHEDULE_EARLY_TOLERANCE_MINUTES", 15)))
    late_grace_mins = max(0, int(getattr(settings, "SCHEDULE_LATE_GRACE_MINUTES", 15)))

    stmt = (
        select(Jadwal)
        .options(
            joinedload(Jadwal.guru),
            joinedload(Jadwal.mata_pelajaran),
            joinedload(Jadwal.kelas),
        )
        .where(
            Jadwal.kelas_id == santri.kelas_id,
            Jadwal.hari == today_hari,
            Jadwal.is_active == True,
        )
        .order_by(Jadwal.jam_mulai.asc())
    )
    day_schedules = list((await db.execute(stmt)).scalars().all())
    matched = _match_jadwal_for_timestamp(day_schedules, ref_now, early_mins)

    if matched is None:
        return ScheduleCheckResult(
            allowed=False,
            code="NO_ACTIVE_SCHEDULE",
            reason="Tidak ada jadwal pembelajaran aktif saat ini",
        )

    guru_ok = matched.guru is not None and bool(matched.guru.is_active)
    mapel_ok = matched.mata_pelajaran is not None and bool(matched.mata_pelajaran.is_active)
    if not guru_ok or not mapel_ok:
        return ScheduleCheckResult(
            allowed=False,
            code="INVALID_TEACHER_OR_SUBJECT",
            reason="Guru pengampu / mata pelajaran belum ditetapkan",
            jadwal=matched,
        )

    late_deadline = datetime.combine(ref_now.date(), matched.jam_mulai) + timedelta(minutes=late_grace_mins)
    att_status = StatusKehadiran.TERLAMBAT if ref_now > late_deadline else StatusKehadiran.HADIR

    return ScheduleCheckResult(
        allowed=True,
        code="OK",
        reason="Jadwal pembelajaran aktif tervalidasi",
        jadwal=matched,
        attendance_status=att_status,
    )


async def get_active_schedules_snapshot(
    db: AsyncSession,
    now_wib: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Return summary of currently active learning schedules across all classes in WIB."""
    ref_now = now_wib or get_wib_now()
    today_date = ref_now.date()
    today_hari = HARI_BY_WEEKDAY[today_date.weekday()]
    early_mins = max(0, int(getattr(settings, "SCHEDULE_EARLY_TOLERANCE_MINUTES", 15)))

    stmt = (
        select(Jadwal)
        .options(
            joinedload(Jadwal.guru),
            joinedload(Jadwal.mata_pelajaran),
            joinedload(Jadwal.kelas),
        )
        .where(
            Jadwal.hari == today_hari,
            Jadwal.is_active == True,
        )
        .order_by(Jadwal.jam_mulai.asc())
    )
    rows = list((await db.execute(stmt)).scalars().all())

    active_items: List[Dict[str, Any]] = []
    for j in rows:
        if not (j.kelas and j.kelas.is_active and j.guru and j.guru.is_active and j.mata_pelajaran and j.mata_pelajaran.is_active):
            continue
        start_dt = datetime.combine(today_date, j.jam_mulai)
        end_dt = datetime.combine(today_date, j.jam_selesai)
        if end_dt <= start_dt:
            continue
        open_dt = start_dt - timedelta(minutes=early_mins)
        if open_dt <= ref_now <= end_dt:
            active_items.append({
                "jadwal_id": j.id,
                "kelas_id": j.kelas_id,
                "kelas_nama": j.kelas.nama_kelas,
                "guru_id": j.guru_id,
                "guru_nama": j.guru.nama_lengkap,
                "mata_pelajaran_id": j.mata_pelajaran_id,
                "mata_pelajaran_nama": j.mata_pelajaran.nama,
                "hari": j.hari.value if hasattr(j.hari, "value") else str(j.hari),
                "jam_mulai": j.jam_mulai.strftime("%H:%M"),
                "jam_selesai": j.jam_selesai.strftime("%H:%M"),
                "ruangan": j.ruangan,
                "is_early_window": ref_now < start_dt,
            })

    return {
        "strict_schedule_attendance": bool(getattr(settings, "STRICT_SCHEDULE_ATTENDANCE", True)),
        "early_tolerance_minutes": early_mins,
        "late_grace_minutes": max(0, int(getattr(settings, "SCHEDULE_LATE_GRACE_MINUTES", 15))),
        "wib_now": ref_now.strftime("%Y-%m-%d %H:%M:%S"),
        "hari": today_hari.value,
        "active_schedules_count": len(active_items),
        "active_schedules": active_items,
    }
