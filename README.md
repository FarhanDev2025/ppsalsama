# Pesantren AI System
### Sistem Presensi Cerdas Santri & Dewan Asatidz Berbasis AI Vision (YOLOv8 + Deep SORT + ArcFace) & IoT GPS Geofencing

[![FastAPI](https://img.shields.io/badge/Backend-FastAPI_0.115-009688?logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
[![PostgreSQL](https://img.shields.io/badge/Database-PostgreSQL_18-336791?logo=postgresql&logoColor=white)](https://www.postgresql.org)
[![PyTorch](https://img.shields.io/badge/AI_Inference-PyTorch_CPU-EE4C2C?logo=pytorch&logoColor=white)](https://pytorch.org)
[![YOLOv8](https://img.shields.io/badge/Detector-YOLOv8_Nano-00599C?logo=opencv&logoColor=white)](https://github.com/ultralytics/ultralytics)
[![ArcFace](https://img.shields.io/badge/Recognition-ArcFace_512d-FF6F00?logo=onnx&logoColor=white)](https://github.com/deepinsight/insightface)
[![React](https://img.shields.io/badge/Web_Dashboard-React_19_+_Vite-61DAFB?logo=react&logoColor=black)](https://react.dev)
[![Flutter](https://img.shields.io/badge/Mobile_App-Flutter_3.44_+_Dart-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Intel](https://img.shields.io/badge/Optimized_For-Intel_Core_i3--N305-0071C5?logo=intel&logoColor=white)](https://www.intel.com)

---

## 📌 Tentang Proyek

**Pesantren AI System** adalah platform presensi dan pemantauan santri terpadu yang dirancang khusus untuk memodernisasi tata kelola presensi pada pondok pesantren. Sistem ini menggantikan pencatatan presensi manual yang rentan kesalahan dan lambat dengan teknologi mutakhir:

1. **AI Vision Camera Gerbang (Edge Computing CPU)**: Mengenali wajah santri secara otomatis saat melintasi gerbang pondok pesantren menggunakan kombinasi pipeline **YOLOv8 Nano** (Deteksi Wajah), **Deep SORT** (Pelacakan Objek Multi-Target), dan **ArcFace** (Ekstraksi Biometrik 512-dimensi dengan normalisasi $L_2$).
2. **Presensi Dewan Guru GPS Geofencing**: Mengamankan presensi mengajar dewan asatidz melalui validasi jarak lingkaran formula **Haversine** (radius toleransi ketat 250 meter) dan verifikasi foto selfie kamera depan langsung.
3. **Pusat Notifikasi & Transparansi Wali Santri**: Orang tua santri dapat memantau linimasa kehadiran anak secara real-time dari HP (menampilkan jam masuk, titik gerbang CCTV, dan skor akurasi ArcFace), serta mengajukan izin sakit online disertai unggahan foto surat keterangan dokter.
4. **Pusat Kendali Eksekutif Web & Mobile**: Dashboard terpadu untuk pengelola Tata Usaha (TU) dengan antarmuka bertema **Pesantren Modern** (*Hijau Zamrud `#0D5C3A` & Aksen Emas `#F59E0B`*), dilengkapi fitur *Quick Approval* verifikasi akun, uji koneksi kamera RTSP *non-blocking*, pengiriman broadcast pengumuman massal, dan audit log transparan.

---

## 🏗️ Arsitektur Sistem

```text
 ┌─────────────────────────────────────────────────────────────────────────────┐
 │                    PESANTREN AI SYSTEM ARCHITECTURE                         │
 └─────────────────────────────────────────────────────────────────────────────┘
                                  ▲
        ┌─────────────────────────┴─────────────────────────┐
        │                                                   │
┌───────────────┐                                   ┌───────────────┐
│ Web Dashboard │ (React 19 + TypeScript + Vite)    │  Mobile App   │ (Flutter 3.44 + Dart 3.12)
│  (Admin TU)   │ Port 5173 • Emerald Modern UI     │ (Guru & Wali) │ Infinix Note 50 Pro
└───────┬───────┘                                   └───────┬───────┘
        │                                                   │
        │           REST API / JSON (Bearer JWT)            │
        └─────────────────────────┬─────────────────────────┘
                                  ▼
                ┌───────────────────────────────────┐
                │        FastAPI REST API Core      │
                │        Host: 0.0.0.0:8000         │
                │  SQLAlchemy 2.0 Async / asyncpg   │
                └─────────┬───────────────▲─────────┘
                          │               │
       SQL Queries (Pool) │               │ HTTP POST /absensi-santri/
                          ▼               │ (Non-blocking worker)
                ┌──────────────────┐      │
                │  PostgreSQL 18   │      │
                │   15 Relational  │      │
                │      Tables      │      │
                └──────────────────┘      │
                                          │
        ┌─────────────────────────────────┴─────────────────────────────────┐
        │           AI Vision Engine (Python 3.11 • CPU Edge)               │
        │                                                                   │
        │  [RTSP Stream] ──> [YOLOv8 Nano] ──> [Deep SORT] ──> [ArcFace]   │
        │    CCTV / HP          (38.3 ms)        (1.5 ms)       (17.4 ms)   │
        │                                                                   │
        │  • Skip-Frame 2x Processing • Cooldown Anti-Duplikasi • 15.8 FPS  │
        └───────────────────────────────────────────────────────────────────┘
```

---

## 🚀 Fitur Unggulan Sistem

### 1. AI Vision Face Recognition Gerbang Pesantren
- **Deteksi Cepat**: YOLOv8 Nano anchor-free (6.25 MB) mendeteksi wajah santri berpeci/kopiah dan berjilbab dengan akurasi mAP@0.5 **95.5%**.
- **Pelacakan Stabil**: Deep SORT mempertahankan Track ID santri saat berjalan beriringan melintasi gerbang gerak cepat.
- **Biometrik Presisi**: ArcFace MobileFaceNet mengekstrak vektor fitur biometrik 512-dimensi dengan ambang batas $\tau = 0.55$, memberikan akurasi **98.4%** dan False Acceptance Rate hanya **0.08%**.
- **Anti-Duplikasi Cooldown**: Algoritma cerdas *Multi-Hit* (minimal 2 frame berturut-turut) dan dual-tier cooldown (Track 120s / Santri 600s) mencegah pencatatan berulang saat santri berhenti di depan kamera.

### 2. Presensi Dewan Guru (GPS Geofencing + Foto Selfie)
- Perhitungan jarak lokasi riil menggunakan rumus trigonometri bola bumi **Haversine Formula** terhadap koordinat pesantren (`-7.2575, 112.7521`).
- Presensi otomatis ditolak jika guru berada di luar radius batas 250 meter.
- Validasi swafoto (*selfie*) kamera depan langsung dengan proteksi anti mock-location / fake GPS.

### 3. Portal Monitoring & Layanan Wali Santri
- **Multi-Child Selector**: Mengelola dan memantau kehadiran lebih dari satu anak dalam satu akun orang tua.
- **Bukti Kehadiran Real-time**: Jam deteksi CCTV, nama titik gerbang, skor akurasi biometrik, dan lencana verifikasi anti-spoofing.
- **Pengajuan Izin Online**: Pengajuan surat izin/sakit santri tanpa perlu datang ke pondok, lengkap dengan rentang tanggal dan unggah foto surat keterangan dokter.

### 4. Pusat Kendali Administrasi & Keamanan
- **Pendaftaran Biometrik (Face Enrollment)**: Pendaftaran sampel wajah 3-pose (lurus, kiri, kanan) dengan visualizer kualitas citra (ketajaman, kecerahan, ukuran piksel).
- **Quick Approval Akun**: Menyetujui atau menolak permohonan akun baru ustadz dan wali yang berstatus pending langsung dari HP atau Web.
- **Uji Koneksi Kamera (OpenCV Probe)**: Uji latensi dan kestabilan RTSP CCTV secara asynchronous tanpa menyebabkan server membeku (*no freeze*).
- **Broadcast Notifikasi Massal**: Pengumuman instan ke kelompok Wali Santri, Dewan Asatidz, atau Semua Pengguna.
- **Audit Trail Log**: Rekam jejak kronologis seluruh aktivitas sistem secara transparan (siapa, aksi apa, entitas mana, alamat IP, dan stempel waktu).

---

## 💻 Kebutuhan Sistem & Spesifikasi Perangkat

Sistem telah diuji dan dioptimasi secara khusus agar mampu berjalan lancar pada perangkat kelas hemat daya (**Low-Power Edge CPU**):

- **Processor**: Intel Core i3-N305 (8 Cores, 8 Threads, TDP 15 Watt) atau setara
- **RAM**: Minimal 8 GB LPDDR5/DDR4 (**Konsumsi seluruh sistem Pesantren AI < 1.5 GB RAM**)
- **Penyimpanan**: Minimal 5 GB ruang kosong
- **Sistem Operasi**: Windows 11 / Windows 10 64-bit atau Linux Ubuntu 22.04 LTS
- **Perangkat Mobile Uji Fisik**: Infinix Note 50 Pro (Android 14 / XOS 14)

---

## ⚡ Petunjuk Menjalankan Sistem (Quick Start)

### 1. Jalankan Seluruh Layanan dengan Satu Perintah
Cukup buka terminal **PowerShell** di folder proyek dan jalankan script otomasi:
```powershell
.\start-pesantren-ai.ps1
```
Script otomatis akan:
1. Memastikan database PostgreSQL 18 aktif di port `5432`.
2. Mendeteksi alamat IP LAN/Wi-Fi laptop secara otomatis.
3. Menjalankan **FastAPI Backend API** di `http://localhost:8000` (host `0.0.0.0` agar bisa diakses HP).
4. Menjalankan **Web Dashboard React** di `http://localhost:5173`.
5. Memberikan opsi untuk menyalakan pipeline **AI Vision Camera Engine**.

### 2. Menghentikan Seluruh Layanan
Untuk mematikan seluruh proses secara bersih tanpa menyisakan proses latar belakang:
```powershell
.\stop-pesantren-ai.ps1
```

---

## 📱 Pengujian Aplikasi Mobile pada HP Infinix Note 50 Pro

> [!TIP]
> **Metode USB Debugging + ADB Reverse (Paling Cepat & Stabil)**:
> 1. Aktifkan *USB Debugging* pada Opsi Pengembang HP Infinix Note 50 Pro dan hubungkan kabel USB ke laptop.
> 2. Jalankan port forwarding di terminal:
>    ```bash
>    adb reverse tcp:8000 tcp:8000
>    ```
> 3. Jalankan aplikasi Flutter:
>    ```bash
>    cd mobile-app
>    cmd /c "flutter run"
>    ```
> *(Aplikasi di HP otomatis terhubung ke backend laptop melalui `http://localhost:8000/api/v1`)*.

Untuk panduan pengujian nirkabel Wi-Fi dan penggunaan kamera HP Infinix sebagai CCTV AI, baca panduan lengkap di:
👉 [**`docs/PANDUAN_PENGUJIAN_INFINIX_NOTE_50_PRO.md`**](docs/PANDUAN_PENGUJIAN_INFINIX_NOTE_50_PRO.md).

---

## 🔑 Kredensial Akun Pengujian Demo

Sistem telah dilengkapi data awal (*seed data*) yang siap digunakan untuk demonstrasi:

| Peran (Role) | Username | Password | Target Pengujian |
|---|---|---|---|
| **Administrator TU** | `admin` | `password123` | Web Dashboard (`:5173`) & Mobile Admin (`/admin`) |
| **Dewan Asatidz (Guru)** | `ustadz.ahmad` | `password123` | Mobile App Guru (`/guru`): Presensi GPS & Jadwal |
| **Wali Santri** | `bapak.ali` | `password123` | Mobile App Wali (`/wali`): Monitoring Anak & Izin |

---

## 📚 Indeks Dokumentasi Tugas Akhir

Seluruh dokumentasi teknis, analisis ilmiah Bab 4 skripsi, dan panduan presentasi tersedia lengkap di folder [`docs/`](docs/):

1. 🏛️ [**Arsitektur Sistem & Skema Database (ERD 15 Tabel)**](docs/01_ARSITEKTUR_DAN_DATABASE.md) — Diagram arsitektur C4, kamus data lengkap 15 tabel, relasi, tipe data, dan indexing.
2. 🔌 [**Spesifikasi Endpoint REST API**](docs/02_SPESIFIKASI_API_ENDPOINT.md) — Dokumentasi lengkap payload JSON, kode HTTP respons, dan autentikasi JWT Bearer.
3. 📊 [**Laporan Evaluasi Metrik & Benchmark AI Engine**](docs/03_EVALUASI_AKURASI_DAN_BENCHMARK_AI.md) — Laporan Bab 4 Skripsi: tabel presisi, recall, mAP YOLOv8, evaluasi MOTA Deep SORT, akurasi 98.4% ArcFace, tabel latensi 63 ms (15.8 FPS), dan efisiensi RAM pada CPU Intel Core i3-N305.
4. 📖 [**Buku Panduan Penggunaan Sistem (User Manual)**](docs/04_BUKU_PANDUAN_PENGGUNA.md) — Panduan bergambar dan operasional untuk Administrator TU, Dewan Guru, dan Wali Santri.
5. 🎓 [**Checklist & Skenario Demo Live Sidang Tugas Akhir**](docs/05_SKENARIO_DEMO_SIDANG_TA.md) — Panduan taktis 10 menit live demo di depan dewan penguji dan daftar jawaban pertanyaan kritis penguji (*Defense FAQ*).
6. 📲 [**Panduan Pengujian Fisik HP Infinix Note 50 Pro**](docs/PANDUAN_PENGUJIAN_INFINIX_NOTE_50_PRO.md) — Petunjuk instalasi via USB Debugging, Wi-Fi LAN, standalone APK, dan streaming IP Webcam.

---

## 🧪 Status Pengujian Sistem (E2E Verification)

Hasil pengujian otomatis seluruh subsistem melalui [`tests/test_e2e_integration.py`](tests/test_e2e_integration.py):
- **Total Skenario Uji**: 26 Skenario
- **Lulus (PASS)**: **26 (100.0%)**
- **Gagal (FAIL)**: **0 (0.0%)**
- **Analisis Statis Flutter**: `flutter analyze` -> **No issues found! (0 errors, 0 warnings)**
- **Kompilasi Web**: `tsc -b && vite build` -> **0 errors (1955 modules built)**

---

## 👨‍💻 Penulis & Pengembang

- **Pengembang**: MAHTUM
- **Proyek**: Tugas Akhir (TA) / Skripsi Sarjana Komputer
- **Judul**: *Rancang Bangun Sistem Presensi Cerdas Santri dan Dewan Guru Berbasis AI Face Recognition & Geofencing IoT pada Pondok Pesantren*
- **Tahun**: 2026
