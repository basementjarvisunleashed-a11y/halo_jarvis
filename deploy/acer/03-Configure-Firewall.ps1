# 03-Configure-Firewall.ps1 - defense-in-depth firewall rule for the gateway.
#
# Primary design: the gateway binds 127.0.0.1 only and Tailscale Serve is the
# sole entry point, so no inbound firewall opening is required at all.
# This optional rule exists for the alternate direct-bind mode and as a
# guardrail: IF the gateway bind is ever changed from localhost, inbound
# TCP on the gateway port is allowed ONLY from the tailnet CGNAT range
# 100.64.0.0/10. It never allows LAN or public sources. Idempotent.
# Run elevated. -Remove deletes the rule.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\03-Configure-Firewall.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\03-Configure-Firewall.ps1 -Remove

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [int]$GatewayPort = 8765,
    [switch]$Remove
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$ruleName = $defaults.FirewallRuleName
$tailnetCidr = $defaults.TailnetCidr

if (-not (Test-IsAdmin)) {
    throw 'Run this script from an elevated PowerShell (Run as administrator). Nothing was changed.'
}

$existing = Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue

if ($Remove) {
    if (-not $existing) {
        Write-Result 'INFO' ("Firewall rule {0} does not exist; nothing to remove." -f $ruleName)
        return
    }
    if ($PSCmdlet.ShouldProcess($ruleName, 'Remove firewall rule')) {
        $existing | Remove-NetFirewallRule
        Write-Result 'PASS' ("Removed firewall rule {0}." -f $ruleName)
    }
    return
}

Write-Step 'Configuring tailnet-scoped firewall rule (defense in depth)'
Write-Host ("  Rule:    {0}" -f $ruleName)
Write-Host ("  Allow:   inbound TCP {0} from {1} only (tailnet range)" -f $GatewayPort, $tailnetCidr)
Write-Host '  Note:    gateway binds 127.0.0.1; this rule opens nothing by itself.'
Write-Host '           It only matters if the bind is ever changed, and then it'
Write-Host '           still refuses LAN and public sources.'
Write-Host ''

if ($existing) {
    # Verify the existing rule still matches the intended scope; fix if drifted.
    $portFilter = $existing | Get-NetFirewallPortFilter
    $addressFilter = $existing | Get-NetFirewallAddressFilter
    $portOk = ($portFilter.LocalPort -contains "$GatewayPort")
    $addrOk = ($addressFilter.RemoteAddress -contains $tailnetCidr)
    if ($portOk -and $addrOk -and $existing.Enabled -eq 'True') {
        Write-Result 'PASS' 'Rule already exists with the correct scope; no change needed.'
        return
    }
    Write-Result 'WARN' 'Existing rule has drifted from the intended scope; recreating it.'
    if ($PSCmdlet.ShouldProcess($ruleName, 'Remove drifted firewall rule')) {
        $existing | Remove-NetFirewallRule
    } else {
        return
    }
}

if ($PSCmdlet.ShouldProcess($ruleName, 'Create firewall rule')) {
    New-NetFirewallRule -DisplayName $ruleName `
        -Description 'Halo Jarvis gateway: tailnet devices only (100.64.0.0/10). Gateway binds 127.0.0.1; Tailscale Serve is the entry point.' `
        -Direction Inbound -Action Allow -Protocol TCP -LocalPort $GatewayPort `
        -RemoteAddress $tailnetCidr -Profile Any | Out-Null
    Write-Result 'PASS' ("Created {0}: TCP {1} from {2} only." -f $ruleName, $GatewayPort, $tailnetCidr)
}
