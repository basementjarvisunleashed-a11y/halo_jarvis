# Halo Jarvis platform builds
One gateway (Python stdlib, zero deps) + one Flutter bridge, six targets.
Honest status per target in each folder README. Artifacts are built by
GitHub Actions (.github/workflows/build.yml) and locally by
scripts/build_local.py. Nothing here is store-signed yet.
| Target | Artifact | Proof |
|---|---|---|
| Linux | gateway tarball + systemd user unit | CI + local |
| Windows | gateway zip + scheduled-task installer | Acer proven 2026-12-23 |
| macOS (Apple) | gateway tarball + launchd plist | CI build, device pending |
| Steam Deck | gateway tarball + desktop-mode install script | CI build, device pending |
| iPhone/iPad | Flutter iOS (unsigned CI build) | compile pending first CI run |
| Android | Flutter APK (debug/unsigned release) | compile pending first CI run |
Epic features (memory cards, vision warmup, OCR-640, recovery drill)
ship in every bundle: docs/EPIC-FEATURES.md.

13 platforms, app for each, simultaneous update: docs/ALL-PLATFORMS-APP.md · parity: scripts/check_platform_parity.py
