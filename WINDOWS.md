# PrinterMonitor Pro - Windows Installation

## Prerequisites

- Windows 10 or Windows 11
- Administrator access
- Network access to printers (SNMP port 161)

## Installation

### Step 1: Get Your API Key

1. Go to https://app.prntr.org/login
2. Navigate to Settings → Proxy Devices
3. Click "Add Device"
4. Copy your API key (starts with `pm_device_`)

### Step 2: Download Installer

Download `install.ps1` from:
https://github.com/printmonitor/printermonitor-proxy/raw/main/install.ps1

### Step 3: Run Installer

1. **Right-click PowerShell** and select **"Run as Administrator"**
2. Navigate to the download folder:
```powershell
   cd Downloads
```
3. Allow script execution (if needed):
```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```
4. Run the installer:
```powershell
   .\install.ps1 -ApiKey "pm_device_YOUR_API_KEY_HERE"
```

The installer will:
- ✅ Install Python (if not present)
- ✅ Download proxy software
- ✅ Install dependencies
- ✅ Configure the service
- ✅ Start monitoring automatically

## Managing the Service

### Check Status
```powershell
Get-Service PrinterMonitorProxy
```

### Start Service
```powershell
Start-Service PrinterMonitorProxy
```

### Stop Service
```powershell
Stop-Service PrinterMonitorProxy
```

### Restart Service
```powershell
Restart-Service PrinterMonitorProxy
```

### View Logs
```powershell
# Output log
Get-Content "C:\Program Files\PrinterMonitor\logs\output.log" -Tail 50

# Error log
Get-Content "C:\Program Files\PrinterMonitor\logs\error.log" -Tail 50

# Live monitoring
Get-Content "C:\Program Files\PrinterMonitor\logs\output.log" -Wait
```

## Uninstallation

1. Download `uninstall.ps1`
2. Right-click PowerShell and **"Run as Administrator"**
3. Run:
```powershell
   .\uninstall.ps1
```

## Troubleshooting

### Service Won't Start

Check error logs:
```powershell
Get-Content "C:\Program Files\PrinterMonitor\logs\error.log"
```

### No Printers Found

1. Verify SNMP is enabled on printers
2. Check firewall allows UDP port 161
3. Verify you're on the same network as printers

### Update Configuration

Edit the configuration file:
```powershell
notepad "C:\Program Files\PrinterMonitor\.env"
```

After changes, restart the service:
```powershell
Restart-Service PrinterMonitorProxy
```

## Firewall Configuration

If Windows Firewall is blocking SNMP:

1. Open Windows Defender Firewall
2. Click "Advanced settings"
3. Click "Inbound Rules" → "New Rule"
4. Type: Port
5. Protocol: UDP, Port: 161
6. Action: Allow
7. Name: "SNMP for PrinterMonitor"

## Support

- 📖 Documentation: https://github.com/printmonitor/printermonitor-pro
- 🐛 Issues: https://github.com/printmonitor/printermonitor-proxy/issues
- 📧 Email: support@prntr.org
