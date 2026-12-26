# TRAINING MONTH — one month training the resident model, nightly

HgX order (2026-12-25): *"i want to train the model for the next month"* —
after the 1-hour Hey Jarvis voice stress, train all night, then keep
training nightly for a month. This is the programme. Everything on
GitHub, open source, full transparency, failures included.

Base kit and exact Unsloth settings: **[TRAINING.md](TRAINING.md)**.
Energy method: **[ENERGY.md](ENERGY.md)**. This doc is the calendar,
the gates, and the proof discipline around them.

## The rules that do not move

- **Resident model only:** Huihui Qwen3.5-2B **abliterated** Q4_K_M on
  the RTX 2060 (6 GB). Abliterated-only on GPU, speed first, resident
  2B stays at least one month — this programme *is* that month.
- **No downloads, no other models.** Bigger models stay simulations
  ([MODEL-SIMULATIONS.md](MODEL-SIMULATIONS.md)). If Unsloth Studio
  demands base-weight/HF downloads: **STOP**, publish it, do not fetch.
- **Never train during stress or serving.** One GPU: stress, serving,
  and training never overlap. Sequence stays: 24 h pinnacle → 1 h voice
  stress (all 20 features) → feature stress proof → speed test →
  **then** training night 1.
- **Adapters, never overwrite.** Every night saves a separate adapter
  on D drive (`D:\halo-training\adapter-YYYYMMDD\`). The resident GGUF
  is untouched. A merged/exported GGUF is always a separate file.
- **No swap without gates + HgX's explicit word.** A better loss curve
  earns nothing. Only the eval gates below, passed in public, plus his
  word, can promote an adapter to resident.
- **Short answers are the speed training.** Dataset answers ≤55 chars,
  HUD ≤26, one sentence, no thinking, 64-token cap. Faster = fewer
  tokens out = fewer ms and fewer watt-hours per answer.

## Baseline we must beat (measured, not promised)

Pinnacle v2 15-min proof, 2026-12-24: **959 asks / 0 fails, 64%
accuracy, median 198 ms, p95 715 ms.** Weak: translation 4.2%,
bench-unit 11.5%, document 37.7%, family-time 43.8%. Strong:
memory/JSON/ambiguous 100%, vision-label 89.5%, vision-price 84.4%.
Speed/energy anchors: TTFT ~74 ms median direct, decode 122–134
tok/s (7.5–8.2 ms/token), ≈6,186 tokens/Wh, ≈82 asks/Wh,
≈12.2 Wh per 1,000 asks (GPU-only, monitor-reported — [ENERGY.md](ENERGY.md)).
24-hour pinnacle final numbers replace the accuracy baseline when its
DONE line is published; the gates below do not soften either way.

## The month at a glance

Window: **night 1 = first night after the voice/feature/speed
sequence finishes** (expected 2026-12-26), then **30 nights** to
≈2027-01-25. Dates shift if the stress sequence shifts; the order
never does.

| Week | Theme | Dataset move | Eval focus |
|---|---|---|---|
| 1 | Weak-spot repair | Kit v2 as-is (9,633: 8,670 train / 963 val) | Translation, bench-unit, document, family-time |
| 2 | Voice + HUD manners | + wake/endpoint/stop phrasing, HUD ≤26, one-sentence voice, Hindi/Gujarati captions | Voice-stress ms stages, false wakes, answer shape |
| 3 | Memory, tools, modes | + memory-card recall, promise radar, exact `TOOL:` lines, rea/bench/stack/drill/family/compass | Memory/JSON/TOOL exactness, veil no-capture |
| 4 | Hardening + graduation | + safety/uncertain/injection, ambiguous, real-life family/bench/errand mixes | Full pinnacle + real-life mix, graduation gate |

Dataset changes are generated deterministically (computed/dictionary
answers, no model-generated answers, no duplicates), versioned in
`training/` with manifest + SHA-256, and published **before** the night
that trains on them. Held-out val is never trained on.

## Nightly cycle (every night, same shape)

1. **Pre-flight (typed paste, Acer):** confirm no stress/serving on the
   GPU, dataset counts on D drive match the manifest, GPU temp/power/
   VRAM noted. Any mismatch: stop, publish, fix first.
2. **Smoke (night 1 and any dataset/settings change):** 100 steps.
   Loss falls, no OOM, adapter saves — or the night ends there,
   published as a failed night.
3. **Train:** LoRA 16-bit, language model, context 2048, batch 2×4=8,
   LR 1e-4 cosine, rank 16 / alpha 32 (exact settings in
   [TRAINING.md](TRAINING.md)). Week 1 full run = 2 epochs = 2,168
   steps; later nights continue from the best gated adapter or restart
   from base — the choice and reason are logged that night, never
   silent. OOM fallback order: batch 2→1 (accumulation 8), then
   context 2048→1024; record which was used.
4. **Record the night:** steps, wall time, start/end loss, GPU temp °C,
   power W, VRAM, cumulative Wh, tok/s if reported. Token/energy
   pillar: no training number ships without its energy number.
5. **Morning reload:** resident model back up, gateway ask + vision
   warmup + OCR 5/5 spot check before the day starts. Training never
   leaves the house brain down.

## Weekly eval (end of weeks 1–4, same harness every time)

Export/merge the week's best adapter to a **separate** Q4_K_M GGUF,
load temporarily, run in order, publish whatever it says:

1. Gateway ask + deep vision warmup + OCR gate 5/5 — no regression.
2. **Pinnacle 15-min proof** (`-Hours 0.25`), scored per category.
3. **Speed test re-score:** TTFT, tok/s, ms/token vs anchors.
4. **Energy re-score:** tokens/Wh, asks/Wh, Wh per 1,000 asks,
   GPU W/°C/VRAM at every summary.
5. Spot checks: HUD ≤26 chars, exact `TOOL:` line, memory recall,
   veil no-capture, secret/spend refusal, blurry = uncertain.

## Gates — speed and energy are pass/fail, not decoration

An adapter is **promotable** only if every line passes:

| Gate | Bar | Baseline |
|---|---|---|
| Fails | **0** | 0 |
| Overall accuracy | **≥ 75%** | 64% |
| Translation (Hindi/Gujarati) | **≥ 50%** | 4.2% |
| Bench-unit | **≥ 50%** | 11.5% |
| Document | **≥ 60%** | 37.7% |
| Family-time | **≥ 65%** | 43.8% |
| Vision-price | **≥ 84%** (no regression) | 84.4% |
| Median complete answer | **≤ 250 ms** | 198 ms |
| p95 complete answer | **≤ 800 ms** | 715 ms |
| TTFT median | **≤ 100 ms** | ~74 ms |
| Decode | **≥ 110 tok/s** (≤ ~9.1 ms/token) | 122–134 tok/s |
| Token/energy | **≥ 5,500 tokens/Wh** and **≥ 70 asks/Wh** | ≈6,186 / ≈82 |
| Energy per 1,000 asks | **≤ 15 Wh** | ≈12.2 Wh |
| GPU during eval | temp/power/VRAM recorded; sustained temp **≤ 75 °C** | 52–58 °C stress |
| OCR gate | **5/5** | 5/5 |

Accuracy bought with speed or energy is a **fail**: a smarter adapter
that answers slower or hotter does not ship. Weekly bars ratchet only
upward (week 4 graduation = table above on pinnacle **and** a
real-life mix); a failed week keeps the resident model, publishes the
failure with per-category numbers, and the next week attacks the named
weak category — dataset or LR change, logged before retraining.

**Graduation (end of month):** full gates green + 24 h pinnacle on the
candidate + HgX's explicit word → adapter build becomes resident, old
GGUF kept on D drive for instant rollback. Anything less: resident
stays, month report publishes the honest final table, next month is
HgX's call.

## Transparency, nightly

- Nightly log line in [STRESS-LOG.md](STRESS-LOG.md) / benchmarks:
  date, adapter path, dataset version + SHA, steps, loss, wall time,
  GPU °C / W / VRAM / Wh, smoke result, failures.
- Weekly eval table on README main page + website, pass or fail,
  per-category, with speed + energy columns beside accuracy.
- Discussion thread updated weekly; daily failures review reads the
  training failures too, so a bad night is never repeated blind.
- Rollback is always one reload of the untouched resident GGUF.

## Honest limits

Language LoRA does not train the vision encoder — OCR stays the 640px
Acer gate. STT/TTS, BLE pairing, embeddings/MCP are code/hardware, not
dataset-fixable. Training wall time and training Wh on the 6 GB card
are **unmeasured until night 1**; this programme labels them budget,
then publishes the measured numbers. No adapter, eval, or swap is
claimed done in this doc — it is the plan and the gates, dated
2026-12-25, and the proof lands night by night.
