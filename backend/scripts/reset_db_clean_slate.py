"""
Pesantren AI System - Database Reset & Clean Slate Script
Truncates all operational and entity tables:
- santri, guru, wali, mata_pelajaran, kelas, jadwal, absensi_santri, absensi_guru,
  kamera_cctv, face_embedding, recognition_events, perizinan, prestasi_poin, audit_log, notifikasi.
Leaves ONLY 1 MAIN ADMIN ACCOUNT in users/roles.
"""
import sys
import os

if sys.stdout.encoding != 'utf-8':
    try:
        sys.stdout.reconfigure(encoding='utf-8', errors='replace')
        sys.stderr.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass

# Ensure backend root is on sys.path
CURRENT_DIR = os.path.dirname(os.path.abspath(__file__))
BACKEND_DIR = os.path.dirname(CURRENT_DIR)
sys.path.insert(0, BACKEND_DIR)

import psycopg2
from app.core.config import settings
from app.core.security import hash_password

ADMIN_USERNAME = "admin"
ADMIN_EMAIL = "moh.farhan111204@gmail.com"
ADMIN_PASSWORD = "Admin123!"
ADMIN_NAMA = "Administrator Utama"


def reset_database():
    print("=" * 60)
    print("🧹 PESANTREN AI SYSTEM - DATABASE CLEAN SLATE")
    print("=" * 60)

    # Use sync DB url
    db_url = settings.DATABASE_URL_SYNC
    print(f"Connecting to: {db_url}...")
    
    conn = psycopg2.connect(db_url)
    conn.autocommit = False
    cur = conn.cursor()

    try:
        # Check existing tables in public schema
        cur.execute("""
            SELECT table_name 
            FROM information_schema.tables 
            WHERE table_schema = 'public' AND table_type = 'BASE TABLE';
        """)
        existing_tables = set(r[0] for r in cur.fetchall())
        print(f"Detected {len(existing_tables)} existing tables: {sorted(list(existing_tables))}")

        # Target tables to truncate
        tables_to_truncate = [
            "face_embedding",
            "absensi_santri",
            "absensi_guru",
            "recognition_events",
            "perizinan",
            "prestasi_poin",
            "nilai_santri",
            "keuangan_spp",
            "notifikasi",
            "audit_log",
            "jadwal",
            "guru_mata_pelajaran",
            "mata_pelajaran",
            "kelas",
            "kamera_cctv",
            "santri",
            "guru",
            "wali",
            "wali_santri",
        ]

        active_truncates = [t for t in tables_to_truncate if t in existing_tables]

        if active_truncates:
            truncate_sql = f"TRUNCATE TABLE {', '.join(f'\"{t}\"' for t in active_truncates)} RESTART IDENTITY CASCADE;"
            print(f"Executing: {truncate_sql}")
            cur.execute(truncate_sql)
            print(" Truncated tables successfully.")

        # Ensure Roles table exists and has standard roles
        roles_data = [
            ("admin", "Administrator sistem"),
            ("guru", "Guru/Ustadz pengajar"),
            ("santri", "Santri/Murid pesantren"),
            ("wali", "Wali Santri / Orang Tua"),
        ]

        role_ids = {}
        for role_name, deskripsi in roles_data:
            cur.execute("SELECT id FROM roles WHERE LOWER(nama) = LOWER(%s);", (role_name,))
            row = cur.fetchone()
            if row:
                role_ids[role_name] = row[0]
            else:
                cur.execute(
                    "INSERT INTO roles (nama, deskripsi, created_at) VALUES (%s, %s, NOW()) RETURNING id;",
                    (role_name, deskripsi)
                )
                role_ids[role_name] = cur.fetchone()[0]

        admin_role_id = role_ids["admin"]

        # Ensure new schema columns exist in users table
        print("Ensuring users table schema has approval and profile columns...")
        cur.execute("""
            ALTER TABLE users ADD COLUMN IF NOT EXISTS nomor_hp_wali VARCHAR(20);
            ALTER TABLE users ADD COLUMN IF NOT EXISTS tanggal_lahir DATE;
            ALTER TABLE users ADD COLUMN IF NOT EXISTS identitas_id VARCHAR(50);
            ALTER TABLE users ADD COLUMN IF NOT EXISTS is_approved BOOLEAN DEFAULT FALSE;
        """)

        # Clean users table: remove all users except admin (or clean and re-create single admin)
        print("Cleaning users table...")
        cur.execute("DELETE FROM users;")
        
        # Reset users identity sequence if present
        cur.execute("""
            SELECT pg_get_serial_sequence('users', 'id');
        """)
        seq_res = cur.fetchone()
        if seq_res and seq_res[0]:
            cur.execute(f"ALTER SEQUENCE {seq_res[0]} RESTART WITH 1;")

        # Create the SINGLE main admin user with is_approved=True and status='active'
        pw_hash = hash_password(ADMIN_PASSWORD)
        cur.execute("""
            INSERT INTO users (username, email, password_hash, nama_lengkap, role_id, status, is_approved)
            VALUES (%s, %s, %s, %s, %s, 'active', TRUE)
            RETURNING id, username, email;
        """, (ADMIN_USERNAME, ADMIN_EMAIL, pw_hash, ADMIN_NAMA, admin_role_id))
        
        admin_row = cur.fetchone()
        conn.commit()

        print("\n" + "=" * 60)
        print("✅ DATABASE CLEAN SLATE BERHASIL DILAKUKAN!")
        print("=" * 60)
        print(f"Admin User ID : {admin_row[0]}")
        print(f"Username      : {admin_row[1]}")
        print(f"Email         : {admin_row[2]}")
        print(f"Password      : {ADMIN_PASSWORD}")
        print(f"Role          : admin (ID: {admin_role_id})")
        print(f"is_approved   : TRUE")
        print("=" * 60 + "\n")

    except Exception as e:
        conn.rollback()
        print(f"❌ Error during clean slate: {e}")
        raise e
    finally:
        cur.close()
        conn.close()


if __name__ == "__main__":
    reset_database()
