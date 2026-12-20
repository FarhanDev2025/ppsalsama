@echo off
setlocal

set "PATH=C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools;%PATH%"
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
set "PATH=%JAVA_HOME%\bin;%PATH%"

echo ==============================================================================
echo     PESANTREN AI SYSTEM - EKSEKUSI SERENTAK (BACKEND, AI ENGINE, WEB, HP)    
echo ==============================================================================
echo.

echo [1/4] Menyiapkan ADB Reverse Port Forwarding (8000)...
adb reverse tcp:8000 tcp:8000
echo.

echo [2/4] Menjalankan Terminal 1 (FastAPI Backend) dan Terminal 2 (Web Dashboard)...
start "TERMINAL 1 - FastAPI Backend (0.0.0.0:8000)" cmd /k "cd /d "%~dp0backend" && set PYTHONPATH=. && .\venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload"
start "TERMINAL 2 - Web Dashboard Vite (--host)" cmd /k "cd /d "%~dp0web-dashboard" && npm run dev -- --host"
echo.

echo [3/4] Menjalankan Terminal 3 (AI Microservice Biometrik ArcFace Port 8001)...
start "TERMINAL 3 - AI Engine Microservice (0.0.0.0:8001)" cmd /k "cd /d "%~dp0ai-engine" && .\venv\Scripts\python.exe server.py"
echo.

echo [4/4] Menjalankan Terminal 4 (Flutter Mobile App)...
start "TERMINAL 4 - Flutter Mobile App (HOT RELOAD AKTIF)" cmd /k "cd /d "%~dp0mobile-app" && echo Menunggu perangkat HP/Emulator terhubung... && adb wait-for-device && adb reverse tcp:8000 tcp:8000 && (flutter run -d 138122551I019841 || flutter run)"
echo.

echo ==============================================================================
echo   SEMUA 4 TERMINAL TELAH DILUNCURKAN!                                        
echo   - Terminal 1: Backend aktif di http://192.168.0.114:8000/docs                  
echo   - Terminal 2: Web aktif di http://192.168.0.114:5173                          
echo   - Terminal 3: AI Engine Port 8001 (Face Enrollment ^& Camera Test)          
echo   - Terminal 4: Flutter Run aktif (tekan 'r' Hot Reload, 'R' Hot Restart)    
echo ==============================================================================
