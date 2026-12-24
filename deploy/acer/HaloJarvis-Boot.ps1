# Halo Jarvis one-click boot - D drive, abliterated 2B only
$ErrorActionPreference = "Continue"
Write-Host "Halo Jarvis boot..."
# Tailscale
try { & "$env:ProgramFiles\Tailscale\tailscale.exe" up } catch {}
# Gateway task
try { Start-ScheduledTask HaloJarvisGateway } catch {}
Start-Sleep 3
try { Invoke-RestMethod "http://127.0.0.1:8765/health" | ConvertTo-Json } catch { Write-Host "Gateway warming..." }
# Unsloth - open app, model Always load in Unsloth settings
$u = Get-ChildItem "E:\Unsloth Studio (Desktop)" -Recurse -Filter "*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($u) { Start-Process $u.FullName }
nvidia-smi --query-gpu=temperature.gpu,memory.used --format=csv,noheader
Write-Host "Load Huihui Qwen3.5-2B abliterated in Unsloth if VRAM < 3GB. Then ready."
Read-Host "Press Enter"
