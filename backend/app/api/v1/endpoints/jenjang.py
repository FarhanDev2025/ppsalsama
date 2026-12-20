"""
Pesantren AI System - Jenjang / Tingkatan Pendidikan Endpoints
CRUD Manajemen Tingkatan / Jenjang Pendidikan (SMK, MA, SMA, MTs, SMP, SD/MI)
Akses:
- Read: Seluruh pengguna terautentikasi (Admin, Guru, Santri, Wali) untuk dropdown & filter
- Create, Update, Delete: Eksklusif Admin (allow_admin)
"""
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, delete, update
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_all
from app.models.models import JenjangPendidikan, Kelas, Santri, Guru, AuditLog
from app.schemas.schemas import (
    JenjangCreateRequest, JenjangUpdateRequest, JenjangResponse, BaseResponse,
)

router = APIRouter()


async def build_jenjang_response(j: JenjangPendidikan, db: AsyncSession) -> JenjangResponse:
    # Hitung jumlah kelas, santri, dan guru terkait
    jml_kelas = (await db.execute(select(func.count(Kelas.id)).where(Kelas.jenjang_id == j.id))).scalar() or 0
    jml_santri = (await db.execute(select(func.count(Santri.id)).where(Santri.jenjang_id == j.id))).scalar() or 0
    jml_guru = (await db.execute(select(func.count(Guru.id)).where(Guru.jenjang_id == j.id))).scalar() or 0

    return JenjangResponse(
        id=j.id,
        kode=j.kode,
        nama=j.nama,
        keterangan=j.keterangan,
        urutan=j.urutan,
        is_active=j.is_active,
        jumlah_kelas=jml_kelas,
        jumlah_santri=jml_santri,
        jumlah_guru=jml_guru,
        created_at=j.created_at,
    )


@router.get("/", response_model=dict)
@router.get("", response_model=dict)
async def list_jenjang(
    search: Optional[str] = Query(None, description="Pencarian kode atau nama jenjang"),
    is_active: Optional[bool] = Query(None, description="Filter status aktif"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Daftar seluruh jenjang/tingkatan pendidikan.
    Dapat diakses oleh seluruh pengguna terautentikasi (Admin, Guru, Santri, Wali).
    """
    query = select(JenjangPendidikan).order_by(JenjangPendidikan.urutan.asc(), JenjangPendidikan.id.asc())

    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                JenjangPendidikan.kode.ilike(search_term),
                JenjangPendidikan.nama.ilike(search_term),
                JenjangPendidikan.keterangan.ilike(search_term),
            )
        )

    if is_active is not None:
        query = query.where(JenjangPendidikan.is_active == is_active)

    res = await db.execute(query)
    items = res.scalars().all()

    data = [await build_jenjang_response(item, db) for item in items]
    return {
        "success": True,
        "data": [d.model_dump() for d in data],
        "total": len(data),
    }


@router.get("/{id}", response_model=JenjangResponse)
async def get_jenjang(
    id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Detail jenjang pendidikan berdasarkan ID."""
    res = await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == id))
    item = res.scalar_one_or_none()
    if not item:
        raise HTTPException(status_code=404, detail="Jenjang pendidikan tidak ditemukan")
    return await build_jenjang_response(item, db)


@router.post("/", response_model=JenjangResponse, status_code=status.HTTP_201_CREATED)
@router.post("", response_model=JenjangResponse, status_code=status.HTTP_201_CREATED)
async def create_jenjang(
    req: JenjangCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Tambah jenjang/tingkatan pendidikan baru (Khusus Admin).
    """
    admin_id = int(payload["sub"])
    kode_clean = req.kode.strip().upper()

    # Cek duplikasi kode
    existing = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.kode == kode_clean))).scalar_one_or_none()
    if existing:
        raise HTTPException(status_code=400, detail=f"Jenjang dengan kode '{kode_clean}' sudah ada.")

    jenjang = JenjangPendidikan(
        kode=kode_clean,
        nama=req.nama.strip(),
        keterangan=req.keterangan.strip() if req.keterangan else None,
        urutan=req.urutan if req.urutan is not None else 1,
        is_active=req.is_active if req.is_active is not None else True,
    )
    db.add(jenjang)
    await db.flush()

    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_JENJANG",
        entity_type="jenjang_pendidikan",
        entity_id=jenjang.id,
        detail=f"Admin #{admin_id} membuat jenjang pendidikan: {jenjang.kode} - {jenjang.nama}",
    ))

    await db.commit()
    await db.refresh(jenjang)
    logger.info(f"Jenjang created: {jenjang.kode} by admin {admin_id}")
    return await build_jenjang_response(jenjang, db)


@router.put("/{id}", response_model=JenjangResponse)
async def update_jenjang(
    id: int,
    req: JenjangUpdateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Ubah data jenjang pendidikan (Khusus Admin).
    """
    admin_id = int(payload["sub"])
    res = await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == id))
    jenjang = res.scalar_one_or_none()
    if not jenjang:
        raise HTTPException(status_code=404, detail="Jenjang pendidikan tidak ditemukan")

    if req.kode is not None:
        kode_clean = req.kode.strip().upper()
        if kode_clean != jenjang.kode:
            dup = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.kode == kode_clean, JenjangPendidikan.id != id))).scalar_one_or_none()
            if dup:
                raise HTTPException(status_code=400, detail=f"Jenjang dengan kode '{kode_clean}' sudah digunakan.")
            jenjang.kode = kode_clean

    if req.nama is not None:
        jenjang.nama = req.nama.strip()
    if req.keterangan is not None:
        jenjang.keterangan = req.keterangan.strip() if req.keterangan else None
    if req.urutan is not None:
        jenjang.urutan = req.urutan
    if req.is_active is not None:
        jenjang.is_active = req.is_active

    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_JENJANG",
        entity_type="jenjang_pendidikan",
        entity_id=jenjang.id,
        detail=f"Admin #{admin_id} memperbarui jenjang pendidikan: {jenjang.kode} - {jenjang.nama}",
    ))

    await db.commit()
    await db.refresh(jenjang)
    return await build_jenjang_response(jenjang, db)


@router.delete("/clean/all-ghosts", response_model=BaseResponse)
async def clean_all_ghost_jenjang(
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Bersihkan seluruh data jenjang bawaan/ghost (SMK, MA, SMA, MTs, SMP, SD/MI) secara aman.
    Semua relasi ke Kelas, Santri, dan Guru dinullify terlebih dahulu.
    """
    admin_id = int(payload["sub"])
    ghost_codes = ["SMK", "MA", "SMA", "MTs", "SMP", "SD/MI"]
    res = await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.kode.in_(ghost_codes)))
    ghosts = res.scalars().all()
    if not ghosts:
        return BaseResponse(message="Tidak ada ghost data jenjang bawaan yang ditemukan.")

    ghost_ids = [g.id for g in ghosts]
    await db.execute(update(Kelas).where(Kelas.jenjang_id.in_(ghost_ids)).values(jenjang_id=None))
    await db.execute(update(Santri).where(Santri.jenjang_id.in_(ghost_ids)).values(jenjang_id=None))
    await db.execute(update(Guru).where(Guru.jenjang_id.in_(ghost_ids)).values(jenjang_id=None))
    await db.execute(delete(JenjangPendidikan).where(JenjangPendidikan.id.in_(ghost_ids)))

    db.add(AuditLog(
        user_id=admin_id,
        action="CLEAN_GHOST_JENJANG",
        entity_type="jenjang_pendidikan",
        entity_id=0,
        detail=f"Admin #{admin_id} membersihkan {len(ghost_ids)} ghost data jenjang ({', '.join(ghost_codes)})",
    ))

    await db.commit()
    return BaseResponse(message=f"Berhasil membersihkan {len(ghost_ids)} data jenjang bawaan/ghost.")


@router.delete("/{id}", response_model=BaseResponse)
async def delete_jenjang(
    id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus jenjang pendidikan (Khusus Admin).
    Relasi ke Kelas, Santri, dan Guru akan di-set NULL secara aman.
    """
    admin_id = int(payload["sub"])
    res = await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == id))
    jenjang = res.scalar_one_or_none()
    if not jenjang:
        raise HTTPException(status_code=404, detail="Jenjang pendidikan tidak ditemukan")

    kode = jenjang.kode
    nama = jenjang.nama

    # Nullify relasi di kelas, santri, dan guru sebelum hapus
    await db.execute(update(Kelas).where(Kelas.jenjang_id == id).values(jenjang_id=None))
    await db.execute(update(Santri).where(Santri.jenjang_id == id).values(jenjang_id=None))
    await db.execute(update(Guru).where(Guru.jenjang_id == id).values(jenjang_id=None))

    await db.delete(jenjang)

    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_JENJANG",
        entity_type="jenjang_pendidikan",
        entity_id=id,
        detail=f"Admin #{admin_id} menghapus jenjang pendidikan: {kode} - {nama}",
    ))

    await db.commit()
    return BaseResponse(message=f"Jenjang pendidikan '{nama}' ({kode}) berhasil dihapus")
