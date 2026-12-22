# 05-Update-Gateway.ps1 - update the installed gateway from a new source copy.
# Sequence: back up current gateway+config -> stop task -> copy new source ->
# refresh wrapper/helpers -> start task -> wait for /health -> on failure,
# automatically roll back to the backup and restart. Secrets are untouched.
# Run elevated. Supports -WhatIf.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\05-Update-Gateway.ps1 -SourcePath C:\path\to\acer-gateway

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $true)][string]$SourcePath,
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis',
    [int]$GatewayPort = 8765
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$paths = Get-HaloPaths -InstallRoot $InstallRoot
$currentUser = [Security.Principal.WindowsIdentity]::GetCurrent().Name

if (-not (Test-IsAdmin)) { throw 'Run elevated (Run as administrator). Nothing was changed.' }
if (-not (Test-Path -LiteralPath $SourcePath)) { throw "Gateway source not found: $SourcePath. Nothing was changed." }
if (-not (Test-Path -LiteralPath $paths.ConfigFile)) {
    throw "No existing install at $InstallRoot. Run 01-Install-Gateway.ps1 first."
}
$entryPoint = Get-GatewayEntryPoint -GatewayDir $SourcePath
if (-not $entryPoint) { throw "No gateway entry point in $SourcePath. Nothing was changed." }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupPath = Join-Path $paths.BackupDir $stamp

Write-Step 'Halo Jarvis gateway update'
Write-Host ("  Source:  {0}" -f $SourcePath)
Write-Host ("  Backup:  {0}" -f $backupPath)
Write-Host '  Secrets: untouched. Tailscale Serve and firewall: untouched.'
Write-Host ''

if (-not $PSCmdlet.ShouldProcess($InstallRoot, 'Update Halo Jarvis gateway')) {
    Write-Result 'INFO' 'WhatIf: no changes made.'
    return
}

# --- Backup current gateway + config + wrapper ---
New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
Copy-Item -LiteralPath $paths.GatewayDir -Destination (Join-Path $backupPath 'gateway') -Recurse -Force
Copy-Item -LiteralPath $paths.ConfigFile -Destination (Join-Path $backupPath 'config.json') -Force
if (Test-Path -LiteralPath $paths.Wrapper) {
    Copy-Item -LiteralPath $paths.Wrapper -Destination (Join-Path $backupPath 'Run-Gateway.ps1') -Force
}
Write-Result 'PASS' ("Backed up current install to {0}" -f $backupPath)

function Restore-Backup {
    Write-Step 'Rolling back to backup'
    Stop-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (Test-Path -LiteralPath $paths.GatewayDir) {
        Remove-Item -LiteralPath $paths.GatewayDir -Recurse -Force
    }
    Copy-Item -LiteralPath (Join-Path $backupPath 'gateway') -Destination $paths.GatewayDir -Recurse -Force
    Copy-Item -LiteralPath (Join-Path $backupPath 'config.json') -Destination $paths.ConfigFile -Force
    if (Test-Path -LiteralPath (Join-Path $backupPath 'Run-Gateway.ps1')) {
        Copy-Item -LiteralPath (Join-Path $backupPath 'Run-Gateway.ps1') -Destination $paths.Wrapper -Force
    }
    Start-ScheduledTask -TaskName $defaults.TaskName
    if (Wait-GatewayHealthy -Port $GatewayPort -TimeoutSec 30) {
        Write-Result 'PASS' 'Rollback complete; previous gateway is healthy.'
    } else {
        Write-Result 'FAIL' 'Rollback restored files but gateway is still unhealthy. Check logs and Unsloth.'
    }
}

try {
    Write-Step 'Stopping gateway task'
    Stop-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2

    Write-Step 'Copying new gateway source'
    if (Test-Path -LiteralPath $paths.GatewayDir) {
        Remove-Item -LiteralPath $paths.GatewayDir -Recurse -Force
    }
    Copy-GatewaySource -SourcePath $SourcePath -DestinationPath $paths.GatewayDir
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Run-Gateway.ps1') -Destination $paths.Wrapper -Force
    if (-not (Test-Path -LiteralPath (Join-Path $paths.Root 'lib'))) {
        New-Item -ItemType Directory -Path (Join-Path $paths.Root 'lib') -Force | Out-Null
    }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') `
        -Destination (Join-Path $paths.Root 'lib\HaloCommon.psm1') -Force

    # Refresh entry point in config if the new source renamed it.
    $config = Read-HaloConfig -ConfigFile $paths.ConfigFile
    if ($config.entryPoint -ne $entryPoint) {
        $config.entryPoint = $entryPoint
        $config | ConvertTo-Json | Set-Content -LiteralPath $paths.ConfigFile -Encoding ASCII
        Write-Result 'INFO' ("Updated config entry point to {0}." -f $entryPoint)
    }
    Set-RestrictedAcl -Path $paths.Root -UserName $currentUser -IsDirectory

    Write-Step 'Starting gateway task'
    Start-ScheduledTask -TaskName $defaults.TaskName
    if (Wait-GatewayHealthy -Port $GatewayPort -TimeoutSec 30) {
        Write-Result 'PASS' ("Update complete; gateway healthy on 127.0.0.1:{0}." -f $GatewayPort)
        Write-Host ("Backup kept at {0} (rollback: .\06-Rollback.ps1 -BackupPath `"{0}`")" -f $backupPath)
    } else {
        Write-Result 'FAIL' 'New gateway did not become healthy in 30s.'
        Restore-Backup
        exit 1
    }
} catch {
    Write-Result 'FAIL' ("Update error: {0}" -f $_.Exception.Message)
    Restore-Backup
    exit 1
}
