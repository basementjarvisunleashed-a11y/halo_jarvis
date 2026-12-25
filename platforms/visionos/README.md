# Halo Jarvis on visionos
Gateway is stdlib Python: runs anywhere Python 3.11+ runs.
Model host needs GPU/NPU or remote tailnet gateway.
Install: clone repo, run services/acer-gateway, Tailscale Serve.
Status: documented, emulator-proven gateway, hardware proof pending.

## App (simultaneous update)
visionOS app v0.4.0: spatial console app (status/memory/answers). Proof: roadmap, compile pending Xcode. Build: `Xcode visionOS target`. App folder: apps/platform_apps/visionos/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
