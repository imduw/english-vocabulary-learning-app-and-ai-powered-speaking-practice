param(
  [string]$Address,
  [ValidateRange(1, 65535)]
  [int]$WebPort = 8081,
  [ValidateRange(1, 65535)]
  [int]$ApiPort = 3001
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$backendDirectory = Join-Path $repositoryRoot 'app\backend'
$frontendDirectory = Join-Path $repositoryRoot 'app\frontend\flutter_app'
$envFile = Join-Path $backendDirectory '.env.supabase.local'
$firewallScript = Join-Path $PSScriptRoot 'set-lexi-phone-firewall.ps1'

function Get-PhoneReachableIPv4 {
  $routes = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
    Where-Object { $_.NextHop -ne '0.0.0.0' } |
    Sort-Object RouteMetric, InterfaceMetric

  foreach ($route in $routes) {
    $adapter = Get-NetAdapter -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue
    if (-not $adapter -or $adapter.Status -ne 'Up' -or
      "$($adapter.Name) $($adapter.InterfaceDescription)" -match '(?i)vpn|virtual|hyper-v|wsl|hotspotshield|bluetooth|wireguard|tailscale|zerotier') {
      continue
    }

    $addresses = Get-NetIPAddress -InterfaceIndex $route.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
      Where-Object { $_.PrefixLength -ge 1 -and $_.PrefixLength -le 30 -and $_.IPAddress -notmatch '^(127\.|169\.254\.)' }

    foreach ($address in $addresses) {
      $octets = $address.IPAddress.Split('.') | ForEach-Object { [int]$_ }
      $privateIPv4 = $octets[0] -eq 10 -or
        ($octets[0] -eq 172 -and $octets[1] -ge 16 -and $octets[1] -le 31) -or
        ($octets[0] -eq 192 -and $octets[1] -eq 168)
      if ($privateIPv4) {
        return $address
      }
    }
  }

  throw 'No private IPv4 address with an active default route was found. Connect the laptop to Wi-Fi or a phone hotspot first.'
}

function Get-RequestedPhoneReachableIPv4([string]$RequestedAddress) {
  $address = Get-NetIPAddress -IPAddress $RequestedAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.PrefixLength -ge 1 -and $_.PrefixLength -le 30 } |
    Select-Object -First 1
  if (-not $address) {
    throw "The requested address $RequestedAddress is not assigned to an active laptop interface."
  }

  $adapter = Get-NetAdapter -InterfaceIndex $address.InterfaceIndex -ErrorAction SilentlyContinue
  if (-not $adapter -or $adapter.Status -ne 'Up' -or
    "$($adapter.Name) $($adapter.InterfaceDescription)" -match '(?i)vpn|virtual|hyper-v|wsl|hotspotshield|bluetooth|wireguard|tailscale|zerotier') {
    throw "The requested address $RequestedAddress is not on an active physical Wi-Fi or LAN adapter."
  }

  $route = Get-NetRoute -InterfaceIndex $address.InterfaceIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
    Where-Object { $_.NextHop -ne '0.0.0.0' } |
    Select-Object -First 1
  if (-not $route) {
    throw "The requested address $RequestedAddress has no active route to the current Wi-Fi or hotspot."
  }

  $octets = $RequestedAddress.Split('.') | ForEach-Object { [int]$_ }
  $privateIPv4 = $octets[0] -eq 10 -or
    ($octets[0] -eq 172 -and $octets[1] -ge 16 -and $octets[1] -le 31) -or
    ($octets[0] -eq 192 -and $octets[1] -eq 168)
  if (-not $privateIPv4) {
    throw 'Only private LAN IPv4 addresses are allowed for phone testing.'
  }

  return $address
}

if (-not (Test-Path $envFile)) {
  throw "Missing $envFile. Configure the Supabase development environment before starting the phone web app."
}

$selectedAddress = if ($Address) {
  Get-RequestedPhoneReachableIPv4 $Address
} else {
  Get-PhoneReachableIPv4
}
$ip = $selectedAddress.IPAddress
$origin = "http://${ip}:${WebPort}"
$apiBaseUrl = "http://${ip}:${ApiPort}"
$subnetMask = [uint64]([uint32]::MaxValue -shl (32 - $selectedAddress.PrefixLength))
$ipBytes = $ip.Split('.') | ForEach-Object { [uint64]$_ }
$network = (($ipBytes[0] -shl 24) -bor ($ipBytes[1] -shl 16) -bor ($ipBytes[2] -shl 8) -bor $ipBytes[3]) -band $subnetMask
$networkBytes = @(
  (($network -shr 24) -band 255),
  (($network -shr 16) -band 255),
  (($network -shr 8) -band 255),
  ($network -band 255)
)
$networkCidr = '{0}.{1}.{2}.{3}/{4}' -f $networkBytes[0], $networkBytes[1], $networkBytes[2], $networkBytes[3], $selectedAddress.PrefixLength

Write-Host "Detected laptop Wi-Fi/LAN address: $ip/$($selectedAddress.PrefixLength)"
Write-Host "Phone URL: $origin"
Write-Host "Backend API: $apiBaseUrl"
Write-Host 'The phone and laptop must be on the same Wi-Fi or hotspot.'

Write-Host 'Preparing Flutter Web SQLite assets...'
Push-Location $backendDirectory
try {
  & node scripts/setup-offline-web.mjs
  if ($LASTEXITCODE -ne 0) {
    throw "Web asset preparation failed with exit code $LASTEXITCODE."
  }
} finally {
  Pop-Location
}

Write-Host 'Updating the backend CORS origin and LAN binding...'
$env:API_BIND_ADDRESS = '0.0.0.0'
$env:CORS_ORIGINS = $origin
Push-Location $backendDirectory
try {
  & docker compose --env-file .env.supabase.local -f compose.supabase.yaml -p vocabulary-supabase up --build -d --force-recreate backend
  if ($LASTEXITCODE -ne 0) {
    throw "Backend startup failed with exit code $LASTEXITCODE."
  }
} finally {
  Pop-Location
  Remove-Item Env:\API_BIND_ADDRESS -ErrorAction SilentlyContinue
  Remove-Item Env:\CORS_ORIGINS -ErrorAction SilentlyContinue
}

$healthUri = "${apiBaseUrl}/health"
$healthDeadline = (Get-Date).AddSeconds(60)
do {
  try {
    $healthResponse = Invoke-WebRequest -UseBasicParsing -Uri $healthUri -TimeoutSec 5
    if ($healthResponse.StatusCode -eq 200) {
      break
    }
  } catch {
    Start-Sleep -Seconds 2
  }
} while ((Get-Date) -lt $healthDeadline)
if (-not $healthResponse -or $healthResponse.StatusCode -ne 200) {
  throw "Backend did not become healthy at $healthUri within 60 seconds."
}

Write-Host 'Updating Windows Firewall for this Wi-Fi subnet only...'
$firewallArguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Address "{1}" -PrefixLength {2} -WebPort {3} -ApiPort {4}' -f `
  $firewallScript, $ip, $selectedAddress.PrefixLength, $WebPort, $ApiPort
try {
  $firewallProcess = Start-Process -FilePath 'powershell.exe' -ArgumentList $firewallArguments -Verb RunAs -Wait -PassThru
  if ($firewallProcess.ExitCode -ne 0) {
    throw "Firewall rule update failed with exit code $($firewallProcess.ExitCode)."
  }
} catch {
  throw "Could not configure the scoped firewall rules. Approve the administrator prompt and retry. The rules are restricted to $networkCidr. Details: $($_.Exception.Message)"
}

Write-Host ''
Write-Host "Open this URL on the phone: $origin" -ForegroundColor Green
Write-Host "The app will call its API at: $apiBaseUrl"
Write-Warning 'LAN HTTP test mode stores auth tokens in this browser tab session. Use only a trusted Wi-Fi/hotspot; use HTTPS for any deployed or untrusted network.'
Write-Host 'Keep this terminal open while using the app. Press Ctrl+C to stop.'

Push-Location $frontendDirectory
try {
  & flutter run -d web-server --web-hostname 0.0.0.0 --web-port $WebPort --dart-define="LEXI_API_BASE_URL=$apiBaseUrl" --dart-define=LEXI_INSECURE_LAN_WEB=true
  if ($LASTEXITCODE -ne 0) {
    throw "Flutter Web stopped with exit code $LASTEXITCODE."
  }
} finally {
  Pop-Location
}
