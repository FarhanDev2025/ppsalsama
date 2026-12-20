"""
Pesantren AI System - Main FastAPI Application
"""
import os
from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.responses import FileResponse
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from loguru import logger

from app.core.config import settings
from app.core.database import init_db
from app.api.v1.router import api_router


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan: startup and shutdown events."""
    logger.info("🚀 Starting Pesantren AI System...")
    
    # Create upload directory
    os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
    os.makedirs(os.path.join(settings.UPLOAD_DIR, "faces"), exist_ok=True)
    os.makedirs(os.path.join(settings.UPLOAD_DIR, "attendance"), exist_ok=True)
    os.makedirs(os.path.join(settings.UPLOAD_DIR, "profiles"), exist_ok=True)
    
    # Initialize database
    await init_db()
    logger.info("✅ Database initialized")
    
    # Seed default data (Clean Slate: only roles and single admin user)
    from app.services.seed_service import seed_default_data, print_admin_banner
    await seed_default_data()
    print_admin_banner(settings.BACKEND_HOST, settings.BACKEND_PORT, local_ip="192.168.0.114")
    
    logger.info(f"✅ Server ready at http://{settings.BACKEND_HOST}:{settings.BACKEND_PORT}")
    
    yield
    
    logger.info("👋 Shutting down Pesantren AI System...")


# Create FastAPI app
app = FastAPI(
    title=settings.APP_NAME,
    description=(
        "Sistem Informasi Pesantren Terintegrasi Berbasis AI\n\n"
        "Fitur utama: Presensi Santri Otomatis menggunakan YOLOv8, Deep SORT, dan ArcFace"
    ),
    version=settings.APP_VERSION,
    lifespan=lifespan,
    docs_url="/docs",
    redoc_url="/redoc",
)

# CORS - Mengizinkan akses dari segala origin/IP perangkat fisik selama development
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
    expose_headers=["*"],
)

# Static files for uploads
if os.path.exists(settings.UPLOAD_DIR):
    app.mount("/uploads", StaticFiles(directory=settings.UPLOAD_DIR), name="uploads")

# API routes
app.include_router(api_router, prefix="/api/v1")


@app.get("/", tags=["Root"])
async def root():
    """Root endpoint."""
    return {
        "name": settings.APP_NAME,
        "version": settings.APP_VERSION,
        "docs": "/docs",
        "status": "running",
        "download_apk": "/download-apk",
    }


@app.get("/download-apk", tags=["Mobile App"])
async def download_apk():
    """Directly download the compiled Android APK to install on physical phone."""
    apk_candidates = [
        os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "PesantrenAI-Mobile.apk")),
        os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "mobile-app", "build", "app", "outputs", "flutter-apk", "app-debug.apk")),
    ]
    for path in apk_candidates:
        if os.path.exists(path):
            return FileResponse(
                path=path,
                media_type="application/vnd.android.package-archive",
                filename="PesantrenAI.apk"
            )
    return {"error": "APK file not found"}


@app.get("/health", tags=["Health"])
async def health_check():
    """Health check endpoint."""
    return {"status": "healthy"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)
