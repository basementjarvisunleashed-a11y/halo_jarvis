# Pinnacle stress v2 — start slow, rev up, scored, no repeats

HgX, 2026-12-24: "stop asking the same old questions, you are not stress
testing anything" — then, after three failed script attempts: "go thru it
and re do it, start it slow and rev up." This is that redo, clean.

## What the old tests proved, and what they did not

- Epic 1-hour: 4,339 asks, 0 fails, median 433 ms, p95 512 ms.
- Overnight 8-hour: 37,130 asks, 0 fails, median 163 ms, p95 503 ms.
- Both used a handful of rotating prompts. That proves endurance, latency
  stability, no crash, no overheat. It proves nothing about correctness on
  unseen questions. Endurance repeats are commodity; scored accuracy under
  load, published raw, is the differentiator.

## The ramp: slow first, then rev

Script: `scripts/stress-pinnacle.ps1` (PowerShell 5.1, pure ASCII, Acer,
abliterated Qwen3.5-2B resident — no other model ever touches the GPU).

| Phase | Pacing | Categories |
|---|---|---|
| 1 WARM | 2000 ms | text only: math, geography, translation, errand-price, family-time |
| 2 REV | 1000 ms | text + vision-price, vision-label, bench-unit, document |
| 3 PINNACLE | 500 ms | all 13 categories + real memory write/recall every 50th ask |

Phase lengths scale with run length, capped: phase 1 ends at
min(30 min, 10% of run), phase 2 at min(60 min, 25% of run). A 24-hour run
warms 30 minutes, revs to the 1-hour mark, then runs full pinnacle for
23 hours. A 15-minute proof run (`-Hours 0.25`) still shows all three
phases (boundaries at 90 s and 225 s), so the ramp itself is proven before
committing a day to it. Phase changes print live; every CSV row carries its
phase, so warm/rev/full numbers can be separated honestly afterwards.

## Unique, scored questions

- Combinatorial seeded generation (seed printed, reproducible). Templates x
  names x items x stores x places x numbers x times x prices. A `HashSet`
  de-duplicates in-run: a duplicate prompt is regenerated, never sent.
  Prompt space is millions, so a 24-hour run cannot repeat itself.
- Every case carries a computed expected answer. Scoring: exact number
  (tolerance for unit conversions), substring, all-of (exact JSON), any-of
  (ambiguous/unreadable — "uncertain" is correct, guessing is wrong).
- Categories: math, bench-unit (Nm/km/C/kg/mm), errand price comparison,
  family time arithmetic, Hindi/Gujarati translation (transliteration),
  geography, document field extraction, exact JSON, reasoning
  (train/area/sequence/age), ambiguous, vision-price (varied items,
  $0.99-$99.99, 640 px, varied font/position — dollars must survive),
  vision-label (gate/serial/torque/room), memory store+recall.
- CSV per ask (`D:\halo-pinnacle-stress.csv`): elapsed, ask #, phase,
  category, vision flag, complete ms, gateway ttft_ms, ok, correct,
  expected, prompt, answer. Summary every 240 asks: fails, accuracy %,
  median, p95, GPU temp/VRAM. Final: per-category accuracy table.
- Warmup first (`POST /v1/halo/warmup`, text + vision generation) so cold
  encoder cost does not pollute the first asks.

## Why v1 failed, and what v2 does differently

Transparently: attempts 1-3 on 2026-12-24 died in the bench-unit generator
with PowerShell `op_Multiply`/`op_Addition` and null-array errors while the
model and gateway stayed healthy (54 requests, 0 errors, 298 ms avg).
Root causes were PowerShell traps, not the build:

1. Computed values inside array literals parse as array-times-scalar.
   v2 computes into a variable first, then uses it.
2. Nested arrays passed through helper functions get flattened/unrolled
   unpredictably. v2 has no nested arrays: pairs are pipe-delimited strings
   (`"Canada|Ottawa"`), split after picking.
3. Untyped generated values drifting into `Object[]`. v2 casts every
   generated value explicitly: `[int]`, `[double]`, `[string]`.
4. A null/invalid case crashed the scoring loop. v2 validates every case
   before sending; a bad case is skipped and regenerated (max 50 tries),
   counted as `skipped`, never sent, never fatal.

## Run it

15-minute proof first (Admin PowerShell, model loaded, VRAM ~3.2 GB):

```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/basementjarvisunleashed-a11y/halo_jarvis/main/scripts/stress-pinnacle.ps1" -OutFile "$env:TEMP\stress-pinnacle.ps1"; powershell -ExecutionPolicy Bypass -File "$env:TEMP\stress-pinnacle.ps1" -Hours 0.25
```

Ultimate 24-hour run: same paste with `-Hours 24`. Ctrl+C stops; the CSV
on D: is the proof either way. Publish the numbers whatever they are.

## Honest limits

- Synthetic vision images (rendered text), not camera photos of real labels.
- Hindi/Gujarati scored on transliteration (Halo HUD font is basic Latin;
  native script goes via phone TTS until font support lands).
- Substring scoring can credit a right answer inside a rambling one;
  answer-shape enforcement in the gateway narrows this, it does not erase it.
- Script syntax was reviewed line-by-line for PowerShell 5.1 traps; it has
  not executed on the Acer yet. The 15-minute proof run is the first proof.
  Nothing here is claimed measured until that DONE line lands.
