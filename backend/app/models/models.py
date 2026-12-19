"""
Pesantren AI System - SQLAlchemy Models
14 tabel sesuai spesifikasi:
1. users, 2. roles, 3. guru, 4. santri, 5. wali, 6. kelas,
7. mata_pelajaran, 8. jadwal, 9. kamera_cctv, 10. face_embedding,
11. absensi_santri, 12. absensi_guru, 13. notifikasi, 14. audit_log
"""
from datetime import datetime, date, time
from typing import Optional, List
from sqlalchemy import (
    Column, Integer, String, Text, Boolean, Float, DateTime, Date, Time,
    ForeignKey, LargeBinary, JSON, Enum as SAEnum, UniqueConstraint, Index,
    func, text,
)
from sqlalchemy.orm import relationship, Mapped, mapped_column
from app.core.database import Base
import enum


# ========== ENUMS ==========

class UserStatus(str, enum.Enum):
    PENDING = "pending"
    ACTIVE = "active"
    REJECTED = "rejected"
    SUSPENDED = "suspended"


class JenisKelamin(str, enum.Enum):
    LAKI_LAKI = "laki-laki"
    PEREMPUAN = "perempuan"


class StatusKehadiran(str, enum.Enum):
    HADIR = "hadir"
    TERLAMBAT = "terlambat"
    TIDAK_HADIR = "tidak_hadir"
    IZIN = "izin"
    SAKIT = "sakit"


class HariEnum(str, enum.Enum):
    SENIN = "senin"
    SELASA = "selasa"
    RABU = "rabu"
    KAMIS = "kamis"
    JUMAT = "jumat"
    SABTU = "sabtu"
    MINGGU = "minggu"


class StatusKamera(str, enum.Enum):
    ACTIVE = "active"
    INACTIVE = "inactive"
    ERROR = "error"
    MAINTENANCE = "maintenance"


class NotifikasiTipe(str, enum.Enum):
    AKUN_BARU = "akun_baru"
    KAMERA_ERROR = "kamera_error"
    JADWAL = "jadwal"
    ABSENSI = "absensi"
    ANAK_MASUK = "anak_masuk"
    ANAK_BELUM_HADIR = "anak_belum_hadir"


def pg_enum(enum_cls, name: str):
    """Helper to ensure SQLAlchemy maps Python Enum to PostgreSQL enum using lowercase values."""
    return SAEnum(enum_cls, values_callable=lambda x: [e.value for e in x], name=name)


# ========== TABLE 1: ROLES ==========

class Role(Base):
    __tablename__ = "roles"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    nama: Mapped[str] = mapped_column(String(50), unique=True, nullable=False)
    deskripsi: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    # Relationships
    users: Mapped[List["User"]] = relationship("User", back_populates="role")


# ========== TABLE 2: USERS ==========

class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    username: Mapped[str] = mapped_column(String(100), unique=True, nullable=False, index=True)
    email: Mapped[Optional[str]] = mapped_column(String(255), unique=True, nullable=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    nama_lengkap: Mapped[str] = mapped_column(String(255), nullable=False)
    no_telepon: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)
    role_id: Mapped[int] = mapped_column(Integer, ForeignKey("roles.id"), nullable=False)
    status: Mapped[UserStatus] = mapped_column(
        pg_enum(UserStatus, "userstatus"), default=UserStatus.PENDING, nullable=False
    )
    foto_profil: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    nomor_hp_wali: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)
    tanggal_lahir: Mapped[Optional[date]] = mapped_column(Date, nullable=True)
    tempat_lahir: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    alamat: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    jenis_kelamin: Mapped[Optional[JenisKelamin]] = mapped_column(
        pg_enum(JenisKelamin, "jeniskelamin"), nullable=True
    )
    identitas_id: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    is_approved: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    otp_code: Mapped[Optional[str]] = mapped_column(String(10), nullable=True)
    otp_expires_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    last_login: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    role: Mapped["Role"] = relationship("Role", back_populates="users")
    guru: Mapped[Optional["Guru"]] = relationship("Guru", back_populates="user", uselist=False, cascade="all, delete-orphan")
    santri: Mapped[Optional["Santri"]] = relationship("Santri", back_populates="user", uselist=False, cascade="all, delete-orphan")
    wali: Mapped[Optional["Wali"]] = relationship("Wali", back_populates="user", uselist=False, cascade="all, delete-orphan")
    notifikasi: Mapped[List["Notifikasi"]] = relationship("Notifikasi", back_populates="user", cascade="all, delete-orphan")

    __table_args__ = (
        Index("ix_users_role_status", "role_id", "status"),
    )


# ========== TABLE 2.5: JENJANG PENDIDIKAN / TINGKATAN ==========

class JenjangPendidikan(Base):
    __tablename__ = "jenjang_pendidikan"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    kode: Mapped[str] = mapped_column(String(50), unique=True, nullable=False, index=True)  # SMK, MA, SMA, MTs, SMP, SD
    nama: Mapped[str] = mapped_column(String(100), nullable=False)  # Sekolah Menengah Kejuruan, dll.
    keterangan: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    urutan: Mapped[int] = mapped_column(Integer, default=1)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    kelas_list: Mapped[List["Kelas"]] = relationship("Kelas", back_populates="jenjang")
    santri_list: Mapped[List["Santri"]] = relationship("Santri", back_populates="jenjang")
    guru_list: Mapped[List["Guru"]] = relationship("Guru", back_populates="jenjang")


# ========== TABLE 3: GURU ==========

class Guru(Base):
    __tablename__ = "guru"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(Integer, ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False)
    nip: Mapped[Optional[str]] = mapped_column(String(50), unique=True, nullable=True)
    nama_lengkap: Mapped[str] = mapped_column(String(255), nullable=False)
    jenis_kelamin: Mapped[JenisKelamin] = mapped_column(pg_enum(JenisKelamin, "jeniskelamin"), nullable=False)
    tempat_lahir: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    tanggal_lahir: Mapped[Optional[date]] = mapped_column(Date, nullable=True)
    alamat: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    no_telepon: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)
    bidang_studi: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    foto: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    jenjang_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("jenjang_pendidikan.id", ondelete="SET NULL"), nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    user: Mapped["User"] = relationship("User", back_populates="guru")
    jenjang: Mapped[Optional["JenjangPendidikan"]] = relationship("JenjangPendidikan", back_populates="guru_list")
    jadwal: Mapped[List["Jadwal"]] = relationship("Jadwal", back_populates="guru", cascade="all, delete-orphan")
    absensi_guru: Mapped[List["AbsensiGuru"]] = relationship("AbsensiGuru", back_populates="guru", cascade="all, delete-orphan")


# ========== TABLE 4: SANTRI ==========

class Santri(Base):
    __tablename__ = "santri"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[Optional[int]] = mapped_column(
        Integer, ForeignKey("users.id"), unique=True, nullable=True
    )
    nis: Mapped[str] = mapped_column(String(50), unique=True, nullable=False, index=True)
    nama_lengkap: Mapped[str] = mapped_column(String(255), nullable=False)
    jenis_kelamin: Mapped[JenisKelamin] = mapped_column(pg_enum(JenisKelamin, "jeniskelamin"), nullable=False)
    tempat_lahir: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    tanggal_lahir: Mapped[Optional[date]] = mapped_column(Date, nullable=True)
    alamat: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    kelas_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("kelas.id"), nullable=True)
    jenjang_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("jenjang_pendidikan.id", ondelete="SET NULL"), nullable=True)
    foto: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    face_registered: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    user: Mapped[Optional["User"]] = relationship("User", back_populates="santri")
    kelas: Mapped[Optional["Kelas"]] = relationship("Kelas", back_populates="santri_list")
    jenjang: Mapped[Optional["JenjangPendidikan"]] = relationship("JenjangPendidikan", back_populates="santri_list")
    wali_santri: Mapped[Optional["Wali"]] = relationship("Wali", back_populates="santri", foreign_keys="[Wali.santri_id]", cascade="all, delete-orphan")
    face_embeddings: Mapped[List["FaceEmbedding"]] = relationship("FaceEmbedding", back_populates="santri", cascade="all, delete-orphan")
    absensi_santri: Mapped[List["AbsensiSantri"]] = relationship("AbsensiSantri", back_populates="santri", cascade="all, delete-orphan")

    __table_args__ = (
        Index("ix_santri_kelas", "kelas_id"),
        Index("ix_santri_jenjang", "jenjang_id"),
    )


# ========== TABLE 5: WALI ==========

class Wali(Base):
    __tablename__ = "wali"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(Integer, ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False)
    santri_id: Mapped[int] = mapped_column(Integer, ForeignKey("santri.id"), nullable=False)
    nama_lengkap: Mapped[str] = mapped_column(String(255), nullable=False)
    hubungan: Mapped[str] = mapped_column(String(50), nullable=False)  # Ayah, Ibu, Wali
    no_telepon: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)
    alamat: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    pekerjaan: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    user: Mapped["User"] = relationship("User", back_populates="wali")
    santri: Mapped["Santri"] = relationship("Santri", back_populates="wali_santri", foreign_keys=[santri_id])

    __table_args__ = (
        Index("ix_wali_santri", "santri_id"),
    )


# ========== TABLE 6: KELAS ==========

class Kelas(Base):
    __tablename__ = "kelas"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    nama_kelas: Mapped[str] = mapped_column(String(100), unique=True, nullable=False)
    tingkat: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    jenjang_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("jenjang_pendidikan.id", ondelete="SET NULL"), nullable=True)
    kapasitas: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    ruangan: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    jenjang: Mapped[Optional["JenjangPendidikan"]] = relationship("JenjangPendidikan", back_populates="kelas_list")
    santri_list: Mapped[List["Santri"]] = relationship("Santri", back_populates="kelas")
    jadwal: Mapped[List["Jadwal"]] = relationship("Jadwal", back_populates="kelas")


# ========== TABLE 7: MATA PELAJARAN ==========

class MataPelajaran(Base):
    __tablename__ = "mata_pelajaran"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    kode: Mapped[str] = mapped_column(String(20), unique=True, nullable=False)
    nama: Mapped[str] = mapped_column(String(200), nullable=False)
    deskripsi: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    jadwal: Mapped[List["Jadwal"]] = relationship("Jadwal", back_populates="mata_pelajaran")


# ========== TABLE 8: JADWAL ==========

class Jadwal(Base):
    __tablename__ = "jadwal"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    guru_id: Mapped[int] = mapped_column(Integer, ForeignKey("guru.id", ondelete="CASCADE"), nullable=False)
    mata_pelajaran_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("mata_pelajaran.id"), nullable=False
    )
    kelas_id: Mapped[int] = mapped_column(Integer, ForeignKey("kelas.id"), nullable=False)
    hari: Mapped[HariEnum] = mapped_column(pg_enum(HariEnum, "harienum"), nullable=False)
    jam_mulai: Mapped[time] = mapped_column(Time, nullable=False)
    jam_selesai: Mapped[time] = mapped_column(Time, nullable=False)
    ruangan: Mapped[str] = mapped_column(String(100), nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    guru: Mapped["Guru"] = relationship("Guru", back_populates="jadwal")
    mata_pelajaran: Mapped["MataPelajaran"] = relationship("MataPelajaran", back_populates="jadwal")
    kelas: Mapped["Kelas"] = relationship("Kelas", back_populates="jadwal")
    absensi_santri: Mapped[List["AbsensiSantri"]] = relationship("AbsensiSantri", back_populates="jadwal")

    __table_args__ = (
        Index("ix_jadwal_hari_kelas", "hari", "kelas_id"),
        Index("ix_jadwal_guru", "guru_id"),
    )


# ========== TABLE 9: KAMERA CCTV ==========

class KameraCCTV(Base):
    __tablename__ = "kamera_cctv"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    nama: Mapped[str] = mapped_column(String(200), nullable=False)
    lokasi: Mapped[str] = mapped_column(String(200), nullable=False)
    stream_url: Mapped[str] = mapped_column(String(500), nullable=False)
    tipe: Mapped[str] = mapped_column(
        String(50), default="ip_camera"
    )  # ip_camera, webcam, rtsp
    protokol: Mapped[str] = mapped_column(
        String(50), default="http"
    )  # http, mjpeg, rtsp
    status: Mapped[StatusKamera] = mapped_column(
        pg_enum(StatusKamera, "statuskamera"), default=StatusKamera.INACTIVE
    )
    resolution_width: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    resolution_height: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    fps: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    last_connected: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    last_error: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    config_json: Mapped[Optional[dict]] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    absensi_santri: Mapped[List["AbsensiSantri"]] = relationship("AbsensiSantri", back_populates="kamera")


# ========== TABLE 10: FACE EMBEDDING ==========

class FaceEmbedding(Base):
    __tablename__ = "face_embedding"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    santri_id: Mapped[int] = mapped_column(Integer, ForeignKey("santri.id"), nullable=False)
    embedding: Mapped[bytes] = mapped_column(LargeBinary, nullable=False)  # Serialized numpy array
    foto_path: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    sample_index: Mapped[int] = mapped_column(Integer, default=0)  # For multiple samples
    quality_score: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    santri: Mapped["Santri"] = relationship("Santri", back_populates="face_embeddings")

    __table_args__ = (
        Index("ix_face_embedding_santri", "santri_id"),
    )


# ========== TABLE 11: ABSENSI SANTRI ==========

class AbsensiSantri(Base):
    __tablename__ = "absensi_santri"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    santri_id: Mapped[int] = mapped_column(Integer, ForeignKey("santri.id"), nullable=False)
    kelas_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("kelas.id"), nullable=True)
    jadwal_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("jadwal.id", ondelete="SET NULL"), nullable=True)
    kamera_id: Mapped[Optional[int]] = mapped_column(
        Integer, ForeignKey("kamera_cctv.id"), nullable=True
    )
    tanggal: Mapped[date] = mapped_column(Date, nullable=False)
    waktu_masuk: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    waktu_keluar: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    status: Mapped[StatusKehadiran] = mapped_column(
        pg_enum(StatusKehadiran, "statuskehadiran"), default=StatusKehadiran.TIDAK_HADIR
    )
    confidence_score: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    similarity_score: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    lokasi_kamera: Mapped[Optional[str]] = mapped_column(String(200), nullable=True)
    catatan: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    santri: Mapped["Santri"] = relationship("Santri", back_populates="absensi_santri")
    jadwal: Mapped[Optional["Jadwal"]] = relationship("Jadwal", back_populates="absensi_santri")
    kamera: Mapped[Optional["KameraCCTV"]] = relationship("KameraCCTV", back_populates="absensi_santri")

    __table_args__ = (
        Index("ix_absensi_santri_tanggal", "tanggal"),
        Index("ix_absensi_santri_santri_tanggal", "santri_id", "tanggal"),
        Index("ix_absensi_santri_jadwal_tanggal", "jadwal_id", "tanggal"),
        Index(
            "uq_absensi_santri_jadwal_tanggal",
            "santri_id",
            "jadwal_id",
            "tanggal",
            unique=True,
            postgresql_where=text("jadwal_id IS NOT NULL"),
        ),
        Index(
            "uq_absensi_santri_harian_null_jadwal",
            "santri_id",
            "tanggal",
            unique=True,
            postgresql_where=text("jadwal_id IS NULL"),
        ),
    )


# ========== TABLE 12: ABSENSI GURU ==========

class AbsensiGuru(Base):
    __tablename__ = "absensi_guru"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    guru_id: Mapped[int] = mapped_column(Integer, ForeignKey("guru.id", ondelete="CASCADE"), nullable=False)
    tanggal: Mapped[date] = mapped_column(Date, nullable=False)
    waktu: Mapped[datetime] = mapped_column(DateTime, nullable=False)
    latitude: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    longitude: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    foto_path: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    status: Mapped[StatusKehadiran] = mapped_column(
        pg_enum(StatusKehadiran, "statuskehadiran"), default=StatusKehadiran.HADIR
    )
    catatan: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    # Relationships
    guru: Mapped["Guru"] = relationship("Guru", back_populates="absensi_guru")

    __table_args__ = (
        Index("ix_absensi_guru_tanggal", "tanggal"),
        Index("ix_absensi_guru_guru_tanggal", "guru_id", "tanggal"),
    )


# ========== TABLE 13: NOTIFIKASI ==========

class Notifikasi(Base):
    __tablename__ = "notifikasi"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    tipe: Mapped[NotifikasiTipe] = mapped_column(pg_enum(NotifikasiTipe, "notifikasitipe"), nullable=False)
    judul: Mapped[str] = mapped_column(String(255), nullable=False)
    pesan: Mapped[str] = mapped_column(Text, nullable=False)
    is_read: Mapped[bool] = mapped_column(Boolean, default=False)
    data_json: Mapped[Optional[dict]] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    # Relationships
    user: Mapped["User"] = relationship("User", back_populates="notifikasi")

    __table_args__ = (
        Index("ix_notifikasi_user_read", "user_id", "is_read"),
    )


# ========== TABLE 14: AUDIT LOG ==========

class AuditLog(Base):
    __tablename__ = "audit_log"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    action: Mapped[str] = mapped_column(String(100), nullable=False)
    entity_type: Mapped[str] = mapped_column(String(100), nullable=False)
    entity_id: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    detail: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    ip_address: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    user_agent: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    __table_args__ = (
        Index("ix_audit_log_entity", "entity_type", "entity_id"),
        Index("ix_audit_log_user", "user_id"),
        Index("ix_audit_log_created", "created_at"),
    )


# ========== TABLE 15: PERIZINAN & SURAT IZIN ==========

class Perizinan(Base):
    __tablename__ = "perizinan"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    santri_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("santri.id", ondelete="CASCADE"), nullable=True)
    guru_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("guru.id", ondelete="CASCADE"), nullable=True)
    tipe: Mapped[str] = mapped_column(String(50), default="izin_keluar")  # izin_keluar, sakit, izin_mengajar, dispensasi
    tanggal_mulai: Mapped[date] = mapped_column(Date, nullable=False)
    tanggal_selesai: Mapped[date] = mapped_column(Date, nullable=False)
    alasan: Mapped[str] = mapped_column(Text, nullable=False)
    status: Mapped[str] = mapped_column(String(20), default="pending")  # pending, disetujui, ditolak
    catatan_petugas: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    foto_surat: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    approved_by: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    # Relationships
    santri: Mapped[Optional["Santri"]] = relationship("Santri", foreign_keys=[santri_id])
    guru: Mapped[Optional["Guru"]] = relationship("Guru", foreign_keys=[guru_id])
    user: Mapped["User"] = relationship("User", foreign_keys=[user_id])

    __table_args__ = (
        Index("ix_perizinan_status", "status"),
        Index("ix_perizinan_santri", "santri_id"),
        Index("ix_perizinan_guru", "guru_id"),
    )


# ========== TABLE 16: RECOGNITION EVENTS (AI CCTV DETECTION & TRACKING LOG) ==========

class RecognitionEvent(Base):
    __tablename__ = "recognition_events"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    santri_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("santri.id", ondelete="SET NULL"), nullable=True)
    track_id: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    kamera_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("kamera_cctv.id", ondelete="SET NULL"), nullable=True)
    confidence_score: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    similarity_score: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    is_matched: Mapped[bool] = mapped_column(Boolean, default=True)
    event_type: Mapped[str] = mapped_column(String(50), default="attendance_in")  # attendance_in, attendance_out, recheck, unknown, rejected_schedule
    reason: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    lokasi_kamera: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)
    snapshot_path: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    # Relationships
    santri: Mapped[Optional["Santri"]] = relationship("Santri", foreign_keys=[santri_id])
    kamera: Mapped[Optional["KameraCCTV"]] = relationship("KameraCCTV", foreign_keys=[kamera_id])

    __table_args__ = (
        Index("ix_rec_events_santri", "santri_id"),
        Index("ix_rec_events_track", "track_id"),
        Index("ix_rec_events_created", "created_at"),
        Index("ix_rec_events_matched", "is_matched"),
    )


# ========== TABLE 17: PRESTASI & POIN KEDISIPLINAN ==========

class PrestasiPoin(Base):
    __tablename__ = "prestasi_poin"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    santri_id: Mapped[int] = mapped_column(Integer, ForeignKey("santri.id"), nullable=False)
    tipe: Mapped[str] = mapped_column(String(20), default="prestasi")  # prestasi, pelanggaran
    kategori: Mapped[str] = mapped_column(String(100), nullable=False)  # Akademik, Tahfidz, Kedisiplinan, dll.
    judul: Mapped[str] = mapped_column(String(255), nullable=False)
    poin: Mapped[int] = mapped_column(Integer, default=10)  # e.g. +10, -5
    tanggal: Mapped[date] = mapped_column(Date, nullable=False)
    keterangan: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    created_by: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    # Relationships
    santri: Mapped["Santri"] = relationship("Santri", foreign_keys=[santri_id])

    __table_args__ = (
        Index("ix_prestasi_poin_santri", "santri_id"),
        Index("ix_prestasi_poin_tipe", "tipe"),
    )


# ========== TABLE 18: NILAI AKADEMIK & REKAPAN UJIAN SANTRI ==========

class NilaiSantri(Base):
    __tablename__ = "nilai_santri"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    santri_id: Mapped[int] = mapped_column(Integer, ForeignKey("santri.id", ondelete="CASCADE"), nullable=False)
    kelas_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("kelas.id", ondelete="SET NULL"), nullable=True)
    mapel_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("mata_pelajaran.id", ondelete="SET NULL"), nullable=True)
    guru_id: Mapped[Optional[int]] = mapped_column(Integer, ForeignKey("guru.id", ondelete="SET NULL"), nullable=True)
    kategori_nilai: Mapped[str] = mapped_column(String(50), nullable=False)  # Nilai Mingguan, Nilai Bulanan, Nilai Tahunan, Nilai Ujian Semester 1, Nilai Ujian Semester 2
    skor_nilai: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    semester: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)  # ganjil / genap
    tahun_ajaran: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)  # e.g. 2026/2027
    keterangan: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    tanggal: Mapped[date] = mapped_column(Date, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    # Relationships
    santri: Mapped["Santri"] = relationship("Santri", foreign_keys=[santri_id])
    kelas: Mapped[Optional["Kelas"]] = relationship("Kelas", foreign_keys=[kelas_id])
    mapel: Mapped[Optional["MataPelajaran"]] = relationship("MataPelajaran", foreign_keys=[mapel_id])
    guru: Mapped[Optional["Guru"]] = relationship("Guru", foreign_keys=[guru_id])

    __table_args__ = (
        Index("ix_nilai_santri_santri", "santri_id"),
        Index("ix_nilai_santri_kelas", "kelas_id"),
        Index("ix_nilai_santri_mapel", "mapel_id"),
        Index("ix_nilai_santri_guru", "guru_id"),
        Index("ix_nilai_santri_kategori", "kategori_nilai"),
        Index("ix_nilai_santri_tanggal", "tanggal"),
    )


