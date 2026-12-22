# Halo Jarvis bridge — phone + glasses side

## Architecture

```
Halo glasses                Phone (this app)              Acer (gateway, separate build)
------------                ----------------              ------------------------------
button clicks  --BLE-->     Flutter bridge  --Tailscale-->  POST /v1/halo/ask
camera JPEG    --BLE-->       |  settings/token             GET  /health, /v1/halo/status
HUD text       <--BLE--       |  HUD pager                  -> Unsloth local model
                              +-- phone mic STT (voice ask)
                              +-- phone TTS (spoken answer)
```

Halo has no Wi-Fi/Tailscale of its own; the phone is the gateway.
The stock Noa app is not used. Everything here is our code on the
official open SDK.

**Primary surfaces: iPhone Pro Max and iPad** (universal app, two-pane
layout at >=900pt width). Android is kept working as backup only.
Halo purchase is confirmed and the glasses are on their way.

## What is implemented

- BLE lifecycle via official `SimpleFrameAppState`
  (scan/connect/upload Lua/start) + `BrilliantVisionAppState`
  (`capture()`, Halo `RxClick` routing). Auto-connect on launch,
  footer manual controls, foreground reconnect retries (12 attempts,
  5s interval) after disconnect.
- Photo ask: Halo long-click or phone button -> 640px capture ->
  `POST /v1/halo/ask {prompt: vision_prompt, image_base64, mode:"vision",
  session_id}`.
- Text ask and phone-voice ask (`speech_to_text`) -> `mode:"text"|"voice"`,
  system prompt prepended phone-side.
- **Streaming asks** (`POST /v1/halo/ask/stream`, SSE): HUD shows
  "Jarvis thinking..." before any network work; tokens render to
  phone/HUD throttled to ~120ms or sentence boundaries; TTS starts on
  the first complete sentence and queues the rest in order while the
  answer is still streaming. Cancel button aborts the stream and
  speech. A stream failure before the first token falls back to the
  non-streaming ask; after partial tokens it does not retry (that
  would duplicate speech).
- **Connection reuse**: one long-lived `http.Client` for the app
  session (keep-alive across asks), gateway warm-up ping on launch and
  on settings save, so asks skip Tailscale/TLS handshake latency.
- **Photo upload**: oversized frames (>512KB) are downscaled to
  1024px JPEG q72 in an isolate before base64; normal 640px Halo
  frames pass through untouched with zero decode cost.
- Answer handling: `display_text` paged to HUD (26 chars x 6 lines +
  footer, single/double click paging), full `answer` spoken via
  `flutter_tts`, model/ttft/latency/request_id shown on phone.
- **iPad-universal layout**: two panes on wide screens
  (controls+settings | answer/photo), single column on iPhone.
- Settings UI: gateway base URL, bridge token (secure storage only),
  system prompt, vision prompt; persisted session_id.
- **Phone pairing**: Settings has a pairing-code field + Pair button.
  `GatewayClient.pair(code)` posts the single-use code to
  `POST /v1/halo/pair` (no Authorization header — pairing is how the
  phone earns its token), stores the returned `bridge_token` in secure
  storage only, clears the code, and shows a clear success/error state.
  Manual token entry remains as fallback. Code and token are never
  logged.
- Gateway check (`/health` + `/v1/halo/status`), busy/error states,
  friendly unreachable/401 messages, HUD error cards.

## Gateway contract (assumed, Acer side built separately)

- Base URL configurable; Bearer bridge token on every call except pairing.
- `POST /v1/halo/pair` JSON `{code}` -> `{bridge_token, paired:true}`.
  The code is single-use per gateway restart: `401` = invalid code,
  `403` = pairing closed (already paired, or window shut — restart the
  Acer gateway to reopen). The phone stores `bridge_token` in the
  keychain/keystore via `flutter_secure_storage` and uses it as the
  Bearer token from then on. Re-pairing a second phone (e.g. iPad as
  console) needs a gateway restart for a fresh code.
- `POST /v1/halo/ask` JSON `{prompt, image_base64?, mode, session_id}`
  -> `{answer, display_text, model, latency_ms, ttft_ms?, request_id, mode?}`.
- `POST /v1/halo/ask/stream` same body -> SSE `token`/`done`/`error`
  events; `done` carries the full answer object above.
- `GET /health`, `GET /v1/halo/status` -> JSON objects (displayed raw).

## Honest gaps / risks

1. **Not built or run yet.** No Flutter toolchain in the build
   environment and no Halo hardware in hand. Code follows the official
   `vision_api` example's APIs at SDK commit `8825583`, but first
   `flutter pub get` / analyze / device run may surface version or
   plugin API drift (especially `speech_to_text` ^6.6.2, `flutter_tts`
   ^4.0.2, `flutter_secure_storage` ^9.2.2 pins).
2. **No generated runner projects.** `flutter create` step + manifest/
   plist merge required (see app README). iOS needs Apple signing;
   free-team installs expire in 7 days.
3. **iOS background BLE is best-effort.** `bluetooth-central` mode is
   declared, but iOS may suspend the app; reconnect logic only runs
   while the app process lives. Expect foreground-first use on iPhone;
   Android is the more reliable always-on bridge.
4. **Halo microphone / speaker not used.** Voice in = phone mic,
   voice out = phone speaker. The SDK's `realtime_openai` example
   proves LC3 duplex (Halo mic -> phone, phone -> Halo bone
   conduction) with native liblc3 bindings; wiring that to a
   push-to-talk + TTS-to-glasses path is phase 2, deliberately not
   half-built here.
5. **Plain HTTP inside the tailnet** (cleartext/ATS exceptions).
   Traffic is WireGuard-encrypted by Tailscale, but prefer Tailscale
   Serve HTTPS on the Acer and remove the exceptions.
6. **Vision quality** depends on the Acer-side model: a text-only
   Qwen cannot see the photo. Gateway must route `mode:"vision"` to a
   vision-capable local model or return an honest error.
7. **Latency**: BLE photo transfer + Tailscale + local inference.
   Phone-side shaving is done (streaming, sentence-early TTS,
   keep-alive, warm-up, instant HUD state, photo gate); remaining
   latency is model TTFT/generation and BLE transfer, measured via
   `ttft_ms`/`latency_ms` in the answer meta line.
8. Camera has no recording light (reported); photo ask is deliberate
   (long-click) by design. Keep it that way.

## Phase 2 candidates

- Halo LC3 push-to-talk (button hold) + TTS streamed to bone conduction.
- Android foreground service for locked-phone BLE (example uses
  `flutter_foreground_task`; not included to keep v1 lean).
- Status HUD card (stack health) from `/v1/halo/status` on double-click
  when no answer is paged.

## iOS signing / TestFlight (primary path)

1. `flutter create --platforms=ios,android .` once (see app README),
   merge Info.plist keys, open `ios/Runner.xcworkspace` in Xcode.
2. Runner target: set Team (paid Apple Developer account for
   TestFlight; free personal team = 7-day on-device installs only, no
   TestFlight), unique bundle ID (e.g. `com.hgx.haloJarvisBridge`),
   **Targeted Device Family = iPhone + iPad** (universal), deployment
   target iOS 17+.
3. Capabilities/Info.plist already declared: Bluetooth Always, Mic,
   Speech Recognition usage strings; background modes
   `bluetooth-central` + `audio`. No push/iCloud needed.
4. Prefer Tailscale Serve HTTPS gateway URL; then delete the ATS
   arbitrary-loads exception before archiving.
5. Archive: Xcode Product -> Archive -> Distribute App -> TestFlight.
   Internal testing group = HgX's Apple ID; install on iPhone Pro Max
   and iPad from the TestFlight app. Builds expire after 90 days;
   re-archive to refresh.
6. BLE does not work in the iOS Simulator: test on real iPhone/iPad.
   Background BLE remains best-effort; foreground-first is the design.

Android backup: same Dart code, sideload APK or `flutter run` on the
TECNO; manifest already carries BLE/mic/cleartext entries.

## Apple Watch companion (iPhone side)

Contract: `protocol/watch-connectivity.md` v1, implemented exactly.
Watch -> iPhone: `ask` / `status_request` / `cancel` / `ping`.
iPhone -> Watch: `ack` (queued/sent/thinking/pong), `token`
(throttled 150 ms, coalesced, seq from 1), `answer`, `status`
(also application context), `error` with contract codes.
Watch asks route through the same streaming gateway path as phone
asks; `mode:"vision"` / quick-prompt `look` triggers a Halo photo
first. Quick prompts: `status`, `look`, `security-plus`, `stack`.
A second watch ask while busy gets `ack queued` and runs next.
Cancel aborts the stream and replies `error cancelled`.

Native glue:
- `ios/Runner/WatchConnectivityHandler.swift` — WCSessionDelegate,
  method channel `halo_jarvis/watch`, event channel
  `halo_jarvis/watch_events`; reachable = sendMessage (reply is the
  ack), unreachable = transferUserInfo FIFO, status snapshot via
  updateApplicationContext; re-activates on watch switching.
- `ios/Runner/AppDelegate.swift` — registration line to merge.
- `lib/watch_bridge.dart` — envelope build/parse + token relay.
- `lib/main.dart` — router: ack/token/answer/status/error, error-code
  mapping (gateway_auth/model_unavailable/timeout/gateway_unreachable/
  halo_disconnected/cancelled/unsupported_version/bad_message).

### Xcode steps (watch)

1. Add the watch app target (built separately) to the same Xcode
   project/workspace; watch bundle ID must be prefixed by the iPhone
   app bundle ID (e.g. `com.hgx.haloJarvisBridge.watchkitapp`).
2. Add `WatchConnectivityHandler.swift` to the Runner target
   (Target Membership checked); merge the AppDelegate registration.
3. No extra entitlement is required for WatchConnectivity. Same team
   signing for iPhone + watch targets; TestFlight build includes both.
4. Test on real iPhone + paired Apple Watch (Simulator pairing works
   for message plumbing, not Halo BLE). Verify: ping/pong, dictation
   ask streaming tokens, `look` photo ask, cancel, queued ask with
   iPhone app backgrounded, status complication snapshot.
