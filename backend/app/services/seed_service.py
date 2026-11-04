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

DEFAULT_JENJANG = [
    {"kode": "SMK", "nama": "Sekolah Menengah Kejuruan (SMK)", "urutan": 1, "keterangan": "Pendidikan Vokasi & Kejuruan Pesantren"},
    {"kode": "MA", "nama": "Madrasah Aliyah (MA)", "urutan": 2, "keterangan": "Pendidikan Menengah Atas Berbasis Keagamaan"},
    {"kode": "SMA", "nama": "Sekolah Menengah Atas (SMA)", "urutan": 3, "keterangan": "Pendidikan Menengah Atas Umum"},
    {"kode": "MTs", "nama": "Madrasah Tsanawiyah (MTs)", "urutan": 4, "keterangan": "Pendidikan Menengah Pertama Berbasis Keagamaan"},
    {"kode": "SMP", "nama": "Sekolah Menengah Pertama (SMP)", "urutan": 5, "keterangan": "Pendidikan Menengah Pertama Umum"},
    {"kode": "SD/MI", "nama": "Madrasah Ibtidaiyah / SD (SD/MI)", "urutan": 6, "keterangan": "Pendidikan Tingkat Dasar"},
]


def print_admin_banner(host: str = "0.0.0.0", port: int = 8000, local_ip: str = "10.26.158.57"):
    """Injeksi akun demo dinonaktifkan."""
    logger.info("🚫 Injeksi akun demo dinonaktifkan. Data dan autentikasi murni dari database nyata.")


async def seed_default_data():
    """Ensure standard roles & jenjang pendidikan exist."""
    async with async_session() as session:
        # 1. Ensure Roles (master role standar sistem)
        for role_data in DEFAULT_ROLES:
            res = await session.execute(select(Role).where(Role.nama == role_data["nama"]))
            if not res.scalar_one_or_none():
                session.add(Role(**role_data))

        # 2. Ensure Jenjang Pendidikan
        for j_data in DEFAULT_JENJANG:
            res = await session.execute(select(JenjangPendidikan).where(JenjangPendidikan.kode == j_data["kode"]))
            if not res.scalar_one_or_none():
                session.add(JenjangPendidikan(**j_data))

        await session.commit()
        logger.info("✅ Master roles & Jenjang verified.")

        # 2. Injeksi Akun Demo (admin@pesantren.id) dinonaktifkan total
        # Autentikasi dan pembuatan akun wajib 100% lewat pendaftaran/API nyata.


async def seed_operational_demo_data():
    """
    Dummy seeder permanently disabled per Clean Slate instruction.
    Keeps database completely clean for real user/santri enrollment.
    """
    logger.info("🚫 Operational dummy seeder is DISABLED (Clean Slate mode active).")
    return
