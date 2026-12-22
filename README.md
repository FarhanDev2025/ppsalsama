# PPSALSAMA — Multi-Platform Smart Classroom Attendance System Using Edge Computer Vision

[![FastAPI](https://img.shields.io/badge/Backend-FastAPI_0.115-009688?logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
[![PostgreSQL](https://img.shields.io/badge/Database-PostgreSQL_18-336791?logo=postgresql&logoColor=white)](https://www.postgresql.org)
[![YOLOv8](https://img.shields.io/badge/Detector-YOLOv8_Nano-00599C?logo=opencv&logoColor=white)](https://github.com/ultralytics/ultralytics)
[![ArcFace](https://img.shields.io/badge/Recognition-ArcFace_512d-FF6F00?logo=onnx&logoColor=white)](https://github.com/deepinsight/insightface)
[![React](https://img.shields.io/badge/Web_Dashboard-React_19_+_Vite-61DAFB?logo=react&logoColor=black)](https://react.dev)
[![Flutter](https://img.shields.io/badge/Mobile_App-Flutter_3.44_+_Dart-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

Sistem presensi ruang kelas cerdas lintas platform berbasis **edge computer vision** (CPU-only) yang dirancang untuk tata kelola presensi akademik pada **Pondok Pesantren Salafiyah Safi'iyah Miftahul Jannah Al-Hasaniyah**.

- **Penulis:** Moh. Farhan — Program Studi Teknik Informatika, Fakultas Teknik, Universitas Islam Madura
- **Repositori Terkait (Computer Vision Engine / CV Lab):** [`ppsalsama-cv`](https://github.com/FarhanDev2025/ppsalsama-cv)
- **Unduhan Aplikasi Android (APK):** `[TEMPEL LINK GOOGLE DRIVE APK DI SINI]`

---

## Ringkasan Arsitektur

1. **Backend Core (`backend/` — FastAPI + PostgreSQL 18, port `8000`):**
   - Skema relasional **19 tabel** (fokus akademik & presensi rombel, tanpa modul asrama/SPP).
   - Autentikasi JWT (`HS256`) + Bcrypt dengan *multi-credential login* (`username`, `email`, `NIS`, `NIP`, `no_telepon` wali).
   - **RBAC 4 Peran (`admin`, `guru`, `santri`, `wali`):**
     - `admin`: akses penuh seluruh kamera, kontrol engine CV Lab, manajemen master data, jadwal, dan audit log.
     - `guru`: mode pantau **read-only** kamera CCTV AI & log deteksi **hanya** untuk jadwal mengajar aktif saat ini (*Sedang Mengajar*) atau *Kelas Binaan* (`403 Forbidden` jika mengakses kamera kelas lain), serta filter presensi santri & jadwal milik guru bersangkutan.
     - `santri` & `wali`: akses terbatas pada riwayat kehadiran, perizinan, dan nilai pribadi/anak asuh.

2. **Pipeline Edge Computer Vision (`cv_lab` — port `8765`, repo [`ppsalsama-cv`](https://github.com/FarhanDev2025/ppsalsama-cv)):**
   - Kamera dipasang di bagian depan ruang kelas menghadap seluruh santri (*passive classroom attendance*).
   - Memadukan **YOLOv8n** (`yolov8n-face`), **Deep SORT** (`deep-sort-realtime 1.3.2`) dengan *skip-frame*, dan **ArcFace MobileFaceNet** (`512-d` ternormalisasi L2, cosine similarity `τ = 0.55`).
   - Arsitektur **non-blocking Dual-Daemon Thread** (`CameraFrameGrabber` + `_ai_inference_worker`) dengan `LifoQueue(maxsize=1)`, *EMA smoothing*, *Multi-Hit Confirmation*, dan *Dual-Tier Cooldown*, terisolasi di `127.0.0.1:8765` (`X-Lab-Token`) dan tersinkronisasi ke backend via `MainAppAttendanceBridge`.

3. **Frontend Lintas Platform:**
   - **Web Dashboard (`web-dashboard/` — React 19 + TypeScript, port `5173`):** pendaftaran wajah berbasis browser (`@vladmandic/face-api`), manajemen akademik, pemantauan stream MJPEG terproteksi token, dan audit log (*human-in-the-loop*).
   - **Mobile App (`mobile-app/` — Flutter 3.44 + Dart):** antarmuka pendukung pemantauan kehadiran, jadwal KBM, perizinan, serta monitoring kamera AI *read-only* untuk guru (terhubung via USB `adb reverse tcp:8000 tcp:8000`).

---

## Ringkasan Hasil Uji & Benchmark Aktual (`PROJECT_BRAIN/benchmarks/`)

Seluruh pengujian dijalankan pada perangkat keras edge **Intel Core i3-N305** (8 cores, 8 threads, TDP 15W, RAM 8 GB, Windows 11, CPU-only):

| Tahap Uji | Cakupan | Hasil Terukur |
|---|---|---|
| `DET-001 Layer 1` | 30 citra negatif sintetis (`1920×1080`) | **0 false positive** (`0.0%` FP), kecocokan deteksi 100% |
| `DET-001 Layer 2A` | 150 citra validasi WIDER FACE (604 wajah, IoU ≥ 0.50) | Precision **0.9643**, Recall **0.7599**, F1-Score **0.8500**, Mean IoU **0.8160** |
| `Stage 4A` (`soak_cpu_15m`) | 14.726 frame (`1920×1080`, 15 menit, `onnxruntime_cpu`) | Preview **15.92 FPS**, AI **3.45 FPS**, Mean RAM **193.36 MB** (p95: 225.23 MB, 0 non-finite) |
| `Stage 5B` (`w600k_mbf.onnx`) | 150 sampel ArcFace CPU 2-thread FP32 | Mean **21.47 ms**, Median **18.57 ms**, p95 **31.91 ms**, Peak RSS **80.97 MB** |
| `Stage 5D` (`deep-sort-realtime`) | Oklusi 3–14 frame, re-entry 5 frame (Δx ≤ 120 px), lintas 2–3 objek | ID terjaga (0 duplikat), p95 **1.09–1.76 ms** (< 10 ms), 6/6 gates **PASS** |
| `Stage 5E` (*Part A offline*) | Simulasi skala piksel 1080p (30 sampel/level) | `sim_2m_mid_140px`: **100.0%**, `sim_3m_far_90px`: **93.33%**, `sim_gt3m_60px`: **76.67%** |

---

## Petunjuk Menjalankan Sistem (Quick Start)

```powershell
.\start-pesantren-ai.ps1
```

---

## Rencana Pengembangan Selanjutnya (*Future Work*)
- Pengukuran langsung jarak fisik 1–3 meter di ruang kelas nyata (`Stage 5E Part B`) dan evaluasi *TAR/FAR* lapangan.
- Integrasi modul *anti-spoofing* aktif pada pipeline CV Lab.
- Pengembangan penuh presensi lokasi guru berbasis *GPS geofencing* Haversine pada aplikasi seluler sebagai perluasan ekosistem.
