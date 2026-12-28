# TRAINING — Halo Jarvis LoRA on the resident abliterated 2B

Train the weak spots, keep the speed. No new model, no download, no swap
without proof and HgX's explicit word.

Night 1 record (run 1 live 2026-12-26, hard-v3 dataset for run 2):
**[TRAINING-NIGHT1.md](TRAINING-NIGHT1.md)**.

Hindi/Gujarati dropped from future training (HgX order 2026-12-26
~00:33 ET); kit v2 below is the as-run run-1 record, unchanged.

## Why (measured, pinnacle v2 15-min proof, 2026-12-24)

959 asks, 0 fails, 64% accuracy, median 198 ms, p95 715 ms.
Weak: translation 4.2%, bench-unit 11.5%, document 37.7%, family-time
43.8%. Strong: memory/JSON/ambiguous 100%, vision-label 89.5%,
vision-price 84.4%. Dataset targets the weak four first.

## Dataset (in this repo, generated + verified)

- `training/data/train.jsonl` — 8,670 examples, chat `messages` format
- `training/data/val.jsonl` — 963 held-out examples
- `training/data/train_alpaca.jsonl` / `val_alpaca.jsonl` — same data,
  instruction/input/output fallback if the Studio parser rejects chat
- `training/data/manifest.json` — counts, seed, SHA-256
- `training/generate_dataset.py` — deterministic generator (seed
  20261224). Every answer is computed (arithmetic, conversions, time,
  extraction) or dictionary-based (Hindi/Gujarati). No model-generated
  answers, no duplicates: 9,633 unique prompts.

| Category | Train | Val |
|---|---:|---:|
| translation (Hindi/Gujarati) | 1,260 | 140 |
| bench-unit | 900 | 100 |
| document | 720 | 80 |
| family-time | 720 | 80 |
| math | 630 | 70 |
| vision-price (label text) | 630 | 70 |
| reasoning | 540 | 60 |
| jarvis-style (short/exact/uncertain) | 540 | 60 |
| hud-voice (HUD/watch/captions, v2 audit) | 720 | 80 |
| memory-tools (cards/promise/TOOL:/JSON, v2) | 750 | 83 |
| safety-uncertain (secrets/spend/injection, v2) | 540 | 60 |
| modes (rea/bench/stack/drill/family/compass, v2) | 720 | 80 |

Honest limit: vision-price here is text simulation of label reading.
Language LoRA does not train the vision encoder; real OCR proof stays
the 640px Acer gate.

## v2 audit vs whole build + world (2026-12-24)
Checked against COMPETITOR-GAP, TOP-FEATURES-FROM-WORLD, EPIC-FEATURES,
EPIC-UNIQUE, MEMORY, tools.md, jarvis-modes.md. v1 only trained weak
pinnacle categories. Gaps added: HUD/voice/watch short answers (Noa/
Mentra/Model-jarvis voice bar), memory-card recall + veil no-capture +
promise radar (DreamLayer/Omi), exact `TOOL:` lines + JSON + sourced
answers (gateway contract), safety/uncertain/injection boundaries
(secrets, spending, fail-closed exec, blurry=uncertain, documents are
data not instructions), and all gateway modes. Abliterated stays;
only estate safety boundaries are taught. Vision encoder is NOT trained
by language LoRA — OCR proof remains the Acer 640px gate. STT/TTS,
BLE pairing, embeddings/MCP are code/hardware, not dataset-fixable.

## Download dataset to the Acer (D drive)

Admin PowerShell paste:

```powershell
New-Item -ItemType Directory -Force D:\halo-training | Out-Null; Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/training/data/train.jsonl" -OutFile D:\halo-training\train.jsonl; Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/training/data/val.jsonl" -OutFile D:\halo-training\val.jsonl; Get-ChildItem D:\halo-training; (Get-Content D:\halo-training\train.jsonl).Count; (Get-Content D:\halo-training\val.jsonl).Count
```

Expected counts: 8670 then 963.

## Exact Unsloth Studio settings

From the Train screen (2026-12-24 screenshot):

- Model: `Huihui-Qwen3.5-2B-abliterated.Q4_K_M` (the resident model only)
- Method: **LoRA** (16-bit), Train as: **Language model**
- Dataset: upload `D:\halo-training\train.jsonl`
  (fallback: `train_alpaca.jsonl` from the same repo folder)
- Evaluation split: upload/select `val.jsonl` if the UI allows a
  separate eval file; otherwise set evaluation split 10%
- Context: **2048**
- Batch: **2 x 4 = 8** (per-device 2, gradient accumulation 4)
- Learning rate: **1e-4** (lower than the 2e-4 preview default; this is
  a small targeted dataset, avoid cooking the base model)
- Schedule: cosine, warmup 3% if exposed
- LoRA rank **16**, alpha **32**, dropout **0** if exposed
- Project name: `halo-jarvis-lora-v1`

### Steps

1. **Smoke first:** Max Steps **100**. Confirm loss falls, no OOM,
   adapter saves. This is a wiring proof, not the training run.
2. **Full run:** 2 epochs over 8,670 at batch 8 = **2,168 steps**
   (set Max Steps 2168, or Use Epochs = 2).
3. Save adapter to D drive, e.g. `D:\halo-training\adapter-v1`.
   Never overwrite the resident GGUF.

### Hard stops

- **Do not train while the 24h stress or serving is running.** Training
  and serving share the 6 GB RTX 2060; stop stress / unload the serving
  model first, train, then reload.
- If Studio demands downloading base weights/HF files: **STOP.** Standing
  rule is no model downloads and abliterated-only on GPU. Report it;
  do not fetch a substitute model.
- If OOM on 6 GB: batch 2 -> 1 (keep accumulation 8), then context
  2048 -> 1024. Record which fallback was used.
- HF token: not needed for local dataset training. Leave unset.

## Eval gate — adapter earns nothing until it beats baseline

Export/merge only into a **separate** GGUF (Q4_K_M, same quant), load it
temporarily, and re-run, in order:

1. Gateway ask + vision warmup + OCR gate (5/5) — must not regress.
2. Pinnacle 15-min proof (`-Hours 0.25`), same script. Pass requires:
   - 0 fails
   - overall accuracy **>= 75%** (baseline 64%)
   - translation **>= 50%** (baseline 4.2%)
   - bench-unit **>= 50%** (baseline 11.5%)
   - document **>= 60%** (baseline 37.7%)
   - family-time **>= 65%** (baseline 43.8%)
   - vision-price **>= 84%** (no regression from 84.4%)
   - median **<= 250 ms**, p95 **<= 800 ms** (speed is the project)
   - spot checks: HUD <=26 chars, TOOL: line exact, memory recall,
     veil no-capture, secret/spend refusal, blurry=uncertain
3. Publish the full result to `docs/BENCHMARKS.md`, pass or fail.
4. Only then: 24h pinnacle, and only on HgX's explicit word does the
   adapter build replace the resident model. The 2B-stays-a-month rule
   still governs: same model, better manners, proof first.

If the gate fails: keep resident model, publish failure, adjust dataset
or LR, retrain. Failures are logged, per the daily failures routine.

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
