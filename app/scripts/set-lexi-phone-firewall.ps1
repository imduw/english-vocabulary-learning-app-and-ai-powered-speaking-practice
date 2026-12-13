param(
  [Parameter(Mandatory = $true)]
  [string]$Address,
  [Parameter(Mandatory = $true)]
  [ValidateRange(1, 30)]
  [int]$PrefixLength,
  [Parameter(Mandatory = $true)]
  [ValidateRange(1, 65535)]
  [int]$WebPort,
  [Parameter(Mandatory = $true)]
  [ValidateRange(1, 65535)]
  [int]$ApiPort
)

$ErrorActionPreference = 'Stop'

function ConvertTo-UInt32NetworkOrder([string]$Value) {
  $bytes = [System.Net.IPAddress]::Parse($Value).GetAddressBytes()
  if ($bytes.Length -ne 4) {
    throw 'Only IPv4 networks are supported.'
  }
  return ([uint64]$bytes[0] -shl 24) -bor ([uint64]$bytes[1] -shl 16) -bor ([uint64]$bytes[2] -shl 8) -bor [uint64]$bytes[3]
}

function ConvertFrom-UInt32NetworkOrder([uint64]$Value) {
  return '{0}.{1}.{2}.{3}' -f (($Value -shr 24) -band 255), (($Value -shr 16) -band 255), (($Value -shr 8) -band 255), ($Value -band 255)
}

try {
  $addressBytes = [System.Net.IPAddress]::Parse($Address).GetAddressBytes()
  if ($addressBytes.Length -ne 4) {
    throw 'The current Wi-Fi address must be IPv4.'
  }

  $mask = [uint64]([uint32]::MaxValue -shl (32 - $PrefixLength))
  $network = (ConvertTo-UInt32NetworkOrder $Address) -band $mask
  $networkCidr = '{0}/{1}' -f (ConvertFrom-UInt32NetworkOrder $network), $PrefixLength
  $rules = @(
    @{ Name = 'Lexi phone access web'; Port = $WebPort },
    @{ Name = 'Lexi phone access API'; Port = $ApiPort }
  )

  foreach ($rule in $rules) {
    Get-NetFirewallRule -DisplayName $rule.Name -ErrorAction SilentlyContinue |
      Remove-NetFirewallRule -ErrorAction Stop
    New-NetFirewallRule `
      -DisplayName $rule.Name `
      -Description "Lexi phone testing; limited to $networkCidr and current laptop address $Address." `
      -Direction Inbound `
      -Action Allow `
      -Protocol TCP `
      -LocalPort $rule.Port `
      -LocalAddress $Address `
      -RemoteAddress $networkCidr `
      -Profile Any `
      -EdgeTraversalPolicy Block | Out-Null
  }
} catch {
  Write-Error $_
  exit 1
}
