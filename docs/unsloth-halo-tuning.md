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
