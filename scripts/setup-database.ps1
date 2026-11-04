#!/usr/bin/env pwsh
# ============================================================
# PESANTREN AI SYSTEM - Script Setup Database
# Jalankan: .\scripts\setup-database.ps1
# ============================================================

$PSQL = "C:\Program Files\PostgreSQL\18\bin\psql.exe"
$PG_SUPERUSER = "postgres"
$DB_NAME = "pesantren_ai"
$DB_USER = "pesantren_user"
$DB_PASS = "pesantren_pass"
$SCRIPT_DIR = Split-Path -Parent $PSScriptRoot
$DATABASE_DIR = Join-Path $SCRIPT_DIR "database"

Write-Host "============================================" -ForegroundColor Cyan
Write-Host " PESANTREN AI SYSTEM - Setup Database" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# 1. Buat user database
Write-Host "[1/4] Membuat user database '$DB_USER'..." -ForegroundColor Yellow
$createUserSQL = "DO `$`$ BEGIN IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$DB_USER') THEN CREATE ROLE $DB_USER LOGIN PASSWORD '$DB_PASS'; END IF; END `$`$;"
& $PSQL -U $PG_SUPERUSER -c $createUserSQL
if ($LASTEXITCODE -ne 0) {
    Write-Host "Gagal membuat user. Coba jalankan sebagai Administrator." -ForegroundColor Red
    exit 1
}
Write-Host "User '$DB_USER' siap." -ForegroundColor Green

# 2. Buat database
Write-Host ""
Write-Host "[2/4] Membuat database '$DB_NAME'..." -ForegroundColor Yellow
$checkDB = & $PSQL -U $PG_SUPERUSER -tAc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'"
if ($checkDB -eq "1") {
    Write-Host "Database '$DB_NAME' sudah ada, melanjutkan..." -ForegroundColor Cyan
} else {
    & $PSQL -U $PG_SUPERUSER -c "CREATE DATABASE $DB_NAME OWNER $DB_USER ENCODING 'UTF8' LC_COLLATE 'en_US.UTF-8' LC_CTYPE 'en_US.UTF-8' TEMPLATE template0;"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Gagal membuat database." -ForegroundColor Red
        exit 1
    }
    Write-Host "Database '$DB_NAME' berhasil dibuat." -ForegroundColor Green
}

# Grant privileges
& $PSQL -U $PG_SUPERUSER -d $DB_NAME -c "GRANT ALL PRIVILEGES ON DATABASE $DB_NAME TO $DB_USER; ALTER SCHEMA public OWNER TO $DB_USER; GRANT ALL ON SCHEMA public TO $DB_USER;"

# 3. Jalankan init.sql
Write-Host ""
Write-Host "[3/4] Menjalankan init.sql (membuat tabel)..." -ForegroundColor Yellow
$initSQL = Join-Path $DATABASE_DIR "init.sql"
& $PSQL -U $DB_USER -d $DB_NAME -f $initSQL
if ($LASTEXITCODE -ne 0) {
    Write-Host "Gagal menjalankan init.sql." -ForegroundColor Red
    exit 1
}
Write-Host "Tabel berhasil dibuat." -ForegroundColor Green

# 4. Jalankan seed.sql
Write-Host ""
Write-Host "[4/4] Menjalankan seed.sql (mengisi data awal)..." -ForegroundColor Yellow
$seedSQL = Join-Path $DATABASE_DIR "seed.sql"
& $PSQL -U $DB_USER -d $DB_NAME -f $seedSQL
if ($LASTEXITCODE -ne 0) {
    Write-Host "Gagal menjalankan seed.sql." -ForegroundColor Red
    exit 1
}
Write-Host "Data awal berhasil dimasukkan." -ForegroundColor Green

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " SETUP DATABASE SELESAI!" -ForegroundColor Green
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " Database : $DB_NAME" -ForegroundColor White
Write-Host " User     : $DB_USER" -ForegroundColor White
Write-Host " Password : $DB_PASS" -ForegroundColor White
Write-Host " Host     : localhost:5432" -ForegroundColor White
Write-Host "============================================" -ForegroundColor Cyan
