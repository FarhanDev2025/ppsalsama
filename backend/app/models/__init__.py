"""Models package"""
from app.models.models import (
    Role, User, Guru, Santri, Wali, Kelas,
    MataPelajaran, Jadwal, KameraCCTV, FaceEmbedding,
    AbsensiSantri, AbsensiGuru, Notifikasi, AuditLog,
    Perizinan, RecognitionEvent, PrestasiPoin, NilaiSantri,
    UserStatus, JenisKelamin, StatusKehadiran, HariEnum,
    StatusKamera, NotifikasiTipe,
)

__all__ = [
    "Role", "User", "Guru", "Santri", "Wali", "Kelas",
    "MataPelajaran", "Jadwal", "KameraCCTV", "FaceEmbedding",
    "AbsensiSantri", "AbsensiGuru", "Notifikasi", "AuditLog",
    "Perizinan", "RecognitionEvent", "PrestasiPoin", "NilaiSantri",
    "UserStatus", "JenisKelamin", "StatusKehadiran", "HariEnum",
    "StatusKamera", "NotifikasiTipe",
]


