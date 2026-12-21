"""
Pesantren AI System - Academic Grades & Exam Reporting Endpoints
Unified SQL JOIN reporting across Santri, Guru, MataPelajaran, Kelas & NilaiSantri
with filtering (kelas, semester, tahun_ajaran, mata_pelajaran) and PDF/CSV export.
"""
from __future__ import annotations

import csv
import io
import re
from datetime import date, datetime
from typing import Any, Dict, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException, Query, Security
from fastapi.responses import Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import and_, desc, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload, selectinload
from loguru import logger

from app.api.v1.endpoints.dashboard import (
    _clean_optional_str,
    _normalize_semester_key,
    resolve_semester,
)
from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import (
    Guru,
    Jadwal,
    Kelas,
    MataPelajaran,
    NilaiSantri,
    Santri,
    User,
    Wali,
)
from app.schemas.schemas import NilaiSantriCreateRequest, NilaiSantriUpdateRequest
from app.services.report_pdf import build_attendance_report_pdf

router = APIRouter()
security_scheme = HTTPBearer()

KATEGORI_VALID = [
    "Nilai Mingguan",
    "Nilai Bulanan",
    "Nilai Tahunan",
    "Nilai Ujian Semester 1",
    "Nilai Ujian Semester 2",
]

EXPORT_COLUMNS = [
    "No",
    "NIS",
    "Nama Siswa",
    "Kelas",
    "Nama Guru",
    "Mata Pelajaran",
    "Kategori",
    "Semester",
    "Tahun Ajaran",
    "Nilai (Angka/Huruf)",
    "Tanggal",
    "Keterangan",
]


def compute_grade_letter(skor: float) -> str:
    if skor >= 85:
        return "A"
    if skor >= 75:
        return "B"
    if skor >= 65:
        return "C"
    return "D"


def format_score_number(skor: float) -> str:
    val = round(float(skor or 0.0), 1)
    return str(int(val)) if val == int(val) else f"{val:.1f}"


def _clean_optional_id(val: Any) -> Optional[int]:
    if val is None:
        return None
    if isinstance(val, int):
        return val
    s = str(val).strip()
    if s.lower() in ("", "null", "none", "undefined", "all", "semua"):
        return None
    if s.isdigit():
        return int(s)
    return None


def normalize_academic_year_filter(raw_param: Optional[str]) -> Optional[str]:
    cleaned = _clean_optional_str(raw_param)
    if cleaned is None:
        return None
    normalized = cleaned.replace("-", "/").strip()
    if re.fullmatch(r"\d{4}", normalized):
        return normalized
    m = re.fullmatch(r"(\d{4})\s*/\s*(\d{4})", normalized)
    if not m:
        raise HTTPException(
            status_code=400,
            detail="Format parameter tahun_ajaran tidak valid. Gunakan format YYYY/YYYY (contoh: 2026/2027).",
        )
    y1, y2 = int(m.group(1)), int(m.group(2))
    if not (1990 <= y1 <= 2100) or y2 != y1 + 1:
        raise HTTPException(
            status_code=400,
            detail="Rentang tahun_ajaran tidak valid. Contoh yang benar: 2026/2027.",
        )
    return f"{y1}/{y2}"


def normalize_kategori_filter(raw_param: Optional[str]) -> Optional[str]:
    cleaned = _clean_optional_str(raw_param)
    if cleaned is None:
        return None
    low = cleaned.lower()
    mapping = {
        "mingguan": "Nilai Mingguan",
        "nilai mingguan": "Nilai Mingguan",
        "ulangan harian": "Nilai Mingguan",
        "bulanan": "Nilai Bulanan",
        "nilai bulanan": "Nilai Bulanan",
        "tahunan": "Nilai Tahunan",
        "nilai tahunan": "Nilai Tahunan",
        "semester 1": "Nilai Ujian Semester 1",
        "nilai ujian semester 1": "Nilai Ujian Semester 1",
        "uts": "Nilai Ujian Semester 1",
        "uts 1": "Nilai Ujian Semester 1",
        "uas 1": "Nilai Ujian Semester 1",
        "semester 2": "Nilai Ujian Semester 2",
        "nilai ujian semester 2": "Nilai Ujian Semester 2",
        "uts 2": "Nilai Ujian Semester 2",
        "uas": "Nilai Ujian Semester 2",
        "uas 2": "Nilai Ujian Semester 2",
    }
    return mapping.get(low, cleaned)


def derive_semester_and_tahun_ajaran(
    *,
    explicit_semester: Optional[str],
    explicit_tahun_ajaran: Optional[str],
    kategori_nilai: Optional[str],
    tanggal: Optional[date],
) -> Tuple[str, str, str]:
    """Resolve canonical (semester_key, semester_label, tahun_ajaran) for a grade record."""
    sem_key: Optional[str] = None
    if explicit_semester:
        s_low = explicit_semester.strip().lower()
        if any(k in s_low for k in ("ganjil", "semester 1", "1", "odd", "gasal")):
            sem_key = "ganjil"
        elif any(k in s_low for k in ("genap", "semester 2", "2", "even")):
            sem_key = "genap"

    kat_low = (kategori_nilai or "").strip().lower()
    if sem_key is None:
        if "semester 1" in kat_low or "ganjil" in kat_low:
            sem_key = "ganjil"
        elif "semester 2" in kat_low or "genap" in kat_low:
            sem_key = "genap"

    ref_date = tanggal or date.today()
    _, default_sem_name, default_ay = resolve_semester(ref_date)

    if sem_key is None:
        sem_key = default_sem_name.lower()

    sem_label = "Ganjil" if sem_key == "ganjil" else "Genap"

    ay_val = default_ay
    if explicit_tahun_ajaran and explicit_tahun_ajaran.strip():
        ay_val = explicit_tahun_ajaran.strip().replace("-", "/")

    return sem_key, sem_label, ay_val


async def _apply_nilai_rbac(
    *,
    stmt: Any,
    role: str,
    user_id: int,
    db: AsyncSession,
) -> Tuple[Any, bool]:
    """Apply role-based access filtering on JOINed NilaiSantri query. Returns (stmt, should_short_circuit_empty)."""
    if role in ("santri", "santri_putra", "santri_putri"):
        s = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not s:
            u = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u:
                s = (await db.execute(select(Santri).where(or_(Santri.nis == u.username, Santri.id == user_id)))).scalar_one_or_none()
        if not s or not s.kelas_id:
            return stmt, True
        # Santri dibatasi melihat nilai kelasnya sendiri (dirinya dan teman-teman sekelasnya)
        eff_kelas_col = func.coalesce(NilaiSantri.kelas_id, Santri.kelas_id)
        return stmt.where(eff_kelas_col == s.kelas_id), False

    if role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(or_(Wali.user_id == user_id, Wali.id == user_id)))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if not child_ids:
            logger.info(f"Wali user_id={user_id} belum memiliki relasi santri terdaftar -> empty grades result")
            return stmt, True
        return stmt.where(NilaiSantri.santri_id.in_(child_ids)), False

    if role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not g:
            return stmt, True
        jadwal_res = await db.execute(select(Jadwal).where(Jadwal.guru_id == g.id))
        jadwals = jadwal_res.scalars().all()
        guru_kelas_ids = {j.kelas_id for j in jadwals if j.kelas_id}
        guru_mapel_ids = {j.mata_pelajaran_id for j in jadwals if j.mata_pelajaran_id}

        eff_kelas_col = func.coalesce(NilaiSantri.kelas_id, Santri.kelas_id)
        guru_conditions = [NilaiSantri.guru_id == g.id]
        if guru_kelas_ids and guru_mapel_ids:
            guru_conditions.append(
                and_(eff_kelas_col.in_(guru_kelas_ids), NilaiSantri.mapel_id.in_(guru_mapel_ids))
            )
        elif guru_kelas_ids:
            guru_conditions.append(eff_kelas_col.in_(guru_kelas_ids))

        return stmt.where(or_(*guru_conditions)), False

    if role == "admin":
        return stmt, False

    raise HTTPException(status_code=403, detail="Akses ditolak")


async def _load_jadwal_teacher_fallback(db: AsyncSession) -> Tuple[Dict[Tuple[int, int], str], Dict[int, str]]:
    """Preload (kelas_id, mapel_id) -> guru name and mapel_id -> guru name fallback when NilaiSantri.guru_id is null."""
    by_kelas_mapel: Dict[Tuple[int, int], str] = {}
    by_mapel: Dict[int, str] = {}
    q = (
        select(Jadwal.kelas_id, Jadwal.mata_pelajaran_id, Guru.nama_lengkap)
        .join(Guru, Jadwal.guru_id == Guru.id)
        .where(Jadwal.is_active == True)
        .order_by(Jadwal.id.asc())
    )
    rows = (await db.execute(q)).all()
    for k_id, m_id, g_name in rows:
        if k_id and m_id and (k_id, m_id) not in by_kelas_mapel:
            by_kelas_mapel[(k_id, m_id)] = g_name
        if m_id and m_id not in by_mapel:
            by_mapel[m_id] = g_name
    return by_kelas_mapel, by_mapel


async def build_academic_grades_report(
    *,
    db: AsyncSession,
    role: str,
    user_id: int,
    kelas: Optional[str] = None,
    kelas_id: Optional[Any] = None,
    semester: Optional[str] = None,
    semester_type: Optional[str] = None,
    tahun_ajaran: Optional[str] = None,
    academic_year: Optional[str] = None,
    mata_pelajaran: Optional[str] = None,
    mapel_id: Optional[Any] = None,
    mata_pelajaran_id: Optional[Any] = None,
    kategori_nilai: Optional[str] = None,
    santri_id: Optional[Any] = None,
    guru_id: Optional[Any] = None,
    search: Optional[str] = None,
) -> Dict[str, Any]:
    """Query JOINed academic grades with filter params and construct unified report payload."""
    clean_k_id = _clean_optional_id(kelas_id)
    clean_m_id = _clean_optional_id(mapel_id) or _clean_optional_id(mata_pelajaran_id)
    clean_s_id = _clean_optional_id(santri_id)
    clean_g_id = _clean_optional_id(guru_id)

    # Otorisasi Ketat Khusus Role Santri:
    # Kunci filter kelas otomatis ke kelas santri (melihat nilai dirinya dan teman sekelasnya).
    # Abaikan parameter kelas yang dikirim dari frontend.
    santri_auth_kelas_id: Optional[int] = None
    if role in ("santri", "santri_putra", "santri_putri"):
        s_auth = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not s_auth:
            u_auth = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u_auth:
                s_auth = (await db.execute(select(Santri).where(or_(Santri.nis == u_auth.username, Santri.id == user_id)))).scalar_one_or_none()
        if s_auth and s_auth.kelas_id:
            santri_auth_kelas_id = s_auth.kelas_id
            kelas = str(s_auth.kelas_id)
            clean_k_id = s_auth.kelas_id
        else:
            santri_auth_kelas_id = -1
            kelas = "-1"
            clean_k_id = -1
        # Jangan kunci santri_id agar nilai teman satu kelas tetap dapat dilihat santri
        clean_s_id = None

    sem_filter_key = _normalize_semester_key(semester_type or semester)
    ay_filter = normalize_academic_year_filter(tahun_ajaran or academic_year)
    kat_filter = normalize_kategori_filter(kategori_nilai)
    search_q = (_clean_optional_str(search) or "").lower()

    raw_kelas = _clean_optional_str(kelas) or (str(clean_k_id) if clean_k_id is not None else None)
    raw_mapel = _clean_optional_str(mata_pelajaran) or (str(clean_m_id) if clean_m_id is not None else None)

    # Load filter option lists cleanly
    all_kelas = (await db.execute(select(Kelas).order_by(Kelas.nama_kelas.asc()))).scalars().all()
    all_mapel = (await db.execute(select(MataPelajaran).order_by(MataPelajaran.nama.asc()))).scalars().all()

    kelas_name_by_id = {k.id: k.nama_kelas for k in all_kelas}
    mapel_name_by_id = {m.id: m.nama for m in all_mapel}

    # Resolve labels for metadata
    kelas_label = "Semua Kelas"
    resolved_kelas_id: Optional[int] = None
    resolved_kelas_text: Optional[str] = None
    wali_child_kelas_id: Optional[int] = None
    child_ids: List[int] = []

    if role in ("wali", "wali_santri"):
        raw_kelas = None
        clean_k_id = None
        clean_s_id = None
        resolved_kelas_id = None
        resolved_kelas_text = None
        wali_records = (await db.execute(select(Wali).where(or_(Wali.user_id == user_id, Wali.id == user_id)))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if child_ids:
            q_santri = (
                select(Santri.id, Santri.kelas_id, Kelas.nama_kelas)
                .outerjoin(Kelas, Santri.kelas_id == Kelas.id)
                .where(Santri.id.in_(child_ids))
            )
            s_rows = (await db.execute(q_santri)).all()
            if s_rows:
                kelas_names = [r[2] for r in s_rows if r[2]]
                if kelas_names:
                    kelas_label = ", ".join(dict.fromkeys(kelas_names))
                else:
                    kelas_label = "Kelas Ananda"
                if s_rows[0][1]:
                    wali_child_kelas_id = s_rows[0][1]
            else:
                kelas_label = "Kelas Ananda"
        else:
            kelas_label = "Kelas Ananda"
    elif raw_kelas is not None:
        if raw_kelas.isdigit():
            resolved_kelas_id = int(raw_kelas)
            kelas_label = kelas_name_by_id.get(resolved_kelas_id, f"Kelas #{resolved_kelas_id}")
        else:
            resolved_kelas_text = raw_kelas
            kelas_label = raw_kelas

    mapel_label = "Semua Mata Pelajaran"
    resolved_mapel_id: Optional[int] = None
    resolved_mapel_text: Optional[str] = None
    if raw_mapel is not None:
        if raw_mapel.isdigit():
            resolved_mapel_id = int(raw_mapel)
            mapel_label = mapel_name_by_id.get(resolved_mapel_id, f"Mapel #{resolved_mapel_id}")
        else:
            resolved_mapel_text = raw_mapel
            mapel_label = raw_mapel

    sem_meta_label = (
        "Semester Ganjil"
        if sem_filter_key == "ganjil"
        else "Semester Genap"
        if sem_filter_key == "genap"
        else "Semua Semester"
    )
    ay_meta_label = ay_filter or "Semua Tahun Ajaran"
    kat_meta_label = kat_filter or "Semua Kategori"

    # Explicit SQL JOIN: NilaiSantri JOIN Santri, OUTER JOIN Guru, MataPelajaran, Kelas
    stmt = (
        select(NilaiSantri, Santri, Guru, MataPelajaran, Kelas)
        .join(Santri, NilaiSantri.santri_id == Santri.id)
        .outerjoin(Guru, NilaiSantri.guru_id == Guru.id)
        .outerjoin(MataPelajaran, NilaiSantri.mapel_id == MataPelajaran.id)
        .outerjoin(Kelas, func.coalesce(NilaiSantri.kelas_id, Santri.kelas_id) == Kelas.id)
        .order_by(desc(NilaiSantri.tanggal), desc(NilaiSantri.id))
    )

    stmt, short_circuit = await _apply_nilai_rbac(stmt=stmt, role=role, user_id=user_id, db=db)

    now_y = date.today().year
    base_years = [f"{y}/{y + 1}" for y in range(now_y - 2, now_y + 2)]
    discovered_years: set[str] = set(base_years)

    formatted_items: List[Dict[str, Any]] = []
    rows: List[List[Any]] = []
    preview_rows: List[Dict[str, Any]] = []
    unique_santri_ids: set[int] = set()
    pred_counts = {"A": 0, "B": 0, "C": 0, "D": 0}
    scores: List[float] = []

    if not short_circuit:
        if resolved_kelas_id is not None:
            stmt = stmt.where(func.coalesce(NilaiSantri.kelas_id, Santri.kelas_id) == resolved_kelas_id)
        elif resolved_kelas_text is not None:
            stmt = stmt.where(Kelas.nama_kelas.ilike(f"%{resolved_kelas_text}%"))

        if resolved_mapel_id is not None:
            stmt = stmt.where(NilaiSantri.mapel_id == resolved_mapel_id)
        elif resolved_mapel_text is not None:
            stmt = stmt.where(
                or_(
                    MataPelajaran.nama.ilike(f"%{resolved_mapel_text}%"),
                    MataPelajaran.kode.ilike(f"%{resolved_mapel_text}%"),
                )
            )

        if kat_filter is not None:
            stmt = stmt.where(
                or_(
                    func.lower(NilaiSantri.kategori_nilai) == kat_filter.lower(),
                    NilaiSantri.kategori_nilai.ilike(f"%{kat_filter}%"),
                )
            )
        if clean_s_id is not None:
            stmt = stmt.where(NilaiSantri.santri_id == clean_s_id)
        if clean_g_id is not None:
            subq_kelas = select(Jadwal.kelas_id).where(Jadwal.guru_id == clean_g_id)
            subq_mapel = select(Jadwal.mata_pelajaran_id).where(Jadwal.guru_id == clean_g_id)
            eff_kelas_col = func.coalesce(NilaiSantri.kelas_id, Santri.kelas_id)
            stmt = stmt.where(
                or_(
                    NilaiSantri.guru_id == clean_g_id,
                    and_(
                        NilaiSantri.guru_id.is_(None),
                        eff_kelas_col.in_(subq_kelas),
                        NilaiSantri.mapel_id.in_(subq_mapel),
                    ),
                )
            )

        joined_rows = (await db.execute(stmt)).all()
        by_km_guru, by_m_guru = await _load_jadwal_teacher_fallback(db)

        for nilai_obj, santri_obj, guru_obj, mapel_obj, kelas_obj in joined_rows:
            sem_key, sem_label, row_ay = derive_semester_and_tahun_ajaran(
                explicit_semester=nilai_obj.semester,
                explicit_tahun_ajaran=nilai_obj.tahun_ajaran,
                kategori_nilai=nilai_obj.kategori_nilai,
                tanggal=nilai_obj.tanggal,
            )
            discovered_years.add(row_ay)

            if sem_filter_key is not None and sem_key != sem_filter_key:
                continue

            if ay_filter is not None:
                if "/" in ay_filter:
                    if row_ay != ay_filter:
                        continue
                else:
                    if ay_filter not in row_ay and (not nilai_obj.tanggal or str(nilai_obj.tanggal.year) != ay_filter):
                        continue

            eff_kelas_id = nilai_obj.kelas_id or (santri_obj.kelas_id if santri_obj else None)
            kelas_nama = (
                kelas_obj.nama_kelas
                if kelas_obj
                else kelas_name_by_id.get(eff_kelas_id or -1, "-")
            )
            santri_nama = santri_obj.nama_lengkap if santri_obj else "-"
            santri_nis = santri_obj.nis if santri_obj else "-"
            mapel_nama = mapel_obj.nama if mapel_obj else "-"
            guru_nama = (
                guru_obj.nama_lengkap
                if guru_obj
                else by_km_guru.get((eff_kelas_id or -1, nilai_obj.mapel_id or -1))
                or by_m_guru.get(nilai_obj.mapel_id or -1)
                or "-"
            )

            if search_q:
                haystack = " ".join([
                    "" if role in ("wali", "wali_santri") else santri_nama,
                    "" if role in ("wali", "wali_santri") else santri_nis,
                    kelas_nama,
                    guru_nama,
                    mapel_nama,
                    nilai_obj.kategori_nilai or "",
                    sem_label,
                    row_ay,
                    nilai_obj.keterangan or "",
                ]).lower()
                if search_q not in haystack:
                    continue

            skor_num = round(float(nilai_obj.skor_nilai or 0.0), 1)
            skor_str = format_score_number(skor_num)
            huruf = compute_grade_letter(skor_num)
            nilai_display = f"{skor_str} ({huruf})"
            tgl_iso = nilai_obj.tanggal.isoformat() if nilai_obj.tanggal else ""
            tgl_display = nilai_obj.tanggal.strftime("%d-%m-%Y") if nilai_obj.tanggal else "-"

            unique_santri_ids.add(nilai_obj.santri_id)
            scores.append(skor_num)
            pred_counts[huruf] = pred_counts.get(huruf, 0) + 1

            row_idx = len(formatted_items) + 1
            row_vals = [
                row_idx,
                santri_nis,
                santri_nama,
                kelas_nama,
                guru_nama,
                mapel_nama,
                nilai_obj.kategori_nilai,
                sem_label,
                row_ay,
                nilai_display,
                tgl_display,
                nilai_obj.keterangan or "-",
            ]
            rows.append(row_vals)
            preview_rows.append(dict(zip(EXPORT_COLUMNS, row_vals)))

            formatted_items.append({
                "id": nilai_obj.id,
                "santri_id": nilai_obj.santri_id,
                "santri_nama": santri_nama,
                "nama_siswa": santri_nama,
                "santri_nis": santri_nis,
                "kelas_id": eff_kelas_id,
                "kelas_nama": kelas_nama,
                "mapel_id": nilai_obj.mapel_id,
                "mata_pelajaran_id": nilai_obj.mapel_id,
                "mapel_nama": mapel_nama,
                "mata_pelajaran_nama": mapel_nama,
                "mata_pelajaran": mapel_nama,
                "guru_id": nilai_obj.guru_id,
                "guru_nama": guru_nama,
                "nama_guru": guru_nama,
                "kategori_nilai": nilai_obj.kategori_nilai,
                "semester": sem_label,
                "semester_key": sem_key,
                "tahun_ajaran": row_ay,
                "skor_nilai": skor_num,
                "nilai_angka": skor_num,
                "nilai_huruf": huruf,
                "nilai_display": nilai_display,
                "nilai": nilai_display,
                "keterangan": nilai_obj.keterangan,
                "tanggal": tgl_iso,
                "created_at": nilai_obj.created_at.isoformat() if nilai_obj.created_at else None,
            })

    total_cnt = len(formatted_items)
    avg_val = round(sum(scores) / total_cnt, 1) if scores else 0.0
    max_val = round(max(scores), 1) if scores else 0.0
    min_val = round(min(scores), 1) if scores else 0.0
    tanggal_cetak = datetime.now().strftime("%d-%m-%Y %H:%M:%S WIB")

    sorted_years = sorted(discovered_years, reverse=True)

    return {
        "success": True,
        "metadata": {
            "kelas": raw_kelas or "all",
            "kelas_nama": kelas_label,
            "semester": sem_filter_key or "all",
            "semester_label": sem_meta_label,
            "tahun_ajaran": ay_filter or "all",
            "tahun_ajaran_label": ay_meta_label,
            "mata_pelajaran": raw_mapel or "all",
            "mata_pelajaran_nama": mapel_label,
            "kategori_nilai": kat_filter or "all",
            "kategori_label": kat_meta_label,
            "tanggal_cetak": tanggal_cetak,
        },
        "summary": {
            "total": total_cnt,
            "total_catatan": total_cnt,
            "total_records": total_cnt,
            "total_santri": len(unique_santri_ids),
            "rata_rata": avg_val,
            "tertinggi": max_val,
            "terendah": min_val,
            "predikat_a": pred_counts["A"],
            "predikat_b": pred_counts["B"],
            "predikat_c": pred_counts["C"],
            "predikat_d": pred_counts["D"],
            "kategori_tersedia": KATEGORI_VALID,
        },
        "columns": list(EXPORT_COLUMNS),
        "rows": rows,
        "preview_rows": preview_rows,
        "data": formatted_items,
        "filters": {
            "kelas_options": (
                [{"id": wali_child_kelas_id or 0, "nama_kelas": kelas_label}]
                if role in ("wali", "wali_santri")
                else (
                    [{"id": santri_auth_kelas_id, "nama_kelas": kelas_label}]
                    if role in ("santri", "santri_putra", "santri_putri") and santri_auth_kelas_id and santri_auth_kelas_id > 0
                    else [{"id": k.id, "nama_kelas": k.nama_kelas} for k in all_kelas]
                )
            ),
            "mata_pelajaran_options": [{"id": m.id, "kode": m.kode, "nama": m.nama} for m in all_mapel],
            "semester_options": [
                {"value": "ganjil", "label": "Semester Ganjil"},
                {"value": "genap", "label": "Semester Genap"},
            ],
            "tahun_ajaran_options": sorted_years,
        },
    }


@router.get("/grades")
@router.get("/grades/")
async def get_academic_grades(
    kelas: Optional[str] = Query(None, description="ID kelas, nama kelas, atau 'all'"),
    kelas_id: Optional[str] = Query(None, description="Alias ID kelas"),
    semester: Optional[str] = Query(None, description="ganjil, genap, atau 'all'"),
    semester_type: Optional[str] = Query(None, description="Alias parameter semester"),
    tahun_ajaran: Optional[str] = Query(None, description="Format YYYY/YYYY (misal 2026/2027) atau 'all'"),
    academic_year: Optional[str] = Query(None, description="Alias parameter tahun_ajaran"),
    mata_pelajaran: Optional[str] = Query(None, description="ID mapel, nama/kode mapel, atau 'all'"),
    mapel_id: Optional[str] = Query(None, description="Alias ID mata pelajaran"),
    mata_pelajaran_id: Optional[str] = Query(None, description="Alias ID mata pelajaran"),
    kategori_nilai: Optional[str] = Query(None, description="Filter kategori nilai"),
    jenis_ujian: Optional[str] = Query(None, description="Alias jenis ujian / kategori nilai"),
    santri_id: Optional[str] = Query(None, description="Filter santri"),
    guru_id: Optional[str] = Query(None, description="Filter guru"),
    search: Optional[str] = Query(None, description="Pencarian nama santri, NIS, guru, atau mapel"),
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """
    Rekapitulasi Laporan Nilai Akademik & Ujian (JOIN Santri, Guru, Mata Pelajaran, Kelas, NilaiSantri).
    Mendukung filter kelas, semester, tahun_ajaran, mata_pelajaran, kategori_nilai, dan pencarian.
    """
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    return await build_academic_grades_report(
        db=db,
        role=role,
        user_id=user_id,
        kelas=kelas,
        kelas_id=kelas_id,
        semester=semester,
        semester_type=semester_type,
        tahun_ajaran=tahun_ajaran,
        academic_year=academic_year,
        mata_pelajaran=mata_pelajaran,
        mapel_id=mapel_id,
        mata_pelajaran_id=mata_pelajaran_id,
        kategori_nilai=kategori_nilai or jenis_ujian,
        santri_id=santri_id,
        guru_id=guru_id,
        search=search,
    )


@router.get("/grades/export")
@router.get("/grades/export/")
async def export_academic_grades(
    kelas: Optional[str] = Query(None, description="ID kelas, nama kelas, atau 'all'"),
    kelas_id: Optional[str] = Query(None, description="Alias ID kelas"),
    semester: Optional[str] = Query(None, description="ganjil, genap, atau 'all'"),
    semester_type: Optional[str] = Query(None, description="Alias parameter semester"),
    tahun_ajaran: Optional[str] = Query(None, description="Format YYYY/YYYY atau 'all'"),
    academic_year: Optional[str] = Query(None, description="Alias parameter tahun_ajaran"),
    mata_pelajaran: Optional[str] = Query(None, description="ID mapel, nama/kode mapel, atau 'all'"),
    mapel_id: Optional[str] = Query(None, description="Alias ID mata pelajaran"),
    mata_pelajaran_id: Optional[str] = Query(None, description="Alias ID mata pelajaran"),
    kategori_nilai: Optional[str] = Query(None, description="Filter kategori nilai"),
    jenis_ujian: Optional[str] = Query(None, description="Alias jenis ujian / kategori nilai"),
    santri_id: Optional[str] = Query(None, description="Filter santri"),
    guru_id: Optional[str] = Query(None, description="Filter guru"),
    search: Optional[str] = Query(None, description="Pencarian nama santri, NIS, guru, atau mapel"),
    format: Optional[str] = Query("csv", description="Format ekspor: csv atau pdf"),
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """
    Ekspor Laporan Rekapitulasi Nilai Akademik & Ujian dalam format PDF atau CSV.
    Kolom output meliputi Nama Siswa, Nama Guru, Mata Pelajaran, Semester, Tahun Ajaran, dan Nilai (Angka/Huruf).
    """
    fmt = (_clean_optional_str(format) or "csv").lower()
    if fmt not in ("csv", "pdf"):
        raise HTTPException(
            status_code=400,
            detail="Format ekspor tidak valid. Gunakan: csv atau pdf.",
        )

    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    report = await build_academic_grades_report(
        db=db,
        role=role,
        user_id=user_id,
        kelas=kelas,
        kelas_id=kelas_id,
        semester=semester,
        semester_type=semester_type,
        tahun_ajaran=tahun_ajaran,
        academic_year=academic_year,
        mata_pelajaran=mata_pelajaran,
        mapel_id=mapel_id,
        mata_pelajaran_id=mata_pelajaran_id,
        kategori_nilai=kategori_nilai or jenis_ujian,
        santri_id=santri_id,
        guru_id=guru_id,
        search=search,
    )

    meta = report["metadata"]
    summary = report["summary"]
    columns: List[str] = report["columns"]
    rows: List[List[Any]] = report["rows"]

    slug_sem = str(meta["semester"]).upper()
    slug_ay = str(meta["tahun_ajaran"]).replace("/", "-")
    today_slug = date.today().isoformat()
    judul = "REKAPITULASI LAPORAN NILAI AKADEMIK & UJIAN SANTRI"

    if fmt == "pdf":
        metadata_pairs = [
            ("Kelas / Rombel", str(meta["kelas_nama"])),
            ("Semester", str(meta["semester_label"])),
            ("Tahun Ajaran", str(meta["tahun_ajaran_label"])),
            ("Mata Pelajaran", str(meta["mata_pelajaran_nama"])),
            ("Kategori Penilaian", str(meta["kategori_label"])),
            ("Tanggal Cetak", str(meta["tanggal_cetak"])),
        ]
        summary_pairs = [
            ("Total Catatan Nilai", summary["total"]),
            ("Jumlah Santri Tercatat", summary["total_santri"]),
            ("Rata-rata Nilai", summary["rata_rata"]),
            ("Nilai Tertinggi", summary["tertinggi"]),
            ("Nilai Terendah", summary["terendah"]),
            ("Distribusi Predikat A / B / C / D", f"{summary['predikat_a']} / {summary['predikat_b']} / {summary['predikat_c']} / {summary['predikat_d']}"),
        ]
        pdf_bytes = build_attendance_report_pdf(
            title=judul,
            subtitle=f"Pesantren AI System - {meta['semester_label']} • TA {meta['tahun_ajaran_label']}",
            metadata=metadata_pairs,
            columns=columns,
            rows=rows,
            summary_items=summary_pairs,
            empty_message="Tidak ada data nilai akademik pada parameter filter yang dipilih.",
            summary_title="RINGKASAN REKAP NILAI AKADEMIK",
        )
        filename = f"Rekap_Nilai_Akademik_{slug_sem}_{slug_ay}_{today_slug}.pdf"
        return Response(
            content=pdf_bytes,
            media_type="application/pdf",
            headers={"Content-Disposition": f'attachment; filename="{filename}"'},
        )

    # CSV Format (UTF-8 BOM + proper csv.writer escaping)
    buf = io.StringIO()
    writer = csv.writer(buf, lineterminator="\r\n", quoting=csv.QUOTE_MINIMAL)
    writer.writerow([judul])
    writer.writerow(["KELAS / ROMBEL", meta["kelas_nama"]])
    writer.writerow(["SEMESTER", meta["semester_label"]])
    writer.writerow(["TAHUN AJARAN", meta["tahun_ajaran_label"]])
    writer.writerow(["MATA PELAJARAN", meta["mata_pelajaran_nama"]])
    writer.writerow(["KATEGORI PENILAIAN", meta["kategori_label"]])
    writer.writerow(["TANGGAL CETAK", meta["tanggal_cetak"]])
    writer.writerow([])
    writer.writerow(columns)
    for row in rows:
        writer.writerow(row)

    writer.writerow([])
    writer.writerow(["RINGKASAN REKAP NILAI AKADEMIK"])
    writer.writerow(["Total Catatan Nilai", summary["total"]])
    writer.writerow(["Jumlah Santri Tercatat", summary["total_santri"]])
    writer.writerow(["Rata-rata Nilai", summary["rata_rata"]])
    writer.writerow(["Nilai Tertinggi", summary["tertinggi"]])
    writer.writerow(["Nilai Terendah", summary["terendah"]])

    csv_content = "\uFEFF" + buf.getvalue()
    filename = f"Rekap_Nilai_Akademik_{slug_sem}_{slug_ay}_{today_slug}.csv"
    return Response(
        content=csv_content.encode("utf-8"),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@router.post("/grades", status_code=201)
@router.post("/grades/", status_code=201)
async def create_academic_grade_alias(
    req: NilaiSantriCreateRequest,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    from app.api.v1.endpoints.nilai import create_nilai

    return await create_nilai(req=req, credentials=credentials, db=db)


@router.put("/grades/{id}")
async def update_academic_grade_alias(
    id: int,
    req: NilaiSantriUpdateRequest,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    from app.api.v1.endpoints.nilai import update_nilai

    return await update_nilai(id=id, req=req, credentials=credentials, db=db)


@router.delete("/grades/{id}")
async def delete_academic_grade_alias(
    id: int,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    from app.api.v1.endpoints.nilai import delete_nilai

    return await delete_nilai(id=id, credentials=credentials, db=db)
