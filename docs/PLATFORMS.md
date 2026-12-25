# Platforms
See ../platforms/README.md for the matrix. Gateway is Python stdlib
(zero deps) so every OS bundle is the same code; only the supervisor
differs: systemd (Linux/Deck), scheduled task (Windows), launchd
(macOS). iPhone/Android are the Flutter bridge; signing is the owner's.
Steam Deck is a console/client; the model stays on the Acer.

## All builds simultaneously (HgX 2026-12-24)
Linux, Apple (macOS/iOS), Windows, ARM (Pi/arm64), iOS, Android — plus Steam Deck, ChromeOS, Wear OS, tvOS, visionOS, FreeBSD = 13. Same gateway code, built simultaneously, no platform left behind.

## App for all + simultaneous update (HgX 2026-12-25)
Every platform has an app (apps/platform_apps/<slug>/), same version, parity gate scripts/check_platform_parity.py. Detail: docs/ALL-PLATFORMS-APP.md.
