# Building the apps — iPhone, iPad, Watch, Android

There is no App Store / Play Store download yet. You build the apps from
this repo and install them on your own devices. This page is the plain
version; the engineering notes are in [phone-bridge.md](phone-bridge.md)
and [apple-watch.md](apple-watch.md).

**Honest status:** the app code is complete and static-checked, but the
first compile on your machine is a real step — plugin versions drift, and
Apple signing is Apple's maze, not ours. Budget an evening the first
time. If a build error mentions a plugin API, check
[troubleshooting.md](troubleshooting.md) before assuming you broke
something.

## What you need

| Target | Computer | Accounts | Cost |
|---|---|---|---|
| iPhone / iPad | Mac with Xcode | Apple ID (free) or Apple Developer (paid) | Free = reinstall every 7 days. Paid (~US$99/yr) = TestFlight, 90-day builds |
| Apple Watch | Same Mac/Xcode | Same as iPhone | Same |
| Android backup | Windows/Mac/Linux | None | Free; sideload the APK |

Also install **Flutter** (stable channel) on the build computer:
[docs.flutter.dev/get-started/install](https://docs.flutter.dev/get-started/install).
Run `flutter doctor` and fix what it flags before continuing.

## One-time project generation

The repo ships the app code but not the generated Flutter runner
projects. Generate them once:

```bash
cd apps/phone_bridge
# Back up lib/main.dart and pubspec.yaml first if your Flutter version
# asks about overwriting — answer to keep the repo's files.
flutter create --project-name halo_jarvis_bridge --platforms=android,ios .
flutter pub get
```

Then merge the repo's platform files into the generated project:

- `ios/Runner/Info.plist` — Bluetooth, microphone, and speech
  permission descriptions.
- `ios/Runner/AppDelegate.swift` + `WatchConnectivityHandler.swift` —
  Apple Watch glue (skip only if you will never use a Watch).
- `android/app/src/main/AndroidManifest.xml` — Bluetooth/location
  permissions Android requires for BLE.

Details and exact keys: `apps/phone_bridge/README.md`.

## iPhone (primary)

1. Open `ios/Runner.xcworkspace` in Xcode (**workspace**, not project).
2. Select the Runner target → Signing & Capabilities:
   - Team: your Apple ID / Developer team.
   - Bundle ID: something unique, e.g. `com.yourname.haloJarvisBridge`.
   - Device family: iPhone + iPad (universal) if you want both.
3. Plug in the iPhone (or pair it wirelessly), select it as the run
   destination, and press Run — or from a terminal:
   `flutter run -d <iphone-id>` (`flutter devices` lists IDs).
4. First launch on the phone: Settings → General → VPN & Device
   Management → trust your developer certificate if iOS asks.
5. Grant Bluetooth (and microphone/speech when prompted).

**Free Apple ID:** the app stops launching after 7 days; plug in and
Run again to refresh. Annoying but free, and fine while testing.

**TestFlight (paid Developer account):** Xcode → Product → Archive →
Distribute App → TestFlight. Add yourself as an internal tester, install
from the TestFlight app on iPhone and iPad. Builds expire after 90 days;
archive a fresh one before then. This is the comfortable long-term path.

Prefer the Tailscale Serve HTTPS gateway address
(`https://your-computer.your-tailnet.ts.net:8443`). If you must test
against a plain-HTTP address on your LAN, iOS will block it (ATS) until
you add an exception — the phone-bridge doc explains, and the fix is
always "use Serve HTTPS instead" for real use.

## iPad (console)

Same app, same build — it is universal, with a two-pane layout on the
big screen. Install via the same Xcode run or TestFlight build.

One rule: **only one device owns the Halo Bluetooth connection at a
time.** Use the iPad as a status/settings console, or disconnect the
iPhone before pairing the glasses to the iPad. Two bridges fighting over
one pair of glasses is the fastest way to "it randomly disconnects."

Pairing the iPad with the gateway needs its own pairing code: restart
the gateway with a fresh code, then pair. See
[getting-started.md](getting-started.md#step-7--pair-the-phone-with-the-gateway-pairing-code).

## Apple Watch (optional companion)

The Watch app is SwiftUI in `apps/watch_bridge/`. It is a glance-and-
trigger surface: status, dictation ask, quick prompts, streamed answers,
haptics, and a complication. It holds no token and never talks to the
glasses or gateway directly — everything routes through the iPhone.

1. In the same Xcode workspace, add a watchOS app target. Its bundle ID
   must be prefixed by the iPhone app's bundle ID
   (e.g. `com.yourname.haloJarvisBridge.watchkitapp`).
2. Add the Swift sources from `apps/watch_bridge/WatchBridge/` to the
   watch target, including the complication file if you want it.
3. Same signing team as the iPhone app. No extra entitlement is needed
   for WatchConnectivity.
4. Build to a real paired Apple Watch. The simulator can check layout,
   but dictation, haptics, and reachability need hardware.
5. With TestFlight, the watch app rides inside the iPhone build and
   installs from the Watch app on the phone.

Step-by-step target creation: `apps/watch_bridge/README.md`.
Design and message contract: [apple-watch.md](apple-watch.md).

## Android (backup)

Same Flutter code, no signing maze:

```bash
cd apps/phone_bridge
flutter build apk --release
```

Install the APK from `build/app/outputs/flutter-apk/` on the phone
(allow installs from your file manager/browser when Android asks), or
just `flutter run -d <android-id>` with USB debugging on. Grant
Bluetooth and location permissions — Android ties BLE scanning to
location permission on many versions; the app does not track you.

Android is the backup bridge: same gateway, same pairing flow, same
one-owner rule for the glasses.

## After installing: first-run checklist

- [ ] Tailscale connected on the phone, home computer shows online
- [ ] Bridge app Settings: gateway address entered, pairing code accepted
- [ ] "Check gateway" succeeds
- [ ] Halo paired (Noa closed), ready page on the HUD
- [ ] Text ask answered and spoken
- [ ] Long-click photo ask answered (vision model loaded)

Stuck on any box → [troubleshooting.md](troubleshooting.md).
