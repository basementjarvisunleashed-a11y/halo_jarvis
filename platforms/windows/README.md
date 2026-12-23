# windows build
Proven on Acer 2026-12-23. Use deploy/acer/01-Install-Gateway.ps1 then
05-Update-Gateway.ps1 for updates (backup + rollback, secrets untouched).
Python: use a real venv python; bundled zip-style cpython lacks encodings.
