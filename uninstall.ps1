# PrinterMonitor Pro - Windows Uninstaller
# Run as Administrator

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "PrinterMonitor Pro - Uninstaller" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "ERROR: This script must be run as Administrator!" -ForegroundColor Red
    exit 1
}

$installDir = "C:\Program Files\PrinterMonitor"

# Stop and remove service
Write-Host "[1/3] Stopping service..." -ForegroundColor Green
try {
    Stop-Service PrinterMonitorProxy -ErrorAction SilentlyContinue
    & "$installDir\nssm.exe" remove PrinterMonitorProxy confirm
    Write-Host "  Service removed" -ForegroundColor Gray
} catch {
    Write-Host "  Service not found or already removed" -ForegroundColor Yellow
}

# Remove installation directory
Write-Host "[2/3] Removing files..." -ForegroundColor Green
if (Test-Path $installDir) {
    Remove-Item $installDir -Recurse -Force
    Write-Host "  Installation directory removed" -ForegroundColor Gray
} else {
    Write-Host "  Installation directory not found" -ForegroundColor Yellow
}

Write-Host "[3/3] Cleanup complete" -ForegroundColor Green
Write-Host ""
Write-Host "PrinterMonitor Pro has been uninstalled." -ForegroundColor Green
Write-Host ""
