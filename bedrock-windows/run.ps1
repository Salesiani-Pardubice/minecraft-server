# Bedrock server launcher for Windows.
#
#   .\run.ps1            start (server + playit tunnel if SECRET_KEY is set)
#   .\run.ps1 stop       stop everything
#   .\run.ps1 restart    restart
#   .\run.ps1 status     container status + addresses
#   .\run.ps1 logs       follow server logs (Ctrl+C to quit)
#   .\run.ps1 tunnel     follow playit logs (Ctrl+C to quit)
#   .\run.ps1 cmd "say ahoj"   run a server console command
#   .\run.ps1 update     pull newer images and restart
#
# User-facing messages are Czech without diacritics on purpose: Windows
# PowerShell 5.1 misreads UTF-8 scripts without a BOM.

param(
    [Parameter(Position = 0)]
    [ValidateSet('start', 'stop', 'restart', 'status', 'logs', 'tunnel', 'cmd', 'update')]
    [string]$Action = 'start',

    [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = 'Stop'
Set-Location -Path $PSScriptRoot

function Test-Docker {
    # Windows PowerShell 5.1 turns native stderr into a terminating error under
    # ErrorActionPreference=Stop, so relax it just for this probe.
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { docker info *> $null } catch { }
    $ok = ($LASTEXITCODE -eq 0)
    $ErrorActionPreference = $prev
    return $ok
}

function Wait-Docker {
    if (Test-Docker) { return }
    $exe = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
    if (-not (Test-Path $exe)) {
        Write-Host 'Docker Desktop neni nainstalovany. Stahni ho z https://www.docker.com/products/docker-desktop/' -ForegroundColor Red
        exit 1
    }
    Write-Host 'Spoustim Docker Desktop, chvili to potrva...' -ForegroundColor Yellow
    Start-Process $exe
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep -Seconds 3
        if (Test-Docker) { Write-Host 'Docker bezi.' -ForegroundColor Green; return }
    }
    Write-Host 'Docker Desktop se nerozbehl do 3 minut. Spust ho rucne a zkus to znovu.' -ForegroundColor Red
    exit 1
}

function Get-SecretKey {
    if (-not (Test-Path '.env')) { return '' }
    $line = Get-Content '.env' | Where-Object { $_ -match '^\s*SECRET_KEY\s*=' } | Select-Object -First 1
    if (-not $line) { return '' }
    return ($line -replace '^\s*SECRET_KEY\s*=\s*', '').Trim().Trim('"').Trim("'")
}

function Get-ComposeArgs {
    if (Get-SecretKey) { return @('--profile', 'tunnel') }
    return @()
}

function Show-Addresses {
    $ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.PrefixOrigin -in 'Dhcp', 'Manual' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notmatch 'vEthernet|WSL|Docker|Loopback' } |
        Select-Object -ExpandProperty IPAddress
    Write-Host ''
    Write-Host 'Pripojeni:' -ForegroundColor Cyan
    Write-Host '  Tento PC:   localhost  port 19132'
    foreach ($ip in $ips) { Write-Host "  LAN:        $ip  port 19132" }
    if (Get-SecretKey) {
        Write-Host '  Internet:   adresa tunelu z playit.gg dashboardu (nebo tvoje domena)'
    } else {
        Write-Host '  Internet:   vypnuto (v .env chybi SECRET_KEY, viz README.md)' -ForegroundColor DarkGray
    }
    Write-Host ''
}

if (-not (Test-Path '.env')) {
    Copy-Item '.env.example' '.env'
    Write-Host 'Vytvoril jsem .env z .env.example. Pro tunel do internetu do nej doplnte SECRET_KEY.' -ForegroundColor Yellow
}

Wait-Docker
$profileArgs = Get-ComposeArgs

switch ($Action) {
    'start' {
        if (-not (Test-Path 'data')) { New-Item -ItemType Directory 'data' | Out-Null }
        docker compose @profileArgs up -d
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        Write-Host 'Server startuje. Prvni start stahuje Bedrock server (~1-2 min).' -ForegroundColor Green
        Show-Addresses
        Write-Host 'Logy:  .\run.ps1 logs      Stop:  .\run.ps1 stop'
    }
    'stop'    { docker compose --profile tunnel down }
    'restart' { docker compose --profile tunnel down; docker compose @profileArgs up -d; Show-Addresses }
    'status'  { docker compose --profile tunnel ps; Show-Addresses }
    'logs'    { docker compose logs -f --tail=100 bedrock }
    'tunnel'  { docker compose --profile tunnel logs -f --tail=100 playit }
    'cmd' {
        if (-not $Rest) { Write-Host 'Pouziti: .\run.ps1 cmd "say ahoj"' -ForegroundColor Yellow; exit 1 }
        docker exec bedrock send-command ($Rest -join ' ')
        Write-Host 'Odpoved serveru uvidis v: .\run.ps1 logs' -ForegroundColor DarkGray
    }
    'update'  { docker compose @profileArgs pull; docker compose @profileArgs up -d; Show-Addresses }
}
