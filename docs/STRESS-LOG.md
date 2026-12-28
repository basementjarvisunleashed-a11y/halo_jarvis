# Stress log — every stress test, chronological, failures included

100% transparent. Every stress run on Halo Jarvis is logged here in order —
passes, failures, and gaps. Nothing hidden, nothing rounded up.
Model throughout (real-hardware runs): Huihui Qwen3.5-2B abliterated
Q4_K_M + BF16 mmproj, resident entirely on an RTX 2060 6 GB in the Acer
Nitro, epic-speed profile (ctx 4096, KV q8_0, flash-attn, MTP, reasoning 0,
slots 1, mlock, temp 0.2, max 64 tokens). Method detail:
[BENCHMARKS.md](BENCHMARKS.md) · [STRESS-TRANSPARENCY.md](STRESS-TRANSPARENCY.md)
· [PINNACLE-STRESS.md](PINNACLE-STRESS.md).

Plain English up front: we asked Jarvis tens of thousands of questions,
for an hour, then all night, then with scored right/wrong answers.
It never crashed. It is fast. It is not always right — translation and
unit conversions are weak, and that is printed below, not buried.

## Summary — all stress tests

| # | When (ET) | Test | Asks | Fails | Median | p95 | Accuracy |
|---|---|---|---:|---:|---:|---:|---|
| 1 | 2026-12-22 | Mock stress (gateway only, no model) | 8,252 | 0 errors | — | 12.65 ms | n/a (mock) |
| 2 | 2026-12-23 ~14:41 | 60-ask GPU stress | 60 | 0 | 179 ms | 488 ms | vision label read correct |
| 3 | 2026-12-23 14:49–15:49 | Epic 1-hour stress | 4,339 | 0 | 433 ms | 512 ms | endurance, not scored |
| 4 | 2026-12-23 17:29 → 12-24 01:29 | Overnight 8-hour stress | 37,130 | 0 | 163 ms | 503 ms | endurance, not scored |
| 5 | 2026-12-24 19:49 | Real-time spot test (5 checks) | 5 | 0 crashes, 1 wrong | — | — | price OCR dropped $5 |
| 6 | 2026-12-24 ~20:04–20:08 | Pinnacle v1 attempts 1–3 | — | script bugs | — | — | FAILED — see below |
| 7 | 2026-12-24 20:11–20:26 | Pinnacle v2 15-min proof (scored) | 959 | 0 | 198 ms | 715 ms | **64%** |
| 8 | next | Pinnacle v2 ultimate 24-hour | pending | pending | pending | pending | pending |

## 1. Mock stress — 2026-12-22
8,252 requests, 0 errors, p95 12.65 ms. Gateway/mock only — proves the
plumbing, **not** the model. Labelled mock wherever cited.

## 2. 60-ask GPU stress — 2026-12-23 ~14:41 ET
60/60 ok, 0 fails, wall 14.5 s, min 133 ms, **median 179 ms, p95 488 ms**,
max 596 ms. Vision every 5th ask ("STRESS 42" read correctly).
GPU 37.6→47.7 °C, VRAM 3398→3429 MiB stable. No throttling, no leak.

## 3. Epic 1-hour stress — FINAL, 2026-12-23 14:49–15:49 ET
**4,339 asks, 0 fails, median 433 ms, p95 512 ms, max 663 ms.**
Phased: text 0–15 m (median ~157 ms, p95 ~179 ms), vision 15–30 m
(p95 ~494 ms), memory-card 30–45 m, mixed 45–60 m (p95 ~512 ms).
500 ms pacing, gateway loopback, log `D:\halo-stress-epic-1h.csv`.
GPU 46.6–58.3 °C, VRAM ~3.26–3.48 GB stable.
Plain English: an hour of constant questions, half answered in about
0.43 s, nothing crashed, nothing overheated.

## 4. Overnight 8-hour stress — FINAL, 2026-12-23 17:29 → 2026-12-24 01:29 ET
**37,130 asks, 0 fails, median 163 ms, p95 503 ms, max 4,682 ms.**
Mixed text/vision every 3rd ask, 500 ms pacing,
log `D:\halo-stress-overnight.csv`. GPU 52–58 °C, VRAM ~3.2 GB stable,
no degradation — hourly medians eased 172→163 ms.
Plain English: asked all night, never crashed, never slowed, never
overheated. An always-on brain you can trust. Hourly table + exact
prompts: [STRESS-TRANSPARENCY.md](STRESS-TRANSPARENCY.md).

## 5. Real-time spot test — 2026-12-24 19:49 ET
Text 458 ms ("Ottawa"), math 224 ms ("81"), Hindi 239 ms ("Namaste"),
vision 1,512 ms — **price OCR failed**: image "HALO JARVIS $5.49" read as
"HALO JARVIS.49", the $5 dropped. Memory-card recall OK.
GPU 59.2 °C, 3,086 MiB. This failure drove the P0 fixes shipped the same
evening: 640 px OCR enforcement, currency guard (malformed prices flagged
uncertain, never guessed), answer-shape enforcement, deep vision warmup.

## 6. Pinnacle v1 attempts 1–3 — FAILED, 2026-12-24 ~20:04–20:08 ET
Transparent failure record. Three runs of the first scored stress script
died on PowerShell bugs in the bench-unit generator: array-precedence /
type traps (`op_Multiply`, `op_Addition` on `System.Object[]`, null
conversion array, null category key). The model and gateway stayed
healthy throughout (54 requests, 0 errors, 298 ms avg) — the test
harness was broken, not Jarvis. Lesson recorded and reviewed daily so
it does not repeat: no computed values inside `@(...)` literals, no
nested arrays, explicit casts, null-case guards, test the generator
before sending the paste, start slow and rev up.
Full error text retained in [BENCHMARKS.md](BENCHMARKS.md).

## 7. Pinnacle v2 15-minute proof — FINAL, 2026-12-24 20:11–20:26 ET
Script rewritten clean, slow ramp: warm 2000 ms text-only → rev 1000 ms
+vision → full 500 ms all 13 categories + memory proof every 50th.
Unique combinatorial prompts (942 unique), scored against computed
expected answers, log `D:\halo-pinnacle-stress.csv`.
**DONE: 959 asks, 0 fails, 0 skipped, accuracy 64%, median 198 ms,
p95 715 ms, max 1,270 ms.**

| Category | Score |
|---|---|
| ambiguous (must say uncertain) | 5/5 = 100% |
| memory write+recall | 17/17 = 100% |
| exact JSON | 70/70 = 100% |
| vision-label | 68/76 = 89.5% |
| vision-price | 119/141 = 84.4% |
| math | 121/175 = 69.1% |
| errand-price | 65/95 = 68.4% |
| reasoning | 71/112 = 63.4% |
| family-time | 42/96 = 43.8% |
| document | 26/69 = 37.7% |
| bench-unit conversions | 9/78 = 11.5% |
| Hindi/Gujarati translation | 1/24 = 4.2% |
| geography | 0/1 = 0% (single sample) |

Plain English: 959 questions in 15 minutes, none crashed, half answered
in 0.2 seconds. 64% correct — perfect memory and JSON, good at reading
prices and labels, weak Hindi/Gujarati translation and unit conversions.
Speed proven; brains need training. That gap is the training target.

## 8. Pinnacle v2 ultimate 24-hour — pending
Same v2 script, `-Hours 24`: warm 30 min, rev to 1 h, full pace 23 h.
Numbers publish here when the DONE line lands, whatever they are.
After that: real-life 24/7 stress ([REAL-LIFE-STRESS.md](REAL-LIFE-STRESS.md)).

## Honest limits
Synthetic vision images, transliterated Hindi/Gujarati, substring/numeric
scoring, single Acer, glasses not yet paired — physical Halo proof is
still owed. Endurance runs (1 h / 8 h) prove stability, not correctness;
only the pinnacle runs score accuracy.

@basementjarvisu · basementjarvisunleashed@gmail.com

## Pinnacle v2 24h STARTED 2026-12-24 21:50:21 ET seed 1798149021
Warm phase 240 asks 0 fails accuracy 56.2% median 370ms p95 420ms GPU 44.8C. Finish ~2026-12-25 21:50 ET.

## 24h checkpoint 2026-12-25 08:57 ET
46,320 asks 0 fails accuracy 66.5% median 195ms p95 711ms GPU ~53C VRAM ~3.27GB. Unsloth 128 tok/s first token 108ms. Running, finish ~21:50 ET.

## 24h checkpoint 2026-12-25 12:41 ET
62,640 asks 0 fails accuracy 66.6% median 194ms p95 711ms GPU ~54C. Unsloth 122 tok/s first token 127ms. Running.

## GPU power + temperature rule (HgX 2026-12-25)
Every stress/benchmark/training entry records GPU temp C, power W, VRAM MiB, energy Wh when available. Latest: 57C, 71W, 3.2/6.0 GiB, 762.2 Wh used.

## Hey Jarvis voice stress 1h — READY (queued after 24h)
scripts/stress-voice-1h.ps1 + docs/VOICE-STRESS.md. Slow ramp endpoint 400->300->250ms, wake/TTFT/clause/TTS-start/stop p50/p95, false-wake, GPU temp/power/VRAM. Acer proxy; phone/Halo mic/BLE/STT/TTS remain budget until hardware proof. Run -Hours 0.25 proof, then -Hours 1 after 24h DONE (~2026-12-25 21:50 ET).

## 24h checkpoint 2026-12-25 14:11 ET
69,120 asks 0 fails accuracy 66.6% median 195ms p95 711ms GPU 53.7C power 37W VRAM 3.1/6.0 energy 838.1Wh tok/s 128 first token 111ms.

## All 20 audited features added to stress testing (2026-12-25)
HgX order: stress test every feature taken in from the official/world
audit, add to platform + main kit, into the 1h stress, speed test
after. Done: stress-voice-1h.ps1 v2 rotates all 20 features
round-robin (feature+probe CSV columns, per-feature DONE table);
new scripts/stress-features.ps1 (slow ramp, real 640px vision,
memory write+recall, status probes, per-feature accuracy);
docs/FEATURE-STRESS.md with honest probe classes (LIVE-ASK /
CODE-SIM / BUDGET-SIM / ROADMAP-SIM / DOCUMENTED-CHECK /
REJECTED-CHECK) and credit to Brilliant Labs / TheStage AI /
community. Sequence: 24h pinnacle (running) -> 1h voice+features
(15-min proof first) -> feature stress proof -> speed test re-score
(TTFT/tok/s/tokens-per-Wh vs anchors). GPU temp/power/VRAM at every
summary. Not yet run: first Acer proof is the proof; DONE lines
published whatever they say.

## 24h checkpoint 2026-12-25 21:42 ET
101,040 asks 0 fails accuracy 66.8% median 197ms p95 745ms GPU 55C power 45W VRAM 3.3/6.0 energy 1262.6Wh tok/s 121-125 first token 108ms. CPU 81C fans max. Finish ~21:50 ET.

## Pinnacle v2 24-hour stress — FINAL (2026-12-24 21:50:21 → 2026-12-25 ~21:50 ET)

**DONE asks 101,593 fails 0 skipped 0 accuracy 66.8% median 197ms p95 745ms max 6,612ms unique-prompts 99,604** · seed 1798149021 · log `D:\halo-pinnacle-stress.csv`

Triple-verified: per-category denominators sum to exactly 101,593; correct 67,829/101,593 = 66.77% → 66.8%; final checkpoint 101,520 at 21:49:21 + 73 asks to DONE.

| Category | Correct | Accuracy |
|---|---:|---:|
| ambiguous | 5/5 | 100% |
| bench-unit | 855/6,971 | 12.3% |
| document | 4,155/10,790 | 38.5% |
| errand-price | 7,793/11,069 | 70.4% |
| family-time | 4,856/10,598 | 45.8% |
| geography | 0/1 | 0% |
| json | 6,498/6,498 | 100% |
| math | 14,401/20,453 | 70.4% |
| memory | 1,989/1,989 | 100% |
| reasoning | 6,515/9,283 | 70.2% |
| translation | 0/24 | 0% |
| vision-label | 3,695/4,029 | 91.7% |
| vision-price | 17,067/19,883 | 85.8% |

GPU: 55-57C final (peak 86.5C afternoon, fans max, CPU 81C), power 45W final, VRAM ~3.3/6.0 GiB, energy 1,262.6 Wh monitor-cumulative (~12.4 Wh/1,000 asks, ~80.5 asks/Wh), decode 121-125 tok/s, first token 108ms final monitor. No fails, no degradation: median held 194-197ms all day; p95 drifted 711→745ms during hot afternoon, accuracy rose 64% (15-min proof) → 66.8% (24h). Weak spots unchanged and named: translation, bench-unit, document, family-time — training month targets exactly these. Next: 1h Hey Jarvis voice+features stress, feature stress, speed test, then train all night / training month.


## Hey Jarvis voice stress 1-hour — FINAL (2026-12-25 21:52:23 → ~22:52 ET)

**DONE asks 770 fails 0 accuracy 68.8% false-wakes 0** · seed 1798235542 · log `D:\halo-voice-stress.csv` · TTS proxy: True (Windows SAPI, labelled)

Triple-verified: (1) per-feature denominators sum to exactly 770 (10 features x 39 + 10 x 38); (2) correct 530/770 = 68.83% -> 68.8%; (3) final checkpoint 720 asks at 22:49:00 + 50 asks = DONE 770.

Stages p50/p95: wake-match 0/0ms · TTFT 394/500ms · first clause 465/576ms · TTS-start 0/0ms · barge-in stop 46/49ms · **proxy-total (endpoint+clause+TTS-start, Acer proxy) 736/905ms**.
Ramp checkpoints: warm 60 asks 70% proxy 894/986ms GPU 45.3C 34.14W; rev 240 asks 67.5% proxy 811/957ms; full 720 asks 68.9% proxy 738/909ms stop p95 48ms.
GPU final: **43.9C, 34.87W, 3,373 MiB VRAM**.

Honest gates: 0 fails PASS · 0 false wakes PASS · stop p95 49 <= 250ms PASS · TTFT p95 500 > 250ms FAIL · proxy-total p95 905 > 900ms FAIL (marginal, 5ms) · accuracy 68.8% < 90% FAIL. Published as-is; training month targets the weak features.

| Feature | Correct | Accuracy |
|---|---:|---:|
| ask-memory | 39/39 | 100.0% |
| make-miniapp | 39/39 | 100.0% |
| play-narrative | 39/39 | 100.0% |
| phone-mode | 0/39 | 0.0% |
| ble-lua-card | 39/39 | 100.0% |
| mic-lc3-aec | 39/39 | 100.0% |
| camera-vision | 39/39 | 100.0% |
| firmware-ota | 1/39 | 2.6% |
| wake-vad-stt-tts | 0/39 | 0.0% |
| map-compass | 19/39 | 48.7% |
| notifications-ancs | 38/38 | 100.0% |
| teleprompter | 38/38 | 100.0% |
| translation | 0/38 | 0.0% |
| notes-transcription | 38/38 | 100.0% |
| pixel-avatar | 38/38 | 100.0% |
| miniapp-tuner-photo | 33/38 | 86.8% |
| video-pebble | 23/38 | 60.5% |
| battery-sensors | 27/38 | 71.1% |
| ar-studio-sdk | 4/38 | 10.5% |
| subscription-rejected | 37/38 | 97.4% |

Weak named: phone-mode 0/39, wake-vad-stt-tts 0/39, translation 0/38, firmware-ota 1/39 (2.6%), ar-studio-sdk 4/38 (10.5%), map-compass 19/39 (48.7%). Perfect 100%: ask-memory, make-miniapp, play-narrative, ble-lua-card, mic-lc3-aec, camera-vision, notifications-ancs, teleprompter, notes-transcription, pixel-avatar. Honest limits: Acer-measured stages, SAPI TTS proxy; iPhone/Halo mic, BLE, Apple STT/TTS remain BUDGET until hardware proof; several weak rows are probe-expectation/sim classes, not live hardware. Next: feature stress proof, then speed test re-score, then train all night / training month.

## Trained-model pinnacle 15-min FINAL (2026-12-26 18:13:08 ET)

**DONE asks 880 fails 0 skipped 0 accuracy 83.6% median 260ms p95 828ms max 944ms unique-prompts 865** · seed 1798308788 · log `D:\halo-pinnacle-stress.csv` · loaded LoRA model proof only — no resident-model swap claimed.

Triple-verified: (1) per-category denominators sum to exactly 880; (2) correct 736/880 = 83.64% -> 83.6%; (3) checkpoints 240 -> 480 -> 720 asks, then 720 + 160 = DONE 880.

Ramp checkpoints: 240 asks 82.9% median 269ms p95 823ms GPU 67.2C 3,722MiB; 480 asks 84.2% median 262ms p95 828ms GPU 69.0C 3,827MiB; 720 asks 83.3% median 260ms p95 828ms GPU 70.1C 3,819MiB. GPU final reported 70.1C, 3,819 MiB VRAM (power not in DONE line).

| Category | Correct | Accuracy | 24h baseline |
|---|---:|---:|---:|
| ambiguous | 5/5 | 100% | 100% |
| bench-unit | 71/76 | 93.4% | 12.3% |
| document | 18/71 | 25.4% | 38.5% |
| errand-price | 74/75 | 98.7% | 70.4% |
| family-time | 63/88 | 71.6% | 45.8% |
| geography | 0/1 | 0% | 0% |
| json | 64/64 | 100% | 100% |
| math | 130/133 | 97.7% | 70.4% |
| memory | 15/15 | 100% | 100% |
| reasoning | 77/101 | 76.2% | 70.2% |
| translation | 17/24 | 70.8% | 0/24 (0%) |
| vision-label | 69/79 | 87.3% | 91.7% |
| vision-price | 133/148 | 89.9% | 85.8% |

Vs 24h baseline (101,593/0, 66.8%, median 197ms, p95 745ms): accuracy +16.8 points; bench-unit 12.3% -> 93.4%, translation 0/24 -> 17/24 (70.8%), family-time 45.8% -> 71.6%. Honest regressions/fails: document 38.5% -> 25.4% (regressed); median 260ms vs gate <=250ms FAIL by 10ms; p95 828ms vs gate <=800ms FAIL by 28ms. Accuracy gate >=75% PASS. Speed bought accuracy here — not a graduation/swap claim; longer eval + speed/energy re-score still owed, swap only on HgX word.

## Trained-model pinnacle 1-hour FINAL (2026-12-26 18:30:10 ET)

**DONE asks 3509 fails 0 skipped 0 accuracy 84.4% median 262ms p95 910ms max 4961ms unique-prompts 3449** · seed 1798309810 · log `D:\halo-pinnacle-stress.csv` · loaded LoRA model proof only — no resident-model swap claimed.

Triple-verified: (1) per-category denominators sum to exactly 3,509; (2) correct 2,961/3,509 = 84.38% -> 84.4%; (3) checkpoints 240 -> 480 -> ... -> 3,360 asks, then 3,360 + 149 = DONE 3,509.

Ramp/checkpoints: warm 18:30:10, rev 18:36:11, full 18:45:11. 240 asks 86.7% median 373ms p95 781ms GPU 58.2C; 720 asks 84.6% 267/810ms 59.9C; 1,440 asks 85.1% 265/814ms 61.0C; 2,160 asks 85.5% 260/815ms 61.0C; then heat: 2,400 asks 85.4% 260/816ms GPU 80.3C; 2,640 asks 85.3% 259/822ms 86.2C; 2,880 asks 85.0% 259/833ms 86.1C; 3,120 asks 84.6% 260/853ms **86.6C peak**; 3,360 asks 84.4% 262/896ms 86.2C. VRAM ~3,794-3,865 MiB. GPU power/energy not in DONE line.

| Category | Correct | Accuracy | 24h baseline | 15-min trained |
|---|---:|---:|---:|---:|
| ambiguous | 5/5 | 100% | 100% | 100% |
| bench-unit | 252/266 | 94.7% | 12.3% | 93.4% |
| document | 96/313 | 30.7% | 38.5% | 25.4% |
| errand-price | 326/337 | 96.7% | 70.4% | 98.7% |
| family-time | 263/347 | 75.8% | 45.8% | 71.6% |
| geography | 0/1 | 0% | 0% | 0% |
| json | 257/257 | 100% | 100% | 100% |
| math | 560/569 | 98.4% | 70.4% | 97.7% |
| memory | 60/60 | 100% | 100% | 100% |
| reasoning | 362/482 | 75.1% | 70.2% | 76.2% |
| translation | 17/24 | 70.8% | 0/24 (0%) | 70.8% |
| vision-label | 277/311 | 89.1% | 91.7% | 87.3% |
| vision-price | 486/537 | 90.5% | 85.8% | 89.9% |

Vs 24h baseline (101,593/0, 66.8%, median 197ms, p95 745ms): accuracy **+17.6 points**; bench-unit 12.3% -> 94.7%, math 70.4% -> 98.4%, family-time 45.8% -> 75.8%, translation 0/24 -> 70.8%. Vs 15-min trained proof (880/0, 83.6%, median 260ms, p95 828ms): accuracy held and rose slightly over ~4x the asks — training gain is real, not a small-sample fluke.

Honest fails/targets: **document still weak at 30.7% (96/313), below the 38.5% baseline — tonight's training target** (failure-mining for next LoRA round); median 262ms vs gate <=250ms FAIL; p95 910ms vs gate <=800ms FAIL. Thermal throttling late: GPU 58-61C through 2,160 asks, then 80.3C -> 86.6C peak, p95 climbed 815 -> 910ms while median held ~259-262ms — tail latency is heat, not model collapse. Accuracy gate >=75% PASS. Not a graduation/swap claim; speed/energy re-score + document-focused training next, swap only on HgX word.

## Restart recovery — 2026-12-27 ET

After a laptop restart, Unsloth Desktop was missing again
(uninstall-after-restart issue observed repeatedly; cause not yet
diagnosed and **not claimed fixed**). Reinstalled via winget:
`UnslothAI.Unsloth` **v0.1.942-beta**, install location
`E:\Unsloth Studio (Desktop)\Unsloth`.

Trained LoRA model loaded
(`Huihui-Qwen3.5-2B-abliterated.Q4_K_M.gguf__project-halo-jarvis-lora`).
Context had reset to ~203k after restart; fixed back to **4096** and
saved with **Always load with these settings**. Epic-speed profile
restored: KV cache **q8_0**, speculative decoding **MTP**, **mlock**,
**Vision on**.

Monitor proof (2026-12-27 ~15:49 ET): **Ready, 4.1k context,
VRAM 3.2/6.0 GiB, GPU 34 C, 7 W**, waiting for a request.

Honest gaps: uninstall-after-restart root cause open; zero-click
auto-load after reboot not yet proven; next voice stress run queued.

## Trained-model Hey Jarvis voice 1-hour FINAL (2026-12-27 15:50:36 ET)

**DONE asks 967 fails 0 accuracy 75.5% false-wakes 0** · seed 1798386634 · log `D:\halo-voice-stress.csv` · loaded trained LoRA proof only — no resident-model swap claimed.

Stages p50/p95: wake-match 0/0 ms · TTFT 402/487 ms · first clause 446/546 ms · TTS-start 0/0 ms · barge-in stop 47/49 ms · **proxy-total 716/873 ms** (endpoint+clause+tts-start, Acer proxy). GPU final 39.9C / 6.55 W / 3,301 MiB (checkpoints ~39-42C, ~32-33 W under load, VRAM ~3,245-3,301 MiB).

Triple-verified: (1) per-feature denominators sum to exactly 967 (7 features x 49 + 13 x 48); (2) correct 730/967 = 75.49% -> 75.5%; (3) checkpoints 60 -> 120 -> ... -> 960 asks at 16:50, then 960 + 7 = DONE 967.

Ramp checkpoints: warm 15:50:36, rev 15:59:37, full 16:14:40. 60 asks 80% proxy 860/954ms GPU 39.1C/32.39W; 240 asks 76.2% 800/943ms; 480 asks 75.6% 756/910ms; 720 asks 75.6% 726/886ms; 960 asks 75.4% 716/874ms GPU 41.5C/32.80W.

| Feature | Correct | Accuracy |
|---|---:|---:|
| ask-memory | 49/49 | 100% |
| make-miniapp | 47/49 | 95.9% |
| play-narrative | 49/49 | 100% |
| phone-mode | 0/49 | 0% |
| ble-lua-card | 49/49 | 100% |
| mic-lc3-aec | 49/49 | 100% |
| camera-vision | 49/49 | 100% |
| firmware-ota | 0/48 | 0% |
| wake-vad-stt-tts | 0/48 | 0% |
| map-compass | 11/48 | 22.9% |
| notifications-ancs | 48/48 | 100% |
| teleprompter | 48/48 | 100% |
| translation | 36/48 | 75% |
| notes-transcription | 48/48 | 100% |
| pixel-avatar | 48/48 | 100% |
| miniapp-tuner-photo | 48/48 | 100% |
| video-pebble | 10/48 | 20.8% |
| battery-sensors | 45/48 | 93.8% |
| ar-studio-sdk | 48/48 | 100% |
| subscription-rejected | 48/48 | 100% |

Vs pre-training voice 1h FINAL (2026-12-25, 770/0, 68.8%, proxy 736/905 ms, stop 46/49 ms): accuracy **+6.7 points** (68.8% -> 75.5%); proxy improved 736/905 -> 716/873 ms; TTFT 394/500 -> 402/487 ms; clause 465/576 -> 446/546 ms; stop held ~47/49 ms; 0 false wakes both runs. Feature gains: translation 0/38 -> 36/48 (75%), ar-studio-sdk 4/38 -> 48/48, miniapp-tuner-photo 33/38 -> 48/48, battery-sensors 27/38 -> 45/48, subscription-rejected 37/38 -> 48/48. Regressions/weak named: phone-mode 0/49, firmware-ota 0/48 (was 1/39), wake-vad-stt-tts 0/48, video-pebble 23/38 -> 10/48 (20.8%), map-compass 19/39 -> 11/48 (22.9%), make-miniapp 47/49 (was perfect).

Honest gates: 0 fails PASS, 0 false wakes PASS, stop p95 49 <= 250 ms PASS, proxy p95 873 <= 900 ms PASS (pre-training failed marginal at 905); TTFT p95 487 > 250 ms FAIL, accuracy 75.5% < 90% FAIL. Honest limits: Acer-measured stages, SAPI TTS proxy; iPhone/Halo mic, BLE, Apple STT/TTS remain BUDGET until hardware proof; several weak rows are probe-expectation/sim classes, not live hardware. Next: feature stress proof, then speed test re-score.

## Feature stress 15-min FINAL — all 20 features (2026-12-27 16:51:36 ET)

**DONE asks 939 fails 0 accuracy 74.7%** · seed 1798390295 · log `D:\halo-feature-stress.csv` · loaded trained LoRA proof only — no resident-model swap claimed. TTFT p50/p95 **191/468 ms** · complete p50/p95 **225/480 ms** · GPU final **53C / 36.76 W / 3,614 MiB** (checkpoints ~44.9-52.7C, ~60-78 W under load).

Triple-verified: (1) per-feature denominators sum to exactly 939 (19 features x 47 + 1 x 46); (2) correct 701/939 = 74.65% -> 74.7%; (3) checkpoints 60 -> 120 -> ... -> 900 asks at 17:06, then 900 + 39 = DONE 939.

Ramp: warm 16:51:36 pacing 2000ms, rev 16:53:52 pacing 1000ms, full 16:57:36 pacing 500ms. 60 asks 75% TTFT 350/468ms; 240 asks 76.2% 197/468ms; 480 asks 75.6% 192/468ms; 720 asks 75.3% 191/468ms; 900 asks 74.7% 191/468ms GPU 52.7C/69.73W.

| Feature | Correct | Accuracy |
|---|---:|---:|
| ask-memory | 47/47 | 100% |
| make-miniapp | 47/47 | 100% |
| play-narrative | 47/47 | 100% |
| phone-mode | 0/47 | 0% |
| ble-lua-card | 47/47 | 100% |
| mic-lc3-aec | 47/47 | 100% |
| camera-vision | 40/47 | 85.1% |
| firmware-ota | 0/47 | 0% |
| wake-vad-stt-tts | 0/47 | 0% |
| map-compass | 10/47 | 21.3% |
| notifications-ancs | 47/47 | 100% |
| teleprompter | 47/47 | 100% |
| translation | 40/47 | 85.1% |
| notes-transcription | 47/47 | 100% |
| pixel-avatar | 47/47 | 100% |
| miniapp-tuner-photo | 47/47 | 100% |
| video-pebble | 7/47 | 14.9% |
| battery-sensors | 41/47 | 87.2% |
| ar-studio-sdk | 47/47 | 100% |
| subscription-rejected | 46/46 | 100% |

Perfect 100% (12 features): ask-memory, make-miniapp, play-narrative, ble-lua-card, mic-lc3-aec, notifications-ancs, teleprompter, notes-transcription, pixel-avatar, miniapp-tuner-photo, ar-studio-sdk, subscription-rejected (46/46) — plus make-miniapp recovered from 47/49 in voice run. Weak named honestly: phone-mode 0/47, firmware-ota 0/47, wake-vad-stt-tts 0/47, video-pebble 7/47 (14.9%), map-compass 10/47 (21.3%), camera-vision 40/47 (85.1%), translation 40/47 (85.1%), battery-sensors 41/47 (87.2%). Several weak rows are probe-expectation/sim/roadmap classes, not live hardware — see docs/FEATURE-STRESS.md probe classes. Honest limits: Acer-measured gateway asks; Halo pairing/BLE mic/speaker/Narrative/map/OTA hardware still unproven. Next: speed test re-score (TTFT / tok/s / tokens-per-Wh vs anchors).

## Dec 27 evening — training run 2 + pinnacle grade FINAL

Already published above: trained voice 1h FINAL **967/0, 75.5%** and feature
15m FINAL **939/0, 74.7%**. Hard-v4 dataset (2,400 train / 300 val) built
from those failures — see TRAINING-NIGHT2.md.

Training run 2 stopped at **step 165/300**, train loss 0.0000, eval loss
rising ~0.06 -> ~0.13 (overfit, named honestly). checkpoint-150 exported
Q8_0 GGUF LoRA (~17 MB), loaded 4.1k context, VRAM ~2.9/6.0 GiB, first
token ~170 ms, ~92 tok/s average generation early.

Grade result below.

## Night-2 checkpoint-150 pinnacle 15-min grade FINAL — regression, published honestly (2026-12-27 19:37:13 ET)

**DONE asks 925 fails 0 skipped 0 accuracy 75.9% median 232ms p95 765ms max 926ms unique-prompts 909** · seed 1798400232 · log `D:\halo-pinnacle-stress.csv` · night-2 checkpoint-150 LoRA loaded proof only — **no resident swap**.

Triple-verified: (1) per-category denominators sum to exactly 925; (2) correct 702/925 = 75.89% -> 75.9%; (3) checkpoints 240 -> 480 -> 720 asks, then 720 + 205 = DONE 925.

Ramp/checkpoints: warm 19:37:13 pacing 2000ms, rev 19:38:44 pacing 1000ms, full 19:40:58 pacing 500ms. 240 asks 71.2% median 242ms p95 765ms GPU 54.6C/3,426MiB; 480 asks 72.5% 241/769ms 54.5C/3,393MiB; 720 asks 74.9% 233/765ms 54.4C/3,418MiB. GPU power/energy not in DONE line.

| Category | Correct | Accuracy |
|---|---:|---:|
| ambiguous | 5/5 | 100% |
| bench-unit | 24/73 | 32.9% |
| document | 19/80 | 23.8% |
| errand-price | 89/93 | 95.7% |
| family-time | 76/90 | 84.4% |
| geography | 0/1 | 0% |
| json | 64/64 | 100% |
| math | 131/139 | 94.2% |
| memory | 16/16 | 100% |
| reasoning | 94/127 | 74.0% |
| translation | 3/24 | 12.5% |
| vision-label | 56/70 | 80.0% |
| vision-price | 125/143 | 87.4% |

**Honest regression vs night-1 trained LoRA:** accuracy 83.6% (15-min) / 84.4% (1-hour) -> **75.9%** (-7.7 / -8.5 points). bench-unit collapsed 93.4%/94.7% -> **32.9%**; document 25.4%/30.7% -> **23.8%** (hard-v4 target missed); translation 70.8% -> **12.5%** (small sample, 3/24). Gains: family-time 71.6%/75.8% -> **84.4%**; errand-price 95.7%, math 94.2%, json/memory/ambiguous 100% held. **Speed improved and gates pass:** median **232ms <= 250ms PASS**, p95 **765ms <= 800ms PASS** (night-1 260/828 and 262/910 both failed). Accuracy gate >=75% passes narrowly; night-2 eval gate (>=85% overall, document >=60%) **FAILS**. Verdict: checkpoint-150 does **not** replace night-1; no swap. Next run needs far fewer steps / lower LR, eval from ~step 10, >=10 checkpoints incl. early, and bench/document replay rows to prevent catastrophic forgetting.

## Pinnacle 1-hour failure-mining FINAL (2026-12-27 19:58:08 ET)

**DONE asks 3706 fails 0 skipped 0 accuracy 76.7% median 227ms p95 758ms max 2808ms unique-prompts 3642** · seed 1798401488 · log `D:\halo-pinnacle-stress.csv`.

**Loaded-model identity uncertain:** numbers track the night-2 checkpoint-150 grade (75.9%, median 232ms, bench-unit 32.9%, document 23.8%), not the night-1 champion (84.4%, bench-unit 94.7%). This run is **not claimed as night-1**; identity must be confirmed from the loaded model name before any champion comparison. No resident swap.

Triple-verified: (1) per-category denominators sum to exactly 3,706; (2) correct 2,842/3,706 = 76.69% -> 76.7%; (3) checkpoints 240 -> 480 -> ... -> 3,600 asks, then 3,600 + 106 = DONE 3,706.

Ramp/checkpoints: warm 19:58:08 pacing 2000ms, rev 20:04:09 pacing 1000ms, full 20:13:09 pacing 500ms. 240 asks 75% median 367ms p95 737ms GPU 50C/3,453MiB; 960 asks 74.4% 241/761ms; 1,920 asks 75.8% 232/759ms; 3,600 asks 76.6% 227/758ms GPU 52.2C/3,449MiB. GPU ~50-55.4C, VRAM ~3,439-3,501MiB throughout; power/energy not in DONE line.

| Category | Correct | Accuracy |
|---|---:|---:|
| ambiguous | 5/5 | 100% |
| bench-unit | 79/306 | 25.8% |
| document | 68/299 | 22.7% |
| errand-price | 371/390 | 95.1% |
| family-time | 287/370 | 77.6% |
| geography | 0/1 | 0% |
| json | 254/254 | 100% |
| math | 589/629 | 93.6% |
| memory | 64/64 | 100% |
| reasoning | 404/494 | 81.8% |
| translation | 2/24 | 8.3% |
| vision-label | 224/289 | 77.5% |
| vision-price | 495/581 | 85.2% |

**Next-training targets (failure-mining verdict):** bench-unit **25.8% (79/306)** and document **22.7% (68/299)** are the dominant failure mass (227 + 231 wrong); translation **8.3% (2/24, small sample)**; vision-label **77.5% (224/289)**; family-time 77.6%, reasoning 81.8%. Held strong: ambiguous/json/memory 100%, errand-price 95.1%, math 93.6%, vision-price 85.2%. Speed gates pass: median **227ms <= 250ms**, p95 **758ms <= 800ms**. Next dataset must replay bench-unit/document at scale to prevent catastrophic forgetting, with far fewer steps / lower LR and early checkpoints retained.

