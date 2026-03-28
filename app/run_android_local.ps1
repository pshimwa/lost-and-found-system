param(
  [int]$Port = 3000,
  [string]$Device = '',
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$FlutterArgs
)

function Get-ConnectedAndroidDevices {
  $lines = & adb devices -l
  if ($LASTEXITCODE -ne 0) {
    throw 'Failed to query adb devices.'
  }

  $devices = @()
  foreach ($line in $lines) {
    if ($line -match '^(List of devices attached|\s*$)') {
      continue
    }

    $parts = $line -split '\s+'
    if ($parts.Length -lt 2) {
      continue
    }

    $serial = $parts[0]
    $state = $parts[1]
    if ($state -ne 'device') {
      continue
    }

    $model = ''
    foreach ($part in $parts) {
      if ($part -like 'model:*') {
        $model = $part.Substring(6)
        break
      }
    }

    $devices += [PSCustomObject]@{
      Serial = $serial
      Model = $model
    }
  }

  return $devices
}

function Resolve-AndroidDevice([string]$RequestedDevice) {
  if ($RequestedDevice) {
    return $RequestedDevice
  }

  $devices = @(Get-ConnectedAndroidDevices)
  if ($devices.Count -eq 0) {
    throw 'No connected Android devices or emulators were found.'
  }

  if ($devices.Count -eq 1) {
    $device = $devices[0]
    $label = if ($device.Model) { "$($device.Serial) ($($device.Model))" } else { $device.Serial }
    Write-Host "Using detected Android target: $label"
    return $device.Serial
  }

  Write-Host 'Multiple Android targets detected:'
  for ($i = 0; $i -lt $devices.Count; $i++) {
    $device = $devices[$i]
    $label = if ($device.Model) { "$($device.Serial) ($($device.Model))" } else { $device.Serial }
    Write-Host "[$($i + 1)] $label"
  }

  while ($true) {
    $choice = Read-Host "Select device number (1-$($devices.Count))"
    $parsedChoice = 0
    if ([int]::TryParse($choice, [ref]$parsedChoice) -and $parsedChoice -ge 1 -and $parsedChoice -le $devices.Count) {
      return $devices[$parsedChoice - 1].Serial
    }
    Write-Host 'Invalid selection. Try again.'
  }
}

$Device = Resolve-AndroidDevice $Device

$defaultRoute = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' |
  Sort-Object RouteMetric, InterfaceMetric |
  Select-Object -First 1

if (-not $defaultRoute) {
  throw 'Unable to determine the active network route.'
}

$localIp = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $defaultRoute.InterfaceIndex |
  Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' } |
  Select-Object -First 1 -ExpandProperty IPAddress

if (-not $localIp) {
  throw 'Unable to determine a usable local IPv4 address.'
}

$baseUrl = "http://$localIp`:$Port"
Write-Host "Using API_BASE_URL=$baseUrl"

$adbArgs = @()
if ($Device) {
  $adbArgs += @('-s', $Device)
}

& adb @adbArgs reverse "tcp:$Port" "tcp:$Port" | Out-Null

$flutterRunArgs = @(
  'run',
  "--dart-define=API_BASE_URL=$baseUrl"
)

$flutterRunArgs += @('-d', $Device)

$flutterRunArgs += $FlutterArgs

& flutter @flutterRunArgs
exit $LASTEXITCODE
