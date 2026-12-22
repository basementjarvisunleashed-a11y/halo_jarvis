# 01-Install-Gateway.ps1 - CONSEQUENTIAL install step for the Halo Jarvis gateway.
# What it does, in order:
#   1. Copies the gateway source to <InstallRoot>\gateway
#   2. Copies Run-Gateway.ps1 and lib\HaloCommon.psm1 to <InstallRoot>
#   3. Writes non-secret config to <InstallRoot>\config\config.json
#   4. Stores the Unsloth API key and gateway token DPAPI-encrypted
#      (current Windows user only) in <InstallRoot>\config\secrets.dpapi.json
#   5. Restricts ACLs on the install tree to this user + SYSTEM
#   6. Creates/updates the HaloJarvisGateway scheduled task (at logon,
#      restart on failure) running as this user
#   7. Optionally starts it now and waits for GET /health
# It does NOT touch Tailscale, the firewall, or Unsloth. Those are separate,
# explicit steps (02 and 03). Idempotent: re-running preserves existing
# secrets unless -ResetSecrets is given. Supports -WhatIf.
#
# Secrets come from environment variables UNSLOTH_API_KEY and
# HALO_BRIDGE_TOKEN if set, otherwise from secure prompts. They are never
# echoed or written in plain text. Run elevated (ProgramData + ACLs).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\01-Install-Gateway.ps1 -SourcePath C:\path\to\acer-gateway -StartNow

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $true)][string]$SourcePath,
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis',
    [int]$GatewayPort = 8765,
    [string]$UnslothBaseUrl = 'http://127.0.0.1:8888/v1',
    [string]$UnslothModel = '',
    [switch]$ResetSecrets,
    [switch]$StartNow
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$paths = Get-HaloPaths -InstallRoot $InstallRoot
$currentUser = [Security.Principal.WindowsIdentity]::GetCurrent().Name

Write-Step 'Halo Jarvis gateway install (consequential)'
Write-Host ("  Source:      {0}" -f $SourcePath)
Write-Host ("  InstallRoot: {0}" -f $InstallRoot)
Write-Host ("  Bind:        127.0.0.1:{0} (localhost only; Tailscale Serve exposes it to the tailnet)" -f $GatewayPort)
Write-Host ("  Unsloth:     {0}" -f $UnslothBaseUrl)
Write-Host ("  Task user:   {0} (DPAPI secrets are bound to this user)" -f $currentUser)
Write-Host ''

if (-not (Test-IsAdmin)) {
    throw 'Run this script from an elevated PowerShell (Run as administrator). Nothing was changed.'
}
if (-not (Test-Path -LiteralPath $SourcePath)) {
    throw "Gateway source not found: $SourcePath. Nothing was changed."
}
$entryPoint = Get-GatewayEntryPoint -GatewayDir $SourcePath
if (-not $entryPoint) {
    throw "No gateway entry point (run_gateway.py/gateway.py/main.py/app.py/server.py/__main__.py) in $SourcePath. Nothing was changed."
}
$python = Get-PythonExe
if (-not $python) {
    throw 'No usable Python found. Install Python 3.10+ first (see 00-Preflight.ps1). Nothing was changed.'
}
Write-Result 'PASS' ("Python: {0} [{1}]; entry point: {2}" -f $python.Exe, $python.Version, $entryPoint)

# --- Secrets: collect before changing anything, so a bad prompt aborts clean.
$existingSecrets = $null
if ((Test-Path -LiteralPath $paths.SecretsFile) -and -not $ResetSecrets) {
    $existingSecrets = Get-Content -LiteralPath $paths.SecretsFile -Raw | ConvertFrom-Json
    Write-Result 'INFO' 'Existing DPAPI secrets found; preserving them (use -ResetSecrets to replace).'
}
$unslothKeySecure = $null
$gatewayTokenSecure = $null
if (-not $existingSecrets) {
    $unslothKeySecure = Read-SecretValue -EnvName 'UNSLOTH_API_KEY' `
        -Prompt 'Paste the Unsloth API key (Unsloth Studio > Settings > API; input hidden)' -AllowEmpty
    $gatewayTokenSecure = Read-SecretValue -EnvName 'HALO_BRIDGE_TOKEN' `
        -Prompt 'Choose the gateway token the phone will present (long random string; input hidden)'
    $pairingCodeSecure = Read-SecretValue -EnvName 'HALO_PAIRING_CODE' `
        -Prompt 'One-time phone pairing code (8 digits; input hidden)' -AllowEmpty
}

if (-not $PSCmdlet.ShouldProcess($InstallRoot, 'Install Halo Jarvis gateway')) {
    Write-Result 'INFO' 'WhatIf: no changes made.'
    return
}

# --- Directories ---
foreach ($dir in @($paths.Root, $paths.GatewayDir, $paths.ConfigDir, $paths.LogDir, $paths.BackupDir, (Join-Path $paths.Root 'lib'))) {
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

# --- Copy gateway, wrapper, helpers ---
Write-Step 'Copying gateway source'
Copy-GatewaySource -SourcePath $SourcePath -DestinationPath $paths.GatewayDir
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Run-Gateway.ps1') -Destination $paths.Wrapper -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') `
    -Destination (Join-Path $paths.Root 'lib\HaloCommon.psm1') -Force

# --- Config (non-secret) ---
$config = [ordered]@{
    host           = '127.0.0.1'
    port           = $GatewayPort
    unslothBaseUrl = $UnslothBaseUrl
    unslothModel   = $UnslothModel
    pythonExe      = $python.Exe
    pythonArgs     = @($python.Args)
    entryPoint     = $entryPoint
    installedUtc   = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
}
$config | ConvertTo-Json | Set-Content -LiteralPath $paths.ConfigFile -Encoding ASCII
Write-Result 'PASS' ("Wrote config: {0}" -f $paths.ConfigFile)

# --- Secrets (DPAPI, this user only) ---
if (-not $existingSecrets) {
    $secrets = [ordered]@{
        unslothApiKey = ConvertTo-DpapiString -Secure $unslothKeySecure
        gatewayToken  = ConvertTo-DpapiString -Secure $gatewayTokenSecure
        pairingCode   = ConvertTo-DpapiString -Secure $pairingCodeSecure
        createdUtc    = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        owner         = $currentUser
    }
    $secrets | ConvertTo-Json | Set-Content -LiteralPath $paths.SecretsFile -Encoding ASCII
    Write-Result 'PASS' 'Stored secrets DPAPI-encrypted (decryptable only by this Windows user on this machine).'
}

# --- ACLs: this user + SYSTEM only ---
Write-Step 'Restricting ACLs (this user + SYSTEM)'
Set-RestrictedAcl -Path $paths.Root -UserName $currentUser -IsDirectory
Set-RestrictedAcl -Path $paths.SecretsFile -UserName $currentUser
Set-RestrictedAcl -Path $paths.ConfigFile -UserName $currentUser

# --- Scheduled task: at logon, restart on failure, single instance ---
Write-Step ("Registering scheduled task {0}" -f $defaults.TaskName)
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument ("-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"{0}`" -InstallRoot `"{1}`"" -f $paths.Wrapper, $InstallRoot)
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $currentUser
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -MultipleInstances IgnoreNew `
    -StartWhenAvailable
$principal = New-ScheduledTaskPrincipal -UserId $currentUser -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $defaults.TaskName -Action $action -Trigger $trigger `
    -Settings $settings -Principal $principal -Force | Out-Null
Write-Result 'PASS' ("Task {0} registered (at logon as {1}, restart on failure every 1 minute)." -f $defaults.TaskName, $currentUser)

if ($StartNow) {
    Write-Step 'Starting gateway now'
    Start-ScheduledTask -TaskName $defaults.TaskName
    if (Wait-GatewayHealthy -Port $GatewayPort -TimeoutSec 30) {
        Write-Result 'PASS' ("Gateway healthy: http://127.0.0.1:{0}/health" -f $GatewayPort)
    } else {
        Write-Result 'FAIL' 'Gateway did not become healthy in 30s. Check logs (04-HealthCheck.ps1 shows the tail).'
        exit 1
    }
}

Write-Host ''
Write-Result 'PASS' 'Install complete.'
Write-Host 'Next steps, in order:'
Write-Host '  1. .\02-Configure-TailscaleServe.ps1   (tailnet-only HTTPS exposure; never Funnel)'
Write-Host '  2. .\03-Configure-Firewall.ps1         (optional defense-in-depth, tailnet-scoped)'
Write-Host '  3. .\04-HealthCheck.ps1                (verify end to end)'
Write-Host ("Logs: {0}" -f $paths.LogDir)
