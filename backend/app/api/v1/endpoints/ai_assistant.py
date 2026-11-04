"""
Pesantren AI System - AI Assistant Endpoints
Interactive AI Assistant with Role-Based Access Control (RBAC):
- Admin: Akses penuh ke seluruh data sistem (statistik pondok, kehadiran santri, data guru, CCTV, audit log).
- Dewan Guru: Dibatasi pada data kelas/pengajaran guru bersangkutan (jadwal mengajar, absensi santri di kelas ampu).
- Santri: Dibatasi secara privat hanya untuk memantau data personal santri bersangkutan (jadwal, presensi sendiri, biometrik).
- Wali Santri: Dibatasi secara privat hanya untuk memantau data putra/putri santri mereka yang terdaftar.
"""
from datetime import date, datetime, timedelta
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Security
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, and_

from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import (
    User, Santri, Guru, Kelas, Jadwal, MataPelajaran, Wali,
    AbsensiSantri, AbsensiGuru, KameraCCTV, StatusKehadiran, FaceEmbedding,
    AuditLog,
)
from app.schemas.schemas import AIAssistantRequest, AIAssistantResponse

router = APIRouter()
security_scheme = HTTPBearer()

HARI_MAP = {
    0: "senin", 1: "selasa", 2: "rabu", 3: "kamis",
    4: "jumat", 5: "sabtu", 6: "minggu",
}

SUGGESTIONS_BY_ROLE = {
    "admin": [
        "Bagaimana rekap kehadiran santri hari ini?",
        "Berapa jumlah total santri dan guru aktif?",
        "Bagaimana status kamera CCTV AI saat ini?",
        "Siapa saja santri yang belum hadir hari ini?",
        "Apa jadwal KBM & Halaqah pondok hari ini?",
    ],
    "guru": [
        "Apa jadwal mengajar saya hari ini?",
        "Bagaimana kehadiran santri di kelas yang saya ajar?",
        "Berapa santri di kelas binaan saya?",
        "Apakah presensi guru saya hari ini sudah tercatat?",
    ],
    "santri": [
        "Bagaimana status presensi saya hari ini?",
        "Jam berapa saya terdeteksi hadir oleh kamera AI?",
        "Apa jadwal belajar dan halaqah saya hari ini?",
        "Apakah data biometrik wajah saya sudah terdaftar?",
    ],
    "wali": [
        "Apakah anak saya sudah masuk pondok hari ini?",
        "Jam berapa anak saya terdeteksi oleh kamera AI?",
        "Bagaimana riwayat kehadiran anak saya?",
        "Apa jadwal pelajaran anak saya hari ini?",
    ],
}


# ==============================================================================
# 1. ADMIN QUESTION PROCESSOR (FULL UNRESTRICTED ACCESS)
# ==============================================================================
async def process_admin_question(question: str, db: AsyncSession) -> dict:
    q_lower = question.lower()
    today = date.today()
    today_hari = HARI_MAP.get(today.weekday(), "senin")

    # Kehadiran santri hari ini
    if any(k in q_lower for k in ["hadir hari ini", "santri hadir", "rekap kehadiran", "kehadiran hari"]):
        absensi_res = await db.execute(select(AbsensiSantri).where(AbsensiSantri.tanggal == today))
        records = absensi_res.scalars().all()

        total_santri = (await db.execute(select(func.count(Santri.id)).where(Santri.is_active == True))).scalar() or 0
        hadir_count = sum(1 for r in records if r.status in [StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT])
        terlambat_count = sum(1 for r in records if r.status == StatusKehadiran.TERLAMBAT)
        izin_count = sum(1 for r in records if r.status in [StatusKehadiran.IZIN, StatusKehadiran.SAKIT])
        belum_hadir = max(0, total_santri - len(records))

        persen = round((hadir_count / total_santri * 100), 1) if total_santri > 0 else 0

        jawaban = (
            f"**Laporan Presensi Pondok Hari Ini ({today.strftime('%d %B %Y')}):**\n\n"
            f"- **Tingkat Kehadiran**: {persen}% ({hadir_count} dari {total_santri} santri aktif)\n"
            f"- **Tepat Waktu**: {hadir_count - terlambat_count} santri\n"
            f"- **Terlambat**: {terlambat_count} santri\n"
            f"- **Izin/Sakit**: {izin_count} santri\n"
            f"- **Belum Terdeteksi / Alpa**: {belum_hadir} santri\n\n"
            f"Sistem pengenalan wajah biometrik beroperasi normal."
        )
        return {
            "jawaban": jawaban,
            "data": {
                "total_santri": total_santri,
                "hadir": hadir_count,
                "terlambat": terlambat_count,
                "izin": izin_count,
                "belum_hadir": belum_hadir,
                "persentase": persen,
            },
        }

    # Santri belum hadir
    if any(k in q_lower for k in ["belum hadir", "tidak hadir", "alpa", "siapa yang belum"]):
        absensi_res = await db.execute(select(AbsensiSantri.santri_id).where(AbsensiSantri.tanggal == today))
        hadir_ids = set(absensi_res.scalars().all())

        santri_res = await db.execute(select(Santri).where(Santri.is_active == True))
        all_santri = santri_res.scalars().all()
        unrecorded = [s for s in all_santri if s.id not in hadir_ids]

        if not unrecorded:
            return {"jawaban": "Alhamdulillah, seluruh santri aktif telah tercatat presensinya hari ini.", "data": {"jumlah": 0}}

        daftar_nama = [f"{s.nis} - {s.nama_lengkap}" for s in unrecorded[:10]]
        jawaban = f"Ada **{len(unrecorded)} santri** yang belum terdeteksi presensi hari ini:\n\n" + "\n".join([f"• {n}" for n in daftar_nama])
        if len(unrecorded) > 10:
            jawaban += f"\n*...dan {len(unrecorded) - 10} santri lainnya.*"

        return {"jawaban": jawaban, "data": {"belum_hadir_count": len(unrecorded)}}

    # Jumlah total santri / guru / master
    if any(k in q_lower for k in ["berapa santri", "jumlah santri", "total santri", "berapa guru", "jumlah guru", "total guru", "statistik"]):
        total_santri = (await db.execute(select(func.count(Santri.id)).where(Santri.is_active == True))).scalar() or 0
        total_guru = (await db.execute(select(func.count(Guru.id)).where(Guru.is_active == True))).scalar() or 0
        total_kelas = (await db.execute(select(func.count(Kelas.id)))).scalar() or 0
        total_wali = (await db.execute(select(func.count(Wali.id)))).scalar() or 0

        jawaban = (
            f"**Statistik Data Master Pondok Pesantren:**\n\n"
            f"- **Total Santri Aktif**: {total_santri} orang\n"
            f"- **Total Dewan Guru**: {total_guru} asatidz\n"
            f"- **Total Rombel Kelas**: {total_kelas} kelas\n"
            f"- **Relasi Wali Terdaftar**: {total_wali} orang tua/wali"
        )
        return {
            "jawaban": jawaban,
            "data": {
                "total_santri": total_santri,
                "total_guru": total_guru,
                "total_kelas": total_kelas,
                "total_wali": total_wali,
            },
        }

    # Jadwal hari ini
    if any(k in q_lower for k in ["jadwal hari ini", "jadwal", "kbm hari ini"]):
        result = await db.execute(select(Jadwal).where(Jadwal.hari == today_hari, Jadwal.is_active == True))
        schedules = result.scalars().all()
        items = []
        for j in schedules:
            g = (await db.execute(select(Guru).where(Guru.id == j.guru_id))).scalar_one_or_none()
            mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
            k = (await db.execute(select(Kelas).where(Kelas.id == j.kelas_id))).scalar_one_or_none()
            items.append(f"• **{mp.nama if mp else '-'}** ({k.nama_kelas if k else '-'}) — {g.nama_lengkap if g else '-'} | Jam: {j.jam_mulai.strftime('%H:%M')}-{j.jam_selesai.strftime('%H:%M')} (R: {j.ruangan or '-'})")

        jawaban = f"Ada **{len(items)} jadwal pelajaran/halaqah** hari ini ({today_hari.capitalize()}):\n\n" + "\n".join(items[:8])
        if len(items) > 8:
            jawaban += f"\n*...dan {len(items) - 8} jadwal lainnya.*"
        return {"jawaban": jawaban, "data": {"total_jadwal": len(items)}}

    # Status CCTV & AI Kamera
    if any(k in q_lower for k in ["kamera", "cctv", "status kamera", "face recognition"]):
        cams = (await db.execute(select(KameraCCTV))).scalars().all()
        aktif = sum(1 for c in cams if getattr(c.status, "value", str(c.status)) == "active")
        daftar = [f"• **{c.nama}** ({c.lokasi}) — Status: `{getattr(c.status, 'value', str(c.status)).upper()}`" for c in cams]

        jawaban = (
            f"**Status Kamera Pemantau IP & AI Vision:**\n\n"
            f"- Total Kamera: {len(cams)} unit ({aktif} Aktif, {len(cams) - aktif} Offline/Standby)\n\n"
            + "\n".join(daftar)
        )
        return {"jawaban": jawaban, "data": {"total_kamera": len(cams), "aktif": aktif}}

    # Default Admin
    return {
        "jawaban": (
            "Halo Administrator. Anda memiliki akses penuh ke seluruh data Pesantren. "
            "Anda dapat menanyakan hal-hal seperti:\n\n"
            "• *'Bagaimana rekap kehadiran santri hari ini?'*\n"
            "• *'Siapa saja santri yang belum hadir hari ini?'*\n"
            "• *'Berapa jumlah total santri dan guru aktif?'*\n"
            "• *'Bagaimana status kamera CCTV AI saat ini?'*\n"
            "• *'Apa jadwal KBM & Halaqah pondok hari ini?'*"
        ),
        "data": None,
    }


# ==============================================================================
# 2. DEWAN GURU QUESTION PROCESSOR (SCOPED TO TEACHER'S CLASSES & SCHEDULES)
# ==============================================================================
async def process_guru_question(question: str, user_id: int, db: AsyncSession) -> dict:
    q_lower = question.lower()
    today = date.today()
    today_hari = HARI_MAP.get(today.weekday(), "senin")

    # Cari data guru berdasarkan user_id
    guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
    if not guru:
        # Fallback cek via user
        user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if user and user.email:
            guru = (await db.execute(select(Guru).where(Guru.email == user.email))).scalar_one_or_none()

    if not guru:
        return {"jawaban": "Data profil Asatidz / Dewan Guru Anda belum tertaut dengan akun ini. Hubungi Administrator.", "data": None}

    # Cek RBAC Violations (Guru mencoba tanya data sensitif di luar hak akses)
    if any(k in q_lower for k in ["gaji", "keuangan pondok", "password", "audit log admin", "semua santri luar"]):
        return {
            "jawaban": "⚠️ **Batasan Akses (RBAC Dewan Guru)**: Anda hanya memiliki hak akses untuk memantau jadwal mengajar Anda dan presensi santri di kelas yang Anda ampu.",
            "data": {"access_denied": True},
        }

    # Jadwal Mengajar Guru
    if any(k in q_lower for k in ["jadwal", "mengajar", "jadwal saya", "jam mengajar"]):
        jadwal_res = await db.execute(
            select(Jadwal).where(Jadwal.guru_id == guru.id, Jadwal.hari == today_hari, Jadwal.is_active == True)
        )
        schedules = jadwal_res.scalars().all()

        if not schedules:
            return {
                "jawaban": f"Ustadz/Ustadzah **{guru.nama_lengkap}**, tidak ada jadwal mengajar yang terdaftar untuk hari ini ({today_hari.capitalize()}).",
                "data": {"jadwal_count": 0},
            }

        daftar = []
        for j in schedules:
            mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
            k = (await db.execute(select(Kelas).where(Kelas.id == j.kelas_id))).scalar_one_or_none()
            daftar.append(f"• **{mp.nama if mp else '-'}** di Kelas **{k.nama_kelas if k else '-'}** | Pukul {j.jam_mulai.strftime('%H:%M')} - {j.jam_selesai.strftime('%H:%M')} (Ruang {j.ruangan or '-'})")

        jawaban = f"Jadwal mengajar Ustadz/Ustadzah **{guru.nama_lengkap}** hari ini ({today_hari.capitalize()}):\n\n" + "\n".join(daftar)
        return {"jawaban": jawaban, "data": {"jadwal_count": len(schedules)}}

    # Kehadiran Santri di Kelas Guru
    if any(k in q_lower for k in ["santri hadir", "kehadiran kelas", "santri di kelas", "absen santri"]):
        # Cari kelas yang diajar guru hari ini
        jadwal_res = await db.execute(
            select(Jadwal.kelas_id).where(Jadwal.guru_id == guru.id, Jadwal.hari == today_hari).distinct()
        )
        kelas_ids = jadwal_res.scalars().all()

        if not kelas_ids:
            # Cari seluruh kelas yang pernah diajar guru
            all_kelas = (await db.execute(select(Jadwal.kelas_id).where(Jadwal.guru_id == guru.id).distinct())).scalars().all()
            kelas_ids = all_kelas

        if not kelas_ids:
            return {"jawaban": "Belum ada kelas yang terhubung dengan jadwal mengajar Anda saat ini.", "data": None}

        # Santri di kelas tersebut
        santri_list = (await db.execute(select(Santri).where(Santri.kelas_id.in_(kelas_ids), Santri.is_active == True))).scalars().all()
        santri_ids = [s.id for s in santri_list]

        absensi_res = await db.execute(
            select(AbsensiSantri).where(AbsensiSantri.santri_id.in_(santri_ids), AbsensiSantri.tanggal == today)
        )
        absensi_records = {a.santri_id: a for a in absensi_res.scalars().all()}

        hadir_count = sum(1 for a in absensi_records.values() if a.status in [StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT])

        jawaban = (
            f"**Presensi Santri di Kelas Binaan / Ampu Anda Hari Ini:**\n\n"
            f"- Total Santri: **{len(santri_list)} santri**\n"
            f"- Sudah Hadir: **{hadir_count} santri**\n"
            f"- Belum Terdeteksi: **{len(santri_list) - hadir_count} santri**\n\n"
            f"Presensi terekam otomatis oleh kamera AI saat santri memasuki ruangan kelas."
        )
        return {"jawaban": jawaban, "data": {"total_santri": len(santri_list), "hadir": hadir_count}}

    # Presensi Guru Sendiri
    if any(k in q_lower for k in ["presensi saya", "absen saya", "apakah saya sudah"]):
        absen_guru = (await db.execute(
            select(AbsensiGuru).where(AbsensiGuru.guru_id == guru.id, AbsensiGuru.tanggal == today)
        )).scalar_one_or_none()

        if absen_guru and absen_guru.waktu_masuk:
            waktu = absen_guru.waktu_masuk.strftime("%H:%M")
            return {
                "jawaban": f"Presensi Ustadz/Ustadzah **{guru.nama_lengkap}** hari ini sudah tercatat **HADIR** pada pukul **{waktu} WIB**.",
                "data": {"status": "hadir", "waktu": waktu},
            }
        else:
            return {
                "jawaban": f"Presensi Ustadz/Ustadzah **{guru.nama_lengkap}** untuk hari ini belum tercatat masuk. Silakan lakukan tap presensi atau lewati area kamera biometrik kantor.",
                "data": {"status": "belum_hadir"},
            }

    # Default Guru
    return {
        "jawaban": (
            f"Ahlan wa Sahlan Ustadz/Ustadzah **{guru.nama_lengkap}**. "
            "Sebagai Dewan Guru, Anda dapat menanyakan:\n\n"
            "• *'Apa jadwal mengajar saya hari ini?'*\n"
            "• *'Bagaimana kehadiran santri di kelas yang saya ajar?'*\n"
            "• *'Apakah presensi guru saya hari ini sudah tercatat?'*"
        ),
        "data": None,
    }


# ==============================================================================
# 3. SANTRI QUESTION PROCESSOR (STRICTLY SCOPED TO SANTRI'S OWN PERSONAL DATA)
# ==============================================================================
async def process_santri_question(question: str, user_id: int, db: AsyncSession) -> dict:
    q_lower = question.lower()
    today = date.today()
    today_hari = HARI_MAP.get(today.weekday(), "senin")

    # Cari data santri berdasarkan user_id atau username/nis
    santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
    if not santri:
        user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if user:
            santri = (await db.execute(
                select(Santri).where(or_(Santri.nis == user.username, func.lower(Santri.nis) == func.lower(user.username)))
            )).scalar_one_or_none()

    if not santri:
        return {"jawaban": "Data akun Santri Anda tidak ditemukan dalam sistem. Harap hubungi Pengurus Pondok.", "data": None}

    # Cek RBAC: Dilarang tanya data santri lain atau pondok
    if any(k in q_lower for k in ["santri lain", "anak lain", "semua santri", "cctv pondok", "kamera admin", "data guru"]):
        return {
            "jawaban": "🔒 **Batasan Privasi (RBAC Santri)**: Anda hanya memiliki hak akses untuk melihat data kehadiran, jadwal, dan profil biometrik Anda sendiri.",
            "data": {"access_denied": True},
        }

    # Presensi Hari Ini
    if any(k in q_lower for k in ["presensi saya", "absen saya", "hadir hari ini", "apakah saya sudah", "jam masuk"]):
        absen = (await db.execute(
            select(AbsensiSantri).where(AbsensiSantri.santri_id == santri.id, AbsensiSantri.tanggal == today)
        )).scalar_one_or_none()

        if absen and absen.waktu_masuk:
            jam_masuk = absen.waktu_masuk.strftime("%H:%M")
            status_str = getattr(absen.status, "value", str(absen.status)).upper()
            metode = getattr(absen.metode, "value", str(absen.metode)) if hasattr(absen, "metode") else "Face Recognition"

            return {
                "jawaban": (
                    f"Alhamdulillah, **{santri.nama_lengkap}** (NIS: {santri.nis}):\n\n"
                    f"Presensi Anda hari ini ({today.strftime('%d %B %Y')}) telah tercatat **{status_str}** "
                    f"pada pukul **{jam_masuk} WIB** melalui deteksi otomatis *{metode}*."
                ),
                "data": {"status": status_str, "waktu_masuk": jam_masuk, "nis": santri.nis},
            }
        else:
            return {
                "jawaban": (
                    f"Presensi atas nama **{santri.nama_lengkap}** (NIS: {santri.nis}) **belum tercatat** untuk hari ini ({today.strftime('%d %B %Y')}). "
                    f"Silakan lewati kamera pemantau IP di pintu gerbang/kelas untuk pemindaian wajah otomatis."
                ),
                "data": {"status": "belum_hadir", "nis": santri.nis},
            }

    # Jadwal Belajar / Halaqah Santri
    if any(k in q_lower for k in ["jadwal", "halaqah", "belajar", "mata pelajaran", "jam pelajaran"]):
        if not santri.kelas_id:
            return {"jawaban": f"Anda terdaftar atas nama **{santri.nama_lengkap}**, namun belum dimasukkan ke dalam rombel kelas aktif.", "data": None}

        kelas = (await db.execute(select(Kelas).where(Kelas.id == santri.kelas_id))).scalar_one_or_none()
        jadwal_res = await db.execute(
            select(Jadwal).where(Jadwal.kelas_id == santri.kelas_id, Jadwal.hari == today_hari, Jadwal.is_active == True)
        )
        schedules = jadwal_res.scalars().all()

        if not schedules:
            return {
                "jawaban": f"Untuk hari **{today_hari.capitalize()}**, tidak ada jadwal mata pelajaran di Kelas **{kelas.nama_kelas if kelas else '-'}**.",
                "data": {"jadwal_count": 0},
            }

        daftar = []
        for j in schedules:
            mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
            g = (await db.execute(select(Guru).where(Guru.id == j.guru_id))).scalar_one_or_none()
            daftar.append(f"• **{mp.nama if mp else '-'}** ({g.nama_lengkap if g else '-'}) | Pukul {j.jam_mulai.strftime('%H:%M')} - {j.jam_selesai.strftime('%H:%M')} (Ruang {j.ruangan or '-'})")

        jawaban = f"Jadwal Belajar **{santri.nama_lengkap}** di Kelas **{kelas.nama_kelas if kelas else '-'}** hari ini ({today_hari.capitalize()}):\n\n" + "\n".join(daftar)
        return {"jawaban": jawaban, "data": {"jadwal_count": len(schedules)}}

    # Biometrik Wajah
    if any(k in q_lower for k in ["biometrik", "wajah", "face", "terdaftar"]):
        fe = (await db.execute(select(FaceEmbedding).where(FaceEmbedding.santri_id == santri.id))).scalar_one_or_none()
        if fe and fe.is_active:
            return {
                "jawaban": f"✅ Data biometrik wajah Anda (**{santri.nama_lengkap}**) telah **TERDAFTAR & AKTIF** dalam model Face Recognition ArcFace AI. Anda dapat langsung menggunakan presensi otomatis melalui kamera CCTV.",
                "data": {"enrolled": True},
            }
        else:
            return {
                "jawaban": f"⚠️ Data biometrik wajah Anda (**{santri.nama_lengkap}**) **BELUM TERDAFTAR** atau belum diverifikasi. Silakan hubungi bagian IT/Pengasuhan pondok untuk sesi perekaman wajah (Face Enrollment).",
                "data": {"enrolled": False},
            }

    # Default Santri
    return {
        "jawaban": (
            f"Assalamu'alaikum **{santri.nama_lengkap}** (NIS: {santri.nis}). "
            "Anda dapat menanyakan hal-hal terkait kegiatan Anda di pondok:\n\n"
            "• *'Bagaimana status presensi saya hari ini?'*\n"
            "• *'Jam berapa saya terdeteksi hadir oleh kamera AI?'*\n"
            "• *'Apa jadwal belajar dan halaqah saya hari ini?'*\n"
            "• *'Apakah data biometrik wajah saya sudah terdaftar?'*"
        ),
        "data": None,
    }


# ==============================================================================
# 4. WALI SANTRI QUESTION PROCESSOR (STRICTLY SCOPED TO OWN REGISTERED CHILDREN)
# ==============================================================================
async def process_wali_question(question: str, user_id: int, db: AsyncSession) -> dict:
    q_lower = question.lower()
    today = date.today()
    today_hari = HARI_MAP.get(today.weekday(), "senin")

    # Cari relasi wali santri
    wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
    if not wali_records:
        user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if user and user.no_telepon:
            wali_records = (await db.execute(
                select(Wali).where(Wali.no_telepon == user.no_telepon)
            )).scalars().all()

    if not wali_records:
        return {"jawaban": "Data akun Wali Santri Anda belum terhubung dengan data santri. Silakan konfirmasi nomor HP Anda ke bagian administrasi pondok.", "data": None}

    child_ids = [w.santri_id for w in wali_records if w.santri_id]
    if not child_ids:
        return {"jawaban": "Belum ada santri yang ditautkan ke akun perwalian Anda.", "data": None}

    # Cek RBAC: Dilarang tanya data santri lain
    if any(k in q_lower for k in ["santri lain", "semua santri", "uang spp orang", "kamera admin"]):
        return {
            "jawaban": "🔒 **Batasan Privasi (RBAC Wali Santri)**: Anda hanya memiliki hak akses untuk memantau data kehadiran dan akademik putra/putri Anda yang terdaftar di pondok.",
            "data": {"access_denied": True},
        }

    # Kehadiran Anak Hari Ini
    if any(k in q_lower for k in ["anak saya", "kehadiran", "masuk pondok", "jam masuk", "apakah sudah sampai", "absen anak"]):
        results = []
        for sid in child_ids:
            santri = (await db.execute(select(Santri).where(Santri.id == sid))).scalar_one_or_none()
            if not santri:
                continue

            absen = (await db.execute(
                select(AbsensiSantri).where(AbsensiSantri.santri_id == sid, AbsensiSantri.tanggal == today)
            )).scalar_one_or_none()

            if absen and absen.waktu_masuk:
                jam = absen.waktu_masuk.strftime("%H:%M")
                status_str = getattr(absen.status, "value", str(absen.status)).upper()
                results.append(f"• **{santri.nama_lengkap}** (NIS: {santri.nis}): Sudah **{status_str}**, terdeteksi masuk pukul **{jam} WIB** via Kamera AI.")
            else:
                results.append(f"• **{santri.nama_lengkap}** (NIS: {santri.nis}): **Belum terdeteksi hadir** hari ini (Per tanggal {today.strftime('%d/%m/%Y')}).")

        jawaban = f"Laporan Kehadiran Putra/Putri Anda Hari Ini ({today.strftime('%d %B %Y')}):\n\n" + "\n".join(results)
        return {"jawaban": jawaban, "data": {"anak_count": len(child_ids)}}

    # Jadwal Anak Hari Ini
    if any(k in q_lower for k in ["jadwal anak", "jadwal", "mata pelajaran", "pelajaran anak"]):
        daftar = []
        for sid in child_ids:
            santri = (await db.execute(select(Santri).where(Santri.id == sid))).scalar_one_or_none()
            if not santri or not santri.kelas_id:
                continue

            kelas = (await db.execute(select(Kelas).where(Kelas.id == santri.kelas_id))).scalar_one_or_none()
            jadwal_res = await db.execute(
                select(Jadwal).where(Jadwal.kelas_id == santri.kelas_id, Jadwal.hari == today_hari, Jadwal.is_active == True)
            )
            schedules = jadwal_res.scalars().all()

            sub_items = []
            for j in schedules:
                mp = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == j.mata_pelajaran_id))).scalar_one_or_none()
                sub_items.append(f"  - {mp.nama if mp else '-'} | Jam: {j.jam_mulai.strftime('%H:%M')} - {j.jam_selesai.strftime('%H:%M')}")

            if sub_items:
                daftar.append(f"• **{santri.nama_lengkap}** (Kelas {kelas.nama_kelas if kelas else '-'}):\n" + "\n".join(sub_items))
            else:
                daftar.append(f"• **{santri.nama_lengkap}**: Tidak ada jadwal mata pelajaran hari ini.")

        jawaban = f"Jadwal KBM & Halaqah Anak Anda Hari Ini ({today_hari.capitalize()}):\n\n" + "\n\n".join(daftar)
        return {"jawaban": jawaban, "data": {"jadwal_anak_count": len(daftar)}}

    # Default Wali
    return {
        "jawaban": (
            "Bapak/Ibu Wali Santri yang terhormat. Layanan Asisten AI siap membantu memantau putra/putri Anda di pondok. "
            "Anda dapat menanyakan:\n\n"
            "• *'Apakah anak saya sudah masuk pondok hari ini?'*\n"
            "• *'Jam berapa anak saya terdeteksi oleh kamera AI?'*\n"
            "• *'Apa jadwal pelajaran anak saya hari ini?'*"
        ),
        "data": None,
    }


# ==============================================================================
# 5. MAIN ROUTER ENDPOINTS
# ==============================================================================
@router.get("/suggestions")
async def get_suggestions(
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
):
    """Retrieve quick suggested prompt chips based on user role."""
    payload = decode_token(credentials.credentials)
    raw_role = (payload.get("role") or "").lower()
    role_key = "wali" if raw_role in ("wali", "wali_santri") else ("guru" if raw_role in ("guru", "dewan_guru") else raw_role)
    suggestions = SUGGESTIONS_BY_ROLE.get(role_key, SUGGESTIONS_BY_ROLE.get("admin", []))
    return {
        "role": role_key,
        "suggestions": suggestions,
    }


@router.post("/ask", response_model=AIAssistantResponse)
async def ask_assistant(
    req: AIAssistantRequest,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """
    Ask AI Assistant with strict Role-Based Access Control (RBAC):
    - Admin: Unrestricted queries on pondok stats, all attendance, CCTV, and logs.
    - Dewan Guru: Scoped to teaching schedules and student attendance in their classes.
    - Santri: Scoped to personal attendance, biometric enrollment, and schedule.
    - Wali Santri: Scoped to their registered children's attendance and schedules.
    """
    payload = decode_token(credentials.credentials)
    raw_role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    role_key = "wali" if raw_role in ("wali", "wali_santri") else ("guru" if raw_role in ("guru", "dewan_guru") else raw_role)

    if role_key == "admin":
        result = await process_admin_question(req.pertanyaan, db)
    elif role_key == "guru":
        result = await process_guru_question(req.pertanyaan, user_id, db)
    elif role_key == "santri":
        result = await process_santri_question(req.pertanyaan, user_id, db)
    elif role_key == "wali":
        result = await process_wali_question(req.pertanyaan, user_id, db)
    else:
        result = {
            "jawaban": "Peran Anda tidak memiliki izin untuk mengakses Asisten AI.",
            "data": None,
        }

    suggested = SUGGESTIONS_BY_ROLE.get(role_key, [])

    return AIAssistantResponse(
        pertanyaan=req.pertanyaan,
        jawaban=result["jawaban"],
        data=result.get("data"),
        role=role_key,
        suggested_questions=suggested,
    )
