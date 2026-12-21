"""
Pesantren AI System - Guru Endpoints
CRUD and filtering for Guru master data with RBAC integration.
"""
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, or_, func, delete, update
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all, hash_password
from app.models.models import (
    Guru, User, Role, UserStatus, AuditLog, JenisKelamin,
    Jadwal, AbsensiGuru, Perizinan, NilaiSantri, Notifikasi, PrestasiPoin,
    JenjangPendidikan, Santri, Wali, Kelas,
)
from app.schemas.schemas import (
    GuruCreateRequest, GuruUpdateRequest, GuruResponse, BaseResponse,
)

router = APIRouter()


def build_guru_response(g: Guru) -> GuruResponse:
    jenjang_id = None
    jenjang_nama = None
    jenjang_kode = None
    try:
        if getattr(g, "jenjang", None):
            jenjang_id = g.jenjang.id
            jenjang_nama = g.jenjang.nama
            jenjang_kode = g.jenjang.kode
        elif g.jenjang_id:
            jenjang_id = g.jenjang_id
    except Exception:
        jenjang_id = getattr(g, "jenjang_id", None)

    data = {
        "id": g.id,
        "user_id": g.user_id,
        "nip": g.nip,
        "nama_lengkap": g.nama_lengkap,
        "jenis_kelamin": g.jenis_kelamin.value if hasattr(g.jenis_kelamin, "value") else str(g.jenis_kelamin or "laki-laki"),
        "tempat_lahir": g.tempat_lahir,
        "tanggal_lahir": g.tanggal_lahir,
        "alamat": g.alamat,
        "no_telepon": g.no_telepon,
        "bidang_studi": g.bidang_studi,
        "foto": g.foto,
        "jenjang_id": jenjang_id,
        "jenjang_nama": jenjang_nama,
        "jenjang_kode": jenjang_kode,
        "is_active": bool(g.is_active),
        "created_at": g.created_at,
    }
    return GuruResponse(**data)


@router.get("/", response_model=dict)
async def list_guru(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(20, ge=1, le=100, description="Jumlah data per halaman"),
    search: Optional[str] = Query(None, description="Pencarian nama atau NIP"),
    bidang_studi: Optional[str] = Query(None, description="Filter bidang studi"),
    jenjang_id: Optional[int] = Query(None, description="Filter ID Jenjang"),
    jenis_kelamin: Optional[str] = Query(None, description="Filter jenis kelamin"),
    is_active: Optional[bool] = Query(None, description="Filter status aktif"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    List data guru/pengajar dengan pagination dan filter.
    Dapat diakses oleh: Seluruh pengguna terautentikasi (Admin, Guru, Santri, Wali).
    """
    query = (
        select(Guru)
        .outerjoin(JenjangPendidikan, Guru.jenjang_id == JenjangPendidikan.id)
        .options(joinedload(Guru.jenjang))
    )

    role = (payload.get("role") or "").lower()
    user_id = int(payload["sub"])

    # Pembatasan RBAC untuk Wali Santri: hanya melihat guru yang mengajar kelas ananda
    if role in ("wali", "wali_santri"):
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if not child_ids:
            query = query.where(Guru.id == -1)
        else:
            child_santris = (await db.execute(select(Santri).where(Santri.id.in_(child_ids)))).scalars().all()
            valid_kelas_ids = [s.kelas_id for s in child_santris if s.kelas_id is not None]
            valid_jenjang_ids = [s.jenjang_id for s in child_santris if s.jenjang_id is not None]
            
            allowed_guru_ids = set()
            if valid_kelas_ids:
                jadwal_guru_ids = (await db.execute(select(Jadwal.guru_id).where(Jadwal.kelas_id.in_(valid_kelas_ids)))).scalars().all()
                allowed_guru_ids.update(g for g in jadwal_guru_ids if g is not None)
                wk_ids = (await db.execute(select(Kelas.wali_kelas_id).where(Kelas.id.in_(valid_kelas_ids)))).scalars().all()
                allowed_guru_ids.update(g for g in wk_ids if g is not None)

            if allowed_guru_ids:
                query = query.where(Guru.id.in_(allowed_guru_ids))
            elif valid_jenjang_ids:
                query = query.where(Guru.jenjang_id.in_(valid_jenjang_ids))

    # Search
    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                Guru.nama_lengkap.ilike(search_term),
                Guru.nip.ilike(search_term),
                Guru.bidang_studi.ilike(search_term),
            )
        )

    # Filters
    if bidang_studi:
        query = query.where(Guru.bidang_studi.ilike(f"%{bidang_studi}%"))
    if jenjang_id:
        query = query.where(Guru.jenjang_id == jenjang_id)
    if jenis_kelamin:
        try:
            query = query.where(Guru.jenis_kelamin == JenisKelamin(jenis_kelamin.lower()))
        except ValueError:
            pass
    if is_active is not None:
        query = query.where(Guru.is_active == is_active)

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    # Paginate and order by ID
    query = query.order_by(Guru.id.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    return {
        "success": True,
        "data": [build_guru_response(g) for g in items],
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.post("/", response_model=GuruResponse, status_code=status.HTTP_201_CREATED)
async def create_guru(
    req: GuruCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Tambah data guru/pengajar baru.
    Dapat diakses oleh: Admin saja.
    """
    # Cek keunikan NIP jika ada
    if req.nip:
        existing_nip = await db.execute(select(Guru).where(Guru.nip == req.nip))
        if existing_nip.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"NIP '{req.nip}' sudah digunakan oleh pengajar lain",
            )

    # Validasi atau auto-create akun user
    if req.user_id is not None:
        user = (await db.execute(select(User).where(User.id == req.user_id))).scalar_one_or_none()
        if not user:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Akun pengguna dengan ID {req.user_id} tidak ditemukan",
            )
        # Cek apakah user_id sudah memiliki profil guru
        existing_user_guru = await db.execute(select(Guru).where(Guru.user_id == req.user_id))
        if existing_user_guru.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"User ID {req.user_id} sudah memiliki profil guru terdaftar",
            )
        assigned_user_id = req.user_id
    else:
        # Otomatis buatkan akun user untuk guru ini
        role_guru = (await db.execute(select(Role).where(Role.nama == "guru"))).scalar_one()
        raw_seed = (req.nip or req.nama_lengkap.lower().replace(" ", "_")).replace(".", "")
        clean_user = "".join(c for c in raw_seed if c.isalnum() or c == "_").lower()
        if not clean_user.startswith("guru_"):
            clean_user = f"guru_{clean_user}"

        counter = 1
        test_username = clean_user
        while (await db.execute(select(User).where(User.username == test_username))).scalar_one_or_none():
            test_username = f"{clean_user}_{counter}"
            counter += 1

        test_email = f"{test_username}@pesantren.ac.id"
        while (await db.execute(select(User).where(User.email == test_email))).scalar_one_or_none():
            test_email = f"{test_username}_{counter}@pesantren.ac.id"
            counter += 1

        pass_raw = req.password if (hasattr(req, "password") and req.password) else "PasswordGuru123!"
        new_user = User(
            username=test_username,
            email=test_email,
            password_hash=hash_password(pass_raw),
            nama_lengkap=req.nama_lengkap,
            no_telepon=req.no_telepon,
            role_id=role_guru.id,
            status=UserStatus.ACTIVE,
            is_approved=True,
            tempat_lahir=req.tempat_lahir,
            tanggal_lahir=req.tanggal_lahir,
            alamat=req.alamat,
            jenis_kelamin=JenisKelamin(req.jenis_kelamin.lower()),
            identitas_id=req.nip,
        )
        db.add(new_user)
        await db.flush()
        assigned_user_id = new_user.id

    guru_data = req.model_dump()
    guru_data.pop("password", None)
    guru_data.pop("email", None)
    spesialisasi = guru_data.pop("spesialisasi", None)
    if not guru_data.get("bidang_studi") and spesialisasi:
        guru_data["bidang_studi"] = spesialisasi
    guru_data["user_id"] = assigned_user_id
    guru_data["jenis_kelamin"] = JenisKelamin(req.jenis_kelamin.lower())

    if req.jenjang_id is not None:
        j_exists = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == req.jenjang_id))).scalar_one_or_none()
        if not j_exists:
            raise HTTPException(status_code=400, detail=f"Jenjang pendidikan ID {req.jenjang_id} tidak valid")

    guru = Guru(**guru_data)
    db.add(guru)
    await db.flush()

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_GURU",
        entity_type="guru",
        entity_id=guru.id,
        detail=f"Admin ID {admin_id} menambahkan guru baru: {guru.nama_lengkap} (NIP: {guru.nip or '-'})",
    ))

    logger.info(f"Guru created: ID {guru.id}, Nama: {guru.nama_lengkap}")
    reloaded = (await db.execute(select(Guru).options(joinedload(Guru.jenjang)).where(Guru.id == guru.id))).scalar_one()
    return build_guru_response(reloaded)


@router.get("/{guru_id}", response_model=GuruResponse)
async def get_guru(
    guru_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail data guru berdasarkan ID.
    Dapat diakses oleh: Seluruh pengguna terautentikasi (Admin, Guru, Santri, Wali).
    """
    result = await db.execute(select(Guru).options(joinedload(Guru.jenjang)).where(Guru.id == guru_id))
    guru = result.scalar_one_or_none()
    if not guru:
        raise HTTPException(status_code=404, detail="Guru tidak ditemukan")
    return build_guru_response(guru)


@router.put("/{guru_id}", response_model=GuruResponse)
async def update_guru(
    guru_id: int,
    req: GuruUpdateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui data guru/pengajar.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(Guru).where(Guru.id == guru_id))
    guru = result.scalar_one_or_none()
    if not guru:
        raise HTTPException(status_code=404, detail="Guru tidak ditemukan")

    update_data = req.model_dump(exclude_unset=True)

    # Validasi keunikan NIP jika diperbarui
    if "nip" in update_data and update_data["nip"] and update_data["nip"] != guru.nip:
        existing_nip = await db.execute(
            select(Guru).where(Guru.nip == update_data["nip"], Guru.id != guru_id)
        )
        if existing_nip.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"NIP '{update_data['nip']}' sudah digunakan oleh pengajar lain",
            )

    if req.jenjang_id is not None:
        j_exists = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == req.jenjang_id))).scalar_one_or_none()
        if not j_exists:
            raise HTTPException(status_code=400, detail=f"Jenjang pendidikan ID {req.jenjang_id} tidak valid")

    spesialisasi = update_data.pop("spesialisasi", None)
    if spesialisasi and not update_data.get("bidang_studi"):
        update_data["bidang_studi"] = spesialisasi

    pass_new = update_data.pop("password", None)
    if pass_new and guru.user_id:
        user_obj = (await db.execute(select(User).where(User.id == guru.user_id))).scalar_one_or_none()
        if user_obj:
            user_obj.password_hash = hash_password(pass_new)

    # Update atribut
    for key, value in update_data.items():
        if key == "jenis_kelamin" and value is not None:
            setattr(guru, key, JenisKelamin(value.lower()))
        else:
            setattr(guru, key, value)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_GURU",
        entity_type="guru",
        entity_id=guru.id,
        detail=f"Admin ID {admin_id} memperbarui guru ID {guru.id} ({guru.nama_lengkap})",
    ))

    await db.flush()
    reloaded = (await db.execute(select(Guru).options(joinedload(Guru.jenjang)).where(Guru.id == guru.id))).scalar_one()
    return build_guru_response(reloaded)


@router.delete("/{guru_id}", response_model=BaseResponse)
async def delete_guru(
    guru_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus data guru dari sistem.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(Guru).where(Guru.id == guru_id))
    guru = result.scalar_one_or_none()
    if not guru:
        raise HTTPException(status_code=404, detail="Guru tidak ditemukan")

    guru_nama = guru.nama_lengkap
    user_id = guru.user_id
    admin_id = int(payload["sub"])

    if user_id and user_id == admin_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Tidak dapat menghapus akun yang sedang digunakan login",
        )

    # 1. Clean up Jadwal associated with this guru
    await db.execute(delete(Jadwal).where(Jadwal.guru_id == guru_id))

    # 2. Clean up AbsensiGuru associated with this guru
    await db.execute(delete(AbsensiGuru).where(AbsensiGuru.guru_id == guru_id))

    # 3. Clean up Perizinan referencing guru_id
    await db.execute(delete(Perizinan).where(Perizinan.guru_id == guru_id))

    # 4. Nullify guru_id in NilaiSantri
    await db.execute(update(NilaiSantri).where(NilaiSantri.guru_id == guru_id).values(guru_id=None))

    # 5. Clean up User-level references if linked user exists
    if user_id:
        # Nullify user_id in AuditLog to prevent FK violation on users.id
        await db.execute(update(AuditLog).where(AuditLog.user_id == user_id).values(user_id=None))
        # Delete user's notifications
        await db.execute(delete(Notifikasi).where(Notifikasi.user_id == user_id))
        # Nullify approved_by in Perizinan
        await db.execute(update(Perizinan).where(Perizinan.approved_by == user_id).values(approved_by=None))
        # Delete perizinan created by this user
        await db.execute(delete(Perizinan).where(Perizinan.user_id == user_id))
        # Nullify created_by in PrestasiPoin
        await db.execute(update(PrestasiPoin).where(PrestasiPoin.created_by == user_id).values(created_by=None))
        # Defensive cleanup if user also has Wali or Santri link
        await db.execute(delete(Wali).where(Wali.user_id == user_id))
        await db.execute(update(Santri).where(Santri.user_id == user_id).values(user_id=None))

    await db.flush()

    # 6. Delete Guru record
    await db.delete(guru)
    await db.flush()

    # 7. Delete linked User record if exists
    if user_id:
        user_obj = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if user_obj:
            db.expire(user_obj)
            await db.delete(user_obj)
            await db.flush()

    # 8. Record audit log for admin caller
    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_GURU",
        entity_type="guru",
        entity_id=guru_id,
        detail=f"Admin ID {admin_id} menghapus guru ID {guru_id} ({guru_nama})",
    ))

    # 9. Commit transaction
    await db.commit()
    logger.info(f"Guru deleted successfully: ID {guru_id}, Nama: {guru_nama}")
    return BaseResponse(message=f"Guru '{guru_nama}' berhasil dihapus")

