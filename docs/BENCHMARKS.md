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
