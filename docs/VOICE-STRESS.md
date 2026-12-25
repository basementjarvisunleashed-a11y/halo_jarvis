# Hey Jarvis voice stress — 1 hour, millisecond by millisecond

Ready to run the moment the 24 h pinnacle stress finishes
(~2026-12-25 21:50 ET). Shared 6 GB GPU: never run both at once,
never train during either.

## Run (Admin PowerShell on Acer, abliterated 2B loaded)

15-minute proof first:

```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/scripts/stress-voice-1h.ps1" -OutFile "$env:TEMP\stress-voice-1h.ps1"; powershell -ExecutionPolicy Bypass -File "$env:TEMP\stress-voice-1h.ps1" -Hours 0.25
```

Then the full hour (`-Hours 1`). Ctrl+C stops; CSV at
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
- Accuracy ≥ 90% on these short known-answer asks.
- GPU temp/power/VRAM recorded at every summary.

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
