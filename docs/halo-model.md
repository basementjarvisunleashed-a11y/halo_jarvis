# Halo model — small, fast, entirely on GPU

GPU: RTX 2060, 6144 MiB. Requirement: weights + vision projector + KV cache
all in VRAM, no RAM offload, vision included (Halo camera asks).

## Pick: unsloth/Qwen3-VL-4B-Instruct-GGUF, Q6_K

- Model file 3.08 GiB + mmproj-F16 0.78 GiB = 3.86 GiB on disk (downloaded
  to Acer D:\unsloth\models\halo\, 2026-12-22)
- Leaves ~2.2 GiB for KV cache at 8K context + runtime: entirely on GPU
- Vision-language: camera asks, OCR/REA, bench; strong instruction following
- Q6_K near-lossless vs Q4, still fast; Q8_0 (4.3+0.84) too tight with KV

## Alternatives considered

| Model | Fit 6GB | Vision | Verdict |
|---|---|---|---|
| Qwen3-VL-8B Q3_K_M | ~6.0 GiB @8K, no headroom | yes | smarter, borderline, slower |
| Qwen3-VL-4B Q6_K | ~3.9 GiB + KV | yes | **pick: speed + headroom** |
| Gemma 3 4B Q4 | fits | yes | weaker OCR/instructions |
| Text-only 8B Q4 | fits | no | no camera asks |

## Run settings (Unsloth)

- Load Qwen3-VL-4B-Instruct-Q6_K.gguf + mmproj-F16.gguf
- Context 8192, all layers GPU, flash attention on, KV cache q8 if offered
- Gateway defaults already: 220 max tokens, temp 0.3, streaming

## Proof pending

Real TTFT/decode numbers after last 21 Sats paste: HgX grants GPU access,
then benchmark text + vision asks through gateway, record p50/p95 here.

## Fastest-at-all-times amendment (HgX, 2026-12-22)

Speed is the law. Q4_K_M (2.5 GB) also downloaded to Acer halo folder.
When GPU access grants: benchmark Q4_K_M vs Q6_K text+vision TTFT/decode,
run the faster as Halo default. Settings for speed: context 4096, all
layers GPU, flash attention, KV q8, 220 token cap, temp 0.3, warmup on.
Quality gate: REA/OCR sample must stay correct; if Q4 fails, Q6 stands.

## Abliterated resident (HgX, 2026-12-22)

Huihui-Qwen3.5-2B-abliterated Q4_K_M (1.19 GiB) + BF16 mmproj (0.63 GiB)
downloaded to Acer D:\unsloth\models\halo\. Epic-speed resident candidate:
entirely on GPU with huge headroom, vision included, refusals ablated.
Gate on GPU access: benchmark vs stock 2B/4B, REA/OCR + instruction test;
abliterated wins ties. Tools/search via gateway (docs/tools.md).
