# TRAINING NIGHT 1 — run 1 live, hard-v3 queued for run 2

HgX order (2026-12-26 ~00:30 ET): *"i wanna do alot more training, can
we do an all night training"* — *"and put it on git hub"*. Programme:
[TRAINING-MONTH.md](TRAINING-MONTH.md). Kit/settings:
[TRAINING.md](TRAINING.md). This doc is night 1's record and the
all-night plan, with honest status.

## Run 1 — started 2026-12-26 ~00:27 ET (Acer, Unsloth Studio)

Project `halo-jarvis-lora`. Exact configuration as set on the Train
screen before Start:

| Setting | Value |
|---|---|
| Model | Huihui Qwen3.5-2B **abliterated** Q4_K_M (resident model only) |
| Method | LoRA 16-bit, rank/alpha 16, dropout 0, all-linear targets |
| Dataset | `train.jsonl` — 8,670 rows (kit v2) |
| Eval file | `val.jsonl` — 963 held-out rows, never trained on |
| Format | ChatML, packing on, assistant-completions-only |
| Steps | 2,168 = 2 epochs at batch 8 (1,084 steps/epoch with packing) |
| Batch | 2 × 4 gradient accumulation = 8 |
| Context | 2,048 |
| Learning rate | 1e-4, Linear schedule, warmup steps raised 3 → 30 |
| Optimizer | AdamW 8-bit |
| Checkpoints | save every 30 steps, keep 2 |
| Eval cadence | every 0.1 (10% of run) |
| Memory | Unsloth grad checkpointing, prefetch depth 2, offload Auto |

Before Start, Unsloth itself had to be repaired: its update failed
because its own backend Python still held the managed environment
("Installation failed: The managed Python environment is still in
use", app 0.1.942-beta). The stale processes were killed, winget
confirmed the installed package current, and the Train tab reopened
with the resident model selected. No model was downloaded; the
resident GGUF is untouched and the adapter saves separately.

## First live numbers — Current Run screenshot, 2026-12-26 00:30 ET

| Metric | Value |
|---|---|
| Step | 3 / 2,168 |
| Loss | 1.6228 |
| Learning rate | 6.67e-6 (still in warmup) |
| Grad norm | 5.971 |
| Elapsed | 2m 7s |
| Pace | 0.06 steps/s |
| Tokens | 48,411 |
| **ETA (Unsloth estimate at step 3)** | **9h 27m 47s** |
| GPU | 100% util, 83 °C, 74.73 W |
| VRAM | 4.95 / 6 GiB |
| Offload | 15/24 layers on system RAM (prefetch depth 2) |

**Run 1 alone is the all-night training.** At the step-3 pace it
finishes roughly **10:00 ET on 2026-12-26**. That ETA is Unsloth's
estimate from the first three steps — pace may change as warmup ends
and packing settles, in either direction. The 15/24 layer offload to
system RAM is why a 2B LoRA on a 6 GB card runs at 0.06 steps/s:
the card is full (4.95/6 GiB, 100% util) and part of the model
commutes from RAM. Nothing is wrong; it is simply a long night.
There is no same-night chaining — a second run cannot start until
run 1 lands and is evaluated.

## The chain, adjusted to the measured pace

1. **Night 1 (running):** run 1 as above, 2 epochs on kit v2.
   Morning: record steps, wall time, start/end loss, GPU °C / W /
   VRAM, cumulative Wh (token/energy pillar — no training number
   ships without its energy number).
2. **Eval gate before anything else:** export/merge the adapter to a
   **separate** Q4_K_M GGUF, load temporarily, gateway ask + vision
   warmup + OCR 5/5, then the pinnacle 15-min proof. Pass requires
   0 fails, overall accuracy **≥ 75%** (baseline 64% pinnacle v2;
   24-hour final was 66.8%), median **≤ 250 ms**, plus the
   per-category bars in [TRAINING.md](TRAINING.md). Publish pass or
   fail. **No swap without the gate and HgX's explicit word.**
3. **Run 2 (following night, or after run 1 + eval):** continue from
   the run-1 adapter at LR **5e-5** on the hard-v3 set below —
   weak-category weight where the 24-hour stress actually failed,
   instead of more epochs memorising easy rows.
4. **Run 3 (if the night allows):** fresh generated variants in the
   same weak categories, never the val sets. Both val files stay
   held out or the gate is theatre.

## Hard-v3 dataset — generated for run 2 (this commit)

`training/generate_hard_v3.py` (deterministic, seed 20261226) →
`training/data/train-hard-v3.jsonl` (7,200) +
`training/data/val-hard-v3.jsonl` (800 held out, ~10% stratified) +
`training/data/manifest-hard-v3.json` (counts + SHA-256).

Weighted at the measured weak spots (24-hour pinnacle, 2026-12-25:
101,593 asks, 66.8%; translation 0/24, bench-unit 12.3%, document
38.5%, family-time 45.8%; memory/JSON 100%, vision-label 91.7%,
vision-price 85.8%):

| Category | Train | Val |
|---|---:|---:|
| translation (Hindi/Gujarati) | 2,520 | 280 |
| bench-unit | 1,440 | 160 |
| document | 1,080 | 120 |
| family-time | 1,080 | 120 |
| price-compare (anti-forgetting) | 540 | 60 |
| memory-json (anti-forgetting) | 540 | 60 |
| **Total** | **7,200** | **800** |

How answers are verified — no hand-typed guesses, no model-generated
answers:

- **Computed:** every bench-unit conversion/electrical/mechanics
  answer, document total/discount/tax, family-time leave-by/date/
  duration/gap/age, and price comparison is calculated by the
  generator from the same numbers printed in the prompt.
- **Dictionary-composed:** translation rows compose fixed
  Hindi/Gujarati dictionaries (roman transliteration, same style as
  kit v2) through sentence templates — need/bring/colour/place/day/
  counting 1–30, fixed everyday phrases, and reverse
  transliteration→English rows.
- **Deduplicated** against `train.jsonl` **and** `val.jsonl` and
  within v3: 8,000 unique prompts, **zero overlap** with either v2
  file, so the v2 val gate stays honest and val-hard-v3 is a second
  untouched holdout.
- **Independently re-verified** by `training/verify_hard_v3.py`,
  which parses prompt text alone and recomputes 4,121 answers
  (conversions, temperatures, P=VI, V=IR, F=ma, torque, Wh,
  leave-by, weekday/date arithmetic, durations, gaps, ages, price
  maths, receipt/bill arithmetic, exact-JSON validity), plus JSON
  validity/schema of all 8,000 lines, duplicate/overlap checks, and
  manifest SHA-256. Result at commit time: **fails=0**.
- Determinism checked: regenerating produces byte-identical files
  (SHA-256 in the manifest).

Honest limits, unchanged: language LoRA does not train the vision
encoder (OCR proof stays the 640px Acer gate); translation rows teach
roman-transliteration Hindi/Gujarati in the kit-v2 style, not native
script; run-1 loss/ETA beyond step 3, final loss, wall time, and
training Wh are **unmeasured until the run lands** and will be
published then, pass or fail.
