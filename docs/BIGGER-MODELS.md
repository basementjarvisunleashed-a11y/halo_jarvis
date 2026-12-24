# Bigger models: handle anything, keep epic speed shape

Rule: speed is HUD shape, not model size. Bigger model = shorter
answers, smaller context/session/image, same gateway. 2B epic path
never breaks: tier auto-detect defaults to epic-2b on unknown ids.

| Tier | Params | max_tokens | Context | Session | Image | KV |
|---|---|---|---|---|---|---|
| epic-2b | <=2.5B | 64 | 4096 | 2 | 512 | q8_0 |
| plus-4b | <=5B | 56 | 4096 | 2 | 512 | q8_0 |
| pro-8b | <=9B | 48 | 3072 | 1 | 448 | q4_0 |
| max-14b+ | >9B | 40 | 2048 | 1 | 384 | q4_0 |

Override: `HALO_MODEL_TIER=plus-4b` etc. Auto: parsed from model id
(`Qwen3-VL-4B` -> plus-4b). Mode caps still apply below tier cap.

## VRAM budget calculator
`halo_gateway.tiers.vram_budget_gb(params_b, quant, context, mmproj_gb,
kv_quant)` — weights (GGUF bytes/param) + mmproj + KV
(2*layers*kv_heads*head_dim*ctx*bytes) + 0.35GB overhead.
Estimates only; verify nvidia-smi after load.

Worked (Q4, ctx4096, mmproj 0.67GB, KV q8_0): 2B ~2.4GB fits 6GB;
4B ~3.6GB fits 6GB; 8B ~5.9GB does NOT fit 6GB safely (fits 12GB);
8B on 6GB needs q4_0 KV + ctx3072 + smaller mmproj or CPU offload,
decode will not be epic. 14B+ is a 12GB+ GPU tier.

## Fallback rules
1. Vision ask fails/OOM on big tier -> drop to epic-2b resident model,
   never cloud. 2. Decode <40 tok/s sustained -> shorten max_tokens
   one tier. 3. Any tier change re-runs: TTFT, vision OCR gate,
   60-ask stress before it becomes resident. 4. MTP/speculative
   re-benchmarked per model; off if acceptance <50%.

## Abliterated only (HgX ruling 2026-12-23)
Only abliterated models ever hit the GPU. No censored/aligned model at any tier, any size. Speed first, future-proof tiers second. If a bigger tier has no abliterated build that fits VRAM, stay on epic-2b abliterated.
