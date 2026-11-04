#!/usr/bin/env pwsh
# ==============================================================================
# PESANTREN AI MOBILE - Testing & Launcher Tool (HP Android Fisik)
# Hemat RAM: Tanpa Emulator Android Studio
# ==============================================================================

$ErrorActionPreference = "Continue"
$ROOT_DIR = $PSScriptRoot
$MOBILE_DIR = Join-Path $ROOT_DIR "mobile-app"

# 1. Pastikan Environment Variable ADB & JAVA_HOME aktif pada sesi ini
$platformTools = "C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools"
if ((Test-Path $platformTools) -and ($env:Path -notlike "*platform-tools*")) {
    $env:Path = "$platformTools;" + $env:Path
}
$jbrPath = "C:\Program Files\Android\Android Studio\jbr"
if ((Test-Path $jbrPath) -and (-not $env:JAVA_HOME)) {
    $env:JAVA_HOME = $jbrPath
    $env:Path = "$jbrPath\bin;" + $env:Path
}

function Show-Header {
    Clear-Host
    Write-Host "==============================================================================" -ForegroundColor DarkGreen
    Write-Host "       PESANTREN AI - PENGUJIAN MOBILE HP ANDROID FISIK (TANPA EMULATOR)      " -ForegroundColor Green
    Write-Host "==============================================================================" -ForegroundColor DarkGreen
    Write-Host ""
}

function Check-Backend {
    $port8000 = Get-NetTCPConnection -LocalPort 8000 -ErrorAction SilentlyContinue
    if ($port8000) {
        Write-Host "  [OK] Backend FastAPI aktif di port 8000." -ForegroundColor Green
        return $true
    } else {
        Write-Host "  [PERINGATAN] Backend FastAPI (port 8000) belum terdeteksi aktif!" -ForegroundColor Yellow
        Write-Host "  Disarankan menyalakan backend terlebih dahulu via: .\start-pesantren-ai.ps1" -ForegroundColor Gray
        return $false
    }
}

function Check-AdbDevices {
    Write-Host "Memeriksa perangkat Android yang terhubung via USB..." -ForegroundColor Cyan
    $output = & adb devices | Out-String
    Write-Host $output.Trim() -ForegroundColor White

    $deviceLines = ($output -split "`r?`n") | Where-Object { 
        $_ -match '\bdevice$' 
    }

    if ($deviceLines.Count -eq 0) {
        Write-Host ""
        Write-Host "  [X] Belum ada HP Android yang siap (device status terhubung)." -ForegroundColor Yellow
        Write-Host "  Pastikan:" -ForegroundColor Yellow
        Write-Host "  1. Kabel USB terhubung dari HP ke Laptop." -ForegroundColor Gray
        Write-Host "  2. Mode USB dipilih: 'File Transfer' / 'MTP' (bukan hanya Charging)." -ForegroundColor Gray
        Write-Host "  3. 'USB Debugging' di Opsi Pengembang (Developer Options) sudah ON." -ForegroundColor Gray
        Write-Host "  4. Jika muncul dialog popup 'Allow USB Debugging?' di layar HP, centang Always & klik OK." -ForegroundColor Gray
        Write-Host ""
        return $null
    }

    $deviceId = ($deviceLines[0] -split '\s+')[0]
    Write-Host "  [OK] HP Android Terdeteksi: $deviceId" -ForegroundColor Green
    return $deviceId
}

function Setup-AdbReverse {
    Write-Host "`nMenyiapkan ADB Reverse Port Forwarding (Port 8000)..." -ForegroundColor Cyan
    $revResult = & adb reverse tcp:8000 tcp:8000 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  [BERHASIL] ADB Reverse aktif: HP dapat mengakses Backend via http://localhost:8000" -ForegroundColor Green
        return $true
    } else {
        Write-Host "  [GAGAL] Gagal menyetel ADB Reverse: $revResult" -ForegroundColor Red
        return $false
    }
}

function Get-LanIP {
    $localIPs = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | 
        Where-Object { $_.IPAddress -notmatch '^127\.' -and $_.IPAddress -notmatch '^169\.254\.' } | 
        Select-Object -ExpandProperty IPAddress
    $primaryIP = $localIPs | Select-Object -First 1
    if (-not $primaryIP) { $primaryIP = "192.168.1.xxx" }
    return $primaryIP
}

Show-Header
Write-Host "Pilih mode pengujian yang ingin Anda lakukan:" -ForegroundColor Yellow
Write-Host ""
Write-Host " [1] Uji Coba Cepat (Hot Reload) via USB + ADB Reverse [Rekomendasi Utama]" -ForegroundColor Cyan
Write-Host "     -> Mengirim app ke HP secara langsung, mendukung Hot Reload (r/R), hemat waktu."
Write-Host ""
Write-Host " [2] Aktifkan ADB Reverse Saja (tcp:8000 -> tcp:8000)" -ForegroundColor White
Write-Host "     -> Jika ingin menjalankan 'flutter run' sendiri atau debug dari VS Code / IDE."
Write-Host ""
Write-Host " [3] Build Debug APK (Mode ADB Reverse / Localhost)" -ForegroundColor White
Write-Host "     -> Membuat file app-debug.apk yang siap diinstal ke HP (terhubung kabel USB)."
Write-Host ""
Write-Host " [4] Build Debug APK (Mode Wi-Fi LAN / Tanpa Kabel)" -ForegroundColor White
Write-Host "     -> Mengarahkan API_HOST ke IP Wi-Fi laptop agar HP bisa pakai tanpa kabel USB."
Write-Host ""
Write-Host " [5] Cek Status Sambungan HP (adb devices)" -ForegroundColor White
Write-Host ""
Write-Host " [0] Keluar" -ForegroundColor DarkGray
Write-Host ""

$pilihan = Read-Host "Masukkan pilihan Anda (1/2/3/4/5/0)"

switch ($pilihan) {
    "1" {
        Show-Header
        Write-Host "=== METODE 1: UJI COBA LANGSUNG DENGAN HOT RELOAD ===" -ForegroundColor Cyan
        Write-Host ""
        Check-Backend
        Write-Host ""
        $device = Check-AdbDevices
        if (-not $device) {
            Write-Host "Silakan hubungkan HP Anda dan jalankan kembali script ini." -ForegroundColor Yellow
            pause
            exit
        }

        Setup-AdbReverse
        Write-Host ""
        Write-Host "Menjalankan Flutter Run ke perangkat $device..." -ForegroundColor Cyan
        Write-Host "Catatan: Di terminal Flutter nanti, tekan 'r' untuk Hot Reload atau 'R' untuk Hot Restart." -ForegroundColor Yellow
        Write-Host "==============================================================================" -ForegroundColor DarkGreen
        Set-Location $MOBILE_DIR
        flutter run -d $device
    }

    "2" {
        Show-Header
        Write-Host "=== METODE 2: AKTIFKAN ADB REVERSE ===" -ForegroundColor Cyan
        Write-Host ""
        $device = Check-AdbDevices
        if ($device) {
            Setup-AdbReverse
        }
        pause
    }

    "3" {
        Show-Header
        Write-Host "=== METODE 3: BUILD DEBUG APK (DEFAULT LOCALHOST + ADB REVERSE) ===" -ForegroundColor Cyan
        Write-Host "Aplikasi akan diarahkan ke http://localhost:8000/api/v1" -ForegroundColor Gray
        Write-Host "Memulai proses build debug APK..." -ForegroundColor Cyan
        Set-Location $MOBILE_DIR
        flutter build apk --debug

        $apkPath = Join-Path $MOBILE_DIR "build\app\outputs\flutter-apk\app-debug.apk"
        if (Test-Path $apkPath) {
            Write-Host ""
            Write-Host "==============================================================================" -ForegroundColor Green
            Write-Host "[BERHASIL] File APK Debug telah siap!" -ForegroundColor Green
            Write-Host "Lokasi File : $apkPath" -ForegroundColor White
            Write-Host "Ukuran File : $((Get-Item $apkPath).Length / 1MB | ForEach-Object { '{0:N2} MB' -f $_ })" -ForegroundColor Yellow
            Write-Host "==============================================================================" -ForegroundColor Green
            Write-Host ""
            
            $installChoice = Read-Host "Apakah Anda ingin langsung menginstall APK ini ke HP Android sekarang? (Y/N)"
            if ($installChoice -match '^[Yy]') {
                $dev = Check-AdbDevices
                if ($dev) {
                    Setup-AdbReverse
                    Write-Host "Menginstall APK ke HP..." -ForegroundColor Cyan
                    & adb install -r $apkPath
                    Write-Host "Pemasangan selesai! Buka aplikasi Pesantren AI di HP Anda." -ForegroundColor Green
                }
            }
        }
        pause
    }

    "4" {
        Show-Header
        $defaultIP = Get-LanIP
        Write-Host "=== METODE 4: BUILD DEBUG APK (WI-FI LAN / STANDALONE) ===" -ForegroundColor Cyan
        Write-Host "Aplikasi akan diarahkan ke IP Wi-Fi laptop sehingga HP tidak membutuhkan kabel USB." -ForegroundColor Gray
        Write-Host "IP Laptop terdeteksi: $defaultIP" -ForegroundColor Yellow
        $customIP = Read-Host "Tekan [Enter] untuk menggunakan IP di atas, atau ketikkan IP lain"
        if ([string]::IsNullOrWhiteSpace($customIP)) {
            $customIP = $defaultIP
        }

        Write-Host ""
        Write-Host "Memulai build debug APK dengan API_HOST = $customIP ..." -ForegroundColor Cyan
        Set-Location $MOBILE_DIR
        flutter build apk --debug --dart-define="API_HOST=$customIP"

        $apkPath = Join-Path $MOBILE_DIR "build\app\outputs\flutter-apk\app-debug.apk"
        if (Test-Path $apkPath) {
            Write-Host ""
            Write-Host "==============================================================================" -ForegroundColor Green
            Write-Host "[BERHASIL] File APK Debug (Mode Wi-Fi) telah siap!" -ForegroundColor Green
            Write-Host "Lokasi File  : $apkPath" -ForegroundColor White
            Write-Host "Target API   : http://${customIP}:8000/api/v1" -ForegroundColor Yellow
            Write-Host "Ukuran File  : $((Get-Item $apkPath).Length / 1MB | ForEach-Object { '{0:N2} MB' -f $_ })" -ForegroundColor Yellow
            Write-Host "==============================================================================" -ForegroundColor Green
            Write-Host ""
            
            $installChoice = Read-Host "Apakah Anda ingin langsung menginstall APK ini ke HP Android yang tercolok? (Y/N)"
            if ($installChoice -match '^[Yy]') {
                $dev = Check-AdbDevices
                if ($dev) {
                    Write-Host "Menginstall APK ke HP..." -ForegroundColor Cyan
                    & adb install -r $apkPath
                    Write-Host "Pemasangan selesai! Pastikan HP dan laptop terhubung ke Wi-Fi yang sama." -ForegroundColor Green
                }
            }
        }
        pause
    }

    "5" {
        Show-Header
        Write-Host "=== STATUS SAMBUNGAN PERANGKAT ===" -ForegroundColor Cyan
        Check-AdbDevices
        Write-Host ""
        pause
    }

    default {
        Write-Host "Selesai." -ForegroundColor Gray
    }
}
