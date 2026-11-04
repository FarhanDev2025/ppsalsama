"""
Pesantren AI System - Auth Schemas
Request/Response schemas for authentication and registration.
"""
from datetime import date
from typing import Optional, TYPE_CHECKING
from pydantic import BaseModel, EmailStr, Field, model_validator

if TYPE_CHECKING:
    from app.schemas.user import UserResponse


class RegisterRequest(BaseModel):
    username: Optional[str] = None
    email: EmailStr
    password: str = Field(..., min_length=6, max_length=100)
    nama_lengkap: str = Field(..., min_length=2, max_length=255)
    tanggal_lahir: Optional[date] = None
    tempat_lahir: str = Field(..., min_length=1, max_length=100, description="Tempat lahir wajib diisi")
    alamat: str = Field(..., min_length=1, description="Alamat lengkap tempat tinggal wajib diisi")
    jenis_kelamin: str = Field(..., min_length=1, description="Jenis kelamin (Laki-laki / Perempuan) wajib diisi")
    role: str = Field(..., pattern="^(guru|wali|wali_santri|santri)$")
    no_telepon: str = Field(..., min_length=6, max_length=25)
    nomor_hp_wali: Optional[str] = Field(None, max_length=25)  # Nullable / Opsional
    identitas_id: Optional[str] = None  # ID / NIS / NIP (Santri=NIS, Guru=NIP, Wali Santri=None)
    anak_nis: Optional[str] = None  # NIS Anak (Santri) yang Diwakili untuk Wali Santri

    model_config = {"extra": "ignore"}

    @model_validator(mode="before")
    @classmethod
    def resolve_synonyms(cls, data):
        if isinstance(data, dict):
            if "full_name" in data and "nama_lengkap" not in data:
                data["nama_lengkap"] = data["full_name"]
            if "phone" in data and "no_telepon" not in data:
                data["no_telepon"] = data["phone"]
            if "id" in data and "identitas_id" not in data:
                data["identitas_id"] = data["id"]
            if "nis" in data and "identitas_id" not in data:
                data["identitas_id"] = data["nis"]
            if "nip" in data and "identitas_id" not in data:
                data["identitas_id"] = data["nip"]
            if "nis_anak" in data and "anak_nis" not in data:
                data["anak_nis"] = data["nis_anak"]
            if "nis_santri" in data and "anak_nis" not in data:
                data["anak_nis"] = data["nis_santri"]
            if "gender" in data and "jenis_kelamin" not in data:
                data["jenis_kelamin"] = data["gender"]
            if "address" in data and "alamat" not in data:
                data["alamat"] = data["address"]
            if "birth_place" in data and "tempat_lahir" not in data:
                data["tempat_lahir"] = data["birth_place"]
            if "pob" in data and "tempat_lahir" not in data:
                data["tempat_lahir"] = data["pob"]
            if "jenis_kelamin" in data and data["jenis_kelamin"]:
                val = str(data["jenis_kelamin"]).strip().lower()
                if "laki" in val:
                    data["jenis_kelamin"] = "laki-laki"
                elif "perempuan" in val or "wanita" in val:
                    data["jenis_kelamin"] = "perempuan"
        return data


class LoginRequest(BaseModel):
    username: Optional[str] = None
    identifier: Optional[str] = None
    login_identifier: Optional[str] = None
    email: Optional[str] = None
    phone: Optional[str] = None
    no_telepon: Optional[str] = None
    username_or_email: Optional[str] = None
    password: str
    role: Optional[str] = None

    @model_validator(mode="after")
    def resolve_and_validate_login_identifier(self):
        if not self.login_identifier:
            for val in (self.identifier, self.username, self.email, self.phone, self.no_telepon, self.username_or_email):
                if val and str(val).strip():
                    self.login_identifier = str(val).strip()
                    break
        if not self.login_identifier:
            raise ValueError("Kredensial login (Email, No HP, Username, atau ID Santri) wajib diisi.")
        return self


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int = 1800
    user: "UserResponse"


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class ChangePasswordRequest(BaseModel):
    old_password: str
    new_password: str = Field(..., min_length=8)


class ResetPasswordRequest(BaseModel):
    email: EmailStr


class VerifyOTPRequest(BaseModel):
    email: EmailStr
    otp: str = Field(..., min_length=4, max_length=10)
    new_password: str = Field(..., min_length=6)


class VerifyOTPOnlyRequest(BaseModel):
    email: EmailStr
    otp: str = Field(..., min_length=4, max_length=10)
