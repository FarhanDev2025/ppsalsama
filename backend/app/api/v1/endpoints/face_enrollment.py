"""
Pesantren AI System - Face Enrollment Endpoints
Register student faces for AI attendance recognition.
"""
import os
import io
import numpy as np
from datetime import datetime, timezone
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, Query, Request
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, delete
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru, allow_all
from app.core.config import settings
from app.models.models import FaceEmbedding, Santri, AuditLog, User
from app.schemas.schemas import FaceEnrollmentResponse, FaceEnrollmentStatusResponse, BaseResponse
from app.services.face_embedding_client import (
    extract_arcface_embedding_via_cv_lab,
    remove_santri_embedding_from_cv_lab,
    sync_santri_embedding_to_cv_lab,
)

router = APIRouter()


@router.get("/gallery-sync", response_model=dict)
async def export_active_gallery_for_cv_lab(
    request: Request,
    db: AsyncSession = Depends(get_db),
):
    """Localhost-only active face gallery feed from PostgreSQL for CV Lab synchronization."""
    if request.client and request.client.host not in ("127.0.0.1", "::1", "testclient"):
        raise HTTPException(status_code=403, detail="Akses sinkronisasi galeri hanya untuk localhost")

    rows = (
        await db.execute(
            select(FaceEmbedding, Santri)
            .join(Santri, FaceEmbedding.santri_id == Santri.id)
            .where(FaceEmbedding.is_active == True, Santri.is_active == True)
            .order_by(Santri.id.asc(), FaceEmbedding.id.desc())
        )
    ).all()

    items = []
    seen_santri: set[int] = set()
    for fe, s in rows:
        if s.id in seen_santri or not fe.embedding:
            continue
        arr = np.frombuffer(fe.embedding, dtype=np.float32).flatten()
        if arr.size != 512 or not np.isfinite(arr).all():
            continue
        norm = float(np.linalg.norm(arr))
        if norm <= 1e-8:
            continue
        seen_santri.add(s.id)
        items.append(
            {
                "santri_id": int(s.id),
                "nama_lengkap": s.nama_lengkap,
                "nis": s.nis,
                "embedding": (arr / norm).astype(float).tolist(),
            }
        )
    return {"count": len(items), "items": items}


@router.get("/me/status", response_model=FaceEnrollmentStatusResponse)
async def get_my_enrollment_status(
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Cek status pendaftaran wajah akun pengguna saat ini (Santri atau Guru)."""
    user_id = int(payload["sub"])
    santri = (await db.execute(select(Santri).where(Santri.user_id == user_id))).scalar_one_or_none()
    if not santri:
        # Fallback: cek kemungkinan user_id sama dengan santri.id
        santri = (await db.execute(select(Santri).where(Santri.id == user_id))).scalar_one_or_none()
    if not santri:
        user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        return FaceEnrollmentStatusResponse(
            santri_id=user_id,
            santri_nama=user.nama_lengkap if user else payload.get("username", "Pengguna"),
            face_registered=bool(user and user.foto_profil),
            total_samples=1 if (user and user.foto_profil) else 0,
            samples=[],
        )
    return await get_enrollment_status(santri_id=santri.id, payload=payload, db=db)


@router.get("/{santri_id}/status", response_model=FaceEnrollmentStatusResponse)
async def get_enrollment_status(
    santri_id: int, payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Check face enrollment status for a santri."""
    santri = (await db.execute(select(Santri).where(Santri.id == santri_id))).scalar_one_or_none()
    if not santri:
        raise HTTPException(404, "Santri tidak ditemukan")

    curr_role = payload.get("role", "").lower()
    curr_sub = int(payload["sub"])
    if curr_role not in ["admin", "guru"] and santri.user_id != curr_sub:
        raise HTTPException(403, "Akses ditolak: Anda hanya dapat melihat data biometrik akun Anda sendiri.")

    result = await db.execute(
        select(FaceEmbedding).where(FaceEmbedding.santri_id == santri_id, FaceEmbedding.is_active == True)
    )
    embeddings = result.scalars().all()

    # Self-healing sync: pastikan status face_registered selalu sinkron dengan sampel aktif
    if len(embeddings) > 0 and not santri.face_registered:
        santri.face_registered = True
        db.add(santri)
        await db.commit()
        await db.refresh(santri)
    elif len(embeddings) == 0 and santri.face_registered:
        santri.face_registered = False
        db.add(santri)
        await db.commit()
        await db.refresh(santri)

    return FaceEnrollmentStatusResponse(
        santri_id=santri.id,
        santri_nama=santri.nama_lengkap,
        face_registered=santri.face_registered,
        total_samples=len(embeddings),
        samples=[FaceEnrollmentResponse.model_validate(e) for e in embeddings],
    )


@router.post("/{santri_id}/upload", response_model=FaceEnrollmentResponse, status_code=201)
@router.put("/{santri_id}/upload", response_model=FaceEnrollmentResponse)
@router.put("/{santri_id}", response_model=FaceEnrollmentResponse)
@router.patch("/{santri_id}", response_model=FaceEnrollmentResponse)
async def upload_face(
    santri_id: int,
    file: UploadFile = File(...),
    overwrite: bool = Query(True, description="Paksa overwrite seluruh vektor wajah lama milik santri"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Upload face photo and generate embedding for a santri. Supports overwrite/re-registration/retake."""
    # Validate santri
    santri = (await db.execute(select(Santri).where(Santri.id == santri_id))).scalar_one_or_none()
    if not santri:
        raise HTTPException(404, "Santri tidak ditemukan")

    curr_role = payload.get("role", "").lower()
    curr_sub = int(payload["sub"])
    if curr_role not in ["admin", "guru"] and santri.user_id != curr_sub:
        raise HTTPException(403, "Akses ditolak: Anda hanya dapat memperbarui data biometrik akun Anda sendiri.")

    # Validate file type
    if file.content_type not in settings.ALLOWED_IMAGE_TYPES:
        raise HTTPException(400, "Tipe file tidak didukung. Gunakan JPEG atau PNG.")

    # Read file
    contents = await file.read()
    if len(contents) > settings.MAX_UPLOAD_SIZE:
        raise HTTPException(400, "Ukuran file terlalu besar (maks 10MB)")

    # Target directory for photos
    face_dir = os.path.join(settings.UPLOAD_DIR, "faces", str(santri_id))
    os.makedirs(face_dir, exist_ok=True)

    # Count existing samples and enforce STRICT 1 Santri = 1 Foto/Vektor
    existing = (await db.execute(
        select(FaceEmbedding).where(FaceEmbedding.santri_id == santri_id)
    )).scalars().all()

    # ATURAN KETAT: 1 SISWA = 1 DATA WAJAH
    # Saat proses pendaftaran wajah (baik baru maupun ulang) dieksekusi,
    # backend WAJIB menghapus record lama santri tersebut di tabel face_embedding
    # beserta seluruh file gambar wajah lama miliknya SEBELUM menyimpan embedding yang baru.
    if existing:
        logger.info(f"Mengosongkan biometrik lama santri ID {santri_id} ({santri.nama_lengkap}) - Menjaga rasio ketat 1 Santri = 1 Foto/Vektor")
        for old_sample in existing:
            if old_sample.foto_path:
                old_file = os.path.join(face_dir, os.path.basename(old_sample.foto_path))
                if os.path.exists(old_file):
                    try:
                        os.remove(old_file)
                    except Exception as e:
                        logger.warning(f"Gagal menghapus file foto lama {old_file}: {e}")

    # Eksekusi pembersihan mutlak tabel face_embedding untuk santri ini
    await db.execute(delete(FaceEmbedding).where(FaceEmbedding.santri_id == santri_id))
    await db.flush()

    # Selalu simpan dengan sample_index = 0 untuk rasio tunggal 1 Santri = 1 Foto
    sample_index = 0

    timestamp_suffix = int(datetime.now(timezone.utc).timestamp())
    filename = f"face_0_{timestamp_suffix}.jpg"
    filepath = os.path.join(face_dir, filename)
    rel_foto_url = f"/uploads/faces/{santri_id}/{filename}"

    with open(filepath, "wb") as f:
        f.write(contents)

    # Generate ArcFace 512-d embedding using consolidated CV Lab (port 8765, CPU 2t FP32)
    embedding_bytes, quality_score = await extract_arcface_embedding_via_cv_lab(
        contents,
        filename=filename,
        content_type=file.content_type,
    )

    # Tolak mutlak jika ekstraksi ArcFace 512-d gagal (Anti-Vektor Palsu / Incompatible)
    if embedding_bytes is None:
        raise HTTPException(
            status_code=422,
            detail="Gagal mengekstrak fitur biometrik ArcFace 512-d dari foto yang diunggah. "
                   "Pastikan wajah santri menghadap lurus ke kamera, pencahayaan cukup, "
                   "dan layanan CV Lab (port 8765) atau model ArcFace lokal tersedia.",
        )

    # INSERT untuk sampel wajah yang baru
    face_embedding = FaceEmbedding(
        santri_id=santri_id,
        embedding=embedding_bytes,
        foto_path=rel_foto_url,
        sample_index=sample_index,
        quality_score=quality_score,
    )
    db.add(face_embedding)

    # Update santri face_registered status and sync foto
    santri.face_registered = True
    if not santri.foto or sample_index == 0:
        santri.foto = rel_foto_url
    db.add(santri)

    # Sinkronisasi ke akun User terkait jika ada
    if santri.user_id:
        user_match = (await db.execute(select(User).where(User.id == santri.user_id))).scalar_one_or_none()
        if user_match:
            user_match.foto_profil = rel_foto_url
            db.add(user_match)

    await db.flush()

    db.add(AuditLog(
        user_id=int(payload["sub"]), action="face_enrollment_overwrite" if existing else "face_enrollment",
        entity_type="face_embedding", entity_id=face_embedding.id,
        detail=f"{'Re-enrolled (overwritten)' if existing else 'Enrolled'} single face photo for santri {santri.nama_lengkap}",
    ))

    # Commit secara eksplisit agar perubahan nilai face_registered permanen di PostgreSQL
    await db.commit()
    await db.refresh(santri)
    await db.refresh(face_embedding)

    await sync_santri_embedding_to_cv_lab(
        santri.id,
        embedding_bytes,
        nama_lengkap=santri.nama_lengkap,
        nis=santri.nis,
    )

    logger.info(f"Face enrolled and committed for santri {santri.nama_lengkap} (id={santri_id}, face_registered={santri.face_registered}, sample_index={sample_index})")

    return FaceEnrollmentResponse.model_validate(face_embedding)


@router.delete("/{santri_id}", response_model=BaseResponse)
@router.delete("/{santri_id}/reset", response_model=BaseResponse)
async def delete_face_enrollment(
    santri_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Hapus seluruh data biometrik wajah santri (foto & vektor biometrik)."""
    santri = (await db.execute(select(Santri).where(Santri.id == santri_id))).scalar_one_or_none()
    if not santri:
        raise HTTPException(404, "Santri tidak ditemukan")

    curr_role = payload.get("role", "").lower()
    curr_sub = int(payload["sub"])
    if curr_role not in ["admin", "guru"] and santri.user_id != curr_sub:
        raise HTTPException(403, "Akses ditolak: Anda hanya dapat menghapus data biometrik akun Anda sendiri.")

    existing = (await db.execute(
        select(FaceEmbedding).where(FaceEmbedding.santri_id == santri_id)
    )).scalars().all()

    face_dir = os.path.join(settings.UPLOAD_DIR, "faces", str(santri_id))
    for old_sample in existing:
        if old_sample.foto_path:
            old_file = os.path.join(face_dir, os.path.basename(old_sample.foto_path))
            if os.path.exists(old_file):
                try:
                    os.remove(old_file)
                except Exception as e:
                    logger.warning(f"Gagal menghapus file {old_file}: {e}")

    # Bersihkan file lain jika tersisa di folder santri
    if os.path.exists(face_dir):
        try:
            for f in os.listdir(face_dir):
                fp = os.path.join(face_dir, f)
                if os.path.isfile(fp):
                    os.remove(fp)
            os.rmdir(face_dir)
        except Exception as e:
            logger.warning(f"Gagal membersihkan direktori {face_dir}: {e}")

    # Hapus seluruh record vektor di database
    await db.execute(delete(FaceEmbedding).where(FaceEmbedding.santri_id == santri_id))

    # Reset status registrasi wajah santri
    santri.face_registered = False
    santri.foto = None
    db.add(santri)

    db.add(AuditLog(
        user_id=int(payload["sub"]),
        action="face_enrollment_delete",
        entity_type="santri",
        entity_id=santri.id,
        detail=f"Menghapus data biometrik wajah santri {santri.nama_lengkap} (ID: {santri.id})",
    ))

    await db.commit()
    await db.refresh(santri)
    await remove_santri_embedding_from_cv_lab(santri_id)

    logger.info(f"Biometrik wajah untuk santri {santri.nama_lengkap} (ID: {santri.id}) berhasil dihapus dari database & storage.")
    return BaseResponse(message="Data biometrik wajah santri berhasil dihapus")


@router.delete("/{santri_id}/samples/{sample_id}", response_model=BaseResponse)
async def delete_face_sample(
    santri_id: int, sample_id: int,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """Delete a face sample."""
    result = await db.execute(
        select(FaceEmbedding).where(
            FaceEmbedding.id == sample_id,
            FaceEmbedding.santri_id == santri_id,
        )
    )
    embedding = result.scalar_one_or_none()
    if not embedding:
        raise HTTPException(404, "Sample tidak ditemukan")

    # Delete file
    if embedding.foto_path and os.path.exists(embedding.foto_path):
        os.remove(embedding.foto_path)

    await db.delete(embedding)

    # Check remaining
    remaining = (await db.execute(
        select(FaceEmbedding).where(FaceEmbedding.santri_id == santri_id, FaceEmbedding.is_active == True)
    )).scalars().all()

    if not remaining:
        santri = (await db.execute(select(Santri).where(Santri.id == santri_id))).scalar_one_or_none()
        if santri:
            santri.face_registered = False
            db.add(santri)

    await db.commit()
    if not remaining:
        await remove_santri_embedding_from_cv_lab(santri_id)

    return BaseResponse(message="Sample wajah berhasil dihapus")
