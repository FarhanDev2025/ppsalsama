-- ============================================================
-- PESANTREN AI SYSTEM - Data Seed / Data Awal (seed.sql)
-- PostgreSQL 18
-- Dibuat: 21 Oktober 2026
-- Deskripsi: Data dummy untuk development & testing
-- ============================================================
-- Catatan: Jalankan SETELAH init.sql berhasil
-- Password semua user: "password123" (hash bcrypt)
-- ============================================================

-- Hash bcrypt untuk "password123":
-- $2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy


-- ============================================================
-- ROLES (3 role utama)
-- ============================================================
INSERT INTO roles (id, nama, deskripsi) VALUES
(1, 'admin',       'Administrator sistem: akses penuh ke semua fitur'),
(2, 'guru',        'Guru pengajar: presensi manual, lihat jadwal & rekap'),
(3, 'wali_santri', 'Wali santri: pantau kehadiran anak, terima notifikasi');

-- Reset sequence
SELECT setval('roles_id_seq', (SELECT MAX(id) FROM roles));


-- ============================================================
-- USERS (1 admin + 3 guru + 3 wali)
-- ============================================================
INSERT INTO users (id, username, email, password_hash, nama_lengkap, no_telepon, role_id, status) VALUES
-- Admin
(1,  'admin',           'admin@pesantren.ac.id',       '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Administrator Sistem',    '081200000000', 1, 'active'),

-- Guru
(2,  'ustadz.ahmad',    'ahmad@pesantren.ac.id',       '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Ustadz Ahmad Fauzi',     '081311111111', 2, 'active'),
(3,  'ustadzah.siti',   'siti@pesantren.ac.id',        '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Ustadzah Siti Aisyah',   '081322222222', 2, 'active'),
(4,  'ustadz.hasan',    'hasan@pesantren.ac.id',       '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Ustadz Hasan Basri',     '081333333333', 2, 'active'),

-- Wali Santri
(5,  'bapak.ali',       'ali.bapak@gmail.com',         '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Bapak Ali Imron',        '081344444444', 3, 'active'),
(6,  'ibu.rina',        'rina.ibu@gmail.com',          '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Ibu Rina Wati',          '081355555555', 3, 'active'),
(7,  'bapak.dodi',      'dodi.bapak@gmail.com',        '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TiGOf4yO0KJeWH/U2Lku9CWW9bhy', 'Bapak Dodi Santoso',     '081366666666', 3, 'active');

SELECT setval('users_id_seq', (SELECT MAX(id) FROM users));


-- ============================================================
-- KELAS (6 kelas: 2 per tingkat, 3 tingkat)
-- ============================================================
INSERT INTO kelas (id, nama_kelas, tingkat, kapasitas, ruangan) VALUES
(1, 'Kelas 1A', '1', 30, 'Ruang 101'),
(2, 'Kelas 1B', '1', 30, 'Ruang 102'),
(3, 'Kelas 2A', '2', 30, 'Ruang 201'),
(4, 'Kelas 2B', '2', 30, 'Ruang 202'),
(5, 'Kelas 3A', '3', 28, 'Ruang 301'),
(6, 'Kelas 3B', '3', 28, 'Ruang 302');

SELECT setval('kelas_id_seq', (SELECT MAX(id) FROM kelas));


-- ============================================================
-- GURU (3 guru)
-- ============================================================
INSERT INTO guru (id, user_id, nip, nama_lengkap, jenis_kelamin, tempat_lahir, tanggal_lahir, alamat, no_telepon, bidang_studi) VALUES
(1, 2, 'NIP-001', 'Ustadz Ahmad Fauzi',   'laki-laki', 'Jombang',  '1985-03-15', 'Jl. Pesantren No. 10, Jombang',  '081311111111', 'Fiqih & Ushul Fiqih'),
(2, 3, 'NIP-002', 'Ustadzah Siti Aisyah', 'perempuan', 'Kediri',   '1990-07-22', 'Jl. Mawar No. 5, Kediri',         '081322222222', 'Al-Quran & Tajwid'),
(3, 4, 'NIP-003', 'Ustadz Hasan Basri',   'laki-laki', 'Surabaya', '1982-11-08', 'Jl. Semeru No. 25, Surabaya',    '081333333333', 'Nahwu & Sharaf');

SELECT setval('guru_id_seq', (SELECT MAX(id) FROM guru));


-- ============================================================
-- SANTRI (10 santri dummy)
-- ============================================================
INSERT INTO santri (id, nis, nama_lengkap, jenis_kelamin, tempat_lahir, tanggal_lahir, alamat, kelas_id, is_active, face_registered) VALUES
-- Kelas 1A
(1,  'NIS-2026-001', 'Muhammad Rizki Pratama',   'laki-laki', 'Surabaya',   '2012-04-10', 'Jl. Merdeka No. 1, Surabaya',   1, TRUE, FALSE),
(2,  'NIS-2026-002', 'Ahmad Zaidan Naufal',      'laki-laki', 'Malang',     '2012-08-25', 'Jl. Kalpataru No. 3, Malang',   1, TRUE, FALSE),
(3,  'NIS-2026-003', 'Fathimah Azzahra',         'perempuan', 'Sidoarjo',   '2012-06-17', 'Jl. Raya Sidoarjo No. 7',       1, TRUE, FALSE),
-- Kelas 1B
(4,  'NIS-2026-004', 'Umar Faruq Hakim',         'laki-laki', 'Gresik',     '2012-01-30', 'Jl. Gresik Kota No. 12',        2, TRUE, FALSE),
(5,  'NIS-2026-005', 'Aisyah Nur Rahmah',        'perempuan', 'Lamongan',   '2012-09-05', 'Jl. Lamongan No. 15',           2, TRUE, FALSE),
-- Kelas 2A
(6,  'NIS-2025-001', 'Abdullah Farid Maulana',   'laki-laki', 'Jombang',    '2011-03-12', 'Jl. Jombang No. 8',             3, TRUE, FALSE),
(7,  'NIS-2025-002', 'Zainab Aliyah Putri',      'perempuan', 'Bojonegoro', '2011-11-20', 'Jl. Rajawali No. 9, Bojonegoro',3, TRUE, FALSE),
-- Kelas 2B
(8,  'NIS-2025-003', 'Hasan Mubarok Ibrahim',    'laki-laki', 'Tuban',      '2011-07-04', 'Jl. Tuban Raya No. 6',          4, TRUE, FALSE),
-- Kelas 3A
(9,  'NIS-2024-001', 'Ibrahim Khalilullah',      'laki-laki', 'Kediri',     '2010-05-22', 'Jl. Kediri No. 18',             5, TRUE, FALSE),
(10, 'NIS-2024-002', 'Maryam Sholihah',          'perempuan', 'Nganjuk',    '2010-08-14', 'Jl. Nganjuk No. 22',            5, TRUE, FALSE);

SELECT setval('santri_id_seq', (SELECT MAX(id) FROM santri));


-- ============================================================
-- WALI SANTRI (3 wali untuk 3 santri pertama)
-- ============================================================
INSERT INTO wali (id, user_id, santri_id, nama_lengkap, hubungan, no_telepon, alamat, pekerjaan) VALUES
(1, 5, 1, 'Bapak Ali Imron',   'ayah', '081344444444', 'Jl. Merdeka No. 1, Surabaya',    'Pedagang'),
(2, 6, 3, 'Ibu Rina Wati',     'ibu',  '081355555555', 'Jl. Raya Sidoarjo No. 7',        'Ibu Rumah Tangga'),
(3, 7, 6, 'Bapak Dodi Santoso', 'ayah', '081366666666', 'Jl. Jombang No. 8',              'PNS');

SELECT setval('wali_id_seq', (SELECT MAX(id) FROM wali));


-- ============================================================
-- MATA PELAJARAN (8 mapel)
-- ============================================================
INSERT INTO mata_pelajaran (id, kode, nama, deskripsi) VALUES
(1, 'FQH', 'Fiqih',           'Ilmu tentang hukum-hukum syariat Islam'),
(2, 'QRN', 'Al-Quran Tajwid', 'Membaca Al-Quran dengan tajwid yang benar'),
(3, 'NHW', 'Nahwu',           'Ilmu tata bahasa Arab (sintaksis)'),
(4, 'SHR', 'Sharaf',          'Ilmu morfologi bahasa Arab'),
(5, 'AQL', 'Aqidah',          'Ilmu dasar keyakinan Islam'),
(6, 'AKH', 'Akhlak',          'Pendidikan karakter dan moral Islam'),
(7, 'TRH', 'Tarikh Islam',    'Sejarah peradaban Islam'),
(8, 'BHS', 'Bahasa Arab',     'Percakapan dan tulisan bahasa Arab');

SELECT setval('mata_pelajaran_id_seq', (SELECT MAX(id) FROM mata_pelajaran));


-- ============================================================
-- KAMERA CCTV (2 kamera: 1 HP Android + 1 webcam)
-- ============================================================
INSERT INTO kamera_cctv (id, nama, lokasi, stream_url, tipe, protokol, status, resolution_width, resolution_height, fps) VALUES
(1, 'Kamera Pintu Kelas 1A', 'Pintu Masuk Kelas 1A - Gedung A',
    'http://192.168.1.100:4747/video', 'ip_camera', 'http', 'inactive', 640, 480, 10),
(2, 'Kamera Pintu Kelas 2A', 'Pintu Masuk Kelas 2A - Gedung B',
    'http://192.168.1.101:4747/video', 'ip_camera', 'http', 'inactive', 640, 480, 10);

SELECT setval('kamera_cctv_id_seq', (SELECT MAX(id) FROM kamera_cctv));


-- ============================================================
-- JADWAL (10 jadwal pelajaran)
-- ============================================================
INSERT INTO jadwal (id, guru_id, mata_pelajaran_id, kelas_id, hari, jam_mulai, jam_selesai, ruangan) VALUES
-- Ustadz Ahmad (Fiqih) - Kelas 1A & 2A
(1,  1, 1, 1, 'senin',  '07:00', '08:30', 'Ruang 101'),
(2,  1, 1, 3, 'senin',  '09:00', '10:30', 'Ruang 201'),
(3,  1, 5, 1, 'selasa', '07:00', '08:30', 'Ruang 101'),
(4,  1, 5, 3, 'selasa', '09:00', '10:30', 'Ruang 201'),

-- Ustadzah Siti (Al-Quran) - Kelas 1B & 2B
(5,  2, 2, 2, 'senin',  '07:00', '08:30', 'Ruang 102'),
(6,  2, 2, 4, 'senin',  '09:00', '10:30', 'Ruang 202'),
(7,  2, 6, 2, 'rabu',   '07:00', '08:30', 'Ruang 102'),

-- Ustadz Hasan (Nahwu & Sharaf) - Kelas 1A, 1B, 2A
(8,  3, 3, 1, 'rabu',   '07:00', '08:30', 'Ruang 101'),
(9,  3, 4, 2, 'kamis',  '07:00', '08:30', 'Ruang 102'),
(10, 3, 3, 3, 'kamis',  '09:00', '10:30', 'Ruang 201');

SELECT setval('jadwal_id_seq', (SELECT MAX(id) FROM jadwal));


-- ============================================================
-- ABSENSI SANTRI (contoh data: hari ini)
-- Contoh rekap kehadiran 5 hari terakhir untuk santri Kelas 1A
-- ============================================================
INSERT INTO absensi_santri (santri_id, kelas_id, kamera_id, tanggal, waktu_masuk, status, confidence_score, similarity_score, lokasi_kamera) VALUES
-- Santri 1 (Muhammad Rizki) - Kelas 1A
(1, 1, 1, CURRENT_DATE - 4, (CURRENT_DATE - 4 + TIME '07:02:00'), 'hadir',       0.92, 0.87, 'Pintu Masuk Kelas 1A'),
(1, 1, 1, CURRENT_DATE - 3, (CURRENT_DATE - 3 + TIME '07:15:00'), 'terlambat',   0.89, 0.84, 'Pintu Masuk Kelas 1A'),
(1, 1, 1, CURRENT_DATE - 2, (CURRENT_DATE - 2 + TIME '07:05:00'), 'hadir',       0.94, 0.91, 'Pintu Masuk Kelas 1A'),
(1, 1, 1, CURRENT_DATE - 1, NULL,                                  'tidak_hadir', NULL, NULL,  'Pintu Masuk Kelas 1A'),
(1, 1, 1, CURRENT_DATE,     (CURRENT_DATE + TIME '07:08:00'),      'hadir',       0.91, 0.88, 'Pintu Masuk Kelas 1A'),
-- Santri 2 (Ahmad Zaidan) - Kelas 1A
(2, 1, 1, CURRENT_DATE - 4, (CURRENT_DATE - 4 + TIME '06:58:00'), 'hadir',       0.88, 0.82, 'Pintu Masuk Kelas 1A'),
(2, 1, 1, CURRENT_DATE - 3, (CURRENT_DATE - 3 + TIME '07:00:00'), 'hadir',       0.90, 0.85, 'Pintu Masuk Kelas 1A'),
(2, 1, 1, CURRENT_DATE - 2, (CURRENT_DATE - 2 + TIME '07:22:00'), 'terlambat',   0.87, 0.80, 'Pintu Masuk Kelas 1A'),
(2, 1, 1, CURRENT_DATE - 1, (CURRENT_DATE - 1 + TIME '07:03:00'), 'hadir',       0.93, 0.89, 'Pintu Masuk Kelas 1A'),
(2, 1, 1, CURRENT_DATE,     NULL,                                  'tidak_hadir', NULL, NULL,  'Pintu Masuk Kelas 1A');


-- ============================================================
-- ABSENSI GURU (contoh data: 3 hari terakhir)
-- ============================================================
INSERT INTO absensi_guru (guru_id, tanggal, waktu, latitude, longitude, status) VALUES
(1, CURRENT_DATE - 2, (CURRENT_DATE - 2 + TIME '06:55:00'), -7.2575, 112.7521, 'hadir'),
(1, CURRENT_DATE - 1, (CURRENT_DATE - 1 + TIME '07:10:00'), -7.2575, 112.7521, 'terlambat'),
(1, CURRENT_DATE,     (CURRENT_DATE + TIME '07:00:00'),     -7.2575, 112.7521, 'hadir'),
(2, CURRENT_DATE - 2, (CURRENT_DATE - 2 + TIME '06:50:00'), -7.2580, 112.7525, 'hadir'),
(2, CURRENT_DATE - 1, (CURRENT_DATE - 1 + TIME '06:58:00'), -7.2580, 112.7525, 'hadir'),
(2, CURRENT_DATE,     (CURRENT_DATE + TIME '07:05:00'),     -7.2580, 112.7525, 'hadir');


-- ============================================================
-- NOTIFIKASI (contoh notifikasi)
-- ============================================================
INSERT INTO notifikasi (user_id, tipe, judul, pesan, is_read, data_json) VALUES
-- Notifikasi untuk wali santri (user_id=5, wali dari santri 1)
(5, 'anak_masuk', 'Muhammad Rizki Hadir',
    'Muhammad Rizki Pratama telah tercatat hadir di sekolah pada pukul 07:08 WIB.',
    FALSE, '{"santri_id": 1, "nama": "Muhammad Rizki Pratama", "waktu": "07:08", "kelas": "Kelas 1A"}'::jsonb),

(5, 'anak_belum_hadir', 'Muhammad Rizki Tidak Hadir Kemarin',
    'Muhammad Rizki Pratama tidak tercatat hadir di sekolah pada hari kemarin.',
    TRUE, '{"santri_id": 1, "nama": "Muhammad Rizki Pratama"}'::jsonb),

-- Notifikasi akun baru untuk admin
(1, 'akun_baru', 'Akun Baru Menunggu Verifikasi',
    'Tidak ada akun baru saat ini. Ini adalah notifikasi contoh.',
    FALSE, NULL);


-- ============================================================
-- AUDIT LOG (contoh log)
-- ============================================================
INSERT INTO audit_log (user_id, action, entity_type, entity_id, detail, ip_address) VALUES
(1, 'LOGIN',          'users',    1,  'Admin login berhasil',                         '127.0.0.1'),
(1, 'CREATE_SANTRI',  'santri',   1,  'Membuat data santri: Muhammad Rizki Pratama',  '127.0.0.1'),
(1, 'CREATE_SANTRI',  'santri',   2,  'Membuat data santri: Ahmad Zaidan Naufal',     '127.0.0.1'),
(NULL, 'AI_RECOGNIZED', 'absensi_santri', 1, 'Santri ID=1 dikenali oleh kamera ID=1, similarity=0.87', NULL),
(NULL, 'AI_RECOGNIZED', 'absensi_santri', 2, 'Santri ID=2 dikenali oleh kamera ID=1, similarity=0.82', NULL);


-- ============================================================
-- SELESAI
-- ============================================================
-- Verifikasi data yang sudah dimasukkan
SELECT 'roles' AS tabel, COUNT(*) AS jumlah FROM roles
UNION ALL SELECT 'users', COUNT(*) FROM users
UNION ALL SELECT 'guru', COUNT(*) FROM guru
UNION ALL SELECT 'santri', COUNT(*) FROM santri
UNION ALL SELECT 'wali', COUNT(*) FROM wali
UNION ALL SELECT 'kelas', COUNT(*) FROM kelas
UNION ALL SELECT 'mata_pelajaran', COUNT(*) FROM mata_pelajaran
UNION ALL SELECT 'jadwal', COUNT(*) FROM jadwal
UNION ALL SELECT 'kamera_cctv', COUNT(*) FROM kamera_cctv
UNION ALL SELECT 'face_embedding', COUNT(*) FROM face_embedding
UNION ALL SELECT 'absensi_santri', COUNT(*) FROM absensi_santri
UNION ALL SELECT 'absensi_guru', COUNT(*) FROM absensi_guru
UNION ALL SELECT 'notifikasi', COUNT(*) FROM notifikasi
UNION ALL SELECT 'audit_log', COUNT(*) FROM audit_log
ORDER BY tabel;
