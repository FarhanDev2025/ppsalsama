"""
Pesantren AI System - Santri Endpoints
CRUD and filtering for Santri master data with RBAC integration.
"""
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, delete, update
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all, hash_password
from app.models.models import (
    Santri, Kelas, Wali, AuditLog, JenisKelamin, User, Role, UserStatus,
    FaceEmbedding, AbsensiSantri, Perizinan, PrestasiPoin, NilaiSantri,
    RecognitionEvent, Notifikasi, JenjangPendidikan, Guru,
)
from app.schemas.schemas import (
    SantriCreateRequest, SantriUpdateRequest, SantriResponse, BaseResponse,
)
from app.services.face_embedding_client import remove_santri_embedding_from_cv_lab

router = APIRouter()


def build_santri_response(s: Santri) -> SantriResponse:
    resp = SantriResponse.model_validate(s)
    resp.kelas_nama = s.kelas.nama_kelas if s.kelas else None
    if s.jenjang:
        resp.jenjang_id = s.jenjang.id
        resp.jenjang_nama = s.jenjang.nama
        resp.jenjang_kode = s.jenjang.kode
    return resp


@router.get("/", response_model=dict)
async def list_santri(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(20, ge=1, le=500, description="Jumlah data per halaman"),
    search: Optional[str] = Query(None, description="Pencarian nama atau NIS"),
    kelas_id: Optional[int] = Query(None, description="Filter berdasarkan ID Kelas"),
    jenjang_id: Optional[int] = Query(None, description="Filter berdasarkan ID Jenjang"),
    jenis_kelamin: Optional[str] = Query(None, description="Filter gender: laki-laki atau perempuan"),
    is_active: Optional[bool] = Query(None, description="Filter status aktif"),
    face_registered: Optional[bool] = Query(None, description="Filter status pendaftaran wajah"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    List data santri dengan pagination, pencarian, dan filter lengkap.
    Dapat diakses oleh seluruh peran (Admin, Guru, Santri, Wali).
    - Guru: Otomatis dibatasi pada Santri Binaan per Jenjang yang sama dengan jenjang guru.
    - Santri/Wali: Dibatasi pada teman sekelas / anak mereka.
    """
    query = select(Santri).options(joinedload(Santri.kelas), joinedload(Santri.jenjang))

    role = payload.get("role")
    user_id = int(payload["sub"])

    # Role-based restriction
    if role in ("guru", "dewan_guru"):
        # Aturan Santri Binaan per Jenjang: Tampilkan santri pada jenjang yang sama dengan Guru
        guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if guru and guru.jenjang_id:
            query = query.where(Santri.jenjang_id == guru.jenjang_id)
    elif role == "santri":
        curr_santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if curr_santri and curr_santri.kelas_id:
            query = query.where(Santri.kelas_id == curr_santri.kelas_id)
        elif curr_santri:
            query = query.where(Santri.id == curr_santri.id)
        else:
            query = query.where(Santri.id == -1)
    elif role in ("wali", "wali_santri"):
        # Privasi Ketat Wali Santri: HANYA melihat data santri yang merupakan anak asuhnya sendiri
        wali_records = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalars().all()
        child_ids = [w.santri_id for w in wali_records if w.santri_id]
        if not child_ids:
            query = query.where(Santri.id == -1)
        else:
            query = query.where(Santri.id.in_(child_ids))

    # Search filter
    if search:
        search_term = f"%{search}%"
        query = query.where(
            or_(
                Santri.nama_lengkap.ilike(search_term),
                Santri.nis.ilike(search_term),
            )
        )

    # Specific filters
    if kelas_id is not None:
        query = query.where(Santri.kelas_id == kelas_id)
    if jenjang_id is not None:
        query = query.where(Santri.jenjang_id == jenjang_id)
    if jenis_kelamin is not None:
        try:
            query = query.where(Santri.jenis_kelamin == JenisKelamin(jenis_kelamin.lower()))
        except ValueError:
            pass
    if is_active is not None:
        query = query.where(Santri.is_active == is_active)
    if face_registered is not None:
        query = query.where(Santri.face_registered == face_registered)

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    # Paginate and order by ID
    query = query.order_by(Santri.id.asc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    # Build response with joined kelas_nama and jenjang
    data = [build_santri_response(s) for s in items]

    return {
        "success": True,
        "data": [d.model_dump() for d in data],
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.get("/teman-sekelas", response_model=dict)
async def list_teman_sekelas(
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan daftar teman sekelas untuk Santri atau Wali Santri.
    """
    role = payload.get("role")
    user_id = int(payload["sub"])
    kelas_id = None
    
    if role == "santri":
        s = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
        if s:
            kelas_id = s.kelas_id
    elif role in ("wali", "wali_santri"):
        w = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalar_one_or_none()
        if w and w.santri_id:
            s = (await db.execute(select(Santri).where(Santri.id == w.santri_id))).scalar_one_or_none()
            if s:
                kelas_id = s.kelas_id
    else:
        # Admin / Guru
        first_k = (await db.execute(select(Kelas).limit(1))).scalar_one_or_none()
        if first_k:
            kelas_id = first_k.id

    if not kelas_id:
        return {"success": True, "kelas_id": None, "nama_kelas": "-", "total": 0, "data": []}

    kelas = (await db.execute(select(Kelas).where(Kelas.id == kelas_id))).scalar_one_or_none()
    items = (await db.execute(
        select(Santri)
        .options(joinedload(Santri.kelas))
        .where(Santri.kelas_id == kelas_id, Santri.is_active == True)
        .order_by(Santri.nama_lengkap.asc())
    )).scalars().all()

    data = []
    for s in items:
        resp = SantriResponse.model_validate(s)
        resp.kelas_nama = kelas.nama_kelas if kelas else None
        data.append(resp)

    return {
        "success": True,
        "kelas_id": kelas_id,
        "nama_kelas": kelas.nama_kelas if kelas else "-",
        "total": len(data),
        "data": data,
    }


@router.get("/by-kelas/{kelas_id}", response_model=dict)
async def list_santri_by_kelas(
    kelas_id: int,
    is_active: bool = Query(True, description="Hanya santri aktif"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan daftar santri dalam satu kelas (untuk presensi & absensi kelas).
    Dapat diakses oleh: Admin & Guru.
    """
    # Verify kelas exists
    kelas = (await db.execute(select(Kelas).where(Kelas.id == kelas_id))).scalar_one_or_none()
    if not kelas:
        raise HTTPException(status_code=404, detail="Kelas tidak ditemukan")

    query = (
        select(Santri)
        .where(Santri.kelas_id == kelas_id, Santri.is_active == is_active)
        .order_by(Santri.nama_lengkap.asc())
    )
    result = await db.execute(query)
    santri_list = result.scalars().all()

    data = []
    for s in santri_list:
        resp = SantriResponse.model_validate(s)
        resp.kelas_nama = kelas.nama_kelas
        data.append(resp)

    return {
        "success": True,
        "kelas_id": kelas_id,
        "nama_kelas": kelas.nama_kelas,
        "total": len(data),
        "data": data,
    }


@router.post("/", response_model=SantriResponse, status_code=status.HTTP_201_CREATED)
async def create_santri(
    req: SantriCreateRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Tambah data santri baru ke sistem.
    Dapat diakses oleh: Admin saja.
    """
    # Cek keunikan NIS
    existing = await db.execute(select(Santri).where(Santri.nis == req.nis))
    if existing.scalar_one_or_none():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"NIS '{req.nis}' sudah terdaftar untuk santri lain",
        )

    # Validasi kelas jika diisi
    kelas_nama = None
    kelas_obj = None
    if req.kelas_id is not None:
        kelas_obj = (await db.execute(select(Kelas).where(Kelas.id == req.kelas_id))).scalar_one_or_none()
        if not kelas_obj:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Kelas ID {req.kelas_id} tidak ditemukan",
            )
        kelas_nama = kelas_obj.nama_kelas

    # Parse enum jenis kelamin
    santri_data = req.model_dump()
    no_telp_wali = santri_data.pop("no_telepon_wali", None)
    password_input = santri_data.pop("password", None)
    email_input = santri_data.pop("email", None)
    santri_data["jenis_kelamin"] = JenisKelamin(req.jenis_kelamin.lower())

    # Validasi atau sinkronisasi jenjang_id
    if req.jenjang_id is not None:
        j_exists = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == req.jenjang_id))).scalar_one_or_none()
        if not j_exists:
            raise HTTPException(status_code=400, detail=f"Jenjang pendidikan ID {req.jenjang_id} tidak valid")
    elif kelas_obj and kelas_obj.jenjang_id:
        santri_data["jenjang_id"] = kelas_obj.jenjang_id

    # Buat akun User otomatis dengan password yang di-hash agar santri dapat langsung login
    role_santri = (await db.execute(select(Role).where(Role.nama == "santri"))).scalar_one_or_none()
    if role_santri:
        clean_nis = req.nis.strip()
        username = f"santri_{clean_nis}"
        counter = 1
        while (await db.execute(select(User).where(User.username == username))).scalar_one_or_none():
            username = f"santri_{clean_nis}_{counter}"
            counter += 1

        email = email_input or f"{username}@pesantren.id"
        while (await db.execute(select(User).where(User.email == email))).scalar_one_or_none():
            email = f"{username}_{counter}@pesantren.id"
            counter += 1

        pass_raw = password_input or f"Santri_{clean_nis}"
        new_user = User(
            username=username,
            email=email,
            password_hash=hash_password(pass_raw),
            nama_lengkap=req.nama_lengkap,
            role_id=role_santri.id,
            status=UserStatus.ACTIVE,
            is_approved=True,
            tempat_lahir=req.tempat_lahir,
            tanggal_lahir=req.tanggal_lahir,
            alamat=req.alamat,
            jenis_kelamin=santri_data["jenis_kelamin"],
            identitas_id=req.nis,
        )
        db.add(new_user)
        await db.flush()
        santri_data["user_id"] = new_user.id

    santri = Santri(**santri_data)
    db.add(santri)
    await db.flush()

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_SANTRI",
        entity_type="santri",
        entity_id=santri.id,
        detail=f"Admin ID {admin_id} menambahkan santri baru: {santri.nama_lengkap} (NIS: {santri.nis})",
    ))

    logger.info(f"Santri created: ID {santri.id}, NIS {santri.nis}, Nama: {santri.nama_lengkap}")

    reloaded = (
        await db.execute(
            select(Santri).options(joinedload(Santri.kelas), joinedload(Santri.jenjang)).where(Santri.id == santri.id)
        )
    ).scalar_one()
    return build_santri_response(reloaded)


@router.get("/{santri_id}", response_model=SantriResponse)
async def get_santri(
    santri_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Dapatkan detail data santri berdasarkan ID.
    Dapat diakses oleh: Seluruh pengguna terautentikasi (Admin, Guru, Santri, Wali).
    """
    result = await db.execute(
        select(Santri).options(joinedload(Santri.kelas), joinedload(Santri.jenjang)).where(Santri.id == santri_id)
    )
    santri = result.scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Santri tidak ditemukan")

    return build_santri_response(santri)


@router.put("/{santri_id}", response_model=SantriResponse)
async def update_santri(
    santri_id: int,
    req: SantriUpdateRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Perbarui data santri.
    Hanya Admin yang berhak mengubah kelas dan jenjang santri.
    """
    caller_role = (payload.get("role") or "").lower()
    result = await db.execute(
        select(Santri).options(joinedload(Santri.kelas), joinedload(Santri.jenjang)).where(Santri.id == santri_id)
    )
    santri = result.scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Santri tidak ditemukan")

    # Cek NIS unik jika diubah
    update_data = req.model_dump(exclude_unset=True)

    # Proteksi: Hanya Admin yang berhak menentukan/mengubah kelas dan jenjang santri
    if caller_role not in ("admin",):
        update_data.pop("kelas_id", None)
        update_data.pop("jenjang_id", None)

    if "nis" in update_data and update_data["nis"] != santri.nis:
        existing = await db.execute(
            select(Santri).where(Santri.nis == update_data["nis"], Santri.id != santri_id)
        )
        if existing.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"NIS '{update_data['nis']}' sudah digunakan santri lain",
            )

    # Validasi kelas jika diubah
    if "kelas_id" in update_data and update_data["kelas_id"] is not None:
        kelas = (await db.execute(select(Kelas).where(Kelas.id == update_data["kelas_id"]))).scalar_one_or_none()
        if not kelas:
            raise HTTPException(status_code=404, detail=f"Kelas ID {update_data['kelas_id']} tidak ditemukan")
        if "jenjang_id" not in update_data and kelas.jenjang_id:
            update_data["jenjang_id"] = kelas.jenjang_id

    # Validasi jenjang jika diubah
    if "jenjang_id" in update_data and update_data["jenjang_id"] is not None:
        j_exists = (await db.execute(select(JenjangPendidikan).where(JenjangPendidikan.id == update_data["jenjang_id"]))).scalar_one_or_none()
        if not j_exists:
            raise HTTPException(status_code=400, detail=f"Jenjang pendidikan ID {update_data['jenjang_id']} tidak valid")

    # Update fields
    update_data.pop("no_telepon_wali", None)
    pass_new = update_data.pop("password", None)
    if pass_new and santri.user_id:
        user_obj = (await db.execute(select(User).where(User.id == santri.user_id))).scalar_one_or_none()
        if user_obj:
            user_obj.password_hash = hash_password(pass_new)
    for key, value in update_data.items():
        if key == "jenis_kelamin" and value is not None:
            setattr(santri, key, JenisKelamin(value.lower()))
        else:
            setattr(santri, key, value)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="UPDATE_SANTRI",
        entity_type="santri",
        entity_id=santri.id,
        detail=f"User ID {admin_id} memperbarui santri ID {santri.id} ({santri.nama_lengkap})",
    ))

    await db.flush()
    # Refresh to reload relationship
    result = await db.execute(
        select(Santri).options(joinedload(Santri.kelas), joinedload(Santri.jenjang)).where(Santri.id == santri_id)
    )
    santri = result.scalar_one()

    return build_santri_response(santri)


@router.delete("/{santri_id}", response_model=BaseResponse)
async def delete_santri(
    santri_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Hapus data santri dari sistem.
    Dapat diakses oleh: Admin saja.
    """
    result = await db.execute(select(Santri).where(Santri.id == santri_id))
    santri = result.scalar_one_or_none()
    if not santri:
        raise HTTPException(status_code=404, detail="Santri tidak ditemukan")

    santri_nama = santri.nama_lengkap
    nis = santri.nis
    user_id = santri.user_id
    admin_id = int(payload["sub"])

    # 1. Clean up child records belonging to this santri
    await db.execute(delete(FaceEmbedding).where(FaceEmbedding.santri_id == santri.id))
    await db.execute(delete(AbsensiSantri).where(AbsensiSantri.santri_id == santri.id))
    await db.execute(delete(Perizinan).where(Perizinan.santri_id == santri.id))
    await db.execute(delete(PrestasiPoin).where(PrestasiPoin.santri_id == santri.id))
    await db.execute(delete(NilaiSantri).where(NilaiSantri.santri_id == santri.id))
    await db.execute(delete(RecognitionEvent).where(RecognitionEvent.santri_id == santri.id))

    # 2. Clean up linked Wali and their user accounts
    wali_records = (await db.execute(select(Wali).where(Wali.santri_id == santri.id))).scalars().all()
    for w in wali_records:
        w_uid = w.user_id
        if w_uid:
            await db.execute(update(AuditLog).where(AuditLog.user_id == w_uid).values(user_id=None))
            await db.execute(delete(Notifikasi).where(Notifikasi.user_id == w_uid))
            await db.execute(delete(Perizinan).where(Perizinan.user_id == w_uid))
        await db.delete(w)
        if w_uid:
            w_u = (await db.execute(select(User).where(User.id == w_uid))).scalar_one_or_none()
            if w_u:
                await db.delete(w_u)

    # 3. Clean up Santri's User account references
    if user_id:
        await db.execute(update(AuditLog).where(AuditLog.user_id == user_id).values(user_id=None))
        await db.execute(delete(Notifikasi).where(Notifikasi.user_id == user_id))
        await db.execute(delete(Perizinan).where(Perizinan.user_id == user_id))

    # 4. Delete Santri record
    await db.delete(santri)

    # 5. Delete linked User record if exists
    if user_id:
        user_obj = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if user_obj:
            await db.delete(user_obj)

    # 6. Audit log for admin caller
    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_SANTRI",
        entity_type="santri",
        entity_id=santri_id,
        detail=f"Admin ID {admin_id} menghapus santri ID {santri_id}: {santri_nama} (NIS: {nis})",
    ))

    # 7. Commit transaction
    await db.commit()
    await remove_santri_embedding_from_cv_lab(santri_id)
    logger.info(f"Santri deleted successfully: ID {santri_id}, {santri_nama}")
    return BaseResponse(message=f"Santri '{santri_nama}' (NIS: {nis}) berhasil dihapus")
