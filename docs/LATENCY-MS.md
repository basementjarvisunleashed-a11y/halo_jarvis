# Voice latency, to the millisecond — talk → answer → stop

The whole conversational loop, worked out stage by stage: wake, speech
recognition, Bluetooth, gateway, model, first spoken word, speaking
duration, and stopping (barge-in). Every number is labelled
**MEASURED** (on the Acer, linked), **CODE** (implemented, not yet
device-measured), or **BUDGET** (planning target to verify on
hardware). Nothing here is a claim the glasses have done it yet —
physical pairing/voice is still owed (Issues #1/#3/#4).

## The headline budget

From the moment you **stop talking** to the moment Jarvis **starts
speaking**:

| | p50 budget | p95 budget |
|---|---:|---:|
| End of speech → first spoken word | **≈ 810 ms** | **≈ 1,630 ms** direct tailnet · ≈ 1,950 ms via relay |
| Wake phrase end → trigger + ack earcon/HUD | ≤ 300 ms | ≤ 400 ms |
| Click / tap → speech stops (barge-in) | ≤ 150 ms | ≤ 250 ms |
| Spoken "stop" (word end) → speech stops | ≤ 600 ms | ≤ 900 ms |

Targets inherited from [latency.md](latency.md): HUD ack < 300 ms,
first spoken sentence < 2.5 s p95, complete short answer < 6 s.
The p95 budget above beats the 2.5 s target with margin — *if* the
BUDGET rows measure as planned. That is the point of writing them
down before the hardware lands.

## Stage by stage

Time zero for the answer path is **the end of your last word**.
Everything before that (you speaking, STT partials forming, wake
matching) overlaps your speech and costs no waiting time.

| # | Stage | p50 | p95 | Status |
|---|---|---:|---:|---|
| 1 | Wake phrase "Hey Jarvis" spoken | ~600–900 ms of speech | — | not latency; overlaps |
| 2 | Phrase end → wake trigger | 150 ms | 300 ms | BUDGET ([WAKE-WORD.md](WAKE-WORD.md)); partial-transcript string match, CODE |
| 3 | Trigger → ack earcon + HUD "thinking" | 50 ms | 100 ms | BUDGET; HUD-before-network is CODE (`main.dart`) |
| 4 | You ask the question; STT partials stream | overlaps speech | overlaps | CODE (`speech_to_text`, on-device) |
| 5 | End of speech → endpoint detected (silence) | 300 ms | 500 ms | BUDGET — the single biggest tail cost |
| 6 | STT final transcript after endpoint | 100 ms | 200 ms | BUDGET |
| 7 | Halo mic → phone BLE audio tail | 0–60 ms | 120 ms | BUDGET; streaming overlaps speech, only the tail counts. Hardware unproven |
| 8 | Phone → Acer, Tailscale Serve | 20 ms | 40 ms direct / 200 ms relay | ESTIMATE ([latency.md](latency.md)); relay is the silent tax |
| 9 | Gateway auth / validation / shaping | < 5 ms | < 5 ms | MEASURED mock p50 0.24 ms loopback |
| 10 | Model TTFT (first token) | **101 ms** monitor-observed text; **74 ms** median direct streaming (66–84) | 250 ms budget | MEASURED ([BENCHMARKS.md](BENCHMARKS.md)) |
| 11 | Decode to first speakable clause (≥6 words ≈ 8 tokens × 8.2 ms/token) | 66 ms | 98 ms (12 tokens) | MEASURED decode 122–134 tok/s = 7.5–8.2 ms/token; clause rule is CODE |
| 12 | Acer → phone, first clause | 20 ms | 40 / 200 ms | ESTIMATE, as #8 |
| 13 | TTS first audio (pre-warmed engine) | 150 ms | 300 ms | BUDGET; pre-warm + sentence queue CODE |
| 14 | Audio out: phone speaker / Halo bone conduction | 50 ms | 200 ms | BUDGET; BLE audio path unproven |
| | **Sum, end of speech → first word heard** | **≈ 810 ms** | **≈ 1,630 / 1,950 ms** | stages 5+6+8+9+10+11+12+13+14 |

Vision asks add photo capture + BLE transfer (0.3–2 s estimate) and
vision TTFT (~580 ms first token observed; OCR answers 566–976 ms
measured) — a separate, slower path, budgeted in
[latency.md](latency.md), not hidden inside the voice number.

## When it stops talking

Generation is not the bottleneck — speech is. The model finishes a
64-token-capped answer in ≈ 525 ms of decode (64 × 8.2 ms) after
TTFT; the voice then needs real time to say it. At the app's speech
rate (0.55, ≈ 165 words/min ≈ 2.75 words/s, CODE):

| Answer length | Speaking time | End of your speech → silence again (p50) |
|---:|---:|---:|
| 5 words | ≈ 1.8 s | ≈ 2.6 s |
| 10 words (training target ≤ 55 chars) | ≈ 3.6 s | ≈ 4.4 s |
| 15 words | ≈ 5.5 s | ≈ 6.3 s |
| 20 words | ≈ 7.3 s | ≈ 8.1 s |
| 30 words | ≈ 10.9 s | ≈ 11.7 s |

This is why speed training caps answers short: every word not
generated saves ≈ 360 ms of talking, which dwarfs every transport
optimisation in the table above. HUD text, by contrast, is readable
the moment tokens land (60 ms render coalescing, CODE) — glance
beats listen for anything long.

## Stopping it — barge-in

| Trigger | Path | Budget to silence |
|---|---|---:|
| Halo click / Watch tap / phone tap | BLE event 10–50 ms → TTS stop + queue flush | **≤ 150 ms** p50 |
| Spoken "stop" / "Jarvis, stop" | partial STT match 200–300 ms after word end → same flush | **≤ 600 ms** p50 |
| New ask while speaking | generation counter increments, stale queue discarded | CODE (`_ttsGeneration`) |

Design rules that keep stop fast, all CODE or BUDGET-labelled:
TTS queue holds at most the current sentence plus one; audio buffer
kept ≤ 200 ms so there is little pre-rendered speech to drain;
stream abort is sent to the gateway and late tokens are discarded
by generation check, never spoken. Echo cancellation for
listen-while-speaking on the glasses mic is unproven hardware work —
until then, click-to-stop is the guaranteed path and voice stop is
best-effort.

## Where the milliseconds actually live

1. **Endpointing (300–500 ms)** — waiting to be sure you finished.
   Tunable: shorter silence = faster, more cut-offs. Partial-
   transcript ask pre-send is the future shave.
2. **TTS first audio (150–300 ms)** — pre-warm helps (CODE);
   clause-level start (≥6 words, CODE) already avoids waiting for
   the full sentence.
3. **Relay vs direct tailnet (±160 ms × 2)** — check the path
   before blaming the model.
4. **TTFT (74–101 ms measured)** — already small; prompt diet and
   resident warm model keep it there. Vision is ~5× text.
5. **Decode (8.2 ms/token)** — irrelevant to first word, decisive
   for answer length, and answer length is speaking time.

## Measurement plan (when hardware lands)

Log per ask, phone-side monotonic clock: `t_wake_end`,
`t_endpoint`, `t_ask_sent`, `t_ttft` (gateway already returns
`ttft_ms`/`latency_ms`), `t_first_clause`, `t_tts_start`,
`t_audio_out`, `t_stop_request`, `t_silent`. Report p50/p95 per
stage, warmup excluded, GPU temp/power/VRAM attached per the
[ENERGY.md](ENERGY.md) rule. Any stage that misses budget gets
named in the stress log, failures included — same law as
everything else here.

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
