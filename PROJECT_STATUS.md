# PROJECT_STATUS.md — Pesantren AI System
# Dokumen Tracking Status Progres & Sertifikasi Kesiapan Sidang Tugas Akhir (TA)

---

## Status Proyek Terkini

| Parameter | Keterangan |
|-----------|------------|
| **Status Keseluruhan** | **100% OPERASIONAL & BERSIH: PRESENSI AI REAL-TIME PESANTREN** |
| **Arsitektur Utama** | **Sistem Presensi Santri Otomatis Berbasis YOLOv8 + Deep SORT + ArcFace (512-D) End-to-End** |
| **Pemisahan Peran (RBAC)** | **4 Role Seragam: Admin, Dewan Guru, Santri, Wali Santri (Web & Mobile Setara 100%)** |
| **Prinsip Pesantren** | **100% GRATIS (Tanpa SPP / Keuangan) & Murni Berbasis KELAS (Tanpa Kamar/Asrama)** |
| **Sinkronisasi Data** | **100% Terintegrasi PostgreSQL (Database Riil, Bebas Mock/Dummy Data)** |
| **Tanggal Pembaruan** | **23 Oktober 2026** |

---

## Ringkasan Eksekusi Selesai per Komponen

### 1. Backend (`backend/`)
- [x] **Model & Database Migration**: Dihapus model `KeuanganSPP`, ditambahkan model `RecognitionEvent` (`recognition_events`) dengan `track_id`, `confidence_score`, `similarity_score`, `is_matched`, `event_type`, dan `lokasi_kamera`.
- [x] **Presensi Santri Pipeline**: Deteksi kemiripan < 0.55 ditolak sebagai unknown person (tidak membuat absensi santri) dan disimpan di `recognition_events`. Jika cocok, divalidasi aturan jam masuk/pulang, dicegah duplikasi (cooldown checkout 15 menit), dicatat di `absensi_santri`, dan push notifikasi ke wali santri.
- [x] **Kamera Stream Modular**: Backend tester mendukung index webcam lokal (`0`), stream network HTTP/MJPEG DroidCam, RTSP H.264 CCTV, dan file video lokal.
- [x] **Otentikasi Multi-Kriteria & Profil**: Support login fleksibel 4 role (Admin: Email/Username; Guru: Email/No HP/NIP; Santri: Username/NIS; Wali: No HP/Email), profile update, upload foto profil multipart `/auth/me/photo`, dan proteksi read-only pada ID/NIS/NIP.

### 2. AI Engine (`ai-engine/`)
- [x] **Modular Stream Reader (`camera/stream_reader.py`)**: Sanitasi integer index webcam `0`, auto-looping playback video file lokal pengujian offline (`CAP_PROP_POS_FRAMES = 0`), RTSP CCTV, dan HTTP DroidCam.
- [x] **Pipeline 4 Tahap (`main_pipeline.py`)**:
  - Tahap 1: YOLOv8 Human Detection (confidence threshold: 0.50)
  - Tahap 2: Deep SORT Multi-Object Tracking (temporary Track ID)
  - Tahap 3: ArcFace Biometrics 512-D L2 Normalized Feature Vector Extraction
  - Tahap 4: Attendance Rule Engine & Unknown Face Rejection (`process_unrecognized`)
- [x] **Microservice API (`server.py`)**: FastAPI microservice pada port 8001 untuk `/api/generate-embedding` dan `/api/test-camera`.

### 3. Web Dashboard (`web-dashboard/`)
- [x] **Antrean Approval Akun Terpusat (`src/pages/ApprovalAkunPage.tsx`)**: Mengambil antrean pendaftaran user baru (seperti Moh. Farhan) langsung dari PostgreSQL riil, sinkron 100% dengan pendaftaran via HP Mobile. Bebas mock data.
- [x] **Kartu Statistik Interaktif Admin (`src/pages/DashboardHome.tsx` & `src/components/dashboard/DrillDownStatsModal.tsx`)**: Stat cards Santri Hadir, Guru Hadir, Kamera Online, dan lingkaran Rekap Absensi Global Bulan Ini dengan badge Izin Pending dapat diklik (onTap/onClick) untuk membuka modal daftar detail dengan tombol **Setujui (Approve)** dan **Tolak (Reject)** izin santri.
- [x] **Halaman Login Multi-Kriteria (`src/pages/LoginPage.tsx`)**: 4 tab seragam (Admin, Dewan Guru, Santri, Wali Santri) dengan label input kredensial fleksibel.
- [x] **Header Kalender Hijriah & Profil (`src/components/layout/Header.tsx`)**: Jam digital real-time berdampingan dengan Tanggal Masehi dan Tanggal Hijriah dinamis, avatar pembuka AccountSettingsModal dengan NIS/NIP terkunci, dan tombol Logout.
- [x] **Pembersihan Fitur Kamar & SPP**: Dinonaktifkan total dari seluruh menu, sidebar, dan routing.

### 4. Mobile App (`mobile-app/`)
- [x] **Bottom Navigation Bar Guru**: Tombol tengah bulat besar menyala bertuliskan ABSEN dengan ikon Kamera (`Icons.camera_alt_rounded`), membuka dialog presensi foto + GPS geofencing.
- [x] **Pembersihan Grid Menu Admin**: Dihilangkan kotak menu "Pantau Kamera AI" dari grid tengah karena sudah ada di bottom nav bar tab Kamera AI.
- [x] **Refactoring Kelas Murni**: `KelasCrudPage` (`lib/presentation/crud/kelas_crud_page.dart`) 100% bebas dari kamar/asrama, dengan backward-compatible alias `KelasKamarCrudPage = KelasCrudPage`.
- [x] **Penghapusan Total Kamar & Keuangan**: `kamar` dihapus dari `SantriChildModel`, `presensi_repository.dart`, `presensi_provider.dart`, dan `beranda_wali_page.dart`. File `keuangan_spp_page.dart` dinonaktifkan.
- [x] **Hak Akses & Batasan Guru**: Menu guru difokuskan pada Jadwal Mengajar, Presensi Kelas Diampu, Dewan Guru & Mapel (Read-Only), Input Catatan Prestasi, Perizinan Guru, dan Asisten AI KBM. Guru DILARANG keras menambah/mengedit master data santri/guru.
- [x] **Tombol Kembali di Semua Sub-Menu**: Seluruh sub-halaman (Santri & Kelas, Guru & Mapel, Jadwal, Laporan, Perizinan, Prestasi, Asisten AI) memiliki AppBar dengan tombol kembali (`Icons.arrow_back` / `Icons.close`) yang memanggil `Navigator.pop()`.
- [x] **Bebas 100% Flutter RenderFlex Overflow**: Seluruh teks dinamis dibungkus `Expanded`, `Flexible`, atau `FittedBox` dengan `overflow: TextOverflow.ellipsis`, `SingleChildScrollView` pada seluruh halaman, dan `mainAxisExtent: 104` yang lega pada Grid Menu.

---

## 5. Pembersihan Data (Clean Slate) & Sinkronisasi Jaringan HP Fisik

- [x] **Clean Slate Database PostgreSQL**:
  - Seluruh data dummy/seeder operasional dinonaktifkan secara permanen (`seed_operational_demo_data()` di-bypass).
  - Skrip reset khusus `backend/scripts/reset_db_clean_slate.py` mengeksekusi `TRUNCATE TABLE ... RESTART IDENTITY CASCADE` pada 15 tabel operasional (`santri`, `guru`, `wali`, `mata_pelajaran`, `kelas`, `jadwal`, `absensi_santri`, `absensi_guru`, `kamera_cctv`, `face_embedding`, `recognition_events`, `perizinan`, `prestasi_poin`, `keuangan_spp`, `audit_log`, `notifikasi`).
  - HANYA 1 AKUN ADMIN UTAMA yang disisakan:
    - **Username**: `admin`
    - **Email**: `admin@pesantren.id`
    - **Password**: `password123`
    - **Role**: `admin` (ID: 1)
  - Banner login dan IP jaringan dicetak otomatis secara mencolok di terminal saat backend FastAPI startup.
- [x] **Konfigurasi Jaringan Terpusat (Laptop & HP Infinix)**:
  - Mobile App Flutter (`mobile-app/`) dikonfigurasi TIDAK lagi menggunakan `localhost` atau `127.0.0.1`.
  - Default IP API otomatis mengarah ke IP Wi-Fi lokal laptop: `http://10.110.22.57:8000/api/v1`.
  - Disediakan `ServerConfigDialog` interaktif di halaman Login (ikon Wi-Fi di kanan atas) dan Pengaturan Akun dengan tombol **Tes Koneksi API** dan simpan IP dinamis ke `flutter_secure_storage`.
  - FastAPI CORS Middleware diperluas dengan regex `10.*.*.*`, `192.168.*.*`, `172.*.*.*`, serta origin laptop Wi-Fi sehingga tidak ada request yang terblokir CORS.
  - CRUD Santri 100% terpusat: Input dari Mobile langsung tersimpan ke PostgreSQL backend dan langsung tampil di Web Dashboard saat di-refresh (dan sebaliknya).
- [x] **Kesiapan Pendaftaran Wajah Sendiri (Face Enrollment Testing)**:
  - Pipeline endpoint `/api/v1/face-enrollment/{santri_id}/upload` telah divalidasi end-to-end.
  - Mendukung input foto dari Kamera langsung atau Galeri di HP Android.
  - Ekstraksi ArcFace 512-d L2-normalized float32 vector otomatis disimpan ke tabel `face_embedding`, status `santri.face_registered` otomatis menjadi `True`, dan foto profil santri otomatis disinkronkan ke avatar profil.

---

## 6. Revisi Alur Autentikasi, Approval Admin & Lupa Password OTP (23 Oktober 2026)

- [x] **Database Reset & Sinkronisasi IP Jaringan (Selesai & Terverifikasi)**:
  - Database telah di-truncate bersih menyisakan HANYA 1 Akun Admin Utama:
    - **Username**: `admin`
    - **Email**: `admin@pesantren.id`
    - **Password**: `password123`
    - **Status**: `active`
    - **is_approved**: `TRUE`
  - Konfigurasi IP Wi-Fi lokal: `http://10.110.22.57:8000/api/v1` telah disinkronkan di:
    - Web Dashboard (`web-dashboard/.env` -> `VITE_API_BASE_URL`)
    - Mobile App Flutter (`mobile-app/lib/core/constants/app_constants.dart` -> `defaultHost = '10.110.22.57'`)
  - Server IP Config Dialog tersedia di layar login mobile & web untuk fleksibilitas ganti IP secara instan tanpa recompile.

- [x] **Alur Registrasi Baru dengan Persetujuan Admin (Tanpa OTP)**:
  - Form Pendaftaran Lengkap di Web & Mobile:
    - **Nama Lengkap** (Wajib)
    - **Tanggal Lahir** (Wajib - DatePicker)
    - **Peran**: Guru, Wali Santri, Santri
    - **Email** (Wajib)
    - **Nomor HP** (Wajib)
    - **Nomor HP Wali** (Opsional / Nullable - didukung skema DB)
    - **ID / NIS / NIP** (Wajib)
    - **Kata Sandi** (Wajib)
  - Status Akun Baru: `is_approved = FALSE`, `status = pending`. TANPA OTP di tahap registrasi.
  - Notifikasi Akun Baru: *"Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok."*
  - Proteksi Login: Pengguna baru mutlak DITOLAK login (HTTP 403) dengan pesan pemberitahuan menunggu persetujuan admin jika statusnya belum `is_approved = TRUE`.
  - Menu Antrean Approval Admin Khusus:
    - Web Dashboard: Tab "Persetujuan Akun" di halaman Manajemen Pengguna (`/users`) menampilkan kartu pendaftar, detail identitas, dan tombol **Setujui** & **Tolak**.
    - Mobile App: Halaman `AdminApprovalPage` khusus Admin menampilkan kartu antrean persetujuan dengan aksi Setujui & Tolak.
    - Saat disetujui: Otomatis memicu inisialisasi profil master (Guru/Santri).

- [x] **Fitur Lupa Password dengan Verifikasi OTP via Gmail (5 Menit)**:
  - Tersedia tombol "Lupa Password?" di halaman login Web & Mobile.
  - Alur 3-Step UI/UX:
    1. Pengguna memasukkan Email terdaftar -> Backend membuat OTP 6-digit numerik dengan masa aktif 5 menit (`expired_at`) dan mengirimkannya via Gmail SMTP TLS (`send_otp_email` dengan ASCII console banner).
    2. Pengguna memasukkan OTP di layar verifikasi intermediate.
    3. Jika valid, form kata sandi baru dibuka -> Pengguna memasukkan password baru -> Berhasil diperbarui dan dapat login.
  - Proteksi: Validasi OTP salah/kedaluwarsa ditolak, password lama langsung tidak dapat digunakan lagi.

