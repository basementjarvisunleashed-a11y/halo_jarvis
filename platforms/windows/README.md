# windows build
Proven on Acer 2026-12-23. Use deploy/acer/01-Install-Gateway.ps1 then
05-Update-Gateway.ps1 for updates (backup + rollback, secrets untouched).
Python: use a real venv python; bundled zip-style cpython lacks encodings.

## App (simultaneous update)
Windows app v0.4.0: Flutter desktop app (windows/) + gateway scheduled task. Proof: Acer-proven gateway 2026-12-23; desktop compile pending. Build: `flutter build windows --release`. App folder: apps/platform_apps/windows/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
