# Changelog

## Unreleased — 2026-12-23 (Acer epic-speed proof)
- Resident model crowned on real Acer numbers: Huihui Qwen3.5-2B abliterated
  Q4_K_M + BF16 mmproj, TTFT 66-84 ms, decode ~130 tok/s, gateway ask 413 ms,
  vision OCR gate 5/5 at 566-976 ms. Details in docs/unsloth-halo-tuning.md.
- Gateway wired to Unsloth API (loopback 8888, key required); DPAPI secrets
  format, venv Python, restart and clipboard lessons in docs/UNSLOTH.md.
- Gateway default max_tokens 220 -> 64 (epic-speed answer cap).
- MuseLink v0.7.3 installed on Acer, connected, Codex local agent verified
  (11 MCP tools); first dispatched task completed with honest blocked result.
- Platform build-out: platforms/ (linux, windows, macos, steam-deck, ios,
  android), GitHub Actions build matrix (gateway x3 OS, Android APK,
  iOS unsigned), scripts/build_local.py local bundles.
- MuseLink switched to Tailscale Serve tailnet-only (port 10000), high-risk
  PIN set, Jarvis connector verified through tailnet proxy. No public exposure.

## Unreleased — 2026-12-23
- MuseLink extraction (HgX order): upstream v0.7.3 vendored MIT in
  third_party/muselink; gateway engineering module (binary/chunked
  uploads, idempotent DAG tasks, push feed, indexed search, scoped
  hashed tokens, timed grants, approval tiers, fail-closed exec,
  audit/redaction, atomic writes); /console dashboard; phone binary
  photo upload; docs/UNSLOTH.md local-model orders. Gateway suite 33 green.

## Unreleased — 2026-12-22
- Jarvis/REA simulator scenarios: rea/bench/stack/drill/family/translate,
  `--scenario all`, `--list-scenarios`, `--wire-mode` for gateway skill modes.
  Mock proof 6/6; honest counts updated (sim-proven, device proof pending).

## v0.2.0 — 2026-12-22
- Streaming asks with TTFT, warmup, one-time pairing codes.
- iPhone Pro Max primary, iPad console, Apple Watch companion, Android backup.
- Stress/latency harness; mock baseline documented.
- Acer gateway deployed live; Tailscale Serve 8443 health proven.
- Public repository created; CI, Pages, templates added.

## v0.1.0 — 2026-12-22
- Gateway, protocol, simulator, Lua HUD, Flutter bridge, deploy scripts.
- Mock end-to-end ask and emulator HUD proof.
