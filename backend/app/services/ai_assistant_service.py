"""
Pesantren AI System - AI Assistant Query & RBAC Service
Menangani normalisasi pertanyaan bahasa Indonesia baku, ekstraksi entitas (kelas,
nama santri/NIS, tanggal), kueri terparameterisasi SQLAlchemy ke PostgreSQL,
serta penegakan RBAC ketat per role pengguna yang terotentikasi dari JWT + DB.
"""
from datetime import date, datetime, timedelta
import re
from typing import Any, Dict, List, Optional, Sequence, Tuple

from fastapi import HTTPException, status
from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.models import (
    AbsensiGuru,
    AbsensiSantri,
    FaceEmbedding,
    Guru,
    Jadwal,
    KameraCCTV,
    Kelas,
    MataPelajaran,
    Role,
    Santri,
    StatusKehadiran,
    User,
    UserStatus,
    Wali,
)

HARI_MAP = {
    0: "senin",
    1: "selasa",
    2: "rabu",
    3: "kamis",
    4: "jumat",
    5: "sabtu",
    6: "minggu",
}

BULAN_ID = [
    "",
    "Januari",
    "Februari",
    "Maret",
    "April",
    "Mei",
    "Juni",
    "Juli",
    "Agustus",
    "September",
    "Oktober",
    "November",
    "Desember",
]

SUGGESTIONS_BY_ROLE: Dict[str, List[str]] = {
    "admin": [
        "Tampilkan rekap presensi hari ini.",
        "Siapa saja yang sudah hadir hari ini?",
        "Berapa jumlah santri yang tidak hadir atau terlambat hari ini?",
        "Bagaimana status kamera CCTV AI saat ini?",
        "Berapa jumlah total santri dan guru aktif?",
    ],
    "guru": [
        "Apa jadwal mengajar saya hari ini?",
        "Bagaimana kehadiran santri di kelas binaan saya hari ini?",
        "Apakah presensi guru saya hari ini sudah tercatat?",
    ],
    "santri": [
        "Bagaimana status presensi saya hari ini?",
        "Jam berapa saya terdeteksi hadir oleh kamera AI?",
        "Apa jadwal belajar saya hari ini?",
        "Apakah data biometrik wajah saya sudah terdaftar?",
    ],
    "wali": [
        "Apakah anak saya sudah tercatat hadir hari ini?",
        "Jam berapa anak saya terdeteksi oleh kamera AI?",
        "Apa jadwal pelajaran anak saya hari ini?",
    ],
}

SENSITIVE_OR_GLOBAL_BLOCK_TERMS = [
    "password",
    "kata sandi",
    "token",
    "secret",
    "gaji",
    "keuangan",
    "audit log",
    "semua akun",
    "semua pengguna",
]

GLOBAL_SCOPE_TERMS = [
    "seluruh pesantren",
    "seluruh pondok",
    "semua kelas",
    "semua santri",
    "seluruh santri",
    "lintas kelas",
    "rekap global",
    "pondok hari ini",
]

NON_NAME_STOPWORDS = {
    "saya",
    "aku",
    "kami",
    "anda",
    "anak",
    "anak saya",
    "putra saya",
    "putri saya",
    "ananda",
    "santri",
    "siswa",
    "murid",
    "guru",
    "semua",
    "seluruh",
    "siapa",
    "yang",
    "ada",
    "jumlah",
    "total",
    "berapa",
    "rekap",
    "status",
    "presensi",
    "kehadiran",
    "absensi",
    "hari",
    "hari ini",
    "kemarin",
    "kelas",
}


def format_tanggal_id(d: date) -> str:
    """Format date as '19 Desember 2026' in formal Indonesian."""
    return f"{d.day} {BULAN_ID[d.month]} {d.year}"


def normalize_role_key(raw_role: Optional[str]) -> str:
    role = (raw_role or "").strip().lower()
    if role in ("wali", "wali_santri"):
        return "wali"
    if role in ("guru", "dewan_guru"):
        return "guru"
    return role


def normalize_question(text: str) -> str:
    """Normalize Indonesian text: lowercase, strip punctuation, collapse whitespace."""
    cleaned = (text or "").lower().strip()
    cleaned = re.sub(r"[^\w\s\-]", " ", cleaned)
    cleaned = re.sub(r"\s+", " ", cleaned).strip()
    return cleaned


def parse_target_date(norm_q: str) -> Tuple[date, str]:
    """Extract target date ('hari ini' vs 'kemarin')."""
    if re.search(r"\b(kemarin|semalam)\b", norm_q):
        return date.today() - timedelta(days=1), "kemarin"
    return date.today(), "hari ini"


def has_any_phrase(text: str, phrases: Sequence[str]) -> bool:
    for p in phrases:
        if " " in p:
            if p in text:
                return True
        else:
            if re.search(rf"\b{re.escape(p)}\b", text):
                return True
    return False


def _clean_extracted_fragment(fragment: str) -> str:
    frag = re.sub(
        r"\b(hari ini|kemarin|semalam|sekarang|di kelas.*|kelas .*|sudah|belum|tidak|tercatat|hadir|masuk|terlambat|telat|izin|sakit|alpha|alpa)\b.*$",
        "",
        fragment,
    )
    return re.sub(r"\s+", " ", frag).strip(" -_.")


async def extract_class_mention(
    norm_q: str, db: AsyncSession
) -> Tuple[Optional[Kelas], Optional[str]]:
    """
    Detect if the user mentions a class (e.g. 'di kelas 10A' or an existing Kelas row).
    Returns (matched_kelas_row, raw_class_label_if_mentioned).
    """
    all_kelas = (await db.execute(select(Kelas))).scalars().all()
    sorted_kelas = sorted(all_kelas, key=lambda k: len(k.nama_kelas or ""), reverse=True)

    for k in sorted_kelas:
        nama_norm = normalize_question(k.nama_kelas or "")
        if nama_norm and re.search(rf"\b{re.escape(nama_norm)}\b", norm_q):
            return k, k.nama_kelas

    m = re.search(r"\bkelas\s+([a-z0-9][a-z0-9\- ]{0,18})", norm_q)
    if m:
        candidate = _clean_extracted_fragment(m.group(1))
        if candidate and candidate not in {"binaan", "saya", "yang", "ini", "tersebut", "lain", "semua"}:
            for k in sorted_kelas:
                if normalize_question(k.nama_kelas or "") == candidate:
                    return k, k.nama_kelas
            return None, candidate.upper()

    return None, None


async def extract_student_query(
    norm_q: str, db: AsyncSession
) -> Tuple[Optional[str], List[Santri]]:
    """
    Detect if user asks about a specific student by name or NIS.
    Returns (extracted_query_string, matched_santri_list).
    """
    candidate: Optional[str] = None
    blocked_words = {
        "saya",
        "aku",
        "kami",
        "anda",
        "anak",
        "putra",
        "putri",
        "ananda",
        "guru",
        "ustadz",
        "ustadzah",
        "presensi",
        "absen",
        "absensi",
        "kehadiran",
        "rekap",
        "jadwal",
        "kamera",
        "cctv",
        "semua",
        "seluruh",
    }

    patterns = [
        r"\b(?:santri|siswa|murid)\s+(?:yang\s+)?(?:bernama|nama(?:nya)?)\s+([a-z0-9_\- ]+)",
        r"\batas\s+nama\s+([a-z0-9_\- ]+)",
        r"\bnis\s+([a-z0-9_\-]+)",
        r"\b(?:apakah|cek|status(?:\s+kehadiran)?)\s+(?:santri\s+)?([a-z0-9_\- ]+?)\s+(?:sudah|belum|tidak|tercatat|hadir|masuk|terlambat|telat|izin|sakit)\b",
    ]
    for pat in patterns:
        m = re.search(pat, norm_q)
        if m:
            cleaned = _clean_extracted_fragment(m.group(1))
            tokens = set(cleaned.split())
            if (
                cleaned
                and cleaned not in NON_NAME_STOPWORDS
                and len(cleaned) >= 2
                and not (tokens & blocked_words)
            ):
                candidate = cleaned
                break

    if candidate:
        # Parameterized SQLAlchemy lookup (aman dari SQL injection)
        res = await db.execute(
            select(Santri).where(
                Santri.is_active == True,  # noqa: E712
                or_(
                    func.lower(Santri.nama_lengkap).contains(candidate.lower()),
                    func.lower(Santri.nis) == candidate.lower(),
                ),
            )
        )
        return candidate, list(res.scalars().all())

    # Fallback: match existing santri name/NIS directly only when asking personal attendance check
    if has_any_phrase(norm_q, ["apakah", "status", "hadir", "tercatat", "masuk", "terlambat", "telat"]):
        all_santri = (await db.execute(select(Santri).where(Santri.is_active == True))).scalars().all()  # noqa: E712
        for s in sorted(all_santri, key=lambda item: len(item.nama_lengkap or ""), reverse=True):
            nama_norm = normalize_question(s.nama_lengkap or "")
            nis_norm = normalize_question(s.nis or "")
            if nama_norm and len(nama_norm) >= 3 and re.search(rf"\b{re.escape(nama_norm)}\b", norm_q):
                return s.nama_lengkap, [s]
            if nis_norm and len(nis_norm) >= 3 and re.search(rf"\b{re.escape(nis_norm)}\b", norm_q):
                return s.nis, [s]

    return None, []


def detect_intent(
    norm_q: str,
    mentioned_class_label: Optional[str],
    student_candidate: Optional[str],
) -> str:
    """Classify formal Indonesian question into deterministic intent."""
    if has_any_phrase(norm_q, SENSITIVE_OR_GLOBAL_BLOCK_TERMS):
        return "SENSITIVE_DATA"

    is_self = bool(re.search(r"\b(saya|aku|pribadi)\b", norm_q))
    is_child = bool(re.search(r"\b(anak saya|putra saya|putri saya|ananda|putra putri)\b", norm_q))

    if has_any_phrase(norm_q, ["kamera", "cctv", "live feed", "stream"]):
        return "CAMERA_STATUS"

    if has_any_phrase(norm_q, ["jadwal", "mengajar", "pelajaran", "halaqah", "mapel", "kbm"]):
        return "SCHEDULE"

    if has_any_phrase(norm_q, ["biometrik", "wajah", "embedding", "face enrollment"]):
        return "BIOMETRIC_STATUS"

    if student_candidate and has_any_phrase(
        norm_q, ["hadir", "masuk", "presensi", "absensi", "tercatat", "terlambat", "telat", "izin", "sakit", "alpha", "alpa", "status", "apakah"]
    ):
        return "CHECK_STUDENT_ATTENDANCE"

    if (is_self or is_child) and has_any_phrase(
        norm_q, ["presensi", "absen", "absensi", "hadir", "masuk", "jam", "terdeteksi", "status", "terlambat", "telat"]
    ):
        return "SELF_OR_CHILD_ATTENDANCE"

    # Absent / not present / late queries (unless asking strictly about self/child above)
    asks_absent_or_late = has_any_phrase(
        norm_q,
        [
            "tidak hadir",
            "belum hadir",
            "belum masuk",
            "belum tercatat",
            "belum terdeteksi",
            "alpha",
            "alpa",
            "terlambat",
            "telat",
            "mangkir",
        ],
    ) or (
        bool(re.search(r"\babsen\b", norm_q))
        and not has_any_phrase(norm_q, ["sudah absen", "rekap", "ringkasan", "laporan"])
    )
    if asks_absent_or_late and not is_self and not is_child:
        return "LIST_ABSENT_OR_LATE"

    # Who is present ("Siapa saja yang sudah hadir hari ini di kelas 10A?")
    asks_who = has_any_phrase(norm_q, ["siapa", "daftar", "nama nama", "nama santri"])
    asks_present = has_any_phrase(norm_q, ["sudah hadir", "hadir", "masuk", "tercatat hadir"])
    if asks_who and asks_present and not is_self and not is_child:
        return "LIST_PRESENT"

    # Master statistics ("Berapa jumlah total santri dan guru aktif?")
    has_attendance_terms = has_any_phrase(norm_q, ["hadir", "presensi", "absensi", "terlambat", "tidak hadir"])
    asks_master = has_any_phrase(
        norm_q, ["total santri", "jumlah santri", "jumlah guru", "total guru", "total kelas", "data master", "statistik pondok"]
    )
    if (asks_master and not has_attendance_terms) or (
        has_any_phrase(norm_q, ["berapa", "jumlah", "total"])
        and has_any_phrase(norm_q, ["guru", "asatidz", "kelas", "rombel", "wali"])
        and not has_attendance_terms
    ):
        return "MASTER_STATS"

    # Recap / summary / counts ("Tampilkan rekap presensi hari ini", "Bagaimana rekap kehadiran santri hari ini?")
    if has_any_phrase(norm_q, ["rekap", "ringkasan", "laporan", "persentase"]) and has_any_phrase(
        norm_q, ["presensi", "kehadiran", "absensi", "hadir"]
    ):
        return "ATTENDANCE_RECAP"
    if has_any_phrase(norm_q, ["presensi hari ini", "kehadiran hari ini", "hadir hari ini", "presensi kemarin", "kehadiran kemarin"]):
        return "ATTENDANCE_RECAP"
    if mentioned_class_label and has_any_phrase(norm_q, ["hadir", "presensi", "kehadiran", "absensi"]):
        return "ATTENDANCE_RECAP"

    return "UNKNOWN"


def _polite_rbac_denial(role_label: str, scope_description: str) -> Dict[str, Any]:
    return {
        "jawaban": (
            f"Mohon maaf, Anda hanya dapat menanyakan informasi yang sesuai dengan peran dan tugas Anda. "
            f"Sebagai {role_label}, Anda hanya berhak mengakses {scope_description}."
        ),
        "data": {"access_denied": True, "role": role_label},
    }


def _format_absen_status(absen: AbsensiSantri) -> str:
    raw = getattr(absen.status, "value", str(absen.status)).lower()
    mapping = {
        "hadir": "Hadir",
        "terlambat": "Terlambat",
        "tidak_hadir": "Tidak Hadir",
        "izin": "Izin",
        "sakit": "Sakit",
    }
    return mapping.get(raw, raw.capitalize())


async def resolve_authenticated_user(
    user_id: int, db: AsyncSession
) -> Tuple[User, str]:
    """Load current user & canonical role strictly from PostgreSQL."""
    row = (
        await db.execute(
            select(User, Role.nama)
            .join(Role, User.role_id == Role.id)
            .where(User.id == user_id)
        )
    ).first()
    if not row:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Akun pengguna tidak ditemukan di sistem.",
        )
    user_obj, role_name = row
    if user_obj.status != UserStatus.ACTIVE:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda belum aktif atau sedang dinonaktifkan.",
        )
    return user_obj, normalize_role_key(role_name)


# ==============================================================================
# HELPER QUERY BUILDER BERBASIS SCOPE KELAS / SANTRI
# ==============================================================================
async def _query_santri_scope_attendance(
    db: AsyncSession,
    target_date: date,
    date_label: str,
    kelas_obj: Optional[Kelas] = None,
    allowed_kelas_ids: Optional[List[int]] = None,
    mode: str = "recap",  # 'recap' | 'list_present' | 'list_absent_late'
    scope_title: str = "Pondok Pesantren",
) -> Dict[str, Any]:
    santri_stmt = select(Santri).where(Santri.is_active == True)  # noqa: E712
    if kelas_obj is not None:
        santri_stmt = santri_stmt.where(Santri.kelas_id == kelas_obj.id)
    elif allowed_kelas_ids is not None:
        if not allowed_kelas_ids:
            return {
                "jawaban": "Saat ini belum ada kelas binaan yang terhubung pada jadwal Anda.",
                "data": {"total_santri": 0},
            }
        santri_stmt = santri_stmt.where(Santri.kelas_id.in_(allowed_kelas_ids))

    santri_list = list((await db.execute(santri_stmt.order_by(Santri.nama_lengkap.asc()))).scalars().all())
    santri_ids = [s.id for s in santri_list]
    total_santri = len(santri_list)

    if total_santri == 0:
        kelas_note = f" pada Kelas {kelas_obj.nama_kelas}" if kelas_obj else ""
        return {
            "jawaban": f"Belum terdapat data santri aktif{kelas_note} di database PostgreSQL.",
            "data": {"total_santri": 0, "tanggal": str(target_date)},
        }

    absensi_res = await db.execute(
        select(AbsensiSantri).where(
            AbsensiSantri.tanggal == target_date,
            AbsensiSantri.santri_id.in_(santri_ids),
        )
    )
    records = list(absensi_res.scalars().all())
    rec_by_santri = {r.santri_id: r for r in records}

    # Lookup class names for readable display
    kelas_map: Dict[int, str] = {}
    k_ids = {s.kelas_id for s in santri_list if s.kelas_id}
    if k_ids:
        k_rows = (await db.execute(select(Kelas).where(Kelas.id.in_(list(k_ids))))).scalars().all()
        kelas_map = {k.id: k.nama_kelas for k in k_rows}

    hadir_tepat: List[str] = []
    terlambat: List[str] = []
    izin_sakit: List[str] = []
    tidak_hadir: List[str] = []

    for s in santri_list:
        rec = rec_by_santri.get(s.id)
        k_label = f" - {kelas_map[s.kelas_id]}" if s.kelas_id and s.kelas_id in kelas_map else ""
        if rec is None or rec.status == StatusKehadiran.TIDAK_HADIR:
            tidak_hadir.append(f"{s.nama_lengkap} (NIS: {s.nis}{k_label})")
        elif rec.status == StatusKehadiran.HADIR:
            jam = rec.waktu_masuk.strftime("%H:%M WIB") if rec.waktu_masuk else "-"
            hadir_tepat.append(f"{s.nama_lengkap} (NIS: {s.nis}{k_label}, {jam})")
        elif rec.status == StatusKehadiran.TERLAMBAT:
            jam = rec.waktu_masuk.strftime("%H:%M WIB") if rec.waktu_masuk else "-"
            terlambat.append(f"{s.nama_lengkap} (NIS: {s.nis}{k_label}, Terlambat {jam})")
        elif rec.status in (StatusKehadiran.IZIN, StatusKehadiran.SAKIT):
            st = _format_absen_status(rec)
            izin_sakit.append(f"{s.nama_lengkap} (NIS: {s.nis}{k_label}, {st})")

    total_hadir = len(hadir_tepat) + len(terlambat)
    persen = round((total_hadir / total_santri) * 100, 1) if total_santri > 0 else 0.0
    tgl_str = format_tanggal_id(target_date)
    header_scope = f"Kelas {kelas_obj.nama_kelas}" if kelas_obj else scope_title

    if mode == "list_present":
        present_all = hadir_tepat + terlambat
        if not present_all:
            return {
                "jawaban": f"Belum ada santri di {header_scope} yang tercatat hadir {date_label} ({tgl_str}). Total santri aktif: {total_santri} santri.",
                "data": {"tanggal": str(target_date), "hadir": 0, "total_santri": total_santri},
            }
        lines = [f"• {item}" for item in present_all[:15]]
        extra = f"\n...dan {len(present_all) - 15} santri lainnya." if len(present_all) > 15 else ""
        return {
            "jawaban": (
                f"Daftar Santri Hadir di {header_scope} ({date_label}, {tgl_str}):\n"
                f"Total hadir: {len(present_all)} dari {total_santri} santri aktif.\n\n"
                + "\n".join(lines)
                + extra
            ),
            "data": {"tanggal": str(target_date), "hadir": len(present_all), "total_santri": total_santri},
        }

    if mode == "list_absent_late":
        parts = [
            f"Ringkasan Santri Tidak Hadir & Terlambat di {header_scope} ({date_label}, {tgl_str}):\n",
            f"• Terlambat: {len(terlambat)} santri",
            f"• Izin / Sakit: {len(izin_sakit)} santri",
            f"• Belum Hadir / Tidak Hadir: {len(tidak_hadir)} santri",
            f"• Total Hadir Tepat Waktu: {len(hadir_tepat)} dari {total_santri} santri",
        ]
        if terlambat:
            parts.append("\nDaftar Terlambat:")
            parts.extend([f"• {item}" for item in terlambat[:10]])
        if tidak_hadir:
            parts.append("\nDaftar Belum / Tidak Hadir:")
            parts.extend([f"• {item}" for item in tidak_hadir[:10]])
            if len(tidak_hadir) > 10:
                parts.append(f"...dan {len(tidak_hadir) - 10} santri lainnya.")
        return {
            "jawaban": "\n".join(parts),
            "data": {
                "tanggal": str(target_date),
                "total_santri": total_santri,
                "terlambat": len(terlambat),
                "izin_sakit": len(izin_sakit),
                "tidak_hadir": len(tidak_hadir),
            },
        }

    # Default: 'recap'
    jawaban = (
        f"Rekap Presensi {header_scope} ({date_label}, {tgl_str}):\n\n"
        f"• Total Santri Aktif: {total_santri} santri\n"
        f"• Hadir Total: {total_hadir} santri ({persen}%)\n"
        f"• Tepat Waktu: {len(hadir_tepat)} santri\n"
        f"• Terlambat: {len(terlambat)} santri\n"
        f"• Izin / Sakit: {len(izin_sakit)} santri\n"
        f"• Belum Terdeteksi / Tidak Hadir: {len(tidak_hadir)} santri"
    )
    return {
        "jawaban": jawaban,
        "data": {
            "tanggal": str(target_date),
            "total_santri": total_santri,
            "hadir": total_hadir,
            "tepat_waktu": len(hadir_tepat),
            "terlambat": len(terlambat),
            "izin_sakit": len(izin_sakit),
            "belum_hadir": len(tidak_hadir),
            "persentase": persen,
        },
    }


async def _format_student_check_response(
    santri_list: List[Santri],
    student_query: str,
    target_date: date,
    date_label: str,
    db: AsyncSession,
) -> Dict[str, Any]:
    if not santri_list:
        return {
            "jawaban": f"Data santri dengan nama atau NIS '{student_query}' tidak ditemukan di database PostgreSQL.",
            "data": {"found": False, "query": student_query},
        }

    tgl_str = format_tanggal_id(target_date)
    lines: List[str] = []
    for s in santri_list[:5]:
        kelas_nama = "-"
        if s.kelas_id:
            k_obj = (await db.execute(select(Kelas).where(Kelas.id == s.kelas_id))).scalar_one_or_none()
            if k_obj:
                kelas_nama = k_obj.nama_kelas

        absen = (
            await db.execute(
                select(AbsensiSantri).where(
                    AbsensiSantri.santri_id == s.id,
                    AbsensiSantri.tanggal == target_date,
                )
            )
        ).scalar_one_or_none()

        if absen:
            status_txt = _format_absen_status(absen)
            jam_txt = absen.waktu_masuk.strftime("%H:%M WIB") if absen.waktu_masuk else "-"
            lokasi_txt = absen.lokasi_kamera or "Kamera / Input Manual"
            lines.append(
                f"• {s.nama_lengkap} (NIS: {s.nis}, Kelas: {kelas_nama}): "
                f"Tercatat {status_txt} pada pukul {jam_txt} ({lokasi_txt})."
            )
        else:
            lines.append(
                f"• {s.nama_lengkap} (NIS: {s.nis}, Kelas: {kelas_nama}): "
                f"Belum tercatat hadir pada {date_label} ({tgl_str})."
            )

    return {
        "jawaban": f"Status Kehadiran Santri ({date_label}, {tgl_str}):\n\n" + "\n".join(lines),
        "data": {"found": True, "count": len(santri_list), "tanggal": str(target_date)},
    }


# ==============================================================================
# 1. ADMIN PROCESSOR (AKSES PENUH DATABASE POSTGRESQL)
# ==============================================================================
async def _process_admin(
    intent: str,
    target_date: date,
    date_label: str,
    kelas_obj: Optional[Kelas],
    mentioned_class: Optional[str],
    student_candidate: Optional[str],
    matched_students: List[Santri],
    db: AsyncSession,
) -> Dict[str, Any]:
    if mentioned_class and kelas_obj is None and intent in ("LIST_PRESENT", "LIST_ABSENT_OR_LATE", "ATTENDANCE_RECAP"):
        existing_classes = (await db.execute(select(Kelas.nama_kelas).where(Kelas.is_active == True))).scalars().all()  # noqa: E712
        avail_note = (
            f" Kelas yang terdaftar saat ini: {', '.join(existing_classes)}."
            if existing_classes
            else " Saat ini belum ada rombel kelas yang dibuat di tabel kelas."
        )
        return {
            "jawaban": f"Kelas '{mentioned_class}' tidak ditemukan di database PostgreSQL.{avail_note}",
            "data": {"kelas_found": False, "kelas_query": mentioned_class},
        }

    if intent == "CHECK_STUDENT_ATTENDANCE":
        return await _format_student_check_response(
            matched_students, student_candidate or "", target_date, date_label, db
        )

    if intent == "LIST_PRESENT":
        return await _query_santri_scope_attendance(
            db, target_date, date_label, kelas_obj=kelas_obj, mode="list_present"
        )

    if intent == "LIST_ABSENT_OR_LATE":
        return await _query_santri_scope_attendance(
            db, target_date, date_label, kelas_obj=kelas_obj, mode="list_absent_late"
        )

    if intent == "ATTENDANCE_RECAP":
        return await _query_santri_scope_attendance(
            db, target_date, date_label, kelas_obj=kelas_obj, mode="recap"
        )

    if intent == "MASTER_STATS":
        total_santri = (await db.execute(select(func.count(Santri.id)).where(Santri.is_active == True))).scalar() or 0  # noqa: E712
        total_guru = (await db.execute(select(func.count(Guru.id)).where(Guru.is_active == True))).scalar() or 0  # noqa: E712
        total_kelas = (await db.execute(select(func.count(Kelas.id)))).scalar() or 0
        total_wali = (await db.execute(select(func.count(Wali.id)))).scalar() or 0
        enrolled_faces = (await db.execute(select(func.count(Santri.id)).where(Santri.is_active == True, Santri.face_registered == True))).scalar() or 0  # noqa: E712

        return {
            "jawaban": (
                "Statistik Data Master Pondok Pesantren (PostgreSQL):\n\n"
                f"• Total Santri Aktif: {total_santri} santri ({enrolled_faces} wajah terdaftar)\n"
                f"• Total Dewan Guru: {total_guru} asatidz\n"
                f"• Total Rombel Kelas: {total_kelas} kelas\n"
                f"• Relasi Wali Santri: {total_wali} wali"
            ),
            "data": {
                "total_santri": total_santri,
                "enrolled_faces": enrolled_faces,
                "total_guru": total_guru,
                "total_kelas": total_kelas,
                "total_wali": total_wali,
            },
        }

    if intent == "SCHEDULE":
        hari = HARI_MAP.get(target_date.weekday(), "senin")
        sched_stmt = select(Jadwal).where(Jadwal.hari == hari, Jadwal.is_active == True)  # noqa: E712
        if kelas_obj:
            sched_stmt = sched_stmt.where(Jadwal.kelas_id == kelas_obj.id)
        schedules = list((await db.execute(sched_stmt)).scalars().all())
        if not schedules:
            return {
                "jawaban": f"Belum ada jadwal KBM aktif pada hari {hari.capitalize()} ({format_tanggal_id(target_date)}).",
                "data": {"total_jadwal": 0},
            }
        items: List[str] = []
        for j in schedules[:10]:
            g = (await db.execute(select(Guru).where(Guru.id == j.guru_id))).scalar_one_or_none()
            mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
            k = (await db.execute(select(Kelas).where(Kelas.id == j.kelas_id))).scalar_one_or_none()
            items.append(
                f"• {mp.nama if mp else '-'} ({k.nama_kelas if k else '-'}) - {g.nama_lengkap if g else '-'} "
                f"| {j.jam_mulai.strftime('%H:%M')}-{j.jam_selesai.strftime('%H:%M')} (R. {j.ruangan or '-'})"
            )
        return {
            "jawaban": f"Jadwal KBM & Halaqah ({hari.capitalize()}, {format_tanggal_id(target_date)}):\n\n" + "\n".join(items),
            "data": {"total_jadwal": len(schedules)},
        }

    if intent == "CAMERA_STATUS":
        cams = list((await db.execute(select(KameraCCTV))).scalars().all())
        aktif = sum(1 for c in cams if c.is_active)
        daftar = [
            f"• {c.nama} ({c.lokasi}) - Status: {getattr(c.status, 'value', str(c.status)).upper()}"
            for c in cams
        ]
        if not daftar:
            daftar = ["• Belum ada kamera CCTV yang terdaftar pada sistem."]
        return {
            "jawaban": f"Status Kamera CCTV & AI Vision ({aktif} dari {len(cams)} kamera aktif):\n\n" + "\n".join(daftar),
            "data": {"total_kamera": len(cams), "aktif": aktif},
        }

    return {
        "jawaban": (
            "Halo Administrator. Anda memiliki akses penuh terhadap seluruh data presensi dan master pesantren. "
            "Silakan ajukan pertanyaan dalam bahasa Indonesia baku, misalnya:\n\n"
            "• Tampilkan rekap presensi hari ini.\n"
            "• Siapa saja yang sudah hadir hari ini di kelas 10A?\n"
            "• Berapa jumlah santri yang tidak hadir atau terlambat hari ini?\n"
            "• Apakah santri bernama [Nama] sudah tercatat hadir hari ini?\n"
            "• Bagaimana status kamera CCTV AI saat ini?"
        ),
        "data": None,
    }


# ==============================================================================
# 2. GURU PROCESSOR (RBAC TERBATAS PADA KELAS AMPUAN & DATA PRIBADI GURU)
# ==============================================================================
async def _process_guru(
    intent: str,
    norm_q: str,
    user: User,
    target_date: date,
    date_label: str,
    kelas_obj: Optional[Kelas],
    mentioned_class: Optional[str],
    student_candidate: Optional[str],
    matched_students: List[Santri],
    db: AsyncSession,
) -> Dict[str, Any]:
    guru = (await db.execute(select(Guru).where(Guru.user_id == user.id))).scalar_one_or_none()
    role_scope_desc = "jadwal mengajar Anda, presensi pribadi Anda, serta kehadiran santri di kelas yang Anda ampu"

    # Blokir eksplisit akses lintas pondok / kamera / master data / sensitif
    if intent in ("CAMERA_STATUS", "MASTER_STATS", "SENSITIVE_DATA") or has_any_phrase(norm_q, GLOBAL_SCOPE_TERMS):
        return _polite_rbac_denial("Dewan Guru", role_scope_desc)

    if not guru:
        if intent in ("LIST_PRESENT", "LIST_ABSENT_OR_LATE", "ATTENDANCE_RECAP", "CHECK_STUDENT_ATTENDANCE"):
            return _polite_rbac_denial("Dewan Guru", role_scope_desc)
        return {
            "jawaban": (
                f"Profil Dewan Guru untuk akun '{user.nama_lengkap}' belum ditautkan ke tabel guru oleh Administrator. "
                "Silakan hubungi admin untuk menautkan profil mengajar Anda."
            ),
            "data": {"guru_linked": False},
        }

    allowed_kelas_ids = list(
        (await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == guru.id).distinct())).scalars().all()
    )

    if intent == "SCHEDULE":
        hari = HARI_MAP.get(target_date.weekday(), "senin")
        schedules = list(
            (
                await db.execute(
                    select(Jadwal).where(
                        Jadwal.guru_id == guru.id,
                        Jadwal.hari == hari,
                        Jadwal.is_active == True,  # noqa: E712
                    )
                )
            )
            .scalars()
            .all()
        )
        if not schedules:
            return {
                "jawaban": f"Ustadz/Ustadzah {guru.nama_lengkap}, Anda tidak memiliki jadwal mengajar pada hari {hari.capitalize()} ({format_tanggal_id(target_date)}).",
                "data": {"jadwal_count": 0},
            }
        daftar: List[str] = []
        for j in schedules:
            mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
            k = (await db.execute(select(Kelas).where(Kelas.id == j.kelas_id))).scalar_one_or_none()
            daftar.append(
                f"• {mp.nama if mp else '-'} di Kelas {k.nama_kelas if k else '-'} | "
                f"Pukul {j.jam_mulai.strftime('%H:%M')} - {j.jam_selesai.strftime('%H:%M')} (Ruang {j.ruangan or '-'})"
            )
        return {
            "jawaban": f"Jadwal Mengajar {guru.nama_lengkap} ({hari.capitalize()}, {format_tanggal_id(target_date)}):\n\n" + "\n".join(daftar),
            "data": {"jadwal_count": len(schedules)},
        }

    if intent == "SELF_OR_CHILD_ATTENDANCE":
        absen_guru = (
            await db.execute(
                select(AbsensiGuru).where(
                    AbsensiGuru.guru_id == guru.id,
                    AbsensiGuru.tanggal == target_date,
                )
            )
        ).scalar_one_or_none()
        if absen_guru and absen_guru.waktu:
            waktu = absen_guru.waktu.strftime("%H:%M WIB")
            return {
                "jawaban": f"Presensi {guru.nama_lengkap} pada {date_label} ({format_tanggal_id(target_date)}) tercatat HADIR pukul {waktu}.",
                "data": {"status": "hadir", "waktu": waktu},
            }
        return {
            "jawaban": f"Presensi {guru.nama_lengkap} untuk {date_label} ({format_tanggal_id(target_date)}) belum tercatat masuk.",
            "data": {"status": "belum_hadir"},
        }

    # Cek kelas bila menanyakan kelas spesifik
    if mentioned_class:
        if kelas_obj is None or kelas_obj.id not in allowed_kelas_ids:
            return _polite_rbac_denial("Dewan Guru", role_scope_desc)

    if intent == "CHECK_STUDENT_ATTENDANCE":
        if not allowed_kelas_ids:
            return _polite_rbac_denial("Dewan Guru", role_scope_desc)
        scoped_students = [s for s in matched_students if s.kelas_id in allowed_kelas_ids]
        if not scoped_students:
            return _polite_rbac_denial("Dewan Guru", role_scope_desc)
        return await _format_student_check_response(
            scoped_students, student_candidate or "", target_date, date_label, db
        )

    if intent in ("LIST_PRESENT", "LIST_ABSENT_OR_LATE", "ATTENDANCE_RECAP"):
        if not allowed_kelas_ids:
            return _polite_rbac_denial("Dewan Guru", role_scope_desc)
        mode_map = {
            "LIST_PRESENT": "list_present",
            "LIST_ABSENT_OR_LATE": "list_absent_late",
            "ATTENDANCE_RECAP": "recap",
        }
        return await _query_santri_scope_attendance(
            db,
            target_date,
            date_label,
            kelas_obj=kelas_obj,
            allowed_kelas_ids=allowed_kelas_ids,
            mode=mode_map[intent],
            scope_title="Kelas Binaan Anda",
        )

    return {
        "jawaban": (
            f"Ahlan wa Sahlan, {guru.nama_lengkap}. Sebagai Dewan Guru, Anda dapat menanyakan:\n\n"
            "• Apa jadwal mengajar saya hari ini?\n"
            "• Bagaimana kehadiran santri di kelas binaan saya hari ini?\n"
            "• Apakah presensi guru saya hari ini sudah tercatat?"
        ),
        "data": None,
    }


# ==============================================================================
# 3. SANTRI PROCESSOR (RBAC PRIVAT KETAT HANYA DATA DIRI SENDIRI)
# ==============================================================================
async def _process_santri(
    intent: str,
    user: User,
    target_date: date,
    date_label: str,
    mentioned_class: Optional[str],
    matched_students: List[Santri],
    db: AsyncSession,
) -> Dict[str, Any]:
    santri = (await db.execute(select(Santri).where(Santri.user_id == user.id))).scalar_one_or_none()
    if not santri:
        santri = (
            await db.execute(
                select(Santri).where(
                    or_(
                        Santri.nis == user.username,
                        func.lower(Santri.nis) == func.lower(user.username),
                    )
                )
            )
        ).scalar_one_or_none()

    role_scope_desc = "status presensi pribadi Anda, status pendaftaran wajah Anda, serta jadwal pelajaran kelas Anda sendiri"

    # Blokir ketat seluruh intent lintas siswa / kelas / global / kamera / master
    if intent in (
        "LIST_PRESENT",
        "LIST_ABSENT_OR_LATE",
        "ATTENDANCE_RECAP",
        "CAMERA_STATUS",
        "MASTER_STATS",
        "SENSITIVE_DATA",
    ) or mentioned_class is not None:
        return _polite_rbac_denial("Santri", role_scope_desc)

    if not santri:
        return {
            "jawaban": "Data profil Santri Anda belum tertaut di sistem. Silakan hubungi pengurus pondok.",
            "data": None,
        }

    if intent == "CHECK_STUDENT_ATTENDANCE":
        is_self_query = any(s.id == santri.id for s in matched_students)
        if not is_self_query:
            return _polite_rbac_denial("Santri", role_scope_desc)
        return await _format_student_check_response([santri], santri.nama_lengkap, target_date, date_label, db)

    if intent == "SELF_OR_CHILD_ATTENDANCE":
        return await _format_student_check_response([santri], santri.nama_lengkap, target_date, date_label, db)

    if intent == "BIOMETRIC_STATUS":
        fe = (
            await db.execute(
                select(FaceEmbedding).where(
                    FaceEmbedding.santri_id == santri.id,
                    FaceEmbedding.is_active == True,  # noqa: E712
                )
            )
        ).scalar_one_or_none()
        if fe or santri.face_registered:
            return {
                "jawaban": f"Data biometrik wajah Anda ({santri.nama_lengkap}, NIS: {santri.nis}) sudah TERDAFTAR dan AKTIF pada sistem pengenalan wajah.",
                "data": {"enrolled": True},
            }
        return {
            "jawaban": f"Data biometrik wajah Anda ({santri.nama_lengkap}, NIS: {santri.nis}) BELUM TERDAFTAR. Silakan hubungi admin pondok untuk registrasi wajah.",
            "data": {"enrolled": False},
        }

    if intent == "SCHEDULE":
        if not santri.kelas_id:
            return {
                "jawaban": f"Anda terdaftar atas nama {santri.nama_lengkap}, namun belum ditempatkan pada rombel kelas aktif.",
                "data": {"jadwal_count": 0},
            }
        hari = HARI_MAP.get(target_date.weekday(), "senin")
        kelas = (await db.execute(select(Kelas).where(Kelas.id == santri.kelas_id))).scalar_one_or_none()
        schedules = list(
            (
                await db.execute(
                    select(Jadwal).where(
                        Jadwal.kelas_id == santri.kelas_id,
                        Jadwal.hari == hari,
                        Jadwal.is_active == True,  # noqa: E712
                    )
                )
            )
            .scalars()
            .all()
        )
        if not schedules:
            return {
                "jawaban": f"Tidak ada jadwal pelajaran untuk Kelas {kelas.nama_kelas if kelas else '-'} pada hari {hari.capitalize()} ({format_tanggal_id(target_date)}).",
                "data": {"jadwal_count": 0},
            }
        daftar: List[str] = []
        for j in schedules:
            mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
            g = (await db.execute(select(Guru).where(Guru.id == j.guru_id))).scalar_one_or_none()
            daftar.append(
                f"• {mp.nama if mp else '-'} ({g.nama_lengkap if g else '-'}) | "
                f"{j.jam_mulai.strftime('%H:%M')} - {j.jam_selesai.strftime('%H:%M')} (R. {j.ruangan or '-'})"
            )
        return {
            "jawaban": f"Jadwal Pelajaran {santri.nama_lengkap} - Kelas {kelas.nama_kelas if kelas else '-'} ({hari.capitalize()}, {format_tanggal_id(target_date)}):\n\n" + "\n".join(daftar),
            "data": {"jadwal_count": len(schedules)},
        }

    return {
        "jawaban": (
            f"Assalamu'alaikum {santri.nama_lengkap} (NIS: {santri.nis}). "
            "Sebagai Santri, Anda dapat menanyakan informasi pribadi Anda:\n\n"
            "• Bagaimana status presensi saya hari ini?\n"
            "• Jam berapa saya terdeteksi hadir oleh kamera AI?\n"
            "• Apa jadwal belajar saya hari ini?\n"
            "• Apakah data biometrik wajah saya sudah terdaftar?"
        ),
        "data": None,
    }


# ==============================================================================
# 4. WALI SANTRI PROCESSOR (RBAC TERBATAS HANYA ANAK YANG DITAUTKAN)
# ==============================================================================
async def _process_wali(
    intent: str,
    user: User,
    target_date: date,
    date_label: str,
    mentioned_class: Optional[str],
    matched_students: List[Santri],
    db: AsyncSession,
) -> Dict[str, Any]:
    wali_records = list((await db.execute(select(Wali).where(Wali.user_id == user.id))).scalars().all())
    if not wali_records and user.no_telepon:
        wali_records = list((await db.execute(select(Wali).where(Wali.no_telepon == user.no_telepon))).scalars().all())

    role_scope_desc = "kehadiran dan jadwal belajar putra/putri Anda yang terdaftar pada akun perwalian ini"

    if intent in (
        "LIST_PRESENT",
        "LIST_ABSENT_OR_LATE",
        "ATTENDANCE_RECAP",
        "CAMERA_STATUS",
        "MASTER_STATS",
        "SENSITIVE_DATA",
    ) or mentioned_class is not None:
        return _polite_rbac_denial("Wali Santri", role_scope_desc)

    child_ids = [w.santri_id for w in wali_records if w.santri_id]
    if not child_ids:
        return {
            "jawaban": "Belum ada data santri yang tertaut dengan akun Wali Santri Anda. Hubungi administrator pondok untuk penautan.",
            "data": None,
        }

    children = list((await db.execute(select(Santri).where(Santri.id.in_(child_ids)))).scalars().all())

    if intent == "CHECK_STUDENT_ATTENDANCE":
        scoped_children = [s for s in matched_students if s.id in child_ids]
        if not scoped_children:
            return _polite_rbac_denial("Wali Santri", role_scope_desc)
        return await _format_student_check_response(scoped_children, scoped_children[0].nama_lengkap, target_date, date_label, db)

    if intent == "SELF_OR_CHILD_ATTENDANCE":
        return await _format_student_check_response(children, "", target_date, date_label, db)

    if intent == "BIOMETRIC_STATUS":
        status_lines = [
            f"• {c.nama_lengkap} (NIS: {c.nis}): {'Wajah Sudah Terdaftar' if c.face_registered else 'Belum Terdaftar'}"
            for c in children
        ]
        return {
            "jawaban": "Status Biometrik Wajah Putra/Putri Anda:\n\n" + "\n".join(status_lines),
            "data": {"anak_count": len(children)},
        }

    if intent == "SCHEDULE":
        hari = HARI_MAP.get(target_date.weekday(), "senin")
        blocks: List[str] = []
        for c in children:
            if not c.kelas_id:
                blocks.append(f"• {c.nama_lengkap}: Belum terdaftar pada kelas aktif.")
                continue
            kelas = (await db.execute(select(Kelas).where(Kelas.id == c.kelas_id))).scalar_one_or_none()
            schedules = list(
                (
                    await db.execute(
                        select(Jadwal).where(
                            Jadwal.kelas_id == c.kelas_id,
                            Jadwal.hari == hari,
                            Jadwal.is_active == True,  # noqa: E712
                        )
                    )
                )
                .scalars()
                .all()
            )
            if not schedules:
                blocks.append(f"• {c.nama_lengkap} (Kelas {kelas.nama_kelas if kelas else '-'}): Tidak ada jadwal pada hari {hari.capitalize()}.")
                continue
            sub_items: List[str] = []
            for j in schedules:
                mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
                sub_items.append(f"  - {mp.nama if mp else '-'} | {j.jam_mulai.strftime('%H:%M')} - {j.jam_selesai.strftime('%H:%M')}")
            blocks.append(f"• {c.nama_lengkap} (Kelas {kelas.nama_kelas if kelas else '-'}):\n" + "\n".join(sub_items))
        return {
            "jawaban": f"Jadwal Belajar Putra/Putri Anda ({hari.capitalize()}, {format_tanggal_id(target_date)}):\n\n" + "\n\n".join(blocks),
            "data": {"anak_count": len(children)},
        }

    return {
        "jawaban": (
            "Bapak/Ibu Wali Santri yang terhormat. Anda dapat menanyakan informasi terkait putra/putri Anda:\n\n"
            "• Apakah anak saya sudah tercatat hadir hari ini?\n"
            "• Jam berapa anak saya terdeteksi oleh kamera AI?\n"
            "• Apa jadwal pelajaran anak saya hari ini?"
        ),
        "data": None,
    }


# ==============================================================================
# ENTRYPOINT UTAMA UNTUK ENDPOINT /ask
# ==============================================================================
async def handle_assistant_question(
    question: str,
    user: User,
    role_key: str,
    db: AsyncSession,
) -> Dict[str, Any]:
    norm_q = normalize_question(question)
    target_date, date_label = parse_target_date(norm_q)
    kelas_obj, mentioned_class = await extract_class_mention(norm_q, db)
    student_candidate, matched_students = await extract_student_query(norm_q, db)
    intent = detect_intent(norm_q, mentioned_class, student_candidate)

    if role_key == "admin":
        return await _process_admin(
            intent=intent,
            target_date=target_date,
            date_label=date_label,
            kelas_obj=kelas_obj,
            mentioned_class=mentioned_class,
            student_candidate=student_candidate,
            matched_students=matched_students,
            db=db,
        )
    if role_key == "guru":
        return await _process_guru(
            intent=intent,
            norm_q=norm_q,
            user=user,
            target_date=target_date,
            date_label=date_label,
            kelas_obj=kelas_obj,
            mentioned_class=mentioned_class,
            student_candidate=student_candidate,
            matched_students=matched_students,
            db=db,
        )
    if role_key == "santri":
        return await _process_santri(
            intent=intent,
            user=user,
            target_date=target_date,
            date_label=date_label,
            mentioned_class=mentioned_class,
            matched_students=matched_students,
            db=db,
        )
    if role_key == "wali":
        return await _process_wali(
            intent=intent,
            user=user,
            target_date=target_date,
            date_label=date_label,
            mentioned_class=mentioned_class,
            matched_students=matched_students,
            db=db,
        )

    return _polite_rbac_denial(
        role_key.capitalize() or "Pengguna",
        "informasi yang telah diotorisasi untuk peran Anda",
    )
