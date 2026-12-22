$ErrorActionPreference = "Stop"

# Encodage UTF-8 pour un QR code net dans la console
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
try { chcp 65001 > $null } catch {}

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

$Port = 8080

function Get-LanIPv4 {
    # Priorité à l'interface active connectée à la box (passerelle par défaut)
    try {
        $route = Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction Stop |
            Sort-Object RouteMetric, InterfaceMetric |
            Select-Object -First 1
        if ($route) {
            $ip = Get-NetIPAddress -InterfaceIndex $route.InterfaceIndex -AddressFamily IPv4 -ErrorAction Stop |
                Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } |
                Select-Object -First 1 -ExpandProperty IPAddress
            if ($ip) { return $ip }
        }
    } catch {}

    # Fallback via IP privé classique
    $ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object {
            $_.IPAddress -match '^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[0-1])\.)' -and
            $_.InterfaceAlias -notmatch '(vEthernet|WSL|Hyper-V|Docker|VirtualBox|VMware)'
        } |
        Select-Object -ExpandProperty IPAddress
    if ($ips) { return ($ips | Select-Object -First 1) }

    return "127.0.0.1"
}

$LanIp = Get-LanIPv4
$Url = "http://${LanIp}:${Port}"
$QrScript = Join-Path $PSScriptRoot "show_qr.py"
$QrPng = Join-Path $PSScriptRoot "qr_panierduo.png"
$PythonExe = "C:\Program Files\Python313\python.exe"
if (-not (Test-Path $PythonExe)) {
    $PythonExe = "python"
}

Clear-Host
$Host.UI.RawUI.WindowTitle = "PanierDuo - Serveur Mobile ($Url)"

Write-Host ""
Write-Host "  ====================================================" -ForegroundColor DarkGreen
Write-Host "   PanierDuo — Serveur Mobile (Flutter Web Hot Reload)" -ForegroundColor Green
Write-Host "  ====================================================" -ForegroundColor DarkGreen
Write-Host ""
Write-Host "   URL sur le Wi-Fi : " -NoNewline
Write-Host $Url -ForegroundColor Cyan
Write-Host "   Scanne le QR code ci-dessous avec ton téléphone :" -ForegroundColor Gray
Write-Host ""

try {
    & $PythonExe $QrScript $Url $QrPng
    Write-Host ""
    Write-Host "   (Une image QR nette va aussi s'ouvrir : $QrPng)" -ForegroundColor DarkGray
    if (Test-Path $QrPng) {
        Start-Process $QrPng
    }
} catch {
    Write-Host "   [Info] Impossible de générer le QR code : $_" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "   Raccourcis clavier une fois lancé :" -ForegroundColor Gray
Write-Host "     r = Hot Reload   |   R = Hot Restart   |   q = Quitter" -ForegroundColor White
Write-Host "   Si la page ne charge pas sur le téléphone :" -ForegroundColor DarkGray
Write-Host "     Vérifie que PC et tel sont sur le même Wi-Fi (port $Port)." -ForegroundColor DarkGray
Write-Host ""
Write-Host "   Démarrage de Flutter Web..." -ForegroundColor Green
Write-Host ""

# Vérifie si Flutter est déjà accessible, sinon ajoute D:\flutter\bin
if (-not (Get-Command flutter -ErrorAction SilentlyContinue) -and (Test-Path "D:\flutter\bin")) {
    $env:Path = "D:\flutter\bin;$env:Path"
}

$SupabaseConfigPath = Join-Path $ProjectRoot "supabase_config.json"
$ExtraArgs = @()
if (Test-Path $SupabaseConfigPath) {
    Write-Host "   Supabase : " -NoNewline
    Write-Host "CONFIG DETECTEE (supabase_config.json)" -ForegroundColor Green
    $ExtraArgs += "--dart-define-from-file=supabase_config.json"
} else {
    Write-Host "   Supabase : " -NoNewline
    Write-Host "Mode local (ajoute supabase_config.json pour le cloud)" -ForegroundColor Yellow
}
Write-Host ""

flutter run -d web-server --web-hostname 0.0.0.0 --web-port $Port --no-version-check @ExtraArgs
