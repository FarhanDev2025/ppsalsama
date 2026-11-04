"""
Pesantren AI System - Endpoints Prestasi & Poin Kedisiplinan
Pencatatan prestasi, tahfidz, dan pelanggaran santri untuk Admin, Dewan Guru, Santri, dan Wali.
"""
from datetime import date, datetime
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Security
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc
from pydantic import BaseModel

from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import PrestasiPoin, Santri, User, Wali

router = APIRouter()
security_scheme = HTTPBearer()


class PrestasiCreate(BaseModel):
    santri_id: int
    tipe: str = "prestasi"  # prestasi, pelanggaran
    kategori: str = "Akademik"
    judul: str
    poin: int = 10
    tanggal: date
    keterangan: Optional[str] = None


@router.get("/")
async def get_all_prestasi(
    santri_id: Optional[int] = None,
    tipe: Optional[str] = None,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Ambil daftar catatan prestasi & pelanggaran santri."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    stmt = select(PrestasiPoin).order_by(desc(PrestasiPoin.tanggal))

    # RBAC filter
    if role in ("santri",):
        s = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not s:
            u = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u:
                s = (await db.execute(select(Santri).where(Santri.nis == u.username))).scalar_one_or_none()
        if s:
            stmt = stmt.where(PrestasiPoin.santri_id == s.id)
    elif role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if child_ids:
            stmt = stmt.where(PrestasiPoin.santri_id.in_(child_ids))

    if santri_id and role in ("admin", "guru", "dewan_guru"):
        stmt = stmt.where(PrestasiPoin.santri_id == santri_id)
    if tipe:
        stmt = stmt.where(PrestasiPoin.tipe == tipe.lower())

    res = await db.execute(stmt)
    items = res.scalars().all()

    results = []
    total_poin_prestasi = 0
    total_poin_pelanggaran = 0

    for item in items:
        s = (await db.execute(select(Santri).where(Santri.id == item.santri_id))).scalar_one_or_none()
        if item.tipe == "prestasi":
            total_poin_prestasi += abs(item.poin)
        else:
            total_poin_pelanggaran += abs(item.poin)

        results.append({
            "id": item.id,
            "santri_id": item.santri_id,
            "santri_nama": s.nama_lengkap if s else "-",
            "santri_nis": s.nis if s else "-",
            "tipe": item.tipe,
            "kategori": item.kategori,
            "judul": item.judul,
            "poin": item.poin,
            "tanggal": item.tanggal.isoformat(),
            "keterangan": item.keterangan,
            "created_at": item.created_at.isoformat() if item.created_at else None,
        })

    return {
        "success": True,
        "data": results,
        "summary": {
            "total_catatan": len(results),
            "poin_prestasi": total_poin_prestasi,
            "poin_pelanggaran": total_poin_pelanggaran,
            "skor_kedisiplinan": max(0, 100 + total_poin_prestasi - total_poin_pelanggaran),
        }
    }


@router.post("/", status_code=201)
async def create_prestasi(
    req: PrestasiCreate,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Tambah catatan prestasi atau pelanggaran santri (Admin & Dewan Guru)."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    if role not in ("admin", "guru", "dewan_guru"):
        raise HTTPException(status_code=403, detail="Hanya Admin dan Dewan Guru yang dapat mencatat prestasi/pelanggaran.")

    record = PrestasiPoin(
        santri_id=req.santri_id,
        tipe=req.tipe.lower(),
        kategori=req.kategori,
        judul=req.judul,
        poin=req.poin,
        tanggal=req.tanggal,
        keterangan=req.keterangan,
        created_by=user_id,
    )
    db.add(record)
    await db.commit()
    await db.refresh(record)

    return {"success": True, "message": "Catatan berhasil ditambahkan", "data": {"id": record.id}}


@router.delete("/{id}")
async def delete_prestasi(
    id: int,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Hapus catatan prestasi/pelanggaran (Khusus Admin)."""
    payload = decode_token(credentials.credentials)
    if (payload.get("role") or "").lower() != "admin":
        raise HTTPException(status_code=403, detail="Hanya Admin yang dapat menghapus catatan.")

    r = (await db.execute(select(PrestasiPoin).where(PrestasiPoin.id == id))).scalar_one_or_none()
    if not r:
        raise HTTPException(status_code=404, detail="Data tidak ditemukan")

    await db.delete(r)
    await db.commit()
    return {"success": True, "message": "Catatan berhasil dihapus"}
