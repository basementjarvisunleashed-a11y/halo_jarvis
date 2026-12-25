# ios build
Flutter bridge: apps/phone_bridge. CI builds unsigned iOS
(flutter build ios --no-codesign). Device install needs Xcode signing
(free Apple ID 7-day or Developer TestFlight). See docs/build-the-apps.md.

## App (simultaneous update)
iOS / iPadOS app v0.4.0: Flutter app apps/phone_bridge (iPhone bridge, iPad console). Proof: compile pending Xcode. Build: `flutter build ios --release --no-codesign`. App folder: apps/platform_apps/ios/. Rule: update one platform = update all 13 same commit (docs/ALL-PLATFORMS-APP.md, scripts/check_platform_parity.py).
