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

function Set-SteamuckTrusted([string]$steam) {
  $paths = @(
    (Join-Path $steam 'steamuck.dll'),
    (Join-Path $steam 'dwmapi.dll'),
    (Join-Path $steam 'xinput1_4.dll'),
    (Join-Path $steam 'steamuck.version'),
    (Join-Path $steam 'steamuck')
  )
  foreach ($p in $paths) {
    if (-not (Test-Path -LiteralPath $p)) { continue }
    try { Unblock-File -LiteralPath $p -ErrorAction SilentlyContinue } catch {}
    Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
      ForEach-Object {
        try { Unblock-File -LiteralPath $_.FullName -ErrorAction SilentlyContinue } catch {}
      }
  }

  # Defender exclusions (admin). Soft-fail if not elevated / Defender absent.
  $pref = Get-Command Add-MpPreference -ErrorAction SilentlyContinue
  if (-not $pref) { return }
  foreach ($p in $paths) {
    if (-not (Test-Path -LiteralPath $p)) { continue }
    try {
      Add-MpPreference -ExclusionPath $p -ErrorAction Stop
    } catch {
      # non-admin or policy-locked — ignore
    }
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
  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Expand-Archive -Path $zip -DestinationPath $tmp -Force

  foreach ($name in @('steamuck.dll', 'dwmapi.dll', 'xinput1_4.dll')) {
    Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
    $src = Get-ChildItem -Path $tmp -Filter $name -Recurse -File | Select-Object -First 1
    if (-not $src) { throw 'Paket eksik.' }
    Copy-Item -LiteralPath $src.FullName -Destination (Join-Path $steam $name) -Force
  }

  $tag = ($release.tag_name -replace '^v', '')
  Set-Content -Path (Join-Path $steam 'steamuck.version') -Value $tag -Encoding ascii -NoNewline

  Write-Roast $roast[($i = ($i + 1) % $roast.Count)]
  Set-SteamuckTrusted $steam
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