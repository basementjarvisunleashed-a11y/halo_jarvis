# 02-Configure-TailscaleServe.ps1 - expose the localhost gateway to the
# TAILNET ONLY via Tailscale Serve (HTTPS, MagicDNS name, real certificate).
#
# This script will NEVER enable Tailscale Funnel. Funnel publishes to the
# public internet; the Halo gateway and the local model behind it must never
# be public. An existing Funnel for another service (e.g. 21 Sats on 2121)
# is left untouched; the script refuses only if Funnel exposes this gateway.
#
# Effect:  https://<acer>.<tailnet>.ts.net:8443  ->  http://127.0.0.1:8765
# The gateway keeps binding 127.0.0.1 only. Serve is the only door, and it
# only opens for devices signed in to the tailnet. Idempotent. -Remove undoes.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\02-Configure-TailscaleServe.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\02-Configure-TailscaleServe.ps1 -Remove

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [int]$GatewayPort = 8765,
    [int]$ServePort = 8443,
    [switch]$Remove
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force

$tailscale = Get-TailscaleExe
if (-not $tailscale) {
    throw 'tailscale.exe not found. Install Tailscale and sign in first (see 00-Preflight.ps1). Nothing was changed.'
}

# Refuse only if Funnel exposes THIS gateway port. Other services' Funnel
# entries are not ours to remove.
$serveBefore = (& $tailscale serve status 2>&1) -join "`n"
if ($serveBefore -match 'Funnel' -and $serveBefore -match (':' + $GatewayPort + '(\s|$|/)')) {
    throw 'Tailscale Funnel exposes the Halo gateway port. That is public internet exposure and is forbidden. Remove that Funnel entry first, then re-run. Nothing was changed.'
}
if ($serveBefore -match 'Funnel') {
    Write-Host 'Note: an existing Funnel entry for another service was detected and will be left untouched. This gateway uses tailnet-only Serve on its own port.'
}

if ($Remove) {
    Write-Step ("Removing Tailscale Serve on HTTPS port {0}" -f $ServePort)
    if ($PSCmdlet.ShouldProcess(("serve https:{0}" -f $ServePort), 'Disable')) {
        & $tailscale serve ("--https={0}" -f $ServePort) off
        if ($LASTEXITCODE -ne 0) { throw "tailscale serve off failed (exit $LASTEXITCODE)." }
        Write-Result 'PASS' 'Serve entry removed. The gateway is localhost-only again.'
        & $tailscale serve status
    }
    return
}

# Confirm Tailscale is actually connected before configuring Serve.
$statusJson = & $tailscale status --json 2>$null
$dnsName = $null
if ($LASTEXITCODE -eq 0 -and $statusJson) {
    $status = ($statusJson -join "`n") | ConvertFrom-Json
    if ($status.BackendState -ne 'Running') {
        throw ("Tailscale backend state is {0}, not Running. Run: tailscale up" -f $status.BackendState)
    }
    if ($status.Self -and $status.Self.DNSName) {
        $dnsName = $status.Self.DNSName.TrimEnd('.')
    }
}

Write-Step 'Configuring Tailscale Serve (tailnet-only; Funnel is never used)'
Write-Host ("  https://{0}:{1}  ->  http://127.0.0.1:{2}" -f $(if ($dnsName) { $dnsName } else { '<acer>.<tailnet>.ts.net' }), $ServePort, $GatewayPort)
Write-Host '  Reachable only by devices signed in to this tailnet.'
Write-Host ''

if ($PSCmdlet.ShouldProcess(("https:{0} -> 127.0.0.1:{1}" -f $ServePort, $GatewayPort), 'tailscale serve --bg')) {
    & $tailscale serve --bg ("--https={0}" -f $ServePort) ("http://127.0.0.1:{0}" -f $GatewayPort)
    if ($LASTEXITCODE -ne 0) {
        throw "tailscale serve failed (exit $LASTEXITCODE). Common causes: Serve not enabled for the tailnet (admin console > DNS > HTTPS Certificates / Serve), or the port is already served. Check: tailscale serve status"
    }
    Write-Result 'PASS' 'Serve configured.'
    Write-Host ''
    & $tailscale serve status
    Write-Host ''
    if ($dnsName) {
        Write-Host 'Enter exactly this in the phone bridge app:'
        Write-Host ("  Base URL:  https://{0}:{1}" -f $dnsName, $ServePort)
        Write-Host ("  Health:    https://{0}:{1}/health" -f $dnsName, $ServePort)
        Write-Host ("  Ask:       https://{0}:{1}/v1/halo/ask" -f $dnsName, $ServePort)
        Write-Host '  Token:     the gateway token chosen at install (stored in the phone app keychain only)'
    } else {
        Write-Result 'WARN' 'MagicDNS name not reported; enable MagicDNS in the Tailscale admin console, then read the name from: tailscale status'
    }
    Write-Host ''
    Write-Host 'Verify from the phone (Tailscale VPN on): open the Health URL above.'
    Write-Host 'A JSON health response means phone -> tailnet -> Acer -> gateway works.'
}
