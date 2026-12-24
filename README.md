<div align="center">

# 🔵 Halo Jarvis

### J.A.R.V.I.S. on Brilliant Labs Halo — sovereign, local, epic speed — Brilliant Labs Halo glasses + abliterated Qwen3.5 local AI

[![TTFT](https://img.shields.io/badge/TTFT-74ms-6ee7ff)](docs/BENCHMARKS.md)
[![Decode](https://img.shields.io/badge/decode-130_tok%2Fs-6ee7ff)](docs/BENCHMARKS.md)
[![OCR](https://img.shields.io/badge/OCR_gate-5%2F5-green)](docs/BENCHMARKS.md)
[![Stress](https://img.shields.io/badge/overnight_8h-37130_asks_0_fails-green)](docs/BENCHMARKS.md)
[![Tailnet](https://img.shields.io/badge/tailnet-only-blue)](docs/UNSLOTH.md)
[![Platforms](https://img.shields.io/badge/platforms-6-purple)](docs/PLATFORMS.md)
[![License](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

**[Website](https://basementjarvisunleashed-a11y.github.io/halo_jarvis/) ·
[Benchmarks](docs/BENCHMARKS.md) · [Epic features](docs/EPIC-FEATURES.md) ·
[Landscape](docs/HALO-LANDSCAPE.md) · [Discussions](https://github.com/basementjarvisunleashed-a11y/halo_jarvis/discussions) ·
[Releases](https://github.com/basementjarvisunleashed-a11y/halo_jarvis/releases) · [100% Transparency](TRANSPARENCY.md) · [Epic Unique](docs/EPIC-UNIQUE.md)**

| 74 ms TTFT | 37,130 asks / 0 fails | 163 ms median · 503 ms p95 | 4,339 / 0 in 1 h |
|---|---|---|---|
| first token, abliterated Qwen3.5-2B | overnight 8 h stress FINAL | overnight, RTX 2060 6 GB | epic 1-hour stress |

</div>

```text
Halo glasses (Lua HUD)
  | Bluetooth LE
iPhone bridge + Watch
iPad console / Android
  | Tailscale Serve only
Acer gateway (loopback)
  | loopback API
Unsloth abliterated model
```

## MuseLink extraction (2026-12-23)

Our build on top of MuseLink's build (MIT, Copyright (c) 2026 Aenvo):
upstream vendored verbatim in `third_party/muselink/`, its engineering
implemented natively in the gateway (binary/chunked photo transfer,
idempotent DAG tasks + push feed, indexed search, scoped hashed tokens,
timed grants, approval tiers, fail-closed exec, audit/redaction), and a
MuseLink-inspired `/console` dashboard. Local model orders:
`docs/UNSLOTH.md`. Full map: `docs/engineering-extraction.md`.


## Proven numbers (real Acer hardware, 100% transparent)
- **Overnight 8 h stress FINAL (2026-12-23 17:29 → 2026-12-24 01:29 ET): 37,130 asks, 0 fails, median 163 ms, p95 503 ms**, max 4,682 ms. GPU 52-58 °C, VRAM ~3.2 GB stable, no degradation (hourly median 172→163 ms). Mixed text/vision every 3rd ask, 500 ms pacing.
- **Epic 1-hour stress: 4,339 asks, 0 fails, median 433 ms, p95 512 ms.**
- **TTFT ~74 ms median** (66-84 ms), decode ~130 tok/s, gateway ask 375-413 ms, vision OCR 5/5 at 566-976 ms, VRAM 3.2/6 GiB.
- Resident model: abliterated Qwen3.5-2B only on the GPU, speed first. Plain English: asked all night, never crashed, never slowed, never overheated — an always-on brain you can trust. Full method + hourly lines: [docs/BENCHMARKS.md](docs/BENCHMARKS.md) · [docs/STRESS-TRANSPARENCY.md](docs/STRESS-TRANSPARENCY.md). Next: real-life 24/7 stress ([docs/REAL-LIFE-STRESS.md](docs/REAL-LIFE-STRESS.md)), installer, glasses hardware proof (pairing unproven until hardware lands).

## Platforms
Linux, Windows (Acer-proven), macOS, Steam Deck, iPhone/iPad, Android:
[platforms/README.md](platforms/README.md) · [docs/PLATFORMS.md](docs/PLATFORMS.md).
Discussion seeds: [docs/DISCUSSIONS.md](docs/DISCUSSIONS.md).

## Why

AI glasses should be a sensor and display for intelligence you own — not a
terminal for someone else's cloud. Halo is open hardware with a Lua VM;
this project builds the entire sovereign stack around it: glasses HUD,
phone bridge, watch companion, tailnet gateway, local model, deployment,
simulation, and stress testing.

## Core loop

1. Long-click Halo: photo + "What am I looking at?" — or ask by voice/text,
   or tap the Watch.
2. iPhone bridge streams the ask over Tailscale to the Acer gateway.
3. Gateway authenticates, calls Unsloth, streams tokens back (TTFT measured).
4. First sentence is spoken while the rest streams; HUD pages short text.
   Single/double click pages. Watch shows status, latency, and answers.

## Status — honest count

Live and proven (2026-12-22): Acer gateway running as a scheduled task,
health through Tailscale Serve, streaming/TTFT, pairing, stress harness
(8,252 mock requests, 0 errors), emulator HUD proof, 8 gateway tests.

Built, awaiting device proof: iPhone/iPad Flutter bridge, Apple Watch app,
Android backup, physical Halo pairing, real Unsloth ask.

Full ledger: [FEATURES.md](FEATURES.md) · [docs/STATUS.md](docs/STATUS.md) ·
[ROADMAP.md](ROADMAP.md) · [CHANGELOG.md](CHANGELOG.md)

## Repository map

- `apps/phone_bridge/` — Flutter: iPhone primary, iPad universal, Android backup
- `apps/watch_bridge/` — SwiftUI Apple Watch companion + complication
- `glasses/` — Halo Lua HUD
- `services/acer-gateway/` — zero-dependency Python gateway
- `protocol/` — wire contracts (gateway + WatchConnectivity)
- `simulator/` — simulator, mock Unsloth, stress harness, HUD proof
- `deploy/acer/` — PowerShell preflight/install/Serve/rollback suite
- `docs/` — architecture, latency, security, threat model, runbooks, Pages site

## Quick proof (no hardware)

```bash
cd services/acer-gateway
python3 -m unittest discover -s tests -v
HALO_BRIDGE_TOKEN=dev-token HALO_MOCK_MODEL=1 python3 run_gateway.py
```

```bash
HALO_BRIDGE_TOKEN=dev-token python3 simulator/halo_sim.py \
  --gateway http://127.0.0.1:8765 --prompt "Status report, Jarvis." --stream
```

## Real path

Follow [docs/acer-tailscale-runbook.md](docs/acer-tailscale-runbook.md):
Unsloth loaded on the Acer, gateway installed, Serve on 8443, phone paired
with the one-time code, Halo paired over BLE. First text, then voice,
then vision.

## Security invariants

Halo and Watch hold no seeds, keys, passwords, shell, or spending authority.
Phone holds only a revocable bridge token. The Unsloth key never leaves the
Acer. Gateway binds loopback; Tailscale Serve is the only door; Funnel is
forbidden for the gateway. No cloud fallback by default.

## Licence

MIT — HGX Engineering. Open source from day one.

@basementjarvisu · basementjarvisunleashed@gmail.com
