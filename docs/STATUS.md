# Status — proof and gaps

Updated: 2026-12-22

## Working / proven locally

- Official Brilliant SDK cloned and inspected at commit `8825583`.
- Acer gateway implemented with zero Python dependencies.
- Gateway unit/HTTP tests: 8 passed incl. streaming/warmup.
- Mock end-to-end: simulator -> gateway -> mock model -> answer/display text.
- HTTP integration end-to-end: simulator -> gateway -> mock Unsloth OpenAI-compatible server -> answer/display text.
- Auth, image validation, vision-requires-image, display truncation, health endpoint tested.
- Jarvis/REA scenario pack in simulator (`rea/bench/stack/drill/family/translate`): 6/6 passed vs mock gateway 2026-12-22, streaming REA client TTFT 31 ms (mock). Prompt-pack proof only; real data/device proof pending.
- Halo Lua HUD proven in the official halo-emulator (2026-12-22, `simulator/hud_emulator_proof.py`): boots to the Jarvis ready page, click-subscribe + single click reports `0x0b 0x01` to the phone, text message redraws the answer page. Framebuffer proof in `simulator/proof/hud-ready.png` and `simulator/proof/hud-answer.png`.

## Built but unproven

- Flutter phone bridge: needs Flutter toolchain compile, device install, Halo pairing.
- Halo Lua HUD: emulator-proven (above); needs physical glasses proof.
- Acer PowerShell deployment: needs read-only preflight on the Acer first, then HgX-approved install.
- Tailscale Serve path: needs phone-to-Acer live test.
- Real Unsloth ask: needs Acer awake, model loaded, API key created by HgX, gateway deployed.
- Vision ask: needs a vision-capable loaded model.
- Voice: phone STT/TTS path first; Halo mic duplex/LC3 not yet proven.
- Jarvis/REA skills on device: scenario prompts proven in sim; HUD/phone wiring and real status feeds unproven.

## Not built / not claimed

- Physical Halo pairing: purchased 2026-12-22 and on its way (HgX confirmed ~16:25 ET); not yet in hand.
- iOS App Store/TestFlight distribution.
- Always-on recording or wake-word Jarvis on Halo.
- Tool execution from glasses. Model answers only; no shell, payments, seeds, or secrets.
- Public internet access. Deliberately excluded.

## Next proof sequence

1. Compile phone bridge; install on Android backup phone or iPhone via signing/TestFlight.
2. Acer read-only preflight; HgX creates Unsloth API key; deploy gateway; Tailscale Serve.
3. Phone text ask to real local model.
4. Pair Halo; HUD text + click paging.
5. Long-click photo vision ask.
6. Voice loop and latency measurement.

## Surfaces (HgX, 2026-12-22)

- iPhone Pro Max: primary bridge (Halo BLE + Tailscale + WatchConnectivity).
- iPad: universal console, not a second BLE gateway.
- Acer laptop: gateway + Unsloth local model.
- Apple Watch: glance/trigger companion through iPhone.
- Android: backup bridge only.

## Acer preflight (read-only, 2026-12-22)

- Acer online on tailnet; Tailscale running; MagicDNS present.
- Unsloth listening on 8888; loaded model `unsloth/Qwen4-35B-A3B-GGUF` UD-Q4_K_M, context 32768. Glimmer 1.5 present, not loaded.
- RTX 2060 at 96% during preflight (local model work in progress): Halo asks will contend for GPU until that work idles.
- Gateway port 8765 free; no Halo task/install yet; C: 312 GB free.
- PATH `python` is the Microsoft Store stub; real CPython 3.12/3.13 is bundled with Unsloth. Deploy scripts now detect it.
- Existing Tailscale Funnel exposes the 21 Sats service on 2121. Halo Serve uses its own tailnet-only port and must never Funnel 8765; scripts patched accordingly.
- Warning: Unsloth listens on LAN and tailnet addresses as well as loopback. Gateway design still keeps its key on the Acer; tightening Unsloth bind is a separate approved change.

## Live Acer deployment (2026-12-22)

- Gateway installed on Acer as scheduled task `HaloJarvisGateway`, running.
- Health proven locally and through Tailscale Serve HTTPS 8443 (tailnet only).
- Existing 21 Sats Funnel on 443/2121 untouched; Halo gateway is not Funnel-exposed.
- Pairing code issued to HgX for phone pairing (single-use per gateway restart).
- GitHub: https://github.com/basementjarvisunleashed-a11y/halo_jarvis (public)
- Remaining live proof: real Unsloth ask (GPU was busy with local model work; Unsloth API key not yet created), Flutter/iOS build, Halo arrival/pairing, Watch pairing.
