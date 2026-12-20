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
        Ekstraksi 512-d embedding langsung dari potongan gambar wajah (crop):
        1. Konversi warna mutlak BGR -> RGB (`cv2.cvtColor(face_crop, cv2.COLOR_BGR2RGB)`).
        2. Penyelarasan dimensi ke `(112, 112)` piksel.
        3. Konversi ke `float32` dan normalisasi standar InsightFace `(face_rgb - 127.5) / 127.5`.
        4. Flattening dan normalisasi L2 unit norm.
        """
        if face_crop is None or face_crop.size == 0:
            return None

        # 1. Coba deteksi 5-landmark dengan menambahkan margin di sekitar crop jika resolusi kecil
        try:
            fh, fw = face_crop.shape[:2]
            pad_y, pad_x = int(fh * 0.35), int(fw * 0.35)
            padded = cv2.copyMakeBorder(
                face_crop, pad_y, pad_y, pad_x, pad_x, cv2.BORDER_REPLICATE
            )
            faces = self.app.get(padded)
            if faces and len(faces) > 0:
                faces.sort(
                    key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1]),
                    reverse=True,
                )
                emb = faces[0].normed_embedding
                if emb is not None:
                    emb_flat = np.asarray(emb, dtype=np.float32).flatten()
                    norm = float(np.linalg.norm(emb_flat))
                    if norm > 1e-8:
                        return (emb_flat / norm).astype(np.float32)
        except Exception:
            pass

        # 2. Konversi warna mutlak BGR ke RGB & resize ke (112, 112)
        face_rgb = cv2.cvtColor(face_crop, cv2.COLOR_BGR2RGB)
        if face_rgb.shape[:2] != (112, 112):
            face_rgb_112 = cv2.resize(face_rgb, (112, 112), interpolation=cv2.INTER_LINEAR)
        else:
            face_rgb_112 = face_rgb

        # 3. Konversi ke float32 & normalisasi standar InsightFace: (x - 127.5) / 127.5
        face_float32 = face_rgb_112.astype(np.float32)
        face_norm = (face_float32 - 127.5) / 127.5
        blob = np.transpose(face_norm, (2, 0, 1))[np.newaxis, ...].astype(np.float32)

        if self.rec_model is not None:
            try:
                if hasattr(self.rec_model, "session"):
                    input_name = self.rec_model.session.get_inputs()[0].name
                    feat = self.rec_model.session.run(None, {input_name: blob})[0]
                else:
                    # get_feat pada InsightFace mengharapkan BGR karena internalnya melakukan swapRB=True
                    aligned_bgr = cv2.cvtColor(face_rgb_112, cv2.COLOR_RGB2BGR)
                    feat = self.rec_model.get_feat(aligned_bgr)

                if feat is not None:
                    feat_flat = np.asarray(feat, dtype=np.float32).flatten()
                    norm = float(np.linalg.norm(feat_flat))
                    if norm > 1e-8:
                        return (feat_flat / norm).astype(np.float32)
            except Exception as onnx_err:
                logger.error(f"Error running ONNX recognition session on 112x112 RGB crop: {onnx_err}")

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
