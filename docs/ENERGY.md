# Token / Energy — a key pillar

**Token/energy is one of the key pillars of variables we measure for life**
(HgX, 2026-12-25). Speed without energy is half a measurement. Every
benchmark, stress test, and training run in this project records, alongside
latency and accuracy:

- **tok/s** — generation (decode) speed
- **tokens/Wh** — how much thinking one watt-hour buys
- **ms/token** — time cost of one token
- **GPU power (W), temperature (°C), VRAM (GiB)** — the physical state
- **energy per 1,000 asks (Wh)** — what a day of asking actually costs
- **asks/Wh** — the same number, wearer-facing

## Formulas

```text
tokens/Wh        = tok/s × 3600 ÷ GPU watts
ms/token         = 1000 ÷ tok/s
Wh per 1,000 asks = total Wh ÷ asks × 1000
asks/Wh          = asks ÷ total Wh
```

## Measured — pinnacle 24-hour stress, checkpoint 2026-12-25 12:41 ET

Resident model: Huihui Qwen3.5-2B abliterated Q4_K_M + BF16 mmproj,
entirely on an RTX 2060 6 GB in Unsloth. Source: Unsloth monitor +
stress harness summary lines (see [STRESS-LOG.md](STRESS-LOG.md)).

| Variable | Value |
|---|---:|
| Asks so far / fails | 62,640 / 0 |
| Accuracy (scored, unique prompts) | 66.6% |
| Median / p95 answer | 194 ms / 711 ms |
| Generation speed | **122 tok/s** |
| GPU power draw | **71 W** |
| GPU temperature | **57 °C** |
| VRAM | **3.2 / 6.0 GiB** |
| Cumulative GPU energy (monitor) | **762.2 Wh** |
| **tokens/Wh** (122 × 3600 ÷ 71) | **≈ 6,186 tokens/Wh** |
| **ms/token** (1000 ÷ 122) | **≈ 8.2 ms/token** |
| **Energy per 1,000 asks** (762.2 ÷ 62,640 × 1000) | **≈ 12.2 Wh** |
| Energy per ask | ≈ 12.2 mWh |
| **asks/Wh** (62,640 ÷ 762.2) | **≈ 82 asks/Wh** |

Plain English: at this checkpoint the glasses brain answers about
**82 questions for one watt-hour** — roughly 12 watt-hours per thousand
asks — while generating 122 tokens a second at 71 watts and 57 °C.
A full day of heavy asking costs less energy than leaving a light bulb on.

## Earlier checkpoint — 2026-12-25 08:58 ET

| Variable | Value |
|---|---:|
| Asks / fails | 46,320 / 0 |
| Generation speed | 128 tok/s |
| GPU power draw | 44 W |
| GPU temperature | 55 °C |
| VRAM | 3.15 / 6.00 GiB |
| tokens/Wh (128 × 3600 ÷ 44) | ≈ 10,473 tokens/Wh |
| ms/token (1000 ÷ 128) | ≈ 7.8 ms/token |

Power draw moves with the mix of text vs vision asks; that is exactly
why it is logged every time instead of quoted once.

## Honest limits

- tokens/Wh here is **instantaneous**: decode speed divided by GPU power
  at that moment. It is not wall-plug energy for the whole laptop
  (CPU, display, fans, PSU losses excluded).
- Cumulative Wh is as reported by the Unsloth monitor; energy per ask
  inherits that scope. Labelled, not hidden.
- Vision asks cost more than text asks (encoder + larger prompt);
  per-category energy split is future work, not claimed.
- Training runs will log the same variables: a smarter model that
  burns twice the energy per answer is a trade, and the trade gets
  printed.

## The pillar rule

No number ships alone. Latency ships with tok/s. tok/s ships with watts.
Watts ship with temperature and VRAM. Asks ship with Wh per 1,000 asks.
Measured for life, published either way — failures included.
