"""
Pesantren AI System - Laporan & Reports Endpoints
Unified period-aware attendance reporting and CSV / PDF export.
"""
from __future__ import annotations

import calendar
import csv
import io
from collections import OrderedDict
from datetime import date, datetime, timedelta, timezone
from typing import Any, Dict, List, Optional, Sequence, Tuple

from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import Response
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from app.api.v1.endpoints.dashboard import (
    BULAN_INDONESIA,
    HARI_INDONESIA,
    _clean_optional_str,
    _normalize_semester_key,
    _parse_academic_year,
    _parse_optional_iso_date,
    resolve_semester,
)
from app.core.database import get_db
from app.core.security import allow_admin_guru, allow_all
from app.models.models import (
    AbsensiGuru,
    AbsensiSantri,
    Guru,
    Jadwal,
    Kelas,
    Santri,
    StatusKehadiran,
    Wali,
)
from app.schemas.schemas import LaporanRequest, LaporanResponse
from app.services.report_pdf import build_attendance_report_pdf

router = APIRouter()

WEEKDAY_ENUM_KEYS = {
    0: "senin",
    1: "selasa",
    2: "rabu",
    3: "kamis",
    4: "jumat",
    5: "sabtu",
    6: "minggu",
}

REPORT_PERIOD_ALIASES = {
    "harian": ("harian", "Harian"),
    "daily": ("harian", "Harian"),
    "today": ("harian", "Harian"),
    "hari_ini": ("harian", "Harian"),
    "rekap_harian": ("harian", "Harian"),
    "mingguan": ("mingguan", "Mingguan"),
    "weekly": ("mingguan", "Mingguan"),
    "week": ("mingguan", "Mingguan"),
    "minggu_ini": ("mingguan", "Mingguan"),
    "rekap_mingguan": ("mingguan", "Mingguan"),
    "bulanan": ("bulanan", "Bulanan"),
    "monthly": ("bulanan", "Bulanan"),
    "month": ("bulanan", "Bulanan"),
    "bulan_ini": ("bulanan", "Bulanan"),
    "rekap_bulanan": ("bulanan", "Bulanan"),
    "semester": ("semester", "Semester"),
    "rekap_semester": ("semester", "Semester"),
    "tahunan": ("tahunan", "Tahunan"),
    "yearly": ("tahunan", "Tahunan"),
    "year": ("tahunan", "Tahunan"),
    "custom": ("custom", "Rentang Kustom"),
    "kustom": ("custom", "Rentang Kustom"),
}


def _resolve_entity_role(role: Optional[str], tipe: Optional[str] = None) -> str:
    raw = (_clean_optional_str(role) or _clean_optional_str(tipe) or "santri").lower()
    if raw in ("guru", "presensi_guru", "asatidz"):
        return "guru"
    if raw in ("santri", "presensi_santri", "rekap_harian", "rekap_bulanan", "rekap_mingguan", "rekap_semester"):
        return "santri"
    raise HTTPException(
        status_code=400,
        detail="Parameter role/tipe tidak valid. Gunakan: santri atau guru.",
    )


def _resolve_export_format(fmt: Optional[str]) -> str:
    raw = (_clean_optional_str(fmt) or "csv").lower()
    if raw in ("csv", "pdf"):
        return raw
    raise HTTPException(
        status_code=400,
        detail="Format ekspor tidak valid. Gunakan: csv atau pdf.",
    )


def _resolve_report_period(
    *,
    period: Optional[str] = None,
    filter_tipe: Optional[str] = None,
    date_param: Optional[str] = None,
    month: Optional[int] = None,
    year: Optional[int] = None,
    semester_type: Optional[str] = None,
    academic_year: Optional[str] = None,
    tanggal_mulai: Optional[date] = None,
    tanggal_selesai: Optional[date] = None,
    reference_today: Optional[date] = None,
) -> Dict[str, Any]:
    """Resolve report period & filter query parameters into concrete date bounds and Indonesian metadata."""
    today = reference_today or date.today()
    raw_period_input = _clean_optional_str(period) or _clean_optional_str(filter_tipe) or "bulanan"
    raw_period_key = raw_period_input.lower()
    if raw_period_key not in REPORT_PERIOD_ALIASES:
        raise HTTPException(
            status_code=400,
            detail="Parameter period tidak valid. Gunakan: harian, mingguan, bulanan, semester, tahunan, atau custom.",
        )

    period_key, period_label = REPORT_PERIOD_ALIASES[raw_period_key]
    parsed_date = _parse_optional_iso_date(date_param)
    sem_key = _normalize_semester_key(semester_type)
    ay_start, ay_end = _parse_academic_year(academic_year)

    if tanggal_mulai and tanggal_selesai and tanggal_mulai > tanggal_selesai:
        raise HTTPException(status_code=400, detail="Tanggal mulai harus sebelum tanggal selesai")

    filter_empty = False

    if period_key == "harian":
        if parsed_date is not None:
            anchor = parsed_date
        elif tanggal_mulai is not None:
            anchor = tanggal_mulai
        elif month is not None or year is not None:
            target_y = year or (ay_start if (ay_start and (month or today.month) >= 7) else ay_end) or today.year
            target_m = month or today.month
            target_d = min(today.day, calendar.monthrange(target_y, target_m)[1])
            anchor = date(target_y, target_m, target_d)
        else:
            anchor = today

        period_start = anchor
        period_end = anchor
        hari_label = HARI_INDONESIA.get(anchor.weekday(), "")
        bulan_label = BULAN_INDONESIA.get(anchor.month, str(anchor.month))
        tahun_val = anchor.year
        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(anchor)
        sem_out_key = sem_nama.lower()

        if sem_key is not None and sem_key != sem_out_key:
            filter_empty = True
        if month is not None and anchor.month != month:
            filter_empty = True
        if year is not None and anchor.year != year:
            filter_empty = True

    elif period_key == "mingguan":
        if parsed_date is not None:
            anchor = parsed_date
            period_start = anchor - timedelta(days=anchor.weekday())
            period_end = period_start + timedelta(days=6)
        elif tanggal_mulai is not None and tanggal_selesai is not None:
            period_start = tanggal_mulai
            period_end = tanggal_selesai
            anchor = tanggal_selesai
        else:
            if year is not None and month is not None:
                ref_d = min(today.day if (today.year == year and today.month == month) else 15, calendar.monthrange(year, month)[1])
                anchor = date(year, month, ref_d)
            elif year is not None:
                anchor = date(year, today.month if year == today.year else 1, today.day if year == today.year else 5)
            else:
                anchor = today
            period_start = anchor - timedelta(days=anchor.weekday())
            period_end = period_start + timedelta(days=6)

        hari_label = f"{HARI_INDONESIA.get(period_start.weekday(), '')} - {HARI_INDONESIA.get(period_end.weekday(), '')}"
        if period_start.month == period_end.month:
            bulan_label = BULAN_INDONESIA.get(period_end.month, str(period_end.month))
        else:
            bulan_label = f"{BULAN_INDONESIA.get(period_start.month)} - {BULAN_INDONESIA.get(period_end.month)}"
        tahun_val = period_end.year
        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(period_end)
        sem_out_key = sem_nama.lower()

        if sem_key is not None and sem_key != sem_out_key and period_start.month != (7 if sem_key == "ganjil" else 1):
            filter_empty = True

    elif period_key == "bulanan":
        if month is not None:
            target_y = year or (ay_start if (ay_start and month >= 7) else ay_end) or (parsed_date.year if parsed_date else today.year)
            period_start = date(target_y, month, 1)
            period_end = date(target_y, month, calendar.monthrange(target_y, month)[1])
        elif parsed_date is not None:
            period_start = parsed_date.replace(day=1)
            period_end = date(
                parsed_date.year,
                parsed_date.month,
                calendar.monthrange(parsed_date.year, parsed_date.month)[1],
            )
        elif tanggal_mulai is not None and tanggal_selesai is not None:
            period_start = tanggal_mulai
            period_end = tanggal_selesai
        else:
            target_y = year or today.year
            target_m = today.month
            period_start = date(target_y, target_m, 1)
            period_end = date(target_y, target_m, calendar.monthrange(target_y, target_m)[1])

        hari_label = "-"
        bulan_label = BULAN_INDONESIA.get(period_end.month, str(period_end.month))
        tahun_val = period_end.year
        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(period_start)
        sem_out_key = sem_nama.lower()
        if sem_key is not None and sem_key != sem_out_key:
            filter_empty = True

    elif period_key == "semester":
        inferred_sem = sem_key
        if inferred_sem is None:
            ref_m = month or (parsed_date.month if parsed_date else today.month)
            inferred_sem = "ganjil" if ref_m >= 7 else "genap"

        if year is not None:
            target_y = year
        elif ay_start is not None and ay_end is not None:
            target_y = ay_start if inferred_sem == "ganjil" else ay_end
        elif parsed_date is not None:
            target_y = parsed_date.year
        else:
            target_y = today.year

        tahun_val = target_y
        sem_out_key = inferred_sem
        hari_label = "-"
        if inferred_sem == "ganjil":
            period_start = date(target_y, 7, 1)
            period_end = date(target_y, 12, 31)
            bulan_label = "Juli - Desember"
            tahun_ajaran_str = f"{target_y}/{target_y + 1}"
            sem_full = f"Semester Ganjil ({tahun_ajaran_str})"
            period_label = "Semester Ganjil"
        else:
            period_start = date(target_y, 1, 1)
            period_end = date(target_y, 6, 30)
            bulan_label = "Januari - Juni"
            tahun_ajaran_str = f"{target_y - 1}/{target_y}"
            sem_full = f"Semester Genap ({tahun_ajaran_str})"
            period_label = "Semester Genap"

    elif period_key == "tahunan":
        target_y = year or (parsed_date.year if parsed_date else today.year)
        period_start = date(target_y, 1, 1)
        period_end = date(target_y, 12, 31)
        hari_label = "-"
        bulan_label = "Januari - Desember"
        tahun_val = target_y
        tahun_ajaran_str = f"{target_y - 1}/{target_y} & {target_y}/{target_y + 1}"
        sem_full = f"Tahun {target_y} (Genap & Ganjil)"
        sem_out_key = "all"

    else:  # custom
        period_start = tanggal_mulai or parsed_date or today.replace(day=1)
        period_end = tanggal_selesai or parsed_date or today
        hari_label = HARI_INDONESIA.get(period_start.weekday(), "-") if period_start == period_end else "-"
        if period_start.month == period_end.month and period_start.year == period_end.year:
            bulan_label = BULAN_INDONESIA.get(period_end.month, str(period_end.month))
        else:
            bulan_label = f"{BULAN_INDONESIA.get(period_start.month)} - {BULAN_INDONESIA.get(period_end.month)}"
        tahun_val = period_end.year
        sem_full, sem_nama, tahun_ajaran_str = resolve_semester(period_end)
        sem_out_key = sem_nama.lower()

    if tanggal_mulai and tanggal_selesai and period_key not in ("harian", "mingguan", "bulanan", "semester", "tahunan"):
        if period_start > period_end:
            raise HTTPException(400, "Tanggal mulai harus sebelum tanggal selesai")

    return {
        "period": period_key,
        "period_label": period_label,
        "period_start": period_start,
        "period_end": period_end,
        "hari_label": hari_label,
        "bulan_label": bulan_label,
        "tahun_val": tahun_val,
        "semester_full": sem_full,
        "semester_key": sem_out_key,
        "tahun_ajaran": tahun_ajaran_str,
        "filter_empty": filter_empty,
    }


async def _load_jadwal_maps(
    db: AsyncSession,
) -> Tuple[Dict[Tuple[int, str], List[str]], Dict[int, List[str]], Dict[int, List[str]]]:
    """Preload active schedule mappings: (kelas_id, hari)->[guru], kelas_id->[guru], guru_id->[kelas]."""
    guru_by_kelas_day: Dict[Tuple[int, str], List[str]] = {}
    guru_by_kelas: Dict[int, List[str]] = {}
    kelas_by_guru: Dict[int, List[str]] = {}

    q = (
        select(Jadwal)
        .options(joinedload(Jadwal.guru), joinedload(Jadwal.kelas))
        .where(Jadwal.is_active == True)
        .order_by(Jadwal.id.asc())
    )
    rows = (await db.execute(q)).scalars().unique().all()

    for j in rows:
        hari_raw = j.hari.value if hasattr(j.hari, "value") else str(j.hari)
        hari_key = hari_raw.strip().lower()
        guru_name = j.guru.nama_lengkap if j.guru else None
        kelas_name = j.kelas.nama_kelas if j.kelas else None

        if j.kelas_id and guru_name:
            day_list = guru_by_kelas_day.setdefault((j.kelas_id, hari_key), [])
            if guru_name not in day_list:
                day_list.append(guru_name)

            cls_list = guru_by_kelas.setdefault(j.kelas_id, [])
            if guru_name not in cls_list:
                cls_list.append(guru_name)

        if j.guru_id and kelas_name:
            k_list = kelas_by_guru.setdefault(j.guru_id, [])
            if kelas_name not in k_list:
                k_list.append(kelas_name)

    return guru_by_kelas_day, guru_by_kelas, kelas_by_guru


def _format_status_bucket(status_val: Any) -> str:
    raw = (status_val.value if hasattr(status_val, "value") else str(status_val)).strip().lower()
    if raw in ("hadir", "terlambat"):
        return "hadir"
    if raw == "izin":
        return "izin"
    if raw == "sakit":
        return "sakit"
    return "alfa"


def _format_status_display(status_val: Any) -> str:
    raw = (status_val.value if hasattr(status_val, "value") else str(status_val)).strip().upper()
    if raw == "TIDAK_HADIR":
        return "ALFA"
    return raw or "-"


def _resolve_guru_for_santri(
    kelas_id: Optional[int],
    tgl: date,
    guru_by_kelas_day: Dict[Tuple[int, str], List[str]],
    guru_by_kelas: Dict[int, List[str]],
    prefer_day_match: bool = True,
) -> str:
    if not kelas_id:
        return "-"
    if prefer_day_match:
        day_key = WEEKDAY_ENUM_KEYS.get(tgl.weekday(), "")
        day_teachers = guru_by_kelas_day.get((kelas_id, day_key))
        if day_teachers:
            return ", ".join(day_teachers)
    all_teachers = guru_by_kelas.get(kelas_id)
    if all_teachers:
        return ", ".join(all_teachers)
    return "-"


def _santri_keterangan(r: AbsensiSantri) -> str:
    if r.catatan:
        return r.catatan
    if r.similarity_score:
        return f"Deteksi ArcFace AI ({round(r.similarity_score * 100, 1)}%)"
    if r.lokasi_kamera or r.kamera_id:
        return f"Kamera: {r.lokasi_kamera or 'CCTV Utama'}"
    return "-"


async def _build_report_payload(
    *,
    db: AsyncSession,
    resolved: Dict[str, Any],
    role: str,
    kelas_id: Optional[int] = None,
    search: Optional[str] = None,
    payload: Optional[dict] = None,
) -> Dict[str, Any]:
    """Query records and produce aligned summary stats, columns, rows, and metadata."""
    caller_role = (payload.get("role") or "").lower() if payload else ""
    child_ids: List[int] = []
    if caller_role in ("wali", "wali_santri"):
        # Privasi Ketat Wali: Kunci role selalu santri, abaikan filter kelas umum
        role = "santri"
        kelas_id = None
        user_id = int(payload["sub"]) if payload and payload.get("sub") else None
        if user_id:
            wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
            child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if not child_ids:
            resolved["filter_empty"] = True

    p_key: str = resolved["period"]
    p_start: date = resolved["period_start"]
    p_end: date = resolved["period_end"]
    filter_empty: bool = resolved["filter_empty"]

    nama_kelas = "Semua Kelas"
    kelas_lookup: Dict[int, str] = {}
    all_kelas = (await db.execute(select(Kelas))).scalars().all()
    for k in all_kelas:
        kelas_lookup[k.id] = k.nama_kelas
        if kelas_id and k.id == kelas_id:
            nama_kelas = k.nama_kelas
    if caller_role in ("wali", "wali_santri"):
        nama_kelas = "Santri Binaan / Anak Asuh"

    guru_by_kelas_day, guru_by_kelas, kelas_by_guru = await _load_jadwal_maps(db)
    kw = (_clean_optional_str(search) or "").lower()

    now_wib = datetime.now()
    tanggal_cetak = now_wib.strftime("%d-%m-%Y %H:%M:%S WIB")

    hadir_tepat = 0
    terlambat_cnt = 0
    izin_cnt = 0
    sakit_cnt = 0
    alfa_cnt = 0
    ai_scores: List[float] = []
    unique_ids: set[int] = set()

    columns: List[str] = []
    rows: List[List[Any]] = []
    preview_rows: List[Dict[str, Any]] = []

    if role == "santri":
        records: List[AbsensiSantri] = []
        if not filter_empty:
            q = (
                select(AbsensiSantri)
                .options(joinedload(AbsensiSantri.santri).joinedload(Santri.kelas))
                .where(
                    AbsensiSantri.tanggal >= p_start,
                    AbsensiSantri.tanggal <= p_end,
                )
                .order_by(AbsensiSantri.tanggal.asc(), AbsensiSantri.waktu_masuk.asc().nullslast(), AbsensiSantri.id.asc())
            )
            if caller_role in ("wali", "wali_santri"):
                q = q.where(AbsensiSantri.santri_id.in_(child_ids))
            elif kelas_id:
                q = q.where(AbsensiSantri.kelas_id == kelas_id)
            records = list((await db.execute(q)).scalars().unique().all())

        # Optional keyword filter
        if kw:
            filtered_records: List[AbsensiSantri] = []
            for r in records:
                eff_kls_id = r.kelas_id or (r.santri.kelas_id if r.santri else None)
                kls_name = (
                    r.santri.kelas.nama_kelas
                    if (r.santri and r.santri.kelas)
                    else kelas_lookup.get(eff_kls_id or -1, "")
                )
                guru_str = _resolve_guru_for_santri(eff_kls_id, r.tanggal, guru_by_kelas_day, guru_by_kelas)
                haystack = " ".join([
                    r.santri.nama_lengkap if r.santri else "",
                    r.santri.nis if r.santri else "",
                    kls_name,
                    guru_str,
                    r.catatan or "",
                ]).lower()
                if kw in haystack:
                    filtered_records.append(r)
            records = filtered_records

        for r in records:
            unique_ids.add(r.santri_id)
            raw_stat = (r.status.value if hasattr(r.status, "value") else str(r.status)).strip().lower()
            if raw_stat == "hadir":
                hadir_tepat += 1
            elif raw_stat == "terlambat":
                terlambat_cnt += 1
            elif raw_stat == "izin":
                izin_cnt += 1
            elif raw_stat == "sakit":
                sakit_cnt += 1
            else:
                alfa_cnt += 1

            score = r.similarity_score or r.confidence_score
            if score is not None and score > 0:
                ai_scores.append(float(score))

        if p_key == "harian":
            columns = [
                "No",
                "Hari",
                "Tanggal",
                "Bulan",
                "Tahun",
                "Semester",
                "Kelas",
                "Nama Guru",
                "NIS",
                "Nama Santri",
                "Jam Masuk",
                "Status",
                "Keterangan",
            ]
            for idx, r in enumerate(records, 1):
                eff_kls_id = r.kelas_id or (r.santri.kelas_id if r.santri else None)
                kls_name = (
                    r.santri.kelas.nama_kelas
                    if (r.santri and r.santri.kelas)
                    else kelas_lookup.get(eff_kls_id or -1, nama_kelas if nama_kelas != "Semua Kelas" else "-")
                )
                guru_name = _resolve_guru_for_santri(
                    eff_kls_id, r.tanggal, guru_by_kelas_day, guru_by_kelas, prefer_day_match=True
                )
                hari_str = HARI_INDONESIA.get(r.tanggal.weekday(), "-")
                tgl_str = r.tanggal.strftime("%d-%m-%Y")
                bulan_str = BULAN_INDONESIA.get(r.tanggal.month, str(r.tanggal.month))
                tahun_str = str(r.tanggal.year)
                sem_full_r, _, _ = resolve_semester(r.tanggal)
                nis_str = r.santri.nis if r.santri else "-"
                santri_str = r.santri.nama_lengkap if r.santri else f"Santri #{r.santri_id}"
                jam_str = r.waktu_masuk.strftime("%H:%M WIB") if r.waktu_masuk else "-"
                stat_str = _format_status_display(r.status)
                ket_str = _santri_keterangan(r)

                row_vals = [
                    idx,
                    hari_str,
                    tgl_str,
                    bulan_str,
                    tahun_str,
                    sem_full_r,
                    kls_name,
                    guru_name,
                    nis_str,
                    santri_str,
                    jam_str,
                    stat_str,
                    ket_str,
                ]
                rows.append(row_vals)
                preview_rows.append(dict(zip(columns, row_vals)))
        else:
            # Aggregated per Santri for mingguan / bulanan / semester / tahunan / custom
            if p_key == "mingguan":
                periode_label_col = "Periode Minggu"
                columns = [
                    "No",
                    periode_label_col,
                    "Bulan",
                    "Tahun",
                    "Semester",
                    "NIS",
                    "Nama Santri",
                    "Kelas",
                    "Nama Guru",
                    "Total Log",
                    "Hadir",
                    "Izin",
                    "Sakit",
                    "Alfa",
                    "% Hadir",
                ]
            elif p_key == "bulanan":
                columns = [
                    "No",
                    "Bulan",
                    "Tahun",
                    "Semester",
                    "NIS",
                    "Nama Santri",
                    "Kelas",
                    "Nama Guru",
                    "Total Sesi",
                    "Hadir",
                    "Izin",
                    "Sakit",
                    "Alfa",
                    "% Hadir",
                ]
            else:
                columns = [
                    "No",
                    "Semester",
                    "Tahun",
                    "Rentang Tanggal",
                    "NIS",
                    "Nama Santri",
                    "Kelas",
                    "Nama Guru",
                    "Total Sesi",
                    "Hadir",
                    "Izin",
                    "Sakit",
                    "Alfa",
                    "% Hadir",
                ]

            grouped: "OrderedDict[int, Dict[str, Any]]" = OrderedDict()
            for r in records:
                eff_kls_id = r.kelas_id or (r.santri.kelas_id if r.santri else None)
                kls_name = (
                    r.santri.kelas.nama_kelas
                    if (r.santri and r.santri.kelas)
                    else kelas_lookup.get(eff_kls_id or -1, nama_kelas if nama_kelas != "Semua Kelas" else "-")
                )
                guru_name = _resolve_guru_for_santri(
                    eff_kls_id, r.tanggal, guru_by_kelas_day, guru_by_kelas, prefer_day_match=False
                )
                entry = grouped.get(r.santri_id)
                if entry is None:
                    entry = {
                        "nis": r.santri.nis if r.santri else "-",
                        "nama": r.santri.nama_lengkap if r.santri else f"Santri #{r.santri_id}",
                        "kelas": kls_name,
                        "guru": guru_name,
                        "total": 0,
                        "hadir": 0,
                        "izin": 0,
                        "sakit": 0,
                        "alfa": 0,
                    }
                    grouped[r.santri_id] = entry

                bucket = _format_status_bucket(r.status)
                entry["total"] += 1
                entry[bucket] += 1

            rentang_str = f"{p_start.strftime('%d/%m/%Y')} - {p_end.strftime('%d/%m/%Y')}"
            for idx, entry in enumerate(grouped.values(), 1):
                tot = entry["total"]
                pct = f"{round(entry['hadir'] / tot * 100, 1)}%" if tot > 0 else "0.0%"
                if p_key == "mingguan":
                    row_vals = [
                        idx,
                        rentang_str,
                        resolved["bulan_label"],
                        str(resolved["tahun_val"]),
                        resolved["semester_full"],
                        entry["nis"],
                        entry["nama"],
                        entry["kelas"],
                        entry["guru"],
                        tot,
                        entry["hadir"],
                        entry["izin"],
                        entry["sakit"],
                        entry["alfa"],
                        pct,
                    ]
                elif p_key == "bulanan":
                    row_vals = [
                        idx,
                        resolved["bulan_label"],
                        str(resolved["tahun_val"]),
                        resolved["semester_full"],
                        entry["nis"],
                        entry["nama"],
                        entry["kelas"],
                        entry["guru"],
                        tot,
                        entry["hadir"],
                        entry["izin"],
                        entry["sakit"],
                        entry["alfa"],
                        pct,
                    ]
                else:
                    row_vals = [
                        idx,
                        resolved["semester_full"],
                        str(resolved["tahun_val"]),
                        rentang_str,
                        entry["nis"],
                        entry["nama"],
                        entry["kelas"],
                        entry["guru"],
                        tot,
                        entry["hadir"],
                        entry["izin"],
                        entry["sakit"],
                        entry["alfa"],
                        pct,
                    ]
                rows.append(row_vals)
                preview_rows.append(dict(zip(columns, row_vals)))

    else:
        # role == "guru"
        records_guru: List[AbsensiGuru] = []
        if not filter_empty:
            qg = (
                select(AbsensiGuru)
                .options(joinedload(AbsensiGuru.guru))
                .where(
                    AbsensiGuru.tanggal >= p_start,
                    AbsensiGuru.tanggal <= p_end,
                )
                .order_by(AbsensiGuru.tanggal.asc(), AbsensiGuru.waktu.asc(), AbsensiGuru.id.asc())
            )
            records_guru = list((await db.execute(qg)).scalars().unique().all())

        if kw:
            records_guru = [
                r
                for r in records_guru
                if kw
                in " ".join([
                    r.guru.nama_lengkap if r.guru else "",
                    (r.guru.nip or "") if r.guru else "",
                    ", ".join(kelas_by_guru.get(r.guru_id, [])),
                    r.catatan or "",
                ]).lower()
            ]

        for r in records_guru:
            unique_ids.add(r.guru_id)
            raw_stat = (r.status.value if hasattr(r.status, "value") else str(r.status)).strip().lower()
            if raw_stat == "hadir":
                hadir_tepat += 1
            elif raw_stat == "terlambat":
                terlambat_cnt += 1
            elif raw_stat == "izin":
                izin_cnt += 1
            elif raw_stat == "sakit":
                sakit_cnt += 1
            else:
                alfa_cnt += 1

        if p_key == "harian":
            columns = [
                "No",
                "Hari",
                "Tanggal",
                "Bulan",
                "Tahun",
                "Semester",
                "Kelas",
                "Nama Guru",
                "NIP",
                "Jam Masuk",
                "Status",
                "Keterangan",
            ]
            for idx, r in enumerate(records_guru, 1):
                kls_str = ", ".join(kelas_by_guru.get(r.guru_id, [])) or "-"
                guru_str = r.guru.nama_lengkap if r.guru else f"Guru #{r.guru_id}"
                nip_str = (r.guru.nip or "-") if r.guru else "-"
                hari_str = HARI_INDONESIA.get(r.tanggal.weekday(), "-")
                tgl_str = r.tanggal.strftime("%d-%m-%Y")
                bulan_str = BULAN_INDONESIA.get(r.tanggal.month, str(r.tanggal.month))
                tahun_str = str(r.tanggal.year)
                sem_full_r, _, _ = resolve_semester(r.tanggal)
                jam_str = r.waktu.strftime("%H:%M WIB") if r.waktu else "-"
                stat_str = _format_status_display(r.status)
                gps_info = (
                    f"GPS ({r.latitude:.4f}, {r.longitude:.4f})"
                    if (r.latitude is not None and r.longitude is not None)
                    else "Presensi Web"
                )
                ket_str = r.catatan or gps_info

                row_vals = [
                    idx,
                    hari_str,
                    tgl_str,
                    bulan_str,
                    tahun_str,
                    sem_full_r,
                    kls_str,
                    guru_str,
                    nip_str,
                    jam_str,
                    stat_str,
                    ket_str,
                ]
                rows.append(row_vals)
                preview_rows.append(dict(zip(columns, row_vals)))
        else:
            if p_key == "mingguan":
                columns = [
                    "No",
                    "Periode Minggu",
                    "Bulan",
                    "Tahun",
                    "Semester",
                    "NIP",
                    "Nama Guru",
                    "Kelas",
                    "Total Log",
                    "Hadir",
                    "Izin",
                    "Sakit",
                    "Alfa",
                    "% Hadir",
                ]
            elif p_key == "bulanan":
                columns = [
                    "No",
                    "Bulan",
                    "Tahun",
                    "Semester",
                    "NIP",
                    "Nama Guru",
                    "Kelas",
                    "Total Sesi",
                    "Hadir",
                    "Izin",
                    "Sakit",
                    "Alfa",
                    "% Hadir",
                ]
            else:
                columns = [
                    "No",
                    "Semester",
                    "Tahun",
                    "Rentang Tanggal",
                    "NIP",
                    "Nama Guru",
                    "Kelas",
                    "Total Sesi",
                    "Hadir",
                    "Izin",
                    "Sakit",
                    "Alfa",
                    "% Hadir",
                ]

            grouped_guru: "OrderedDict[int, Dict[str, Any]]" = OrderedDict()
            for r in records_guru:
                kls_str = ", ".join(kelas_by_guru.get(r.guru_id, [])) or "-"
                entry = grouped_guru.get(r.guru_id)
                if entry is None:
                    entry = {
                        "nip": (r.guru.nip or "-") if r.guru else "-",
                        "nama": r.guru.nama_lengkap if r.guru else f"Guru #{r.guru_id}",
                        "kelas": kls_str,
                        "total": 0,
                        "hadir": 0,
                        "izin": 0,
                        "sakit": 0,
                        "alfa": 0,
                    }
                    grouped_guru[r.guru_id] = entry

                bucket = _format_status_bucket(r.status)
                entry["total"] += 1
                entry[bucket] += 1

            rentang_str = f"{p_start.strftime('%d/%m/%Y')} - {p_end.strftime('%d/%m/%Y')}"
            for idx, entry in enumerate(grouped_guru.values(), 1):
                tot = entry["total"]
                pct = f"{round(entry['hadir'] / tot * 100, 1)}%" if tot > 0 else "0.0%"
                if p_key == "mingguan":
                    row_vals = [
                        idx,
                        rentang_str,
                        resolved["bulan_label"],
                        str(resolved["tahun_val"]),
                        resolved["semester_full"],
                        entry["nip"],
                        entry["nama"],
                        entry["kelas"],
                        tot,
                        entry["hadir"],
                        entry["izin"],
                        entry["sakit"],
                        entry["alfa"],
                        pct,
                    ]
                elif p_key == "bulanan":
                    row_vals = [
                        idx,
                        resolved["bulan_label"],
                        str(resolved["tahun_val"]),
                        resolved["semester_full"],
                        entry["nip"],
                        entry["nama"],
                        entry["kelas"],
                        tot,
                        entry["hadir"],
                        entry["izin"],
                        entry["sakit"],
                        entry["alfa"],
                        pct,
                    ]
                else:
                    row_vals = [
                        idx,
                        resolved["semester_full"],
                        str(resolved["tahun_val"]),
                        rentang_str,
                        entry["nip"],
                        entry["nama"],
                        entry["kelas"],
                        tot,
                        entry["hadir"],
                        entry["izin"],
                        entry["sakit"],
                        entry["alfa"],
                        pct,
                    ]
                rows.append(row_vals)
                preview_rows.append(dict(zip(columns, row_vals)))

    hadir_total = hadir_tepat + terlambat_cnt
    total_records = hadir_total + izin_cnt + sakit_cnt + alfa_cnt
    persen_kehadiran = round(hadir_total / total_records * 100, 1) if total_records > 0 else 0.0
    avg_ai = round((sum(ai_scores) / len(ai_scores)) * 100, 1) if ai_scores else 0.0

    return {
        "metadata": {
            "period": p_key,
            "period_label": resolved["period_label"],
            "start_date": p_start.isoformat(),
            "end_date": p_end.isoformat(),
            "hari": resolved["hari_label"],
            "bulan": resolved["bulan_label"],
            "tahun": resolved["tahun_val"],
            "semester": resolved["semester_full"],
            "semester_key": resolved["semester_key"],
            "tahun_ajaran": resolved["tahun_ajaran"],
            "role": role,
            "kelas_id": kelas_id,
            "kelas_nama": nama_kelas if role == "santri" else "Semua Rombel Mengajar",
            "tanggal_cetak": tanggal_cetak,
        },
        "summary": {
            "total_records": total_records,
            "total_presensi": total_records,
            "total_unik": len(unique_ids),
            "hadir": hadir_total,
            "hadir_tepat": hadir_tepat,
            "terlambat": terlambat_cnt,
            "izin": izin_cnt,
            "sakit": sakit_cnt,
            "alfa": alfa_cnt,
            "tidak_hadir": alfa_cnt,
            "persentase_kehadiran": persen_kehadiran,
            "avg_ai_confidence": avg_ai,
        },
        "columns": columns,
        "rows": rows,
        "preview_rows": preview_rows,
    }


@router.get("/summary")
async def get_laporan_summary(
    period: Optional[str] = Query("bulanan", description="harian, mingguan, bulanan, semester, tahunan, custom"),
    filter_tipe: Optional[str] = Query(None, description="Alias period untuk kompatibilitas lama"),
    date: Optional[str] = Query(None, description="Tanggal spesifik YYYY-MM-DD"),
    month: Optional[int] = Query(None, ge=1, le=12, description="Bulan 1-12"),
    year: Optional[int] = Query(None, ge=1990, le=2100, description="Tahun YYYY"),
    semester_type: Optional[str] = Query(None, description="ganjil atau genap"),
    semester: Optional[str] = Query(None, description="Alias semester_type"),
    tahun_ajaran: Optional[str] = Query(None, description="Format YYYY/YYYY"),
    tanggal_mulai: Optional[date] = Query(None),
    tanggal_selesai: Optional[date] = Query(None),
    kelas_id: Optional[int] = Query(None),
    role: Optional[str] = Query("santri", description="santri atau guru"),
    tipe: Optional[str] = Query(None, description="Alias role"),
    search: Optional[str] = Query(None),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Get structured report preview summary and period-specific table rows."""
    caller_role = (payload.get("role") or "").lower()
    if caller_role in ("wali", "wali_santri"):
        role = "santri"
        tipe = "santri"
        kelas_id = None

    resolved = _resolve_report_period(
        period=period,
        filter_tipe=filter_tipe,
        date_param=date,
        month=month,
        year=year,
        semester_type=semester_type or semester,
        academic_year=tahun_ajaran,
        tanggal_mulai=tanggal_mulai,
        tanggal_selesai=tanggal_selesai,
    )
    entity_role = _resolve_entity_role(role, tipe)
    report_payload = await _build_report_payload(
        db=db,
        resolved=resolved,
        role=entity_role,
        kelas_id=kelas_id,
        search=search,
        payload=payload,
    )
    return {
        "success": True,
        **report_payload,
    }


@router.post("/generate", response_model=LaporanResponse)
async def generate_laporan(
    req: LaporanRequest,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Generate attendance report (POST) with synchronized period & filter support."""
    if req.tanggal_mulai and req.tanggal_selesai and req.tanggal_mulai > req.tanggal_selesai:
        raise HTTPException(400, "Tanggal mulai harus sebelum tanggal selesai")

    caller_role = (payload.get("role") or "").lower()
    child_ids: List[int] = []
    if caller_role in ("wali", "wali_santri"):
        req.role = "santri"
        req.tipe = "santri"
        req.kelas_id = None
        user_id = int(payload["sub"]) if payload.get("sub") else None
        if user_id:
            wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
            child_ids = [w.santri_id for w in wali_records if w.santri_id]

    resolved = _resolve_report_period(
        period=req.period,
        filter_tipe=req.tipe,
        date_param=req.date,
        month=req.month,
        year=req.year,
        semester_type=req.semester_type,
        tanggal_mulai=req.tanggal_mulai,
        tanggal_selesai=req.tanggal_selesai,
    )
    entity_role = _resolve_entity_role(req.role, req.tipe)
    report_payload = await _build_report_payload(
        db=db,
        resolved=resolved,
        role=entity_role,
        kelas_id=req.kelas_id,
        payload=payload,
    )
    s = report_payload["summary"]
    m = report_payload["metadata"]

    data: Dict[str, Any] = {
        **s,
        "ringkasan": s,
        "metadata": m,
        "columns": report_payload["columns"],
        "rows": report_payload["preview_rows"],
        "persentase": s["persentase_kehadiran"],
    }

    if req.tipe == "rekap_harian":
        if caller_role in ("wali", "wali_santri"):
            total_santri = len(child_ids)
            p_start = resolved["period_start"]
            p_end = resolved["period_end"]
            daily = []
            current = p_start
            while current <= p_end and len(daily) < 90:
                hadir_day = 0
                if child_ids:
                    hadir_day = (
                        await db.execute(
                            select(func.count()).where(
                                AbsensiSantri.tanggal == current,
                                AbsensiSantri.santri_id.in_(child_ids),
                                AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
                            )
                        )
                    ).scalar() or 0
                daily.append({
                    "tanggal": str(current),
                    "hadir": hadir_day,
                    "tidak_hadir": max(0, total_santri - hadir_day),
                    "persentase": round(hadir_day / total_santri * 100, 1) if total_santri > 0 else 0,
                })
                current = date.fromordinal(current.toordinal() + 1)
            data["total_santri"] = total_santri
            data["daily"] = daily
        else:
            total_santri = (await db.execute(select(func.count()).where(Santri.is_active == True))).scalar() or 0
            p_start = resolved["period_start"]
            p_end = resolved["period_end"]
            daily = []
            current = p_start
            while current <= p_end and len(daily) < 90:
                hadir_day = (
                    await db.execute(
                        select(func.count()).where(
                            AbsensiSantri.tanggal == current,
                            AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
                        )
                    )
                ).scalar() or 0
                daily.append({
                    "tanggal": str(current),
                    "hadir": hadir_day,
                    "tidak_hadir": max(0, total_santri - hadir_day),
                    "persentase": round(hadir_day / total_santri * 100, 1) if total_santri > 0 else 0,
                })
                current = date.fromordinal(current.toordinal() + 1)
            data["total_santri"] = total_santri
            data["daily"] = daily
    elif req.tipe == "rekap_bulanan":
        if caller_role in ("wali", "wali_santri"):
            total_santri = len(child_ids)
        else:
            total_santri = (await db.execute(select(func.count()).where(Santri.is_active == True))).scalar() or 0
        data["total_santri"] = total_santri

    return LaporanResponse(
        tipe=req.tipe,
        tanggal_mulai=resolved["period_start"],
        tanggal_selesai=resolved["period_end"],
        data=data,
        generated_at=datetime.now(timezone.utc),
    )


@router.get("/export")
@router.get("/presensi-santri/export")
async def export_laporan_presensi(
    period: Optional[str] = Query(None, description="harian, mingguan, bulanan, semester, tahunan, custom"),
    filter_tipe: Optional[str] = Query(None, description="Alias period untuk kompatibilitas lama"),
    date: Optional[str] = Query(None, description="Tanggal spesifik YYYY-MM-DD"),
    month: Optional[int] = Query(None, ge=1, le=12, description="Bulan 1-12"),
    year: Optional[int] = Query(None, ge=1990, le=2100, description="Tahun YYYY"),
    semester_type: Optional[str] = Query(None, description="ganjil atau genap"),
    semester: Optional[str] = Query(None, description="Alias semester_type"),
    tahun_ajaran: Optional[str] = Query(None, description="Format YYYY/YYYY"),
    tanggal_mulai: Optional[date] = Query(None),
    tanggal_selesai: Optional[date] = Query(None),
    kelas_id: Optional[int] = Query(None),
    role: Optional[str] = Query("santri", description="santri atau guru"),
    tipe: Optional[str] = Query(None, description="Alias role"),
    search: Optional[str] = Query(None),
    format: Optional[str] = Query("csv", description="csv atau pdf"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Ekspor Laporan Presensi KBM Santri / Guru Format Siap Cetak (CSV atau PDF).
    Mendukung filter period (harian, mingguan, bulanan, semester, tahunan),
    date, month, year, semester_type (ganjil/genap), kelas_id, role (santri/guru), & format (csv/pdf).
    """
    caller_role = (payload.get("role") or "").lower()
    if caller_role in ("wali", "wali_santri"):
        role = "santri"
        tipe = "santri"
        kelas_id = None

    export_fmt = _resolve_export_format(format)
    entity_role = _resolve_entity_role(role, tipe)
    resolved = _resolve_report_period(
        period=period,
        filter_tipe=filter_tipe,
        date_param=date,
        month=month,
        year=year,
        semester_type=semester_type or semester,
        academic_year=tahun_ajaran,
        tanggal_mulai=tanggal_mulai,
        tanggal_selesai=tanggal_selesai,
    )

    report = await _build_report_payload(
        db=db,
        resolved=resolved,
        role=entity_role,
        kelas_id=kelas_id,
        search=search,
        payload=payload,
    )

    meta = report["metadata"]
    summary = report["summary"]
    columns: List[str] = report["columns"]
    rows: List[List[Any]] = report["rows"]

    entity_title = "SANTRI" if entity_role == "santri" else "DEWAN GURU / ASATIDZ"
    period_title = str(meta["period_label"]).upper()
    judul_rekap = f"REKAPITULASI PRESENSI KBM {entity_title} ({period_title})"
    periode_detail = f"{resolved['period_start'].strftime('%d/%m/%Y')} s/d {resolved['period_end'].strftime('%d/%m/%Y')}"

    if export_fmt == "pdf":
        metadata_pairs = [
            ("Kategori Laporan", f"Presensi {entity_title.title()}"),
            ("Periode / Rentang", f"{meta['period_label']} ({periode_detail})"),
            ("Kelas / Rombel", str(meta["kelas_nama"])),
            ("Semester / Tahun", f"{meta['semester']} ({meta['tahun']})"),
            ("Bulan Cakupan", str(meta["bulan"])),
            ("Tanggal Cetak", str(meta["tanggal_cetak"])),
        ]
        summary_pairs = [
            ("Total Hadir / Masuk (Tepat + Terlambat)", summary["hadir"]),
            ("Hadir Tepat Waktu", summary["hadir_tepat"]),
            ("Terlambat", summary["terlambat"]),
            ("Total Izin Resmi", summary["izin"]),
            ("Total Sakit", summary["sakit"]),
            ("Total Alfa / Tanpa Keterangan", summary["alfa"]),
            ("Total Akumulasi Log Presensi", summary["total_records"]),
            ("Persentase Kehadiran", f"{summary['persentase_kehadiran']}%"),
        ]
        pdf_bytes = build_attendance_report_pdf(
            title=judul_rekap,
            subtitle=f"Pesantren AI System - Bulan: {meta['bulan']} - {meta['semester']}",
            metadata=metadata_pairs,
            columns=columns,
            rows=rows,
            summary_items=summary_pairs,
        )
        filename = (
            f"Rekap_Presensi_{entity_role.upper()}_{meta['period'].upper()}_"
            f"{meta['start_date']}_sd_{meta['end_date']}.pdf"
        )
        return Response(
            content=pdf_bytes,
            media_type="application/pdf",
            headers={"Content-Disposition": f'attachment; filename="{filename}"'},
        )

    # CSV Format (UTF-8 BOM + proper csv.writer escaping)
    buf = io.StringIO()
    writer = csv.writer(buf, lineterminator="\r\n", quoting=csv.QUOTE_MINIMAL)
    writer.writerow([judul_rekap])
    writer.writerow(["PERIODE / RENTANG", f"{meta['period_label']} ({periode_detail})"])
    writer.writerow(["BULAN / TAHUN", f"{meta['bulan']} / {meta['tahun']}"])
    writer.writerow(["SEMESTER", meta["semester"]])
    writer.writerow(["KELAS / ROMBEL", meta["kelas_nama"]])
    writer.writerow(["TANGGAL CETAK", meta["tanggal_cetak"]])
    writer.writerow([])
    writer.writerow(columns)
    for row in rows:
        writer.writerow(row)

    writer.writerow([])
    writer.writerow(["RINGKASAN TOTAL KEHADIRAN"])
    writer.writerow(["Total Hadir / Masuk", summary["hadir"]])
    writer.writerow(["Total Izin", summary["izin"]])
    writer.writerow(["Total Sakit", summary["sakit"]])
    writer.writerow(["Total Alfa / Tanpa Keterangan", summary["alfa"]])
    writer.writerow(["Total Akumulasi Log Presensi", summary["total_records"]])
    writer.writerow(["Persentase Kehadiran", f"{summary['persentase_kehadiran']}%"])

    csv_content = "\uFEFF" + buf.getvalue()
    filename = (
        f"Rekap_Presensi_{entity_role.upper()}_{meta['period'].upper()}_"
        f"{meta['start_date']}_sd_{meta['end_date']}.csv"
    )
    return Response(
        content=csv_content.encode("utf-8"),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
