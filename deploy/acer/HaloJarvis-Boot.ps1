# Halo Jarvis one-click boot - D drive, abliterated 2B only, no downloads.
# Waits for Unsloth, asks it to load resident model via API, waits VRAM,
# deep-warms gateway (text+vision), proves one ask. Keys never printed.
$ErrorActionPreference = "Continue"
$Model = "Huihui-Qwen3.5-2B-abliterated.Q4_K_M"
Write-Host "Halo Jarvis boot: brain loading..."
try { & "$env:ProgramFiles\Tailscale\tailscale.exe" up } catch {}
try { Start-ScheduledTask HaloJarvisGateway } catch {}
$key = $null; $bridge = $null
try {
  $secrets = Get-Content "C:\ProgramData\HaloJarvis\config\secrets.dpapi.json" -Raw | ConvertFrom-Json
  foreach ($pair in @(@("unslothApiKey","key"), @("gatewayToken","bridge"))) {
    $sec = ConvertTo-SecureString $secrets.($pair[0])
    $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    Set-Variable $pair[1] ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($b))
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b)
  }
} catch { Write-Host "Secrets unreadable." }
$uh = @{}; if ($key) { $uh.Authorization = "Bearer $key" }
$up = $false
for ($i=0; $i -lt 6 -and -not $up; $i++) {
  try { Invoke-RestMethod "http://127.0.0.1:8888/v1/models" -Headers $uh -TimeoutSec 5 | Out-Null; $up=$true }
  catch {
    if ($i -eq 0) {
      $u = Get-ChildItem "E:\Unsloth Studio (Desktop)" -Recurse -Filter "*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
      if ($u) { Start-Process $u.FullName; Write-Host "Unsloth starting..." }
    }
    Start-Sleep 10
  }
}
if (-not $up) { Write-Host "BRAIN NOT READY: Unsloth API down."; Read-Host "Press Enter"; exit 1 }
try {
  Invoke-RestMethod "http://127.0.0.1:8888/v1/models/load" -Method Post -Headers $uh -ContentType "application/json" -Body (@{model=$Model} | ConvertTo-Json) -TimeoutSec 120 | Out-Null
  Write-Host "Model load requested: $Model"
} catch { Write-Host "Auto-load API declined: enable Always load/auto-switch in Unsloth, or load $Model manually." }
$ready = $false
for ($i=0; $i -lt 30 -and -not $ready; $i++) {
  $vram = [int]((nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits) -replace '\D','')
  Write-Host "VRAM ${vram} MiB"
  if ($vram -gt 2500) { $ready = $true } else { Start-Sleep 10 }
}
if (-not $ready) { Write-Host "BRAIN NOT READY: VRAM empty."; Read-Host "Press Enter"; exit 1 }
$gh = @{}; if ($bridge) { $gh.Authorization = "Bearer $bridge" }
try {
  $w = Invoke-RestMethod "http://127.0.0.1:8765/v1/halo/warmup" -Method Post -Headers $gh -ContentType "application/json" -Body '{}' -TimeoutSec 120
  Write-Host "Warmup ok=$($w.ok) vision_ok=$($w.vision_ok) $($w.warmup_ms)ms"
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $a = Invoke-RestMethod "http://127.0.0.1:8765/v1/halo/ask" -Method Post -Headers $gh -ContentType "application/json" -Body '{"prompt":"Capital of Canada? One word.","stream":false}' -TimeoutSec 60
  $sw.Stop(); Write-Host "PROOF ASK $($sw.ElapsedMilliseconds)ms :: $($a.answer)"
} catch { Write-Host "Gateway proof failed: $($_.Exception.Message)" }
nvidia-smi --query-gpu=temperature.gpu,memory.used --format=csv,noheader
Write-Host "Halo Jarvis ready."
Read-Host "Press Enter"
