# Secure VPN Panel - complete PowerShell client for the agent API.
# Subcommands: health, status, peers, logs,
# add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
# sub <token> [plain|clash|singbox], --help.
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# Run: pwsh ./status.ps1 health   (Windows PowerShell 5.1 works too)
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
# Uses System.Net.Http.HttpClient directly so non-2xx bodies are shown
# the same way on PowerShell 5.1 and 7+ (Invoke-RestMethod throws).
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$CliArgs)

$Usage = @"
Usage: status.ps1 <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
"@

$base = $env:SVP_AGENT_URL
if ([string]::IsNullOrEmpty($base)) { $base = 'http://127.0.0.1:8787' }
$base = $base.TrimEnd('/')
$token = $env:SVP_AGENT_TOKEN
if ($null -eq $token) { $token = '' }

try { Add-Type -AssemblyName System.Net.Http -ErrorAction Stop } catch { }
$http = [System.Net.Http.HttpClient]::new()
$http.Timeout = [TimeSpan]::FromSeconds(15)

function Invoke-AgentRequest {
    param([string]$Method, [string]$Path, [bool]$Auth, $Payload = $null)
    if ($Auth -and $token.Length -eq 0) {
        [Console]::Error.WriteLine(
            'error: SVP_AGENT_TOKEN is not set (required for this command)')
        return 2
    }
    $req = [System.Net.Http.HttpRequestMessage]::new(
        [System.Net.Http.HttpMethod]::new($Method), "$base$Path")
    $req.Headers.Accept.ParseAdd('application/json')
    if ($Auth) {
        $req.Headers.Authorization =
            [System.Net.Http.Headers.AuthenticationHeaderValue]::new(
                'Bearer', $token)
    }
    if ($null -ne $Payload) {
        $json = $Payload | ConvertTo-Json -Compress
        $req.Content = [System.Net.Http.StringContent]::new(
            $json, [System.Text.Encoding]::UTF8, 'application/json')
    }
    try {
        $resp = $http.SendAsync($req).GetAwaiter().GetResult()
        $body = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    }
    catch {
        [Console]::Error.WriteLine(
            "error: cannot reach agent at ${base}: $($_.Exception.Message)")
        return 1
    }
    $shown = $body.TrimEnd("`n")
    try {
        $shown = ($body | ConvertFrom-Json -ErrorAction Stop) |
            ConvertTo-Json -Depth 20
    } catch { }
    $code = [int]$resp.StatusCode
    if ($code -ge 200 -and $code -lt 300) {
        if ($shown.Length -gt 0) { Write-Output $shown }
        return 0
    }
    [Console]::Error.WriteLine(
        "error: $Method $($Path.Split('?')[0]) -> HTTP $code")
    if ($shown.Length -gt 0) { [Console]::Error.WriteLine($shown) }
    return 1
}

if ($null -eq $CliArgs -or $CliArgs.Count -eq 0 -or
        $CliArgs[0] -in @('-h', '--help', 'help')) {
    Write-Output $Usage
    if ($null -eq $CliArgs -or $CliArgs.Count -eq 0) { exit 2 } else { exit 0 }
}
$cmd = $CliArgs[0]
$rest = @($CliArgs | Select-Object -Skip 1)
$code = -1
switch ($cmd) {
    'health' {
        if ($rest.Count -eq 0) {
            $code = Invoke-AgentRequest 'GET' '/api/health' $false
        }
    }
    { $_ -in @('status', 'peers', 'logs') } {
        if ($rest.Count -eq 0) {
            $code = Invoke-AgentRequest 'GET' "/api/$cmd" $true
        }
    }
    'add-peer' {
        if ($rest.Count -in @(2, 3)) {
            $payload = [ordered]@{
                public_key  = $rest[0]
                allowed_ips = $rest[1]
            }
            if ($rest.Count -eq 3) { $payload['name'] = $rest[2] }
            $code = Invoke-AgentRequest 'POST' '/api/peers' $true $payload
        }
    }
    'remove-peer' {
        if ($rest.Count -eq 1) {
            $enc = [Uri]::EscapeDataString($rest[0])
            $code = Invoke-AgentRequest 'DELETE' "/api/peers/$enc" $true
        }
    }
    'sub' {
        if ($rest.Count -in @(1, 2)) {
            $fmt = if ($rest.Count -eq 2) { $rest[1] } else { 'plain' }
            if ($fmt -notin @('plain', 'clash', 'singbox')) {
                [Console]::Error.WriteLine(
                    'error: format must be plain, clash or singbox')
                exit 2
            }
            $enc = [Uri]::EscapeDataString($rest[0])
            $code = Invoke-AgentRequest 'GET' "/sub/${enc}?format=$fmt" $false
        }
    }
}
if ($code -lt 0) {
    [Console]::Error.WriteLine($Usage)
    exit 2
}
exit $code
