"""
Pesantren AI System - Users Endpoints
User management and verification (Admin only).
"""
import os
from datetime import datetime
from typing import Optional, List
from pydantic import BaseModel
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile, File
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, and_, delete, update
from app.core.config import settings
from app.core.database import get_db
from app.core.security import allow_admin, allow_all, get_current_user_id, hash_password, create_access_token
from app.services.face_embedding_client import (
    extract_arcface_embedding_via_cv_lab,
    remove_santri_embedding_from_cv_lab,
    sync_santri_embedding_to_cv_lab,
)
from app.models.models import (
    User, Role, UserStatus, AuditLog, Guru, Santri, Wali, JenisKelamin,
    Notifikasi, NotifikasiTipe, FaceEmbedding, AbsensiSantri, AbsensiGuru, Perizinan,
    Jadwal, NilaiSantri, PrestasiPoin, RecognitionEvent,
)
from app.schemas.schemas import (
    UserResponse, UserUpdateRequest, UserVerifyRequest,
    UserListResponse, PaginatedResponse, BaseResponse,
    AdminUserCreateRequest,
)

router = APIRouter()


def to_user_response(user: User, role_name: str, access_token: Optional[str] = None) -> UserResponse:
    jk_str = user.jenis_kelamin.value if (user.jenis_kelamin and hasattr(user.jenis_kelamin, "value")) else (str(user.jenis_kelamin) if user.jenis_kelamin else None)
    return UserResponse(
        id=user.id,
        username=user.username,
        email=user.email,
        nama_lengkap=user.nama_lengkap,
        no_telepon=user.no_telepon,
        role_id=user.role_id,
        role_nama=role_name,
        role=role_name,
        status=user.status.value,
        foto_profil=user.foto_profil,
        nomor_hp_wali=user.nomor_hp_wali,
        tanggal_lahir=user.tanggal_lahir,
        tempat_lahir=user.tempat_lahir,
        alamat=user.alamat,
        jenis_kelamin=jk_str,
        identitas_id=user.identitas_id,
        is_approved=user.is_approved,
        last_login=user.last_login,
        created_at=user.created_at,
        access_token=access_token,
        token_type="bearer" if access_token else None,
    )


@router.get("/", response_model=UserListResponse)
@router.get("", response_model=UserListResponse)
async def list_users(
    page: int = Query(1, ge=1),
    per_page: int = Query(50, ge=1, le=100),
    status: Optional[str] = Query(None),
    role: Optional[str] = Query(None),
    search: Optional[str] = Query(None),
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """List all users with pagination and filters (Admin only)."""
    query = select(User).join(Role)

    if status:
        stat_lower = status.strip().lower()
        if stat_lower == "pending":
            query = query.where(
                or_(
                    User.status == UserStatus.PENDING,
                    and_(User.is_approved == False, User.status.notin_([UserStatus.REJECTED, UserStatus.SUSPENDED])),
                )
            )
        else:
            try:
                status_enum = UserStatus(stat_lower)
                query = query.where(User.status == status_enum)
            except ValueError:
                query = query.where(User.status == status)

    if role:
        query = query.where(func.lower(Role.nama) == role.strip().lower())
    if search:
        query = query.where(
            User.nama_lengkap.ilike(f"%{search}%") | User.username.ilike(f"%{search}%") | User.email.ilike(f"%{search}%")
        )

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    # Paginate (order by User.id desc so newest registrations appear first)
    query = query.order_by(User.id.desc()).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    users = result.scalars().all()

    # Build responses
    user_responses = []
    for user in users:
        role_result = await db.execute(select(Role).where(Role.id == user.role_id))
        role_obj = role_result.scalar_one_or_none()
        role_name = role_obj.nama if role_obj else "santri"
        user_responses.append(to_user_response(user, role_name))

    pages = (total + per_page - 1) // per_page if total else 0

    return UserListResponse(
        data=user_responses,
        pagination=PaginatedResponse(
            total=total, page=page, per_page=per_page, pages=pages
        ),
    )


@router.post("/", response_model=UserResponse, status_code=201)
@router.post("/admin-create", response_model=UserResponse, status_code=201)
async def create_user_admin(
    req: AdminUserCreateRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Pembuatan akun pengguna baru secara manual oleh Admin dengan kata sandi wajib.
    Kata sandi di-hash sebelum disimpan ke database agar akun langsung aktif & bisa login.
    """
    clean_role_name = req.role.strip().lower()
    if clean_role_name in ("wali_santri", "wali"):
        role_search = "wali"
    else:
        role_search = clean_role_name

    role_result = await db.execute(select(Role).where(func.lower(Role.nama) == role_search))
    role_obj = role_result.scalar_one_or_none()
    if not role_obj:
        role_result = await db.execute(select(Role).where(Role.nama == req.role))
        role_obj = role_result.scalar_one_or_none()
        if not role_obj:
            raise HTTPException(400, f"Role '{req.role}' tidak valid")

    # Generate username if not provided
    if req.username and req.username.strip():
        username = req.username.strip()
    else:
        seed = req.identitas_id or req.nama_lengkap.lower().replace(" ", "_")
        clean_seed = "".join(c for c in seed if c.isalnum() or c == "_").lower()
        prefix = f"{role_obj.nama}_{clean_seed}" if not clean_seed.startswith(role_obj.nama) else clean_seed
        username = prefix
        counter = 1
        while (await db.execute(select(User).where(User.username == username))).scalar_one_or_none():
            username = f"{prefix}_{counter}"
            counter += 1

    existing_user = (await db.execute(select(User).where(User.username == username))).scalar_one_or_none()
    if existing_user:
        raise HTTPException(400, f"Username '{username}' sudah digunakan")

    # Generate email if not provided
    if req.email and req.email.strip():
        email = req.email.strip()
        existing_email = (await db.execute(select(User).where(User.email == email))).scalar_one_or_none()
        if existing_email:
            raise HTTPException(400, f"Email '{email}' sudah digunakan")
    else:
        email = f"{username}@pesantren.id"
        counter = 1
        while (await db.execute(select(User).where(User.email == email))).scalar_one_or_none():
            email = f"{username}_{counter}@pesantren.id"
            counter += 1

    # Format Jenis Kelamin
    clean_jk = None
    if req.jenis_kelamin:
        jk_lower = req.jenis_kelamin.strip().lower()
        if "perempuan" in jk_lower or "wanita" in jk_lower:
            clean_jk = JenisKelamin.PEREMPUAN
        else:
            clean_jk = JenisKelamin.LAKI_LAKI

    # WAJIB lakukan hashing pada password
    password_hashed = hash_password(req.password)

    new_user = User(
        username=username,
        email=email,
        password_hash=password_hashed,
        nama_lengkap=req.nama_lengkap.strip(),
        no_telepon=req.no_telepon.strip() if req.no_telepon else None,
        nomor_hp_wali=req.nomor_hp_wali.strip() if req.nomor_hp_wali else None,
        role_id=role_obj.id,
        status=UserStatus.ACTIVE,
        is_approved=True,
        tempat_lahir=req.tempat_lahir.strip() if req.tempat_lahir else None,
        tanggal_lahir=req.tanggal_lahir,
        alamat=req.alamat.strip() if req.alamat else None,
        jenis_kelamin=clean_jk,
        identitas_id=req.identitas_id.strip() if req.identitas_id else None,
    )
    db.add(new_user)
    await db.flush()

    # Buat record profile terkait jika santri / guru / wali
    if role_obj.nama == "santri":
        nis = req.identitas_id or f"S-{new_user.id:04d}"
        existing_santri = (await db.execute(select(Santri).where(Santri.nis == nis))).scalar_one_or_none()
        if not existing_santri:
            santri = Santri(
                user_id=new_user.id,
                nis=nis,
                nama_lengkap=new_user.nama_lengkap,
                jenis_kelamin=clean_jk or JenisKelamin.LAKI_LAKI,
                tempat_lahir=new_user.tempat_lahir,
                tanggal_lahir=new_user.tanggal_lahir,
                alamat=new_user.alamat,
                kelas_id=req.kelas_id,
                is_active=True,
                face_registered=False,
            )
            db.add(santri)
    elif role_obj.nama == "guru":
        nip = req.identitas_id or f"G-{new_user.id:04d}"
        existing_guru = (await db.execute(select(Guru).where(Guru.nip == nip))).scalar_one_or_none()
        if not existing_guru:
            guru = Guru(
                user_id=new_user.id,
                nip=nip,
                nama_lengkap=new_user.nama_lengkap,
                jenis_kelamin=clean_jk or JenisKelamin.LAKI_LAKI,
                tempat_lahir=new_user.tempat_lahir,
                tanggal_lahir=new_user.tanggal_lahir,
                alamat=new_user.alamat,
                no_telepon=new_user.no_telepon,
                bidang_studi=req.bidang_studi,
                is_active=True,
            )
            db.add(guru)
    elif role_obj.nama in ("wali", "wali_santri"):
        santri_id = req.santri_id
        if not santri_id and req.identitas_id:
            target_santri = (await db.execute(select(Santri).where(Santri.nis == req.identitas_id))).scalar_one_or_none()
            if target_santri:
                santri_id = target_santri.id
        if not santri_id:
            first_s = (await db.execute(select(Santri).limit(1))).scalar_one_or_none()
            if first_s:
                santri_id = first_s.id
        if santri_id:
            wali = Wali(
                user_id=new_user.id,
                santri_id=santri_id,
                nama_lengkap=new_user.nama_lengkap,
                hubungan=req.hubungan or "Wali Santri",
                no_telepon=new_user.no_telepon,
                alamat=new_user.alamat,
                tempat_lahir=new_user.tempat_lahir,
                tanggal_lahir=new_user.tanggal_lahir,
                jenis_kelamin=clean_jk.value if clean_jk else "laki-laki",
            )
            db.add(wali)

    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id,
        action="CREATE_USER_ADMIN",
        entity_type="user",
        entity_id=new_user.id,
        detail=f"Admin ID {admin_id} membuat akun user baru {new_user.username} (Role: {role_obj.nama}) dengan password ter-hash",
    ))

    await db.commit()
    await db.refresh(new_user)
    return to_user_response(new_user, role_obj.nama)


@router.get("/me", response_model=UserResponse)
@router.get("/profile", response_model=UserResponse)
async def get_my_user(
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Ambil informasi profil pengguna saat ini."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    return to_user_response(user, role.nama)


@router.put("/me", response_model=UserResponse)
@router.put("/profile", response_model=UserResponse)
async def update_my_user(
    req: UserUpdateRequest,
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Perbarui profil pengguna saat ini dengan validasi email unik dan commit permanen."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    if req.nama_lengkap is not None and req.nama_lengkap.strip():
        user.nama_lengkap = req.nama_lengkap.strip()
    if req.email is not None:
        clean_email = req.email.strip().lower()
        if clean_email:
            if clean_email != (user.email or "").strip().lower():
                dup = await db.execute(
                    select(User).where(func.lower(User.email) == clean_email, User.id != user_id)
                )
                if dup.scalar_one_or_none():
                    raise HTTPException(400, "Email sudah digunakan oleh akun lain")
                user.email = clean_email
        else:
            user.email = None
    if req.no_telepon is not None:
        user.no_telepon = req.no_telepon.strip() or None
    if req.foto_profil is not None:
        user.foto_profil = req.foto_profil
    if req.tempat_lahir is not None:
        user.tempat_lahir = req.tempat_lahir.strip()
    if req.tanggal_lahir is not None:
        user.tanggal_lahir = req.tanggal_lahir
    if req.alamat is not None:
        user.alamat = req.alamat.strip()
    if req.jenis_kelamin is not None:
        clean_jk = req.jenis_kelamin.strip().lower()
        if "laki" in clean_jk:
            user.jenis_kelamin = JenisKelamin.LAKI_LAKI
        elif "perempuan" in clean_jk or "wanita" in clean_jk:
            user.jenis_kelamin = JenisKelamin.PEREMPUAN

    db.add(AuditLog(
        user_id=user.id, action="UPDATE_PROFILE", entity_type="user", entity_id=user.id,
        detail=f"User {user.username} memperbarui profil (email: {user.email})",
    ))

    await db.commit()
    await db.refresh(user)

    # Regenerate JWT token agar sesi frontend tersinkronisasi
    token_data = {"sub": str(user.id), "role": role.nama, "username": user.username, "email": user.email}
    new_access_token = create_access_token(token_data)

    return to_user_response(user, role.nama, access_token=new_access_token)



@router.post("/me/photo", response_model=UserResponse)
async def upload_user_photo(
    file: UploadFile = File(...),
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Upload dan simpan foto profil pengguna saat ini."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    contents = await file.read()
    if len(contents) > settings.MAX_UPLOAD_SIZE:
        raise HTTPException(400, "Ukuran file terlalu besar (maks 10MB)")

    profiles_dir = os.path.join(settings.UPLOAD_DIR, "profiles")
    os.makedirs(profiles_dir, exist_ok=True)

    ext = os.path.splitext(file.filename or "")[1].lower() or ".jpg"
    filename = f"user_{user_id}_{int(datetime.now().timestamp())}{ext}"
    filepath = os.path.join(profiles_dir, filename)

    with open(filepath, "wb") as f:
        f.write(contents)

    photo_url = f"/uploads/profiles/{filename}"
    user.foto_profil = photo_url

    db.add(AuditLog(
        user_id=user.id, action="UPDATE_FOTO_PROFIL", entity_type="user", entity_id=user.id,
        detail=f"User {user.username} mengunggah foto profil ({filename})",
    ))
    await db.commit()
    await db.refresh(user)

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    return to_user_response(user, role.nama)


@router.get("/{user_id}/face-status")
async def get_user_face_status(
    user_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Mendapatkan status biometrik wajah pengguna (Santri atau Guru)."""
    curr_sub = int(payload["sub"])
    curr_role = payload.get("role", "").lower()
    if curr_role not in ["admin", "guru"] and curr_sub != user_id:
        raise HTTPException(403, "Akses ditolak: Anda hanya dapat melihat data biometrik akun Anda sendiri.")

    santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
    if not santri:
        santri = (await db.execute(select(Santri).where(Santri.id == user_id))).scalar_one_or_none()

    if santri:
        emb_res = await db.execute(
            select(FaceEmbedding).where(FaceEmbedding.santri_id == santri.id, FaceEmbedding.is_active == True)
        )
        embeddings = emb_res.scalars().all()
        return {
            "user_id": user_id,
            "santri_id": santri.id,
            "nama": santri.nama_lengkap,
            "face_registered": santri.face_registered,
            "foto": santri.foto,
            "total_samples": len(embeddings),
        }

    user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
    return {
        "user_id": user_id,
        "santri_id": None,
        "nama": user.nama_lengkap if user else "",
        "face_registered": bool(user and user.foto_profil),
        "foto": user.foto_profil if user else None,
        "total_samples": 1 if (user and user.foto_profil) else 0,
    }


@router.put("/{user_id}/face", response_model=BaseResponse)
@router.patch("/{user_id}/face", response_model=BaseResponse)
@router.post("/{user_id}/face", response_model=BaseResponse)
async def update_user_face(
    user_id: int,
    file: UploadFile = File(...),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Memperbarui / retake data wajah pengguna.
    Menimpa (overwrite) embedding ArcFace dan foto lama di PostgreSQL.
    """
    curr_sub = int(payload["sub"])
    curr_role = payload.get("role", "").lower()
    if curr_role not in ["admin", "guru"] and curr_sub != user_id:
        raise HTTPException(403, "Akses ditolak: Anda hanya dapat memperbarui data wajah milik sendiri.")

    user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
    if not santri:
        santri = (await db.execute(select(Santri).where(Santri.id == user_id))).scalar_one_or_none()

    contents = await file.read()
    if len(contents) > settings.MAX_UPLOAD_SIZE:
        raise HTTPException(400, "Ukuran file terlalu besar (maks 10MB)")

    if santri:
        face_dir = os.path.join(settings.UPLOAD_DIR, "faces", str(santri.id))
        os.makedirs(face_dir, exist_ok=True)

        existing = (await db.execute(select(FaceEmbedding).where(FaceEmbedding.santri_id == santri.id))).scalars().all()
        for old in existing:
            if old.foto_path:
                fp = os.path.join(face_dir, os.path.basename(old.foto_path))
                if os.path.exists(fp):
                    try:
                        os.remove(fp)
                    except Exception:
                        pass

        await db.execute(delete(FaceEmbedding).where(FaceEmbedding.santri_id == santri.id))
        await db.flush()

        ts = int(datetime.now().timestamp())
        fname = f"face_0_{ts}.jpg"
        fpath = os.path.join(face_dir, fname)
        rel_foto = f"/uploads/faces/{santri.id}/{fname}"
        with open(fpath, "wb") as f:
            f.write(contents)

        embedding_bytes, quality_score = await extract_arcface_embedding_via_cv_lab(
            contents,
            filename=fname,
            content_type=file.content_type,
        )
        if quality_score is None:
            quality_score = 0.95

        if embedding_bytes is not None:
            fe = FaceEmbedding(
                santri_id=santri.id,
                embedding=embedding_bytes,
                foto_path=rel_foto,
                sample_index=0,
                quality_score=quality_score,
            )
            db.add(fe)

        santri.face_registered = True
        santri.foto = rel_foto
        db.add(santri)
        user.foto_profil = rel_foto
        db.add(user)

        db.add(AuditLog(
            user_id=curr_sub,
            action="face_enrollment_overwrite",
            entity_type="santri",
            entity_id=santri.id,
            detail=f"Retake wajah (overwrite) berhasil untuk {santri.nama_lengkap}",
        ))
        await db.commit()
        await db.refresh(santri)
        if embedding_bytes is not None:
            await sync_santri_embedding_to_cv_lab(
                santri.id,
                embedding_bytes,
                nama_lengkap=santri.nama_lengkap,
                nis=santri.nis,
            )
        return BaseResponse(message=f"Data biometrik wajah {santri.nama_lengkap} berhasil diperbarui (overwritten)!")
    else:
        pdir = os.path.join(settings.UPLOAD_DIR, "profiles")
        os.makedirs(pdir, exist_ok=True)
        ts = int(datetime.now().timestamp())
        fname = f"user_{user_id}_{ts}.jpg"
        fpath = os.path.join(pdir, fname)
        rel_foto = f"/uploads/profiles/{fname}"
        with open(fpath, "wb") as f:
            f.write(contents)
        user.foto_profil = rel_foto
        db.add(user)

        guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
        if guru:
            guru.foto = rel_foto
            db.add(guru)

        await db.commit()
        return BaseResponse(message="Foto profil dan data wajah pengguna berhasil diperbarui!")


@router.get("/pending", response_model=UserListResponse)
async def list_pending_users(
    page: int = Query(1, ge=1),
    per_page: int = Query(50, ge=1, le=100),
    search: Optional[str] = Query(None),
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Get pending users queue for Admin approval."""
    return await list_users(
        page=page,
        per_page=per_page,
        role=None,
        status="pending",
        search=search,
        payload=payload,
        db=db,
    )


@router.get("/{user_id}", response_model=UserResponse)
async def get_user(
    user_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Get user by ID (Admin only)."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    return to_user_response(user, role.nama)


@router.put("/{user_id}/verify", response_model=BaseResponse)
async def verify_user(
    user_id: int,
    req: UserVerifyRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Verify (approve/reject/suspend) a user account (Admin only)."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    old_status = user.status
    new_status = UserStatus(req.status)

    if req.status == "active":
        user.status = UserStatus.ACTIVE
        user.is_approved = True
    elif req.status == "rejected":
        user.status = UserStatus.REJECTED
        user.is_approved = False
    elif req.status == "suspended":
        user.status = UserStatus.SUSPENDED
        user.is_approved = False
    else:
        user.status = new_status
        user.is_approved = (new_status == UserStatus.ACTIVE)

    # Get role to handle profile initialization if approved
    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one_or_none()
    role_name = role.nama if role else ""

    # If approved (ACTIVE) and user is guru or santri, ensure corresponding profile row exists
    if user.is_approved:
        clean_jk = user.jenis_kelamin or JenisKelamin.LAKI_LAKI
        if role_name == "guru":
            existing_guru = (await db.execute(select(Guru).where(Guru.user_id == user.id))).scalar_one_or_none()
            if not existing_guru:
                new_guru = Guru(
                    user_id=user.id,
                    nip=user.identitas_id or f"G-{user.id:04d}",
                    nama_lengkap=user.nama_lengkap,
                    jenis_kelamin=clean_jk,
                    tempat_lahir=user.tempat_lahir,
                    tanggal_lahir=user.tanggal_lahir,
                    alamat=user.alamat,
                    no_telepon=user.no_telepon,
                    is_active=True,
                )
                db.add(new_guru)
        elif role_name == "santri":
            existing_santri = (await db.execute(select(Santri).where(Santri.user_id == user.id))).scalar_one_or_none()
            if not existing_santri:
                new_santri = Santri(
                    user_id=user.id,
                    nis=user.identitas_id or f"S-{user.id:04d}",
                    nama_lengkap=user.nama_lengkap,
                    jenis_kelamin=clean_jk,
                    tempat_lahir=user.tempat_lahir,
                    tanggal_lahir=user.tanggal_lahir,
                    alamat=user.alamat,
                    is_active=True,
                    face_registered=False,
                )
                db.add(new_santri)
        elif role_name in ("wali", "wali_santri"):
            existing_wali = (await db.execute(select(Wali).where(Wali.user_id == user.id))).scalar_one_or_none()
            if not existing_wali:
                target_santri = None
                if user.identitas_id:
                    target_santri = (await db.execute(select(Santri).where(Santri.nis == user.identitas_id))).scalar_one_or_none()
                if not target_santri:
                    target_santri = (await db.execute(select(Santri).limit(1))).scalar_one_or_none()
                if target_santri:
                    new_wali = Wali(
                        user_id=user.id,
                        santri_id=target_santri.id,
                        nama_lengkap=user.nama_lengkap,
                        hubungan="Wali",
                        no_telepon=user.no_telepon,
                        alamat=user.alamat,
                    )
                    db.add(new_wali)


    # Status message for response and notification
    status_msg = "disetujui (aktif)" if req.status == "active" else ("ditolak" if req.status == "rejected" else "dinonaktifkan (suspended)")
    
    # Send in-app notification to the user
    notif = Notifikasi(
        user_id=user.id,
        tipe=NotifikasiTipe.AKUN_BARU,
        judul=f"Status Akun Anda Telah {status_msg.capitalize()}",
        pesan=f"Akun Anda telah {status_msg} oleh Administrator sistem." + (f" Catatan: {req.catatan}" if req.catatan else ""),
        data_json={"status": req.status, "catatan": req.catatan},
    )
    db.add(notif)

    # Audit log
    admin_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_id, action=f"VERIFY_USER_{req.status.upper()}",
        entity_type="user", entity_id=user.id,
        detail=f"Admin ID {admin_id} changed user {user.username} status from {old_status.value} to {req.status}",
    ))

    # Commit changes immediately to PostgreSQL
    await db.commit()
    await db.refresh(user)

    return BaseResponse(message=f"Akun {user.username} berhasil {status_msg}")


@router.post("/{user_id}/approve", response_model=BaseResponse)
@router.put("/{user_id}/approve", response_model=BaseResponse)
async def approve_user_alias(
    user_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Direct approval endpoint for Admin (POST & PUT)."""
    return await verify_user(
        user_id=user_id,
        req=UserVerifyRequest(status="active"),
        payload=payload,
        db=db,
    )


@router.post("/{user_id}/reject", response_model=BaseResponse)
@router.put("/{user_id}/reject", response_model=BaseResponse)
async def reject_user_alias(
    user_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Direct rejection endpoint for Admin (POST & PUT)."""
    return await verify_user(
        user_id=user_id,
        req=UserVerifyRequest(status="rejected"),
        payload=payload,
        db=db,
    )


@router.delete("/{user_id}", response_model=BaseResponse)
async def delete_user(
    user_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Delete a user (Admin only)."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    # Don't allow deleting self
    if int(payload["sub"]) == user_id:
        raise HTTPException(400, "Tidak dapat menghapus akun sendiri")

    username = user.username

    # 1. Nullify/clean User-level references to prevent FK violation on users.id
    await db.execute(update(AuditLog).where(AuditLog.user_id == user_id).values(user_id=None))
    await db.execute(delete(Notifikasi).where(Notifikasi.user_id == user_id))
    await db.execute(update(Perizinan).where(Perizinan.approved_by == user_id).values(approved_by=None))
    await db.execute(delete(Perizinan).where(Perizinan.user_id == user_id))
    await db.execute(update(PrestasiPoin).where(PrestasiPoin.created_by == user_id).values(created_by=None))

    # 2. Clean up linked Santri and child entities if any
    santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
    if santri:
        await db.execute(delete(FaceEmbedding).where(FaceEmbedding.santri_id == santri.id))
        await db.execute(delete(AbsensiSantri).where(AbsensiSantri.santri_id == santri.id))
        await db.execute(delete(Perizinan).where(Perizinan.santri_id == santri.id))
        await db.execute(delete(PrestasiPoin).where(PrestasiPoin.santri_id == santri.id))
        await db.execute(delete(NilaiSantri).where(NilaiSantri.santri_id == santri.id))
        await db.execute(delete(RecognitionEvent).where(RecognitionEvent.santri_id == santri.id))
        await db.execute(delete(Wali).where(Wali.santri_id == santri.id))
        await db.flush()
        await db.delete(santri)
        await db.flush()

    # 3. Clean up linked Guru if any
    guru = (await db.execute(select(Guru).where(Guru.user_id == user_id))).scalar_one_or_none()
    if guru:
        await db.execute(delete(Jadwal).where(Jadwal.guru_id == guru.id))
        await db.execute(delete(AbsensiGuru).where(AbsensiGuru.guru_id == guru.id))
        await db.execute(delete(Perizinan).where(Perizinan.guru_id == guru.id))
        await db.execute(update(NilaiSantri).where(NilaiSantri.guru_id == guru.id).values(guru_id=None))
        await db.flush()
        await db.delete(guru)
        await db.flush()

    # 4. Clean up linked Wali if any
    wali = (await db.execute(select(Wali).where(Wali.user_id == user_id))).scalar_one_or_none()
    if wali:
        await db.delete(wali)
        await db.flush()

    db.expire(user)
    await db.delete(user)
    await db.flush()

    db.add(AuditLog(
        user_id=int(payload["sub"]), action="delete_user",
        entity_type="user", entity_id=user_id,
        detail=f"Admin deleted user {username}",
    ))

    deleted_santri_id = santri.id if santri else None
    await db.commit()
    if deleted_santri_id is not None:
        await remove_santri_embedding_from_cv_lab(deleted_santri_id)
    return BaseResponse(message=f"User {username} berhasil dihapus")


class TambahAdminRequest(BaseModel):
    nama_lengkap: str
    username: str
    email: str
    password: str


@router.post("/admin", response_model=dict)
@router.post("/create-admin", response_model=dict)
async def create_admin_user(
    req: TambahAdminRequest,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Tambah akun Admin Baru oleh Admin yang sedang login."""
    u_clean = req.username.strip().lower()
    e_clean = req.email.strip().lower()

    # Cek apakah username sudah dipakai
    existing_u = (await db.execute(select(User).where(func.lower(User.username) == u_clean))).scalar_one_or_none()
    if existing_u:
        raise HTTPException(status_code=400, detail="Username sudah digunakan oleh akun lain.")

    # Cek apakah email sudah dipakai
    existing_e = (await db.execute(select(User).where(func.lower(User.email) == e_clean))).scalar_one_or_none()
    if existing_e:
        raise HTTPException(status_code=400, detail="Email sudah terdaftar dalam sistem.")

    # Cari role admin
    role_admin = (await db.execute(select(Role).where(func.lower(Role.nama) == "admin"))).scalar_one_or_none()
    if not role_admin:
        raise HTTPException(status_code=500, detail="Role admin tidak ditemukan di database.")

    new_admin = User(
        username=u_clean,
        email=e_clean,
        password_hash=hash_password(req.password),
        nama_lengkap=req.nama_lengkap.strip(),
        role_id=role_admin.id,
        status=UserStatus.ACTIVE,
        is_approved=True,
    )
    db.add(new_admin)
    await db.flush()

    admin_creator_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=admin_creator_id,
        action="CREATE_ADMIN",
        entity_type="user",
        entity_id=new_admin.id,
        detail=f"Admin ID {admin_creator_id} membuat Admin Baru: {new_admin.username} ({new_admin.email})",
    ))
    await db.commit()
    await db.refresh(new_admin)

    return {
        "success": True,
        "message": f"Admin baru {new_admin.nama_lengkap} ({new_admin.username}) berhasil ditambahkan.",
        "data": {
            "id": new_admin.id,
            "username": new_admin.username,
            "email": new_admin.email,
            "nama_lengkap": new_admin.nama_lengkap,
            "role": "admin",
            "status": "active",
            "is_approved": True,
        },
    }

