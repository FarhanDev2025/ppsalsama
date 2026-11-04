"""
Pesantren AI System - Alembic Environment Configuration
File ini mengatur bagaimana Alembic terhubung ke database
dan mendaftarkan semua models agar bisa auto-generate migrasi.
"""
import os
import sys
from logging.config import fileConfig
from sqlalchemy import engine_from_config, pool
from alembic import context

# Tambahkan path backend/ ke sys.path agar bisa import app.core
# Ini penting agar 'from app.core.database import Base' bisa berjalan
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# Import settings dari app
from app.core.config import settings

# Import Base dan SEMUA models agar Alembic tahu tabel-tabel yang ada
# Tanpa baris ini, autogenerate tidak akan menemukan tabel baru
from app.core.database import Base
from app.models.models import (  # noqa: F401 - import agar terdaftar ke Base.metadata
    Role,
    User,
    Guru,
    Santri,
    Wali,
    Kelas,
    MataPelajaran,
    Jadwal,
    KameraCCTV,
    FaceEmbedding,
    AbsensiSantri,
    AbsensiGuru,
    Notifikasi,
    AuditLog,
)

# this is the Alembic Config object, which provides
# access to the values within the .ini file in use.
config = context.config

# Override sqlalchemy.url dari alembic.ini dengan URL dari settings
# Ini menggunakan URL SYNC karena Alembic tidak support async
config.set_main_option("sqlalchemy.url", settings.DATABASE_URL_SYNC)

# Interpret the config file for Python logging.
# This line sets up loggers basically.
if config.config_file_name is not None:
    fileConfig(config.config_file_name)

# MetaData dari semua models kita
# Alembic akan compare ini dengan kondisi database untuk generate migrasi
target_metadata = Base.metadata


def run_migrations_offline() -> None:
    """
    Run migrations in 'offline' mode.

    Mode ini tidak membutuhkan koneksi database aktif.
    Hanya generate script SQL yang bisa dijalankan manual.
    Berguna untuk review sebelum dieksekusi.
    """
    url = config.get_main_option("sqlalchemy.url")
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        compare_type=True,           # Detect perubahan tipe kolom
        compare_server_default=True, # Detect perubahan default value
    )

    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    """
    Run migrations in 'online' mode.

    Mode ini membutuhkan koneksi database aktif.
    Migrasi langsung dieksekusi ke database.
    """
    # Konfigurasi engine dari alembic.ini (sudah di-override URL-nya di atas)
    connectable = engine_from_config(
        config.get_section(config.config_ini_section, {}),
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,  # NullPool cocok untuk migrasi (tidak perlu connection pool)
    )

    with connectable.connect() as connection:
        context.configure(
            connection=connection,
            target_metadata=target_metadata,
            compare_type=True,           # Detect perubahan tipe kolom
            compare_server_default=True, # Detect perubahan default value
        )

        with context.begin_transaction():
            context.run_migrations()


# Pilih mode berdasarkan kondisi
if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
