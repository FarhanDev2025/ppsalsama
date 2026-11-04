"""
Pesantren AI System - Audit Log Endpoints
Transparent audit trail, activity tracking, filtering, and statistical summaries for Administrators.
"""
from datetime import date, datetime
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, or_, desc
from sqlalchemy.orm import joinedload
from loguru import logger

from app.core.database import get_db
from app.core.security import allow_admin
from app.models.models import AuditLog, User
from app.schemas.schemas import AuditLogResponse, BaseResponse

router = APIRouter()


@router.get("/", response_model=dict)
async def list_audit_logs(
    page: int = Query(1, ge=1, description="Nomor halaman"),
    per_page: int = Query(20, ge=1, le=100, description="Jumlah log per halaman"),
    action: Optional[str] = Query(None, description="Filter aksi (e.g. LOGIN, AI_ABSENSI_SANTRI)"),
    entity_type: Optional[str] = Query(None, description="Filter tipe entitas (e.g. user, santri, absensi_santri)"),
    user_id: Optional[int] = Query(None, description="Filter ID pengguna yang melakukan aksi"),
    tanggal_mulai: Optional[date] = Query(None, description="Filter tanggal awal"),
    tanggal_selesai: Optional[date] = Query(None, description="Filter tanggal akhir"),
    search: Optional[str] = Query(None, description="Pencarian kata kunci pada detail"),
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Daftar audit log aktivitas sistem secara transparan (Khusus Administrator).
    Mendukung paginasi, pencarian detail, dan filter multi-kriteria.
    """
    query = select(AuditLog)

    if action:
        query = query.where(AuditLog.action.ilike(f"%{action}%"))
    if entity_type:
        query = query.where(AuditLog.entity_type.ilike(f"%{entity_type}%"))
    if user_id is not None:
        query = query.where(AuditLog.user_id == user_id)
    if tanggal_mulai:
        query = query.where(AuditLog.created_at >= datetime.combine(tanggal_mulai, datetime.min.time()))
    if tanggal_selesai:
        query = query.where(AuditLog.created_at <= datetime.combine(tanggal_selesai, datetime.max.time()))
    if search:
        query = query.where(
            or_(
                AuditLog.detail.ilike(f"%{search}%"),
                AuditLog.action.ilike(f"%{search}%"),
                AuditLog.ip_address.ilike(f"%{search}%"),
            )
        )

    # Count total
    count_query = select(func.count()).select_from(query.subquery())
    total = (await db.execute(count_query)).scalar() or 0

    query = query.order_by(desc(AuditLog.created_at)).offset((page - 1) * per_page).limit(per_page)
    result = await db.execute(query)
    items = result.scalars().all()

    # Pre-fetch usernames to avoid N+1
    user_ids = {log.user_id for log in items if log.user_id is not None}
    users_map = {}
    if user_ids:
        u_res = await db.execute(select(User.id, User.username).where(User.id.in_(user_ids)))
        users_map = dict(u_res.all())

    data = []
    for log in items:
        resp = AuditLogResponse.model_validate(log)
        resp.username = users_map.get(log.user_id)
        data.append(resp)

    return {
        "success": True,
        "data": data,
        "pagination": {
            "total": total,
            "page": page,
            "per_page": per_page,
            "pages": (total + per_page - 1) // per_page if total else 0,
        },
    }


@router.get("/stats", response_model=dict)
async def get_audit_log_stats(
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """
    Ringkasan analitik dan rekapitulasi audit log sistem.
    """
    today_start = datetime.combine(date.today(), datetime.min.time())

    total_logs = (await db.execute(select(func.count(AuditLog.id)))).scalar() or 0
    logs_today = (
        await db.execute(select(func.count(AuditLog.id)).where(AuditLog.created_at >= today_start))
    ).scalar() or 0

    # Top 5 actions
    top_actions_res = await db.execute(
        select(AuditLog.action, func.count(AuditLog.id).label("count"))
        .group_by(AuditLog.action)
        .order_by(desc("count"))
        .limit(5)
    )
    top_actions = [{"action": row[0], "count": row[1]} for row in top_actions_res.all()]

    # Top 5 entities
    top_entities_res = await db.execute(
        select(AuditLog.entity_type, func.count(AuditLog.id).label("count"))
        .group_by(AuditLog.entity_type)
        .order_by(desc("count"))
        .limit(5)
    )
    top_entities = [{"entity_type": row[0], "count": row[1]} for row in top_entities_res.all()]

    return {
        "success": True,
        "total_logs": total_logs,
        "logs_today": logs_today,
        "top_actions": top_actions,
        "top_entities": top_entities,
    }


@router.get("/{log_id}", response_model=AuditLogResponse)
async def get_audit_log(
    log_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Detail satu rekaman audit log."""
    result = await db.execute(select(AuditLog).where(AuditLog.id == log_id))
    log = result.scalar_one_or_none()
    if not log:
        raise HTTPException(status_code=404, detail="Audit log tidak ditemukan")

    resp = AuditLogResponse.model_validate(log)
    if log.user_id:
        user = (await db.execute(select(User).where(User.id == log.user_id))).scalar_one_or_none()
        resp.username = user.username if user else None
    return resp


@router.delete("/clear", response_model=dict)
@router.delete("/clear-all", response_model=dict)
async def clear_all_audit_logs(
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Hapus semua audit log dari database PostgreSQL (Admin Only). Catat aksi ini sendiri setelahnya."""
    from sqlalchemy import delete as sql_delete
    admin_id = int(payload["sub"])

    result = await db.execute(sql_delete(AuditLog))
    count = result.rowcount

    # Catat aksi hapus ini sebagai audit trail baru
    db.add(AuditLog(
        user_id=admin_id,
        action="CLEAR_ALL_AUDIT_LOGS",
        entity_type="audit_log",
        detail=f"Admin {admin_id} menghapus seluruh {count} rekaman audit log sistem",
    ))

    logger.info(f"Admin {admin_id} cleared all {count} audit logs")
    return {
        "success": True,
        "message": f"Berhasil menghapus {count} rekaman audit log dari database.",
        "deleted_count": count,
    }


@router.delete("/{log_id}", response_model=dict)
async def delete_audit_log(
    log_id: int,
    payload: dict = Depends(allow_admin),
    db: AsyncSession = Depends(get_db),
):
    """Hapus satu rekaman audit log dari database PostgreSQL (Admin Only)."""
    admin_id = int(payload["sub"])

    result = await db.execute(select(AuditLog).where(AuditLog.id == log_id))
    log = result.scalar_one_or_none()
    if not log:
        raise HTTPException(status_code=404, detail="Audit log tidak ditemukan")

    detail_backup = log.detail or ""
    action_backup = log.action or ""
    await db.delete(log)

    db.add(AuditLog(
        user_id=admin_id,
        action="DELETE_AUDIT_LOG",
        entity_type="audit_log",
        entity_id=log_id,
        detail=f"Admin {admin_id} menghapus audit log ID {log_id} [aksi: {action_backup}] - {detail_backup[:80]}",
    ))

    logger.info(f"Admin {admin_id} deleted audit log ID {log_id}")
    return {
        "success": True,
        "message": f"Audit log ID {log_id} berhasil dihapus dari database.",
    }

