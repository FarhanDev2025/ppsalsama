"""
Pesantren AI System - Face Image Quality Validation Module
Validates facial photo quality for santri enrollment:
- Blur detection via Laplacian variance
- Illumination / brightness range checks
- Minimum face resolution and aspect ratio constraints
- Composite quality score computation (0.0 - 1.0)
"""
from typing import Dict, Any, List, Optional, Tuple
import cv2
import numpy as np
from loguru import logger

from config import config


class FaceQualityValidator:
    """
    Validator Kualitas Foto Wajah Santri.
    Menjamin hanya foto berstandar biometrik tinggi yang didaftarkan ke dalam database.
    """

    def __init__(
        self,
        min_width: Optional[int] = None,
        min_height: Optional[int] = None,
        min_sharpness: Optional[float] = None,
        min_brightness: Optional[float] = None,
        max_brightness: Optional[float] = None,
    ):
        self.min_width = min_width or config.MIN_FACE_WIDTH
        self.min_height = min_height or config.MIN_FACE_HEIGHT
        self.min_sharpness = min_sharpness or config.MIN_SHARPNESS_LAPLACIAN
        self.min_brightness = min_brightness or config.MIN_BRIGHTNESS
        self.max_brightness = max_brightness or config.MAX_BRIGHTNESS

    def validate_face_crop(self, face_image: np.ndarray) -> Dict[str, Any]:
        """
        Validasi potongan gambar wajah (crop) secara komprehensif.
        Args:
            face_image: np.ndarray BGR image (H, W, 3).
        Returns:
            Dict hasil penilaian kualitas dan daftar kendala jika tidak layak.
        """
        if face_image is None or face_image.size == 0:
            return {
                "is_valid": False,
                "quality_score": 0.0,
                "issues": ["Gambar kosong atau tidak terbaca"],
                "sharpness": 0.0,
                "brightness": 0.0,
                "face_width": 0,
                "face_height": 0,
            }

        h, w = face_image.shape[:2]
        gray = cv2.cvtColor(face_image, cv2.COLOR_BGR2GRAY) if len(face_image.shape) == 3 else face_image

        issues: List[str] = []

        # 1. Cek Resolusi Wajah Minimal
        if w < self.min_width or h < self.min_height:
            issues.append(f"Ukuran wajah terlalu kecil ({w}x{h} px, minimal {self.min_width}x{self.min_height} px)")

        # 2. Deteksi Keburaman (Sharpness / Blur Detection via Laplacian Variance)
        laplacian_var = float(cv2.Laplacian(gray, cv2.CV_64F).var())
        if laplacian_var < self.min_sharpness:
            issues.append(f"Foto terlalu buram/blur (ketajaman: {laplacian_var:.1f}, minimal: {self.min_sharpness:.1f})")

        # 3. Cek Rentang Pencahayaan (Illumination / Brightness)
        mean_brightness = float(np.mean(gray))
        if mean_brightness < self.min_brightness:
            issues.append(f"Pencahayaan terlalu gelap (kecerahan: {mean_brightness:.1f}, minimal: {self.min_brightness:.1f})")
        elif mean_brightness > self.max_brightness:
            issues.append(f"Pencahayaan terlalu terang/silau (kecerahan: {mean_brightness:.1f}, maksimal: {self.max_brightness:.1f})")

        # 4. Kalkulasi Skor Kualitas Komposit (0.0 s/d 1.0)
        # - Komponen Ketajaman: dinormalisasi terhadap baseline 200
        sharpness_factor = min(1.0, laplacian_var / 200.0)
        # - Komponen Pencahayaan: kurva lonceng optimal di sekitar 120-140
        brightness_factor = max(0.0, 1.0 - (abs(mean_brightness - 128.0) / 128.0))
        # - Komponen Resolusi: dinormalisasi terhadap 160 px
        resolution_factor = min(1.0, min(w, h) / 160.0)

        composite_score = round(
            0.50 * sharpness_factor + 0.30 * brightness_factor + 0.20 * resolution_factor,
            4,
        )

        is_valid = len(issues) == 0

        # Jika ada kendala kritis, batas skor maksimal 0.49
        if not is_valid:
            composite_score = min(composite_score, 0.45)

        return {
            "is_valid": is_valid,
            "quality_score": composite_score,
            "sharpness": round(laplacian_var, 2),
            "brightness": round(mean_brightness, 2),
            "face_width": w,
            "face_height": h,
            "issues": issues,
            "details": {
                "sharpness_factor": round(sharpness_factor, 3),
                "brightness_factor": round(brightness_factor, 3),
                "resolution_factor": round(resolution_factor, 3),
            },
        }

    def validate_full_photo(
        self,
        full_image: np.ndarray,
        detected_faces: List[Dict[str, Any]],
    ) -> Tuple[bool, Optional[np.ndarray], Dict[str, Any]]:
        """
        Validasi foto utuh dari file upload sebelum registrasi:
        - Memastikan tepat ada 1 wajah manusia terdeteksi
        - Memotong crop wajah dan memvalidasi kualitas biometriknya
        Returns:
            Tuple (is_valid, face_crop, quality_report)
        """
        if not detected_faces:
            return False, None, {
                "is_valid": False,
                "quality_score": 0.0,
                "issues": ["Tidak ada wajah yang terdeteksi dalam foto. Pastikan wajah menghadap kamera."],
            }

        if len(detected_faces) > 1:
            return False, None, {
                "is_valid": False,
                "quality_score": 0.0,
                "issues": [f"Terdeteksi {len(detected_faces)} wajah. Foto registrasi hanya boleh memuat 1 orang santri."],
            }

        face = detected_faces[0]
        x1, y1, x2, y2 = face["bbox"]
        h, w = full_image.shape[:2]

        # Berikan margin 10% di sekeliling wajah untuk konteks rambut & dagu
        margin_x = int((x2 - x1) * 0.10)
        margin_y = int((y2 - y1) * 0.10)
        cx1 = max(0, x1 - margin_x)
        cy1 = max(0, y1 - margin_y)
        cx2 = min(w, x2 + margin_x)
        cy2 = min(h, y2 + margin_y)

        face_crop = full_image[cy1:cy2, cx1:cx2]
        report = self.validate_face_crop(face_crop)

        return report["is_valid"], face_crop, report
