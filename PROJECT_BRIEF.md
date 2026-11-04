# PROJECT_BRIEF.md — Pesantren AI System
# Dokumen Ringkasan Proyek Lengkap & Spesifikasi Final Tugas Akhir (TA)

---

## 1. Tujuan Proyek

Membangun **Sistem Presensi Santri Otomatis Berbasis Kamera Menggunakan YOLOv8, Deep SORT, dan ArcFace** yang terintegrasi secara End-to-End dengan Web Dashboard (React + TypeScript) dan Mobile App (Flutter).

Sistem presensi santri beroperasi secara **pasif dan otomatis**: santri tidak perlu membawa smartphone atau melakukan fingerprint scan. Saat santri melewati kamera (IP Camera HP DroidCam, Webcam, atau CCTV RTSP), sistem AI secara simultan mendeteksi, melacak, dan mengenali wajah santri, lalu mencatat kehadiran ke database PostgreSQL serta mengirimkan notifikasi ke wali santri secara real-time.

---

## 2. Arsitektur 4 Peran Pengguna (RBAC Ketat)

Sistem menerapkan 4 label tab peran seragam di Web Dashboard dan Mobile App:

| Peran | Format Login Fleksibel | Hak Akses Utama | Batasan Ketat |
|-------|------------------------|-----------------|---------------|
| **Admin** | Email atau Username | Full CRUD seluruh master data (Santri, Guru, Wali, Kelas, Mapel, Jadwal, Kamera), pendaftaran biometrik ArcFace (Face Enrollment), koreksi absensi manual dengan Audit Log, persetujuan perizinan, dan Asisten AI (Full Access). | Tidak memiliki tombol absen mandiri. |
| **Dewan Guru** | Email, Nomor HP, atau NIP | Tombol bulat tengah menyala **ABSEN** berikon Kamera/Scan untuk presensi mengajar (Foto + Geofencing GPS) atau surat izin, rekap kehadiran bulanan pribadi, jadwal mengajar, presensi kelas yang diampu, catatan prestasi santri, dan Asisten AI KBM. | DILARANG keras menambah, mengedit, atau menghapus master data Santri atau Guru. |
| **Santri** | Username atau ID Santri (NIS) | Status kehadiran hari ini (jam masuk/pulang terekam AI), rekap absensi bulanan pribadi, data teman sekelas, data dewan guru & mapel, jadwal KBM kelas, surat izin keluar/sakit, dan Asisten AI pribadi. | Tidak absen lewat HP (otomatis via AI) & TIDAK memiliki akses ke kamera CCTV. |
| **Wali Santri** | Nomor HP atau Email | Monitoring kehadiran putra/putri real-time, rekap kehadiran bulanan anak, jadwal KBM anak, surat izin sakit/pulang, notifikasi instan ketidakhadiran/kepulangan anak, dan Asisten AI anak. | Terkunci hanya untuk anak kandungnya sendiri (tidak dapat melihat data santri lain) & tanpa akses CCTV. |

---

## 3. Penghapusan Total Fitur Kamar & Keuangan SPP

1. **Pondok Bebas Biaya (100% GRATIS):** Seluruh fitur terkait SPP, kas, tagihan, gaji asatidz, pinjaman, dan tabungan telah dihapus total dari backend, database, web dashboard, dan mobile app.
2. **Pengelompokan Santri Murni Berbasis KELAS:** Pengelompokan santri hanya menggunakan rombel kelas (VII-A, VII-B, VIII-A, dst.). Fitur kamar/asrama telah dihilangkan sepenuhnya.

---

## 4. Pipeline AI Computer Vision (YOLOv8 + Deep SORT + ArcFace)

1. **Sumber Video Modular:** Mendukung Kamera HP (DroidCam via Wi-Fi/LAN HTTP/MJPEG/RTSP), Webcam Laptop (index 0), IP CCTV Fisik (RTSP H.264), dan Video File Lokal (.mp4 dengan auto-looping).
2. **Tahap 1 — YOLOv8 Human Detection:** Mendeteksi objek manusia dengan bounding box dan confidence score (ambang batas confidence: 0.50).
3. **Tahap 2 — Deep SORT Multi-Object Tracking:** Melacak manusia antar-frame dan memberikan Track ID sementara yang stabil.
4. **Tahap 3 — ArcFace Face Recognition:** Deteksi wajah, quality validation, ekstraksi vektor 512-D float32 ternormalisasi L2, dan Cosine Similarity matching dengan database `face_embedding`.
5. **Tahap 4 — Attendance Rule Engine:**
   - Ambang batas kemiripan wajah: 0.55.
   - Wajah tidak dikenal (similarity < 0.55) ditolak dan dicatat ke `recognition_events` (is_matched=false). Tidak pernah membuat absensi santri.
   - Wajah cocok (similarity >= 0.55) divalidasi dengan aturan jam masuk/pulang, anti-duplikasi (cooldown checkout 15 menit), dicatat ke `absensi_santri`, dan push notifikasi ke Wali Santri.

---

## 5. Modul Pengujian & Evaluasi Tugas Akhir

Sistem menyediakan modul dan endpoint evaluasi performa komprehensif (`/api/v1/evaluasi/performa` & `/api/v1/evaluasi/benchmark`):
- **Accuracy, Precision, Recall, F1-Score**
- **FAR (False Acceptance Rate) & FRR (False Rejection Rate)**
- **FPS Real-time & Latency Breakdown per Tahapan (YOLO, Deep SORT, ArcFace, Matching)**
- **Confusion Matrix 2x2 (TP, FP, FN, TN)**
- **Tracking ID Switches & IDF1 Score**
- **Fitur Ekspor Laporan Pengujian TA (.CSV)**

---

## 6. Struktur Database PostgreSQL (15+ Tabel)

1. `roles`: Role pengguna sistem (admin, guru, santri, wali_santri)
2. `users`: Akun otentikasi login multi-kriteria dengan JWT
3. `guru`: Biodata pengajar dan NIP
4. `santri`: Biodata santri, NIS, dan relasi kelas
5. `wali`: Biodata wali santri dan nomor telepon
6. `wali_santri`: Tabel relasi relasi orang tua dan anak
7. `kelas`: Rombel kelas (tanpa kamar)
8. `mata_pelajaran`: Kurikulum dan silabus mata pelajaran
9. `jadwal`: Jadwal KBM per kelas, mapel, guru, dan hari
10. `kamera_cctv`: Konfigurasi stream kamera (RTSP/HTTP/Webcam/File)
11. `face_embedding`: Vektor biometrik wajah 512-D ArcFace santri
12. `absensi_santri`: Riwayat presensi santri hasil deteksi kamera AI
13. `absensi_guru`: Riwayat presensi mengajar guru (Foto + GPS Geofencing)
14. `notifikasi`: Pesan notifikasi ke wali santri dan asatidz
15. `audit_log`: Catatan audit trail operasional dan koreksi presensi
16. `recognition_events`: Telemetri lengkap inferensi AI dan deteksi orang asing
17. `perizinan`: Pengajuan izin santri & perizinan asatidz
18. `prestasi_santri`: Catatan prestasi dan poin kedisiplinan santri
