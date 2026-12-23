# Features — honest count

Status key: **Live** = proven running. **Built** = code complete, static-checked,
awaiting device/compile proof. **Roadmap** = designed, not built.

## Live (proven 2026-12-22)

- Acer gateway installed as Windows scheduled task, health proven locally and
  through Tailscale Serve HTTPS 8443 (tailnet only, never Funnel).
- Gateway streaming ask (SSE token/done/error, TTFT), warmup, pairing endpoint.
- Model-ID cache, persistent Unsloth connection, keepalive, concurrency gate,
  rate limiting, metrics, session history, image validation.
- Simulator, mock Unsloth, stress harness (8,252 mock requests, 0 errors).
- Halo Lua HUD proven in the official emulator (ready page, click report,
  answer redraw).
- Gateway test suite: 33 tests passing (incl. MuseLink extraction).
- MuseLink engineering: binary/chunked photo, idempotent DAG tasks +
  push feed, indexed search, scoped hashed tokens, timed grants,
  approval tiers, fail-closed exec, /console dashboard; upstream MIT
  code vendored in third_party/muselink (device/Acer proof pending).
- Jarvis/REA simulator scenarios (rea/bench/stack/drill/family/translate): 6/6 mock-proven.

## Built (awaiting device proof)

- iPhone Pro Max Flutter bridge: Halo BLE, streaming asks, sentence-early TTS,
  HUD paging, photo vision ask, pairing UI, secure token storage, cancel,
  stream fallback, photo downscale gate.
- iPad universal two-pane console.
- Apple Watch companion: status, dictation ask, quick prompts, streaming
  answers, haptics, complication; WatchConnectivity glue on iPhone.
- Android backup bridge (same Flutter app).
- Acer deployment suite: preflight, install, Serve, firewall, health,
  update/rollback, uninstall; DPAPI secrets; Unsloth-bundled Python detection.

## Roadmap

- Real Unsloth ask proof (API key + idle GPU), vision model proof.
- Flutter/Xcode compile, TestFlight, Halo + Watch physical pairing.
- Halo microphone/speaker duplex (phone mic/TTS today).
- Jarvis/REA skills on HUD/device (sim-proven prompt packs today): REA brief,
  stack sentinel, Security+ drill, bench copilot, family layer, translation,
  compass/memory prompts — read-only first, no spending authority.
- Bracelet integration, doctoral evidence package hooks.

## Security invariants

- Halo is an untrusted sensor/display. No seeds, keys, passwords, shell, or
  spending authority on the glasses or the Watch.
- Phone holds only a revocable bridge token in secure storage.
- Acer gateway alone holds the Unsloth API key (DPAPI).
- Gateway binds loopback; Tailscale Serve is the only door. Never Funnel.
- No cloud fallback by default. Model output is not proof an action happened.
