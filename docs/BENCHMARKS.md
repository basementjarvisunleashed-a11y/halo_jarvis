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
