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
101,593 asks, 66.8%; bench-unit 12.3%, document 38.5%, family-time
45.8%; memory/JSON 100%, vision-label 91.7%, vision-price 85.8%).

**Hindi/Gujarati removed (HgX order, 2026-12-26 ~00:33 ET: "lets
forget the hindi and gujurati").** The first hard-v3 cut carried
2,800 Hindi/Gujarati translation rows; they are gone. That weight is
redistributed to bench-unit, document, and family-time (and the
anti-forgetting slices), keeping 8,000 rows total. Future runs do
not train Hindi/Gujarati. Run 1 above is recorded as-run on kit v2
unchanged — history is not rewritten.

| Category | Train | Val |
|---|---:|---:|
| bench-unit | 2,340 | 260 |
| document | 1,710 | 190 |
| family-time | 1,710 | 190 |
| price-compare (anti-forgetting) | 720 | 80 |
| memory-json (anti-forgetting) | 720 | 80 |
| **Total** | **7,200** | **800** |

How answers are verified — no hand-typed guesses, no model-generated
answers:

- **Computed:** every bench-unit conversion/electrical/mechanics
  answer, document total/discount/tax, family-time leave-by/date/
  duration/gap/age, and price comparison is calculated by the
  generator from the same numbers printed in the prompt.
- **Deduplicated** against `train.jsonl` **and** `val.jsonl` and
  within v3: 8,000 unique prompts, **zero overlap** with either v2
  file, so the v2 val gate stays honest and val-hard-v3 is a second
  untouched holdout.
- **Independently re-verified** by `training/verify_hard_v3.py`,
  which parses prompt text alone and recomputes 6,332 answers
  (conversions, temperatures, P=VI, V=IR, F=ma, torque, Wh,
  leave-by, weekday/date arithmetic, durations, gaps, ages, price
  maths, receipt/bill arithmetic, exact-JSON validity), plus JSON
  validity/schema of all 8,000 lines, duplicate/overlap checks, and
  manifest SHA-256. Result at commit time: **fails=0**.
- Determinism checked: regenerating produces byte-identical files
  (SHA-256 in the manifest).

Honest limits, unchanged: language LoRA does not train the vision
encoder (OCR proof stays the 640px Acer gate); Hindi/Gujarati is
dropped from training per HgX's 2026-12-26 order, so no translation
improvement is claimed or targeted; run-1 loss/ETA beyond step 3,
final loss, wall time, and
training Wh are **unmeasured until the run lands** and will be
published then, pass or fail.

## Capability curriculum — "train the model to be the best of ur capability"

HgX order (2026-12-26 00:32 ET). This is the full curriculum for the
30-night programme ([TRAINING-MONTH.md](TRAINING-MONTH.md) holds the
calendar and weekly gates; this section holds the nightly method and
the measurable targets). No hype: every claim below is a number that
gets published, pass or fail.

### The nightly cycle (every night, same loop)

1. **Train** — one LoRA run on that night's dataset, resident
   abliterated 2B only, adapter saved separately on D drive
   (`D:\halo-training\adapter-YYYYMMDD\`), resident GGUF untouched.
   Never train while stress or serving holds the GPU.
2. **Eval** — export/merge to a separate Q4_K_M GGUF, load
   temporarily, score against **both** held-out sets (`val.jsonl`,
   963, and `val-hard-v3.jsonl`, 800) plus the pinnacle 15-min proof.
   Neither val set is ever trained on.
3. **Failure mining** — every wrong answer is logged by category with
   the prompt, the model's answer, and the correct answer. The
   failure list, not intuition, decides tomorrow's dataset.
4. **Next dataset weighted to failures** — fresh generated variants
   concentrated in the categories that failed, in proportion to
   their failure counts, plus a small anti-forgetting slice of the
   strong categories. New numbers, new names, new phrasings — never
   repeats of tonight's rows, never val rows.
5. **Publish** — steps, wall time, start/end loss, per-category
   accuracy, median/p95 ms, TTFT, tok/s, GPU °C / W / VRAM, Wh,
   and the failures, on GitHub the same night. A failed night is
   published as a failed night.

### Category targets (from the 2026-12-25 24-hour stress)

Baseline: 101,593 asks, 66.8% overall, median 197 ms, p95 745 ms.
Bars ratchet only upward; a category that misses keeps its weight in
the next dataset until it passes.

| Category | Dec 25 baseline | Gate | Stretch (week 4) |
|---|---:|---:|---:|
| Overall | 66.8% | ≥ 75% | ≥ 85% |
| Bench-unit | 12.3% | ≥ 50% | ≥ 75% |
| Document | 38.5% | ≥ 60% | ≥ 80% |
| Family-time | 45.8% | ≥ 65% | ≥ 85% |
| Vision-price (no regression) | 85.8% | ≥ 84% | ≥ 90% |
| Vision-label (no regression) | 91.7% | ≥ 90% | ≥ 95% |
| Memory/JSON (no regression) | 100% | 100% | 100% |
| Fails | 0 | 0 | 0 |

Curriculum order follows the failure weight: bench-unit first
(hard-v3 is already weighted there), then document and family-time,
then voice/HUD manners (week 2), memory/tools/modes (week 3),
hardening and real-life mixes (week 4) — per
[TRAINING-MONTH.md](TRAINING-MONTH.md). Hindi/Gujarati translation
is out of the curriculum per HgX's 2026-12-26 order.

### Speed guardrails (accuracy bought with speed is a fail)

Re-measured after **every** adapter, same harness, published beside
the accuracy:

- Median complete answer **≤ 250 ms**, p95 **≤ 800 ms**
  (baseline 197 / 745 ms).
- TTFT median **≤ 100 ms** (baseline ~74 ms direct).
- Decode **≥ 110 tok/s** (baseline 122–134 tok/s).
- Energy: **≥ 5,500 tokens/Wh**, **≥ 70 asks/Wh**,
  **≤ 15 Wh per 1,000 asks** (baselines ≈6,186 / ≈82 / ≈12.2).
- GPU temp/power/VRAM recorded at every eval; sustained temp
  **≤ 75 °C** during eval.
- Short answers are part of the training: ≤55 chars typical, HUD
  ≤26, one sentence, 64-token cap. Fewer tokens out = fewer ms and
  fewer watt-hours per answer.
- **No adapter swaps in** without the full gate (≥75% overall,
  per-category bars, speed/energy bars, OCR 5/5, 0 fails) **and
  HgX's explicit word**. Rollback is always one reload of the
  untouched resident GGUF.

### Dataset quality rules (every night, no exceptions)

- **Computed/verified answers only.** Arithmetic, conversions, time,
  and extraction. No model-generated answers, no hand-typed
  guesses.
- **Dedupe against both val sets and all prior training sets.**
  Zero prompt overlap, checked by script before the night runs.
- **No val contamination, ever.** Val rows are never trained on,
  never paraphrased into training rows, never used for failure
  mining beyond their category score.
- **Fresh variants each night.** New values/names/phrasings from the
  deterministic generators (seeded, manifest + SHA-256 published
  before the night that trains on them), weighted to mined
  failures — not repeats, which only teach memorisation.
- **Independent verification** before training: a separate script
  recomputes answers from prompt text alone (hard-v3:
  `training/verify_hard_v3.py`, 6,332 recomputed, fails=0) and
  checks JSON validity, duplicates, and overlap.
- No secrets, no personal data, no screenshots in any dataset.

### Honest limits of a 2B on an RTX 2060

What training **can** fix, measurably: answer format and brevity,
unit-conversion procedure, document field extraction, schedule
arithmetic patterns, exact JSON/`TOOL:` output, HUD-length answers,
and saying
"uncertain" instead of guessing. These are exactly the categories
that failed on Dec 25, and they are trainable.

What training **cannot** fix: the vision encoder (language LoRA does
not touch it — OCR stays the 640px Acer gate), STT/TTS quality, BLE
pairing, microphone acoustics, or the physics of 6 GB VRAM (run 1
offloads 15/24 layers to system RAM; that is why it runs at
0.06 steps/s). A 2B also has a hard ceiling on multi-step reasoning
and world knowledge: LoRA can make it precise, fast, and honest
about uncertainty — it cannot make it a frontier model, and this
programme does not claim otherwise. Where the 2B cannot know, the
trained behaviour is a tool call or an honest "uncertain", never a
confident guess.

"Best of capability" therefore means, concretely: every trainable
category at or above its gate, speed and energy bars held, failures
published and shrinking night over night, and the resident model
only ever replaced by proof plus HgX's word.
