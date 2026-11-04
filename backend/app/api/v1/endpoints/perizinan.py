"""
Pesantren AI System - Endpoints Perizinan & Surat Izin
Full CRUD & Workflow Approval untuk Admin, Dewan Guru, Santri, dan Wali Santri.
"""
from datetime import date, datetime
import os
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, Security, UploadFile, File
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, desc, or_
from pydantic import BaseModel

from app.core.config import settings
from app.core.database import get_db
from app.core.security import decode_token
from app.models.models import Perizinan, Santri, Guru, User, Wali, AuditLog

router = APIRouter()
security_scheme = HTTPBearer()


class PerizinanCreate(BaseModel):
    santri_id: Optional[int] = None
    guru_id: Optional[int] = None
    tipe: Optional[str] = None  # izin_keluar, sakit, izin_mengajar, dispensasi
    tipe_izin: Optional[str] = None
    tanggal_mulai: date
    tanggal_selesai: date
    alasan: str
    foto_surat: Optional[str] = None
    penjamin: Optional[str] = None


class PerizinanUpdate(BaseModel):
    tipe: Optional[str] = None
    tanggal_mulai: Optional[date] = None
    tanggal_selesai: Optional[date] = None
    alasan: Optional[str] = None
    foto_surat: Optional[str] = None


class PerizinanApprove(BaseModel):
    status: str  # disetujui, ditolak, approved, rejected
    catatan_petugas: Optional[str] = None
    catatan_persetujuan: Optional[str] = None


@router.get("/")
async def get_all_perizinan(
    status: Optional[str] = None,
    santri_id: Optional[int] = None,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Ambil daftar perizinan dengan filter RBAC peran."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    stmt = select(Perizinan).order_by(desc(Perizinan.created_at))

    # RBAC filtering
    if role in ("santri",):
        santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not santri:
            user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if user:
                santri = (await db.execute(select(Santri).where(Santri.nis == user.username))).scalar_one_or_none()
        if santri:
            stmt = stmt.where(Perizinan.santri_id == santri.id)
        else:
            stmt = stmt.where(Perizinan.user_id == user_id)
    elif role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if child_ids:
            stmt = stmt.where(Perizinan.santri_id.in_(child_ids))
        else:
            stmt = stmt.where(Perizinan.user_id == user_id)
    elif role in ("guru", "dewan_guru"):
        # Guru dapat melihat izin santri dan izin mengajar sendiri
        pass

    if status:
        st = status.lower()
        if st in ("pending", "menunggu"):
            stmt = stmt.where(Perizinan.status.in_(["pending", "menunggu"]))
        elif st in ("disetujui", "approved"):
            stmt = stmt.where(Perizinan.status.in_(["disetujui", "approved"]))
        elif st in ("ditolak", "rejected"):
            stmt = stmt.where(Perizinan.status.in_(["ditolak", "rejected"]))
        else:
            stmt = stmt.where(Perizinan.status == st)
    if santri_id:
        stmt = stmt.where(Perizinan.santri_id == santri_id)

    res = await db.execute(stmt)
    items = res.scalars().all()

    results = []
    for p in items:
        s_nama = None
        s_nis = None
        g_nama = None
        if p.santri_id:
            s = (await db.execute(select(Santri).where(Santri.id == p.santri_id))).scalar_one_or_none()
            if s:
                s_nama = s.nama_lengkap
                s_nis = s.nis
        if p.guru_id:
            g = (await db.execute(select(Guru).where(Guru.id == p.guru_id))).scalar_one_or_none()
            if g:
                g_nama = g.nama_lengkap

        norm_status = (
            "disetujui"
            if p.status in ("disetujui", "approved")
            else ("ditolak" if p.status in ("ditolak", "rejected") else "pending")
        )

        results.append({
            "id": p.id,
            "user_id": p.user_id,
            "santri_id": p.santri_id,
            "santri_nama": s_nama,
            "santri_nis": s_nis,
            "guru_id": p.guru_id,
            "guru_nama": g_nama,
            "tipe": p.tipe,
            "tipe_izin": p.tipe,
            "tanggal_mulai": p.tanggal_mulai.isoformat(),
            "tanggal_selesai": p.tanggal_selesai.isoformat(),
            "alasan": p.alasan,
            "status": norm_status,
            "catatan_petugas": p.catatan_petugas,
            "catatan_persetujuan": p.catatan_petugas,
            "foto_surat": p.foto_surat,
            "approved_by": p.approved_by,
            "disetujui_oleh": f"Petugas #{p.approved_by}" if p.approved_by else None,
            "created_at": p.created_at.isoformat() if p.created_at else None,
        })

    return {"success": True, "data": results, "total": len(results)}


@router.post("/", status_code=201)
async def create_perizinan(
    req: PerizinanCreate,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Ajukan perizinan baru."""
    payload = decode_token(credentials.credentials)
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    target_santri_id = req.santri_id
    target_guru_id = req.guru_id

    # Auto assign santri if role is santri
    if role in ("santri",) and not target_santri_id:
        s = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not s:
            u = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u:
                s = (await db.execute(select(Santri).where(Santri.nis == u.username))).scalar_one_or_none()
        if s:
            target_santri_id = s.id

    effective_tipe = req.tipe or req.tipe_izin or "izin_keluar"

    if role in ("guru", "dewan_guru") and not target_guru_id:
        g = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if g:
            target_guru_id = g.id

    # VALIDASI KETAT PERIZINAN GURU:
    # Guru WAJIB menyertakan alasan/keterangan DAN bukti foto fisik/surat
    if role in ("guru", "dewan_guru") or effective_tipe == "izin_mengajar" or target_guru_id:
        if not req.foto_surat or not req.foto_surat.strip():
            raise HTTPException(
                status_code=422,
                detail="Pengajuan izin Guru WAJIB menyertakan dan mengunggah foto bukti fisik / surat keterangan."
            )
        if not req.alasan or not req.alasan.strip():
            raise HTTPException(
                status_code=422,
                detail="Pengajuan izin Guru WAJIB mengisi keterangan alasan izin."
            )

    new_p = Perizinan(
        user_id=user_id,
        santri_id=target_santri_id,
        guru_id=target_guru_id,
        tipe=effective_tipe,
        tanggal_mulai=req.tanggal_mulai,
        tanggal_selesai=req.tanggal_selesai,
        alasan=req.alasan,
        foto_surat=req.foto_surat,
        status="pending",
    )
    db.add(new_p)
    await db.commit()
    await db.refresh(new_p)

    return {"success": True, "message": "Pengajuan perizinan berhasil dikirim", "data": {"id": new_p.id}}


@router.post("/upload-bukti")
async def upload_bukti_izin(
    file: UploadFile = File(...),
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
):
    """Upload foto bukti surat izin / keterangan dokter (Guru & Santri)."""
    payload = decode_token(credentials.credentials)
    user_id = int(payload["sub"])

    contents = await file.read()
    if len(contents) > 10 * 1024 * 1024:
        raise HTTPException(400, "Ukuran file terlalu besar (maks 10MB)")

    izin_dir = os.path.join(settings.UPLOAD_DIR, "perizinan")
    os.makedirs(izin_dir, exist_ok=True)

    ext = os.path.splitext(file.filename or "")[1].lower() or ".jpg"
    filename = f"bukti_izin_{user_id}_{int(datetime.now().timestamp())}{ext}"
    filepath = os.path.join(izin_dir, filename)

    with open(filepath, "wb") as f:
        f.write(contents)

    file_url = f"/uploads/perizinan/{filename}"
    return {"success": True, "url": file_url, "filename": filename}


@router.patch("/{id}/approve")
@router.put("/{id}/approve")
@router.post("/{id}/approve")
@router.patch("/{id}/status")
@router.put("/{id}/status")
@router.post("/{id}/status")
async def approve_perizinan(
    id: int,
    req: PerizinanApprove,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Verifikasi / Setujui / Tolak perizinan (Hanya Admin dan Dewan Guru)."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    if role not in ("admin", "guru", "dewan_guru"):
        raise HTTPException(status_code=403, detail="Hanya Admin dan Dewan Guru yang dapat memverifikasi perizinan.")

    p = (await db.execute(select(Perizinan).where(Perizinan.id == id))).scalar_one_or_none()
    if not p:
        raise HTTPException(status_code=404, detail="Data perizinan tidak ditemukan")

    raw_status = req.status.lower()
    if raw_status in ("approved", "disetujui", "setuju"):
        p.status = "disetujui"
    elif raw_status in ("rejected", "ditolak", "tolak"):
        p.status = "ditolak"
    elif raw_status in ("pending", "menunggu"):
        p.status = "pending"
    else:
        p.status = raw_status

    note = req.catatan_petugas or req.catatan_persetujuan
    if note is not None:
        p.catatan_petugas = note

    p.approved_by = user_id
    p.updated_at = datetime.now()

    await db.commit()
    return {"success": True, "message": f"Perizinan berhasil diperbarui menjadi {p.status}"}


@router.delete("/{id}")
async def delete_perizinan(
    id: int,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Batalkan / hapus perizinan."""
    payload = decode_token(credentials.credentials)
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    p = (await db.execute(select(Perizinan).where(Perizinan.id == id))).scalar_one_or_none()
    if not p:
        raise HTTPException(status_code=404, detail="Data perizinan tidak ditemukan")

    if role != "admin" and p.user_id != user_id:
        raise HTTPException(status_code=403, detail="Tidak memiliki hak untuk menghapus perizinan ini.")

    await db.delete(p)
    await db.commit()
    return {"success": True, "message": "Data perizinan berhasil dihapus"}
