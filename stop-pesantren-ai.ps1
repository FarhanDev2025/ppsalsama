#!/usr/bin/env pwsh
# ==============================================================================
# PESANTREN AI SYSTEM - Unified Service Stopper
# ==============================================================================

Write-Host "Menghentikan seluruh service Pesantren AI..." -ForegroundColor Yellow

# 1. Hentikan Uvicorn (FastAPI)
Get-Process -Name "python" -ErrorAction SilentlyContinue | Where-Object { 
    $_.MainWindowTitle -like "*FastAPI Backend*" -or $_.MainWindowTitle -like "*AI Camera Engine*" 
} | Stop-Process -Force -ErrorAction SilentlyContinue

# Hentikan port 8000 jika masih ada listener
$port8000PID = Get-NetTCPConnection -LocalPort 8000 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique
if ($port8000PID) {
    Stop-Process -Id $port8000PID -Force -ErrorAction SilentlyContinue
    Write-Host "  -> Port 8000 (FastAPI Backend) dihentikan." -ForegroundColor Green
}

# 2. Hentikan Vite Dev Server (Node.js)
$port5173PID = Get-NetTCPConnection -LocalPort 5173 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique
if ($port5173PID) {
    Stop-Process -Id $port5173PID -Force -ErrorAction SilentlyContinue
    Write-Host "  -> Port 5173 (Web Dashboard Vite) dihentikan." -ForegroundColor Green
}

Write-Host "Seluruh service Pesantren AI telah dinonaktifkan dengan aman." -ForegroundColor Green
