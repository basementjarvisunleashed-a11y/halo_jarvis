# J.A.R.V.I.S. on Halo

> **SPEED IS THE LAW.** This project is about speed: smallest fast vision model entirely on GPU, streaming, sentence-early speech, instant HUD. See docs/halo-model.md.

**Joint-Ambient-Ready-Variance-Intelligence-System — sovereign wearable edition.**

Brilliant Labs Halo glasses talking to your own local model. No cloud brain,
no subscription gatekeeper, no data leaving your tailnet.

```text
Halo glasses (Lua HUD, camera, button)
  | Bluetooth LE
iPhone Pro Max bridge (primary) ---- Apple Watch companion (glance + trigger)
iPad console (universal)              Android bridge (backup only)
  | Tailscale only (Serve HTTPS, never Funnel)
Acer gateway (Python, loopback, DPAPI secrets)
  | loopback OpenAI-compatible API
Unsloth local model (your hardware, your weights, your rules)
```

## MuseLink extraction (2026-12-23)

Our build on top of MuseLink's build (MIT, Copyright (c) 2026 Aenvo):
upstream vendored verbatim in `third_party/muselink/`, its engineering
implemented natively in the gateway (binary/chunked photo transfer,
idempotent DAG tasks + push feed, indexed search, scoped hashed tokens,
timed grants, approval tiers, fail-closed exec, audit/redaction), and a
MuseLink-inspired `/console` dashboard. Local model orders:
`docs/UNSLOTH.md`. Full map: `docs/engineering-extraction.md`.


## Proven numbers (2026-12-23, real Acer hardware)
TTFT ~74 ms median, decode ~130 tok/s, gateway ask 375-413 ms,
vision OCR 5/5 at 566-976 ms, VRAM 3.2/6 GiB. Full method:
[docs/BENCHMARKS.md](docs/BENCHMARKS.md).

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
