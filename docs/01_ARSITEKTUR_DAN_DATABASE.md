# Arsitektur Sistem & Skema Database (ERD 15 Tabel)
**Pesantren AI System — Dokumentasi Teknis Tugas Akhir (Bab 3 & Lampiran)**

---

## 1. Arsitektur Sistem Menyeluruh

Pesantren AI System dirancang menggunakan arsitektur berlapis (*Tiered Modular Architecture*) yang memisahkan beban kerja komputasi berat (AI Inference pada CPU Edge/Server) dengan penyajian data antarmuka pengguna (Web Dashboard & Mobile App) melalui API Gateway terpadu.

```mermaid
graph TB
    subgraph Edge_Hardware ["1. Edge Hardware & Video Ingestion"]
        C1["Kamera CCTV 01<br/>(Gerbang Utama)"]
        C2["Kamera CCTV 02<br/>(Selasar Masjid)"]
        C3["Kamera CCTV 03<br/>(Gedung Ali Putra)"]
        C4["Kamera HP Infinix<br/>(IP Webcam RTSP)"]
    end

    subgraph AI_Engine ["2. AI Vision Engine (Python 3.11 - CPU Intel i3-N305)"]
        Buffer["Bufferless Camera<br/>Stream Reader"]
        YOLO["YOLOv8 Nano<br/>Face/Person Detector<br/>(6.25 MB)"]
        SORT["Deep SORT<br/>Kalman + MobileNet<br/>Multi-Object Tracking"]
        ArcFace["ArcFace buffalo_s<br/>512-d L2 Normalization<br/>Cosine Similarity (>0.55)"]
        Cooldown["AttendanceManager<br/>Multi-Hit (2x) + Cooldown<br/>(Track 120s / Santri 600s)"]
    end

    subgraph Backend_Tier ["3. Backend Core Tier (FastAPI - Python 3.14)"]
        API["FastAPI REST API Gateway<br/>(Uvicorn Host 0.0.0.0:8000)"]
        Auth["JWT Security & RBAC<br/>(Admin, Guru, Wali, Santri)"]
        Geo["Haversine Geofencing<br/>(GPS Validation 250m)"]
        Audit["Audit Trail Logging<br/>& Event Interceptor"]
        AsyncDB["SQLAlchemy 2.0 Async Engine<br/>(asyncpg connection pool)"]
    end

    subgraph Data_Tier ["4. Persistent Data Tier (PostgreSQL 18)"]
        PG[("PostgreSQL 18 Database<br/>'pesantren_ai'<br/>15 Tabel Relasional")]
    end

    subgraph Client_Tier ["5. Client Application Tier"]
        Web["Web Dashboard Admin<br/>React 19 + TypeScript + Vite<br/>(Emerald Modern Design)"]
        Mobile["Mobile App Cross-Platform<br/>Flutter 3.44 + Dart 3.12<br/>(HP Infinix Note 50 Pro)"]
    end

    C1 --> Buffer
    C2 --> Buffer
    C3 --> Buffer
    C4 --> Buffer
    Buffer --> YOLO
    YOLO --> SORT
    SORT --> ArcFace
    ArcFace --> Cooldown
    Cooldown -- "HTTP Async POST" --> API

    API --> Auth
    API --> Geo
    API --> Audit
    Auth --> AsyncDB
    Geo --> AsyncDB
    Audit --> AsyncDB
    AsyncDB --> PG

    Web <-- "REST API (Bearer JWT)" --> API
    Mobile <-- "REST API (Bearer JWT)" --> API
```

---

## 2. Skema Relasi Database (ERD 15 Tabel)

Basis data `pesantren_ai` dirancang dengan normalisasi tingkat ketiga (3NF) guna menjamin konsistensi data, integritas referensial, serta kecepatan query transaksi presensi tinggi.

```mermaid
erDiagram
    ROLES ||--o{ USERS : "memiliki"
    USERS ||--o| GURU : "profil_guru"
    USERS ||--o| WALI : "profil_wali"
    USERS ||--o{ NOTIFIKASI : "menerima"
    USERS ||--o{ AUDIT_LOG : "mencatat"

    KELAS ||--o{ SANTRI : "menampung"
    KELAS ||--o{ JADWAL : "memiliki_jadwal"
    MATA_PELAJARAN ||--o{ JADWAL : "diajarkan_dalam"
    GURU ||--o{ JADWAL : "mengajar"

    SANTRI ||--o{ WALI : "diasuh_oleh"
    SANTRI ||--o{ FACE_EMBEDDING : "vektor_wajah"
    SANTRI ||--o{ ABSENSI_SANTRI : "riwayat_presensi"
    GURU ||--o{ ABSENSI_GURU : "riwayat_presensi"

    KAMERA_CCTV ||--o{ ABSENSI_SANTRI : "mendeteksi"

    ROLES {
        int id PK
        string nama
        string deskripsi
        datetime created_at
    }

    USERS {
        int id PK
        string username UK
        string email UK
        string password_hash
        string nama_lengkap
        string no_telepon
        int role_id FK
        enum status "pending, active, rejected, suspended"
        datetime created_at
        datetime updated_at
    }

    GURU {
        int id PK
        int user_id FK, UK
        string nip UK
        string nama_lengkap
        string spesialisasi
        string alamat
        string no_telepon
    }

    SANTRI {
        int id PK
        string nisn UK
        string nama_lengkap
        enum jenis_kelamin "laki-laki, perempuan"
        int kelas_id FK
        string nama_wali
        string nomor_wali
        string kamar_asrama
        string foto_url
        datetime created_at
    }

    WALI {
        int id PK
        int user_id FK
        int santri_id FK
        string hubungan "ayah, ibu, wali"
        string nomor_wa_aktif
    }

    KELAS {
        int id PK
        string nama_kelas
        string tingkat
        int kapasitas
        string ruangan
    }

    MATA_PELAJARAN {
        int id PK
        string kode_mapel UK
        string nama_mapel
        int sks_jam
    }

    JADWAL {
        int id PK
        int kelas_id FK
        int mapel_id FK
        int guru_id FK
        string hari
        time jam_mulai
        time jam_selesai
        string ruangan
    }

    KAMERA_CCTV {
        int id PK
        string nama
        string lokasi
        string stream_url
        string tipe "rtsp, ip_camera, webcam"
        enum status "active, inactive, error"
        float fps
        boolean is_active
        datetime last_connected
    }

    FACE_EMBEDDING {
        int id PK
        int santri_id FK
        bytea embedding_vector "512-dimensi float32 (2048 B)"
        string angle_tag "frontal, left, right"
        float quality_score
        datetime created_at
    }

    ABSENSI_SANTRI {
        int id PK
        int santri_id FK
        int kelas_id FK
        int kamera_id FK
        date tanggal
        datetime waktu_masuk
        datetime waktu_keluar
        enum status "hadir, terlambat, izin, sakit, tidak_hadir"
        float confidence_score
        float similarity_score
        string lokasi_kamera
        text catatan
        datetime created_at
    }

    ABSENSI_GURU {
        int id PK
        int guru_id FK
        date tanggal
        datetime waktu
        float latitude
        float longitude
        string foto_path
        enum status "hadir, terlambat, izin, sakit, tidak_hadir"
        text catatan
        datetime created_at
    }

    NOTIFIKASI {
        int id PK
        int user_id FK
        string judul
        text pesan
        enum tipe "presensi, sistem, pengumuman, peringatan"
        boolean is_read
        json data_json
        datetime created_at
    }

    AUDIT_LOG {
        int id PK
        int user_id FK
        string action
        string entity_type
        string entity_id
        text detail
        string ip_address
        datetime created_at
    }

    ALEMBIC_VERSION {
        string version_num PK
    }
```

---

## 3. Kamus Data & Spesifikasi 15 Tabel

### 1. `roles`
Menyimpan level hak akses dalam sistem RBAC (*Role-Based Access Control*).
- `id` (SERIAL, PK): Identitas unik peran.
- `nama` (VARCHAR(50), NOT NULL, UNIQUE): Kode peran (`admin`, `guru`, `wali_santri`, `santri`).
- `deskripsi` (VARCHAR(255)): Deskripsi wewenang peran.
- `created_at` (TIMESTAMP): Waktu pembuatan.

### 2. `users`
Akun autentikasi untuk login ke Web Dashboard dan Mobile App.
- `id` (SERIAL, PK): Identitas unik user.
- `username` (VARCHAR(50), UNIQUE, NOT NULL): Nama pengguna login.
- `email` (VARCHAR(100), UNIQUE, NOT NULL): Alamat surel resmi.
- `password_hash` (VARCHAR(255), NOT NULL): Hash kata sandi terenkripsi Bcrypt (12 rounds).
- `nama_lengkap` (VARCHAR(150), NOT NULL): Nama terang pengguna.
- `no_telepon` (VARCHAR(25)): Nomor kontak aktif / WhatsApp.
- `role_id` (INT, FK -> roles.id): Relasi ke peran.
- `status` (VARCHAR(20), DEFAULT 'pending'): Status verifikasi akun (`pending`, `active`, `rejected`, `suspended`).
- `created_at` & `updated_at` (TIMESTAMP): Pencatatan audit waktu.

### 3. `guru`
Profil biodata dewan asatidz / pengajar pesantren.
- `id` (SERIAL, PK): Identitas pengajar.
- `user_id` (INT, UNIQUE, FK -> users.id): Relasi 1-to-1 ke akun pengguna.
- `nip` (VARCHAR(50), UNIQUE): Nomor Induk Pengajar / Pegawai pesantren.
- `nama_lengkap` (VARCHAR(150), NOT NULL): Nama lengkap beserta gelar.
- `spesialisasi` (VARCHAR(100)): Bidang keilmuan / mata pelajaran yang diampu.
- `alamat` (TEXT): Alamat tempat tinggal.
- `no_telepon` (VARCHAR(25)): Nomor handphone untuk koordinasi pengasuhan.

### 4. `santri`
Master data peserta didik pesantren yang dipantau oleh AI CCTV.
- `id` (SERIAL, PK): Identitas santri.
- `nisn` (VARCHAR(20), UNIQUE, NOT NULL): Nomor Induk Santri Nasional.
- `nama_lengkap` (VARCHAR(150), NOT NULL): Nama lengkap santri.
- `jenis_kelamin` (VARCHAR(20)): `laki-laki` atau `perempuan`.
- `kelas_id` (INT, FK -> kelas.id): Rombel kelas santri.
- `nama_wali` (VARCHAR(150)): Nama orang tua / wali.
- `nomor_wali` (VARCHAR(25)): Nomor kontak darurat wali.
- `kamar_asrama` (VARCHAR(100)): Nama asrama dan nomor kamar santri.
- `foto_url` (VARCHAR(255)): Path foto profil santri.
- `created_at` (TIMESTAMP): Tanggal pendaftaran.

### 5. `wali`
Relasi perwalian antara akun orang tua dengan data anak santri (Mendukung multi-anak per wali).
- `id` (SERIAL, PK): Identitas relasi wali.
- `user_id` (INT, FK -> users.id): Akun wali santri.
- `santri_id` (INT, FK -> santri.id): Santri yang diasuh.
- `hubungan` (VARCHAR(50)): `ayah`, `ibu`, atau `wali`.
- `nomor_wa_aktif` (VARCHAR(25)): Nomor WhatsApp untuk push alert presensi.

### 6. `kelas`
Rombongan belajar santri.
- `id` (SERIAL, PK): Identitas rombel.
- `nama_kelas` (VARCHAR(50), NOT NULL): Misal `Kelas 7A (Putra)`.
- `tingkat` (VARCHAR(20)): Jenjang tingkat (1/2/3 atau 7/8/9).
- `kapasitas` (INT): Daya tampung maksimal kelas.
- `ruangan` (VARCHAR(100)): Lokasi ruang belajar (misal `Gedung Ali Lt. 2`).

### 7. `mata_pelajaran`
Daftar kurikulum pelajaran pesantren & formal.
- `id` (SERIAL, PK): Identitas mata pelajaran.
- `kode_mapel` (VARCHAR(20), UNIQUE, NOT NULL): Kode mapel (misal `ARB-101`).
- `nama_mapel` (VARCHAR(100), NOT NULL): Nama kajian/mapel (misal `Nahwu & Shorof`).
- `sks_jam` (INT): Alokasi jam tatap muka per minggu.

### 8. `jadwal`
Jadwal halaqah dan kegiatan belajar mengajar harian.
- `id` (SERIAL, PK): Identitas jadwal.
- `kelas_id` (INT, FK -> kelas.id): Rombel sasaran.
- `mapel_id` (INT, FK -> mata_pelajaran.id): Mata pelajaran.
- `guru_id` (INT, FK -> guru.id): Ustadz pengampu.
- `hari` (VARCHAR(20)): `Senin` s/d `Ahad`.
- `jam_mulai` & `jam_selesai` (TIME): Rentang waktu kegiatan.
- `ruangan` (VARCHAR(100)): Ruang kelas/masjid pelaksanaan.

### 9. `kamera_cctv`
Konfigurasi titik pemantauan kamera gerbang dan lingkungan pondok.
- `id` (SERIAL, PK): Identitas kamera.
- `nama` (VARCHAR(100), NOT NULL): Misal `Kamera 01 — Gerbang Utama`.
- `lokasi` (VARCHAR(150), NOT NULL): Titik fisik pemasangan.
- `stream_url` (VARCHAR(255), NOT NULL): RTSP / HTTP URL video stream.
- `tipe` (VARCHAR(50)): `rtsp`, `ip_camera`, `webcam`.
- `status` (VARCHAR(20)): `active`, `inactive`, `error`.
- `fps` (FLOAT, DEFAULT 25.0): Throughput frame terbaca per detik.
- `is_active` (BOOLEAN, DEFAULT true): Status operasional pipeline AI.
- `last_connected` (TIMESTAMP): Waktu probe koneksi sukses terakhir.

### 10. `face_embedding`
Vektor fitur representasi biometrik wajah santri yang diekstrak oleh ArcFace.
- `id` (SERIAL, PK): Identitas vektor wajah.
- `santri_id` (INT, FK -> santri.id): Santri pemilik wajah.
- `embedding_vector` (BYTEA, NOT NULL): Vektor embedding 512-dimensi float32 dinormalisasi L2 (ukuran tepat 2048 Bytes).
- `angle_tag` (VARCHAR(30)): Sudut pose (`frontal`, `left_tilt`, `right_tilt`).
- `quality_score` (FLOAT): Skor kualitas citra (kecerahan, sharpness Laplacian).
- `created_at` (TIMESTAMP): Waktu registrasi biometrik.

### 11. `absensi_santri`
Pencatatan riwayat presensi santri yang dihasilkan oleh pipeline AI CCTV secara otomatis.
- `id` (SERIAL, PK): Identitas presensi.
- `santri_id` (INT, FK -> santri.id): Santri terdeteksi.
- `kelas_id` (INT, FK -> kelas.id): Rombel santri saat presensi.
- `kamera_id` (INT, FK -> kamera_cctv.id): Kamera yang mendeteksi wajah.
- `tanggal` (DATE, NOT NULL): Tanggal pencatatan.
- `waktu_masuk` (TIMESTAMP): Jam santri terdeteksi pertama kali.
- `waktu_keluar` (TIMESTAMP): Jam santri checkout (jika berlaku).
- `status` (VARCHAR(20)): `hadir`, `terlambat`, `izin`, `sakit`, `tidak_hadir`.
- `confidence_score` (FLOAT): Tingkat keyakinan deteksi YOLOv8 (misal 0.94).
- `similarity_score` (FLOAT): Skor kemiripan Cosine ArcFace terhadap galeri (misal 0.93).
- `lokasi_kamera` (VARCHAR(200)): String lokasi titik gerbang deteksi.
- `catatan` (TEXT): Alasan atau keterangan (jika diinput manual/koreksi).
- `created_at` & `updated_at` (TIMESTAMP): Audit waktu update.

### 12. `absensi_guru`
Pencatatan presensi dewan asatidz berbasis validasi Geofencing GPS dan foto selfie.
- `id` (SERIAL, PK): Identitas presensi guru.
- `guru_id` (INT, FK -> guru.id): Guru yang melakukan check-in.
- `tanggal` (DATE, NOT NULL): Tanggal presensi.
- `waktu` (TIMESTAMP, NOT NULL): Jam presensi masuk.
- `latitude` & `longitude` (FLOAT): Koordinat GPS perangkat saat melakukan presensi.
- `foto_path` (VARCHAR(500)): Path foto selfie verifikasi kehadiran.
- `status` (VARCHAR(20)): `hadir`, `terlambat`, `izin`, `sakit`, `tidak_hadir`.
- `catatan` (TEXT): Catatan ustadz (misal: "Tepat waktu sebelum apel santri").
- `created_at` (TIMESTAMP): Waktu rekaman dibuat.

### 13. `notifikasi`
Pusat pesan notifikasi dan peringatan instan (Push Web & WhatsApp broadcast).
- `id` (SERIAL, PK): Identitas notifikasi.
- `user_id` (INT, FK -> users.id): Penerima pesan.
- `judul` (VARCHAR(150), NOT NULL): Judul alert.
- `pesan` (TEXT, NOT NULL): Rincian pengumuman/informasi presensi.
- `tipe` (VARCHAR(50)): `presensi`, `sistem`, `pengumuman`, `peringatan`.
- `is_read` (BOOLEAN, DEFAULT false): Status pesan telah dibuka.
- `data_json` (JSON): Metadata tambahan (ID santri, jam kehadiran, koordinat).
- `created_at` (TIMESTAMP): Waktu pengiriman.

### 14. `audit_log`
Rekam jejak transparan seluruh aktivitas sistem untuk akuntabilitas institusi.
- `id` (SERIAL, PK): Identitas log.
- `user_id` (INT, FK -> users.id): Pengguna/sistem yang melakukan aksi.
- `action` (VARCHAR(100), NOT NULL): Nama aksi (misal: `AI_ABSENSI_SANTRI`, `VERIFY_USER_ACTIVE`, `BROADCAST_NOTIFICATION`).
- `entity_type` (VARCHAR(50)): Entitas yang diubah (`user`, `santri`, `absensi_santri`, dll.).
- `entity_id` (VARCHAR(50)): ID data target.
- `detail` (TEXT, NOT NULL): Deskripsi detail kronologis kejadian.
- `ip_address` (VARCHAR(50)): Alamat IP perangkat pemanggil.
- `created_at` (TIMESTAMP): Stempel waktu kejadian.

### 15. `alembic_version`
Tabel manajemen migrasi skema database otomatis.
- `version_num` (VARCHAR(32), PK): Hash revisi skema aktif (stamped: `3769f00dfc24`).
