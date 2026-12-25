# Halo Jarvis App — iPhone · iPad · Apple Watch

One Flutter app (`apps/phone_bridge`), one SwiftUI watch app
(`apps/watch_bridge`). iPhone is the trusted BLE bridge; iPad is the
wide console; Watch is glance + trigger. None of them is the brain —
the brain is the resident abliterated Qwen3.5-2B on the Acer GPU,
reached only over Tailscale Serve.

**Compile honesty:** no Xcode/macOS in the build environment, so
nothing here is compile-proven. Status per function is in
[100-TOOLS.md](100-TOOLS.md): LIVE / CODE / NEW / ROADMAP.

## iPhone (primary)

- BLE to Halo via vendored official Brilliant SDK (path deps, pinned).
- Text ask, voice ask (phone STT), photo ask, streaming answer with
  cancel + stale-stream guard, sentence-queue TTS.
- 100 Tools screen: search + status filter, tap fills the ask box.
- "Hey Jarvis" wake in foreground (docs/WAKE-WORD.md).
- Bridge token in keychain (`flutter_secure_storage`); gateway URL
  and prompts in settings; reconnect timer.
- HUD paging mirrors the glasses: prev/next, click grammar.

## iPad (console, equal build-out)

- Wide layout (>= 900 px): ask + settings left, answer + 100-tools
  console panel right. Same code, no second BLE gateway — iPad is a
  console, iPhone stays the glasses bridge.
- Bench/desk role: always-on console, wake phrase in foreground,
  benchmark/stress numbers glanceable, memory cards review.
- Roadmap: split-view memory browser, keyboard shortcuts,
  drag-and-drop photo ask.

## Apple Watch (glance + trigger, equal build-out)

- Status, quick prompts, dictation ask, answer pager, haptics,
  complication scaffold, 100 Tools catalog on the wrist.
- Wake = tap/complication/dictation; "Hey Jarvis" phrase stripped
  if spoken. No token, no network, no BLE on the watch — asks route
  WatchConnectivity -> iPhone -> Tailscale -> Acer.
- Honest queued state when iPhone is unreachable.
- Owed: Xcode signing/provisioning, complication target, WCSession
  glue proof (Issue #3/#4 class).

## Build steps (on a Mac)

1. `cd apps/phone_bridge && flutter pub get`
2. Open `ios/Runner.xcworkspace` in Xcode, set signing team.
3. Add watch target from `apps/watch_bridge/WatchBridge` sources.
4. Run on iPhone; pair Halo; set gateway URL
   (`https://<machine>.<tailnet>.ts.net:8443`) + bridge token.
5. Proof gate: text ask -> HUD page -> long-click photo -> voice
   ask -> Watch ask, each against docs/latency.md budgets.

## Gaps, named

- Flutter/iOS compile, TestFlight, physical pairing: unproven.
- Binary photo upload is static code, not device-proven.
- App Intents / widgets / Live Activities: roadmap in 100-TOOLS.md.

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
