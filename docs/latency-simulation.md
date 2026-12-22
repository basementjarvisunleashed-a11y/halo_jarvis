# Latency simulation — where the seconds live

Monte Carlo end-to-end budget for the Halo core loop, run 2026-12-22:
`python3 simulator/latency_budget.py` (n=20,000, seed 42, reproducible).

**Honesty labels.** MEASURED: only the gateway mock numbers (sequential
p50 0.24 ms, burst p95 4.22 ms, stream TTFT p95 12.65 ms; 8,252 mock
requests, 0 errors). Everything else is an ESTIMATE with wide ranges —
BLE effective throughput, Tailscale RTT, and above all Unsloth
Qwen4-35B-A3B UD-Q4_K_M on the RTX 2060 6 GB, where ~21 GB of weights do
not fit VRAM and much of the model runs from system RAM (modelled decode
p50 ≈10 tok/s, vision TTFT p50 ≈2.7 s). No Acer/GPU was hammered for this;
real numbers replace estimates once the GPU is idle and the API key exists.

## Optimized vision ask, city Tailscale (estimates except gateway)

| Component | p50 | p95 |
|---|---:|---:|
| Halo capture | 0.19 s | 0.30 s |
| BLE photo (34 KB after downscale) | 0.32 s | 0.56 s |
| Phone processing | 0.10 s | 0.15 s |
| Tailscale | 0.05 s | 0.08 s |
| Gateway (MEASURED mock) | ~0.00 s | ~0.00 s |
| Model TTFT incl. vision prefill | 2.68 s | 5.39 s |
| Decode to first sentence | 2.54 s | 4.71 s |
| TTS to first audio | 0.38 s | 0.60 s |
| **HUD "thinking" (local, instant)** | **0.22 s** | **0.33 s** |
| **First token** | **3.37 s** | **6.08 s** |
| **First spoken sentence** | **6.52 s** | **9.87 s** |
| Full answer (220-token cap) | 21.78 s | 36.76 s |

Text ask (no photo): first token p50 1.57 s, first spoken p50 4.69 s.
Tailscale scenario barely moves the total (LAN 6.48 s / city 6.52 s /
remote 6.67 s p50 first-spoken) — transport is not the problem.

## Sensitivity ranking (correlation with first-spoken time)

1. Model TTFT r=+0.78 — the mountain.
2. Decode to first sentence r=+0.61 — the second mountain.
3. BLE photo r=+0.07, TTS r=+0.06, capture r=+0.03.
4. Gateway, phone, Tailscale: rounding errors. The yoctoseconds were
   already shaved there; they were never where the seconds lived.

## Seconds shaved vs naive baseline (first spoken sentence)

Naive = no streaming, speak after full uncapped answer, full-size photo,
cold model, no keepalive: p50 47.23 s → optimized p50 6.52 s.

| Optimization | p50 shaved | p95 shaved |
|---|---:|---:|
| Streaming + sentence-early TTS | 37.60 s | 69.74 s |
| 220-token cap | 21.92 s | 42.78 s |
| Warmup (warm model/connection) | 2.57 s | 3.12 s |
| Photo downscale | 0.67 s | 1.08 s |
| Keepalive | 0.07 s | 0.06 s |
| **All combined** | **40.71 s** | **73.24 s** |

All five are already built into the gateway/phone bridge. Short HUD text
does not change spoken latency; it changes readability, which is its job.

## Next levers, ranked by expected seconds

1. **Faster model path** — a smaller quant/model that fits 6 GB VRAM, or
   more GPU offload, attacks TTFT and decode together. Biggest lever by far.
2. **Shorter first sentence** — prompt law "first sentence ≤12 words"
   cuts decode-to-first-speech roughly in half.
3. **Vision token diet** — smaller image / fewer vision tokens cuts prefill.
4. **Speculative/prefix caching** — warm system-prompt KV reuse.
5. BLE/Tailscale/gateway tuning: milliseconds. Do last, measure first.

Targets from docs/latency.md (TTFT <1.5 s p95, first spoken <2.5 s) are
**not** met by these estimates on the current model/GPU pairing — that is
the finding, stated plainly. The instant HUD "thinking" state (p50
0.22 s) is what makes the wait feel like Jarvis instead of a frozen page.
