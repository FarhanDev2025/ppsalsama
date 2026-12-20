"""
Pesantren AI System - API Router
Aggregates all endpoint routers under /api/v1.
"""
from fastapi import APIRouter

from app.api.v1.endpoints import (
    auth,
    users,
    guru,
    santri,
    wali,
    kelas,
    mata_pelajaran,
    jadwal,
    kamera,
    face_enrollment,
    presensi_santri,
    presensi_guru,
    notifikasi,
    audit_log,
    ai_assistant,
    laporan,
    dashboard,
    perizinan,
    prestasi,
    nilai,
    academic,
    jenjang,
)

api_router = APIRouter()

api_router.include_router(auth.router, prefix="/auth", tags=["Authentication"])
api_router.include_router(users.router, prefix="/users", tags=["Users"])
api_router.include_router(guru.router, prefix="/guru", tags=["Guru"])
api_router.include_router(santri.router, prefix="/santri", tags=["Santri"])
api_router.include_router(wali.router, prefix="/wali", tags=["Wali"])
api_router.include_router(kelas.router, prefix="/kelas", tags=["Kelas"])
api_router.include_router(jenjang.router, prefix="/jenjang", tags=["Jenjang Pendidikan"])
api_router.include_router(jenjang.router, prefix="/tingkatan", tags=["Tingkatan Pendidikan Alias"])
api_router.include_router(mata_pelajaran.router, prefix="/mata-pelajaran", tags=["Mata Pelajaran"])
api_router.include_router(jadwal.router, prefix="/jadwal", tags=["Jadwal"])
api_router.include_router(kamera.router, prefix="/kamera", tags=["Kamera"])
api_router.include_router(face_enrollment.router, prefix="/face-enrollment", tags=["Face Enrollment"])
api_router.include_router(presensi_santri.router, prefix="/presensi-santri", tags=["Presensi Santri"])
api_router.include_router(presensi_guru.router, prefix="/presensi-guru", tags=["Presensi Guru"])
api_router.include_router(notifikasi.router, prefix="/notifikasi", tags=["Notifikasi"])
api_router.include_router(audit_log.router, prefix="/audit-log", tags=["Audit Log"])
api_router.include_router(ai_assistant.router, prefix="/ai-assistant", tags=["AI Assistant"])
api_router.include_router(laporan.router, prefix="/laporan", tags=["Laporan"])
api_router.include_router(laporan.router, prefix="/reports", tags=["Reports Alias"])
api_router.include_router(dashboard.router, prefix="/dashboard", tags=["Dashboard"])
api_router.include_router(perizinan.router, prefix="/perizinan", tags=["Perizinan"])
api_router.include_router(perizinan.router, prefix="/leaves", tags=["Perizinan Leaves Alias"])
api_router.include_router(nilai.router, prefix="/nilai", tags=["Nilai Akademik & Ujian"])
api_router.include_router(nilai.router, prefix="/prestasi", tags=["Nilai Santri Alias"])
api_router.include_router(academic.router, prefix="/academic", tags=["Academic & Grades Reporting"])
api_router.include_router(dashboard.router, prefix="/attendance", tags=["Attendance Summary Alias"])

# Direct video feed stream alias
api_router.add_api_route("/video_feed", kamera.get_default_kamera_live_feed, methods=["GET"], tags=["Kamera Live Stream"])


