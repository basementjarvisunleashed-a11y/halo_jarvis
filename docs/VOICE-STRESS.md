# Hey Jarvis voice stress — 1 hour, millisecond by millisecond, all 20 features

Ready to run the moment the 24 h pinnacle stress finishes
(~2026-12-25 21:50 ET). Shared 6 GB GPU: never run both at once,
never train during either.

**All 20 audited Halo features are in this test** (HgX order
2026-12-25): every ask rotates round-robin through the full
[functionality audit](HALO-FUNCTIONALITY-AUDIT.md) list — Ask/memory,
Make, Narrative, phone mode, BLE Lua cards, LC3/AEC, camera vision,
OTA, wake/VAD/STT/TTS, map/compass, ANCS notifications, teleprompter,
translation, notes, pixel avatar, tuner/photo mini-apps, 15 fps
video/Pebble, battery/sensors, AR Studio/SDKs, subscription-rejected
— credit Brilliant Labs, TheStage AI, Halo community. Equal coverage
by construction; CSV carries `feature` + honest `probe` class
(LIVE-ASK / CODE-SIM / BUDGET-SIM / ROADMAP-SIM / DOCUMENTED-CHECK /
REJECTED-CHECK); DONE prints per-feature accuracy. Full design +
dedicated feature stress: [FEATURE-STRESS.md](FEATURE-STRESS.md).
Sequence: 24 h pinnacle → this 1 h voice+features → feature stress
proof → **speed test after** (TTFT / tok/s / tokens-per-Wh re-score).

## Run (Admin PowerShell on Acer, abliterated 2B loaded)

15-minute proof first:

```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/scripts/stress-voice-1h.ps1" -OutFile "$env:TEMP\stress-voice-1h.ps1"; powershell -ExecutionPolicy Bypass -File "$env:TEMP\stress-voice-1h.ps1" -Hours 0.25
```

Then the full hour (`-Hours 1`). Feature stress proof next
(`scripts/stress-features.ps1 -Hours 0.25`, real vision image +
memory write/recall + status probes), then the speed test.
Ctrl+C stops; CSV at
`D:\halo-voice-stress.csv` is the proof either way.

## Ramp — start slow, rev up

| Phase | Share | Pacing | Endpoint silence | Extra |
|---|---|---:|---:|---|
| warm | first 15% (≤10 min) | 3000 ms | 400 ms | — |
| rev | to 40% (≤30 min) | 2000 ms | 300 ms | — |
| full | rest | 1200 ms | 250 ms | barge-in stop probe every 10th ask |

Endpoint silence is the tunable that shreds the biggest tail cost
([LATENCY-MS.md](LATENCY-MS.md) stage 5): shorter = faster answer,
more cut-offs. The ramp proves 250 ms holds under load before it
becomes the phone default.

## Stages timed per ask (CSV columns)

| Column | Meaning | Status |
|---|---|---|
| `wake_match_ms` | "Hey Jarvis" partial-transcript matcher processing | MEASURED (Acer, same phrases as app) |
| `endpoint_ms` | silence threshold for the phase | CONFIG |
| `ttft_ms` | ask sent → first streamed token | MEASURED (gateway stream) |
| `clause_ms` | ask sent → first ≥6-word speakable clause | MEASURED |
| `tts_start_ms` | clause → TTS speak call returns | MEASURED proxy (Windows SAPI, volume 0) |
| `speak_ms` | clause speaking duration | MEASURED proxy |
| `stop_ms` | barge-in cancel → synthesizer silent | MEASURED proxy, full phase |
| `proxy_total_ms` | endpoint + clause + tts-start | DERIVED — Acer proxy for end-of-speech → first word |
| `false_wake` | near-miss phrase wrongly triggered | MEASURED, must stay 0 |
| `correct` | expected answer present | MEASURED |
| `feature` / `probe` | which of the 20 audited features, honest probe class | CONFIG |

Summary every 60 asks and at DONE: p50/p95 per stage, accuracy,
fails, false wakes, **GPU temperature °C / power W / VRAM MiB**
(ENERGY.md rule — every benchmark, every time).

## Honest limits

- This shreds the Acer-side milliseconds: wake matching, endpoint
  tuning, TTFT, clause, TTS start, stop. It does **not** measure
  iPhone/Halo microphone, BLE audio, Apple STT final, or phone TTS
  first audio — those stay BUDGET in LATENCY-MS.md until the
  glasses/phone proof (Issues #1/#3/#4). SAPI is a proxy, labelled.
- Prompts are synthetic short asks with known answers; family-voice
  false-accept/reject on device is a separate measurement.
- Publish the DONE line whatever it says, failures included —
  same law as every stress test in [STRESS-LOG.md](STRESS-LOG.md).

## Gates

- 0 fails, 0 false wakes.
- TTFT p95 ≤ 250 ms, proxy-total p95 ≤ 900 ms at 250 ms endpoint.
- Stop p95 ≤ 250 ms (click-budget parity).
- Accuracy ≥ 90% on these short known-answer asks; per-feature
  table lists all 20 (missing row = harness failure, published).
- GPU temp/power/VRAM recorded at every summary.

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
