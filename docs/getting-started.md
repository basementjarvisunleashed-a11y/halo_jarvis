# Getting started — Jarvis on your Halo, day one

You bought Brilliant Labs Halo glasses. This guide turns them into Jarvis:
glasses that talk to **your own AI model on your own computer**, over your
own private network. No cloud brain, no subscription for the intelligence.

If you get stuck at any step, jump to [troubleshooting.md](troubleshooting.md).
Short answers live in [faq.md](faq.md). Building the phone/watch apps is
covered step by step in [build-the-apps.md](build-the-apps.md).

## The big picture (60 seconds)

Five pieces, each doing one job:

| Piece | Job |
|---|---|
| **Halo glasses** | Camera, button, tiny display. It is a sensor and screen — it holds no secrets. |
| **Phone bridge app** | Talks Bluetooth to the glasses; sends your question onward; speaks the answer. iPhone is the main target, iPad is a bigger console, Android is backup. |
| **Apple Watch app** (optional) | Glance and tap-to-ask. It talks to the iPhone, never directly to the glasses. |
| **Gateway** | A small program on your home computer. It checks your phone is allowed, then asks the model. |
| **Local model (Unsloth)** | The actual brain, running on your computer's GPU/CPU. |

Your phone reaches the gateway through **Tailscale**, a private network
only your own devices can join. Nothing is exposed to the public internet.

```text
Halo --Bluetooth--> Phone --Tailscale (private)--> Gateway --> Unsloth model
```

## What you need

- Halo glasses, charged
- iPhone (main path), optionally iPad, Apple Watch, or an Android phone
- A home computer that can stay on while you use the glasses:
  Windows laptop/desktop, Mac, or Linux box. A GPU helps a lot; a modern
  CPU works with a small model, just slower.
- Free accounts: Tailscale (private network) and, for iPhone app installs
  beyond 7 days, an Apple Developer account (see
  [build-the-apps.md](build-the-apps.md)).

## Step 1 — Unbox, charge, first power-on

1. Charge the glasses fully with the supplied magnetic USB-C cable before
   first use. A full charge avoids pairing weirdness from a flat battery.
2. Put them on and check the display focus adjustment so text is sharp
   for your eyes. If you wear prescription lenses, Halo takes separate
   prescription inserts — order those through the lens partner Brilliant
   Labs points to; the Jarvis software does not care either way.
3. Find the button under the left arm. That is your main control:
   - **Long-click** — take a photo and ask "What am I looking at?"
   - **Single / double click** — page forward/back through a long answer
     on the display.

## Step 2 — Noa app vs Jarvis bridge: pick your brain

Halo ships with Brilliant Labs' own app, **Noa**. Understand the split:

| | Noa (stock) | Jarvis bridge (this repo) |
|---|---|---|
| Brain | Brilliant Labs' cloud AI | Your model, on your computer |
| Cost | Free tier, paid plans for more | Your electricity |
| Privacy | Photos/questions go to their servers | Photos/questions stay on your devices |
| Setup | Install and sign in | This guide (~1 hour first time) |
| Offline/home-only | Needs internet | Works on your home network/tailnet |

You may install Noa first to check the glasses work, update firmware, and
learn the hardware. That is a sensible day-one move. But **only one app
can own the Bluetooth connection at a time**: when you switch to Jarvis,
close/disconnect Noa so the bridge can pair. Jarvis does not use a Noa
account at all.

## Step 3 — Install Tailscale (your private network)

Tailscale is how your phone finds your home computer from anywhere,
without opening ports to the internet.

1. Create a free account at [tailscale.com](https://tailscale.com).
2. Install Tailscale on the **home computer** and sign in.
3. Install Tailscale on your **phone** (and iPad if using one) and sign in
   with the **same account**.
4. In the Tailscale admin console, enable **MagicDNS** and **HTTPS
   certificates** if prompted — the gateway address depends on them.
5. Note your computer's Tailscale name. It looks like
   `your-computer.your-tailnet.ts.net`. You will type it into the phone
   app later. Never share your tailnet name publicly with other details;
   treat it like a home address.

Check: on the phone, with Tailscale connected, your computer should show
as online in the Tailscale app.

## Step 4 — Install Unsloth and load a model

Unsloth runs the AI model locally and serves it to the gateway.

1. Install **Unsloth Studio/Desktop** on the home computer from
   [unsloth.ai](https://unsloth.ai) and open it.
2. Download a model. Start smaller than you think:
   - **Text-only start:** a small instruct model (roughly 3–9B parameters,
     quantized GGUF) answers fast and proves the loop.
   - **Vision ("what am I looking at?"):** you need a vision-capable model
     with its vision projector loaded. Bigger and slower — add it after
     text works.
3. Load the model and leave Unsloth running. The loaded model is the one
   Jarvis will use.
4. Create an API key: Unsloth **Settings → API** → create key. Copy it
   somewhere safe for Step 5. This key never leaves your home computer —
   the phone never sees it.

Sanity check: Unsloth's local API normally lives at
`http://127.0.0.1:8888/v1` on that computer. If your install uses a
different port, note it; the gateway can be pointed at it.

## Step 5 — Install the gateway (choose your computer)

The gateway is a small zero-dependency Python program in
`services/acer-gateway/`. It listens only on the computer itself
(`127.0.0.1:8765`); Tailscale Serve is the only door in, and only for
your devices. **Never use Tailscale Funnel for the gateway** — Funnel
publishes to the public internet. Serve is private; Funnel is not.

### Windows laptop/desktop (the proven path)

The full scripted install — preflight, install, Serve, health check,
update/rollback — is in the
[Acer + Tailscale runbook](acer-tailscale-runbook.md). Follow it in order;
it takes about 15 minutes. In short:

```powershell
# In deploy\acer, from an elevated PowerShell:
powershell -NoProfile -ExecutionPolicy Bypass -File .\00-Preflight.ps1 -SourcePath C:\path\to\acer-gateway
powershell -NoProfile -ExecutionPolicy Bypass -File .\01-Install-Gateway.ps1 -SourcePath C:\path\to\acer-gateway -StartNow
powershell -NoProfile -ExecutionPolicy Bypass -File .\02-Configure-TailscaleServe.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\04-HealthCheck.ps1 -AskTest
```

The installer asks (hidden input) for your Unsloth API key and a gateway
token, stores them encrypted for your Windows user (DPAPI), and registers
a scheduled task so the gateway starts at logon and restarts on failure.

### Mac

No installer script yet — run it directly:

```bash
cd services/acer-gateway
export HALO_BRIDGE_TOKEN="choose-a-long-random-token"
export HALO_PAIRING_CODE="12345678"   # your one-time phone pairing code
export UNSLOTH_API_KEY="paste-your-unsloth-key"
python3 run_gateway.py
```

Then expose it to your tailnet only:

```bash
tailscale serve --bg --https=8443 http://127.0.0.1:8765
```

Keep the gateway running (a terminal, or wrap it in a launchd service
once it works).

### Linux

Same as Mac: Python 3.10+, the same environment variables,
`python3 run_gateway.py`, then the same `tailscale serve` command.
Wrap it in a systemd user service once proven.

### Docker

There is no committed Dockerfile yet. The gateway is plain Python, so a
minimal container works — mount the code, pass the same environment
variables, and publish the port **only to localhost**:

```bash
docker run --rm -p 127.0.0.1:8765:8765 \
  -v "$PWD/services/acer-gateway:/app" -w /app \
  -e HALO_BRIDGE_TOKEN="choose-a-long-random-token" \
  -e HALO_PAIRING_CODE="12345678" \
  -e UNSLOTH_API_KEY="paste-your-unsloth-key" \
  -e UNSLOTH_BASE_URL="http://host.docker.internal:8888/v1" \
  python:3.12-slim python run_gateway.py
```

Notes: Unsloth usually runs on the host, hence `host.docker.internal`
(on Linux add `--add-host=host.docker.internal:host-gateway`). Then run
the same `tailscale serve` command on the host. Do not publish the
gateway port on all interfaces.

### Prove the gateway before touching the phone

On the home computer, open `http://127.0.0.1:8765/health` — you should
see `{"ok": true, ...}`. Then on your phone (Tailscale connected), open
`https://your-computer.your-tailnet.ts.net:8443/health` in the browser.
Same reply means the private path works end to end.

**No model yet?** Mock mode proves phone↔gateway wiring without Unsloth:
set `HALO_MOCK_MODEL=1` and the gateway answers with canned text. Mock
answers prove plumbing, never that the real model works.

## Step 6 — Install the phone bridge app

There is no App Store download yet; you build the app from this repo.
That sounds scary and is mostly clicking. Full instructions:
[build-the-apps.md](build-the-apps.md). The short version:

- **iPhone/iPad:** Flutter + Xcode on a Mac; free Apple ID = reinstall
  every 7 days, paid Developer account = TestFlight (90-day builds).
- **Android (backup):** build an APK and sideload it, or `flutter run`.
- **Apple Watch (optional):** add the watch target in Xcode; it installs
  with the iPhone app.

## Step 7 — Pair the phone with the gateway (pairing code)

You never type the long gateway token by hand. Instead:

1. The gateway starts with a one-time **8-digit pairing code** (you set it
   during install, or via the `HALO_PAIRING_CODE` environment variable).
2. In the bridge app's Settings, enter the gateway address:
   `https://your-computer.your-tailnet.ts.net:8443`
3. Enter the pairing code and tap **Pair**. The phone exchanges the code
   for the real token and stores it in the phone's secure storage
   (Keychain/Keystore). You never see or type the token.
4. The code is **single-use**: after pairing, it stops working. Pairing a
   second device (say, the iPad) needs a gateway restart with a fresh
   code. Wrong code = "not accepted"; used/expired code = "pairing
   closed" — restart the gateway with a new code and try again.

## Step 8 — Pair the Halo glasses

1. Make sure Noa (or any other Halo app) is closed/disconnected.
2. Open the Jarvis bridge app and grant Bluetooth permission.
3. Put the glasses on, keep the phone close, and start pairing/connect
   in the app. The HUD should show the Jarvis ready page.
4. Tap **Check gateway** in Settings to confirm phone→gateway→model.

Only one device owns the glasses at a time. If the iPad was connected,
disconnect it before pairing the iPhone, and vice versa. The Watch never
pairs with the glasses — it always goes through the iPhone.

## Step 9 — First ask checklist

Do these in order; each proves one more link in the chain:

- [ ] **Text ask** in the app: "Status report, Jarvis." Answer appears,
      is spoken, and shows on the HUD.
- [ ] **Voice ask** from the phone: same, hands-free.
- [ ] **Photo ask:** long-click the glasses button. HUD shows a
      "looking" state, then a short description of what you see.
      (Needs a vision model loaded in Unsloth.)
- [ ] **Paging:** ask something with a longer answer; single/double
      click through it on the display.
- [ ] **Watch ask** (if built): tap a quick prompt on the Watch; answer
      arrives with a haptic buzz.
- [ ] **Away test:** turn off phone Wi-Fi (mobile data only, Tailscale
      still connected) and ask again. It should still work — that is the
      whole point of the tailnet.

## Latency: honest expectations

Jarvis is designed to *feel* fast — the HUD acknowledges instantly,
answers stream in, and speech starts at the first sentence instead of
waiting for the whole reply. But the model still has to think:

- **First words:** target under ~2.5 seconds for a short text ask on a
  decent GPU with a small/medium model.
- **Photo asks:** add photo transfer over Bluetooth (a few hundred
  milliseconds to ~2 seconds) plus vision processing. A few seconds
  total is normal.
- **Slow answers usually mean:** big model, busy GPU (something else is
  using it), long answers, or Tailscale relaying instead of a direct
  connection. See [latency.md](latency.md) for the full budget and
  [troubleshooting.md](troubleshooting.md) for fixes.

The transport (Bluetooth + Tailscale + gateway) is measured in
milliseconds. Seconds live in the model. A smaller, faster model that
answers now beats a flagship model that answers after the moment passes.

## Privacy and security, plainly

- Your photos and questions travel phone → your computer over your
  private Tailscale network. They do not go to Brilliant Labs, OpenAI,
  or anyone else. There is no cloud fallback.
- The glasses and Watch hold **no passwords, keys, or payment ability**.
  Lose them and you have lost hardware, not accounts.
- The phone holds one revocable token in secure storage. The Unsloth
  API key never leaves the home computer.
- The gateway is reachable only by devices signed in to your tailnet,
  and only with the token. It is never published to the internet —
  if a guide ever tells you to enable Tailscale **Funnel** for this,
  stop; that is the wrong setting.
- The camera is deliberate: photos happen when you long-click, not
  continuously. Be thoughtful around other people anyway — glasses
  with a camera carry social weight even when idle.
- Model answers can be wrong. Jarvis will not claim an action happened
  unless a tool proved it, and nothing in this stack spends money or
  sends messages on its own.

Deeper reading: [security.md](security.md) and
[threat-model.md](threat-model.md).

## Where to go next

- Something broken → [troubleshooting.md](troubleshooting.md)
- Quick questions → [faq.md](faq.md)
- Build details → [build-the-apps.md](build-the-apps.md),
  [phone-bridge.md](phone-bridge.md), [apple-watch.md](apple-watch.md)
- What is proven vs built vs roadmap → [STATUS.md](STATUS.md),
  [../FEATURES.md](../FEATURES.md)
