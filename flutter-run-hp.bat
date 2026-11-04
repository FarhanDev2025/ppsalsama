@echo off
setlocal
title Pesantren AI - Flutter Run (HP Infinix)

set "PATH=C:\Users\MAHTUM\AppData\Local\Android\Sdk\platform-tools;%PATH%"
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
set "PATH=%JAVA_HOME%\bin;%PATH%"

echo ==============================================================================
echo       PESANTREN AI - FLUTTER RUN KE HP INFINIX (HOT RELOAD AKTIF)            
echo ==============================================================================
echo.
echo Memeriksa koneksi HP Infinix (138122551I019841)...
adb devices
echo.
echo Menunggu HP Infinix dalam status ONLINE (device)...
echo [CATATAN]: Jika HP masih terbaca 'offline':
echo   1. Buka kunci layar HP.
echo   2. Cabut dan colokkan kembali kabel USB ke HP.
echo   3. Jika muncul pop-up izin USB di layar HP, centang Always & klik OK.
echo.
adb wait-for-device
echo.
echo [OK] HP Infinix siap!
echo Menyiapkan port ADB Reverse (tcp:8000 -> tcp:8000)...
adb reverse tcp:8000 tcp:8000
echo.
echo ==============================================================================
echo Menjalankan 'flutter run' ke HP Infinix...
echo Setelah aplikasi terbuka di HP, Anda dapat menekan:
echo   [r] = Hot Reload (memperbarui tampilan tanpa reset state)
echo   [R] = Hot Restart (mengulang aplikasi dari awal)
echo   [q] = Keluar dari sesi debug
echo ==============================================================================
echo.
cd /d "%~dp0Pesantren-AI-System\mobile-app"
flutter run -d 138122551I019841
pause

