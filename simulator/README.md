# Simulator

Tools to exercise the Halo Jarvis bridge without glasses. Stdlib only.

| Tool | Purpose |
|---|---|
| `halo_sim.py` | One ask (text or image file) to the gateway; prints the JSON answer. |
| `mock_unsloth.py` | Tiny OpenAI-compatible mock model server for gateway integration tests. |
| `stress.py` | Stress/latency harness: sequential, burst, soak, mixed text/vision, streaming TTFT. |

## Mock gateway + stress run

Start a mock gateway on a spare port. The raised rate limit is for local
mock stress only — never raise it on the real Acer gateway:

```bash
cd services/acer-gateway
HALO_MOCK_MODEL=1 HALO_BRIDGE_TOKEN=test-token HALO_GATEWAY_PORT=18766 \
  HALO_RATE_LIMIT_PER_MINUTE=100000 python3 run_gateway.py
```

In another terminal:

```bash
HALO_BRIDGE_TOKEN=test-token python3 simulator/stress.py \
  --gateway http://127.0.0.1:18766 \
  --scenario all --requests 50 --concurrency 4 --duration 3 \
  --warmup 5 --json-out /tmp/halo-stress-mock.json
```

## Real Acer run (explicit acknowledgement)

The harness refuses non-localhost gateways, concurrency above 4, more than
200 requests per scenario, or soaks over 120 s unless `--real-model-ack`
is passed. Pace real runs under the gateway rate limit
(default 120 asks/minute/client IP) with `--max-rps 1`:

```bash
HALO_BRIDGE_TOKEN=... python3 simulator/stress.py \
  --gateway https://<acer>.<tailnet>.ts.net:8443 \
  --scenario sequential,stream --requests 10 --concurrency 1 \
  --max-rps 1 --real-model-ack \
  --budget-ttft-p95-ms 1500 --budget-p95-ms 6000
```

See `docs/stress-testing.md` for scenario definitions and safety rules,
and `docs/latency.md` for the latency budget and optimization levers.
