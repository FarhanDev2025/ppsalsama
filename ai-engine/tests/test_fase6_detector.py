"""
Pesantren AI System - Fase 6 AI Engine & YOLOv8 Test Suite
Verifies:
1. PyTorch CPU environment and thread allocation.
2. OpenCV image processing pipeline.
3. YOLOv8 Nano weights availability and integrity.
4. YOLO inference pipeline latency and FPS benchmark on CPU.
5. Face/Person bounding box extraction and cropping.
6. Camera Stream Reader architecture.
"""
import sys
import time
from pathlib import Path
import numpy as np

# Tambahkan direktori root ai-engine ke sys.path
BASE_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BASE_DIR))

from weights.download_weights import download_yolo_weights
from config import config


def run_fase6_tests():
    print("=" * 70)
    print("[INFO] PESANTREN AI SYSTEM - FASE 6 AI ENGINE & YOLOV8 TEST SUITE")
    print("=" * 70)

    # -----------------------------------------------------------------
    # STEP 1: VERIFIKASI PYTORCH CPU & RESOURCE THREADING
    # -----------------------------------------------------------------
    print("\n--- STEP 1: Verifikasi Lingkungan PyTorch (CPU Only) ---")
    import torch
    print(f"[OK] PyTorch version: {torch.__version__}")
    
    # Verifikasi aturan hardware: NO CUDA (CPU Version)
    cuda_available = torch.cuda.is_available()
    assert not cuda_available, "Sesuai aturan optimasi laptop 8GB RAM, PyTorch harus versi CPU!"
    print(f"[OK] Device Target: CPU (torch.cuda.is_available = {cuda_available}) - Hemat VRAM/RAM.")

    torch.set_num_threads(config.NUM_THREADS)
    print(f"[OK] CPU Threads dialokasikan: {torch.get_num_threads()} cores (sisa 4 core untuk Windows & Backend).")

    # -----------------------------------------------------------------
    # STEP 2: VERIFIKASI OPENCV COMPUTER VISION
    # -----------------------------------------------------------------
    print("\n--- STEP 2: Verifikasi OpenCV ---")
    import cv2
    print(f"[OK] OpenCV version: {cv2.__version__}")

    # Test image allocation
    test_img = np.zeros((480, 640, 3), dtype=np.uint8)
    # Gambar gradien warna
    test_img[:, :] = [100, 150, 200]
    assert test_img.shape == (480, 640, 3)
    print("[OK] OpenCV matrix buffer allocation (640x480x3 BGR) sukses.")

    # -----------------------------------------------------------------
    # STEP 3: UNDUH & VALIDASI BOBOT MODEL YOLOV8 NANO
    # -----------------------------------------------------------------
    print("\n--- STEP 3: Pemeriksaan Bobot Model YOLOv8 Nano (yolov8n.pt) ---")
    weights_path = download_yolo_weights()
    weights_file = Path(weights_path)
    assert weights_file.exists(), f"File model {weights_path} tidak ditemukan!"
    file_size_mb = weights_file.stat().st_size / (1024 * 1024)
    print(f"[OK] Bobot YOLOv8 Nano valid: {weights_file.name} ({file_size_mb:.2f} MB).")
    assert file_size_mb >= 5.0, "Ukuran model minimal ~6 MB"

    # -----------------------------------------------------------------
    # STEP 4: INISIALISASI YOLOV8 DETECTOR
    # -----------------------------------------------------------------
    print("\n--- STEP 4: Inisialisasi Model YOLOv8 Detector ---")
    from detection.detector import YOLODetector
    
    t_load_start = time.time()
    detector = YOLODetector(model_path=str(weights_file), conf_threshold=0.35)
    t_load = time.time() - t_load_start
    print(f"[OK] YOLODetector berhasil dimuat dalam {t_load:.2f} detik.")

    # -----------------------------------------------------------------
    # STEP 5: PENGUJIAN INFERENSI & BENCHMARK LATENCY PADA CPU
    # -----------------------------------------------------------------
    print("\n--- STEP 5: Pengujian Inferensi & Benchmark Kecepatan CPU ---")
    
    # Buat synthetic frame uji dengan kontur menyerupai manusia
    frame = np.ones((480, 640, 3), dtype=np.uint8) * 220
    # Gambar siluet badan dan kepala
    cv2.circle(frame, (320, 180), 50, (30, 30, 30), -1)  # Kepala
    cv2.ellipse(frame, (320, 350), (90, 120), 0, 0, 360, (50, 50, 50), -1)  # Badan
    
    # 5a. Warmup inference
    _ = detector.detect(frame)
    print("[OK] Model warmup inference selesai.")

    # 5b. Benchmark 5 frame berurutan
    latencies = []
    for i in range(5):
        t0 = time.time()
        detections = detector.detect(frame)
        latency = (time.time() - t0) * 1000.0
        latencies.append(latency)

    avg_latency = sum(latencies) / len(latencies)
    avg_fps = 1000.0 / avg_latency
    print(f"[OK] Hasil Benchmark CPU: Rata-rata Latensi = {avg_latency:.1f} ms | Estimasi FPS = {avg_fps:.1f} FPS.")
    print(f"[OK] Parameter detector terakhir: {detector.last_inference_ms:.1f} ms ({detector.last_fps:.1f} FPS).")

    # -----------------------------------------------------------------
    # STEP 6: PENGUJIAN VISUALISASI HUD & BOUNDING BOX
    # -----------------------------------------------------------------
    print("\n--- STEP 6: Pengujian Visualisasi Bounding Box & HUD ---")
    mock_detections = [{
        "bbox": [270, 130, 370, 230],
        "confidence": 0.8850,
        "class_id": 0,
        "class_name": "person",
    }]
    annotated = detector.draw_detections(frame, mock_detections)
    assert annotated.shape == frame.shape
    
    # Simpan hasil annotasi ke output test
    out_dir = BASE_DIR / "weights" / "test_output"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "test_detection_result.jpg"
    cv2.imwrite(str(out_path), annotated)
    print(f"[OK] Visualisasi bounding box berhasil disimpan di: {out_path.name}.")

    # -----------------------------------------------------------------
    # STEP 7: PENGUJIAN CROPPING WAJAH/AREA DETEKSI
    # -----------------------------------------------------------------
    print("\n--- STEP 7: Pengujian Face/Person Cropping ---")
    crop = detector.crop_face(frame, mock_detections[0]["bbox"], margin_ratio=0.1)
    assert crop is not None
    assert crop.shape[0] > 0 and crop.shape[1] > 0
    print(f"[OK] Crop deteksi berhasil diekstrak dengan resolusi: {crop.shape[1]}x{crop.shape[0]} px.")

    # -----------------------------------------------------------------
    # STEP 8: PENGUJIAN ARSITEKTUR CAMERA STREAM READER
    # -----------------------------------------------------------------
    print("\n--- STEP 8: Pengujian Arsitektur Non-Blocking Camera Stream Reader ---")
    from camera.stream_reader import CameraStreamReader

    reader = CameraStreamReader(stream_url=config.CAMERA_STREAM_URL, target_fps=15)
    status_cam = reader.get_status()
    assert status_cam["running"] == False
    assert status_cam["connected"] == False
    print(f"[OK] CameraStreamReader terkonfigurasi pada target IP: {config.CAMERA_STREAM_URL}.")

    print("\n" + "=" * 70)
    print("[SUCCESS] SELURUH PENGUJIAN FASE 6 (AI ENGINE & YOLOV8) 100% PASS!")
    print("=" * 70)


if __name__ == "__main__":
    run_fase6_tests()
