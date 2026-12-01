#Requires -Version 5.1
<#
.SYNOPSIS
  Steamuck tek komutluk kurulum. Steam klasörüne DLL'leri indirir ve kopyalar.
.NOTES
  Kaynak: https://github.com/steamuck/app
#>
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

Write-Host ''
Write-Host '  Steamuck kurulum' -ForegroundColor Cyan
Write-Host ''

$steam = Get-SteamPath
if (-not $steam) {
  Write-Host 'Steam klasoru bulunamadi. Steam kurulu mu?' -ForegroundColor Red
  exit 1
}
Write-Host "  Steam: $steam"

$steamProc = Get-Process -Name 'steam' -ErrorAction SilentlyContinue
if ($steamProc) {
  Write-Host '  Steam kapatiliyor...'
  Stop-Process -Name 'steam' -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
}

Write-Host '  Son surum indiriliyor...'
$headers = @{ 'User-Agent' = 'steamuck-install'; 'Accept' = 'application/vnd.github+json' }
$release = Invoke-RestMethod -Uri $ReleaseApi -Headers $headers
$asset = $release.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
if (-not $asset) {
  Write-Host "  Release icinde $AssetName bulunamadi." -ForegroundColor Red
  exit 1
}

$tmp = Join-Path $env:TEMP ("steamuck-install-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$zip = Join-Path $tmp $AssetName
try {
  Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing -Headers $headers
  Expand-Archive -Path $zip -DestinationPath $tmp -Force

  $needed = @('steamuck.dll', 'dwmapi.dll', 'xinput1_4.dll')
  foreach ($name in $needed) {
    $src = Get-ChildItem -Path $tmp -Filter $name -Recurse -File | Select-Object -First 1
    if (-not $src) {
      throw "Arsivde $name yok."
    }
    $dest = Join-Path $steam $name
    Copy-Item -LiteralPath $src.FullName -Destination $dest -Force
    Write-Host "  + $name"
  }
}
finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "  Kurulum tamam. Surum: $($release.tag_name)" -ForegroundColor Green
Write-Host '  Steam''i acip steamuck.com uzerinden cihaz baglayin.'
Write-Host ''
