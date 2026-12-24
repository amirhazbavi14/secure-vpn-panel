# Secure VPN Panel v2.5.0 - one-command Windows installer (Python-first).
# Run in PowerShell: irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex
# No admin needed. Installs Git/Python/Node with winget if missing, clones or
# updates the panel, creates Desktop + Start Menu shortcuts, daily auto-update
# task, then launches the Python graphical panel. Safe to run again.
$ErrorActionPreference = "Continue"
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
$RepoUrl = "https://github.com/amirhazbavi14/secure-vpn-panel.git"
$DestDir = Join-Path $env:USERPROFILE "secure-vpn-panel"
function Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Have($cmd) { return [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }
function Ensure($cmd, $wingetId, $label) {
    if (Have $cmd) { Step "$label found"; return }
    Step "Installing $label with winget..."
    if (Have "winget") {
        winget install --id $wingetId -e --accept-source-agreements --accept-package-agreements
        $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
    } else {
        Write-Host "winget not found. Install $label manually, then run this command again." -ForegroundColor Yellow
    }
}
Ensure "git" "Git.Git" "Git"
Ensure "python" "Python.Python.3.12" "Python"
Ensure "node" "OpenJS.NodeJS.LTS" "Node.js"
if (-not (Have "git")) { Write-Host "Git is required. Install it from https://git-scm.com then rerun." -ForegroundColor Red; return }
if (Test-Path (Join-Path $DestDir ".git")) {
    Step "Updating panel..."
    git -C $DestDir pull --ff-only
} else {
    Step "Downloading panel..."
    git clone $RepoUrl $DestDir
}
$PanelPy = Join-Path $DestDir "panel.py"
if (-not (Test-Path $PanelPy)) { Write-Host "panel.py not found in $DestDir" -ForegroundColor Red; return }
$Pythonw = (Get-Command pythonw -ErrorAction SilentlyContinue).Source
if (-not $Pythonw) { $Pythonw = (Get-Command python -ErrorAction SilentlyContinue).Source }
if (-not $Pythonw) { Write-Host "Python not found. Install Python 3.12+ then rerun." -ForegroundColor Red; return }
Step "Creating Desktop and Start Menu shortcuts..."
try {
    $Shell = New-Object -ComObject WScript.Shell
    $Targets = @([Environment]::GetFolderPath("Desktop"), [Environment]::GetFolderPath("Programs"))
    foreach ($Dir in $Targets) {
        $Lnk = $Shell.CreateShortcut((Join-Path $Dir "Secure VPN Panel.lnk"))
        $Lnk.TargetPath = $Pythonw
        $Lnk.Arguments = '"' + $PanelPy + '"'
        $Lnk.WorkingDirectory = $DestDir
        $Lnk.Description = "Secure VPN Panel v2.5.0"
        $Lnk.Save()
    }
} catch { Write-Host "Shortcut creation skipped: $($_.Exception.Message)" -ForegroundColor Yellow }
Step "Setting daily auto-update task..."
try {
    $Action = New-ScheduledTaskAction -Execute "git" -Argument "-C `"$DestDir`" pull --ff-only"
    $Trigger = New-ScheduledTaskTrigger -Daily -At 18:00
    Register-ScheduledTask -TaskName "SecureVPNPanelAutoUpdate" -Action $Action -Trigger $Trigger -Force | Out-Null
} catch { Write-Host "Auto-update task skipped: $($_.Exception.Message)" -ForegroundColor Yellow }
Step "Launching Secure VPN Panel..."
Start-Process -FilePath $Pythonw -ArgumentList ('"' + $PanelPy + '"') -WorkingDirectory $DestDir
Write-Host "Done. Desktop shortcut: Secure VPN Panel" -ForegroundColor Green
Write-Host "Terminal: python panel.py help   |   node panel-cli.js help" -ForegroundColor Green
