# Speed hardening (2026-12-23)

Audit of the gateway latency path + measurable changes. Proven numbers
stay in BENCHMARKS.md (TTFT 74ms median direct, gateway median
164-179ms, 1h stress 4339/0). Nothing here re-claims those.

## Already in path (verified in code)
- Per-thread keepalive upstream connection, TCP_NODELAY both sides,
  compact JSON, model-id cache 300s, streaming first-token, static-first
  system+mode prompt (prefix-cache friendly), history diet, mode caps,
  no access-log flush, display_text fast path.

## Shipped this pass
1. **Prompt-cache hint**: `cache_prompt=true` on every upstream payload
   (`HALO_PROMPT_CACHE_HINT=0` disables). Static head paid once.
2. **Model-tier adaptive caps** (`halo_gateway/tiers.py`): bigger model
   automatically gets shorter answers/context/session/image target.
   2B epic cap 64 = previous default, epic path byte-unchanged.
3. **Image resize pipeline**: stdlib JPEG/PNG/GIF dimension sniffing;
   oversize frames return `image_advice` (tier target, 640 OCR
   exception) so phone resize is provable, not assumed.
4. Duplicate `Handler.setup()` removed (dead first definition).
5. Status advertises `model_tiers`, `image-resize-advice`,
   `prompt-cache-hint` + tier block. Tests 34 -> 41 green.

## Unsloth-side guidance (Acer, verify per load)
- KV cache q8_0 (epic/4B), q4_0 only when VRAM forces it (8B/6GB).
- MTP speculative ON for 2B (proven); re-benchmark per model, draft
  acceptance drops on vision-heavy prompts.
- Flash-attn on, ctx 4096 epic, slots 1, mlock, idle unload 0,
  reasoning budget 0, max_tokens = tier cap.
- Vision warmup must include a vision ask (cold encoder 503 lesson).

## Gaps (honest)
- No Pillow resize in gateway by design (stdlib only); resize is
  phone-side, gateway only advises. Binary photo path still base64s
  upstream (Unsloth API shape).
- cache_prompt effect unmeasured on Acer yet; A/B before claiming ms.
- Warmup route caches model id only, no generation prewarm.
