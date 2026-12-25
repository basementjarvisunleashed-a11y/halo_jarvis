# Halo Jarvis on chromeos
Gateway is stdlib Python: runs anywhere Python 3.11+ runs.
Model host needs GPU/NPU or remote tailnet gateway.
Install: clone repo, run services/acer-gateway, Tailscale Serve.
Status: documented, emulator-proven gateway, hardware proof pending.

## App (simultaneous update)
ChromeOS app v0.4.0: Linux-container gateway + web console app. Proof: documented, device pending. Build: `enable Linux, run gateway, open /console`. App folder: apps/platform_apps/chromeos/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
