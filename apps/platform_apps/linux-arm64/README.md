# Halo Jarvis app — Linux ARM64
Version 0.4.0 · simultaneous-update rule: when one platform updates, all 13 update in the same commit.
App: gateway + Flutter linux-arm64 / console app. Same 100 Tools catalog, Hey Jarvis wake (where mic allowed), memory cards, status/latency/energy glance, gateway over Tailscale Serve only. No cloud fallback, no token on glance devices.
Proof: documented, device pending. No compile claim beyond that.
Build: `flutter build linux --release (arm64 host)`
Shared code: apps/phone_bridge (Flutter) · apps/watch_bridge (Watch) · services/acer-gateway (brain door) · docs/ALL-PLATFORMS-APP.md
Footer: @basementjarvisu · basementjarvisunleashed@gmail.com

Halo functionality: docs/HALO-FUNCTIONALITY-AUDIT.md + apps/halo_features.json v0.4.1, credited to Brilliant Labs/TheStage/community.
