"""
Test Script: Authentication Revision & Approval Flow
1. Register user without OTP -> is_approved=False, status=pending, message='Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.'
2. Login attempt by unapproved user -> HTTP 403 'Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok.'
3. Admin login -> View pending queue -> Approve user (is_approved=True)
4. Approved user login -> HTTP 200 OK
5. Forgot Password -> OTP generation -> Verify OTP -> Reset Password -> Login with new password
"""
import sys
import os

if sys.stdout.encoding != 'utf-8':
    try:
        sys.stdout.reconfigure(encoding='utf-8', errors='replace')
        sys.stderr.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass

CURRENT_DIR = os.path.dirname(os.path.abspath(__file__))
BACKEND_DIR = os.path.dirname(CURRENT_DIR)
sys.path.insert(0, BACKEND_DIR)

import asyncio
from httpx import AsyncClient, ASGITransport
from app.main import app
from app.core.database import async_session
from app.models.models import User
from sqlalchemy import select, text


async def main():
    print("=" * 70)
    print("🧪 MEMULAI PENGUJIAN OTOMATIS: ALUR AUTENTIKASI, APPROVAL & LUPA PASSWORD")
    print("=" * 70)

    # Bersihkan user test jika sudah ada sebelumnya
    async with async_session() as db:
        res = await db.execute(select(User).where(User.email == "ustadz.ahmad@pesantren.id"))
        existing = res.scalars().first()
        if existing:
            await db.execute(text("DELETE FROM guru WHERE user_id = :uid"), {"uid": existing.id})
            await db.execute(text("DELETE FROM notifikasi WHERE user_id = :uid"), {"uid": existing.id})
            await db.execute(text("DELETE FROM audit_log WHERE user_id = :uid"), {"uid": existing.id})
            await db.execute(text("DELETE FROM users WHERE id = :uid"), {"uid": existing.id})
            await db.commit()

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://testserver") as client:
        # TEST 1: Registrasi User Baru (Guru tanpa no hp wali)
        print("\n[TEST 1] Registrasi Pendaftar Baru (Guru Tanpa No HP Wali)...")
        reg_payload = {
            "email": "ustadz.ahmad@pesantren.id",
            "password": "PasswordUstadz123!",
            "full_name": "Ustadz Ahmad Al-Faruq",
            "role": "guru",
            "phone": "081298765432",
            "nomor_hp_wali": None,
            "tanggal_lahir": "1988-04-12",
            "identitas_id": "NIP-2024001"
        }
        res_reg = await client.post("/api/v1/auth/register", json=reg_payload)
        print(f"Status Register: {res_reg.status_code}")
        assert res_reg.status_code == 201, f"Register failed: {res_reg.text}"
        reg_data = res_reg.json()
        print(f"Response: {reg_data}")
        expected_msg = "Pendaftaran berhasil. Silakan tunggu persetujuan dari Admin Pondok."
        assert expected_msg in reg_data.get("message", ""), "Pesan registrasi tidak sesuai spesifikasi!"
        
        async with async_session() as db:
            result = await db.execute(select(User).where(User.email == "ustadz.ahmad@pesantren.id"))
            created_user = result.scalars().first()
            assert created_user is not None, "User baru tidak tersimpan di database!"
            new_user_id = created_user.id
            assert created_user.is_approved is False, "Status is_approved pendaftar baru harus False!"
            assert created_user.status == "pending", "Status user baru harus pending!"
        print(f"✅ TEST 1 LULUS: Registrasi berhasil (ID: {new_user_id}) dengan is_approved=False & tanpa OTP.")

        # TEST 2: Coba Login Sebelum Disetujui
        print("\n[TEST 2] Percobaan Login Akun Pending (Sebelum Persetujuan Admin)...")
        res_login_fail = await client.post(
            "/api/v1/auth/login",
            json={"login_identifier": "ustadz.ahmad@pesantren.id", "password": "PasswordUstadz123!"}
        )
        print(f"Status Login: {res_login_fail.status_code}")
        print(f"Response Error: {res_login_fail.text}")
        assert res_login_fail.status_code == 403, "Login akun unapproved harus mengembalikan HTTP 403 Forbidden!"
        assert expected_msg in res_login_fail.text, "Pesan error login harus menginformasikan tunggu persetujuan admin!"
        print("✅ TEST 2 LULUS: Login mutlak ditolak sebelum akun disetujui.")

        # TEST 3: Login Admin & Approval Akun
        print("\n[TEST 3] Admin Login & Menyetujui Akun dari Antrean Approval...")
        res_admin = await client.post(
            "/api/v1/auth/login",
            json={"login_identifier": "admin", "password": "password123"}
        )
        assert res_admin.status_code == 200, f"Admin login gagal: {res_admin.text}"
        admin_data = res_admin.json()
        token = admin_data.get("data", {}).get("access_token") or admin_data.get("access_token")
        admin_headers = {"Authorization": f"Bearer {token}"}
        print("   ✅ Admin berhasil login!")

        # Cek list user pending
        res_users = await client.get("/api/v1/users/?status=pending", headers=admin_headers)
        assert res_users.status_code == 200, f"Gagal get pending users: {res_users.text}"
        resp_json = res_users.json()
        users_list = resp_json.get("data", resp_json) if isinstance(resp_json, dict) else resp_json
        print(f"   Jumlah pendaftar pending: {len(users_list)}")
        pending_match = next((u for u in users_list if u["id"] == new_user_id), None)
        assert pending_match is not None, "Pendaftar baru tidak ditemukan di antrean pending!"
        name_display = pending_match.get('nama_lengkap') or pending_match.get('full_name')
        print(f"   Ditemukan di antrean: {name_display} | Role: {pending_match['role']} | Approved: {pending_match['is_approved']}")

        # Admin Approve User
        print(f"   Menyetujui pendaftar ID {new_user_id}...")
        res_approve = await client.put(
            f"/api/v1/users/{new_user_id}/verify",
            json={"status": "active"},
            headers=admin_headers
        )
        assert res_approve.status_code == 200, f"Gagal approve user: {res_approve.text}"
        print(f"   Response Approve: {res_approve.json()}")
        
        async with async_session() as db:
            result = await db.execute(select(User).where(User.id == new_user_id))
            approved_user = result.scalars().first()
            assert approved_user.is_approved is True, "is_approved harus True setelah disetujui!"
            assert approved_user.status == "active", "status harus active setelah disetujui!"
            print(f"   ✅ Akun berhasil disetujui! is_approved={approved_user.is_approved}, status={approved_user.status}")
        print("✅ TEST 3 LULUS: Admin berhasil menyetujui akun dari antrean.")

        # TEST 4: Login Pengguna Setelah Disetujui
        print("\n[TEST 4] Login Akun Setelah Disetujui Admin...")
        res_login_ok = await client.post(
            "/api/v1/auth/login",
            json={"login_identifier": "ustadz.ahmad@pesantren.id", "password": "PasswordUstadz123!"}
        )
        print(f"Status Login: {res_login_ok.status_code}")
        assert res_login_ok.status_code == 200, f"Login setelah disetujui gagal: {res_login_ok.text}"
        user_auth = res_login_ok.json()
        user_info = user_auth.get("data", {}).get("user") or user_auth.get("user") or {}
        name_display = user_info.get('nama_lengkap') or user_info.get('full_name') or user_info.get('username')
        print(f"   ✅ Login Berhasil! User: {name_display} | Role: {user_info.get('role')}")
        print("✅ TEST 4 LULUS: Pengguna yang disetujui dapat login dengan normal.")

        # TEST 5: Fitur Lupa Password & Verifikasi OTP
        print("\n[TEST 5] Alur Lupa Password & Verifikasi OTP (5 Menit Expired)...")
        res_forgot = await client.post(
            "/api/v1/auth/forgot-password",
            json={"email": "ustadz.ahmad@pesantren.id"}
        )
        print(f"Status Forgot Password: {res_forgot.status_code}")
        assert res_forgot.status_code == 200, f"Request OTP gagal: {res_forgot.text}"
        forgot_data = res_forgot.json()
        print(f"Response: {forgot_data}")

        # Ambil OTP token dari user di DB
        async with async_session() as db:
            result = await db.execute(
                select(User).where(User.id == new_user_id)
            )
            user_in_db = result.scalars().first()
            assert user_in_db is not None, "User tidak ditemukan di database!"
            active_otp = user_in_db.otp_code
            assert active_otp is not None, "OTP Code tidak terisi di database!"
            print(f"   🔑 OTP Ditemukan di DB: {active_otp} | Expired at: {user_in_db.otp_expires_at}")

        # Step 5a: Coba verifikasi dengan OTP salah
        print("   5a. Menguji OTP salah...")
        res_otp_wrong = await client.post(
            "/api/v1/auth/verify-otp-step",
            json={"email": "ustadz.ahmad@pesantren.id", "otp": "999999"}
        )
        assert res_otp_wrong.status_code == 400, "OTP salah harus ditolak dengan HTTP 400!"
        print("   ✅ Validasi OTP salah berhasil ditolak.")

        # Step 5b: Verifikasi OTP benar
        print(f"   5b. Menguji OTP valid ({active_otp})...")
        res_otp_valid = await client.post(
            "/api/v1/auth/verify-otp-step",
            json={"email": "ustadz.ahmad@pesantren.id", "otp": active_otp}
        )
        assert res_otp_valid.status_code == 200, f"Verifikasi OTP gagal: {res_otp_valid.text}"
        print(f"   ✅ Verifikasi OTP step valid! {res_otp_valid.json()}")

        # Step 5c: Reset Password dengan OTP
        print("   5c. Melakukan reset password...")
        new_password = "PasswordUstadzBaru2026!"
        res_reset = await client.post(
            "/api/v1/auth/verify-otp",
            json={"email": "ustadz.ahmad@pesantren.id", "otp": active_otp, "new_password": new_password}
        )
        assert res_reset.status_code == 200, f"Reset password gagal: {res_reset.text}"
        print(f"   ✅ Reset password berhasil! {res_reset.json()}")

        # Step 5d: Login dengan Password Lama (Harus Gagal)
        print("   5d. Menguji login dengan password lama (harus gagal)...")
        res_old_login = await client.post(
            "/api/v1/auth/login",
            json={"login_identifier": "ustadz.ahmad@pesantren.id", "password": "PasswordUstadz123!"}
        )
        assert res_old_login.status_code == 401, "Password lama harus ditolak!"
        print("   ✅ Login password lama berhasil ditolak (401).")

        # Step 5e: Login dengan Password Baru (Harus Berhasil)
        print("   5e. Menguji login dengan password baru...")
        res_new_login = await client.post(
            "/api/v1/auth/login",
            json={"login_identifier": "ustadz.ahmad@pesantren.id", "password": new_password}
        )
        assert res_new_login.status_code == 200, f"Login password baru gagal: {res_new_login.text}"
        print("   ✅ Login dengan password baru berhasil (200 OK)!")
        print("✅ TEST 5 LULUS: Alur Lupa Password & Verifikasi OTP tuntas 100%.")

    print("\n" + "=" * 70)
    print("🎉 SEMUA TEST AUTENTIKASI, APPROVAL, & FORGOT PASSWORD LULUS 100%!")
    print("=" * 70)


if __name__ == "__main__":
    asyncio.run(main())
