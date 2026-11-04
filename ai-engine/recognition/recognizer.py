"""
Pesantren AI System - ArcFace Face Recognition Module
Extracts 512-dimensional facial embeddings using InsightFace and ONNX Runtime CPU.
"""
import time
from typing import List, Dict, Any, Tuple, Optional
import cv2
import numpy as np
from loguru import logger
import insightface
from insightface.app import FaceAnalysis

from config import config


class ArcFaceRecognizer:
    """
    ArcFace Face Recognizer berbasis InsightFace dan ONNX Runtime CPU.
    Melakukan deteksi wajah, ekstraksi landmark 5-titik, dan menghasilkan
    vektor embedding wajah 512-dimensi yang dinormalisasi (L2 norm).
    """

    def __init__(
        self,
        model_name: Optional[str] = None,
        det_size: Optional[Tuple[int, int]] = None,
        providers: Optional[List[str]] = None,
    ):
        self.model_name = model_name or config.ARCFACE_MODEL_NAME
        self.det_size = det_size or config.FACE_DET_SIZE
        self.providers = providers or ["CPUExecutionProvider"]

        logger.info(f"Initializing ArcFaceRecognizer (model={self.model_name}, det_size={self.det_size}, providers={self.providers})...")
        t0 = time.time()

        # Inisialisasi InsightFace FaceAnalysis
        self.app = FaceAnalysis(
            name=self.model_name,
            providers=self.providers,
        )
        # ctx_id=0 (default), det_size menentukan resolusi deteksi wajah
        self.app.prepare(ctx_id=0, det_size=self.det_size)
        self.rec_model = self.app.models.get("recognition")

        logger.info(f"ArcFaceRecognizer initialized in {time.time() - t0:.2f} seconds.")
        self.last_inference_ms = 0.0

    def extract_faces(self, frame: np.ndarray) -> List[Dict[str, Any]]:
        """
        Deteksi dan ekstrak seluruh wajah dari satu frame gambar.
        Args:
            frame: np.ndarray citra BGR dari kamera/video (H, W, 3).
        Returns:
            List of detected faces:
            [{
                'bbox': [x1, y1, x2, y2],
                'kps': np.ndarray (5, 2) facial landmarks,
                'confidence': float,
                'embedding': np.ndarray (512,),  # L2 normalized
                'gender': 'L' | 'P',
                'age': int,
            }, ...]
        """
        if frame is None or frame.size == 0:
            return []

        t0 = time.time()
        raw_faces = self.app.get(frame)
        self.last_inference_ms = (time.time() - t0) * 1000.0

        results = []
        for face in raw_faces:
            # Bounding box koordinat integer [x1, y1, x2, y2]
            bbox = [int(v) for v in face.bbox]
            # Pastikan nilai koordinat tidak negatif
            bbox = [max(0, bbox[0]), max(0, bbox[1]), max(0, bbox[2]), max(0, bbox[3])]

            # Ekstrak dan normalisasi embedding 512-dimensi
            emb = face.normed_embedding
            if emb is None and hasattr(face, "embedding") and face.embedding is not None:
                emb = face.embedding / np.linalg.norm(face.embedding)

            # Jenis kelamin: 1 = Laki-laki, 0 = Perempuan
            gender_str = "L" if getattr(face, "gender", 1) == 1 else "P"
            age_int = int(getattr(face, "age", 16))

            results.append({
                "bbox": bbox,
                "kps": face.kps if hasattr(face, "kps") else None,
                "confidence": float(face.det_score) if hasattr(face, "det_score") else 0.95,
                "embedding": emb.astype(np.float32),
                "gender": gender_str,
                "age": age_int,
            })

        return results

    def extract_embedding_from_crop(self, face_crop: np.ndarray) -> Optional[np.ndarray]:
        """
        Ekstraksi 512-d embedding langsung dari potongan gambar wajah (crop)
        dengan me-resize ke ukuran standar ArcFace (112, 112).
        Sangat berguna untuk proses registrasi foto santri atau cropping hasil YOLO.
        """
        if face_crop is None or face_crop.size == 0:
            return None

        # Jika gambar belum berukuran (112, 112), resize
        if face_crop.shape[:2] != (112, 112):
            aligned_face = cv2.resize(face_crop, (112, 112), interpolation=cv2.INTER_AREA)
        else:
            aligned_face = face_crop

        if self.rec_model is not None:
            # Gunakan langsung model ArcFace ONNX
            feat = self.rec_model.get_feat(aligned_face)
            if feat is not None:
                # Normalisasi L2 unit norm
                feat = feat.flatten()
                norm = np.linalg.norm(feat)
                if norm > 0:
                    return (feat / norm).astype(np.float32)
                return feat.astype(np.float32)

        # Fallback: jika rec_model langsung tidak tersedia, gunakan pipeline app.get
        faces = self.app.get(face_crop)
        if faces and len(faces) > 0:
            return faces[0].normed_embedding.astype(np.float32)

        return None

    def draw_faces(
        self,
        frame: np.ndarray,
        faces: List[Dict[str, Any]],
        matches: Optional[List[Dict[str, Any]]] = None,
    ) -> np.ndarray:
        """
        Visualisasikan bounding box wajah, landmark 5-titik, dan hasil identifikasi santri.
        """
        annotated = frame.copy()

        for idx, face in enumerate(faces):
            x1, y1, x2, y2 = face["bbox"]

            # Cek apakah ada informasi pencocokan identitas santri
            match_info = matches[idx] if (matches and idx < len(matches)) else None

            if match_info and match_info.get("is_matched", False):
                # Santri teridentifikasi: Bounding box HIJAU
                color = (0, 200, 0)
                name = match_info.get("nama", "Santri Terdaftar")
                nisn = match_info.get("nisn", "")
                sim = match_info.get("similarity", 0.0) * 100.0
                label_text = f"{name} ({sim:.1f}%)"
                sub_text = f"NISN: {nisn}"
            else:
                # Wajah belum terdaftar / asing: Bounding box MERAH
                color = (0, 0, 220)
                sim = (match_info.get("similarity", 0.0) * 100.0) if match_info else 0.0
                label_text = f"Asing / Belum Terdaftar ({sim:.1f}%)"
                sub_text = f"Age: ~{face.get('age', 16)}y | {face.get('gender', 'L')}"

            # 1. Bounding box wajah
            cv2.rectangle(annotated, (x1, y1), (x2, y2), color, 2)

            # 2. Gambar 5 Facial Landmarks (mata kiri, mata kanan, hidung, mulut kiri, mulut kanan)
            kps = face.get("kps")
            if kps is not None:
                for pt in kps:
                    px, py = int(pt[0]), int(pt[1])
                    cv2.circle(annotated, (px, py), 2, (0, 255, 255), -1)

            # 3. Label identitas di atas bounding box
            (tw, th), _ = cv2.getTextSize(label_text, cv2.FONT_HERSHEY_SIMPLEX, 0.55, 2)
            cv2.rectangle(annotated, (x1, max(0, y1 - 38)), (x1 + tw + 10, y1), color, -1)
            cv2.putText(
                annotated,
                label_text,
                (x1 + 5, max(16, y1 - 20)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.55,
                (255, 255, 255),
                2,
                cv2.LINE_AA,
            )
            cv2.putText(
                annotated,
                sub_text,
                (x1 + 5, max(30, y1 - 5)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.40,
                (240, 240, 240),
                1,
                cv2.LINE_AA,
            )

        # Overlay HUD latency
        hud = f"ArcFace (ONNX CPU): {len(faces)} Wajah | Latency: {self.last_inference_ms:.1f}ms"
        cv2.putText(annotated, hud, (15, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 255), 2)

        return annotated
