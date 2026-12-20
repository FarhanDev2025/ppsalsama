# LAPORAN AUDIT TAMPILAN & HAK AKSES ROLE ADMINISTRATOR
## Pesantren AI System — Web Dashboard (React) & Mobile App (Flutter)
**Tanggal Audit:** 8 November 2026  
**Dokumen Sumber:** Kode Aktual Web Dashboard, Mobile App, dan Backend FastAPI  
**File Output:** `LAPORAN_TAMPILAN_ADMIN.md`

---

## RINGKASAN EKSEKUTIF
Laporan ini disusun berdasarkan audit mendalam terhadap kode sumber aktual (*source code fact-check*) pada seluruh ekosistem **Pesantren AI System** untuk memvalidasi isi, tata letak, dan hak akses yang dimiliki oleh role **ADMINISTRATOR**.

---

## 1. TATA LETAK BERANDA / DASHBOARD

### A. Kotak Statistik (KPI) Web Dashboard
*File Rujukan: [`web-dashboard/src/pages/DashboardHome.tsx`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/web-dashboard/src/pages/DashboardHome.tsx)*

Pada tampilan Beranda Admin di Web Dashboard, terdapat **4 Kotak KPI Utama Interaktif (Drill-Down Modal)**:
1. **Santri Hadir Hari Ini**
   - Menampilkan metrik: `{santri_hadir_hari_ini} / {total_santri} Santri Terdaftar`.
   - Sub-teks: Persentase kehadiran hari ini (`% Hadir`) beserta jumlah santri yang telah hadir dan yang belum absen.
   - Klik kartu: Membuka modal rincian nama santri, waktu absensi, dan kamera pendeteksi.
2. **Dewan Guru Hadir**
   - Menampilkan metrik: `{guru_hadir_hari_ini} / {total_guru} Asatidz Terdaftar`.
   - Sub-teks: Status presensi mandiri Asatidz berbasis Foto Selfie + Geofencing GPS.
   - Klik kartu: Membuka modal rincian daftar guru yang hadir dan belum hadir.
3. **Kamera AI Online**
   - Menampilkan metrik: `{kamera_aktif} / {total_kamera} Online`.
   - Sub-teks: Identitas kamera aktif (*Infinix Note 50 Pro / DroidCam - 15 FPS*).
   - Klik kartu: Membuka telemetri IP Camera & AI Inference Engine (YOLOv8 + Deep SORT + ArcFace).
4. **Rekap Bulan Ini**
   - Menampilkan metrik: Indikator lingkaran progres kehadiran (`% Kehadiran`).
   - Sub-teks: Breakdown persentase `Hadir (%)`, `Izin (%)`, dan `Alfa (%)`.
   - Badge Dinamis: `{izin_pending} Izin Pending` (Pintasan cepat verifikasi perizinan).

> **Banner Notifikasi Tambahan:**  
> Jika terdapat pendaftar akun baru yang menunggu verifikasi dari aplikasi Mobile/Web, muncul banner emas di atas KPI:  
> *"Antrean Approval Akun: X Pengguna Baru Menunggu Verifikasi"* lengkap dengan tombol *"Buka Antrean Approval"*.

---

### B. Kotak Statistik (KPI) Mobile App
*File Rujukan: [`mobile-app/lib/presentation/home/views/admin_beranda_view.dart`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/mobile-app/lib/presentation/home/views/admin_beranda_view.dart)*

Pada tampilan Beranda Admin di Mobile App, terdapat:
1. **Floating Pill Card Metrik Eksekutif (3 Kotak Drill-Down Interaktif)**:
   - **Santri Hadir**: Menampilkan ikon jamaah (`Icons.people_alt`), label `'Santri Hadir'`, dan nilai `X/Y Santri`.
   - **Guru Hadir**: Menampilkan ikon sekolah (`Icons.school`), label `'Guru Hadir'`, dan nilai `X/Y Guru`.
   - **Kamera AI**: Menampilkan ikon video (`Icons.videocam`), label `'Kamera AI'`, dan nilai `X Online`.
2. **Kartu Rekap Absensi Global Bulan Ini**:
   - Header Card: Label `'Rekap Absensi Global Bulan Ini'` dan Badge Klik `'X Izin Pending'`.
   - 3 Lingkaran Progress Interaktif:
     - `HADIR` (Hijau, persentase kehadiran)
     - `IZIN` (Kuning, persentase santri izin)
     - `ALFA/SAKIT` (Merah, persentase tanpa keterangan/sakit)

---

### C. Validasi Nama Metrik Kedisiplinan: "Pondok" vs "Santri"
- **Temuan Berdasarkan UI Aktual:**
  - Di tampilan visual antarmuka pengguna (baik Web maupun Mobile), **TIDAK ADA metrik yang berlabel "Kedisiplinan Pondok"**.
  - Seluruh metrik presensi secara eksplisit dan konsisten diberi nama **"Santri Hadir"** / **"Santri Hadir Hari Ini"**, **"Rekap Absensi Global Bulan Ini"**, dan **"Aktivitas Presensi Santri Terkini"**.
  - Istilah *"Metrik Pondok"* / *"Metrik Eksekutif"* hanya ada sebagai **komentar kode pengembang (*developer code comments*)** di baris 2 & 155 file `admin_beranda_view.dart`, bukan sebagai teks visual yang dirender di layar.

---

### D. Posisi Menu Utama & Kesejajaran "Santri" dan "Guru" di Mobile
*File Rujukan: [`admin_beranda_view.dart`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/mobile-app/lib/presentation/home/views/admin_beranda_view.dart#L627-L660)*

Menu utama di Mobile ditampilkan dalam bentuk `GridView` dengan `crossAxisCount: 4` (4 kolom per baris).
Susunan menu baris teratas (Baris 1) adalah:
1. **Kolom 1:** `Data Santri & Siswa` (Ikon: `Icons.people_alt_outlined`)
2. **Kolom 2:** `Data Dewan Guru` (Ikon: `Icons.person_outline`)
3. **Kolom 3:** `Data Wali Santri` (Ikon: `Icons.family_restroom_outlined`)
4. **Kolom 4:** `Data Rombel & Kelas` (Ikon: `Icons.meeting_room_outlined`)

Baris berikutnya (Baris 2 & 3):
5. `Jadwal KBM Kelas`
6. `Monitoring Presensi`
7. `Rekap & Laporan`
8. `Perizinan Santri`
9. `Nilai Akademik & Ujian`
10. `Asisten AI (Full Access)`

> **Kesimpulan Tata Letak:**  
> **YA, posisi "Data Santri & Siswa" berada di baris paling atas dan posisinya SEJAJAR langsung bersebelahan dengan "Data Dewan Guru".**

---

### E. Menu Pintasan (Shortcut) di Bagian Paling Bawah Layar Mobile (Bottom Navigation Dock)
*File Rujukan: [`mobile-app/lib/presentation/home/mobile_main_shell.dart`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/mobile-app/lib/presentation/home/mobile_main_shell.dart#L236-L345)*

Untuk role **Admin**, dock navigasi bawah menyediakan 5 menu pintasan utama:
1. **Beranda** (Index 0) — Ikon grid rumah; kembali ke dashboard utama admin.
2. **Kamera AI** (Index 1) — Ikon kamera video; monitoring live RTSP CCTV & DroidCam.
3. **REGISTRASI WAJAH** (Index 2 — *Pintasan Utama di Tengah*) — Berupa tombol lingkaran besar melayang (*Floating Action Button*) dengan gradien hijau tua, border emas, dan ikon pemindai wajah biometrik; langsung membuka `FaceEnrollmentHubPage`.
4. **Approval** (Index 3) — Ikon verifikasi akun; antrean persetujuan pengguna baru (Guru/Santri/Wali).
5. **Audit Log** (Index 4) — Ikon catatan riwayat transaksi dan aktivitas sistem.

---

## 2. STRUKTUR MENU & SIDEBAR (WEB)
*File Rujukan: [`web-dashboard/src/components/layout/Sidebar.tsx`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/web-dashboard/src/components/layout/Sidebar.tsx) dan [`DashboardLayout.tsx`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/web-dashboard/src/components/layout/DashboardLayout.tsx)*

### A. Daftar Lengkap Menu & Sub-Menu Role Admin (18 Menu dalam 5 Bagian)

| Bagian / Kategori | ID Tab | Nama Menu di Layar | Ikon | Badge Khusus |
| :--- | :--- | :--- | :--- | :---: |
| **1. UTAMA** | `dashboard` | **Dashboard Utama** | `LayoutDashboard` | — |
| | `cctv_live` | **CCTV AI Live Feed** | `Camera` | `LIVE` |
| | `presensi_santri` | **Monitoring Presensi** | `Clock` | — |
| | `laporan` | **Rekap & Laporan** | `BarChart3` | — |
| **2. KESISWAAN & OPERASIONAL** | `approval_akun` | **Antrean Approval Akun** | `UserCheck` | `VERIF` |
| | `perizinan` | **Persetujuan Perizinan** | `FileCheck` | — |
| | `prestasi` | **Nilai Akademik & Ujian** | `Award` | — |
| **3. DATA MASTER** | `santri` | **Data Santri** | `Users` | — |
| | `guru` | **Data Asatidz / Guru** | `GraduationCap` | — |
| | `wali` | **Relasi Wali-Santri** | `HeartHandshake` | — |
| | `kelas_mapel` | **Kelas & Mapel** | `BookOpen` | — |
| | `jadwal` | **Jadwal Belajar** | `Calendar` | — |
| **4. BIOMETRIK & AI** | `face_enrollment` | **Registrasi Wajah** | `ScanFace` | `AI` |
| | `kamera_config` | **Konfigurasi Kamera** | `Layers` | — |
| **5. SISTEM & KEAMANAN** | `notifikasi` | **Pusat Notifikasi** | `Bell` | `NEW` |
| | `user_manajemen` | **Manajemen Akun & RBAC** | `UserCog` | `NEW` |
| | `pengaturan_sistem` | **Pengaturan Sistem** | `Settings` | — |
| | `audit_log` | **Audit Trail & Log** | `ShieldCheck` | — |

---

### B. Perilaku Sidebar di Web: Fixed Overlay vs Mendorong Konten
Berdasarkan implementasi CSS/Tailwind terkini:
- **Status Layout:** **MURNI MENGGUNAKAN SISTEM OVERLAY (MELAYANG)**.
- **Properti CSS Sidebar:**
  ```css
  position: fixed;
  top: 0;
  left: 0;
  bottom: 0;
  height: 100vh;
  width: 280px;
  z-index: 50;
  transform: isDrawerOpen ? 'translateX(0)' : 'translateX(-100%)';
  transition: transform 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  box-shadow: 8px 0 36px rgba(0, 0, 0, 0.40);
  ```
- **Backdrop Overlay (`DashboardLayout.tsx`):**
  Saat sidebar terbuka, muncul lapisan latar belakang semi-transparan (`rgba(0, 0, 0, 0.45)`) dengan efek blur (`backdrop-filter: blur(3px)`) pada `z-index: 40`. Mengklik backdrop atau menekan tombol `Escape` akan otomatis menutup drawer sidebar.
- **Dampak pada Konten Utama:**  
  Konten utama (`<main>`) menggunakan lebar penuh `width: 100%` tanpa pergeseran margin. **Sidebar meluncur di atas konten tanpa mendorong tabel atau merusak layout halaman.**

---

## 3. SISTEM HAK AKSES PERIZINAN

### A. Tampilan Menu "Perizinan" di Web Dashboard
*File Rujukan: [`web-dashboard/src/pages/PerizinanPage.tsx`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/web-dashboard/src/pages/PerizinanPage.tsx#L265-L283)*

1. **Tombol "Ajukan Surat Izin":**
   - **TIDAK ADA / DISEMBUNYIKAN UNTUK ADMIN.**
   - Diatur secara kondisional dengan aturan:
     ```tsx
     {role !== 'admin' && (
       <button onClick={() => setShowAddModal(true)}>Ajukan Surat Izin</button>
     )}
     ```
   - Tombol utama di header untuk Admin hanyalah tombol **"Muat Ulang"** (`RefreshCw`).
2. **Tombol Tindakan di Tabel Perizinan (Kolom Aksi):**
   - **Detail** (`<Eye />`): Melihat rincian alasan izin, tanggal, dan nama penjamin.
   - **Bukti** (`<ImageIcon />`): Melihat lampiran foto surat dokter/keterangan dari pemohon (jika ada).
   - **Verifikasi** (`<Check />`): Muncul khusus untuk perizinan berstatus `menunggu`.
   - **Hapus** (`<Trash2 />`): Menghapus rekaman perizinan dari database.
3. **Tombol di Dalam Modal Verifikasi Keputusan:**
   - Tombol **"Setujui Izin"** (Warna hijau `#047857`)
   - Tombol **"Tolak Izin"** (Warna merah `#b91c1c`)
   - Input catatan petugas dan tombol konfirmasi simpan.

---

### B. Tampilan Menu "Perizinan" di Mobile App
*File Rujukan: [`mobile-app/lib/presentation/perizinan/perizinan_page.dart`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/mobile-app/lib/presentation/perizinan/perizinan_page.dart#L764-L786)*

1. **Tab & Form Pengajuan:**
   - **TIDAK ADA / DISEMBUNYIKAN UNTUK ADMIN.**
   - Pada `PesantrenAppBar`, bagian `bottom` (TabBar) di-set `null` jika role pengguna adalah Admin:
     ```dart
     bottom: isAdmin ? null : TabBar(
       tabs: [Tab(text: 'Daftar Perizinan'), Tab(text: 'Ajukan Surat Izin')],
     )
     ```
   - Form pembuatan izin tidak ditampilkan; Admin langsung disajikan daftar antrean izin santri.
   - `floatingActionButton: null` (tidak ada tombol melayang buat izin).
2. **Tombol Tindakan pada Kartu Izin Antrean:**
   - Tombol **"Tolak"** (`OutlinedButton.icon` warna merah)
   - Tombol **"Setujui"** (`ElevatedButton.icon` warna hijau `AppColors.emerald700`)
   - Tombol lihat lampiran gambar bukti (jika ada).

> **Kesimpulan Hak Akses Perizinan:**  
> **Admin TIDAK MEMILIKI tombol "Ajukan Izin"** baik di Web maupun Mobile. Hak akses Admin **MURNI SEBAGAI VERIFIKATOR / OTORISATOR** yang hanya mengevaluasi pengajuan dengan tombol **"Setujui"** dan **"Tolak"**.

---

## 4. SISTEM MASTER DATA (JENJANG, KELAS, MAPEL)
*File Rujukan: [`backend/app/services/seed_service.py`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/backend/app/services/seed_service.py), [`backend/app/core/database.py`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/backend/app/core/database.py), dan [`backend/app/main.py`](file:///c:/Users/MAHTUM/buat%20aplikasi%20TA/Pesantren-AI-System/backend/app/main.py)*

Berdasarkan konfigurasi inisialisasi database backend saat ini:
- **Status Ketiga Tabel Master:** **100% KOSONG (CLEAN SLATE MODE)** saat sistem pertama kali dijalankan.
- **Rincian Implementasi Backend:**
  1. **Konstanta Seeder:** `DEFAULT_JENJANG = []` (array kosong). Tidak ada perulangan penambahan data default untuk jenjang pendidikan.
  2. **Seeder Dummy Operasional:** Fungsi `seed_operational_demo_data()` berstatus **dinonaktifkan secara permanen** (`logger.info("🚫 Operational dummy seeder is DISABLED")`).
  3. **Pembersihan Otomatis Data Lama (Ghost Data Cleaner):** Pada event startup aplikasi (`seed_default_data()`), backend secara aktif memindai dan menghapus jenjang bawaan seeder lama (`SMK`, `MA`, `SMA`, `MTs`, `SMP`, `SD/MI`). Relasi Foreign Key (`jenjang_id`) pada tabel `kelas`, `santri`, dan `guru` di-*nullify* terlebih dahulu sebelum penghapusan dilakukan agar database terbebas dari pelanggaran foreign key constraint.
  4. **Data Awal yang Dibuat Hanya Role:** Backend hanya memasukkan 4 role dasar RBAC (`admin`, `guru`, `santri`, `wali`) demi berfungsinya sistem autentikasi login JWT.

> **Kesimpulan Master Data:**  
> Tabel **Jenjang**, **Kelas**, dan **Mata Pelajaran** **100% BERSIH & KOSONG**. Pengguna/Admin bebas memasukkan jenjang dan kelas yang sesuai dengan struktur riil pondok pesantren tanpa adanya data bawaan yang mengganggu.

---

## MATRIKS KESIMPULAN AUDIT ADMIN

| Kriteria Pemeriksaan | Hasil Audit Aktual | Referensi Kode |
| :--- | :---: | :--- |
| **KPI Statistik Web & Mobile** | Menggunakan nama spesifik **"Santri Hadir"**, **"Guru Hadir"**, **"Kamera AI"**, dan **"Rekap Bulan Ini"** (Bukan "Kedisiplinan Pondok"). | `DashboardHome.tsx`, `admin_beranda_view.dart` |
| **Posisi Menu Santri & Guru di Mobile** | **Sejajar di baris pertama paling atas** pada 4-column GridView. | `admin_beranda_view.dart#L638-L658` |
| **Pintasan Bawah (Bottom Dock) Mobile** | 5 menu: **Beranda**, **Kamera AI**, **REGISTRASI WAJAH (Center Action)**, **Approval**, **Audit Log**. | `mobile_main_shell.dart#L236-L345` |
| **Sidebar Web Dashboard** | 18 Menu Navigasi dalam 5 Kategori terstruktur. | `Sidebar.tsx#L126-L170` |
| **Sistem Tampilan Sidebar Web** | **Fixed Overlay Drawer** (`z-index: 50`) + Backdrop (`z-index: 40`), **tidak menggeser konten utama**. | `Sidebar.tsx#L174-L194`, `DashboardLayout.tsx` |
| **Hak Akses Menu Perizinan** | **Murni Verifikator (Setujui & Tolak)**. Tombol "Ajukan Izin" disembunyikan total untuk Admin di Web & Mobile. | `PerizinanPage.tsx#L265`, `perizinan_page.dart#L764` |
| **Status Master Data Awal** | **100% Kosong** untuk Jenjang, Kelas, dan Mapel (Clean Slate Mode). | `seed_service.py#L26`, `seed_service.py#L84` |

