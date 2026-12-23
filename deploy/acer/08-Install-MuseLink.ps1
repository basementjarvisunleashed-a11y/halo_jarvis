# Install MuseLink sidecar on the Acer (HgX order 2026-12-23).
# Portable build, SHA-256 verified against the release checksums.
# Installs files only: no token, no tunnel, no exec, no autostart.
# ASCII only (PowerShell 5.1 safe).
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$version = "0.7.3"
$zipName = "MuseLink-$version-windows-x64-portable.zip"
$base = "https://github.com/Aenvo/MuseLink/releases/download/v$version"
$dest = "D:\MuseLink"
$tmp = Join-Path $env:TEMP "muselink-install"
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
Invoke-WebRequest "$base/$zipName" -OutFile (Join-Path $tmp $zipName)
Invoke-WebRequest "$base/SHA256SUMS.txt" -OutFile (Join-Path $tmp "SHA256SUMS.txt")
$expected = (Get-Content (Join-Path $tmp "SHA256SUMS.txt") |
  Where-Object { $_ -match [regex]::Escape($zipName) } |
  ForEach-Object { ($_ -split '\s+')[0] })
$actual = (Get-FileHash (Join-Path $tmp $zipName) -Algorithm SHA256).Hash.ToLower()
if ($actual -ne $expected.ToLower()) { throw "SHA256 mismatch: $actual vs $expected" }
Write-Host "SHA256 verified: $actual"
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Expand-Archive -Path (Join-Path $tmp $zipName) -DestinationPath $dest -Force
$exe = Get-ChildItem $dest -Recurse -Filter "muse-connector.exe" | Select-Object -First 1
if (-not $exe) { throw "muse-connector.exe not found after extract" }
Write-Host "Installed: $($exe.FullName)"
Write-Host "Not launched, no token created, no tunnel opened. HgX scopes it first."
