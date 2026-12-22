# Stress testing the Halo Jarvis bridge

Harness: `simulator/stress.py` (stdlib only). It measures the gateway path
the phone bridge will use: `POST /v1/halo/ask` and
`POST /v1/halo/ask/stream` (SSE token events, then a `done` event).
Connections are keep-alive per worker thread, matching a well-behaved
phone bridge, so numbers reflect the warm path.

## Scenarios

| Scenario | Shape | What it proves |
|---|---|---|
| `sequential` | N asks, one at a time | Best-case per-ask latency, no queueing. |
| `burst` | N asks at `--concurrency` workers | Queueing/contention when asks overlap. |
| `soak` | Workers loop for `--duration` seconds | Stability, leaks, rate-limit behaviour over time. |
| `mixed` | Text + vision (`--vision-ratio`, synthetic 1x1 JPEG) | Image payload path and vision-mode overhead. |
| `stream` | SSE asks; TTFT = first token event | Time-to-first-token vs total answer time. |

Warmup asks (`--warmup`, default 3) run first and are excluded from stats,
so model/connection cold start does not pollute percentiles. Session IDs
are unique per request by default (`--session-mode unique`) to isolate
per-ask cost; use `--session-mode shared` to measure history growth cost.

## Output and budgets

Human table plus JSON (`--format human|json|both`, `--json-out PATH`):
per-scenario and overall count, error rate, status counts, throughput,
latency p50/p90/p95/p99/max, TTFT percentiles, server-reported latency.

Exit codes: `0` within budgets, `1` budget breach, `2` usage/safety
refusal. Configurable budgets: `--max-error-rate` (default 0.05),
`--budget-p50-ms`, `--budget-p95-ms`, `--budget-ttft-p95-ms`,
`--min-throughput-rps`.

## Safety gates (do not bypass casually)

The harness refuses to run without `--real-model-ack` when any of these
hold: gateway host is not localhost, `--concurrency > 4`,
`--requests > 200`, or `--duration > 120`. This stops an accidental
mock-tuned command from hammering the real Acer model.

The gateway also rate-limits asks per client IP
(`HALO_RATE_LIMIT_PER_MINUTE`, default 120). Unpaced burst/soak runs
against a default gateway measure 429s, not latency — observed directly
during harness bring-up. For real-model runs pace under the limit:

```bash
--max-rps 1        # ~60/min, safely under the 120/min default
```

Only raise `HALO_RATE_LIMIT_PER_MINUTE` on a local mock gateway.

## Exact commands

Mock (safe defaults, all scenarios):

```bash
cd services/acer-gateway
HALO_MOCK_MODEL=1 HALO_BRIDGE_TOKEN=test-token HALO_GATEWAY_PORT=18766 \
  HALO_RATE_LIMIT_PER_MINUTE=100000 python3 run_gateway.py
# other terminal:
HALO_BRIDGE_TOKEN=test-token python3 simulator/stress.py \
  --gateway http://127.0.0.1:18766 --scenario all \
  --requests 50 --concurrency 4 --duration 3 --warmup 5 \
  --json-out /tmp/halo-stress-mock.json
```

Real Acer over Tailscale (HgX-approved load only, gentle first):

```bash
HALO_BRIDGE_TOKEN=... python3 simulator/stress.py \
  --gateway https://<acer>.<tailnet>.ts.net:8443 \
  --scenario sequential,stream --requests 10 --concurrency 1 \
  --max-rps 1 --real-model-ack \
  --budget-ttft-p95-ms 1500 --budget-p95-ms 6000 --max-error-rate 0.01
```

Then, only if that is clean, a small burst (`--concurrency 2`) and a
30 s soak at `--max-rps 1`. Never soak the real model unpaced.

## Measured mock baseline (2026-12-22)

Local mock gateway (`HALO_MOCK_MODEL=1`, rate limit raised locally),
50 requests/scenario, concurrency 4, 3 s soak, 5 warmup:

| scenario | n | err% | rps | p50 ms | p95 ms | p99 ms | max ms | TTFT p95 ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| sequential | 50 | 0.0 | 3219 | 0.24 | 0.45 | 1.11 | 1.69 | – |
| burst | 50 | 0.0 | 2424 | 1.12 | 4.22 | 4.94 | 5.03 | – |
| mixed | 50 | 0.0 | 2950 | 0.98 | 2.55 | 3.20 | 3.72 | – |
| stream | 50 | 0.0 | 851 | 2.92 | 21.35 | 21.94 | 22.29 | 12.65 |
| soak | 8052 | 0.0 | 2680 | 0.97 | 1.96 | 27.85 | 43.76 | – |

Interpretation: gateway + loopback transport overhead is sub-millisecond
to a few milliseconds. On the real path, model TTFT/decode, BLE photo
transfer, and TTS will dominate by orders of magnitude — see
`docs/latency.md`. Mock numbers prove harness/gateway correctness, not
real-model latency.

## Known issues found by the harness

1. **Gateway rate limit masks latency.** Default 120 asks/min/IP turns
   unpaced burst/soak into 429s. Pace real runs (`--max-rps 1`); raise
   the limit only for local mock stress.
2. **SSE stream does not terminate cleanly.** After the `done` event the
   chunked body is not closed promptly: curl and a raw client both hang
   until timeout waiting for stream end. The harness stops at `done` and
   drops the connection; the phone bridge must do the same until the
   gateway closes the stream properly. This also costs a reconnect per
   streamed ask (visible in the stream scenario's lower throughput).
