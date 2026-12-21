"""
Pesantren AI System - Endpoints Nilai Akademik & Rekapan Ujian
Pencatatan dan rekapan nilai santri untuk 5 kategori:
- Nilai Mingguan
- Nilai Bulanan
- Nilai Tahunan
- Nilai Ujian Semester 1
- Nilai Ujian Semester 2
Hak akses:
- Admin: Akses penuh (input, edit, hapus, lihat semua santri & kelas).
- Guru: Input, edit, lihat HANYA santri di kelas & mapel yang diajarnya.
- Santri: Hanya melihat rekapan nilai miliknya sendiri.
- Wali: Hanya melihat rekapan nilai anak asuhnya.
"""
from datetime import date, datetime
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, Security
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select

from app.api.v1.endpoints.academic import (
    KATEGORI_VALID,
    build_academic_grades_report,
    compute_grade_letter,
    derive_semester_and_tahun_ajaran,
    export_academic_grades,
    format_score_number,
    normalize_academic_year_filter,
)
from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import (
    NilaiSantri, Santri, Guru, Jadwal, AuditLog
)
from app.schemas.schemas import (
    NilaiSantriCreateRequest, NilaiSantriUpdateRequest
)

router = APIRouter()
security_scheme = HTTPBearer()


def format_nilai_item(item: NilaiSantri) -> dict:
    skor_num = round(float(item.skor_nilai or 0.0), 1)
    huruf = compute_grade_letter(skor_num)
    nilai_display = f"{format_score_number(skor_num)} ({huruf})"
    _, sem_label, ay_val = derive_semester_and_tahun_ajaran(
        explicit_semester=item.semester,
        explicit_tahun_ajaran=item.tahun_ajaran,
        kategori_nilai=item.kategori_nilai,
        tanggal=item.tanggal,
    )
    mapel_nama = item.mapel.nama if item.mapel else "-"
    santri_nama = item.santri.nama_lengkap if item.santri else "-"
    guru_nama = item.guru.nama_lengkap if item.guru else "-"
    return {
        "id": item.id,
        "santri_id": item.santri_id,
        "santri_nama": santri_nama,
        "nama_siswa": santri_nama,
        "santri_nis": item.santri.nis if item.santri else "-",
        "kelas_id": item.kelas_id,
        "kelas_nama": item.kelas.nama_kelas if item.kelas else "-",
        "mapel_id": item.mapel_id,
        "mata_pelajaran_id": item.mapel_id,
        "mapel_nama": mapel_nama,
        "mata_pelajaran_nama": mapel_nama,
        "mata_pelajaran": mapel_nama,
        "guru_id": item.guru_id,
        "guru_nama": guru_nama,
        "nama_guru": guru_nama,
        "kategori_nilai": item.kategori_nilai,
        "semester": sem_label,
        "tahun_ajaran": ay_val,
        "skor_nilai": skor_num,
        "nilai_angka": skor_num,
        "nilai_huruf": huruf,
        "nilai_display": nilai_display,
        "keterangan": item.keterangan,
        "tanggal": item.tanggal.isoformat() if item.tanggal else None,
        "created_at": item.created_at.isoformat() if item.created_at else None,
    }


@router.get("/")
@router.get("")
async def list_nilai(
    kategori_nilai: Optional[str] = Query(None, description="Filter kategori nilai"),
    jenis_ujian: Optional[str] = Query(None, description="Alias jenis ujian / kategori nilai"),
    kelas: Optional[str] = Query(None, description="Filter ID/nama kelas"),
    kelas_id: Optional[str] = Query(None, description="Filter kelas"),
    semester: Optional[str] = Query(None, description="Filter semester (ganjil/genap)"),
    semester_type: Optional[str] = Query(None, description="Alias filter semester"),
    tahun_ajaran: Optional[str] = Query(None, description="Filter tahun ajaran (YYYY/YYYY)"),
    academic_year: Optional[str] = Query(None, description="Alias filter tahun ajaran"),
    mata_pelajaran: Optional[str] = Query(None, description="Filter ID/nama mata pelajaran"),
    mapel_id: Optional[str] = Query(None, description="Filter mata pelajaran"),
    mata_pelajaran_id: Optional[str] = Query(None, description="Alias ID mata pelajaran"),
    santri_id: Optional[str] = Query(None, description="Filter santri"),
    guru_id: Optional[str] = Query(None, description="Filter guru"),
    search: Optional[str] = Query(None, description="Cari nama santri / guru / mapel"),
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Ambil daftar rekapan nilai santri sesuai hak akses per role dan filter akademik."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    return await build_academic_grades_report(
        db=db,
        role=role,
        user_id=user_id,
        kelas=kelas,
        kelas_id=kelas_id,
        semester=semester,
        semester_type=semester_type,
        tahun_ajaran=tahun_ajaran,
        academic_year=academic_year,
        mata_pelajaran=mata_pelajaran,
        mapel_id=mapel_id,
        mata_pelajaran_id=mata_pelajaran_id,
        kategori_nilai=kategori_nilai or jenis_ujian,
        santri_id=santri_id,
        guru_id=guru_id,
        search=search,
    )


@router.get("/export")
@router.get("/export/")
async def export_nilai_alias(
    kategori_nilai: Optional[str] = Query(None, description="Filter kategori nilai"),
    jenis_ujian: Optional[str] = Query(None, description="Alias jenis ujian / kategori nilai"),
    kelas: Optional[str] = Query(None, description="Filter ID/nama kelas"),
    kelas_id: Optional[str] = Query(None, description="Filter kelas"),
    semester: Optional[str] = Query(None, description="Filter semester (ganjil/genap)"),
    semester_type: Optional[str] = Query(None, description="Alias filter semester"),
    tahun_ajaran: Optional[str] = Query(None, description="Filter tahun ajaran (YYYY/YYYY)"),
    academic_year: Optional[str] = Query(None, description="Alias filter tahun ajaran"),
    mata_pelajaran: Optional[str] = Query(None, description="Filter ID/nama mata pelajaran"),
    mapel_id: Optional[str] = Query(None, description="Filter mata pelajaran"),
    mata_pelajaran_id: Optional[str] = Query(None, description="Alias ID mata pelajaran"),
    santri_id: Optional[str] = Query(None, description="Filter santri"),
    guru_id: Optional[str] = Query(None, description="Filter guru"),
    search: Optional[str] = Query(None, description="Cari nama santri / guru / mapel"),
    format: Optional[str] = Query("csv", description="Format ekspor: csv atau pdf"),
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Alias ekspor PDF/CSV untuk endpoint /nilai/export."""
    return await export_academic_grades(
        kelas=kelas,
        kelas_id=kelas_id,
        semester=semester,
        semester_type=semester_type,
        tahun_ajaran=tahun_ajaran,
        academic_year=academic_year,
        mata_pelajaran=mata_pelajaran,
        mapel_id=mapel_id,
        mata_pelajaran_id=mata_pelajaran_id,
        kategori_nilai=kategori_nilai or jenis_ujian,
        santri_id=santri_id,
        guru_id=guru_id,
        search=search,
        format=format,
        credentials=credentials,
        db=db,
    )


@router.post("/", status_code=201)
@router.post("", status_code=201)
async def create_nilai(
    req: NilaiSantriCreateRequest,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Input Nilai Santri baru (Admin & Guru)."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    # RBAC: Admin is READ-ONLY for Nilai. Only Guru can input grades.
    if role == "admin":
        raise HTTPException(
            status_code=403,
            detail="Akses ditolak. Admin hanya memiliki hak akses Read-Only untuk rekapan nilai. Input nilai eksklusif untuk Guru Pengampu."
        )

    if role not in ("guru", "dewan_guru"):
        raise HTTPException(status_code=403, detail="Hanya Guru Pengampu yang dapat menginput nilai.")

    # Validasi santri
    santri = (await db.execute(select(Santri).where(Santri.id == req.santri_id))).scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Data santri tidak ditemukan.")

    kelas_id = req.kelas_id or santri.kelas_id

    # Guru yang login, validasi hak ajar
    g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
    if not g:
        raise HTTPException(status_code=403, detail="Akun guru tidak terhubung dengan profil pengajar.")
    guru_id = g.id

    # Pastikan guru mengajar kelas atau mapel ini
    if kelas_id and req.mapel_id:
        jadwal_check = (await db.execute(
            select(Jadwal).where(
                Jadwal.guru_id == g.id,
                Jadwal.kelas_id == kelas_id,
                Jadwal.mata_pelajaran_id == req.mapel_id,
            )
        )).scalars().first()
        if not jadwal_check:
            # Cek apakah setidaknya mengajar kelas tersebut
            jadwal_kelas = (await db.execute(
                select(Jadwal).where(Jadwal.guru_id == g.id, Jadwal.kelas_id == kelas_id)
            )).scalars().first()
            if not jadwal_kelas:
                raise HTTPException(
                    status_code=403,
                    detail="Anda hanya dapat menginput nilai untuk santri di kelas dan mapel yang Anda ampu."
                )

    # Validasi kategori nilai & periode akademik
    kat = req.kategori_nilai.strip()
    matched_kat = next((k for k in KATEGORI_VALID if k.lower() == kat.lower()), None)
    if not matched_kat:
        matched_kat = kat  # Izinkan penyesuaian teks

    normalized_ay = normalize_academic_year_filter(req.tahun_ajaran)
    _, sem_label, ay_val = derive_semester_and_tahun_ajaran(
        explicit_semester=req.semester,
        explicit_tahun_ajaran=normalized_ay,
        kategori_nilai=matched_kat,
        tanggal=req.tanggal,
    )

    record = NilaiSantri(
        santri_id=req.santri_id,
        kelas_id=kelas_id,
        mapel_id=req.mapel_id,
        guru_id=guru_id,
        kategori_nilai=matched_kat,
        semester=sem_label,
        tahun_ajaran=ay_val,
        skor_nilai=float(req.skor_nilai),
        keterangan=req.keterangan,
        tanggal=req.tanggal,
    )
    db.add(record)
    await db.commit()
    await db.refresh(record)

    db.add(AuditLog(
        user_id=user_id,
        action="CREATE_NILAI",
        entity_type="nilai_santri",
        entity_id=record.id,
        detail=f"Input {record.kategori_nilai} santri ID {record.santri_id}: skor {record.skor_nilai}",
    ))
    await db.commit()

    return {"success": True, "message": "Nilai akademik berhasil dicatat", "data": {"id": record.id}}


@router.put("/{id}")
async def update_nilai(
    id: int,
    req: NilaiSantriUpdateRequest,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Update catatan nilai akademik (Eksklusif Guru Pengampu, Admin Read-Only)."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    if role == "admin":
        raise HTTPException(
            status_code=403,
            detail="Akses ditolak. Admin hanya memiliki hak akses Read-Only untuk rekapan nilai. Pengubahan nilai eksklusif untuk Guru Pengampu."
        )

    record = (await db.execute(select(NilaiSantri).where(NilaiSantri.id == id))).scalar_one_or_none()
    if not record:
        raise HTTPException(status_code=404, detail="Data nilai tidak ditemukan.")

    if role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not g or (record.guru_id != g.id):
            raise HTTPException(status_code=403, detail="Anda hanya dapat mengubah nilai yang Anda input atau ampu sendiri.")
    else:
        raise HTTPException(status_code=403, detail="Akses ditolak")

    if req.santri_id is not None:
        record.santri_id = req.santri_id
    if req.kelas_id is not None:
        record.kelas_id = req.kelas_id
    if req.mapel_id is not None:
        record.mapel_id = req.mapel_id
    if req.kategori_nilai is not None:
        matched_kat = next((k for k in KATEGORI_VALID if k.lower() == req.kategori_nilai.strip().lower()), req.kategori_nilai)
        record.kategori_nilai = matched_kat
    if req.skor_nilai is not None:
        record.skor_nilai = float(req.skor_nilai)
    if req.keterangan is not None:
        record.keterangan = req.keterangan
    if req.tanggal is not None:
        record.tanggal = req.tanggal
    if req.semester is not None or req.tahun_ajaran is not None or not record.semester or not record.tahun_ajaran:
        normalized_ay = normalize_academic_year_filter(req.tahun_ajaran) if req.tahun_ajaran is not None else record.tahun_ajaran
        _, sem_label, ay_val = derive_semester_and_tahun_ajaran(
            explicit_semester=req.semester if req.semester is not None else record.semester,
            explicit_tahun_ajaran=normalized_ay,
            kategori_nilai=record.kategori_nilai,
            tanggal=record.tanggal,
        )
        record.semester = sem_label
        record.tahun_ajaran = ay_val

    await db.commit()
    await db.refresh(record)

    return {"success": True, "message": "Nilai akademik berhasil diperbarui", "data": {"id": record.id}}


@router.delete("/{id}")
async def delete_nilai(
    id: int,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Hapus catatan nilai (Eksklusif Guru Pengampu, Admin Read-Only)."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    if role == "admin":
        raise HTTPException(
            status_code=403,
            detail="Akses ditolak. Admin hanya memiliki hak akses Read-Only untuk rekapan nilai. Penghapusan nilai eksklusif untuk Guru Pengampu."
        )

    record = (await db.execute(select(NilaiSantri).where(NilaiSantri.id == id))).scalar_one_or_none()
    if not record:
        raise HTTPException(status_code=404, detail="Data nilai tidak ditemukan.")

    if role in ("guru", "dewan_guru"):
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not g or (record.guru_id != g.id):
            raise HTTPException(status_code=403, detail="Anda hanya dapat menghapus nilai yang Anda input atau ampu sendiri.")
    else:
        raise HTTPException(status_code=403, detail="Akses ditolak")

    await db.delete(record)
    await db.commit()

    return {"success": True, "message": "Catatan nilai berhasil dihapus"}
