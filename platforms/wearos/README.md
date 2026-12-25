# Halo Jarvis on wearos
Gateway is stdlib Python: runs anywhere Python 3.11+ runs.
Model host needs GPU/NPU or remote tailnet gateway.
Install: clone repo, run services/acer-gateway, Tailscale Serve.
Status: documented, emulator-proven gateway, hardware proof pending.

## App (simultaneous update)
Wear OS app v0.4.0: glance/trigger companion app (Watch parity). Proof: roadmap code, compile pending. Build: `Android Studio wear module`. App folder: apps/platform_apps/wearos/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
