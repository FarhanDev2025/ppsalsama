"""
Pesantren AI System - Notifikasi Endpoints
Notification management, instant parent alerts, unread counts, and targeted broadcasting.
"""
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, status, WebSocket, WebSocketDisconnect
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, update, or_, and_
from loguru import logger

from app.core.database import get_db
from app.core.security import get_current_user_id, allow_admin, allow_admin_guru, allow_all
from app.models.models import Notifikasi, NotifikasiTipe, User, UserStatus, Role, Wali, Santri, AuditLog
from app.schemas.schemas import (
    NotifikasiResponse, NotifikasiCreateRequest, NotifikasiBroadcastRequest, BaseResponse,
)

router = APIRouter()


class NotificationConnectionManager:
    """Mengelola koneksi WebSocket untuk menyalurkan notifikasi pengumuman secara real-time ke web dan mobile."""
    def __init__(self):
        self.active_connections: List[WebSocket] = []

    async def connect(self, websocket: WebSocket):
        await websocket.accept()
        self.active_connections.append(websocket)
        logger.info(f"[WS Notifikasi] Klien terhubung. Total klien aktif: {len(self.active_connections)}")

    def disconnect(self, websocket: WebSocket):
        if websocket in self.active_connections:
            self.active_connections.remove(websocket)
            logger.info(f"[WS Notifikasi] Klien terputus. Total klien aktif: {len(self.active_connections)}")

    async def broadcast_event(self, message: dict):
        for connection in list(self.active_connections):
            try:
                await connection.send_json(message)
            except Exception:
                self.disconnect(connection)

notif_manager = NotificationConnectionManager()


@router.websocket("/ws")
@router.websocket("/ws/{user_id}")
async def notifikasi_websocket(websocket: WebSocket, user_id: Optional[int] = None, token: Optional[str] = None):
    await notif_manager.connect(websocket)
    try:
        while True:
            # Tetap jaga koneksi tetap hidup (ping/pong)
            await websocket.receive_text()
    except (WebSocketDisconnect, Exception):
        notif_manager.disconnect(websocket)


from pydantic import BaseModel, Field

class PengumumanBroadcastPayload(BaseModel):
    judul: str = Field(..., min_length=2, max_length=255)
    pesan: str = Field(..., min_length=2)
    tipe: Optional[str] = "info"
    target_role: Optional[str] = "semua"
    channel: Optional[str] = "broadcast"
    kelas_id: Optional[int] = None


@router.get("/", response_model=dict)
@router.get("", response_model=dict)
async def list_notifikasi(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(50, ge=1, le=100, description="Jumlah data per halaman"),
    is_read: Optional[bool] = Query(None, description="Filter status dibaca (true/false)"),
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """
    Daftar notifikasi untuk pengguna yang sedang login.
    Admin melihat seluruh notifikasi dan pengumuman sistem, sedangkan role lain melihat miliknya sendiri.
    """
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    if role == "admin":
        query = select(Notifikasi)
    else:
        role_filter = [role]
        if role in ("wali", "wali_santri"):
            role_filter = ["wali", "wali_santri"]
        elif role in ("guru", "dewan_guru"):
            role_filter = ["guru", "dewan_guru"]
        elif role in ("santri", "siswa"):
            role_filter = ["santri", "santri_putra", "santri_putri", "siswa"]

        is_broadcast = func.jsonb_extract_path_text(Notifikasi.data_json, 'broadcast') == 'true'
        target_role = func.jsonb_extract_path_text(Notifikasi.data_json, 'target_role')

        query = select(Notifikasi).where(
            or_(
                Notifikasi.user_id == user_id,
                and_(
                    is_broadcast,
                    or_(
                        target_role.in_(["semua", "all", "broadcast", *role_filter]),
                        target_role.is_(None),
                    )
                )
            )
        )

    if is_read is not None:
        query = query.where(Notifikasi.is_read == is_read)

    query = query.order_by(Notifikasi.created_at.desc(), Notifikasi.id.desc())

    total = (await db.execute(select(func.count()).select_from(query.subquery()))).scalar() or 0
    result = await db.execute(query.offset((page - 1) * per_page).limit(per_page))
    items = result.scalars().all()

    # Hitung notifikasi belum dibaca
    if role == "admin":
        unread_query = select(func.count(Notifikasi.id)).where(Notifikasi.is_read == False)
    else:
        role_filter = [role]
        if role in ("wali", "wali_santri"):
            role_filter = ["wali", "wali_santri"]
        elif role in ("guru", "dewan_guru"):
            role_filter = ["guru", "dewan_guru"]
        elif role in ("santri", "siswa"):
            role_filter = ["santri", "santri_putra", "santri_putri", "siswa"]

        is_broadcast = func.jsonb_extract_path_text(Notifikasi.data_json, 'broadcast') == 'true'
        target_role = func.jsonb_extract_path_text(Notifikasi.data_json, 'target_role')

        unread_query = select(func.count(Notifikasi.id)).where(
            Notifikasi.is_read == False,
            or_(
                Notifikasi.user_id == user_id,
                and_(
                    is_broadcast,
                    or_(
                        target_role.in_(["semua", "all", "broadcast", *role_filter]),
                        target_role.is_(None),
                    )
                )
            )
        )
    unread = (await db.execute(unread_query)).scalar() or 0

    return {
        "success": True,
        "unread_count": unread,
        "data": [NotifikasiResponse.model_validate(n) for n in items],
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.get("/unread-count", response_model=dict)
async def get_unread_count(
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Endpoint ringan untuk badge notifikasi di aplikasi mobile/web."""
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    if role == "admin":
        unread_query = select(func.count(Notifikasi.id)).where(Notifikasi.is_read == False)
    else:
        role_filter = [role]
        if role in ("wali", "wali_santri"):
            role_filter = ["wali", "wali_santri"]
        elif role in ("guru", "dewan_guru"):
            role_filter = ["guru", "dewan_guru"]
        elif role in ("santri", "siswa"):
            role_filter = ["santri", "santri_putra", "santri_putri", "siswa"]

        is_broadcast = func.jsonb_extract_path_text(Notifikasi.data_json, 'broadcast') == 'true'
        target_role = func.jsonb_extract_path_text(Notifikasi.data_json, 'target_role')

        unread_query = select(func.count(Notifikasi.id)).where(
            Notifikasi.is_read == False,
            or_(
                Notifikasi.user_id == user_id,
                and_(
                    is_broadcast,
                    or_(
                        target_role.in_(["semua", "all", "broadcast", *role_filter]),
                        target_role.is_(None),
                    )
                )
            )
        )
    unread = (await db.execute(unread_query)).scalar() or 0

    return {"success": True, "unread_count": unread}


@router.put("/{notif_id}/read", response_model=BaseResponse)
async def mark_as_read(
    notif_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Tandai satu notifikasi sebagai telah dibaca."""
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    if role == "admin":
        result = await db.execute(select(Notifikasi).where(Notifikasi.id == notif_id))
    else:
        is_broadcast = func.jsonb_extract_path_text(Notifikasi.data_json, 'broadcast') == 'true'
        result = await db.execute(
            select(Notifikasi).where(
                Notifikasi.id == notif_id,
                or_(Notifikasi.user_id == user_id, is_broadcast)
            )
        )

    notif = result.scalar_one_or_none()
    if not notif:
        raise HTTPException(status_code=404, detail="Notifikasi tidak ditemukan")

    notif.is_read = True
    return BaseResponse(message="Notifikasi berhasil ditandai sudah dibaca")


@router.put("/read-all", response_model=BaseResponse)
async def mark_all_as_read(
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Tandai seluruh notifikasi milik pengguna saat ini sebagai telah dibaca."""
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    stmt = update(Notifikasi).where(Notifikasi.is_read == False)
    if role != "admin":
        stmt = stmt.where(Notifikasi.user_id == user_id)

    await db.execute(stmt.values(is_read=True))
    return BaseResponse(message="Semua notifikasi berhasil ditandai sudah dibaca")


@router.post("/", response_model=dict, status_code=status.HTTP_201_CREATED)
@router.post("", response_model=dict, status_code=status.HTTP_201_CREATED)
@router.post("/broadcast", response_model=dict, status_code=status.HTTP_201_CREATED)
async def broadcast_notification(
    req: PengumumanBroadcastPayload,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Broadcast pesan pengumuman/notifikasi massal ke kelompok pengguna (Semua, Wali, Guru, Santri).
    Disimpan secara permanen ke tabel database PostgreSQL Notifikasi.
    Cukup buat 1 entri broadcast utama untuk mencegah duplikasi data dan memastikan respon cepat.
    """
    caller_id = int(payload["sub"])
    target_role = (req.target_role or "semua").lower()

    # Perlindungan anti double-submit: jika ada pengumuman sama persis dari user yang sama dalam 5 detik terakhir, cegah duplikasi
    recent_check = await db.execute(
        select(Notifikasi).where(
            Notifikasi.user_id == caller_id,
            Notifikasi.judul == req.judul.strip(),
            Notifikasi.pesan == req.pesan.strip(),
        ).order_by(Notifikasi.created_at.desc(), Notifikasi.id.desc()).limit(1)
    )
    last_notif = recent_check.scalar_one_or_none()
    if last_notif and last_notif.created_at:
        from datetime import datetime, timezone
        now_dt = datetime.now() if last_notif.created_at.tzinfo is None else datetime.now(timezone.utc)
        time_diff = (now_dt - last_notif.created_at).total_seconds()
        if 0 <= time_diff < 5:
            logger.warning(f"Double-submit dicegah ({time_diff:.1f}s lalu) untuk pengumuman '{req.judul.strip()}' oleh user {caller_id}.")
            return {
                "success": True,
                "message": f"Pengumuman berhasil disebarkan ke target [{target_role}].",
                "recipients_count": 1,
            }

    tipe_raw = (req.tipe or "info").lower()
    valid_tipes = [e.value for e in NotifikasiTipe]
    tipe_enum = NotifikasiTipe(tipe_raw) if tipe_raw in valid_tipes else NotifikasiTipe.ABSENSI

    # Cukup buat 1 entri broadcast utama (mencegah duplikasi data & respon cepat)
    notif = Notifikasi(
        user_id=caller_id,
        tipe=tipe_enum,
        judul=req.judul.strip(),
        pesan=req.pesan.strip(),
        data_json={
            "broadcast": True,
            "sender_id": caller_id,
            "target_role": target_role,
            "channel": req.channel or "broadcast",
            "kelas_id": req.kelas_id,
        },
    )
    db.add(notif)

    db.add(AuditLog(
        user_id=caller_id,
        action="BROADCAST_NOTIFICATION",
        entity_type="notifikasi",
        detail=f"User {caller_id} broadcast pengumuman '{req.judul.strip()}' [target: {target_role}]",
    ))

    # Kirim sinyal push instan ke seluruh klien WebSocket yang tersambung (Web & Mobile)
    await notif_manager.broadcast_event({
        "event": "new_notification",
        "action": "broadcast",
        "judul": req.judul.strip(),
        "pesan": req.pesan.strip(),
        "target_role": target_role,
    })

    logger.info(f"Broadcast sent: '{req.judul.strip()}' by user {caller_id} for target [{target_role}]")
    return {
        "success": True,
        "message": f"Pengumuman berhasil disebarkan ke target [{target_role}].",
        "recipients_count": 1,
    }


@router.post("/send", response_model=NotifikasiResponse, status_code=status.HTTP_201_CREATED)
async def send_direct_notification(
    req: NotifikasiCreateRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """Kirim notifikasi langsung ke pengguna tertentu (Admin & Guru)."""
    target_user = (await db.execute(select(User).where(User.id == req.user_id))).scalar_one_or_none()
    if not target_user:
        raise HTTPException(status_code=404, detail=f"User ID {req.user_id} tidak ditemukan")

    try:
        tipe_enum = NotifikasiTipe(req.tipe.lower())
    except ValueError:
        tipe_enum = NotifikasiTipe.ABSENSI

    notif = Notifikasi(
        user_id=req.user_id,
        tipe=tipe_enum,
        judul=req.judul,
        pesan=req.pesan,
        data_json=req.data_json,
    )
    db.add(notif)
    await db.flush()

    caller_id = int(payload["sub"])
    db.add(AuditLog(
        user_id=caller_id,
        action="SEND_NOTIFICATION",
        entity_type="notifikasi",
        entity_id=notif.id,
        detail=f"User {caller_id} mengirim notifikasi ke User {req.user_id}: {req.judul}",
    ))

    # Kirim sinyal push instan ke WebSocket
    await notif_manager.broadcast_event({
        "event": "new_notification",
        "action": "direct",
        "user_id": req.user_id,
        "judul": req.judul,
        "pesan": req.pesan,
    })

    return NotifikasiResponse.model_validate(notif)


@router.delete("/{notif_id}", response_model=BaseResponse)
async def delete_notifikasi(
    notif_id: int,
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Hapus satu notifikasi dari database PostgreSQL secara permanen."""
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    if role in ("admin", "guru", "dewan_guru"):
        result = await db.execute(select(Notifikasi).where(Notifikasi.id == notif_id))
    else:
        result = await db.execute(
            select(Notifikasi).where(Notifikasi.id == notif_id, Notifikasi.user_id == user_id)
        )

    notif = result.scalar_one_or_none()
    if not notif:
        raise HTTPException(status_code=404, detail="Notifikasi tidak ditemukan")

    judul_backup = notif.judul or ""
    await db.delete(notif)
    db.add(AuditLog(
        user_id=user_id,
        action="DELETE_NOTIFICATION",
        entity_type="notifikasi",
        entity_id=notif_id,
        detail=f"User {user_id} menghapus notifikasi ID {notif_id}: '{judul_backup}'",
    ))
    logger.info(f"Notifikasi ID {notif_id} dihapus oleh User {user_id}")
    return BaseResponse(message="Notifikasi berhasil dihapus dari database")


@router.delete("/", response_model=BaseResponse)
@router.delete("", response_model=BaseResponse)
async def delete_all_notifikasi(
    payload: dict = Depends(allow_all),
    db: AsyncSession = Depends(get_db),
):
    """Hapus semua notifikasi milik pengguna saat ini dari database PostgreSQL."""
    from sqlalchemy import delete as sql_delete
    user_id = int(payload["sub"])
    role = (payload.get("role") or "").lower()

    if role == "admin":
        stmt = sql_delete(Notifikasi)
    else:
        stmt = sql_delete(Notifikasi).where(Notifikasi.user_id == user_id)

    result = await db.execute(stmt)
    count = result.rowcount

    db.add(AuditLog(
        user_id=user_id,
        action="DELETE_ALL_NOTIFICATIONS",
        entity_type="notifikasi",
        detail=f"User {user_id} menghapus semua notifikasi ({count} entri)",
    ))
    logger.info(f"User {user_id} menghapus {count} notifikasi")
    return BaseResponse(message=f"Berhasil menghapus {count} notifikasi dari database")

