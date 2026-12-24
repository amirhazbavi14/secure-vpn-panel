# LEGACY alternative (v2.5.0 main app is panel.py Python GUI + panel-cli.js Node CLI)
<#
.SYNOPSIS
    Secure VPN Panel - terminal edition for Windows (no HTML, no browser).

.DESCRIPTION
    A real PowerShell terminal program. Run with no arguments for the
    interactive menu, or pass a subcommand:

        .\panel.ps1 help
        .\panel.ps1 add-user -Name Ali -Days 30
        .\panel.ps1 gen-vless -HostName vpn.example.com -PublicKey <pbk>
        .\panel.ps1 vps-status -Url https://agent.example.com

    Local data (servers, users, plans, orders, logs) is stored as JSON in
    %USERPROFILE%\secure-vpn-panel-data\panel-data.json (UTF-8, so Persian
    names work). The VPS agent token is asked interactively and is never
    saved to disk (or read from the SVP_AGENT_TOKEN environment variable
    if you set it yourself).

    The panel alone does not provide a VPN: a real connection needs your
    own VPS with the agent + Xray/WireGuard installed (docs/online-vps.md).
#>

$ErrorActionPreference = 'Stop'
$PanelVersion = '2.4.0'

try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
try {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

$DataDir  = Join-Path $env:USERPROFILE 'secure-vpn-panel-data'
$DataFile = Join-Path $DataDir 'panel-data.json'
$LogFile  = Join-Path $DataDir 'panel.log'

$Locations = @(
    'Germany - Frankfurt','Netherlands - Amsterdam','Turkey - Istanbul',
    'UAE - Dubai','Singapore - Singapore','Japan - Tokyo',
    'USA - New York','USA - Los Angeles','Canada - Toronto',
    'Australia - Sydney','France - Paris','UK - London',
    'Finland - Helsinki','Sweden - Stockholm','Poland - Warsaw',
    'Iran - Tehran (domestic)'
)

# ---------- storage ----------
function New-EmptyData {
    return [pscustomobject]@{
        servers = @(); users = @(); plans = @(); orders = @()
    }
}

function Load-Data {
    if (-not (Test-Path $DataDir)) {
        New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
    }
    if (-not (Test-Path $DataFile)) { return (New-EmptyData) }
    try {
        $raw = Get-Content -Path $DataFile -Raw -Encoding UTF8
        if (-not $raw) { return (New-EmptyData) }
        $data = $raw | ConvertFrom-Json
        foreach ($key in @('servers','users','plans','orders')) {
            if (-not $data.PSObject.Properties[$key] -or $null -eq $data.$key) {
                $data | Add-Member -NotePropertyName $key -NotePropertyValue @() -Force
            } else {
                $data.$key = @($data.$key)
            }
        }
        return $data
    } catch {
        $backup = "$DataFile.corrupt-$(Get-Date -Format 'yyyyMMddHHmmss')"
        Copy-Item $DataFile $backup -Force
        Write-Host "Data file was corrupt; backed up to $backup and starting fresh." -ForegroundColor Yellow
        return (New-EmptyData)
    }
}

function Save-Data($Data) {
    if (-not (Test-Path $DataDir)) {
        New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
    }
    $json = $Data | ConvertTo-Json -Depth 8
    [System.IO.File]::WriteAllText($DataFile, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Write-Log([string]$Message) {
    try {
        if (-not (Test-Path $DataDir)) {
            New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
        }
        $line = '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
        [System.IO.File]::AppendAllText($LogFile, $line + [Environment]::NewLine,
            (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

# ---------- argument parsing ----------
function Parse-Args($ArgList) {
    $opts = @{}
    $positional = @()
    for ($i = 0; $i -lt $ArgList.Count; $i++) {
        $a = [string]$ArgList[$i]
        if ($a -match '^-{1,2}([A-Za-z][A-Za-z0-9_-]*)$') {
            $name = $Matches[1]
            if (($i + 1) -lt $ArgList.Count -and [string]$ArgList[$i + 1] -notmatch '^-') {
                $opts[$name] = [string]$ArgList[$i + 1]; $i++
            } else {
                $opts[$name] = 'true'
            }
        } else {
            $positional += $a
        }
    }
    return @{ Opts = $opts; Positional = $positional }
}

function Get-Opt($Opts, [string]$Name, [string]$Default = '') {
    if ($Opts.ContainsKey($Name) -and $Opts[$Name]) { return [string]$Opts[$Name] }
    return $Default
}

function Ask([string]$Prompt, [string]$Default = '') {
    if ($Default) {
        $value = Read-Host "$Prompt [$Default]"
        if (-not $value) { return $Default }
        return $value
    }
    return (Read-Host $Prompt)
}

function New-Uuid { return [guid]::NewGuid().ToString() }

function New-Token {
    $bytes = New-Object byte[] 24
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return ([Convert]::ToBase64String($bytes) -replace '\+','-' -replace '/','_' -replace '=','')
}

# ---------- display ----------
function Show-Title {
    Write-Host ''
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host "  Secure VPN Panel v$PanelVersion (terminal)" -ForegroundColor Green
    Write-Host '========================================' -ForegroundColor Cyan
}

function Show-Dashboard($Data) {
    Show-Title
    $now = Get-Date
    $active = @($Data.users | Where-Object {
        $_.enabled -ne $false -and ([datetime]$_.expires) -gt $now }).Count
    $expired = @($Data.users | Where-Object { ([datetime]$_.expires) -le $now }).Count
    $paid = @($Data.orders | Where-Object { $_.status -eq 'paid' -or $_.status -eq 'active' })
    $revenue = 0
    foreach ($o in $paid) { $revenue += [double]$o.amount }
    Write-Host ("  Servers : {0}" -f @($Data.servers).Count)
    Write-Host ("  Users   : {0}  (active {1}, expired {2})" -f @($Data.users).Count, $active, $expired)
    Write-Host ("  Plans   : {0}" -f @($Data.plans).Count)
    Write-Host ("  Orders  : {0}  (revenue {1})" -f @($Data.orders).Count, $revenue)
    Write-Host ("  Data    : {0}" -f $DataFile)
    Write-Host ''
    Write-Host '  Note: a real VPN connection needs your own VPS (vps-status).' -ForegroundColor Yellow
}

function Show-Help {
    Show-Title
    Write-Host @'
Usage:  .\panel.ps1 [command] [options]
        .\panel.ps1            (interactive menu)

Install / update (one line, no ZIP):
  irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex

Commands:
  help                         Show this help
  menu                         Interactive menu (default with no command)
  dashboard | status           Show counts: servers, users, plans, orders
  version                      Show panel version

  add-server  -Name DE1 -HostName vpn.example.com [-Port 443] [-Location "Germany - Frankfurt"]
  list-servers                 List saved servers
  remove-server -Name DE1      Remove a server

  add-user    -Name Ali [-Days 30] [-TrafficGB 100] [-Server DE1]
  list-users                   List users with UUID, expiry, status
  remove-user -Name Ali        Remove a user (or -Uuid <uuid>)

  gen-uuid                     Generate a new UUID
  gen-vless   -HostName vpn.example.com -PublicKey <pbk> [-Uuid <uuid>]
              [-Port 443] [-Sni www.speedtest.net] [-ShortId <sid>] [-Name Ali]
  gen-wireguard -HostName vpn.example.com [-Port 51820] [-Address 10.8.0.2/32]
              [-PrivateKey <key>] [-ServerPublicKey <key>] [-Dns 1.1.1.1]
  sub-link    -Name Ali -Domain sub.example.com   Subscription URL for a user
  locations                    List selectable server locations

  add-plan    -Name "1 Month" -Price 100000 [-Currency Toman] [-Days 30] [-TrafficGB 100]
  plans                        List sales plans
  add-order   -User Ali -Plan "1 Month" [-Amount 100000] [-Status paid]
  orders                       List orders
  sales                        Sales summary (revenue, orders by status)

  logs [-Lines 50]             Show recent panel log lines

Install / auto-update (v2.4.0):
  install                      Install/update from terminal (git pull + shortcuts)
  update | self-update         Check GitHub and pull the newest version
  cf-50 -HostName svp.name.workers.dev [-Location "Germany - Frankfurt"]
                               50 Cloudflare users, 90 days, VLESS links
  networkhome -HostName home.example.com   Instant NetworkHome tunnel + national split
  tunnels35                    List the 35 tunnel models (VLESS default)
  national                     National-network split rules (Iran domestic direct)
  proxy                        Strongest proxy profile (Xray VLESS) summary

VPS agent (online, token asked interactively, never saved):
  vps-health  -Url https://agent.example.com
  vps-status  -Url https://agent.example.com
  vps-online  -Url https://agent.example.com
  vps-add-user -Url https://agent.example.com -Name Ali [-Days 30]
  vps-config  -Url https://agent.example.com -Uuid <uuid>
  (or set SVP_AGENT_URL and SVP_AGENT_TOKEN environment variables)

Examples:
  .\panel.ps1 add-server -Name DE1 -HostName de1.example.com -Location "Germany - Frankfurt"
  .\panel.ps1 add-user -Name Ali -Days 30 -Server DE1
  .\panel.ps1 gen-vless -HostName de1.example.com -PublicKey <pbk> -Name Ali
  .\panel.ps1 vps-add-user -Url https://agent.example.com -Name Ali -Days 30
'@
}

# ---------- local commands ----------
function Cmd-AddServer($Data, $Opts) {
    $name = Get-Opt $Opts 'Name'; if (-not $name) { $name = Ask 'Server name' }
    $hostName = Get-Opt $Opts 'HostName'; if (-not $hostName) { $hostName = Ask 'Host / IP' }
    $port = Get-Opt $Opts 'Port' '443'
    $location = Get-Opt $Opts 'Location' ''
    if (@($Data.servers | Where-Object { $_.name -eq $name }).Count -gt 0) {
        Write-Host "Server '$name' already exists." -ForegroundColor Yellow; return
    }
    $Data.servers = @($Data.servers) + [pscustomobject]@{
        name = $name; host = $hostName; port = [int]$port; location = $location
        created = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    }
    Save-Data $Data; Write-Log "add-server $name $hostName`:$port"
    Write-Host "Server added: $name ($hostName`:$port) $location" -ForegroundColor Green
}

function Cmd-ListServers($Data) {
    if (@($Data.servers).Count -eq 0) { Write-Host 'No servers yet. Use: add-server'; return }
    $Data.servers | Format-Table name, host, port, location, created -AutoSize
}

function Cmd-RemoveServer($Data, $Opts) {
    $name = Get-Opt $Opts 'Name'; if (-not $name) { $name = Ask 'Server name to remove' }
    $before = @($Data.servers).Count
    $Data.servers = @($Data.servers | Where-Object { $_.name -ne $name })
    Save-Data $Data; Write-Log "remove-server $name"
    if (@($Data.servers).Count -lt $before) { Write-Host "Removed server $name" -ForegroundColor Green }
    else { Write-Host "Server '$name' not found." -ForegroundColor Yellow }
}

function Cmd-AddUser($Data, $Opts) {
    $name = Get-Opt $Opts 'Name'; if (-not $name) { $name = Ask 'User name' }
    $days = [int](Get-Opt $Opts 'Days' '30')
    $traffic = Get-Opt $Opts 'TrafficGB' '0'
    $server = Get-Opt $Opts 'Server' ''
    $user = [pscustomobject]@{
        name = $name; uuid = (New-Uuid); subToken = (New-Token)
        server = $server; trafficGB = [double]$traffic; enabled = $true
        created = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        expires = (Get-Date).AddDays($days).ToString('yyyy-MM-dd HH:mm:ss')
    }
    $Data.users = @($Data.users) + $user
    Save-Data $Data; Write-Log "add-user $name uuid=$($user.uuid) days=$days"
    Write-Host "User created: $name" -ForegroundColor Green
    Write-Host "  UUID    : $($user.uuid)"
    Write-Host "  Expires : $($user.expires)"
    Write-Host "  SubToken: $($user.subToken)"
}

function Cmd-ListUsers($Data) {
    if (@($Data.users).Count -eq 0) { Write-Host 'No users yet. Use: add-user'; return }
    $now = Get-Date
    $rows = foreach ($u in $Data.users) {
        $status = 'active'
        if ($u.enabled -eq $false) { $status = 'disabled' }
        elseif (([datetime]$u.expires) -le $now) { $status = 'expired' }
        [pscustomobject]@{
            name = $u.name; uuid = $u.uuid; server = $u.server
            expires = $u.expires; status = $status
        }
    }
    $rows | Format-Table -AutoSize
}

function Cmd-RemoveUser($Data, $Opts) {
    $name = Get-Opt $Opts 'Name'; $uuid = Get-Opt $Opts 'Uuid'
    if (-not $name -and -not $uuid) { $name = Ask 'User name to remove' }
    $before = @($Data.users).Count
    if ($uuid) { $Data.users = @($Data.users | Where-Object { $_.uuid -ne $uuid }) }
    else { $Data.users = @($Data.users | Where-Object { $_.name -ne $name }) }
    Save-Data $Data; Write-Log "remove-user $name $uuid"
    if (@($Data.users).Count -lt $before) { Write-Host 'User removed.' -ForegroundColor Green }
    else { Write-Host 'User not found.' -ForegroundColor Yellow }
}

function Build-VlessLink($Opts) {
    $hostName = Get-Opt $Opts 'HostName'; if (-not $hostName) { $hostName = Ask 'Server host / domain' }
    $pbk = Get-Opt $Opts 'PublicKey' 'REPLACE_WITH_REALITY_PUBLIC_KEY'
    $uuid = Get-Opt $Opts 'Uuid'; if (-not $uuid) { $uuid = New-Uuid }
    $port = Get-Opt $Opts 'Port' '443'
    $sni = Get-Opt $Opts 'Sni' 'www.speedtest.net'
    $sid = Get-Opt $Opts 'ShortId' ''
    $name = Get-Opt $Opts 'Name' 'SecureVPN'
    $remark = [uri]::EscapeDataString($name)
    $link = "vless://$uuid@$hostName`:$port" +
        "?encryption=none&flow=xtls-rprx-vision&security=reality" +
        "&sni=$sni&fp=chrome&pbk=$pbk&sid=$sid&type=tcp&headerType=none#$remark"
    return @{ Link = $link; Uuid = $uuid }
}

function Cmd-GenVless($Opts) {
    $result = Build-VlessLink $Opts
    Write-Log "gen-vless uuid=$($result.Uuid)"
    Write-Host 'VLESS+REALITY link:' -ForegroundColor Green
    Write-Host $result.Link
    Write-Host "UUID: $($result.Uuid)"
    if ((Get-Opt $Opts 'PublicKey') -eq '') {
        Write-Host 'Note: replace REPLACE_WITH_REALITY_PUBLIC_KEY with your server REALITY public key (xray x25519).' -ForegroundColor Yellow
    }
}

function Cmd-GenWireGuard($Opts) {
    $hostName = Get-Opt $Opts 'HostName'; if (-not $hostName) { $hostName = Ask 'Server host / IP' }
    $port = Get-Opt $Opts 'Port' '51820'
    $address = Get-Opt $Opts 'Address' '10.8.0.2/32'
    $priv = Get-Opt $Opts 'PrivateKey' 'REPLACE_WITH_CLIENT_PRIVATE_KEY'
    $serverPub = Get-Opt $Opts 'ServerPublicKey' 'REPLACE_WITH_SERVER_PUBLIC_KEY'
    $dns = Get-Opt $Opts 'Dns' '1.1.1.1'
    $conf = @"
[Interface]
PrivateKey = $priv
Address = $address
DNS = $dns

[Peer]
PublicKey = $serverPub
Endpoint = $hostName`:$port
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
"@
    Write-Log "gen-wireguard $hostName`:$port"
    Write-Host $conf
    Write-Host 'Note: generate real keys with: wg genkey / wg pubkey (on the VPS).' -ForegroundColor Yellow
}

function Cmd-SubLink($Data, $Opts) {
    $name = Get-Opt $Opts 'Name'; if (-not $name) { $name = Ask 'User name' }
    $domain = Get-Opt $Opts 'Domain'; if (-not $domain) { $domain = Ask 'Subscription domain (sub.example.com)' }
    $user = @($Data.users | Where-Object { $_.name -eq $name }) | Select-Object -First 1
    if (-not $user) { Write-Host "User '$name' not found. Add with: add-user" -ForegroundColor Yellow; return }
    Write-Host "Subscription link for $name :" -ForegroundColor Green
    Write-Host "https://$domain/sub/$($user.subToken)"
    Write-Host "Clash/Mihomo : https://$domain/sub/$($user.subToken)?format=clash"
    Write-Host "sing-box     : https://$domain/sub/$($user.subToken)?format=singbox"
    Write-Host 'Host it with the Cloudflare Worker or the VPS agent (docs/domain-cloudflare.md).' -ForegroundColor Yellow
}

function Cmd-AddPlan($Data, $Opts) {
    $name = Get-Opt $Opts 'Name'; if (-not $name) { $name = Ask 'Plan name' }
    $price = Get-Opt $Opts 'Price'; if (-not $price) { $price = Ask 'Price' }
    $plan = [pscustomobject]@{
        name = $name; price = [double]$price
        currency = (Get-Opt $Opts 'Currency' 'Toman')
        days = [int](Get-Opt $Opts 'Days' '30')
        trafficGB = [double](Get-Opt $Opts 'TrafficGB' '0')
    }
    $Data.plans = @($Data.plans) + $plan
    Save-Data $Data; Write-Log "add-plan $name $price"
    Write-Host "Plan added: $name - $price $($plan.currency) / $($plan.days) days" -ForegroundColor Green
}

function Cmd-AddOrder($Data, $Opts) {
    $user = Get-Opt $Opts 'User'; if (-not $user) { $user = Ask 'User name' }
    $planName = Get-Opt $Opts 'Plan' ''
    $amount = Get-Opt $Opts 'Amount' ''
    if (-not $amount -and $planName) {
        $plan = @($Data.plans | Where-Object { $_.name -eq $planName }) | Select-Object -First 1
        if ($plan) { $amount = [string]$plan.price }
    }
    if (-not $amount) { $amount = Ask 'Amount' }
    $order = [pscustomobject]@{
        id = (New-Uuid).Substring(0, 8); user = $user; plan = $planName
        amount = [double]$amount; status = (Get-Opt $Opts 'Status' 'paid')
        created = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    }
    $Data.orders = @($Data.orders) + $order
    Save-Data $Data; Write-Log "add-order $($order.id) $user $amount"
    Write-Host "Order $($order.id) saved: $user / $planName / $amount / $($order.status)" -ForegroundColor Green
}

function Cmd-Sales($Data) {
    Show-Title
    $revenue = 0
    foreach ($o in @($Data.orders | Where-Object { $_.status -eq 'paid' -or $_.status -eq 'active' })) {
        $revenue += [double]$o.amount
    }
    Write-Host ("  Plans        : {0}" -f @($Data.plans).Count)
    Write-Host ("  Orders       : {0}" -f @($Data.orders).Count)
    Write-Host ("  Revenue(paid): {0}" -f $revenue)
    foreach ($group in @($Data.orders | Group-Object status)) {
        Write-Host ("  {0,-12} : {1}" -f $group.Name, $group.Count)
    }
}

# ---------- VPS agent ----------
function Get-AgentUrl($Opts) {
    $url = Get-Opt $Opts 'Url'
    if (-not $url -and $env:SVP_AGENT_URL) { $url = $env:SVP_AGENT_URL }
    if (-not $url) { $url = Ask 'VPS agent URL (https://agent.example.com)' }
    return $url.TrimEnd('/')
}

function Get-AgentToken {
    if ($env:SVP_AGENT_TOKEN) { return $env:SVP_AGENT_TOKEN }
    $secure = Read-Host 'VPS agent token (not saved)' -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Invoke-Agent([string]$Method, [string]$Url, [string]$Path, $Body = $null, [switch]$NoAuth) {
    $headers = @{}
    if (-not $NoAuth) { $headers['Authorization'] = 'Bearer ' + (Get-AgentToken) }
    $params = @{
        Method = $Method; Uri = "$Url$Path"; Headers = $headers
        TimeoutSec = 15; UseBasicParsing = $true
    }
    if ($null -ne $Body) {
        $params['Body'] = ($Body | ConvertTo-Json -Depth 6)
        $params['ContentType'] = 'application/json; charset=utf-8'
    }
    try {
        return (Invoke-RestMethod @params)
    } catch {
        $status = ''
        if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
        Write-Host "Agent request failed ($Method $Path) HTTP $status : $($_.Exception.Message)" -ForegroundColor Red
        Write-Host 'Check the agent URL, HTTPS proxy, and token. See docs/vps-connection.md.' -ForegroundColor Yellow
        return $null
    }
}

function Cmd-Vps($Command, $Opts) {
    $url = Get-AgentUrl $Opts
    switch ($Command) {
        'vps-health' {
            $r = Invoke-Agent 'GET' $url '/api/health' $null -NoAuth
            if ($r) { $r | ConvertTo-Json -Depth 6 }
        }
        'vps-status' {
            $r = Invoke-Agent 'GET' $url '/api/status'
            if ($r) { $r | ConvertTo-Json -Depth 6 }
        }
        'vps-online' {
            $r = Invoke-Agent 'GET' $url '/api/online'
            if ($r) { $r | ConvertTo-Json -Depth 6 }
        }
        'vps-add-user' {
            $name = Get-Opt $Opts 'Name'; if (-not $name) { $name = Ask 'User name' }
            $days = [int](Get-Opt $Opts 'Days' '30')
            $body = @{ name = $name; days = $days }
            $r = Invoke-Agent 'POST' $url '/api/online-users' $body
            if ($r) {
                Write-Log "vps-add-user $name"
                $r | ConvertTo-Json -Depth 6
            }
        }
        'vps-config' {
            $uuid = Get-Opt $Opts 'Uuid'; if (-not $uuid) { $uuid = Ask 'User UUID' }
            $r = Invoke-Agent 'GET' $url "/api/online-users/$uuid/config"
            if ($r) { $r | ConvertTo-Json -Depth 8 }
        }
    }
}

# ---------- interactive menu ----------
function Show-Menu($Data) {
    while ($true) {
        Show-Dashboard $Data
        Write-Host '  1) Add server        2) List servers'
        Write-Host '  3) Add user          4) List users'
        Write-Host '  5) Generate UUID     6) Generate VLESS link'
        Write-Host '  7) WireGuard config  8) Subscription link'
        Write-Host '  9) Locations        10) Plans / sales'
        Write-Host ' 11) VPS status       12) VPS online users'
        Write-Host ' 13) VPS add user     14) Logs'
        Write-Host '  0) Exit'
        $choice = Read-Host 'Choose'
        switch ($choice) {
            '1' { Cmd-AddServer $Data @{} }
            '2' { Cmd-ListServers $Data }
            '3' { Cmd-AddUser $Data @{} }
            '4' { Cmd-ListUsers $Data }
            '5' { Write-Host (New-Uuid) -ForegroundColor Green }
            '6' { Cmd-GenVless @{} }
            '7' { Cmd-GenWireGuard @{} }
            '8' { Cmd-SubLink $Data @{} }
            '9' { $Locations | ForEach-Object { Write-Host "  $_" } }
            '10' {
                if (@($Data.plans).Count -gt 0) { $Data.plans | Format-Table -AutoSize }
                Cmd-Sales $Data
            }
            '11' { Cmd-Vps 'vps-status' @{} }
            '12' { Cmd-Vps 'vps-online' @{} }
            '13' { Cmd-Vps 'vps-add-user' @{} }
            '14' {
                if (Test-Path $LogFile) { Get-Content $LogFile -Tail 50 -Encoding UTF8 }
                else { Write-Host 'No logs yet.' }
            }
            '0' { return }
            default { Write-Host 'Unknown choice.' -ForegroundColor Yellow }
        }
        $Data = Load-Data
        [void](Read-Host 'Press Enter to continue')
    }
}

# ---------- main ----------
$parsed = Parse-Args $args

# ---------- v2.4.0 terminal install/update + cloudflare/networkhome ----------
function Cmd-SelfUpdate {
    $dir = $PSScriptRoot; if (-not $dir) { $dir = Join-Path $env:USERPROFILE 'secure-vpn-panel' }
    try {
        $remote = Invoke-RestMethod -Uri 'https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/panel.ps1' -TimeoutSec 10
        if ($remote -match "\$PanelVersion = '([0-9.]+)'") { Write-Host "Local v$PanelVersion | GitHub v$($Matches[1])" }
    } catch { Write-Host "Version check failed: $($_.Exception.Message)" -ForegroundColor Yellow }
    if (Test-Path (Join-Path $dir '.git')) { git -C $dir pull --ff-only; Write-Host 'Updated. Restart the panel.' -ForegroundColor Green }
    else { Write-Host 'Not a git checkout. Run: irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex' }
}
function Cmd-Cf50($Opts) {
    $hostName = Get-Opt $Opts 'HostName' 'svp.example.workers.dev'
    $loc = Get-Opt $Opts 'Location' 'Cloudflare'
    $exp = (Get-Date).AddDays(90).ToString('yyyy-MM-dd')
    foreach ($i in 1..50) {
        $uuid = New-Uuid; $token = [guid]::NewGuid().ToString('N')
        Write-Host "user$i | exp $exp | vless://$uuid@$hostName`:443?encryption=none&security=tls&sni=$hostName&type=ws&host=$hostName&path=%2Fvless%2F$uuid#$loc user$i 90d unlimited"
        Write-Host "  sub: https://$hostName/sub/$token"
    }
    Write-Host 'Upload via GUI Cloudflare tab (token) or cloudflare/worker-50users.js. Free CF limits/ToS apply.'
}
function Cmd-NetworkHome($Opts) {
    $hostName = Get-Opt $Opts 'HostName' 'home.example.com'; $uuid = New-Uuid
    Write-Host "NetworkHome instant tunnel (auto best: VLESS+REALITY, SNI www.speedtest.net)"
    Write-Host "vless://$uuid@$hostName`:443?encryption=none&security=reality&sni=www.speedtest.net&fp=chrome&type=tcp&flow=xtls-rprx-vision#NetworkHome"
    Write-Host 'LAN 192.168.0.0/16,10.0.0.0/8,172.16.0.0/12 + national .ir/banking direct; rest via VLESS. Local SOCKS 127.0.0.1:10808 (xray run -c networkhome.json).'
}

$command = 'menu'
if ($parsed.Positional.Count -gt 0) { $command = ([string]$parsed.Positional[0]).ToLower() }
$opts = $parsed.Opts
$data = Load-Data

switch ($command) {
    'help'          { Show-Help }
    '--help'        { Show-Help }
    '-h'            { Show-Help }
    'menu'          { Show-Menu $data }
    'dashboard'     { Show-Dashboard $data }
    'status'        { Show-Dashboard $data }
    'version'       { Write-Host "Secure VPN Panel v$PanelVersion (terminal)" }
    'add-server'    { Cmd-AddServer $data $opts }
    'list-servers'  { Cmd-ListServers $data }
    'remove-server' { Cmd-RemoveServer $data $opts }
    'add-user'      { Cmd-AddUser $data $opts }
    'list-users'    { Cmd-ListUsers $data }
    'remove-user'   { Cmd-RemoveUser $data $opts }
    'gen-uuid'      { Write-Host (New-Uuid) }
    'gen-vless'     { Cmd-GenVless $opts }
    'gen-wireguard' { Cmd-GenWireGuard $opts }
    'sub-link'      { Cmd-SubLink $data $opts }
    'locations'     { $Locations | ForEach-Object { Write-Host $_ } }
    'add-plan'      { Cmd-AddPlan $data $opts }
    'plans'         {
        if (@($data.plans).Count -eq 0) { Write-Host 'No plans yet. Use: add-plan' }
        else { $data.plans | Format-Table -AutoSize }
    }
    'add-order'     { Cmd-AddOrder $data $opts }
    'orders'        {
        if (@($data.orders).Count -eq 0) { Write-Host 'No orders yet. Use: add-order' }
        else { $data.orders | Format-Table -AutoSize }
    }
    'sales'         { Cmd-Sales $data }
    'logs'          {
        $lines = [int](Get-Opt $opts 'Lines' '50')
        if (Test-Path $LogFile) { Get-Content $LogFile -Tail $lines -Encoding UTF8 }
        else { Write-Host 'No logs yet.' }
    }
    'install'       { Cmd-SelfUpdate }
    'update'        { Cmd-SelfUpdate }
    'self-update'   { Cmd-SelfUpdate }
    'cf-50'         { Cmd-Cf50 $opts }
    'networkhome'   { Cmd-NetworkHome $opts }
    'tunnels35'     { @('VLESS+REALITY (default)','VLESS+WS+TLS','VLESS+gRPC','VLESS+XHTTP','VLESS+HTTPUpgrade','VLESS+QUIC','VMess+WS+TLS','VMess+gRPC','Trojan+TLS','Trojan+WS','Shadowsocks 2022','Shadowsocks+plugin','Hysteria2','TUIC v5','WireGuard','AmneziaWG','OpenVPN UDP','OpenVPN TCP 443','IKEv2/IPsec','L2TP/IPsec','SSTP','SSH SOCKS5','SSH local forward','SSH remote forward','wstunnel WS','FRP reverse','Cloudflare Tunnel','Cloudflare Worker VLESS-WS','Xray KCP','Xray mKCP+seed','DNS tunnel (iodine)','ICMP tunnel','NaiveProxy','Juicity','ShadowTLS') | ForEach-Object { Write-Host $_ } }
    'national'      { Write-Host 'Direct (national): domain:ir, geosite:category-ir, geoip:ir, shaparak.ir, banking .ir, private LAN. Proxy: everything else via VLESS (default).' }
    'proxy'         { Write-Host 'Strongest proxy profile: Xray VLESS+REALITY (SNI www.speedtest.net), sniffing, mux off for Vision, fragment optional, routing national-split, SOCKS 127.0.0.1:10808. GUI NetworkHome tab runs/stops it.' }
    'vps-health'    { Cmd-Vps $command $opts }
    'vps-status'    { Cmd-Vps $command $opts }
    'vps-online'    { Cmd-Vps $command $opts }
    'vps-add-user'  { Cmd-Vps $command $opts }
    'vps-config'    { Cmd-Vps $command $opts }
    default {
        Write-Host "Unknown command: $command" -ForegroundColor Yellow
        Show-Help
    }
}
