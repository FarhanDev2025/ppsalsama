"""
Pesantren AI System - AI Assistant Endpoints
Interactive AI Assistant with PostgreSQL query routing and strict Role-Based Access Control (RBAC):
- Admin: Akses penuh ke seluruh data sistem (statistik pondok, kehadiran seluruh santri/kelas, guru, CCTV).
- Dewan Guru: Dibatasi pada jadwal mengajar, presensi pribadi guru, serta presensi santri di kelas ampu.
- Santri: Dibatasi secara privat hanya untuk memantau data personal santri bersangkutan.
- Wali Santri: Dibatasi secara privat hanya untuk memantau data putra/putri santri yang terdaftar.
"""
from fastapi import APIRouter, Depends, HTTPException, Security, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import decode_token
from app.schemas.schemas import AIAssistantRequest, AIAssistantResponse
from app.services.ai_assistant_service import (
    SUGGESTIONS_BY_ROLE,
    handle_assistant_question,
    normalize_role_key,
    resolve_authenticated_user,
)

router = APIRouter()
security_scheme = HTTPBearer()


@router.get("/suggestions")
async def get_suggestions(
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """Retrieve quick suggested prompt chips strictly from authenticated user's DB role."""
    payload = decode_token(credentials.credentials)
    sub = payload.get("sub")
    if not sub:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token tidak valid",
        )
    _, role_key = await resolve_authenticated_user(int(sub), db)
    suggestions = SUGGESTIONS_BY_ROLE.get(role_key, [])
    return {
        "role": role_key,
        "suggestions": suggestions,
    }


@router.post("/ask", response_model=AIAssistantResponse)
async def ask_assistant(
    req: AIAssistantRequest,
    credentials: HTTPAuthorizationCredentials = Security(security_scheme),
    db: AsyncSession = Depends(get_db),
):
    """
    Ask AI Assistant with strict Role-Based Access Control (RBAC) verified against PostgreSQL:
    - Identitas & role selalu diambil dari JWT `sub` dan diverifikasi ke tabel `users` & `roles`.
    - Role dari body request (jika ada) diabaikan sepenuhnya.
    """
    payload = decode_token(credentials.credentials)
    sub = payload.get("sub")
    if not sub:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token tidak valid",
        )

    current_user, role_key = await resolve_authenticated_user(int(sub), db)
    role_key = normalize_role_key(role_key)

    result = await handle_assistant_question(
        question=req.pertanyaan or "",
        user=current_user,
        role_key=role_key,
        db=db,
    )

    suggested = SUGGESTIONS_BY_ROLE.get(role_key, [])
    return AIAssistantResponse(
        pertanyaan=req.pertanyaan or "",
        jawaban=result["jawaban"],
        data=result.get("data"),
        role=role_key,
        suggested_questions=suggested,
    )
