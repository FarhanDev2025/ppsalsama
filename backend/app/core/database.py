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
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        try:
            await conn.execute(text("""
                DO $$
                BEGIN
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='kelas' AND column_name='jenjang_id') THEN
                        ALTER TABLE kelas ADD COLUMN jenjang_id INT REFERENCES jenjang_pendidikan(id) ON DELETE SET NULL;
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='santri' AND column_name='jenjang_id') THEN
                        ALTER TABLE santri ADD COLUMN jenjang_id INT REFERENCES jenjang_pendidikan(id) ON DELETE SET NULL;
                    END IF;
                    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='guru' AND column_name='jenjang_id') THEN
                        ALTER TABLE guru ADD COLUMN jenjang_id INT REFERENCES jenjang_pendidikan(id) ON DELETE SET NULL;
                    END IF;
                END $$;
            """))
        except Exception:
            pass
