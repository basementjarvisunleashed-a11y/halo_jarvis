# Security - Halo Jarvis bridge (Acer side)

Scope: the Acer gateway deployment (`deploy/acer`), its Tailscale exposure,
and the secrets it holds. Companion docs: `acer-tailscale-runbook.md`
(procedure), `threat-model.md` (adversaries and residual risk).

## Principles

1. **Tailnet-only, always.** The gateway binds `127.0.0.1`. Tailscale Serve
   exposes it over HTTPS to tailnet devices only. Tailscale Funnel (public
   internet) is forbidden; deployment scripts detect and refuse it.
2. **Two locks, two keys.** The phone authenticates to the gateway with a
   gateway token. The gateway authenticates to Unsloth with the Unsloth API
   key. Neither key substitutes for the other, and the Unsloth key never
   leaves the Acer.
3. **Least privilege.** The gateway runs as the day-to-day Windows user via
   a scheduled task at limited run level - not as SYSTEM, not as admin.
   Install-time elevation is only for ProgramData, ACLs, and the firewall.
4. **No secrets in files, git, chat, or logs.** Secrets enter via hidden
   prompts or shell environment, rest DPAPI-encrypted, and exist in plain
   text only inside the gateway process environment.
5. **The model gets no hands.** The gateway's job is ask/answer. It must not
   expose shell, file, wallet, node, or admin operations to the phone or to
   model output. Seeds, passwords, and funding authority never enter this
   system at all.

## Network exposure

| Surface | Bind / route | Who can reach it |
|---|---|---|
| Gateway HTTP | `127.0.0.1:8765` | Processes on the Acer only |
| Tailscale Serve | `https://<acer>.<tailnet>.ts.net:8443` -> gateway | Devices signed in to the tailnet, with the gateway token for ask/status |
| Unsloth API | `127.0.0.1:8888` | Processes on the Acer only; Bearer key required |
| Firewall rule (optional) | Inbound TCP 8765 from `100.64.0.0/10` | Defense in depth only; opens nothing while the bind is localhost, and refuses LAN/public sources if the bind ever changes |

Rules:

- Never enable Funnel for any port on this machine while the gateway runs.
  `tailscale serve status` is the check; health checks fail if Funnel
  appears.
- Never change the gateway bind to `0.0.0.0` or a LAN address. If a future
  design truly needs direct tailnet bind, bind the `100.x` address only,
  keep the tailnet-scoped firewall rule, and update this document first.
- Never port-forward the gateway or Unsloth on the router. Tailscale is the
  only remote path.
- Tailnet membership is part of the security boundary: keep the tailnet
  limited to HgX's devices, enable device approval and key expiry in the
  admin console, and remove lost devices immediately. A stolen phone with
  an active tailnet session plus the gateway token is the realistic worst
  case - see the threat model.
- TLS is terminated by Serve with a real certificate for the MagicDNS name.
  The phone app must validate certificates normally; never ship a
  trust-all-certificates mode to work around a MagicDNS problem.

## Authentication and secrets

- **Gateway token:** long random string chosen at install, presented by the
  phone as `Authorization: Bearer <token>`. The gateway should compare in
  constant time, reject missing/wrong tokens with 401, and rate-limit or
  at least log repeated failures. `/health` may stay unauthenticated (it
  reveals liveness only); `/v1/halo/status` and `/v1/halo/ask` require the
  token.
- **Unsloth API key:** issued in Unsloth Studio (Settings > API), stored
  only in the DPAPI secrets file, injected into the gateway environment by
  the wrapper.
- **At rest:** `config\secrets.dpapi.json` holds DPAPI-encrypted values
  (current-user scope). The install tree ACL grants only the installing
  user and SYSTEM. Backups deliberately exclude secrets.
- **Rotation:** re-run `01-Install-Gateway.ps1 -ResetSecrets -StartNow`.
  Update the phone token afterwards if it changed. For the Unsloth key,
  issue a new key in Studio, rotate, then revoke the old key in Studio.
  Rotate immediately if a phone is lost, a token appears in a screenshot or
  log, or tailnet membership changes unexpectedly.
- **Never** paste either secret into chat, commit it, or store it in a
  plain-text `.env` on disk. The installing shell's environment variables
  are acceptable only for the duration of the install command.

## Host hardening checklist

- [ ] Acer account has a strong password/PIN; Windows Hello where available
- [ ] BitLocker on the system drive (protects DPAPI material at rest)
- [ ] Windows Defender real-time protection on; no full-scan scheduling
      surprises during bridge use (standing household rule)
- [ ] Tailscale: device approval on, key expiry on, only known devices
- [ ] Unsloth bound to localhost; API key set; tools/web access in Studio
      reviewed before the model is reachable through the gateway
- [ ] Gateway task runs as the day-to-day user, limited run level
- [ ] Install tree ACL: installing user + SYSTEM only (install script sets)
- [ ] Logs reviewed occasionally for auth failures and Funnel warnings

## Logging and privacy

- Wrapper/gateway logs live in `C:\ProgramData\HaloJarvis\logs\`, 14-day
  retention. They may contain timestamps, status, and errors.
- The gateway must **not** log: gateway tokens, Unsloth keys, full prompts,
  camera images, or transcripts by default. If debug logging of prompts is
  ever enabled, it is temporary, local-only, and turned off after.
- Voice/camera content transits phone -> tailnet (WireGuard-encrypted) ->
  Acer -> local model. No cloud AI is involved in this path. That privacy
  property is the point of the design; do not add cloud fallbacks silently.
- The stock Noa app is a separate system with its own data practices. Using
  the Jarvis bridge path does not make Noa private, and vice versa.

## Update integrity

- Updates come from a source copy HgX controls, applied by
  `05-Update-Gateway.ps1` with backup + health gate + auto-rollback.
- Before updating, eyeball the source diff. The gateway is small; keep it
  that way. New dependencies, new endpoints, or any tool/shell capability
  require a security review against this document first.
- Scripts in `deploy/acer` are pure ASCII and contain no secrets, real IPs,
  or tokens; keep them that way so they can be shared and audited freely.

## Incident response (short form)

1. Phone lost or token suspected leaked: rotate the gateway token
   (`-ResetSecrets`), remove the phone from the tailnet admin console.
2. Funnel found enabled: `tailscale funnel reset`, rotate both secrets,
   review gateway logs for unfamiliar asks.
3. Acer compromised: treat both secrets as burned; revoke the Unsloth key
   in Studio, rotate the gateway token after rebuild, remove/re-add the
   Acer in the tailnet.
4. Model misbehaving (injected instructions via voice/camera): the gateway
   grants the model no tools, so impact is a wrong answer, not an action.
   Note the prompt path and tighten system instructions in the gateway.
