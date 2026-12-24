# Install desktop one-click + startup
$src = "D:\halo-jarvis-build\halo_jarvis-main\deploy\acer\HaloJarvis-Boot.ps1"
$dst = "D:\halo-jarvis\HaloJarvis-Boot.ps1"
New-Item -ItemType Directory -Force "D:\halo-jarvis" | Out-Null
if (Test-Path $src) { Copy-Item $src $dst -Force }
$ws = New-Object -ComObject WScript.Shell
foreach ($loc in @([Environment]::GetFolderPath("Desktop"), [Environment]::GetFolderPath("Startup"))) {
  $lnk = $ws.CreateShortcut("$loc\Halo Jarvis Boot.lnk")
  $lnk.TargetPath = "powershell.exe"
  $lnk.Arguments = "-ExecutionPolicy Bypass -File `"$dst`""
  $lnk.Save()
}
Write-Host "Desktop + Startup Halo Jarvis Boot installed."
