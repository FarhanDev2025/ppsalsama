/**
 * Pesantren AI System - Web Dashboard TypeScript Definitions
 */

export type UserRole = 'admin' | 'guru' | 'wali' | 'wali_santri' | 'santri';

export interface User {
  id: number;
  username: string;
  email: string;
  role: UserRole;
  role_nama?: string;
  status: 'active' | 'pending' | 'verified' | 'rejected' | 'suspended';
  is_approved?: boolean;
  created_at: string;
  nama_lengkap?: string;
  no_telepon?: string;
  foto_profil?: string;
}

export interface AuthResponse {
  access_token: string;
  refresh_token: string;
  token_type: string;
  expires_in?: number;
  user: User;
}

export interface PaginationMeta {
  total: number;
  page: number;
  per_page: number;
  pages: number;
}

export interface ApiResponse<T> {
  success: boolean;
  data: T;
  pagination?: PaginationMeta;
  message?: string;
  total?: number;
}

export interface Jenjang {
  id: number;
  kode: string;
  nama: string;
  keterangan?: string;
  urutan?: number;
  is_active: boolean;
  jumlah_kelas?: number;
  jumlah_santri?: number;
  jumlah_guru?: number;
  created_at?: string;
}

export interface Santri {
  id: number;
  user_id?: number;
  nis: string;
  nama_lengkap: string;
  jenis_kelamin: 'laki-laki' | 'perempuan' | string;
  tempat_lahir?: string;
  tanggal_lahir?: string;
  alamat?: string;
  kelas_id?: number;
  kelas_nama?: string;
  jenjang_id?: number;
  jenjang_nama?: string;
  jenjang_kode?: string;
  foto?: string;
  face_registered: boolean;
  is_active: boolean;
  created_at?: string;
}

export interface Guru {
  id: number;
  user_id?: number;
  nip?: string;
  nama_lengkap: string;
  jenis_kelamin: 'laki-laki' | 'perempuan' | string;
  tempat_lahir?: string;
  tanggal_lahir?: string;
  alamat?: string;
  no_telepon?: string;
  bidang_studi?: string;
  jenjang_id?: number;
  jenjang_nama?: string;
  jenjang_kode?: string;
  foto?: string;
  is_active: boolean;
  created_at?: string;
}

export interface Wali {
  id: number;
  user_id?: number;
  santri_id: number;
  nama_lengkap: string;
  hubungan: string;
  no_telepon?: string;
  alamat?: string;
  pekerjaan?: string;
  santri_nama?: string;
  santri_nis?: string;
  username?: string;
  email?: string;
  created_at?: string;
}

export interface Kelas {
  id: number;
  nama_kelas: string;
  jenjang_id?: number;
  jenjang_nama?: string;
  jenjang_kode?: string;
  tingkat?: string;
  kapasitas?: number;
  ruangan?: string;
  is_active: boolean;
  jumlah_santri?: number;
  created_at?: string;
}

export interface MataPelajaran {
  id: number;
  kode: string;
  nama: string;
  deskripsi?: string;
  is_active: boolean;
  created_at?: string;
}

export interface Jadwal {
  id: number;
  guru_id: number;
  mata_pelajaran_id: number;
  kelas_id: number;
  hari: 'senin' | 'selasa' | 'rabu' | 'kamis' | 'jumat' | 'sabtu' | 'minggu' | string;
  jam_mulai: string;
  jam_selesai: string;
  ruangan: string;
  guru_nama?: string;
  mata_pelajaran_nama?: string;
  kelas_nama?: string;
  is_active: boolean;
  created_at?: string;
}

export interface PresensiRecord {
  id: number;
  santri_id: number;
  santri_nama: string;
  santri_nis: string;
  kelas_nama: string;
  jadwal_id?: number;
  mata_pelajaran_nama?: string;
  guru_nama?: string;
  tanggal: string;
  waktu_masuk?: string;
  status: 'hadir' | 'terlambat' | 'tidak_hadir' | 'izin' | 'sakit';
  confidence_score?: number;
  similarity_score?: number;
  lokasi_kamera?: string;
  catatan?: string;
}

export interface DashboardStats {
  total_santri: number;
  total_guru: number;
  total_kelas: number;
  total_kamera: number;
  santri_hadir_hari_ini: number;
  santri_tidak_hadir_hari_ini: number;
  guru_hadir_hari_ini: number;
  kamera_aktif: number;
}

export interface KameraCCTV {
  id: number;
  nama: string;
  lokasi: string;
  stream_url: string;
  tipe: 'ip_camera' | 'webcam' | 'rtsp' | string;
  protokol: 'http' | 'mjpeg' | 'rtsp' | string;
  status: 'active' | 'inactive' | 'error' | string;
  resolution_width?: number;
  resolution_height?: number;
  fps?: number;
  is_active: boolean;
  last_connected?: string;
  last_error?: string;
  created_at?: string;
}

export interface AuditLogEntry {
  id: number;
  user_id?: number;
  username?: string;
  action: string;
  entity_type?: string;
  entity_id?: number;
  detail?: string;
  ip_address?: string;
  user_agent?: string;
  created_at: string;
}

export interface AbsensiGuruRecord {
  id: number;
  guru_id: number;
  guru_nama?: string;
  guru_nip?: string;
  bidang_studi?: string;
  tanggal: string;
  waktu: string;
  latitude?: number | null;
  longitude?: number | null;
  foto_path?: string;
  status: 'hadir' | 'terlambat' | 'tidak_hadir' | 'izin' | 'sakit' | string;
  catatan?: string;
}

export interface RecentActivityItem {
  id: number;
  role: 'santri' | 'guru' | string;
  entity_id: number;
  santri_id?: number | null;
  guru_id?: number | null;
  nama: string;
  santri_nama?: string | null;
  guru_nama?: string | null;
  santri_nis?: string | null;
  nip?: string | null;
  kelas_nama?: string | null;
  bidang_studi?: string | null;
  sub_info?: string | null;
  tanggal: string;
  waktu?: string | null;
  waktu_masuk?: string | null;
  waktu_keluar?: string | null;
  status: string;
  status_label: string;
  confidence_score?: number | null;
  similarity_score?: number | null;
  lokasi_kamera?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  metode: string;
  catatan?: string | null;
}

export interface RecentActivitiesResponse {
  success: boolean;
  role: 'santri' | 'guru' | string;
  date: string;
  total: number;
  data: RecentActivityItem[];
}

export interface FaceSample {
  id: number;
  santri_id: number;
  sample_index: number;
  quality_score?: number;
  foto_path?: string;
  is_active: boolean;
  created_at: string;
}

export interface FaceEnrollmentStatus {
  santri_id: number;
  santri_nama: string;
  face_registered: boolean;
  total_samples: number;
  samples: FaceSample[];
}

