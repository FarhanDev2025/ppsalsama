"""
Pesantren AI System - Security Utilities
Password hashing, JWT token management, and authorization helpers.
"""
from datetime import datetime, timedelta, timezone
from typing import Optional, Any
from jose import JWTError, jwt
import bcrypt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from app.core.config import settings

# Bearer token scheme
security = HTTPBearer()


def hash_password(password: str) -> str:
    """Hash a password using bcrypt."""
    pwd_bytes = password.encode("utf-8")[:72]
    salt = bcrypt.gensalt(rounds=12)
    return bcrypt.hashpw(pwd_bytes, salt).decode("utf-8")


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a password against its hash using bcrypt."""
    try:
        return bcrypt.checkpw(
            plain_password.encode("utf-8")[:72],
            hashed_password.encode("utf-8"),
        )
    except Exception:
        return False


def create_access_token(data: dict, expires_delta: Optional[timedelta] = None) -> str:
    """Create a JWT access token."""
    to_encode = data.copy()
    expire = datetime.now(timezone.utc) + (
        expires_delta or timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    )
    to_encode.update({"exp": expire, "type": "access"})
    return jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def create_refresh_token(data: dict) -> str:
    """Create a JWT refresh token."""
    to_encode = data.copy()
    expire = datetime.now(timezone.utc) + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
    to_encode.update({"exp": expire, "type": "refresh"})
    return jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def decode_token(token: str) -> dict:
    """Decode and validate a JWT token."""
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        return payload
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token tidak valid atau sudah kedaluwarsa",
            headers={"WWW-Authenticate": "Bearer"},
        )


async def get_current_user_id(
    credentials: HTTPAuthorizationCredentials = Depends(security),
) -> int:
    """Extract current user ID from JWT token."""
    payload = decode_token(credentials.credentials)
    user_id = payload.get("sub")
    if user_id is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token tidak valid",
        )
    return int(user_id)


class RoleChecker:
    """Dependency class for role-based authorization (RBAC)."""
    
    def __init__(self, allowed_roles: list[str]):
        # Normalize roles: 'wali' and 'wali_santri' are treated equivalently
        normalized = set()
        for r in allowed_roles:
            normalized.add(r)
            if r == "wali":
                normalized.add("wali_santri")
            elif r == "wali_santri":
                normalized.add("wali")
        self.allowed_roles = normalized
    
    async def __call__(
        self, credentials: HTTPAuthorizationCredentials = Depends(security)
    ) -> dict:
        payload = decode_token(credentials.credentials)
        role = payload.get("role")
        if not role or role not in self.allowed_roles:
            roles_str = ", ".join(sorted(self.allowed_roles))
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Akses ditolak: Fitur ini hanya untuk role [{roles_str}]. Role Anda saat ini: '{role}'.",
            )
        return payload


# Role checker instances for RBAC
allow_admin = RoleChecker(["admin"])
allow_guru = RoleChecker(["guru"])
allow_wali = RoleChecker(["wali", "wali_santri"])
allow_santri = RoleChecker(["santri"])
allow_admin_guru = RoleChecker(["admin", "guru"])
allow_admin_wali = RoleChecker(["admin", "wali", "wali_santri"])
allow_staff = RoleChecker(["admin", "guru"])
allow_all = RoleChecker(["admin", "guru", "wali", "wali_santri", "santri"])
