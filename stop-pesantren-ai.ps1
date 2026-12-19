#!/usr/bin/env pwsh
# ==============================================================================
# PESANTREN AI SYSTEM - Unified Safe Service Stopper
# Menghentikan Port 8000, 8765, 5173 (PostgreSQL 5432 tetap dibiarkan berjalan)
# ==============================================================================

$ErrorActionPreference = "Continue"

Write-Host "Menghentikan seluruh layanan Pesantren AI (kecuali PostgreSQL 5432)..." -ForegroundColor Yellow

# 1. Hentikan kamera CV Lab secara aman sebelum mematikan server 8765
try {
    $st = Invoke-RestMethod -Uri "http://127.0.0.1:8765/api/status" -TimeoutSec 2
    if ($st -and $st.state -ne "stopped") {
        $tok = (Invoke-RestMethod -Uri "http://127.0.0.1:8765/api/session" -TimeoutSec 2).token
        Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:8765/api/camera/stop" -Headers @{ "X-Lab-Token" = $tok } -TimeoutSec 3 | Out-Null
        Write-Host "  -> Kamera CV Lab dihentikan dengan aman." -ForegroundColor Green
    }
} catch {
    # Server 8765 tidak aktif atau sudah berhenti
}

# 2. Hentikan proses yang mendengar di port 8000, 8765, dan 5173
foreach ($port in @(8000, 8765, 5173)) {
    $owningPids = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty OwningProcess -Unique
    foreach ($targetPid in $owningPids) {
        if (-not $targetPid) { continue }
        try {
            $procInfo = Get-CimInstance Win32_Process -Filter "ProcessId=$targetPid" -ErrorAction SilentlyContinue
            Stop-Process -Id $targetPid -Force -ErrorAction SilentlyContinue
            if ($procInfo -and $procInfo.ParentProcessId) {
                $parentProc = Get-CimInstance Win32_Process -Filter "ProcessId=$($procInfo.ParentProcessId)" -ErrorAction SilentlyContinue
                if ($parentProc -and ($parentProc.CommandLine -like "*Pesantren AI*" -or $parentProc.CommandLine -like "*uvicorn*" -or $parentProc.CommandLine -like "*npm*")) {
                    Stop-Process -Id $parentProc.ProcessId -Force -ErrorAction SilentlyContinue
                }
            }
            Write-Host "  -> Port $port (PID $targetPid) dihentikan." -ForegroundColor Green
        } catch {
            Write-Host "  -> Gagal menghentikan PID $targetPid di port ${port}: $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

# 3. Tutup jendela cmd launcher berlabel Pesantren AI jika masih tersisa
Get-Process -Name "cmd" -ErrorAction SilentlyContinue | Where-Object {
    $_.MainWindowTitle -like "Pesantren AI -*"
} | Stop-Process -Force -ErrorAction SilentlyContinue

Write-Host "Selesai. Layanan Backend (8000), CV Lab (8765), dan Web (5173) telah dihentikan; PostgreSQL (5432) tetap aktif." -ForegroundColor Cyan
