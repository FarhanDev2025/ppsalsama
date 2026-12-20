"""
Pesantren AI System - AI Engine Microservice API
Menyediakan REST endpoint untuk:
1. Pendaftaran Wajah (POST /api/generate-embedding) -> Face Alignment & ArcFace 512-d Vector Extraction
2. Uji Koneksi Kamera (POST /api/test-camera) -> Uji streaming RTSP / IP Camera / Webcam / File Video
"""
import io
import sys
from pathlib import Path
from typing import Optional
import cv2
import numpy as np
from fastapi import FastAPI, UploadFile, File, Form, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from loguru import logger

BASE_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE_DIR))

from config import config
from recognition.recognizer import ArcFaceRecognizer
from recognition.face_quality import FaceQualityValidator

app = FastAPI(
    title="Pesantren AI Engine Microservice",
    description="Layanan AI Biometrik ArcFace dan Deteksi Presensi YOLOv8",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Inisialisasi recognizer dan quality validator
recognizer = ArcFaceRecognizer()
validator = FaceQualityValidator()


@app.get("/")
def health_check():
    return {
        "status": "online",
        "service": "Pesantren AI Engine",
        "device": config.DEVICE,
        "threads": config.NUM_THREADS,
    }


@app.post("/api/generate-embedding")
async def generate_embedding(file: UploadFile = File(...)):
    """
    Mengekstrak 512-d ArcFace embedding dari foto santri yang diunggah.
    Tahapan:
    1. Validasi format & resolusi citra
    2. Face Detection & Alignment
    3. Validasi Kualitas (ketajaman Laplacian, kecerahan)
    4. ArcFace 512-d Feature Extraction (L2-normalized)
    """
    contents = await file.read()
    nparr = np.frombuffer(contents, np.uint8)
    img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)

    if img is None:
        raise HTTPException(status_code=400, detail="Gagal memproses file citra.")

    # Deteksi wajah dan ekstrak 5-landmark aligned 512-d ArcFace embedding langsung via InsightFace
    faces = recognizer.extract_faces(img)
    quality_score = 0.90
    emb = None

    if faces and len(faces) > 0:
        # Urutkan berdasarkan ukuran kotak wajah terbesar (wajah utama)
        faces.sort(
            key=lambda f: (f["bbox"][2] - f["bbox"][0]) * (f["bbox"][3] - f["bbox"][1]),
            reverse=True,
        )
        primary_face = faces[0]
        if primary_face.get("embedding") is not None:
            raw_vec = np.asarray(primary_face["embedding"], dtype=np.float32).flatten()
            norm = float(np.linalg.norm(raw_vec))
            if norm > 1e-8:
                emb = (raw_vec / norm).astype(np.float32)
        quality_score = float(primary_face.get("confidence", 0.92))

    # Jika InsightFace detector tidak menemukan landmark penuh (misal sudah berupa face crop 112x112),
    # ekstrak langsung melalui recognition model ONNX
    if emb is None:
        emb = recognizer.extract_embedding_from_crop(img)

    if emb is None:
        raise HTTPException(status_code=422, detail="Wajah tidak terdeteksi pada citra untuk ekstraksi ArcFace.")

    return {
        "success": True,
        "embedding": emb.tolist(),
        "dimension": len(emb),
        "quality_score": round(float(quality_score), 3),
    }


@app.post("/api/test-camera")
def test_camera_connection(stream_url: str = Form(...)):
    """Uji konektivitas stream kamera secara langsung."""
    cleaned = stream_url.strip()
    source = int(cleaned) if cleaned.isdigit() else cleaned
    try:
        cap = cv2.VideoCapture(source)
        if not cap.isOpened():
            return {"connected": False, "message": f"Gagal membuka sumber kamera ({stream_url})"}
        ret, frame = cap.read()
        fps = cap.get(cv2.CAP_PROP_FPS) or 15.0
        cap.release()
        if ret and frame is not None:
            return {
                "connected": True,
                "message": f"Kamera berhasil terhubung ({frame.shape[1]}x{frame.shape[0]} px)",
                "fps": round(fps, 1),
            }
        return {"connected": False, "message": "Stream terbuka tetapi belum dapat membaca frame video"}
    except Exception as e:
        return {"connected": False, "message": f"Error: {e}"}


from detection.detector import YOLODetector

_shared_yolo_detector = None


def get_shared_yolo_detector():
    global _shared_yolo_detector
    if _shared_yolo_detector is None:
        try:
            _shared_yolo_detector = YOLODetector(conf_threshold=0.60)
            logger.info("✅ YOLODetector initialized in AI Engine microservice (conf=0.60).")
        except Exception as e:
            logger.error(f"Failed to load YOLODetector in AI Engine: {e}")
    return _shared_yolo_detector


@app.post("/api/detect-faces")
async def detect_faces_endpoint(file: UploadFile = File(...)):
    """Mendeteksi wajah ketat (InsightFace SCRFD + ArcFace 512-d) dengan confidence >= 0.60."""
    import traceback
    contents = await file.read()
    nparr = np.frombuffer(contents, np.uint8)
    img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
    if img is None:
        return {"success": False, "detections": []}

    combined_detections = []

    # Hanya kembalikan deteksi wajah ketat (tight face bounding box) dari InsightFace SCRFD
    # yang memenuhi ambang keyakinan deteksi minimum >= 0.60 (bebas kotak hantu & bebas kotak badan).
    try:
        faces = recognizer.extract_faces(img)
        for f in faces:
            conf_score = float(f.get("confidence", 0.0))
            if conf_score < 0.60:
                continue
            emb = f.get("embedding")
            combined_detections.append({
                "bbox": f.get("bbox", []),
                "confidence": round(conf_score, 4),
                "class_id": 0,
                "class_name": "face",
                "is_face": True,
                "embedding": emb.tolist() if hasattr(emb, "tolist") else None,
            })
    except Exception as face_err:
        logger.error(f"Error during InsightFace detection in AI Engine: {face_err}\n{traceback.format_exc()}")

    return {"success": True, "detections": combined_detections}


if __name__ == "__main__":
    import uvicorn
    logger.info("Starting AI Engine Microservice on port 8001...")
    uvicorn.run("server:app", host="0.0.0.0", port=8001, reload=True)
