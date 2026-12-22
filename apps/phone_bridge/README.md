# Jarvis Halo Bridge (phone app)

Flutter bridge: **Halo glasses --BLE--> phone --Tailscale--> Acer gateway
--> Unsloth local model**, answer back to Halo HUD + phone TTS.

Built on the official Brilliant SDK (`simple_brilliant_app` +
`brilliant_vision_app` mixins, vendored at
`../../vendor/brilliant_sdk`, commit `8825583`), following the official
`vision_api` example's lifecycle and message codes.

## Core loop

- **Long-click Halo button** (or Photo ask): capture 640px JPEG, POST to
  gateway as `mode: vision` with the vision prompt.
- **Text ask / Voice ask** (phone mic, `speech_to_text`): POST `mode: text|voice`.
- **Streaming**: asks use `POST /v1/halo/ask/stream` (SSE). HUD shows
  "Jarvis thinking..." instantly, tokens render throttled (~120ms),
  speech starts on the first complete sentence. Cancel aborts stream
  + speech; pre-token stream failure falls back to non-streaming ask.
  One persistent HTTP client + warm-up ping keep the Tailscale/TLS
  connection hot between asks.
- Answer: paged onto Halo HUD (`display_text`), spoken by phone TTS.
- **iPhone Pro Max + iPad are primary** (universal, two-pane on wide
  screens); Android is backup.
- **Single click** next HUD page, **double click** previous page.
- Settings: gateway base URL (Tailscale MagicDNS/IP), bridge token
  (keychain/keystore via `flutter_secure_storage`), system + vision prompts.
- **Check gateway** hits `GET /health` and `GET /v1/halo/status`.

## First build (no Flutter project shells are committed)

This directory holds the Dart/Lua source and permission files, not the
generated Android/iOS runner projects. Generate them once, in place:

```bash
cd apps/phone_bridge
flutter create --project-name halo_jarvis_bridge --platforms=android,ios .
# flutter create will not overwrite lib/main.dart or pubspec.yaml if you
# answer prompts carefully; back them up first if your Flutter version differs.
flutter pub get
```

Then merge permissions:

- Android: merge `android/app/src/main/AndroidManifest.xml` entries
  (Bluetooth, internet, record audio, cleartext for tailnet HTTP).
- iOS: merge `ios/Runner/Info.plist` keys (Bluetooth/mic/speech usage
  strings, `bluetooth-central` + `audio` background modes, ATS exception
  for tailnet HTTP). Set your signing team/bundle ID in Xcode.

Run on a real phone (BLE does not work in simulators):

```bash
flutter run
```

## iOS first (iPhone Pro Max + iPad)

1. Open `ios/Runner.xcworkspace` in Xcode. Set Team, unique bundle ID,
   Targeted Device Family = iPhone + iPad, deployment target iOS 17+.
2. Quick device run: `flutter run -d <iphone-or-ipad-id>` (free team =
   7-day installs; BLE needs a real device, never the Simulator).
3. TestFlight (paid Apple Developer account): Xcode Product -> Archive
   -> Distribute App -> TestFlight, add yourself as internal tester,
   install on iPhone and iPad from the TestFlight app. 90-day expiry.
4. Prefer the Tailscale Serve HTTPS gateway URL and remove the ATS
   exception in Info.plist before archiving.

Android (TECNO) remains the backup: sideload/`flutter run`, same code.

## Before first ask

1. Tailscale connected on the phone; Acer awake; gateway running.
2. Settings: gateway URL e.g. `https://hgx.<tailnet>.ts.net:8443`,
   bridge token pasted, Save, Check gateway -> OK.
3. Halo charged, button-press to wake; app auto-scans/connects/uploads
   the HUD Lua and starts. Footer Connect/Start/Stop/Disconnect are the
   SDK's manual controls if auto-connect misses.

See `../../docs/phone-bridge.md` for architecture, protocol, and gaps.

## Apple Watch

iPhone-side WatchConnectivity glue is in `ios/Runner/`
(`WatchConnectivityHandler.swift` + AppDelegate registration) and
`lib/watch_bridge.dart`, implementing
`../../protocol/watch-connectivity.md` v1. Add the Swift file to the
Runner target in Xcode, merge the AppDelegate line, ensure the watch
target bundle ID is prefixed by the iPhone bundle ID, same signing
team. Watch asks stream through the same gateway path; `look`
triggers a Halo photo. See `../../docs/phone-bridge.md`.
