# Simulator

Tools to exercise the Halo Jarvis bridge without glasses. Stdlib only.

| Tool | Purpose |
|---|---|
| `halo_sim.py` | One ask (text/image) or a Jarvis/REA scenario pack; prints JSON. |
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

## Jarvis / REA scenarios

Read-only prompt packs proving each skill shape end to end before hardware:
`rea` (awareness brief), `bench` (bench copilot, vision), `stack` (read-only
stack sentinel), `drill` (Security+ teach-back), `family` (family caption
layer), `translate` (HUD-short translation). Default transport is the proven
text/voice/vision wire modes with a `[MODE]` prompt tag; `--wire-mode` sends
the scenario name as gateway `mode` once the gateway accepts skill modes.

```bash
python3 simulator/halo_sim.py --list-scenarios
HALO_BRIDGE_TOKEN=test-token python3 simulator/halo_sim.py \
  --gateway http://127.0.0.1:18766 --scenario all
HALO_BRIDGE_TOKEN=test-token python3 simulator/halo_sim.py \
  --gateway http://127.0.0.1:18766 --scenario rea --stream
```

Proven 2026-12-22 against mock gateway: **6/6 scenarios passed**, streaming
REA TTFT 31 ms client-side (mock; not glasses latency). Bench degrades to
text without `--image` and asks for a photo. No scenario grants shell,
spending, seeds, or passwords; model output is not proof of action.

See `docs/stress-testing.md` for scenario definitions and safety rules,
and `docs/latency.md` for the latency budget and optimization levers.
