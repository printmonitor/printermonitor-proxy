# PrinterMonitor Pro - Windows Installer
# Run as Administrator

param(
    [Parameter(Mandatory=$true)]
    [string]$ApiKey
)

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "PrinterMonitor Pro - Windows Installation" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "ERROR: This script must be run as Administrator!" -ForegroundColor Red
    Write-Host "Right-click PowerShell and select 'Run as Administrator'" -ForegroundColor Yellow
    exit 1
}

# Installation directory
$installDir = "C:\Program Files\PrinterMonitor"
Write-Host "[1/7] Creating installation directory..." -ForegroundColor Green
New-Item -ItemType Directory -Force -Path $installDir | Out-Null

# Check for Python
Write-Host "[2/7] Checking for Python..." -ForegroundColor Green
try {
    $pythonVersion = python --version 2>&1
    Write-Host "  Found: $pythonVersion" -ForegroundColor Gray
} catch {
    Write-Host "  Python not found. Installing Python..." -ForegroundColor Yellow
    
    # Download Python installer
    $pythonUrl = "https://www.python.org/ftp/python/3.11.8/python-3.11.8-amd64.exe"
    $pythonInstaller = "$env:TEMP\python-installer.exe"
    
    Write-Host "  Downloading Python 3.11..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $pythonUrl -OutFile $pythonInstaller
    
    Write-Host "  Installing Python..." -ForegroundColor Yellow
    Start-Process -FilePath $pythonInstaller -Args "/quiet InstallAllUsers=1 PrependPath=1" -Wait
    
    # Refresh PATH
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
    
    Remove-Item $pythonInstaller
    Write-Host "  Python installed successfully!" -ForegroundColor Green
}

# Download proxy files
Write-Host "[3/7] Downloading PrinterMonitor Pro proxy..." -ForegroundColor Green
$repoUrl = "https://github.com/printmonitor/printermonitor-proxy/archive/refs/heads/main.zip"
$zipFile = "$env:TEMP\printermonitor-proxy.zip"

Invoke-WebRequest -Uri $repoUrl -OutFile $zipFile

# Extract
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::ExtractToDirectory($zipFile, "$env:TEMP\printermonitor-extract")

# Copy files
Copy-Item -Path "$env:TEMP\printermonitor-extract\printermonitor-proxy-main\*" -Destination $installDir -Recurse -Force

# Cleanup
Remove-Item $zipFile
Remove-Item "$env:TEMP\printermonitor-extract" -Recurse -Force

# Create virtual environment
Write-Host "[4/7] Setting up Python environment..." -ForegroundColor Green
Set-Location $installDir
python -m venv venv

# Activate venv and install dependencies
& "$installDir\venv\Scripts\Activate.ps1"
python -m pip install --upgrade pip --quiet
pip install -r requirements.txt --quiet

Write-Host "  Installed Python packages" -ForegroundColor Gray

# Create .env file
Write-Host "[5/7] Configuring proxy..." -ForegroundColor Green
$envContent = @"
MONITOR_MODE=cloud
CLOUD_API_URL=https://api.prntr.org
CLOUD_API_KEY=$ApiKey
SNMP_COMMUNITY=public
MONITOR_INTERVAL=300
CLOUD_ENABLE_BUFFER=true
"@

Set-Content -Path "$installDir\.env" -Value $envContent
Write-Host "  Configuration saved" -ForegroundColor Gray

# Create Windows Service using NSSM
Write-Host "[6/7] Installing Windows Service..." -ForegroundColor Green

# Download NSSM (Non-Sucking Service Manager)
$nssmUrl = "https://nssm.cc/release/nssm-2.24.zip"
$nssmZip = "$env:TEMP\nssm.zip"
Invoke-WebRequest -Uri $nssmUrl -OutFile $nssmZip

[System.IO.Compression.ZipFile]::ExtractToDirectory($nssmZip, "$env:TEMP\nssm-extract")
Copy-Item "$env:TEMP\nssm-extract\nssm-2.24\win64\nssm.exe" "$installDir\nssm.exe"

Remove-Item $nssmZip
Remove-Item "$env:TEMP\nssm-extract" -Recurse -Force

# Install service
$pythonExe = "$installDir\venv\Scripts\python.exe"
$scriptPath = "$installDir\src\main.py"

& "$installDir\nssm.exe" install PrinterMonitorProxy $pythonExe $scriptPath loop
& "$installDir\nssm.exe" set PrinterMonitorProxy AppDirectory $installDir
& "$installDir\nssm.exe" set PrinterMonitorProxy DisplayName "PrinterMonitor Pro Proxy"
& "$installDir\nssm.exe" set PrinterMonitorProxy Description "Monitors printers and sends metrics to PrinterMonitor Pro cloud"
& "$installDir\nssm.exe" set PrinterMonitorProxy Start SERVICE_AUTO_START
& "$installDir\nssm.exe" set PrinterMonitorProxy AppStdout "$installDir\logs\output.log"
& "$installDir\nssm.exe" set PrinterMonitorProxy AppStderr "$installDir\logs\error.log"

# Create logs directory
New-Item -ItemType Directory -Force -Path "$installDir\logs" | Out-Null

Write-Host "  Service installed" -ForegroundColor Gray

# Start service
Write-Host "[7/7] Starting service..." -ForegroundColor Green
Start-Service PrinterMonitorProxy

# Wait a moment
Start-Sleep -Seconds 2

# Check service status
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
    Write-Host "  Start Service:    Start-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Stop Service:     Stop-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Restart Service:  Restart-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  Check Status:     Get-Service PrinterMonitorProxy" -ForegroundColor Gray
    Write-Host "  View Logs:        Get-Content 'C:\Program Files\PrinterMonitor\logs\output.log' -Tail 50" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Your printers will appear in the dashboard within 5-10 minutes!" -ForegroundColor Yellow
    Write-Host ""
} else {
    Write-Host ""
    Write-Host "WARNING: Service installed but not running!" -ForegroundColor Yellow
    Write-Host "Check logs at: $installDir\logs\error.log" -ForegroundColor Gray
    Write-Host ""
}
