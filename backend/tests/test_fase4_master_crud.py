"""
Pesantren AI System - Fase 4 Master Data Integration Test Suite
Tests CRUD operations, validations, conflict detections, and RBAC for:
- Santri
- Guru
- Wali & Relasi Wali-Santri
- Kelas
- Mata Pelajaran
- Jadwal Belajar
- Kamera CCTV
"""
import asyncio
import httpx
from datetime import time
from app.main import app

async def run_fase4_tests():
    print("=" * 70)
    print("[INFO] PESANTREN AI SYSTEM - FASE 4 MASTER DATA CRUD & RBAC TEST")
    print("=" * 70)

    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://testserver") as client:
        # =====================================================================
        # 1. SETUP AUTHENTICATION (ADMIN, GURU, WALI)
        # =====================================================================
        print("\n--- STEP 1: Autentikasi Pengguna Multi-Role ---")
        
        # 1a. Admin
        res_admin = await client.post("/api/v1/auth/login", json={"username": "admin", "password": "password123"})
        assert res_admin.status_code == 200, f"Admin login failed: {res_admin.text}"
        admin_token = res_admin.json()["access_token"]
        admin_headers = {"Authorization": f"Bearer {admin_token}"}
        print("[OK] Admin terautentikasi.")

        # 1b. Guru
        res_guru = await client.post("/api/v1/auth/login", json={"username": "ustadz_test1", "password": "PasswordGuru123!"})
        if res_guru.status_code != 200:
            # Fallback to seed guru
            res_guru = await client.post("/api/v1/auth/login", json={"username": "guru1", "password": "password123"})
        assert res_guru.status_code == 200, f"Guru login failed: {res_guru.text}"
        guru_token = res_guru.json()["access_token"]
        guru_headers = {"Authorization": f"Bearer {guru_token}"}
        print("[OK] Guru terautentikasi.")

        # 1c. Wali
        res_wali = await client.post("/api/v1/auth/login", json={"username": "wali_santri_test", "password": "PasswordWali123!"})
        if res_wali.status_code != 200:
            # Fallback to seed wali
            res_wali = await client.post("/api/v1/auth/login", json={"username": "wali1", "password": "password123"})
        assert res_wali.status_code == 200, f"Wali login failed: {res_wali.text}"
        wali_token = res_wali.json()["access_token"]
        wali_headers = {"Authorization": f"Bearer {wali_token}"}
        print("[OK] Wali Santri terautentikasi.")

        # =====================================================================
        # 2. KELAS CRUD
        # =====================================================================
        print("\n--- STEP 2: Pengujian CRUD Kelas & Proteksi RBAC ---")
        # 2a. Wali mencoba membuat kelas -> HARUS 403
        res_forbidden_kelas = await client.post("/api/v1/kelas/", json={"nama_kelas": "Kelas Ilegal", "tingkat": "10"}, headers=wali_headers)
        assert res_forbidden_kelas.status_code == 403, f"Expected 403 for wali on POST /kelas, got: {res_forbidden_kelas.status_code}"
        print("[OK] RBAC Berhasil: Wali dilarang membuat kelas (403 Forbidden).")

        # 2b. Admin membuat kelas baru
        kelas_payload = {"nama_kelas": "10-IPA-TEST", "tingkat": "10", "kapasitas": 30, "ruangan": "Ruang A-101"}
        res_create_kelas = await client.post("/api/v1/kelas/", json=kelas_payload, headers=admin_headers)
        if res_create_kelas.status_code == 400 and "sudah digunakan" in res_create_kelas.text:
            # Cari ID kelas jika sudah ada
            res_list_k = await client.get("/api/v1/kelas/?search=10-IPA-TEST", headers=admin_headers)
            test_kelas_id = res_list_k.json()["data"][0]["id"]
            print(f"[INFO] Kelas {kelas_payload['nama_kelas']} sudah ada dengan ID {test_kelas_id}.")
        else:
            assert res_create_kelas.status_code == 201, f"Failed create kelas: {res_create_kelas.text}"
            test_kelas_id = res_create_kelas.json()["id"]
            print(f"[OK] Admin berhasil membuat kelas: {kelas_payload['nama_kelas']} (ID: {test_kelas_id}).")

        # 2c. Guru membaca daftar kelas
        res_get_kelas = await client.get(f"/api/v1/kelas/{test_kelas_id}", headers=guru_headers)
        assert res_get_kelas.status_code == 200, f"Guru read kelas failed: {res_get_kelas.text}"
        print(f"[OK] Guru berhasil membaca detail kelas {res_get_kelas.json()['nama_kelas']}.")

        # 2d. Admin update kelas
        res_update_k = await client.put(f"/api/v1/kelas/{test_kelas_id}", json={"kapasitas": 35}, headers=admin_headers)
        assert res_update_k.status_code == 200
        assert res_update_k.json()["kapasitas"] == 35
        print("[OK] Admin berhasil memperbarui kapasitas kelas menjadi 35.")

        # =====================================================================
        # 3. MATA PELAJARAN CRUD
        # =====================================================================
        print("\n--- STEP 3: Pengujian CRUD Mata Pelajaran ---")
        mapel_payload = {"kode": "MP-FIQ-TEST", "nama": "Fiqih Lanjutan Test", "deskripsi": "Kajian kitab Fiqih"}
        res_create_mapel = await client.post("/api/v1/mata-pelajaran/", json=mapel_payload, headers=admin_headers)
        if res_create_mapel.status_code == 400 and "sudah digunakan" in res_create_mapel.text:
            res_list_m = await client.get("/api/v1/mata-pelajaran/?search=MP-FIQ-TEST", headers=admin_headers)
            test_mapel_id = res_list_m.json()["data"][0]["id"]
            print(f"[INFO] Mapel {mapel_payload['kode']} sudah ada dengan ID {test_mapel_id}.")
        else:
            assert res_create_mapel.status_code == 201, f"Failed create mapel: {res_create_mapel.text}"
            test_mapel_id = res_create_mapel.json()["id"]
            print(f"[OK] Admin berhasil membuat mata pelajaran: {mapel_payload['nama']} (ID: {test_mapel_id}).")

        # Cek duplikasi kode mapel
        res_dup_mapel = await client.post("/api/v1/mata-pelajaran/", json=mapel_payload, headers=admin_headers)
        assert res_dup_mapel.status_code == 400, "Harus menolak kode mapel duplikat"
        print("[OK] Validasi keunikan kode mata pelajaran berhasil.")

        # Guru membaca daftar mapel
        res_list_mapel = await client.get("/api/v1/mata-pelajaran/", headers=guru_headers)
        assert res_list_mapel.status_code == 200
        print(f"[OK] Guru berhasil membaca daftar mata pelajaran (Total: {res_list_mapel.json()['pagination']['total']}).")

        # =====================================================================
        # 4. SANTRI CRUD & ROSTER
        # =====================================================================
        print("\n--- STEP 4: Pengujian CRUD Santri & Roster Kelas ---")
        santri_payload = {
            "nis": "NIS-TEST-8888",
            "nama_lengkap": "Ahmad Fauzi Test",
            "jenis_kelamin": "laki-laki",
            "tempat_lahir": "Surabaya",
            "tanggal_lahir": "2008-05-15",
            "alamat": "Jl. Pesantren No. 12",
            "kelas_id": test_kelas_id
        }
        res_create_s = await client.post("/api/v1/santri/", json=santri_payload, headers=admin_headers)
        if res_create_s.status_code == 400 and "sudah terdaftar" in res_create_s.text:
            res_list_s = await client.get(f"/api/v1/santri/?search={santri_payload['nis']}", headers=admin_headers)
            test_santri_id = res_list_s.json()["data"][0]["id"]
            print(f"[INFO] Santri {santri_payload['nis']} sudah ada dengan ID {test_santri_id}.")
        else:
            assert res_create_s.status_code == 201, f"Failed create santri: {res_create_s.text}"
            test_santri_id = res_create_s.json()["id"]
            print(f"[OK] Admin berhasil membuat santri: {santri_payload['nama_lengkap']} (ID: {test_santri_id}).")

        # Cek NIS duplikat -> 400
        res_dup_s = await client.post("/api/v1/santri/", json=santri_payload, headers=admin_headers)
        assert res_dup_s.status_code == 400, "Harus menolak NIS duplikat"
        print("[OK] Validasi keunikan NIS santri berhasil (400 Bad Request).")

        # Guru cek roster kelas via /by-kelas/{kelas_id}
        res_roster = await client.get(f"/api/v1/santri/by-kelas/{test_kelas_id}", headers=guru_headers)
        assert res_roster.status_code == 200
        found_in_roster = any(s["id"] == test_santri_id for s in res_roster.json()["data"])
        assert found_in_roster, "Santri harus muncul dalam roster kelasnya"
        print(f"[OK] Guru berhasil memeriksa roster kelas (Total santri di kelas: {res_roster.json()['total']}).")

        # Guru mencoba menghapus santri -> HARUS 403
        res_forbid_del_s = await client.delete(f"/api/v1/santri/{test_santri_id}", headers=guru_headers)
        assert res_forbid_del_s.status_code == 403
        print("[OK] RBAC Berhasil: Guru diblokir dari menghapus santri (403 Forbidden).")

        # =====================================================================
        # 5. GURU CRUD
        # =====================================================================
        print("\n--- STEP 5: Pengujian CRUD Guru/Pengajar ---")
        guru_create_payload = {
            "nip": "NIP-TEST-9988",
            "nama_lengkap": "Ustadz Zaid Al-Faqih",
            "jenis_kelamin": "laki-laki",
            "bidang_studi": "Fiqih & Ushul Fiqih",
            "no_telepon": "081233445566"
        }
        res_create_g = await client.post("/api/v1/guru/", json=guru_create_payload, headers=admin_headers)
        if res_create_g.status_code == 400 and "sudah digunakan" in res_create_g.text:
            res_list_g = await client.get("/api/v1/guru/?search=NIP-TEST-9988", headers=admin_headers)
            test_guru_id = res_list_g.json()["data"][0]["id"]
            print(f"[INFO] Guru {guru_create_payload['nip']} sudah ada dengan ID {test_guru_id}.")
        else:
            assert res_create_g.status_code == 201, f"Failed create guru: {res_create_g.text}"
            test_guru_id = res_create_g.json()["id"]
            print(f"[OK] Admin berhasil membuat data guru: {guru_create_payload['nama_lengkap']} (ID: {test_guru_id}).")

        # Guru dan Admin dapat melihat guru by ID
        res_get_g = await client.get(f"/api/v1/guru/{test_guru_id}", headers=guru_headers)
        assert res_get_g.status_code == 200
        print(f"[OK] Detail Guru berhasil diakses: {res_get_g.json()['nama_lengkap']}.")

        # =====================================================================
        # 6. WALI & RELASI WALI-SANTRI
        # =====================================================================
        print("\n--- STEP 6: Pengujian Relasi Wali-Santri & Endpoint /my-children ---")
        # Cari user id wali
        res_me_wali = await client.get("/api/v1/wali/my-children", headers=wali_headers)
        assert res_me_wali.status_code == 200
        print(f"[OK] Wali Santri memanggil /my-children (Jumlah anak terhubung awal: {res_me_wali.json()['total']}).")

        # Hubungkan wali ke santri baru
        wali_link_payload = {
            "santri_id": test_santri_id,
            "nama_lengkap": "Bapak Sulaiman Test",
            "hubungan": "Ayah Kandung",
            "no_telepon": "081122334455"
        }
        res_link = await client.post("/api/v1/wali/", json=wali_link_payload, headers=wali_headers)
        if res_link.status_code == 400 and "sudah terhubung" in res_link.text:
            print("[INFO] Relasi Wali-Santri sudah terdaftar sebelumnya.")
        else:
            assert res_link.status_code == 201, f"Link wali-santri failed: {res_link.text}"
            test_wali_id = res_link.json()["id"]
            print(f"[OK] Wali berhasil menghubungkan diri dengan santri ID {test_santri_id}.")

        # Cek /my-children setelah terhubung
        res_me_wali_after = await client.get("/api/v1/wali/my-children", headers=wali_headers)
        assert res_me_wali_after.status_code == 200
        has_child = any(c["santri_id"] == test_santri_id for c in res_me_wali_after.json()["data"])
        assert has_child, "Santri yang baru dihubungkan harus muncul di /my-children"
        print("[OK] Verifikasi /my-children berhasil: Anak baru tercatat dalam asuhan wali.")

        # Cek /by-santri/{santri_id} oleh guru
        res_wali_by_s = await client.get(f"/api/v1/wali/by-santri/{test_santri_id}", headers=guru_headers)
        assert res_wali_by_s.status_code == 200
        assert len(res_wali_by_s.json()["data"]) >= 1
        print(f"[OK] Guru berhasil melihat kontak wali santri (Total: {len(res_wali_by_s.json()['data'])} wali).")

        # =====================================================================
        # 7. JADWAL BELAJAR & CONFLICT DETECTION (GURU, ROOM, CLASS)
        # =====================================================================
        print("\n--- STEP 7: Pengujian Jadwal Belajar & Conflict Detection Cerdas ---")
        jadwal_base = {
            "guru_id": test_guru_id,
            "mata_pelajaran_id": test_mapel_id,
            "kelas_id": test_kelas_id,
            "hari": "jumat",
            "jam_mulai": "13:00:00",
            "jam_selesai": "14:30:00",
            "ruangan": "Ruang Lab-A"
        }
        res_create_j = await client.post("/api/v1/jadwal/", json=jadwal_base, headers=admin_headers)
        if res_create_j.status_code == 400 and "Konflik" in res_create_j.text:
            print("[INFO] Jadwal dasar sudah ada di database, melanjutkan tes konflik...")
        else:
            assert res_create_j.status_code == 201, f"Failed create jadwal: {res_create_j.text}"
            test_jadwal_id = res_create_j.json()["id"]
            print(f"[OK] Admin berhasil membuat jadwal dasar: Jumat 13:00-14:30 di Ruang Lab-A.")

        # 7a. Uji Tabrakan Jadwal GURU (Guru yang sama di jam bertabrakan 13:30-15:00)
        jadwal_conflict_guru = {
            "guru_id": test_guru_id,
            "mata_pelajaran_id": test_mapel_id,
            "kelas_id": 1, # kelas lain
            "hari": "jumat",
            "jam_mulai": "13:30:00",
            "jam_selesai": "15:00:00",
            "ruangan": "Ruang Lain"
        }
        res_conf_g = await client.post("/api/v1/jadwal/", json=jadwal_conflict_guru, headers=admin_headers)
        assert res_conf_g.status_code == 400, f"Expected 400 conflict, got: {res_conf_g.status_code}"
        assert "Konflik Pengajar" in res_conf_g.json()["detail"]
        print(f"[OK] Conflict Detector 1 Sukses: Tabrakan jam Guru ditolak -> '{res_conf_g.json()['detail']}'")

        # 7b. Uji Tabrakan Jadwal RUANGAN (Ruangan yang sama di jam bertabrakan 14:00-15:30)
        jadwal_conflict_room = {
            "guru_id": 1, # guru lain (bebas hari jumat siang)
            "mata_pelajaran_id": test_mapel_id,
            "kelas_id": 1, # kelas lain
            "hari": "jumat",
            "jam_mulai": "14:00:00",
            "jam_selesai": "15:30:00",
            "ruangan": "Ruang Lab-A"
        }
        res_conf_r = await client.post("/api/v1/jadwal/", json=jadwal_conflict_room, headers=admin_headers)
        assert res_conf_r.status_code == 400, f"Expected 400 conflict, got: {res_conf_r.status_code}"
        assert "Konflik Ruangan" in res_conf_r.json()["detail"]
        print(f"[OK] Conflict Detector 2 Sukses: Tabrakan penggunaan Ruangan ditolak -> '{res_conf_r.json()['detail']}'")

        # 7c. Uji Tabrakan Jadwal KELAS (Kelas yang sama di jam bertabrakan 13:00-14:00)
        jadwal_conflict_k = {
            "guru_id": 1, # guru lain
            "mata_pelajaran_id": test_mapel_id,
            "kelas_id": test_kelas_id, # kelas sama
            "hari": "jumat",
            "jam_mulai": "13:00:00",
            "jam_selesai": "14:00:00",
            "ruangan": "Ruang C-303" # ruang lain
        }
        res_conf_k = await client.post("/api/v1/jadwal/", json=jadwal_conflict_k, headers=admin_headers)
        assert res_conf_k.status_code == 400, f"Expected 400 conflict, got: {res_conf_k.status_code}"
        assert "Konflik Kelas" in res_conf_k.json()["detail"]
        print(f"[OK] Conflict Detector 3 Sukses: Tabrakan jadwal Kelas ditolak -> '{res_conf_k.json()['detail']}'")

        # =====================================================================
        # 8. KAMERA CCTV CRUD & STATUS
        # =====================================================================
        print("\n--- STEP 8: Pengujian Konfigurasi Kamera CCTV & RBAC ---")
        # 8a. Guru mencoba mengakses kamera -> HARUS 403
        res_forbid_cam = await client.get("/api/v1/kamera/", headers=guru_headers)
        assert res_forbid_cam.status_code == 403
        print("[OK] RBAC Berhasil: Guru dilarang mengakses modul CCTV (403 Forbidden).")

        # 8b. Admin membuat konfigurasi kamera baru
        kamera_payload = {
            "nama": "Kamera Gerbang Utama Test",
            "lokasi": "Pintu Gerbang Utama Pesantren",
            "stream_url": "http://192.168.1.100:8080/video",
            "tipe": "ip_camera",
            "protokol": "http",
            "resolution_width": 1920,
            "resolution_height": 1080,
            "fps": 30
        }
        res_create_cam = await client.post("/api/v1/kamera/", json=kamera_payload, headers=admin_headers)
        assert res_create_cam.status_code == 201, f"Failed create kamera: {res_create_cam.text}"
        test_cam_id = res_create_cam.json()["id"]
        print(f"[OK] Admin berhasil mendaftarkan kamera CCTV baru: {kamera_payload['nama']} (ID: {test_cam_id}).")

        # 8c. Admin mengecek status kamera
        res_status_cam = await client.get(f"/api/v1/kamera/{test_cam_id}/status", headers=admin_headers)
        assert res_status_cam.status_code == 200
        assert res_status_cam.json()["status"] in ("active", "inactive", "error")
        print(f"[OK] Status kamera berhasil dicek: {res_status_cam.json()['status']}.")

        # 8d. Admin menghapus kamera pengujian
        res_del_cam = await client.delete(f"/api/v1/kamera/{test_cam_id}", headers=admin_headers)
        assert res_del_cam.status_code == 200
        print("[OK] Kamera pengujian berhasil dihapus (cleanup).")

    print("\n" + "=" * 70)
    print("[SUCCESS] SELURUH PENGUJIAN FASE 4 (DATA MASTER & RBAC) 100% PASS!")
    print("=" * 70)

if __name__ == "__main__":
    asyncio.run(run_fase4_tests())
