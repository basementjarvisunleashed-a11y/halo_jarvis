# Turnkey installers

Anyone who buys Brilliant Halo glasses can run Jarvis from day one:
clone this repo on the computer that hosts your local model, run one
installer, pair the phone, pair the glasses.

```bash
git clone https://github.com/basementjarvisunleashed-a11y/halo_jarvis.git
cd halo_jarvis
```

| Platform | Command |
|---|---|
| Windows | `powershell -ExecutionPolicy Bypass -File install\install-windows.ps1` |
| macOS | `./install/install-macos.sh` |
| Linux | `./install/install-linux.sh` |
| Docker | `docker compose -f install/docker-compose.yml up -d --build` (create `install/.env` first, see the compose file) |

Full walkthrough: [docs/quickstart-15-minutes.md](../docs/quickstart-15-minutes.md).

## What the installer does

1. Checks prerequisites: Python 3.10+, Tailscale, Unsloth reachability.
2. Creates `~/.halo-jarvis/gateway.env` (owner-only permissions) with a
   generated bridge token — preserved on re-runs — and a fresh one-time
   8-digit pairing code on every run.
3. Prompts for your Unsloth API key (hidden input) if not already set.
4. Starts the gateway on loopback `127.0.0.1:8765`, verifies `/health`.
5. Configures Tailscale Serve HTTPS 8443 (tailnet only, **never Funnel**)
   and prints the gateway URL + pairing code for the phone app.

Re-running is safe and idempotent. Useful flags: `--mock` / `-Mock`
(prove wiring without Unsloth), `--check-only`, `--no-serve`,
`--rotate-token`, `--port`, `--unsloth-url`.

## Honest manual gates

No installer can remove these; they are yours by design:

- **Unsloth API key** — created by you in Unsloth Settings → API.
  It never leaves the host computer.
- **Apple signing** — iPhone/iPad/Watch builds need your Apple ID
  (free team = 7-day installs) or a paid Developer account for
  TestFlight. See `apps/phone_bridge/README.md`.
- **Tailscale sign-in** — same tailnet on host and phone.
- **Halo pairing** — Bluetooth pairing happens in the phone app.

## Security notes

- Gateway binds loopback; Docker publishes loopback only. Tailscale
  Serve is the only door. Never Funnel, never port-forward 8765.
- Bridge token and Unsloth key live only in `~/.halo-jarvis/gateway.env`
  (or `install/.env` for Docker). Never commit them.
- Pairing codes are single-use per gateway start; re-run the installer
  (or restart the container) to mint a new one.
- Windows always-on hardened service (DPAPI + scheduled task):
  see `deploy/acer/` instead of the day-one script.
