"""
Pesantren AI System - Laporan Endpoints
Report generation for attendance data.
"""
from datetime import date, datetime, timezone
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_
from app.core.database import get_db
from app.core.security import allow_admin, allow_admin_guru
from app.models.models import (
    AbsensiSantri, AbsensiGuru, Santri, Guru, Kelas, StatusKehadiran,
)
from app.schemas.schemas import LaporanRequest, LaporanResponse

router = APIRouter()


@router.post("/generate", response_model=LaporanResponse)
async def generate_laporan(
    req: LaporanRequest,
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """Generate attendance report."""
    if req.tanggal_mulai > req.tanggal_selesai:
        raise HTTPException(400, "Tanggal mulai harus sebelum tanggal selesai")

    data = {}

    if req.tipe == "presensi_santri":
        query = select(AbsensiSantri).where(
            AbsensiSantri.tanggal >= req.tanggal_mulai,
            AbsensiSantri.tanggal <= req.tanggal_selesai,
        )
        if req.kelas_id:
            query = query.where(AbsensiSantri.kelas_id == req.kelas_id)

        result = await db.execute(query)
        records = result.scalars().all()

        hadir = sum(1 for r in records if r.status in [StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT])
        terlambat = sum(1 for r in records if r.status == StatusKehadiran.TERLAMBAT)
        tidak_hadir = sum(1 for r in records if r.status == StatusKehadiran.TIDAK_HADIR)
        izin = sum(1 for r in records if r.status == StatusKehadiran.IZIN)
        sakit = sum(1 for r in records if r.status == StatusKehadiran.SAKIT)

        data = {
            "total_records": len(records),
            "hadir": hadir,
            "terlambat": terlambat,
            "tidak_hadir": tidak_hadir,
            "izin": izin,
            "sakit": sakit,
            "persentase_kehadiran": round(hadir / len(records) * 100, 1) if records else 0,
        }

    elif req.tipe == "presensi_guru":
        query = select(AbsensiGuru).where(
            AbsensiGuru.tanggal >= req.tanggal_mulai,
            AbsensiGuru.tanggal <= req.tanggal_selesai,
        )
        result = await db.execute(query)
        records = result.scalars().all()

        data = {
            "total_records": len(records),
            "hadir": sum(1 for r in records if r.status == StatusKehadiran.HADIR),
        }

    elif req.tipe == "rekap_harian":
        total_santri = (await db.execute(select(func.count()).where(Santri.is_active == True))).scalar()

        daily = []
        current = req.tanggal_mulai
        while current <= req.tanggal_selesai:
            hadir = (await db.execute(
                select(func.count()).where(
                    AbsensiSantri.tanggal == current,
                    AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
                )
            )).scalar()
            daily.append({
                "tanggal": str(current),
                "hadir": hadir,
                "tidak_hadir": total_santri - hadir,
                "persentase": round(hadir / total_santri * 100, 1) if total_santri > 0 else 0,
            })
            current = date.fromordinal(current.toordinal() + 1)

        data = {"total_santri": total_santri, "daily": daily}

    elif req.tipe == "rekap_bulanan":
        total_santri = (await db.execute(select(func.count()).where(Santri.is_active == True))).scalar()
        total_records = (await db.execute(
            select(func.count()).where(
                AbsensiSantri.tanggal >= req.tanggal_mulai,
                AbsensiSantri.tanggal <= req.tanggal_selesai,
            )
        )).scalar()
        hadir = (await db.execute(
            select(func.count()).where(
                AbsensiSantri.tanggal >= req.tanggal_mulai,
                AbsensiSantri.tanggal <= req.tanggal_selesai,
                AbsensiSantri.status.in_([StatusKehadiran.HADIR, StatusKehadiran.TERLAMBAT]),
            )
        )).scalar()

        data = {
            "total_santri": total_santri,
            "total_records": total_records,
            "hadir": hadir,
            "persentase": round(hadir / total_records * 100, 1) if total_records > 0 else 0,
        }

    return LaporanResponse(
        tipe=req.tipe,
        tanggal_mulai=req.tanggal_mulai,
        tanggal_selesai=req.tanggal_selesai,
        data=data,
        generated_at=datetime.now(timezone.utc),
    )


from fastapi.responses import Response
from sqlalchemy.orm import joinedload


@router.get("/export")
@router.get("/presensi-santri/export")
async def export_laporan_presensi(
    tanggal_mulai: Optional[date] = None,
    tanggal_selesai: Optional[date] = None,
    kelas_id: Optional[int] = None,
    filter_tipe: Optional[str] = "bulanan",  # harian, bulanan, tahunan
    payload: dict = Depends(allow_admin_guru),
    db: AsyncSession = Depends(get_db),
):
    """
    Ekspor Laporan Presensi KBM Santri Format Siap Cetak (Print-Ready CSV/Excel kompatibel).
    Header Dokumen Rapi:
    - JUDUL LAPORAN: REKAPITULASI PRESENSI KBM SANTRI (REKAP HARIAN / BULANAN / TAHUNAN)
    - HARI / TANGGAL / BULAN / TAHUN: Detail periode
    - KELAS / ROMBEL: Nama kelas atau Semua Kelas
    - TANGGAL CETAK: Waktu ekspor
    - Jarak 1 baris kosong
    - Tabel Data Rapi + Ringkasan Total
    """
    today = date.today()
    if not tanggal_selesai:
        tanggal_selesai = today
    if not tanggal_mulai:
        if (filter_tipe or "").lower() == "harian":
            tanggal_mulai = today
        elif (filter_tipe or "").lower() == "tahunan":
            tanggal_mulai = date(today.year, 1, 1)
        else:
            tanggal_mulai = date(today.year, today.month, 1)

    tipe_upper = (filter_tipe or "bulanan").upper()
    judul_rekap = f"REKAPITULASI PRESENSI KBM SANTRI (REKAP {tipe_upper})"

    # Dapatkan nama kelas jika ada
    nama_kelas = "Semua Kelas"
    if kelas_id:
        k_obj = (await db.execute(select(Kelas).where(Kelas.id == kelas_id))).scalar_one_or_none()
        if k_obj:
            nama_kelas = k_obj.nama_kelas

    now_wib = datetime.now()
    tanggal_cetak = now_wib.strftime("%d-%m-%Y %H:%M:%S WIB")
    periode_detail = f"{tanggal_mulai.strftime('%d/%m/%Y')} s/d {tanggal_selesai.strftime('%d/%m/%Y')}"

    # Query data presensi
    query = (
        select(AbsensiSantri)
        .options(joinedload(AbsensiSantri.santri).joinedload(Santri.kelas))
        .where(
            AbsensiSantri.tanggal >= tanggal_mulai,
            AbsensiSantri.tanggal <= tanggal_selesai,
        )
        .order_by(AbsensiSantri.tanggal.asc(), AbsensiSantri.waktu_masuk.asc())
    )
    if kelas_id:
        query = query.where(AbsensiSantri.kelas_id == kelas_id)

    res = await db.execute(query)
    records = res.scalars().all()

    # Header Dokumen Siap Cetak
    lines = [
        f'"{judul_rekap}"',
        f'"PERIODE / TANGGAL","{periode_detail}"',
        f'"KELAS / ROMBEL","{nama_kelas}"',
        f'"TANGGAL CETAK","{tanggal_cetak}"',
        "",  # 1 baris kosong pemisah
        '"No","NIS","Nama Santri","Kelas","Hari/Tanggal","Jam Deteksi Masuk","Status Kehadiran","Keterangan"',
    ]

    total_hadir = 0
    total_izin = 0
    total_sakit = 0
    total_alpa = 0

    HARI_INDONESIA = {
        0: "Senin", 1: "Selasa", 2: "Rabu", 3: "Kamis", 4: "Jumat", 5: "Sabtu", 6: "Ahad"
    }

    for idx, r in enumerate(records, 1):
        nis = r.santri.nis if r.santri else "-"
        nama = r.santri.nama_lengkap if r.santri else "-"
        kls = r.santri.kelas.nama_kelas if (r.santri and r.santri.kelas) else (nama_kelas if nama_kelas != "Semua Kelas" else "-")
        hari_str = HARI_INDONESIA.get(r.tanggal.weekday(), "")
        tgl_str = f"{hari_str}, {r.tanggal.strftime('%d-%m-%Y')}"
        jam_masuk = r.waktu_masuk.strftime("%H:%M WIB") if r.waktu_masuk else "-"
        
        stat = r.status.value.upper() if hasattr(r.status, "value") else str(r.status).upper()
        if stat in ("HADIR", "TERLAMBAT"):
            total_hadir += 1
        elif stat == "IZIN":
            total_izin += 1
        elif stat == "SAKIT":
            total_sakit += 1
        else:
            total_alpa += 1

        ket = r.catatan or (f"Deteksi Kamera CCTV ArcFace AI" if r.metode == "kamera_ai" else "-")
        lines.append(f'{idx},"{nis}","{nama}","{kls}","{tgl_str}","{jam_masuk}","{stat}","{ket}"')

    # Summary di bawah tabel
    lines.append("")
    lines.append('"RINGKASAN TOTAL KEHADIRAN"')
    lines.append(f'"Total Hadir / Masuk",{total_hadir}')
    lines.append(f'"Total Izin",{total_izin}')
    lines.append(f'"Total Sakit",{total_sakit}')
    lines.append(f'"Total Alpa / Tanpa Keterangan",{total_alpa}')
    lines.append(f'"Total Akumulasi Log Presensi",{len(records)}')

    csv_content = "\uFEFF" + "\r\n".join(lines)
    filename = f"Rekap_Presensi_KBM_{tipe_upper}_{tanggal_mulai}_{tanggal_selesai}.csv"
    return Response(
        content=csv_content,
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


