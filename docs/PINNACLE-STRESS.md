# Pinnacle stress — varied, scored, no repeats

HgX, 2026-12-24: "stop asking the same old questions, you are not stress
testing anything." Correct. The overnight run (37,130 asks, 0 fails, median
163 ms, p95 503 ms) proved **endurance and latency stability** with 5 rotating
text prompts + 3 vision images. It proved nothing about correctness on
unseen questions. This test fixes that.

## Design

Script: `scripts/stress-pinnacle.ps1` (PowerShell 5.1, pure ASCII, Acer).

- **Combinatorial generation, seeded RNG.** Every ask is generated from
  templates × names × items × places × numbers × times × prices. A
  `HashSet` de-duplicates prompts in-run; a duplicate is regenerated, never
  sent. Prompt space is millions (e.g. math alone: ~995×87×3 ≈ 260k;
  errand-price: 16 items × 30 store pairs × ~8.4M price pairs), so a 24 h
  run (~60–100k asks at 500 ms pacing) cannot repeat itself.
- **Accuracy scoring with known answers.** Each case carries an expected
  answer computed by the script, scored as exact-number (with tolerance for
  unit conversions), substring, all-of (JSON), or any-of (ambiguous →
  "uncertain" is the correct answer; guessing is scored wrong).
- **Categories** (weighted): math, bench-unit conversion (Nm/km/°C/kg/mm),
  errand price comparison, family time arithmetic, Hindi/Gujarati
  translation (transliteration), geography, document field extraction,
  exact JSON, multi-step reasoning (train/area/sequence/age), ambiguous
  (must say uncertain), vision-price (varied items, $0.99–$99.99, 640 px,
  varied font/position — dollars must survive), vision-label
  (gate/serial/torque/room).
- **Real memory proof every 50th ask:** unique card written via
  `POST /v1/halo/memory`, then recalled via search; scored hit/miss.
- **Metrics per ask in CSV** (`D:\halo-pinnacle-stress.csv`): elapsed, ask #,
  category, vision flag, complete ms, gateway `ttft_ms`, ok, correct,
  expected, prompt, answer (truncated). Summary every 240 asks: fails,
  accuracy %, median, p95, GPU temp/VRAM. Final: per-category accuracy table.
- **Warmup first** (`POST /v1/halo/warmup`, text + vision generation) so
  cold-encoder costs do not pollute the first asks — and are reported
  separately if warmup fails.

## Why this shape (project history + other GitHubs)

From `docs/COMPETITOR-GAP.md` (2026-12-24 survey): Noa ships voice/BLE on
the same Halo hardware with rationed cloud memory; DreamLayer (Halo) has
veil-gated structured memory and tiered latency budgets; MentraOS ships
glasses + offline STT/TTS + miniapps; Omi made MCP memory table stakes.
Nobody in that set publishes a scored, varied, long-run accuracy+latency
stress on a resident local model. Endurance-only repeats are commodity;
**accuracy under load, published raw, is the differentiator** — alongside
the already-proven abliterated-only resident 2B (74 ms TTFT median),
tailnet-only door, and unlimited unrationed local memory.

## Run it (Acer, Admin PowerShell, model loaded)

```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/scripts/stress-pinnacle.ps1" -OutFile "$env:TEMP\stress-pinnacle.ps1"
powershell -ExecutionPolicy Bypass -File "$env:TEMP\stress-pinnacle.ps1" -Hours 24
```

Short proof first: `-Hours 0.25` (15 min). Ctrl+C stops; CSV remains.
Seed is printed at start — same seed reproduces the same question stream.

## Gates (publish whatever the numbers are)

- 0 fails target over 24 h; any fail is named with its category.
- Accuracy reported per category, never blended away. Vision-price and
  ambiguous are the known weak spots (price $5.49 → ".49" on 2026-12-24);
  the currency guard must turn wrong digits into "uncertain", and this
  test measures whether it does.
- Median/p95 complete + TTFT, GPU temp/VRAM drift start vs end.
- Unique-prompt count equals ask count (minus memory proofs).

## Honest limits

Synthetic 640 px rendered vision, not camera photos; transliteration
scoring for Hindi/Gujarati, not native script (HUD font limit); substring
scoring can credit a right answer inside a rambling one (answer-shape
validation in the gateway is what keeps answers short); single Acer,
single resident abliterated Qwen3.5-2B — no other model is downloaded or
installed for this test, per HgX ruling. Glasses pairing/voice remain
hardware proof, untouched by this script.
