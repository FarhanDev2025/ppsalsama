# AGENTS.md — Pesantren AI System
# Dokumen Blueprint Permanen: Aturan Arsitektur AI Agent & Spesifikasi Tugas Akhir

---

## 1. Identitas Proyek & Fokus Inti Tugas Akhir

- **Nama Proyek:** Pesantren-AI-System (Sistem Informasi Pesantren Terintegrasi Berbasis Artificial Intelligence)
- **Fokus Utama:** Sistem Presensi Santri Otomatis Berbasis Kamera Menggunakan **YOLOv8**, **Deep SORT**, dan **ArcFace**
- **Sifat Pondok:** **100% GRATIS (Tanpa SPP / Keuangan / Gaji / Pinjaman)** dan Pengelompokan Santri **HANYA BERDASARKAN KELAS (Tanpa Kamar / Asrama)**
- **Jenis:** Tugas Akhir (Skripsi)
- **Bahasa Antarmuka:** Bahasa Indonesia
- **Tema Visual:** Hijau Zamrud Mewah (`#072A1A` - `#0B3B24`) dengan Aksen Emas (`#D4AF37`, `#FDE68A`) dan Animasi Garis Cahaya Emas Mengalir (Animated Flowing Gold Glow).

---

## 2. Pipeline AI Presensi Santri Otomatis (HARGA MATI — End-to-End)

Pipeline AI berjalan dari ujung ke ujung melalui 4 tahapan berurutan:

```
[Sumber Video Modular]
  ├── Kamera HP Android via Wi-Fi/LAN (HTTP / MJPEG / RTSP DroidCam)
  ├── Webcam Laptop Terintegrasi (Device Index 0)
  ├── CCTV Fisik Pesantren (RTSP H.264 Stream)
  └── File Video Lokal Pengujian Offline (.mp4 dengan auto-looping)
        │
        ▼
[Tahap 1: YOLOv8 Human Detection]
  ├── Model: YOLOv8 Nano (yolov8n.pt / ONNX Runtime CPU)
  ├── Bounding box manusia & confidence score
  └── Threshold Deteksi: 0.50 (Independen & terpisah dari threshold wajah)
        │
        ▼
[Tahap 2: Deep SORT Multi-Object Tracking]
  ├── Pelacakan konsisten antar-frame
  ├── Pemberian Track ID sementara (Track ID bukan identitas permanen santri)
  └── Optimalisasi: inferensi pengenalan wajah hanya dieksekusi saat Track ID baru atau belum match
        │
        ▼
[Tahap 3: ArcFace Biometrics & Feature Extraction]
  ├── Face Detection + Face Alignment + Image Quality Validation
  ├── Ekstraksi vektor embedding 512-D float32 ternormalisasi L2
  └── Cosine Similarity Matching terhadap database face_embedding di PostgreSQL
        │
        ▼
[Tahap 4: Attendance Rule Engine & Notification]
  ├── Similarity Threshold: 0.55
  ├── JIKA Kemiripan < 0.55 (Unknown Face):
  │     └── TOLAK! JANGAN PERNAH catat presensi santri. Simpan sebagai recognition_events (is_matched=false).
  └── JIKA Kemiripan >= 0.55 (Santri Cocok):
        ├── Validasi aturan jam masuk / jam pulang
        ├── Pencegahan presensi ganda (cooldown checkout minimal 15 menit / 900 detik)
        ├── Simpan ke tabel absensi_santri & recognition_events di PostgreSQL
        ├── Push realtime update ke Web Dashboard & Mobile App
        └── Kirim notifikasi instan ke Wali Santri terkait (tanpa duplikasi spam)
```

---

## 3. Modul Evaluasi Pengujian Tugas Akhir (TA Evaluation Suite)

Sistem wajib menyediakan endpoint backend (`/api/v1/evaluasi/performa`, `/api/v1/evaluasi/benchmark`) dan UI rekap metrik aktual:
1. **Akurasi Klasifikasi:** Accuracy (%), Precision (%), Recall (%), F1-Score (%)
2. **Biometric Security Rates:** 
   - FAR (False Acceptance Rate) — Target: < 1.0%
   - FRR (False Rejection Rate) — Target: < 3.0%
3. **Throughput & Speed:** Real-time FPS (Target: 10-15 FPS pada CPU Intel i3-N305 Skip-Frame 1:2)
4. **Distribusi Latensi (Inference Latency Breakdown):**
   - YOLOv8 Human Detection (ms)
   - Deep SORT Tracking (ms)
   - ArcFace 512-D Embedding Extraction (ms)
   - Cosine Matching & Rule Engine (ms)
   - Total Pipeline Execution Latency (ms)
5. **Confusion Matrix:** True Positive (TP), False Positive (FP), False Negative (FN), True Negative (TN)
6. **Multi-Object Tracking Stability:** Tracking ID Switches, IDF1 Score (%), MOTA (%), Track Fragmentations
7. **Fitur Ekspor:** Tombol download laporan pengujian Tugas Akhir berformat `.CSV`.

---

## 4. Sistem Login Multi-Kriteria, Logout, & 4 Role (RBAC Ketat)

### 4 Label Peran Seragam di Web & Mobile:
1. **Admin** (cukup tulis "Admin" tanpa kata pondok)
2. **Dewan Guru**
3. **Santri**
4. **Wali Santri**

### Kredensial Fleksibel per Peran:
- **Admin:** Email atau Username
- **Dewan Guru:** Email, Nomor HP, atau NIP
- **Santri:** Username atau ID Santri (NIS)
- **Wali Santri:** Nomor HP atau Email

### Routing & Logout:
- Jika belum ada token JWT valid, tampilkan `LoginPage`.
- Setelah login berhasil, arahkan ke dashboard yang sesuai perannya (Admin ke Admin, Guru ke Guru, Santri ke Santri, Wali ke Wali).
- Tombol Logout berwarna jelas di pojok kanan atas Header Beranda dan di Pengaturan Akun, membersihkan seluruh token/sesi dan kembali ke LoginPage.

---

## 5. Penghapusan Total Fitur Kamar & Keuangan / SPP

- **Pondok Pesantren ini 100% GRATIS**: Dilarang membuat tabel, endpoint, form, menu, atribut, atau dummy untuk SPP, Biaya Pendidikan, Gaji Asatidz, Pinjaman, dan Tabungan.
- **Pengelompokan Santri Murni KELAS**: Dilarang membuat menu, atribut, atau form Kamar/Asrama. Seluruh pengelompokan menggunakan Rombel Kelas (VII, VIII, IX, X, XI, XII).

---

## 6. Spesifikasi Tampilan & Hak Akses per Peran (Web & Mobile Setara 100%)

### 1. AKUN ADMIN (`role: admin`)
- **Kartu Statistik Atas Interaktif:** Santri Hadir, Guru Hadir, Kamera AI Online, dan lingkaran Rekap Absensi Global Bulan Ini (Hadir, Izin, Alfa/Sakit, dan badge Izin Pending). Saat diklik (onTap/onClick), membuka modal detail lengkap nama, jam terekam, status kamera, serta tombol **Setujui (Approve)** dan **Tolak (Reject)** izin santri.
- **Bottom Navigation Bar Admin Mobile:** Tab Beranda, Kamera AI, Santri, Approval, Audit Log.
- **Grid Menu Tengah Admin:** Tanpa menu ganda (menu "Pantau Kamera AI" dihapus dari grid tengah).
- **CRUD Penuh:** Santri, Dewan Guru, Wali Santri, Kelas, Mapel, Jadwal, Kamera, Face Enrollment, Koreksi Presensi dengan Audit Trail, Laporan, Asisten AI (Full Access). Admin tidak memiliki tombol absen pribadi.

### 2. AKUN DEWAN GURU (`role: guru`)
- **Tombol Tengah ABSEN Berikon Kamera/Scan:** Tombol bulat besar menyala bertuliskan ABSEN dengan ikon Kamera (`Icons.camera_alt_rounded`), membuka dialog Presensi Foto + Geofencing GPS atau Surat Izin.
- **Kartu Atas Guru:** Jam Masuk, Total Jam Mengajar, Jam Pulang, dan lingkaran rekap kehadiran guru sendiri sebulan.
- **Menu Guru:** Jadwal Mengajar, Kelas Terkait & Presensi Kelas yang Diampu, Data Dewan Guru & Mapel (Read-Only), Input Catatan Prestasi/Poin Santri, Perizinan Guru, Rekap KBM, Asisten AI (terkunci pada kelas & jadwalnya).
- **Batasan Mutlak Guru:** DILARANG KERAS memiliki fitur tambah/edit/hapus master data Santri atau Guru.

### 3. AKUN SANTRI (`role: santri`)
- **Tanpa Tombol Absen & Tanpa Akses CCTV:** Santri tidak absen via HP karena otomatis diabsen Kamera AI. Tombol tengah ABSEN dan menu CCTV disembunyikan total.
- **Kartu Atas Santri:** Status kehadiran hari ini (Jam Masuk & Pulang terekam AI) dan lingkaran Rekap Absensi Bulan Ini khusus miliknya (angka pasti hari Hadir, Izin, Sakit/Alfa dengan drill-down).
- **Menu Santri:** Teman Sekelas & Data Rombel, Dewan Guru & Mapel, Jadwal Pelajaran, Form Pengajuan Izin Keluar/Sakit, Rekap Presensi Pribadi, Prestasi Santri, Asisten AI (terkunci hanya untuk data santri itu sendiri).

### 4. AKUN WALI SANTRI (`role: wali_santri`)
- **Tanpa Tombol Absen & Privasi Ketat:** Sembunyikan CCTV dan data santri umum (hanya boleh melihat data anak kandungnya sendiri).
- **Menu Wali:** Profil & status kehadiran real-time anak (jam masuk & keluar hasil deteksi AI), rekap bulanan anak, jadwal KBM anak, pengajuan izin anak, notifikasi kepulangan, Asisten AI terkunci khusus anaknya.

---

## 7. Standar UI/UX, Navigasi, Kalender, & Anti-Overflow

1. **Tombol Kembali (Back Button) Wajib:** Seluruh sub-halaman di semua role wajib memiliki AppBar dengan tombol kembali (`Icons.arrow_back` / `Icons.close`) yang memanggil `Navigator.pop()`.
2. **Pengaturan Profil Akun (Web & Mobile):** Dibuka dari foto avatar di header. Memungkinkan upload foto profil dari kamera/galeri, ganti Nama, Email, Nomor HP, dan Ganti Kata Sandi. **Kolom Username / ID / NIS / NIP WAJIB READ-ONLY (TERKUNCI).**
3. **Jam Digital & Kalender Hijriah:** Di bawah Jam Digital real-time, tampilkan Tanggal Masehi berdampingan dengan Tanggal Hijriah secara akurat.
4. **Bebas 100% dari Flutter RenderFlex Overflow:** Semua teks dibungkus `Expanded`, `Flexible`, atau `FittedBox` dengan `TextOverflow.ellipsis`. Halaman menggunakan `SingleChildScrollView`, dan Grid Menu menggunakan `mainAxisExtent: 104` yang lega.

---

## 8. Alur Registrasi Akun, Persetujuan Admin (Approval), & Lupa Password OTP

### 1. Alur Registrasi Pendaftar Baru (Tanpa OTP):
- Form Pendaftaran (Web & Mobile) memuat: **Nama Lengkap**, **Tanggal Lahir**, **Peran** (Guru/Wali/Santri), **Email** (Wajib), **Nomor HP** (Wajib), **Nomor HP Wali** (Opsional / Nullable), **ID/NIS/NIP**, dan **Kata Sandi**.
- Akun disimpan dengan status `is_approved = FALSE` dan `status = PENDING`.
- **DILARANG MENGIRIM OTP** pada tahap registrasi ini.
- Tampilkan notifikasi mutlak: *"Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok."*
- Pendaftar **MUTLAK TIDAK BISA LOGIN** sebelum disetujui. Percobaan login sebelum disetujui akan mengembalikan error 403 Forbidden dengan pesan: *"Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok."*

### 2. Antrean Persetujuan Akun Khusus Admin (Approval Queue):
- Admin memiliki menu khusus Persetujuan Akun di Web (`/users` tab Approval) dan Mobile (`AdminApprovalPage`).
- Menampilkan rincian pendaftar lengkap (Nama, Peran, Email, No HP, No HP Wali jika ada, ID/NIS/NIP, Tanggal Lahir).
- Tombol **Setujui (Approve)** mengubah status menjadi `active` dan `is_approved = TRUE`, serta otomatis membuat profil Guru/Santri.
- Tombol **Tolak (Reject)** mengubah status menjadi `rejected` dan `is_approved = FALSE`.

### 3. Alur Lupa Password dengan Verifikasi OTP via Gmail (5 Menit):
- Tombol/link "Lupa Password?" tersedia di layar Login Web & Mobile.
- Pengguna memasukkan Email -> Backend membuat kode OTP 6-digit numerik dengan batas waktu (`expired_at`) 5 menit dan mengirimkannya melalui Gmail SMTP (`SMTP_EMAIL` & `SMTP_PASSWORD` di `.env`).
- Pengguna memasukkan OTP di layar verifikasi step intermediate.
- Jika OTP valid dan belum kedaluwarsa, layar formulir kata sandi baru dibuka.
- Setelah berhasil disimpan, pengguna dapat langsung login menggunakan password baru.

