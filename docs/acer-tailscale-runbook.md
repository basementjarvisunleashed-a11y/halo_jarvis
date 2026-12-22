# Acer + Tailscale runbook - Halo Jarvis bridge

The Acer side of the bridge. Core loop:

```text
Halo glasses --BLE--> phone bridge app --Tailscale (WireGuard)--> Acer
  Acer: Tailscale Serve (HTTPS 8443, tailnet-only)
        -> gateway 127.0.0.1:8765  (GET /health, GET /v1/halo/status,
                                    POST /v1/halo/ask)
        -> Unsloth http://127.0.0.1:8888/v1  (local model, Bearer API key)
  answer returns the same way: gateway -> Serve -> phone -> glasses
```

Design invariants, non-negotiable:

1. The gateway binds **127.0.0.1 only**. It is never reachable from the LAN
   or the internet directly.
2. **Tailscale Serve** is the only door, and it opens only for devices
   signed in to the tailnet. **Tailscale Funnel is never enabled** - Funnel
   is public internet exposure. The scripts refuse to run if Funnel is
   detected on the machine.
3. Unsloth stays on localhost. Its API key never leaves the Acer except
   inside the gateway process environment.
4. The phone presents a gateway token (`Authorization: Bearer ...`) that is
   distinct from the Unsloth key. Two locks, two keys.

## Prerequisites on the Acer

- Windows, an admin account for install steps, and the same account used
  day-to-day (DPAPI secrets and the scheduled task are bound to it).
- Python 3.10+ (`py` launcher or `python.exe` on PATH; not the Store stub).
- Tailscale installed, signed in to the tailnet, `tailscale up` connected.
  MagicDNS enabled in the admin console (gives `<acer>.<tailnet>.ts.net`).
  HTTPS certificates / Serve enabled for the tailnet if prompted.
- Unsloth Studio running with the model loaded and its API serving at
  `http://127.0.0.1:8888/v1`. Create the API key in
  Unsloth Studio > Settings > API. Keep it for the install prompt; do not
  put it in chat, git, or a plain-text file.
- The gateway source (`services/acer-gateway`) copied somewhere on the Acer,
  and this `deploy/acer` folder copied with it.
- Acer power settings: plugged in, sleep disabled while plugged in (or the
  bridge dies when the lid closes). Tailscale and the gateway task start at
  logon; for unattended recovery after reboot, enable Windows auto-logon
  only if that tradeoff is accepted explicitly - otherwise the bridge
  starts when HgX logs in.

## Install (exact order)

Open PowerShell **as administrator**, `cd` to the copied `deploy\acer`
folder, and run each step. Steps 0 and 4 are read-only.

```powershell
# 0. Read-only preflight: python, tailscale, unsloth, ports, source.
powershell -NoProfile -ExecutionPolicy Bypass -File .\00-Preflight.ps1 -SourcePath C:\path\to\acer-gateway

# 1. Install: copy gateway, write config, store DPAPI secrets, set ACLs,
#    register HaloJarvisGateway task (at logon, restart on failure), start.
#    Prompts (hidden input) for: Unsloth API key, then gateway token.
#    Or pre-set env vars UNSLOTH_API_KEY / HALO_BRIDGE_TOKEN in this shell.
powershell -NoProfile -ExecutionPolicy Bypass -File .\01-Install-Gateway.ps1 -SourcePath C:\path\to\acer-gateway -StartNow

# 2. Tailnet-only HTTPS exposure. Prints the exact phone settings.
powershell -NoProfile -ExecutionPolicy Bypass -File .\02-Configure-TailscaleServe.ps1

# 3. Optional defense-in-depth firewall rule (tailnet range only).
powershell -NoProfile -ExecutionPolicy Bypass -File .\03-Configure-Firewall.ps1

# 4. Verify, including one real question through the local model.
powershell -NoProfile -ExecutionPolicy Bypass -File .\04-HealthCheck.ps1 -AskTest
```

Every consequential script supports `-WhatIf` to preview without changing
anything, and is idempotent: re-running install preserves existing secrets
unless `-ResetSecrets` is passed.

## Phone settings (exact)

In the phone bridge app, enter:

| Setting | Value |
|---|---|
| Base URL | `https://<acer>.<tailnet>.ts.net:8443` |
| Health path | `/health` |
| Status path | `/v1/halo/status` |
| Ask path | `/v1/halo/ask` |
| Auth header | `Authorization: Bearer <gateway token chosen at install>` |
| Ask body | JSON, e.g. `{"prompt": "...", "mode": "text", "session_id": "phone-bridge"}` |

`<acer>.<tailnet>.ts.net` is this machine's MagicDNS name. Step 2 prints it
verbatim; `tailscale status` also shows it. Never substitute a public DNS
name, a LAN IP, or a Funnel URL. If MagicDNS is unavailable, the fallback is
the Acer's `100.x` tailnet IP with the same port - but then TLS certificate
validation will fail against Serve's certificate, so fix MagicDNS instead
of disabling verification in the app.

Phone prerequisites: Tailscale app installed, signed in to the same
tailnet, VPN switched on. iOS allows one active VPN at a time - if another
VPN takes over, Tailscale (and the bridge) drops until it is re-enabled.
First proof from the phone: open `https://<acer>.<tailnet>.ts.net:8443/health`
in the browser and confirm a JSON health response.

## Configuration reference

Install layout (default root `C:\ProgramData\HaloJarvis`):

```text
gateway\                   copied gateway source
config\config.json         non-secret settings (host, port, unsloth URL,
                           model, python path, entry point)
config\secrets.dpapi.json  DPAPI-encrypted Unsloth key + gateway token
logs\gateway-YYYYMMDD.log  daily logs, 14-day retention
backups\<timestamp>\       pre-update snapshots
Run-Gateway.ps1            scheduled-task entry point
lib\HaloCommon.psm1        shared helpers
```

Environment variables the wrapper sets for the gateway process:

| Variable | Source | Meaning |
|---|---|---|
| `HALO_GATEWAY_HOST` | config | bind host, always `127.0.0.1` |
| `HALO_GATEWAY_PORT` | config | bind port, default `8765` |
| `HALO_BRIDGE_TOKEN` | DPAPI secrets | bearer token the phone must present |
| `UNSLOTH_BASE_URL` | config | default `http://127.0.0.1:8888/v1` |
| `UNSLOTH_API_KEY` | DPAPI secrets | Unsloth Bearer key |
| `UNSLOTH_MODEL` | config (optional) | model id override if the gateway needs one |

If the gateway service renames any variable, update `Run-Gateway.ps1` and
this table together - they are the contract.

## Secrets handling

- Install prompts use hidden input (`Read-Host -AsSecureString`) or the
  `UNSLOTH_API_KEY` / `HALO_BRIDGE_TOKEN` environment variables of the
  installing shell. Values are never echoed or logged.
- At rest they are DPAPI-encrypted, decryptable only by the installing
  Windows user on this machine. The install tree ACL is restricted to that
  user + SYSTEM.
- The gateway token also lives in the phone app's keychain. Nowhere else.
  Not in git, not in chat, not in screenshots.
- Rotate either secret: re-run install with `-ResetSecrets -StartNow`,
  then update the phone token if the gateway token changed. Rotating the
  Unsloth key also means issuing a new key in Unsloth Studio and revoking
  the old one there.
- If the Windows user profile is recreated, DPAPI secrets will not decrypt;
  re-run install with `-ResetSecrets` as the new user.

## Logs

- Gateway + wrapper: `C:\ProgramData\HaloJarvis\logs\gateway-YYYYMMDD.log`
  (14-day retention, ASCII, timestamps; secrets and prompts must never be
  logged by the gateway - see `security.md`).
- Task state: `Get-ScheduledTask HaloJarvisGateway`,
  `Get-ScheduledTaskInfo HaloJarvisGateway`.
- Serve state: `tailscale serve status`. Tailnet state: `tailscale status`.
- `04-HealthCheck.ps1` prints the last 15 log lines with its checks.

## Update and rollback

```powershell
# Update (backs up first, health-gates, auto-rolls-back on failure):
powershell -NoProfile -ExecutionPolicy Bypass -File .\05-Update-Gateway.ps1 -SourcePath C:\path\to\acer-gateway

# List backups / roll back to newest / roll back to a specific one:
powershell -NoProfile -ExecutionPolicy Bypass -File .\06-Rollback.ps1 -List
powershell -NoProfile -ExecutionPolicy Bypass -File .\06-Rollback.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\06-Rollback.ps1 -BackupPath C:\ProgramData\HaloJarvis\backups\<timestamp>
```

Updates never touch secrets, Serve, or the firewall rule. Backups contain
gateway code + config + wrapper only - no secrets - so they are safe to keep.

## Uninstall

```powershell
# Remove task + Serve entry + firewall rule; keep files for instant reinstall:
powershell -NoProfile -ExecutionPolicy Bypass -File .\07-Uninstall.ps1

# Also delete the install tree (config, DPAPI secrets, logs, backups):
powershell -NoProfile -ExecutionPolicy Bypass -File .\07-Uninstall.ps1 -RemoveFiles
```

Unsloth and Tailscale themselves are never touched by these scripts.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Preflight: Unsloth not reachable | Studio closed or model not loaded | Start Unsloth Studio, load model, confirm API on 8888 |
| Preflight: Tailscale not connected | Signed out / service stopped | `tailscale up`, sign in |
| Serve step fails | Serve/HTTPS certs not enabled for tailnet, or port taken | Enable in Tailscale admin console; `tailscale serve status` to see conflicts; or pass another `-ServePort` |
| Funnel detected, scripts refuse | Something was Funnel-exposed | `tailscale funnel reset`, then re-run. Never Funnel this gateway |
| Gateway /health fails | Task not running, Python missing, port taken | `04-HealthCheck.ps1` log tail; `Start-ScheduledTask HaloJarvisGateway` |
| Ask returns 401 | Wrong gateway token on phone | Re-enter token; or rotate with `-ResetSecrets` |
| Ask returns 502/503 | Gateway up, Unsloth down or model unloaded | Start Studio / load model; check `UNSLOTH_BASE_URL` |
| Ask times out | Model busy (e.g. overnight coding run sharing the GPU) or still loading | Wait, shorten prompt, or pause the competing job |
| Phone cannot reach base URL | Phone Tailscale VPN off, wrong tailnet account, Acer asleep/off | VPN on, same account, wake Acer; test `/health` in phone browser |
| Works at home, fails away | Relay path slow or Acer sleep on lid close | Check power settings; Tailscale relays still work, just slower |
| DPAPI decrypt failure in log | Task running as a different user than install | Re-run install as the day-to-day user |

## Acceptance checklist

- [ ] `00-Preflight.ps1` clean (no FAIL lines)
- [ ] Install completed; task `HaloJarvisGateway` Running
- [ ] `tailscale serve status` shows HTTPS 8443 -> 127.0.0.1:8765, no Funnel
- [ ] `04-HealthCheck.ps1 -AskTest` passes, model answer received
- [ ] Phone browser loads `https://<acer>.<tailnet>.ts.net:8443/health`
- [ ] Phone bridge ask round-trip works with the gateway token
- [ ] Wrong token is rejected (401); LAN/public access to 8765 impossible
- [ ] Reboot/logon recovery verified (task auto-starts, health green)
