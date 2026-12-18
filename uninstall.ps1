$ErrorActionPreference = 'Stop'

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

function Remove-SteamuckTrust([string]$steam, [string[]]$names) {
  $pref = Get-Command Remove-MpPreference -ErrorAction SilentlyContinue
  if (-not $pref) { return }
  $paths = @()
  foreach ($n in $names) { $paths += (Join-Path $steam $n) }
  $paths += (Join-Path $steam 'steamuck.version')
  $paths += (Join-Path $steam 'steamuck.files')
  $paths += (Join-Path $steam 'steamuck')
  $paths = @($paths | Select-Object -Unique)

  $removeBlock = {
    param([string[]]$Ps)
    foreach ($p in $Ps) {
      try { Remove-MpPreference -ExclusionPath $p -ErrorAction Stop } catch {}
    }
  }

  if (Test-IsAdmin) {
    & $removeBlock $paths
    return
  }

  $escaped = ($paths | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
  $helper = @"
`$ErrorActionPreference = 'SilentlyContinue'
foreach (`$p in @($escaped)) {
  try { Remove-MpPreference -ExclusionPath `$p -ErrorAction Stop } catch {}
}
"@
  $helperPath = Join-Path $env:TEMP ("steamuck-untrust-" + [guid]::NewGuid().ToString('N') + '.ps1')
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($helperPath, $helper, $utf8)
  try {
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -WindowStyle Hidden `
      -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $helperPath) | Out-Null
  } catch {
  } finally {
    Remove-Item -LiteralPath $helperPath -Force -ErrorAction SilentlyContinue
  }
}

$roast = @(
  'Steam''e veda ederken bile "guncelleme var" diyecek, aldirma.',
  'Kutuphaneindeki oyunlar seni ozleyecek... Steam ise fark etmeyecek.',
  'Overlay kapandi, FPS biraz nefes aldi.',
  'Valve''in saati geri kaliyor; biz temizligi bitiriyoruz.',
  'Bir indirme cubugu daha eksildi, evren dengelendi.',
  'Steamuck cekiliyor; Steam yine tek basina kaldi.',
  'Temizlik sirasi: once izler, sonra gurultu.',
  'Bittiginde Steam yine "hazir" diyecek. Inanma.'
)

Write-Host ''
$i = 0
Write-Roast $roast[$i]

$steam = Get-SteamPath
if (Get-Process -Name 'steam' -ErrorAction SilentlyContinue) {
  Write-Roast 'Steam kapanmazsa temizlik olmaz; ugurluyoruz...'
  Stop-Process -Name 'steam' -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
}

if ($steam) {
  # Files recorded by install/auto-update, so a grown payload is cleaned fully.
  $manifest = @()
  $mf = Join-Path $steam 'steamuck.files'
  if (Test-Path -LiteralPath $mf) {
    $manifest = @(Get-Content -LiteralPath $mf -ErrorAction SilentlyContinue |
      ForEach-Object { $_.Trim() } | Where-Object { $_ })
  }

  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Remove-SteamuckTrust $steam $manifest

  $files = @(
    'steamuck.dll', 'dwmapi.dll', 'xinput1_4.dll', 'UnRAR64.dll',
    'steamuckapi.dll', 'steamuckapi.dll.bak',
    'steamuck.version', 'steamuck.files', 'steamuck.toml', 'steamuckapi.toml',
    'opensteamtool.toml', 'version.dll.disabled'
  )
  $files = @($files + $manifest | Select-Object -Unique)
  foreach ($name in $files) {
    Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
    $p = Join-Path $steam $name
    if (Test-Path -LiteralPath $p) {
      Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
    }
    Get-ChildItem -LiteralPath $steam -Filter ($name + '.old') -ErrorAction SilentlyContinue |
      Remove-Item -Force -ErrorAction SilentlyContinue
  }

  foreach ($dir in @('steamuck', 'opensteamtool')) {
    Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
    $p = Join-Path $steam $dir
    if (Test-Path -LiteralPath $p) {
      Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
}

$local = Join-Path $env:LOCALAPPDATA 'Steamuck'
if (Test-Path -LiteralPath $local) {
  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Remove-Item -LiteralPath $local -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Roast 'Steam yine bos vaatleriyle bas basa.'
Start-Sleep -Milliseconds 900
Write-Host ("`r" + (" " * 96) + "`r") -NoNewline
Write-Host '  Temiz.' -ForegroundColor Green
Write-Host ''