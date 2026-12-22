# Quickstart: Jarvis on your Halo in 15 minutes

You bought Brilliant Halo glasses. This gets Jarvis — your own local
model, on your own hardware — answering through them today.

**You need:** Halo glasses, a phone (iPhone primary, Android backup),
a computer that will host the model (Windows/macOS/Linux), and
[Tailscale](https://tailscale.com/download) on computer + phone.

## Minute 0–3: Local model

1. Install [Unsloth](https://unsloth.ai) on your computer.
2. Load a model. A vision-capable model enables photo asks
   ("What am I looking at?"); text/voice work with any chat model.
3. Create an API key: Unsloth **Settings → API**. Keep it for step 2.
   (Skipping this? Use mock mode first to prove the wiring, add the
   real model after.)

## Minute 3–6: Gateway

```bash
git clone https://github.com/basementjarvisunleashed-a11y/halo_jarvis.git
cd halo_jarvis
```

- Windows: `powershell -ExecutionPolicy Bypass -File install\install-windows.ps1`
- macOS: `./install/install-macos.sh`
- Linux: `./install/install-linux.sh`
- Docker: create `install/.env`, then
  `docker compose -f install/docker-compose.yml up -d --build`

The installer checks prerequisites, generates your bridge token,
starts the gateway on loopback, sets up Tailscale Serve
(tailnet only, never Funnel), and prints:

```text
Gateway URL (enter in phone app): https://<host>.<tailnet>.ts.net:8443
Pairing code (one-time):          12345678
```

## Minute 6–11: Phone app

1. Install Flutter, then follow `apps/phone_bridge/README.md` to
   generate the runner projects and build for your phone.
2. **iPhone/iPad (primary):** set your signing team in Xcode.
   Free Apple ID = 7-day installs; paid Developer account =
   TestFlight (90-day). This gate is Apple's, not ours.
   **Android (backup):** sideload or `flutter run` directly.
3. Open the app → Settings → enter the gateway URL → **Pair** →
   enter the 8-digit code. The bridge token lands in secure storage.
4. Tap **Check gateway**. Green means phone → Tailscale → gateway
   → model is alive.

## Minute 11–15: Glasses

1. Charge/wake the Halo, keep it near the phone.
2. In the app, connect the glasses over Bluetooth and grant
   permissions. The Jarvis HUD uploads to the glasses.
3. Ask: type, speak, or **long-click the Halo button** for a photo
   ask. The answer streams back — first sentence spoken while the
   rest generates, short text paged on the HUD. Single click pages
   forward, double click back.
4. Apple Watch (optional): build `apps/watch_bridge/` with the same
   signing team; it talks through the iPhone, holds no token itself.

## Troubleshooting

- **Gateway URL unreachable:** Tailscale signed in on both devices?
  Host awake? Re-run the installer — it is idempotent and mints a
  fresh pairing code.
- **Pairing rejected:** codes are single-use per gateway start.
  Re-run the installer for a new code.
- **Model errors:** Unsloth running, model loaded, API key correct?
  Try `--mock` / `-Mock` to separate wiring problems from model ones.
- **Slow first answer:** model loading / GPU busy. Streaming means
  you hear the first sentence at first-token time, not full answer.

## Security, in one breath

Glasses and Watch hold no secrets or spending authority. The phone
holds only a revocable bridge token. The Unsloth key never leaves
the host. The gateway is loopback-only behind Tailscale Serve —
never Funnel, never port-forward. No cloud fallback by default.
