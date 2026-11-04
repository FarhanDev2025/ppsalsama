"""
Pesantren AI System - Attendance Manager
Handles anti-duplication cooldowns per Track ID & per Santri,
and provides non-blocking asynchronous dispatch to the FastAPI backend.
"""
import time
import queue
import threading
from typing import Dict, Any, Optional, Tuple, Callable
import requests
from loguru import logger

from config import config


class AttendanceManager:
    """
    Manajer Presensi Otomatis dengan Anti-Duplikasi & Cooldown.
    Fitur:
    1. Multi-hit verification: Membutuhkan minimal N konfirmasi wajah berturut-turut pada Track ID yang sama.
    2. Track-level cooldown: Mencegah penembakan API berulang saat santri masih berada dalam sorotan kamera.
    3. Santri-level cooldown: Mencegah presensi ganda jika santri bolak-balik di depan kamera dalam jendela waktu tertentu.
    4. Non-blocking asynchronous HTTP dispatcher: Pengiriman ke backend berjalan di thread terpisah agar frame streaming tidak pernah lag/stutter.
    """

    def __init__(
        self,
        api_url: Optional[str] = None,
        kamera_id: Optional[int] = None,
        min_hits: int = 2,
        track_cooldown_seconds: float = 120.0,
        santri_cooldown_seconds: float = 600.0,
        on_attendance_recorded: Optional[Callable[[Dict[str, Any]], None]] = None,
    ):
        self.api_url = api_url or config.PRESENSI_ENDPOINT
        self.kamera_id = kamera_id or config.KAMERA_ID
        self.min_hits = min_hits
        self.track_cooldown_seconds = track_cooldown_seconds
        self.santri_cooldown_seconds = santri_cooldown_seconds
        self.on_attendance_recorded = on_attendance_recorded

        # Status akumulasi per Track ID:
        # {track_id: {"candidate_santri_id": int, "hits": int, "max_similarity": float, "last_seen": float}}
        self.track_candidates: Dict[str, Dict[str, Any]] = {}

        # Catatan waktu cooldown:
        self.track_cooldowns: Dict[str, float] = {}   # {track_id: timestamp}
        self.santri_cooldowns: Dict[int, float] = {}  # {santri_id: timestamp}

        # Riwayat presensi tercatat pada sesi ini
        self.recorded_history: Dict[int, Dict[str, Any]] = {}

        # Queue & Thread worker pengiriman HTTP non-blocking
        self._dispatch_queue: queue.Queue = queue.Queue(maxsize=100)
        self._worker_running = True
        self._worker_thread = threading.Thread(target=self._http_worker, daemon=True, name="AttendanceDispatcher")
        self._worker_thread.start()

        logger.info(
            f"AttendanceManager initialized (min_hits={min_hits}, "
            f"track_cooldown={track_cooldown_seconds}s, santri_cooldown={santri_cooldown_seconds}s, endpoint={self.api_url})"
        )

    def process_recognition(
        self,
        track_id: str,
        santri_info: Dict[str, Any],
        similarity: float,
        detection_confidence: float = 0.95,
        lokasi_kamera: Optional[str] = None,
    ) -> Optional[Dict[str, Any]]:
        """
        Proses hasil pencocokan wajah dari suatu Track ID.
        Returns:
            Dict event kehadiran jika berhasil memicu presensi, None jika masih dalam akumulasi/cooldown.
        """
        now = time.time()
        santri_id_str = santri_info.get("santri_id", "")
        # Parsing santri_id jika berbentuk 'san-001' atau integer
        try:
            santri_id = int(santri_id_str.replace("san-", "").lstrip("0") or "1")
        except Exception:
            santri_id = 1

        # 1. Cek Track-level Cooldown (apakah Track ID ini sudah pernah mencatat presensi?)
        if track_id in self.track_cooldowns:
            if now - self.track_cooldowns[track_id] < self.track_cooldown_seconds:
                # Masih dalam masa jeda Track ID
                return None

        # 2. Cek Santri-level Cooldown (apakah santri ini baru saja presensi dalam beberapa menit terakhir?)
        if santri_id in self.santri_cooldowns:
            if now - self.santri_cooldowns[santri_id] < self.santri_cooldown_seconds:
                # Santri sudah tercatat hadir baru-baru ini
                return None

        # 3. Akumulasi konfirmasi wajah beruntun (Multi-Hit Verification)
        if track_id not in self.track_candidates:
            self.track_candidates[track_id] = {
                "candidate_santri_id": santri_id,
                "santri_info": santri_info,
                "hits": 1,
                "max_similarity": similarity,
                "max_conf": detection_confidence,
                "last_seen": now,
            }
        else:
            state = self.track_candidates[track_id]
            if state["candidate_santri_id"] == santri_id:
                # Santri yang sama terkonfirmasi kembali
                state["hits"] += 1
                state["max_similarity"] = max(state["max_similarity"], similarity)
                state["max_conf"] = max(state["max_conf"], detection_confidence)
                state["last_seen"] = now
            else:
                # Terjadi pergantian kandidat wajah pada Track ID yang sama -> reset hit
                state["candidate_santri_id"] = santri_id
                state["santri_info"] = santri_info
                state["hits"] = 1
                state["max_similarity"] = similarity
                state["last_seen"] = now

        state = self.track_candidates[track_id]

        # 4. Evaluasi apakah ambang batas akumulasi tercapai
        if state["hits"] >= self.min_hits:
            # Ambil snapshot rekaman presensi
            event = {
                "santri_id": santri_id,
                "track_id": track_id,
                "nama": santri_info.get("nama", "Santri"),
                "nisn": santri_info.get("nisn", ""),
                "kelas": santri_info.get("kelas", ""),
                "kamera_id": self.kamera_id,
                "confidence_score": round(state["max_conf"], 4),
                "similarity_score": round(state["max_similarity"], 4),
                "lokasi_kamera": lokasi_kamera or "Gerbang Utama",
                "timestamp": now,
                "waktu_str": time.strftime("%H:%M:%S", time.localtime(now)),
            }

            # Terapkan masa jeda Cooldown
            self.track_cooldowns[track_id] = now
            self.santri_cooldowns[santri_id] = now
            self.recorded_history[santri_id] = event

            # Hapus kandidat karena sudah final
            del self.track_candidates[track_id]

            logger.success(
                f"[PRESENSI TERCATAT] {event['nama']} (NISN: {event['nisn']}) | "
                f"Similarity: {event['similarity_score']*100:.1f}% | Track ID: #{track_id}"
            )

            # Kirim payload ke thread antrian HTTP non-blocking
            self._queue_dispatch(event)

            if self.on_attendance_recorded:
                try:
                    self.on_attendance_recorded(event)
                except Exception as e:
                    logger.error(f"Error executing on_attendance_recorded callback: {e}")

            return event

        return None

    def _queue_dispatch(self, event: Dict[str, Any]):
        """Masukkan payload presensi ke background queue."""
        payload = {
            "santri_id": event["santri_id"],
            "track_id": str(event.get("track_id", "")),
            "kamera_id": event["kamera_id"],
            "confidence_score": event["confidence_score"],
            "similarity_score": event["similarity_score"],
            "lokasi_kamera": event["lokasi_kamera"],
        }
        try:
            self._dispatch_queue.put_nowait(payload)
        except queue.Full:
            logger.warning("Attendance dispatch queue is full. Dropping oldest item.")
            try:
                self._dispatch_queue.get_nowait()
                self._dispatch_queue.put_nowait(payload)
            except Exception:
                pass

    def process_unrecognized(
        self,
        track_id: str,
        similarity: float,
        detection_confidence: float = 0.90,
        lokasi_kamera: Optional[str] = None,
    ):
        """Mencatat deteksi wajah yang ditolak (unknown face) ke backend secara non-blocking."""
        now = time.time()
        if track_id in self.track_cooldowns:
            if now - self.track_cooldowns[track_id] < self.track_cooldown_seconds:
                return
        self.track_cooldowns[track_id] = now

        payload = {
            "track_id": str(track_id),
            "kamera_id": self.kamera_id,
            "confidence_score": round(detection_confidence, 4),
            "similarity_score": round(similarity, 4),
            "lokasi_kamera": lokasi_kamera or "Gerbang Utama",
        }
        unrecognized_url = self.api_url.rstrip("/") + "/unrecognized"

        def _send():
            try:
                requests.post(unrecognized_url, json=payload, timeout=4.0)
            except Exception:
                pass

        threading.Thread(target=_send, daemon=True).start()

    def _http_worker(self):
        """Worker thread yang bertugas mengirimkan HTTP POST ke FastAPI Backend."""
        while self._worker_running:
            try:
                payload = self._dispatch_queue.get(timeout=1.0)
            except queue.Empty:
                continue

            try:
                logger.info(f"Dispatching attendance to Backend API: {self.api_url} -> {payload}")
                resp = requests.post(
                    self.api_url,
                    json=payload,
                    timeout=5.0,
                    headers={"Content-Type": "application/json"},
                )
                if resp.status_code in (200, 201):
                    logger.success(f"Backend API acknowledged attendance for Santri ID {payload['santri_id']}: {resp.status_code}")
                else:
                    logger.warning(f"Backend API returned non-200 code: {resp.status_code} - {resp.text}")
            except requests.exceptions.ConnectionError:
                logger.warning(f"Could not connect to FastAPI Backend at {self.api_url}. Is backend running?")
            except Exception as e:
                logger.error(f"HTTP attendance dispatch failed: {e}")
            finally:
                self._dispatch_queue.task_done()

    def cleanup_stale_tracks(self, active_track_ids: list):
        """Bersihkan data kandidat untuk track yang sudah keluar dari jangkauan kamera."""
        active_set = set(str(tid) for tid in active_track_ids)
        stale_tracks = [tid for tid in self.track_candidates if tid not in active_set]
        for tid in stale_tracks:
            del self.track_candidates[tid]

    def stop(self):
        """Hentikan background worker thread dengan aman."""
        self._worker_running = False
        if self._worker_thread.is_alive():
            self._worker_thread.join(timeout=2.0)
        logger.info("AttendanceManager stopped.")
