"""
Pesantren AI System - Integrated YOLOv8 + Deep SORT Tracking Pipeline
With adaptive CPU Skip-Frame optimization.
"""
import time
from typing import List, Dict, Any, Tuple, Optional
import cv2
import numpy as np
from loguru import logger

from config import config
from detection.detector import YOLODetector
from tracking.tracker import DeepSortTracker


class TrackingPipeline:
    """
    Pipeline gabungan YOLOv8 Detection + Deep SORT Multi-Object Tracking.
    Menerapkan optimasi Skip-Frame CPU untuk menjaga responsivitas real-time pada laptop 8GB RAM.
    """

    def __init__(
        self,
        yolo_model_path: Optional[str] = None,
        conf_threshold: float = 0.50,
        skip_frames: int = 2,  # Deteksi penuh setiap (2 + 1) = 3 frame
    ):
        self.skip_frames = skip_frames
        self.frame_counter = 0

        logger.info(f"Initializing TrackingPipeline (skip_frames={skip_frames})...")
        self.detector = YOLODetector(
            model_path=yolo_model_path or config.YOLO_MODEL_PATH,
            conf_threshold=conf_threshold,
        )
        self.tracker = DeepSortTracker(
            max_age=30,
            n_init=3,
            embedder="mobilenet",
        )

        self.last_detections: List[Dict[str, Any]] = []
        self.last_tracks: List[Dict[str, Any]] = []
        self.total_pipeline_ms = 0.0
        self.effective_fps = 0.0
        self.yolo_executed = False

    def process(self, frame: np.ndarray) -> Tuple[List[Dict[str, Any]], np.ndarray]:
        """
        Proses satu frame video melalui pipeline deteksi + tracking.
        Args:
            frame: np.ndarray BGR image.
        Returns:
            Tuple: (active_tracks: List[Dict], annotated_frame: np.ndarray)
        """
        t0 = time.time()
        self.frame_counter += 1

        # Cek apakah frame saat ini harus menjalankan deteksi penuh YOLOv8
        is_detection_frame = (self.frame_counter % (self.skip_frames + 1) == 0) or (self.frame_counter == 1)

        if is_detection_frame:
            # 1. Jalankan deteksi berat YOLOv8 (~65 ms)
            self.last_detections = self.detector.detect(frame)
            self.yolo_executed = True
        else:
            # 2. Skip frame: Gunakan deteksi kosong agar Deep SORT Kalman Filter
            #    menginterpolasi dan memprediksi pergerakan (< 2 ms)
            self.last_detections = []
            self.yolo_executed = False

        # 3. Update Deep SORT tracker
        self.last_tracks = self.tracker.update(self.last_detections, frame)

        # 4. Gambar visualisasi HUD dan bounding box
        annotated = self.tracker.draw_tracks(frame, self.last_tracks, draw_trajectory=True)

        dt = time.time() - t0
        self.total_pipeline_ms = dt * 1000.0
        self.effective_fps = 1.0 / max(dt, 0.0001)

        # Tambahkan HUD mode
        mode_text = "MODE: YOLO+DeepSORT" if self.yolo_executed else "MODE: Kalman Predict (SkipFrame)"
        color = (0, 200, 255) if self.yolo_executed else (255, 200, 0)
        cv2.putText(annotated, mode_text, (15, 95), cv2.FONT_HERSHEY_SIMPLEX, 0.6, color, 2)

        return self.last_tracks, annotated

    def get_performance_stats(self) -> Dict[str, Any]:
        """Statistik performa real-time pipeline."""
        return {
            "frame_counter": self.frame_counter,
            "pipeline_latency_ms": round(self.total_pipeline_ms, 1),
            "effective_fps": round(self.effective_fps, 1),
            "active_tracks_count": len(self.last_tracks),
            "last_yolo_ms": round(self.detector.last_inference_ms, 1),
            "last_tracker_ms": round(self.tracker.last_update_ms, 1),
            "skip_frames_ratio": f"1:{self.skip_frames}",
        }

    def reset(self):
        """Reset state pipeline."""
        self.frame_counter = 0
        self.last_detections.clear()
        self.last_tracks.clear()
        self.tracker.reset()
