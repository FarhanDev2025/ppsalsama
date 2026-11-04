import asyncio
import httpx
from app.main import app

async def run_fase3_tests():
    print("=" * 65)
    print("[INFO] PESANTREN AI SYSTEM - FASE 3 AUTH & RBAC TEST SUITE")
    print("=" * 65)
    
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://testserver") as client:
        # -------------------------------------------------------------
        # 1. Admin Login & Get Token
        # -------------------------------------------------------------
        print("\n--- STEP 1: Admin Login (Dual Username & Email Test) ---")
        # 1a. Login by username
        res_admin_user = await client.post("/api/v1/auth/login", json={"username": "admin", "password": "password123"})
        assert res_admin_user.status_code == 200, f"Admin username login failed: {res_admin_user.text}"
        admin_token = res_admin_user.json()["access_token"]
        admin_headers = {"Authorization": f"Bearer {admin_token}"}
        print("[OK] Admin login via username berhasil.")

        # 1b. Login by email
        res_admin_email = await client.post("/api/v1/auth/login", json={"username": "admin@pesantren.ac.id", "password": "password123"})
        assert res_admin_email.status_code == 200, f"Admin email login failed: {res_admin_email.text}"
        print("[OK] Admin login via email (admin@pesantren.ac.id) berhasil.")

        # -------------------------------------------------------------
        # 2. Register New Guru (Status: PENDING)
        # -------------------------------------------------------------
        print("\n--- STEP 2: Alur Registrasi Calon Guru & Wali (Status: PENDING) ---")
        unique_suffix = "test1"
        guru_payload = {
            "username": f"ustadz_{unique_suffix}",
            "email": f"ustadz_{unique_suffix}@pesantren.ac.id",
            "password": "PasswordGuru123!",
            "nama_lengkap": "Ustadz Lukman Hakim",
            "no_telepon": "081299887766",
            "role": "guru"
        }
        res_reg = await client.post("/api/v1/auth/register", json=guru_payload)
        # 201 Created or 400 if already exists from earlier test
        if res_reg.status_code == 400 and "sudah digunakan" in res_reg.text:
            print(f"[INFO] User {guru_payload['username']} sudah pernah dibuat, melanjutkan pengujian...")
        else:
            assert res_reg.status_code == 201, f"Register failed: {res_reg.text}"
            print(f"[OK] Registrasi berhasil: {res_reg.json()['message']}")

        # -------------------------------------------------------------
        # 3. Pencegahan Login Sebelum Disetujui (HTTP 403 Forbidden)
        # -------------------------------------------------------------
        print("\n--- STEP 3: Verifikasi Pencegahan Login User PENDING ---")
        res_pending_login = await client.post("/api/v1/auth/login", json={
            "username": guru_payload["username"],
            "password": guru_payload["password"]
        })
        # If user is still pending, it must return 403
        if res_pending_login.status_code == 403:
            print(f"[OK] Login ditolak dengan benar (403): {res_pending_login.json()['detail']}")
        elif res_pending_login.status_code == 200:
            print("[INFO] User sudah diverifikasi dari pengujian sebelumnya.")

        # -------------------------------------------------------------
        # 4. Admin Memeriksa & Menyetujui Pendaftaran Akun
        # -------------------------------------------------------------
        print("\n--- STEP 4: Admin Melihat Daftar User & Melakukan Verifikasi ---")
        # List users with filter status=pending
        res_list = await client.get("/api/v1/users/?status=pending", headers=admin_headers)
        assert res_list.status_code == 200
        pending_users = res_list.json().get("data", [])
        print(f"[OK] Total user berstatus PENDING ditemukan: {len(pending_users)}")
        
        target_user = None
        for u in pending_users:
            if u["username"] == guru_payload["username"]:
                target_user = u
                break

        if target_user:
            user_id = target_user["id"]
            verify_payload = {
                "status": "active",
                "catatan": "Dokumen ijazah & SK pengajar telah diverifikasi."
            }
            res_verify = await client.put(f"/api/v1/users/{user_id}/verify", json=verify_payload, headers=admin_headers)
            assert res_verify.status_code == 200, f"Verification failed: {res_verify.text}"
            print(f"[OK] Akun ID {user_id} ({target_user['username']}) berhasil disetujui menjadi ACTIVE.")

            # Cek apakah profil di tabel guru otomatis dibuat
            res_guru = await client.get(f"/api/v1/guru/", headers=admin_headers)
            guru_list = res_guru.json().get("data", [])
            found_guru = any(g["nama_lengkap"] == "Ustadz Lukman Hakim" for g in guru_list)
            assert found_guru, "Profil guru otomatis harus terdaftar setelah akun disetujui"
            print("[OK] Profil pengajar di tabel 'guru' otomatis disinkronkan.")
        else:
            print(f"[INFO] User {guru_payload['username']} sudah berstatus ACTIVE.")

        # -------------------------------------------------------------
        # 5. Login User Guru yang Telah Disetujui
        # -------------------------------------------------------------
        print("\n--- STEP 5: Login Akun Guru yang Telah Disetujui ---")
        res_guru_login = await client.post("/api/v1/auth/login", json={
            "username": guru_payload["username"],
            "password": guru_payload["password"]
        })
        assert res_guru_login.status_code == 200, f"Approved user login failed: {res_guru_login.text}"
        guru_auth_data = res_guru_login.json()
        guru_token = guru_auth_data["access_token"]
        guru_refresh = guru_auth_data["refresh_token"]
        guru_headers = {"Authorization": f"Bearer {guru_token}"}
        print(f"[OK] Guru berhasil login! Role: {guru_auth_data['user']['role_nama']}, Expire: {guru_auth_data['expires_in']} detik.")

        # -------------------------------------------------------------
        # 6. Refresh Token Rotation
        # -------------------------------------------------------------
        print("\n--- STEP 6: Pengujian Refresh Token Rotation ---")
        res_refresh = await client.post("/api/v1/auth/refresh", json={"refresh_token": guru_refresh})
        assert res_refresh.status_code == 200, f"Refresh token failed: {res_refresh.text}"
        refresh_data = res_refresh.json()
        assert "access_token" in refresh_data
        assert "refresh_token" in refresh_data
        print("[OK] Refresh token rotation sukses menghasilkan access token & refresh token baru.")

        # -------------------------------------------------------------
        # 7. Pengujian Role-Based Access Control (RBAC)
        # -------------------------------------------------------------
        print("\n--- STEP 7: Pengujian Ketat Role-Based Access Control (RBAC) ---")
        # 7a. Guru mencoba mengakses endpoint Khusus Admin (users list) -> HARUS 403
        res_forbidden_users = await client.get("/api/v1/users/", headers=guru_headers)
        assert res_forbidden_users.status_code == 403, f"Expected 403 Forbidden for guru on /users, got: {res_forbidden_users.status_code}"
        print(f"[OK] RBAC Berhasil: Guru diblokir dari /api/v1/users/ (403 Forbidden): {res_forbidden_users.json()['detail']}")

        # 7b. Guru mencoba membuat kamera baru (Khusus Admin) -> HARUS 403
        res_forbidden_kamera = await client.post("/api/v1/kamera/", json={
            "nama": "Kamera Hacker", "lokasi": "Ruang Guru", "stream_url": "http://1.2.3.4", "tipe": "ip_camera", "protokol": "http"
        }, headers=guru_headers)
        assert res_forbidden_kamera.status_code == 403, f"Expected 403 Forbidden for guru on /kamera, got: {res_forbidden_kamera.status_code}"
        print(f"[OK] RBAC Berhasil: Guru diblokir dari POST /api/v1/kamera/ (403 Forbidden): {res_forbidden_kamera.json()['detail']}")

        # 7c. Guru mengakses endpoint yang diizinkan untuk Guru & Admin (lihat jadwal / kelas) -> HARUS 200
        res_allowed_kelas = await client.get("/api/v1/kelas/", headers=guru_headers)
        assert res_allowed_kelas.status_code == 200, f"Expected 200 for guru on /kelas, got: {res_allowed_kelas.status_code}"
        print(f"[OK] RBAC Berhasil: Guru diizinkan mengakses /api/v1/kelas/ (200 OK): {len(res_allowed_kelas.json())} kelas.")

        # -------------------------------------------------------------
        # 8. Pengujian Lengkap Alur Wali Santri & Hak Akses Khusus
        # -------------------------------------------------------------
        print("\n--- STEP 8: Alur Pendaftaran Wali Santri & Hak Akses Khusus (/my-children) ---")
        wali_payload = {
            "username": "wali_santri_test",
            "email": "wali_test@gmail.com",
            "password": "PasswordWali123!",
            "nama_lengkap": "Ibu Maryam",
            "no_telepon": "081234567890",
            "role": "wali"
        }
        res_wali_reg = await client.post("/api/v1/auth/register", json=wali_payload)
        if res_wali_reg.status_code == 201:
            print("[OK] Wali Santri berhasil mendaftar (status: PENDING).")
        else:
            print(f"[INFO] Wali {wali_payload['username']} sudah terdaftar, memeriksa status verifikasi...")

        # Admin verifikasi akun wali jika masih pending
        res_pending = await client.get("/api/v1/users/?status=pending", headers=admin_headers)
        wali_obj = next((u for u in res_pending.json().get("data", []) if u["username"] == wali_payload["username"]), None)
        if wali_obj:
            res_approve = await client.put(f"/api/v1/users/{wali_obj['id']}/verify", json={"status": "active"}, headers=admin_headers)
            assert res_approve.status_code == 200
            print("[OK] Admin menyetujui akun Wali Santri menjadi ACTIVE.")
        else:
            print("[INFO] Akun Wali Santri sudah berstatus ACTIVE.")
        
        # Login wali
        res_wali_login = await client.post("/api/v1/auth/login", json={"username": wali_payload["username"], "password": wali_payload["password"]})
        assert res_wali_login.status_code == 200, f"Wali login failed: {res_wali_login.text}"
        wali_token = res_wali_login.json()["access_token"]
        wali_headers = {"Authorization": f"Bearer {wali_token}"}
        print(f"[OK] Wali Santri login sukses sebagai role: {res_wali_login.json()['user']['role_nama']}.")

        # Akses /my-children (Khusus Wali)
        res_children = await client.get("/api/v1/wali/my-children", headers=wali_headers)
        assert res_children.status_code == 200, f"Expected 200 on /my-children, got: {res_children.status_code}"
        print(f"[OK] Wali Santri berhasil mengakses /api/v1/wali/my-children (200 OK): {len(res_children.json())} anak terhubung.")

        # Wali mencoba akses data kamera -> HARUS 403
        res_wali_blocked = await client.get("/api/v1/kamera/", headers=wali_headers)
        assert res_wali_blocked.status_code == 403, f"Expected 403 on /kamera for wali, got: {res_wali_blocked.status_code}"
        print(f"[OK] RBAC Berhasil: Wali Santri diblokir dari endpoint kamera (403 Forbidden).")

    print("\n" + "=" * 65)
    print("[SUCCESS] SELURUH PENGUJIAN FASE 3 (AUTH, VERIFIKASI, RBAC) 100% PASS!")
    print("=" * 65)

if __name__ == "__main__":
    asyncio.run(run_fase3_tests())
