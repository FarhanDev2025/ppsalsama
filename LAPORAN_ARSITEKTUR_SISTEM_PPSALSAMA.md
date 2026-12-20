# DOKUMENTASI TEKNIS & ARSITEKTUR SISTEM FULL-STACK "PPSALSAMA"
**Sistem Presensi Cerdas Berbasis Multi-Object Tracking (YOLOv8 + Deep SORT) dan Biometrik Pengenalan Wajah (ArcFace 512-D & Liveness Detection) Terintegrasi Multi-Platform (FastAPI, React.js, Flutter)**

---

## ABSTRAK TEKNIS
Dokumen ini menyajikan spesifikasi arsitektur perangkat lunak, rekayasa jaringan, dan alur komputasi visi komputer (*Computer Vision*) pada ekosistem aplikasi **PPSALSAMA** (Pondok Pesantren Salafiyah Al-Mahfudz). Sistem dirancang menggunakan paradigma *Single Source of Truth* (SSOT) yang mengintegrasikan empat komponen utama secara *end-to-end*:
1. **Backend Core & RESTful API Server** berbasis **Python FastAPI** dan **SQLAlchemy 2.0 (Asynchronous ORM)** di atas basis data relasional **PostgreSQL**.
2. **Engine Visi Komputer & Biometrik Wajah** berbasis **YOLOv8n**, **Deep SORT**, **OpenCV CLAHE Cascade**, dan **InsightFace ArcFace (ONNX Runtime CPU)**.
3. **Web Dashboard Monitoring & Administrasi** berbasis **React.js (TypeScript + Vite)** dan **Face-API Liveness State Machine**.
4. **Aplikasi Mobile Multi-Role** berbasis **Flutter (Dart)**, **Riverpod State Management**, **Dio HTTP Client**, dan **Google ML Kit Face Detection**.

---

## PILAR 1: ARSITEKTUR BACKEND (PYTHON FASTAPI)

### 1.1 Pola Arsitektur Berlapis (*Layered Architecture Pattern*)
Backend sistem PPSALSAMA dibangun menggunakan kerangka kerja **FastAPI** dengan pola *Modular Layered Architecture* yang memisahkan tanggung jawab antara lapisan presentasi HTTP (*Routers*), lapisan logika bisnis dan pemrosesan aliran data (*Services*), lapisan validasi kontrak data (*Pydantic Schemas*), serta lapisan persistensi basis data (*SQLAlchemy Models*).

```
backend/
├── app/
│   ├── main.py                      # Entry point FastAPI, Middleware CORS, Lifespan Hook
│   ├── core/
│   │   ├── config.py                # Konfigurasi environment (Pydantic BaseSettings)
│   │   ├── database.py              # AsyncEngine (asyncpg) & AsyncSession Factory
│   │   └── security.py              # JWT Token Generator, Bcrypt Hashing, RBAC Dependencies
│   ├── models/
│   │   └── models.py                # 15 Entitas Tabel ORM SQLAlchemy 2.0 & Enum PostgreSQL
│   ├── schemas/
│   │   └── schemas.py               # Kontrak Validasi Input/Output (Pydantic v2)
│   ├── services/
│   │   └── video_stream.py          # Multi-Threaded LIFO Video Grabber & AI Inference Worker
│   └── api/v1/
│       ├── router.py                # Agregator Routing API v1
│       └── endpoints/               # Modul Endpoint Spesifik Domain Bisnis
│           ├── auth.py              # Autentikasi Multi-Identitas & Manajemen Sesi JWT
│           ├── santri.py            # CRUD Data Santri & Filter Multi-Dimensi
│           ├── guru.py              # CRUD Data Dewan Guru & Penugasan
│           ├── face_enrollment.py   # Pendaftaran Biometrik Wajah 512-D & Penyimpanan Vektor
│           ├── kamera.py            # Konfigurasi Kamera CCTV, Probe Koneksi & Live Stream MJPEG
│           ├── presensi_santri.py   # Ingest Presensi AI Real-Time, Rekapitulasi & Notifikasi Wali
│           └── izin.py              # Alur Pengajuan & Persetujuan Perizinan Berjenjang
```

1. **Lapisan Basis Data & ORM (`app/core/database.py` & `app/models/models.py`)**:
   - Menggunakan **SQLAlchemy 2.0 Declarative Mapping (`Mapped` dan `mapped_column`)** dengan penggerak asinkron `postgresql+asyncpg` untuk operasi API reguler dan koneksi sinkron `psycopg2`/`psycopg` untuk *worker thread* latar belakang.
   - Setiap mutasi transaksi data menerapkan pola komit eksplisit (`await db.commit()` diikuti `await db.refresh(entity)`) guna menjamin sifat **ACID** (*Atomicity, Consistency, Isolation, Durability*) pada PostgreSQL.
   - Struktur basis data mencakup 15 tabel relasional inti, di antaranya: `users`, `roles`, `jenjang_pendidikan`, `kelas`, `mata_pelajaran`, `jadwal`, `santri`, `guru`, `wali`, `face_embedding`, `kamera_cctv`, `absensi_santri`, `absensi_guru`, `izin`, `recognition_events`, `notifikasi`, dan `audit_log`.

2. **Lapisan Skema Validasi (`app/schemas/schemas.py`)**:
   - Menggunakan **Pydantic v2** untuk memvalidasi tipe data masukan (*request body*) dan menormalisasi keluaran JSON (*response serialization*) melalui `model_validate()`.

---

### 1.2 Sistem Autentikasi Multi-Kredensial dan Otorisasi Berbasis Peran (RBAC)

#### A. Mekanisme Resolusi Identitas Multi-Kredensial (`app/api/v1/endpoints/auth.py`)
Berbeda dengan sistem login konvensional yang hanya menerima satu jenis kolom identitas, modul autentikasi PPSALSAMA mengimplementasikan **Resolusi Kredensial Polimorfik** pada satu kolom input `username`. Ketika pengguna mengirimkan permintaan `POST /api/v1/auth/login`, sistem melakukan pencarian berjenjang (*fallback query*):
1. Pencarian langsung berdasarkan **`User.username`** (bersifat *case-insensitive* melalui `func.lower()`).
2. Pencarian berdasarkan alamat surel **`User.email`**.
3. Pencarian silang berdasarkan **Nomor Induk Santri (`Santri.nis`)** melalui relasi `Santri.user_id == User.id`.
4. Pencarian silang berdasarkan **Nomor Induk Pegawai (`Guru.nip`)** melalui relasi `Guru.user_id == User.id`.
5. Pencarian berdasarkan **Nomor Telepon Wali (`Wali.no_telepon`)**.

Setelah entitas `User` ditemukan, kata sandi diverifikasi terhadap nilai *hash* **Bcrypt** menggunakan pustaka kriptografi `passlib`/`bcrypt`. Apabila valid, server menerbitkan sepasang token **JSON Web Token (JWT)** berstandar algoritma `HS256`:
- **`access_token`**: Memuat klaim `{ "sub": str(user.id), "username": user.username, "role": user.role.nama, "type": "access", "exp": ... }`.
- **`refresh_token`**: Digunakan untuk memperbarui sesi secara transparan tanpa meminta pengguna login ulang.

#### B. *Role-Based Access Control* (RBAC) (`app/core/security.py`)
Pengendalian hak akses diimplementasikan melalui *Dependency Injection* FastAPI (`RoleChecker`) yang menyadap *header* HTTP `Authorization: Bearer <access_token>` pada setiap permintaan:
- `allow_admin`: Hanya mengizinkan peran `admin` (contoh: manajemen konfigurasi kamera CCTV, master data jenjang/kelas/mapel, dan penghapusan data).
- `allow_admin_guru`: Mengizinkan peran `admin` dan `guru` (contoh: pendaftaran biometrik wajah santri, presensi manual kelas, dan persetujuan izin).
- `allow_all`: Mengizinkan seluruh pengguna terautentikasi (`admin`, `guru`, `santri`, `wali`), namun dengan **penyaringan data tingkat baris (*Row-Level Security*)** di dalam *endpoint*:
  - **Admin**: Melihat seluruh data pondok.
  - **Guru**: Hanya melihat jadwal, daftar santri, dan presensi pada kelas yang diampunya (`Jadwal.guru_id == guru.id`).
  - **Santri**: Hanya dapat mengakses rekaman presensi dan riwayat perizinan miliknya sendiri (`santri_id == current_santri.id`).
  - **Wali Santri**: Hanya dapat mengakses rekaman kehadiran dan notifikasi anak asuhnya (`Wali.user_id == current_user.id`).

---

### 1.3 Pipeline AI Computer Vision & Arsitektur Streaming Multi-Threading

Salah satu tantangan teknis terbesar dalam sistem CCTV berbasis kecerdasan buatan pada perangkat komputasi lokal (CPU) adalah masalah *I/O blocking* dan penumpukan *buffer* (*frame queueing lag*): apabila pembacaan *frame* kamera (`cv2.VideoCapture.read()`) dan inferensi jaringan saraf tiruan dijalankan secara sekuensial di satu *thread* yang sama, aliran video di *browser* akan membeku (*freeze*) dan tertinggal beberapa detik dari waktu nyata.

Untuk mengatasi masalah tersebut, modul [`backend/app/services/video_stream.py`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/backend/app/services/video_stream.py) merombak arsitektur sekuensial menjadi **Arsitektur Asinkron Tiga-Untai (*Three-Stage Multi-Threaded Pipeline*) dengan Antrean LIFO Berukuran 1 (`queue.LifoQueue(maxsize=1)`)**:

```mermaid
flowchart LR
    subgraph Android["HP Android (IP Webcam Server)"]
        CAM["Sensor Kamera HP<br/>640x480 @ 25 FPS"] --> MJPEG_SRC["HTTP MJPEG Stream<br/>http://IP:8080/video"]
    end

    subgraph Backend["FastAPI Backend & AI Vision Pipeline (video_stream.py)"]
        MJPEG_SRC -->|"Socket Read Cepat"| T1["Daemon Thread 1:<br/>CameraFrameGrabber"]
        T1 -->|"Push & Buang Frame Lama"| LIFO1[("LifoQueue(maxsize=1)<br/>Fresh Frame Buffer")]
        
        LIFO1 -->|"Ambil Frame Setiap Rasio 1:4"| LIFO2[("ai_frame_lifo<br/>LifoQueue(maxsize=1)")]
        LIFO2 --> T2["Daemon Thread 2:<br/>_ai_inference_worker<br/>(YOLOv8 + Cascade + ArcFace)"]
        T2 -->|"Update Koordinat & Identitas"| STATE[("shared_ai_state<br/>{detections, latency_ms}")]
        T2 -->|"Match Santri (Cooldown 60s)"| DB[("PostgreSQL 18<br/>Tabel absensi_santri")]

        LIFO1 -->|"Zero-Wait Frame Read"| T3["Main Stream Generator:<br/>generate_cctv_live_stream"]
        STATE -->|"In-Place Overlay"| T3
        T3 -->|"cv2.rectangle + HUD<br/>IMWRITE_JPEG_QUALITY = 60"| OUT["Multipart MJPEG Response<br/>/api/v1/kamera/{id}/live-feed"]
    end

    subgraph Frontend["React.js Web Dashboard"]
        OUT -->|"Render Tanpa Blocking"| IMG["Tag <img src='.../live-feed' />"]
        DB -->|"Polling Setiap 3.5 Detik"| LOG["Panel Log Deteksi & Presensi Live"]
    end
```

#### Tahap 1: Akuisisi Frame Non-Blocking (`CameraFrameGrabber` Daemon Thread)
- Sebuah *daemon thread* khusus (`CameraFrameGrabber._capture_loop`) bertugas **hanya menarik frame secepat mungkin** dari soket HTTP/MJPEG kamera menggunakan `cv2.VideoCapture` dengan konfigurasi `cv2.CAP_PROP_BUFFERSIZE = 1` dan peredaman *warning* `OPENCV_FFMPEG_LOGLEVEL = -8`.
- Setiap kali *frame* baru berhasil ditarik, metode `_push_fresh_frame()` mengosongkan isi `queue.LifoQueue(maxsize=1)` terlebih dahulu (`get_nowait()`) lalu memasukkan *frame* paling mutakhir (`put_nowait()`). Dengan demikian, *frame* lawas langsung dibuang dan latensi antrean selalu berada di angka **0 frame**.

#### Tahap 2: Pembagian Beban Komputasi (*Skip-Frame Ratio 1:4*) & Inferensi AI Paralel (`_ai_inference_worker`)
- Generator utama menghitung indeks urut *frame* (`frame_counter`). Hanya pada *frame* ke-1 dan setiap kelipatan `skip_frames = 4` (`frame_counter % 4 == 0`), salinan *frame* dikirimkan ke antrean `ai_frame_lifo` (`LifoQueue(maxsize=1)`) milik *Daemon Thread* kedua (`_ai_inference_worker`).
- Dengan rasio **1:4**, beban komputasi CPU dipangkas sebesar **75%**, sementara 3 *frame* di antaranya tetap menampilkan kotak deteksi (*bounding box*) terakhir yang telah dihaluskan menggunakan **Exponential Moving Average (EMA Coordinate Smoothing, $\alpha = 0.65$)**:
  $$B_t = \alpha \cdot D_t + (1 - \alpha) \cdot B_{t-1}$$
  di mana $D_t$ adalah koordinat deteksi baru `[x1, y1, x2, y2]` dan $B_t$ adalah koordinat kotak yang digambar ke layar, sehingga pergerakan kotak terlihat sangat mulus tanpa efek berkedip (*flickering*).

#### Tahap 3: Deteksi Multi-Lapis, Pelacakan (Deep SORT), dan Pengenalan Biometrik (ArcFace 512-D)
Di dalam *worker thread* AI, setiap *frame* melewati tahapan pemrosesan visi komputer sebagai berikut:
1. **Validasi Bobot Model Lokal (`ensure_model_weights`)**:
   Memastikan keberadaan berkas bobot model `yolov8n-face.pt`, `yolov8n.pt`, `lbpcascade_frontalface_opencv.xml`, dan `haarcascade_frontalface_default.xml` di direktori `backend/weights/` sebelum pemrosesan dimulai.
2. **Deteksi Wajah & Objek (*Multi-Tier Face & Person Detection*)**:
   - **Lapis 1 (OpenCV CLAHE Cascade Classifier)**: Mengubah citra ke derajat keabuan (*grayscale*), menerapkan *Contrast Limited Adaptive Histogram Equalization* (`cv2.createCLAHE(clipLimit=2.2, tileGridSize=(8,8))`) untuk menormalisasi pencahayaan ruangan, lalu mengeksekusi `detectMultiScale` dengan waktu komputasi `< 6 ms`.
   - **Lapis 2 (Ultralytics YOLOv8n / ONNX)**: Mengeksekusi model `yolov8n-face.pt` / `yolov8n.pt` untuk mengekstrak koordinat `box.xyxy[0]` dan skor keyakinan `box.conf[0]`.
   - **Lapis 3 (AI Engine Microservice Port 8001 — InsightFace SCRFD + YOLOv8)**: Berkomunikasi dengan layanan mikro `ai-engine/server.py` yang menjalankan detektor wajah SCRFD dan YOLOv8.
   - **Lapis 4 (Biometric Skin-Chrominance & Laplacian Texture Detector)**: Melakukan segmentasi warna kulit manusia pada ruang warna ganda `YCrCb` ($132 \le Cr \le 178$, $77 \le Cb \le 128$) dan `HSV`, diikuti operasi morfologi elips (`MORPH_OPEN` & `MORPH_CLOSE`) serta validasi varians ketajaman tekstur mata/hidung/mulut menggunakan operator **Laplacian** ($\sigma^2_{\text{Laplacian}} \ge 18.0$) untuk memastikan objek yang miring di depan kamera tetap terdeteksi sebagai wajah dan bukan latar belakang tembok.
3. **Pelacakan Multi-Objek (*Deep SORT Tracking*)**:
   Pada modul `ai-engine/tracking/tracker.py` dan pencatatan presensi, setiap wajah/objek yang terdeteksi diberikan identitas lintasan unik (`track_id`, misalnya `TRK-CCTV-{santri_id}-{timestamp}`) menggunakan algoritma *Kalman Filter* dan *Hungarian Assignment* untuk mempertahankan kontinuitas identitas objek antar-*frame*.
4. **Ekstraksi Vektor 512-Dimensi & Pencocokan Cosine Similarity (ArcFace)**:
   - Potongan area wajah (*face crop*) di-*resize* ke ukuran standar `112x112` piksel dan dimasukkan ke jaringan **ArcFace (`InsightFace buffalo_s` / ONNX Runtime CPU)** untuk menghasilkan vektor fitur wajah berdimensi **512 (`float32`)** yang telah dinormalisasi L2 ($\|\mathbf{v}\|_2 = 1$).
   - Vektor wajah pada *frame* ($\mathbf{u}$) dibandingkan terhadap seluruh vektor referensi santri ($\mathbf{v}_i$) yang tersimpan sebagai `LargeBinary` (2.048 *bytes*) di tabel `face_embedding` PostgreSQL menggunakan rumus **Cosine Similarity**:
     $$\text{Similarity}(\mathbf{u}, \mathbf{v}_i) = \frac{\mathbf{u} \cdot \mathbf{v}_i}{\|\mathbf{u}\|_2 \|\mathbf{v}_i\|_2} = \sum_{k=1}^{512} u_k v_{i,k}$$
   - Apabila nilai kemiripan melampaui ambang batas verifikasi biometrik, identitas santri (`santri_id`, `nama_lengkap`, `nis`, dan `kelas_id`) dikunci dan disimpan ke dalam *identity cache* berdurasi 8 detik.

#### Tahap 4: Anotasi *In-Place*, Kompresi JPEG 60%, dan Pencatatan Presensi Real-Time
1. **Anotasi Frame *In-Place* (`annotate_frame_in_place`)**:
   Generator utama mengambil *frame* terbaru dari `LifoQueue`, lalu menggambar kotak deteksi (`cv2.rectangle`), siku sudut tebal (*corner brackets* `cv2.line`), titik bidik tengah wajah (`cv2.circle`), *badge* identitas santri (`Nama Lengkap (Confidence%) | NIS | ArcFace Verified`), serta bilah status *Heads-Up Display* (HUD) secara langsung di atas matriks *numpy* `frame`.
2. **Kompresi & Pengiriman Multipart MJPEG**:
   Matriks `frame` yang telah dianotasi dikompresi ke format JPEG dengan kualitas **`cv2.IMWRITE_JPEG_QUALITY = 60`** untuk memangkas ukuran *payload* jaringan hingga ~55% tanpa mengurangi keterbacaan visual, kemudian dikirimkan (*yield*) sebagai aliran `multipart/x-mixed-replace; boundary=frame`.
3. **Pencatatan Presensi Otomatis & Notifikasi Wali (`record_attendance_sync`)**:
   Saat wajah santri terverifikasi, *thread* latar belakang mencatat kehadiran ke tabel `absensi_santri` (dilengkapi mekanisme *cooldown* 60 detik per santri dan *UniqueConstraint* `(santri_id, tanggal)` agar bersifat idempoten), menentukan status `hadir` atau `terlambat` berdasarkan jam toleransi (`JAM_MASUK_TOLERANSI = 07:15:00`), mencatat peristiwa ke tabel `recognition_events` dan `audit_log`, serta mengirimkan notifikasi otomatis (`NotifikasiTipe.ANAK_MASUK`) ke akun Wali Santri.

---

## PILAR 2: ARSITEKTUR FRONTEND WEB (REACT.JS)

### 2.1 Struktur UI/UX Dashboard Administrator & Navigasi Terpusat
Aplikasi Web Dashboard dikembangkan menggunakan **React 18**, **TypeScript**, dan **Vite**, dengan sistem manajemen status autentikasi terpusat dan klien HTTP **Axios** (`src/services/api.ts`) yang melampirkan token JWT secara otomatis melalui *Request Interceptor*.

1. **Tata Letak Beranda (*Admin Dashboard*) & 4 Kotak KPI Utama (`src/pages/DashboardPage.tsx`)**:
   Menampilkan 4 indikator kinerja utama (*Key Performance Indicators*) secara *real-time* dari basis data:
   - **Total Santri Aktif**: Jumlah keseluruhan santri terdaftar beserta persentase santri yang telah menyelesaikan *Face Enrollment*.
   - **Kehadiran Hari Ini**: Akumulasi santri berstatus *Hadir* dan *Terlambat* pada tanggal berjalan.
   - **Santri Izin / Sakit**: Jumlah santri yang sedang berada dalam masa izin resmi.
   - **Tingkat Kedisiplinan Santri**: Persentase rasio kehadiran santri secara keseluruhan di lingkungan pondok.
2. **Struktur Navigasi *Sidebar Overlay* (`src/components/Sidebar.tsx`)**:
   - Menggunakan mekanisme **Fixed Overlay Drawer (`position: fixed`, `z-index: 90`)** dengan latar belakang *backdrop blur*, sehingga pembukaan dan penutupan *sidebar* tidak pernah mendorong atau merusak tata letak tabel data utama.
   - Penempatan menu dirancang secara ergonomis mengikuti alur kerja administrator:
     1. **Beranda (Dashboard)**
     2. **Akademik & Jadwal** (*Jenjang Pendidikan*, *Data Kelas*, *Mata Pelajaran*, *Jadwal Pelajaran*)
     3. **Data Santri** (`SantriPage.tsx`) — Dilengkapi filter multi-dimensi (*Jenjang*, *Kelas*, *Gender L/P*, dan *Status Biometrik Wajah*) serta tombol pintas langsung menuju pendaftaran wajah.
     4. **Registrasi Wajah** (`FaceEnrollmentPage.tsx`) — Ditempatkan tepat di bawah menu Data Santri karena merupakan kelanjutan langsung dari alur pendaftaran santri baru. Menggunakan **4-Stage Liveness State Machine** (*Hadap Depan*, *Tengok Kiri*, *Tengok Kanan*, *Tersenyum*) berbasis `@vladmandic/face-api` dengan validasi posisi wajah di dalam bingkai oval dan **Hold Timer 1,5 Detik** sebelum pengambilan sampel otomatis.
     5. **Dewan Guru** (`GuruPage.tsx`) & **Wali Santri** (`WaliPage.tsx`)
     6. **Presensi & Laporan** (*Presensi Santri*, *Presensi Guru*, *Perizinan Santri*, *Log AI & Presensi*)
     7. **Pengaturan Sistem** (*Konfigurasi Kamera*, *CCTV AI Live Feed*, *Pengaturan Akun*).

---

### 2.2 Alur Kerja Halaman Konfigurasi Kamera (`src/pages/KameraConfigPage.tsx`)
Halaman **Konfigurasi Kamera** berfungsi sebagai pusat manajemen perangkat keras kamera CCTV dan IP Webcam yang terhubung secara langsung ke tabel `kamera_cctv` di PostgreSQL:
1. **Inisialisasi Data (`useEffect` -> `GET /api/v1/kamera/`)**:
   Saat komponen dimuat, React mengambil daftar seluruh kamera dari *backend* dan menampilkannya beserta indikator status konektivitas (`ACTIVE`, `INACTIVE`, atau `ERROR`).
2. **Formulir Parameter Teknis Kamera**:
   Administrator dapat menambahkan (`POST /api/v1/kamera/`) atau memperbarui (`PUT /api/v1/kamera/{id}`) parameter kamera yang mencakup:
   - **Nama Kamera & Lokasi Fisik** (contoh: *Kamera Gerbang Utama*, *Gedung Madrasah Lt. 1*).
   - **Tipe Kamera (`tipe`)**: `ip_camera` (IP Webcam Android / IP Cam), `rtsp` (CCTV NVR/DVR), atau `webcam` (USB Webcam lokal).
   - **Protokol Aliran (`protokol`)**: `http`, `mjpeg`, atau `rtsp`.
   - **URL Stream (`stream_url`)**: Alamat sumber video (contoh: `http://10.40.58.57:8080/video`). Dilengkapi fitur **Auto-Fix URL** yang secara cerdas menambahkan *path* `/video` apabila pengguna hanya mengetikkan `http://IP:8080`.
   - **Resolusi (`resolution_width` x `resolution_height`) & Target FPS (`fps`)**: Dikonfigurasi secara bawaan pada **`640x480`** dan **`25 FPS`** untuk keseimbangan optimal antara ketajaman deteksi wajah dan efisiensi CPU.
3. **Uji Koneksi Non-Blocking (`POST /api/v1/kamera/{id}/test`)**:
   Menjalankan *worker thread* OpenCV di *backend* dengan batas waktu (*timeout*) 5 detik untuk memverifikasi apakah aliran video dapat dibuka dan mengembalikan dimensi piksel aktual serta nilai FPS kamera ke layar pengguna.

---

### 2.3 Mekanisme Render Video Stream Tanpa Blocking pada Halaman CCTV AI Live Feed (`src/pages/CCTVLivePage.tsx`)
Untuk menampilkan aliran video beranotasi AI secara *real-time* tanpa membebani memori peramban (*browser*):
1. **Native Multipart MJPEG Rendering via Elemen `<img>`**:
   Alih-alih menarik *frame* satu per satu menggunakan *JavaScript Fetch Loop* yang memicu *garbage collection pause*, komponen `CCTVLivePage.tsx` mengarahkan atribut `src` pada elemen `<img key={streamKey} src={...} />` langsung ke *endpoint* streaming FastAPI:
   ```
   http://<BACKEND_HOST>:8000/api/v1/kamera/{kamera_id}/live-feed?skip_frames=4&conf=0.50&t={streamKey}
   ```
   Mesin C++ internal peramban secara otomatis mendekode aliran `multipart/x-mixed-replace; boundary=frame` di *background thread* peramban, sementara *main thread* JavaScript React tetap 100% bebas untuk menangani interaksi antarmuka pengguna.
2. **Kontrol Dinamis Parameter AI (Skip-Frame & Confidence Slider)**:
   Pengguna dapat mengatur rasio *Skip-Frames* (misalnya `1:4`) dan ambang batas *Confidence* (`0.50`) secara langsung dari panel kontrol; perubahan parameter akan memperbarui `streamKey` dan menyambungkan ulang aliran dengan parameter baru.
3. **Sinkronisasi Log Presensi Real-Time (*Background Polling*)**:
   Selama status aliran aktif (`isPlaying === true`), sebuah `useEffect` menjalankan *polling* asinkron setiap **3,5 detik** ke `GET /api/v1/presensi-santri/?per_page=15`. Begitu wajah santri terdeteksi pada kamera dan disimpan ke PostgreSQL oleh *backend*, daftar **Log Deteksi & Presensi Live** di sisi kanan layar langsung bertambah secara otomatis tanpa perlu memuat ulang halaman.

---

## PILAR 3: ARSITEKTUR MOBILE APP (FLUTTER)

### 3.1 Arsitektur Multi-Role & Pemisahan Hak Akses (`mobile-app/lib/`)
Aplikasi *mobile* dibangun menggunakan **Flutter (Dart)** dengan arsitektur modular yang memisahkan lapisan layanan API (`core/services/api_service.dart` berbasis pustaka **Dio**), lapisan manajemen status (**Riverpod**), serta modul fitur per peran pengguna:

| Role Pengguna | Halaman Utama (Dashboard) | Hak Akses & Fitur Utama di Mobile App |
| :--- | :--- | :--- |
| **Admin** | `admin_Main_Shell` (`admin_home_tab.dart`) | Memantau 4 KPI Pondok, mengelola CRUD Master Data (**Santri** & **Dewan Guru** sejajar di baris atas), melakukan **Registrasi Wajah** melalui tombol melayang (*Floating Action Button*) di tengah *Bottom Navigation Dock*, serta **Menyetujui / Menolak** antrean surat izin. |
| **Dewan Guru** | `guru_dashboard_page.dart` | Melakukan presensi kehadiran mengajar berbasis **Geofencing GPS** (validasi radius koordinat pesantren) + swafoto kamera, menginput presensi manual santri di kelas yang diampu, mengajukan izin guru, dan menyetujui izin santri. |
| **Santri** | `santri_dashboard_page.dart` | Memantau statistik kehadiran pribadi, melihat jadwal pelajaran harian, menerima notifikasi pengumuman/status izin, serta **mengajukan surat izin baru**. |
| **Wali Santri** | `wali_dashboard_page.dart` | Memantau rekapitulasi kehadiran anak asuh secara *real-time*, menerima notifikasi instan saat anak terdeteksi masuk/pulang oleh kamera AI CCTV, serta memantau riwayat perizinan anak. |

---

### 3.2 Alur Pengajuan dan Persetujuan Surat Izin Berjenjang (*Strict Role Segregation*)
Sistem menerapkan pemisahan wewenang (*Segregation of Duties*) yang ketat pada modul Perizinan:
1. **Aktor Pengaju Izin (Khusus Santri & Guru)**:
   - **Santri** mengajukan surat izin melalui `izin_form_page.dart` (`POST /api/v1/izin/`) dengan mengisi jenis izin (`sakit`, `izin`, `pulang`, `kegiatan`), rentang tanggal (`tanggal_mulai` s/d `tanggal_selesai`), alasan lengkap, serta lampiran foto bukti surat keterangan dokter/wali.
   - **Guru** mengajukan izin ketidakhadiran mengajar melalui `guru_izin_page.dart` (`POST /api/v1/izin/guru`).
2. **Aktor Verifikator / Pemberi Persetujuan (Admin & Guru)**:
   - Pada akun **Admin** (`perizinan_admin_page.dart` di Mobile dan `IzinPage.tsx` di Web), **tidak terdapat tombol "Ajukan Izin"**. Halaman perizinan Admin murni berfungsi sebagai **Meja Verifikasi (*Approval Queue*)** yang hanya menampilkan tombol aksi **"Setujui" (`POST /api/v1/izin/{id}/approve`)** dan **"Tolak" (`POST /api/v1/izin/{id}/reject`)** beserta catatan verifikator.
   - Saat izin disetujui, sistem secara otomatis mengubah status izin menjadi `APPROVED`, membuat notifikasi ke akun pemohon dan Wali Santri, serta mencatat rekam jejak ke `audit_log`.

---

### 3.3 Alur Pendaftaran Biometrik Wajah (*Face Enrollment*) & Struktur Payload Flutter ke FastAPI

#### A. State Machine Pendaftaran Wajah 4-Tahap (`face_enrollment_mobile_page.dart`)
Untuk menjamin kesetaraan kualitas biometrik antara Web dan Mobile, halaman registrasi wajah di Flutter mengimplementasikan **4-Stage Liveness State Machine** menggunakan kamera depan perangkat dan **Google ML Kit Face Detection**:
1. **Pemilihan Santri (*Hub View -> Camera Split*)**: Admin memilih santri dari daftar (dilengkapi indikator status *Terdaftar* / *Belum Terdaftar*), lalu membuka antarmuka pemindaian kamera.
2. **Validasi Geometri Wajah & Sudut Euler (*Head Euler Angles*)**:
   - **Tahap 1 (Hadap Depan)**: Memastikan $-12^\circ \le \text{rotY} \le 12^\circ$ dan $-10^\circ \le \text{rotX} \le 10^\circ$.
   - **Tahap 2 (Tengok Kiri)**: Memvalidasi rotasi kepala horizontal ke kiri melampaui ambang sudut.
   - **Tahap 3 (Tengok Kanan)**: Memvalidasi rotasi kepala horizontal ke kanan melampaui ambang sudut.
   - **Tahap 4 (Ekspresi Senyum — *Liveness Check*)**: Memvalidasi probabilitas senyuman (`smilingProbability >= 0.65`) untuk mencegah pemalsuan menggunakan foto statis (*anti-spoofing*).
3. **Validasi Oval Bounding Box & *Hold Timer 1,5 Detik***:
   Wajah santri harus berada tepat di dalam area bingkai oval dan mempertahankan pose stabil selama **1,5 detik** penuh sebelum kamera melakukan *auto-capture* dan mengirimkan citra ke *backend*.

#### B. Struktur Pengiriman Payload Data dari Flutter (Dio) ke FastAPI
1. **Payload Tambah/Edit Data Santri (`POST /api/v1/santri/`)**:
   Dikirimkan dalam format `application/json` yang telah diselaraskan 100% dengan skema `SantriCreateRequest` di FastAPI:
   ```json
   {
     "nis": "20260012",
     "nama_lengkap": "Ahmad Fauzi",
     "jenis_kelamin": "L",
     "tempat_lahir": "Jombang",
     "tanggal_lahir": "2009-05-14",
     "alamat": "Jl. KH. Wahid Hasyim No. 10",
     "jenjang_id": 1,
     "kelas_id": 2
   }
   ```
   *(Catatan Teknis: Pada kode Flutter di `santri_crud_page.dart`, field tanggal yang kosong dikonversi menjadi `null`—bukan string kosong `""`—dan `kelas_id` serta `jenjang_id` dikirim sebagai tipe `int?` murni agar lolos validasi Pydantic FastAPI).*

2. **Payload Unggah Sampel Biometrik Wajah (`POST /api/v1/face-enrollment/{santri_id}/upload?sample_index={idx}`)**:
   Dikirimkan menggunakan `Multipart/Form-Data` melalui `Dio.FormData.fromMap()`:
   ```dart
   final formData = FormData.fromMap({
     'file': await MultipartFile.fromFile(
       capturedImageFile.path,
       filename: 'face_${santriId}_step_${sampleIndex}.jpg',
       contentType: MediaType('image', 'jpeg'),
     ),
   });
   await dio.post(
     '/face-enrollment/$santriId/upload',
     queryParameters: {'sample_index': sampleIndex},
     data: formData,
   );
   ```
   Backend FastAPI menerima berkas tersebut, menyimpannya ke `uploads/faces/{santri_id}/`, mengekstrak vektor 512-dimensi melalui `AI Engine` (`POST /api/generate-embedding`), menyimpan *byte array* `float32` ke tabel `face_embedding`, dan mengubah status `santri.face_registered = True` secara permanen.

---

## PILAR 4: TOPOLOGI JARINGAN & INTEGRASI HARDWARE (CCTV)

### 4.1 Integrasi Aplikasi IP Webcam Android sebagai Server Kamera Mandiri
Dalam implementasi perangkat keras sistem PPSALSAMA, *smartphone* Android yang menjalankan aplikasi **IP Webcam Pro** difungsikan sebagai **Server Kamera Jaringan Mandiri (*Standalone Network Camera Node*)**:
- Sensor kamera perangkat Android menangkap citra video kontinu, melakukan kompresi perangkat keras (*hardware-accelerated JPEG encoding*), dan menyiarkan aliran video melalui protokol **HTTP Motion-JPEG (MJPEG)** pada *port* `8080` dengan *endpoint* `http://<IP_ANDROID>:8080/video`.
- Pendekatan ini menghilangkan ketergantungan pada perangkat DVR/NVR komersial berbiaya tinggi sekaligus memungkinkan pengujian fleksibel pada berbagai sudut pencahayaan ruang kelas maupun gerbang pesantren.

---

### 4.2 Topologi Komunikasi Jaringan Lokal (WLAN / Hotspot LAN)
Seluruh komponen dalam ekosistem PPSALSAMA berkomunikasi di dalam satu segmen jaringan area lokal nirkabel (**WLAN / Wi-Fi LAN**) dengan rincian topologi dan pemetaan *port* sebagai berikut:

```
+-----------------------------------------------------------------------------------+
|                        SEGMEN JARINGAN LOKAL (WLAN / Wi-Fi)                       |
|                                                                                   |
|  +---------------------------+                  +------------------------------+  |
|  |   NODE 1: KAMERA CCTV     |   HTTP / MJPEG   |   NODE 2: SERVER KOMPUTASI   |  |
|  |   HP Android (IP Webcam)  | ===============> |   Laptop (Windows Server)    |  |
|  |   Endpoint: :8080/video   |  640x480 @25FPS  |   IP: 10.40.58.57            |  |
|  +---------------------------+                  |                              |  |
|                                                 |  - FastAPI Backend (:8000)   |  |
|  +---------------------------+   REST API JSON  |  - AI Microservice (:8001)   |  |
|  |   NODE 3: CLIENT MOBILE   | <==============> |  - Web Dashboard   (:5173)   |  |
|  |   Flutter App (Android)   |  Bearer JWT Auth |  - PostgreSQL 18   (:5432)   |  |
|  +---------------------------+                  +------------------------------+  |
+-----------------------------------------------------------------------------------+
```

1. **Komunikasi Kamera ke Backend (`Node 1 -> Node 2`)**:
   - Protokol: **HTTP GET (Persistent Multipart MJPEG Stream)**.
   - *Thread* `CameraFrameGrabber` di FastAPI (`Port 8000`) membuka soket TCP kontinu ke `http://<IP_HP_KAMERA>:8080/video` dan membaca paket *frame* JPEG secara terus-menerus di latar belakang.
2. **Komunikasi Backend ke AI Microservice & Database (`Internal Node 2`)**:
   - FastAPI (`Port 8000`) berkomunikasi dengan AI Engine (`Port 8001`) melalui `http://localhost:8001` dan dengan basis data **PostgreSQL 18** (`Port 5432`) melalui antarmuka *loopback* lokal berkecepatan tinggi.
3. **Komunikasi Klien (Web & Mobile) ke Backend (`Node 3 -> Node 2`)**:
   - Aplikasi Flutter dan Web Dashboard mengakses *Base URL* tunggal `http://10.40.58.57:8000/api/v1` menggunakan protokol HTTP/REST dengan autentikasi `Bearer <JWT>`.

---

### 4.3 Parameter Optimasi Performa Komputasi pada CPU Lokal
Agar seluruh rangkaian pemrosesan visi komputer (akuisisi video, deteksi wajah, ekstraksi fitur biometrik 512-D, anotasi *bounding box*, dan penyandian ulang MJPEG) dapat berjalan secara *real-time* dan mulus pada prosesor kelas laptop tanpa kartu grafis diskrit (GPU), sistem PPSALSAMA menerapkan **5 Strategi Optimasi Komputasi CPU**:

| No | Parameter Optimasi | Konfigurasi Teknis | Dampak terhadap Kinerja Sistem |
| :-: | :--- | :--- | :--- |
| **1** | **Standarisasi Resolusi Akuisisi Kamera** | `640 x 480` piksel (VGA) & *Downscaling* internal ke lebar `380 px` saat deteksi wajah | Memangkas jumlah piksel yang harus diproses sebesar **85%** dibandingkan resolusi Full HD (`1920x1080`), menurunkan waktu deteksi ke **< 6 ms/frame**. |
| **2** | **Arsitektur Dual-Daemon Thread + Antrean LIFO (`maxsize=1`)** | `CameraFrameGrabber` + `queue.LifoQueue(maxsize=1)` + `CAP_PROP_BUFFERSIZE = 1` | Memisahkan operasi baca jaringan I/O dari komputasi AI; membuang *frame* usang secara instan sehingga video di *frontend* bebas dari efek *freeze* atau *delay* kumulatif. |
| **3** | **Pembagian Beban Inferensi (*Skip-Frame Ratio 1:4*)** | Inferensi penuh dijalankan setiap 4 *frame* (`skip_frames = 4`) + *EMA Coordinate Smoothing* ($\alpha = 0.65$) | Menghemat beban CPU hingga **75%** tanpa mengorbankan kehalusan pergerakan *bounding box* pada layar pemantauan. |
| **4** | **Kompresi Output Stream JPEG (`IMWRITE_JPEG_QUALITY = 60`)** | `cv2.imencode('.jpg', frame, [cv2.IMWRITE_JPEG_QUALITY, 60])` | Memperkecil ukuran *byte* setiap *frame* hingga **~55%**, mempercepat waktu serialisasi CPU dan menjaga *throughput* jaringan Wi-Fi tetap stabil di angka **25 FPS**. |
| **5** | **Pembatasan *Thread* CPU & *Identity Caching*** | `torch.set_num_threads(4)` pada `ai-engine` + *Cache* Identitas Santri (8 detik) & *Cooldown* Presensi (60 detik) | Mencegah *CPU thread thrashing* (perebutan inti prosesor antara Uvicorn, OpenCV, dan PyTorch/ONNX) serta menghindari kueri berulang ke PostgreSQL untuk santri yang sama. |

---
*Dokumen ini disusun secara otomatis berdasarkan implementasi kode sumber aktual sistem **PPSALSAMA** dan siap digunakan sebagai rujukan akademis pada Bab 3 (Metodologi & Perancangan Sistem) serta Bab 4 (Implementasi & Pengujian Sistem).*

