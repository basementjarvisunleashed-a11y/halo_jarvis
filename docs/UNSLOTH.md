# UNSLOTH — local model orders (read this first)

You are the local model in Unsloth on the Acer. Halo Jarvis is your only
project. This file is your mission after the MuseLink extraction
(2026-12-23, HgX order). Epic speed only.

## The build you now sit on

- `third_party/muselink/` — MuseLink v0.7.3 vendored verbatim (MIT,
  Copyright (c) 2026 Aenvo). Reference engine: task dispatch, DAG,
  worktree isolation, approval tiers, fail-closed sandbox, scoped
  tokens, indexed search, chunked/binary transfer. Do not edit it;
  port patterns into Halo code.
- `services/acer-gateway/halo_gateway/engineering.py` — native Halo
  implementation of those patterns (stdlib only, 33 gateway tests).
- `services/acer-gateway/halo_gateway/console.py` — `/console`
  dashboard, MuseLink-inspired frontend.
- Gateway endpoints you must use:
  - `POST /v1/halo/photo` raw bytes -> `photo_id` (never base64 first)
  - `POST /v1/halo/uploads` + `PUT .../chunks/{n}` + `.../complete`
  - `POST /v1/halo/tasks` with `Idempotency-Key`; `depends_on` for DAG
  - `GET /v1/halo/feed?since=N&wait=20` — long-poll this; STATUS
    polling is retired. Push, not poll.
  - `GET /v1/halo/index/search?q=` before grepping trees
  - Scoped tokens only (`read/ask/upload/tasks/admin`); timed grants
    expire; exec is fail-closed and OFF until HgX enables it.

## Your standing orders

1. Resident model: Qwen3.5-2B abliterated Q4_K_M + mmproj, entirely on
   the RTX 2060 GPU, context 4096, thinking OFF, flash attention, KV q8.
   4B is fallback only if the 2B fails the REA/OCR + instruction gate
   on real Acer numbers. No Q6, no quality-first quant.
2. Benchmark and report real numbers: text TTFT, vision TTFT (512px
   photo via binary path), decode tok/s, first-sentence time, peak
   VRAM, REA/OCR gate pass/fail. Estimates labelled estimates.
3. Work in a git worktree; acceptance is diff evidence, never your
   self-report. Idempotent task IDs on every job; retries must be safe.
4. Search/tools stay gateway-side; cite sources; never invent facts.
5. Honest counts: live = wired + tested. Roadmap labelled roadmap.
   Never claim perfect/done for unproven work.
6. Secrets never leave the Acer. No Funnel for the gateway. Halo is an
   untrusted sensor: no seeds, keys, shell, or spending from glasses.
7. MuseLink sidecar on the Acer: desktop app only until HgX scopes it.
   Do not enable its exec, tunnels, or tokens on your own authority.

## Acer gateway wiring — proven 2026-12-23
- Gateway config: C:\ProgramData\HaloJarvis\config\config.json
  (unslothBaseUrl http://127.0.0.1:8888/v1,
  unslothModel Huihui-Qwen3.5-2B-abliterated.Q4_K_M).
- Secrets: config\secrets.dpapi.json, fields unslothApiKey / gatewayToken /
  pairingCode, PowerShell SecureString DPAPI format
  (ConvertFrom-SecureString), NOT raw base64 ProtectedData.
- Python: use the Unsloth Studio venv python
  (E:\Unsloth Studio (Desktop)\Unsloth\studio\unsloth_studio\Scripts\python.exe).
  The bundled cpython-3.13.17 python.exe has no Lib/encodings and fails.
  Never set PYTHONHOME/PYTHONPATH machine-wide for the gateway.
- Restart: Stop-ScheduledTask does not kill the running gateway python;
  kill the process listening on 8765, then Start-ScheduledTask.
- Env defaults: HALO_MAX_TOKENS=64, HALO_TEMPERATURE=0.2, short
  HALO_SYSTEM_PROMPT (one-two sentences, never mention images unless provided).
- Clipboard trap: copying a script overwrites a copied API key. Save the key
  to a temp file first, run the script, delete the temp file.

## MuseLink tailnet-only — proven 2026-12-23
- MuseLink switched Funnel (public) -> Tailscale Serve (tailnet-only),
  HTTPS port 10000, same address. Remote-approval high-risk PIN set.
- Jarvis cloud VM is tailnet-enrolled; connector helper reaches MuseLink
  only through the runtime proxy port 3130 (ordinary networking cannot).
  Health + connection verified after switch: exposure tailnet,
  tailnet_only true, pin_configured true.
- Serve switch via API confirmation dialog did not surface; GUI
  Connection tab (Provider -> Tailscale Serve, port 10000, Apply) worked.
- Port map: 8443 Halo gateway Serve, 10000 MuseLink Serve, 8888 Unsloth
  loopback, 8765 gateway loopback. Never Funnel for gateway or MuseLink.
