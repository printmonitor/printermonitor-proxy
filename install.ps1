# PrinterMonitor Pro - Windows Installer
# Run as Administrator:  .\install.ps1 -ApiKey YOUR_API_KEY

param(
    [Parameter(Mandatory=$true)]
    [string]$ApiKey
)

$ErrorActionPreference = "Stop"   # abort on any download/step failure (no half-installs)

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "PrinterMonitor Pro - Windows Installation" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Must be Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "ERROR: This script must be run as Administrator!" -ForegroundColor Red
    Write-Host "Right-click PowerShell and select 'Run as Administrator'" -ForegroundColor Yellow
    exit 1
}

# Validate API key (tokens have no whitespace)
if ($ApiKey -match '\s') {
    Write-Host "ERROR: API key looks malformed (contains whitespace)." -ForegroundColor Red
    exit 1
}

# Installation directory
$installDir = "C:\Program Files\PrinterMonitor"
Write-Host "[1/7] Creating installation directory..." -ForegroundColor Green
New-Item -ItemType Directory -Force -Path $installDir | Out-Null

# Check for Python
Write-Host "[2/7] Checking for Python..." -ForegroundColor Green
$havePython = $true
try { $pythonVersion = (python --version) 2>&1; Write-Host "  Found: $pythonVersion" -ForegroundColor Gray }
catch { $havePython = $false }
if (-not $havePython) {
    Write-Host "  Python not found. Installing Python 3.11..." -ForegroundColor Yellow
    $pythonUrl = "https://www.python.org/ftp/python/3.11.8/python-3.11.8-amd64.exe"
    $pythonInstaller = "$env:TEMP\python-installer.exe"
    Invoke-WebRequest -Uri $pythonUrl -OutFile $pythonInstaller
    Start-Process -FilePath $pythonInstaller -Args "/quiet InstallAllUsers=1 PrependPath=1" -Wait
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
    Remove-Item $pythonInstaller
    Write-Host "  Python installed." -ForegroundColor Green
}

# Download proxy (correct repo; code is at archive root)
Write-Host "[3/7] Downloading PrinterMonitor Pro proxy..." -ForegroundColor Green
$repoUrl = "https://github.com/printmonitor/printermonitor-proxy/archive/refs/heads/main.zip"
$zipFile = "$env:TEMP\printermonitor-proxy.zip"
$extractDir = "$env:TEMP\printermonitor-extract"
Invoke-WebRequest -Uri $repoUrl -OutFile $zipFile
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path $extractDir) { Remove-Item $extractDir -Recurse -Force }
[System.IO.Compression.ZipFile]::ExtractToDirectory($zipFile, $extractDir)
Copy-Item -Path "$extractDir\printermonitor-proxy-main\*" -Destination $installDir -Recurse -Force
Remove-Item $zipFile
Remove-Item $extractDir -Recurse -Force

# Python environment
Write-Host "[4/7] Setting up Python environment..." -ForegroundColor Green
Set-Location $installDir
python -m venv venv
& "$installDir\venv\Scripts\python.exe" -m pip install --upgrade pip --quiet
& "$installDir\venv\Scripts\python.exe" -m pip install -r requirements.txt --quiet
Write-Host "  Installed Python packages" -ForegroundColor Gray

# Configuration (.env) - written ASCII (no BOM) so dotenv parses the first key
Write-Host "[5/7] Configuring proxy..." -ForegroundColor Green
$envContent = @"
MONITOR_MODE=cloud
CLOUD_API_URL=https://api.prntr.org
CLOUD_API_KEY=$ApiKey
CLOUD_ENABLE_BUFFER=true
SNMP_COMMUNITY=public
SNMP_TIMEOUT=2
SNMP_PORT=161
MONITOR_INTERVAL=300
DISCOVERY_ENABLED=false
"@
$envPath = "$installDir\.env"
Set-Content -Path $envPath -Value $envContent -Encoding ascii

# Lock down .env - remove inherited access, allow only SYSTEM + Administrators
icacls $envPath /inheritance:r | Out-Null
icacls $envPath /grant:r "SYSTEM:(R)" "Administrators:(R)" | Out-Null
Write-Host "  Configuration saved and access-restricted" -ForegroundColor Gray

# Windows service via NSSM
Write-Host "[6/7] Installing Windows Service..." -ForegroundColor Green
# NOTE: NSSM is fetched from nssm.cc unverified. For production, host a copy you trust
#       or verify its SHA256 before use. Service runs as LocalSystem by default;
#       consider a least-privilege service account.
$nssmUrl = "https://nssm.cc/release/nssm-2.24.zip"
$nssmZip = "$env:TEMP\nssm.zip"
$nssmExtract = "$env:TEMP\nssm-extract"
Invoke-WebRequest -Uri $nssmUrl -OutFile $nssmZip
if (Test-Path $nssmExtract) { Remove-Item $nssmExtract -Recurse -Force }
[System.IO.Compression.ZipFile]::ExtractToDirectory($nssmZip, $nssmExtract)
Copy-Item "$nssmExtract\nssm-2.24\win64\nssm.exe" "$installDir\nssm.exe" -Force
Remove-Item $nssmZip
Remove-Item $nssmExtract -Recurse -Force

New-Item -ItemType Directory -Force -Path "$installDir\logs" | Out-Null
$pythonExe = "$installDir\venv\Scripts\python.exe"
$scriptPath = "$installDir\src\main.py"

# Reinstall cleanly if a previous service exists
& "$installDir\nssm.exe" stop PrinterMonitorProxy 2>$null | Out-Null
& "$installDir\nssm.exe" remove PrinterMonitorProxy confirm 2>$null | Out-Null

& "$installDir\nssm.exe" install PrinterMonitorProxy $pythonExe $scriptPath loop
& "$installDir\nssm.exe" set PrinterMonitorProxy AppDirectory $installDir
& "$installDir\nssm.exe" set PrinterMonitorProxy DisplayName "PrinterMonitor Pro Proxy"
& "$installDir\nssm.exe" set PrinterMonitorProxy Description "Monitors printers and sends metrics to PrinterMonitor Pro cloud"
& "$installDir\nssm.exe" set PrinterMonitorProxy Start SERVICE_AUTO_START
& "$installDir\nssm.exe" set PrinterMonitorProxy AppStdout "$installDir\logs\output.log"
& "$installDir\nssm.exe" set PrinterMonitorProxy AppStderr "$installDir\logs\error.log"
Write-Host "  Service installed" -ForegroundColor Gray

# Start
Write-Host "[7/7] Starting service..." -ForegroundColor Green
Start-Service PrinterMonitorProxy
Start-Sleep -Seconds 2

$service = Get-Service PrinterMonitorProxy
if ($service.Status -eq "Running") {
    Write-Host ""
    Write-Host "============================================" -ForegroundColor Green
    Write-Host "Installation Complete!" -ForegroundColor Green
    Write-Host "============================================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Service Status: Running" -ForegroundColor Green
    Write-Host "Installation Directory: $installDir" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Useful Commands:" -ForegroundColor Cyan
    Write-Host "  Start:    Start-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Stop:     Stop-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Restart:  Restart-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Status:   Get-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Logs:     Get-Content '$installDir\logs\output.log' -Tail 50" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Your printers will appear in the dashboard within 5-10 minutes!" -ForegroundColor Yellow
    Write-Host ""
} else {
    Write-Host ""
    Write-Host "WARNING: Service installed but not running!" -ForegroundColor Yellow
    Write-Host "Check logs at: $installDir\logs\error.log" -ForegroundColor Gray
    exit 1
}
