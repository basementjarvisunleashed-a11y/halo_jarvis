# Architecture

## Decision

Halo is a sensor/display peripheral. The phone is the Bluetooth gateway. The Acer is the brain. Tailscale is the private transport. Unsloth is the model server. No component is exposed to the public internet.

```text
[Halo: camera, mics, button/taps, IMU, HUD, bone conduction]
        ^  BLE / Lua app
        v
[Phone bridge: Flutter + Brilliant SDK + STT/TTS + secure token storage]
        ^  Tailscale Serve HTTPS (tailnet only)
        v
[Acer gateway: auth, validation, session memory, display shaping]
        ^  127.0.0.1 OpenAI-compatible API + Unsloth key
        v
[Unsloth local model: text or vision]
```

## Why a gateway instead of phone -> Unsloth directly?

- The Unsloth API key never leaves the Acer.
- The phone gets a revocable bridge token with a narrow ask/status surface.
- Prompt shaping, HUD text truncation, image validation, rate limits, and session memory live in one auditable place.
- Future tools (stack status, calendar glance, Security+ drills) can be added behind explicit gateway endpoints without giving glasses or phone shell access.

## Trust boundaries

- Glasses: untrusted input device. No secrets, no spending authority, no shell.
- Phone: trusted gateway, holds bridge token in secure storage.
- Tailscale: device identity and encrypted transport; still require bridge token.
- Acer gateway: only component allowed to call Unsloth.
- Unsloth/model: generates text; model output is not proof an action happened.

## Failure behaviour

- Halo disconnected: phone shows disconnected state; text/voice ask can still test gateway.
- Tailscale down/Acer asleep: gateway request fails with a clear phone error; no cloud fallback by default.
- Unsloth closed/no model: gateway returns 503 with the reason.
- Text-only model + image: upstream may error; load a vision model for photo asks.
- Long answer: full answer spoken/paged; HUD receives short display text first.

## Roadmap after core loop proof

1. Physical Halo pairing + HUD paging proof.
2. Acer deployment + real Unsloth text ask over Tailscale.
3. Vision model photo ask.
4. Halo microphone audio path (PCM/LC3) replacing phone-mic voice input.
5. Read-only estate status cards behind explicit gateway endpoints.
6. iOS TestFlight/background BLE hardening; Android foreground-service hardening.
