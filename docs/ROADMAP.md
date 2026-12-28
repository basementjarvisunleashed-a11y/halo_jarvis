# Halo Jarvis — Entire Roadmap

Updated 2026-12-25. 100% transparent: **solved** means proven and linked,
**working on now** means in motion, **future** means roadmap — never dressed
up as done. Failures are published in [STRESS-LOG.md](STRESS-LOG.md) and
reviewed daily so they do not repeat.

## Pillars (measured for life)

1. **Speed** — TTFT, median/p95, ms/token, voice latency to the millisecond.
2. **Token / Energy** — tok/s, tokens/Wh, GPU W / °C / VRAM, Wh per 1,000 asks
   ([ENERGY.md](ENERGY.md)). No number ships alone.
3. **Accuracy** — scored stress, per-category, weak spots named.
4. **Sovereignty** — local abliterated model, tailnet-only, no cloud brain,
   no subscription rationing, unlimited local memory.
5. **Transparency** — every stress test, failure, and gap on GitHub + website.

## ✅ Solved / proven

- Resident brain: Huihui Qwen3.5-2B **abliterated** Q4_K_M + vision, entirely
  on RTX 2060 GPU in Unsloth, epic-speed profile (4096 ctx, q8_0 KV, MTP on,
  thinking off, 64-token cap). TTFT ~74 ms median, ~122–134 tok/s.
- Gateway on Acer: loopback + Tailscale Serve sole door, scoped hashed
  tokens, timed grants, approval tiers, fail-closed exec, audit/redaction,
  binary/chunked photo, idempotent DAG tasks + push feed, indexed search.
- Unlimited persistent memory cards (veil-gated, D-drive JSON), answer-shape
  enforcement, OCR 640px + currency guard, deep text+vision warmup.
- 100 tools catalog: 29 LIVE · 18 CODE · 25 NEW (unit-tested) · 28 ROADMAP
  ([100-TOOLS.md](100-TOOLS.md)); gateway model-callable tools: 27.
- iOS / iPad / Apple Watch build-out in code + "Hey Jarvis" wake-word design
  and state machine ([IOS-APP.md](IOS-APP.md), [WAKE-WORD.md](WAKE-WORD.md)).
- Voice latency budget to the ms: ≈810 ms p50 / ≈1,630 ms p95 end-of-speech
  → Jarvis speaks, measured anchors labelled ([LATENCY-MS.md](LATENCY-MS.md)).
- Token/Energy pillar measured: ≈6,186 tokens/Wh, ≈82 asks/Wh,
  ≈8.2 ms/token at 122 tok/s, 71 W, 57 °C.
- Official Brilliant firmware + Noa vendored with provenance; MuseLink
  engineering extracted (MIT); 13 platforms documented, same gateway code.
- Emulator HUD proof; gateway tests green (51).
- Stress proven: epic 1 h 4,339/0, overnight 8 h 37,130/0, pinnacle
  15-min 959/0 at 64%, **pinnacle 24 h FINAL 101,593/0 at 66.8%,
  median 197 ms, p95 745 ms** (triple-verified). Failed v1 published.

## 🔨 Working on now (updated 2026-12-27)

- **Pinnacle v2 ultimate 24-hour stress — FINAL** 2026-12-25 ~21:50 ET:
  101,593 asks / 0 fails / 0 skipped, 66.8% accuracy, median 197 ms,
  p95 745 ms, max 6,612 ms, 99,604 unique prompts, GPU 55 °C/45 W final
  (86.5 °C peak), 1,262.6 Wh. Per-category in STRESS-LOG/BENCHMARKS.
  DONE line published whatever it says.
- **Hey Jarvis 1-hour voice stress** — built, queued next, now:
  wake → endpoint → TTFT → first clause → TTS → stop/barge-in, ms by ms,
  GPU temp/power/VRAM ([VOICE-STRESS.md](VOICE-STRESS.md)). 15-min proof first.
- **Training kit v2** — 9,633 examples (8,670 train / 963 val) targeting weak
  spots: Hindi/Gujarati translation, bench units, documents, family-time,
  HUD/voice short answers, memory/tools, safety/uncertain, modes
  ([TRAINING.md](TRAINING.md)). Speed training: short answers, fewer tokens.
  Waits until stress finishes — one GPU. No swap without eval gate + HgX word.
- Daily failures review routine: GitHub failures memorized so they never repeat.
- Website + main GitHub kept current: stress, energy, latency, roadmap.

## 🔭 Future

### Next proof gates
- Pinnacle 24 h DONE published (101,593/0, 66.8%) → voice/feature/speed, train.
- Voice stress 15-min proof → full 1 h → publish per-stage p50/p95.
- LoRA training smoke (100 steps) → 2 epochs → eval gate ≥75% overall,
  translation/bench ≥50%, median ≤250 ms, vision-price ≥84%, OCR 5/5.
- P0 Acer re-proof: 20 price images exactness, vision p95, cache_prompt A/B,
  cold-reboot boot button zero-click + model auto-load.

### Hardware (when glasses land)
- Physical Halo pairing → phone text ask → HUD paging → long-click photo
  vision (binary path) → voice loop vs latency budgets (Issues #1/#3/#4).
- Flutter/Xcode compile, TestFlight, Watch signing/complication/WCSession.
- Real mic/BLE/STT/TTS measurements replacing BUDGET rows; echo cancellation.

### Product catch-up + differentiate
- Local STT/TTS voice loop, streaming first-sentence speech, barge-in proof.
- Embeddings/provenance/MCP memory; signed miniapp templates; offline phone tier.
- CI builds (workflow permission) + honest platform proof matrix.
- Latency-adaptive answers, scene diffing, Hindi/Gujarati on-glass proof.
- Real-life 24/7 stress with accuracy scoring ([REAL-LIFE-STRESS.md](REAL-LIFE-STRESS.md)).
- 100 epic features ([100-EPIC-FEATURES.md](100-EPIC-FEATURES.md)),
  100 future-proof ([100-FUTURE-PROOF.md](100-FUTURE-PROOF.md)),
  top features from world ([TOP-FEATURES-FROM-WORLD.md](TOP-FEATURES-FROM-WORLD.md)).
- Bigger models: simulations only for now; resident abliterated 2B stays
  at least one month, abliterated-only on GPU, speed first
  ([MODEL-SIMULATIONS.md](MODEL-SIMULATIONS.md), [BIGGER-MODELS.md](BIGGER-MODELS.md)).

### Never
- Cloud brain by default · Funnel exposure of gateway · exec on by default ·
  secrets in git · "perfect/done" without proof · repeated-question stress
  dressed as intelligence.

## Stress tests — all of them

Full chronological log with failures: [STRESS-LOG.md](STRESS-LOG.md).

| Test | Asks / fails | Median | p95 | Accuracy |
|---|---:|---:|---:|---|
| Epic 1-hour (2026-12-23) | 4,339 / 0 | 433 ms | 512 ms | endurance |
| Overnight 8-hour (2026-12-23→24) | 37,130 / 0 | 163 ms | 503 ms | endurance |
| Pinnacle v2 15-min scored (2026-12-24) | 959 / 0 | 198 ms | 715 ms | 64% |
| Pinnacle v1 attempts 1–3 | script bugs | — | — | FAILED, published |
| Pinnacle v2 24-hour FINAL | 101,593/0 | 197 ms | 745 ms | 66.8% |
| Hey Jarvis voice 1-hour | queued next | per-stage | per-stage | gate ≥90% |

@basementjarvisu · basementjarvisunleashed@gmail.com

### Dec 27 update — trained model, run 2, grading

- Trained LoRA (run 1): pinnacle 1h **3,509/0, 84.4%**; voice 1h **967/0,
  75.5%**, proxy 716/873 ms, 0 false wakes; feature 15m **939/0, 74.7%**,
  complete 225/480 ms. Weak: document 30.7%, phone/firmware/wake 0%,
  map ~21%, video ~15%.
- Hard-v4 dataset 2,400/300 built from those failures (no Hindi/Gujarati).
- Training run 2 stopped step **165/300**, loss 0.0000, eval rising —
  overfit caught; checkpoint-150 exported Q8_0, loaded 4.1k, VRAM ~2.9 GiB.
- **Now:** pinnacle 15m grade running (19:37 ET, seed 1798400232), then
  voice/feature re-probe + speed/energy re-score. No swap without gate +
  HgX word. Physical Halo pairing/voice still the ballgame.

