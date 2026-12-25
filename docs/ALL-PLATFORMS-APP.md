# Halo Jarvis — app for every platform, updated simultaneously
HgX rule (2026-12-25): build Windows, Linux, Apple, Android, ARM and every platform, an app for all of them like iOS — and when we update one, we update all platforms all at once.
One shared core: Flutter bridge (iOS/iPad/Android/macOS/Windows/Linux), SwiftUI Watch, gateway console (Pi/Deck/ChromeOS/FreeBSD/tvOS/visionOS glance), same 100 Tools, Hey Jarvis, memory, latency + token/energy glance. Brain stays resident abliterated Qwen3.5-2B on Acer GPU over Tailscale Serve; no cloud fallback.
| Platform | App | Proof (honest) | Build |
|---|---|---|---|
| Windows | Flutter desktop app (windows/) + gateway scheduled task | Acer-proven gateway 2026-12-23; desktop compile pending | `flutter build windows --release` |
| Linux | Flutter desktop app (linux/) + gateway systemd user unit | gateway code proven; desktop compile pending | `flutter build linux --release` |
| macOS (Apple) | Flutter desktop app (macos/) + gateway launchd | compile pending, no Mac in build env | `flutter build macos --release` |
| iOS / iPadOS | Flutter app apps/phone_bridge (iPhone bridge, iPad console) | compile pending Xcode | `flutter build ios --release --no-codesign` |
| Android | Flutter app apps/phone_bridge (backup bridge) | compile pending CI | `flutter build apk --release` |
| Linux ARM64 | gateway + Flutter linux-arm64 / console app | documented, device pending | `flutter build linux --release (arm64 host)` |
| Raspberry Pi | always-on bridge/console app + gateway | documented, device pending | `python3 run_gateway.py; console in browser` |
| Steam Deck | gateway tarball + console app, desktop mode | documented, device pending | `./platforms/steam-deck/install-deck.sh` |
| ChromeOS | Linux-container gateway + web console app | documented, device pending | `enable Linux, run gateway, open /console` |
| Wear OS | glance/trigger companion app (Watch parity) | roadmap code, compile pending | `Android Studio wear module` |
| tvOS | glance/console app (status + answers on TV) | roadmap, compile pending Xcode | `Xcode tvOS target` |
| visionOS | spatial console app (status/memory/answers) | roadmap, compile pending Xcode | `Xcode visionOS target` |
| FreeBSD | gateway (stdlib Python) + web console app | documented, device pending | `python3 run_gateway.py` |
Parity gate: `python3 scripts/check_platform_parity.py` — every platform must have README app section, apps/platform_apps/<slug>/README.md+app.json, same version in platforms/VERSION.json. A platform-only change fails the gate.
Compile honesty: only Windows gateway is Acer-proven; Flutter/Swift compiles pending Xcode/CI/device. Documented/roadmap is labelled, never claimed live.
Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
