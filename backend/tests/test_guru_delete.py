"""
Integration tests for deleting Guru via both:
- DELETE /api/v1/guru/{guru_id}
- DELETE /api/v1/users/{user_id}

Verifies safe FK cascade / nullification when the Guru already has related rows in:
AbsensiGuru, Jadwal, Perizinan (guru_id, user_id, approved_by), NilaiSantri,
Notifikasi, AuditLog, and PrestasiPoin (created_by).
"""
import asyncio
import os
import sys
import uuid
from datetime import date, datetime, time
import httpx
from sqlalchemy import select, delete

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.main import app
from app.core.database import async_session
from app.core.security import create_access_token, hash_password
from app.models.models import (
    User,
    Role,
    UserStatus,
    Guru,
    Santri,
    Kelas,
    MataPelajaran,
    Jadwal,
    AbsensiGuru,
    Perizinan,
    NilaiSantri,
    Notifikasi,
    NotifikasiTipe,
    AuditLog,
    PrestasiPoin,
    JenisKelamin,
    HariEnum,
    StatusKehadiran,
)


async def _get_or_create_role(db, role_name: str) -> Role:
    role = (await db.execute(select(Role).where(Role.nama == role_name))).scalar_one_or_none()
    if not role:
        role = Role(nama=role_name, deskripsi=f"Role {role_name}")
        db.add(role)
        await db.flush()
    return role


async def _setup_guru_with_relations(db, tag: str, admin_id: int, kelas_id: int, mapel_id: int, santri_id: int) -> dict:
    role_guru = await _get_or_create_role(db, "guru")
    u = User(
        username=f"test_del_guru_{tag}",
        email=f"test_del_guru_{tag}@test.local",
        password_hash=hash_password("TestPass123!"),
        nama_lengkap=f"Ustadz Test {tag}",
        role_id=role_guru.id,
        status=UserStatus.ACTIVE,
        is_approved=True,
    )
    db.add(u)
    await db.flush()

    g = Guru(
        user_id=u.id,
        nip=f"NIP-DEL-{tag}",
        nama_lengkap=f"Ustadz Test {tag}",
        jenis_kelamin=JenisKelamin.LAKI_LAKI,
        bidang_studi="Fiqih Test",
    )
    db.add(g)
    await db.flush()

    j = Jadwal(
        guru_id=g.id,
        mata_pelajaran_id=mapel_id,
        kelas_id=kelas_id,
        hari=HariEnum.SENIN,
        jam_mulai=time(8, 0),
        jam_selesai=time(9, 0),
        ruangan=f"R-{tag[:8]}",
    )
    ag = AbsensiGuru(
        guru_id=g.id,
        tanggal=date.today(),
        waktu=datetime.now(),
        status=StatusKehadiran.HADIR,
        catatan=f"Absen test {tag}",
    )
    izin_guru = Perizinan(
        user_id=u.id,
        guru_id=g.id,
        tipe="izin_mengajar",
        tanggal_mulai=date.today(),
        tanggal_selesai=date.today(),
        alasan=f"Izin guru test {tag}",
    )
    izin_approved = Perizinan(
        user_id=admin_id,
        santri_id=santri_id,
        approved_by=u.id,
        tipe="izin_keluar",
        tanggal_mulai=date.today(),
        tanggal_selesai=date.today(),
        alasan=f"Izin santri approved by guru test {tag}",
    )
    nilai = NilaiSantri(
        santri_id=santri_id,
        kelas_id=kelas_id,
        mapel_id=mapel_id,
        guru_id=g.id,
        kategori_nilai="Nilai Mingguan",
        skor_nilai=88.5,
        tanggal=date.today(),
    )
    notif = Notifikasi(
        user_id=u.id,
        tipe=NotifikasiTipe.JADWAL,
        judul=f"Notif {tag}",
        pesan="Pesan tes",
    )
    audit = AuditLog(
        user_id=u.id,
        action=f"TEST_GURU_ACTIVITY_{tag}",
        entity_type="guru",
        entity_id=g.id,
        detail="Log aktivitas guru",
    )
    prestasi = PrestasiPoin(
        santri_id=santri_id,
        tipe="prestasi",
        kategori="Akademik",
        judul=f"Prestasi Test {tag}",
        poin=15,
        tanggal=date.today(),
        created_by=u.id,
    )
    db.add_all([j, ag, izin_guru, izin_approved, nilai, notif, audit, prestasi])
    await db.flush()

    return {
        "user_id": u.id,
        "guru_id": g.id,
        "jadwal_id": j.id,
        "absensi_id": ag.id,
        "izin_guru_id": izin_guru.id,
        "izin_approved_id": izin_approved.id,
        "nilai_id": nilai.id,
        "notif_id": notif.id,
        "audit_id": audit.id,
        "prestasi_id": prestasi.id,
    }


async def run_test_guru_delete():
    tag = uuid.uuid4().hex[:8]
    created_admin_id = None
    shared_ids = {}
    case1_ids = {}
    case2_ids = {}

    async with async_session() as db:
        role_admin = await _get_or_create_role(db, "admin")
        admin_user = (
            await db.execute(select(User).where(User.role_id == role_admin.id).limit(1))
        ).scalar_one_or_none()

        if not admin_user:
            admin_user = User(
                username=f"test_admin_{tag}",
                email=f"test_admin_{tag}@test.local",
                password_hash=hash_password("AdminPass123!"),
                nama_lengkap="Admin Test",
                role_id=role_admin.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            db.add(admin_user)
            await db.flush()
            created_admin_id = admin_user.id

        admin_id = admin_user.id

        kelas = Kelas(nama_kelas=f"Kelas-Del-{tag}", tingkat="10")
        mapel = MataPelajaran(kode=f"MP-{tag}", nama=f"Mapel Test {tag}")
        santri = Santri(
            nis=f"NIS-DEL-{tag}",
            nama_lengkap=f"Santri Test {tag}",
            jenis_kelamin=JenisKelamin.LAKI_LAKI,
        )
        db.add_all([kelas, mapel, santri])
        await db.flush()
        santri.kelas_id = kelas.id

        shared_ids = {"kelas_id": kelas.id, "mapel_id": mapel.id, "santri_id": santri.id}

        case1_ids = await _setup_guru_with_relations(
            db, f"c1_{tag}", admin_id, kelas.id, mapel.id, santri.id
        )
        case2_ids = await _setup_guru_with_relations(
            db, f"c2_{tag}", admin_id, kelas.id, mapel.id, santri.id
        )
        await db.commit()

    admin_token = create_access_token({"sub": str(admin_id), "role": "admin"})
    headers = {"Authorization": f"Bearer {admin_token}"}

    try:
        async with httpx.AsyncClient(
            transport=httpx.ASGITransport(app=app),
            base_url="http://testserver",
        ) as client:
            # Case 1: Delete Guru via DELETE /api/v1/guru/{guru_id}
            res1 = await client.delete(f"/api/v1/guru/{case1_ids['guru_id']}", headers=headers)
            assert res1.status_code == 200, f"DELETE /guru failed ({res1.status_code}): {res1.text}"
            assert res1.json().get("success") is True

            # Verify 404 on non-existent guru
            res404 = await client.delete(f"/api/v1/guru/{case1_ids['guru_id']}", headers=headers)
            assert res404.status_code == 404

            # Case 2: Delete Guru via DELETE /api/v1/users/{user_id}
            res2 = await client.delete(f"/api/v1/users/{case2_ids['user_id']}", headers=headers)
            assert res2.status_code == 200, f"DELETE /users failed ({res2.status_code}): {res2.text}"
            assert res2.json().get("success") is True

            # Verify self-delete protection
            res_self = await client.delete(f"/api/v1/users/{admin_id}", headers=headers)
            assert res_self.status_code == 400

        async with async_session() as db:
            for label, ids in [("Case1(/guru)", case1_ids), ("Case2(/users)", case2_ids)]:
                assert (await db.execute(select(Guru).where(Guru.id == ids["guru_id"]))).scalar_one_or_none() is None, f"{label}: Guru still exists"
                assert (await db.execute(select(User).where(User.id == ids["user_id"]))).scalar_one_or_none() is None, f"{label}: User still exists"
                assert (await db.execute(select(Jadwal).where(Jadwal.id == ids["jadwal_id"]))).scalar_one_or_none() is None, f"{label}: Jadwal still exists"
                assert (await db.execute(select(AbsensiGuru).where(AbsensiGuru.id == ids["absensi_id"]))).scalar_one_or_none() is None, f"{label}: AbsensiGuru still exists"
                assert (await db.execute(select(Perizinan).where(Perizinan.id == ids["izin_guru_id"]))).scalar_one_or_none() is None, f"{label}: Perizinan(guru) still exists"
                assert (await db.execute(select(Notifikasi).where(Notifikasi.id == ids["notif_id"]))).scalar_one_or_none() is None, f"{label}: Notifikasi still exists"

                izin_appr = (await db.execute(select(Perizinan).where(Perizinan.id == ids["izin_approved_id"]))).scalar_one_or_none()
                assert izin_appr is not None and izin_appr.approved_by is None, f"{label}: Perizinan.approved_by not nullified"

                nilai = (await db.execute(select(NilaiSantri).where(NilaiSantri.id == ids["nilai_id"]))).scalar_one_or_none()
                assert nilai is not None and nilai.guru_id is None, f"{label}: NilaiSantri.guru_id not nullified"

                audit = (await db.execute(select(AuditLog).where(AuditLog.id == ids["audit_id"]))).scalar_one_or_none()
                assert audit is not None and audit.user_id is None, f"{label}: AuditLog.user_id not nullified"

                prestasi = (await db.execute(select(PrestasiPoin).where(PrestasiPoin.id == ids["prestasi_id"]))).scalar_one_or_none()
                assert prestasi is not None and prestasi.created_by is None, f"{label}: PrestasiPoin.created_by not nullified"

        print("[PASS] Backend DELETE /api/v1/guru/{guru_id} dan DELETE /api/v1/users/{user_id} dengan semua relasi FK berhasil 100%.")
    finally:
        # Clean up temporary test artifacts so database stays clean
        async with async_session() as db:
            for ids in [case1_ids, case2_ids]:
                if not ids:
                    continue
                await db.execute(delete(Jadwal).where(Jadwal.id == ids["jadwal_id"]))
                await db.execute(delete(AbsensiGuru).where(AbsensiGuru.id == ids["absensi_id"]))
                await db.execute(delete(Perizinan).where(Perizinan.id.in_([ids["izin_guru_id"], ids["izin_approved_id"]])))
                await db.execute(delete(NilaiSantri).where(NilaiSantri.id == ids["nilai_id"]))
                await db.execute(delete(Notifikasi).where(Notifikasi.id == ids["notif_id"]))
                await db.execute(delete(PrestasiPoin).where(PrestasiPoin.id == ids["prestasi_id"]))
                await db.execute(delete(AuditLog).where(AuditLog.id == ids["audit_id"]))
                await db.execute(delete(AuditLog).where(AuditLog.entity_type == "guru", AuditLog.entity_id == ids["guru_id"]))
                await db.execute(delete(AuditLog).where(AuditLog.entity_type == "user", AuditLog.entity_id == ids["user_id"]))
                await db.execute(delete(Guru).where(Guru.id == ids["guru_id"]))
                await db.execute(delete(User).where(User.id == ids["user_id"]))

            if shared_ids:
                await db.execute(delete(Santri).where(Santri.id == shared_ids["santri_id"]))
                await db.execute(delete(MataPelajaran).where(MataPelajaran.id == shared_ids["mapel_id"]))
                await db.execute(delete(Kelas).where(Kelas.id == shared_ids["kelas_id"]))

            if created_admin_id:
                await db.execute(delete(AuditLog).where(AuditLog.user_id == created_admin_id))
                await db.execute(delete(User).where(User.id == created_admin_id))

            await db.commit()


if __name__ == "__main__":
    asyncio.run(run_test_guru_delete())
