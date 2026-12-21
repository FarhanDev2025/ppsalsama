"""
Integration tests for Academic Grades & Exam Reporting (Full SQL JOIN + Filters + PDF/CSV Export).
Tests:
- init_db schema migration for nilai_santri.semester and nilai_santri.tahun_ajaran
- GET /api/v1/academic/grades & GET /api/v1/nilai/ with filters (kelas, semester, tahun_ajaran, mata_pelajaran, kategori_nilai, search)
- Explicit SQL JOIN outputs: Nama Siswa, Nama Guru, Mata Pelajaran, Kelas, Semester, Tahun Ajaran, Nilai (Angka/Huruf)
- RBAC scoping across admin, guru, santri, and wali
- GET /api/v1/academic/grades/export for PDF (decompressed text check) and CSV (UTF-8 BOM + columns check)
- Full database cleanup in finally block
"""
import asyncio
import csv
import io
import os
import re
import sys
import uuid
import zlib
from datetime import date, time

import httpx
from sqlalchemy import delete, select

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.core.database import async_session, init_db
from app.core.security import create_access_token, hash_password
from app.main import app
from app.models.models import (
    AuditLog,
    Guru,
    HariEnum,
    Jadwal,
    JenisKelamin,
    Kelas,
    MataPelajaran,
    NilaiSantri,
    Role,
    Santri,
    User,
    UserStatus,
    Wali,
)


async def _get_or_create_role(db, role_name: str) -> Role:
    role = (await db.execute(select(Role).where(Role.nama == role_name))).scalar_one_or_none()
    if not role:
        role = Role(nama=role_name, deskripsi=f"Role {role_name}")
        db.add(role)
        await db.flush()
    return role


def _extract_pdf_streams_text(pdf_bytes: bytes) -> str:
    """Decompress FlateDecode streams inside PDF and reconstruct linear text from Tj operators."""
    chunks = []
    for match in re.finditer(rb"stream\r?\n(.*?)\r?\nendstream", pdf_bytes, flags=re.DOTALL):
        raw_stream = match.group(1)
        try:
            decoded = zlib.decompress(raw_stream).decode("latin1", errors="ignore")
        except Exception:
            decoded = raw_stream.decode("latin1", errors="ignore")
        tj_tokens = re.findall(r"\(((?:\\.|[^\\)])*)\)\s*Tj", decoded)
        if tj_tokens:
            cleaned = [t.replace(r"\(", "(").replace(r"\)", ")").replace(r"\\", "\\") for t in tj_tokens]
            chunks.append(" ".join(cleaned))
        else:
            chunks.append(decoded)
    return " ".join(chunks)


async def run_tests() -> None:
    await init_db()

    tag = uuid.uuid4().hex[:8]
    created_user_ids = []
    created_santri_ids = []
    created_guru_ids = []
    created_wali_ids = []
    created_kelas_ids = []
    created_mapel_ids = []
    created_jadwal_ids = []
    created_nilai_ids = []

    try:
        async with async_session() as db:
            role_admin = await _get_or_create_role(db, "admin")
            role_guru = await _get_or_create_role(db, "guru")
            role_santri = await _get_or_create_role(db, "santri")
            role_wali = await _get_or_create_role(db, "wali")

            u_admin = User(
                username=f"test_acad_admin_{tag}",
                email=f"test_acad_admin_{tag}@test.local",
                password_hash=hash_password("TestPass123!"),
                nama_lengkap=f"Admin Acad {tag}",
                role_id=role_admin.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            u_guru1 = User(
                username=f"test_acad_guru1_{tag}",
                email=f"test_acad_guru1_{tag}@test.local",
                password_hash=hash_password("TestPass123!"),
                nama_lengkap=f"Ustadz Ahmad Fauzi {tag}",
                role_id=role_guru.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            u_guru2 = User(
                username=f"test_acad_guru2_{tag}",
                email=f"test_acad_guru2_{tag}@test.local",
                password_hash=hash_password("TestPass123!"),
                nama_lengkap=f"Ustadzah Siti Aminah {tag}",
                role_id=role_guru.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            u_santri1 = User(
                username=f"test_acad_s1_{tag}",
                email=f"test_acad_s1_{tag}@test.local",
                password_hash=hash_password("TestPass123!"),
                nama_lengkap=f"Zaid Al-Farisi {tag}",
                role_id=role_santri.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            u_santri2 = User(
                username=f"test_acad_s2_{tag}",
                email=f"test_acad_s2_{tag}@test.local",
                password_hash=hash_password("TestPass123!"),
                nama_lengkap=f"Umar Mukhtar {tag}",
                role_id=role_santri.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            u_wali1 = User(
                username=f"test_acad_w1_{tag}",
                email=f"test_acad_w1_{tag}@test.local",
                password_hash=hash_password("TestPass123!"),
                nama_lengkap=f"Haji Mansur {tag}",
                role_id=role_wali.id,
                status=UserStatus.ACTIVE,
                is_approved=True,
            )
            db.add_all([u_admin, u_guru1, u_guru2, u_santri1, u_santri2, u_wali1])
            await db.flush()
            created_user_ids.extend([u_admin.id, u_guru1.id, u_guru2.id, u_santri1.id, u_santri2.id, u_wali1.id])

            k1 = Kelas(nama_kelas=f"7A-TEST-{tag}", tingkat="MTs / SMP", ruangan="R-7A")
            k2 = Kelas(nama_kelas=f"8B-TEST-{tag}", tingkat="MTs / SMP", ruangan="R-8B")
            m1 = MataPelajaran(kode=f"NHW-{tag[:4]}", nama=f"Nahwu Shorof {tag}", deskripsi="Mapel Test Nahwu")
            m2 = MataPelajaran(kode=f"TFS-{tag[:4]}", nama=f"Tafsir Al-Quran {tag}", deskripsi="Mapel Test Tafsir")
            db.add_all([k1, k2, m1, m2])
            await db.flush()
            created_kelas_ids.extend([k1.id, k2.id])
            created_mapel_ids.extend([m1.id, m2.id])

            g1 = Guru(
                user_id=u_guru1.id,
                nip=f"NIP-AC1-{tag}",
                nama_lengkap=f"Ustadz Ahmad Fauzi {tag}",
                jenis_kelamin=JenisKelamin.LAKI_LAKI,
                bidang_studi="Nahwu Shorof",
            )
            g2 = Guru(
                user_id=u_guru2.id,
                nip=f"NIP-AC2-{tag}",
                nama_lengkap=f"Ustadzah Siti Aminah {tag}",
                jenis_kelamin=JenisKelamin.PEREMPUAN,
                bidang_studi="Tafsir",
            )
            db.add_all([g1, g2])
            await db.flush()
            created_guru_ids.extend([g1.id, g2.id])

            s1 = Santri(
                user_id=u_santri1.id,
                nis=f"NIS-AC1-{tag}",
                nama_lengkap=f"Zaid Al-Farisi {tag}",
                jenis_kelamin=JenisKelamin.LAKI_LAKI,
                kelas_id=k1.id,
            )
            s2 = Santri(
                user_id=u_santri2.id,
                nis=f"NIS-AC2-{tag}",
                nama_lengkap=f"Umar Mukhtar {tag}",
                jenis_kelamin=JenisKelamin.LAKI_LAKI,
                kelas_id=k2.id,
            )
            db.add_all([s1, s2])
            await db.flush()
            created_santri_ids.extend([s1.id, s2.id])

            w1 = Wali(
                user_id=u_wali1.id,
                nama_lengkap=f"Haji Mansur {tag}",
                hubungan="Ayah",
                santri_id=s1.id,
            )
            db.add(w1)
            await db.flush()
            created_wali_ids.append(w1.id)

            j1 = Jadwal(
                guru_id=g1.id,
                mata_pelajaran_id=m1.id,
                kelas_id=k1.id,
                hari=HariEnum.SENIN,
                jam_mulai=time(7, 30),
                jam_selesai=time(9, 0),
                ruangan="R1",
            )
            j2 = Jadwal(
                guru_id=g2.id,
                mata_pelajaran_id=m2.id,
                kelas_id=k2.id,
                hari=HariEnum.SELASA,
                jam_mulai=time(9, 15),
                jam_selesai=time(10, 45),
                ruangan="R2",
            )
            db.add_all([j1, j2])
            await db.flush()
            created_jadwal_ids.extend([j1.id, j2.id])

            # Insert 2 historical records directly + 1 via POST API
            n2 = NilaiSantri(
                santri_id=s1.id,
                kelas_id=k1.id,
                mapel_id=m2.id,
                guru_id=g2.id,
                kategori_nilai="Nilai Ujian Semester 2",
                semester="Genap",
                tahun_ajaran="2025/2026",
                skor_nilai=78.0,
                keterangan="Evaluasi Tafsir Semester 2",
                tanggal=date(2026, 4, 15),
            )
            n3 = NilaiSantri(
                santri_id=s2.id,
                kelas_id=k2.id,
                mapel_id=m2.id,
                guru_id=g2.id,
                kategori_nilai="Nilai Mingguan",
                semester="Ganjil",
                tahun_ajaran="2026/2027",
                skor_nilai=68.0,
                keterangan="Evaluasi Mingguan 8B",
                tanggal=date(2026, 11, 5),
            )
            db.add_all([n2, n3])
            await db.flush()
            created_nilai_ids.extend([n2.id, n3.id])
            await db.commit()

        admin_token = create_access_token({"sub": str(u_admin.id), "role": "admin", "username": u_admin.username})
        guru1_token = create_access_token({"sub": str(u_guru1.id), "role": "guru", "username": u_guru1.username})
        santri1_token = create_access_token({"sub": str(u_santri1.id), "role": "santri", "username": u_santri1.username})
        wali1_token = create_access_token({"sub": str(u_wali1.id), "role": "wali", "username": u_wali1.username})

        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
            # 1) Guru 1 inputs grade via POST /api/v1/nilai/ using mata_pelajaran_id synonym
            post_res = await client.post(
                "/api/v1/nilai/",
                headers={"Authorization": f"Bearer {guru1_token}"},
                json={
                    "santri_id": s1.id,
                    "kelas_id": k1.id,
                    "mata_pelajaran_id": m1.id,
                    "kategori_nilai": "Nilai Ujian Semester 1",
                    "semester": "Ganjil",
                    "tahun_ajaran": "2026/2027",
                    "skor_nilai": 92.5,
                    "keterangan": "Sangat menguasai Nahwu",
                    "tanggal": "2026-10-15",
                },
            )
            assert post_res.status_code == 201, f"Expected 201, got {post_res.status_code}: {post_res.text}"
            created_id = post_res.json()["data"]["id"]
            created_nilai_ids.append(created_id)

            # 2) Admin read-only enforced on POST /api/v1/academic/grades
            admin_post = await client.post(
                "/api/v1/academic/grades",
                headers={"Authorization": f"Bearer {admin_token}"},
                json={
                    "santri_id": s1.id,
                    "mapel_id": m1.id,
                    "kategori_nilai": "Nilai Mingguan",
                    "skor_nilai": 90,
                    "tanggal": "2026-11-10",
                },
            )
            assert admin_post.status_code == 403, f"Admin must be read-only (403), got {admin_post.status_code}"

            # 3) Admin GET /api/v1/academic/grades filtered by our test tag -> checks all 3 JOINed records
            admin_get = await client.get(
                f"/api/v1/academic/grades?search={tag}",
                headers={"Authorization": f"Bearer {admin_token}"},
            )
            assert admin_get.status_code == 200, admin_get.text
            body = admin_get.json()
            assert body["success"] is True
            assert len(body["data"]) == 3, f"Expected 3 test records, got {len(body['data'])}"
            assert body["summary"]["tertinggi"] == 92.5
            assert body["summary"]["terendah"] == 68.0
            first_row = body["data"][0]
            for expected_key in (
                "nama_siswa",
                "nama_guru",
                "mata_pelajaran",
                "kelas_nama",
                "semester",
                "tahun_ajaran",
                "nilai_huruf",
                "nilai_display",
            ):
                assert expected_key in first_row, f"Missing key {expected_key} in grade item"

            # Verify columns & filter metadata
            assert "Nama Siswa" in body["columns"]
            assert "Nama Guru" in body["columns"]
            assert "Mata Pelajaran" in body["columns"]
            assert "Nilai (Angka/Huruf)" in body["columns"]
            assert len(body["filters"]["kelas_options"]) >= 2
            assert len(body["filters"]["mata_pelajaran_options"]) >= 2

            # 4) Combined filter test: kelas + semester + tahun_ajaran + mata_pelajaran
            filtered_get = await client.get(
                f"/api/v1/academic/grades?kelas={k1.id}&semester=ganjil&tahun_ajaran=2026/2027&mata_pelajaran={m1.id}",
                headers={"Authorization": f"Bearer {admin_token}"},
            )
            assert filtered_get.status_code == 200, filtered_get.text
            f_data = filtered_get.json()["data"]
            assert len(f_data) == 1, f"Expected 1 filtered record, got {len(f_data)}"
            assert f_data[0]["nama_siswa"] == f"Zaid Al-Farisi {tag}"
            assert f_data[0]["nama_guru"] == f"Ustadz Ahmad Fauzi {tag}"
            assert f_data[0]["mata_pelajaran"] == f"Nahwu Shorof {tag}"
            assert f_data[0]["nilai_display"] == "92.5 (A)"
            assert f_data[0]["semester"] == "Ganjil"
            assert f_data[0]["tahun_ajaran"] == "2026/2027"

            # 5) Filter by Genap 2025/2026 on /api/v1/nilai/ alias
            genap_get = await client.get(
                f"/api/v1/nilai/?semester=genap&tahun_ajaran=2025/2026&search={tag}",
                headers={"Authorization": f"Bearer {admin_token}"},
            )
            assert genap_get.status_code == 200, genap_get.text
            g_data = genap_get.json()["data"]
            assert len(g_data) == 1
            assert g_data[0]["nilai_display"] == "78 (B)"
            assert g_data[0]["semester"] == "Genap"

            # 6) RBAC: Santri only sees own 2 records; Wali only sees Zaid's 2 records; Guru1 only sees Zaid/Nahwu 1 record
            s_get = await client.get("/api/v1/academic/grades", headers={"Authorization": f"Bearer {santri1_token}"})
            assert s_get.status_code == 200
            assert len(s_get.json()["data"]) == 2
            assert all(item["santri_id"] == s1.id for item in s_get.json()["data"])

            w_get = await client.get("/api/v1/academic/grades", headers={"Authorization": f"Bearer {wali1_token}"})
            assert w_get.status_code == 200
            assert len(w_get.json()["data"]) == 2
            assert all(item["santri_id"] == s1.id for item in w_get.json()["data"])

            # Wali with role 'wali_santri' and missing/null kelas_id
            wali_santri_token = create_access_token({"sub": str(u_wali1.id), "role": "wali_santri", "username": u_wali1.username})
            ws_get = await client.get("/api/v1/academic/grades?kelas_id=&kelas=", headers={"Authorization": f"Bearer {wali_santri_token}"})
            assert ws_get.status_code == 200, f"Expected 200, got {ws_get.status_code}: {ws_get.text}"
            ws_body = ws_get.json()
            assert ws_body["success"] is True
            assert len(ws_body["data"]) == 2
            assert ws_body["metadata"]["kelas_nama"] == k1.nama_kelas
            assert all(item["santri_id"] == s1.id for item in ws_body["data"])

            # Wali accessing /api/v1/nilai/ endpoint without kelas_id
            ws_nilai = await client.get("/api/v1/nilai/", headers={"Authorization": f"Bearer {wali_santri_token}"})
            assert ws_nilai.status_code == 200, f"Expected 200, got {ws_nilai.status_code}: {ws_nilai.text}"
            assert len(ws_nilai.json()["data"]) == 2

            g1_get = await client.get("/api/v1/academic/grades", headers={"Authorization": f"Bearer {guru1_token}"})
            assert g1_get.status_code == 200
            assert len(g1_get.json()["data"]) == 1
            assert g1_get.json()["data"][0]["id"] == created_id

            # 7) PDF Export with active filters
            pdf_res = await client.get(
                f"/api/v1/academic/grades/export?format=pdf&kelas={k1.id}&semester=ganjil&tahun_ajaran=2026/2027&mata_pelajaran={m1.id}",
                headers={"Authorization": f"Bearer {admin_token}"},
            )
            assert pdf_res.status_code == 200, pdf_res.text
            assert "application/pdf" in pdf_res.headers.get("content-type", "")
            assert pdf_res.content.startswith(b"%PDF-1.")
            assert len(pdf_res.content) > 1500
            pdf_text = _extract_pdf_streams_text(pdf_res.content)
            assert f"Zaid Al-Farisi {tag}" in pdf_text
            assert f"Ustadz Ahmad Fauzi {tag}" in pdf_text
            assert f"Nahwu Shorof {tag}" in pdf_text
            assert "92.5 (A)" in pdf_text
            assert "RINGKASAN REKAP NILAI AKADEMIK" in pdf_text

            # 8) CSV Export with semester=ganjil & tahun_ajaran=2026/2027 (should contain 2 Ganjil rows, exclude Genap row)
            csv_res = await client.get(
                f"/api/v1/academic/grades/export?format=csv&semester=ganjil&tahun_ajaran=2026/2027&search={tag}",
                headers={"Authorization": f"Bearer {admin_token}"},
            )
            assert csv_res.status_code == 200, csv_res.text
            assert "text/csv" in csv_res.headers.get("content-type", "")
            csv_raw = csv_res.content.decode("utf-8-sig")
            parsed = list(csv.reader(io.StringIO(csv_raw)))
            flat_csv = "\n".join(",".join(row) for row in parsed)
            assert "Nama Siswa" in flat_csv
            assert "Nama Guru" in flat_csv
            assert "Mata Pelajaran" in flat_csv
            assert "Nilai (Angka/Huruf)" in flat_csv
            assert f"Zaid Al-Farisi {tag}" in flat_csv
            assert f"Umar Mukhtar {tag}" in flat_csv
            assert "Evaluasi Tafsir Semester 2" not in flat_csv

        print("[PASS] test_academic_grades_export.py: all academic reporting, SQL JOIN, RBAC, PDF, and CSV assertions passed!")

    finally:
        async with async_session() as db:
            if created_nilai_ids:
                await db.execute(delete(NilaiSantri).where(NilaiSantri.id.in_(created_nilai_ids)))
            if created_jadwal_ids:
                await db.execute(delete(Jadwal).where(Jadwal.id.in_(created_jadwal_ids)))
            if created_wali_ids:
                await db.execute(delete(Wali).where(Wali.id.in_(created_wali_ids)))
            if created_santri_ids:
                await db.execute(delete(Santri).where(Santri.id.in_(created_santri_ids)))
            if created_guru_ids:
                await db.execute(delete(Guru).where(Guru.id.in_(created_guru_ids)))
            if created_mapel_ids:
                await db.execute(delete(MataPelajaran).where(MataPelajaran.id.in_(created_mapel_ids)))
            if created_kelas_ids:
                await db.execute(delete(Kelas).where(Kelas.id.in_(created_kelas_ids)))
            if created_user_ids:
                await db.execute(delete(AuditLog).where(AuditLog.user_id.in_(created_user_ids)))
                await db.execute(delete(User).where(User.id.in_(created_user_ids)))
            await db.commit()


if __name__ == "__main__":
    asyncio.run(run_tests())
