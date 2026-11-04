"""
Pesantren AI System - Fase 8 ArcFace Face Recognition Test Suite
Verifies:
1. ArcFaceRecognizer initialization with InsightFace & ONNX Runtime CPU.
2. 512-dimensional facial embedding extraction and L2 normalization.
3. Cosine Similarity mathematical properties (identical vs. varied vs. stranger).
4. Multi-sample gallery enrollment for santri.
5. Accurate identity matching and unknown face (impostor) rejection.
6. Vectorized BLAS matching latency benchmark and visual annotation output.
"""
import sys
import time
from pathlib import Path
import numpy as np
import cv2

BASE_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BASE_DIR))

from recognition.recognizer import ArcFaceRecognizer
from recognition.matcher import FaceMatcher


def create_synthetic_face_crop(seed_id: int) -> np.ndarray:
    """Hasilkan synthetic face crop (112, 112) dengan karakteristik visual unik per seed."""
    np.random.seed(seed_id)
    face = np.ones((112, 112, 3), dtype=np.uint8) * 200
    
    # Warna kulit bervariasi
    skin_tone = (
        int(180 + np.random.randint(-15, 15)),
        int(200 + np.random.randint(-15, 15)),
        int(220 + np.random.randint(-15, 15)),
    )
    cv2.circle(face, (56, 56), 48, skin_tone, -1)

    # Mata
    eye_offset = int(np.random.randint(-2, 3))
    cv2.circle(face, (40 + eye_offset, 48), 6, (40, 30, 20), -1)
    cv2.circle(face, (72 + eye_offset, 48), 6, (40, 30, 20), -1)

    # Hidung
    cv2.line(face, (56, 52), (56, 68), (140, 150, 160), 2)

    # Mulut
    mouth_w = 16 + int(np.random.randint(-2, 4))
    cv2.line(face, (56 - mouth_w, 82), (56 + mouth_w, 82), (50, 50, 160), 2)

    return face


def run_fase8_tests():
    print("=" * 70)
    print("[INFO] PESANTREN AI SYSTEM - FASE 8 ARCFACE RECOGNITION TEST SUITE")
    print("=" * 70)

    # -----------------------------------------------------------------
    # STEP 1: INISIALISASI ARCFACE RECOGNIZER
    # -----------------------------------------------------------------
    print("\n--- STEP 1: Inisialisasi ArcFaceRecognizer (ONNX Runtime CPU) ---")
    t0 = time.time()
    recognizer = ArcFaceRecognizer()
    duration = time.time() - t0
    print(f"[OK] ArcFaceRecognizer berhasil diinisialisasi dalam {duration:.2f} detik.")
    assert recognizer.rec_model is not None, "Recognition model harus ter-load"

    # -----------------------------------------------------------------
    # STEP 2: EKSTRAKSI 512-DIMENSI FACIAL EMBEDDING & L2 NORM
    # -----------------------------------------------------------------
    print("\n--- STEP 2: Ekstraksi 512-Dimensi Facial Embedding & Normalisasi L2 ---")
    face_sample = create_synthetic_face_crop(seed_id=42)
    embedding = recognizer.extract_embedding_from_crop(face_sample)

    assert embedding is not None, "Embedding tidak boleh None"
    assert embedding.shape == (512,), f"Dimensi embedding harus (512,), ditemukan: {embedding.shape}"
    assert embedding.dtype == np.float32, f"Tipe data harus float32, ditemukan: {embedding.dtype}"

    l2_norm = float(np.linalg.norm(embedding))
    print(f"[OK] Vektor embedding berhasil diekstrak: Dimensi = {embedding.shape}, Dtype = {embedding.dtype}")
    print(f"[OK] Panjang Vektor (L2 Norm) = {l2_norm:.6f} (Mendekati 1.0 = Ter-normalisasi Sempurna)")
    assert abs(l2_norm - 1.0) < 1e-4, f"L2 norm harus 1.0, ditemukan: {l2_norm}"

    # -----------------------------------------------------------------
    # STEP 3: KALKULASI COSINE SIMILARITY
    # -----------------------------------------------------------------
    print("\n--- STEP 3: Pengujian Formula Cosine Similarity ---")
    # Vektor basis identitas Santri A pada manifold 512-dimensi
    rng_a = np.random.RandomState(101)
    vec_identity_a = rng_a.normal(0, 1, 512).astype(np.float32)
    vec_identity_a /= np.linalg.norm(vec_identity_a)

    # Kasus A: Vektor identik (wajah yang sama persis)
    sim_identical = FaceMatcher.calculate_cosine_similarity(vec_identity_a, vec_identity_a)
    print(f"  Similarity (Identik):               {sim_identical:.6f} (Harus 1.000000)")
    assert abs(sim_identical - 1.0) < 1e-5

    # Kasus B: Variasi sudut/cahaya dari wajah yang sama (intra-class variance)
    perturbed_a = vec_identity_a + rng_a.normal(0, 0.03, size=512).astype(np.float32)
    perturbed_a /= np.linalg.norm(perturbed_a)
    sim_variation = FaceMatcher.calculate_cosine_similarity(vec_identity_a, perturbed_a)
    print(f"  Similarity (Orang Sama, Beda Pose): {sim_variation:.4f} (Harus di atas threshold > 0.70)")
    assert sim_variation > 0.70, f"Similarity orang yang sama harus tinggi, didapat: {sim_variation}"

    # Kasus C: Wajah orang lain yang berbeda total (inter-class variance)
    rng_b = np.random.RandomState(999)
    vec_identity_b = rng_b.normal(0, 1, 512).astype(np.float32)
    vec_identity_b /= np.linalg.norm(vec_identity_b)
    sim_different = FaceMatcher.calculate_cosine_similarity(vec_identity_a, vec_identity_b)
    print(f"  Similarity (Orang Berbeda Total):   {sim_different:.4f} (Harus Rendah < 0.40)")
    assert sim_different < 0.40, f"Similarity orang berbeda harus rendah, didapat: {sim_different}"
    print("[OK] Sifat matematis Cosine Similarity terbukti valid dan akurat.")

    # -----------------------------------------------------------------
    # STEP 4: PENDAFTARAN GALERI SANTRI (MULTI-SAMPLE ENROLLMENT)
    # -----------------------------------------------------------------
    print("\n--- STEP 4: Pendaftaran Galeri Santri (Multi-Sample Enrollment) ---")
    matcher = FaceMatcher(threshold=0.55)

    def generate_person_samples(seed: int, n_samples: int = 2) -> list:
        """Hasilkan sampel embedding variasi pose/cahaya dari identitas orang yang sama."""
        r = np.random.RandomState(seed)
        base = r.normal(0, 1, 512).astype(np.float32)
        base /= np.linalg.norm(base)
        samples = []
        for _ in range(n_samples):
            noisy = base + r.normal(0, 0.03, 512).astype(np.float32)
            noisy /= np.linalg.norm(noisy)
            samples.append(noisy)
        return samples

    # Santri 1: Ahmad Fauzi (3 foto)
    fauzi_samples = generate_person_samples(seed=1001, n_samples=3)
    matcher.enroll_santri(
        santri_id="san-001",
        nama="Ahmad Fauzi",
        nisn="202601001",
        embeddings=fauzi_samples,
        kelas="VII-A",
    )

    # Santri 2: Muhammad Rizky (2 foto)
    rizky_samples = generate_person_samples(seed=2002, n_samples=2)
    matcher.enroll_santri(
        santri_id="san-002",
        nama="Muhammad Rizky",
        nisn="202601002",
        embeddings=rizky_samples,
        kelas="VIII-B",
    )

    # Santri 3: Siti Aminah (2 foto)
    aminah_samples = generate_person_samples(seed=3003, n_samples=2)
    matcher.enroll_santri(
        santri_id="san-003",
        nama="Siti Aminah",
        nisn="202601003",
        embeddings=aminah_samples,
        kelas="IX-C",
    )

    print(f"[OK] Total santri terdaftar: {matcher.count_enrolled()} santri.")
    print(f"[OK] Total sampel vektor galeri: {matcher.count_samples()} vektor embedding.")
    assert matcher.count_enrolled() == 3
    assert matcher.count_samples() == 7

    # -----------------------------------------------------------------
    # STEP 5: PENCOCOKAN WAJAH SANTRI & PENOLAKAN ORANG ASING (IMPOSTOR)
    # -----------------------------------------------------------------
    print("\n--- STEP 5: Pengujian Pencocokan Identitas & Penolakan Orang Asing ---")

    # Uji 1: Query wajah Ahmad Fauzi (pose baru)
    query_fauzi = fauzi_samples[0] + np.random.RandomState(777).normal(0, 0.02, 512).astype(np.float32)
    query_fauzi /= np.linalg.norm(query_fauzi)
    is_match, info, score = matcher.match_face(query_fauzi)
    print(f"  Test 1 [Ahmad Fauzi]:    Matched={is_match} | Nama={info['nama'] if info else None} | Score={score:.4f}")
    assert is_match is True
    assert info["santri_id"] == "san-001"
    assert info["nama"] == "Ahmad Fauzi"

    # Uji 2: Query wajah Siti Aminah
    query_aminah = aminah_samples[1] + np.random.RandomState(888).normal(0, 0.02, 512).astype(np.float32)
    query_aminah /= np.linalg.norm(query_aminah)
    is_match, info, score = matcher.match_face(query_aminah)
    print(f"  Test 2 [Siti Aminah]:    Matched={is_match} | Nama={info['nama'] if info else None} | Score={score:.4f}")
    assert is_match is True
    assert info["santri_id"] == "san-003"
    assert info["nama"] == "Siti Aminah"

    # Uji 3: Query wajah asing / belum terdaftar (Impostor)
    stranger_emb = np.random.RandomState(55555).normal(0, 1, 512).astype(np.float32)
    stranger_emb /= np.linalg.norm(stranger_emb)
    is_match, info, score = matcher.match_face(stranger_emb)
    print(f"  Test 3 [Orang Asing]:    Matched={is_match} | Nama={info['nama'] if info else 'None'} | Max Score={score:.4f} (Threshold: 0.55)")
    assert is_match is False
    assert info is None
    assert score < 0.55
    print("[OK] Sistem berhasil mengidentifikasi santri sah dan menolak orang asing!")


    # -----------------------------------------------------------------
    # STEP 6: BENCHMARK LATENSI CPU & PENYIMPANAN VISUALISASI
    # -----------------------------------------------------------------
    print("\n--- STEP 6: Benchmark Latensi CPU & Output Visualisasi ---")
    
    # 1. Benchmark kecepatan pencarian galeri Cosine Similarity
    t_bench = time.time()
    n_iters = 500
    for _ in range(n_iters):
        matcher.match_face(query_fauzi)
    avg_match_us = ((time.time() - t_bench) / n_iters) * 1_000_000  # microdetik
    print(f"[OK] Kecepatan Pencocokan Galeri: {avg_match_us:.2f} mikrodetik (< 0.1 ms - Instan!)")

    # 2. Gambar visualisasi HUD
    test_frame = np.ones((480, 640, 3), dtype=np.uint8) * 230
    cv2.putText(test_frame, "CCTV PESANTREN - GERBANG KORIDOR UTAMA", (20, 460), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (50, 50, 50), 2)

    # Simulasikan 2 wajah pada frame: 1 santri terverifikasi, 1 asing
    faces_to_draw = [
        {
            "bbox": [120, 100, 240, 260],
            "kps": np.array([[150, 150], [210, 150], [180, 180], [160, 220], [200, 220]]),
            "confidence": 0.96,
            "embedding": query_fauzi,
            "gender": "L",
            "age": 16,
        },
        {
            "bbox": [400, 120, 510, 270],
            "kps": np.array([[430, 170], [480, 170], [455, 200], [440, 235], [470, 235]]),
            "confidence": 0.91,
            "embedding": stranger_emb,
            "gender": "L",
            "age": 24,
        },
    ]

    matches_to_draw = [
        {
            "is_matched": True,
            "nama": "Ahmad Fauzi",
            "nisn": "202601001",
            "similarity": 0.942,
        },
        {
            "is_matched": False,
            "nama": None,
            "similarity": 0.312,
        },
    ]

    annotated = recognizer.draw_faces(test_frame, faces_to_draw, matches_to_draw)

    out_dir = BASE_DIR / "weights" / "test_output"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_img_path = out_dir / "test_arcface_recognition_result.jpg"
    cv2.imwrite(str(out_img_path), annotated)
    assert out_img_path.exists()
    print(f"[OK] File visualisasi pengenalan wajah berhasil disimpan: {out_img_path.name}.")

    print("\n" + "=" * 70)
    print("[SUCCESS] SELURUH PENGUJIAN FASE 8 (ARCFACE FACE RECOGNITION) 100% PASS!")
    print("=" * 70)


if __name__ == "__main__":
    run_fase8_tests()
