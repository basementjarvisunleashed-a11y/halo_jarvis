# Training night 2 — hard-v4 dataset

Built 2026-12-27 for tonight's run 2, targeting the failures measured
2026-12-26/27 after run 1 (trained LoRA: pinnacle 1h 84.4%, voice 1h 75.5%,
feature 15m 74.7%). No Hindi/Gujarati rows — dropped by HgX 2026-12-26.

## Measured failures targeted

| Category | Measured | Train rows | Val rows |
|---|---|---|---|
| document | 30.7% (96/313 pinnacle 1h) | 500 | 60 |
| phone-mode | 0% (0/49 voice, 0/47 feature) | 300 | 40 |
| firmware-ota | 0% (0/48 voice, 0/47 feature) | 200 | 25 |
| wake-vad-stt-tts | 0% (0/48 voice, 0/47 feature) | 300 | 40 |
| map-compass | ~21% (11/48 voice, 10/47 feature) | 250 | 30 |
| video-pebble | ~15% (10/48 voice, 7/47 feature) | 250 | 30 |
| reasoning | 75.1% (362/482 pinnacle 1h) | 300 | 40 |
| family-time | 75.8% (263/347 pinnacle 1h) | 300 | 35 |
| **Total** | | **2,400** | **300** |

## Dataset

- `training/hard-v4/train.jsonl` (2,400) + `val.jsonl` (300), messages format;
  `*_alpaca.jsonl` fallbacks alongside. Generator:
  `training/hard-v4/generate_hard_v4.py` (deterministic, seed 20261227).
- Every answer computed or exact-field extraction — never model-generated.
  Document rows cover invoice/receipt/boarding-pass/label/appointment
  extraction; phone/wake rows are Hey-Jarvis addition in the exact stress
  phrasing family; firmware rows teach the bootloader auto-revert fact;
  map/video rows are heading and frame-timing arithmetic.
- Verified: 2,700 unique prompts, **zero train/val overlap**, zero overlap
  with the v2 dataset, zero Hindi/Gujarati rows, max answer 53 chars.
  SHA-256s in `training/hard-v4/manifest.json`.

## Run settings (tonight)

- Fresh LoRA from the resident abliterated Qwen3.5-2B base (run-1 adapter
  kept untouched as rollback; do not stack). Abliterated-only, no downloads.
- LoRA 16-bit, language model, context 2048, batch 2 x grad-accum 4 = 8.
- **Learning rate 5e-5** (half of run 1 — run 1 overfit, eval loss rose
  ~0.043 to ~0.104), **cap 300 steps** (= 1 epoch over 2,400 at batch 8),
  **eval every 25 steps**, **keep at least 10 checkpoints**, stop early if
  eval loss turns up twice in a row; keep the best-eval checkpoint, not last.
- Adapter to `D:\halo-training\adapters\` (night-2 folder), resident GGUF
  untouched. Never train during stress/serving on the 6 GB GPU.
- If Unsloth Studio demands a base-model download, stop — no-downloads rule.

## Eval gate after training

Export best checkpoint to a separate Q4_K_M, load at 4096 context, then
pinnacle 15m + voice/feature probes. Pass: 0 fails, overall >= 85%,
document >= 60%, phone/firmware/wake > 0% and rising, median <= 250 ms,
p95 <= 800 ms, OCR 5/5. No resident swap without passing + HgX's word.
Publish pass or fail to GitHub either way.

## Run 2 outcome — stopped step 165/300 (2026-12-27)

- Dataset downloaded to Acer `D:\halo-training\hard-v4\` (2,400 / 300 verified).
- Training ran fresh LoRA from resident abliterated base, LR 5e-5, cap 300.
  An early attempt was stopped at step 21/300 (45m45s elapsed, ETA ~10h —
  too slow); the continued run reached **step 165/300 (55%) in 1h22m**,
  epoch counter 33.00 (packing counts passes differently), tokens 630,729.
- **Stopped deliberately at step 165:** train loss **0.0000**, grad norm
  0.002, eval loss rising through the run (~0.06 at first eval to ~0.13 by
  step ~150). Same memorization signature as run 1, caught earlier.
  GPU ~57-59 C, VRAM 5.64/6 GiB during training.
- Checkpoints retained: checkpoint-150, checkpoint-166, final (all loss
  0.0000 shown). **checkpoint-150 (earliest) exported** GGUF LoRA adapter
  Q8_0, ~17 MB, base separate; export finished successfully 2026-12-27
  ~19:29 ET. Resident GGUF untouched; run-1 adapter kept as rollback.
- Loaded for grading at **4096 context (4.1k)**, KV q8_0, MTP, slots 1,
  batch 2048 / micro 512, reasoning budget 0, mlock, flash-attn on,
  Vision on, Always-load saved. Monitor: VRAM ~2.9/6.0 GiB, GPU ~36-44 C.
  Early serving first token ~170 ms, generation ~87-92 tok/s average.
- **Pinnacle 15-min grade FINAL (19:37:13 ET, seed 1798400232): 925 asks /
  0 fails / 0 skipped, 75.9% accuracy, median 232 ms, p95 765 ms, max
  926 ms, 909 unique.** Triple-verified: denominators sum 925; correct
  702/925 = 75.89% -> 75.9%; checkpoints 720 + 205 = 925. GPU ~54.4-54.6 C,
  VRAM ~3,393-3,426 MiB at checkpoints.
- **Gate verdict: FAIL, no swap.** Overall 75.9% < 85% gate and document
  23.8% (19/80) < 60% gate. Regression vs night-1 (83.6% 15-min / 84.4%
  1-hour): bench-unit 93.4%/94.7% -> 32.9% (24/73, collapsed),
  translation 70.8% -> 12.5% (3/24), document 25.4%/30.7% -> 23.8%.
  Gains: family-time -> 84.4% (76/90), errand-price 95.7%, math 94.2%.
  Speed gates PASS: median 232 <= 250 ms, p95 765 <= 800 ms.
  Night-1 adapter remains champion/rollback. Voice/feature re-probe and
  speed/energy re-score still owed; next run: far fewer steps/lower LR,
  eval from ~step 10, >=10 checkpoints incl. early, bench/document replay
  rows against catastrophic forgetting.
- Lessons: packing + short rows memorize fast; next run needs fewer steps
  or lower LR, eval from step ~10, keep >=10 checkpoints incl. early ones,
  and context 512 for speed (answers are <=53 chars).
