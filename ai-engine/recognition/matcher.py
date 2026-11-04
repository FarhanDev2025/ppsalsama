"""
Pesantren AI System - Face Matching Module with Cosine Similarity
Performs fast vectorized matching between query facial embeddings and enrolled santri gallery.
"""
from typing import List, Dict, Any, Tuple, Optional
import numpy as np
from loguru import logger

from config import config


class FaceMatcher:
    """
    Pencocok Wajah Santri (Face Matcher) menggunakan Cosine Similarity.
    Mengelola galeri embedding santri terdaftar dan melakukan pencarian identitas
    secara instan (< 1 ms) menggunakan perkalian matriks tervektorisasi.
    """

    def __init__(self, threshold: Optional[float] = None):
        """
        Inisialisasi FaceMatcher.
        Args:
            threshold: Ambang batas minimal Cosine Similarity (default dari config, misal 0.55).
        """
        self.threshold = threshold if threshold is not None else config.FACE_SIMILARITY_THRESHOLD
        
        # Galeri santri: {santri_id: {"nama": str, "nisn": str, "kelas": str, "embeddings": List[np.ndarray], "mean_embedding": np.ndarray}}
        self.gallery: Dict[str, Dict[str, Any]] = {}
        
        # Cache matriks untuk operasi dot product tervektorisasi
        self._matrix_cache: Optional[np.ndarray] = None  # Shape: (Total_Samples, 512)
        self._santri_index_map: List[str] = []           # Map row index -> santri_id
        
        logger.info(f"FaceMatcher initialized with Cosine Similarity threshold: {self.threshold}")

    @staticmethod
    def calculate_cosine_similarity(vec_a: np.ndarray, vec_b: np.ndarray) -> float:
        """
        Hitung Cosine Similarity antara dua vektor embedding 512-dimensi:
        Similarity = (A . B) / (||A|| * ||B||)
        Jika kedua vektor sudah dinormalisasi L2, maka Similarity = A . B
        """
        if vec_a is None or vec_b is None:
            return 0.0

        vec_a = np.asarray(vec_a, dtype=np.float32).flatten()
        vec_b = np.asarray(vec_b, dtype=np.float32).flatten()

        norm_a = np.linalg.norm(vec_a)
        norm_b = np.linalg.norm(vec_b)

        if norm_a == 0 or norm_b == 0:
            return 0.0

        dot_product = np.dot(vec_a, vec_b)
        similarity = dot_product / (norm_a * norm_b)
        
        # Klip ke rentang valid [-1.0, 1.0]
        return float(np.clip(similarity, -1.0, 1.0))

    def enroll_santri(
        self,
        santri_id: str,
        nama: str,
        nisn: str,
        embeddings: List[np.ndarray],
        kelas: str = "",
        extra_data: Optional[Dict[str, Any]] = None,
    ):
        """
        Daftarkan santri baru atau perbarui galeri embedding wajah santri.
        Mendukung multi-foto (variasi sudut/pencahayaan) untuk meningkatkan akurasi.
        """
        if not embeddings:
            logger.warning(f"Tidak ada embedding yang diberikan untuk santri: {nama} ({santri_id})")
            return

        normalized_embeddings = []
        for emb in embeddings:
            vec = np.asarray(emb, dtype=np.float32).flatten()
            norm = np.linalg.norm(vec)
            if norm > 0:
                normalized_embeddings.append(vec / norm)

        if not normalized_embeddings:
            logger.error(f"Semua embedding invalid untuk santri {nama}")
            return

        # Hitung mean embedding sebagai representasi rata-rata wajah
        mean_vec = np.mean(normalized_embeddings, axis=0)
        mean_vec = mean_vec / np.linalg.norm(mean_vec)

        self.gallery[str(santri_id)] = {
            "santri_id": str(santri_id),
            "nama": nama,
            "nisn": nisn,
            "kelas": kelas,
            "embeddings": normalized_embeddings,
            "mean_embedding": mean_vec,
            "extra_data": extra_data or {},
        }

        # Perbarui cache matriks
        self._rebuild_matrix_cache()
        logger.info(f"Santri terdaftar: {nama} (NISN: {nisn}) dengan {len(normalized_embeddings)} sampel embedding.")

    def remove_santri(self, santri_id: str) -> bool:
        """Hapus data santri dari galeri memori."""
        sid = str(santri_id)
        if sid in self.gallery:
            del self.gallery[sid]
            self._rebuild_matrix_cache()
            logger.info(f"Santri ID {santri_id} dihapus dari galeri.")
            return True
        return False

    def _rebuild_matrix_cache(self):
        """
        Bangun ulang matriks cache untuk pencarian instan via BLAS dot product.
        Setiap foto santri menjadi 1 baris di matriks galeri sehingga sudut wajah
        yang paling mendekati (best pose) akan menghasilkan skor tertinggi.
        """
        rows = []
        mapping = []

        for sid, data in self.gallery.items():
            for emb in data["embeddings"]:
                rows.append(emb)
                mapping.append(sid)

        if rows:
            self._matrix_cache = np.vstack(rows).astype(np.float32)
            self._santri_index_map = mapping
        else:
            self._matrix_cache = None
            self._santri_index_map = []

    def match_face(
        self,
        query_embedding: np.ndarray,
        threshold: Optional[float] = None,
    ) -> Tuple[bool, Optional[Dict[str, Any]], float]:
        """
        Cocokkan vektor wajah yang terdeteksi dengan seluruh galeri santri.
        Args:
            query_embedding: Vektor 512-d dari wajah yang terdeteksi.
            threshold: Ambang batas minimal Cosine Similarity (opsional, override self.threshold).
        Returns:
            Tuple (is_matched, santri_info, similarity_score)
        """
        use_threshold = threshold if threshold is not None else self.threshold

        if self._matrix_cache is None or len(self._santri_index_map) == 0:
            return False, None, 0.0

        if query_embedding is None:
            return False, None, 0.0

        # Normalisasi query vector
        query = np.asarray(query_embedding, dtype=np.float32).flatten()
        norm_q = np.linalg.norm(query)
        if norm_q == 0:
            return False, None, 0.0
        query_normed = query / norm_q

        # Operasi BLAS Vector-Matrix Multiplication (sangat cepat, < 0.1 ms)
        # sims[i] adalah Cosine Similarity antara query dengan sampel ke-i
        sims = np.dot(self._matrix_cache, query_normed)

        best_idx = int(np.argmax(sims))
        best_score = float(sims[best_idx])

        if best_score >= use_threshold:
            matched_id = self._santri_index_map[best_idx]
            santri_info = self.gallery[matched_id]
            return True, santri_info, best_score

        # Wajah tidak dikenali atau di bawah batas toleransi
        return False, None, best_score

    def match_batch(
        self,
        query_embeddings: List[np.ndarray],
        threshold: Optional[float] = None,
    ) -> List[Tuple[bool, Optional[Dict[str, Any]], float]]:
        """
        Pencocokan massal (batch matching) untuk beberapa wajah sekaligus dalam satu frame.
        """
        return [self.match_face(emb, threshold) for emb in query_embeddings]

    def count_enrolled(self) -> int:
        """Jumlah santri yang terdaftar dalam galeri memori."""
        return len(self.gallery)

    def count_samples(self) -> int:
        """Jumlah seluruh sampel vektor embedding yang terdaftar."""
        return len(self._santri_index_map)

    def clear(self):
        """Kosongkan seluruh data galeri."""
        self.gallery.clear()
        self._matrix_cache = None
        self._santri_index_map = []
        logger.info("FaceMatcher gallery cleared.")
