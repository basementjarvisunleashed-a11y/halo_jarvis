# Latency budget — shaving seconds off the Halo loop

Goal: Halo feels instant. The model will never be instant, so the design
rule is **never make the wearer wait for the whole answer**: acknowledge
immediately, stream tokens, speak sentence-by-sentence, page the HUD as
text arrives.

## Targets (real Acer path, short answers)

| Milestone | Target p95 |
|---|---:|
| Tap/click acknowledged on HUD ("thinking" state) | < 300 ms |
| First token (TTFT), text ask | < 1.5 s |
| First spoken sentence | < 2.5 s |
| Complete short answer (≤ ~80 tokens) | < 6 s |
| Vision ask TTFT (photo already captured) | < 3 s |

Measure with `simulator/stress.py` budgets:
`--budget-ttft-p95-ms 1500 --budget-p95-ms 6000`.

## Where the time goes

Estimates for the real path; gateway/loopback rows are measured
(2026-12-22 mock baseline, `docs/stress-testing.md`). Everything else
must be re-measured on hardware — treat ranges as planning numbers.

| Stage | Typical cost | Notes |
|---|---|---|
| Button/tap → phone (BLE event) | 10–50 ms | Negligible. Acknowledge on HUD immediately. |
| Photo capture + BLE transfer to phone | 0.3–2 s | 640px JPEG size and BLE throughput dominate vision asks. |
| Phone speech-to-text endpointing | 0.3–1 s | Silence detection delay; partial transcripts help. |
| Phone → Acer over Tailscale | 5–40 ms direct; 50–200 ms via relay | Check for direct path; relay (DERP) is the silent tax. |
| Gateway auth/validation/shaping | < 5 ms | Measured mock p50 0.24 ms sequential on loopback. |
| Model TTFT (prompt processing) | 0.5–5 s | Grows with system prompt, history, image tokens, model size. |
| Model decode | 1–5 s for ~80 tokens | At ~20–80 tok/s depending on model/quant/GPU contention. |
| TTS first audio | 0.2–1 s | Only if waiting for full answer; sentence streaming hides it. |
| HUD text page over BLE | 20–100 ms | Small text is cheap; sprites/bitmaps cost more. |

Conclusion: transport is already fast. **Seconds live in model TTFT,
decode length, photo transfer, and waiting-for-full-answer UX** — in
that order.

## Optimization levers, ranked by seconds saved

1. **Stream everything, speak by sentence.** SSE tokens → HUD as they
   arrive; TTS starts at the first sentence boundary, not at `done`.
   Saves most of decode time from *perceived* latency (often 1–4 s).
   Harness stream scenario measures TTFT separately for this reason.
2. **Cap answer length.** Short-answer system prompt, low `max_tokens`
   (e.g. 160), `display_text` first. Every 40 tokens not generated is
   roughly 0.5–2 s saved. Detail on request, not by default.
3. **Keep the right model loaded and warm.** Model swap/reload costs
   many seconds; avoid alternating text/vision models per ask. Use the
   gateway warmup path after Acer wake/boot and before expected use.
   A smaller/faster quant for glasses asks beats a flagship model that
   answers after the moment has passed.
4. **Shrink the prompt.** Short system prompt, capped session history,
   no re-sending prior images. Prompt-processing time is TTFT. Reuse a
   stable session/prefix so KV/prefix caching can help where the
   backend supports it; measure `--session-mode shared` vs `unique`.
5. **Shrink the photo.** Lower JPEG quality/resolution for vision asks
   (e.g. 480px, quality ~60) unless OCR detail is needed; crop to the
   centre when the question is "what is this". Cuts BLE transfer and
   vision-encode time together (0.5–2 s on vision asks).
6. **Avoid per-ask model discovery.** If `UNSLOTH_MODEL` is unset the
   gateway may query `/v1/models` to find the loaded model; set it (or
   cache discovery) so an ask is one upstream call, not two.
7. **Keep connections warm.** Phone bridge reuses its HTTPS connection
   to the gateway (keep-alive); gateway keeps TCP_NODELAY. Fix the SSE
   stream termination so streamed asks can also reuse connections
   instead of reconnecting every time.
8. **Tailscale direct path.** Verify phone↔Acer is direct, not relayed
   (`tailscale status` / ping diagnostics on the Acer). Fix NAT/UDP
   before blaming the model; relay adds 50–200 ms per round trip and
   hurts streaming smoothness.
9. **Optimistic UX.** HUD "thinking" ring and a soft earcon within
   300 ms of the click; partial STT shown as it forms. Perceived
   latency drops even when model time does not.
10. **Protect the GPU.** Acer plugged in, sleep off while serving, and
    no concurrent overnight coding model competing for the same GPU
    during glasses use. Contention shows up as TTFT/decode variance —
    watch p95/p99, not just p50.

## Measurement discipline

- Always warmup-excluded percentiles; report p50/p95/p99, never averages
  alone. Variance is the enemy of a wearable.
- Separate TTFT from total: TTFT is prompt/model health; total is
  mostly answer length. Fix them with different levers.
- Pace real-model runs (`--max-rps 1`) so the gateway rate limit
  (default 120/min/IP) does not turn the test into 429 measurement.
- Re-run the mock baseline after gateway changes; mock p95 should stay
  in single-digit milliseconds. If mock slows, the gateway regressed;
  if only real slows, it is model/Acer/network.
