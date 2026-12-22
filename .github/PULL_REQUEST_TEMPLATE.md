## What changed

<!-- One scoped change. Link the issue if there is one. -->

## Surface

- [ ] Halo Lua HUD
- [ ] iPhone bridge (primary)
- [ ] iPad console
- [ ] Apple Watch companion
- [ ] Acer gateway / deployment
- [ ] Android bridge (backup)
- [ ] Simulator / stress harness
- [ ] Docs / GitHub meta

## Proof

<!-- Commands run and their results. Separate proven from built-but-unproven.
     A green test suite is not proof the glasses loop works in hand. -->

- [ ] Gateway tests: `python -m unittest discover -s tests -v` (in `services/acer-gateway`)
- [ ] Dev check: `python scripts/dev_check.py`
- [ ] Device/emulator proof attached or explicitly marked unproven

## Honest-count check

- [ ] `docs/STATUS.md` updated if live/roadmap status changed
- [ ] No feature claimed live without the proof named above
- [ ] Latency figures labelled mock vs real, TTFT separated from total

## Security check

- [ ] No secrets, tokens, pairing codes, tailnet hostnames, or private IPs
- [ ] Gateway still loopback + tailnet-only Serve; no Funnel, no public port
- [ ] Halo remains an untrusted peripheral: no seeds, passwords, shell, or spending authority
- [ ] No vendor code executed, copied in, or depended on at runtime
