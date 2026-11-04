"""
Pesantren AI System - Face Enrollment & Biometric Persistence Module
Handles multi-photo enrollment, face quality filtering, 512-d ArcFace embedding generation,
and database persistence into PostgreSQL (table: face_embedding).
"""
import os
import time
from pathlib import Path
from typing import List, Dict, Any, Optional, Tuple, Union
import cv2
import numpy as np
import psycopg
from loguru import logger

from config import config
from recognition.recognizer import ArcFaceRecognizer
from recognition.face_quality import FaceQualityValidator
from recognition.matcher import FaceMatcher


class FaceEnrollmentService:
    """
    Layanan Pendaftaran Wajah Santri (Face Enrollment Service).
    Memproses multi-foto santri, memvalidasi kualitas gambar,
    mengekstrak 512-dimensi vektor embedding, dan menyimpannya secara atomik
    ke dalam tabel PostgreSQL `face_embedding`.
    """

    def __init__(
        self,
        db_url: Optional[str] = None,
        storage_dir: Optional[str] = None,
        recognizer: Optional[ArcFaceRecognizer] = None,
        validator: Optional[FaceQualityValidator] = None,
    ):
        self.db_url = db_url or config.DATABASE_URL
        self.storage_dir = Path(storage_dir or config.FACES_STORAGE_DIR)
        self.storage_dir.mkdir(parents=True, exist_ok=True)

        self.recognizer = recognizer or ArcFaceRecognizer()
        self.validator = validator or FaceQualityValidator()

        logger.info(f"FaceEnrollmentService initialized (storage: {self.storage_dir}, db_target: {self.db_url})")

    def enroll_santri_photos(
        self,
        santri_id: int,
        photos: List[Union[str, Path, np.ndarray]],
        replace_existing: bool = False,
    ) -> Dict[str, Any]:
        """
        Pendaftaran multi-foto untuk satu orang santri.
        Args:
            santri_id: ID integer santri pada database.
            photos: List path file gambar atau np.ndarray citra wajah.
            replace_existing: Jika True, nonaktifkan sampel lama santri ini di database.
        Returns:
            Dict laporan hasil pendaftaran (sukses, gagal, jumlah sampel tersimpan).
        """
        logger.info(f"Starting face enrollment for Santri ID {santri_id} with {len(photos)} input photos...")
        t0 = time.time()

        santri_dir = self.storage_dir / str(santri_id)
        santri_dir.mkdir(parents=True, exist_ok=True)

        successful_samples = []
        rejected_samples = []

        # Hitung indeks sampel yang sudah ada
        current_sample_idx = 0
        if not replace_existing:
            current_sample_idx = self._get_existing_sample_count(santri_id)

        for p_idx, photo_input in enumerate(photos, start=1):
            # 1. Baca citra
            if isinstance(photo_input, (str, Path)):
                img = cv2.imread(str(photo_input))
                src_name = Path(photo_input).name
            elif isinstance(photo_input, np.ndarray):
                img = photo_input
                src_name = f"buffer_image_{p_idx}.jpg"
            else:
                rejected_samples.append({"file": f"sample_{p_idx}", "reason": "Tipe input tidak valid"})
                continue

            if img is None or img.size == 0:
                rejected_samples.append({"file": src_name, "reason": "Gagal membaca file citra"})
                continue

            # 2. Deteksi Wajah & Validasi Kualitas Biometrik
            faces = self.recognizer.extract_faces(img)

            if faces and len(faces) > 0:
                # Mode A: Citra Utuh (ada wajah terdeteksi oleh detector)
                is_valid, face_crop, quality_report = self.validator.validate_full_photo(img, faces)
                if not is_valid:
                    reason = "; ".join(quality_report.get("issues", ["Kualitas tidak memenuhi syarat"]))
                    logger.warning(f"Foto {src_name} ditolak: {reason}")
                    rejected_samples.append({
                        "file": src_name,
                        "reason": reason,
                        "quality_score": quality_report.get("quality_score", 0.0),
                    })
                    continue
                embedding_vector = faces[0]["embedding"]
            else:
                # Mode B: Pre-cropped Face Image (citra potongan wajah langsung)
                quality_report = self.validator.validate_face_crop(img)
                if not quality_report["is_valid"]:
                    reason = "; ".join(quality_report.get("issues", ["Kualitas tidak memenuhi syarat"]))
                    logger.warning(f"Foto crop {src_name} ditolak: {reason}")
                    rejected_samples.append({
                        "file": src_name,
                        "reason": reason,
                        "quality_score": quality_report.get("quality_score", 0.0),
                    })
                    continue
                face_crop = img
                embedding_vector = self.recognizer.extract_embedding_from_crop(face_crop)
                if embedding_vector is None:
                    rejected_samples.append({"file": src_name, "reason": "Gagal mengekstrak vektor ArcFace"})
                    continue

            quality_score = quality_report["quality_score"]

            # 5. Simpan Foto Crop Wajah ke Storage
            sample_filename = f"face_sample_{current_sample_idx}.jpg"
            save_path = santri_dir / sample_filename
            cv2.imwrite(str(save_path), face_crop)

            # 6. Serialisasi Vektor Embedding ke Binary Bytes (2048 bytes)
            embedding_bytes = embedding_vector.astype(np.float32).tobytes()

            successful_samples.append({
                "santri_id": santri_id,
                "sample_index": current_sample_idx,
                "foto_path": str(save_path.relative_to(self.storage_dir.parent)),
                "embedding_bytes": embedding_bytes,
                "quality_score": quality_score,
                "embedding_vector": embedding_vector,
            })
            current_sample_idx += 1

        # 7. Simpan ke Database PostgreSQL secara Atomik
        saved_db_count = 0
        if successful_samples:
            saved_db_count = self._persist_to_database(santri_id, successful_samples, replace_existing)

        duration = time.time() - t0
        logger.info(
            f"Enrollment finished for Santri ID {santri_id}: "
            f"{len(successful_samples)} accepted, {len(rejected_samples)} rejected in {duration:.2f}s."
        )

        return {
            "santri_id": santri_id,
            "total_input": len(photos),
            "accepted_count": len(successful_samples),
            "rejected_count": len(rejected_samples),
            "persisted_to_db": saved_db_count,
            "samples": [
                {
                    "sample_index": s["sample_index"],
                    "foto_path": s["foto_path"],
                    "quality_score": s["quality_score"],
                }
                for s in successful_samples
            ],
            "rejected_details": rejected_samples,
            "duration_sec": round(duration, 3),
        }

    def _persist_to_database(
        self,
        santri_id: int,
        samples: List[Dict[str, Any]],
        replace_existing: bool,
    ) -> int:
        """Simpan record biometrik ke tabel `face_embedding` dan set `santri.face_registered = True`."""
        conn = None
        try:
            conn = psycopg.connect(self.db_url)
            with conn.cursor() as cur:
                # Jika replace_existing, nonaktifkan sampel lama
                if replace_existing:
                    cur.execute(
                        "UPDATE face_embedding SET is_active = FALSE, updated_at = NOW() WHERE santri_id = %s",
                        [santri_id],
                    )

                # Insert sampel biometrik baru
                insert_query = """
                    INSERT INTO face_embedding (
                        santri_id, embedding, foto_path, sample_index, quality_score, is_active, created_at, updated_at
                    ) VALUES (%s, %s, %s, %s, %s, TRUE, NOW(), NOW())
                    RETURNING id;
                """
                saved_count = 0
                for s in samples:
                    cur.execute(
                        insert_query,
                        [
                            s["santri_id"],
                            psycopg.Binary(s["embedding_bytes"]),
                            s["foto_path"],
                            s["sample_index"],
                            s["quality_score"],
                        ],
                    )
                    saved_count += 1

                # Update flag santri.face_registered = TRUE
                cur.execute(
                    "UPDATE santri SET face_registered = TRUE, updated_at = NOW() WHERE id = %s",
                    [santri_id],
                )

                conn.commit()
                logger.success(f"Successfully saved {saved_count} face embeddings into PostgreSQL for Santri ID {santri_id}.")
                return saved_count
        except Exception as e:
            if conn:
                conn.rollback()
            logger.error(f"Failed to persist face embeddings to database: {e}")
            raise e
        finally:
            if conn:
                conn.close()

    def _get_existing_sample_count(self, santri_id: int) -> int:
        """Hitung jumlah sampel aktif yang sudah ada untuk santri."""
        try:
            with psycopg.connect(self.db_url) as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        "SELECT COUNT(*) FROM face_embedding WHERE santri_id = %s AND is_active = TRUE",
                        [santri_id],
                    )
                    row = cur.fetchone()
                    return row[0] if row else 0
        except Exception as e:
            logger.warning(f"Could not query existing sample count: {e}")
            return 0

    def load_gallery_from_database(self) -> FaceMatcher:
        """
        Baca seluruh vektor biometrik santri aktif dari PostgreSQL
        dan inisialisasi FaceMatcher in-memory untuk inferensi real-time.
        """
        matcher = FaceMatcher(threshold=config.FACE_SIMILARITY_THRESHOLD)
        query = """
            SELECT 
                fe.santri_id, 
                s.nama_lengkap, 
                s.nis, 
                COALESCE(k.nama_kelas, '') as nama_kelas,
                fe.embedding,
                fe.quality_score,
                fe.sample_index
            FROM face_embedding fe
            JOIN santri s ON fe.santri_id = s.id
            LEFT JOIN kelas k ON s.kelas_id = k.id
            WHERE fe.is_active = TRUE AND s.is_active = TRUE
            ORDER BY fe.santri_id, fe.sample_index;
        """

        enrolled_map: Dict[str, Dict[str, Any]] = {}

        try:
            with psycopg.connect(self.db_url) as conn:
                with conn.cursor() as cur:
                    cur.execute(query)
                    rows = cur.fetchall()

                    for r in rows:
                        sid = str(r[0])
                        nama = r[1]
                        nisn = r[2] or f"2026{r[0]:04d}"
                        kelas = r[3]
                        raw_bytes = r[4]

                        # Rekonstruksi array numpy dari binary bytea
                        embedding_vec = np.frombuffer(raw_bytes, dtype=np.float32)
                        # Validasi dimensi
                        if embedding_vec.shape != (512,):
                            continue

                        if sid not in enrolled_map:
                            enrolled_map[sid] = {
                                "santri_id": sid,
                                "nama": nama,
                                "nisn": nisn,
                                "kelas": kelas,
                                "embeddings": [],
                            }
                        enrolled_map[sid]["embeddings"].append(embedding_vec)

            for sid, data in enrolled_map.items():
                matcher.enroll_santri(
                    santri_id=sid,
                    nama=data["nama"],
                    nisn=data["nisn"],
                    embeddings=data["embeddings"],
                    kelas=data["kelas"],
                )

            logger.info(f"Loaded {matcher.count_enrolled()} santri ({matcher.count_samples()} total vectors) from database into FaceMatcher.")
            return matcher

        except Exception as e:
            logger.error(f"Failed to load gallery from PostgreSQL: {e}")
            return matcher
