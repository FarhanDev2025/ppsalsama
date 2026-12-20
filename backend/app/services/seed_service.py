"""
Pesantren AI System - Seed Service (Clean Slate Mode)
Only creates default roles and the single main admin user if not present.
All dummy/sample operational seeders are completely disabled.
"""
import sys
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from loguru import logger

from app.core.database import async_session
from app.core.security import hash_password
from app.models.models import Role, User, UserStatus, JenjangPendidikan


DEFAULT_ROLES = [
    {"nama": "admin", "deskripsi": "Administrator sistem"},
    {"nama": "guru", "deskripsi": "Guru/Ustadz pengajar"},
    {"nama": "santri", "deskripsi": "Santri/Murid pesantren"},
    {"nama": "wali", "deskripsi": "Wali Santri / Orang Tua"},
]

# DEFAULT_JENJANG dinonaktifkan total (Clean Slate Mode).
# Seluruh tabel master (Jenjang/Tingkat, Kelas, Mapel) dibiarkan 100% KOSONG
# sampai Pengguna membuatnya secara mandiri lewat Web Dashboard atau Mobile App.
DEFAULT_JENJANG = []


def print_admin_banner(host: str = "0.0.0.0", port: int = 8000, local_ip: str = "10.26.158.57"):
    """Injeksi akun demo dinonaktifkan."""
    logger.info("🚫 Injeksi akun demo dinonaktifkan. Data dan autentikasi murni dari database nyata.")


async def seed_default_data():
    """
    Pastikan role sistem RBAC terdaftar, dan bersihkan 'ghost data'
    jenjang bawaan seeder lama agar database 100% bersih untuk pengguna.
    """
    async with async_session() as session:
        # 1. Pastikan Role RBAC dasar ada (wajib untuk autentikasi sistem)
        for role_data in DEFAULT_ROLES:
            res = await session.execute(select(Role).where(Role.nama == role_data["nama"]))
            if not res.scalar_one_or_none():
                session.add(Role(**role_data))

        # 2. PEMBERSIHAN GHOST DATA JENJANG BAWAAN LAMA
        # Menghapus data bawaan lama (SMK, MA, SMA, MTs, SMP, SD/MI) secara aman
        try:
            from app.models.models import Kelas, Santri, Guru
            from sqlalchemy import update, delete

            ghost_codes = ["SMK", "MA", "SMA", "MTs", "SMP", "SD/MI"]
            ghost_res = await session.execute(
                select(JenjangPendidikan.id).where(JenjangPendidikan.kode.in_(ghost_codes))
            )
            ghost_ids = [r[0] for r in ghost_res.fetchall()]

            if ghost_ids:
                logger.info(f"🧹 Membersihkan {len(ghost_ids)} ghost data jenjang bawaan lama: {ghost_codes}")
                # Nullify relasi di kelas, santri, dan guru sebelum hapus agar tidak melanggar foreign key
                await session.execute(update(Kelas).where(Kelas.jenjang_id.in_(ghost_ids)).values(jenjang_id=None))
                await session.execute(update(Santri).where(Santri.jenjang_id.in_(ghost_ids)).values(jenjang_id=None))
                await session.execute(update(Guru).where(Guru.jenjang_id.in_(ghost_ids)).values(jenjang_id=None))
                await session.execute(delete(JenjangPendidikan).where(JenjangPendidikan.id.in_(ghost_ids)))
                await session.commit()
                logger.info("✅ Pembersihan ghost data jenjang berhasil.")
            else:
                await session.commit()
        except Exception as e:
            logger.warning(f"Catatan pembersihan ghost jenjang: {e}")
            await session.commit()

        logger.info("✅ Master roles verified. Master Jenjang & Kelas 100% bersih untuk input pengguna.")

        # 2. Injeksi Akun Demo (admin@pesantren.id) dinonaktifkan total
        # Autentikasi dan pembuatan akun wajib 100% lewat pendaftaran/API nyata.


async def seed_operational_demo_data():
    """
    Dummy seeder permanently disabled per Clean Slate instruction.
    Keeps database completely clean for real user/santri enrollment.
    """
    logger.info("🚫 Operational dummy seeder is DISABLED (Clean Slate mode active).")
    return
