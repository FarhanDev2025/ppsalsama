@echo off
setlocal
cd /d "%~dp0Pesantren-AI-System"
echo ==============================================================
echo        PUSH KODE PESANTREN-AI-SYSTEM KE GITHUB
echo ==============================================================
echo Remote: https://github.com/FarhanDev2025/ppsalsama.git
echo Branch: main
echo.
echo Melakukan push ke GitHub...
echo (Jika muncul jendela login GitHub di browser, silakan klik 'Sign in with your browser')
echo.
git push -u origin main
echo.
pause
