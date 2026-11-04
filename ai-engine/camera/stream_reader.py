"""
Pesantren AI System - Camera Stream Reader
Multi-threaded, non-blocking RTSP/HTTP IP Camera reader with real-time frame buffering.
"""
import time
import threading
from typing import Optional, Tuple
import cv2
import numpy as np
from loguru import logger


class CameraStreamReader:
    """
    Non-blocking frame reader.
    Berjalan di background thread untuk menghindari lag/buffer latency pada IP camera.
    """

    def __init__(self, stream_url: str, target_fps: int = 15, reconnect_interval: int = 5):
        self.stream_url = stream_url
        self.target_fps = target_fps
        self.reconnect_interval = reconnect_interval
        
        self.cap: Optional[cv2.VideoCapture] = None
        self.current_frame: Optional[np.ndarray] = None
        self.is_running = False
        self.is_connected = False
        self.lock = threading.Lock()
        self.thread: Optional[threading.Thread] = None
        self.last_frame_time = 0.0
        self.fps_actual = 0.0

    def start(self):
        """Mulai background worker thread penangkap frame."""
        if self.is_running:
            return
        self.is_running = True
        self.thread = threading.Thread(target=self._capture_loop, daemon=True)
        self.thread.start()
        logger.info(f"CameraStreamReader started on {self.stream_url}")

    def stop(self):
        """Hentikan background thread dan release stream."""
        self.is_running = False
        if self.thread and self.thread.is_alive():
            self.thread.join(timeout=2.0)
        self._release_capture()
        logger.info("CameraStreamReader stopped")

    def _init_capture(self) -> bool:
        """Inisialisasi koneksi cv2.VideoCapture."""
        self._release_capture()
        try:
            # Jika URL adalah angka (misal "0"), konversi ke integer untuk webcam lokal
            source = int(self.stream_url) if str(self.stream_url).isdigit() else self.stream_url
            self.cap = cv2.VideoCapture(source)
            if self.cap.isOpened():
                # Set buffer size ke 1 untuk mencegah delay frame lama
                self.cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
                self.is_connected = True
                logger.info(f"Connected to camera: {self.stream_url}")
                return True
        except Exception as e:
            logger.warning(f"Failed to connect to camera {self.stream_url}: {e}")
        self.is_connected = False
        return False

    def _release_capture(self):
        """Release object VideoCapture."""
        if self.cap:
            try:
                self.cap.release()
            except Exception:
                pass
            self.cap = None
        self.is_connected = False

    def _capture_loop(self):
        """Loop internal worker thread untuk grabbing frame."""
        frame_interval = 1.0 / max(1, self.target_fps)
        
        while self.is_running:
            if not self.is_connected or self.cap is None:
                if not self._init_capture():
                    time.sleep(self.reconnect_interval)
                    continue

            start_t = time.time()
            ret, frame = self.cap.read()

            if ret and frame is not None:
                now = time.time()
                with self.lock:
                    self.current_frame = frame
                    if self.last_frame_time > 0:
                        dt = now - self.last_frame_time
                        if dt > 0:
                            self.fps_actual = 0.9 * self.fps_actual + 0.1 * (1.0 / dt)
                    self.last_frame_time = now

                # Throttling sesuai target FPS
                elapsed = time.time() - start_t
                sleep_time = max(0.001, frame_interval - elapsed)
                time.sleep(sleep_time)
            else:
                # Cek jika sumber adalah file video lokal (loop ulang dari frame awal untuk offline testing)
                is_video_file = any(str(self.stream_url).lower().endswith(ext) for ext in [".mp4", ".avi", ".mkv", ".mov"])
                if is_video_file and self.cap is not None:
                    self.cap.set(cv2.CAP_PROP_POS_FRAMES, 0)
                    ret_loop, frame_loop = self.cap.read()
                    if ret_loop and frame_loop is not None:
                        with self.lock:
                            self.current_frame = frame_loop
                        continue

                logger.warning(f"Stream disconnected or frame drop from {self.stream_url}, reconnecting...")
                self._release_capture()
                time.sleep(self.reconnect_interval)

    def read_frame(self) -> Tuple[bool, Optional[np.ndarray]]:
        """
        Ambil frame paling mutakhir secara instan tanpa blocking.
        Return: (success: bool, frame: Optional[np.ndarray])
        """
        with self.lock:
            if self.current_frame is not None:
                return True, self.current_frame.copy()
            return False, None

    def get_status(self) -> dict:
        """Informasi status stream terkini."""
        return {
            "connected": self.is_connected,
            "running": self.is_running,
            "fps_actual": round(self.fps_actual, 1),
            "stream_url": self.stream_url,
        }
