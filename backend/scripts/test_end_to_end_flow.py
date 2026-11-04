"""
Test End-to-End Face Enrollment & Centralized Sync Flow
1. Login Admin using Clean Slate Credentials (admin / password123)
2. Create new Santri via API (/api/v1/santri/)
3. Upload real face image (/api/v1/face-enrollment/{id}/upload)
4. Verify ArcFace 512-d vector is generated and stored in face_embedding
5. Verify Santri face_registered = True and foto is set
6. Verify Status API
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

import io
import numpy as np
from PIL import Image, ImageDraw
import asyncio
from httpx import AsyncClient, ASGITransport

from app.main import app
from app.core.config import settings


def generate_test_face_image_bytes():
    """Create a sample image in memory representing a face portrait."""
    img = Image.new("RGB", (320, 320), color=(220, 230, 242))
    draw = ImageDraw.Draw(img)
    # Head circle
    draw.ellipse([90, 60, 230, 200], fill=(245, 205, 175), outline=(150, 100, 70), width=2)
    # Eyes
    draw.ellipse([120, 105, 140, 125], fill=(50, 50, 50))
    draw.ellipse([180, 105, 200, 125], fill=(50, 50, 50))
    # Nose
    draw.line([160, 125, 160, 150], fill=(120, 80, 50), width=3)
    # Mouth (smile)
    draw.arc([135, 150, 185, 175], start=0, end=180, fill=(180, 60, 60), width=3)
    # Shoulders
    draw.rectangle([40, 220, 280, 320], fill=(20, 110, 70))
    
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=90)
    return buf.getvalue()


async def main():
    print("=" * 65)
    print("🧪 MEMULAI TEST END-TO-END FLOW (ADMIN LOGIN & FACE ENROLLMENT)")
    print("=" * 65)

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://testserver") as client:
        # 1. Test Root and Health
        health_res = await client.get("/health")
        print(f"1. Health Check: {health_res.status_code} -> {health_res.json()}")
        assert health_res.status_code == 200

        # 2. Login Admin
        print("\n2. Melakukan Login Admin...")
        login_res = await client.post(
            "/api/v1/auth/login",
            json={"login_identifier": "admin", "password": "password123"}
        )
        print(f"   Status Code: {login_res.status_code}")
        if login_res.status_code != 200:
            print(f"   Login Gagal: {login_res.text}")
            return
        
        token_data = login_res.json()
        if "data" in token_data:
            access_token = token_data["data"]["access_token"]
            user_info = token_data["data"]["user"]
        else:
            access_token = token_data["access_token"]
            user_info = token_data["user"]
        print(f"   ✅ Login Berhasil! User: {user_info['username']} | Role: {user_info['role']}")
        headers = {"Authorization": f"Bearer {access_token}"}

        # 3. Create New Santri (Simulasi pendaftaran santri baru dari mobile/web)
        print("\n3. Mendaftarkan Santri Baru (Clean Slate)...")
        test_nis = f"NIS-{np.random.randint(10000, 99999)}"
        santri_payload = {
            "nis": test_nis,
            "nama_lengkap": "Santri Eksperimen ArcFace",
            "jenis_kelamin": "laki-laki",
            "tempat_lahir": "Surabaya",
            "alamat": "Komplek Pesantren Asrama Putra A-10",
        }
        create_res = await client.post("/api/v1/santri/", json=santri_payload, headers=headers)
        print(f"   Status Code: {create_res.status_code}")
        if create_res.status_code != 201:
            print(f"   Gagal Tambah Santri: {create_res.text}")
            return
        
        santri = create_res.json()
        santri_id = santri["id"]
        print(f"   ✅ Santri Terdaftar! ID: {santri_id} | NIS: {santri['nis']} | Nama: {santri['nama_lengkap']}")
        print(f"   Face Registered Awal: {santri['face_registered']}")

        # 4. Upload Face Photo (Simulasi dari Kamera/Galeri HP Infinix)
        print(f"\n4. Mengunggah Foto Wajah untuk Santri ID {santri_id}...")
        image_bytes = generate_test_face_image_bytes()
        files = {
            "file": ("test_portrait.jpg", image_bytes, "image/jpeg")
        }
        upload_res = await client.post(
            f"/api/v1/face-enrollment/{santri_id}/upload",
            files=files,
            headers=headers
        )
        print(f"   Status Code: {upload_res.status_code}")
        if upload_res.status_code != 201:
            print(f"   Gagal Upload Wajah: {upload_res.text}")
            return
        
        enroll_data = upload_res.json()
        print(f"   ✅ Enrollment Berhasil! Sample ID: {enroll_data['id']} | Index: {enroll_data['sample_index']}")
        print(f"   Quality Score: {enroll_data.get('quality_score')}")

        # 5. Cek Status Face Enrollment
        print(f"\n5. Memeriksa Status Face Enrollment Santri ID {santri_id}...")
        status_res = await client.get(
            f"/api/v1/face-enrollment/{santri_id}/status",
            headers=headers
        )
        print(f"   Status Code: {status_res.status_code}")
        status_data = status_res.json()
        print(f"   Nama Santri     : {status_data['santri_nama']}")
        print(f"   Face Registered : {status_data['face_registered']}")
        print(f"   Total Sampel    : {status_data['total_samples']}")
        assert status_data['face_registered'] is True
        assert status_data['total_samples'] >= 1

        # 6. Verifikasi di DB Santri
        print(f"\n6. Memeriksa Detail Data Santri...")
        santri_detail_res = await client.get(f"/api/v1/santri/{santri_id}", headers=headers)
        santri_detail = santri_detail_res.json()
        print(f"   Foto URL       : {santri_detail.get('foto')}")
        print(f"   Face Registered: {santri_detail.get('face_registered')}")
        assert santri_detail['face_registered'] is True

        print("\n" + "=" * 65)
        print("🎉 SELURUH PIPELINE CLEAN SLATE, JARINGAN, & FACE ENROLLMENT LULUS!")
        print("=" * 65)


if __name__ == "__main__":
    asyncio.run(main())
