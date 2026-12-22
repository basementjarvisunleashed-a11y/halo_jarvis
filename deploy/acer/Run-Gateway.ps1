# Run-Gateway.ps1 - wrapper that the HaloJarvisGateway scheduled task runs.
# It is copied to the install root by 01-Install-Gateway.ps1 and expects:
#   <InstallRoot>\config\config.json          (non-secret settings)
#   <InstallRoot>\config\secrets.dpapi.json   (DPAPI-encrypted secrets, this user)
#   <InstallRoot>\gateway\<entry point>       (Python gateway)
#   <InstallRoot>\lib\HaloCommon.psm1         (helpers)
# Secrets are decrypted into this process environment only. They are never
# printed, logged, or written back in plain text.

[CmdletBinding()]
param(
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$libPath = Join-Path $InstallRoot 'lib\HaloCommon.psm1'
if (-not (Test-Path -LiteralPath $libPath)) {
    # Fall back to running from the deploy folder during development.
    $libPath = Join-Path $PSScriptRoot 'lib\HaloCommon.psm1'
}
Import-Module $libPath -Force
$paths = Get-HaloPaths -InstallRoot $InstallRoot

if (-not (Test-Path -LiteralPath $paths.LogDir)) {
    New-Item -ItemType Directory -Path $paths.LogDir -Force | Out-Null
}
$logFile = Join-Path $paths.LogDir ("gateway-{0}.log" -f (Get-Date -Format 'yyyyMMdd'))

function Write-Log {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath $logFile -Value $line -Encoding ASCII
}

# Keep 14 days of logs.
Get-ChildItem -LiteralPath $paths.LogDir -Filter 'gateway-*.log' -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-14) } |
    Remove-Item -Force -ErrorAction SilentlyContinue

$config = Read-HaloConfig -ConfigFile $paths.ConfigFile
if (-not $config) {
    Write-Log "FATAL: config not found at $($paths.ConfigFile). Run 01-Install-Gateway.ps1 first."
    exit 2
}
if (-not (Test-Path -LiteralPath $paths.SecretsFile)) {
    Write-Log "FATAL: secrets file not found at $($paths.SecretsFile). Re-run install."
    exit 2
}

$secrets = Get-Content -LiteralPath $paths.SecretsFile -Raw | ConvertFrom-Json

# Environment contract with the gateway service (services/acer-gateway).
# If the gateway renames a variable, change it here and in the runbook together.
$env:HALO_GATEWAY_HOST = [string]$config.host
$env:HALO_GATEWAY_PORT = [string]$config.port
$env:UNSLOTH_BASE_URL = [string]$config.unslothBaseUrl
if ($config.PSObject.Properties.Name -contains 'unslothModel' -and $config.unslothModel) {
    $env:UNSLOTH_MODEL = [string]$config.unslothModel
}
try {
    $env:UNSLOTH_API_KEY = ConvertFrom-DpapiString -Encrypted ([string]$secrets.unslothApiKey)
    $env:HALO_BRIDGE_TOKEN = ConvertFrom-DpapiString -Encrypted ([string]$secrets.gatewayToken)
    if ($secrets.PSObject.Properties.Name -contains 'pairingCode' -and $secrets.pairingCode) { $env:HALO_PAIRING_CODE = ConvertFrom-DpapiString -Encrypted $secrets.pairingCode }
} catch {
    Write-Log 'FATAL: could not decrypt secrets. DPAPI secrets only decrypt for the Windows user who ran install, on this machine. Re-run install as the task user.'
    exit 3
}

$pythonExe = [string]$config.pythonExe
$pythonArgs = @()
if ($config.PSObject.Properties.Name -contains 'pythonArgs' -and $config.pythonArgs) {
    $pythonArgs = @($config.pythonArgs)
}
if (-not (Test-Path -LiteralPath $pythonExe)) {
    $found = Get-PythonExe
    if (-not $found) {
        Write-Log 'FATAL: configured Python is missing and no Python was found on PATH.'
        exit 4
    }
    $pythonExe = $found.Exe
    $pythonArgs = @($found.Args)
    Write-Log "Configured Python missing; using discovered Python: $pythonExe"
}

$entryPath = Join-Path $paths.GatewayDir ([string]$config.entryPoint)
if (-not (Test-Path -LiteralPath $entryPath)) {
    Write-Log "FATAL: gateway entry point not found: $entryPath"
    exit 5
}

Write-Log ("Starting gateway: {0} {1} (bind {2}:{3}, unsloth {4})" -f $pythonExe, $entryPath, $config.host, $config.port, $config.unslothBaseUrl)
Set-Location $paths.GatewayDir

# Run in the foreground; the scheduled task restarts this wrapper on failure.
# Redirect to files (not a pipeline): piping Python stdout through
# ForEach-Object can terminate the gateway when the pipe closes.
$stdoutLog = Join-Path $paths.LogDir 'gateway-stdout.log'
$stderrLog = Join-Path $paths.LogDir 'gateway-stderr.log'
$proc = Start-Process $pythonExe -ArgumentList (@($pythonArgs) + @($entryPath)) `
    -WorkingDirectory $paths.GatewayDir -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput $stdoutLog -RedirectStandardError $stderrLog
$proc.WaitForExit()
$exitCode = $proc.ExitCode
Write-Log ("Gateway exited with code {0}." -f $exitCode)
exit $exitCode
