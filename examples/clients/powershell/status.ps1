# Secure VPN Panel - PowerShell API client example (health + status check).
# Usage:
#   $env:SVP_AGENT_URL = "https://vpn.example.com"
#   $env:SVP_AGENT_TOKEN = "..."
#   pwsh ./status.ps1        (or: powershell -File .\status.ps1)
# Exits 1 if either request fails or returns a non-2xx status.
$ErrorActionPreference = 'Stop'

$base = $env:SVP_AGENT_URL
if ([string]::IsNullOrEmpty($base)) { $base = 'http://127.0.0.1:8787' }
$base = $base.TrimEnd('/')

$token = $env:SVP_AGENT_TOKEN
if ($null -eq $token) { $token = '' }

$ok = $true

try {
    Write-Host "GET $base/api/health"
    $health = Invoke-RestMethod -Uri "$base/api/health" -Method Get -TimeoutSec 15
    $health | ConvertTo-Json -Depth 10
}
catch {
    Write-Host "health check failed: $($_.Exception.Message)"
    $ok = $false
}

try {
    Write-Host "GET $base/api/status"
    $headers = @{ Authorization = "Bearer $token" }
    $status = Invoke-RestMethod -Uri "$base/api/status" -Method Get `
        -Headers $headers -TimeoutSec 15
    $status | ConvertTo-Json -Depth 10
}
catch {
    Write-Host "status check failed: $($_.Exception.Message)"
    $ok = $false
}

if ($ok) { exit 0 } else { exit 1 }
