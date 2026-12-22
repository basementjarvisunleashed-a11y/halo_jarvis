# 00-Preflight.ps1 - READ-ONLY checks for the Halo Jarvis Acer deployment.
# This script changes nothing: no installs, no tasks, no firewall, no files.
# Run it first, and again any time something looks wrong.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\00-Preflight.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\00-Preflight.ps1 -SourcePath C:\path\to\acer-gateway
#
# Exit code: 0 = no FAIL lines, 1 = at least one FAIL.

[CmdletBinding()]
param(
    [string]$SourcePath = '',
    [string]$InstallRoot = 'C:\ProgramData\HaloJarvis',
    [int]$GatewayPort = 8765,
    [int]$ServePort = 8443,
    [string]$UnslothBaseUrl = 'http://127.0.0.1:8888/v1'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\HaloCommon.psm1') -Force
$defaults = Get-HaloDefaults
$failures = 0

function Report {
    param([string]$Level, [string]$Message)
    Write-Result $Level $Message
    if ($Level -eq 'FAIL') { $script:failures++ }
}

Write-Step 'Halo Jarvis Acer preflight (read-only; nothing will be changed)'

# --- Operating system and shell ---
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
if ($os) { Report 'INFO' ("OS: {0} (build {1})" -f $os.Caption, $os.BuildNumber) }
Report 'INFO' ("PowerShell: {0}" -f $PSVersionTable.PSVersion.ToString())
if (Test-IsAdmin) {
    Report 'PASS' 'Running elevated (admin). Install and firewall steps need this.'
} else {
    Report 'WARN' 'Not running as admin. Preflight is fine; install/firewall steps will need an elevated shell.'
}

# --- Python (gateway runtime) ---
$python = Get-PythonExe
if ($python) {
    Report 'PASS' ("Python found: {0} {1} [{2}]" -f $python.Exe, ($python.Args -join ' '), $python.Version)
    if ($python.Version -match 'Python (\d+)\.(\d+)') {
        $major = [int]$Matches[1]; $minor = [int]$Matches[2]
        if ($major -lt 3 -or ($major -eq 3 -and $minor -lt 10)) {
            Report 'WARN' 'Python is older than 3.10. The gateway targets modern Python 3; upgrade if it fails to start.'
        }
    }
} else {
    Report 'FAIL' 'No usable Python found (py launcher or python.exe). Install Python 3.10+ from python.org, then re-run.'
}

# --- Tailscale ---
$tailscale = Get-TailscaleExe
if (-not $tailscale) {
    Report 'FAIL' 'tailscale.exe not found. Install Tailscale and sign in to the tailnet, then re-run.'
} else {
    Report 'PASS' ("Tailscale found: {0}" -f $tailscale)
    $statusJson = & $tailscale status --json 2>$null
    if ($LASTEXITCODE -eq 0 -and $statusJson) {
        try {
            $status = ($statusJson -join "`n") | ConvertFrom-Json
            Report 'INFO' ("Tailscale backend state: {0}" -f $status.BackendState)
            if ($status.BackendState -eq 'Running') {
                Report 'PASS' 'Tailscale is connected.'
            } else {
                Report 'FAIL' 'Tailscale is not connected. Run: tailscale up   (then sign in if prompted)'
            }
            if ($status.Self -and $status.Self.DNSName) {
                $dnsName = $status.Self.DNSName.TrimEnd('.')
                Report 'INFO' ("This machine MagicDNS name: {0}" -f $dnsName)
                Report 'INFO' ("Phone base URL will be: https://{0}:{1}" -f $dnsName, $ServePort)
            } else {
                Report 'WARN' 'No MagicDNS name reported. Enable MagicDNS in the Tailscale admin console, or use the 100.x tailnet IP.'
            }
        } catch {
            Report 'WARN' 'Could not parse tailscale status --json output.'
        }
    } else {
        Report 'FAIL' 'tailscale status failed. Is the Tailscale service running and signed in?'
    }

    # Serve state, and the one thing that must never be on: Funnel (public).
    $serveStatus = & $tailscale serve status 2>&1
    $serveText = ($serveStatus -join "`n")
    if ($serveText -match 'Funnel') {
        Report 'FAIL' 'Tailscale Funnel appears in serve status. Funnel is PUBLIC internet exposure. Turn it off before proceeding: tailscale funnel reset'
    } else {
        Report 'PASS' 'No Tailscale Funnel detected (gateway must stay tailnet-only).'
    }
    if ($serveText -match (":{0}\b" -f $ServePort)) {
        Report 'INFO' ("Something is already served on port {0}. Check: tailscale serve status" -f $ServePort)
    }
}

# --- Unsloth local model API ---
$modelsUri = $UnslothBaseUrl.TrimEnd('/') + '/models'
$probe = Invoke-HttpProbe -Uri $modelsUri -TimeoutSec 5
if ($probe.Reachable) {
    if ($probe.StatusCode -eq 200) {
        Report 'PASS' ("Unsloth API reachable at {0} (HTTP 200)." -f $modelsUri)
    } elseif ($probe.StatusCode -in @(401, 403)) {
        Report 'PASS' ("Unsloth API reachable at {0} (HTTP {1}; it wants its API key, which is expected)." -f $modelsUri, $probe.StatusCode)
    } else {
        Report 'WARN' ("Unsloth API answered HTTP {0} at {1}. Check that a model is loaded in Unsloth Studio." -f $probe.StatusCode, $modelsUri)
    }
} else {
    Report 'FAIL' ("Unsloth API not reachable at {0}. Start Unsloth Studio, load the model, and confirm its API is serving. Error: {1}" -f $modelsUri, $probe.Error)
}

# --- Gateway port ---
if (Test-TcpListening -Port $GatewayPort) {
    $owner = Get-NetTCPConnection -State Listen -LocalPort $GatewayPort -ErrorAction SilentlyContinue |
        Select-Object -First 1
    Report 'WARN' ("Port {0} is already listening (PID {1}). If that is an older Halo gateway, install/update will handle it; otherwise pick another port." -f $GatewayPort, $owner.OwningProcess)
} else {
    Report 'PASS' ("Gateway port {0} is free." -f $GatewayPort)
}

# --- Gateway source (optional) ---
if ($SourcePath) {
    if (Test-Path -LiteralPath $SourcePath) {
        $entry = Get-GatewayEntryPoint -GatewayDir $SourcePath
        if ($entry) {
            Report 'PASS' ("Gateway source found at {0} (entry point: {1})." -f $SourcePath, $entry)
        } else {
            Report 'FAIL' ("Gateway source at {0} has no run_gateway.py/gateway.py/main.py/app.py/server.py/__main__.py entry point." -f $SourcePath)
        }
    } else {
        Report 'FAIL' ("Gateway source path does not exist: {0}" -f $SourcePath)
    }
} else {
    Report 'INFO' 'No -SourcePath given; skipping gateway source check.'
}

# --- Existing install state ---
$paths = Get-HaloPaths -InstallRoot $InstallRoot
if (Test-Path -LiteralPath $paths.ConfigFile) {
    Report 'INFO' ("Existing install config found: {0} (install is idempotent and will preserve secrets unless -ResetSecrets)." -f $paths.ConfigFile)
} else {
    Report 'INFO' ("No existing install at {0}." -f $InstallRoot)
}
$task = Get-ScheduledTask -TaskName $defaults.TaskName -ErrorAction SilentlyContinue
if ($task) { Report 'INFO' ("Scheduled task {0} exists (state: {1})." -f $defaults.TaskName, $task.State) }
$rule = Get-NetFirewallRule -DisplayName $defaults.FirewallRuleName -ErrorAction SilentlyContinue
if ($rule) { Report 'INFO' ("Firewall rule {0} exists (enabled: {1})." -f $defaults.FirewallRuleName, $rule.Enabled) }

# --- Disk space ---
$drive = Get-PSDrive -Name ([IO.Path]::GetPathRoot($InstallRoot).TrimEnd(':\')) -ErrorAction SilentlyContinue
if ($drive -and $drive.Free -lt 200MB) {
    Report 'WARN' 'Less than 200 MB free on the install drive. Gateway plus logs are small, but free some space.'
}

Write-Host ''
if ($failures -gt 0) {
    Write-Result 'FAIL' ("Preflight finished with {0} failure(s). Fix those before installing." -f $failures)
    exit 1
}
Write-Result 'PASS' 'Preflight clean. Next: 01-Install-Gateway.ps1 (consequential; review its prompts).'
exit 0
