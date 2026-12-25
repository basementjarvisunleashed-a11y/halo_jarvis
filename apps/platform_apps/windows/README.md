# Halo Jarvis app — Windows
Version 0.4.0 · simultaneous-update rule: when one platform updates, all 13 update in the same commit.
App: Flutter desktop app (windows/) + gateway scheduled task. Same 100 Tools catalog, Hey Jarvis wake (where mic allowed), memory cards, status/latency/energy glance, gateway over Tailscale Serve only. No cloud fallback, no token on glance devices.
Proof: Acer-proven gateway 2026-12-23; desktop compile pending. No compile claim beyond that.
Build: `flutter build windows --release`
Shared code: apps/phone_bridge (Flutter) · apps/watch_bridge (Watch) · services/acer-gateway (brain door) · docs/ALL-PLATFORMS-APP.md
Footer: @basementjarvisu · basementjarvisunleashed@gmail.com

Halo functionality: docs/HALO-FUNCTIONALITY-AUDIT.md + apps/halo_features.json v0.4.1, credited to Brilliant Labs/TheStage/community.
