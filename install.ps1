# Secure VPN Panel v2.5.1 - one-command Windows installer (Python-first).
# Run in PowerShell: irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex
# No admin needed. Installs Git/Python/Node with winget if missing or broken,
# clones or updates the panel, creates Desktop + Start Menu shortcuts pinned
# to the VERIFIED pythonw.exe full path, daily auto-update task, then launches
# the Python graphical panel. Safe to run again (it also repairs Python).
# v2.5.1 fix: "python312.dll was not found" came from trusting bare pythonw
# from PATH (Microsoft Store stub or half-installed Python). Now the real
# interpreter is found via the py launcher, verified with tkinter import,
# repaired with winget --force when broken, and shortcuts use its full path.
$ErrorActionPreference = "Continue"
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
$RepoUrl = "https://github.com/amirhazbavi14/secure-vpn-panel.git"
$DestDir = Join-Path $env:USERPROFILE "secure-vpn-panel"
function Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Have($cmd) { return [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }
function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
}
function Ensure($cmd, $wingetId, $label) {
    if (Have $cmd) { Step "$label found"; return }
    Step "Installing $label with winget..."
    if (Have "winget") {
        winget install --id $wingetId -e --accept-source-agreements --accept-package-agreements
        Refresh-Path
    } else {
        Write-Host "winget not found. Install $label manually, then run this command again." -ForegroundColor Yellow
    }
}
# Find a REAL Python: try the py launcher first, then python on PATH.
# A candidate counts only if it runs, imports tkinter, and is not the
# Microsoft Store stub (WindowsApps). Returns full python.exe path or $null.
function Find-Python {
    $candidates = @()
    if (Have "py") {
        try {
            $exe = & py -3 -c "import sys; print(sys.executable)" 2>$null
            if ($exe) { $candidates += ($exe | Select-Object -First 1).Trim() }
        } catch { }
    }
    foreach ($name in @("python", "python3")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -notlike "*WindowsApps*") { $candidates += $cmd.Source }
    }
    # Common per-user install locations, newest first.
    $roots = @("$env:LOCALAPPDATA\Programs\Python", "$env:ProgramFiles\Python312", "$env:ProgramFiles\Python311")
    foreach ($root in $roots) {
        if (Test-Path $root) {
            Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
                Sort-Object Name -Descending |
                ForEach-Object { $candidates += (Join-Path $_.FullName "python.exe") }
            $candidates += (Join-Path $root "python.exe")
        }
    }
    foreach ($exe in ($candidates | Select-Object -Unique)) {
        if (-not $exe -or -not (Test-Path $exe)) { continue }
        if ($exe -like "*WindowsApps*") { continue }
        $dir = Split-Path $exe
        # python312.dll must sit next to python.exe, else it is broken.
        $dll = Get-ChildItem $dir -Filter "python3*.dll" -ErrorAction SilentlyContinue
        if (-not $dll) { continue }
        try {
            & $exe -c "import tkinter, sys; assert sys.version_info >= (3, 9)" 2>$null
            if ($LASTEXITCODE -eq 0) { return $exe }
        } catch { }
    }
    return $null
}
Ensure "git" "Git.Git" "Git"
Ensure "node" "OpenJS.NodeJS.LTS" "Node.js"
$PythonExe = Find-Python
if (-not $PythonExe) {
    Step "Python is missing or broken (python312.dll error). Repairing with winget..."
    if (Have "winget") {
        winget install --id Python.Python.3.12 -e --force --accept-source-agreements --accept-package-agreements
        Refresh-Path
        $PythonExe = Find-Python
    }
}
if (-not $PythonExe) {
    Write-Host "Python could not be repaired automatically." -ForegroundColor Red
    Write-Host "Fix: uninstall Python from Windows Settings > Apps, then install Python 3.12" -ForegroundColor Yellow
    Write-Host "from https://www.python.org/downloads/ with 'tcl/tk and IDLE' and 'py launcher' checked," -ForegroundColor Yellow
    Write-Host "then run the install command again. / Python ra az Settings hazf va az python.org dobare nasb kon." -ForegroundColor Yellow
    return
}
Step "Python OK: $PythonExe"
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
# Pin shortcuts to the verified interpreter folder: pythonw.exe next to the
# verified python.exe (same DLLs), never a bare pythonw from PATH.
$Pythonw = Join-Path (Split-Path $PythonExe) "pythonw.exe"
if (-not (Test-Path $Pythonw)) { $Pythonw = $PythonExe }
Step "Creating Desktop and Start Menu shortcuts..."
try {
    $Shell = New-Object -ComObject WScript.Shell
    $Targets = @([Environment]::GetFolderPath("Desktop"), [Environment]::GetFolderPath("Programs"))
    foreach ($Dir in $Targets) {
        $Lnk = $Shell.CreateShortcut((Join-Path $Dir "Secure VPN Panel.lnk"))
        $Lnk.TargetPath = $Pythonw
        $Lnk.Arguments = '"' + $PanelPy + '"'
        $Lnk.WorkingDirectory = $DestDir
        $Lnk.Description = "Secure VPN Panel v2.5.1"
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
Write-Host "If a python312.dll window still appears, delete the old Desktop shortcut" -ForegroundColor Yellow
Write-Host "and run this installer once more; it repairs Python and recreates shortcuts." -ForegroundColor Yellow
