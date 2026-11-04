"""
Pesantren AI System - Mata Pelajaran Endpoints
CRUD and subject registry for Mata Pelajaran master data with RBAC integration.
"""
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_all
from app.models.models import MataPelajaran, Jadwal, AuditLog
from app.schemas.schemas import (
    MataPelajaranCreateRequest, MataPelajaranUpdateRequest, MataPelajaranResponse, BaseResponse,
)

router = APIRouter()


@router.get("/", response_model=dict)
async def list_mata_pelajaran(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(50, ge=1, le=100, description="Jumlah data per halaman"),
    search: Optional[str] = Query(None, description="Pencarian kode atau nama mata pelajaran"),
    is_active: Optional[bool] = Query(None, description="Filter status aktif"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    List data mata pelajaran dengan pagination dan pencarian.
    Dapat diakses oleh: Seluruh pengguna terautentikasi (Admin, Guru, Wali, Santri).
    """
    query = select(MataPelajaran)

    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                MataPelajaran.kode.ilike(search_term),
                MataPelajaran.nama.ilike(search_term),
                MataPelajaran.deskripsi.ilike(search_term),
            )
        )
    if is_active is not None:
        query = query.where(MataPelajaran.is_active == is_active)

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    query = query.order_by(MataPelajaran.id.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    return {
        "success": True,
        "data": [MataPelajaranResponse.model_validate(m) for m in items],
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.post("/", response_model=MataPelajaranResponse, status_code=status.HTTP_201_CREATED)
async def create_mata_pelajaran(
    req: MataPelajaranCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Tambah data mata pelajaran baru.
    Dapat diakses oleh: Admin saja.
    """
    existing = await db.execute(select(MataPelajaran).where(MataPelajaran.kode == req.kode))
    if existing.scalar_one_or_none():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Kode mata pelajaran '{req.kode}' sudah digunakan",
        )

    mp = MataPelajaran(**req.model_dump())
    db.add(mp)
    await db.flush()

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_MAPEL",
        entity_type="mata_pelajaran",
        entity_id=mp.id,
        detail=f"Admin ID {admin_id} membuat mata pelajaran baru: {mp.nama} (Kode: {mp.kode})",
    ))

    logger.info(f"MataPelajaran created: ID {mp.id}, Kode: {mp.kode}")
    return MataPelajaranResponse.model_validate(mp)


@router.get("/{mapel_id}", response_model=MataPelajaranResponse)
async def get_mata_pelajaran(
    mapel_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail data mata pelajaran berdasarkan ID.
    Dapat diakses oleh: Seluruh pengguna terautentikasi.
    """
    result = await db.execute(select(MataPelajaran).where(MataPelajaran.id == mapel_id))
    mp = result.scalar_one_or_none()
    if not mp:
        raise HTTPException(status_code=404, detail="Mata pelajaran tidak ditemukan")
    return MataPelajaranResponse.model_validate(mp)


@router.put("/{mapel_id}", response_model=MataPelajaranResponse)
async def update_mata_pelajaran(
    mapel_id: int,
    req: MataPelajaranUpdateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui data mata pelajaran.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(MataPelajaran).where(MataPelajaran.id == mapel_id))
    mp = result.scalar_one_or_none()
    if not mp:
        raise HTTPException(status_code=404, detail="Mata pelajaran tidak ditemukan")

    update_data = req.model_dump(exclude_unset=True)
    if "kode" in update_data and update_data["kode"] != mp.kode:
        existing = await db.execute(
            select(MataPelajaran).where(MataPelajaran.kode == update_data["kode"], MataPelajaran.id != mapel_id)
        )
        if existing.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Kode mata pelajaran '{update_data['kode']}' sudah digunakan",
            )

    for key, value in update_data.items():
        setattr(mp, key, value)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_MAPEL",
        entity_type="mata_pelajaran",
        entity_id=mp.id,
        detail=f"Admin ID {admin_id} memperbarui mata pelajaran ID {mp.id} ({mp.nama})",
    ))

    await db.flush()
    return MataPelajaranResponse.model_validate(mp)


@router.delete("/{mapel_id}", response_model=BaseResponse)
async def delete_mata_pelajaran(
    mapel_id: int,
    force: bool = Query(False, description="Paksa hapus meskipun digunakan dalam jadwal"),
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus mata pelajaran dari sistem.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(MataPelajaran).where(MataPelajaran.id == mapel_id))
    mp = result.scalar_one_or_none()
    if not mp:
        raise HTTPException(status_code=404, detail="Mata pelajaran tidak ditemukan")

    # Cek penggunaan di jadwal aktif
    count_jadwal = (
        await db.execute(select(func.count(Jadwal.id)).where(Jadwal.mata_pelajaran_id == mapel_id))
    ).scalar() or 0
    if count_jadwal > 0 and not force:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Mata pelajaran '{mp.nama}' masih digunakan dalam {count_jadwal} jadwal pelajaran. Hapus/ubah jadwal terlebih dahulu atau gunakan flag ?force=true.",
        )

    nama_mapel = mp.nama
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_MAPEL",
        entity_type="mata_pelajaran",
        entity_id=mapel_id,
        detail=f"Admin ID {admin_id} menghapus mata pelajaran ID {mapel_id} ({nama_mapel})",
    ))

    await db.delete(mp)
    return BaseResponse(message=f"Mata pelajaran '{nama_mapel}' berhasil dihapus")
