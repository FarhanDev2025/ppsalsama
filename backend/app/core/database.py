"""
Pesantren AI System - Database Configuration
"""
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine, async_sessionmaker
from sqlalchemy.orm import DeclarativeBase
from app.core.config import settings


# Async engine
engine = create_async_engine(
    settings.DATABASE_URL,
    echo=settings.DB_ECHO,
    pool_pre_ping=True,
    pool_size=10,
    max_overflow=20,
)

# Session factory
async_session = async_sessionmaker(
    engine,
    class_=AsyncSession,
    expire_on_commit=False,
)


class Base(DeclarativeBase):
    """Base class for all SQLAlchemy models."""
    pass


async def get_db() -> AsyncSession:
    """Dependency to get database session."""
    async with async_session() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise
        finally:
            await session.close()


from sqlalchemy import text


async def init_db():
    """Initialize database tables and dynamic migrations."""
    # Ensure all models are loaded in Base.metadata
    import app.models.models  # noqa: F401

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        try:
            await conn.execute(text("""
                DO $$
                BEGIN
                    -- 1. Ensure statuskamera enum exists
                    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'statuskamera') THEN
                        CREATE TYPE statuskamera AS ENUM ('active', 'inactive', 'error', 'maintenance');
                    END IF;

                    -- 2. Ensure kamera_cctv table exists
                    CREATE TABLE IF NOT EXISTS kamera_cctv (
                        id SERIAL PRIMARY KEY,
                        nama VARCHAR(200) NOT NULL,
                        lokasi VARCHAR(200) NOT NULL,
                        stream_url VARCHAR(500) NOT NULL,
                        tipe VARCHAR(50) DEFAULT 'ip_camera',
                        protokol VARCHAR(50) DEFAULT 'http',
                        status statuskamera DEFAULT 'inactive',
                        resolution_width INT,
                        resolution_height INT,
                        fps INT,
                        is_active BOOLEAN DEFAULT TRUE,
                        last_connected TIMESTAMP,
                        last_error TEXT,
                        config_json JSON,
                        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                    );

                    -- 3. Dynamic columns for jenjang
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='kelas' AND column_name='jenjang_id') THEN
                        ALTER TABLE kelas ADD COLUMN jenjang_id INT REFERENCES jenjang_pendidikan(id) ON DELETE SET NULL;
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='santri' AND column_name='jenjang_id') THEN
                        ALTER TABLE santri ADD COLUMN jenjang_id INT REFERENCES jenjang_pendidikan(id) ON DELETE SET NULL;
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='guru' AND column_name='jenjang_id') THEN
                        ALTER TABLE guru ADD COLUMN jenjang_id INT REFERENCES jenjang_pendidikan(id) ON DELETE SET NULL;
                    END IF;

                    -- 4. Dynamic academic report columns for nilai_santri
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='nilai_santri' AND column_name='semester') THEN
                        ALTER TABLE nilai_santri ADD COLUMN semester VARCHAR(20);
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='nilai_santri' AND column_name='tahun_ajaran') THEN
                        ALTER TABLE nilai_santri ADD COLUMN tahun_ajaran VARCHAR(20);
                    END IF;

                    -- 5. Academic schedule link (jadwal_id) & session anti-duplication on absensi_santri
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='absensi_santri' AND column_name='jadwal_id') THEN
                        ALTER TABLE absensi_santri ADD COLUMN jadwal_id INT REFERENCES jadwal(id) ON DELETE SET NULL;
                    END IF;
                    IF EXISTS (SELECT 1 FROM pg_constraint WHERE conname='uq_absensi_santri_tanggal') THEN
                        ALTER TABLE absensi_santri DROP CONSTRAINT uq_absensi_santri_tanggal;
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM pg_indexes WHERE indexname='ix_absensi_santri_jadwal_tanggal') THEN
                        CREATE INDEX ix_absensi_santri_jadwal_tanggal ON absensi_santri (jadwal_id, tanggal);
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM pg_indexes WHERE indexname='uq_absensi_santri_jadwal_tanggal') THEN
                        CREATE UNIQUE INDEX uq_absensi_santri_jadwal_tanggal
                        ON absensi_santri (santri_id, jadwal_id, tanggal)
                        WHERE jadwal_id IS NOT NULL;
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM pg_indexes WHERE indexname='uq_absensi_santri_harian_null_jadwal') THEN
                        CREATE UNIQUE INDEX uq_absensi_santri_harian_null_jadwal
                        ON absensi_santri (santri_id, tanggal)
                        WHERE jadwal_id IS NULL;
                    END IF;

                    -- 6. Rejection reason column on recognition_events
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='recognition_events' AND column_name='reason') THEN
                        ALTER TABLE recognition_events ADD COLUMN reason VARCHAR(255);
                    END IF;
                END $$;
            """))
        except Exception:
            pass
