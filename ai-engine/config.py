"""
Pesantren AI System - AI Engine Configuration
Optimized for Intel Core i3-N305 (8 Cores, CPU only, 8GB RAM).
"""
import os
from pathlib import Path
from pydantic_settings import BaseSettings

BASE_DIR = Path(__file__).resolve().parent

class AIEngineConfig(BaseSettings):
    # --- Device & Performance ---
    DEVICE: str = "cpu"
    NUM_THREADS: int = 4  # Reserve 4 cores for AI, leave 4 cores for Windows & Backend
    
    # --- Model Weights ---
    WEIGHTS_DIR: str = str(BASE_DIR / "weights")
    YOLO_MODEL_NAME: str = "yolov8n.pt"  # Ultralytics Nano model (~6MB)
    YOLO_MODEL_PATH: str = str(BASE_DIR / "weights" / "yolov8n.pt")
    YOLO_FACE_MODEL_PATH: str = str(BASE_DIR / "weights" / "yolov8n-face.pt")
    
    # --- Inference Parameters ---
    CONFIDENCE_THRESHOLD: float = 0.50
    IOU_THRESHOLD: float = 0.45
    INFERENCE_SIZE: int = 640  # 640x640 standard YOLO input
    
    # --- Camera Stream ---
    CAMERA_STREAM_URL: str = "http://192.168.1.100:4747/video"  # Default IP Camera (Infinix Note 50 Pro)
    FRAME_WIDTH: int = 640
    FRAME_HEIGHT: int = 480
    TARGET_FPS: int = 15
    SKIP_FRAMES: int = 2  # Process 1 frame every 3 frames to save CPU
    
    # --- Face Recognition (ArcFace) ---
    ARCFACE_MODEL_NAME: str = "buffalo_s"
    FACE_DET_SIZE: tuple = (640, 640)  # Full-frame 640x640 multi-face detection across entire screen
    FACE_SIMILARITY_THRESHOLD: float = 0.55  # Cosine similarity threshold for verification
    EMBEDDING_DIM: int = 512
    
    # --- Backend Integration ---
    BACKEND_API_URL: str = "http://localhost:8000/api/v1"
    PRESENSI_ENDPOINT: str = "http://localhost:8000/api/v1/presensi-santri/"
    KAMERA_ID: int = 1
    
    # --- Database Biometrik Storage ---
    DATABASE_URL: str = "postgresql://pesantren_user:pesantren_pass@localhost:5432/pesantren_ai"
    STORAGE_DIR: str = str(BASE_DIR / "storage")
    FACES_STORAGE_DIR: str = str(BASE_DIR / "storage" / "faces")

    # --- Face Quality Validation Thresholds ---
    MIN_FACE_WIDTH: int = 80
    MIN_FACE_HEIGHT: int = 80
    MIN_SHARPNESS_LAPLACIAN: float = 60.0
    MIN_BRIGHTNESS: float = 40.0
    MAX_BRIGHTNESS: float = 220.0

    class Config:
        env_file = ".env"
        extra = "ignore"

config = AIEngineConfig()

# Pastikan folder weights dan storage tersedia
os.makedirs(config.WEIGHTS_DIR, exist_ok=True)
os.makedirs(config.FACES_STORAGE_DIR, exist_ok=True)
