# Halo Jarvis on raspberry-pi
Gateway is stdlib Python: runs anywhere Python 3.11+ runs.
Model host needs GPU/NPU or remote tailnet gateway.
Install: clone repo, run services/acer-gateway, Tailscale Serve.
Status: documented, emulator-proven gateway, hardware proof pending.

## App (simultaneous update)
Raspberry Pi app v0.4.0: always-on bridge/console app + gateway. Proof: documented, device pending. Build: `python3 run_gateway.py; console in browser`. App folder: apps/platform_apps/raspberry-pi/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
