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
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, Security, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc, or_, and_, func
from sqlalchemy.orm import joinedload
from pydantic import BaseModel

from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import (
    NilaiSantri, Santri, Guru, Kelas, MataPelajaran, Jadwal, User, Wali, AuditLog
)
from app.schemas.schemas import (
    NilaiSantriCreateRequest, NilaiSantriUpdateRequest, NilaiSantriResponse, BaseResponse
)

router = APIRouter()
security_scheme = HTTPBearer()

KATEGORI_VALID = [
    "Nilai Mingguan",
    "Nilai Bulanan",
    "Nilai Tahunan",
    "Nilai Ujian Semester 1",
    "Nilai Ujian Semester 2",
]


def format_nilai_item(item: NilaiSantri) -> dict:
    return {
        "id": item.id,
        "santri_id": item.santri_id,
        "santri_nama": item.santri.nama_lengkap if item.santri else "-",
        "santri_nis": item.santri.nis if item.santri else "-",
        "kelas_id": item.kelas_id,
        "kelas_nama": item.kelas.nama_kelas if item.kelas else "-",
        "mapel_id": item.mapel_id,
        "mapel_nama": item.mapel.nama if item.mapel else "-",
        "guru_id": item.guru_id,
        "guru_nama": item.guru.nama_lengkap if item.guru else "-",
        "kategori_nilai": item.kategori_nilai,
        "skor_nilai": item.skor_nilai,
        "keterangan": item.keterangan,
        "tanggal": item.tanggal.isoformat() if item.tanggal else None,
        "created_at": item.created_at.isoformat() if item.created_at else None,
    }


@router.get("/")
@router.get("")
async def list_nilai(
    kategori_nilai: Optional[str] = Query(None, description="Filter kategori nilai"),
    kelas_id: Optional[int] = Query(None, description="Filter kelas"),
    mapel_id: Optional[int] = Query(None, description="Filter mata pelajaran"),
    santri_id: Optional[int] = Query(None, description="Filter santri"),
    search: Optional[str] = Query(None, description="Cari nama santri / mapel"),
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Ambil daftar rekapan nilai santri sesuai hak akses per role."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    stmt = (
        select(NilaiSantri)
        .options(
            joinedload(NilaiSantri.santri),
            joinedload(NilaiSantri.kelas),
            joinedload(NilaiSantri.mapel),
            joinedload(NilaiSantri.guru),
        )
        .order_by(desc(NilaiSantri.tanggal), desc(NilaiSantri.id))
    )

    # RBAC FILTER
    if role in ("santri", "santri_putra", "santri_putri"):
        # Santri HANYA melihat nilainya sendiri
        s = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not s:
            u = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u:
                s = (await db.execute(select(Santri).where(Santri.nis == u.username))).scalar_one_or_none()
        if not s:
            return {"success": True, "data": [], "summary": {"total": 0, "rata_rata": 0.0}}
        stmt = stmt.where(NilaiSantri.santri_id == s.id)

    elif role in ("wali", "wali_santri"):
        # Wali HANYA melihat nilai anak asuhnya
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if not child_ids:
            return {"success": True, "data": [], "summary": {"total": 0, "rata_rata": 0.0}}
        stmt = stmt.where(NilaiSantri.santri_id.in_(child_ids))

    elif role in ("guru", "dewan_guru"):
        # Guru HANYA melihat santri di kelas dan mapel yang diajarnya
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not g:
            return {"success": True, "data": [], "summary": {"total": 0, "rata_rata": 0.0}}
        
        # Dapatkan daftar kelas & mapel yang diajar guru ini dari Jadwal
        jadwal_res = await db.execute(select(Jadwal).where(Jadwal.guru_id == g.id))
        jadwals = jadwal_res.scalars().all()
        guru_kelas_ids = set(j.kelas_id for j in jadwals if j.kelas_id)
        guru_mapel_ids = set(j.mata_pelajaran_id for j in jadwals if j.mata_pelajaran_id)

        # Filter: nilai yang diinput oleh guru ini ATAU kelas & mapel yang diajarnya
        guru_conditions = [NilaiSantri.guru_id == g.id]
        if guru_kelas_ids and guru_mapel_ids:
            guru_conditions.append(
                and_(NilaiSantri.kelas_id.in_(guru_kelas_ids), NilaiSantri.mapel_id.in_(guru_mapel_ids))
            )
        elif guru_kelas_ids:
            guru_conditions.append(NilaiSantri.kelas_id.in_(guru_kelas_ids))
        
        stmt = stmt.where(or_(*guru_conditions))

    elif role != "admin":
        raise HTTPException(status_code=403, detail="Akses ditolak")

    # Filter tambahan
    if kategori_nilai and kategori_nilai != "all":
        stmt = stmt.where(func.lower(NilaiSantri.kategori_nilai) == kategori_nilai.lower())
    if kelas_id:
        stmt = stmt.where(NilaiSantri.kelas_id == kelas_id)
    if mapel_id:
        stmt = stmt.where(NilaiSantri.mapel_id == mapel_id)
    if santri_id:
        stmt = stmt.where(NilaiSantri.santri_id == santri_id)

    res = await db.execute(stmt)
    records = res.scalars().all()

    formatted = []
    total_skor = 0.0
    for r in records:
        if search:
            q = search.lower()
            s_name = (r.santri.nama_lengkap if r.santri else "").lower()
            m_name = (r.mapel.nama if r.mapel else "").lower()
            if q not in s_name and q not in m_name:
                continue
        total_skor += r.skor_nilai
        formatted.append(format_nilai_item(r))

    avg = round(total_skor / len(formatted), 1) if formatted else 0.0

    return {
        "success": True,
        "data": formatted,
        "summary": {
            "total": len(formatted),
            "rata_rata": avg,
            "kategori_tersedia": KATEGORI_VALID,
        },
    }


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

    # Validasi kategori nilai
    kat = req.kategori_nilai.strip()
    matched_kat = next((k for k in KATEGORI_VALID if k.lower() == kat.lower()), None)
    if not matched_kat:
        matched_kat = kat  # Izinkan penyesuaian teks

    record = NilaiSantri(
        santri_id=req.santri_id,
        kelas_id=kelas_id,
        mapel_id=req.mapel_id,
        guru_id=guru_id,
        kategori_nilai=matched_kat,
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
