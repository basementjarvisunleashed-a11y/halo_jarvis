# Halo Jarvis Bridge

Sovereign wearable platform for Brilliant Labs Halo:

```text
Halo glasses
  | Bluetooth LE (official Brilliant SDK, Lua HUD)
iPhone Pro Max bridge app (Flutter, primary) + iPad console + Apple Watch companion
  | WatchConnectivity to iPhone; Android bridge is backup only
  | Tailscale only
Acer gateway (Python, loopback + Tailscale Serve)
  | loopback OpenAI-compatible API
Unsloth Studio/Desktop local model
```

## Core loop

1. Long-click Halo to capture a photo and ask the local model what you are seeing, or use phone voice/text.
2. Phone bridge sends prompt + optional image to the Acer gateway over Tailscale.
3. Gateway authenticates the bridge token, calls Unsloth, returns a spoken answer plus HUD-safe short text.
4. Phone speaks the answer and pages short text on the Halo display. Single/double click page through it.

## Repository map

- `apps/phone_bridge/` — Flutter bridge app: iPhone Pro Max primary, iPad universal, Android backup.
- `apps/watch_bridge/` — SwiftUI Apple Watch companion via WatchConnectivity to iPhone.
- `glasses/` — Halo Lua HUD application and notes.
- `services/acer-gateway/` — zero-dependency Python gateway for the Acer.
- `protocol/` — phone/gateway wire contract.
- `simulator/` — CLI simulator for gateway testing without glasses.
- `deploy/acer/` — Windows PowerShell preflight/install/Tailscale/rollback scripts.
- `docs/` — architecture, phone, Acer/Tailscale, security, threat model, status.

## Local proof without hardware

```bash
cd services/acer-gateway
python3 -m unittest discover -s tests -v

HALO_BRIDGE_TOKEN=test-token HALO_MOCK_MODEL=1 HALO_GATEWAY_PORT=8765 \
  python3 run_gateway.py
```

In another terminal:

```bash
HALO_BRIDGE_TOKEN=test-token python3 simulator/halo_sim.py \
  --gateway http://127.0.0.1:8765 \
  --prompt "Status report, Jarvis."
```

## Real Acer path

1. Run Unsloth on the Acer and load the chosen local model.
2. Create an Unsloth API key in Settings → API.
3. Follow `docs/acer-tailscale-runbook.md` to install the gateway and expose it only through Tailscale Serve.
4. Build/install the phone bridge, enter the Acer MagicDNS gateway URL and bridge token.
5. Pair Halo, grant Bluetooth permissions, test text, then voice, then photo/vision.

## Honest status

Built and locally tested: gateway incl. streaming TTFT path, protocol, simulator, mock end-to-end ask.

Built but unproven until hardware/toolchain proof: Flutter phone bridge compilation, iOS signing/background BLE, Halo pairing, Lua HUD on physical glasses, Halo microphone duplex/LC3 voice path, Acer deployment, real Unsloth model latency/vision.

Not built: public cloud service, Noa replacement account system, always-on covert recording, payment/secrets handling on glasses.

See `docs/STATUS.md` for the proof/gap ledger.
