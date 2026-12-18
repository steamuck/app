$ErrorActionPreference = 'Stop'
$Repo = 'steamuck/app'
$AssetName = 'steamuck-windows-x64.zip'
$ReleaseApi = "https://api.github.com/repos/$Repo/releases/latest"

function Get-SteamPath {
  $candidates = @()
  foreach ($hive in @('HKCU:\Software\Valve\Steam', 'HKLM:\Software\WOW6432Node\Valve\Steam', 'HKLM:\Software\Valve\Steam')) {
    try {
      $p = (Get-ItemProperty -Path $hive -ErrorAction Stop).SteamPath
      if ($p) { $candidates += ($p -replace '/', '\') }
    } catch {}
  }
  foreach ($p in @(
      "${env:ProgramFiles(x86)}\Steam",
      "$env:ProgramFiles\Steam",
      "$env:LOCALAPPDATA\Steam"
    )) {
    if (Test-Path (Join-Path $p 'steam.exe')) { $candidates += $p }
  }
  $candidates | Select-Object -Unique | Where-Object { Test-Path (Join-Path $_ 'steam.exe') } | Select-Object -First 1
}

function Write-Roast([string]$text) {
  Write-Host ("`r" + (" " * 96) + "`r") -NoNewline
  Write-Host ("  " + $text) -NoNewline
}

function Test-IsAdmin {
  try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  } catch { return $false }
}

function Set-SteamuckTrusted([string]$steam, [string[]]$names) {
  $paths = @()
  foreach ($n in $names) { $paths += (Join-Path $steam $n) }
  $paths += (Join-Path $steam 'steamuck.version')
  $paths += (Join-Path $steam 'steamuck.files')
  $paths += (Join-Path $steam 'steamuck')
  $paths = @($paths | Select-Object -Unique)
  foreach ($p in $paths) {
    if (-not (Test-Path -LiteralPath $p)) { continue }
    try { Unblock-File -LiteralPath $p -ErrorAction SilentlyContinue } catch {}
    Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
      ForEach-Object {
        try { Unblock-File -LiteralPath $_.FullName -ErrorAction SilentlyContinue } catch {}
      }
  }

  # Defender exclusions — require admin; elevate once if needed so files aren't quarantined.
  $pref = Get-Command Add-MpPreference -ErrorAction SilentlyContinue
  if (-not $pref) { return }

  $existing = @()
  try {
    $existing = @((Get-MpPreference -ErrorAction Stop).ExclusionPath)
  } catch {
    $existing = @()
  }
  $need = @($paths | Where-Object { (Test-Path -LiteralPath $_) -and ($existing -notcontains $_) })
  if ($need.Count -eq 0) { return }

  $addBlock = {
    param([string[]]$Ps)
    foreach ($p in $Ps) {
      try { Add-MpPreference -ExclusionPath $p -ErrorAction Stop } catch {}
    }
  }

  if (Test-IsAdmin) {
    & $addBlock $need
    return
  }

  # UAC prompt — one elevated helper so exclusions stick without re-running install as admin.
  $escaped = ($need | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
  $helper = @"
`$ErrorActionPreference = 'SilentlyContinue'
foreach (`$p in @($escaped)) {
  try { Add-MpPreference -ExclusionPath `$p -ErrorAction Stop } catch {}
}
"@
  $helperPath = Join-Path $env:TEMP ("steamuck-trust-" + [guid]::NewGuid().ToString('N') + '.ps1')
  # UTF-8 no BOM — avoids irm|iex style parser issues if ever re-run.
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($helperPath, $helper, $utf8)
  try {
    $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru -WindowStyle Hidden `
      -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $helperPath)
    if ($p.ExitCode -ne 0) { return }
  } catch {
    # User declined UAC or elevation unavailable — Unblock-File above still applied.
  } finally {
    Remove-Item -LiteralPath $helperPath -Force -ErrorAction SilentlyContinue
  }
}

$roast = @(
  'Steam yine "guncelleniyor" diyor, biz de ona inanmiyoruz...',
  'Valve saati ile gercek saat arasinda 3 isik yili var.',
  'Steam: "Neredeyse hazir." Biz: "2014''ten beri mi?"',
  'Kutuphane yuklenirken kahve icilir, belki de iki.',
  'Overlay acildi, FPS veda mektubu yazdi.',
  'Indirme hizi: potansiyel. Gercek: efsane.',
  'Steamuck geliyor; Steam panik derlemesi yapiyor.',
  'Bir gun Steam hizli acilirsa tarih kitaplarina gecer.'
)

$steam = Get-SteamPath
if (-not $steam) {
  Write-Host ''
  Write-Host '  Steam bulunamadi.' -ForegroundColor Red
  Write-Host ''
  exit 1
}

Write-Host ''
$i = 0
Write-Roast $roast[$i]

if (Get-Process -Name 'steam' -ErrorAction SilentlyContinue) {
  Write-Roast 'Steam''i kibarca (zorla) ugurluyoruz...'
  Stop-Process -Name 'steam' -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
}

$headers = @{ 'User-Agent' = 'steamuck-install'; 'Accept' = 'application/vnd.github+json' }
$release = $null
$asset = $null
try {
  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  $release = Invoke-RestMethod -Uri $ReleaseApi -Headers $headers
  $asset = $release.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
} catch {
  Write-Host ''
  Write-Host '  Indirme basarisiz.' -ForegroundColor Red
  Write-Host ''
  exit 1
}
if (-not $asset) {
  Write-Host ''
  Write-Host '  Surum bulunamadi.' -ForegroundColor Red
  Write-Host ''
  exit 1
}

$tmp = Join-Path $env:TEMP ("steamuck-install-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$zip = Join-Path $tmp $AssetName
try {
  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing -Headers $headers
  try { Unblock-File -LiteralPath $zip -ErrorAction SilentlyContinue } catch {}
  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Expand-Archive -Path $zip -DestinationPath $tmp -Force
  Get-ChildItem -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue |
    ForEach-Object { try { Unblock-File -LiteralPath $_.FullName -ErrorAction SilentlyContinue } catch {} }

  # Install every DLL the package ships (not a fixed list), so new payload files
  # (e.g. UnRAR64.dll) are delivered without editing this script each release.
  $dlls = @(Get-ChildItem -Path $tmp -Filter '*.dll' -Recurse -File)
  if (-not ($dlls | Where-Object { $_.Name -ieq 'steamuck.dll' })) { throw 'Paket eksik.' }
  $copied = @()
  foreach ($src in $dlls) {
    Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
    $dest = Join-Path $steam $src.Name
    Copy-Item -LiteralPath $src.FullName -Destination $dest -Force
    try { Unblock-File -LiteralPath $dest -ErrorAction SilentlyContinue } catch {}
    $copied += $src.Name
  }

  $tag = ($release.tag_name -replace '^v', '')
  Set-Content -Path (Join-Path $steam 'steamuck.version') -Value $tag -Encoding ascii -NoNewline
  # Record delivered files so uninstall removes exactly what was installed.
  Set-Content -Path (Join-Path $steam 'steamuck.files') -Value ($copied -join "`n") -Encoding ascii

  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Set-SteamuckTrusted $steam $copied
}
catch {
  Write-Host ''
  Write-Host '  Kurulum yarida kaldi.' -ForegroundColor Red
  Write-Host ''
  exit 1
}
finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Roast 'Steam hala isinirken Steamuck coktan hazir.'
Start-Sleep -Milliseconds 900
Write-Host ("`r" + (" " * 96) + "`r") -NoNewline
Write-Host '  Tamam.' -ForegroundColor Green
Write-Host ''