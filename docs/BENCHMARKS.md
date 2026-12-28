# Benchmarks — real numbers, dated, reproducible
## 2026-12-23 Acer Nitro (RTX 2060 6GB, i7-10750H, 64GB)
Model Huihui Qwen3.5-2B abliterated Q4_K_M + BF16 mmproj, epic-speed
profile (ctx4096, KV q8_0, flash-attn, MTP, reasoning 0, slots 1,
mlock, temp 0.2, max64). Method + raw runs: unsloth-halo-tuning.md.
| Path | Result | Budget |
|---|---|---|
| Text TTFT (streaming, median) | ~74 ms (66-84) | p95 <1500 ms |
| Decode | ~125-134 tok/s | — |
| Complete short answer | 202-487 ms | <6000 ms |
| Gateway ask end-to-end | 375-413 ms | — |
| Vision OCR 512px via gateway | 5/5, 566-976 ms | TTFT <3000 ms |
| VRAM total | 3.11-3.21 / 6.00 GiB | entirely on GPU |
Known gap: first vision warmup 503 (cold encoder); warmup must include
a vision ask. Mock stress (2026-12-22): 8,252 req, 0 errors, p95 12.65ms
(mock only, not model proof).

## Test suite 2 — 2026-12-23 (gateway path)
- Latency x10 "Say OK": min 234 ms, median 288 ms, max 355 ms.
- Instruction: three-words near-exact (periods added), 17x24=408 correct,
  FR/ES/HI translation correct in one line. JSON exact values, valid.
- Hard OCR (512px boarding-pass style): flight/gate/seat/time correct;
  price "$312.99" read as ".99" — small currency text is the weak spot.
  Mitigation: OCR exception capture at 640px for documents/prices.

## Stress + emulator — 2026-12-23
- GPU stress: 60/60 asks ok, 0 fails, wall 14.5 s, median 179 ms,
  p95 488 ms (vision every 5th), max 596 ms. GPU 37.6->47.7 C,
  VRAM stable ~3.4 GiB. No throttling, no leak.
- REA scenarios: PASS (page shaping, click flow, long-click capture,
  safety rejects, prompt contract).
- Official halo-emulator HUD proof: PASS boot ready page, click
  subscribe+single-click, text answer redraw (256x256 framebuffer).

## Epic 1-hour stress — LIVE (started 2026-12-23 14:49 ET)
Phased: text 0-15m, vision 15-30m, memory 30-45m, mixed 45-60m.
- 14:49:55 text 60 asks 0 fails median 156ms p95 181ms GPU 46.6C 3437MiB
- 14:50:35 text 120 asks 0 fails median 154ms p95 180ms GPU 49.4C 3422MiB
- 14:51:15 text 180 asks 0 fails median 156ms p95 177ms GPU 50.7C 3406MiB
- Unsloth monitor at 51 requests: 0 errors, avg latency 143ms,
  first token 101ms, generation 130 tok/s avg, GPU 50C.
Final report replaces this section when DONE line lands.

## Epic 1-hour stress — FINAL (2026-12-23 14:49-15:49 ET)
4339 asks, 0 fails, median 433ms, p95 512ms, max 663ms.
Text median ~157ms p95 ~179ms; vision p95 ~494ms; memory/mixed p95 ~512ms.
GPU 46.6-58.3C, VRAM ~3.26-3.48GB stable. Abliterated Qwen3.5-2B Q4_K_M.

## Overnight stress — live state 2026-12-23 20:35 ET
Started 17:29 ET, 8h, mixed text/vision every 3rd, 500ms pacing, log D:\halo-stress-overnight.csv.
At 20:35 ET: **14,400 asks, 0 fails, median 164ms, p95 507ms, GPU ~55C, VRAM ~3.2GB.**
Plain English: ask Jarvis over and over all night to prove no crash, no slowdown, no overheat. Half answered faster than a blink.
Why: glasses need an always-on brain you can trust 24/7. Future: real-life 24/7 stress (docs/REAL-LIFE-STRESS.md), then installer, then hardware proof.

## Overnight 8h stress — FINAL (2026-12-23 17:29 to 2026-12-24 01:29 ET)
**37,130 asks, 0 fails, median 163ms, p95 503ms, max 4682ms.** GPU 52-58C, VRAM ~3.2GB stable, no degradation (hourly median 172→163ms). Mixed text/vision every 3rd, 500ms pacing, log D:\halo-stress-overnight.csv.
Plain English: asked all night, never crashed, never slowed, never overheated. Always-on brain proven.
Next: real-life 24/7 stress, installer, hardware proof.

## Real-time test — 2026-12-24 19:49 ET (Acer, latest build installed)
- text 458ms :: Ottawa
- math 224ms :: 81
- hindi 239ms :: Namaste
- vision 1512ms :: HALO JARVIS.49 (price $5 dropped — known small-currency OCR weak spot, honest)
- memory card recall OK, persisted D:\halo-jarvis\memory.json
- GPU 59.2C, 3086 MiB, tier epic-2b, engineering 15/15, boot button installed

## P0 fixes shipped 2026-12-24 (gateway, tests 45 green)
Vision OCR: 640px enforced advice + OCR exact suffix + currency guard (malformed .49 flagged ocr_uncertain, never guessed). Answer-shape: one-word/number/OK/one-line enforced in code. Deep warmup generates text+vision. Boot auto-load + VRAM gate + proof ask. Acer re-proof pending install.

## Failed pinnacle stress attempts — transparent (2026-12-24)
Attempt 1-3 failed PowerShell array precedence / type bugs in bench-unit generator (op_Multiply/op_Addition, null conv). Model/gateway healthy (54 req 0 errors 298ms). Script rewritten slow-ramp. Failures published, not hidden.

## Pinnacle stress v2 — slow ramp rewrite (2026-12-24)
Script + docs/PINNACLE-STRESS.md rewritten clean after v1 failures above.
Ramp: warm 2000ms text-only -> rev 1000ms +vision -> full 500ms all
categories + memory proof. Phase caps scale with run length; -Hours 0.25
proof shows all phases, -Hours 24 is the ultimate run. Unique scored
prompts, per-category accuracy, phase column in CSV. No nested arrays, no
computed array literals, explicit casts, null-case guard. NOT yet run on
Acer — numbers publish when DONE line lands, whatever they are.

## Pinnacle v2 start (2026-12-24 20:11 ET)
15-min proof started clean: warm 2000ms -> rev 1000ms, 56 req 0 errors, avg 305ms, 121 tok/s, text first token ~101ms, vision ~580ms, GPU 50C VRAM 3.17/6. 24h follows clean DONE.

## Pinnacle v2 15-min proof FINAL (2026-12-24 20:11-20:26 ET)
DONE asks 959 fails 0 skipped 0 accuracy 64% median 198ms p95 715ms max 1270ms unique 942. Weak: translation 4.2%, bench-unit 11.5%, document 37.7%, family-time 43.8%. Strong: memory/json/ambiguous 100%, vision-label 89.5%, vision-price 84.4%. Old v1 errors above retained transparently.

### Plain English
959 questions in 15 min, none crashed. Half answered in 198ms. 64% correct overall: perfect memory/JSON, good reading labels/prices, weak Hindi/Gujarati translation and unit conversions. Speed proven, accuracy gaps named.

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

