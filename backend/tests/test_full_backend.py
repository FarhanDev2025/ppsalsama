import asyncio
import httpx
from app.main import app

async def run_integration_tests():
    print("=" * 60)
    print("[INFO] PESANTREN AI SYSTEM - BACKEND INTEGRATION TEST")
    print("=" * 60)
    
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://testserver") as client:
        # 1. Root Endpoint
        res = await client.get("/")
        assert res.status_code == 200, f"Root failed: {res.status_code}"
        data = res.json()
        print(f"[OK] [1/9] Root: status={data.get('status')}, version={data.get('version')}")

        # 2. Health Endpoint
        res = await client.get("/health")
        assert res.status_code == 200
        print(f"[OK] [2/9] Health Check: {res.json()}")

        # 3. CORS Preflight
        headers_cors = {
            "Origin": "http://localhost:5173",
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "content-type,authorization"
        }
        res = await client.options("/api/v1/auth/login", headers=headers_cors)
        allow_origin = res.headers.get("access-control-allow-origin")
        print(f"[OK] [3/9] CORS Preflight: Access-Control-Allow-Origin = {allow_origin}")

        # 4. Login with Admin
        login_payload = {"username": "admin", "password": "password123"}
        res = await client.post("/api/v1/auth/login", json=login_payload)
        assert res.status_code == 200, f"Login failed: {res.text}"
        auth_data = res.json()
        token = auth_data["access_token"]
        user = auth_data["user"]
        print(f"[OK] [4/9] Auth Login: Selamat datang {user['nama_lengkap']} (Role: {user.get('role_nama')})")

        auth_headers = {"Authorization": f"Bearer {token}"}

        # 5. Endpoint /api/v1/users/
        res = await client.get("/api/v1/users/", headers=auth_headers)
        assert res.status_code == 200
        users_data = res.json()
        total_users = users_data.get("pagination", {}).get("total", len(users_data.get("data", [])))
        print(f"[OK] [5/9] Users API: Total {total_users} users terdaftar")

        # 6. Endpoint /api/v1/santri/
        res = await client.get("/api/v1/santri/", headers=auth_headers)
        assert res.status_code == 200
        santri_data = res.json()
        total_santri = santri_data.get("pagination", {}).get("total", len(santri_data.get("data", [])))
        print(f"[OK] [6/9] Santri API: Total {total_santri} santri terdaftar")

        # 7. Endpoint /api/v1/guru/
        res = await client.get("/api/v1/guru/", headers=auth_headers)
        assert res.status_code == 200
        guru_data = res.json()
        print(f"[OK] [7/9] Guru API: Total {len(guru_data)} guru pengajar")

        # 8. Endpoint /api/v1/kelas/
        res = await client.get("/api/v1/kelas/", headers=auth_headers)
        assert res.status_code == 200
        kelas_data = res.json()
        print(f"[OK] [8/9] Kelas API: Total {len(kelas_data)} rombel kelas")

        # 9. Endpoint /api/v1/kamera/
        res = await client.get("/api/v1/kamera/", headers=auth_headers)
        assert res.status_code == 200
        kamera_data = res.json()
        print(f"[OK] [9/9] Kamera CCTV API: Total {len(kamera_data)} kamera terkonfigurasi")

    print("=" * 60)
    print("[SUCCESS] SEMUA PENGUJIAN BACKEND FOUNDATION BERHASIL (100% PASS)!")
    print("=" * 60)

if __name__ == "__main__":
    asyncio.run(run_integration_tests())
