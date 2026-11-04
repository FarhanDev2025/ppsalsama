# Buku Panduan Penggunaan Sistem (User Manual)
**Pesantren AI System — Panduan Operasional Web Dashboard & Mobile App**

Dokumen ini memuat panduan langkah-demi-langkah pengoperasian sistem bagi 3 kelompok pengguna utama: **Administrator / Pengelola TU**, **Dewan Asatidz / Guru**, dan **Wali Santri**.

---

## BAGIAN 1: PANDUAN PENGGUNA ADMINISTRATOR (TATA USAHA)

Administrator memiliki kendali penuh atas manajemen data master, verifikasi biometrik wajah santri, konfigurasi kamera CCTV, serta verifikasi akun pengguna baru.

### 1.1. Masuk ke Sistem (Login)
1. Buka peramban (browser) dan akses alamat: `http://localhost:5173`
2. Masukkan kredensial administrator:
   - **Username**: `admin`
   - **Password**: `password123`
3. Klik tombol **Masuk ke Sistem**. Anda akan diarahkan ke halaman **Executive Dashboard**.

### 1.2. Pendaftaran Biometrik Wajah Santri (Face Enrollment)
Fitur ini digunakan saat santri baru masuk pondok untuk merekam sampel wajah ke galeri AI:
1. Pada menu navigasi sebelah kiri, pilih menu **Pendaftaran Wajah (Face Enrollment)**.
2. Pilih nama santri dari daftar dropdown (misal: *Muhammad Fatih Robbani*).
3. Nyalakan webcam laptop atau sambungkan stream kamera:
   - Ambil **Foto Pose 1 (Frontal/Lurus Menghadap Kamera)**.
   - Ambil **Foto Pose 2 (Menoleh Sedikit ke Kiri ~15°)**.
   - Ambil **Foto Pose 3 (Menoleh Sedikit ke Kanan ~15°)**.
4. Sistem otomatis memvalidasi kualitas gambar (kecerahan, ketajaman, dan deteksi wajah tunggal).
5. Klik **Simpan Biometrik Wajah**. Vektor embedding 512-dimensi akan tersimpan secara terenkripsi ke database PostgreSQL.

### 1.3. Memverifikasi Pendaftaran Akun Pengguna Baru (Quick Approval)
Saat ada Guru atau Wali Santri yang mendaftar secara mandiri melalui aplikasi HP:
1. **Melalui Web Dashboard**:
   - Buka menu **Manajemen Pengguna**.
   - Buka tab **Antrean Verifikasi Pending**.
   - Periksa nama, peran, dan kontak pemohon.
   - Klik tombol hijau **Setujui Akun** untuk mengaktifkan, atau tombol merah **Tolak**.
2. **Melalui HP Admin (Mobile App)**:
   - Login ke aplikasi Flutter dengan akun Admin.
   - Pada kartu **Quick Approval**, lihat angka antrean pending.
   - Ketuk kartu tersebut -> tinjau data -> klik **Setujui Akun** secara instan langsung dari HP.

### 1.4. Monitoring Kamera CCTV & Uji Koneksi Cepat (Probe)
1. Buka menu **Manajemen Kamera** (di Web atau Mobile).
2. Lihat daftar titik pantau (misal: *Kamera 01 — Gerbang Utama*).
3. Klik tombol **Uji Koneksi Cepat**.
4. Sistem akan melakukan probe video stream RTSP tanpa freeze (*non-blocking*) dan menampilkan status latensi, resolusi frame, serta FPS throughput.

### 1.5. Mengirim Broadcast Pengumuman Pesantren
1. Di Web Dashboard, buka menu **Pusat Notifikasi** -> klik tombol **Kirim Broadcast**.
   *(Atau di Mobile Admin Dashboard, ketuk tombol cepat **Broadcast Pesan**)*.
2. Tentukan target audiens:
   - **Semua Pengguna**: Seluruh civitas pondok.
   - **Wali Santri**: Orang tua seluruh santri atau per kelas.
   - **Dewan Asatidz**: Seluruh ustadz/pengajar.
3. Tuliskan Judul dan Isi Pesan Pengumuman.
4. Klik **Kirim Sekarang**. Notifikasi akan langsung muncul di panel HP wali dan guru.

---

## BAGIAN 2: PANDUAN PENGGUNA DEWAN ASATIDZ (GURU)

Dewan Asatidz menggunakan aplikasi **Mobile App** untuk presensi kehadiran mengajar berbasis GPS Geofencing, memantau jadwal mengajar, dan mengoreksi kehadiran santri di kelas.

### 2.1. Masuk ke Aplikasi Mobile Guru
1. Buka aplikasi **Pesantren AI** di smartphone Android.
2. Masukkan akun guru:
   - **Username**: `ustadz.ahmad`
   - **Password**: `password123`
3. Ketuk **Masuk**. Aplikasi otomatis membuka **Dashboard Dewan Asatidz**.

### 2.2. Presensi Datang Mengajar (GPS Geofencing + Foto Selfie)
1. Pada menu bawah, ketuk tab **Presensi Guru**.
2. Pastikan GPS/Lokasi HP dalam kondisi aktif:
   - Sistem akan mengukur jarak perangkat terhadap titik koordinat pesantren.
   - Jika jarak $\le$ 250 meter, indikator lingkaran berubah menjadi **Hijau (Dalam Radius Pesantren)**.
3. Ketuk tombol **Ambil Foto Selfie Presensi**.
4. Arahkan kamera depan ke wajah ustadz dan tekan tombol potret.
5. Ketuk **Kirim Presensi Sekarang**. Sistem mencatat jam kedatangan dan status *"Hadir Tepat Waktu"*.

### 2.3. Memantau Jadwal Mengajar & Status Sesi
1. Ketuk tab **Jadwal**.
2. Pilih hari yang ingin dilihat (Senin s/d Ahad).
3. Setiap sesi menampilkan lencana status interaktif:
   - 🟢 **Sedang Berlangsung**: Sesi yang sedang berjalan saat ini.
   - 🟡 **Mendatang**: Sesi berikutnya yang akan diajar.
   - ⚪ **Selesai**: Sesi yang telah lewat jamnya.
4. Ketuk salah satu jadwal untuk melihat ruangan dan materi halaqah.

### 2.4. Mengoreksi Kehadiran Santri di Kelas (Manual Override)
Jika ada santri yang terlambat, sakit di UKS, atau izin pengurus pondok:
1. Di halaman **Rekap Santri**, pilih rombel kelas (misal: *Kelas 7A*).
2. Temukan nama santri yang bersangkutan -> ketuk nama santri.
3. Pilih status baru: **Hadir**, **Terlambat**, **Izin**, atau **Sakit**.
4. Tuliskan alasan koreksi (misal: *"Menghadiri panggilan tim kesehatan pondok"*).
5. Klik **Simpan Koreksi**. Data akan diperbarui di database dan tercatat dalam Audit Log.

### 2.5. Konsultasi Cepat via AI Assistant
1. Ketuk ikon melayang (FAB) **Tanya AI** di pojok kanan bawah.
2. Tanyakan seputar kegiatan, misalnya: *"Apa jadwal mengajar saya setelah dzuhur?"* atau *"Berapa santri Kelas 7A yang belum hadir?"*.
3. Asisten AI akan membalas secara instan berbasis data database real-time.

---

## BAGIAN 3: PANDUAN PENGGUNA WALI SANTRI

Wali Santri menggunakan aplikasi **Mobile App** untuk memantau keamanan ananda di pondok secara transparan, melihat foto deteksi gerbang CCTV, dan mengajukan izin online.

### 3.1. Masuk ke Aplikasi Mobile Wali Santri
1. Buka aplikasi **Pesantren AI** di smartphone Android.
2. Masukkan akun wali:
   - **Username**: `bapak.ali`
   - **Password**: `password123`
3. Ketuk **Masuk**. Aplikasi otomatis membuka **Dashboard Wali Santri**.

### 3.2. Pemilih Anak (Multi-Child Selector)
Bagi wali santri yang memiliki lebih dari satu anak di pondok pesantren:
1. Di bagian atas beranda, terdapat kartu avatar ananda.
2. Geser atau ketuk nama anak (misal: beralih dari *Muhammad Fatih* ke *Aisyah Az-Zahra*).
3. Seluruh statistik kehadiran, jadwal, dan kelas akan otomatis berganti mengikuti anak yang dipilih.

### 3.3. Memantau Linimasa Kehadiran Gerbang CCTV Real-time
1. Pada Beranda, perhatikan kartu status hari ini:
   - Lencana hijau **Hadir** menandakan ananda telah terdeteksi kamera gerbang pondok.
2. Gulir ke bawah pada bagian **Linimasa Deteksi Kamera AI**:
   - Menampilkan jam deteksi (misal: `06:48 WIB`).
   - Menampilkan lokasi kamera (misal: `Kamera 01 — Gerbang Utama`).
   - Menampilkan skor keyakinan pengenalan wajah biometrik ArcFace (misal: `Akurasi: 94.8%`).
   - Menampilkan status keamanan anti-spoofing liveness (*Wajah Asli Terverifikasi*).

### 3.4. Pengajuan Izin / Sakit Santri Online
Jika ananda sakit di rumah atau memiliki keperluan mendesak:
1. Di Beranda Wali, ketuk tombol pintas **Pengajuan Izin**.
2. Pilih Kategori: **Sakit**, **Izin Kepentingan Keluarga**, atau **Dispensasi**.
3. Pilih **Tanggal Mulai** dan **Tanggal Selesai** izin.
4. Tuliskan alasan izin secara jelas.
5. Ketuk **Unggah Foto Surat Keterangan / Resep Dokter** (bisa difoto langsung dengan kamera HP atau diambil dari galeri).
6. Ketuk **Kirim Pengajuan Izin**. Pihak asatidz dan TU akan langsung menerima konfirmasi.

### 3.5. Melihat Rekapitulasi Kehadiran Bulanan & Jadwal Pelajaran
1. Ketuk tab **Rekap** di bilah navigasi bawah.
2. **Tab Rekap Kehadiran**:
   - Menampilkan persentase disiplin bulanan ananda (misal: `95.8%`).
   - Menampilkan ringkasan: Total Hadir Tepat Waktu, Terlambat, Izin/Sakit, dan Alpa.
3. **Tab Jadwal Pelajaran**:
   - Menampilkan jadwal harian santri lengkap dengan nama ustadz pengampu dan ruangan belajar.
