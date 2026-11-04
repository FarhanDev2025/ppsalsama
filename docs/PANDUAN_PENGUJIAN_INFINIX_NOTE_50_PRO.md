# Panduan Pengujian Pesantren AI System pada HP Infinix Note 50 Pro
**Dokumen Resmi Fase 19: Integrasi & Testing (Mobile Physical Device Testing)**

Panduan praktis untuk menjalankan dan menguji aplikasi **Pesantren AI Mobile (Flutter)** secara langsung pada smartphone **Infinix Note 50 Pro (Android 14 / XOS 14)** dengan performa maksimal dan konsumsi RAM laptop minimal (**hemat RAM, tanpa Docker, tanpa Android Studio Emulator**).

---

## 1. Spesifikasi Lingkungan Pengujian

| Komponen | Spesifikasi & Konfigurasi |
|---|---|
| **Perangkat Uji Fisik** | Infinix Note 50 Pro (XOS 14, Android 14) |
| **Laptop Pengembang** | Intel Core i3-N305, RAM 8 GB, Windows 11 |
| **Target Port Backend** | `8000` (FastAPI REST & WebSocket) |
| **Target Port Web** | `5173` (React Vite Dashboard) |
| **Konektivitas Uji** | Kabel Data USB Type-C (USB Debugging) / Wi-Fi LAN |

---

## 2. Persiapan Awal di HP Infinix Note 50 Pro

Lakukan langkah berikut satu kali pada HP Infinix:
1. Buka menu **Pengaturan (Settings)** pada HP Infinix.
2. Pilih **Ponsel Saya (My Phone)**.
3. Gulir ke bawah dan ketuk **Nomor Bentukan (Build Number)** sebanyak **7 kali berturut-turut** hingga muncul notifikasi *"Anda sekarang adalah seorang pengembang!"*.
4. Kembali ke menu utama Pengaturan -> pilih **Sistem (System)** -> pilih **Opsi Pengembang (Developer Options)**.
5. Aktifkan toggle **Debugging USB (USB Debugging)**.
6. Hubungkan HP ke laptop menggunakan kabel data USB. Pada layar HP akan muncul pop-up *"Izinkan Debugging USB?"*, centang *"Selalu izinkan dari komputer ini"* lalu ketuk **Izinkan (Allow)**.

---

## 3. Metode Pengujian 1: USB Debugging + ADB Reverse (SANGAT DIREKOMENDASIKAN)

> [!TIP]
> **Kelebihan**: Paling stabil, transfer data tercepat, dan bebas kendala firewall/perubahan IP Wi-Fi. HP dapat mengakses laptop via `localhost:8000` persis seperti berjalan di dalam HP itu sendiri.

### Langkah-langkah:
1. **Nyalakan Layanan Pesantren AI**:
   Buka PowerShell di laptop dan jalankan script otomatis:
   ```powershell
   .\start-pesantren-ai.ps1
   ```
   *(Backend FastAPI akan otomatis aktif di port `8000`)*.

2. **Periksa Deteksi HP di Terminal Laptop**:
   Buka terminal/PowerShell baru dan ketik:
   ```bash
   adb devices
   ```
   *Output yang diharapkan:*
   ```text
   List of devices attached
   0123456789ABCDEF    device
   ```

3. **Jalankan Port Forwarding (ADB Reverse)**:
   Arahkan port `8000` HP ke port `8000` laptop:
   ```bash
   adb reverse tcp:8000 tcp:8000
   ```
   *(Sekarang setiap request dari HP ke `http://localhost:8000` otomatis diteruskan ke laptop)*.

4. **Jalankan Aplikasi Flutter ke HP Infinix**:
   Masuk ke folder `mobile-app` dan jalankan:
   ```bash
   cd mobile-app
   cmd /c "flutter run"
   ```
   Aplikasi akan otomatis ter-compile dan terpasang di HP Infinix Note 50 Pro.

---

## 4. Metode Pengujian 2: Nirkabel via Wi-Fi LAN (Tanpa Kabel)

Jika ingin menguji mobilitas (misalnya berjalan menguji geofencing GPS di luar ruangan):

1. Hubungkan Laptop dan HP Infinix Note 50 Pro ke **jaringan Wi-Fi yang sama** (atau nyalakan *Hotspot Pribadi* di HP dan sambungkan laptop).
2. Lihat alamat IP laptop yang ditampilkan oleh script `.\start-pesantren-ai.ps1` (atau ketik `ipconfig` di CMD, misalnya: `192.168.1.45`).
3. Jalankan aplikasi Flutter dengan mendefinisikan host IP laptop:
   ```bash
   cd mobile-app
   cmd /c "flutter run --dart-define=API_HOST=192.168.1.45"
   ```
   *(Aplikasi akan otomatis mengarahkan baseUrl ke `http://192.168.1.45:8000/api/v1`)*.

---

## 5. Pilihan Super Hemat RAM: Build APK Mandiri (Standalone)

Untuk menghemat RAM 8 GB laptop secara maksimal agar tidak ada proses Flutter Daemon yang berjalan di latar belakang:

1. **Build APK Debug langsung**:
   ```bash
   cd mobile-app
   cmd /c "flutter build apk --debug"
   ```
2. **Pasang langsung ke HP via ADB**:
   ```bash
   adb install build\app\outputs\flutter-apk\app-debug.apk
   ```
3. Buka ikon aplikasi **Pesantren AI** langsung di layar menu HP Infinix Note 50 Pro. Konsumsi RAM laptop tetap 0 MB untuk proses Flutter!

---

## 6. Uji Coba Kamera HP Infinix sebagai CCTV AI Pesantren

HP Infinix Note 50 Pro dapat difungsikan langsung sebagai **Kamera CCTV IP** untuk menguji sistem deteksi wajah santri:

1. Pasang aplikasi gratis **IP Webcam** (oleh Pavel Khlebovich) dari Google Play Store pada HP Infinix.
2. Buka aplikasi di HP -> gulir ke paling bawah -> pilih **Start server**.
3. Di layar HP akan muncul URL kamera, contoh: `http://192.168.1.100:8080/video`.
4. Jalankan AI Engine Pesantren di laptop yang terhubung ke kamera HP:
   ```bash
   cd ai-engine
   cmd /c "venv\Scripts\python.exe main_pipeline.py --source http://192.168.1.100:8080/video"
   ```
5. Arahkan kamera HP Infinix ke wajah santri / santriwati:
   - YOLOv8 akan mendeteksi bounding box wajah.
   - Deep SORT melacak perpindahan track santri.
   - ArcFace mengidentifikasi nama santri dan langsung mengirim data kehadiran ke Backend FastAPI!

---

## 7. Matriks Pengujian Skenario Aplikasi Mobile

| Peran (Role) | Kredensial Uji Coba | Skenario yang Diuji | Hasil yang Diharapkan |
|---|---|---|---|
| **Dewan Asatidz** | Username: `ustadz.ahmad`<br>Password: `password123` | • Masuk & lihat Jadwal Mengajar hari ini<br>• Presensi GPS Geofencing (radius 250m)<br>• Presensi Foto Selfie kamera depan<br>• Koreksi manual santri di kelas<br>• Tanya jadwal ke Chatbot AI | Status live jadwal tampil, presensi masuk sah tersimpan, GPS radius valid, dan koreksi kehadiran tercatat di database. |
| **Wali Santri** | Username: `bapak.ali`<br>Password: `password123` | • Pantau linimasa kehadiran anak real-time<br>• Lihat skor akurasi ArcFace (misal: 94.8%)<br>• Pengajuan Izin/Sakit + upload surat dokter<br>• Rekap kehadiran bulanan & jadwal mapel<br>• Konsultasi kehadiran via Chatbot AI | Wajah ananda terkonfirmasi di CCTV gerbang, izin sakit terkirim ke TU, dan grafik rekap kehadiran bulanan akurat. |
| **Administrator** | Username: `admin`<br>Password: `password123` | • Pantau KPI Eksekutif real-time<br>• Monitoring Status Kamera CCTV<br>• Klik **Uji Koneksi Cepat** kamera RTSP<br>• Fitur **Quick Approval** verifikasi user pending<br>• Kirim **Broadcast Pengumuman** massal | Latensi probe kamera tampil (<100ms), akun guru/wali pending disetujui, dan broadcast langsung diterima HP pengguna lain. |
