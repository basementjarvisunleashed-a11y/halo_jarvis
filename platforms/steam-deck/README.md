# steam-deck build
Desktop Mode: extract gateway tarball to ~/halo-jarvis, run
./install-deck.sh (systemd user unit, same as linux/). Console UI in
browser / added as non-Steam shortcut. Read-only rootfs untouched;
everything under $HOME. Model stays on Acer; Deck is a client/console.

## App (simultaneous update)
Steam Deck app v0.4.0: gateway tarball + console app, desktop mode. Proof: documented, device pending. Build: `./platforms/steam-deck/install-deck.sh`. App folder: apps/platform_apps/steam-deck/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
