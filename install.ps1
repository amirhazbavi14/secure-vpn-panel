<#
.SYNOPSIS
    One-command installer for Secure VPN Panel on Windows.

.DESCRIPTION
    Run this in PowerShell (no administrator rights, no ZIP download):

        irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex

    What it does:
      1. Checks for Git; if missing, installs it with winget (per-user).
      2. Clones the panel to %USERPROFILE%\secure-vpn-panel
         (or updates it with "git pull" if it is already there).
      3. Creates a "Secure VPN Panel" shortcut on your Desktop and in
         the Start Menu.
      4. Launches the GRAPHICAL panel (panel-gui.ps1, native WPF) -
         no HTML, no browser, no terminal window. The terminal
         edition (panel.ps1) stays available as an alternative.

    Running it again is safe: it just updates the panel and relaunches it.
    A real VPN still needs your own VPS (see docs/vps-connection.md).
#>

$ErrorActionPreference = 'Stop'

$RepoUrl   = 'https://github.com/amirhazbavi14/secure-vpn-panel.git'
$DestDir   = Join-Path $env:USERPROFILE 'secure-vpn-panel'
$PanelFile = Join-Path $DestDir 'panel.ps1'
$GuiFile   = Join-Path $DestDir 'panel-gui.ps1'

# Older Windows PowerShell may default to TLS 1.0; GitHub needs TLS 1.2+.
try {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

function Write-Step([string]$Message) {
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Find-Git {
    $cmd = Get-Command git -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        (Join-Path $env:ProgramFiles 'Git\cmd\git.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Git\cmd\git.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Git\cmd\git.exe')
    )
    foreach ($path in $candidates) {
        if ($path -and (Test-Path $path)) { return $path }
    }
    return $null
}

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
}

function Install-Git {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        Write-Host ''
        Write-Host 'Git is not installed and winget was not found on this PC.' -ForegroundColor Yellow
        Write-Host 'Please install Git once from https://git-scm.com/download/win'
        Write-Host 'then run the same one-line command again. Nothing else is needed.'
        return $null
    }

    Write-Step 'Git not found. Installing Git with winget (per-user, no admin)...'
    & winget install --id Git.Git --exact --source winget --scope user `
        --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        Write-Host ''
        Write-Host "winget could not install Git (exit code $LASTEXITCODE)." -ForegroundColor Yellow
        Write-Host 'Please install Git once from https://git-scm.com/download/win'
        Write-Host 'then run the same one-line command again.'
        return $null
    }

    Update-SessionPath
    return (Find-Git)
}

try {
    Write-Host ''
    Write-Host 'Secure VPN Panel - one-command installer' -ForegroundColor Green
    Write-Host ''

    $git = Find-Git
    if (-not $git) { $git = Install-Git }
    if (-not $git) { return }
    Write-Step "Using Git: $git"

    if (Test-Path (Join-Path $DestDir '.git')) {
        Write-Step "Panel already installed in $DestDir - updating..."
        & $git -C $DestDir pull --ff-only
        if ($LASTEXITCODE -ne 0) {
            Write-Host 'Update failed (offline or local changes?). Opening the existing copy.' -ForegroundColor Yellow
        }
    }
    elseif (Test-Path $PanelFile) {
        Write-Step "Found an existing copy in $DestDir - launching it."
    }
    elseif ((Test-Path $DestDir) -and (Get-ChildItem $DestDir -Force | Select-Object -First 1)) {
        Write-Host ''
        Write-Host "$DestDir already exists and is not this project." -ForegroundColor Yellow
        Write-Host 'Rename or move that folder, then run the command again.'
        return
    }
    else {
        Write-Step "Downloading Secure VPN Panel to $DestDir ..."
        & $git clone --depth 1 $RepoUrl $DestDir
        if ($LASTEXITCODE -ne 0) {
            throw "git clone failed (exit code $LASTEXITCODE). Check your internet connection and try again."
        }
    }

    if (-not (Test-Path $GuiFile)) {
        throw "panel-gui.ps1 was not found in $DestDir after install. Run the command again to update."
    }

    # Desktop + Start Menu shortcuts to the graphical panel (no HTML,
    # hidden console so only the GUI window appears).
    $powershellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path $powershellExe)) { $powershellExe = 'powershell.exe' }
    $shortcutArgs = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$GuiFile`""
    try {
        $shell = New-Object -ComObject WScript.Shell
        $desktop = [Environment]::GetFolderPath('Desktop')
        $startMenu = Join-Path ([Environment]::GetFolderPath('Programs')) 'Secure VPN Panel.lnk'
        foreach ($linkPath in @((Join-Path $desktop 'Secure VPN Panel.lnk'), $startMenu)) {
            $shortcut = $shell.CreateShortcut($linkPath)
            $shortcut.TargetPath = $powershellExe
            $shortcut.Arguments = $shortcutArgs
            $shortcut.WorkingDirectory = $DestDir
            $shortcut.Description = 'Secure VPN Panel (graphical)'
            $shortcut.Save()
        }
        Write-Step 'Created "Secure VPN Panel" shortcut on Desktop and Start Menu.'
    } catch {
        Write-Host "Could not create shortcuts: $($_.Exception.Message)" -ForegroundColor Yellow
        Write-Host "You can still run: powershell -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$GuiFile`""
    }


    # Daily auto-update (no admin): git pull in the panel folder.
    try {
        $gitExe = (Get-Command git -ErrorAction SilentlyContinue).Source
        if ($gitExe) {
            $action = New-ScheduledTaskAction -Execute $gitExe -Argument "-C `"$DestDir`" pull --ff-only"
            $trigger = New-ScheduledTaskTrigger -Daily -At 12:00
            Register-ScheduledTask -TaskName 'Secure VPN Panel Auto-Update' -Action $action -Trigger $trigger -Force | Out-Null
            Write-Step 'Daily auto-update task created (Secure VPN Panel Auto-Update).'
        }
    } catch { Write-Host "Auto-update task skipped: $($_.Exception.Message)" -ForegroundColor Yellow }

    Write-Host ''
    Write-Host 'Done! Secure VPN Panel (graphical) is installed in:' -ForegroundColor Green
    Write-Host "  $DestDir"
    Write-Host 'Double-click "Secure VPN Panel" on your Desktop to open the graphical panel.'
    Write-Host 'Auto-update: daily task + GUI/terminal update check. Manual: .\panel.ps1 update'
    Write-Host 'Terminal alternative: panel.ps1 (all commands in README.md / README.fa.md).'
    Write-Host 'Note: the panel alone does not provide a VPN - connect your own VPS (vps-status).'
    Write-Host ''

    Write-Step 'Launching the graphical panel...'
    Start-Process -FilePath $powershellExe -ArgumentList $shortcutArgs -WorkingDirectory $DestDir
}
catch {
    Write-Host ''
    Write-Host "Install failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Check your internet connection, then run the command again.'
}
