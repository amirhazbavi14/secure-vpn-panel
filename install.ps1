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
      3. Opens index.html in your default browser.

    Running it again is safe: it just updates the panel and reopens it.
    The panel itself is a static web app; a real VPN still needs your
    own VPS (see docs/vps-connection.md in the project).
#>

$ErrorActionPreference = 'Stop'

$RepoUrl   = 'https://github.com/amirhazbavi14/secure-vpn-panel.git'
$DestDir   = Join-Path $env:USERPROFILE 'secure-vpn-panel'
$IndexFile = Join-Path $DestDir 'index.html'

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
    elseif (Test-Path $IndexFile) {
        Write-Step "Found an existing copy in $DestDir - opening it."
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

    if (-not (Test-Path $IndexFile)) {
        throw "index.html was not found in $DestDir after install."
    }

    Write-Step 'Opening the panel in your default browser...'
    Start-Process $IndexFile

    Write-Host ''
    Write-Host 'Done! Secure VPN Panel is installed in:' -ForegroundColor Green
    Write-Host "  $DestDir"
    Write-Host 'Run the same command any time to update it.'
    Write-Host 'Note: the panel alone does not provide a VPN - connect your own VPS from the VPS tab.'
    Write-Host ''
}
catch {
    Write-Host ''
    Write-Host "Install failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Check your internet connection, then run the command again.'
}
