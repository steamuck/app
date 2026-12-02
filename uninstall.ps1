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

function Remove-SteamuckTrust([string]$steam) {
  $pref = Get-Command Remove-MpPreference -ErrorAction SilentlyContinue
  if (-not $pref) { return }
  $paths = @(
    (Join-Path $steam 'steamuck.dll'),
    (Join-Path $steam 'dwmapi.dll'),
    (Join-Path $steam 'xinput1_4.dll'),
    (Join-Path $steam 'steamuck.version'),
    (Join-Path $steam 'steamuck')
  )
  foreach ($p in $paths) {
    try { Remove-MpPreference -ExclusionPath $p -ErrorAction Stop } catch {}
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
  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Remove-SteamuckTrust $steam

  $files = @(
    'steamuck.dll', 'dwmapi.dll', 'xinput1_4.dll',
    'steamuckapi.dll', 'steamuckapi.dll.bak',
    'steamuck.version', 'steamuck.toml', 'steamuckapi.toml',
    'opensteamtool.toml', 'version.dll.disabled'
  )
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