"""
Pesantren AI System - Authentication Endpoints
Register, Login, Logout, Refresh Token, OTP, Reset Password.
"""
import os
import random
import secrets
import string
import re
from datetime import datetime, timezone, timedelta
from fastapi import APIRouter, Depends, HTTPException, status, UploadFile, File, Request
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, or_, func
from loguru import logger

from app.core.database import get_db
from app.core.security import (
    hash_password, verify_password,
    create_access_token, create_refresh_token,
    decode_token, get_current_user_id,
)
from app.core.config import settings
from app.models.models import (
    User, Role, UserStatus, Notifikasi, NotifikasiTipe, AuditLog,
    Santri, Guru, Wali, JenisKelamin,
)
from app.schemas.schemas import (
    RegisterRequest, LoginRequest, TokenResponse, UserResponse,
    RefreshTokenRequest, ChangePasswordRequest, ResetPasswordRequest,
    VerifyOTPRequest, VerifyOTPOnlyRequest, UserUpdateRequest, BaseResponse,
)
from app.services.email_service import (
    SmtpConfigurationError,
    SmtpDeliveryError,
    send_otp_email,
)

router = APIRouter()

# In-memory tracking untuk batas percobaan salah OTP (5x) & fallback cooldown
_OTP_FAILED_ATTEMPTS: dict[int, int] = {}
_OTP_LAST_SENT_AT: dict[int, datetime] = {}


def generate_otp(length: int = 6) -> str:
    """Generate cryptographically secure numeric OTP using secrets.randbelow."""
    return "".join(str(secrets.randbelow(10)) for _ in range(length))


async def _find_user_for_otp(identifier: str, db: AsyncSession) -> User | None:
    clean_email = (identifier or "").strip().lower()
    if not clean_email:
        return None

    result = await db.execute(
        select(User).where(
            or_(
                func.lower(User.email) == clean_email,
                func.lower(User.username) == clean_email,
            )
        )
    )
    user = result.scalar_one_or_none()

    if not user:
        santri_obj = (
            await db.execute(select(Santri).where(func.lower(Santri.nis) == clean_email))
        ).scalar_one_or_none()
        if santri_obj and santri_obj.user_id:
            user = (await db.execute(select(User).where(User.id == santri_obj.user_id))).scalar_one_or_none()

    if not user:
        guru_obj = (
            await db.execute(
                select(Guru).where(or_(func.lower(Guru.nip) == clean_email, Guru.no_telepon == clean_email))
            )
        ).scalar_one_or_none()
        if guru_obj and guru_obj.user_id:
            user = (await db.execute(select(User).where(User.id == guru_obj.user_id))).scalar_one_or_none()

    if not user:
        wali_obj = (
            await db.execute(select(Wali).where(Wali.no_telepon == clean_email))
        ).scalar_one_or_none()
        if wali_obj and wali_obj.user_id:
            user = (await db.execute(select(User).where(User.id == wali_obj.user_id))).scalar_one_or_none()

    return user


async def _verify_user_otp(user: User, otp_input: str, db: AsyncSession) -> None:
    """Validate OTP existence, expiration, and failed attempt limit."""
    if not user.otp_code or not user.otp_expires_at:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Tidak ada kode OTP aktif. Silakan minta kode OTP terlebih dahulu.",
        )

    now = datetime.now()
    if user.otp_expires_at < now:
        user.otp_code = None
        user.otp_expires_at = None
        _OTP_FAILED_ATTEMPTS.pop(user.id, None)
        await db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Kode OTP sudah kedaluwarsa (lebih dari {settings.OTP_EXPIRE_MINUTES} menit). Silakan minta kode baru.",
        )

    clean_otp = (otp_input or "").strip()
    if not clean_otp or not secrets.compare_digest(user.otp_code.strip(), clean_otp):
        attempts = _OTP_FAILED_ATTEMPTS.get(user.id, 0) + 1
        _OTP_FAILED_ATTEMPTS[user.id] = attempts
        max_attempts = settings.OTP_MAX_FAILED_ATTEMPTS
        if attempts >= max_attempts:
            user.otp_code = None
            user.otp_expires_at = None
            _OTP_FAILED_ATTEMPTS.pop(user.id, None)
            await db.commit()
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Terlalu banyak percobaan kode OTP salah. Kode OTP telah dibatalkan, silakan minta kode baru.",
            )
        remaining_attempts = max_attempts - attempts
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Kode OTP salah (sisa percobaan: {remaining_attempts}). Harap periksa kembali email Gmail Anda.",
        )


@router.post("/register", response_model=BaseResponse, status_code=201)
async def register(req: RegisterRequest, db: AsyncSession = Depends(get_db)):
    """
    Pendaftaran akun baru (Guru, Wali Santri, Santri) dengan persetujuan Admin Pondok.
    Tanpa pengiriman OTP pada tahap registrasi ini. Akun disimpan dengan is_approved = False (status: pending).
    """
    # Check email uniqueness
    existing_email = await db.execute(select(User).where(func.lower(User.email) == req.email.strip().lower()))
    if existing_email.scalar_one_or_none():
        raise HTTPException(400, "Alamat email sudah terdaftar. Silakan gunakan email lain atau gunakan fitur Lupa Password.")

    # Auto-generate or sanitize username
    if req.username and req.username.strip():
        username_candidate = req.username.strip().lower()
    else:
        # Generate clean username from email or nama_lengkap
        raw_prefix = req.email.split("@")[0].lower()
        clean_prefix = re.sub(r'[^a-zA-Z0-9_]', '', raw_prefix)
        username_candidate = clean_prefix or f"user_{random.randint(1000, 9999)}"

    # Ensure username is unique
    existing_user = await db.execute(select(User).where(User.username == username_candidate))
    if existing_user.scalar_one_or_none():
        username_candidate = f"{username_candidate}_{random.randint(100, 999)}"

    # Get role with alias mapping (e.g. wali -> wali_santri)
    role_search = [req.role]
    if req.role in ("wali", "wali_santri"):
        role_search = ["wali_santri", "wali"]
    role_result = await db.execute(select(Role).where(func.lower(Role.nama).in_([r.lower() for r in role_search])))
    role = role_result.scalars().first()
    if not role:
        raise HTTPException(400, f"Role '{req.role}' tidak ditemukan dalam sistem")

    # Validasi logika identitas_id dinamis & anak_nis:
    # Santri wajib NIS, Guru wajib NIP/ID Guru, Wali Santri identitas_id null/menyimpan anak_nis
    clean_role = req.role.lower().strip()
    clean_identitas = req.identitas_id.strip() if (req.identitas_id and req.identitas_id.strip()) else None
    clean_anak_nis = req.anak_nis.strip() if (req.anak_nis and req.anak_nis.strip()) else None

    if clean_role in ("santri", "guru"):
        if not clean_identitas:
            field_name = "NIS (Nomor Induk Santri)" if clean_role == "santri" else "NIP / ID Guru"
            raise HTTPException(400, f"{field_name} wajib diisi untuk pendaftaran peran {clean_role.capitalize()}.")
    elif clean_role in ("wali", "wali_santri"):
        # Wali santri tidak punya NIP/NIS sendiri; simpan anak_nis sebagai identitas relasi santri
        clean_identitas = clean_anak_nis

    # Parse jenis_kelamin if provided
    parsed_jk = None
    if req.jenis_kelamin:
        clean_jk = req.jenis_kelamin.strip().lower()
        if "laki" in clean_jk:
            parsed_jk = JenisKelamin.LAKI_LAKI
        elif "perempuan" in clean_jk or "wanita" in clean_jk:
            parsed_jk = JenisKelamin.PEREMPUAN

    # Create user with is_approved = False and status = PENDING (Tanpa OTP di registrasi)
    user = User(
        username=username_candidate,
        email=req.email.strip().lower(),
        password_hash=hash_password(req.password),
        nama_lengkap=req.nama_lengkap.strip(),
        no_telepon=req.no_telepon.strip(),
        nomor_hp_wali=req.nomor_hp_wali.strip() if (clean_role == "santri" and req.nomor_hp_wali) else None,
        tanggal_lahir=req.tanggal_lahir,
        tempat_lahir=req.tempat_lahir.strip() if req.tempat_lahir else None,
        alamat=req.alamat.strip() if req.alamat else None,
        jenis_kelamin=parsed_jk,
        identitas_id=clean_identitas,
        role_id=role.id,
        status=UserStatus.PENDING,
        is_approved=False,
    )
    db.add(user)
    await db.flush()


    # Create notification for all active admins
    admin_result = await db.execute(
        select(User).join(Role).where(Role.nama == "admin", User.status == UserStatus.ACTIVE)
    )
    admins = admin_result.scalars().all()
    notif_desc = f"{req.nama_lengkap} telah mendaftar sebagai {role.nama}"
    if clean_role in ("wali", "wali_santri") and clean_anak_nis:
        notif_desc += f" (NIS Anak Santri: {clean_anak_nis})"

    for admin in admins:
        notif = Notifikasi(
            user_id=admin.id,
            tipe=NotifikasiTipe.AKUN_BARU,
            judul="Pendaftaran Akun Baru (Menunggu Persetujuan)",
            pesan=f"{notif_desc}. Silakan lakukan verifikasi pada menu Persetujuan Akun.",
            data_json={
                "user_id": user.id,
                "role": role.nama,
                "username": user.username,
                "anak_nis": clean_anak_nis,
                "identitas_id": clean_identitas,
            },
        )
        db.add(notif)

    # Audit log
    db.add(AuditLog(
        user_id=user.id, action="REGISTER", entity_type="user", entity_id=user.id,
        detail=f"User {user.username} ({user.email}) registered as {role.nama} (is_approved: False)" + (f" anak_nis: {clean_anak_nis}" if clean_anak_nis else ""),
    ))

    logger.info(f"New registration: {user.username} ({user.email}) as {role.nama} (is_approved: False)")
    return BaseResponse(message="Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.")


@router.post("/login", response_model=TokenResponse)
@router.post("/token", response_model=TokenResponse)
async def login(
    request: Request,
    db: AsyncSession = Depends(get_db),
):
    """
    Login otentikasi multi-parameter:
    - Mendukung format JSON dan Form-Url-Encoded (OAuth2PasswordRequestForm compatibility)
    - Pemisahan spesifik error: 'Username atau Email tidak ditemukan / salah' vs 'Kata sandi salah'
    - Pencarian fleksibel menggunakan OR: Email, Username, ID, NIS, NIP
    - Admin bebas login di semua tampilan/role selector
    """
    # 1. Parse body baik dari JSON, Form URL-Encoded, maupun Multipart
    content_type = request.headers.get("content-type", "").lower()
    body_data = {}
    if "application/json" in content_type:
        try:
            body_data = await request.json()
        except Exception:
            body_data = {}
    elif "application/x-www-form-urlencoded" in content_type or "multipart/form-data" in content_type:
        try:
            form = await request.form()
            body_data = dict(form)
        except Exception:
            body_data = {}
    else:
        try:
            body_data = await request.json()
        except Exception:
            try:
                form = await request.form()
                body_data = dict(form)
            except Exception:
                body_data = {}

    try:
        req = LoginRequest.model_validate(body_data)
    except Exception:
        raw_u = str(body_data.get("username") or body_data.get("email") or body_data.get("identifier") or "").strip()
        raw_p = str(body_data.get("password") or "").strip()
        raw_r = body_data.get("role")
        if not raw_u:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Username atau Email tidak ditemukan / salah",
            )
        if not raw_p:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Kata sandi salah",
            )
        req = LoginRequest(
            username=raw_u,
            login_identifier=raw_u,
            password=raw_p,
            role=str(raw_r) if raw_r else None,
        )

    raw_ident = (
        req.login_identifier
        or req.username
        or req.email
        or req.identifier
        or req.username_or_email
        or req.phone
        or req.no_telepon
        or ""
    ).strip()

    candidates = set()
    for val in (raw_ident, req.login_identifier, req.username, req.email, req.identifier, req.username_or_email, req.phone, req.no_telepon):
        if val and str(val).strip():
            candidates.add(str(val).strip())

    if not candidates:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Username atau Email tidak ditemukan / salah",
        )

    target_role = req.role.strip().lower() if req.role else None

    # 2. TAHAP A & B: Cari user berdasarkan input username / email / id / NIS / NIP
    conditions = []
    for c in candidates:
        c_clean = c.strip()
        c_lower = c_clean.lower()
        conditions.append(func.lower(func.trim(User.email)) == c_lower)
        conditions.append(func.lower(func.trim(User.username)) == c_lower)
        conditions.append(func.lower(func.trim(User.identitas_id)) == c_lower)
        conditions.append(func.lower(func.trim(User.no_telepon)) == c_lower)
        conditions.append(func.lower(func.trim(Santri.nis)) == c_lower)
        conditions.append(func.lower(func.trim(Guru.nip)) == c_lower)
        if c_clean.isdigit() and len(c_clean) < 10:
            conditions.append(User.id == int(c_clean))

    stmt = (
        select(User)
        .outerjoin(Santri, Santri.user_id == User.id)
        .outerjoin(Guru, Guru.user_id == User.id)
        .where(or_(*conditions))
    )
    res = await db.execute(stmt)
    user = res.scalars().first()

    # JIKA USER TIDAK DITEMUKAN (None)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Username atau Email tidak ditemukan / salah",
        )

    # 3. TAHAP C & D: Verifikasi Password Menggunakan Bcrypt
    if not verify_password(req.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Kata sandi salah",
        )

    # Get role
    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    user_role = role.nama.lower()
    is_admin = user_role == "admin"

    # Role matching: izinkan login dan gunakan peran aktual pengguna
    if target_role:
        logger.info(f"[Auth Login] Target role: '{target_role}', User actual role: '{role.nama}'")

    # Status checking
    status_str = user.status.value if hasattr(user.status, "value") else str(user.status)
    is_active_status = status_str.lower() in ("active", "userstatus.active")

    # Pengguna baru pending persetujuan / ditolak
    if not is_admin:
        if status_str.lower() in ("rejected", "userstatus.rejected"):
            raise HTTPException(
                status_code=403,
                detail="Pendaftaran akun Anda ditolak oleh Admin Pondok. Silakan hubungi pengurus pesantren.",
            )
        if status_str.lower() in ("suspended", "userstatus.suspended"):
            raise HTTPException(
                status_code=403,
                detail="Akun Anda sedang dinonaktifkan. Silakan hubungi admin pesantren.",
            )
        if not is_active_status and (not user.is_approved or status_str.lower() in ("pending", "userstatus.pending")):
            raise HTTPException(
                status_code=403,
                detail="Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.",
            )

    # Create tokens
    token_data = {"sub": str(user.id), "role": role.nama, "username": user.username}
    access_token = create_access_token(token_data)
    refresh_token = create_refresh_token(token_data)

    # Update last login & commit
    user.last_login = datetime.now()
    db.add(AuditLog(
        user_id=user.id, action="LOGIN", entity_type="user", entity_id=user.id,
        detail=f"User {user.username} (role: {role.nama}) logged in successfully",
    ))
    try:
        await db.commit()
    except Exception as e:
        logger.warning(f"Failed to commit login timestamp/audit log: {e}")

    is_approved_val = True if (is_admin or is_active_status) else bool(getattr(user, "is_approved", False))
    jk_val = user.jenis_kelamin.value if (user.jenis_kelamin and hasattr(user.jenis_kelamin, "value")) else (str(user.jenis_kelamin) if user.jenis_kelamin else None)

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        token_type="bearer",
        expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
        user=UserResponse(
            id=user.id,
            username=user.username,
            email=user.email,
            nama_lengkap=user.nama_lengkap,
            no_telepon=user.no_telepon,
            nomor_hp_wali=getattr(user, "nomor_hp_wali", None),
            tanggal_lahir=getattr(user, "tanggal_lahir", None),
            tempat_lahir=getattr(user, "tempat_lahir", None),
            alamat=getattr(user, "alamat", None),
            jenis_kelamin=jk_val,
            identitas_id=getattr(user, "identitas_id", None),
            is_approved=is_approved_val,
            role_id=user.role_id,
            role_nama=role.nama,
            role=role.nama,
            status=status_str,
            foto_profil=getattr(user, "foto_profil", None),
            last_login=user.last_login,
            created_at=user.created_at,
        ),
    )


@router.post("/refresh", response_model=dict)
async def refresh_token(req: RefreshTokenRequest, db: AsyncSession = Depends(get_db)):
    """Refresh access token with refresh token rotation."""
    payload = decode_token(req.refresh_token)
    if payload.get("type") != "refresh":
        raise HTTPException(401, "Token bukan refresh token yang valid")

    user_id = int(payload["sub"])
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(401, "Pengguna tidak ditemukan")
    if user.status != UserStatus.ACTIVE:
        raise HTTPException(403, f"Akun tidak aktif (status: {user.status.value})")

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    token_data = {"sub": str(user.id), "role": role.nama, "username": user.username}
    new_access = create_access_token(token_data)
    new_refresh = create_refresh_token(token_data)

    return {
        "access_token": new_access,
        "refresh_token": new_refresh,
        "token_type": "bearer",
        "expires_in": settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
    }


@router.post("/change-password", response_model=BaseResponse)
async def change_password(
    req: ChangePasswordRequest,
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Change password for current user."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    if not verify_password(req.old_password, user.password_hash):
        raise HTTPException(400, "Password lama salah")

    user.password_hash = hash_password(req.new_password)

    db.add(AuditLog(
        user_id=user.id, action="change_password", entity_type="user", entity_id=user.id,
    ))

    return BaseResponse(message="Password berhasil diubah")


@router.post("/forgot-password", response_model=BaseResponse)
@router.post("/reset-password", response_model=BaseResponse)
async def forgot_password(req: ResetPasswordRequest, db: AsyncSession = Depends(get_db)):
    """
    Kirim kode OTP 6-digit verifikasi lupa password melalui Gmail SMTP.
    Menerapkan batas cooldown kirim ulang 60 detik dan mengembalikan 503 bila SMTP belum dikonfigurasi/gagal.
    """
    user = await _find_user_for_otp(req.email, db)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Email tidak terdaftar",
        )

    target_email = (user.email or "").strip()
    if "@" not in target_email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Akun ini belum memiliki alamat Gmail/email yang valid untuk menerima OTP.",
        )

    now = datetime.now()
    cooldown_sec = settings.OTP_RESEND_COOLDOWN_SECONDS
    if user.otp_code and user.otp_expires_at:
        issued_at = user.otp_expires_at - timedelta(minutes=settings.OTP_EXPIRE_MINUTES)
        last_sent = _OTP_LAST_SENT_AT.get(user.id) or issued_at
        elapsed = (now - last_sent).total_seconds()
        if 0 <= elapsed < cooldown_sec:
            remaining = max(1, int(cooldown_sec - elapsed))
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=f"Mohon tunggu {remaining} detik sebelum meminta kirim ulang kode OTP.",
            )

    otp = generate_otp(settings.OTP_LENGTH)

    try:
        await send_otp_email(target_email, otp, expired_minutes=settings.OTP_EXPIRE_MINUTES)
    except (SmtpConfigurationError, SmtpDeliveryError) as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc

    user.otp_code = otp
    user.otp_expires_at = now + timedelta(minutes=settings.OTP_EXPIRE_MINUTES)
    _OTP_FAILED_ATTEMPTS[user.id] = 0
    _OTP_LAST_SENT_AT[user.id] = now

    db.add(AuditLog(
        user_id=user.id,
        action="FORGOT_PASSWORD_OTP_SENT",
        entity_type="user",
        entity_id=user.id,
        detail=f"Kode OTP reset kata sandi dikirim ke {target_email}",
    ))
    await db.commit()

    return BaseResponse(
        message=f"Kode OTP 6 digit telah dikirim ke {target_email}. Silakan periksa kotak masuk atau folder spam (berlaku {settings.OTP_EXPIRE_MINUTES} menit)."
    )


@router.post("/verify-otp-step", response_model=BaseResponse)
async def verify_otp_step(req: VerifyOTPOnlyRequest, db: AsyncSession = Depends(get_db)):
    """
    Verifikasi kode OTP saja (tahap intermediate sebelum menampilkan form password baru).
    """
    user = await _find_user_for_otp(req.email, db)
    if not user:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Email tidak terdaftar.")

    await _verify_user_otp(user, req.otp, db)
    return BaseResponse(message="Kode OTP valid! Silakan masukkan kata sandi baru Anda.")


@router.post("/verify-otp", response_model=BaseResponse)
@router.post("/confirm-reset-password", response_model=BaseResponse)
async def verify_otp_and_set_password(req: VerifyOTPRequest, db: AsyncSession = Depends(get_db)):
    """
    Verifikasi kode OTP (sekali pakai) dan setel kata sandi baru.
    """
    user = await _find_user_for_otp(req.email, db)
    if not user:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Email tidak terdaftar.")

    await _verify_user_otp(user, req.otp, db)

    user.password_hash = hash_password(req.new_password)
    user.otp_code = None
    user.otp_expires_at = None
    _OTP_FAILED_ATTEMPTS.pop(user.id, None)
    _OTP_LAST_SENT_AT.pop(user.id, None)

    db.add(AuditLog(
        user_id=user.id, action="reset_password_otp", entity_type="user", entity_id=user.id,
        detail=f"User {user.email} successfully reset password via Gmail OTP",
    ))
    await db.commit()

    return BaseResponse(message="Kata sandi berhasil diperbarui! Silakan masuk menggunakan kata sandi baru Anda.")


@router.get("/me", response_model=UserResponse)
@router.get("/profile", response_model=UserResponse)
async def get_me(
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Get current user info."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    jk_str = user.jenis_kelamin.value if (user.jenis_kelamin and hasattr(user.jenis_kelamin, "value")) else (str(user.jenis_kelamin) if user.jenis_kelamin else None)
    return UserResponse(
        id=user.id,
        username=user.username,
        email=user.email,
        nama_lengkap=user.nama_lengkap,
        no_telepon=user.no_telepon,
        nomor_hp_wali=user.nomor_hp_wali,
        tanggal_lahir=user.tanggal_lahir,
        tempat_lahir=user.tempat_lahir,
        alamat=user.alamat,
        jenis_kelamin=jk_str,
        identitas_id=user.identitas_id,
        is_approved=True if (role.nama.lower() == "admin" or str(user.status).lower() in ("active", "userstatus.active")) else bool(user.is_approved),
        role_id=user.role_id,
        role_nama=role.nama,
        role=role.nama,
        status=user.status.value if hasattr(user.status, "value") else str(user.status),
        foto_profil=user.foto_profil,
        last_login=user.last_login,
        created_at=user.created_at,
    )


@router.put("/me", response_model=UserResponse)
@router.put("/profile", response_model=UserResponse)
async def update_profile(
    req: UserUpdateRequest,
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Update user profile (nama lengkap, email, no telepon, foto profil) dengan validasi email unik dan commit permanen."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    if req.nama_lengkap is not None and req.nama_lengkap.strip():
        user.nama_lengkap = req.nama_lengkap.strip()
    if req.email is not None and req.email.strip():
        new_email = req.email.strip().lower()
        if new_email != (user.email or "").strip().lower():
            dup = await db.execute(
                select(User).where(func.lower(User.email) == new_email, User.id != user_id)
            )
            if dup.scalar_one_or_none():
                raise HTTPException(400, "Email sudah digunakan oleh akun lain")
            user.email = new_email
    if req.no_telepon is not None:
        user.no_telepon = req.no_telepon.strip()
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
        detail=f"User {user.username} memperbarui data profil (email: {user.email})",
    ))
    await db.commit()
    await db.refresh(user)

    token_data = {"sub": str(user.id), "role": role.nama, "username": user.username, "email": user.email}
    new_access_token = create_access_token(token_data)

    jk_str = user.jenis_kelamin.value if (user.jenis_kelamin and hasattr(user.jenis_kelamin, "value")) else (str(user.jenis_kelamin) if user.jenis_kelamin else None)
    return UserResponse(
        id=user.id,
        username=user.username,
        email=user.email,
        nama_lengkap=user.nama_lengkap,
        no_telepon=user.no_telepon,
        nomor_hp_wali=user.nomor_hp_wali,
        tanggal_lahir=user.tanggal_lahir,
        tempat_lahir=user.tempat_lahir,
        alamat=user.alamat,
        jenis_kelamin=jk_str,
        identitas_id=user.identitas_id,
        is_approved=True if (role.nama.lower() == "admin" or str(user.status).lower() in ("active", "userstatus.active")) else bool(user.is_approved),
        role_id=user.role_id,
        role_nama=role.nama,
        role=role.nama,
        status=user.status.value if hasattr(user.status, "value") else str(user.status),
        foto_profil=user.foto_profil,
        last_login=user.last_login,
        created_at=user.created_at,
        access_token=new_access_token,
        token_type="bearer",
    )


@router.post("/change-password", response_model=BaseResponse)
async def change_password(
    req: ChangePasswordRequest,
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Ganti kata sandi pengguna saat ini."""
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(404, "User tidak ditemukan")

    if not verify_password(req.old_password, user.password_hash):
        raise HTTPException(400, "Kata sandi lama yang Anda masukkan tidak sesuai")

    user.password_hash = hash_password(req.new_password)
    db.add(AuditLog(
        user_id=user.id, action="CHANGE_PASSWORD", entity_type="user", entity_id=user.id,
        detail=f"User {user.username} mengganti kata sandi",
    ))
    await db.commit()
    return BaseResponse(message="Kata sandi berhasil diperbarui!")


@router.post("/me/photo", response_model=UserResponse)
async def upload_my_photo(
    file: UploadFile = File(...),
    user_id: int = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
):
    """Upload dan perbarui foto profil pengguna saat ini."""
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
        detail=f"User {user.username} mengunggah foto profil baru ({filename})",
    ))
    await db.commit()
    await db.refresh(user)

    role_result = await db.execute(select(Role).where(Role.id == user.role_id))
    role = role_result.scalar_one()

    return UserResponse(
        id=user.id,
        username=user.username,
        email=user.email,
        nama_lengkap=user.nama_lengkap,
        no_telepon=user.no_telepon,
        role_id=user.role_id,
        role_nama=role.nama,
        status=user.status.value,
        foto_profil=user.foto_profil,
        last_login=user.last_login,
        created_at=user.created_at,
    )
