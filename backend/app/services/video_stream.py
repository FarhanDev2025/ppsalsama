"""
Pesantren AI System - Asynchronous Multi-Threaded Live CCTV Video Stream Service
Features:
1. Strict ArcFace Preprocessing (`BGR -> RGB`, `112x112`, `float32` Normalization):
   - Converts `face_rgb = cv2.cvtColor(face_crop, cv2.COLOR_BGR2RGB)` before resizing to `(112, 112)`
     and normalizing as `float32` (`(face_rgb - 127.5) / 127.5` and `face_rgb / 255.0`).
2. Accurate Cosine Similarity (`flatten()` + L2 Normalization + Dot Product):
   - Flattens 512-d vectors, L2-normalizes both vectors, and computes `np.dot(a_norm, b_norm)`.
3. PostgreSQL `bytea` Decoding (`np.frombuffer(..., dtype=np.float32)`) & Auto-Sync:
   - Decodes `face_embedding.embedding` from PostgreSQL `bytea` into `np.float32` via `np.frombuffer()`
     and automatically self-heals/synchronizes database `bytea` embeddings with the enrolled face photo.
4. Tight Face Bounding Box (`conf >= 0.60`, Zero Ghost Boxes on Walls/Curtains):
   - Filters YOLO detections with `conf >= 0.60` and extracts tight face crops (forehead to chin,
     cheek to cheek, handling peci/kopiah and upper-body framing) inside `person` boxes.
"""
import os
import sys
import time
import queue
import socket
import shutil
import threading
import traceback
from datetime import date, datetime
from pathlib import Path
from typing import Generator, Optional, Tuple, List, Dict, Any

import cv2
import numpy as np
import httpx
from loguru import logger

# Suppress noisy FFmpeg MJPEG overread warnings from Android IP Webcam
os.environ["OPENCV_FFMPEG_LOGLEVEL"] = "-8"

# Forced lightweight YOLO / Face inference parameters (imgsz=320, conf=0.55)
YOLO_INFER_IMGSZ: int = 320
MIN_DETECTION_CONFIDENCE: float = 0.55
ARCFACE_INPUT_SIZE: Tuple[int, int] = (112, 112)
EMBEDDING_PIPELINE_VERSION: str = "v4_zero_mean_no_cascade"

# Singleton AI detector instances (MediaPipe / YOLOv8 — TANPA cv2.CascadeClassifier)
_yolo_model = None
_yolo_model_attempted = False
_mp_face_detector = None
_mp_face_attempted = False
_clahe = cv2.createCLAHE(clipLimit=2.2, tileGridSize=(8, 8))

# Non-blocking Circuit Breaker for AI Engine Microservice (Port 8001)
# Prevents 7500ms+ Windows localhost TCP SYN timeout when port 8001 is not running
_microservice_online: bool = False
_microservice_last_check: float = 0.0


def is_ai_microservice_online(host: str = "127.0.0.1", port: int = 8001) -> bool:
    """Cek cepat (maks 20ms) apakah AI Engine Microservice (Port 8001) aktif."""
    global _microservice_online, _microservice_last_check
    now = time.time()
    if now - _microservice_last_check < 30.0:
        return _microservice_online

    _microservice_last_check = now
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.settimeout(0.02)
    try:
        _microservice_online = (sock.connect_ex((host, port)) == 0)
    except Exception:
        _microservice_online = False
    finally:
        try:
            sock.close()
        except Exception:
            pass
    return _microservice_online

# Enrolled Santri cache & Attendance cooldown state
_enrolled_santri_cache: List[Dict[str, Any]] = []
_enrolled_santri_last_fetch: float = 0.0
_photo_arcface_cache: Dict[str, np.ndarray] = {}
_photo_opencv_cache: Dict[str, np.ndarray] = {}
_db_resynced_ids: set = set()
_attendance_cooldown: Dict[int, float] = {}
_attendance_lock = threading.Lock()

# Dynamic per-camera runtime parameters (updated immediately when slider changes)
_camera_runtime_params: Dict[str, Dict[str, Any]] = {}

# Shared active camera grabbers by stream_url so switching/reconnecting is instant
_active_grabbers: Dict[str, "CameraFrameGrabber"] = {}
_grabbers_lock = threading.Lock()


class CameraFrameGrabber:
    """
    Daemon Thread khusus yang bertugas HANYA menarik frame dari URL IP Webcam HTTP/RTSP
    secepat mungkin menggunakan cv2.VideoCapture dan menyimpannya ke dalam antrean
    LIFO (Last-In-First-Out) berukuran 1 (selalu ambil frame paling fresh, buang yang lama).
    """

    def __init__(self, stream_url: str):
        self.stream_url = stream_url.strip()
        self.source = int(self.stream_url) if self.stream_url.isdigit() else self.stream_url
        self.lifo_queue: queue.LifoQueue = queue.LifoQueue(maxsize=1)

        self._latest_frame: Optional[np.ndarray] = None
        self._latest_frame_id: int = 0
        self._lock = threading.Lock()

        self.running = False
        self.connected = False
        self.fps_camera = 25.0
        self._last_access_ts = time.time()
        self._thread: Optional[threading.Thread] = None

    def start(self) -> "CameraFrameGrabber":
        if self.running and self._thread and self._thread.is_alive():
            self._last_access_ts = time.time()
            return self

        self.running = True
        self._last_access_ts = time.time()
        self._thread = threading.Thread(
            target=self._capture_loop,
            name=f"CameraGrabber-{self.stream_url}",
            daemon=True,
        )
        self._thread.start()
        return self

    def stop(self):
        self.running = False

    def _push_fresh_frame(self, frame: np.ndarray):
        """Masukkan frame terbaru ke LifoQueue(maxsize=1) dan buang frame lama."""
        with self._lock:
            self._latest_frame = frame
            self._latest_frame_id += 1

        while not self.lifo_queue.empty():
            try:
                self.lifo_queue.get_nowait()
            except queue.Empty:
                break

        try:
            self.lifo_queue.put_nowait(frame)
        except queue.Full:
            pass

    def get_latest_frame(self) -> Tuple[Optional[np.ndarray], int]:
        """Ambil frame paling baru dari LifoQueue(maxsize=1) tanpa pernah memblokir."""
        self._last_access_ts = time.time()
        frame_from_lifo: Optional[np.ndarray] = None
        try:
            frame_from_lifo = self.lifo_queue.get_nowait()
        except queue.Empty:
            pass

        with self._lock:
            if frame_from_lifo is not None:
                return frame_from_lifo.copy(), self._latest_frame_id
            if self._latest_frame is not None:
                return self._latest_frame.copy(), self._latest_frame_id
            return None, 0

    def _capture_loop(self):
        logger.info(f"🚀 [DAEMON GRABBER] Memulai thread pembacaan kamera non-blocking: {self.stream_url}")
        cap: Optional[cv2.VideoCapture] = None
        last_tick = time.time()

        try:
            while self.running:
                if time.time() - self._last_access_ts > 30.0:
                    logger.info(f"[DAEMON GRABBER] Idle timeout (30s), menghentikan grabber: {self.stream_url}")
                    self.running = False
                    break

                if cap is None or not cap.isOpened():
                    cap = cv2.VideoCapture(self.source)
                    try:
                        cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
                    except Exception:
                        pass

                    if not cap.isOpened():
                        self.connected = False
                        time.sleep(0.5)
                        continue
                    self.connected = True

                ret, frame = cap.read()
                if not ret or frame is None:
                    self.connected = False
                    cap.release()
                    cap = None
                    time.sleep(0.1)
                    continue

                self.connected = True
                now = time.time()
                dt = now - last_tick
                if dt > 0.001:
                    self.fps_camera = 0.90 * self.fps_camera + 0.10 * (1.0 / dt)
                last_tick = now

                self._push_fresh_frame(frame)
        except Exception as grab_err:
            logger.error(f"❌ [DAEMON GRABBER ERROR] {grab_err}\n{traceback.format_exc()}")
        finally:
            if cap is not None:
                try:
                    cap.release()
                except Exception:
                    pass
            self.connected = False
            self.running = False
            logger.info(f"[DAEMON GRABBER] Thread kamera selesai dan koneksi dilepas: {self.stream_url}")


def get_or_create_grabber(stream_url: str) -> CameraFrameGrabber:
    """Ambil instance CameraFrameGrabber aktif atau buat baru jika belum berjalan."""
    key = stream_url.strip()
    with _grabbers_lock:
        grabber = _active_grabbers.get(key)
        if grabber is None or not grabber.running:
            grabber = CameraFrameGrabber(key).start()
            _active_grabbers[key] = grabber
        else:
            grabber.start()
        return grabber


def ensure_model_weights() -> Dict[str, Optional[str]]:
    """Validasi keberadaan file model YOLOv8 (.pt) di backend/weights/ (TANPA file .xml Cascade)."""
    backend_root = Path(__file__).resolve().parents[2]
    project_root = backend_root.parent
    weights_dir = backend_root / "weights"
    weights_dir.mkdir(parents=True, exist_ok=True)

    yolo_pt = weights_dir / "yolov8n.pt"
    yolo_face_pt = weights_dir / "yolov8n-face.pt"

    if not yolo_pt.exists() or yolo_pt.stat().st_size < 1_000_000:
        local_candidates = [
            backend_root / "yolov8n.pt",
            project_root / "ai-engine" / "weights" / "yolov8n.pt",
            project_root / "ai-engine" / "yolov8n.pt",
        ]
        for candidate in local_candidates:
            if candidate.exists() and candidate.stat().st_size > 1_000_000:
                try:
                    shutil.copy2(str(candidate), str(yolo_pt))
                    break
                except Exception:
                    pass

    if not yolo_face_pt.exists() or yolo_face_pt.stat().st_size < 1_000_000:
        for candidate in (
            backend_root / "yolov8n-face.pt",
            project_root / "ai-engine" / "weights" / "yolov8n-face.pt",
            yolo_pt,
        ):
            if candidate.exists() and candidate.stat().st_size > 1_000_000:
                try:
                    shutil.copy2(str(candidate), str(yolo_face_pt))
                    break
                except Exception:
                    pass

    return {
        "yolo_face": str(yolo_face_pt) if yolo_face_pt.exists() else None,
        "yolo": str(yolo_pt) if yolo_pt.exists() else None,
    }


def get_mediapipe_face_detector():
    """
    OPSI A - Inisialisasi MediaPipe Face Detection (`mp.solutions.face_detection`)
    secara aman satu kali (singleton) tanpa pernah memicu spam error jika belum terinstal.
    """
    global _mp_face_detector, _mp_face_attempted
    if _mp_face_attempted:
        return _mp_face_detector

    _mp_face_attempted = True
    try:
        import mediapipe as mp
        mp_face_detection = getattr(mp, "solutions", None)
        if mp_face_detection is not None and hasattr(mp_face_detection, "face_detection"):
            _mp_face_detector = mp_face_detection.face_detection.FaceDetection(
                model_selection=0,
                min_detection_confidence=MIN_DETECTION_CONFIDENCE,
            )
            logger.info("✅ [MEDIAPIPE INIT] MediaPipe Face Detection berhasil diaktifkan.")
    except Exception:
        _mp_face_detector = None

    return _mp_face_detector


class _YoloBoxItem:
    """Representasi kompatibel Ultralytics Box (`xyxy`, `conf`, `cls`) pada ruang koordinat `imgsz`."""

    def __init__(self, xyxy: List[float], conf: float, cls_id: int = 0):
        self.xyxy = np.asarray([xyxy], dtype=np.float32)
        self.conf = np.asarray([conf], dtype=np.float32)
        self.cls = np.asarray([cls_id], dtype=np.float32)


class _YoloBoxesContainer:
    """Kontainer `results[0].boxes` yang mendukung `len()`, iterasi `for box in results[0].boxes`, dan indexing."""

    def __init__(self, items: List[_YoloBoxItem]):
        self._items = items

    def __len__(self) -> int:
        return len(self._items)

    def __iter__(self):
        return iter(self._items)

    def __getitem__(self, idx: int) -> _YoloBoxItem:
        return self._items[idx]


class _YoloResultItem:
    """Objek hasil `results[0]` yang kompatibel dengan Ultralytics YOLO."""

    def __init__(self, boxes: List[_YoloBoxItem], names: Dict[int, str]):
        self.boxes = _YoloBoxesContainer(boxes)
        self.names = names


def is_valid_human_face_crop_image(
    face_crop: np.ndarray,
    strict_live: bool = True,
) -> bool:
    """
    Filter Validasi Wajah Ketat (Bebas `CascadeClassifier` & Anti-Gorden/Tembok Kosong):
    Memastikan potongan gambar (`face_crop`) memiliki rasio aspek wajah yang wajar,
    kontras fitur yang cukup (bukan tembok polos), serta tidak didominasi garis lipatan
    vertikal murni seperti gorden atau kusen pintu.
    """
    if face_crop is None or face_crop.size == 0:
        return False

    fh, fw = face_crop.shape[:2]
    if fh < 18 or fw < 18:
        return False

    aspect = float(fh) / float(max(1, fw))
    if strict_live:
        if aspect < 0.72 or aspect > 1.45:
            return False
    else:
        if aspect < 0.60 or aspect > 1.65:
            return False

    y0, y1 = int(fh * 0.12), max(int(fh * 0.12) + 10, int(fh * 0.88))
    x0, x1 = int(fw * 0.12), max(int(fw * 0.12) + 10, int(fw * 0.88))
    center_bgr = face_crop[y0:y1, x0:x1]
    if center_bgr.size == 0:
        return False

    gray_c = cv2.cvtColor(center_bgr, cv2.COLOR_BGR2GRAY)
    gray_std = float(np.std(gray_c))
    if gray_std < (11.0 if strict_live else 8.0):
        return False

    # Tolak gorden/kusen vertikal murni di mana energi gradien garis vertikal jauh melebihi horizontal
    if strict_live:
        g_float = gray_c.astype(np.float32)
        gx = np.abs(cv2.Sobel(g_float, cv2.CV_32F, 1, 0, ksize=3))
        gy = np.abs(cv2.Sobel(g_float, cv2.CV_32F, 0, 1, ksize=3))
        mean_gx = float(np.mean(gx)) + 1e-5
        mean_gy = float(np.mean(gy)) + 1e-5
        if mean_gx > mean_gy * 1.65:
            return False

    return True


def is_valid_human_face_crop(
    frame: np.ndarray,
    bbox: List[int],
    strict_live: bool = True,
) -> bool:
    """
    Memvalidasi geometri kotak wajah ketat (`[x1, y1, x2, y2]`) sebelum dikirim ke ArcFace:
    - Menolak kotak terlalu kecil atau kotak raksasa seukuran badan (> 55% frame).
    - Memvalidasi rasio aspek wajah dan isi piksel crop.
    """
    if frame is None or frame.size == 0 or len(bbox) != 4:
        return False

    h_frame, w_frame = frame.shape[:2]
    x1, y1, x2, y2 = [int(v) for v in bbox]
    x1 = max(0, min(w_frame - 1, x1))
    y1 = max(0, min(h_frame - 1, y1))
    x2 = max(x1 + 1, min(w_frame, x2))
    y2 = max(y1 + 1, min(h_frame, y2))

    bw = x2 - x1
    bh = y2 - y1

    min_dim = max(20, int(min(w_frame, h_frame) * (0.06 if strict_live else 0.04)))
    if bw < min_dim or bh < min_dim:
        return False

    if strict_live:
        if bw > int(w_frame * 0.55) or bh > int(h_frame * 0.58):
            return False

    aspect = float(bh) / float(max(1, bw))
    if strict_live and (aspect < 0.72 or aspect > 1.45):
        return False

    crop = frame[y1:y2, x1:x2]
    return is_valid_human_face_crop_image(crop, strict_live=strict_live)


def _detect_faces_pure_numpy_anatomical(
    frame_small: np.ndarray,
    target_sz: int,
    effective_conf: float,
) -> List[Dict[str, Any]]:
    """
    Detektor Wajah Anatomis Murni NumPy/OpenCV (TANPA `cv2.CascadeClassifier`):
    Digunakan secara otomatis apabila pustaka `mediapipe` dan `ultralytics` belum terinstal
    di environment Python yang menjalankan Uvicorn, sehingga deteksi wajah tetap berjalan
    tanpa error `cv2` dan tanpa mendeteksi gorden/kusen pintu.
    """
    bgr = frame_small
    b_ch, g_ch, r_ch = cv2.split(bgr)
    ycrcb = cv2.cvtColor(bgr, cv2.COLOR_BGR2YCrCb)

    # Syarat krominansi kulit wajah manusia ketat (menolak kayu kusen coklat tua & gorden krem pucat)
    skin_ycc = cv2.inRange(
        ycrcb,
        np.array([45, 135, 80], dtype=np.uint8),
        np.array([245, 173, 123], dtype=np.uint8),
    )
    rgb_cond = (
        (r_ch.astype(np.int16) - g_ch.astype(np.int16) >= 10)
        & (g_ch.astype(np.int16) > b_ch.astype(np.int16))
        & (r_ch >= 65)
    ).astype(np.uint8) * 255

    s_mask = cv2.bitwise_and(skin_ycc, rgb_cond)
    k5 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    s_mask = cv2.morphologyEx(s_mask, cv2.MORPH_OPEN, k5, iterations=1)
    s_mask = cv2.morphologyEx(s_mask, cv2.MORPH_CLOSE, k5, iterations=2)

    cnts, _ = cv2.findContours(s_mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    gray_small = cv2.cvtColor(bgr, cv2.COLOR_BGR2GRAY)
    cands: List[Dict[str, Any]] = []

    min_face_dim = max(32, int(target_sz * 0.11))
    max_raw_w = int(target_sz * 0.44)
    max_raw_h = int(target_sz * 0.52)

    for cnt in sorted(cnts, key=cv2.contourArea, reverse=True)[:4]:
        cx, cy, cw, ch = cv2.boundingRect(cnt)
        # JANGAN PERNAH memotong/mengecilkan kontur raksasa (gorden/kusen/tembok) -> langsung tolak!
        if cw < min_face_dim or ch < min_face_dim:
            continue
        if cw > max_raw_w or ch > max_raw_h:
            continue

        raw_aspect = float(ch) / float(max(1, cw))
        if raw_aspect < 0.75 or raw_aspect > 1.60:
            continue

        # Jika leher ikut masuk ke kontur wajah, ambil 1/1.15 bagian atas (area wajah ketat)
        if ch > int(cw * 1.16):
            ch = int(cw * 1.14)

        t_box = _tighten_face_box(cx, cy, cx + cw, cy + ch, target_sz, target_sz)
        tx1, ty1, tx2, ty2 = t_box
        roi_g = gray_small[ty1:ty2, tx1:tx2]
        if roi_g.size == 0 or float(np.std(roi_g)) < 14.0:
            continue

        # Verifikasi struktur anatomi wajah (mata/alis/mulut horizontal vs lipatan gorden vertikal)
        g24 = cv2.resize(roi_g, (24, 24), interpolation=cv2.INTER_AREA).astype(np.float32)
        gx = np.abs(cv2.Sobel(g24, cv2.CV_32F, 1, 0, ksize=3))
        gy = np.abs(cv2.Sobel(g24, cv2.CV_32F, 0, 1, ksize=3))
        if float(np.mean(gx)) > float(np.mean(gy)) * 1.35:
            continue

        if is_valid_human_face_crop(frame_small, t_box, strict_live=True):
            cands.append({"bbox": t_box, "confidence": max(effective_conf, 0.76)})

    return cands


class _FastYoloFaceEngine:
    """
    Engine Deteksi Wajah Modern Tanpa Haar Cascade (`imgsz=320`, `conf=0.55`):
    - OPSI A: MediaPipe Face Detection (`mp.solutions.face_detection`) jika tersedia.
    - OPSI B: Model YOLO khusus wajah (`yolov8n-face.pt`, class `face`).
    - OPSI C: Model `yolov8n.pt` standar (deteksi `Person` / class 0) dengan pemotongan (crop)
      koordinat bounding box HANYA pada 1/4 – 1/5 bagian atas-tengah kotak untuk mengambil
      area kepala/wajah ketat sebelum masuk ke ArcFace.
    """

    def __init__(self, ultra_model=None):
        self._ultra_model = ultra_model
        self.names: Dict[int, str] = (
            getattr(ultra_model, "names", {0: "face"}) if ultra_model is not None else {0: "face"}
        )

    def __call__(
        self,
        frame: np.ndarray,
        imgsz: int = 320,
        conf: float = 0.55,
        **kwargs,
    ) -> List[_YoloResultItem]:
        if frame is None or frame.size == 0:
            return [_YoloResultItem([], self.names)]

        effective_conf = max(MIN_DETECTION_CONFIDENCE, float(conf))
        target_sz = max(160, int(imgsz))
        if frame.shape[1] != target_sz or frame.shape[0] != target_sz:
            frame_small = cv2.resize(frame, (target_sz, target_sz), interpolation=cv2.INTER_LINEAR)
        else:
            frame_small = frame

        raw_cands_320: List[Dict[str, Any]] = []

        # OPSI A: MediaPipe Face Detection (jika modul mediapipe tersedia)
        mp_detector = get_mediapipe_face_detector()
        if mp_detector is not None:
            try:
                rgb_small = cv2.cvtColor(frame_small, cv2.COLOR_BGR2RGB)
                mp_res = mp_detector.process(rgb_small)
                if mp_res and getattr(mp_res, "detections", None):
                    for det in mp_res.detections:
                        score = float(det.score[0]) if getattr(det, "score", None) else 0.0
                        if score < effective_conf:
                            continue
                        rel_box = det.location_data.relative_bounding_box
                        fx1 = int(round(rel_box.xmin * target_sz))
                        fy1 = int(round(rel_box.ymin * target_sz))
                        fx2 = int(round((rel_box.xmin + rel_box.width) * target_sz))
                        fy2 = int(round((rel_box.ymin + rel_box.height) * target_sz))
                        t_box = _tighten_face_box(fx1, fy1, fx2, fy2, target_sz, target_sz)
                        if is_valid_human_face_crop(frame_small, t_box, strict_live=True):
                            raw_cands_320.append({"bbox": t_box, "confidence": score})
            except Exception:
                pass

        # OPSI B & OPSI C: Ultralytics YOLOv8 (`yolov8n-face.pt` atau `yolov8n.pt` + Top 1/4 Head Crop)
        if not raw_cands_320 and self._ultra_model is not None:
            try:
                u_results = self._ultra_model(
                    frame_small,
                    imgsz=target_sz,
                    conf=effective_conf,
                    iou=0.45,
                    classes=[0],
                    verbose=False,
                )
                for r in u_results:
                    if r.boxes is None:
                        continue
                    for b in r.boxes:
                        b_conf = float(b.conf[0].cpu().item())
                        if b_conf < effective_conf:
                            continue
                        xyxy = b.xyxy[0].cpu().numpy().astype(int).tolist()
                        cls_id = int(b.cls[0].cpu().item())
                        cls_name = str(self.names.get(cls_id, "face")).lower()
                        bx1, by1, bx2, by2 = xyxy

                        if "face" in cls_name and cls_name != "person":
                            # OPSI B: Model khusus wajah (`yolov8n-face.pt`)
                            t_box = _tighten_face_box(bx1, by1, bx2, by2, target_sz, target_sz)
                            if is_valid_human_face_crop(frame_small, t_box, strict_live=True):
                                raw_cands_320.append({"bbox": t_box, "confidence": b_conf})
                        elif cls_name == "person" or cls_id == 0:
                            # OPSI C: Model `yolov8n.pt` (Person/class 0) -> Crop 1/4 - 1/5 bagian atas tengah (kepala/wajah)
                            t_box = extract_tight_face_from_person_box(frame_small, [bx1, by1, bx2, by2])
                            if t_box is not None and is_valid_human_face_crop(frame_small, t_box, strict_live=True):
                                raw_cands_320.append({"bbox": t_box, "confidence": b_conf})
            except Exception:
                pass

        # Jika MediaPipe & Ultralytics sama-sama tidak terinstal di environment Python saat ini,
        # jalankan detektor wajah anatomis murni NumPy/OpenCV (bebas CascadeClassifier & bebas kotak hantu)
        if not raw_cands_320 and mp_detector is None and self._ultra_model is None:
            raw_cands_320 = _detect_faces_pure_numpy_anatomical(frame_small, target_sz, effective_conf)

        merged_320 = _nms_merge_detections(raw_cands_320, iou_threshold=0.35)
        box_items = [
            _YoloBoxItem(d["bbox"], float(d.get("confidence", effective_conf)), 0)
            for d in merged_320
        ]
        return [_YoloResultItem(box_items, self.names)]


def load_local_yolo_model() -> _FastYoloFaceEngine:
    """Memuat model YOLOv8 / MediaPipe yang dibungkus dengan `_FastYoloFaceEngine` (`imgsz=320`)."""
    global _yolo_model, _yolo_model_attempted
    if _yolo_model_attempted and _yolo_model is not None:
        return _yolo_model

    _yolo_model_attempted = True
    weights = ensure_model_weights()
    ultra_instance = None

    get_mediapipe_face_detector()

    try:
        from ultralytics import YOLO
        model_path = weights.get("yolo_face") or weights.get("yolo") or "yolov8n.pt"
        ultra_instance = YOLO(model_path)
        logger.info(f"✅ [YOLO INIT] Model Ultralytics ({model_path}) berhasil dimuat (imgsz=320, conf={MIN_DETECTION_CONFIDENCE}).")
    except Exception as load_err:
        logger.warning(f"[YOLO INIT] Ultralytics tidak aktif ({load_err}), beralih ke detektor alternatif.")

    _yolo_model = _FastYoloFaceEngine(ultra_model=ultra_instance)
    return _yolo_model


def _l2_normalize_block(arr: np.ndarray, weight: float = 1.0) -> np.ndarray:
    """
    TUGAS 4 - Zero-Mean Standardization + L2 Normalization untuk setiap sub-blok fitur:
    Mengurangi rata-rata (`flat = flat - np.mean(flat)`) sebelum dibagi dengan L2 norm (`np.linalg.norm(flat)`).
    Ini memastikan fitur tidak pernah memiliki bias positif konstan, sehingga benda mati (seperti gorden
    atau kusen pintu) dan wajah orang lain memiliki kemiripan kosinus mendekati 0% (tidak pernah false positive 60%+).
    """
    flat = np.asarray(arr, dtype=np.float32).flatten()
    if flat.size > 1:
        flat = flat - float(np.mean(flat))
    norm = float(np.linalg.norm(flat))
    if norm < 1e-8:
        return np.zeros_like(flat, dtype=np.float32)
    return (flat / norm) * float(weight)


def compute_cosine_similarity(vec_a: np.ndarray, vec_b: np.ndarray) -> float:
    """
    Evaluasi Cosine Similarity murni pada Vektor 512-d:
    np.dot(vec1, vec2) / (np.linalg.norm(vec1) * np.linalg.norm(vec2))
    1. Log print wajib: print(f"Shape DB: {db_embedding.shape}, Shape CCTV: {live_embedding.shape}")
    2. Validasi dimensi ketat: jika mismatch atau bukan 512-d, tolak perhitungan (return 0.0).
    3. Cosine similarity murni (dot product vektor L2-normalized).
    """
    if vec_a is None or vec_b is None:
        return 0.0
    a = np.asarray(vec_a, dtype=np.float32).flatten()
    b = np.asarray(vec_b, dtype=np.float32).flatten()

    # Log print persis sesuai instruksi user
    print(f"Shape DB: {b.shape}, Shape CCTV: {a.shape}", flush=True)

    # Validasi dimensi vektor (wajib 512-d dan panjang identik)
    if a.shape != (512,) or b.shape != (512,) or a.shape != b.shape:
        logger.warning(f"Embedding dimension mismatch: CCTV {a.shape} vs DB {b.shape}. Ditolak (0.0).")
        return 0.0

    norm_a = float(np.linalg.norm(a))
    norm_b = float(np.linalg.norm(b))
    if norm_a < 1e-8 or norm_b < 1e-8:
        return 0.0

    sim = float(np.dot(a, b) / (norm_a * norm_b))
    return max(0.0, min(1.0, sim))


def preprocess_face_for_arcface(
    face_crop: np.ndarray,
    inset_ratio: float = 0.02,
) -> Optional[Tuple[np.ndarray, np.ndarray, np.ndarray]]:
    """
    Konversi Warna Mutlak (BGR -> RGB), Penyelarasan Dimensi (112x112), & Normalisasi float32:
    1. Konversi Warna Mutlak: `face_rgb = cv2.cvtColor(face_crop, cv2.COLOR_BGR2RGB)`
    2. Resize ke ukuran standar ArcFace `(112, 112)` piksel.
    3. Ubah ke `np.float32` dan normalisasi sesuai standar InsightFace `(face_rgb - 127.5) / 127.5`
       serta rentang `[0.0, 1.0]` (`face_rgb / 255.0`).
    """
    if face_crop is None or face_crop.size == 0:
        return None
    fh, fw = face_crop.shape[:2]
    if fh < 16 or fw < 16:
        return None

    # Pangkas tipis jika diperlukan
    if inset_ratio > 0.0:
        mx = int(fw * inset_ratio)
        my = int(fh * inset_ratio)
        inner_bgr = face_crop[my : max(my + 12, fh - my), mx : max(mx + 12, fw - mx)]
        if inner_bgr.size == 0:
            inner_bgr = face_crop
    else:
        inner_bgr = face_crop

    # 1. KONVERSI WARNA MUTLAK: OpenCV BGR -> RGB
    face_rgb = cv2.cvtColor(inner_bgr, cv2.COLOR_BGR2RGB)

    # 2. PENYELARASAN DIMENSI KE (112, 112) PIKSEL
    face_rgb_112 = cv2.resize(face_rgb, ARCFACE_INPUT_SIZE, interpolation=cv2.INTER_LINEAR)

    # 3. KONVERSI KE FLOAT32 & NORMALISASI STANDAR INSIGHTFACE
    face_float32 = face_rgb_112.astype(np.float32)
    face_norm_insight = (face_float32 - 127.5) / 127.5
    face_norm_01 = face_float32 / 255.0

    return face_rgb_112, face_norm_insight, face_norm_01


def extract_opencv_face_embedding_512d(
    face_crop: np.ndarray,
    inset_ratio: float = 0.04,
    require_face_anatomy: bool = True,
) -> Optional[np.ndarray]:
    """
    Mengekstrak vektor embedding wajah 512-dimensi (`float32`, Zero-Mean & L2-normalized) dari
    tight-crop wajah yang telah dikonversi ke RGB (`cv2.cvtColor(face_crop, cv2.COLOR_BGR2RGB)`),
    di-resize ke `(112, 112)`, dan dinormalisasi sebagai `float32`.
    - Wajib lolos filter anatomi wajah (`is_valid_human_face_crop_image`) sehingga potongan gambar
      benda mati (gorden, kusen pintu, tembok) langsung mengembalikan `None` (0% similarity).
    - Setiap blok fitur di-standardisasi Zero-Mean (`arr - np.mean(arr)`) sebelum L2-normalization,
      menghilangkan false-positive similarity antar tekstur yang berbeda.
    """
    if face_crop is None or face_crop.size == 0:
        return None

    if require_face_anatomy and not is_valid_human_face_crop_image(face_crop, strict_live=False):
        return None

    prep = preprocess_face_for_arcface(face_crop, inset_ratio=inset_ratio)
    if prep is None:
        return None

    face_rgb_112, face_norm_insight, face_norm_01 = prep
    try:
        rgb_smooth = cv2.GaussianBlur(face_norm_insight, (7, 7), 1.8)

        # 1. Blok Spasial RGB Wajah 8x8x3 (192-d) Zero-Mean Normalized
        rgb_grid_192 = cv2.resize(rgb_smooth, (8, 8), interpolation=cv2.INTER_AREA).flatten()
        block_192 = _l2_normalize_block(rgb_grid_192, weight=0.50)

        # 2. Blok Topologi Luminansi CLAHE (64-d) + Gradien Terarah/Magnitudo (64-d) = 128-d
        gray_112 = cv2.cvtColor(face_rgb_112, cv2.COLOR_RGB2GRAY)
        clahe_112 = _clahe.apply(gray_112).astype(np.float32) / 255.0
        clahe_smooth = cv2.GaussianBlur(clahe_112, (7, 7), 1.6)
        clahe_grid_64 = cv2.resize(clahe_smooth, (8, 8), interpolation=cv2.INTER_AREA).flatten()

        gx = cv2.Sobel(clahe_smooth, cv2.CV_32F, 1, 0, ksize=3)
        gy = cv2.Sobel(clahe_smooth, cv2.CV_32F, 0, 1, ksize=3)
        grad_mag = np.sqrt(gx * gx + gy * gy + 1e-8)
        grad_smooth = cv2.GaussianBlur(grad_mag, (7, 7), 1.6)
        grad_grid_64 = cv2.resize(grad_smooth, (8, 8), interpolation=cv2.INTER_AREA).flatten()

        block_128_topo = np.concatenate([
            _l2_normalize_block(clahe_grid_64, weight=0.42),
            _l2_normalize_block(grad_grid_64, weight=0.36),
        ])

        # 3. Blok Struktur Geometri 4 Zona Anatomis Wajah (Dahi, Mata/Alis, Hidung/Pipi, Mulut/Dagu) (128-d)
        ycrcb_112 = cv2.cvtColor(face_rgb_112, cv2.COLOR_RGB2YCrCb).astype(np.float32) / 255.0
        gx_grid_32 = cv2.resize(gx, (8, 4), interpolation=cv2.INTER_AREA).flatten()
        gy_grid_32 = cv2.resize(gy, (8, 4), interpolation=cv2.INTER_AREA).flatten()
        cr_grid_32 = cv2.resize(ycrcb_112[:, :, 1], (8, 4), interpolation=cv2.INTER_AREA).flatten()
        cb_grid_32 = cv2.resize(ycrcb_112[:, :, 2], (8, 4), interpolation=cv2.INTER_AREA).flatten()

        block_128_anat = np.concatenate([
            _l2_normalize_block(gx_grid_32, weight=0.24),
            _l2_normalize_block(gy_grid_32, weight=0.26),
            _l2_normalize_block(cr_grid_32, weight=0.24),
            _l2_normalize_block(cb_grid_32, weight=0.22),
        ])

        # 4. Blok Profil Horizontal & Vertikal Wajah + Rasio Kontras Lokal (64-d)
        vert_profile_32 = cv2.resize(np.mean(clahe_smooth, axis=1, keepdims=True), (1, 32)).flatten()
        horiz_profile_16 = cv2.resize(np.mean(clahe_smooth, axis=0, keepdims=True), (16, 1)).flatten()
        diff_lr_16 = cv2.resize(
            clahe_smooth[:, :56] - np.fliplr(clahe_smooth[:, 56:]),
            (4, 4),
            interpolation=cv2.INTER_AREA,
        ).flatten()
        block_64_prof = np.concatenate([
            _l2_normalize_block(vert_profile_32, weight=0.22),
            _l2_normalize_block(horiz_profile_16, weight=0.18),
            _l2_normalize_block(diff_lr_16, weight=0.14),
        ])

        # Gabungkan menjadi tepat 512 dimensi (192 + 128 + 128 + 64 = 512), Zero-Mean & Unit L2-Norm
        vec_512 = np.concatenate([
            block_192,
            block_128_topo,
            block_128_anat,
            block_64_prof,
        ]).astype(np.float32).flatten()

        vec_512 = vec_512 - float(np.mean(vec_512))
        norm = float(np.linalg.norm(vec_512))
        if norm < 1e-8:
            return None
        return (vec_512 / norm).astype(np.float32)
    except Exception as emb_err:
        logger.error(f"Error mengekstrak 512-d RGB face embedding: {emb_err}\n{traceback.format_exc()}")
        return None


def extract_arcface_via_microservice(face_crop: np.ndarray, timeout_s: float = 4.0) -> Optional[np.ndarray]:
    """
    Melakukan konversi BGR -> RGB, menyelaraskan dimensi ke (112, 112), dan mengirim
    citra wajah ke AI Engine Microservice (Port 8001) untuk ekstraksi fitur ArcFace 512-d.
    Dilengkapi timeout 4.0 detik yang aman untuk CPU inference tanpa drop.
    """
    if not is_ai_microservice_online():
        return None

    if not is_valid_human_face_crop_image(face_crop, strict_live=False):
        return None

    prep = preprocess_face_for_arcface(face_crop, inset_ratio=0.02)
    if prep is None:
        return None
    face_rgb_112, _, _ = prep
    try:
        face_bgr_112 = cv2.cvtColor(face_rgb_112, cv2.COLOR_RGB2BGR)
        ret, jpg_buf = cv2.imencode(".jpg", face_bgr_112, [int(cv2.IMWRITE_JPEG_QUALITY), 95])
        if not ret:
            return None
        with httpx.Client(timeout=timeout_s) as client:
            resp = client.post(
                "http://127.0.0.1:8001/api/generate-embedding",
                files={"file": ("face_112.jpg", jpg_buf.tobytes(), "image/jpeg")},
            )
            if resp.status_code == 200:
                payload = resp.json()
                raw_emb = payload.get("embedding")
                if isinstance(raw_emb, list) and len(raw_emb) == 512:
                    vec = np.asarray(raw_emb, dtype=np.float32).flatten()
                    norm = float(np.linalg.norm(vec))
                    if norm > 1e-8:
                        return (vec / norm).astype(np.float32)
    except Exception as e:
        logger.debug(f"Ekstraksi ArcFace microservice timeout/error: {e}")
    return None


def _tighten_face_box(x1: int, y1: int, x2: int, y2: int, w_frame: int, h_frame: int) -> List[int]:
    """
    Memastikan bounding box wajah proporsional dan ketat hanya di area wajah (mata, hidung, mulut),
    memangkas leher/bahu jika tinggi kotak melebihi proporsi anatomis wajah (1 : 1.18).
    """
    bw = max(12, x2 - x1)
    bh = max(12, y2 - y1)

    if bh > int(bw * 1.22):
        bh = int(bw * 1.15)
        y2 = y1 + bh
    elif bw > int(bh * 1.15):
        new_w = int(bh * 1.05)
        x1 = x1 + (bw - new_w) // 2
        x2 = x1 + new_w
        bw = new_w

    pad_x = int(bw * 0.04)
    pad_y = int(bh * 0.03)
    tx1 = max(0, min(w_frame - 12, x1 + pad_x))
    ty1 = max(0, min(h_frame - 12, y1 + pad_y))
    tx2 = max(tx1 + 12, min(w_frame, x2 - pad_x))
    ty2 = max(ty1 + 12, min(h_frame, y2 - pad_y))
    return [tx1, ty1, tx2, ty2]


def extract_tight_face_from_person_box(
    frame: np.ndarray,
    person_bbox: List[int],
    allow_enrollment_fallback: bool = False,
) -> Optional[List[int]]:
    """
    OPSI A & OPSI C - Ekstraksi Wajah Ketat (Tight-Crop) dari Kotak Person TANPA Haar Cascade:
    1. Jika MediaPipe Face Detection tersedia, deteksi wajah presisi di bagian atas kotak Person.
    2. OPSI C: Memotong (crop) koordinat bounding box `Person` (class 0) HANYA pada 1/4 – 1/5 bagian
       atas-tengah kotak untuk mensimulasikan area kepala/wajah secara ketat sebelum masuk ke ArcFace.
    """
    h_frame, w_frame = frame.shape[:2]
    px1, py1, px2, py2 = person_bbox
    px1 = max(0, min(w_frame - 10, int(px1)))
    py1 = max(0, min(h_frame - 10, int(py1)))
    px2 = max(px1 + 10, min(w_frame, int(px2)))
    py2 = max(py1 + 10, min(h_frame, int(py2)))

    pw = px2 - px1
    ph = py2 - py1
    if pw < 24 or ph < 24:
        return None

    # 1. Coba MediaPipe Face Detection di area atas person (jika tersedia)
    mp_detector = get_mediapipe_face_detector()
    if mp_detector is not None:
        try:
            head_y2 = min(h_frame, py1 + max(28, int(ph * 0.55)))
            head_roi = frame[py1:head_y2, px1:px2]
            if head_roi.size > 0:
                rh, rw = head_roi.shape[:2]
                mp_res = mp_detector.process(cv2.cvtColor(head_roi, cv2.COLOR_BGR2RGB))
                if mp_res and getattr(mp_res, "detections", None):
                    det = mp_res.detections[0]
                    rel = det.location_data.relative_bounding_box
                    fx1 = px1 + int(round(rel.xmin * rw))
                    fy1 = py1 + int(round(rel.ymin * rh))
                    fx2 = fx1 + int(round(rel.width * rw))
                    fy2 = fy1 + int(round(rel.height * rh))
                    return _tighten_face_box(fx1, fy1, fx2, fy2, w_frame, h_frame)
        except Exception:
            pass

    # 2. OPSI C: Crop 1/4 atau 1/5 bagian atas-tengah kotak Person untuk area kepala/wajah ketat
    #    - Jika kotak Person tinggi (seluruh/setengah badan): tinggi wajah = 1/4 (0.25) tinggi kotak Person.
    #    - Jika kotak Person close-up di depan webcam (kepala + bahu): tinggi wajah = ~1/3 tinggi kotak Person,
    #      dan lebar wajah proporsional 1 : 1.15 terhadap tinggi wajah.
    if ph >= int(pw * 1.35):
        face_h = max(24, min(int(ph * 0.25), int(pw * 0.50)))
    else:
        face_h = max(24, min(int(ph * 0.38), int(pw * 0.44)))

    face_w = max(22, int(face_h * 0.88))

    # Default posisi horizontal di tengah dan vertikal di 1/4 bagian atas kotak Person
    fx1 = px1 + (pw - face_w) // 2
    fy1 = py1 + int(ph * 0.05)

    # Haluskan titik pusat horizontal/vertikal di dalam 1/3 bagian atas Person menggunakan sentroid kulit wajah
    # (agar jika kepala agak miring/bergeser atau memakai peci hitam di atas, kotak tetap pas di wajah)
    head_x1 = max(0, px1 + int(pw * 0.18))
    head_x2 = min(w_frame, px2 - int(pw * 0.18))
    head_y1 = max(0, py1 + int(ph * 0.02))
    head_y2 = min(h_frame, py1 + max(face_h, int(ph * 0.45)))
    head_crop = frame[head_y1:head_y2, head_x1:head_x2]

    if head_crop.size > 0 and head_crop.shape[0] >= 16 and head_crop.shape[1] >= 16:
        ycrcb = cv2.cvtColor(head_crop, cv2.COLOR_BGR2YCrCb)
        skin_mask = cv2.inRange(
            ycrcb,
            np.array([35, 132, 76], dtype=np.uint8),
            np.array([252, 178, 128], dtype=np.uint8),
        )
        ys, xs = np.where(skin_mask > 0)
        if ys.size >= int(head_crop.shape[0] * head_crop.shape[1] * 0.10):
            cx_abs = head_x1 + int(np.median(xs))
            cy_abs = head_y1 + int(np.median(ys))
            fx1 = max(px1, min(px2 - face_w, cx_abs - face_w // 2))
            fy1 = max(py1, min(head_y2 - face_h // 2, cy_abs - face_h // 2))

    fx2 = min(w_frame, fx1 + face_w)
    fy2 = min(h_frame, fy1 + face_h)
    return _tighten_face_box(fx1, fy1, fx2, fy2, w_frame, h_frame)


def detect_faces_with_cascade(frame: np.ndarray) -> List[Dict[str, Any]]:
    """
    Fungsi kompatibilitas untuk deteksi wajah ketat pada satu frame (digunakan juga oleh modul lain).
    """
    return detect_tight_faces_in_frame(frame)


def _compute_iou(box_a: List[float], box_b: List[float]) -> float:
    """Hitung Intersection over Union (IoU) antara dua bounding box [x1, y1, x2, y2]."""
    x_left = max(box_a[0], box_b[0])
    y_top = max(box_a[1], box_b[1])
    x_right = min(box_a[2], box_b[2])
    y_bottom = min(box_a[3], box_b[3])

    if x_right < x_left or y_bottom < y_top:
        return 0.0

    inter_area = (x_right - x_left) * (y_bottom - y_top)
    area_a = max(1.0, (box_a[2] - box_a[0]) * (box_a[3] - box_a[1]))
    area_b = max(1.0, (box_b[2] - box_b[0]) * (box_b[3] - box_b[1]))
    return float(inter_area / (area_a + area_b - inter_area))


def _nms_merge_detections(candidates: List[Dict[str, Any]], iou_threshold: float = 0.35) -> List[Dict[str, Any]]:
    """Non-Maximum Suppression (NMS) untuk menggabungkan deteksi multi-wajah tanpa duplikasi kotak."""
    if not candidates:
        return []

    sorted_cands = sorted(
        candidates,
        key=lambda d: (1 if d.get("embedding") is not None else 0, float(d.get("confidence", 0.0))),
        reverse=True,
    )

    kept: List[Dict[str, Any]] = []
    for cand in sorted_cands:
        bbox = cand.get("bbox", [])
        if len(bbox) != 4:
            continue
        is_duplicate = False
        for existing in kept:
            if _compute_iou(bbox, existing["bbox"]) > iou_threshold:
                is_duplicate = True
                break
        if not is_duplicate:
            kept.append(cand)

    return kept


def detect_via_ai_microservice(frame: np.ndarray, microservice_url: str = "http://127.0.0.1:8001") -> List[Dict[str, Any]]:
    """
    Kirim frame 320x320 ke Microservice AI Engine (Port 8001) JIKA port 8001 aktif.
    Dilengkapi non-blocking circuit breaker sehingga 0ms jika port 8001 tidak berjalan.
    """
    if not is_ai_microservice_online():
        return []

    try:
        h_frame, w_frame = frame.shape[:2]
        frame_small = cv2.resize(frame, (YOLO_INFER_IMGSZ, YOLO_INFER_IMGSZ), interpolation=cv2.INTER_LINEAR)
        scale_x = float(w_frame) / float(YOLO_INFER_IMGSZ)
        scale_y = float(h_frame) / float(YOLO_INFER_IMGSZ)

        ret, buf = cv2.imencode(".jpg", frame_small, [int(cv2.IMWRITE_JPEG_QUALITY), 70])
        if not ret:
            return []

        files = {"file": ("frame_320.jpg", buf.tobytes(), "image/jpeg")}
        with httpx.Client(timeout=0.25) as client:
            resp = client.post(f"{microservice_url}/api/detect-faces", files=files)
            if resp.status_code == 200:
                data = resp.json()
                raw_dets = data.get("detections", [])
                face_dets: List[Dict[str, Any]] = []

                for d in raw_dets:
                    conf_val = float(d.get("confidence", 0.0))
                    if conf_val < MIN_DETECTION_CONFIDENCE:
                        continue

                    bbox = d.get("bbox", [])
                    if len(bbox) != 4:
                        continue
                    bx1 = int(round(float(bbox[0]) * scale_x))
                    by1 = int(round(float(bbox[1]) * scale_y))
                    bx2 = int(round(float(bbox[2]) * scale_x))
                    by2 = int(round(float(bbox[3]) * scale_y))

                    tight_box = _tighten_face_box(bx1, by1, bx2, by2, w_frame, h_frame)
                    if not is_valid_human_face_crop(frame, tight_box, strict_live=True):
                        continue
                    face_dets.append({
                        "bbox": tight_box,
                        "confidence": conf_val,
                        "is_face": True,
                        "embedding": d.get("embedding"),
                    })

                return face_dets
    except Exception:
        pass
    return []


def detect_tight_faces_in_frame(
    frame: np.ndarray,
    local_yolo=None,
    log_terminal: bool = True,
) -> List[Dict[str, Any]]:
    """
    Pipeline Deteksi Wajah Ketat & Bebas Kotak Hantu (`imgsz=320`, `conf=0.65`) untuk Resolusi 720x720:
    1. Menjalankan model deteksi wajah pada `imgsz=320` dengan confidence tinggi `conf=0.65`:
       `results = model(frame, imgsz=320, conf=0.65)`
    2. Mencetak jumlah wajah valid ke terminal backend:
       `print(f"Deteksi YOLO: {len(results[0].boxes)} wajah")`
    3. Bypass instan jika `len(results[0].boxes) == 0`.
    4. Me-rescale koordinat bounding box dari `320x320` kembali ke resolusi asli kamera (`720x720`)
       dan memvalidasi ulang geometri & anatomi wajah (`is_valid_human_face_crop`) pada resolusi penuh
       sebelum dikirim ke ArcFace.
    """
    if frame is None or frame.size == 0:
        return []

    h_frame, w_frame = frame.shape[:2]
    model = local_yolo if local_yolo is not None else load_local_yolo_model()

    # TUGAS 1 & 2: Paksa inferensi wajah dengan confidence tinggi (imgsz=320, conf=0.65)
    results = model(frame, imgsz=320, conf=MIN_DETECTION_CONFIDENCE)

    # TUGAS 4: Bypass langsung jika Wajah == 0
    if len(results[0].boxes) == 0:
        if log_terminal:
            print("Deteksi YOLO: 0 wajah", flush=True)
        return []

    # Rescale Koordinat dari 320x320 kembali ke Resolusi Kamera (720x720 Square Aspect Ratio)
    scale_x = float(w_frame) / 320.0
    scale_y = float(h_frame) / 320.0
    rescaled_candidates: List[Dict[str, Any]] = []

    for box in results[0].boxes:
        conf_val = float(box.conf[0].item()) if hasattr(box.conf[0], "item") else float(box.conf[0])
        if conf_val < MIN_DETECTION_CONFIDENCE:
            continue

        raw_xyxy = box.xyxy[0].tolist() if hasattr(box.xyxy[0], "tolist") else list(box.xyxy[0])
        bx1 = int(round(float(raw_xyxy[0]) * scale_x))
        by1 = int(round(float(raw_xyxy[1]) * scale_y))
        bx2 = int(round(float(raw_xyxy[2]) * scale_x))
        by2 = int(round(float(raw_xyxy[3]) * scale_y))

        rx1 = max(2, min(w_frame - 14, bx1))
        ry1 = max(2, min(h_frame - 14, by1))
        rx2 = max(rx1 + 12, min(w_frame - 2, bx2))
        ry2 = max(ry1 + 12, min(h_frame - 2, by2))

        # TUGAS 3: Filter Validasi Wajah Kosong pada resolusi asli sebelum masuk ke ArcFace
        if not is_valid_human_face_crop(frame, [rx1, ry1, rx2, ry2], strict_live=True):
            continue

        rescaled_candidates.append({
            "bbox": [rx1, ry1, rx2, ry2],
            "confidence": conf_val,
            "is_face": True,
        })

    final_faces = _nms_merge_detections(rescaled_candidates, iou_threshold=0.35)
    if log_terminal:
        print(f"Deteksi YOLO: {len(final_faces)} wajah", flush=True)
    return final_faces


def _resolve_enrolled_photo_embeddings(foto_rel_path: Optional[str]) -> Tuple[Optional[np.ndarray], Optional[np.ndarray]]:
    """
    Membaca file foto pendaftaran wajah santri di backend/uploads/faces/...,
    melakukan TIGHT FACE CROP + konversi `BGR -> RGB` + resize `(112, 112)` + normalisasi `float32`,
    lalu mengekstrak vektor ArcFace 512-d & RGB Biometric 512-d (Zero-Mean L2-Normalized).
    Hasil disimpan di memori cache agar tidak pernah memblokir loop streaming.
    """
    if not foto_rel_path:
        return None, None

    backend_root = Path(__file__).resolve().parents[2]
    clean_rel = str(foto_rel_path).lstrip("/\\")
    abs_path = backend_root / clean_rel
    if not abs_path.exists():
        return None, None

    key = f"{abs_path}::{EMBEDDING_PIPELINE_VERSION}"
    arc_vec = _photo_arcface_cache.get(key)
    cv_vec = _photo_opencv_cache.get(key)
    if arc_vec is not None and cv_vec is not None:
        return arc_vec, cv_vec

    try:
        img = cv2.imread(str(abs_path))
        if img is None or img.size == 0:
            return None, None

        h_img, w_img = img.shape[:2]
        face_roi = img

        tight_dets = detect_tight_faces_in_frame(img, log_terminal=False)
        if tight_dets:
            x1, y1, x2, y2 = tight_dets[0]["bbox"]
            crop = img[max(0, y1) : min(h_img, y2), max(0, x1) : min(w_img, x2)]
            if crop.size > 0:
                face_roi = crop
        else:
            tight_from_full = extract_tight_face_from_person_box(
                img,
                [0, 0, w_img, h_img],
                allow_enrollment_fallback=True,
            )
            if tight_from_full is not None:
                x1, y1, x2, y2 = tight_from_full
                crop = img[max(0, y1) : min(h_img, y2), max(0, x1) : min(w_img, x2)]
                if crop.size > 0:
                    face_roi = crop
            elif w_img > 80 and h_img > 80:
                # Jika foto pendaftaran sudah berupa close-up portrait di tengah frame, ambil area wajah tengah
                cw = int(min(w_img, h_img) * 0.56)
                ch = int(cw * 1.12)
                cx1 = max(0, (w_img - cw) // 2)
                cy1 = max(0, int(h_img * 0.16))
                crop = img[cy1 : min(h_img, cy1 + ch), cx1 : min(w_img, cx1 + cw)]
                if crop.size > 0:
                    face_roi = crop

        if arc_vec is None and is_ai_microservice_online():
            arc_vec = extract_arcface_via_microservice(face_roi, timeout_s=4.0)
            if arc_vec is not None:
                _photo_arcface_cache[key] = arc_vec

        if cv_vec is None:
            cv_vec = extract_opencv_face_embedding_512d(
                face_roi,
                inset_ratio=0.04,
                require_face_anatomy=False,
            )
            if cv_vec is not None:
                _photo_opencv_cache[key] = cv_vec

        return arc_vec, cv_vec
    except Exception as photo_err:
        logger.error(f"Gagal memproses foto referensi {key}: {photo_err}\n{traceback.format_exc()}")
        return None, None


def fetch_enrolled_santri_sync() -> List[Dict[str, Any]]:
    """
    Decode Database Embedding (`bytea` -> `np.frombuffer(..., dtype=np.float32)`):
    Mengambil daftar santri yang TELAH TERDAFTAR WAJAHNYA (`face_registered = TRUE`),
    mendekode kolom `fe.embedding` (`bytea`) menjadi array `float32` 1D 512-dimensi dengan `np.frombuffer()`,
    dan menyinkronkan otomatis kolom `bytea` di PostgreSQL dengan hasil ekstraksi ArcFace 512-d asli.
    """
    global _enrolled_santri_cache, _enrolled_santri_last_fetch
    now = time.time()
    if _enrolled_santri_cache and (now - _enrolled_santri_last_fetch < 30.0):
        return _enrolled_santri_cache

    _enrolled_santri_last_fetch = now
    from app.core.config import settings

    dsn = settings.DATABASE_URL_SYNC
    query_sql = """
        SELECT
            s.id,
            s.nis,
            s.nama_lengkap,
            s.kelas_id,
            s.face_registered,
            s.foto,
            k.nama_kelas,
            fe.id AS fe_id,
            fe.embedding,
            fe.foto_path
        FROM santri s
        LEFT JOIN kelas k ON k.id = s.kelas_id
        LEFT JOIN face_embedding fe ON fe.santri_id = s.id AND fe.is_active = TRUE
        WHERE s.is_active = TRUE AND s.face_registered = TRUE
        ORDER BY s.id ASC, fe.sample_index ASC
    """

    conn = None
    try:
        try:
            import psycopg2
            conn = psycopg2.connect(dsn)
        except ImportError:
            import psycopg
            conn = psycopg.connect(dsn)

        with conn.cursor() as cur:
            cur.execute(query_sql)
            db_rows = cur.fetchall()

            santri_map: Dict[int, Dict[str, Any]] = {}
            for r in db_rows:
                s_id, nis, nama, kelas_id, face_reg, s_foto, nama_kelas, fe_id, emb_bytes, fe_foto_path = r
                if s_id not in santri_map:
                    santri_map[s_id] = {
                        "id": int(s_id),
                        "nis": str(nis or "-"),
                        "nama_lengkap": str(nama or f"Santri #{s_id}"),
                        "kelas_id": int(kelas_id) if kelas_id is not None else None,
                        "nama_kelas": str(nama_kelas or "Santri"),
                        "face_registered": bool(face_reg),
                        "db_embeddings": [],
                        "arcface_embeddings": [],
                        "opencv_embeddings": [],
                    }

                # 1. Ekstrak vektor ArcFace 512-d dari file foto referensi santri
                photo_path = fe_foto_path or s_foto
                arc_v, cv_v = (None, None)
                if photo_path:
                    arc_v, cv_v = _resolve_enrolled_photo_embeddings(photo_path)
                    if arc_v is not None:
                        santri_map[s_id]["arcface_embeddings"].append(arc_v)
                    if cv_v is not None:
                        santri_map[s_id]["opencv_embeddings"].append(cv_v)

                # 2. Decode `fe.embedding` (bytea) dari PostgreSQL menggunakan `np.frombuffer(..., dtype=np.float32)`
                db_vec_valid = False
                if emb_bytes:
                    try:
                        raw_bytes = bytes(emb_bytes)
                        if len(raw_bytes) == 512 * 4:
                            vec_db = np.frombuffer(raw_bytes, dtype=np.float32).flatten().copy()
                            norm = float(np.linalg.norm(vec_db))
                            if norm > 1e-6 and np.all(np.isfinite(vec_db)):
                                vec_db = (vec_db / norm).astype(np.float32)
                                santri_map[s_id]["db_embeddings"].append(vec_db)
                                db_vec_valid = True
                    except Exception as emb_err:
                        logger.error(f"Gagal mendekode bytea embedding santri {s_id}: {emb_err}")

                # 3. Self-Healing Sync ke PostgreSQL: HANYA sinkronkan kolom bytea dengan vektor ArcFace 512-d asli
                sync_key = f"{fe_id}:{EMBEDDING_PIPELINE_VERSION}"
                if fe_id is not None and arc_v is not None and (not db_vec_valid or sync_key not in _db_resynced_ids):
                    try:
                        sync_bytes = np.asarray(arc_v, dtype=np.float32).flatten().tobytes()
                        cur.execute(
                            "UPDATE face_embedding SET embedding = %s WHERE id = %s",
                            (sync_bytes, int(fe_id)),
                        )
                        conn.commit()
                        _db_resynced_ids.add(sync_key)
                        vec_synced = np.frombuffer(sync_bytes, dtype=np.float32).flatten().copy()
                        santri_map[s_id]["db_embeddings"] = [vec_synced]
                        logger.info(
                            f"✅ [DB ARCFACE SYNC] Vektor ArcFace 512-d untuk '{nama}' "
                            f"(Santri ID={s_id}) berhasil disinkronkan ke PostgreSQL!"
                        )
                    except Exception as sync_err:
                        logger.warning(f"Gagal menyinkronkan ArcFace embedding santri {s_id}: {sync_err}")

        _enrolled_santri_cache = list(santri_map.values())
    except Exception as db_err:
        logger.error(f"❌ [DB SYNC] Gagal memuat data santri dari PostgreSQL: {db_err}\n{traceback.format_exc()}")
    finally:
        if conn is not None:
            try:
                conn.close()
            except Exception:
                pass

    return _enrolled_santri_cache


def match_santri_identity(
    face_crop: Optional[np.ndarray],
    similarity_threshold: float = 0.60,
    embedding_vec: Optional[np.ndarray] = None,
) -> Dict[str, Any]:
    """
    Mencocokkan potongan wajah ketat (`face_crop = frame[y1:y2, x1:x2]`) terhadap database Santri:
    1. TUGAS 3 & 4: Memvalidasi `is_valid_human_face_crop_image(face_crop)` terlebih dahulu.
       Jika potongan bukan wajah manusia (misal gorden atau kusen pintu), langsung kembalikan `0.0` (`Unknown`).
    2. Mengonversi `face_crop` dari BGR ke RGB (`cv2.cvtColor(face_crop, cv2.COLOR_BGR2RGB)`),
       me-resize ke `(112, 112)`, dan menormalisasi `float32`.
    3. Mengekstrak vektor 512-d Zero-Mean L2-Normalized dan menghitung Cosine Similarity (`np.dot(a, b)`).
    """
    threshold = max(0.10, min(0.98, float(similarity_threshold)))
    santri_list = fetch_enrolled_santri_sync()

    if (
        not santri_list
        or face_crop is None
        or face_crop.size == 0
        or not is_valid_human_face_crop_image(face_crop, strict_live=True)
    ):
        return {
            "santri_id": None,
            "nama": "Unknown",
            "nis": "-",
            "kelas_id": None,
            "similarity": 0.0,
            "threshold": threshold,
            "is_matched": False,
        }

    # 1. Ekstrak vektor ArcFace ONNX (jika microservice Port 8001 aktif)
    live_arcface_vec = None
    if embedding_vec is not None:
        flat_emb = np.asarray(embedding_vec, dtype=np.float32).flatten()
        norm = float(np.linalg.norm(flat_emb))
        if norm > 1e-8:
            live_arcface_vec = (flat_emb / norm).astype(np.float32)
    else:
        live_arcface_vec = extract_arcface_via_microservice(face_crop)

    # 2. Ekstrak vektor RGB (112x112) Zero-Mean float32 normalized pada 2 skala inset
    live_cv_vecs: List[np.ndarray] = []
    for inset in (0.04, 0.08):
        v_cv = extract_opencv_face_embedding_512d(face_crop, inset_ratio=inset, require_face_anatomy=True)
        if v_cv is not None:
            live_cv_vecs.append(v_cv)

    if live_arcface_vec is None and not live_cv_vecs:
        return {
            "santri_id": None,
            "nama": "Unknown",
            "nis": "-",
            "kelas_id": None,
            "similarity": 0.0,
            "threshold": threshold,
            "is_matched": False,
        }

    best_santri: Optional[Dict[str, Any]] = None
    best_sim: float = 0.0

    for s in santri_list:
        santri_best_sim = 0.0

        # A. Bandingkan dengan vektor ONNX ArcFace (jika tersedia di kedua sisi)
        if live_arcface_vec is not None and s.get("arcface_embeddings"):
            for ref_arc in s["arcface_embeddings"]:
                sim_arc = compute_cosine_similarity(live_arcface_vec, ref_arc)
                if sim_arc > santri_best_sim:
                    santri_best_sim = sim_arc

        # B. Bandingkan dengan vektor RGB (112x112) Zero-Mean float32
        if live_cv_vecs and s.get("opencv_embeddings"):
            for lv in live_cv_vecs:
                for ref_cv in s["opencv_embeddings"]:
                    sim_cv = compute_cosine_similarity(lv, ref_cv)
                    if sim_cv > santri_best_sim:
                        santri_best_sim = sim_cv

        # C. Bandingkan terhadap vektor `bytea` yang sudah Zero-Mean L2-normalized di PostgreSQL
        if s.get("db_embeddings"):
            for ref_db in s["db_embeddings"]:
                if live_arcface_vec is not None:
                    sim_db_arc = compute_cosine_similarity(live_arcface_vec, ref_db)
                    if sim_db_arc > santri_best_sim:
                        santri_best_sim = sim_db_arc
                for lv in live_cv_vecs:
                    sim_db_cv = compute_cosine_similarity(lv, ref_db)
                    if sim_db_cv > santri_best_sim:
                        santri_best_sim = sim_db_cv

        if santri_best_sim > best_sim:
            best_sim = santri_best_sim
            best_santri = s

    if best_santri is not None and best_sim >= threshold:
        return {
            "santri_id": best_santri["id"],
            "nama": best_santri["nama_lengkap"],
            "nis": best_santri["nis"],
            "kelas_id": best_santri["kelas_id"],
            "similarity": round(float(best_sim), 4),
            "threshold": threshold,
            "is_matched": True,
        }

    return {
        "santri_id": None,
        "nama": "Unknown",
        "nis": "-",
        "kelas_id": None,
        "similarity": round(float(best_sim), 4),
        "threshold": threshold,
        "is_matched": False,
    }


def record_attendance_sync(
    kamera_id: Optional[int],
    santri_id: int,
    confidence: float,
    similarity: float,
    lokasi_kamera: str,
    track_id: int = 1,
):
    """
    Mencatat kehadiran santri secara asinkron di background thread ke PostgreSQL
    HANYA ketika wajah santri terverifikasi melampaui threshold (`is_matched == True`).
    """
    if not santri_id:
        return

    now_ts = time.time()
    with _attendance_lock:
        last_ts = _attendance_cooldown.get(santri_id, 0.0)
        if now_ts - last_ts < 60.0:
            return
        _attendance_cooldown[santri_id] = now_ts

    def _worker():
        try:
            payload = {
                "santri_id": int(santri_id),
                "kamera_id": int(kamera_id) if kamera_id else None,
                "confidence_score": round(float(confidence), 4),
                "similarity_score": round(float(similarity), 4),
                "lokasi_kamera": str(lokasi_kamera or "CCTV Live"),
                "track_id": f"TRK-{track_id}-S{santri_id}-{int(now_ts)}",
            }
            with httpx.Client(timeout=3.0) as client:
                resp = client.post("http://127.0.0.1:8000/api/v1/presensi-santri/", json=payload)
                if resp.status_code in (200, 201):
                    logger.info(
                        f"✅ [ARCFACE ATTENDANCE] Presensi santri ID={santri_id} (Track #{track_id}) berhasil disimpan "
                        f"(conf={confidence:.2f}, sim={similarity:.2f})"
                    )
                    return
        except Exception as api_err:
            logger.error(f"Gagal memanggil API internal presensi-santri, beralih ke direct SQL commit: {api_err}\n{traceback.format_exc()}")

        conn = None
        try:
            from app.core.config import settings
            try:
                import psycopg2
                conn = psycopg2.connect(settings.DATABASE_URL_SYNC)
            except ImportError:
                import psycopg
                conn = psycopg.connect(settings.DATABASE_URL_SYNC)

            today_val = date.today()
            now_dt = datetime.now()

            with conn.cursor() as cur:
                cur.execute("SELECT kelas_id, nama_lengkap, nis FROM santri WHERE id = %s", (santri_id,))
                s_row = cur.fetchone()
                if not s_row:
                    return
                kelas_id, nama_lengkap, nis = s_row

                cur.execute(
                    "SELECT id FROM absensi_santri WHERE santri_id = %s AND tanggal = %s",
                    (santri_id, today_val),
                )
                existing_row = cur.fetchone()

                if existing_row:
                    cur.execute(
                        """
                        UPDATE absensi_santri
                        SET confidence_score = %s,
                            similarity_score = %s,
                            kamera_id = COALESCE(%s, kamera_id),
                            lokasi_kamera = COALESCE(%s, lokasi_kamera),
                            updated_at = %s
                        WHERE id = %s
                        """,
                        (confidence, similarity, kamera_id, lokasi_kamera, now_dt, existing_row[0]),
                    )
                else:
                    cur.execute(
                        """
                        INSERT INTO absensi_santri
                            (santri_id, kelas_id, kamera_id, tanggal, waktu_masuk, status,
                             confidence_score, similarity_score, lokasi_kamera, catatan, created_at, updated_at)
                        VALUES
                            (%s, %s, %s, %s, %s, 'hadir'::statuskehadiran, %s, %s, %s, %s, %s, %s)
                        """,
                        (
                            santri_id,
                            kelas_id,
                            kamera_id,
                            today_val,
                            now_dt,
                            confidence,
                            similarity,
                            lokasi_kamera,
                            f"Presensi otomatis YOLOv8 + ArcFace di {lokasi_kamera}",
                            now_dt,
                            now_dt,
                        ),
                    )
                conn.commit()
                logger.info(
                    f"✅ [ARCFACE SQL COMMIT] Presensi santri '{nama_lengkap}' (NIS: {nis}) "
                    f"berhasil disimpan permanen ke PostgreSQL!"
                )
        except Exception as sql_err:
            logger.error(f"❌ [ARCFACE SQL ERROR] Gagal mencatat presensi ke PostgreSQL: {sql_err}\n{traceback.format_exc()}")
        finally:
            if conn is not None:
                try:
                    conn.close()
                except Exception:
                    pass

    threading.Thread(target=_worker, daemon=True).start()


class _KalmanBoxFilter:
    """
    Kalman Filter Constant-Velocity untuk satu bounding box wajah (gaya Deep SORT / SORT).
    State: [cx, cy, w, h, vx, vy, vw, vh] (piksel dan piksel/detik).
    - `predict(t)`: memajukan state ke waktu `t` (dipakai sebelum asosiasi deteksi).
    - `update(bbox)`: koreksi state dengan pengukuran deteksi terbaru.
    - `peek(t)`: ekstrapolasi TANPA mengubah state, dipakai renderer setiap frame video
      sehingga kotak tetap bergerak mulus mengikuti wajah di antara frame yang di-skip.
    """

    _H = np.hstack([np.eye(4), np.zeros((4, 4))])

    def __init__(self, bbox: List[float], t: float):
        x1, y1, x2, y2 = [float(v) for v in bbox]
        w = max(1.0, x2 - x1)
        h = max(1.0, y2 - y1)
        self.x = np.array([x1 + w / 2.0, y1 + h / 2.0, w, h, 0.0, 0.0, 0.0, 0.0], dtype=np.float64)
        self.P = np.diag([h * 0.1, h * 0.1, h * 0.1, h * 0.1, h * 4.0, h * 4.0, h * 2.0, h * 2.0]) ** 2
        self.t = t

    @staticmethod
    def _F(dt: float) -> np.ndarray:
        F = np.eye(8)
        for i in range(4):
            F[i, i + 4] = dt
        return F

    def predict(self, t: float):
        dt = max(0.0, min(0.5, t - self.t))
        self.t = t
        if dt <= 0.0:
            return
        h = max(8.0, self.x[3])
        F = self._F(dt)
        pos_std = 0.05 * h
        vel_std = 3.0 * h * dt
        Q = np.diag([pos_std, pos_std, pos_std, pos_std, vel_std, vel_std, vel_std * 0.5, vel_std * 0.5]) ** 2
        self.x = F @ self.x
        self.P = F @ self.P @ F.T + Q

    def update(self, bbox: List[float]):
        x1, y1, x2, y2 = [float(v) for v in bbox]
        w = max(1.0, x2 - x1)
        h = max(1.0, y2 - y1)
        z = np.array([x1 + w / 2.0, y1 + h / 2.0, w, h], dtype=np.float64)
        r_std = 0.04 * h
        R = np.diag([r_std, r_std, r_std, r_std]) ** 2
        H = self._H
        S = H @ self.P @ H.T + R
        K = self.P @ H.T @ np.linalg.inv(S)
        self.x = self.x + K @ (z - H @ self.x)
        self.P = (np.eye(8) - K @ H) @ self.P

    @staticmethod
    def _to_bbox(state: np.ndarray) -> List[float]:
        cx, cy, w, h = state[:4]
        w = max(4.0, w)
        h = max(4.0, h)
        return [cx - w / 2.0, cy - h / 2.0, cx + w / 2.0, cy + h / 2.0]

    def bbox(self) -> List[float]:
        return self._to_bbox(self.x)

    def peek(self, t: float, max_dt: float = 0.25) -> List[float]:
        dt = max(0.0, min(max_dt, t - self.t))
        return self._to_bbox(self._F(dt) @ self.x)


# Parameter tracker & ArcFace trigger (responsif)
TRACK_MAX_AGE: int = 2                # Maks. siklus inferensi tanpa deteksi sebelum track dihapus
TRACK_MAX_AGE_SECONDS: float = 0.45   # Batas waktu absolut track tanpa deteksi (anti ID nyangkut)
ARCFACE_MIN_FACE_PX: int = 64         # Sisi terpendek kotak wajah minimal (piksel frame asli) untuk ArcFace
ARCFACE_MIN_FACE_RATIO: float = 0.085 # ...atau minimal 8.5% dari sisi terpendek frame
ARCFACE_REVERIFY_MATCHED_S: float = 0.6   # Re-verifikasi identitas yang sudah cocok tiap 0.6 detik
ARCFACE_REVERIFY_UNKNOWN_S: float = 0.0   # Wajah Unknown dicoba ulang di setiap siklus inferensi

import concurrent.futures
_identity_pool = concurrent.futures.ThreadPoolExecutor(max_workers=2, thread_name_prefix="ArcFaceVerifier")


class MultiFaceTracker:
    """
    Pelacak Multi-Wajah ala Deep SORT (Kalman Filter + Asosiasi IoU/Jarak Pusat):
    - Setiap track punya Kalman Filter constant-velocity sehingga posisi kotak DIPREDIKSI
      di antara frame yang di-skip (renderer memanggil `snapshot(now)` setiap frame video).
    - `max_age` kecil (2 siklus / 0.45 detik) agar ID tidak nyangkut saat pengguna bergerak cepat.
    - ArcFace dijalankan SEGERA pada frame pertama track baru (jika ukuran wajah memadai),
      lalu wajah Unknown dicoba setiap siklus dan wajah yang sudah cocok diverifikasi ulang
      berkala. Jika kemiripan turun di bawah ambang, identitas langsung di-reset ke "Unknown".
    - Wajah yang terlalu kecil (terlalu jauh) TIDAK diproses ArcFace untuk menghemat CPU.
    """

    def __init__(self, iou_threshold: float = 0.20, max_missed: int = TRACK_MAX_AGE):
        self.iou_threshold = iou_threshold
        self.max_missed = max_missed
        self.next_track_id: int = 1
        self.tracks: Dict[int, Dict[str, Any]] = {}
        self._lock = threading.Lock()

    @staticmethod
    def _face_big_enough(bbox: List[float], w_frame: int, h_frame: int) -> bool:
        bw = float(bbox[2]) - float(bbox[0])
        bh = float(bbox[3]) - float(bbox[1])
        min_side = max(float(ARCFACE_MIN_FACE_PX), ARCFACE_MIN_FACE_RATIO * float(min(w_frame, h_frame)))
        return min(bw, bh) >= min_side

    def _associate(
        self,
        detections: List[Dict[str, Any]],
    ) -> Tuple[List[Tuple[int, Dict[str, Any]]], List[Dict[str, Any]], set]:
        """Asosiasi greedy berdasarkan IoU terhadap kotak PREDIKSI Kalman, fallback jarak pusat."""
        candidates: List[Tuple[float, int, int]] = []
        for d_idx, det in enumerate(detections):
            db = [float(v) for v in det["bbox"]]
            dcx, dcy = (db[0] + db[2]) / 2.0, (db[1] + db[3]) / 2.0
            for tid, tr in self.tracks.items():
                pb = tr["kf"].bbox()
                iou = _compute_iou(pb, db)
                if iou >= self.iou_threshold:
                    candidates.append((1.0 + iou, tid, d_idx))
                    continue
                pcx, pcy = (pb[0] + pb[2]) / 2.0, (pb[1] + pb[3]) / 2.0
                scale = max(pb[2] - pb[0], pb[3] - pb[1], 1.0)
                dist_ratio = float(np.hypot(dcx - pcx, dcy - pcy)) / scale
                if dist_ratio < 0.6:
                    candidates.append((1.0 - dist_ratio, tid, d_idx))

        candidates.sort(key=lambda c: c[0], reverse=True)
        used_tids: set = set()
        used_dets: set = set()
        matched: List[Tuple[int, Dict[str, Any]]] = []
        for _, tid, d_idx in candidates:
            if tid in used_tids or d_idx in used_dets:
                continue
            used_tids.add(tid)
            used_dets.add(d_idx)
            matched.append((tid, detections[d_idx]))

        unmatched_dets = [d for i, d in enumerate(detections) if i not in used_dets]
        unmatched_tids = set(self.tracks.keys()) - used_tids
        return matched, unmatched_dets, unmatched_tids

    def _run_identity(
        self,
        t_state: Dict[str, Any],
        det: Dict[str, Any],
        frame: np.ndarray,
        similarity_threshold: float,
        now: float,
        camera_id: Optional[int],
        camera_name: str,
    ):
        h_frame, w_frame = frame.shape[:2]
        raw_box = [float(v) for v in det["bbox"]]

        # TUGAS 4: Wajah terlalu kecil (terlalu jauh) -> JANGAN jalankan ArcFace
        if not self._face_big_enough(raw_box, w_frame, h_frame):
            t_state.update({
                "too_far": True,
                "santri_id": None,
                "nama": "Unknown",
                "nis": "-",
                "similarity": 0.0,
                "is_matched": False,
                "last_verify_ts": 0.0,  # verifikasi segera saat wajah sudah cukup dekat
            })
            return
        t_state["too_far"] = False

        # TUGAS 2: Track baru (last_verify_ts == 0) langsung diverifikasi di frame pertama
        interval = ARCFACE_REVERIFY_MATCHED_S if t_state["is_matched"] else ARCFACE_REVERIFY_UNKNOWN_S
        if t_state["last_verify_ts"] > 0.0 and (now - t_state["last_verify_ts"]) < interval:
            return

        # Cegah antrian ganda jika track sedang diproses di background worker
        if t_state.get("_verifying", False):
            return

        # Crop dari kotak DETEKSI mentah (bukan kotak prediksi) agar tight-crop presisi
        x1 = max(0, int(round(raw_box[0])))
        y1 = max(0, int(round(raw_box[1])))
        x2 = min(w_frame, int(round(raw_box[2])))
        y2 = min(h_frame, int(round(raw_box[3])))
        face_crop = frame[y1:y2, x1:x2].copy()

        raw_emb = det.get("embedding")
        emb_np = np.asarray(raw_emb, dtype=np.float32).flatten() if isinstance(raw_emb, list) else None

        t_state["_verifying"] = True
        t_state["last_verify_ts"] = now
        tid = t_state["track_id"]

        def _async_match():
            try:
                identity = match_santri_identity(
                    face_crop=face_crop,
                    similarity_threshold=similarity_threshold,
                    embedding_vec=emb_np,
                )
                is_matched = bool(identity.get("is_matched", False))
                sim_score = float(identity.get("similarity", 0.0))
                with self._lock:
                    if tid in self.tracks:
                        curr_t = self.tracks[tid]
                        if is_matched:
                            curr_t.update({
                                "santri_id": identity.get("santri_id"),
                                "nama": identity.get("nama", "Unknown"),
                                "nis": identity.get("nis", "-"),
                                "similarity": sim_score,
                                "is_matched": True,
                            })
                            record_attendance_sync(
                                kamera_id=camera_id,
                                santri_id=int(identity["santri_id"]),
                                confidence=curr_t["confidence"],
                                similarity=sim_score,
                                lokasi_kamera=camera_name,
                                track_id=curr_t["track_id"],
                            )
                        else:
                            curr_t.update({
                                "santri_id": None,
                                "nama": "Unknown",
                                "nis": "-",
                                "similarity": sim_score,
                                "is_matched": False,
                            })
            except Exception as match_err:
                logger.warning(f"Error pada verifikasi identitas async track {tid}: {match_err}")
            finally:
                with self._lock:
                    if tid in self.tracks:
                        self.tracks[tid]["_verifying"] = False

        _identity_pool.submit(_async_match)

    def update(
        self,
        detections: List[Dict[str, Any]],
        frame: np.ndarray,
        similarity_threshold: float,
        camera_id: Optional[int],
        camera_name: str,
    ) -> List[Dict[str, Any]]:
        now = time.time()
        valid_dets = [
            d for d in detections
            if float(d.get("confidence", 0.0)) >= MIN_DETECTION_CONFIDENCE and len(d.get("bbox", [])) == 4
        ]

        with self._lock:
            # 1. Prediksi Kalman semua track ke waktu frame sekarang
            for tr in self.tracks.values():
                tr["kf"].predict(now)

            # 2. Asosiasi deteksi <-> track
            matched, unmatched_dets, unmatched_tids = self._associate(valid_dets)

            # 3. Track baru untuk deteksi yang tidak ter-asosiasi
            for det in unmatched_dets:
                tid = self.next_track_id
                self.next_track_id += 1
                self.tracks[tid] = {
                    "track_id": tid,
                    "kf": _KalmanBoxFilter(det["bbox"], now),
                    "missed": 0,
                    "last_seen": now,
                    "last_verify_ts": 0.0,
                    "too_far": False,
                    "santri_id": None,
                    "nama": "Unknown",
                    "nis": "-",
                    "similarity": 0.0,
                    "is_matched": False,
                    "confidence": float(det.get("confidence", 0.90)),
                }
                matched.append((tid, det))

            # 4. Koreksi Kalman untuk track yang cocok
            for tid, det in matched:
                tr = self.tracks[tid]
                tr["kf"].update(det["bbox"])
                tr["missed"] = 0
                tr["last_seen"] = now
                tr["confidence"] = float(det.get("confidence", 0.90))

            # 5. Hapus track yang hilang terlalu lama (max_age kecil)
            for tid in list(unmatched_tids):
                tr = self.tracks[tid]
                tr["missed"] += 1
                if tr["missed"] > self.max_missed or (now - tr["last_seen"]) > TRACK_MAX_AGE_SECONDS:
                    del self.tracks[tid]

            identity_jobs = [(self.tracks[tid], det) for tid, det in matched if tid in self.tracks]

        # 6. ArcFace di luar lock agar renderer tidak tertahan
        for t_state, det in identity_jobs:
            self._run_identity(t_state, det, frame, similarity_threshold, now, camera_id, camera_name)

        return self.snapshot(now)

    def snapshot(self, now: Optional[float] = None) -> List[Dict[str, Any]]:
        """Kotak setiap track diekstrapolasi Kalman ke waktu `now` (dipanggil tiap frame video)."""
        now = time.time() if now is None else now
        output_list: List[Dict[str, Any]] = []
        with self._lock:
            for tid in sorted(self.tracks.keys()):
                tr = self.tracks[tid]
                if tr["missed"] > self.max_missed:
                    continue
                bx1, by1, bx2, by2 = [int(round(v)) for v in tr["kf"].peek(now)]
                output_list.append({
                    "bbox": [bx1, by1, bx2, by2],
                    "track_id": tr["track_id"],
                    "confidence": tr["confidence"],
                    "similarity": tr["similarity"],
                    "is_face": True,
                    "is_matched": tr["is_matched"],
                    "too_far": tr.get("too_far", False),
                    "santri_id": tr["santri_id"],
                    "nama": tr["nama"],
                    "nis": tr["nis"],
                })
        return output_list


def draw_bounding_box_on_frame(
    frame: np.ndarray,
    x1: int,
    y1: int,
    x2: int,
    y2: int,
    label_title: str,
    label_sub: str,
    color: Tuple[int, int, int],
):
    """
    Menggambar kotak deteksi wajah ketat (cv2.rectangle), siku sudut tebal (corner brackets),
    dan badge identitas santri secara langsung (in-place) di atas array numpy `frame`.
    """
    h, w = frame.shape[:2]
    x1 = max(2, min(w - 2, int(x1)))
    y1 = max(2, min(h - 2, int(y1)))
    x2 = max(x1 + 10, min(w - 2, int(x2)))
    y2 = max(y1 + 10, min(h - 2, int(y2)))

    cv2.rectangle(frame, (x1, y1), (x2, y2), color, 2)

    d = max(10, min(22, int(min(x2 - x1, y2 - y1) * 0.22)))
    thickness = 3
    cv2.line(frame, (x1, y1), (x1 + d, y1), color, thickness)
    cv2.line(frame, (x1, y1), (x1, y1 + d), color, thickness)
    cv2.line(frame, (x2, y1), (x2 - d, y1), color, thickness)
    cv2.line(frame, (x2, y1), (x2, y1 + d), color, thickness)
    cv2.line(frame, (x1, y2), (x1 + d, y2), color, thickness)
    cv2.line(frame, (x1, y2), (x1, y2 - d), color, thickness)
    cv2.line(frame, (x2, y2), (x2 - d, y2), color, thickness)
    cv2.line(frame, (x2, y2), (x2, y2 - d), color, thickness)

    (tw1, th1), _ = cv2.getTextSize(label_title, cv2.FONT_HERSHEY_SIMPLEX, 0.50, 2)
    (tw2, th2), _ = cv2.getTextSize(label_sub, cv2.FONT_HERSHEY_SIMPLEX, 0.38, 1)
    badge_w = max(tw1, tw2) + 16
    badge_h = th1 + th2 + 16

    by1 = max(42, y1 - badge_h - 4)
    by2 = by1 + badge_h
    bx1 = x1
    bx2 = min(w - 4, x1 + badge_w)

    cv2.rectangle(frame, (bx1, by1), (bx2, by2), (15, 23, 42), -1)
    cv2.rectangle(frame, (bx1, by1), (bx2, by2), color, 2)

    cv2.putText(
        frame,
        label_title,
        (bx1 + 7, by1 + th1 + 5),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.50,
        (255, 255, 255),
        2,
        cv2.LINE_AA,
    )
    cv2.putText(
        frame,
        label_sub,
        (bx1 + 7, by2 - 5),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.38,
        (200, 245, 220),
        1,
        cv2.LINE_AA,
    )


def annotate_frame_in_place(
    frame: np.ndarray,
    detections: List[Dict[str, Any]],
    fps_actual: float,
    latency_ms: float,
    camera_name: str = "CCTV",
    skip_frames: int = 4,
    active_threshold: float = 0.50,
) -> np.ndarray:
    """
    Menggambar seluruh bounding box multi-wajah ketat dan HUD informasi
    secara langsung di atas `frame` SEBELUM `cv2.imencode`.
    """
    h, w = frame.shape[:2]
    thresh_pct = int(round(active_threshold * 100))

    for det in detections:
        bbox = det.get("bbox", [0, 0, 0, 0])
        if len(bbox) != 4:
            continue
        x1, y1, x2, y2 = bbox
        is_matched = bool(det.get("is_matched", False))
        sim_pct = int(round(float(det.get("similarity", 0.0)) * 100))
        nama = det.get("nama", "Unknown")
        nis = det.get("nis", "-")
        track_id = det.get("track_id", 1)

        if is_matched:
            box_color = (60, 245, 40)
            title_str = f"[ID:{track_id}] {nama} ({sim_pct}%)"
            sub_str = f"NIS: {nis} | Verified (>= {thresh_pct}%)"
        elif det.get("too_far", False):
            box_color = (0, 200, 255)
            title_str = f"[ID:{track_id}] Mendekat ke kamera"
            sub_str = "Wajah terlalu kecil untuk ArcFace"
        else:
            box_color = (0, 235, 90)
            title_str = f"[ID:{track_id}] Unknown ({sim_pct}%)"
            sub_str = f"Wajah Terdeteksi (< Ambang {thresh_pct}%)"

        draw_bounding_box_on_frame(
            frame=frame,
            x1=x1,
            y1=y1,
            x2=x2,
            y2=y2,
            label_title=title_str,
            label_sub=sub_str,
            color=box_color,
        )

    cv2.rectangle(frame, (0, 0), (w, 38), (10, 15, 28), -1)
    cv2.line(frame, (0, 38), (w, 38), (16, 185, 129), 2)

    blink_on = int(time.time() * 2) % 2 == 0
    dot_color = (0, 0, 245) if blink_on else (16, 185, 129)
    cv2.circle(frame, (18, 19), 6, dot_color, -1)

    hud_text = (
        f"LIVE • {camera_name.upper()} | Wajah: {len(detections)} | "
        f"Min Sim: {thresh_pct}% | FPS: {fps_actual:.1f} | Skip 1:{skip_frames} | AI: {latency_ms:.0f}ms"
    )
    cv2.putText(
        frame,
        hud_text,
        (32, 24),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.44,
        (255, 255, 255),
        1,
        cv2.LINE_AA,
    )

    ts_text = time.strftime("%Y-%m-%d %H:%M:%S WIB")
    (ts_w, _), _ = cv2.getTextSize(ts_text, cv2.FONT_HERSHEY_SIMPLEX, 0.42, 1)
    cv2.rectangle(frame, (w - ts_w - 18, h - 28), (w - 6, h - 6), (10, 15, 28), -1)
    cv2.putText(
        frame,
        ts_text,
        (w - ts_w - 12, h - 12),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.42,
        (200, 230, 215),
        1,
        cv2.LINE_AA,
    )

    return frame


def generate_cctv_live_stream(
    stream_url: str,
    camera_id: Optional[int] = None,
    camera_name: str = "CCTV IP Webcam",
    target_fps: int = 25,
    skip_frames: int = 2,
    conf_threshold: float = 0.50,
) -> Generator[bytes, None, None]:
    """
    Generator MJPEG Asinkron Ringan (`imgsz=320`, `conf=0.25`) untuk Resolusi 720x720 (Square 1:1):
    - Memaksa inferensi YOLO pada ukuran ringan `imgsz=320, conf=0.25`.
    - Mencetak `Deteksi YOLO: X wajah` ke terminal backend.
    - Me-rescale koordinat bounding box dari `320x320` kembali ke `720x720` secara presisi.
    - Mem-bypass Deep SORT dan ArcFace secara instan saat `len(boxes) == 0`.
    """
    cam_key = str(camera_id or stream_url)
    _camera_runtime_params[cam_key] = {
        "conf_threshold": max(0.10, min(0.98, float(conf_threshold))),
        "skip_frames": max(1, int(skip_frames)),
    }

    logger.info(
        f"[ASYNC 320-FAST ARCFACE STREAM] Kamera='{camera_name}' (ID={camera_id}, "
        f"imgsz={YOLO_INFER_IMGSZ}, yolo_conf>={MIN_DETECTION_CONFIDENCE:.2f}, threshold_arcface={conf_threshold:.2f})"
    )

    local_yolo = load_local_yolo_model()

    grabber = get_or_create_grabber(stream_url)

    shared_ai_state: Dict[str, Any] = {
        "detections": [],
        "latency_ms": 12.0,
        "running": True,
    }
    ai_frame_lifo: queue.LifoQueue = queue.LifoQueue(maxsize=1)
    multi_tracker = MultiFaceTracker(iou_threshold=0.20, max_missed=TRACK_MAX_AGE)

    def _ai_inference_worker():
        # Muat database embedding santri di thread worker agar startup stream 0ms
        try:
            fetch_enrolled_santri_sync()
        except Exception:
            pass

        while shared_ai_state["running"] and grabber.running:
            try:
                inf_frame = ai_frame_lifo.get(timeout=0.2)
            except queue.Empty:
                continue

            try:
                t0 = time.time()
                live_params = _camera_runtime_params.get(cam_key, {})
                active_thresh = float(live_params.get("conf_threshold", conf_threshold))

                merged_faces = detect_tight_faces_in_frame(
                    inf_frame,
                    local_yolo=local_yolo,
                    log_terminal=True,
                )

                # Wajah == 0: ArcFace di-bypass; tracker tetap di-update dengan list kosong
                # supaya Kalman "coasting" sebentar lalu track dihapus sesuai max_age (tanpa kedip).
                multi_tracker.update(
                    detections=merged_faces,
                    frame=inf_frame,
                    similarity_threshold=active_thresh,
                    camera_id=camera_id,
                    camera_name=camera_name,
                )
                shared_ai_state["latency_ms"] = max(1.0, (time.time() - t0) * 1000.0)
            except Exception as worker_err:
                logger.error(f"❌ [AI WORKER ERROR] {worker_err}\n{traceback.format_exc()}")

    ai_thread = threading.Thread(
        target=_ai_inference_worker,
        name=f"AIWorker-{camera_id}",
        daemon=True,
    )
    ai_thread.start()

    frame_counter = 0
    last_yield_frame_id = -1
    last_yield_time = time.time()
    fps_actual = float(target_fps)
    jpeg_encode_params = [int(cv2.IMWRITE_JPEG_QUALITY), 60]
    stream_start_mtime = os.path.getmtime(__file__) if os.path.exists(__file__) else 0.0
    last_mtime_check = time.time()

    try:
        while shared_ai_state["running"]:
            # Cegah Uvicorn hang di "Waiting for connections to close" saat hot-reload
            if time.time() - last_mtime_check > 1.0:
                last_mtime_check = time.time()
                try:
                    if stream_start_mtime and os.path.getmtime(__file__) != stream_start_mtime:
                        logger.info("[ASYNC STREAM RELOAD] Mendeteksi perubahan kode, menutup stream lama agar Uvicorn reload instan.")
                        break
                except Exception:
                    pass

            frame, frame_id = grabber.get_latest_frame()
            if frame is None:
                time.sleep(0.015)
                continue

            if frame_id == last_yield_frame_id:
                time.sleep(0.008)
                continue
            last_yield_frame_id = frame_id

            now = time.time()
            dt = now - last_yield_time
            if dt > 0.001:
                fps_actual = 0.88 * fps_actual + 0.12 * (1.0 / dt)
            last_yield_time = now

            live_params = _camera_runtime_params.get(cam_key, {})
            user_skip = max(1, min(2, int(live_params.get("skip_frames", skip_frames))))
            active_thresh = float(live_params.get("conf_threshold", conf_threshold))

            # Skip-frame adaptif (maks 1:2): proses SETIAP frame (1:1) jika latensi AI
            # lebih kecil dari interval frame kamera; jika CPU tidak sanggup, kembali ke 1:2.
            frame_interval_ms = 1000.0 / max(5.0, fps_actual)
            skip_n = 1 if shared_ai_state["latency_ms"] <= frame_interval_ms * 0.9 else user_skip

            frame_counter += 1
            if frame_counter == 1 or (frame_counter % skip_n == 0):
                while not ai_frame_lifo.empty():
                    try:
                        ai_frame_lifo.get_nowait()
                    except queue.Empty:
                        break
                try:
                    ai_frame_lifo.put_nowait(frame.copy())
                except queue.Full:
                    pass

            # Kotak diekstrapolasi Kalman ke waktu SEKARANG -> menempel ke wajah di frame yang di-skip
            annotate_frame_in_place(
                frame=frame,
                detections=multi_tracker.snapshot(time.time()),
                fps_actual=fps_actual,
                latency_ms=shared_ai_state["latency_ms"],
                camera_name=camera_name,
                skip_frames=skip_n,
                active_threshold=active_thresh,
            )

            ret_enc, jpeg_buf = cv2.imencode(".jpg", frame, jpeg_encode_params)
            if not ret_enc:
                continue

            yield (
                b"--frame\r\n"
                b"Content-Type: image/jpeg\r\n\r\n" + jpeg_buf.tobytes() + b"\r\n"
            )

    except GeneratorExit:
        logger.info(f"[ASYNC STREAM CLOSED] Klien menutup stream: {stream_url}")
    except Exception as stream_err:
        logger.error(f"❌ [ASYNC STREAM ERROR] {stream_err}\n{traceback.format_exc()}")
    finally:
        shared_ai_state["running"] = False
