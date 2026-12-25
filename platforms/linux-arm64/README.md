# Halo Jarvis on linux-arm64
Gateway is stdlib Python: runs anywhere Python 3.11+ runs.
Model host needs GPU/NPU or remote tailnet gateway.
Install: clone repo, run services/acer-gateway, Tailscale Serve.
Status: documented, emulator-proven gateway, hardware proof pending.

## App (simultaneous update)
Linux ARM64 app v0.4.0: gateway + Flutter linux-arm64 / console app. Proof: documented, device pending. Build: `flutter build linux --release (arm64 host)`. App folder: apps/platform_apps/linux-arm64/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
