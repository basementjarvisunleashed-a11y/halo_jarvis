# Halo Jarvis on freebsd
Gateway is stdlib Python: runs anywhere Python 3.11+ runs.
Model host needs GPU/NPU or remote tailnet gateway.
Install: clone repo, run services/acer-gateway, Tailscale Serve.
Status: documented, emulator-proven gateway, hardware proof pending.

## App (simultaneous update)
FreeBSD app v0.4.0: gateway (stdlib Python) + web console app. Proof: documented, device pending. Build: `python3 run_gateway.py`. App folder: apps/platform_apps/freebsd/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
