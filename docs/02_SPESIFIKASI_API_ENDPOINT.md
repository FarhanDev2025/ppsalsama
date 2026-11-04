# Spesifikasi Endpoint REST API
**Pesantren AI System — Dokumentasi Teknis Backend (FastAPI)**

---

## 1. Konvensi Umum API

- **Base URL Pengembangan**: `http://localhost:8000/api/v1`
- **Base URL HP Android (Wi-Fi)**: `http://<IP_LAPTOP>:8000/api/v1`
- **Format Pertukaran Data**: `application/json` (Kecuali multipart upload foto/dokumen)
- **Zona Waktu Server**: `Asia/Jakarta (WIB / UTC+7)`
- **Skema Autentikasi**: JSON Web Token (JWT) standar RFC 7519 melalui Header HTTP:
  ```http
  Authorization: Bearer <access_token>
  ```

### Format Standar Respons Sukses & Error
```json
// Respons Standar Error HTTP 400 / 401 / 403 / 404
{
  "detail": "Pesan deskripsi kesalahan yang mudah dipahami klien"
}

// Respons Standar Koleksi Paginasi
{
  "items": [...],
  "total": 120,
  "page": 1,
  "per_page": 20,
  "pages": 6
}
```

---

## 2. Rincian Endpoint per Modul

### 2.1. Modul Autentikasi & Akun (`/auth`)

#### `POST /auth/login`
Autentikasi pengguna dan penerbitan access token + refresh token.
- **Hak Akses**: Publik
- **Request Body**:
  ```json
  {
    "username": "admin",
    "password": "password123"
  }
  ```
- **Response `200 OK`**:
  ```json
  {
    "access_token": "eyJhbGciOi...",
    "token_type": "bearer",
    "refresh_token": "eyJhbGciOi...",
    "user": {
      "id": 1,
      "username": "admin",
      "email": "admin@pesantren.ac.id",
      "nama_lengkap": "Administrator Sistem",
      "role": "admin",
      "role_id": 1,
      "status": "active"
    }
  }
  ```

#### `POST /auth/register`
Pendaftaran akun mandiri untuk calon pengguna dengan status awal `pending`.
- **Hak Akses**: Publik
- **Request Body**:
  ```json
  {
    "username": "ustadz.salman",
    "email": "salman@pesantren.ac.id",
    "password": "password123",
    "nama_lengkap": "Ustadz Salman Al-Farisi, S.Pd.I",
    "no_telepon": "081234567891",
    "role": "guru"
  }
  ```
- **Response `201 Created`**:
  ```json
  {
    "message": "Pendaftaran berhasil. Akun Anda sedang menunggu verifikasi oleh Administrator TU Pesantren.",
    "status": "pending"
  }
  ```

#### `GET /auth/me`
Mengambil data profil pengguna yang sedang login berdasarkan JWT token.
- **Hak Akses**: Authenticated (Bearer Token)
- **Response `200 OK`**: Object identitas user, role, dan profile ID.

---

### 2.2. Modul Data Master Santri (`/santri`)

#### `GET /santri/`
Mengambil daftar santri terdaftar dengan filter kelas, pencarian, dan paginasi.
- **Hak Akses**: Admin, Guru
- **Query Params**: `page` (default 1), `per_page` (default 20), `kelas_id` (opsional), `search` (nama/NISN).
- **Response `200 OK`**:
  ```json
  {
    "items": [
      {
        "id": 1,
        "nisn": "0087654321",
        "nama_lengkap": "Muhammad Fatih Robbani",
        "jenis_kelamin": "laki-laki",
        "kelas_id": 1,
        "kelas_nama": "Kelas 7A (Putra)",
        "kamar_asrama": "Asrama Al-Fatih No. 04",
        "has_embedding": true
      }
    ],
    "total": 342,
    "page": 1
  }
  ```

#### `POST /santri/`
Menambahkan santri baru ke dalam sistem.
- **Hak Akses**: Admin
- **Request Body**:
  ```json
  {
    "nisn": "0087654325",
    "nama_lengkap": "Bilal bin Rabah",
    "jenis_kelamin": "laki-laki",
    "kelas_id": 1,
    "nama_wali": "Bapak Rabah",
    "nomor_wali": "081234567890",
    "kamar_asrama": "Asrama Al-Fatih No. 02"
  }
  ```
- **Response `201 Created`**: Object santri yang baru dibuat.

---

### 2.3. Modul Presensi Santri AI CCTV (`/absensi-santri`)

#### `POST /absensi-santri/`
Endpoint penampung presensi otomatis dari Edge AI Vision Engine (YOLOv8 + ArcFace).
- **Hak Akses**: Admin, AI System Worker
- **Request Body**:
  ```json
  {
    "santri_id": 1,
    "kamera_id": 1,
    "confidence_score": 0.94,
    "similarity_score": 0.93,
    "lokasi_kamera": "Gerbang Utama Pesantren"
  }
  ```
- **Response `201 Created`**:
  ```json
  {
    "id": 8421,
    "santri_id": 1,
    "santri_nama": "Muhammad Fatih Robbani",
    "tanggal": "2026-10-22",
    "waktu_masuk": "2026-10-22T06:48:15",
    "status": "hadir",
    "confidence_score": 0.94,
    "similarity_score": 0.93,
    "lokasi_kamera": "Gerbang Utama Pesantren"
  }
  ```

#### `POST /absensi-santri/manual`
Koreksi kehadiran santri atau penginputan izin/sakit oleh Dewan Guru atau Wali Santri.
- **Hak Akses**: Admin, Guru, Wali
- **Request Body**:
  ```json
  {
    "santri_id": 4,
    "status": "sakit",
    "catatan": "Surat dokter: Istirahat di Klinik Pesantren 2 hari",
    "tanggal": "2026-10-22"
  }
  ```
- **Response `200 OK`**: Record absensi terbaharui beserta catatan riwayat.

#### `GET /absensi-santri/santri/{santri_id}`
Linimasa riwayat presensi santri spesifik (diakses oleh Wali Santri).
- **Hak Akses**: Admin, Guru, Wali bersangkutan
- **Response `200 OK`**: Array log presensi dengan stempel waktu, lokasi CCTV, dan skor ArcFace.

---

### 2.4. Modul Presensi Guru GPS Geofencing (`/presensi-guru`)

#### `POST /presensi-guru/`
Presensi masuk dewan asatidz dengan validasi koordinat GPS Haversine radius 250 meter.
- **Hak Akses**: Guru
- **Request Body**:
  ```json
  {
    "latitude": -7.25750,
    "longitude": 112.75210,
    "catatan": "Tepat waktu sebelum apel halaqah pagi"
  }
  ```
- **Response `201 Created`**:
  ```json
  {
    "id": 105,
    "guru_id": 1,
    "guru_nama": "Ustadz Ahmad Fauzi",
    "tanggal": "2026-10-22",
    "waktu": "2026-10-22T07:12:05",
    "status": "hadir",
    "jarak_meter": 24.5,
    "is_within_radius": true
  }
  ```

#### `POST /presensi-guru/check-in-photo`
Presensi masuk guru disertai unggahan foto selfie verifikasi wajah dari kamera depan HP.
- **Hak Akses**: Guru
- **Content-Type**: `multipart/form-data`
- **Form Fields**: `latitude` (float), `longitude` (float), `foto` (file image/jpeg), `catatan` (string).

---

### 2.5. Modul Verifikasi User & RBAC (`/users`)

#### `GET /users/?status=pending`
Melihat daftar pendaftaran akun Guru atau Wali yang masih berstatus pending.
- **Hak Akses**: Admin
- **Response `200 OK`**:
  ```json
  {
    "items": [
      {
        "id": 101,
        "username": "salman_alfarisi",
        "email": "salman.alfarisi@pesantren.id",
        "nama_lengkap": "Ustadz Salman Al-Farisi, S.Pd.I",
        "role": "guru",
        "status": "pending",
        "phone": "081234567891"
      }
    ],
    "total": 1
  }
  ```

#### `PUT /users/{user_id}/verify`
Aksi persetujuan (*approval*) atau penolakan akun pengguna langsung dari Web/Mobile.
- **Hak Akses**: Admin
- **Request Body**:
  ```json
  {
    "status": "active",
    "catatan": "Berkas kualifikasi guru telah diverifikasi bagian TU"
  }
  ```
- **Response `200 OK`**:
  ```json
  {
    "message": "Akun Ustadz Salman Al-Farisi berhasil diaktifkan."
  }
  ```

---

### 2.6. Modul Kamera CCTV & Probe Koneksi (`/kamera`)

#### `GET /kamera/`
Daftar konfigurasi kamera CCTV dan status operasional real-time.
- **Hak Akses**: Admin
- **Response `200 OK`**: Array konfigurasi kamera, stream URL RTSP, dan FPS throughput.

#### `POST /kamera/{kamera_id}/test`
Menguji konektivitas video stream RTSP/HTTP kamera CCTV secara non-blocking via OpenCV probe.
- **Hak Akses**: Admin
- **Response `200 OK`**:
  ```json
  {
    "connected": true,
    "message": "Kamera berhasil terhubung dan frame 1920x1080 terbaca aman.",
    "fps": 25.0,
    "latency_ms": 42
  }
  ```

---

### 2.7. Modul Notifikasi & Broadcast Pesan (`/notifikasi`)

#### `POST /notifikasi/broadcast`
Mengirimkan notifikasi massal ke seluruh wali santri, dewan guru, atau seluruh pengguna.
- **Hak Akses**: Admin, Guru
- **Request Body**:
  ```json
  {
    "judul": "Libur Awal Ramadhan 1448 H",
    "pesan": "KBM pesantren diliburkan mulai tanggal 28 Februari s/d 4 Maret.",
    "target_role": "all",
    "tipe": "pengumuman"
  }
  ```
- **Response `201 Created`**:
  ```json
  {
    "message": "Broadcast notifikasi berhasil dikirim ke 342 pengguna."
  }
  ```

---

### 2.8. Modul Audit Log Transparansi (`/audit-log`)

#### `GET /audit-log/`
Melihat rekam jejak aktivitas sistem dengan filter multi-kriteria (aksi, user, tanggal).
- **Hak Akses**: Admin
- **Response `200 OK`**:
  ```json
  {
    "items": [
      {
        "id": "log-4892",
        "action": "AI_ABSENSI_SANTRI",
        "entity_type": "absensi_santri",
        "entity_id": "1",
        "detail": "AI Face Recognition mengenali Muhammad Fatih Robbani (Akurasi ArcFace: 94.8%) di Gerbang Utama",
        "ip_address": "192.168.1.101",
        "created_at": "2026-10-22T06:48:15"
      }
    ]
  }
  ```

---

### 2.9. Modul Asisten Cerdas AI (`/ai-assistant`)

#### `POST /ai-assistant/ask`
Konsultasi interaktif seputar presensi santri, evaluasi kedisiplinan, dan jadwal halaqah.
- **Hak Akses**: Authenticated (Admin, Guru, Wali)
- **Request Body**:
  ```json
  {
    "pertanyaan": "Berapa persen tingkat kehadiran santri di Kelas 7A pagi ini?"
  }
  ```
- **Response `200 OK`**:
  ```json
  {
    "pertanyaan": "Berapa persen tingkat kehadiran santri di Kelas 7A pagi ini?",
    "jawaban": "Berdasarkan rekaman kamera AI CCTV gerbang utama hari ini, 95.8% santri Kelas 7A telah hadir tepat waktu sebelum jam 07:00 WIB.",
    "data": {
      "kelas": "Kelas 7A",
      "persentase": 95.8,
      "total_santri": 32,
      "hadir": 30,
      "izin_sakit": 2
    }
  }
  ```
