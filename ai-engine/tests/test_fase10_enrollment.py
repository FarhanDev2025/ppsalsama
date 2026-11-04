"""
Pesantren AI System - Fase 10 Face Enrollment & Biometrics Test Suite
Verifies:
1. Face quality validation (blur detection, brightness bounds, minimum resolution).
2. Multi-photo enrollment pipeline and 512-d ArcFace embedding serialization.
3. PostgreSQL biometrics persistence into `face_embedding` and `santri.face_registered`.
4. End-to-end gallery loading from database and Cosine Similarity reconstruction.
"""
import sys
import time
from pathlib import Path
import numpy as np
import cv2
import psycopg

BASE_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BASE_DIR))

from config import config
from recognition.face_quality import FaceQualityValidator
from recognition.recognizer import ArcFaceRecognizer
from recognition.enrollment import FaceEnrollmentService


def create_realistic_synthetic_face(seed: int, width: int = 140, height: int = 140, brightness_shift: int = 0) -> np.ndarray:
    """Buat synthetic face crop dengan tekstur yang tajam dan pencahayaan terkontrol."""
    np.random.seed(seed)
    bg_val = int(np.clip(180 + brightness_shift, 0, 255))
    face = np.full((height, width, 3), fill_value=bg_val, dtype=np.uint8)
    
    # Warna wajah / kulit
    base_color = (
        int(np.clip(160 + brightness_shift, 0, 255)),
        int(np.clip(185 + brightness_shift, 0, 255)),
        int(np.clip(215 + brightness_shift, 0, 255)),
    )
    cv2.circle(face, (width // 2, height // 2), int(width * 0.42), base_color, -1)

    # Mata (tekstur tajam untuk Laplacian variance)
    eye_y = int(height * 0.42)
    left_x = int(width * 0.35)
    right_x = int(width * 0.65)
    cv2.circle(face, (left_x, eye_y), 8, (30, 20, 10), -1)
    cv2.circle(face, (right_x, eye_y), 8, (30, 20, 10), -1)
    cv2.circle(face, (left_x - 1, eye_y - 1), 2, (255, 255, 255), -1)
    cv2.circle(face, (right_x - 1, eye_y - 1), 2, (255, 255, 255), -1)

    # Alis
    cv2.line(face, (left_x - 8, eye_y - 10), (left_x + 8, eye_y - 10), (40, 30, 20), 2)
    cv2.line(face, (right_x - 8, eye_y - 10), (right_x + 8, eye_y - 10), (40, 30, 20), 2)

    # Hidung
    cv2.line(face, (width // 2, eye_y + 4), (width // 2, int(height * 0.60)), (130, 140, 160), 2)

    # Mulut
    mouth_y = int(height * 0.75)
    cv2.line(face, (left_x, mouth_y), (right_x, mouth_y), (40, 40, 170), 3)

    return face


def run_fase10_tests():
    print("=" * 70)
    print("[INFO] PESANTREN AI SYSTEM - FASE 10 FACE ENROLLMENT TEST SUITE")
    print("=" * 70)

    # -----------------------------------------------------------------
    # STEP 1: PENGUJIAN VALIDASI KUALITAS CITRA WAJAH
    # -----------------------------------------------------------------
    print("\n--- STEP 1: Pengujian Validasi Kualitas Citra Wajah (FaceQualityValidator) ---")
    validator = FaceQualityValidator()

    # Kasus 1A: Foto Tajam & Pencahayaan Normal (Harus LULUS)
    good_face = create_realistic_synthetic_face(seed=42, width=140, height=140, brightness_shift=0)
    res_good = validator.validate_face_crop(good_face)
    print(f"  1A. Foto Normal:    Valid={res_good['is_valid']} | Sharpness={res_good['sharpness']} | Brightness={res_good['brightness']} | Score={res_good['quality_score']}")
    assert res_good["is_valid"] is True, "Foto normal harus dinyatakan valid"
    assert res_good["quality_score"] >= 0.50, "Skor kualitas foto normal harus tinggi"

    # Kasus 1B: Foto Blur / Buram (Harus DITOLAK)
    blurred_face = cv2.GaussianBlur(good_face, (15, 15), 9.0)
    res_blur = validator.validate_face_crop(blurred_face)
    print(f"  1B. Foto Blur:      Valid={res_blur['is_valid']} | Sharpness={res_blur['sharpness']} | Issues={res_blur['issues']}")
    assert res_blur["is_valid"] is False, "Foto blur harus ditolak"
    assert any("buram" in iss.lower() or "blur" in iss.lower() for iss in res_blur["issues"])

    # Kasus 1C: Foto Terlalu Gelap (Harus DITOLAK)
    dark_face = np.clip(good_face.astype(np.int32) - 160, 0, 255).astype(np.uint8)
    res_dark = validator.validate_face_crop(dark_face)
    print(f"  1C. Foto Gelap:     Valid={res_dark['is_valid']} | Brightness={res_dark['brightness']} | Issues={res_dark['issues']}")
    assert res_dark["is_valid"] is False, "Foto terlalu gelap harus ditolak"
    assert any("gelap" in iss.lower() for iss in res_dark["issues"])

    # Kasus 1D: Foto Terlalu Terang / Silau (Harus DITOLAK)
    bright_face = np.clip(good_face.astype(np.int32) + 70, 0, 255).astype(np.uint8)
    res_bright = validator.validate_face_crop(bright_face)
    print(f"  1D. Foto Silau:     Valid={res_bright['is_valid']} | Brightness={res_bright['brightness']} | Issues={res_bright['issues']}")
    assert res_bright["is_valid"] is False, "Foto silau harus ditolak"
    assert any("terang" in iss.lower() or "silau" in iss.lower() for iss in res_bright["issues"])

    # Kasus 1E: Ukuran Wajah Terlalu Kecil (Harus DITOLAK)
    tiny_face = cv2.resize(good_face, (48, 48))
    res_tiny = validator.validate_face_crop(tiny_face)
    print(f"  1E. Wajah Kecil:    Valid={res_tiny['is_valid']} | Size={res_tiny['face_width']}x{res_tiny['face_height']} | Issues={res_tiny['issues']}")
    assert res_tiny["is_valid"] is False, "Wajah terlalu kecil harus ditolak"
    assert any("terlalu kecil" in iss.lower() for iss in res_tiny["issues"])
    print("[OK] Seluruh skenario validasi kualitas biometrik wajah terverifikasi akurat!")

    # -----------------------------------------------------------------
    # STEP 2: PENDAFTARAN MULTI-FOTO SANTRI & SERIALISASI EMBEDDING
    # -----------------------------------------------------------------
    print("\n--- STEP 2: Pendaftaran Multi-Foto Santri (Multi-Photo Enrollment) ---")
    recognizer = ArcFaceRecognizer()
    service = FaceEnrollmentService(recognizer=recognizer, validator=validator)

    # Buat 3 sampel foto pose bervariasi untuk Santri ID 1
    sample_1 = create_realistic_synthetic_face(seed=101, width=140, height=140)
    sample_2 = create_realistic_synthetic_face(seed=102, width=140, height=140)
    sample_3 = create_realistic_synthetic_face(seed=103, width=140, height=140)
    # Tambahkan 1 foto blur sengaja untuk menguji penolakan otomatis
    sample_bad = cv2.GaussianBlur(sample_1, (17, 17), 10.0)

    # Jalankan proses pendaftaran untuk Santri ID 1 (Ahmad Fauzi)
    target_santri_id = 1
    report = service.enroll_santri_photos(
        santri_id=target_santri_id,
        photos=[sample_1, sample_2, sample_3, sample_bad],
        replace_existing=True,
    )

    print(f"  Total Input:    {report['total_input']} foto")
    print(f"  Diterima (DB):  {report['accepted_count']} foto")
    print(f"  Ditolak (Fail): {report['rejected_count']} foto")
    assert report["accepted_count"] == 3, f"Harus ada 3 foto yang diterima, didapat: {report['accepted_count']}"
    assert report["rejected_count"] == 1, f"Harus ada 1 foto yang ditolak, didapat: {report['rejected_count']}"
    assert report["persisted_to_db"] == 3, "Harus tersimpan 3 record ke PostgreSQL"
    print("[OK] Pendaftaran multi-foto berhasil memfilter foto buruk dan meloloskan foto valid.")

    # -----------------------------------------------------------------
    # STEP 3: PEMERIKSAAN RECORD BIOMETRIK DI POSTGRESQL
    # -----------------------------------------------------------------
    print("\n--- STEP 3: Pemeriksaan Tabel `face_embedding` di PostgreSQL ---")
    with psycopg.connect(config.DATABASE_URL) as conn:
        with conn.cursor() as cur:
            # Cek tabel face_embedding
            cur.execute(
                "SELECT id, santri_id, sample_index, quality_score, length(embedding) FROM face_embedding WHERE santri_id = %s AND is_active = TRUE",
                [target_santri_id],
            )
            rows = cur.fetchall()
            print(f"[OK] Ditemukan {len(rows)} baris embedding aktif di tabel `face_embedding`:")
            for r in rows:
                print(f"  Record ID #{r[0]}: Santri ID={r[1]}, Sample Index={r[2]}, Quality={r[3]:.2f}, Binary Size={r[4]} bytes (Tepat 512x4 = 2048 bytes)")
                assert r[4] == 2048, f"Ukuran binary embedding harus 2048 bytes, ditemukan: {r[4]}"

            # Cek flag santri.face_registered
            cur.execute("SELECT id, nama_lengkap, face_registered FROM santri WHERE id = %s", [target_santri_id])
            s_row = cur.fetchone()
            print(f"[OK] Status Santri: ID={s_row[0]} | Nama={s_row[1]} | face_registered={s_row[2]}")
            assert s_row[2] is True, "santri.face_registered harus bernilai True!"

    # -----------------------------------------------------------------
    # STEP 4: REKONSTRUKSI EMBEDDING DARI DATABASE & VERIFIKASI KEMIRIPAN
    # -----------------------------------------------------------------
    print("\n--- STEP 4: Rekonstruksi Embedding dari Database & Verifikasi Cosine Sim ---")
    db_matcher = service.load_gallery_from_database()
    print(f"[OK] Galeri database berhasil dimuat: {db_matcher.count_enrolled()} santri, {db_matcher.count_samples()} sampel.")
    assert db_matcher.count_enrolled() >= 1

    # Cocokkan kembali dengan sampel 1 yang baru didaftarkan
    emb_query = recognizer.extract_embedding_from_crop(sample_1)
    is_match, info, score = db_matcher.match_face(emb_query)

    print(f"[OK] Hasil Pencocokan Biometrik Database:")
    print(f"  Matched:    {is_match}")
    print(f"  Identitas:  {info['nama']} (ID: {info['santri_id']})")
    print(f"  Similarity: {score:.4f} (Harus sangat tinggi mendekati 1.0)")
    assert is_match is True
    assert str(info["santri_id"]) == str(target_santri_id)
    assert score > 0.90, f"Kemiripan wajah sampel sendiri harus sangat tinggi, didapat: {score}"

    print("\n" + "=" * 70)
    print("[SUCCESS] SELURUH PENGUJIAN FASE 10 (REGISTRASI WAJAH BIOMETRIK) 100% PASS!")
    print("=" * 70)


if __name__ == "__main__":
    run_fase10_tests()
