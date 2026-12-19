"""
Pesantren AI System - Backend Configuration
"""
import os
from typing import List, Optional
from pydantic_settings import BaseSettings
from pydantic import field_validator


class Settings(BaseSettings):
    """Application settings loaded from environment variables."""
    
    # --- Application ---
    APP_NAME: str = "Pesantren AI System"
    APP_VERSION: str = "1.0.0"
    DEBUG: bool = True
    
    # --- Database ---
    DATABASE_URL: str = "postgresql+asyncpg://pesantren_user:pesantren_pass@localhost:5432/pesantren_ai"
    DATABASE_URL_SYNC: str = "postgresql://pesantren_user:pesantren_pass@localhost:5432/pesantren_ai"
    DB_ECHO: bool = False
    
    # --- Security ---
    SECRET_KEY: str = "pesantren-ai-secret-key-change-in-production"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7
    
    # --- CORS ---
    BACKEND_CORS_ORIGINS: List[str] = [
        "http://localhost:5173",
        "http://127.0.0.1:5173",
        "http://localhost:3000",
        "http://127.0.0.1:3000",
        "http://localhost:8000",
        "http://127.0.0.1:8000",
        "http://localhost:8080",
        "http://127.0.0.1:8080",
        "http://10.10.3.226:5173",
        "http://10.10.3.226:8000",
        "http://10.10.1.72:5173",
        "http://10.10.1.72:8000",
        "http://192.168.0.114:5173",
        "http://192.168.0.114:8000",
        "http://10.79.42.57:5173",
        "http://10.79.42.57:8000",
        "http://10.40.58.57:5173",
        "http://10.40.58.57:8000",
        "*",
    ]
    
    # --- Server ---
    BACKEND_HOST: str = "0.0.0.0"
    BACKEND_PORT: int = 8000
    
    # --- OTP ---
    OTP_PROVIDER: str = "email"  # email, console
    OTP_EXPIRE_MINUTES: int = 5
    OTP_LENGTH: int = 6
    OTP_RESEND_COOLDOWN_SECONDS: int = 60
    OTP_MAX_FAILED_ATTEMPTS: int = 5
    
    # --- Email & Gmail SMTP (Lupa Password & Notifikasi) ---
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_EMAIL: Optional[str] = None
    SMTP_USER: Optional[str] = None
    SMTP_PASSWORD: Optional[str] = None
    SMTP_FROM: Optional[str] = None
    SMTP_FROM_NAME: str = "Pesantren AI System"
    SMTP_USE_TLS: bool = True
    
    # --- Timezone ---
    TIMEZONE: str = "Asia/Jakarta"
    
    # --- AI Engine / CV Lab ---
    AI_ENGINE_URL: str = "http://127.0.0.1:8765"
    CV_LAB_URL: str = "http://127.0.0.1:8765"
    
    # --- File Upload ---
    UPLOAD_DIR: str = "uploads"
    MAX_UPLOAD_SIZE: int = 10 * 1024 * 1024  # 10MB
    ALLOWED_IMAGE_TYPES: List[str] = ["image/jpeg", "image/png", "image/webp"]
    
    # --- Kamera IP ---
    CAMERA_DEFAULT_URL: Optional[str] = "http://192.168.1.100:4747/video"
    
    # --- Geofencing & Absensi Pesantren ---
    PESANTREN_LATITUDE: float = -7.2575
    PESANTREN_LONGITUDE: float = 112.7521
    GEOFENCE_RADIUS_METERS: float = 250.0  # Radius toleransi absensi guru (meter)
    JAM_MASUK_TOLERANSI: str = "07:15:00"  # Batas jam kehadiran tepat waktu (fallback jika STRICT_SCHEDULE_ATTENDANCE=false)
    STRICT_SCHEDULE_ATTENDANCE: bool = True  # Wajib ada kelas, guru, mapel & jadwal aktif WIB sebelum mencatat AbsensiSantri
    SCHEDULE_EARLY_TOLERANCE_MINUTES: int = 15  # Toleransi buka absen sebelum jam_mulai jadwal (menit)
    SCHEDULE_LATE_GRACE_MINUTES: int = 15  # Toleransi keterlambatan setelah jam_mulai jadwal sebelum berstatus TERLAMBAT (menit)
    
    model_config = {
        "env_file": ".env",
        "env_file_encoding": "utf-8",
        "case_sensitive": True,
        "extra": "ignore",
    }


# Singleton
settings = Settings()
