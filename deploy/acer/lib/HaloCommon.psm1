# HaloCommon.psm1 - shared helpers for Halo Jarvis Acer deployment scripts.
# Pure ASCII, Windows PowerShell 5.1 compatible. No secrets in this file.

Set-StrictMode -Version Latest

$script:DefaultInstallRoot = 'C:\ProgramData\HaloJarvis'
$script:TaskName = 'HaloJarvisGateway'
$script:FirewallRuleName = 'HaloJarvis-Gateway-TailnetOnly'
$script:DefaultGatewayPort = 8765
$script:DefaultServePort = 8443
$script:TailnetCidr = '100.64.0.0/10'

function Get-HaloDefaults {
    [pscustomobject]@{
        InstallRoot      = $script:DefaultInstallRoot
        TaskName         = $script:TaskName
        FirewallRuleName = $script:FirewallRuleName
        GatewayPort      = $script:DefaultGatewayPort
        ServePort        = $script:DefaultServePort
        TailnetCidr      = $script:TailnetCidr
    }
}

function Write-Step {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host ("==> " + $Message)
}

function Write-Result {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('PASS', 'WARN', 'FAIL', 'INFO')][string]$Level,
        [Parameter(Mandatory = $true)][string]$Message
    )
    Write-Host ("[{0}] {1}" -f $Level, $Message)
}

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-HaloPaths {
    param([string]$InstallRoot = $script:DefaultInstallRoot)
    [pscustomobject]@{
        Root       = $InstallRoot
        GatewayDir = Join-Path $InstallRoot 'gateway'
        ConfigDir  = Join-Path $InstallRoot 'config'
        ConfigFile = Join-Path $InstallRoot 'config\config.json'
        SecretsFile = Join-Path $InstallRoot 'config\secrets.dpapi.json'
        LogDir     = Join-Path $InstallRoot 'logs'
        BackupDir  = Join-Path $InstallRoot 'backups'
        Wrapper    = Join-Path $InstallRoot 'Run-Gateway.ps1'
    }
}

function Get-TailscaleExe {
    $cmd = Get-Command 'tailscale.exe' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Tailscale\tailscale.exe')
    )
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    return $null
}

function Get-PythonExe {
    # Prefer the py launcher, then python on PATH. Returns an object or $null.
    $py = Get-Command 'py.exe' -ErrorAction SilentlyContinue
    if ($py) {
        try {
            $version = & $py.Source -3 --version 2>&1
            if ($LASTEXITCODE -eq 0) {
                return [pscustomobject]@{ Exe = $py.Source; Args = @('-3'); Version = "$version".Trim() }
            }
        } catch { }
    }
    $python = Get-Command 'python.exe' -ErrorAction SilentlyContinue
    if ($python) {
        try {
            $version = & $python.Source --version 2>&1
            if ($LASTEXITCODE -eq 0 -and "$version" -notmatch 'Microsoft Store') {
                return [pscustomobject]@{ Exe = $python.Source; Args = @(); Version = "$version".Trim() }
            }
        } catch { }
    }
    # Unsloth Desktop bundles a real CPython; the Acer PATH python may be only
    # the Microsoft Store stub. Prefer the newest bundled interpreter found.
    $bundledRoots = @(
        'E:\unsloth\studio\Unsloth\studio\python',
        'C:\Users\' + $env:USERNAME + '\.unsloth\studio\python'
    )
    foreach ($root in $bundledRoots) {
        if (Test-Path -LiteralPath $root) {
            $candidates = Get-ChildItem -LiteralPath $root -Filter 'python.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue |
                Sort-Object FullName -Descending
            foreach ($candidate in $candidates) {
                try {
                    $version = & $candidate.FullName --version 2>&1
                    if ($LASTEXITCODE -eq 0) {
                        return [pscustomobject]@{ Exe = $candidate.FullName; Args = @(); Version = "$version".Trim() }
                    }
                } catch { }
            }
        }
    }
    return $null
}

function Test-TcpListening {
    param([Parameter(Mandatory = $true)][int]$Port)
    $conn = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue
    return [bool]$conn
}

function Invoke-HttpProbe {
    # Returns @{ Reachable; StatusCode; Body; Error }. Never throws.
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [string]$Method = 'GET',
        [hashtable]$Headers = @{},
        [string]$Body = $null,
        [int]$TimeoutSec = 10
    )
    try {
        $params = @{
            Uri         = $Uri
            Method      = $Method
            Headers     = $Headers
            TimeoutSec  = $TimeoutSec
            ErrorAction = 'Stop'
        }
        if ($Body) {
            $params['Body'] = $Body
            $params['ContentType'] = 'application/json'
        }
        $response = Invoke-WebRequest @params -UseBasicParsing
        return @{ Reachable = $true; StatusCode = [int]$response.StatusCode; Body = $response.Content; Error = $null }
    } catch {
        $status = $null
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
            $status = [int]$_.Exception.Response.StatusCode
        }
        # An HTTP error status still proves something is listening and answering.
        return @{ Reachable = ($null -ne $status); StatusCode = $status; Body = $null; Error = $_.Exception.Message }
    }
}

function Read-HaloConfig {
    param([Parameter(Mandatory = $true)][string]$ConfigFile)
    if (-not (Test-Path -LiteralPath $ConfigFile)) { return $null }
    return (Get-Content -LiteralPath $ConfigFile -Raw | ConvertFrom-Json)
}

function ConvertTo-DpapiString {
    # Encrypts a SecureString with DPAPI scoped to the current Windows user.
    param([Parameter(Mandatory = $true)][Security.SecureString]$Secure)
    if ($Secure.Length -eq 0) { return '' }
    return (ConvertFrom-SecureString -SecureString $Secure)
}

function ConvertFrom-DpapiString {
    # Decrypts a DPAPI string created by the same Windows user on this machine.
    # Returns plain text for immediate placement into a child process environment.
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Encrypted)
    if (-not $Encrypted) { return '' }
    $secure = ConvertTo-SecureString -String $Encrypted
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}

function Read-SecretValue {
    # Secret source order: explicit environment variable, else secure prompt.
    # The value is never echoed, logged, or written in plain text.
    param(
        [Parameter(Mandatory = $true)][string]$EnvName,
        [Parameter(Mandatory = $true)][string]$Prompt,
        [switch]$AllowEmpty
    )
    $fromEnv = [Environment]::GetEnvironmentVariable($EnvName)
    if ($null -ne $fromEnv -and ($fromEnv -or $AllowEmpty)) {
        Write-Result 'INFO' ("Using secret from environment variable {0} (value not shown)." -f $EnvName)
        if (-not $fromEnv -or $fromEnv -eq '__EMPTY__') { return (New-Object Security.SecureString) }
        return (ConvertTo-SecureString -String $fromEnv -AsPlainText -Force)
    }
    $secure = Read-Host -Prompt $Prompt -AsSecureString
    if (-not $AllowEmpty -and $secure.Length -eq 0) {
        throw ("A value is required for {0}. Aborting; nothing was changed." -f $EnvName)
    }
    return $secure
}

function Set-RestrictedAcl {
    # Removes inherited permissions; grants FullControl to the given user and SYSTEM.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$UserName,
        [switch]$IsDirectory
    )
    if (-not (Test-Path -LiteralPath $Path)) { throw "ACL target does not exist: $Path" }
    $inherit = ''
    if ($IsDirectory) { $inherit = '(OI)(CI)' }
    & icacls.exe $Path /inheritance:r /grant:r ("{0}:{1}F" -f $UserName, $inherit) ("SYSTEM:{0}F" -f $inherit) | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "icacls failed for $Path (exit $LASTEXITCODE)." }
}

function Get-GatewayEntryPoint {
    param([Parameter(Mandatory = $true)][string]$GatewayDir)
    foreach ($name in @('run_gateway.py', 'gateway.py', 'main.py', 'app.py', 'server.py', '__main__.py')) {
        $candidate = Join-Path $GatewayDir $name
        if (Test-Path -LiteralPath $candidate) { return $name }
    }
    return $null
}

function Copy-GatewaySource {
    param(
        [Parameter(Mandatory = $true)][string]$SourcePath,
        [Parameter(Mandatory = $true)][string]$DestinationPath
    )
    if (-not (Test-Path -LiteralPath $SourcePath)) { throw "Gateway source not found: $SourcePath" }
    if (-not (Test-Path -LiteralPath $DestinationPath)) {
        New-Item -ItemType Directory -Path $DestinationPath -Force | Out-Null
    }
    $excludeDirs = @('__pycache__', '.git', '.venv', 'venv', '.pytest_cache')
    Get-ChildItem -LiteralPath $SourcePath -Recurse -File | ForEach-Object {
        $relative = $_.FullName.Substring($SourcePath.TrimEnd('\').Length).TrimStart('\')
        $parts = $relative -split '\\'
        $skip = $false
        foreach ($part in $parts) { if ($excludeDirs -contains $part) { $skip = $true } }
        if ($_.Extension -in @('.pyc', '.pyo')) { $skip = $true }
        if (-not $skip) {
            $target = Join-Path $DestinationPath $relative
            $targetDir = Split-Path -Parent $target
            if (-not (Test-Path -LiteralPath $targetDir)) {
                New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
            }
            Copy-Item -LiteralPath $_.FullName -Destination $target -Force
        }
    }
}

function Wait-GatewayHealthy {
    param(
        [int]$Port = $script:DefaultGatewayPort,
        [int]$TimeoutSec = 30
    )
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $probe = Invoke-HttpProbe -Uri ("http://127.0.0.1:{0}/health" -f $Port) -TimeoutSec 3
        if ($probe.Reachable -and $probe.StatusCode -eq 200) { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}

Export-ModuleMember -Function @(
    'Get-HaloDefaults', 'Write-Step', 'Write-Result', 'Test-IsAdmin',
    'Get-HaloPaths', 'Get-TailscaleExe', 'Get-PythonExe', 'Test-TcpListening',
    'Invoke-HttpProbe', 'Read-HaloConfig', 'ConvertTo-DpapiString',
    'ConvertFrom-DpapiString', 'Read-SecretValue', 'Set-RestrictedAcl',
    'Get-GatewayEntryPoint', 'Copy-GatewaySource', 'Wait-GatewayHealthy'
)
