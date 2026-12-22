# 04-HealthCheck.ps1 - READ-ONLY end-to-end verification of the Halo bridge
# Acer side: scheduled task, gateway /health, gateway /v1/halo/status,
# Unsloth /v1/models, Tailscale state and Serve config, recent log tail.
# Optional -AskTest sends one real question through the gateway to the local
# model (needs the gateway token via HALO_BRIDGE_TOKEN env or secure prompt).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\04-HealthCheck.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\04-HealthCheck.ps1 -AskTest
# Exit code: 0 = healthy, 1 = something failed.

[CmdletBinding()]
param(
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis',
    [int]$GatewayPort = 8765,
    [int]$ServePort = 8443,
    [string]$UnslothBaseUrl = 'http://127.0.0.1:8888/v1',
    [switch]$AskTest,
    [string]$AskText = 'Reply with the single word: ready'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$paths = Get-HaloPaths -InstallRoot $InstallRoot
$failures = 0

function Report {
    param([string]$Level, [string]$Message)
    Write-Result $Level $Message
    if ($Level -eq 'FAIL') { $script:failures++ }
}

Write-Step 'Halo Jarvis Acer health check (read-only)'

# --- Scheduled task ---
$task = Get-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
if ($task) {
    $info = Get-ScheduledTaskInfo -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
    Report 'PASS' ("Task {0}: state {1}, last result {2}, last run {3}." -f $defaults.TaskName, $task.State, $info.LastTaskResult, $info.LastRunTime)
    if ($task.State -ne 'Running') {
        Report 'WARN' ("Task is not running. Start it: Start-ScheduledTask -TaskName {0}" -f $defaults.TaskName)
    }
} else {
    Report 'FAIL' ("Task {0} not found. Run 01-Install-Gateway.ps1." -f $defaults.TaskName)
}

# --- Gateway health (no auth expected) ---
$health = Invoke-HttpProbe -Uri ("http://127.0.0.1:{0}/health" -f $GatewayPort) -TimeoutSec 5
if ($health.Reachable -and $health.StatusCode -eq 200) {
    Report 'PASS' ("Gateway /health OK: {0}" -f $health.Body)
} else {
    Report 'FAIL' ("Gateway /health failed (reachable={0}, status={1}, error={2}). Check the log tail below." -f $health.Reachable, $health.StatusCode, $health.Error)
}

# --- Gateway status (token if available) ---
$headers = @{}
$tokenFromEnv = [Environment]::GetEnvironmentVariable('HALO_BRIDGE_TOKEN')
if ($tokenFromEnv) { $headers['Authorization'] = "Bearer $tokenFromEnv" }
$status = Invoke-HttpProbe -Uri ("http://127.0.0.1:{0}/v1/halo/status" -f $GatewayPort) -Headers $headers -TimeoutSec 10
if ($status.Reachable -and $status.StatusCode -eq 200) {
    Report 'PASS' ("Gateway /v1/halo/status OK: {0}" -f $status.Body)
} elseif ($status.StatusCode -in @(401, 403)) {
    Report 'WARN' 'Gateway /v1/halo/status wants the gateway token. Set HALO_BRIDGE_TOKEN in this shell to verify fully (value never printed).'
} else {
    Report 'FAIL' ("Gateway /v1/halo/status failed (reachable={0}, status={1}, error={2})." -f $status.Reachable, $status.StatusCode, $status.Error)
}

# --- Unsloth ---
$modelsUri = $UnslothBaseUrl.TrimEnd('/') + '/models'
$unsloth = Invoke-HttpProbe -Uri $modelsUri -TimeoutSec 5
if ($unsloth.Reachable -and $unsloth.StatusCode -in @(200, 401, 403)) {
    Report 'PASS' ("Unsloth API reachable at {0} (HTTP {1})." -f $modelsUri, $unsloth.StatusCode)
} else {
    Report 'FAIL' ("Unsloth API not reachable at {0}. Start Unsloth Studio and load the model. Error: {1}" -f $modelsUri, $unsloth.Error)
}

# --- Tailscale + Serve ---
$tailscale = Get-TailscaleExe
if (-not $tailscale) {
    Report 'FAIL' 'tailscale.exe not found.'
} else {
    $statusJson = & $tailscale status --json 2>$null
    if ($LASTEXITCODE -eq 0 -and $statusJson) {
        $ts = ($statusJson -join "`n") | ConvertFrom-Json
        if ($ts.BackendState -eq 'Running') {
            $dnsName = $null
            if ($ts.Self -and $ts.Self.DNSName) { $dnsName = $ts.Self.DNSName.TrimEnd('.') }
            Report 'PASS' ("Tailscale connected. Phone base URL: https://{0}:{1}" -f $dnsName, $ServePort)
        } else {
            Report 'FAIL' ("Tailscale backend state is {0}. Run: tailscale up" -f $ts.BackendState)
        }
    } else {
        Report 'FAIL' 'tailscale status failed.'
    }
    $serveText = (& $tailscale serve status 2>&1) -join "`n"
    if ($serveText -match 'Funnel') {
        Report 'FAIL' 'Funnel detected in serve status. That is PUBLIC exposure. Remove it now: tailscale funnel reset'
    } elseif ($serveText -match (":{0}\b" -f $ServePort)) {
        Report 'PASS' ("Tailscale Serve is exposing HTTPS {0} to the tailnet." -f $ServePort)
    } else {
        Report 'WARN' ("No Serve entry on port {0}. Run 02-Configure-TailscaleServe.ps1." -f $ServePort)
    }
}

# --- Optional full ask round-trip: gateway -> Unsloth -> answer ---
if ($AskTest) {
    Write-Step 'Ask test (gateway -> Unsloth local model -> answer)'
    $tokenSecure = Read-SecretValue -EnvName 'HALO_BRIDGE_TOKEN' -Prompt 'Gateway token (input hidden)'
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($tokenSecure)
    try { $tokenPlain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    $body = @{ prompt = $AskText; mode = 'text'; session_id = 'healthcheck' } | ConvertTo-Json -Compress
    $ask = Invoke-HttpProbe -Uri ("http://127.0.0.1:{0}/v1/halo/ask" -f $GatewayPort) -Method 'POST' `
        -Headers @{ Authorization = "Bearer $tokenPlain" } -Body $body -TimeoutSec 180
    $tokenPlain = $null
    if ($ask.Reachable -and $ask.StatusCode -eq 200) {
        Report 'PASS' ("Ask round-trip OK. Response: {0}" -f $ask.Body)
    } else {
        Report 'FAIL' ("Ask round-trip failed (reachable={0}, status={1}, error={2}). 401=token, 502/503=Unsloth/model, timeout=model busy or still loading." -f $ask.Reachable, $ask.StatusCode, $ask.Error)
    }
}

# --- Log tail ---
$todayLog = Join-Path $paths.LogDir ("gateway-{0}.log" -f (Get-Date -Format 'yyyyMMdd'))
if (Test-Path -LiteralPath $todayLog) {
    Write-Host ''
    Write-Step ("Last 15 log lines ({0})" -f $todayLog)
    Get-Content -LiteralPath $todayLog -Tail 15 | ForEach-Object { Write-Host ("  " + $_) }
} else {
    Report 'WARN' ("No log file for today at {0}. Has the gateway run yet?" -f $todayLog)
}

Write-Host ''
if ($failures -gt 0) {
    Write-Result 'FAIL' ("Health check finished with {0} failure(s)." -f $failures)
    exit 1
}
Write-Result 'PASS' 'All Acer-side checks passed. Final proof is from the phone over Tailscale.'
exit 0
