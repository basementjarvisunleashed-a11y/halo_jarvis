# macos build
Gateway tarball + launchd: copy services/acer-gateway to
~/Library/Application Support/HaloJarvis, load
com.hgx.halo-jarvis-gateway.plist with launchctl. Loopback only;
Tailscale Serve is the door. iPhone/iPad/Watch builds: see ios/.

## App (simultaneous update)
macOS (Apple) app v0.4.0: Flutter desktop app (macos/) + gateway launchd. Proof: compile pending, no Mac in build env. Build: `flutter build macos --release`. App folder: apps/platform_apps/macos/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
