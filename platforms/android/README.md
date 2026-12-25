# android build
Flutter bridge: apps/phone_bridge. CI builds APK
(flutter build apk --release, unsigned/debug-signed). Sideload only;
no Play Store listing yet. See docs/build-the-apps.md.

## App (simultaneous update)
Android app v0.4.0: Flutter app apps/phone_bridge (backup bridge). Proof: compile pending CI. Build: `flutter build apk --release`. App folder: apps/platform_apps/android/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
