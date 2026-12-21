# LAPORAN UTS — SISTEM INFORMASI MANAJEMEN PESANTREN BERBASIS AI
## *PPSALSAMA AI System* — Dokumentasi Teknis Komprehensif

> **MODE UJIAN:** Dokumen ini 100% berbasis pembacaan source code nyata. Setiap fitur yang dicantumkan telah diverifikasi keberadaan kodenya. Fitur yang belum lengkap/fungsional secara eksplisit diberi label **[STATUS: ...]**.

---

## BAGIAN 1 — ARSITEKTUR & TEKNOLOGI

### 1.1 Gambaran Arsitektur Sistem

Sistem ini menggunakan arsitektur **tiga lapis (Three-Tier)** dengan tambahan satu layanan AI independen:

```
┌────────────────────────────────────────────────────────────────────┐
│  LAYER PRESENTASI                                                   │
│  ┌──────────────────────┐    ┌────────────────────────────────┐    │
│  │  Mobile App (Flutter)│    │  Web Dashboard (React + Vite)  │    │
│  │  Versi SDK: ^3.12.0  │    │  React 19.3.1 + TypeScript 6.0 │    │
│  └──────────┬───────────┘    └───────────────┬────────────────┘    │
│             │  HTTP/REST (Dio/Axios)          │                     │
└─────────────┼───────────────────────────────-┼─────────────────────┘
              │                                │
┌─────────────▼────────────────────────────────▼─────────────────────┐
│  LAYER APLIKASI (Backend API)                                        │
│  FastAPI >= 0.115.0 | Uvicorn >= 0.30.0 | Python                   │
│  Pydantic >= 2.10.0 | python-jose >= 3.3.0 (JWT HS256)             │
│  PORT 8000  |  async/await (fully asynchronous)                     │
└─────────────────────────────┬────────────────────────────────────--─┘
                              │ SQLAlchemy Async ORM (asyncpg)
┌─────────────────────────────▼──────────────────────────────────────┐
│  LAYER DATA                                                          │
│  PostgreSQL | 18 Tabel | asyncpg >= 0.30.0 | Alembic (Migrations)  │
└────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────┐
│  LAYANAN AI TERPISAH (Microservice)                                  │
│  AI Engine — PORT 8001                                               │
│  YOLOv8 (ultralytics >= 8.3.0) | ArcFace 512-d | OpenCV >= 4.10.0 │
│  PyTorch >= 2.2.0 + Torchvision >= 0.17.0 | ONNX Runtime           │
└─────────────────────────────────────────────────────────────────────┘
```

### 1.2 Stack Teknologi Backend (dari `requirements.txt`)

| Kategori | Paket | Versi Min |
|---|---|---|
| Framework Web | FastAPI | >= 0.115.0 |
| ASGI Server | Uvicorn[standard] | >= 0.30.0 |
| Validasi Data | Pydantic + Pydantic-Settings | >= 2.10.0 |
| Database ORM | SQLAlchemy (async) | >= 2.0.36 |
| DB Driver (Async) | asyncpg | >= 0.30.0 |
| DB Driver (Sync) | psycopg2-binary | >= 2.9.10 |
| Migrasi DB | Alembic | >= 1.14.0 |
| Auth JWT | python-jose[cryptography] | >= 3.3.0 |
| Hash Password | bcrypt | >= 4.0.0 |
| HTTP Client | httpx | >= 0.28.0 |
| Upload File | aiofiles | >= 24.1.0 |
| Pemrosesan Gambar | Pillow | >= 10.4.0 |
| Computer Vision | OpenCV-python | >= 4.10.0 |
| Object Detection | Ultralytics (YOLOv8) | >= 8.3.0 |
| Deep Learning | PyTorch + Torchvision | >= 2.2.0 |
| Logging | Loguru | >= 0.7.2 |
| Testing | pytest + pytest-asyncio | >= 8.0.0 |
| Zona Waktu | pytz | >= 2024.1 |

### 1.3 Stack Teknologi Mobile App Flutter (dari `pubspec.yaml`)

| Kategori | Paket | Versi |
|---|---|---|
| Flutter SDK | Flutter | ^3.12.0 |
| State Management | provider | ^6.1.2 |
| HTTP Client | dio | ^5.7.0 |
| Penyimpanan JWT | flutter_secure_storage | ^9.2.2 |
| GPS/Lokasi | geolocator | ^13.0.2 |
| Kamera | camera + image_picker | ^0.12.2 / ^1.1.2 |
| Notifikasi Lokal | flutter_local_notifications | ^18.0.1 |
| AI Deteksi Wajah | google_mlkit_face_detection | ^1.0.1 |
| Stream MJPEG | mjpeg_stream | ^1.0.1 |
| Format Tanggal | intl | ^0.19.0 |
| Cache Gambar | cached_network_image | ^3.4.1 |
| Konektivitas | connectivity_plus | ^6.1.0 |
| Penyimpanan Lokal | shared_preferences | ^2.3.3 |
| Font | google_fonts | ^6.2.1 |
| UI Progress | percent_indicator + shimmer | ^4.2.4 / ^3.0.0 |

### 1.4 Stack Teknologi Web Dashboard React (dari `package.json`)

| Kategori | Paket | Versi |
|---|---|---|
| Framework UI | React + React-DOM | ^19.3.1 |
| Build Tool | Vite | ^8.3.4 |
| Bahasa | TypeScript | ~6.0.3 |
| Linter | Oxlint | ^1.88.0 |
| Ikon UI | lucide-react | ^1.61.0 |
| AI Face Browser | @vladmandic/face-api | ^1.7.15 |
| HTTP Client | Axios (melalui service layer) | - |

> **Catatan:** Web Dashboard **tidak menggunakan** library routing pihak ketiga (React Router). Navigasi diimplementasikan secara custom dengan state management native React.

### 1.5 Pola Komunikasi

- **REST API:** Semua komunikasi data antara frontend (mobile/web) dan backend menggunakan protokol HTTP/REST dengan format JSON.
- **WebSocket:** Tersedia satu endpoint WebSocket (`/api/v1/notifikasi/ws` dan `/api/v1/notifikasi/ws/{user_id}`) untuk notifikasi *real-time*. **[STATUS: Infrastruktur WebSocket sudah ada di backend (`NotificationConnectionManager`), namun frontend mobile dan web saat ini menggunakan HTTP polling periodik, bukan koneksi WebSocket aktif.]**
- **MJPEG Stream:** Aliran video CCTV dikirimkan sebagai streaming HTTP MJPEG (`multipart/x-mixed-replace`) dari backend ke frontend.
- **JWT Authentication:** Semua endpoint (kecuali `/auth/login` dan `/auth/register`) dilindungi dengan JSON Web Token (HS256). Token disimpan di `flutter_secure_storage` (mobile) dan localStorage (web).

---

## BAGIAN 2 — DAFTAR PERAN (ROLE) SISTEM

Peran sistem didefinisikan dalam tabel `roles` di database dan konfigurasi seed. Berikut peran yang terkonfirmasi dari kode:

| ID Peran (dalam DB/JWT) | Alias yang Dikenali Sistem | Deskripsi |
|---|---|---|
| `admin` | `admin` | Akses penuh ke seluruh sistem |
| `guru` | `guru`, `dewan_guru` | Guru/Pengajar pesantren |
| `santri` | `santri`, `santri_putra`, `santri_putri` | Siswa/Santri pesantren |
| `wali_santri` | `wali`, `wali_santri` | Orang tua/Wali santri |

> **Catatan Teknis:** Sistem menggunakan pengecekan role dengan `role.lower()` dan mendukung alias (`dewan_guru` diperlakukan sama dengan `guru`; `wali` diperlakukan sama dengan `wali_santri`). Alias ini ditangani secara konsisten di setiap endpoint backend.

---

## BAGIAN 3 — INVENTARIS FITUR PER ROLE

### 3.1 Role: ADMIN

#### Halaman & Fitur Mobile App:
| Fitur | File | Status |
|---|---|---|
| Dashboard Admin + Statistik Real-time | `admin/admin_dashboard.dart` | ✅ Fungsional |
| Monitoring Presensi Santri (Semua Kelas) | `admin/admin_monitoring_presensi_page.dart` | ✅ Fungsional |
| Manajemen Pengguna (CRUD Users) | `admin/admin_user_manajemen_page.dart` | ✅ Fungsional |
| Approval Akun Baru (Pending Users) | `admin/admin_approval_page.dart` | ✅ Fungsional |
| Konfigurasi & Monitor Kamera CCTV | `admin/admin_camera_page.dart` | ✅ Fungsional |
| Registrasi Wajah Santri (Face Enrollment) | `admin/face_enrollment_mobile_page.dart` | ✅ Fungsional |
| Halaman CCTV Live (monitor stream) | `cctv/cctv_monitoring_page.dart` | ✅ Fungsional |
| Audit Log (riwayat aksi sistem) | `audit_log_page.dart` | ✅ Fungsional |
| AI Assistant (Chatbot Admin) | `ai_assistant/ai_assistant_page.dart` | ✅ Fungsional |
| Master Data Santri (CRUD) | `crud/santri_crud_page.dart` | ✅ Fungsional |
| Master Data Guru (CRUD) | `crud/guru_crud_page.dart` | ✅ Fungsional |
| Master Data Wali Santri (CRUD) | `crud/wali_crud_page.dart` | ✅ Fungsional |
| Master Data Kelas | `crud/kelas_crud_page.dart` | ✅ Fungsional |
| Laporan & Ekspor (CSV/PDF) | `laporan/laporan_page.dart` | ✅ Fungsional |

#### Halaman & Fitur Web Dashboard:
| Fitur | File | Status |
|---|---|---|
| Dashboard Statistik Global | `DashboardHome.tsx` | ✅ Fungsional |
| Monitoring Presensi Real-time | `MonitoringPresensiPage.tsx` | ✅ Fungsional |
| Data Santri (CRUD) | `DataSantri.tsx` | ✅ Fungsional |
| Data Guru (CRUD) | `DataGuru.tsx` | ✅ Fungsional |
| Data Wali Santri (CRUD + Link ke Santri) | `DataWali.tsx` | ✅ Fungsional |
| Halaman CCTV Live (Stream MJPEG + Log) | `CCTVLivePage.tsx` | ✅ Fungsional |
| Registrasi Wajah Santri (Browser WebCam) | `FaceEnrollmentPage.tsx` | ✅ Fungsional |
| Konfigurasi Kamera CCTV | `KameraConfigPage.tsx` | ✅ Fungsional |
| Approval Akun Baru | `ApprovalAkunPage.tsx` | ✅ Fungsional |
| Manajemen User | `UserManajemenPage.tsx` | ✅ Fungsional |
| Jadwal KBM (CRUD) | `JadwalPage.tsx` | ✅ Fungsional |
| Kelas & Mata Pelajaran (CRUD) | `KelasMapelPage.tsx` | ✅ Fungsional |
| Laporan Statistik & Ekspor | `LaporanStatistikPage.tsx` | ✅ Fungsional |
| Perizinan & Surat Izin | `PerizinanPage.tsx` | ✅ Fungsional |
| Keuangan & SPP | `KeuanganSPPPage.tsx` | ✅ Fungsional |
| Prestasi & Poin Kedisiplinan | `PrestasiPoinPage.tsx` | ✅ Fungsional |
| Audit Log | `AuditLogPage.tsx` | ✅ Fungsional |
| Notifikasi & Broadcast | `NotifikasiPage.tsx` | ✅ Fungsional |
| Pengaturan Sistem | `PengaturanSistemPage.tsx` | ✅ Fungsional |

---

### 3.2 Role: GURU (Dewan Guru)

#### Halaman & Fitur Mobile App:
| Fitur | File | Status |
|---|---|---|
| Dashboard Guru + Ringkasan Kelas | `guru/guru_dashboard.dart` | ✅ Fungsional |
| Presensi Mandiri Guru (GPS + Selfie) | `guru/presensi_mandiri_page.dart` | ✅ Fungsional |
| Rekap Presensi Santri (Kelas Ampu) | `guru/rekap_santri_page.dart` | ✅ Fungsional |
| Jadwal KBM Mengajar | `guru/jadwal_page.dart` | ✅ Fungsional |
| Profil & Edit Data Guru | `guru/guru_profile_page.dart` | ✅ Fungsional |
| Halaman Notifikasi Guru | `guru/guru_notifikasi_page.dart` | ✅ Fungsional |
| AI Assistant (Konteks Kelas Ampu) | `ai_assistant/ai_assistant_page.dart` | ✅ Fungsional |
| Registrasi Wajah Santri (Kelas Ampu) | `face/face_enrollment_hub_page.dart` | ✅ Fungsional |

#### Fitur Backend Guru yang Dikonfirmasi Fungsional:
- **Geofencing GPS Haversine:** Endpoint `POST /presensi-guru/` memvalidasi koordinat GPS guru terhadap titik koordinat pesantren (`PESANTREN_LATITUDE=-7.2575`, `PESANTREN_LONGITUDE=112.7521`) menggunakan formula Haversine. Radius toleransi: **250 meter** (dari `config.py`). Jika guru berada di luar radius, request ditolak dengan HTTP 400.
- **Batas Waktu Keterlambatan:** Jam batas tepat waktu adalah **07:15:00 WIB** (dari `JAM_MASUK_TOLERANSI` di `config.py`). Status otomatis `TERLAMBAT` jika melewati jam ini.
- **RBAC Kelas Ampu:** Guru hanya dapat melihat data presensi santri di kelas yang tercatat dalam tabel `jadwal` dengan `guru_id` yang sesuai.

---

### 3.3 Role: SANTRI

#### Halaman & Fitur Mobile App:
| Fitur | File | Status |
|---|---|---|
| Dashboard Santri + Status Presensi Hari Ini | `santri/santri_dashboard.dart` | ✅ Fungsional |
| Riwayat Presensi Diri Sendiri | `academic/academic_grades_page.dart` (presensi tab) | ✅ Fungsional |
| Jadwal Pelajaran Kelas | `guru/jadwal_page.dart` | ✅ Fungsional |
| Nilai Akademik & Ujian (Diri Sendiri) | `academic/academic_grades_page.dart` | ✅ Fungsional |
| Teman Sekelas & Guru Pengampu | `santri/teman_guru_page.dart` | ✅ Fungsional |
| Perizinan (Ajukan & Lihat Status) | `perizinan/perizinan_page.dart` | ✅ Fungsional |
| Kalender & Agenda | `kalender/kalender_page.dart` | ✅ Fungsional |
| AI Assistant (Konteks Data Pribadi) | `ai_assistant/ai_assistant_page.dart` | ✅ Fungsional |
| Notifikasi | `notifikasi/notifikasi_page.dart` | ✅ Fungsional |
| Keuangan / SPP (Diri Sendiri) | `keuangan/keuangan_spp_page.dart` | ✅ Fungsional |
| Registrasi Wajah Diri (Self-Enrollment) | `face/face_enrollment_mobile_page.dart` | ✅ Fungsional |

---

### 3.4 Role: WALI SANTRI

#### Halaman & Fitur Mobile App:
| Fitur | File | Status |
|---|---|---|
| Dashboard Wali + Info Anak | `wali/beranda_wali_page.dart` / `wali/wali_dashboard.dart` | ✅ Fungsional |
| Pantau Presensi Anak (Hanya Anak Sendiri) | `wali/rekap_wali_page.dart` | ✅ Fungsional |
| Rekap Nilai Akademik Anak (Hanya Anak Sendiri) | `academic/academic_grades_page.dart` | ✅ Fungsional |
| Jadwal Pelajaran Anak | `guru/jadwal_page.dart` | ✅ Fungsional |
| Ajukan Surat Izin/Jemput Anak | `perizinan/perizinan_page.dart` | ✅ Fungsional |
| Teman Sekelas Anak | `santri/teman_guru_page.dart` | ✅ Fungsional |
| Notifikasi (Anak Masuk/Belum Hadir) | `wali/notifikasi_wali_page.dart` | ✅ Fungsional |
| AI Assistant (Konteks Anak Wali) | `ai_assistant/ai_assistant_page.dart` | ✅ Fungsional |
| Profil Wali | `wali/wali_profile_page.dart` | ✅ Fungsional |
| Keuangan / SPP Anak | `keuangan/keuangan_spp_page.dart` | ✅ Fungsional |
| Prestasi & Poin Anak | `prestasi/prestasi_poin_page.dart` | ✅ Fungsional |

#### Halaman & Fitur Web Dashboard (Role Wali):
| Fitur | File | Status |
|---|---|---|
| Dashboard Wali (Info Anak & Presensi) | `WaliDashboardHome.tsx` | ✅ Fungsional |
| Halaman Santri (Profil Anak) | `SantriPage.tsx` | ✅ Fungsional |
| Halaman Teman Sekelas | `TemanGuruPage.tsx` | ✅ Fungsional |

---

## BAGIAN 4 — KEAMANAN, PRIVASI DATA & IMPLEMENTASI TEKNIS

### 4.1 Sistem Autentikasi (JWT + Role-Based Access Control)

**Mekanisme Login:**
1. User mengirim `username` + `password` ke `POST /api/v1/auth/login`.
2. Backend memvalidasi password via `bcrypt.verify()`.
3. Backend memeriksa status akun (`UserStatus.ACTIVE`). Akun `PENDING` atau `REJECTED` tidak dapat login.
4. Backend menerbitkan **Access Token** (expire: 30 menit) + **Refresh Token** (expire: 7 hari) dalam format JWT HS256.
5. Payload JWT memuat: `sub` (user_id), `role`, `username`, `exp`.

**Proteksi Endpoint:**
Semua endpoint menggunakan dependency injection FastAPI:
- `allow_admin` — Hanya admin
- `allow_admin_guru` — Admin & Guru
- `allow_all` — Semua role terautentikasi (termasuk santri & wali)

**Approval Akun:**
Registrasi baru menghasilkan akun dengan status `PENDING`. Admin harus menyetujui (`ACTIVE`) atau menolak (`REJECTED`) sebelum user dapat login.

### 4.2 Row-Level Security (RLS) — Dikonfirmasi dari Kode

RLS diimplementasikan di lapisan aplikasi (bukan di level PostgreSQL RLS policy). Setiap endpoint menerapkan filter query berdasarkan role JWT yang dikirim.

#### Contoh Implementasi RLS (dari `presensi_santri.py`):

```python
# Role WALI: Hanya melihat data anak sendiri
elif role in ("wali", "wali_santri"):
    wali_records = (await db.execute(
        select(Wali).where(Wali.user_id == user_id)
    )).scalars().all()
    child_ids = [w.santri_id for w in wali_records if w.santri_id]
    query = query.where(AbsensiSantri.santri_id.in_(child_ids))

# Role SANTRI: Hanya melihat data dirinya sendiri
elif role in ("santri", "santri_putra", "santri_putri"):
    santri_obj = (await db.execute(
        select(Santri).where(Santri.user_id == user_id)
    )).scalar_one_or_none()
    query = query.where(AbsensiSantri.santri_id == santri_obj.id)

# Role GURU: Hanya melihat kelas yang diajarnya
elif role in ("guru", "dewan_guru"):
    guru_kelas_ids = (await db.execute(
        select(Jadwal.kelas_id).where(Jadwal.guru_id == g.id)
    )).scalars().all()
    query = query.where(AbsensiSantri.kelas_id.in_(guru_kelas_ids))
```

RLS yang sama diterapkan secara konsisten di endpoint:
- `presensi_santri.py` ✅
- `nilai.py` / `academic.py` ✅
- `perizinan.py` ✅
- `keuangan.py` ✅
- `prestasi.py` ✅
- `notifikasi.py` ✅
- `ai_assistant.py` ✅

### 4.3 Validasi GPS Geofencing (Presensi Guru)

Implementasi menggunakan **Formula Haversine** murni (tanpa library pihak ketiga) di `presensi_guru.py`:

```python
def calculate_haversine_distance(lat1, lon1, lat2, lon2) -> float:
    R = 6371000.0  # Radius bumi (meter)
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lon2 - lon1)
    a = (math.sin(delta_phi/2.0)**2
         + math.cos(phi1) * math.cos(phi2)
         * math.sin(delta_lambda/2.0)**2)
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))
    return R * c
```

**Parameter Geofencing (dari `config.py`):**
- Koordinat Pesantren: `Lat -7.2575`, `Long 112.7521`
- Radius Toleransi: **250 meter**
- Jam Batas Tepat Waktu: **07:15:00 WIB**
- Jika jarak > 250m → HTTP 400 "Presensi ditolak: Anda berada di luar radius pesantren"

### 4.4 Sistem AI — Face Recognition & Deteksi CCTV

#### Arsitektur AI (Dua Jalur):

**Jalur 1 — AI Engine Microservice (Port 8001):**
Untuk *face enrollment* (pendaftaran wajah), `face_enrollment.py` mengirim foto ke microservice eksternal:
```python
response = await client.post(
    f"{settings.AI_ENGINE_URL}/api/generate-embedding",
    files={"file": (filename, contents, file.content_type)},
)
# Mengekstrak vektor ArcFace 512-dimensi
# L2-normalisasi sebelum disimpan sebagai binary (bytea) ke PostgreSQL
```

**Jalur 2 — ONNX Fallback (In-Process):**
Jika microservice Port 8001 tidak aktif, sistem secara otomatis mencoba fallback ke model ONNX lokal (`InsightFace/buffalo_s/w600k_mbf.onnx`).

**Proses CCTV Real-time (`video_stream.py`):**
- YOLOv8 mendeteksi objek `person` di setiap frame video.
- Dari bounding box `person`, wajah dipotong secara presisi (dahi ke dagu).
- Vektor ArcFace 512-d dihitung per wajah (via microservice atau ONNX fallback).
- Cosine similarity dihitung antara vektor wajah terdeteksi dengan semua vektor terdaftar di database.
- Jika similarity >= threshold → absensi otomatis dicatat ke `absensi_santri`.
- **Circuit Breaker:** Sistem cek microservice setiap 30 detik (maks 20ms). Jika tidak aktif, langsung fallback tanpa blokir.
- **Cooldown:** Setiap santri hanya dapat dideteksi ulang setelah periode cooldown (mencegah duplikasi absensi).

**Aturan Face Enrollment Web (4 Aturan Ketat dari `FaceEnrollmentPage.tsx`):**
1. **Sudut Kepala:** `rotX`, `rotY`, `rotZ` wajib dalam rentang **±5 derajat**
2. **Mata Terbuka:** Probabilitas kedua mata terbuka harus **> 0.85 (85%)**
3. **Jarak Wajah:** Bounding box wajah harus menutupi minimal **60% area oval frame**
4. **Hold Timer:** Pengguna wajib mempertahankan posisi sempurna selama **3.0 detik penuh**

**Aturan Penyimpanan (1 Santri = 1 Vektor):**
Backend menerapkan aturan ketat: saat upload foto baru, **semua embedding lama santri tersebut dihapus** sebelum embedding baru disimpan (`DELETE FROM face_embedding WHERE santri_id = ?`).

### 4.5 Pola Notifikasi

Backend memiliki infrastruktur notifikasi push yang dikirim otomatis ke Wali Santri saat:
- Anak terdeteksi oleh kamera CCTV (tipe: `ANAK_MASUK`)
- Anak belum hadir hingga waktu tertentu (tipe: `ANAK_BELUM_HADIR`)
- Kamera CCTV error (tipe: `KAMERA_ERROR`, dikirim ke Admin)
- Akun baru terdaftar (tipe: `AKUN_BARU`)

**[STATUS: Infrastruktur notifikasi backend (penyimpanan ke tabel `notifikasi`) sudah berfungsi. WebSocket endpoint (`/notifikasi/ws`) sudah ada. Frontend mobile saat ini membaca notifikasi via HTTP polling GET, bukan WebSocket push. Push notification ke perangkat (FCM/APNs) belum diimplementasikan.]**

---

## BAGIAN 5 — STATUS PROGRES & PENILAIAN JUJUR

### 5.1 Tabel Status per Modul

| No | Modul / Fitur | Backend | Mobile App | Web Dashboard | Status Keseluruhan |
|---|---|---|---|---|---|
| 1 | **Autentikasi & Manajemen Akun** | ✅ Lengkap | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 2 | **Presensi Santri (Manual Guru)** | ✅ Lengkap | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 3 | **Presensi Guru (GPS + Selfie)** | ✅ GPS Haversine Fungsional | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 4 | **Registrasi Wajah (Face Enrollment)** | ✅ ArcFace + Fallback ONNX | ✅ MLKit Detection | ✅ face-api.js (4 Aturan Ketat) | ✅ **Fungsional Penuh** |
| 5 | **Deteksi CCTV Real-time (AI Absensi Otomatis)** | ✅ YOLOv8 + ArcFace + Circuit Breaker | ✅ MJPEG View | ✅ MJPEG Proxy + Log | ⚠️ **Bergantung Kamera Fisik** |
| 6 | **Manajemen CCTV (Tambah/Edit/Test Kamera)** | ✅ CRUD + OpenCV Test | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 7 | **Jadwal KBM (Jadwal Mengajar)** | ✅ Lengkap | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 8 | **Nilai Akademik & Ujian** | ✅ RBAC + Filter Lengkap | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 9 | **Laporan & Ekspor (CSV/PDF)** | ✅ CSV + PDF via ReportLab | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 10 | **Perizinan & Surat Izin** | ✅ CRUD + Approval Workflow | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 11 | **Notifikasi** | ✅ Push ke DB + WS Endpoint | ✅ HTTP Polling | ✅ HTTP Polling | ⚠️ **Polling (bukan WS Push)** |
| 12 | **AI Assistant (Chatbot)** | ✅ 4 Role Konteks Berbeda | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 13 | **Keuangan & SPP** | ✅ CRUD + RBAC | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 14 | **Prestasi & Poin Kedisiplinan** | ✅ CRUD + RBAC | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 15 | **Audit Log Sistem** | ✅ Lengkap | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 16 | **Approval Akun (Admin)** | ✅ Lengkap | ✅ Lengkap | ✅ Lengkap | ✅ **Fungsional Penuh** |
| 17 | **Migrasi Database (Alembic)** | ✅ Tersedia | - | - | ✅ **Tersedia** |
| 18 | **WebSocket Push Notifikasi (Real-time)** | ✅ Infrastruktur ada | ❌ Belum digunakan | ❌ Belum digunakan | ⚠️ **Backend Siap, Frontend Belum** |

### 5.2 Ketergantungan Sistem yang Perlu Diketahui Penguji

> [!IMPORTANT]
> **Untuk Demonstrasi:** Sistem membutuhkan beberapa layanan berjalan bersamaan:
> 1. **PostgreSQL** aktif dan terhubung
> 2. **Backend FastAPI** berjalan di `localhost:8000`
> 3. **Web Dashboard** di-serve oleh Vite di `localhost:5173`
> 4. **Kamera / IP Webcam:** Untuk fitur deteksi CCTV otomatis, dibutuhkan kamera IP atau webcam yang dikonfigurasi `stream_url`-nya di dashboard kamera.
> 5. **AI Engine Microservice (opsional):** Port 8001. Jika tidak aktif, sistem secara otomatis menggunakan fallback ONNX in-process (jika model `buffalo_s/w600k_mbf.onnx` tersedia secara lokal).

> [!WARNING]
> **Fitur Deteksi CCTV Otomatis** tidak dapat didemonstrasikan tanpa kamera fisik yang terhubung dengan `stream_url` yang valid. Jika tidak ada kamera, sistem akan mencoba membuka `index 0` (webcam built-in jika ada).

### 5.3 Ringkasan Arsitektur Database

**Total Tabel yang Dikonfirmasi dari `models.py`:** 18 Tabel

| No | Nama Tabel | Keterangan |
|---|---|---|
| 1 | `roles` | Definisi peran sistem |
| 2 | `users` | Data akun pengguna |
| 3 | `jenjang_pendidikan` | Tingkat pendidikan (SMK, MA, MTs, dll.) |
| 4 | `guru` | Profil guru |
| 5 | `santri` | Profil santri (NIS, kelas, status biometrik) |
| 6 | `wali` | Profil wali santri (FK ke santri) |
| 7 | `kelas` | Kelas/rombongan belajar |
| 8 | `mata_pelajaran` | Mata pelajaran / mapel |
| 9 | `jadwal` | Jadwal KBM (guru × kelas × mapel × hari × jam) |
| 10 | `kamera_cctv` | Konfigurasi kamera (stream_url, status, lokasi) |
| 11 | `face_embedding` | Vektor biometrik ArcFace 512-d (binary bytea) |
| 12 | `absensi_santri` | Rekap kehadiran santri (per tanggal, unik) |
| 13 | `absensi_guru` | Rekap kehadiran guru (dengan lat/long GPS) |
| 14 | `notifikasi` | Pesan notifikasi untuk setiap user |
| 15 | `audit_log` | Jejak aktivitas semua aksi sistem |
| 16 | `perizinan` | Surat izin & jemput (approval workflow) |
| 17 | `recognition_events` | Log deteksi AI per frame CCTV |
| 18 | `prestasi_poin` | Catatan prestasi & pelanggaran santri |

> **Catatan:** Tabel `nilai_santri` dan `keuangan_spp` juga terkonfirmasi dari kode endpoint namun belum terindeks dalam komentar header `models.py` (tertulis 14 tabel, padahal aktual 18+).

### 5.4 Poin Teknis Unggulan untuk Presentasi

1. **Fully Asynchronous Backend:** Seluruh operasi database menggunakan `async/await` dengan `asyncpg` dan `SQLAlchemy 2.0 async` — tidak ada operasi blocking yang dapat membekukan server.

2. **AI Fallback Mechanism:** Sistem deteksi wajah memiliki dua jalur (microservice + ONNX lokal) dengan circuit breaker 30 detik — menjamin sistem tetap berjalan meskipun microservice AI tidak aktif.

3. **Idempoten Presensi:** Tabel `absensi_santri` memiliki constraint `UNIQUE(santri_id, tanggal)` yang mencegah pencatatan presensi ganda untuk santri yang sama pada hari yang sama, baik dari deteksi kamera maupun entri manual.

4. **Multi-alias Role:** Sistem mendukung alias role secara otomatis (`dewan_guru` ≡ `guru`, `wali` ≡ `wali_santri`) tanpa perubahan kode di setiap endpoint — cukup di layer pengecekan kondisi.

5. **Laporan Multi-format:** Endpoint laporan mendukung ekspor ke **CSV** dan **PDF** (via `report_pdf.py` / `ReportLab`) untuk rekap presensi santri maupun guru, dengan granularitas: harian, mingguan, bulanan, semester, tahunan, dan rentang kustom.

---

## RINGKASAN EKSEKUTIF

**Nama Sistem:** PPSALSAMA AI System (Sistem Informasi Manajemen Pesantren Berbasis AI)

**Deskripsi Singkat:** Sistem informasi terintegrasi untuk manajemen kehadiran, akademik, dan monitoring santri di lingkungan pesantren, menggunakan kecerdasan buatan (AI) untuk otomatisasi pencatatan kehadiran melalui kamera CCTV dan pengenalan wajah (Face Recognition).

**Platform:** Android Mobile App (Flutter) + Web Dashboard (React) + Backend API (FastAPI/Python) + AI Engine (YOLOv8 + ArcFace)

**Fitur Utama yang Fungsional:**
- ✅ Absensi otomatis berbasis pengenalan wajah CCTV (YOLOv8 + ArcFace 512-d)
- ✅ Validasi GPS Geofencing Haversine untuk presensi guru
- ✅ Dashboard monitoring real-time multi-role (Admin, Guru, Santri, Wali)
- ✅ Laporan & ekspor CSV/PDF rekap presensi dan nilai akademik
- ✅ Manajemen perizinan dengan workflow approval
- ✅ AI Assistant chatbot dengan konteks data berbasis role
- ✅ Row-Level Security ketat: setiap role hanya akses data miliknya

**Keterbatasan yang Jujur Diakui:**
- ⚠️ Notifikasi push real-time (WebSocket) belum aktif di frontend — masih HTTP polling
- ⚠️ Fitur CCTV bergantung pada ketersediaan kamera fisik/IP Webcam
- ⚠️ AI Engine Microservice (Port 8001) sebagai layanan terpisah yang opsional

---

*Dokumen ini dibuat berdasarkan pembacaan source code langsung pada tanggal 16 November 2026.*
*File referensi utama: `backend/app/`, `mobile-app/lib/`, `web-dashboard/src/`*
