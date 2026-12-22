# Epic speed calibration

Speed is the law. Every default calibrated for fastest response.

## Calibrated defaults

| Knob | Value | Why |
|---|---|---|
| Model | unsloth/Qwen3-VL-4B-Instruct-GGUF Q4_K_M | entirely on 6 GB GPU, vision included |
| Context | 4096 tokens | smaller KV, faster prefill, fits VRAM with headroom |
| Temperature | 0.2 | less wander, shorter answers |
| History | 2 turns, 240/320 char caps | prefill diet |
| Warmup | every 120 s | model/connection never cold |
| First sentence | <=12 words | speech starts early |
| Token caps | 40-160 by mode | worst-case decode cut |
| HUD throttle | 80 ms | earlier tokens on lens |
| Watch throttle | 100 ms | earlier first token on wrist |
| Capture | 480x360 q60 general, 640x480 q60 REA | BLE diet |

Gateway config: `HALO_MODEL_NAME`, `HALO_MODEL_CONTEXT_TOKENS=4096`,
`HALO_TEMPERATURE=0.2`, `HALO_WARMUP_INTERVAL_SECONDS=120`,
`HALO_SESSION_TURNS=2`. Unsloth serves the loaded model; load
Q4_K_M + mmproj-F16, all layers GPU, flash attention, KV q8 if offered.

## Simulated epic-speed numbers (ESTIMATES, Monte Carlo n=20,000)

Qwen3-VL-4B Q4_K_M entirely on GPU, city Tailscale:

| Ask | First token p50/p95 | First spoken p50/p95 | Full p50/p95 |
|---|---|---|---|
| Vision | 1.32 s / 1.88 s | 2.02 s / 2.61 s | 5.68 s / 7.97 s |
| Text | 0.43 s / 0.70 s | 1.13 s / 1.49 s | — |

Decode p50 ~43 tok/s ESTIMATE. Compare 35B offloaded: vision first
spoken 6.52 s / 9.87 s. Small model shaves ~4.5 s p50 first-spoken.

Real GPU numbers replace these estimates after benchmark on Acer.
Run: `python3 simulator/latency_budget.py`
