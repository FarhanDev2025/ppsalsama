import sys
if sys.stdout.encoding != 'utf-8':
    try:
        sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass
import psycopg2
import os

CURRENT_DIR = os.path.dirname(os.path.abspath(__file__))
BACKEND_DIR = os.path.dirname(CURRENT_DIR)
sys.path.insert(0, BACKEND_DIR)
from app.core.config import settings

conn = psycopg2.connect(settings.DATABASE_URL_SYNC)
cur = conn.cursor()
tables = [
    'santri', 'guru', 'wali', 'mata_pelajaran', 'kelas', 'jadwal',
    'absensi_santri', 'absensi_guru', 'kamera_cctv', 'face_embedding',
    'recognition_events', 'perizinan', 'prestasi_poin', 'keuangan_spp',
    'audit_log', 'notifikasi', 'users', 'roles'
]
print("=" * 55)
print("=== VERIFIKASI STATUS DATABASE (CLEAN SLATE) ===")
print("=" * 55)
for t in tables:
    try:
        cur.execute(f'SELECT count(*) FROM "{t}";')
        cnt = cur.fetchone()[0]
        print(f"  {t:20}: {cnt} rows")
    except Exception as e:
        conn.rollback()
        print(f"  {t:20}: error ({e})")

cur.execute("SELECT id, username, email, status FROM users;")
users = cur.fetchall()
print("\nDaftar User Aktif:")
for u in users:
    print(f"  ID: {u[0]} | Username: {u[1]} | Email: {u[2]} | Status: {u[3]}")

print("=" * 55)
cur.close()
conn.close()
