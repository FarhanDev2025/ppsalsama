"""
Pesantren AI System - Wali & Relasi Wali-Santri Endpoints
CRUD and relational linking between Wali and Santri with RBAC integration.
"""
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, delete, update
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_wali, allow_all, hash_password
from app.models.models import (
    Wali, Santri, User, Role, UserStatus, JenisKelamin, Kelas, AuditLog,
    Notifikasi, Perizinan,
)
from app.schemas.schemas import (
    WaliCreateRequest, WaliUpdateRequest, WaliResponse, BaseResponse,
)

router = APIRouter()


@router.get("/", response_model=dict)
async def list_wali(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(20, ge=1, le=100, description="Jumlah data per halaman"),
    search: Optional[str] = Query(None, description="Pencarian nama atau nomor telepon"),
    santri_id: Optional[int] = Query(None, description="Filter berdasarkan ID Santri"),
    user_id: Optional[int] = Query(None, description="Filter berdasarkan ID Akun User"),
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    List relasi data wali santri dengan pagination dan filter.
    Dapat diakses oleh: Admin & Guru.
    """
    query = select(Wali).options(joinedload(Wali.santri))

    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                Wali.nama_lengkap.ilike(search_term),
                Wali.no_telepon.ilike(search_term),
                Wali.hubungan.ilike(search_term),
            )
        )

    if santri_id is not None:
        query = query.where(Wali.santri_id == santri_id)
    if user_id is not None:
        query = query.where(Wali.user_id == user_id)

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    # Paginate and order by ID
    query = query.order_by(Wali.id.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    data = []
    for w in items:
        resp = WaliResponse.model_validate(w)
        resp.santri_nama = w.santri.nama_lengkap if w.santri else None
        data.append(resp)

    return {
        "success": True,
        "data": data,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.get("/my-children", response_model=dict)
async def get_my_children(
    payload: dict = Depends(allow_wali),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan daftar santri/anak yang terhubung dengan akun Wali saat ini.
    Dapat diakses oleh: Wali Santri.
    """
    user_id = int(payload["sub"])
    query = (
        select(Wali)
        .options(joinedload(Wali.santri).joinedload(Santri.kelas))
        .where(Wali.user_id == user_id)
    )
    result = await db.execute(query)
    wali_records = result.scalars().all()

    children = []
    for w in wali_records:
        if w.santri:
            s = w.santri
            children.append({
                "wali_id": w.id,
                "santri_id": s.id,
                "nis": s.nis,
                "nama_lengkap": s.nama_lengkap,
                "jenis_kelamin": s.jenis_kelamin.value if hasattr(s.jenis_kelamin, 'value') else s.jenis_kelamin,
                "kelas_id": s.kelas_id,
                "kelas_nama": s.kelas.nama_kelas if s.kelas else None,
                "hubungan": w.hubungan,
                "foto": s.foto,
                "face_registered": s.face_registered,
                "is_active": s.is_active,
            })

    return {
        "success": True,
        "total": len(children),
        "data": children,
    }


@router.get("/by-santri/{santri_id}", response_model=dict)
async def get_wali_by_santri(
    santri_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan daftar wali untuk satu santri tertentu.
    Dapat diakses oleh: Admin & Guru.
    """
    santri = (await db.execute(select(Santri).where(Santri.id == santri_id))).scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Santri tidak ditemukan")

    result = await db.execute(select(Wali).where(Wali.santri_id == santri_id))
    wali_list = result.scalars().all()

    data = []
    for w in wali_list:
        resp = WaliResponse.model_validate(w)
        resp.santri_nama = santri.nama_lengkap
        data.append(resp)

    return {
        "success": True,
        "santri_id": santri_id,
        "santri_nama": santri.nama_lengkap,
        "data": data,
    }


@router.post("/", response_model=WaliResponse, status_code=status.HTTP_201_CREATED)
async def create_wali(
    req: WaliCreateRequest,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Hubungkan / buat data relasi Wali ke Santri.
    - Admin dapat menentukan `user_id` bebas.
    - User role Wali akan otomatis terhubung ke akunnya sendiri jika `user_id` tidak diisi.
    """
    role = payload.get("role", "")
    caller_id = int(payload["sub"])

    # Tentukan user_id target
    target_user_id = req.user_id
    if role in ("wali", "wali_santri"):
        # Wali hanya boleh mendaftarkan untuk dirinya sendiri
        target_user_id = caller_id
    elif role == "admin":
        if target_user_id is None:
            # Otomatis buatkan akun User untuk Wali dengan password ter-hash
            role_wali = (await db.execute(select(Role).where(Role.nama.in_(["wali", "wali_santri"])))).scalars().first()
            seed = req.nama_lengkap.lower().replace(" ", "_")
            clean_user = "".join(c for c in seed if c.isalnum() or c == "_").lower()
            prefix = f"wali_{clean_user}"
            test_username = prefix
            counter = 1
            while (await db.execute(select(User).where(User.username == test_username))).scalar_one_or_none():
                test_username = f"{prefix}_{counter}"
                counter += 1

            test_email = req.email or f"{test_username}@pesantren.id"
            while (await db.execute(select(User).where(User.email == test_email))).scalar_one_or_none():
                test_email = f"{test_username}_{counter}@pesantren.id"
                counter += 1

            pass_raw = req.password or "PasswordWali123!"
            clean_jk = JenisKelamin.PEREMPUAN if (req.jenis_kelamin and "perempuan" in req.jenis_kelamin.lower()) else JenisKelamin.LAKI_LAKI
            new_user = User(
                username=test_username,
                email=test_email,
                password_hash=hash_password(pass_raw),
                nama_lengkap=req.nama_lengkap,
                no_telepon=req.no_telepon,
                role_id=role_wali.id if role_wali else 3,
                status=UserStatus.ACTIVE,
                is_approved=True,
                tempat_lahir=req.tempat_lahir,
                tanggal_lahir=req.tanggal_lahir,
                alamat=req.alamat,
                jenis_kelamin=clean_jk,
            )
            db.add(new_user)
            await db.flush()
            target_user_id = new_user.id
    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Hanya Administrator atau Wali yang dapat membuat relasi ini",
        )

    # Validasi keberadaan user
    user = (await db.execute(select(User).where(User.id == target_user_id))).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail=f"Akun Pengguna ID {target_user_id} tidak ditemukan")

    # Cek apakah user_id sudah memiliki data Wali
    existing_wali_for_user = (await db.execute(select(Wali).where(Wali.user_id == target_user_id))).scalar_one_or_none()
    if existing_wali_for_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Akun pengguna ini sudah terdaftar sebagai wali untuk santri ID {existing_wali_for_user.santri_id}",
        )

    # Validasi keberadaan santri
    santri = (await db.execute(select(Santri).where(Santri.id == req.santri_id))).scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail=f"Santri ID {req.santri_id} tidak ditemukan")

    # Cek relasi duplikat
    existing_link = await db.execute(
        select(Wali).where(Wali.user_id == target_user_id, Wali.santri_id == req.santri_id)
    )
    if existing_link.scalar_one_or_none():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Wali ID {target_user_id} sudah terhubung dengan santri {santri.nama_lengkap}",
        )

    wali_cols = {"user_id", "santri_id", "nama_lengkap", "hubungan", "no_telepon", "alamat", "pekerjaan"}
    raw_data = req.model_dump()
    wali_data = {k: v for k, v in raw_data.items() if k in wali_cols}
    wali_data["user_id"] = target_user_id

    wali = Wali(**wali_data)
    db.add(wali)
    await db.flush()

    # Audit log
    db.add(AuditLog(
        user_id=caller_id,
        action="LINK_WALI_SANTRI",
        entity_type="wali",
        entity_id=wali.id,
        detail=f"User {caller_id} menghubungkan Wali '{wali.nama_lengkap}' (User ID: {target_user_id}) ke Santri '{santri.nama_lengkap}' (Santri ID: {santri.id})",
    ))

    logger.info(f"Wali linked: ID {wali.id}, User {target_user_id} -> Santri {santri.id}")

    resp = WaliResponse.model_validate(wali)
    resp.santri_nama = santri.nama_lengkap
    return resp


@router.get("/{wali_id}", response_model=WaliResponse)
async def get_wali(
    wali_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail data relasi wali santri berdasarkan ID.
    Dapat diakses oleh: Admin, Guru, atau Wali bersangkutan.
    """
    result = await db.execute(
        select(Wali).options(joinedload(Wali.santri)).where(Wali.id == wali_id)
    )
    wali = result.scalar_one_or_none()
    if not wali:
        raise HTTPException(status_code=404, detail="Data Wali tidak ditemukan")

    # Hak akses: Admin & Guru boleh lihat semua. Wali hanya boleh lihat miliknya sendiri.
    role = payload.get("role", "")
    caller_id = int(payload["sub"])
    if role in ("wali", "wali_santri") and wali.user_id != caller_id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Akses ditolak ke data wali lain")

    resp = WaliResponse.model_validate(wali)
    resp.santri_nama = wali.santri.nama_lengkap if wali.santri else None
    return resp


@router.put("/{wali_id}", response_model=WaliResponse)
async def update_wali(
    wali_id: int,
    req: WaliUpdateRequest,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui informasi wali santri.
    Admin atau Wali pemilik akun dapat memperbarui data ini.
    """
    result = await db.execute(
        select(Wali).options(joinedload(Wali.santri)).where(Wali.id == wali_id)
    )
    wali = result.scalar_one_or_none()
    if not wali:
        raise HTTPException(status_code=404, detail="Data Wali tidak ditemukan")

    role = payload.get("role", "")
    caller_id = int(payload["sub"])
    if role not in ("admin",) and wali.user_id != caller_id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda tidak berhak mengubah data wali ini")

    update_data = req.model_dump(exclude_unset=True)
    pass_new = update_data.pop("password", None)
    if wali.user_id:
        user_obj = (await db.execute(select(User).where(User.id == wali.user_id))).scalar_one_or_none()
        if user_obj:
            if pass_new:
                user_obj.password_hash = hash_password(pass_new)
            user_fields = ["nama_lengkap", "no_telepon", "alamat", "tempat_lahir", "tanggal_lahir"]
            for uf in user_fields:
                if uf in update_data and update_data[uf] is not None:
                    setattr(user_obj, uf, update_data[uf])
            if "jenis_kelamin" in update_data and update_data["jenis_kelamin"] is not None:
                user_obj.jenis_kelamin = (
                    JenisKelamin.PEREMPUAN
                    if "perempuan" in str(update_data["jenis_kelamin"]).lower()
                    else JenisKelamin.LAKI_LAKI
                )

    wali_cols = {"nama_lengkap", "hubungan", "no_telepon", "alamat", "pekerjaan", "santri_id"}
    for key, value in update_data.items():
        if key in wali_cols:
            setattr(wali, key, value)

    # Audit log
    db.add(AuditLog(
        user_id=caller_id,
        action="UPDATE_WALI",
        entity_type="wali",
        entity_id=wali.id,
        detail=f"User ID {caller_id} memperbarui data Wali ID {wali.id}",
    ))

    await db.flush()
    resp = WaliResponse.model_validate(wali)
    resp.santri_nama = wali.santri.nama_lengkap if wali.santri else None
    return resp


@router.delete("/{wali_id}", response_model=BaseResponse)
async def delete_wali(
    wali_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus/putus hubungan relasi Wali-Santri.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(Wali).where(Wali.id == wali_id))
    wali = result.scalar_one_or_none()
    if not wali:
        raise HTTPException(status_code=404, detail="Data Wali tidak ditemukan")

    nama_wali = wali.nama_lengkap
    caller_id = int(payload["sub"])
    user_id = wali.user_id

    # 1. Clean up User-level references if linked user exists
    if user_id:
        await db.execute(update(AuditLog).where(AuditLog.user_id == user_id).values(user_id=None))
        await db.execute(delete(Notifikasi).where(Notifikasi.user_id == user_id))
        await db.execute(delete(Perizinan).where(Perizinan.user_id == user_id))

    # 2. Delete Wali record
    await db.delete(wali)

    # 3. Delete linked User record if exists
    if user_id:
        user_obj = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if user_obj:
            await db.delete(user_obj)

    # 4. Record audit log for admin caller
    db.add(AuditLog(
        user_id=caller_id,
        action="DELETE_WALI",
        entity_type="wali",
        entity_id=wali_id,
        detail=f"Admin ID {caller_id} menghapus relasi Wali ID {wali_id} ({nama_wali})",
    ))

    # 5. Commit transaction
    await db.commit()
    logger.info(f"Wali deleted successfully: ID {wali_id}, {nama_wali}")
    return BaseResponse(message=f"Relasi wali '{nama_wali}' berhasil dihapus")
