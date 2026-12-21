"""
Pesantren AI System - Jadwal Belajar Endpoints
CRUD with conflict detection and role-based filtering for Jadwal master data.
"""
from datetime import time
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, or_
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_all
from app.services.schedule_validator import get_active_schedules_snapshot
from app.models.models import (
    Jadwal, Guru, MataPelajaran, Kelas, Wali, Santri, User, HariEnum, AuditLog,
)
from app.schemas.schemas import (
    JadwalCreateRequest, JadwalUpdateRequest, JadwalResponse, BaseResponse,
)

router = APIRouter()


async def check_jadwal_conflict(
    db: AsyncSession,
    hari: HariEnum,
    jam_mulai: time,
    jam_selesai: time,
    guru_id: int,
    ruangan: str,
    kelas_id: int,
    exclude_jadwal_id: Optional[int] = None,
):
    """
    Periksa apakah terdapat tabrakan jadwal (konflik) untuk Guru, Ruangan, atau Kelas.
    Dua interval waktu bertabrakan jika: (startA < endB) AND (endA > startB).
    """
    time_overlap = and_(
        Jadwal.jam_mulai < jam_selesai,
        Jadwal.jam_selesai > jam_mulai,
        Jadwal.hari == hari,
        Jadwal.is_active == True,
    )

    # 1. Cek konflik Guru
    query_guru = select(Jadwal).where(time_overlap, Jadwal.guru_id == guru_id)
    if exclude_jadwal_id:
        query_guru = query_guru.where(Jadwal.id != exclude_jadwal_id)
    conflict_guru = (await db.execute(query_guru)).scalars().first()
    if conflict_guru:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Konflik Pengajar: Guru sudah memiliki jadwal mengajar pada hari {hari.value} pukul {conflict_guru.jam_mulai.strftime('%H:%M')} - {conflict_guru.jam_selesai.strftime('%H:%M')}",
        )

    # 2. Cek konflik Ruangan
    query_room = select(Jadwal).where(time_overlap, Jadwal.ruangan.ilike(ruangan.strip()))
    if exclude_jadwal_id:
        query_room = query_room.where(Jadwal.id != exclude_jadwal_id)
    conflict_room = (await db.execute(query_room)).scalars().first()
    if conflict_room:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Konflik Ruangan: Ruang '{ruangan}' sudah digunakan pada hari {hari.value} pukul {conflict_room.jam_mulai.strftime('%H:%M')} - {conflict_room.jam_selesai.strftime('%H:%M')}",
        )

    # 3. Cek konflik Kelas
    query_kelas = select(Jadwal).where(time_overlap, Jadwal.kelas_id == kelas_id)
    if exclude_jadwal_id:
        query_kelas = query_kelas.where(Jadwal.id != exclude_jadwal_id)
    conflict_kelas = (await db.execute(query_kelas)).scalars().first()
    if conflict_kelas:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Konflik Kelas: Kelas sudah memiliki mata pelajaran lain pada hari {hari.value} pukul {conflict_kelas.jam_mulai.strftime('%H:%M')} - {conflict_kelas.jam_selesai.strftime('%H:%M')}",
        )


def build_jadwal_response(j: Jadwal) -> JadwalResponse:
    """Format Jadwal model into JadwalResponse with related entity names."""
    resp = JadwalResponse.model_validate(j)
    resp.guru_nama = j.guru.nama_lengkap if j.guru else None
    resp.mata_pelajaran_nama = j.mata_pelajaran.nama if j.mata_pelajaran else None
    resp.kelas_nama = j.kelas.nama_kelas if j.kelas else None
    return resp


@router.get("/", response_model=dict)
async def list_jadwal(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(50, ge=1, le=100, description="Jumlah data per halaman"),
    hari: Optional[str] = Query(None, description="Filter hari: senin..minggu"),
    kelas_id: Optional[int] = Query(None, description="Filter ID Kelas"),
    guru_id: Optional[int] = Query(None, description="Filter ID Guru"),
    is_active: Optional[bool] = Query(True, description="Filter jadwal aktif"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    List jadwal belajar dengan filter pintar berbasis peran (RBAC):
    - Admin: melihat seluruh jadwal
    - Guru: otomatis menyaring jadwal mengajar guru bersangkutan (jika filter guru_id tidak disetel)
    - Wali: otomatis menyaring jadwal kelas santri asuhannya
    - Santri: otomatis menyaring jadwal kelas santri bersangkutan
    """
    role = payload.get("role", "")
    user_id = int(payload["sub"])

    query = (
        select(Jadwal)
        .options(
            joinedload(Jadwal.guru),
            joinedload(Jadwal.mata_pelajaran),
            joinedload(Jadwal.kelas),
        )
    )

    if is_active is not None:
        query = query.where(Jadwal.is_active == is_active)

    # Filter role-based
    if role in ("guru", "dewan_guru"):
        guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if not guru:
            return {"success": True, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        # Guru hanya boleh melihat jadwal miliknya sendiri
        query = query.where(Jadwal.guru_id == guru.id)
    elif role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        santri_ids = [w.santri_id for w in wali_records]
        if santri_ids:
            santri_list = (await db.execute(select(Santri).where(Santri.id.in_(santri_ids)))).scalars().all()
            kelas_ids = [s.kelas_id for s in santri_list if s.kelas_id is not None]
            if kelas_ids:
                query = query.where(Jadwal.kelas_id.in_(kelas_ids))
            else:
                return {"success": True, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
        else:
            return {"success": True, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}
    elif role in ("santri", "santri_putra", "santri_putri"):
        santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if not santri:
            u = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
            if u:
                santri = (await db.execute(select(Santri).where(or_(Santri.nis == u.username, Santri.id == user_id)))).scalar_one_or_none()
        if santri and santri.kelas_id:
            query = query.where(Jadwal.kelas_id == santri.kelas_id)
        else:
            return {"success": True, "data": [], "pagination": {"total": 0, "page": page, "per_page": per_page, "pages": 0}}

    # Query param filters
    if hari:
        try:
            query = query.where(Jadwal.hari == HariEnum(hari.lower()))
        except ValueError:
            pass
    # Santri dikunci ke kelasnya di atas; filter kelas_id dari client hanya diproses untuk role selain santri
    if kelas_id is not None and role not in ("santri", "santri_putra", "santri_putri"):
        query = query.where(Jadwal.kelas_id == kelas_id)
    if guru_id is not None:
        query = query.where(Jadwal.guru_id == guru_id)

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    query = query.order_by(Jadwal.hari.asc(), Jadwal.jam_mulai.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    responses = [build_jadwal_response(j) for j in items]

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


@router.get("/aktif-sekarang", response_model=dict)
async def get_active_schedules_now(
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Mengembalikan ringkasan jadwal pembelajaran aktif saat ini (WIB) untuk presensi AI."""
    snapshot = await get_active_schedules_snapshot(db)
    return {"success": True, **snapshot}


@router.post("/", response_model=JadwalResponse, status_code=status.HTTP_201_CREATED)
async def create_jadwal(
    req: JadwalCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Buat jadwal belajar baru dengan validasi bentrok (conflict detection).
    Dapat diakses oleh: Admin saja.
    """
    if req.jam_selesai <= req.jam_mulai:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Jam selesai harus lebih akhir dari jam mulai",
        )

    # Validasi keberadaan entitas relasi
    guru = (await db.execute(select(Guru).where(Guru.id == req.guru_id))).scalar_one_or_none()
    if not guru:
        raise HTTPException(status_code=404, detail=f"Guru ID {req.guru_id} tidak ditemukan")

    mapel = (await db.execute(select(MataPelajaran).where(MataPelajaran.id == req.mata_pelajaran_id))).scalar_one_or_none()
    if not mapel:
        raise HTTPException(status_code=404, detail=f"Mata Pelajaran ID {req.mata_pelajaran_id} tidak ditemukan")

    kelas = (await db.execute(select(Kelas).where(Kelas.id == req.kelas_id))).scalar_one_or_none()
    if not kelas:
        raise HTTPException(status_code=404, detail=f"Kelas ID {req.kelas_id} tidak ditemukan")

    hari_enum = HariEnum(req.hari.lower())

    # Cek bentrok jadwal
    await check_jadwal_conflict(
        db=db,
        hari=hari_enum,
        jam_mulai=req.jam_mulai,
        jam_selesai=req.jam_selesai,
        guru_id=req.guru_id,
        ruangan=req.ruangan,
        kelas_id=req.kelas_id,
    )

    jadwal_data = req.model_dump()
    jadwal_data["hari"] = hari_enum

    jadwal = Jadwal(**jadwal_data)
    db.add(jadwal)
    await db.flush()

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_JADWAL",
        entity_type="jadwal",
        entity_id=jadwal.id,
        detail=f"Admin ID {admin_id} membuat jadwal {mapel.nama} untuk kelas {kelas.nama_kelas} pada hari {hari_enum.value}",
    ))

    # Reload with relations
    res = await db.execute(
        select(Jadwal)
        .options(joinedload(Jadwal.guru), joinedload(Jadwal.mata_pelajaran), joinedload(Jadwal.kelas))
        .where(Jadwal.id == jadwal.id)
    )
    jadwal = res.scalar_one()

    logger.info(f"Jadwal created: ID {jadwal.id}, Mapel: {mapel.nama}, Kelas: {kelas.nama_kelas}")
    return build_jadwal_response(jadwal)


@router.get("/{jadwal_id}", response_model=JadwalResponse)
async def get_jadwal(
    jadwal_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail data jadwal berdasarkan ID.
    Dapat diakses oleh: Seluruh pengguna terautentikasi.
    """
    res = await db.execute(
        select(Jadwal)
        .options(joinedload(Jadwal.guru), joinedload(Jadwal.mata_pelajaran), joinedload(Jadwal.kelas))
        .where(Jadwal.id == jadwal_id)
    )
    jadwal = res.scalar_one_or_none()
    if not jadwal:
        raise HTTPException(status_code=404, detail="Jadwal tidak ditemukan")

    return build_jadwal_response(jadwal)


@router.put("/{jadwal_id}", response_model=JadwalResponse)
async def update_jadwal(
    jadwal_id: int,
    req: JadwalUpdateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui jadwal dengan pemeriksaan bentrok waktu dan ruangan.
    Dapat diakses oleh: Admin saja.
    """
    res = await db.execute(select(Jadwal).where(Jadwal.id == jadwal_id))
    jadwal = res.scalar_one_or_none()
    if not jadwal:
        raise HTTPException(status_code=404, detail="Jadwal tidak ditemukan")

    update_data = req.model_dump(exclude_unset=True)

    target_hari = HariEnum(update_data["hari"].lower()) if "hari" in update_data else jadwal.hari
    target_jam_mulai = update_data.get("jam_mulai", jadwal.jam_mulai)
    target_jam_selesai = update_data.get("jam_selesai", jadwal.jam_selesai)
    target_guru_id = update_data.get("guru_id", jadwal.guru_id)
    target_ruangan = update_data.get("ruangan", jadwal.ruangan)
    target_kelas_id = update_data.get("kelas_id", jadwal.kelas_id)

    if target_jam_selesai <= target_jam_mulai:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Jam selesai harus lebih akhir dari jam mulai")

    # Cek bentrok dengan jadwal lain
    await check_jadwal_conflict(
        db=db,
        hari=target_hari,
        jam_mulai=target_jam_mulai,
        jam_selesai=target_jam_selesai,
        guru_id=target_guru_id,
        ruangan=target_ruangan,
        kelas_id=target_kelas_id,
        exclude_jadwal_id=jadwal_id,
    )

    for key, value in update_data.items():
        if key == "hari" and value is not None:
            setattr(jadwal, key, HariEnum(value.lower()))
        else:
            setattr(jadwal, key, value)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_JADWAL",
        entity_type="jadwal",
        entity_id=jadwal.id,
        detail=f"Admin ID {admin_id} memperbarui jadwal ID {jadwal.id}",
    ))

    await db.flush()

    res = await db.execute(
        select(Jadwal)
        .options(joinedload(Jadwal.guru), joinedload(Jadwal.mata_pelajaran), joinedload(Jadwal.kelas))
        .where(Jadwal.id == jadwal_id)
    )
    jadwal = res.scalar_one()
    return build_jadwal_response(jadwal)


@router.delete("/{jadwal_id}", response_model=BaseResponse)
async def delete_jadwal(
    jadwal_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus jadwal belajar.
    Dapat diakses oleh: Admin saja.
    """
    res = await db.execute(select(Jadwal).where(Jadwal.id == jadwal_id))
    jadwal = res.scalar_one_or_none()
    if not jadwal:
        raise HTTPException(status_code=404, detail="Jadwal tidak ditemukan")

    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_JADWAL",
        entity_type="jadwal",
        entity_id=jadwal_id,
        detail=f"Admin ID {admin_id} menghapus jadwal ID {jadwal_id}",
    ))

    await db.delete(jadwal)
    return BaseResponse(message="Jadwal berhasil dihapus")
