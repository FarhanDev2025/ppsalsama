@echo off
title Pesantren AI System - Wi-Fi One-Click Launcher

:: Pastikan Android SDK Platform-Tools & Java JDK tersedia di PATH
if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" (
    set "PATH=%LOCALAPPDATA%\Android\Sdk\platform-tools;%PATH%"
) else if exist "C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools\adb.exe" (
    set "PATH=C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools;%PATH%"
)
if exist "C:\Program Files\Android\Android Studio\jbr\bin\java.exe" (
    set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
    set "PATH=C:\Program Files\Android\Android Studio\jbr\bin;%PATH%"
)

:: Routing untuk masing-masing jendela terminal paralel
if /i "%~1"=="--backend" goto :TERMINAL_BACKEND
if /i "%~1"=="--web" goto :TERMINAL_WEB
if /i "%~1"=="--mobile" goto :TERMINAL_MOBILE

echo ==============================================================================
echo   PESANTREN AI SYSTEM - ONE-CLICK WI-FI LAUNCHER (BACKEND + WEB + MOBILE)
echo ==============================================================================
echo.
echo Membuka 3 jendela terminal baru secara paralel...
echo.

:: 1. Terminal 1: Backend (FastAPI + Virtual Environment)
start "Terminal 1 - Backend FastAPI (Port 8000)" cmd /k call "%~f0" --backend

:: 2. Terminal 2: Web Dashboard (Vite / React)
start "Terminal 2 - Web Dashboard (Vite)" cmd /k call "%~f0" --web

:: 3. Terminal 3: Mobile App (Flutter via Wireless ADB)
start "Terminal 3 - Mobile Flutter (Wi-Fi ADB)" cmd /k call "%~f0" --mobile

echo ==============================================================================
echo   3 TERMINAL BERHASIL DILUNCURKAN!
echo   - Terminal 1 : Backend API   -^> http://0.0.0.0:8000/docs
echo   - Terminal 2 : Web Dashboard -^> http://localhost:5173 (^& LAN IP)
echo   - Terminal 3 : Mobile App    -^> Masukkan IP ^& Port HP di Terminal 3
echo ==============================================================================
goto :EOF

:: ==============================================================================
:: TERMINAL 1 - BACKEND (FASTAPI)
:: ==============================================================================
:TERMINAL_BACKEND
title Terminal 1 - Backend FastAPI (Port 8000)
echo ==============================================================================
echo   [TERMINAL 1] MENJALANKAN BACKEND FASTAPI
echo ==============================================================================
cd /d "%~dp0backend"
if errorlevel 1 (
    echo [ERROR] Direktori backend tidak ditemukan: "%~dp0backend"
    goto :EOF
)
if not exist "venv\Scripts\activate.bat" (
    echo [ERROR] Virtual environment tidak ditemukan di "venv\Scripts\activate.bat"
    goto :EOF
)
call venv\Scripts\activate
set "PYTHONPATH=."
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
goto :EOF

:: ==============================================================================
:: TERMINAL 2 - WEB DASHBOARD (VITE)
:: ==============================================================================
:TERMINAL_WEB
title Terminal 2 - Web Dashboard (Vite)
echo ==============================================================================
echo   [TERMINAL 2] MENJALANKAN WEB DASHBOARD (VITE --host)
echo ==============================================================================
cd /d "%~dp0web-dashboard"
if errorlevel 1 (
    echo [ERROR] Direktori web-dashboard tidak ditemukan: "%~dp0web-dashboard"
    goto :EOF
)
call npm run dev -- --host
goto :EOF

:: ==============================================================================
:: TERMINAL 3 - MOBILE / FLUTTER (WIRELESS ADB)
:: ==============================================================================
:TERMINAL_MOBILE
title Terminal 3 - Mobile Flutter (Wi-Fi ADB)
echo ==============================================================================
echo   [TERMINAL 3] MENJALANKAN FLUTTER MOBILE APP VIA WI-FI ADB
echo ==============================================================================
cd /d "%~dp0mobile-app"
if errorlevel 1 (
    echo [ERROR] Direktori mobile-app tidak ditemukan: "%~dp0mobile-app"
    goto :EOF
)
where adb >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Perintah 'adb' tidak ditemukan. Pastikan Android SDK platform-tools terpasang.
    goto :EOF
)
echo [TIPS] Pastikan HP ^& Laptop berada di Wi-Fi yang sama dan Wireless Debugging aktif.
echo        ^(Tekan Enter langsung jika perangkat sudah terhubung via ADB^)
echo.
set "ip_hp="
set /p ip_hp="Masukkan IP & Port HP (contoh 192.168.0.173:5555): "
if not defined ip_hp goto :SKIP_ADB_CONNECT
set "ip_hp=%ip_hp: =%"
if "%ip_hp%"=="" goto :SKIP_ADB_CONNECT
echo.
echo Menghubungkan ADB ke %ip_hp% ...
adb connect %ip_hp%
echo Menunggu koneksi ADB stabil (3 detik)...
timeout /t 3 /nobreak >nul 2>&1 || ping -n 4 127.0.0.1 >nul

:SKIP_ADB_CONNECT
echo.
echo Daftar perangkat ADB terhubung:
adb devices
echo.
echo Menjalankan Flutter ^(tekan 'r' Hot Reload, 'R' Hot Restart, 'q' Keluar^)...
call flutter run
goto :EOF

