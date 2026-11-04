"""
Pesantren AI System - Master Streaming AI Pipeline (Fase 9)
Full End-to-End Integration:
1. Camera Ingestion (RTSP / HTTP IP Camera / Webcam / Synthetic).
2. YOLOv8 Nano Object Detection on CPU.
3. Deep SORT Multi-Object Tracking with Kalman Filtering & Trajectory.
4. CPU Skip-Frame Optimization (Process 1 frame every 3 frames).
5. ArcFace Facial Feature Extraction (512-d embedding via ONNX Runtime CPU).
6. Cosine Similarity Matching against Enrolled Santri Gallery.
7. Anti-Duplication Cooldowns per Track ID & per Santri.
8. Asynchronous Non-blocking Dispatch to FastAPI Backend (POST /api/v1/presensi-santri/).
"""
import argparse
import sys
import time
from pathlib import Path
from typing import List, Dict, Any, Tuple, Optional
import cv2
import numpy as np
from loguru import logger

BASE_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE_DIR))

from config import config
from detection.detector import YOLODetector
from tracking.tracker import DeepSortTracker
from recognition.recognizer import ArcFaceRecognizer
from recognition.matcher import FaceMatcher
from attendance.attendance_manager import AttendanceManager
from camera.stream_reader import CameraStreamReader


class MasterStreamingPipeline:
    """
    Master Pipeline AI yang mengintegrasikan seluruh subsistem kecerdasan buatan
    untuk sistem presensi santri otomatis secara real-time.
    """

    def __init__(
        self,
        camera_source: str = "synthetic",
        kamera_id: Optional[int] = None,
        skip_frames: int = 2,
        backend_endpoint: Optional[str] = None,
        gui_enabled: bool = False,
    ):
        self.camera_source = camera_source
        self.kamera_id = kamera_id or config.KAMERA_ID
        self.skip_frames = skip_frames
        self.gui_enabled = gui_enabled
        self.frame_counter = 0

        logger.info("=" * 65)
        logger.info("[INIT] Initializing Master Streaming AI Pipeline...")
        logger.info("=" * 65)

        # 1. Inisialisasi Detektor YOLOv8
        self.detector = YOLODetector(
            model_path=config.YOLO_MODEL_PATH,
            conf_threshold=config.CONFIDENCE_THRESHOLD,
        )

        # 2. Inisialisasi Deep SORT Tracker
        self.tracker = DeepSortTracker(
            max_age=30,
            n_init=3,
            embedder="mobilenet",
        )

        # 3. Inisialisasi ArcFace Recognizer & Matcher
        self.recognizer = ArcFaceRecognizer(
            model_name=config.ARCFACE_MODEL_NAME,
            det_size=config.FACE_DET_SIZE,
        )
        try:
            from recognition.enrollment import FaceEnrollmentService
            enrollment_service = FaceEnrollmentService(recognizer=self.recognizer)
            self.matcher = enrollment_service.load_gallery_from_database()
        except Exception as e:
            logger.warning(f"Could not load gallery from database: {e}. Using empty gallery.")
            self.matcher = FaceMatcher(threshold=config.FACE_SIMILARITY_THRESHOLD)

        # 4. Inisialisasi Attendance Manager
        self.attendance_manager = AttendanceManager(
            api_url=backend_endpoint or config.PRESENSI_ENDPOINT,
            kamera_id=self.kamera_id,
            min_hits=2,
            track_cooldown_seconds=120.0,
            santri_cooldown_seconds=600.0,
            on_attendance_recorded=self._on_attendance_event,
        )

        # 5. Inisialisasi Camera Stream Reader
        self.use_synthetic = camera_source.lower() == "synthetic"
        if not self.use_synthetic:
            self.stream_reader = CameraStreamReader(stream_url=camera_source, target_fps=config.TARGET_FPS)
        else:
            self.stream_reader = None

        # State Telemetri
        self.last_toast_message: Optional[str] = None
        self.toast_expires_at = 0.0
        self.pipeline_fps = 0.0
        self.last_pipeline_ms = 0.0
        self.total_recorded_count = 0

    def _on_attendance_event(self, event: Dict[str, Any]):
        """Callback saat presensi berhasil dicatat."""
        self.total_recorded_count += 1
        nama = event.get("nama", "Santri")
        sim = event.get("similarity_score", 0.0) * 100.0
        waktu = event.get("waktu_str", "")
        self.last_toast_message = f"[PRESENSI BERHASIL] {nama} ({sim:.1f}%) - {waktu}"
        self.toast_expires_at = time.time() + 4.0  # Tampilkan toast selama 4 detik

    def enroll_santri_sample(
        self,
        santri_id: str,
        nama: str,
        nisn: str,
        embeddings: List[np.ndarray],
        kelas: str = "",
    ):
        """Daftarkan profil santri ke galeri pengenalan wajah."""
        self.matcher.enroll_santri(
            santri_id=santri_id,
            nama=nama,
            nisn=nisn,
            embeddings=embeddings,
            kelas=kelas,
        )

    def process_frame(self, frame: np.ndarray) -> Tuple[np.ndarray, List[Dict[str, Any]]]:
        """
        Proses 1 frame video melalui seluruh pipeline:
        Deteksi -> Pelacakan -> Pengenalan Wajah -> Presensi.
        """
        t0 = time.time()
        self.frame_counter += 1

        # Cek optimasi CPU Skip-Frame
        is_detection_frame = (self.frame_counter % (self.skip_frames + 1) == 0) or (self.frame_counter == 1)

        # 1. Jalankan Deteksi Objek (YOLOv8) jika giliran frame deteksi
        if is_detection_frame:
            detections = self.detector.detect(frame)
        else:
            detections = []

        # 2. Update Deep SORT Tracks (Kalman Filter jalan di semua frame)
        active_tracks = self.tracker.update(detections, frame)

        # Bersihkan track kadaluarsa pada AttendanceManager
        current_track_ids = [t["track_id"] for t in active_tracks]
        self.attendance_manager.cleanup_stale_tracks(current_track_ids)

        # 3. Jalankan Pengenalan Wajah ArcFace pada Track ID aktif
        annotated_frame = frame.copy()
        recognized_matches = []

        for track in active_tracks:
            track_id = track["track_id"]
            x1, y1, x2, y2 = track["bbox"]
            w = max(1, x2 - x1)
            h = max(1, y2 - y1)

            # Potong area wajah (estimasi 40% bagian atas bounding box badan santri)
            face_h = max(20, int(h * 0.45))
            face_crop = frame[y1 : min(frame.shape[0], y1 + face_h), x1 : min(frame.shape[1], x1 + w)]

            match_info = None
            if face_crop.size > 0:
                # Ekstrak 512-d ArcFace embedding
                emb = self.recognizer.extract_embedding_from_crop(face_crop)
                if emb is not None:
                    # Cocokkan dengan galeri santri
                    is_match, matched_santri, score = self.matcher.match_face(emb)
                    if is_match and matched_santri:
                        match_info = {
                            "is_matched": True,
                            "nama": matched_santri.get("nama", "Santri"),
                            "nisn": matched_santri.get("nisn", ""),
                            "similarity": score,
                            "santri_id": matched_santri.get("santri_id"),
                        }
                        # Kirim ke AttendanceManager untuk validasi multi-hit & cooldown
                        self.attendance_manager.process_recognition(
                            track_id=track_id,
                            santri_info=matched_santri,
                            similarity=score,
                            detection_confidence=0.92,
                        )
                    else:
                        match_info = {
                            "is_matched": False,
                            "nama": "Wajah Tidak Dikenal",
                            "similarity": score,
                        }
                        # Wajah di bawah threshold: Jangan buat presensi, catat unknown ke backend
                        self.attendance_manager.process_unrecognized(
                            track_id=track_id,
                            similarity=score,
                            detection_confidence=0.90,
                        )

            recognized_matches.append(match_info)

        # 4. Gambar Visualisasi Lintasan & Identitas Santri
        annotated_frame = self._draw_pipeline_visuals(annotated_frame, active_tracks, recognized_matches)

        dt = time.time() - t0
        self.last_pipeline_ms = dt * 1000.0
        self.pipeline_fps = 1.0 / max(dt, 0.0001)

        # Tambahkan HUD Informasi Pipeline
        annotated_frame = self._draw_hud(annotated_frame, is_detection_frame, len(active_tracks))

        return annotated_frame, active_tracks

    def _draw_pipeline_visuals(
        self,
        frame: np.ndarray,
        tracks: List[Dict[str, Any]],
        matches: List[Optional[Dict[str, Any]]],
    ) -> np.ndarray:
        """Visualisasi bounding box, label nama santri, dan garis lintasan gerak."""
        annotated = frame.copy()

        for idx, trk in enumerate(tracks):
            track_id = trk["track_id"]
            x1, y1, x2, y2 = trk["bbox"]
            match_info = matches[idx] if idx < len(matches) else None

            if match_info and match_info.get("is_matched", False):
                # Santri Teridentifikasi Sah: Bounding box Hijau Zamrud
                color = (0, 210, 80)
                nama = match_info.get("nama", "Santri")
                sim = match_info.get("similarity", 0.0) * 100.0
                header_text = f"#{track_id} {nama}"
                sub_text = f"NISN: {match_info.get('nisn', '')} | Sim: {sim:.1f}%"
            else:
                # Objek Terlacak Tanpa Identitas Terdaftar: Biru Langit
                color = (255, 180, 0)
                header_text = f"Track #{track_id} [Scanning...]"
                sub_text = "Mencocokkan Wajah..."

            # 1. Bounding box
            cv2.rectangle(annotated, (x1, y1), (x2, y2), color, 2)

            # 2. Header Box
            (tw, th), _ = cv2.getTextSize(header_text, cv2.FONT_HERSHEY_SIMPLEX, 0.55, 2)
            cv2.rectangle(annotated, (x1, max(0, y1 - 35)), (x1 + tw + 10, y1), color, -1)
            cv2.putText(
                annotated,
                header_text,
                (x1 + 5, max(16, y1 - 18)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.55,
                (255, 255, 255),
                2,
                cv2.LINE_AA,
            )
            cv2.putText(
                annotated,
                sub_text,
                (x1 + 5, max(28, y1 - 4)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.40,
                (240, 240, 240),
                1,
                cv2.LINE_AA,
            )

            # 3. Garis Lintasan Pergerakan (Motion Trajectory Trail)
            trajectory = trk.get("trajectory", [])
            if len(trajectory) > 1:
                pts = np.array(trajectory, dtype=np.int32).reshape((-1, 1, 2))
                cv2.polylines(annotated, [pts], isClosed=False, color=color, thickness=2)
                cx, cy = trk["centroid"]
                cv2.circle(annotated, (cx, cy), 4, (0, 0, 255), -1)

        return annotated

    def _draw_hud(self, frame: np.ndarray, is_detection_frame: bool, track_count: int) -> np.ndarray:
        """Gambar Header Dashboard & Toast Banner Presensi."""
        annotated = frame.copy()
        h, w = annotated.shape[:2]

        # Top Bar Background (Glassmorphism semi-transparan)
        top_bar = annotated[0:45, 0:w].copy()
        overlay = np.zeros_like(top_bar)
        overlay[:] = (20, 25, 30)
        annotated[0:45, 0:w] = cv2.addWeighted(top_bar, 0.3, overlay, 0.7, 0)

        # Telemetri Teks
        mode_str = "YOLO+SORT" if is_detection_frame else "KALMAN SKIP"
        hud_info = (
            f"PESANTREN AI | Latency: {self.last_pipeline_ms:.1f}ms ({self.pipeline_fps:.1f} FPS) | "
            f"Mode: {mode_str} | Tracks: {track_count} | Presensi Hari Ini: {self.total_recorded_count}"
        )
        cv2.putText(annotated, hud_info, (15, 28), cv2.FONT_HERSHEY_SIMPLEX, 0.52, (0, 255, 200), 2)

        # Toast Banner Notifikasi di Bawah Layar
        now = time.time()
        if self.last_toast_message and now < self.toast_expires_at:
            toast_bar = annotated[h - 50 : h, 0:w].copy()
            overlay_toast = np.zeros_like(toast_bar)
            overlay_toast[:] = (0, 150, 40)  # Hijau Presensi Berhasil
            annotated[h - 50 : h, 0:w] = cv2.addWeighted(toast_bar, 0.25, overlay_toast, 0.75, 0)
            cv2.putText(
                annotated,
                self.last_toast_message,
                (20, h - 18),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.65,
                (255, 255, 255),
                2,
                cv2.LINE_AA,
            )

        return annotated

    def start(self, max_frames: int = 100):
        """Mulai siklus pemrosesan video streaming."""
        logger.info(f"Starting master stream pipeline on source: {self.camera_source}")

        if self.stream_reader:
            self.stream_reader.start()
            time.sleep(1.0)

        t_start = time.time()

        try:
            while self.frame_counter < max_frames or max_frames == 0:
                if self.use_synthetic:
                    # Buat synthetic frame santri yang berjalan perlahan
                    shift = (self.frame_counter * 6) % 360
                    frame = np.ones((480, 640, 3), dtype=np.uint8) * 220
                    cx = 140 + shift
                    cy = 180
                    cv2.circle(frame, (cx, cy), 35, (40, 40, 40), -1)
                    cv2.ellipse(frame, (cx, cy + 120), (50, 90), 0, 0, 360, (60, 60, 60), -1)
                    ret = True
                else:
                    ret, frame = self.stream_reader.read_frame()

                if not ret or frame is None:
                    time.sleep(0.02)
                    continue

                annotated_frame, tracks = self.process_frame(frame)

                if self.frame_counter % 15 == 0:
                    logger.info(
                        f"Frame {self.frame_counter:04d} | Active Tracks: {len(tracks)} | "
                        f"Latency: {self.last_pipeline_ms:.1f}ms | Eff FPS: {self.pipeline_fps:.1f} | "
                        f"Presensi Ingest: {self.total_recorded_count}"
                    )

                if self.gui_enabled:
                    cv2.imshow("Pesantren AI - Master Attendance Stream", annotated_frame)
                    if cv2.waitKey(1) & 0xFF == ord("q"):
                        break

                time.sleep(0.01)

        except KeyboardInterrupt:
            logger.info("Pipeline stopped by operator (Ctrl+C).")
        finally:
            self.stop()

        total_sec = time.time() - t_start
        overall_fps = self.frame_counter / max(total_sec, 0.001)
        logger.info(f"Pipeline finished: {self.frame_counter} frames in {total_sec:.2f}s ({overall_fps:.1f} FPS).")

    def stop(self):
        """Hentikan seluruh reader dan dispatcher."""
        if self.stream_reader:
            self.stream_reader.stop()
        self.attendance_manager.stop()
        if self.gui_enabled:
            cv2.destroyAllWindows()
        logger.info("MasterStreamingPipeline terminated safely.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Pesantren AI - Master Attendance AI Pipeline")
    parser.add_argument("--source", type=str, default="synthetic", help="Camera URL, RTSP, webcam index, or 'synthetic'")
    parser.add_argument("--kamera-id", type=int, default=1, help="Kamera ID in database")
    parser.add_argument("--frames", type=int, default=50, help="Number of frames to process (0 = infinite)")
    parser.add_argument("--skip-frames", type=int, default=2, help="CPU skip-frame factor")
    parser.add_argument("--gui", action="store_true", help="Show OpenCV graphical preview window")
    parser.add_argument("--api-url", type=str, default=config.PRESENSI_ENDPOINT, help="FastAPI attendance endpoint URL")
    args = parser.parse_args()

    pipeline = MasterStreamingPipeline(
        camera_source=args.source,
        kamera_id=args.kamera_id,
        skip_frames=args.skip_frames,
        backend_endpoint=args.api_url,
        gui_enabled=args.gui,
    )
    pipeline.start(max_frames=args.frames)
