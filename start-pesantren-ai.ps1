#!/usr/bin/env pwsh
# ==============================================================================
# PESANTREN AI SYSTEM - Unified 1-Click Service & Camera Launcher
# ==============================================================================
# 1. PostgreSQL 18 Service (Port 5432)
# 2. FastAPI Backend API (Port 8000 - 0.0.0.0, tanpa --reload agar stabil)
# 3. CV Lab Service (Port 8765 - otomatis mode lab_active + start kamera 0)
# 4. Web Dashboard React (Port 5173 - Vite dev server)
# 5. ADB Reverse & Flutter Infinix X6855 (138122551I019841) + Browser 5173
# ==============================================================================

$ErrorActionPreference = "Continue"
$ROOT_DIR = $PSScriptRoot
$TARGET_DEVICE = "138122551I019841"
$ANDROID_PKG = "id.pesantren.ai.pesantren_ai_mobile"
$hasError = $false

function Test-PortListening {
    param([int]$Port)
    try {
        $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
        return ($null -ne $conn)
    } catch {
        return $false
    }
}

function Wait-Http200 {
    param(
        [string]$Url,
        [int]$TimeoutSec = 30
    )
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $resp = Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec 2 -ErrorAction Stop
            if ($resp.StatusCode -eq 200) {
                return $true
            }
        } catch {
            Start-Sleep -Milliseconds 500
        }
    }
    return $false
}

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host "     PESANTREN AI SYSTEM - UNIFIED 1-CLICK DEMO LAUNCHER                      " -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host ""

# ------------------------------------------------------------------------------
# 1. CEK STATUS DATABASE POSTGRESQL (5432)
# ------------------------------------------------------------------------------
Write-Host "[1/6] Memeriksa PostgreSQL 18 (Port 5432)..." -ForegroundColor Cyan
if (-not (Test-PortListening -Port 5432)) {
    $pgService = Get-Service -Name "postgresql-x64-18" -ErrorAction SilentlyContinue
    if ($pgService -and $pgService.Status -ne "Running") {
        Write-Host "  -> Menyalakan service postgresql-x64-18..." -ForegroundColor Yellow
        Start-Service -Name "postgresql-x64-18" -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
}
if (Test-PortListening -Port 5432) {
    Write-Host "  -> PostgreSQL 18 AKTIF pada port 5432." -ForegroundColor Green
} else {
    Write-Host "  -> PERINGATAN: Port 5432 belum terdeteksi aktif." -ForegroundColor Red
}

# ------------------------------------------------------------------------------
# 2. DETEKSI IP LAN LAPTOP
# ------------------------------------------------------------------------------
$localIPs = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notmatch '^127\.' -and $_.IPAddress -notmatch '^169\.254\.' } |
    Select-Object -ExpandProperty IPAddress
$primaryIP = $localIPs | Select-Object -First 1
if (-not $primaryIP) { $primaryIP = "192.168.0.114" }
Write-Host "  -> IP Wi-Fi/LAN Laptop: $primaryIP" -ForegroundColor Gray

# ------------------------------------------------------------------------------
# 3. FASTAPI BACKEND (0.0.0.0:8000 TANPA --reload)
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[2/6] Memeriksa Backend FastAPI (Port 8000)..." -ForegroundColor Cyan
if (Test-PortListening -Port 8000) {
    if (Wait-Http200 -Url "http://127.0.0.1:8000/health" -TimeoutSec 2) {
        Write-Host "  -> Backend FastAPI pada port 8000 sudah aktif (lewati start ulang)." -ForegroundColor Yellow
    } else {
        $squatter = Get-NetTCPConnection -LocalPort 8000 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty OwningProcess
        $squatterProc = if ($squatter) { Get-CimInstance Win32_Process -Filter "ProcessId=$squatter" -ErrorAction SilentlyContinue } else { $null }
        Write-Host "  -> ERROR: Port 8000 sedang dipakai proses lain (PID ${squatter}: $($squatterProc.CommandLine)) dan BUKAN Backend FastAPI!" -ForegroundColor Red
        Write-Host "  -> Jalankan STOP_SEMUA.bat atau hentikan proses tersebut terlebih dahulu." -ForegroundColor Red
        $hasError = $true
    }
} else {
    $backendPython = Join-Path $ROOT_DIR "backend\venv\Scripts\python.exe"
    $backendDir = Join-Path $ROOT_DIR "backend"
    if (Test-Path $backendPython) {
        $backendCmd = "title Pesantren AI - FastAPI Backend && cd /d `"$backendDir`" && set PYTHONPATH=. && `"$backendPython`" -m uvicorn app.main:app --host 0.0.0.0 --port 8000"
        Start-Process "cmd.exe" -ArgumentList "/k", $backendCmd -WindowStyle Normal
        Write-Host "  -> Menunggu Backend http://127.0.0.1:8000/health merespons 200 OK..." -ForegroundColor Gray
    } else {
        Write-Host "  -> ERROR: Venv Backend tidak ditemukan di $backendPython" -ForegroundColor Red
        $hasError = $true
    }
}

if (Wait-Http200 -Url "http://127.0.0.1:8000/health" -TimeoutSec 30) {
    Write-Host "  -> Backend FastAPI SIAP (200 OK)." -ForegroundColor Green
} else {
    Write-Host "  -> PERINGATAN: Backend /health belum merespons 200 OK dalam 30 detik." -ForegroundColor Red
    $hasError = $true
}

# ------------------------------------------------------------------------------
# 4. CV LAB SERVICE (127.0.0.1:8765) + AUTO MODE lab_active & START KAMERA
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[3/6] Memeriksa CV Lab AI (Port 8765)..." -ForegroundColor Cyan
if (Test-PortListening -Port 8765) {
    Write-Host "  -> Port 8765 sudah aktif (lewati start server baru)." -ForegroundColor Yellow
} else {
    $cvLabDir = [System.IO.Path]::GetFullPath((Join-Path $ROOT_DIR "..\..\Pesantren_AI_Computer_Vision"))
    $cvLabPython = Join-Path $cvLabDir ".venv\Scripts\python.exe"
    if (Test-Path $cvLabPython) {
        $cvLabCmd = "title Pesantren AI - CV Lab Service (127.0.0.1:8765) && cd /d `"$cvLabDir`" && `"$cvLabPython`" -m uvicorn cv_lab.api:app --host 127.0.0.1 --port 8765"
        Start-Process "cmd.exe" -ArgumentList "/k", $cvLabCmd -WindowStyle Normal
        Write-Host "  -> Menunggu CV Lab http://127.0.0.1:8765/api/status siap..." -ForegroundColor Gray
    } else {
        Write-Host "  -> ERROR: Venv CV Lab tidak ditemukan di $cvLabPython" -ForegroundColor Red
    }
}

if (Wait-Http200 -Url "http://127.0.0.1:8765/api/status" -TimeoutSec 30) {
    try {
        $st = Invoke-RestMethod -Uri "http://127.0.0.1:8765/api/status" -TimeoutSec 4
        $tok = (Invoke-RestMethod -Uri "http://127.0.0.1:8765/api/session" -TimeoutSec 4).token
        $hdrs = @{ "X-Lab-Token" = $tok; "Content-Type" = "application/json" }
        if ($st.mode -ne "lab_active") {
            Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:8765/api/mode" -Headers $hdrs -Body '{"mode":"lab_active"}' -TimeoutSec 5 | Out-Null
            Write-Host "  -> Mode CV Lab disetel ke: lab_active" -ForegroundColor Green
        }
        if ($st.state -eq "stopped") {
            Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:8765/api/camera/start" -Headers $hdrs -Body '{"index":0,"width":1920,"height":1080,"fps":30}' -TimeoutSec 5 | Out-Null
            Write-Host "  -> Kamera CV Lab (index 0) dinyalakan otomatis." -ForegroundColor Green
        } else {
            Write-Host "  -> Kamera CV Lab sudah dalam state: $($st.state)" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  -> PERINGATAN: Gagal menyalakan kamera CV Lab otomatis: $($_.Exception.Message)" -ForegroundColor Red
    }
} else {
    Write-Host "  -> PERINGATAN: CV Lab /api/status belum siap dalam 30 detik." -ForegroundColor Red
}

# ------------------------------------------------------------------------------
# 5. REACT WEB DASHBOARD (localhost:5173)
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[4/6] Memeriksa Web Dashboard React (Port 5173)..." -ForegroundColor Cyan
if (Test-PortListening -Port 5173) {
    Write-Host "  -> Port 5173 sudah aktif (lewati start ulang)." -ForegroundColor Yellow
} else {
    $webDir = Join-Path $ROOT_DIR "web-dashboard"
    if (Test-Path (Join-Path $webDir "package.json")) {
        $webCmd = "title Pesantren AI - Web Dashboard && cd /d `"$webDir`" && npm run dev"
        Start-Process "cmd.exe" -ArgumentList "/k", $webCmd -WindowStyle Normal
        $null = Wait-Http200 -Url "http://localhost:5173" -TimeoutSec 20
        Write-Host "  -> React Web Dashboard berjalan di http://localhost:5173" -ForegroundColor Green
    } else {
        Write-Host "  -> ERROR: Folder web-dashboard tidak ditemukan." -ForegroundColor Red
    }
}

# ------------------------------------------------------------------------------
# 6. ADB REVERSE & FLUTTER INFINIX X6855 + BUKA BROWSER
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "[5/6] Memeriksa Perangkat Android ADB ($TARGET_DEVICE)..." -ForegroundColor Cyan
$adbCmd = Get-Command "adb" -ErrorAction SilentlyContinue
if ($adbCmd) {
    $devOut = & adb devices 2>&1
    if ($devOut -match "$TARGET_DEVICE\s+device") {
        & adb -s $TARGET_DEVICE reverse tcp:8000 tcp:8000 | Out-Null
        $null = & adb -s $TARGET_DEVICE shell monkey -p $ANDROID_PKG -c android.intent.category.LAUNCHER 1 2>&1
        Write-Host "  -> HP $TARGET_DEVICE terdeteksi: adb reverse tcp:8000 aktif & aplikasi Flutter dibuka." -ForegroundColor Green
    } else {
        Write-Host "  -> HP $TARGET_DEVICE belum terhubung/siap via ADB (mode Wi-Fi $primaryIP:8000 tetap aktif)." -ForegroundColor Yellow
    }
} else {
    Write-Host "  -> adb tidak ditemukan di PATH; langkah HP dilewati." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "[6/6] Membuka Browser ke http://localhost:5173 ..." -ForegroundColor Cyan
Start-Process "http://localhost:5173"

Write-Host ""
Write-Host "==============================================================================" -ForegroundColor DarkGreen
Write-Host "  SELURUH SISTEM AKTIF: Web http://localhost:5173 | API :8000 | CV Lab :8765  " -ForegroundColor Green
Write-Host "  Untuk menghentikan semua service dengan aman, klik STOP_SEMUA.bat            " -ForegroundColor Gray
Write-Host "==============================================================================" -ForegroundColor DarkGreen
if ($hasError) { exit 1 }
