# Developers — Brilliant Labs Halo + Halo Jarvis

Official: https://brilliant.xyz/pages/developers
Docs: https://docs.brilliant.xyz · GitHub: https://github.com/brilliantlabsAR

## What Brilliant gives you
- Open-source Halo glasses: 640x480 micro-OLED, VGA optical sensor, dual MEMS mics, bone conduction, Alif Balletto B1 (Cortex-M55 + Ethos-U55 NPU), 300mAh, BLE 5.3, ~40g.
- Zephyr OS + on-device Lua VM. Open firmware (halo-firmware), owner-flashable OTA.
- Open SDKs (BSD-3/MIT), AR Studio IDE, reference host app (noa-app, Flutter).
- No gatekeeper: distribute your own host app. No store approval to run your code.
- Noa companion: Ask / Make / Play, Narrative memory, voice-built mini-apps.

## What Halo Jarvis adds
- Sovereign local brain: abliterated Qwen3.5-2B on your GPU, always-on, no cloud, no subscription rationing.
- Epic speed: TTFT ~74ms median direct, gateway median ~164-179ms, 1h stress 4339/0, overnight 8h running.
- Tailnet-only gateway (Serve 8443), scoped tokens, fail-closed exec, PIN.
- Unlimited persistent memory cards (veil-gated), Hindi/Gujarati i18n, accessibility.
- 13 platforms, Apple Watch glance/trigger, iPhone bridge, iPad console.
- 100% transparency: benchmarks with method, honest live-vs-roadmap, MIT.

## Build yours
1. Clone this repo. 2. Load a small vision model in Unsloth (epic profile in docs/unsloth-halo-tuning.md).
3. Run gateway (platforms/). 4. Pair Halo via phone bridge. 5. Ask.

If it is not proven, it is labelled roadmap. If it is proven, the proof is linked.
