"""
Pesantren AI System - Real-time Camera Detection Pipeline
Connects to IP Camera (e.g. Infinix Android IP Webcam) or local webcam,
runs YOLOv8 Nano detection on CPU, and displays/logs real-time detections.

Usage:
    python test_camera_stream.py --source http://192.168.1.100:4747/video
    python test_camera_stream.py --source 0  (untuk webcam lokal)
    python test_camera_stream.py --source synthetic (untuk pengujian otomatis tanpa kamera fisik)
"""
import argparse
import time
import sys
from pathlib import Path
import cv2
import numpy as np
from loguru import logger

BASE_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE_DIR))

from config import config
from detection.detector import YOLODetector
from camera.stream_reader import CameraStreamReader
from tracking.tracking_pipeline import TrackingPipeline


def run_pipeline(source: str, max_frames: int = 100, show_window: bool = False, mode: str = "tracking", skip_frames: int = 2):
    logger.info(f"Starting real-time AI pipeline [Mode: {mode.upper()}] on source: {source}")

    if mode == "tracking":
        pipeline = TrackingPipeline(skip_frames=skip_frames)
        detector = None
    else:
        detector = YOLODetector(conf_threshold=config.CONFIDENCE_THRESHOLD)
        pipeline = None

    # Inisialisasi camera stream reader jika bukan synthetic
    use_synthetic = source.lower() == "synthetic"
    
    if not use_synthetic:
        reader = CameraStreamReader(stream_url=source, target_fps=config.TARGET_FPS)
        reader.start()
        time.sleep(1.0)  # Tunggu koneksi awal
    else:
        reader = None

    frame_count = 0
    t_start = time.time()

    logger.info("Pipeline ready. Processing frames...")

    try:
        while frame_count < max_frames:
            if use_synthetic:
                # Generate synthetic test frame (bergerak perlahan melintasi layar)
                shift = (frame_count * 8) % 400
                frame = np.ones((480, 640, 3), dtype=np.uint8) * 220
                cx = 120 + shift
                cy = 200
                cv2.circle(frame, (cx, cy), 35, (40, 40, 40), -1)
                cv2.ellipse(frame, (cx, cy + 120), (50, 90), 0, 0, 360, (60, 60, 60), -1)
                ret = True
            else:
                ret, frame = reader.read_frame()

            if not ret or frame is None:
                time.sleep(0.05)
                continue

            frame_count += 1

            if mode == "tracking":
                tracks, annotated_frame = pipeline.process(frame)
                if frame_count % 10 == 0:
                    stats = pipeline.get_performance_stats()
                    logger.info(
                        f"Frame {frame_count:03d} | Active Tracks: {stats['active_tracks_count']} | "
                        f"Pipeline Latency: {stats['pipeline_latency_ms']}ms | Eff FPS: {stats['effective_fps']}"
                    )
            else:
                if frame_count % (config.SKIP_FRAMES + 1) != 0 and not use_synthetic:
                    continue
                detections = detector.detect(frame)
                annotated_frame = detector.draw_detections(frame, detections)
                if frame_count % 10 == 0:
                    logger.info(
                        f"Frame {frame_count:03d} | Detections: {len(detections)} | "
                        f"Latency: {detector.last_inference_ms:.1f}ms | FPS: {detector.last_fps:.1f}"
                    )

            if show_window:
                cv2.imshow("Pesantren AI - Live Stream Pipeline", annotated_frame)
                if cv2.waitKey(1) & 0xFF == ord('q'):
                    break

            time.sleep(0.01)

    except KeyboardInterrupt:
        logger.info("Pipeline stopped by user (Ctrl+C).")
    finally:
        if reader:
            reader.stop()
        if show_window:
            cv2.destroyAllWindows()

    total_time = time.time() - t_start
    overall_fps = frame_count / max(total_time, 0.001)
    logger.info(f"Pipeline finished: {frame_count} frames processed in {total_time:.2f}s (Average: {overall_fps:.1f} FPS).")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Pesantren AI - Real-time AI Pipeline")
    parser.add_argument("--source", type=str, default="synthetic", help="Stream URL, webcam index, or 'synthetic'")
    parser.add_argument("--frames", type=int, default=30, help="Maximum frames to process in test run")
    parser.add_argument("--mode", type=str, default="tracking", choices=["detection", "tracking"], help="Pipeline mode: detection or tracking")
    parser.add_argument("--skip-frames", type=int, default=2, help="Number of frames to skip full YOLO inference")
    parser.add_argument("--gui", action="store_true", help="Display OpenCV GUI window")
    args = parser.parse_args()

    run_pipeline(source=args.source, max_frames=args.frames, show_window=args.gui, mode=args.mode, skip_frames=args.skip_frames)

