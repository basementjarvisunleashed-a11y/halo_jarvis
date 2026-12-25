# Apple Watch companion — design

HgX's surfaces: iPhone Pro Max (primary bridge), iPad, Acer laptop,
Android (backup), Apple Watch (this companion). Halo purchased and on
its way (confirmed 2026-12-22).

## Role of the watch

Glance + trigger, never brain or gateway:

- **Glance:** complication and in-app status show whether Halo is
  connected and the Acer gateway/model is reachable, before HgX raises
  the glasses or phone.
- **Trigger:** dictation ask and one-tap quick prompts, including
  "What am I looking at?" which makes the iPhone capture a Halo photo.
- **Read:** streaming partials, then paged short/full answer with
  latency and model readout; haptic when the answer lands.

The watch holds **no bridge token**, opens **no network connection**,
and never pairs BLE with Halo. All authority stays on the iPhone
bridge, exactly as in `docs/security.md`: glasses and watch are
untrusted input surfaces; the phone is the trusted gateway.

## Flow

```text
Watch ask (dictation / quick prompt)
  -> WatchConnectivity sendMessage (or transferUserInfo queue)
  -> iPhone bridge: vision? trigger Halo photo over BLE
  -> POST /v1/halo/ask/stream over Tailscale to Acer gateway
  -> Unsloth local model
  -> iPhone relays ack / token (throttled 150 ms) / answer / error
  -> Watch renders + haptic
```

Exact dictionaries, error codes, and lifecycle:
`protocol/watch-connectivity.md`.

## Latency notes

- Watch<->iPhone WatchConnectivity round trip is typically tens of ms
  when reachable; the `ping`/`ack pong` pair exists to measure it
  separately from model TTFT.
- Perceived latency is dominated by model TTFT; streaming token relay
  (throttled so the watch radio/UI is not flooded) gets first words on
  the wrist while the rest generates.
- Queued (iPhone unreachable) asks are honest in the UI: "Queued —
  waiting for iPhone", never a fake spinner implying the model is
  thinking.

## iPad note

The iPad runs the same Flutter bridge UI as a secondary console
(settings, status, text ask). It is **not** a second BLE gateway by
default: one phone owns Halo pairing to avoid BLE contention. The
watch pairs only with the iPhone, so watch asks always route there.

## Gaps / unproven

1. **Not compiled.** No Xcode/macOS here; scaffold is static-checked
   SwiftUI/WatchConnectivity. Signing, provisioning, and the
   complication extension target are Xcode steps (README in
   `apps/watch_bridge/`).
2. **iPhone native glue missing.** The Flutter bridge needs an iOS
   `WCSessionDelegate` + method-channel forwarder implementing the
   contract; that lives in the phone bridge scope, not here.
3. **Complication freshness** depends on status messages reaching the
   watch app and writing the App Group snapshot; background refresh is
   best-effort under watchOS budgets.
4. **Dictation** uses the system text field (dictation/scribble/
   keyboard). No custom speech pipeline on the watch, by design.
5. watchOS 10+ assumed. Older watches would need API fallbacks.

## Build-out 2026-12-23 (HgX focus order)
Features: complication (gateway/model/Halo status), silent ask,
dictation ask, quick prompts, what-am-I-looking-at photo trigger,
streaming partials, answer pager, latency readout, haptic on answer,
queued-ask honesty, memory-card glance, promise radar glance,
battery card, mode switch (rea/bench/translate), quiet mode toggle.
iPhone: primary BLE bridge, binary photo, scoped token, TTS.
iPad: console, status, memory cards, benchmark view, settings.
Gaps unchanged: compile/signing/hardware proof pending.


## 100 Tools + Hey Jarvis (2026-12-25)

Watch carries the full 100-tools catalog (`ToolCatalog.swift` +
`ToolCatalogView.swift`, honest LIVE/CODE/NEW/ROADMAP) and wake-phrase
stripping (`WakeWord.swift`). Wake on Watch is tap/complication/
dictation — no always-on mic, no token/network/BLE. See
[WAKE-WORD.md](WAKE-WORD.md) and [IOS-APP.md](IOS-APP.md).
