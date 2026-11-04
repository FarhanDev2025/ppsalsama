"""
Pesantren AI System - Endpoints Keuangan & SPP
Manajemen Tagihan & Pembayaran SPP untuk Admin, Santri, dan Wali Santri.
"""
from datetime import datetime
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Security
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc
from pydantic import BaseModel

from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import KeuanganSPP, Santri, User, Wali

router = APIRouter()
security_scheme = HTTPBearer()


class TagihanCreate(BaseModel):
    santri_id: int
    bulan: str
    nominal: int = 500000
    catatan: Optional[str] = None


class PembayaranUpdate(BaseModel):
    status: str = "lunas"  # lunas, belum_lunas
    metode_pembayaran: Optional[str] = "Transfer Bank"
    catatan: Optional[str] = None


@router.get("/")
async def get_all_tagihan(
    santri_id: Optional[int] = None,
    status: Optional[str] = None,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Ambil daftar tagihan SPP & Keuangan dengan RBAC."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    stmt = select(KeuanganSPP).order_by(desc(KeuanganSPP.created_at))

    # RBAC filter
    if role in ("santri",):
        s = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not s:
            u = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u:
                s = (await db.execute(select(Santri).where(Santri.nis == u.username))).scalar_one_or_none()
        if s:
            stmt = stmt.where(KeuanganSPP.santri_id == s.id)
    elif role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if child_ids:
            stmt = stmt.where(KeuanganSPP.santri_id.in_(child_ids))

    if santri_id and role == "admin":
        stmt = stmt.where(KeuanganSPP.santri_id == santri_id)
    if status:
        stmt = stmt.where(KeuanganSPP.status == status.lower())

    res = await db.execute(stmt)
    items = res.scalars().all()

    results = []
    total_nominal = 0
    total_lunas = 0
    total_belum = 0

    for item in items:
        s = (await db.execute(select(Santri).where(Santri.id == item.santri_id))).scalar_one_or_none()
        total_nominal += item.nominal
        if item.status == "lunas":
            total_lunas += item.nominal
        else:
            total_belum += item.nominal

        results.append({
            "id": item.id,
            "santri_id": item.santri_id,
            "santri_nama": s.nama_lengkap if s else "-",
            "santri_nis": s.nis if s else "-",
            "bulan": item.bulan,
            "nominal": item.nominal,
            "status": item.status,
            "tanggal_bayar": item.tanggal_bayar.isoformat() if item.tanggal_bayar else None,
            "metode_pembayaran": item.metode_pembayaran,
            "catatan": item.catatan,
            "created_at": item.created_at.isoformat() if item.created_at else None,
        })

    return {
        "success": True,
        "data": results,
        "summary": {
            "total_tagihan": len(results),
            "total_nominal": total_nominal,
            "total_lunas": total_lunas,
            "total_belum_lunas": total_belum,
        }
    }


@router.post("/", status_code=201)
async def create_tagihan(
    req: TagihanCreate,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Buat tagihan SPP baru (Khusus Admin)."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    if role != "admin":
        raise HTTPException(status_code=403, detail="Hanya Admin yang dapat menerbitkan tagihan SPP.")

    tagihan = KeuanganSPP(
        santri_id=req.santri_id,
        bulan=req.bulan,
        nominal=req.nominal,
        catatan=req.catatan,
        status="belum_lunas",
    )
    db.add(tagihan)
    await db.commit()
    await db.refresh(tagihan)

    return {"success": True, "message": "Tagihan berhasil diterbitkan", "data": {"id": tagihan.id}}


@router.patch("/{id}/bayar")
async def bayar_tagihan(
    id: int,
    req: PembayaranUpdate,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Catat atau update pembayaran tagihan SPP."""
    t = (await db.execute(select(KeuanganSPP).where(KeuanganSPP.id == id))).scalar_one_or_none()
    if not t:
        raise HTTPException(status_code=404, detail="Tagihan tidak ditemukan")

    t.status = req.status.lower()
    if t.status == "lunas":
        t.tanggal_bayar = datetime.now()
    else:
        t.tanggal_bayar = None

    if req.metode_pembayaran:
        t.metode_pembayaran = req.metode_pembayaran
    if req.catatan:
        t.catatan = req.catatan

    await db.commit()
    return {"success": True, "message": f"Status tagihan berhasil diubah menjadi {t.status}"}


@router.delete("/{id}")
async def delete_tagihan(
    id: int,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Hapus tagihan SPP (Khusus Admin)."""
    payload = decode_token(credentials.credentials)
    if (payload.get("role") or "").lower() != "admin":
        raise HTTPException(status_code=403, detail="Hanya Admin yang dapat menghapus tagihan.")

    t = (await db.execute(select(KeuanganSPP).where(KeuanganSPP.id == id))).scalar_one_or_none()
    if not t:
        raise HTTPException(status_code=404, detail="Tagihan tidak ditemukan")

    await db.delete(t)
    await db.commit()
    return {"success": True, "message": "Tagihan berhasil dihapus"}
