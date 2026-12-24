# Model simulations — Qwen3.5-2B abliterated stays (HgX ruling 2026-12-23)

Resident forever candidate, minimum one month before any change. No other model downloaded/installed. Simulations only.

| Tier (abliterated only) | VRAM est | TTFT est* | Decode est* | Verdict |
|---|---|---|---|---|
| epic-2b Q4_K_M (resident, measured) | 3.1GB | 74ms median measured | ~130 tok/s measured | KEEP |
| plus-4b Q4_K_M sim | ~3.6GB | ~120-160ms | ~70-90 tok/s | fits, slower |
| pro-8b Q4_K_M sim | ~5.9GB | ~220-320ms | ~35-50 tok/s | unsafe on 6GB |
| max-14b Q4 sim | >9GB | — | — | needs bigger GPU |

*Estimates from tier scaling, labelled sim, not measured. Re-benchmark gate before any real tier change, after one month minimum.
