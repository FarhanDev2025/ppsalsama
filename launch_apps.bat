@echo off
setlocal

set "PATH=C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools;%PATH%"
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
set "PATH=%JAVA_HOME%\bin;%PATH%"

echo ==============================================================================
echo     PESANTREN AI SYSTEM - EKSEKUSI SERENTAK 3 TERMINAL (BACKEND, WEB, HP)    
echo ==============================================================================
echo.

echo [1/3] Menyiapkan ADB Reverse Port Forwarding (8000)...
adb reverse tcp:8000 tcp:8000
echo.

echo [2/3] Menjalankan Terminal 1 (FastAPI Backend) dan Terminal 2 (Web Dashboard)...
start "TERMINAL 1 - FastAPI Backend (0.0.0.0:8000)" cmd /k "cd /d "%~dp0backend" && set PYTHONPATH=. && call "%~dp0backend\venv\Scripts\activate.bat" && uvicorn main:app --host 0.0.0.0 --port 8000 --reload"
start "TERMINAL 2 - Web Dashboard Vite (--host)" cmd /k "cd /d "%~dp0web-dashboard" && npm run dev -- --host"
echo.

echo [3/3] Menjalankan Terminal 3 (Flutter Mobile App) ke HP Infinix...
start "TERMINAL 3 - Flutter Mobile App (HOT RELOAD AKTIF)" cmd /k "cd /d "%~dp0mobile-app" && echo Menunggu HP Infinix (138122551I019841) terhubung... && adb wait-for-device && adb reverse tcp:8000 tcp:8000 && flutter run -d 138122551I019841"
echo.

echo ==============================================================================
echo   SEMUA 3 TERMINAL TELAH DILUNCURKAN!                                        
echo   - Terminal 1: Backend aktif di http://10.10.1.72:8000/docs                  
echo   - Terminal 2: Web aktif di http://10.10.1.72:5173                          
echo   - Terminal 3: Flutter Run aktif (tekan 'r' Hot Reload, 'R' Hot Restart)    
echo ==============================================================================
