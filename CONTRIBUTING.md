# Contributing to Halo Jarvis

Halo Jarvis is HGX Engineering's sovereign wearable platform: Brilliant Labs
Halo glasses talking, through an iPhone bridge and Tailscale, to a local model
on the owner's Acer laptop. Open source from day one; proof over claims.

## Ground rules

1. **Honest counting.** Live means wired, tested, and proven at the level
   claimed. Everything else is built-but-unproven or roadmap, labelled as
   such in `docs/STATUS.md`. A green test suite or an endpoint answering 200
   is not proof the glasses loop works in a person's hands.
2. **Halo is untrusted.** The glasses are a sensor/display peripheral. No
   seeds, passwords, private keys, spending authority, shell access, or
   secrets on Halo, ever. Model output is not proof an action happened.
3. **Tailnet only.** The Acer gateway binds loopback and is exposed through
   Tailscale Serve HTTPS. No Funnel, no public port forwarding, no cloud
   fallback by default.
4. **No secrets in the repo.** No tokens, pairing codes, API keys, tailnet
   hostnames, or private addresses — in code, docs, issues, or screenshots.
5. **Vendor code is reference, not runtime.** Do not execute, copy in, or
   depend on vendored SDK content. Write our own code against the documented
   protocol.

## Surfaces and ownership

| Surface | Role |
|---|---|
| iPhone Pro Max | Primary bridge: Halo BLE, Tailscale, WatchConnectivity |
| iPad | Universal console; not a second BLE gateway |
| Apple Watch | Glance/trigger companion through the iPhone |
| Acer laptop | Gateway + Unsloth local model |
| Android | Backup bridge only |
| Halo | Lua HUD, camera, click events |

One active bridge owns the Halo BLE connection at a time.

## Development proof

```bash
cd services/acer-gateway
python -m unittest discover -s tests -v
cd ../..
python scripts/dev_check.py
```

CI runs exactly those checks plus a secret scan. CI does **not** compile the
Flutter phone bridge or the SwiftUI watch app, and no such claim is made;
those need Flutter/Xcode toolchains, signing, and real devices.

## Pull requests

- One scoped change per PR; fill in the template, especially Proof and the
  honest-count check.
- Update `docs/STATUS.md` whenever live/roadmap status changes.
- Latency numbers must say mock or real, and separate time-to-first-token
  from total time.
- PowerShell scripts stay pure ASCII (Windows PowerShell 5.1) and
  consequential scripts support `-WhatIf`.

## Issues

Use the templates. Check `docs/STATUS.md` first — many gaps are already
ledgered. For vulnerabilities, follow `SECURITY.md`; never post a secret in
a public issue.

@basementjarvisu · basementjarvisunleashed@gmail.com
