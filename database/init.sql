-- ============================================================
-- PESANTREN AI SYSTEM - Database Schema (init.sql)
-- PostgreSQL 18
-- Dibuat: 21 Oktober 2026
-- Deskripsi: Schema lengkap untuk 14+ tabel sistem pesantren
-- ============================================================

-- Buat database (jalankan sebagai superuser jika diperlukan)
-- CREATE DATABASE pesantren_ai;
-- \c pesantren_ai;

-- ============================================================
-- EXTENSIONS
-- ============================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";  -- untuk full-text search nama


-- ============================================================
-- DROP TABLES (urutan terbalik karena foreign key)
-- ============================================================
DROP TABLE IF EXISTS audit_log CASCADE;
DROP TABLE IF EXISTS notifikasi CASCADE;
DROP TABLE IF EXISTS absensi_guru CASCADE;
DROP TABLE IF EXISTS absensi_santri CASCADE;
DROP TABLE IF EXISTS face_embedding CASCADE;
DROP TABLE IF EXISTS jadwal CASCADE;
DROP TABLE IF EXISTS kamera_cctv CASCADE;
DROP TABLE IF EXISTS mata_pelajaran CASCADE;
DROP TABLE IF EXISTS wali CASCADE;
DROP TABLE IF EXISTS santri CASCADE;
DROP TABLE IF EXISTS kelas CASCADE;
DROP TABLE IF EXISTS guru CASCADE;
DROP TABLE IF EXISTS users CASCADE;
DROP TABLE IF EXISTS roles CASCADE;


-- ============================================================
-- DROP ENUM TYPES
-- ============================================================
DROP TYPE IF EXISTS userstatus CASCADE;
DROP TYPE IF EXISTS jeniskelamin CASCADE;
DROP TYPE IF EXISTS statuskehadiran CASCADE;
DROP TYPE IF EXISTS harienumemail CASCADE;
DROP TYPE IF EXISTS statuskamera CASCADE;
DROP TYPE IF EXISTS notifikasitipe CASCADE;


-- ============================================================
-- ENUM TYPES
-- ============================================================

-- Status akun pengguna
CREATE TYPE userstatus AS ENUM ('pending', 'active', 'rejected', 'suspended');

-- Jenis kelamin
CREATE TYPE jeniskelamin AS ENUM ('laki-laki', 'perempuan');

-- Status kehadiran
CREATE TYPE statuskehadiran AS ENUM ('hadir', 'terlambat', 'tidak_hadir', 'izin', 'sakit');

-- Hari dalam seminggu
CREATE TYPE harienum AS ENUM ('senin', 'selasa', 'rabu', 'kamis', 'jumat', 'sabtu', 'minggu');

-- Status kamera
CREATE TYPE statuskamera AS ENUM ('active', 'inactive', 'error', 'maintenance');

-- Tipe notifikasi
CREATE TYPE notifikasitipe AS ENUM (
    'akun_baru',
    'kamera_error',
    'jadwal',
    'absensi',
    'anak_masuk',
    'anak_belum_hadir'
);


-- ============================================================
-- TABLE 1: ROLES
-- Daftar role pengguna sistem
-- ============================================================
CREATE TABLE roles (
    id          SERIAL PRIMARY KEY,
    nama        VARCHAR(50) UNIQUE NOT NULL,  -- 'admin', 'guru', 'wali_santri'
    deskripsi   VARCHAR(255),
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE roles IS 'Daftar role/hak akses pengguna sistem';
COMMENT ON COLUMN roles.nama IS 'Nama role: admin, guru, wali_santri';


-- ============================================================
-- TABLE 2: USERS
-- Akun pengguna untuk login sistem
-- ============================================================
CREATE TABLE users (
    id              SERIAL PRIMARY KEY,
    username        VARCHAR(100) UNIQUE NOT NULL,
    email           VARCHAR(255) UNIQUE NOT NULL,
    password_hash   VARCHAR(255) NOT NULL,
    nama_lengkap    VARCHAR(255) NOT NULL,
    no_telepon      VARCHAR(20),
    role_id         INT NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
    status          userstatus NOT NULL DEFAULT 'pending',
    foto_profil     VARCHAR(500),
    otp_code        VARCHAR(10),
    otp_expires_at  TIMESTAMP,
    last_login      TIMESTAMP,
    created_at      TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_users_username    ON users(username);
CREATE INDEX ix_users_email       ON users(email);
CREATE INDEX ix_users_role_status ON users(role_id, status);

COMMENT ON TABLE users IS 'Akun pengguna: Admin, Guru, Wali Santri';
COMMENT ON COLUMN users.status IS 'pending=menunggu verifikasi, active=aktif, rejected=ditolak, suspended=dinonaktifkan';


-- ============================================================
-- TABLE 3: GURU
-- Profil guru (satu guru = satu user)
-- ============================================================
CREATE TABLE guru (
    id              SERIAL PRIMARY KEY,
    user_id         INT UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    nip             VARCHAR(50) UNIQUE,
    nama_lengkap    VARCHAR(255) NOT NULL,
    jenis_kelamin   jeniskelamin NOT NULL,
    tempat_lahir    VARCHAR(100),
    tanggal_lahir   DATE,
    alamat          TEXT,
    no_telepon      VARCHAR(20),
    bidang_studi    VARCHAR(100),
    foto            VARCHAR(500),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE guru IS 'Data profil guru pengajar pesantren';
COMMENT ON COLUMN guru.nip IS 'Nomor Induk Pegawai (opsional)';


-- ============================================================
-- TABLE 6: KELAS
-- Data kelas/rombongan belajar
-- (dibuat sebelum santri karena santri punya FK ke kelas)
-- ============================================================
CREATE TABLE kelas (
    id          SERIAL PRIMARY KEY,
    nama_kelas  VARCHAR(100) UNIQUE NOT NULL,
    tingkat     VARCHAR(50),       -- '1', '2', '3' atau 'Kelas 1 Ula', dll
    kapasitas   INT DEFAULT 30,
    ruangan     VARCHAR(100),
    is_active   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE kelas IS 'Data kelas/rombongan belajar santri';


-- ============================================================
-- TABLE 4: SANTRI
-- Data santri (objek presensi otomatis AI)
-- ============================================================
CREATE TABLE santri (
    id              SERIAL PRIMARY KEY,
    user_id         INT UNIQUE REFERENCES users(id) ON DELETE SET NULL,  -- opsional, santri tidak perlu login
    nis             VARCHAR(50) UNIQUE NOT NULL,
    nama_lengkap    VARCHAR(255) NOT NULL,
    jenis_kelamin   jeniskelamin NOT NULL,
    tempat_lahir    VARCHAR(100),
    tanggal_lahir   DATE,
    alamat          TEXT,
    kelas_id        INT REFERENCES kelas(id) ON DELETE SET NULL,
    foto            VARCHAR(500),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    face_registered BOOLEAN NOT NULL DEFAULT FALSE,  -- apakah wajah sudah didaftarkan ke AI
    created_at      TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_santri_nis   ON santri(nis);
CREATE INDEX ix_santri_kelas ON santri(kelas_id);

COMMENT ON TABLE santri IS 'Data santri - objek presensi otomatis oleh AI kamera';
COMMENT ON COLUMN santri.face_registered IS 'TRUE jika wajah santri sudah diregistrasi ke sistem AI';
COMMENT ON COLUMN santri.user_id IS 'NULL karena santri tidak perlu login, wajah dikenali otomatis oleh AI';


-- ============================================================
-- TABLE 5: WALI
-- Profil wali santri (orang tua/wali)
-- ============================================================
CREATE TABLE wali (
    id              SERIAL PRIMARY KEY,
    user_id         INT UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    santri_id       INT NOT NULL REFERENCES santri(id) ON DELETE CASCADE,
    nama_lengkap    VARCHAR(255) NOT NULL,
    hubungan        VARCHAR(50) NOT NULL,  -- 'ayah', 'ibu', 'wali'
    no_telepon      VARCHAR(20),
    alamat          TEXT,
    pekerjaan       VARCHAR(100),
    created_at      TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_wali_santri ON wali(santri_id);

COMMENT ON TABLE wali IS 'Data wali santri (orang tua/wali yang memantau kehadiran anak)';
COMMENT ON COLUMN wali.hubungan IS 'Hubungan dengan santri: ayah, ibu, wali';


-- ============================================================
-- TABLE 7: MATA PELAJARAN
-- Daftar mata pelajaran yang diajarkan
-- ============================================================
CREATE TABLE mata_pelajaran (
    id          SERIAL PRIMARY KEY,
    kode        VARCHAR(20) UNIQUE NOT NULL,
    nama        VARCHAR(200) NOT NULL,
    deskripsi   TEXT,
    is_active   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE mata_pelajaran IS 'Daftar mata pelajaran di pesantren';


-- ============================================================
-- TABLE 9: KAMERA CCTV
-- Data kamera IP/CCTV yang digunakan AI
-- (dibuat sebelum jadwal karena jadwal bisa FK ke kamera)
-- ============================================================
CREATE TABLE kamera_cctv (
    id                  SERIAL PRIMARY KEY,
    nama                VARCHAR(200) NOT NULL,
    lokasi              VARCHAR(200) NOT NULL,
    stream_url          VARCHAR(500) NOT NULL,
    tipe                VARCHAR(50) NOT NULL DEFAULT 'ip_camera',  -- ip_camera, webcam, rtsp
    protokol            VARCHAR(50) NOT NULL DEFAULT 'http',       -- http, mjpeg, rtsp
    status              statuskamera NOT NULL DEFAULT 'inactive',
    resolution_width    INT DEFAULT 640,
    resolution_height   INT DEFAULT 480,
    fps                 INT DEFAULT 10,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    last_connected      TIMESTAMP,
    last_error          TEXT,
    config_json         JSONB,  -- konfigurasi tambahan dalam format JSON
    created_at          TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMP NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE kamera_cctv IS 'Data kamera IP/CCTV yang digunakan oleh AI Engine untuk presensi otomatis';
COMMENT ON COLUMN kamera_cctv.stream_url IS 'URL stream kamera: http://192.168.x.x:4747/video atau rtsp://...';
COMMENT ON COLUMN kamera_cctv.config_json IS 'Konfigurasi tambahan: frame_skip, threshold, dll';


-- ============================================================
-- TABLE 8: JADWAL
-- Jadwal pelajaran (kelas + mapel + guru + hari + jam)
-- ============================================================
CREATE TABLE jadwal (
    id                  SERIAL PRIMARY KEY,
    guru_id             INT NOT NULL REFERENCES guru(id) ON DELETE RESTRICT,
    mata_pelajaran_id   INT NOT NULL REFERENCES mata_pelajaran(id) ON DELETE RESTRICT,
    kelas_id            INT NOT NULL REFERENCES kelas(id) ON DELETE CASCADE,
    hari                harienum NOT NULL,
    jam_mulai           TIME NOT NULL,
    jam_selesai         TIME NOT NULL,
    ruangan             VARCHAR(100) NOT NULL,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_jadwal_hari_kelas ON jadwal(hari, kelas_id);
CREATE INDEX ix_jadwal_guru       ON jadwal(guru_id);

COMMENT ON TABLE jadwal IS 'Jadwal pelajaran: kelas + mapel + guru + hari + jam';


-- ============================================================
-- TABLE 10: FACE EMBEDDING
-- Vektor wajah santri untuk AI recognition (512-dimensi)
-- ============================================================
CREATE TABLE face_embedding (
    id              SERIAL PRIMARY KEY,
    santri_id       INT NOT NULL REFERENCES santri(id) ON DELETE CASCADE,
    embedding       BYTEA NOT NULL,        -- numpy array 512-d yang di-serialize
    foto_path       VARCHAR(500),          -- path foto yang digunakan untuk embedding ini
    sample_index    INT NOT NULL DEFAULT 0, -- index foto ke-1, ke-2, ke-3, dst
    quality_score   FLOAT,                 -- skor kualitas wajah (0.0 - 1.0)
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_face_embedding_santri ON face_embedding(santri_id);

COMMENT ON TABLE face_embedding IS 'Vektor embedding wajah santri (ArcFace 512-dimensi) untuk pengenalan wajah otomatis';
COMMENT ON COLUMN face_embedding.embedding IS 'Serialized numpy float32 array 512-dimensi (np.tobytes())';
COMMENT ON COLUMN face_embedding.quality_score IS 'Skor kualitas wajah: 1.0 = sempurna, < 0.5 = perlu foto ulang';


-- ============================================================
-- TABLE 11: ABSENSI SANTRI
-- Rekap kehadiran santri (dicatat otomatis oleh AI kamera)
-- ============================================================
CREATE TABLE absensi_santri (
    id                  SERIAL PRIMARY KEY,
    santri_id           INT NOT NULL REFERENCES santri(id) ON DELETE CASCADE,
    kelas_id            INT REFERENCES kelas(id) ON DELETE SET NULL,
    kamera_id           INT REFERENCES kamera_cctv(id) ON DELETE SET NULL,
    tanggal             DATE NOT NULL,
    waktu_masuk         TIMESTAMP,
    waktu_keluar        TIMESTAMP,
    status              statuskehadiran NOT NULL DEFAULT 'tidak_hadir',
    confidence_score    FLOAT,     -- skor confidence YOLOv8 saat deteksi
    similarity_score    FLOAT,     -- skor cosine similarity ArcFace saat recognition
    lokasi_kamera       VARCHAR(200),
    catatan             TEXT,
    created_at          TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMP NOT NULL DEFAULT NOW(),

    -- Satu santri hanya bisa punya satu record absensi per hari
    CONSTRAINT uq_absensi_santri_tanggal UNIQUE(santri_id, tanggal)
);

CREATE INDEX ix_absensi_santri_tanggal        ON absensi_santri(tanggal);
CREATE INDEX ix_absensi_santri_santri_tanggal ON absensi_santri(santri_id, tanggal);
CREATE INDEX ix_absensi_santri_kelas_tanggal  ON absensi_santri(kelas_id, tanggal);

COMMENT ON TABLE absensi_santri IS 'Rekap kehadiran santri - dicatat OTOMATIS oleh AI kamera';
COMMENT ON COLUMN absensi_santri.confidence_score IS 'Confidence score YOLOv8 saat deteksi wajah (0.0-1.0)';
COMMENT ON COLUMN absensi_santri.similarity_score IS 'Cosine similarity ArcFace saat pencocokan embedding (0.0-1.0, threshold 0.6)';


-- ============================================================
-- TABLE 12: ABSENSI GURU
-- Rekap kehadiran guru (dicatat manual: selfie + GPS)
-- ============================================================
CREATE TABLE absensi_guru (
    id          SERIAL PRIMARY KEY,
    guru_id     INT NOT NULL REFERENCES guru(id) ON DELETE CASCADE,
    tanggal     DATE NOT NULL,
    waktu       TIMESTAMP NOT NULL,
    latitude    FLOAT,           -- koordinat GPS latitude
    longitude   FLOAT,           -- koordinat GPS longitude
    foto_path   VARCHAR(500),    -- path foto selfie guru
    status      statuskehadiran NOT NULL DEFAULT 'hadir',
    catatan     TEXT,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_absensi_guru_tanggal      ON absensi_guru(tanggal);
CREATE INDEX ix_absensi_guru_guru_tanggal ON absensi_guru(guru_id, tanggal);

COMMENT ON TABLE absensi_guru IS 'Rekap kehadiran guru - dicatat MANUAL via Mobile App (selfie + GPS)';


-- ============================================================
-- TABLE 13: NOTIFIKASI
-- Notifikasi untuk wali santri dan guru
-- ============================================================
CREATE TABLE notifikasi (
    id              SERIAL PRIMARY KEY,
    user_id         INT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    tipe            notifikasitipe NOT NULL,
    judul           VARCHAR(255) NOT NULL,
    pesan           TEXT NOT NULL,
    is_read         BOOLEAN NOT NULL DEFAULT FALSE,
    data_json       JSONB,   -- data tambahan (misal: id santri, waktu hadir, dll)
    created_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_notifikasi_user_read ON notifikasi(user_id, is_read);
CREATE INDEX ix_notifikasi_created   ON notifikasi(created_at DESC);

COMMENT ON TABLE notifikasi IS 'Notifikasi push untuk wali santri (kehadiran anak) dan guru (jadwal/informasi)';
COMMENT ON COLUMN notifikasi.data_json IS 'Data konteks notifikasi: {"santri_id": 1, "nama": "Ahmad", "waktu": "07:30"}';


-- ============================================================
-- TABLE 14: AUDIT LOG
-- Log semua aktivitas penting di sistem
-- ============================================================
CREATE TABLE audit_log (
    id              SERIAL PRIMARY KEY,
    user_id         INT REFERENCES users(id) ON DELETE SET NULL,  -- NULL jika sistem/AI yang melakukan
    action          VARCHAR(100) NOT NULL,      -- 'LOGIN', 'CREATE_SANTRI', 'AI_RECOGNITION', dll
    entity_type     VARCHAR(100) NOT NULL,      -- 'users', 'santri', 'absensi_santri', dll
    entity_id       INT,                        -- ID record yang terpengaruh
    detail          TEXT,                       -- detail perubahan
    ip_address      VARCHAR(50),                -- IP address client
    user_agent      VARCHAR(500),               -- browser/device info
    created_at      TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX ix_audit_log_entity  ON audit_log(entity_type, entity_id);
CREATE INDEX ix_audit_log_user    ON audit_log(user_id);
CREATE INDEX ix_audit_log_created ON audit_log(created_at DESC);
CREATE INDEX ix_audit_log_action  ON audit_log(action);

COMMENT ON TABLE audit_log IS 'Log semua aktivitas penting di sistem (login, CRUD data, pengenalan wajah AI)';
COMMENT ON COLUMN audit_log.user_id IS 'NULL jika aksi dilakukan oleh sistem/AI secara otomatis';
COMMENT ON COLUMN audit_log.action IS 'Contoh: LOGIN, LOGOUT, CREATE_SANTRI, UPDATE_JADWAL, AI_RECOGNIZED, AI_FAILED';


-- ============================================================
-- TRIGGER: Auto-update updated_at
-- ============================================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Terapkan trigger ke semua tabel yang punya kolom updated_at
CREATE TRIGGER trigger_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_guru_updated_at
    BEFORE UPDATE ON guru
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_santri_updated_at
    BEFORE UPDATE ON santri
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_wali_updated_at
    BEFORE UPDATE ON wali
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_kelas_updated_at
    BEFORE UPDATE ON kelas
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_mata_pelajaran_updated_at
    BEFORE UPDATE ON mata_pelajaran
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_jadwal_updated_at
    BEFORE UPDATE ON jadwal
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_kamera_cctv_updated_at
    BEFORE UPDATE ON kamera_cctv
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_face_embedding_updated_at
    BEFORE UPDATE ON face_embedding
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_absensi_santri_updated_at
    BEFORE UPDATE ON absensi_santri
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();


-- ============================================================
-- SELESAI
-- ============================================================
-- Jalankan seed.sql setelah ini untuk data awal
