# Latency shaving — every layer (2026-12-23)
| Layer | Shave | Status |
|---|---|---|
| Model | 2B Q4_K_M all-GPU, MTP, ctx4096, KV q8_0, flash-attn, mlock, thinking 0, max64 | proven 74ms TTFT |
| Prompt | 1-line system prompt, prompt-cache reuse | proven |
| Gateway | keepalive upstream, TCP_NODELAY both directions, HTTP/1.1, model-id cache, compact JSON | shipped |
| Transport | tailnet Serve (WireGuard), loopback binds, binary photo (no base64 hot path) | shipped |
| HUD | <=7 lines x 26 chars, paging, emulator-proven | shipped |
| Warmup | text+vision warmup (cold encoder 503) | shipped |
| Next | streaming first-sentence TTS, 640px OCR exception, scoped phone token | roadmap |
Budget: HUD ack <300ms, TTFT p95 <1.5s (actual ~0.1s), vision <3s (actual <1s).
