"""
Pesantren AI System - Deep SORT Tracking Module
Multi-object tracking with persistent Track IDs, Kalman Filter prediction,
and motion trajectory visualization.
"""
import time
from typing import List, Dict, Any, Tuple, Optional
from collections import defaultdict, deque
import cv2
import numpy as np
from loguru import logger
from deep_sort_realtime.deepsort_tracker import DeepSort


class DeepSortTracker:
    """
    Wrapper untuk algoritma Deep SORT (Simple Online and Realtime Tracking with a Deep Association Metric).
    Mengaitkan deteksi YOLOv8 antar-frame menjadi lintasan objek yang konsisten dengan Track ID unik.
    """

    def __init__(
        self,
        max_age: int = 30,
        n_init: int = 3,
        nms_max_overlap: float = 1.0,
        max_cosine_distance: float = 0.3,
        embedder: str = "mobilenet",
        max_trajectory_points: int = 30,
    ):
        """
        Inisialisasi DeepSortTracker.
        Args:
            max_age: Maksimum frame objek ditahan sebelum dihapus jika hilang kontak.
            n_init: Jumlah deteksi berurutan sebelum track dianggap terkonfirmasi valid.
            nms_max_overlap: Ambang batas overlap NMS.
            max_cosine_distance: Batas toleransi jarak kemiripan fitur asosiasi.
            embedder: Model feature extractor ('mobilenet' atau None).
            max_trajectory_points: Panjang rekaman titik jejak lintasan visual.
        """
        self.max_age = max_age
        self.n_init = n_init
        self.max_trajectory_points = max_trajectory_points

        logger.info(f"Initializing Deep SORT tracker (max_age={max_age}, n_init={n_init}, embedder={embedder})...")
        t0 = time.time()
        self.tracker = DeepSort(
            max_age=max_age,
            n_init=n_init,
            nms_max_overlap=nms_max_overlap,
            max_cosine_distance=max_cosine_distance,
            embedder=embedder,
            half=False,
            bgr=True,
        )
        logger.info(f"Deep SORT initialized in {time.time() - t0:.2f} seconds.")

        # Riwayat titik tengah lintasan per track ID: {track_id: deque([(x, y), ...])}
        self.trajectories: Dict[str, deque] = defaultdict(lambda: deque(maxlen=self.max_trajectory_points))
        self.last_track_count = 0
        self.last_update_ms = 0.0

    def update(
        self,
        yolo_detections: List[Dict[str, Any]],
        frame: np.ndarray,
    ) -> List[Dict[str, Any]]:
        """
        Perbarui state pelacakan dengan deteksi frame terkini.
        Args:
            yolo_detections: List hasil deteksi dari YOLODetector:
                             [{'bbox': [x1, y1, x2, y2], 'confidence': float, 'class_name': str}, ...]
            frame: np.ndarray BGR image dari kamera.
        Returns:
            List of active confirmed tracks:
            [{
                'track_id': str,
                'bbox': [x1, y1, x2, y2],
                'class_name': str,
                'centroid': (cx, cy),
                'trajectory': List[Tuple[int, int]],
                'hits': int,
                'age': int,
            }, ...]
        """
        t0 = time.time()

        # 1. Konversi format bbox YOLO [x1, y1, x2, y2] -> Deep SORT [left, top, width, height]
        raw_detections = []
        for det in yolo_detections:
            x1, y1, x2, y2 = det["bbox"]
            w = max(1, x2 - x1)
            h = max(1, y2 - y1)
            conf = det.get("confidence", 0.9)
            cls_name = det.get("class_name", "person")
            raw_detections.append(([x1, y1, w, h], conf, cls_name))

        # 2. Update filter Kalman dan asosiasi fitur Re-ID
        tracks = self.tracker.update_tracks(raw_detections, frame=frame)

        active_tracks = []
        active_ids = set()

        for track in tracks:
            # Hanya gunakan track yang sudah terkonfirmasi (n_init kali terdeteksi berurutan)
            if not track.is_confirmed():
                continue

            track_id = str(track.track_id)
            active_ids.add(track_id)

            # Format [x1, y1, x2, y2]
            ltrb = track.to_ltrb()
            x1, y1, x2, y2 = [int(v) for v in ltrb]

            # Hitung titik centroid
            cx = int((x1 + x2) / 2)
            cy = int((y1 + y2) / 2)

            # Catat titik riwayat lintasan
            self.trajectories[track_id].append((cx, cy))

            active_tracks.append({
                "track_id": track_id,
                "bbox": [x1, y1, x2, y2],
                "class_name": track.get_det_class() or "person",
                "centroid": (cx, cy),
                "trajectory": list(self.trajectories[track_id]),
                "hits": track.hits,
                "age": track.age,
            })

        # Bersihkan trajectory ID yang sudah tidak aktif
        stale_ids = [tid for tid in self.trajectories if tid not in active_ids]
        for tid in stale_ids:
            # Hapus jika sudah tidak terdeteksi melebihi max_age
            del self.trajectories[tid]

        self.last_update_ms = (time.time() - t0) * 1000.0
        self.last_track_count = len(active_tracks)

        return active_tracks

    def get_color_for_id(self, track_id: str) -> Tuple[int, int, int]:
        """Hasilkan warna konsisten yang unik untuk setiap Track ID menggunakan hashing."""
        val = hash(str(track_id))
        r = (val & 0xFF0000) >> 16
        g = (val & 0x00FF00) >> 8
        b = (val & 0x0000FF)
        # Jamin kontras warna (bukan hitam gelap)
        return (max(50, b), max(50, g), max(50, r))

    def draw_tracks(
        self,
        frame: np.ndarray,
        tracks: List[Dict[str, Any]],
        draw_trajectory: bool = True,
    ) -> np.ndarray:
        """
        Visualisasikan Track ID, bounding box, dan jejak lintasan pergerakan santri.
        """
        annotated = frame.copy()

        for trk in tracks:
            track_id = trk["track_id"]
            x1, y1, x2, y2 = trk["bbox"]
            color = self.get_color_for_id(track_id)

            # 1. Bounding box
            cv2.rectangle(annotated, (x1, y1), (x2, y2), color, 2)

            # 2. Header Label Track ID
            label = f"ID: #{track_id}"
            (w, h), _ = cv2.getTextSize(label, cv2.FONT_HERSHEY_SIMPLEX, 0.6, 2)
            cv2.rectangle(annotated, (x1, max(0, y1 - 25)), (x1 + w + 8, max(25, y1)), color, -1)
            cv2.putText(
                annotated,
                label,
                (x1 + 4, max(18, y1 - 6)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.6,
                (255, 255, 255),
                2,
                cv2.LINE_AA,
            )

            # 3. Garis jejak lintasan (Motion Trajectory trail)
            if draw_trajectory and len(trk["trajectory"]) > 1:
                pts = np.array(trk["trajectory"], dtype=np.int32).reshape((-1, 1, 2))
                cv2.polylines(annotated, [pts], isClosed=False, color=color, thickness=2)

                # Titik centroid terkini
                cx, cy = trk["centroid"]
                cv2.circle(annotated, (cx, cy), 5, (0, 0, 255), -1)

        # Overlay HUD tracking info
        hud = f"Deep SORT Tracks: {len(tracks)} | Tracker Latency: {self.last_update_ms:.1f}ms"
        cv2.putText(annotated, hud, (15, 65), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)

        return annotated

    def reset(self):
        """Reset seluruh tracking state."""
        self.tracker.delete_all_tracks()
        self.trajectories.clear()
        self.last_track_count = 0
        logger.info("DeepSortTracker reset complete.")
