# Apple Watch bridge — Halo Jarvis

SwiftUI watchOS companion. The watch is a remote control and glanceable
status surface only:

```text
Watch -> WatchConnectivity -> iPhone bridge -> Halo BLE + Tailscale Acer gateway -> Unsloth
```

It never talks BLE to Halo, never holds the bridge token, and makes no
network calls. Contract: `../../protocol/watch-connectivity.md`.
Design notes: `../../docs/apple-watch.md`.

## Features in this scaffold

- Status header (Halo / Acer / model / Halo battery, iPhone reachability)
- Tap-to-ask dictation field
- Quick prompts: Status, "What am I looking at?" (vision via Halo photo
  on the iPhone), Security+ drill, Stack status
- Streaming partial answer, then paged display_text / full answer /
  latency+model readout
- Haptic on answer (`.success`) and error (`.failure`)
- Queued asks when the iPhone is unreachable (`transferUserInfo`),
  one in-flight ask at a time, cancel, 120 s watch-side timeout
- Complication-ready WidgetKit views reading an App Group snapshot

## Xcode project creation (no Xcode in the build VM — do this on a Mac)

1. Xcode -> File -> New -> Project -> watchOS -> App.
   Product name `HaloJarvisWatch`, interface SwiftUI, language Swift.
   If the iPhone bridge gets a native iOS target, prefer creating the
   watch app as a companion target of that project instead.
2. Delete the generated `ContentView.swift` / app file, then drag in
   everything under `WatchBridge/` **except** `Complication/`.
3. Set the watch app bundle ID to `com.hgx.halojarvis.watchkitapp`
   (or update `WKCompanionAppBundleIdentifier` in `Info.plist` to match
   the real iPhone bridge bundle ID).
4. Merge `WatchBridge/Info.plist` keys into the target's Info.plist.
5. Signing & Capabilities: add App Groups, group
   `group.com.hgx.halojarvis`, for the watch app target. The provided
   `HaloJarvisWatch.entitlements` is the reference.
6. Complication: File -> New -> Target -> watchOS -> Widget Extension,
   name `JarvisComplication`, uncheck "Include Configuration Intent".
   Replace its generated widget file with
   `WatchBridge/Complication/JarvisComplication.swift`, and add
   `WatchMessage.swift` to the extension target's membership (it needs
   `JarvisStatus`). Add the same App Group to the extension target.
7. iPhone side: the Flutter bridge needs a native WatchConnectivity
   handler (AppDelegate / scene delegate `WCSessionDelegate` + method
   channel into Dart) implementing `protocol/watch-connectivity.md`.
   That iOS native glue is **not** in this scaffold — see gaps in
   `../../docs/apple-watch.md`.
8. Build to the paired Apple Watch. Signing requires HgX's Apple ID /
   developer team; free personal team works for on-device testing
   (7-day provisioning), paid team for TestFlight.

## Honest status

Static-checked only (brace balance, contract consistency, no secrets).
Not compiled — no Xcode/macOS in this environment. First Xcode build
may surface small SwiftUI/watchOS version differences (deployment
target watchOS 10+ assumed for `TabView` paging + WidgetKit accessory
families).
