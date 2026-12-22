# 06-Rollback.ps1 - restore a previous gateway backup made by
# 05-Update-Gateway.ps1. Without -BackupPath, restores the newest backup.
# Secrets, Tailscale Serve, and the firewall rule are untouched.
# Run elevated. Supports -WhatIf. -List only lists backups (read-only).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\06-Rollback.ps1 -List
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\06-Rollback.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\06-Rollback.ps1 -BackupPath C:\ProgramData\HaloJarvis\backups\20261222-160000

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis',
    [string]$BackupPath = '',
    [int]$GatewayPort = 8765,
    [switch]$List
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$paths = Get-HaloPaths -InstallRoot $InstallRoot

$backups = @()
if (Test-Path -LiteralPath $paths.BackupDir) {
    $backups = @(Get-ChildItem -LiteralPath $paths.BackupDir -Directory |
        Sort-Object Name -Descending)
}

if ($List) {
    if ($backups.Count -eq 0) {
        Write-Result 'INFO' ("No backups under {0}." -f $paths.BackupDir)
    } else {
        Write-Step 'Available backups (newest first)'
        foreach ($backup in $backups) { Write-Host ("  {0}" -f $backup.FullName) }
    }
    return
}

if (-not (Test-IsAdmin)) { throw 'Run elevated (Run as administrator). Nothing was changed.' }

if (-not $BackupPath) {
    if ($backups.Count -eq 0) { throw "No backups under $($paths.BackupDir). Nothing to roll back to." }
    $BackupPath = $backups[0].FullName
}
if (-not (Test-Path -LiteralPath (Join-Path $BackupPath 'gateway'))) {
    throw "Backup has no gateway folder: $BackupPath. Nothing was changed."
}
if (-not (Test-Path -LiteralPath (Join-Path $BackupPath 'config.json'))) {
    throw "Backup has no config.json: $BackupPath. Nothing was changed."
}

Write-Step 'Halo Jarvis gateway rollback'
Write-Host ("  Restore: {0}" -f $BackupPath)
Write-Host '  Secrets, Tailscale Serve, firewall: untouched.'
Write-Host ''

if (-not $PSCmdlet.ShouldProcess($InstallRoot, 'Roll back Halo Jarvis gateway')) {
    Write-Result 'INFO' 'WhatIf: no changes made.'
    return
}

Stop-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
if (Test-Path -LiteralPath $paths.GatewayDir) {
    Remove-Item -LiteralPath $paths.GatewayDir -Recurse -Force
}
Copy-Item -LiteralPath (Join-Path $BackupPath 'gateway') -Destination $paths.GatewayDir -Recurse -Force
Copy-Item -LiteralPath (Join-Path $BackupPath 'config.json') -Destination $paths.ConfigFile -Force
if (Test-Path -LiteralPath (Join-Path $BackupPath 'Run-Gateway.ps1')) {
    Copy-Item -LiteralPath (Join-Path $BackupPath 'Run-Gateway.ps1') -Destination $paths.Wrapper -Force
}
Write-Result 'PASS' 'Files restored.'

Start-ScheduledTask -TaskName $defaults.TaskName
if (Wait-GatewayHealthy -Port $GatewayPort -TimeoutSec 30) {
    Write-Result 'PASS' ("Rollback complete; gateway healthy on 127.0.0.1:{0}." -f $GatewayPort)
} else {
    Write-Result 'FAIL' 'Gateway restored but not healthy in 30s. Check logs (04-HealthCheck.ps1) and Unsloth.'
    exit 1
}
