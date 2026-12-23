# Install ALL Halo Jarvis software after stress test. Admin PowerShell.
# Downloads latest main, updates gateway (backup+rollback), verifies.
$ErrorActionPreference = "Stop"
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host "Run as Administrator." -ForegroundColor Yellow; exit 1 }
$ans = Read-Host "Install latest Halo Jarvis build? y/n"
if ($ans -notin @("y","yes")) { Write-Host "Cancelled."; exit 0 }
$zip = "D:\halo-jarvis-build\main.zip"
New-Item -ItemType Directory -Force "D:\halo-jarvis-build" | Out-Null
Invoke-WebRequest "https://github.com/basementjarvisunleashed-a11y/halo_jarvis/archive/refs/heads/main.zip" -OutFile $zip
Expand-Archive $zip -DestinationPath "D:\halo-jarvis-build" -Force
$src = "D:\halo-jarvis-build\halo_jarvis-main\services\acer-gateway"
& "D:\halo-jarvis-build\halo_jarvis-main\deploy\acer\05-Update-Gateway.ps1" -SourcePath $src
Start-Sleep 3
$secrets = Get-Content "C:\ProgramData\HaloJarvis\config\secrets.dpapi.json" -Raw | ConvertFrom-Json
$secure = ConvertTo-SecureString $secrets.gatewayToken
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
$bridge = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
$gh = @{ Authorization = "Bearer $bridge" }
$s = Invoke-RestMethod "http://127.0.0.1:8765/v1/halo/status" -Headers $gh
Write-Host "Engineering: $($s.engineering -join ', ')"
$sw = [Diagnostics.Stopwatch]::StartNew()
$a = Invoke-RestMethod "http://127.0.0.1:8765/v1/halo/ask" -Method Post -Headers $gh -ContentType "application/json" -Body '{"prompt":"Say OK.","stream":false}'
$sw.Stop(); Write-Host "Ask $($sw.ElapsedMilliseconds)ms: $($a.answer)"
$card = Invoke-RestMethod "http://127.0.0.1:8765/v1/halo/memory" -Method Post -Headers $gh -ContentType "application/json" -Body '{"title":"Install proof","body":"Epic build installed","tags":["proof"]}'
Write-Host "Memory card: $($card.id) $($card.title)"
Write-Host "ALL HALO SOFTWARE INSTALLED AND VERIFIED"
