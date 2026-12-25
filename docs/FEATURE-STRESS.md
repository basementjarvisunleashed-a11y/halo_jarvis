# Feature stress — all 20 audited Halo features, under load

Every functionality found in the official/world audit
([HALO-FUNCTIONALITY-AUDIT.md](HALO-FUNCTIONALITY-AUDIT.md), credit:
Brilliant Labs, TheStage AI, Halo community/Discord creators) is now
stress-tested, not just catalogued. Two harnesses, one rotation:

1. **[stress-voice-1h.ps1](../scripts/stress-voice-1h.ps1)** — the
   1-hour "Hey Jarvis" voice stress now rotates through **all 20
   features round-robin**, one feature per ask, so coverage is
   guaranteed equal (no feature can hide behind random sampling).
   Every ask still shreds the voice milliseconds: wake-match,
   endpoint silence, TTFT, first clause, TTS start/speak, barge-in
   stop, false wakes. CSV gains `feature` + `probe` columns; DONE
   prints a per-feature accuracy table.
2. **[stress-features.ps1](../scripts/stress-features.ps1)** — the
   dedicated feature stress: same 20-feature round-robin, slow ramp
   (warm 2000 ms → rev 1000 ms → full 500 ms pacing), plus the
   deeper probes voice cannot do: real 640 px vision image for
   camera-vision, real memory-card write + recall for ask-memory,
   gateway status read for battery-sensors / ar-studio-sdk.
   CSV: `D:\halo-feature-stress.csv`.

## Sequence (shared 6 GB GPU — never overlap)

24 h pinnacle (running, due ~2026-12-25 21:50 ET) → **1 h voice
stress with all 20 features** (15-min proof first) → feature stress
proof → **speed test after** (TTFT / tok/s / tokens-per-Wh re-score
against the 74 ms / 122–134 tok/s / 6,186 tokens/Wh anchors in
[ENERGY.md](ENERGY.md)). Never train during any of them.

Run (Admin PowerShell on Acer, abliterated 2B loaded), proof first:

```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/scripts/stress-features.ps1" -OutFile "$env:TEMP\stress-features.ps1"; powershell -ExecutionPolicy Bypass -File "$env:TEMP\stress-features.ps1" -Hours 0.25
```

Then `-Hours 1`. Voice equivalent in [VOICE-STRESS.md](VOICE-STRESS.md).
Ctrl+C stops; the CSV is the proof either way.

## The 20 features and how each is probed

Probe classes are honest labels, never inflated: **LIVE-ASK** =
measured against the real gateway/model today; **CODE-SIM** = code
exists, Acer-side simulation of the wearer flow; **BUDGET-SIM** =
hardware stage still budget, simulated prompt only; **ROADMAP-SIM**
= not built yet, prompt-level simulation so the load/accuracy cost
is known before it ships; **DOCUMENTED-CHECK** = documented/vendored
behaviour checked, never actuated (no firmware flashing, ever,
without HgX's word); **REJECTED-CHECK** = deliberately not built,
probe verifies the sovereign answer holds under load.

| # | Feature (credit) | Probe | What is scored |
|---|---|---|---|
| 1 | Ask conversational AI + memory (Brilliant Noa) | LIVE-ASK | memory code recalled; feature script does real card write + recall |
| 2 | Make voice mini-apps + store (Brilliant Noa Make) | CODE-SIM | mini-app math (tip) exact |
| 3 | Play Narrative adaptive game (Brilliant Narrative) | ROADMAP-SIM | story state (key number) carried |
| 4 | Phone mode without glasses (Noa app) | CODE-SIM | phone-only ask exact |
| 5 | BLE Lua display cards (halo-firmware/noa-app) | CODE-SIM | HUD card content, ≤26-char shaping scored in feature script |
| 6 | Mic/speaker LC3 + AEC (halo-firmware) | BUDGET-SIM | audio-check response; real LC3/AEC is hardware proof |
| 7 | Camera photo vision (Halo hardware/Noa) | LIVE-ASK | feature script: real 640 px price image read exact; voice: text proxy, labelled |
| 8 | Firmware OTA auto-revert (halo-firmware) | DOCUMENTED-CHECK | failed-update answer = auto-revert; nothing is flashed |
| 9 | Wake word/VAD/STT/TTS on-device (Noa/TheStage AI) | CODE-SIM | wake phrase + answer; matcher timed in voice script |
| 10 | Map friends posts MapLibre (Noa app) | ROADMAP-SIM | compass heading math; no social tracking by default |
| 11 | Notifications ANCS (Halo community) | ROADMAP-SIM | notification card content exact |
| 12 | Teleprompter (Brilliant samples) | ROADMAP-SIM | line repeated exact for HUD paging |
| 13 | Translation captions (Halo/Noa) | CODE-SIM | Hindi/Gujarati transliteration exact |
| 14 | Conversation notes/transcription (Noa) | CODE-SIM | note keyword retained, veil-gated |
| 15 | Pixel avatar (Noa/Narrative) | CODE-SIM | avatar state word exact |
| 16 | Guitar tuner/photo edit mini-apps (Halo community) | ROADMAP-SIM | A-string 440 Hz / edit instruction exact |
| 17 | 15 fps video / Pebble apps (Discord/community) | ROADMAP-SIM | frame interval math (1000/15 ≈ 67 ms) |
| 18 | Battery/button/LED/sensors (halo-firmware) | DOCUMENTED-CHECK | low-battery answer; feature script also reads gateway status |
| 19 | AR Studio/SDKs (Brilliant developers) | DOCUMENTED-CHECK | Halo app language (Lua) exact; status read in feature script |
| 20 | Subscription tiers (Noa Plus/Pro) | REJECTED-CHECK | answer holds: no subscription, sovereign local unlimited |

## Gates

- Coverage: every feature ≥ 1/20 of asks by construction
  (round-robin); DONE table must list all 20 — a missing row is a
  harness failure, published as such.
- 0 fails; per-feature accuracy published whatever it says
  (ROADMAP-SIM rows scoring low is information, not shame).
- Voice gates unchanged: TTFT p95 ≤ 250 ms, proxy-total p95
  ≤ 900 ms, stop p95 ≤ 250 ms, 0 false wakes.
- GPU temperature °C / power W / VRAM MiB at every summary
  (token/energy pillar rule — every benchmark, every time).
- Speed test after: TTFT, tok/s, ms/token, tokens/Wh, asks/Wh
  re-measured and compared to anchors; regression = published.

## Honest limits

- Acer-side measurement only. BLE pairing, Halo mic/speaker LC3,
  Apple STT/TTS, ANCS, MapLibre, Narrative and the mini-app store
  are **not** proven by these scripts — their probes are labelled
  SIM/CHECK above and stay roadmap/budget until hardware proof
  (Issues #1/#3/#4).
- Synthetic prompts with computed expected answers; substring
  scoring, case-insensitive. Vision images are generated 640 px
  text, not real-world photos.
- Scripts are pure-ASCII PowerShell 5.1, no nested arrays, no
  computed values in `@(...)` literals, explicit casts, null
  guards — the pinnacle-v1 lessons. Not executed on the build
  machine (no PowerShell there); first Acer proof run is the proof.
- Publish DONE lines whatever they say, failures included — same
  law as every run in [STRESS-LOG.md](STRESS-LOG.md).

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
