#!/usr/bin/env pwsh
# ==============================================================================
# PESANTREN AI SYSTEM - Unified Lightweight Service Launcher
# Hemat RAM (Tanpa Docker & Tanpa Emulator)
# ==============================================================================
# Menjalankan:
# 1. PostgreSQL 18 Service (Port 5432)
# 2. FastAPI Backend API (Port 8000 - Host 0.0.0.0 agar bisa diakses HP Infinix)
# 3. Web Dashboard React (Port 5173 - Vite dev server)
# 4. Opsi AI Engine CCTV Pipeline (YOLOv8 + Deep SORT + ArcFace)
# ==============================================================================

$ErrorActionPreference = "Continue"
$ROOT_DIR = $PSScriptRoot

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host "       PESANTREN AI SYSTEM - UNIFIED SERVICE LAUNCHER (HEMAT RAM)             " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host ""

# ------------------------------------------------------------------------------
# 1. CEK STATUS DATABASE POSTGRESQL
# ------------------------------------------------------------------------------
Write-Host "[1/4] Memeriksa Layanan PostgreSQL 18..." -ForegroundColor Cyan
$pgService = Get-Service -Name "postgresql-x64-18" -ErrorAction SilentlyContinue

if ($pgService) {
    if ($pgService.Status -ne "Running") {
        Write-Host "  -> Layanan PostgreSQL sedang berhenti. Menyalakan layanan..." -ForegroundColor Yellow
        Start-Service -Name "postgresql-x64-18" -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    Write-Host "  -> PostgreSQL 18 AKTIF & BERJALAN di port 5432." -ForegroundColor Green
} else {
    Write-Host "  -> Service PostgreSQL tidak terdeteksi via nama standar, mengasumsikan berjalan mandiri." -ForegroundColor DarkYellow
}

# ------------------------------------------------------------------------------
# 2. DETEKSI IP LOKAL UNTUK PENGUJIAN HP INFINIX NOTE 50 PRO
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[2/4] Mendeteksi Alamat IP Komputer untuk Pengujian HP..." -ForegroundColor Cyan
$localIPs = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | 
    Where-Object { $_.IPAddress -notmatch '^127\.' -and $_.IPAddress -notmatch '^169\.254\.' } | 
    Select-Object -ExpandProperty IPAddress

$primaryIP = $localIPs | Select-Object -First 1
if (-not $primaryIP) { $primaryIP = "192.168.1.xxx" }

Write-Host "  -> Alamat IP LAN / Wi-Fi Laptop: " -NoNewline -ForegroundColor White
Write-Host "$primaryIP" -ForegroundColor Yellow
Write-Host "  -> Akses Web Dashboard PC: " -NoNewline -ForegroundColor White
Write-Host "http://localhost:5173" -ForegroundColor Green
Write-Host "  -> Akses Backend API PC : " -NoNewline -ForegroundColor White
Write-Host "http://localhost:8000/docs" -ForegroundColor Green
Write-Host "  -> Akses Mobile dari HP  : " -NoNewline -ForegroundColor White
Write-Host "http://${primaryIP}:8000/api/v1" -ForegroundColor Yellow

# ------------------------------------------------------------------------------
# 3. NYALAKAN FASTAPI BACKEND (0.0.0.0:8000)
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[3/4] Menjalankan FastAPI Backend..." -ForegroundColor Cyan
$backendPython = Join-Path $ROOT_DIR "backend\venv\Scripts\python.exe"
$backendDir = Join-Path $ROOT_DIR "backend"

if (Test-Path $backendPython) {
    $backendCmd = "title Pesantren AI - FastAPI Backend && cd `"$backendDir`" && set PYTHONPATH=. && `"$backendPython`" -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload"
    Start-Process "cmd.exe" -ArgumentList "/k", $backendCmd -WindowStyle Normal
    Write-Host "  -> FastAPI Backend berjalan di jendela terpisah (0.0.0.0:8000)" -ForegroundColor Green
} else {
    Write-Host "  -> Error: Venv Backend tidak ditemukan di: $backendPython" -ForegroundColor Red
}

# ------------------------------------------------------------------------------
# 4. NYALAKAN WEB DASHBOARD REACT (VITE 5173)
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[4/4] Menjalankan Web Dashboard React (Vite)..." -ForegroundColor Cyan
$webDir = Join-Path $ROOT_DIR "web-dashboard"

if (Test-Path (Join-Path $webDir "package.json")) {
    $webCmd = "title Pesantren AI - Web Dashboard && cd `"$webDir`" && npm run dev"
    Start-Process "cmd.exe" -ArgumentList "/k", $webCmd -WindowStyle Normal
    Write-Host "  -> Web Dashboard berjalan di jendela terpisah (localhost:5173)" -ForegroundColor Green
} else {
    Write-Host "  -> Error: Folder web-dashboard tidak ditemukan" -ForegroundColor Red
}

# ------------------------------------------------------------------------------
# RINGKASAN PANDUAN PENGUJIAN INFINIX NOTE 50 PRO
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host "              SISTEM PESANTREN AI SIAP DIGUNAKAN!                             " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host ""
Write-Host " [TIPS KONEKSI HP INFINIX NOTE 50 PRO]:" -ForegroundColor Yellow
Write-Host " 1. METODE USB DEBUGGING (PALING CEPAT & STABIL):" -ForegroundColor White
Write-Host "    - Tancapkan kabel USB dari laptop ke Infinix Note 50 Pro." -ForegroundColor Gray
Write-Host "    - Jalankan port-forwarding di terminal baru:" -ForegroundColor Gray
Write-Host "      adb reverse tcp:8000 tcp:8000" -ForegroundColor Cyan
Write-Host "    - Di aplikasi Flutter, arahkan base URL ke: http://localhost:8000/api/v1" -ForegroundColor Gray
Write-Host ""
Write-Host " 2. METODE WI-FI LAN (TANPA KABEL):" -ForegroundColor White
Write-Host "    - Hubungkan laptop dan Infinix Note 50 Pro ke Wi-Fi yang sama." -ForegroundColor Gray
Write-Host "    - Di aplikasi Flutter, arahkan base URL ke: http://${primaryIP}:8000/api/v1" -ForegroundColor Cyan
Write-Host ""
Write-Host " [OPSI AI ENGINE STREAMING]:" -ForegroundColor Yellow
Write-Host " Ingin menyalakan pipeline AI CCTV kamera sekarang? (Y/N)" -NoNewline -ForegroundColor White
$choice = Read-Host " "

if ($choice -match '^[Yy]') {
    $aiPython = Join-Path $ROOT_DIR "ai-engine\venv\Scripts\python.exe"
    $aiDir = Join-Path $ROOT_DIR "ai-engine"
    if (Test-Path $aiPython) {
        $aiCmd = "title Pesantren AI - AI Camera Engine && cd `"$aiDir`" && `"$aiPython`" main_pipeline.py"
        Start-Process "cmd.exe" -ArgumentList "/k", $aiCmd -WindowStyle Normal
        Write-Host "  -> AI Camera Engine pipeline diluncurkan di jendela terpisah!" -ForegroundColor Green
    } else {
        Write-Host "  -> Error: Venv AI Engine tidak ditemukan di: $aiPython" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "Untuk mematikan seluruh service, jalankan: .\stop-pesantren-ai.ps1" -ForegroundColor DarkGray
Write-Host "==============================================================================" -ForegroundColor DarkGreen
