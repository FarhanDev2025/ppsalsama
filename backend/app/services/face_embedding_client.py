"""Shared ArcFace 512-d embedding extraction client routed through CV Lab (port 8765)."""

from __future__ import annotations

import os
from pathlib import Path
from typing import Optional, Tuple

import httpx
import numpy as np
from loguru import logger

from app.core.config import settings


def _normalize_512_vec(raw_vec) -> Optional[bytes]:
    arr = np.asarray(raw_vec, dtype=np.float32).flatten()
    if arr.size != 512 or not np.isfinite(arr).all():
        return None
    norm = float(np.linalg.norm(arr))
    if norm <= 1e-8:
        return None
    return (arr / norm).astype(np.float32).tobytes()


def _resolve_local_arcface_onnx() -> Optional[Path]:
    backend_root = Path(__file__).resolve().parents[2]
    candidates = [
        Path(os.environ["CV_ARCFACE_MODEL_PATH"]) if os.environ.get("CV_ARCFACE_MODEL_PATH") else None,
        backend_root.parent.parent.parent
        / "Pesantren_AI_Computer_Vision"
        / "models"
        / "eval_models"
        / "arcface"
        / "w600k_mbf.onnx",
        Path.home() / ".insightface" / "models" / "buffalo_s" / "w600k_mbf.onnx",
    ]
    for cand in candidates:
        if cand is not None and cand.is_file():
            return cand
    return None


async def extract_arcface_embedding_via_cv_lab(
    contents: bytes,
    *,
    filename: str = "face.jpg",
    content_type: Optional[str] = None,
) -> Tuple[Optional[bytes], Optional[float]]:
    """Extract L2-normalized 512-d ArcFace embedding via CV Lab (port 8765), no port 8001 calls."""
    cv_lab_url = (
        os.environ.get("CV_LAB_URL")
        or getattr(settings, "CV_LAB_URL", None)
        or "http://127.0.0.1:8765"
    ).rstrip("/")

    embedding_bytes: Optional[bytes] = None
    quality_score: Optional[float] = None

    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            sess_resp = await client.get(f"{cv_lab_url}/api/session")
            if sess_resp.status_code == 200:
                token = str((sess_resp.json() or {}).get("token") or "")
                headers = {"X-Lab-Token": token} if token else {}
                headers["Content-Type"] = content_type or "application/octet-stream"
                resp = await client.post(
                    f"{cv_lab_url}/api/lab/face-embedding/extract",
                    content=contents,
                    headers=headers,
                )
                if resp.status_code == 200:
                    data = resp.json()
                    embedding_bytes = _normalize_512_vec(data.get("embedding"))
                    if embedding_bytes is not None:
                        quality_score = float(data.get("quality_score", 0.95))
                        return embedding_bytes, quality_score
                else:
                    logger.warning(f"CV Lab embedding extraction returned {resp.status_code}: {resp.text}")
    except Exception as exc:
        logger.warning(f"CV Lab ({cv_lab_url}) tidak terjangkau untuk ekstraksi embedding: {exc}")

    # Offline fallback: strictly ONNX Runtime CPU 2 threads FP32 (never port 8001)
    try:
        import cv2
        import onnxruntime as ort

        onnx_path = _resolve_local_arcface_onnx()
        if onnx_path is not None:
            nparr = np.frombuffer(contents, np.uint8)
            img_cv = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
            if img_cv is not None and img_cv.size > 0:
                face_rgb = cv2.cvtColor(img_cv, cv2.COLOR_BGR2RGB)
                face_112 = cv2.resize(face_rgb, (112, 112), interpolation=cv2.INTER_LINEAR)
                face_norm = (face_112.astype(np.float32) - 127.5) / 127.5
                blob = np.transpose(face_norm, (2, 0, 1))[np.newaxis, ...]
                opts = ort.SessionOptions()
                opts.intra_op_num_threads = 2
                opts.inter_op_num_threads = 1
                session = ort.InferenceSession(
                    str(onnx_path),
                    sess_options=opts,
                    providers=["CPUExecutionProvider"],
                )
                out = session.run(None, {session.get_inputs()[0].name: blob})[0]
                embedding_bytes = _normalize_512_vec(out)
                if embedding_bytes is not None:
                    quality_score = 0.92
                    logger.info(f"In-process CPU 2t FP32 ArcFace fallback generated via {onnx_path.name} ({filename})")
    except Exception as onnx_err:
        logger.error(f"In-process ONNX ArcFace CPU fallback error: {onnx_err}")

    return embedding_bytes, quality_score


def _resolve_cv_lab_url() -> str:
    return (
        os.environ.get("CV_LAB_URL")
        or getattr(settings, "CV_LAB_URL", None)
        or "http://127.0.0.1:8765"
    ).rstrip("/")


async def sync_santri_embedding_to_cv_lab(
    santri_id: int,
    embedding_bytes: bytes,
    *,
    nama_lengkap: str = "",
    nis: str = "",
) -> bool:
    """Push newly saved PostgreSQL santri embedding to live CV Lab (port 8765) without restart."""
    if not embedding_bytes:
        return False
    arr = np.frombuffer(embedding_bytes, dtype=np.float32).flatten()
    if arr.size != 512 or not np.isfinite(arr).all():
        return False
    cv_lab_url = _resolve_cv_lab_url()
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            sess_resp = await client.get(f"{cv_lab_url}/api/session")
            if sess_resp.status_code != 200:
                return False
            token = str((sess_resp.json() or {}).get("token") or "")
            headers = {"X-Lab-Token": token} if token else {}
            resp = await client.post(
                f"{cv_lab_url}/api/lab/gallery/upsert",
                json={
                    "santri_id": int(santri_id),
                    "nama": nama_lengkap or "",
                    "nis": nis or "",
                    "embedding": arr.astype(float).tolist(),
                },
                headers=headers,
            )
            return resp.status_code == 200
    except Exception as exc:
        logger.warning(f"CV Lab gallery upsert skipped (santri_id={santri_id}): {exc}")
        return False


async def remove_santri_embedding_from_cv_lab(santri_id: int) -> bool:
    """Remove deleted/reset PostgreSQL santri embedding from live CV Lab gallery."""
    cv_lab_url = _resolve_cv_lab_url()
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            sess_resp = await client.get(f"{cv_lab_url}/api/session")
            if sess_resp.status_code != 200:
                return False
            token = str((sess_resp.json() or {}).get("token") or "")
            headers = {"X-Lab-Token": token} if token else {}
            resp = await client.post(
                f"{cv_lab_url}/api/lab/gallery/remove",
                json={"santri_id": int(santri_id)},
                headers=headers,
            )
            return resp.status_code == 200
    except Exception as exc:
        logger.warning(f"CV Lab gallery remove skipped (santri_id={santri_id}): {exc}")
        return False
