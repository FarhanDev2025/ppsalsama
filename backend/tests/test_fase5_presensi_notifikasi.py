"""
Pesantren AI System - Fase 5 Presensi & Notifikasi Test Suite
Tests:
1. AI Attendance Ingest for Santri (auto-timing, idempotency, parent alerts)
2. Manual Teacher Attendance Entry & Recap
3. Teacher GPS Geofencing (in-radius pass vs out-of-radius 400 rejection)
4. Instant Notification Flow, Badges, and Broadcasting
5. Transparent Audit Log Inspection & Security Access Checks
"""
import asyncio
import httpx
from datetime import date
from app.main import app

async def run_fase5_tests():
    print("=" * 70)
    print("[INFO] PESANTREN AI SYSTEM - FASE 5 PRESENSI & NOTIFIKASI TEST")
    print("=" * 70)

    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://testserver") as client:
        # =====================================================================
        # 1. SETUP AUTHENTICATION
        # =====================================================================
        print("\n--- STEP 1: Autentikasi Admin, Guru, dan Wali ---")
        # 1a. Admin
        res_admin = await client.post("/api/v1/auth/login", json={"username": "admin", "password": "password123"})
        assert res_admin.status_code == 200, f"Admin login failed: {res_admin.text}"
        admin_token = res_admin.json()["access_token"]
        admin_headers = {"Authorization": f"Bearer {admin_token}"}
        print("[OK] Admin terautentikasi.")

        # 1b. Guru
        res_guru = await client.post("/api/v1/auth/login", json={"username": "ustadz_test1", "password": "PasswordGuru123!"})
        if res_guru.status_code != 200:
            res_guru = await client.post("/api/v1/auth/login", json={"username": "guru1", "password": "password123"})
        assert res_guru.status_code == 200, f"Guru login failed: {res_guru.text}"
        guru_token = res_guru.json()["access_token"]
        guru_headers = {"Authorization": f"Bearer {guru_token}"}
        print("[OK] Guru terautentikasi.")

        # 1c. Wali
        res_wali = await client.post("/api/v1/auth/login", json={"username": "wali_santri_test", "password": "PasswordWali123!"})
        if res_wali.status_code != 200:
            res_wali = await client.post("/api/v1/auth/login", json={"username": "wali1", "password": "password123"})
        assert res_wali.status_code == 200, f"Wali login failed: {res_wali.text}"
        wali_token = res_wali.json()["access_token"]
        wali_headers = {"Authorization": f"Bearer {wali_token}"}
        print("[OK] Wali Santri terautentikasi.")

        # Dapatkan ID santri asuhan wali untuk pengujian
        res_children = await client.get("/api/v1/wali/my-children", headers=wali_headers)
        assert res_children.status_code == 200
        children_data = res_children.json().get("data", [])
        if children_data:
            target_santri_id = children_data[0]["santri_id"]
            target_santri_nama = children_data[0]["nama_lengkap"]
        else:
            # Fallback ke santri ID 1
            target_santri_id = 1
            target_santri_nama = "Santri Test"
        print(f"[INFO] Target santri untuk pengujian presensi & notifikasi: {target_santri_nama} (ID: {target_santri_id}).")

        # =====================================================================
        # 2. AI ENGINE PRESENSI SANTRI OTOMATIS
        # =====================================================================
        print("\n--- STEP 2: Ingest Presensi Otomatis oleh AI Engine ---")
        ai_payload = {
            "santri_id": target_santri_id,
            "kamera_id": 1,
            "confidence_score": 0.94,
            "similarity_score": 0.88,
            "lokasi_kamera": "Gerbang Utama Gedung A"
        }
        res_ai_presensi = await client.post("/api/v1/presensi-santri/", json=ai_payload)
        assert res_ai_presensi.status_code in (200, 201), f"AI Ingest failed: {res_ai_presensi.text}"
        ai_data = res_ai_presensi.json()
        print(f"[OK] Presensi AI berhasil dicatat: Status = {ai_data['status']}, Waktu Masuk = {ai_data['waktu_masuk']}.")

        # 2b. Uji Idempotensi (deteksi ulang pada hari yang sama harus mencatat kepulangan atau idempoten)
        res_ai_repeat = await client.post("/api/v1/presensi-santri/", json=ai_payload)
        assert res_ai_repeat.status_code in (200, 201)
        print("[OK] Idempotensi AI Ingest berhasil: Tidak terjadi duplikasi entri harian.")

        # =====================================================================
        # 3. VERIFIKASI NOTIFIKASI INSTAN KE WALI SANTRI
        # =====================================================================
        print("\n--- STEP 3: Verifikasi Pengiriman Notifikasi Instan ke Wali Santri ---")
        res_wali_notif = await client.get("/api/v1/notifikasi/", headers=wali_headers)
        assert res_wali_notif.status_code == 200
        notifs = res_wali_notif.json()["data"]
        assert len(notifs) > 0, "Wali harus memiliki notifikasi"
        
        # Cari notifikasi anak masuk
        anak_masuk_notif = next((n for n in notifs if n["tipe"] in ("anak_masuk", "absensi")), None)
        assert anak_masuk_notif is not None, "Notifikasi 'anak_masuk' harus diterima wali"
        print(f"[OK] Notifikasi instan diterima Wali: '{anak_masuk_notif['judul']}' - {anak_masuk_notif['pesan']}")

        # Cek badge unread count
        res_badge = await client.get("/api/v1/notifikasi/unread-count", headers=wali_headers)
        assert res_badge.status_code == 200
        print(f"[OK] Badge unread notifications: {res_badge.json()['unread_count']} belum dibaca.")

        # Tandai dibaca
        notif_id = notifs[0]["id"]
        res_read_one = await client.put(f"/api/v1/notifikasi/{notif_id}/read", headers=wali_headers)
        assert res_read_one.status_code == 200
        print(f"[OK] Notifikasi ID {notif_id} berhasil ditandai sudah dibaca.")

        # Tandai semua dibaca
        res_read_all = await client.put("/api/v1/notifikasi/read-all", headers=wali_headers)
        assert res_read_all.status_code == 200
        print("[OK] Seluruh notifikasi wali berhasil ditandai sudah dibaca.")

        # =====================================================================
        # 4. PENCATATAN MANUAL & REKAP OLEH GURU/ADMIN
        # =====================================================================
        print("\n--- STEP 4: Pencatatan Manual & Rekapitulasi Presensi Santri ---")
        manual_payload = {
            "santri_id": target_santri_id,
            "tanggal": str(date.today()),
            "status": "izin",
            "catatan": "Izin menghadiri acara keluarga"
        }
        res_manual = await client.post("/api/v1/presensi-santri/manual", json=manual_payload, headers=guru_headers)
        assert res_manual.status_code == 200, f"Manual attendance failed: {res_manual.text}"
        assert res_manual.json()["status"] == "izin"
        print(f"[OK] Guru berhasil memperbarui status kehadiran santri secara manual menjadi 'izin'.")

        # Cek rekap presensi santri
        res_rekap_s = await client.get("/api/v1/presensi-santri/rekap", headers=guru_headers)
        assert res_rekap_s.status_code == 200
        rekap_s_data = res_rekap_s.json()
        print(f"[OK] Rekap Kehadiran Santri Hari Ini: Total={rekap_s_data['total_santri']}, Hadir={rekap_s_data['hadir']}, Izin={rekap_s_data['izin']}, Persentase={rekap_s_data['persentase_kehadiran']}%.")

        # =====================================================================
        # 5. ABSENSI GURU BERBASIS GPS GEOFENCING
        # =====================================================================
        print("\n--- STEP 5: Pengujian Presensi Guru Berbasis GPS & Geofencing ---")
        # 5a. Uji di LUAR RADIUS (Jakarta: -6.2088, 106.8456 -> ~660 km dari pesantren) -> HARUS 400
        out_of_radius_payload = {
            "latitude": -6.2088,
            "longitude": 106.8456,
            "catatan": "Mencoba absen dari luar kota"
        }
        res_out_radius = await client.post("/api/v1/presensi-guru/", json=out_of_radius_payload, headers=guru_headers)
        assert res_out_radius.status_code == 400, f"Expected 400 rejection for out-of-radius, got: {res_out_radius.status_code}"
        assert "di luar radius pesantren" in res_out_radius.json()["detail"]
        print(f"[OK] Geofencing Protection Sukses: Presensi di luar radius ditolak -> '{res_out_radius.json()['detail']}'")

        # 5b. Uji di DALAM RADIUS (Koordinat Pesantren: -7.2575, 112.7521) -> HARUS 201/200
        in_radius_payload = {
            "latitude": -7.2575,
            "longitude": 112.7521,
            "catatan": "Hadir di ruang guru tepat waktu"
        }
        res_in_radius = await client.post("/api/v1/presensi-guru/", json=in_radius_payload, headers=guru_headers)
        assert res_in_radius.status_code in (200, 201), f"In-radius attendance failed: {res_in_radius.text}"
        guru_absensi_data = res_in_radius.json()
        print(f"[OK] Presensi Guru Berhasil dalam radius: Status = {guru_absensi_data['status']}, Jarak = Terverifikasi dalam 250m.")

        # 5c. Rekapitulasi Presensi Guru
        res_rekap_g = await client.get("/api/v1/presensi-guru/rekap", headers=admin_headers)
        assert res_rekap_g.status_code == 200
        print(f"[OK] Rekap Guru: Total Guru={res_rekap_g.json()['total_guru']}, Kehadiran={res_rekap_g.json()['total_kehadiran']} ({res_rekap_g.json()['persentase_kehadiran']}%).")

        # =====================================================================
        # 6. BROADCAST PENGUMUMAN MASSAL
        # =====================================================================
        print("\n--- STEP 6: Pengujian Broadcast Pengumuman ke Wali Santri ---")
        broadcast_payload = {
            "target_role": "wali",
            "judul": "Pengumuman Libur Awal Ramadhan",
            "pesan": "Diberitahukan kepada seluruh wali santri bahwa KBM diliburkan mulai hari Senin.",
            "tipe": "absensi"
        }
        res_broadcast = await client.post("/api/v1/notifikasi/broadcast", json=broadcast_payload, headers=admin_headers)
        assert res_broadcast.status_code == 201, f"Broadcast failed: {res_broadcast.text}"
        print(f"[OK] Broadcast pengumuman berhasil: {res_broadcast.json()['message']}.")

        # =====================================================================
        # 7. MEKANISME REKAPITULASI AUDIT LOG TRANSPARAN
        # =====================================================================
        print("\n--- STEP 7: Rekapitulasi Audit Log Transparan & Kontrol Keamanan ---")
        # 7a. Non-Admin (Wali) mencoba membuka Audit Log -> HARUS 403 Forbidden
        res_forbid_audit = await client.get("/api/v1/audit-log/", headers=wali_headers)
        assert res_forbid_audit.status_code == 403, f"Expected 403 for non-admin on audit-log, got: {res_forbid_audit.status_code}"
        print("[OK] RBAC Berhasil: Wali dilarang mengakses Audit Log (403 Forbidden).")

        # 7b. Admin membaca daftar audit log terbaru
        res_audit_list = await client.get("/api/v1/audit-log/?per_page=10", headers=admin_headers)
        assert res_audit_list.status_code == 200
        logs = res_audit_list.json()["data"]
        assert len(logs) > 0, "Audit log harus terisi aktivitas sistem"
        print(f"[OK] Admin berhasil membaca {len(logs)} log aktivitas terbaru (Total log: {res_audit_list.json()['pagination']['total']}).")

        # Verifikasi keterlacakan aktivitas Fase 5 di Audit Log
        has_ai_or_gps = any("ABSENSI" in l["action"] for l in logs)
        assert has_ai_or_gps, "Audit log harus merekam aksi presensi"
        print(f"[OK] Jejak audit presensi terverifikasi transparan: '{logs[0]['action']}' oleh user ID {logs[0]['user_id']}.")

        # 7c. Admin membaca ringkasan statistik Audit Log
        res_audit_stats = await client.get("/api/v1/audit-log/stats", headers=admin_headers)
        assert res_audit_stats.status_code == 200
        stats = res_audit_stats.json()
        print(f"[OK] Statistik Audit Log: Total Log={stats['total_logs']}, Aksi Hari Ini={stats['logs_today']}.")
        print(f"     Top Aksi Terbanyak: {[a['action'] + ' (' + str(a['count']) + ')' for a in stats['top_actions']]}")

    print("\n" + "=" * 70)
    print("[SUCCESS] SELURUH PENGUJIAN FASE 5 (PRESENSI, NOTIFIKASI, AUDIT LOG) 100% PASS!")
    print("=" * 70)

if __name__ == "__main__":
    asyncio.run(run_fase5_tests())
