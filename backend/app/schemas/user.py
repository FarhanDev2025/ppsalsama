"""
Pesantren AI System - User Schemas
Request/Response schemas for user entity.
"""
from datetime import datetime, date
from typing import Optional, List
from pydantic import BaseModel, Field, model_validator
from app.schemas.schemas import BaseResponse, PaginatedResponse


class UserResponse(BaseModel):
    id: int
    username: str
    email: str
    nama_lengkap: str
    no_telepon: Optional[str] = None
    nomor_hp_wali: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    tempat_lahir: Optional[str] = None
    alamat: Optional[str] = None
    jenis_kelamin: Optional[str] = None
    identitas_id: Optional[str] = None
    is_approved: bool = False
    role_id: int
    role_nama: Optional[str] = None
    role: Optional[str] = None
    status: str
    foto_profil: Optional[str] = None
    last_login: Optional[datetime] = None
    created_at: datetime
    access_token: Optional[str] = None
    token_type: Optional[str] = None

    model_config = {"from_attributes": True}

    @model_validator(mode="after")
    def populate_role_fields(self):
        if not self.role and self.role_nama:
            self.role = self.role_nama
        elif not self.role_nama and self.role:
            self.role_nama = self.role
        if hasattr(self, "jenis_kelamin") and self.jenis_kelamin is not None:
            if hasattr(self.jenis_kelamin, "value"):
                self.jenis_kelamin = self.jenis_kelamin.value
        return self


class UserUpdateRequest(BaseModel):
    nama_lengkap: Optional[str] = None
    email: Optional[str] = None
    no_telepon: Optional[str] = None
    foto_profil: Optional[str] = None
    tempat_lahir: Optional[str] = None
    tanggal_lahir: Optional[date] = None
    alamat: Optional[str] = None
    jenis_kelamin: Optional[str] = None


class UserVerifyRequest(BaseModel):
    status: str = Field(..., pattern="^(active|rejected|suspended)$")
    catatan: Optional[str] = None


class UserListResponse(BaseResponse):
    data: List[UserResponse]
    pagination: PaginatedResponse


from app.schemas.schemas import AdminUserCreateRequest
__all__ = [
    "UserResponse",
    "UserUpdateRequest",
    "UserVerifyRequest",
    "UserListResponse",
    "AdminUserCreateRequest",
]
