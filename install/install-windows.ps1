# Halo Jarvis turnkey gateway installer for Windows.
# Idempotent: re-running preserves your bridge token, refreshes the one-time
# pairing code, and restarts only the gateway process this script manages.
# For a hardened always-on service (DPAPI secrets, scheduled task), use
# deploy\acer\ instead. This script is the day-one path.
[CmdletBinding()]
param(
    [switch]$Mock,
    [switch]$NoStart,
    [switch]$NoServe,
    [switch]$RotateToken,
    [switch]$CheckOnly,
    [int]$Port = 8765,
    [string]$UnslothUrl = "http://127.0.0.1:8888/v1"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
$GatewayDir = Join-Path $RepoRoot "services\acer-gateway"
$StateDir = Join-Path $env:USERPROFILE ".halo-jarvis"
$EnvFile = Join-Path $StateDir "gateway.env"
$PidFile = Join-Path $StateDir "gateway.pid"
$LogFile = Join-Path $StateDir "gateway.log"

function Say([string]$Message) { Write-Host $Message }
function Warn([string]$Message) { Write-Warning $Message }

if (-not (Test-Path (Join-Path $GatewayDir "run_gateway.py"))) {
    throw "Gateway not found at $GatewayDir. Run this from a cloned halo_jarvis repo."
}

# --- Python 3.10+ (reject the Microsoft Store stub) ---
$PythonExe = $null
$PythonArgs = @()
$py = Get-Command "py.exe" -ErrorAction SilentlyContinue
if ($py) {
    try {
        $v = & $py.Source -3 --version 2>&1
        if ($LASTEXITCODE -eq 0) { $PythonExe = $py.Source; $PythonArgs = @("-3") }
    } catch { }
}
if (-not $PythonExe) {
    $python = Get-Command "python.exe" -ErrorAction SilentlyContinue
    if ($python -and $python.Source -notmatch "WindowsApps") {
        try {
            $v = & $python.Source --version 2>&1
            if ($LASTEXITCODE -eq 0 -and "$v" -notmatch "Microsoft Store") {
                $PythonExe = $python.Source; $PythonArgs = @()
            }
        } catch { }
    }
}
if (-not $PythonExe) {
    # Unsloth Desktop bundles a real CPython; use it if present.
    $bundled = Get-ChildItem "E:\unsloth\studio\Unsloth\studio\python" -Filter "python.exe" -Recurse -Depth 2 -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1
    if ($bundled) { $PythonExe = $bundled.FullName; $PythonArgs = @() }
}
if (-not $PythonExe) {
    throw "Python 3.10+ not found. Install it from https://www.python.org/downloads/ (tick 'Add python.exe to PATH') and re-run."
}
$versionCheck = & $PythonExe @PythonArgs -c "import sys; print('.'.join(map(str, sys.version_info[:3]))); raise SystemExit(0 if sys.version_info >= (3, 10) else 1)"
if ($LASTEXITCODE -ne 0) { throw "Python 3.10+ required; found $versionCheck at $PythonExe." }
Say "Python: $PythonExe ($versionCheck)"

$TailscaleExe = $null
$ts = Get-Command "tailscale.exe" -ErrorAction SilentlyContinue
if ($ts) { $TailscaleExe = $ts.Source }
elseif (Test-Path "C:\Program Files\Tailscale\tailscale.exe") { $TailscaleExe = "C:\Program Files\Tailscale\tailscale.exe" }
if ($TailscaleExe) { Say "Tailscale: $TailscaleExe" }
else { Warn "Tailscale not found. Install it from https://tailscale.com/download and sign in on this PC and your phone. The gateway still runs on loopback." }

if (-not $Mock) {
    try {
        Invoke-WebRequest -Uri ($UnslothUrl.TrimEnd("/") + "/models") -UseBasicParsing -TimeoutSec 3 | Out-Null
        Say "Unsloth: reachable at $UnslothUrl"
    } catch {
        if ($_.Exception.Response) {
            Say "Unsloth: reachable at $UnslothUrl (key may be required)"
        } else {
            Warn "Unsloth not reachable at $UnslothUrl. Start Unsloth, load a model, create an API key (Settings -> API), or re-run with -Mock to prove wiring first."
        }
    }
}

if ($CheckOnly) { Say "Prerequisite check complete."; return }

New-Item -ItemType Directory -Path $StateDir -Force | Out-Null
if (-not (Test-Path $EnvFile)) { New-Item -ItemType File -Path $EnvFile | Out-Null }
# Restrict the state folder to the current user.
& icacls.exe $StateDir /inheritance:r /grant:r ("{0}:(OI)(CI)F" -f $env:USERNAME) | Out-Null

function Get-EnvValue([string]$Key) {
    foreach ($line in Get-Content $EnvFile) {
        if ($line -match ("^" + [regex]::Escape($Key) + "=(.*)$")) { return $Matches[1] }
    }
    return ""
}
function Set-EnvValue([string]$Key, [string]$Value) {
    $lines = @(Get-Content $EnvFile | Where-Object { $_ -notmatch ("^" + [regex]::Escape($Key) + "=") })
    $lines += ("{0}={1}" -f $Key, $Value)
    Set-Content -LiteralPath $EnvFile -Value $lines -Encoding ASCII
}

$BridgeToken = Get-EnvValue "HALO_BRIDGE_TOKEN"
if (-not $BridgeToken -or $RotateToken) {
    $BridgeToken = & $PythonExe @PythonArgs -c "import secrets; print(secrets.token_urlsafe(32))"
    Set-EnvValue "HALO_BRIDGE_TOKEN" $BridgeToken.Trim()
    Say "Bridge token: generated and stored in $EnvFile (never printed)."
} else {
    Say "Bridge token: preserved from $EnvFile."
}

$PairingCode = & $PythonExe @PythonArgs -c "import secrets; print(f'{secrets.randbelow(100000000):08d}')"
$PairingCode = $PairingCode.Trim()
Set-EnvValue "HALO_PAIRING_CODE" $PairingCode

$UnslothKey = $env:UNSLOTH_API_KEY
if (-not $UnslothKey) { $UnslothKey = Get-EnvValue "UNSLOTH_API_KEY" }
if (-not $Mock -and -not $UnslothKey) {
    $secure = Read-Host "Unsloth API key (Settings -> API; hidden, Enter to skip)" -AsSecureString
    if ($secure.Length -gt 0) {
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try { $UnslothKey = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    }
}
Set-EnvValue "UNSLOTH_API_KEY" "$UnslothKey"
Set-EnvValue "UNSLOTH_BASE_URL" $UnslothUrl
Set-EnvValue "HALO_GATEWAY_HOST" "127.0.0.1"
Set-EnvValue "HALO_GATEWAY_PORT" "$Port"
Set-EnvValue "HALO_MOCK_MODEL" $(if ($Mock) { "1" } else { "0" })

if ($NoStart) {
    Say "Configured. Pairing code (valid for the next gateway start): $PairingCode"
    return
}

if (Test-Path $PidFile) {
    $oldPid = Get-Content $PidFile -ErrorAction SilentlyContinue
    if ($oldPid) { Stop-Process -Id ([int]$oldPid) -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 1 }
    Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
}

foreach ($line in Get-Content $EnvFile) {
    if ($line -match "^([^=]+)=(.*)$") { Set-Item ("Env:" + $Matches[1]) $Matches[2] }
}
Say "Starting gateway on 127.0.0.1:$Port (log: $LogFile) ..."
$proc = Start-Process $PythonExe -ArgumentList (@($PythonArgs) + @("run_gateway.py")) `
    -WorkingDirectory $GatewayDir -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput $LogFile -RedirectStandardError ($LogFile + ".err")
Set-Content -LiteralPath $PidFile -Value $proc.Id -Encoding ASCII

$healthy = $false
foreach ($i in 1..10) {
    try {
        Invoke-WebRequest -Uri "http://127.0.0.1:$Port/health" -UseBasicParsing -TimeoutSec 2 | Out-Null
        $healthy = $true; break
    } catch { Start-Sleep -Seconds 1 }
}
if (-not $healthy) { throw "Gateway did not become healthy. Check $LogFile and $LogFile.err" }
Say "Gateway healthy: http://127.0.0.1:$Port/health"

$GatewayUrl = "http://127.0.0.1:$Port"
if (-not $NoServe -and $TailscaleExe) {
    Say "Configuring Tailscale Serve (tailnet only, never Funnel) ..."
    & $TailscaleExe serve --bg --https=8443 "http://127.0.0.1:$Port" | Out-Null
    if ($LASTEXITCODE -eq 0) {
        try {
            $status = & $TailscaleExe status --json | ConvertFrom-Json
            $dns = $status.Self.DNSName.TrimEnd(".")
            if ($dns) { $GatewayUrl = "https://${dns}:8443" }
        } catch { }
        Say "Tailscale Serve: $GatewayUrl"
    } else {
        Warn "Tailscale Serve setup failed (signed in? run: tailscale up). Then run:"
        Warn "  tailscale serve --bg --https=8443 http://127.0.0.1:$Port"
    }
}

Write-Host ""
Write-Host "Jarvis gateway is ready."
Write-Host ""
Write-Host "  Gateway URL (enter in phone app): $GatewayUrl"
Write-Host "  Pairing code (one-time):          $PairingCode"
Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. Install Tailscale on your phone, sign in to the same tailnet."
Write-Host "  2. Build/install the phone bridge: see apps\phone_bridge\README.md"
Write-Host "     (iPhone needs Apple signing/TestFlight; Android can sideload.)"
Write-Host "  3. In the app Settings, enter the gateway URL, tap Pair, enter the code."
Write-Host "  4. Pair your Halo glasses in the app, then ask by voice, text, or"
Write-Host "     long-click the Halo button for a photo ask."
Write-Host "  5. No Unsloth key yet? Create one in Unsloth Settings -> API, then"
Write-Host "     re-run this installer. Mock mode (-Mock) proves wiring meanwhile."
Write-Host ""
Write-Host "Re-running this installer is safe: token preserved, fresh pairing code."
Write-Host "For an always-on hardened service, use deploy\acer\ instead."
