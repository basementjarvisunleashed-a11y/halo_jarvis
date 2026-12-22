# 07-Uninstall.ps1 - remove the Halo Jarvis gateway from the Acer.
# Default (safe): stop + delete the scheduled task, remove the Tailscale
# Serve entry, remove the firewall rule. Files, config, secrets, logs, and
# backups are KEPT so a reinstall is instant.
# -RemoveFiles also deletes the install tree. -RemoveSecrets (with
# -RemoveFiles) is implied by deleting the tree; there is no separate
# secret shredding beyond file deletion. Run elevated. Supports -WhatIf.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\07-Uninstall.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\07-Uninstall.ps1 -RemoveFiles

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis',
    [int]$ServePort = 8443,
    [switch]$RemoveFiles
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$paths = Get-HaloPaths -InstallRoot $InstallRoot

if (-not (Test-IsAdmin)) { throw 'Run elevated (Run as administrator). Nothing was changed.' }

Write-Step 'Halo Jarvis gateway uninstall'
Write-Host ("  Task:     {0} (stop + delete)" -f $defaults.TaskName)
Write-Host ("  Serve:    https:{0} (disable)" -f $ServePort)
Write-Host ("  Firewall: {0} (delete if present)" -f $defaults.FirewallRuleName)
if ($RemoveFiles) {
    Write-Host ("  Files:    DELETE {0} (gateway, config, DPAPI secrets, logs, backups)" -f $InstallRoot)
} else {
    Write-Host ("  Files:    keep {0} (reinstall stays instant; add -RemoveFiles to delete)" -f $InstallRoot)
}
Write-Host ''

if (-not $PSCmdlet.ShouldProcess($InstallRoot, 'Uninstall Halo Jarvis gateway')) {
    Write-Result 'INFO' 'WhatIf: no changes made.'
    return
}

# --- Scheduled task ---
$task = Get-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
if ($task) {
    Stop-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $defaults.TaskName -Confirm:$false
    Write-Result 'PASS' ("Removed scheduled task {0}." -f $defaults.TaskName)
} else {
    Write-Result 'INFO' ("Scheduled task {0} not present." -f $defaults.TaskName)
}

# --- Tailscale Serve entry (never Funnel; this only disables Serve) ---
$tailscale = Get-TailscaleExe
if ($tailscale) {
    & $tailscale serve ("--https={0}" -f $ServePort) off 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Result 'PASS' ("Disabled Tailscale Serve on HTTPS {0}." -f $ServePort)
    } else {
        Write-Result 'WARN' ("Could not disable Serve on {0} (maybe already off). Check: tailscale serve status" -f $ServePort)
    }
} else {
    Write-Result 'WARN' 'tailscale.exe not found; if Serve was configured, remove it manually: tailscale serve status'
}

# --- Firewall rule ---
$rule = Get-NetFirewallRule -DisplayName $defaults.FirewallRuleName -ErrorAction SilentlyContinue
if ($rule) {
    $rule | Remove-NetFirewallRule
    Write-Result 'PASS' ("Removed firewall rule {0}." -f $defaults.FirewallRuleName)
} else {
    Write-Result 'INFO' ("Firewall rule {0} not present." -f $defaults.FirewallRuleName)
}

# --- Files ---
if ($RemoveFiles) {
    if (Test-Path -LiteralPath $InstallRoot) {
        # Safety: refuse to delete anything that does not look like our tree.
        $looksOurs = (Test-Path -LiteralPath $paths.ConfigFile) -or
                     (Test-Path -LiteralPath $paths.GatewayDir) -or
                     (Test-Path -LiteralPath $paths.Wrapper)
        if (-not $looksOurs) {
            throw "Refusing to delete $InstallRoot : it does not contain HaloJarvis config/gateway/wrapper. Delete manually if intended."
        }
        Remove-Item -LiteralPath $InstallRoot -Recurse -Force
        Write-Result 'PASS' ("Deleted {0}." -f $InstallRoot)
    } else {
        Write-Result 'INFO' ("Install root {0} already gone." -f $InstallRoot)
    }
}

Write-Host ''
Write-Result 'PASS' 'Uninstall complete. Unsloth and Tailscale themselves were not touched.'
if (-not $RemoveFiles) {
    Write-Host ("Kept files under {0}. Reinstall: .\01-Install-Gateway.ps1 -SourcePath <gateway> -StartNow" -f $InstallRoot)
}
