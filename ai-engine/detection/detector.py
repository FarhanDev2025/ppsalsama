"""
Pesantren AI System - YOLOv8 Detector Module
Lightweight, real-time object & face detector optimized for Intel Core i3-N305 CPU.
"""
import time
from typing import List, Dict, Any, Tuple, Optional
import cv2
import numpy as np
import torch
from loguru import logger
from ultralytics import YOLO

from config import config


class YOLODetector:
    """
    Wrapper untuk model Ultralytics YOLOv8 Nano.
    Dikonfigurasi khusus CPU dengan threading control untuk efisiensi RAM & resource.
    """

    def __init__(
        self,
        model_path: Optional[str] = None,
        conf_threshold: float = 0.50,
        iou_threshold: float = 0.45,
        target_classes: Optional[List[int]] = None,
    ):
        self.model_path = model_path or config.YOLO_MODEL_PATH
        self.conf_threshold = conf_threshold
        self.iou_threshold = iou_threshold
        # Default target class: 0 (person dalam dataset COCO)
        self.target_classes = target_classes if target_classes is not None else [0]
        
        # Batasi PyTorch CPU threads agar tidak membebani 100% sistem
        torch.set_num_threads(config.NUM_THREADS)

        logger.info(f"Loading YOLO model from: {self.model_path} on device: {config.DEVICE}")
        start_time = time.time()
        self.model = YOLO(self.model_path)
        load_duration = time.time() - start_time
        logger.info(f"YOLO model loaded successfully in {load_duration:.2f} seconds.")

        self.last_inference_ms = 0.0
        self.last_fps = 0.0

    def detect(self, frame: np.ndarray) -> List[Dict[str, Any]]:
        """
        Deteksi objek/orang/wajah pada frame gambar.
        Args:
            frame: np.ndarray (BGR format dari OpenCV)
        Returns:
            List of detection dicts:
            [{
                "bbox": [x1, y1, x2, y2],
                "confidence": float,
                "class_id": int,
                "class_name": str,
            }, ...]
        """
        if frame is None or frame.size == 0:
            return []

        t0 = time.time()

        # Jalankan inferensi dengan parameter ramah CPU
        results = self.model.predict(
            source=frame,
            conf=self.conf_threshold,
            iou=self.iou_threshold,
            classes=self.target_classes,
            device=config.DEVICE,
            imgsz=config.INFERENCE_SIZE,
            verbose=False,
        )

        dt = time.time() - t0
        self.last_inference_ms = dt * 1000.0
        self.last_fps = 1.0 / max(dt, 0.0001)

        detections = []
        if len(results) > 0 and results[0].boxes is not None:
            boxes = results[0].boxes
            for box in boxes:
                xyxy = box.xyxy[0].cpu().numpy().astype(int).tolist()
                conf = float(box.conf[0].cpu().item())
                cls_id = int(box.cls[0].cpu().item())
                cls_name = self.model.names.get(cls_id, str(cls_id))

                detections.append({
                    "bbox": xyxy,  # [x1, y1, x2, y2]
                    "confidence": round(conf, 4),
                    "class_id": cls_id,
                    "class_name": cls_name,
                })

        return detections

    def draw_detections(
        self,
        frame: np.ndarray,
        detections: List[Dict[str, Any]],
        color: Tuple[int, int, int] = (0, 255, 0),
        thickness: int = 2,
    ) -> np.ndarray:
        """
        Gambarkan bounding box dan label deteksi pada frame.
        """
        annotated = frame.copy()
        
        # Gambar header HUD performa
        hud_text = f"FPS: {self.last_fps:.1f} | Latency: {self.last_inference_ms:.1f}ms | Deteksi: {len(detections)}"
        cv2.putText(annotated, hud_text, (15, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 255), 2)

        for det in detections:
            x1, y1, x2, y2 = det["bbox"]
            conf = det["confidence"]
            label = f"{det['class_name']} {conf:.2f}"

            # Kotak bounding box
            cv2.rectangle(annotated, (x1, y1), (x2, y2), color, thickness)

            # Background label teks
            (w, h), _ = cv2.getTextSize(label, cv2.FONT_HERSHEY_SIMPLEX, 0.5, 1)
            cv2.rectangle(annotated, (x1, max(0, y1 - 20)), (x1 + w + 6, max(20, y1)), color, -1)
            cv2.putText(
                annotated,
                label,
                (x1 + 3, max(15, y1 - 5)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.5,
                (0, 0, 0),
                1,
                cv2.LINE_AA,
            )

        return annotated

    def crop_face(self, frame: np.ndarray, bbox: List[int], margin_ratio: float = 0.1) -> Optional[np.ndarray]:
        """
        Crop area deteksi dengan margin opsional untuk pengenalan wajah (ArcFace).
        """
        h, w = frame.shape[:2]
        x1, y1, x2, y2 = bbox

        box_w = x2 - x1
        box_h = y2 - y1

        mx = int(box_w * margin_ratio)
        my = int(box_h * margin_ratio)

        x1_m = max(0, x1 - mx)
        y1_m = max(0, y1 - my)
        x2_m = min(w, x2 + mx)
        y2_m = min(h, y2 + my)

        if x2_m > x1_m and y2_m > y1_m:
            return frame[y1_m:y2_m, x1_m:x2_m].copy()
        return None
