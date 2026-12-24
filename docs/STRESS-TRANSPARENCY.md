# Stress transparency — everyone can physically see it

100% transparent. No cherry-picking: method, prompts, pacing, hourly checkpoints, and final numbers below. Full benchmarks: [BENCHMARKS.md](BENCHMARKS.md).

## Plain English — why we stress test
We ask Jarvis questions over and over, all night, to prove he does not crash, slow down, or overheat. Glasses need an always-on brain you can trust 24/7 with your family. If it survives the night at full pace, it can survive your day.

## Overnight 8-hour stress — FINAL
- **When:** 2026-12-23 17:29:11 ET → 2026-12-24 ~01:29 ET (8 hours)
- **Result: 37,130 asks, 0 fails, median 163 ms, p95 503 ms, max 4,682 ms**
- Half of all answers landed in 163 ms — faster than a blink. Even the slow 5% stayed at about half a second.
- **No degradation:** hourly median improved 172 ms → 163 ms. GPU 52-58 °C, VRAM ~3.2 GB stable the whole night.
- Log on the Acer: `D:\halo-stress-overnight.csv` (elapsed_s, ask, vision, ms, ok per ask)

### Method (exact)
- Gateway loopback `POST http://127.0.0.1:8765/v1/halo/ask`, bridge token read from DPAPI secrets in-script, never printed.
- **Pacing:** 500 ms sleep between asks. **Vision every 3rd ask.**
- **Text prompts (rotating):** "Name a Canadian city. One word." · "What is 9 times 9? Number only." · "Say OK." · "Capital of France? One word." · "Translate hello to Hindi. One word."
- **Vision images (generated in-script, 512×512 JPEG):** text "STRESS 42", "Gate B22", "Maya - lease Fri" — prompt: "Read the text. One line."
- **Model:** abliterated Qwen3.5-2B (Huihui Q4_K_M + BF16 mmproj), resident entirely on RTX 2060 6 GB GPU in Unsloth, vision on, context 4096, KV q8_0, MTP speculative decoding, thinking off, max 64 tokens, temperature 0.2. Abliterated only ever hits the GPU; speed first.
- **Checkpoint:** summary line every 240 asks (asks, fails, median, p95, GPU temp + VRAM via nvidia-smi). Ctrl+C stops. Condensed hourly below; every checkpoint had **0 fails**.

### Hourly checkpoints (condensed from 240-ask lines)
| Time ET | Asks | Fails | Median | p95 | GPU | VRAM |
|---|---:|---:|---:|---:|---:|---:|
| 17:32 | 240 | 0 | 172 ms | 520 ms | 73.8 °C | 3,199 MiB |
| 18:31 | 4,800 | 0 | 164 ms | 507 ms | 53.3 °C | 3,195 MiB |
| 19:30 | 9,360 | 0 | 164 ms | 505 ms | 56.0 °C | 3,230 MiB |
| 20:35 | 14,400 | 0 | 164 ms | 507 ms | 55.1 °C | 3,234 MiB |
| 21:34 | 18,960 | 0 | 164 ms | 506 ms | 53.5 °C | 3,226 MiB |
| 22:37 | 23,760 | 0 | 164 ms | 505 ms | 53.9 °C | 3,222 MiB |
| 23:38 | 28,560 | 0 | 163 ms | 504 ms | 52.3 °C | 3,218 MiB |
| 00:40 | 33,360 | 0 | 163 ms | 504 ms | 54.9 °C | 3,213 MiB |
| 01:27 | 36,960 | 0 | 163 ms | 503 ms | 53.7 °C | 3,214 MiB |
| **DONE ~01:29** | **37,130** | **0** | **163 ms** | **503 ms** | — | max 4,682 ms |

## Epic 1-hour stress (2026-12-23)
**4,339 asks, 0 fails, median 433 ms, p95 512 ms, max 663 ms.** Phased: text 0-15 min (median ~157 ms), vision 15-30, memory-card 30-45, mixed 45-60. Same gateway, same abliterated model.

## Speed baseline
**TTFT 74 ms median** (66-84 ms, 11 streaming runs, warmup excluded), decode ~130 tok/s, gateway ask 375-413 ms, vision OCR 5/5 at 566-976 ms. Vision warmup is mandatory: first cold vision ask can 503 — warmup must include a vision ask.

## Honest gaps
- Glasses hardware pairing / BLE / voice loop: unproven until Halo lands and is paired.
- Small currency OCR weak spot ("$312.99" read as ".99" at 512px); mitigation is 640px for documents/prices, retest owed.
- Next: real-life 24/7 stress with complex family/bench/errand questions ([REAL-LIFE-STRESS.md](REAL-LIFE-STRESS.md)), installer on D drive, then hardware proof.
- If it is not proven, it is labelled roadmap. If it is proven, the proof is linked. See [TRANSPARENCY.md](../TRANSPARENCY.md).

@basementjarvisu · basementjarvisunleashed@gmail.com
