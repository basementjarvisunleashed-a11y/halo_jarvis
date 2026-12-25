# linux build
Gateway: python3 run_gateway.py (env config). Install: ./install.sh
(systemd user unit halo-jarvis-gateway.service, loopback 8765).
Bridge UI: /console in browser. Tailscale Serve for tailnet door.

## App (simultaneous update)
Linux app v0.4.0: Flutter desktop app (linux/) + gateway systemd user unit. Proof: gateway code proven; desktop compile pending. Build: `flutter build linux --release`. App folder: apps/platform_apps/linux/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
