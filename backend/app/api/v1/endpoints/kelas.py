"""
Pesantren AI System - Kelas Endpoints
CRUD and student roster for Kelas master data with RBAC integration.
"""
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all
from app.models.models import Kelas, Santri, JenjangPendidikan, AuditLog, Guru, Jadwal
from app.schemas.schemas import (
    KelasCreateRequest, KelasUpdateRequest, KelasResponse, SantriResponse, BaseResponse,
)

router = APIRouter()


@router.get("/", response_model=dict)
async def list_kelas(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(50, ge=1, le=100, description="Jumlah data per halaman"),
    search: Optional[str] = Query(None, description="Pencarian nama kelas atau ruangan"),
    tingkat: Optional[str] = Query(None, description="Filter tingkat/jenjang"),
    jenjang_id: Optional[int] = Query(None, description="Filter ID Jenjang"),
    is_active: Optional[bool] = Query(None, description="Filter status aktif"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    List data kelas dengan filter dan penghitungan jumlah santri terdaftar.
    Dapat diakses oleh: Seluruh pengguna terautentikasi (Admin, Guru, Wali, Santri).
    """
    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])
    query = select(Kelas).options(joinedload(Kelas.jenjang))

    if role in ("guru", "dewan_guru"):
        guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not guru:
            return {
                "success": True,
                "data": [],
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        guru_kelas_ids = (
            await db.execute(
                select(Jadwal.kelas_id).where(Jadwal.guru_id == guru.id, Jadwal.is_active == True).distinct()
            )
        ).scalars().all()
        if not guru_kelas_ids:
            return {
                "success": True,
                "data": [],
                "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0},
            }
        query = query.where(Kelas.id.in_(guru_kelas_ids))

    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                Kelas.nama_kelas.ilike(search_term),
                Kelas.ruangan.ilike(search_term),
            )
        )
    if tingkat:
        query = query.where(Kelas.tingkat.ilike(f"%{tingkat}%"))
    if jenjang_id:
        query = query.where(Kelas.jenjang_id == jenjang_id)
    if is_active is not None:
        query = query.where(Kelas.is_active == is_active)

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    query = query.order_by(Kelas.id.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    # Pre-aggregate jumlah santri per kelas to prevent N+1
    santri_counts_res = await db.execute(
        select(Santri.kelas_id, func.count(Santri.id))
        .where(Santri.is_active == True)
        .group_by(Santri.kelas_id)
    )
    counts_map = dict(santri_counts_res.all())

    responses = []
    for k in items:
        resp = KelasResponse.model_validate(k)
        resp.jumlah_santri = counts_map.get(k.id, 0)
        if k.jenjang:
            resp.jenjang_id = k.jenjang.id
            resp.jenjang_nama = k.jenjang.nama
            resp.jenjang_kode = k.jenjang.kode
        responses.append(resp)

    return {
        "success": True,
        "data": responses,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.post("/", response_model=KelasResponse, status_code=status.HTTP_201_CREATED)
async def create_kelas(
    req: KelasCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Tambah data kelas baru.
    Dapat diakses oleh: Admin saja.
    """
    # Cek keunikan nama kelas
    existing = await db.execute(select(Kelas).where(Kelas.nama_kelas == req.nama_kelas))
    if existing.scalar_one_or_none():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Nama kelas '{req.nama_kelas}' sudah digunakan",
        )

    if req.jenjang_id is not None:
        j_exists = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == req.jenjang_id))).scalar_one_or_none()
        if not j_exists:
            raise HTTPException(status_code=400, detail=f"Jenjang pendidikan ID {req.jenjang_id} tidak valid")

    kelas = Kelas(**req.model_dump())
    db.add(kelas)
    await db.flush()

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_KELAS",
        entity_type="kelas",
        entity_id=kelas.id,
        detail=f"Admin ID {admin_id} membuat kelas baru: {kelas.nama_kelas} (Ruangan: {kelas.ruangan or '-'})",
    ))

    logger.info(f"Kelas created: ID {kelas.id}, Nama: {kelas.nama_kelas}")
    
    # Reload with jenjang
    reloaded = (await db.execute(select(Kelas).options(joinedload(Kelas.jenjang)).where(Kelas.id == kelas.id))).scalar_one()
    resp = KelasResponse.model_validate(reloaded)
    resp.jumlah_santri = 0
    if reloaded.jenjang:
        resp.jenjang_id = reloaded.jenjang.id
        resp.jenjang_nama = reloaded.jenjang.nama
        resp.jenjang_kode = reloaded.jenjang.kode
    return resp


@router.get("/{kelas_id}", response_model=KelasResponse)
async def get_kelas(
    kelas_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail data kelas berdasarkan ID.
    Dapat diakses oleh: Seluruh pengguna terautentikasi.
    """
    result = await db.execute(select(Kelas).options(joinedload(Kelas.jenjang)).where(Kelas.id == kelas_id))
    kelas = result.scalar_one_or_none()
    if not kelas:
        raise HTTPException(status_code=404, detail="Kelas tidak ditemukan")

    count = (
        await db.execute(
            select(func.count(Santri.id)).where(Santri.kelas_id == kelas.id, Santri.is_active == True)
        )
    ).scalar() or 0

    resp = KelasResponse.model_validate(kelas)
    resp.jumlah_santri = count
    if kelas.jenjang:
        resp.jenjang_id = kelas.jenjang.id
        resp.jenjang_nama = kelas.jenjang.nama
        resp.jenjang_kode = kelas.jenjang.kode
    return resp


@router.get("/{kelas_id}/santri", response_model=dict)
async def get_santri_in_kelas(
    kelas_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan daftar santri yang terdaftar dalam kelas ini.
    Dapat diakses oleh: Admin & Guru.
    """
    kelas = (await db.execute(select(Kelas).where(Kelas.id == kelas_id))).scalar_one_or_none()
    if not kelas:
        raise HTTPException(status_code=404, detail="Kelas tidak ditemukan")

    result = await db.execute(
        select(Santri).where(Santri.kelas_id == kelas_id).order_by(Santri.nama_lengkap.asc())
    )
    santri_list = result.scalars().all()

    data = []
    for s in santri_list:
        resp = SantriResponse.model_validate(s)
        resp.kelas_nama = kelas.nama_kelas
        data.append(resp)

    return {
        "success": True,
        "kelas_id": kelas.id,
        "nama_kelas": kelas.nama_kelas,
        "total": len(data),
        "data": data,
    }


@router.put("/{kelas_id}", response_model=KelasResponse)
async def update_kelas(
    kelas_id: int,
    req: KelasUpdateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui informasi kelas.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(Kelas).where(Kelas.id == kelas_id))
    kelas = result.scalar_one_or_none()
    if not kelas:
        raise HTTPException(status_code=404, detail="Kelas tidak ditemukan")

    update_data = req.model_dump(exclude_unset=True)
    if "nama_kelas" in update_data and update_data["nama_kelas"] != kelas.nama_kelas:
        existing = await db.execute(
            select(Kelas).where(Kelas.nama_kelas == update_data["nama_kelas"], Kelas.id != kelas_id)
        )
        if existing.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Nama kelas '{update_data['nama_kelas']}' sudah digunakan",
            )

    if req.jenjang_id is not None:
        j_exists = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == req.jenjang_id))).scalar_one_or_none()
        if not j_exists:
            raise HTTPException(status_code=400, detail=f"Jenjang pendidikan ID {req.jenjang_id} tidak valid")

    for key, value in update_data.items():
        setattr(kelas, key, value)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_KELAS",
        entity_type="kelas",
        entity_id=kelas.id,
        detail=f"Admin ID {admin_id} memperbarui kelas ID {kelas.id} ({kelas.nama_kelas})",
    ))

    await db.flush()
    count = (
        await db.execute(
            select(func.count(Santri.id)).where(Santri.kelas_id == kelas.id, Santri.is_active == True)
        )
    ).scalar() or 0

    reloaded = (await db.execute(select(Kelas).options(joinedload(Kelas.jenjang)).where(Kelas.id == kelas.id))).scalar_one()
    resp = KelasResponse.model_validate(reloaded)
    resp.jumlah_santri = count
    if reloaded.jenjang:
        resp.jenjang_id = reloaded.jenjang.id
        resp.jenjang_nama = reloaded.jenjang.nama
        resp.jenjang_kode = reloaded.jenjang.kode
    return resp


@router.delete("/{kelas_id}", response_model=BaseResponse)
async def delete_kelas(
    kelas_id: int,
    force: bool = Query(False, description="Paksa hapus meskipun terdapat santri"),
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus kelas dari sistem.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(Kelas).where(Kelas.id == kelas_id))
    kelas = result.scalar_one_or_none()
    if not kelas:
        raise HTTPException(status_code=404, detail="Kelas tidak ditemukan")

    # Cek apakah masih ada santri terdaftar
    count = (await db.execute(select(func.count(Santri.id)).where(Santri.kelas_id == kelas_id))).scalar() or 0
    if count > 0 and not force:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Kelas '{kelas.nama_kelas}' masih memiliki {count} santri terdaftar. Pindahkan santri terlebih dahulu atau gunakan flag ?force=true.",
        )

    nama_kelas = kelas.nama_kelas
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_KELAS",
        entity_type="kelas",
        entity_id=kelas_id,
        detail=f"Admin ID {admin_id} menghapus kelas ID {kelas_id} ({nama_kelas})",
    ))

    await db.delete(kelas)
    return BaseResponse(message=f"Kelas '{nama_kelas}' berhasil dihapus")
