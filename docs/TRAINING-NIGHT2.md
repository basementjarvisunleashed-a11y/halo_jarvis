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
