# Benchmarks — measured, not estimated

Every number here comes from a log on the Acer. Estimates live in
`docs/latency-simulation.md` and are labelled as such. Nothing here is
a glasses end-to-end number until the physical Halo loop is measured.

## Overnight stress — 2026-12-23/24 (8 hours)

Acer gateway -> Unsloth, abliterated Huihui Qwen3.5-2B Q4_K_M resident
entirely on the RTX 2060 6 GB. Raw log: `halo-stress-overnight.csv`
(37,131 lines incl. header), independently re-graded 2026-12-24.

| Metric | Measured |
|---|---|
| Duration | 8.0 h (28,800 s elapsed) |
| Asks | 37,130 (24,754 text / 12,376 vision) |
| Failures | 0 |
| Median latency, overall | 163 ms |
| Median, text | 154 ms |
| Median, vision | 476 ms |
| p95 | 503 ms |
| p99 | 573 ms |
| Max single ask | 4,682 ms |
| Hourly medians | 165 / 163 / 165 / 163 / 163 / 161 / 162 / 161 ms |

No degradation across the night: hour 8 median (161 ms) is faster than
hour 1 (165 ms). Sustained ~1.29 asks/second for eight hours with zero
failures.

## Earlier stress — FINAL (2026-12-23)

4,339 asks, 0 fails, median 433 ms, p95 512 ms.

## Gaps, named

- Gateway->model numbers only. BLE photo transfer, phone, Tailscale
  away-from-home, HUD render and TTS are not in these figures.
- Physical Halo pairing / first live ask still pending (issue #1).
- Real-life 24/7 stress is the next proof, per HgX.

@basementjarvisu · basementjarvisunleashed@gmail.com
