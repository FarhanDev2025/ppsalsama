"""
Pesantren AI System - Pydantic Schemas
Request/Response schemas for all API endpoints.
"""
from datetime import datetime, date, time
from typing import Optional, List
from pydantic import BaseModel, EmailStr, Field, field_validator, model_validator
import re


# ==================== BASE ====================

class BaseResponse(BaseModel):
    """Standard API response wrapper."""
    success: bool = True
    message: str = "Berhasil"


class PaginatedResponse(BaseModel):
    """Paginated response."""
    total: int
    page: int
    per_page: int
    pages: int


# ==================== AUTH ====================

class RegisterRequest(BaseModel):
    username: Optional[str] = None
    email: EmailStr
    password: str = Field(..., min_length=6, max_length=100)
    nama_lengkap: str = Field(..., min_length=2, max_length=255)
    tanggal_lahir: Optional[date] = None
    tempat_lahir: str = Field(..., min_length=1, max_length=100)
    alamat: str = Field(..., min_length=1)
    jenis_kelamin: str = Field(..., min_length=1)
    role: str = Field(..., pattern="^(guru|wali|wali_santri|santri)$")
    no_telepon: str = Field(..., min_length=6, max_length=25)
    nomor_hp_wali: Optional[str] = Field(None, max_length=25)  # Nullable / Opsional
    identitas_id: Optional[str] = None  # ID / NIS / NIP (Santri=NIS, Guru=NIP, Wali Santri=None)
    anak_nis: Optional[str] = None  # NIS Anak (Santri) yang Diwakili untuk Wali Santri

    model_config = {"extra": "ignore"}

    @model_validator(mode="before")
    @classmethod
    def resolve_synonyms(cls, data):
        if isinstance(data, dict):
            if "full_name" in data and "nama_lengkap" not in data:
                data["nama_lengkap"] = data["full_name"]
            if "phone" in data and "no_telepon" not in data:
                data["no_telepon"] = data["phone"]
            if "id" in data and "identitas_id" not in data:
                data["identitas_id"] = data["id"]
            if "nis" in data and "identitas_id" not in data:
                data["identitas_id"] = data["nis"]
            if "nip" in data and "identitas_id" not in data:
                data["identitas_id"] = data["nip"]
            if "nis_anak" in data and "anak_nis" not in data:
                data["anak_nis"] = data["nis_anak"]
            if "nis_santri" in data and "anak_nis" not in data:
                data["anak_nis"] = data["nis_santri"]
            if "gender" in data and "jenis_kelamin" not in data:
                data["jenis_kelamin"] = data["gender"]
            if "address" in data and "alamat" not in data:
                data["alamat"] = data["address"]
            if "birth_place" in data and "tempat_lahir" not in data:
                data["tempat_lahir"] = data["birth_place"]
            if "pob" in data and "tempat_lahir" not in data:
                data["tempat_lahir"] = data["pob"]
            if "jenis_kelamin" in data and data["jenis_kelamin"]:
                val = str(data["jenis_kelamin"]).strip().lower()
                if "laki" in val:
                    data["jenis_kelamin"] = "laki-laki"
                elif "perempuan" in val or "wanita" in val:
                    data["jenis_kelamin"] = "perempuan"
        return data


class LoginRequest(BaseModel):
    username: Optional[str] = None
    identifier: Optional[str] = None
    login_identifier: Optional[str] = None
    email: Optional[str] = None
    phone: Optional[str] = None
    no_telepon: Optional[str] = None
    username_or_email: Optional[str] = None
    password: str
    role: Optional[str] = None

    @model_validator(mode="after")
    def resolve_and_validate_login_identifier(self):
        if not self.login_identifier:
            for val in (self.username, self.email, self.identifier, self.phone, self.no_telepon, self.username_or_email):
                if val and str(val).strip():
                    self.login_identifier = str(val).strip()
                    break
        if self.login_identifier:
            # Pastikan username dan email terisi otomatis jika belum ada untuk kompatibilitas penuh
            if not self.username:
                self.username = self.login_identifier
            if not self.email and "@" in self.login_identifier:
                self.email = self.login_identifier
        else:
            raise ValueError("Kredensial login (Email, No HP, Username, atau ID Santri) wajib diisi.")
        return self


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int = 1800
    user: "UserResponse"


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class ChangePasswordRequest(BaseModel):
    old_password: str
    new_password: str = Field(..., min_length=8)


class ResetPasswordRequest(BaseModel):
    email: str = Field(..., description="Alamat email akun")


class VerifyOTPRequest(BaseModel):
    email: str
    otp: str = Field(..., min_length=4, max_length=10)
    new_password: str = Field(..., min_length=6)


class VerifyOTPOnlyRequest(BaseModel):
    email: str
    otp: str = Field(..., min_length=4, max_length=10)


# ==================== USER ====================

class UserResponse(BaseModel):
    id: int
    username: str
    email: Optional[str] = None
    nama_lengkap: str
    no_telepon: Optional[str] = None
    nomor_hp_wali: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    tempat_lahir: Optional[str] = None
    alamat: Optional[str] = None
    jenis_kelamin: Optional[str] = None
    identitas_id: Optional[str] = None
    is_approved: bool = False
    role_id: int
    role_nama: Optional[str] = None
    role: Optional[str] = None
    status: str
    foto_profil: Optional[str] = None
    last_login: Optional[datetime] = None
    created_at: datetime
    access_token: Optional[str] = None
    token_type: Optional[str] = None

    model_config = {"from_attributes": True}

    @model_validator(mode="after")
    def populate_role_fields(self):
        if not self.role and self.role_nama:
            self.role = self.role_nama
        elif not self.role_nama and self.role:
            self.role_nama = self.role
        if hasattr(self, "jenis_kelamin") and self.jenis_kelamin is not None:
            # Format nicely or stringify enum
            if hasattr(self.jenis_kelamin, "value"):
                self.jenis_kelamin = self.jenis_kelamin.value
        return self


class UserUpdateRequest(BaseModel):
    nama_lengkap: Optional[str] = None
    email: Optional[str] = None
    no_telepon: Optional[str] = None
    foto_profil: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    jenis_kelamin: Optional[str] = None


class UserVerifyRequest(BaseModel):
    status: str = Field(..., pattern="^(active|rejected|suspended)$")
    catatan: Optional[str] = None


class AdminUserCreateRequest(BaseModel):
    nama_lengkap: str = Field(..., min_length=2, max_length=255)
    password: str = Field(..., min_length=6, description="Kata sandi akun yang dibuat oleh admin")
    role: str = Field(..., description="Role akun: santri, guru, wali, admin")
    email: Optional[str] = None
    username: Optional[str] = None
    jenis_kelamin: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    no_telepon: Optional[str] = None
    nomor_hp_wali: Optional[str] = None
    identitas_id: Optional[str] = None
    kelas_id: Optional[int] = None
    santri_id: Optional[int] = None
    hubungan: Optional[str] = None
    bidang_studi: Optional[str] = None

    model_config = {"extra": "ignore"}


class UserListResponse(BaseResponse):
    data: List[UserResponse]
    pagination: PaginatedResponse


# ==================== JENJANG PENDIDIKAN ====================

class JenjangCreateRequest(BaseModel):
    kode: str = Field(..., min_length=1, max_length=50)
    nama: str = Field(..., min_length=2, max_length=100)
    keterangan: Optional[str] = None
    urutan: Optional[int] = 1
    is_active: Optional[bool] = True


class JenjangUpdateRequest(BaseModel):
    kode: Optional[str] = None
    nama: Optional[str] = None
    keterangan: Optional[str] = None
    urutan: Optional[int] = None
    is_active: Optional[bool] = None


class JenjangResponse(BaseModel):
    id: int
    kode: str
    nama: str
    keterangan: Optional[str] = None
    urutan: int = 1
    is_active: bool = True
    jumlah_kelas: Optional[int] = None
    jumlah_santri: Optional[int] = None
    jumlah_guru: Optional[int] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== GURU ====================

class GuruCreateRequest(BaseModel):
    user_id: Optional[int] = None
    nip: Optional[str] = None
    nama_lengkap: str = Field(..., min_length=2, max_length=255)
    jenis_kelamin: str = Field(..., pattern="^(laki-laki|perempuan)$")
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    no_telepon: Optional[str] = None
    bidang_studi: Optional[str] = None
    spesialisasi: Optional[str] = None
    jenjang_id: Optional[int] = None
    email: Optional[str] = None
    password: Optional[str] = None

    model_config = {"extra": "ignore"}


class GuruUpdateRequest(BaseModel):
    nip: Optional[str] = None
    nama_lengkap: Optional[str] = None
    jenis_kelamin: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    no_telepon: Optional[str] = None
    bidang_studi: Optional[str] = None
    spesialisasi: Optional[str] = None
    jenjang_id: Optional[int] = None
    password: Optional[str] = None
    is_active: Optional[bool] = None

    model_config = {"extra": "ignore"}


class GuruResponse(BaseModel):
    id: int
    user_id: Optional[int] = None
    nip: Optional[str] = None
    nama_lengkap: str
    jenis_kelamin: str
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    no_telepon: Optional[str] = None
    bidang_studi: Optional[str] = None
    foto: Optional[str] = None
    jenjang_id: Optional[int] = None
    jenjang_nama: Optional[str] = None
    jenjang_kode: Optional[str] = None
    is_active: bool
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== SANTRI ====================

class SantriCreateRequest(BaseModel):
    nis: str = Field(..., min_length=1, max_length=50)
    nama_lengkap: str = Field(..., min_length=2, max_length=255)
    jenis_kelamin: str = Field(..., pattern="^(laki-laki|perempuan)$")
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    kelas_id: Optional[int] = None
    jenjang_id: Optional[int] = None
    no_telepon_wali: Optional[str] = None
    email: Optional[str] = None
    password: Optional[str] = None

    model_config = {"extra": "ignore"}


class SantriUpdateRequest(BaseModel):
    nis: Optional[str] = None
    nama_lengkap: Optional[str] = None
    jenis_kelamin: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    kelas_id: Optional[int] = None
    jenjang_id: Optional[int] = None
    no_telepon_wali: Optional[str] = None
    password: Optional[str] = None
    is_active: Optional[bool] = None

    model_config = {"extra": "ignore"}


class SantriResponse(BaseModel):
    id: int
    user_id: Optional[int] = None
    nis: str
    nama_lengkap: str
    jenis_kelamin: str
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    kelas_id: Optional[int] = None
    kelas_nama: Optional[str] = None
    jenjang_id: Optional[int] = None
    jenjang_nama: Optional[str] = None
    jenjang_kode: Optional[str] = None
    foto: Optional[str] = None
    is_active: bool
    face_registered: bool
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== WALI ====================

class WaliCreateRequest(BaseModel):
    user_id: Optional[int] = None
    santri_id: int
    nama_lengkap: str = Field(..., min_length=2, max_length=255)
    hubungan: str = Field(..., max_length=50)
    no_telepon: Optional[str] = None
    alamat: Optional[str] = None
    pekerjaan: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    jenis_kelamin: Optional[str] = None
    username: Optional[str] = None
    email: Optional[str] = None
    password: Optional[str] = None

    model_config = {"extra": "ignore"}


class WaliUpdateRequest(BaseModel):
    nama_lengkap: Optional[str] = None
    hubungan: Optional[str] = None
    no_telepon: Optional[str] = None
    alamat: Optional[str] = None
    pekerjaan: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    jenis_kelamin: Optional[str] = None
    username: Optional[str] = None
    email: Optional[str] = None
    password: Optional[str] = None

    model_config = {"extra": "ignore"}


class WaliResponse(BaseModel):
    id: int
    user_id: int
    santri_id: int
    nama_lengkap: str
    hubungan: str
    no_telepon: Optional[str] = None
    alamat: Optional[str] = None
    pekerjaan: Optional[str] = None
    santri_nama: Optional[str] = None
    username: Optional[str] = None
    email: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== KELAS ====================

class KelasCreateRequest(BaseModel):
    nama_kelas: str = Field(..., min_length=1, max_length=100)
    tingkat: Optional[str] = None
    jenjang_id: Optional[int] = None
    kapasitas: Optional[int] = Field(None, gt=0)
    ruangan: Optional[str] = None


class KelasUpdateRequest(BaseModel):
    nama_kelas: Optional[str] = None
    tingkat: Optional[str] = None
    jenjang_id: Optional[int] = None
    kapasitas: Optional[int] = None
    ruangan: Optional[str] = None
    is_active: Optional[bool] = None


class KelasResponse(BaseModel):
    id: int
    nama_kelas: str
    tingkat: Optional[str] = None
    jenjang_id: Optional[int] = None
    jenjang_nama: Optional[str] = None
    jenjang_kode: Optional[str] = None
    kapasitas: Optional[int] = None
    ruangan: Optional[str] = None
    is_active: bool
    jumlah_santri: Optional[int] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== MATA PELAJARAN ====================

class MataPelajaranCreateRequest(BaseModel):
    kode: str = Field(..., min_length=1, max_length=20)
    nama: str = Field(..., min_length=2, max_length=200)
    deskripsi: Optional[str] = None


class MataPelajaranUpdateRequest(BaseModel):
    kode: Optional[str] = None
    nama: Optional[str] = None
    deskripsi: Optional[str] = None
    is_active: Optional[bool] = None


class MataPelajaranResponse(BaseModel):
    id: int
    kode: str
    nama: str
    deskripsi: Optional[str] = None
    is_active: bool
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== JADWAL ====================

class JadwalCreateRequest(BaseModel):
    guru_id: int
    mata_pelajaran_id: int
    kelas_id: int
    hari: str = Field(..., pattern="^(senin|selasa|rabu|kamis|jumat|sabtu|minggu)$")
    jam_mulai: time
    jam_selesai: time
    ruangan: str = Field(..., max_length=100)


class JadwalUpdateRequest(BaseModel):
    guru_id: Optional[int] = None
    mata_pelajaran_id: Optional[int] = None
    kelas_id: Optional[int] = None
    hari: Optional[str] = None
    jam_mulai: Optional[time] = None
    jam_selesai: Optional[time] = None
    ruangan: Optional[str] = None
    is_active: Optional[bool] = None


class JadwalResponse(BaseModel):
    id: int
    guru_id: int
    mata_pelajaran_id: int
    kelas_id: int
    hari: str
    jam_mulai: time
    jam_selesai: time
    ruangan: str
    guru_nama: Optional[str] = None
    mata_pelajaran_nama: Optional[str] = None
    kelas_nama: Optional[str] = None
    is_active: bool
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== KAMERA ====================

class KameraCreateRequest(BaseModel):
    nama: str = Field(..., max_length=200)
    lokasi: str = Field(..., max_length=200)
    stream_url: str = Field(..., max_length=500)
    tipe: str = Field(default="ip_camera")
    protokol: str = Field(default="http")
    resolution_width: Optional[int] = None
    resolution_height: Optional[int] = None
    fps: Optional[int] = None
    is_active: Optional[bool] = True


class KameraUpdateRequest(BaseModel):
    nama: Optional[str] = None
    lokasi: Optional[str] = None
    stream_url: Optional[str] = None
    tipe: Optional[str] = None
    protokol: Optional[str] = None
    resolution_width: Optional[int] = None
    resolution_height: Optional[int] = None
    fps: Optional[int] = None
    is_active: Optional[bool] = None


class KameraResponse(BaseModel):
    id: int
    nama: str
    lokasi: str
    stream_url: str
    tipe: str
    protokol: str
    status: str
    resolution_width: Optional[int] = None
    resolution_height: Optional[int] = None
    fps: Optional[int] = None
    is_active: bool
    last_connected: Optional[datetime] = None
    last_error: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class KameraTestResponse(BaseModel):
    connected: bool
    message: str
    fps: Optional[float] = None


# ==================== FACE ENROLLMENT ====================

class FaceEnrollmentResponse(BaseModel):
    id: int
    santri_id: int
    sample_index: int
    quality_score: Optional[float] = None
    foto_path: Optional[str] = None
    is_active: bool
    created_at: datetime

    model_config = {"from_attributes": True}


class FaceEnrollmentStatusResponse(BaseModel):
    santri_id: int
    santri_nama: str
    face_registered: bool
    total_samples: int
    samples: List[FaceEnrollmentResponse]


# ==================== ABSENSI SANTRI ====================

class AbsensiSantriResponse(BaseModel):
    id: int
    santri_id: int
    santri_nama: Optional[str] = None
    santri_nis: Optional[str] = None
    kelas_id: Optional[int] = None
    kelas_nama: Optional[str] = None
    jadwal_id: Optional[int] = None
    mata_pelajaran_nama: Optional[str] = None
    guru_nama: Optional[str] = None
    kamera_id: Optional[int] = None
    lokasi_kamera: Optional[str] = None
    tanggal: date
    waktu_masuk: Optional[datetime] = None
    waktu_keluar: Optional[datetime] = None
    status: str
    confidence_score: Optional[float] = None
    similarity_score: Optional[float] = None
    catatan: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class AbsensiSantriCreateRequest(BaseModel):
    """Used by AI engine to record attendance."""
    santri_id: int
    track_id: Optional[str] = None
    kamera_id: Optional[int] = None
    confidence_score: Optional[float] = None
    similarity_score: Optional[float] = None
    lokasi_kamera: Optional[str] = None


class AbsensiSantriManualRequest(BaseModel):
    """Used by teachers or admin for manual attendance entry/excuses."""
    santri_id: int
    tanggal: Optional[date] = None
    status: str = Field(..., pattern="^(hadir|terlambat|tidak_hadir|izin|sakit)$")
    catatan: Optional[str] = None

    @model_validator(mode="before")
    @classmethod
    def normalize_status_alias(cls, data):
        if isinstance(data, dict) and isinstance(data.get("status"), str):
            raw = data["status"].strip().lower()
            if raw in ("alpa", "alfa"):
                data["status"] = "tidak_hadir"
            else:
                data["status"] = raw
        return data


class AbsensiSantriUpdateStatusRequest(BaseModel):
    status: str = Field(..., pattern="^(hadir|terlambat|tidak_hadir|izin|sakit)$")
    catatan: Optional[str] = None

    @model_validator(mode="before")
    @classmethod
    def normalize_status_alias(cls, data):
        if isinstance(data, dict) and isinstance(data.get("status"), str):
            raw = data["status"].strip().lower()
            if raw in ("alpa", "alfa"):
                data["status"] = "tidak_hadir"
            else:
                data["status"] = raw
        return data


# ==================== ABSENSI GURU ====================

class AbsensiGuruCreateRequest(BaseModel):
    latitude: float = Field(..., description="Koordinat GPS Latitude")
    longitude: float = Field(..., description="Koordinat GPS Longitude")
    foto: Optional[str] = Field(None, description="Foto selfie absensi (path atau base64)")
    catatan: Optional[str] = None


class AbsensiGuruManualRequest(BaseModel):
    guru_id: int
    tanggal: Optional[date] = None
    status: str = Field(..., pattern="^(hadir|terlambat|tidak_hadir|izin|sakit)$")
    catatan: Optional[str] = None

    @model_validator(mode="before")
    @classmethod
    def normalize_status_alias(cls, data):
        if isinstance(data, dict) and isinstance(data.get("status"), str):
            raw = data["status"].strip().lower()
            if raw in ("alpa", "alfa"):
                data["status"] = "tidak_hadir"
            else:
                data["status"] = raw
        return data


class AbsensiGuruResponse(BaseModel):
    id: int
    guru_id: int
    guru_nama: Optional[str] = None
    guru_nip: Optional[str] = None
    bidang_studi: Optional[str] = None
    tanggal: date
    waktu: datetime
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    foto_path: Optional[str] = None
    status: str
    catatan: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== NOTIFIKASI ====================

class NotifikasiResponse(BaseModel):
    id: int
    user_id: int
    tipe: str
    judul: str
    pesan: str
    is_read: bool
    data_json: Optional[dict] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class NotifikasiCreateRequest(BaseModel):
    user_id: int
    tipe: str = Field(default="absensi", max_length=50)
    judul: str = Field(..., min_length=2, max_length=255)
    pesan: str = Field(..., min_length=2)
    data_json: Optional[dict] = None


class NotifikasiBroadcastRequest(BaseModel):
    target_role: Optional[str] = Field("wali", pattern="^(admin|guru|wali|wali_santri|santri|all)$")
    judul: str = Field(..., min_length=2, max_length=255)
    pesan: str = Field(..., min_length=2)
    tipe: str = Field(default="absensi", max_length=50)
    kelas_id: Optional[int] = None


# ==================== AUDIT LOG ====================

class AuditLogResponse(BaseModel):
    id: int
    user_id: Optional[int] = None
    username: Optional[str] = None
    action: str
    entity_type: str
    entity_id: Optional[int] = None
    detail: Optional[str] = None
    ip_address: Optional[str] = None
    user_agent: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== AI ASSISTANT ====================

class AIAssistantRequest(BaseModel):
    pertanyaan: Optional[str] = None
    question: Optional[str] = None

    @model_validator(mode="before")
    @classmethod
    def validate_pertanyaan(cls, data):
        if isinstance(data, dict):
            val = (data.get("pertanyaan") or data.get("question") or "").strip()
            if not val:
                raise ValueError("Pertanyaan tidak boleh kosong.")
            data["pertanyaan"] = val
            data["question"] = val
        return data


class AIAssistantResponse(BaseModel):
    pertanyaan: str
    jawaban: str
    data: Optional[dict] = None
    role: Optional[str] = None
    suggested_questions: Optional[List[str]] = None


# ==================== LAPORAN ====================

class LaporanRequest(BaseModel):
    tipe: str = Field(
        default="presensi_santri",
        pattern="^(presensi_santri|presensi_guru|rekap_harian|rekap_bulanan|rekap_mingguan|rekap_semester)$",
    )
    tanggal_mulai: Optional[date] = None
    tanggal_selesai: Optional[date] = None
    kelas_id: Optional[int] = None
    period: Optional[str] = None
    date: Optional[str] = None
    month: Optional[int] = Field(default=None, ge=1, le=12)
    year: Optional[int] = Field(default=None, ge=1990, le=2100)
    semester_type: Optional[str] = None
    role: Optional[str] = None


class LaporanResponse(BaseModel):
    tipe: str
    tanggal_mulai: date
    tanggal_selesai: date
    data: dict
    generated_at: datetime


# ==================== DASHBOARD ====================

class RekapKategoriStat(BaseModel):
    count: int = 0
    unique_santri: int = 0
    percentage: float = 0.0


class RekapAbsensiSummary(BaseModel):
    period: str = "monthly"
    period_label: str = "Bulanan"
    start_date: str
    end_date: str
    bulan: str
    tahun: int
    semester: str
    semester_key: Optional[str] = None
    tahun_ajaran: Optional[str] = None
    total: int = 0
    unique_santri: int = 0
    hadir: RekapKategoriStat = RekapKategoriStat()
    izin: RekapKategoriStat = RekapKategoriStat()
    alfa: RekapKategoriStat = RekapKategoriStat()
    sakit: RekapKategoriStat = RekapKategoriStat()


class DashboardResponse(BaseModel):
    total_santri: int = 0
    total_guru: int = 0
    total_kelas: int = 0
    total_kamera: int = 0
    santri_hadir_hari_ini: int = 0
    santri_hadir: Optional[int] = 0
    santri_tidak_hadir_hari_ini: int = 0
    guru_hadir_hari_ini: int = 0
    guru_hadir: Optional[int] = 0
    guru_tidak_hadir_hari_ini: Optional[int] = 0
    kamera_aktif: int = 0
    kamera_error: int = 0
    akun_menunggu_verifikasi: int = 0
    izin_pending: Optional[int] = 0
    persen_hadir: Optional[float] = 0.0
    persen_izin: Optional[float] = 0.0
    persen_alfa: Optional[float] = 0.0
    persen_sakit: Optional[float] = 0.0
    santri_izin_sakit: Optional[int] = 0
    santri_izin: Optional[int] = 0
    santri_sakit: Optional[int] = 0
    santri_alpa: Optional[int] = 0
    persentase_kehadiran: Optional[float] = 0.0
    period: str = "monthly"
    period_label: str = "Bulanan"
    period_start: Optional[str] = None
    period_end: Optional[str] = None
    bulan: Optional[str] = None
    tahun: Optional[int] = None
    semester: Optional[str] = None
    semester_key: Optional[str] = None
    tahun_ajaran: Optional[str] = None
    rekap_hadir: int = 0
    rekap_izin: int = 0
    rekap_alfa: int = 0
    rekap_sakit: int = 0
    rekap_total: int = 0
    rekap_absensi: Optional[RekapAbsensiSummary] = None


class AttendanceDetailItem(BaseModel):
    id: int
    santri_id: int
    santri_nama: str
    santri_nis: str = "-"
    kelas_nama: str = "-"
    status: str
    status_label: str
    kategori: str
    tanggal: str
    tanggal_formatted: str
    hari: str
    bulan: str
    bulan_angka: int
    tahun: int
    semester: str
    semester_nama: str
    tahun_ajaran: str
    waktu_masuk: Optional[str] = None
    waktu_keluar: Optional[str] = None
    lokasi_kamera: Optional[str] = None
    catatan: Optional[str] = None


class AttendanceDetailsResponse(BaseModel):
    success: bool = True
    category: str
    category_label: str
    period: str
    period_label: str
    start_date: str
    end_date: str
    bulan: str
    tahun: int
    semester: str
    semester_key: Optional[str] = None
    tahun_ajaran: Optional[str] = None
    total: int = 0
    unique_santri: int = 0
    data: List[AttendanceDetailItem] = []


class RecentActivityItem(BaseModel):
    id: int
    role: str = "santri"
    entity_id: int
    santri_id: Optional[int] = None
    guru_id: Optional[int] = None
    nama: str
    santri_nama: Optional[str] = None
    guru_nama: Optional[str] = None
    santri_nis: Optional[str] = None
    nip: Optional[str] = None
    kelas_nama: Optional[str] = None
    bidang_studi: Optional[str] = None
    sub_info: Optional[str] = None
    tanggal: str
    waktu: Optional[datetime] = None
    waktu_masuk: Optional[datetime] = None
    waktu_keluar: Optional[datetime] = None
    status: str
    status_label: str
    confidence_score: Optional[float] = None
    similarity_score: Optional[float] = None
    lokasi_kamera: Optional[str] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    metode: str
    catatan: Optional[str] = None


class RecentActivitiesResponse(BaseModel):
    success: bool = True
    role: str = "santri"
    date: str
    total: int = 0
    data: List[RecentActivityItem] = []


# ==================== RECOGNITION EVENTS ====================

class RecognitionEventResponse(BaseModel):
    id: int
    santri_id: Optional[int] = None
    santri_nama: Optional[str] = None
    santri_nis: Optional[str] = None
    track_id: Optional[str] = None
    kamera_id: Optional[int] = None
    lokasi_kamera: Optional[str] = None
    confidence_score: Optional[float] = None
    similarity_score: Optional[float] = None
    is_matched: bool
    event_type: str
    snapshot_path: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


# ==================== NILAI AKADEMIK & UJIAN ====================

class NilaiSantriCreateRequest(BaseModel):
    santri_id: int
    kelas_id: Optional[int] = None
    mapel_id: Optional[int] = None
    guru_id: Optional[int] = None
    kategori_nilai: str = Field(..., description="Nilai Mingguan, Nilai Bulanan, Nilai Tahunan, Nilai Ujian Semester 1, Nilai Ujian Semester 2")
    skor_nilai: float = Field(..., ge=0, le=100)
    semester: Optional[str] = None
    tahun_ajaran: Optional[str] = None
    keterangan: Optional[str] = None
    tanggal: date

    model_config = {"extra": "ignore"}

    @model_validator(mode="before")
    @classmethod
    def resolve_mapel_alias(cls, data):
        if isinstance(data, dict):
            if "mata_pelajaran_id" in data and data.get("mapel_id") is None:
                data["mapel_id"] = data["mata_pelajaran_id"]
        return data


class NilaiSantriUpdateRequest(BaseModel):
    santri_id: Optional[int] = None
    kelas_id: Optional[int] = None
    mapel_id: Optional[int] = None
    guru_id: Optional[int] = None
    kategori_nilai: Optional[str] = None
    skor_nilai: Optional[float] = Field(None, ge=0, le=100)
    semester: Optional[str] = None
    tahun_ajaran: Optional[str] = None
    keterangan: Optional[str] = None
    tanggal: Optional[date] = None

    model_config = {"extra": "ignore"}

    @model_validator(mode="before")
    @classmethod
    def resolve_mapel_alias(cls, data):
        if isinstance(data, dict):
            if "mata_pelajaran_id" in data and data.get("mapel_id") is None:
                data["mapel_id"] = data["mata_pelajaran_id"]
        return data


class NilaiSantriResponse(BaseModel):
    id: int
    santri_id: int
    santri_nama: Optional[str] = None
    santri_nis: Optional[str] = None
    kelas_id: Optional[int] = None
    kelas_nama: Optional[str] = None
    mapel_id: Optional[int] = None
    mapel_nama: Optional[str] = None
    guru_id: Optional[int] = None
    guru_nama: Optional[str] = None
    kategori_nilai: str
    skor_nilai: float
    nilai_huruf: Optional[str] = None
    nilai_display: Optional[str] = None
    semester: Optional[str] = None
    tahun_ajaran: Optional[str] = None
    keterangan: Optional[str] = None
    tanggal: date
    created_at: Optional[datetime] = None

    model_config = {"from_attributes": True}



