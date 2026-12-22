# Latency layers — prompt/TTFT fat chopped

Labels: MEASURED = mock/local only. ESTIMATE = modelled, real GPU numbers
pending HgX granting GPU access after the last 21 Sats paste.

## Layers

| Layer | Change | Shaved (ESTIMATE unless noted) |
|---|---|---|
| System prompt | ~48 → ~30 tokens, first-sentence ≤12 words law | Prefill ~18 tok; first spoken sentence decode ~0.5–1.5 s at 10–35 tok/s |
| Mode suffixes | ~35 → ~14 tokens each, static per mode | Prefill ~21 tok/ask; enables prefix-cache hit |
| Prefix-cache ordering | Static system first, history, user last; no time/user interpolation | Cached prefix prefill ≈ 0 on repeat asks: ~30–80 ms small model, more on 35B |
| max_tokens per mode | 220 → compass 40, translate 60, drill 80, family 100, stack/memory 120, rea/bench/text/vision 160, voice 120 | Worst-case decode cut 27–82%; typical short answers unchanged |
| Session history diet | 4 → 2 turns; stored user ≤240 chars, answer ≤320 chars | Prefill cut up to ~400 tokens on long sessions: ~0.1–1 s ESTIMATE |
| Warmup ping | Background thread every 240 s (HALO_WARMUP_INTERVAL_SECONDS), model-id + connection only, no generation | Avoids cold model-lookup/connection on first ask: ~5–50 ms MEASURED-class, more if upstream slept |
| Gateway transport | Prior micro-opts | ~0.19 ms p50 HTTP ask MEASURED mock |

## Rules

- First sentence ≤12 words: sentence-early TTS starts sooner; that is the
  biggest perceived-latency lever after model choice.
- Never put timestamps, names, or session data in the system prompt:
  one changed byte kills the prefix cache for every following ask.
- History is context, not archive: truncated turns only. Full transcript
  belongs on the phone, not in every prefill.
- Warmup never generates tokens and never runs in mock mode.

## Proof

Gateway tests: 16 green (mock). Real TTFT/decode per mode: pending GPU.
