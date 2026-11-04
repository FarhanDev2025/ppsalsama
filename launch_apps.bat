@echo off
setlocal

set "PATH=C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools;%PATH%"
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
set "PATH=%JAVA_HOME%\bin;%PATH%"

echo ==============================================================
echo   PESANTREN AI SYSTEM - LAUNCHER BACKEND, WEB DASHBOARD, HP   
echo ==============================================================
echo.

echo [1/3] Menyiapkan ADB Reverse (tcp:8000 -> tcp:8000)...
adb reverse tcp:8000 tcp:8000
echo.

echo [2/3] Menyalakan FastAPI Backend dan Web Dashboard...
start "Pesantren AI - FastAPI Backend" cmd /k "cd /d "%~dp0backend" && set PYTHONPATH=. && "%~dp0backend\venv\Scripts\python.exe" -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload"
start "Pesantren AI - Web Dashboard" cmd /k "cd /d "%~dp0web-dashboard" && npm run dev"
echo.

echo [3/3] Meluncurkan Flutter Mobile App ke HP Infinix (138122551I019841)...
start "Pesantren AI - Mobile App (HP)" cmd /k "cd /d "%~dp0mobile-app" && flutter run -d 138122551I019841"
echo.

echo ==============================================================
echo   SEMUA APLIKASI TELAH DILUNCURKAN DI JENDELA TERPISAH!       
echo   - Backend API PC : http://localhost:8000/docs
echo   - Backend API LAN: http://10.10.1.72:8000/docs
echo   - Web Dashboard  : http://localhost:5173 (LAN: http://10.10.1.72:5173)
echo   - Mobile App (HP): flutter run ke HP (Target API: 10.10.1.72:8000)
echo ==============================================================
