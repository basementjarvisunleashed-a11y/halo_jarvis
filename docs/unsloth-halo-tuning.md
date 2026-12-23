# Unsloth tuning for Halo — glasses latency profile

Owner: Unsloth + Halo Jarvis room. Status: plan, 2026-12-22. Nothing here is
proven on the real Acer model yet; every move ships with its measurement.
Targets stay as in `docs/latency.md`: text TTFT p95 < 1.5 s, first spoken
sentence < 2.5 s, complete short answer < 6 s, vision TTFT < 3 s.

Current state read from the tree: gateway defaults `max_tokens=220`,
`temperature=0.3`, `session_turns=4`, `max_concurrent_asks=2`,
`model_cache_seconds=300`; warmup caches the model ID and opens the upstream
connection but performs **no generation**; the streaming client yields
`reasoning_content` tokens to the phone exactly like answer tokens. Acer
preflight (2026-12-22): Qwen4-35B-A3B UD-Q4_K_M loaded, context 32768,
RTX 2060 at 96% under concurrent local-model work, Unsloth API key pending.

## Top 5 moves, ranked by seconds saved

### 1. Thinking off for the Halo profile; never stream reasoning to HUD/TTS
If the loaded Qwen runs in thinking mode, first *answer* token waits for the
whole reasoning trace, and today those reasoning tokens would be paged on the
HUD and spoken. Set the Halo profile to non-thinking generation (verify the
exact switch Unsloth honours for this model — chat-template kwarg vs system
directive — with a one-token probe), and change the gateway so
`reasoning_content` is dropped or reported separately, never yielded as
answer text. Proof: TTFT-to-answer and a stream capture with zero reasoning
tokens reaching the phone.

### 2. Shrink context 32768 -> 4096 (8192 ceiling) for the glasses profile
A glasses ask is a short system prompt, at most a few short turns, and one
image. A 32k context reserves KV cache and memory bandwidth the Acer GPU
cannot spare and slows prompt processing. Load the Halo profile at 4096,
8192 only if vision tokens demand it, and keep the big-context profile for
desk work as a separate, deliberate swap — never per ask. Proof: TTFT and
decode tok/s at 32k vs 4k, same prompt set, warmup-excluded p50/p95.

### 3. Mode-specific answer caps; shorter history
Replace the single 220-token cap with per-mode caps: voice/text 96–128,
vision 80, and 220 only when detail is explicitly requested. Cut
`session_turns` 4 -> 2 and store the truncated display answer in history,
not the full answer, so the stable system prefix stays cacheable and prompt
processing stays small. Every 40 tokens not generated is roughly 0.5–2 s.
Proof: complete-answer p95 and first-sentence time per mode.

### 4. Warmup that actually warms; one ask at a time; uncontended GPU
Warmup today proves reachability, not readiness. On bridge launch and Halo
connect, run a 1-token generation with the real system prefix so prefill,
KV, and connection costs are paid before the first real ask; repeat on a
slow idle timer only while glasses are connected. Drop
`max_concurrent_asks` 2 -> 1 for Halo (a second ask steals decode from the
first; queue or cancel instead), propagate phone cancel upstream, and treat
concurrent overnight coding on the same GPU as a latency fault, not
background noise — the 96% preflight reading is the warning. Proof: cold
first-ask TTFT vs warmed first-ask TTFT; p95 variance with and without a
competing job.

### 5. Vision: one resident model, smaller photo, no per-ask swap
The loaded text model cannot see; swapping to a vision model per photo ask
costs a reload measured in many seconds. Choose one resident Halo model
that covers text + vision acceptably, or keep text resident and treat vision
as a deliberate profile switch until hardware allows both. Shrink the photo
path: today 640px frames pass untouched under 512 KB and only oversized
frames downscale (to 1024px q72 — the wrong direction for latency). Default
to ~480–512px, JPEG q60–65, centre-crop for "what is this", with a
high-detail exception only for OCR-style asks. Proof: BLE transfer time,
vision TTFT, and answer correctness on a fixed photo set at 640px vs 512px.

## Measurement discipline

- Real-model runs only after the Unsloth API key exists and the GPU is idle;
  pace with the stress harness (`--max-rps 1`, concurrency 1) against the
  budgets in `docs/latency.md`.
- Report TTFT-to-answer separately from total; warmup-excluded p50/p95/p99.
- Re-run the mock baseline after any gateway change; mock p95 must stay in
  single-digit milliseconds or the gateway regressed.
- No tuning claim without the before/after numbers in this file.

@basementjarvisu · basementjarvisunleashed@gmail.com

## Model shootout amendment (2026-12-22, Unsloth room)

Requirement restated: RTX 2060 **6 GB VRAM** (DXDIAG-verified), weights +
mmproj + KV entirely on GPU, vision included, speed law with REA/OCR
quality gate. The earlier Qwen3-VL-4B pick is now the control, not the
presumed winner — a newer generation fits the same envelope:

| Candidate (Unsloth GGUF) | Weights | mmproj-F16 | Total | Vendor vision scores |
|---|---:|---:|---:|---|
| **Qwen3.5-4B Q4_K_M** | 2.74 GB | 0.67 GB | **3.41 GB** | MMMU 77.6, RealWorldQA 79.5, OCRBench 85.0 |
| Qwen3.5-2B Q4_K_M | 1.19 GiB | 0.62 GiB | ~1.9 GB | MMMU 64.2, RealWorldQA 74.5, OCRBench 84.5 |
| Qwen3-VL-4B Q4_K_M (control, on Acer) | 2.5 GB | 0.84 GB | 3.34 GB | MMMU 70.8, RealWorldQA 73.2, OCRBench 80.8 |
| Gemma 4 E2B QAT UD-Q4_K_XL | 2.62 GB | ~0.99 GB | ~3.6 GB | audio-native; OCR/instruction behind Qwen |
| Gemma 4 E4B Q4_K_M | 4.98 GB | ~0.99 GB | ~6.0 GB + KV | does not fit 6 GB with KV — out |

Ruling: **Qwen3.5-4B Q4_K_M + mmproj-F16 is the predicted resident model** —
same footprint as the Qwen3-VL-4B control, a generation newer, materially
stronger on the glasses-relevant scores, hybrid architecture with a smaller
KV footprint. Qwen3.5-2B is the speed challenger: it takes the resident slot
only if it passes the REA/OCR + instruction gate *and* beats the 4B by >30%
on TTFT-to-first-sentence; a fast wrong answer is still wrong. Q6_K of
either is a quality fallback, not the speed default.

Settings for the shootout (identical for every candidate): context 4096,
all layers GPU, flash attention on, KV q8 if offered, thinking OFF,
temperature 0.3, mode caps per move 3 above, warmup generation before
timing, concurrency 1, GPU otherwise idle. Measure text TTFT, vision TTFT
(512px photo), decode tok/s, first-sentence time, complete-answer p50/p95,
peak VRAM, and a fixed REA/OCR photo set scored pass/fail. Record results
here; no resident-model claim until this table has real Acer numbers.

Download (only after HgX grants GPU access; Acer PowerShell paste):

```powershell
New-Item -ItemType Directory -Force D:\unsloth\models\halo | Out-Null
$base = 'https://huggingface.co/unsloth'
curl.exe -L -o D:\unsloth\models\halo\Qwen3.5-4B-Q4_K_M.gguf "$base/Qwen3.5-4B-GGUF/resolve/main/Qwen3.5-4B-Q4_K_M.gguf"
curl.exe -L -o D:\unsloth\models\halo\Qwen3.5-4B-mmproj-F16.gguf "$base/Qwen3.5-4B-GGUF/resolve/main/mmproj-F16.gguf"
curl.exe -L -o D:\unsloth\models\halo\Qwen3.5-2B-Q4_K_M.gguf "$base/Qwen3.5-2B-GGUF/resolve/main/Qwen3.5-2B-Q4_K_M.gguf"
curl.exe -L -o D:\unsloth\models\halo\Qwen3.5-2B-mmproj-F16.gguf "$base/Qwen3.5-2B-GGUF/resolve/main/mmproj-F16.gguf"
Get-ChildItem D:\unsloth\models\halo | Select-Object Name, Length
```

## Epic-speed ruling (HgX, 2026-12-22 17:20 ET) — supersedes the above

"Epic speed only." The resident model flips to the speed challenger:
**Qwen3.5-2B Q4_K_M + mmproj-F16** (~1.9 GB total, entirely on the 6 GB
RTX 2060). Qwen3.5-4B Q4_K_M becomes the fallback, loaded only if the 2B
fails the REA/OCR + instruction gate on real Acer numbers. No Q6, no
quality-first quant, no big context.

Epic-speed profile, all of it, no exceptions without a measurement:
- Context 4096, all layers GPU, flash attention, KV q8, thinking OFF.
- Answer caps: vision 64 tokens, voice/text 80, detail only on request.
- History: 2 turns, truncated answers stored, stable short system prefix.
- Photo: 480-512px, JPEG q60-65, centre-crop; OCR exception only.
- Warmup = real 1-token generation on connect; model stays resident;
  concurrency 1; phone cancel propagates upstream; nothing else on GPU.
- Stream tokens, speak first sentence, HUD pages as text arrives.
- Test MTP/speculative decoding if the Unsloth build exposes it for
  Qwen3.5 — measure, never assume.
- Shootout order when GPU access grants: 2B first, gate it, then 4B only
  as the correctness fallback. Faster correct model is the resident model.

## Real Acer benchmark — 2026-12-23 (first numbers, epic speed proven)
- Model: Huihui-Qwen3.5-2B-abliterated Q4_K_M + BF16 mmproj, epic-speed profile
  (ctx 4096, KV q8_0, flash-attn on, MTP speculative, reasoning budget 0,
  parallel slots 1, mlock, vision on, temp 0.2, max tokens 64, idle
  auto-unload 0, switch-by-request off).
- API: http://127.0.0.1:8888/v1 (loopback, API key required even on loopback,
  Global HTTPS off). Model id: Huihui-Qwen3.5-2B-abliterated.Q4_K_M
- Text streaming, 10 runs warmup-excluded: TTFT 66-84 ms (median ~74 ms),
  decode ~125-134 tok/s, complete short answer 202-487 ms.
- VRAM: model ~1.58 GiB, total 3.11-3.21 / 6.00 GiB on RTX 2060.
- Gateway ask through halo gateway: 413 ms total, clean one-sentence answer
  (max_tokens 64, temp 0.2, short system prompt).
- Vision gate: 512px JPEG OCR via gateway, 5/5 correct, total 566-976 ms.
  First vision warmup returned 503 (cold vision encoder): warmup MUST
  include a vision ask, not only text.
- Resident model crowned on evidence. Qwen3.5-4B fallback not needed.
