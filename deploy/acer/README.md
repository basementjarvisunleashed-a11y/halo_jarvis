# Halo Jarvis - Acer deployment scripts

Windows PowerShell 5.1 scripts that install and operate the Acer gateway:
the middle of the bridge `phone -> Tailscale -> Acer gateway -> Unsloth`.

Full procedure, phone settings, and troubleshooting:
`../../docs/acer-tailscale-runbook.md`. Security rationale:
`../../docs/security.md` and `../../docs/threat-model.md`.

## Rules these scripts obey

- Pure ASCII, PowerShell 5.1 compatible. No hard-coded secrets, IPs, or tokens.
- Read-only steps are separate from consequential steps, and say so.
- Consequential scripts support `-WhatIf` and announce every action.
- Gateway binds `127.0.0.1:8765` only. Tailscale Serve exposes it to the
  tailnet over HTTPS. **Tailscale Funnel is never used** - scripts refuse
  to proceed if Funnel is detected.
- Secrets (Unsloth API key, gateway token) come from environment variables
  or secure prompts and are stored DPAPI-encrypted for the installing user.

## Order of operations

Run from an elevated PowerShell in this folder. Replace the source path with
wherever the gateway code (`services/acer-gateway`) was copied on the Acer.

```powershell
# 0. Read-only checks (python, tailscale, unsloth, ports). Changes nothing.
powershell -NoProfile -ExecutionPolicy Bypass -File .\00-Preflight.ps1 -SourcePath C:\path\to\acer-gateway

# 1. Install gateway + config + DPAPI secrets + scheduled task, start it.
powershell -NoProfile -ExecutionPolicy Bypass -File .\01-Install-Gateway.ps1 -SourcePath C:\path\to\acer-gateway -StartNow

# 2. Expose to the tailnet only (HTTPS 8443 -> 127.0.0.1:8765).
powershell -NoProfile -ExecutionPolicy Bypass -File .\02-Configure-TailscaleServe.ps1

# 3. Optional defense-in-depth firewall rule (tailnet range only).
powershell -NoProfile -ExecutionPolicy Bypass -File .\03-Configure-Firewall.ps1

# 4. Verify everything, including one real ask through the local model.
powershell -NoProfile -ExecutionPolicy Bypass -File .\04-HealthCheck.ps1 -AskTest
```

## Day-to-day

| Task | Command |
|---|---|
| Health check | `.\04-HealthCheck.ps1` (add `-AskTest` for a model round-trip) |
| Update gateway | `.\05-Update-Gateway.ps1 -SourcePath C:\path\to\acer-gateway` (auto-backup, auto-rollback on failure) |
| List backups | `.\06-Rollback.ps1 -List` |
| Roll back | `.\06-Rollback.ps1` (newest backup) or `-BackupPath <path>` |
| Rotate secrets | `.\01-Install-Gateway.ps1 -SourcePath <path> -ResetSecrets -StartNow` |
| Uninstall (keep files) | `.\07-Uninstall.ps1` |
| Uninstall (delete all) | `.\07-Uninstall.ps1 -RemoveFiles` |
| Remove Serve only | `.\02-Configure-TailscaleServe.ps1 -Remove` |
| Remove firewall rule | `.\03-Configure-Firewall.ps1 -Remove` |

## Files

| File | Purpose |
|---|---|
| `00-Preflight.ps1` | Read-only environment checks |
| `01-Install-Gateway.ps1` | Install/copy, config, DPAPI secrets, ACLs, scheduled task |
| `02-Configure-TailscaleServe.ps1` | Tailnet-only HTTPS exposure; refuses Funnel |
| `03-Configure-Firewall.ps1` | Optional tailnet-scoped inbound rule |
| `04-HealthCheck.ps1` | Read-only verification + optional ask round-trip |
| `05-Update-Gateway.ps1` | Backup, update, health-gate, auto-rollback |
| `06-Rollback.ps1` | Restore a backup |
| `07-Uninstall.ps1` | Remove task/Serve/rule; optionally delete files |
| `Run-Gateway.ps1` | Wrapper the scheduled task runs (copied to install root) |
| `lib/HaloCommon.psm1` | Shared helpers (copied to `<InstallRoot>\lib`) |

## Install layout on the Acer

```text
C:\ProgramData\HaloJarvis\
  gateway\                 copied gateway source (entry point auto-detected)
  config\config.json       non-secret settings
  config\secrets.dpapi.json  DPAPI-encrypted secrets (installing user only)
  logs\gateway-YYYYMMDD.log  wrapper + gateway output, 14-day retention
  backups\<timestamp>\     pre-update snapshots (gateway + config + wrapper)
  Run-Gateway.ps1          task entry point
  lib\HaloCommon.psm1
```

Environment contract passed to the gateway process by the wrapper:
`HALO_GATEWAY_HOST`, `HALO_GATEWAY_PORT`, `HALO_BRIDGE_TOKEN`,
`UNSLOTH_BASE_URL`, `UNSLOTH_API_KEY`, optional `UNSLOTH_MODEL`.
