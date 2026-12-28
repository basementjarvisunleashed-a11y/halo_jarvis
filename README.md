<div align="center">

# 🔵 Halo Jarvis

### J.A.R.V.I.S. on Brilliant Labs Halo — sovereign, local, epic speed — Brilliant Labs Halo glasses + abliterated Qwen3.5 local AI

[![TTFT](https://img.shields.io/badge/TTFT-74ms-6ee7ff)](docs/BENCHMARKS.md)
[![Decode](https://img.shields.io/badge/decode-130_tok%2Fs-6ee7ff)](docs/BENCHMARKS.md)
[![OCR](https://img.shields.io/badge/OCR_gate-5%2F5-green)](docs/BENCHMARKS.md)
[![Stress](https://img.shields.io/badge/overnight_8h-37130_asks_0_fails-green)](docs/BENCHMARKS.md)
[![Tailnet](https://img.shields.io/badge/tailnet-only-blue)](docs/UNSLOTH.md)
[![MAIN FOCUS](https://img.shields.io/badge/MAIN_FOCUS-13_platforms_1_app_simultaneous-purple)](docs/ALL-PLATFORMS-APP.md)
[![Pinnacle 24h](https://img.shields.io/badge/pinnacle_24h-101593_asks_0_fails_66.8%25_accuracy-green)](docs/STRESS-LOG.md)
[![Energy](https://img.shields.io/badge/token%2Fenergy-6186_tokens%2FWh_-_82_asks%2FWh-yellow)](docs/ENERGY.md)
[![Voice latency](https://img.shields.io/badge/voice_latency-810ms_p50_budget-blue)](docs/LATENCY-MS.md)
[![Voice stress](https://img.shields.io/badge/trained_LoRA_voice_1h-967_asks_0_fails_75.5%25-green)](docs/STRESS-LOG.md)
[![Trained pinnacle](https://img.shields.io/badge/trained_LoRA_pinnacle_1h-3509_asks_0_fails_84.4%25-green)](docs/STRESS-LOG.md)
[![Feature stress](https://img.shields.io/badge/feature_stress_15m-939_asks_0_fails_74.7%25-green)](docs/STRESS-LOG.md)
[![Night-2 grade](https://img.shields.io/badge/night2_checkpoint150-925_asks_0_fails_75.9%25_regression-orange)](docs/STRESS-LOG.md)
[![Failure-mining](https://img.shields.io/badge/failure_mining_1h-3706_asks_0_fails_76.7%25-orange)](docs/STRESS-LOG.md)
[![License](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

**[Website](https://basementjarvisunleashed-a11y.github.io/halo_jarvis/) ·
[Benchmarks](docs/BENCHMARKS.md) · [Epic features](docs/EPIC-FEATURES.md) ·
[Landscape](docs/HALO-LANDSCAPE.md) · [Discussions](https://github.com/basementjarvisunleashed-a11y/halo_jarvis/discussions) ·
[Releases](https://github.com/basementjarvisunleashed-a11y/halo_jarvis/releases) · [100% Transparency](TRANSPARENCY.md) · [Epic Unique](docs/EPIC-UNIQUE.md) · [Token/Energy](docs/ENERGY.md) · [100 Tools](docs/100-TOOLS.md) · [iOS/iPad/Watch](docs/IOS-APP.md) · [Hey Jarvis](docs/WAKE-WORD.md) · [Voice latency ms](docs/LATENCY-MS.md) · [1-hour voice stress](docs/VOICE-STRESS.md) · [Feature stress — all 20](docs/FEATURE-STRESS.md) · [Roadmap](docs/ROADMAP.md) · [Training Month](docs/TRAINING-MONTH.md) · [⭐ All-Platforms App — MAIN FOCUS](docs/ALL-PLATFORMS-APP.md) · [Halo Functionality Audit](docs/HALO-FUNCTIONALITY-AUDIT.md)**

| 74 ms TTFT | **101,593 / 0 pinnacle 24 h · 66.8%** | 37,130 / 0 overnight 8 h | 959 / 0 · 64% pinnacle 15 min |
|---|---|---|---|
| first token, abliterated Qwen3.5-2B | median 197 ms · p95 745 ms | median 163 ms · p95 503 ms | scored accuracy, median 198 ms |

| ≈ 810 ms voice p50 | ≤ 300 ms wake trigger | ≤ 150 ms click-stop | **967 / 0 trained voice 1 h · 75.5%** |
|---|---|---|---|
| end of speech → Jarvis speaks (budget) | "Hey Jarvis" → trigger | tap → silence | **proxy 716/873 ms · stop 47/49 ms** |

</div>

## ⭐ MAIN FOCUS: One app. Every platform. Updated all at once.

**13 platforms, an app for each, same version, simultaneous updates — this is the main focus of Halo Jarvis.**

Windows · Linux · macOS · iOS · iPad · Apple Watch · Android · Linux ARM64 · Raspberry Pi · Steam Deck · ChromeOS · Wear OS · tvOS · visionOS · FreeBSD

**The rule: update one platform = update ALL platforms in the same commit.** Parity-gated by `scripts/check_platform_parity.py` — verified **PARITY OK, 13 platforms, v0.4.0**. Same 100 Tools, same "Hey Jarvis", same memory, same latency + token/energy glance everywhere; the brain stays the resident abliterated Qwen3.5-2B on your GPU over Tailscale. Full matrix: **[docs/ALL-PLATFORMS-APP.md](docs/ALL-PLATFORMS-APP.md)** · 100% open source, full transparency, failures published.

Honest proof: Windows gateway is Acer-proven; Flutter/Swift compiles on the other platforms are pending Xcode/CI/device and labelled per platform — none claimed live before proof.

```text
Halo glasses (Lua HUD)
  | Bluetooth LE
iPhone bridge + Watch
iPad console / Android
  | Tailscale Serve only
Acer gateway (loopback)
  | loopback API
Unsloth abliterated model
```

## MuseLink extraction (2026-12-23)

Our build on top of MuseLink's build (MIT, Copyright (c) 2026 Aenvo):
upstream vendored verbatim in `third_party/muselink/`, its engineering
implemented natively in the gateway (binary/chunked photo transfer,
idempotent DAG tasks + push feed, indexed search, scoped hashed tokens,
timed grants, approval tiers, fail-closed exec, audit/redaction), and a
MuseLink-inspired `/console` dashboard. Local model orders:
`docs/UNSLOTH.md`. Full map: `docs/engineering-extraction.md`.


## Token / Energy — a key pillar

Token/energy is one of the key pillars of variables we measure for life:
speed without energy is half a measurement. Every benchmark, stress test,
and training run records tok/s, tokens/Wh, ms/token, GPU watts,
temperature, VRAM, and energy per 1,000 asks. Full method:
**[docs/ENERGY.md](docs/ENERGY.md)**.

Pinnacle 24-hour FINAL (2026-12-25 ~21:50 ET): **101,593 asks / 0 fails,
66.8% accuracy, median 197 ms, p95 745 ms**, GPU 55 °C / 45 W final
(86.5 °C peak), VRAM 3.3/6.0 GiB, 1,262.6 Wh monitor-cumulative —
**≈ 12.4 Wh per 1,000 asks · ≈ 80.5 asks/Wh** (checkpoint instantaneous:
≈6,186 tokens/Wh). Plain English: about 80 questions per watt-hour.
GPU-only, monitor-reported scope, limits named in the doc.

## Training month — train the model for the next month, nightly

HgX order 2026-12-25: after the 1-hour voice stress, train all night,
then **nightly LoRA for one month** on the resident abliterated
Qwen3.5-2B — no downloads, no other model, adapters on D drive,
resident GGUF untouched, no swap without gates + his word. Full
programme: **[docs/TRAINING-MONTH.md](docs/TRAINING-MONTH.md)** ·
kit/settings: [docs/TRAINING.md](docs/TRAINING.md).

Week 1 weak-spot repair (translation 4.2%, bench-unit 11.5%, document
37.7%, family-time 43.8% vs 64% overall baseline) → week 2 voice/HUD
manners → week 3 memory/tools/modes → week 4 hardening + graduation.
Weekly eval, same harness: pinnacle 15-min proof + speed re-score +
energy re-score, published pass or fail. **Gates:** 0 fails, accuracy
≥75%, median ≤250 ms, p95 ≤800 ms, TTFT ≤100 ms, decode ≥110 tok/s,
≥5,500 tokens/Wh, ≥70 asks/Wh, ≤15 Wh per 1,000 asks, OCR 5/5 —
accuracy bought with speed or energy is a fail. Nightly log with GPU
°C / W / VRAM / Wh; failures published, resident model stays until
graduation gates + 24 h pinnacle + HgX's explicit word.

## Voice latency — worked out to the millisecond

Talk → answer → stop, stage by stage, every number labelled
MEASURED, CODE, or BUDGET: **[docs/LATENCY-MS.md](docs/LATENCY-MS.md)**.

End of your speech → Jarvis starts speaking: **≈ 810 ms p50 budget,
≈ 1,630 ms p95** (direct tailnet). The measured anchors inside it:
TTFT 74 ms median direct / 101 ms monitor-observed, decode
122–134 tok/s (7.5–8.2 ms/token), gateway shaping < 5 ms. The
biggest tail costs are speech endpointing (300–500 ms) and TTS
first audio (150–300 ms) — both BUDGET until device proof.
Stopping: click/tap → silence ≤ 150 ms budget; spoken "stop"
≤ 600 ms. Speaking duration dominates the rest: a 10-word answer
takes ≈ 3.6 s to say, which is why answers are trained short.

## Hey Jarvis voice stress — 1 hour FINAL, millisecond by millisecond, all 20 features

**FINAL (2026-12-25 21:52:23 → ~22:52 ET): 770 asks / 0 fails,
68.8% accuracy, 0 false wakes.** Wake-match p50/p95 0/0 ms ·
TTFT 394/500 ms · first clause 465/576 ms · TTS-start 0/0 ms ·
barge-in stop 46/49 ms · **proxy-total (endpoint+clause+TTS-start)
736/905 ms** · GPU 43.9 °C / 34.87 W / 3,373 MiB · seed 1798235542 ·
log `D:\halo-voice-stress.csv`. Triple-verified: per-feature asks
sum to exactly 770; correct 530/770 = 68.83% → 68.8%; checkpoint
720 asks at 22:49 + 50 = DONE 770. Full per-feature table in
[docs/STRESS-LOG.md](docs/STRESS-LOG.md). Honest gates: 0 fails ✅,
0 false wakes ✅, stop p95 49 ≤ 250 ms ✅ — TTFT p95 500 > 250 ms ❌,
proxy p95 905 > 900 ms ❌ (marginal), accuracy 68.8% < 90% ❌.
Weak features named: phone-mode 0/39, wake-vad-stt-tts 0/39,
translation 0/38, firmware-ota 1/39, ar-studio-sdk 4/38; perfect:
ask-memory, make-miniapp, play-narrative, ble-lua-card, mic-lc3-aec,
camera-vision, notifications-ancs, teleprompter, notes-transcription,
pixel-avatar. Acer proxy (SAPI TTS); phone/Halo mic/BLE/STT/TTS still
BUDGET until hardware proof. Next: feature stress proof → speed test
→ train all night / training month.

Design as run: **[docs/VOICE-STRESS.md](docs/VOICE-STRESS.md)** ·
script: [`scripts/stress-voice-1h.ps1`](scripts/stress-voice-1h.ps1).
**Every one of the 20 audited Halo features is stress-tested in it**
— Ask/memory, Make, Narrative, phone mode, BLE Lua cards, LC3/AEC,
camera vision, OTA, wake/VAD/STT/TTS, map/compass, ANCS
notifications, teleprompter, translation, notes, pixel avatar,
tuner/photo mini-apps, 15 fps video/Pebble, battery/sensors, AR
Studio/SDKs, subscription-rejected (credit: Brilliant Labs,
TheStage AI, Halo community) — round-robin, equal coverage, honest
probe class per feature (LIVE-ASK / CODE-SIM / BUDGET-SIM /
ROADMAP-SIM / DOCUMENTED-CHECK / REJECTED-CHECK), per-feature
accuracy at DONE. Dedicated harness with real vision image, memory
write+recall and status probes:
**[docs/FEATURE-STRESS.md](docs/FEATURE-STRESS.md)** ·
[`scripts/stress-features.ps1`](scripts/stress-features.ps1).
Sequence: 24 h pinnacle → 1 h voice+features → feature stress
proof → **speed test after** (TTFT / tok/s / tokens-per-Wh re-score).
Slow ramp — warm → rev → full — shredding every millisecond of
"Hey Jarvis" → response → stop: wake-match, endpoint silence
(400 → 300 → 250 ms), gateway TTFT, first speakable clause,
TTS start, speaking duration, barge-in stop-to-silent, false wakes,
correctness — p50/p95 per stage, GPU temperature °C / power W /
VRAM at every summary (token/energy pillar rule).

Gates: 0 fails, 0 false wakes, TTFT p95 ≤ 250 ms, proxy-total
(end-of-speech → first word) p95 ≤ 900 ms, stop p95 ≤ 250 ms,
accuracy ≥ 90%. Honest limit: Acer-side stages measured, Windows
SAPI is a labelled TTS proxy; iPhone/Halo mic, BLE, and Apple
STT/TTS stay BUDGET in [docs/LATENCY-MS.md](docs/LATENCY-MS.md)
until hardware proof. 15-minute proof first, then the full hour;
the DONE line gets published whatever it says.

## Trained model — pinnacle 1-hour FINAL: 3,509/0, 84.4%

**FINAL (2026-12-26 18:30:10 ET, 1 h): 3,509 asks / 0 fails /
0 skipped, 84.4% accuracy, median 262 ms, p95 910 ms, max 4,961 ms,
3,449 unique, GPU peak 86.6 °C**, seed 1798309810. Triple-verified:
denominators sum to 3,509; correct 2,961/3,509 = 84.4%; checkpoints
3,360 + 149 = 3,509. Vs 24 h baseline 66.8% / 197 / 745 ms:
**+17.6 points**; bench-unit 12.3% → 94.7%, math 70.4% → 98.4%,
family-time 45.8% → 75.8%, translation 0/24 → 70.8%. Vs the
15-min trained proof (880/0, 83.6%, 260/828 ms): accuracy held and
rose slightly over 4× the asks. Honest: **document still weak at
30.7% (96/313) — tonight's training target**; median ≤250 ms ❌,
p95 ≤800 ms ❌ — GPU heated 58–61 °C → 86.6 °C late in the run and
p95 climbed 815 → 910 ms (thermal throttling; median held ~262 ms).
Loaded LoRA proof only — no resident swap claimed. Full table:
[docs/STRESS-LOG.md](docs/STRESS-LOG.md).

## Stress tests — all of them, failures included

Every stress run, chronological, 100% transparent. Full log:
**[docs/STRESS-LOG.md](docs/STRESS-LOG.md)** · method + hourly lines:
[docs/BENCHMARKS.md](docs/BENCHMARKS.md) ·
[docs/STRESS-TRANSPARENCY.md](docs/STRESS-TRANSPARENCY.md) ·
[docs/PINNACLE-STRESS.md](docs/PINNACLE-STRESS.md).

| Test | When (ET) | Asks / fails | Median | p95 | Accuracy |
|---|---|---:|---:|---:|---|
| Epic 1-hour stress | 2026-12-23 14:49–15:49 | **4,339 / 0** | 433 ms | 512 ms | endurance |
| Overnight 8-hour stress | 2026-12-23 17:29 → 12-24 01:29 | **37,130 / 0** | 163 ms | 503 ms | endurance |
| Pinnacle v2 15-min proof (scored) | 2026-12-24 20:11–20:26 | **959 / 0** | 198 ms | 715 ms | **64%** |
| Pinnacle v1 attempts 1–3 | 2026-12-24 ~20:04–20:08 | script bugs | — | — | **FAILED, published** |
| **Pinnacle v2 ultimate 24-hour FINAL** | 2026-12-24 21:50 → 12-25 ~21:50 | **101,593 / 0** | **197 ms** | **745 ms** | **66.8%** |
| **Hey Jarvis voice stress 1-hour FINAL (all 20 features)** | 2026-12-25 21:52–~22:52 | **770 / 0** | **proxy 736 ms** | **proxy 905 ms** | **68.8%** |
| **Trained-model (loaded LoRA) pinnacle 15-min FINAL** | 2026-12-26 18:13 | **880 / 0** | **260 ms** | **828 ms** | **83.6%** |
| **Trained-model (loaded LoRA) pinnacle 1-hour FINAL** | 2026-12-26 18:30–19:30 | **3,509 / 0** | **262 ms** | **910 ms** | **84.4%** |
| **Trained-model (loaded LoRA) Hey Jarvis voice 1-hour FINAL** | 2026-12-27 15:50–16:50 | **967 / 0** | **proxy 716 ms** | **proxy 873 ms** | **75.5%** |
| **Feature stress 15-min FINAL (all 20, deep probes)** | 2026-12-27 16:51–17:06 | **939 / 0** | **complete 225 ms** | **complete 480 ms** | **74.7%** |
| **Night-2 checkpoint-150 pinnacle 15-min grade FINAL** | 2026-12-27 19:37–19:52 | **925 / 0** | **232 ms** | **765 ms** | **75.9% (regression)** |
| **Pinnacle 1-hour failure-mining FINAL (loaded-model identity uncertain)** | 2026-12-27 19:58–20:58 | **3,706 / 0** | **227 ms** | **758 ms** | **76.7%** |
| **Speed test re-score** | **after feature stress** | **queued** | **TTFT/tok/s** | **tokens/Wh** | **vs anchors** |

Plus, in the full log: mock stress 8,252/0 (gateway only, labelled mock),
60-ask GPU stress 60/0 median 179 ms, and the 2026-12-24 real-time spot
test where price OCR dropped "$5" — the failure that drove the P0 fixes.

**Plain English:** asked all night, never crashed, never slowed, never
overheated (GPU 52–58 °C, VRAM ~3.2/6 GB). Then scored: 959 questions in
15 minutes, half answered in 0.2 s, 64% correct — perfect memory/JSON,
good at reading prices (84%) and labels (90%), weak Hindi/Gujarati
translation (4%) and unit conversions (12%). Speed proven; accuracy gaps
named, not hidden. The three failed v1 attempts were PowerShell harness
bugs (model healthy, 54 req / 0 errors) — published so the lesson sticks:
no computed array literals, explicit casts, slow ramp, test before paste.

Resident model: abliterated Qwen3.5-2B only on the GPU, speed first.
TTFT ~74 ms median (66–84 ms), decode ~130 tok/s, gateway ask 375–413 ms,
vision OCR 5/5 at 566–976 ms. Next: pinnacle 24-hour, real-life 24/7
stress ([docs/REAL-LIFE-STRESS.md](docs/REAL-LIFE-STRESS.md)), glasses
hardware proof (pairing unproven until hardware lands).

## Roadmap — solved / working on now / future

Entire roadmap: **[docs/ROADMAP.md](docs/ROADMAP.md)** — pillars, proof
gates, hardware, product, and the never list. Summary:

**✅ Solved:** abliterated Qwen3.5-2B resident on GPU (TTFT ~74 ms,
~130 tok/s) · tailnet-only gateway, scoped tokens, fail-closed exec ·
unlimited persistent memory · answer-shape + OCR currency guard + deep
warmup · 100 tools (29 live / 18 code / 25 new / 28 roadmap) · iOS/iPad/
Watch + Hey Jarvis in code · voice latency ≈810 ms p50 budget to the ms ·
token/energy ≈6,186 tokens/Wh, ≈82 asks/Wh · official Brilliant trees
vendored · stress endurance 4,339/0 (1 h) and 37,130/0 (8 h), scored
959/0 at 64% (15 min), failures published.

**🔨 Working on now:** pinnacle 24-hour FINAL 101,593/0, 66.8%, median
197 ms, p95 745 ms (triple-verified) · Hey Jarvis voice 1-hour FINAL
770/0, 68.8%, proxy 736/905 ms, stop 46/49 ms, gates named · training kit v2 (9,633
examples, speed-first short answers) waiting for the GPU · daily failures
review so mistakes never repeat.

**🔭 Future:** feature stress proof + speed test re-score ·
LoRA train + eval gate ≥75% before any swap · P0 Acer re-proof (price OCR,
vision p95, cold-boot) · physical Halo pairing/HUD/voice when glasses land ·
Flutter/Xcode/Watch compile proof · local STT/TTS, embeddings/MCP memory,
miniapp templates, offline phone tier, CI proof matrix · real-life 24/7
scored stress · bigger models simulations only — resident abliterated 2B
stays at least one month, speed first.

## Platforms — app for all, updated simultaneously
Windows · Linux · macOS · iOS/iPad · Android · Linux ARM64 · Raspberry Pi ·
Steam Deck · ChromeOS · Wear OS · tvOS · visionOS · FreeBSD = **13 platforms,
an app for each, same version**. HgX rule: update one = update all 13 in the
same commit, enforced by `scripts/check_platform_parity.py`.
[docs/ALL-PLATFORMS-APP.md](docs/ALL-PLATFORMS-APP.md) ·
[platforms/README.md](platforms/README.md) · [docs/PLATFORMS.md](docs/PLATFORMS.md).
Honest proof: Windows gateway Acer-proven; other compiles pending Xcode/CI/device.
Discussion seeds: [docs/DISCUSSIONS.md](docs/DISCUSSIONS.md).

## Why

AI glasses should be a sensor and display for intelligence you own — not a
terminal for someone else's cloud. Halo is open hardware with a Lua VM;
this project builds the entire sovereign stack around it: glasses HUD,
phone bridge, watch companion, tailnet gateway, local model, deployment,
simulation, and stress testing.

## Core loop

1. Long-click Halo: photo + "What am I looking at?" — or ask by voice/text,
   or tap the Watch.
2. iPhone bridge streams the ask over Tailscale to the Acer gateway.
3. Gateway authenticates, calls Unsloth, streams tokens back (TTFT measured).
4. First sentence is spoken while the rest streams; HUD pages short text.
   Single/double click pages. Watch shows status, latency, and answers.

## Status — honest count

Live and proven (2026-12-22): Acer gateway running as a scheduled task,
health through Tailscale Serve, streaming/TTFT, pairing, stress harness
(8,252 mock requests, 0 errors), emulator HUD proof, 8 gateway tests.

Built, awaiting device proof: iPhone/iPad Flutter bridge, Apple Watch app,
Android backup, physical Halo pairing, real Unsloth ask.

Full ledger: [FEATURES.md](FEATURES.md) · [docs/STATUS.md](docs/STATUS.md) ·
[ROADMAP.md](ROADMAP.md) · [CHANGELOG.md](CHANGELOG.md)

## Repository map

- `apps/phone_bridge/` — Flutter: iPhone primary, iPad universal, Android backup
- `apps/watch_bridge/` — SwiftUI Apple Watch companion + complication
- `glasses/` — Halo Lua HUD
- `services/acer-gateway/` — zero-dependency Python gateway
- `protocol/` — wire contracts (gateway + WatchConnectivity)
- `simulator/` — simulator, mock Unsloth, stress harness, HUD proof
- `deploy/acer/` — PowerShell preflight/install/Serve/rollback suite
- `docs/` — architecture, latency, security, threat model, runbooks, Pages site

## Quick proof (no hardware)

```bash
cd services/acer-gateway
python3 -m unittest discover -s tests -v
HALO_BRIDGE_TOKEN=dev-token HALO_MOCK_MODEL=1 python3 run_gateway.py
```

```bash
HALO_BRIDGE_TOKEN=dev-token python3 simulator/halo_sim.py \
  --gateway http://127.0.0.1:8765 --prompt "Status report, Jarvis." --stream
```

## Real path

Follow [docs/acer-tailscale-runbook.md](docs/acer-tailscale-runbook.md):
Unsloth loaded on the Acer, gateway installed, Serve on 8443, phone paired
with the one-time code, Halo paired over BLE. First text, then voice,
then vision.

## Security invariants

Halo and Watch hold no seeds, keys, passwords, shell, or spending authority.
Phone holds only a revocable bridge token. The Unsloth key never leaves the
Acer. Gateway binds loopback; Tailscale Serve is the only door; Funnel is
forbidden for the gateway. No cloud fallback by default.

## Licence

MIT — HGX Engineering. Open source from day one.

@basementjarvisu · basementjarvisunleashed@gmail.com

## Halo functionality — official + world, credited

Ask/Make/Play, Narrative, BLE Lua cards, OTA, wake/STT/TTS, map, notifications, teleprompter, translation, notes, avatar and community mini-apps audited in [docs/HALO-FUNCTIONALITY-AUDIT.md](docs/HALO-FUNCTIONALITY-AUDIT.md), catalog `apps/halo_features.json` v0.4.1 on all 13 platforms. Credit Brilliant Labs, TheStage AI, Halo community. Honest status per feature.

## Restart recovery — 2026-12-27 ET

After a laptop restart, Unsloth Desktop was missing again
(uninstall-after-restart issue observed repeatedly; cause not yet
diagnosed and **not claimed fixed**). Reinstalled via winget:
`UnslothAI.Unsloth` **v0.1.942-beta**, install location
`E:\Unsloth Studio (Desktop)\Unsloth`.

Trained LoRA model loaded
(`Huihui-Qwen3.5-2B-abliterated.Q4_K_M.gguf__project-halo-jarvis-lora`).
Context had reset to ~203k after restart; fixed back to **4096** and
saved with **Always load with these settings**. Epic-speed profile
restored: KV cache **q8_0**, speculative decoding **MTP**, **mlock**,
**Vision on**.

Monitor proof (2026-12-27 ~15:49 ET): **Ready, 4.1k context,
VRAM 3.2/6.0 GiB, GPU 34 C, 7 W**, waiting for a request.

Honest gaps: uninstall-after-restart root cause open; zero-click
auto-load after reboot not yet proven.

## Trained-model Hey Jarvis voice 1-hour FINAL (2026-12-27 15:50:36 ET)

**DONE asks 967 fails 0 accuracy 75.5% false-wakes 0** · seed 1798386634 · log `D:\halo-voice-stress.csv`. Stages p50/p95: TTFT 402/487 ms · first clause 446/546 ms · barge-in stop 47/49 ms · **proxy-total 716/873 ms** · GPU 39.9 °C / 6.55 W final / 3,301 MiB. Triple-verified: per-feature denominators sum to exactly 967; correct 730/967 = 75.49% -> 75.5%; checkpoint 960 asks at 16:50 + 7 = DONE 967.

Vs pre-training voice 1h (2026-12-25, 770/0, 68.8%, proxy 736/905 ms): accuracy **+6.7 points**, proxy p50/p95 improved 736/905 -> 716/873 ms, stop held 47/49 ms, 0 false wakes again. Translation 0/38 -> 36/48 (75%), ar-studio-sdk 4/38 -> 48/48, miniapp-tuner-photo 33/38 -> 48/48, battery-sensors 27/38 -> 45/48. Honest weak named: phone-mode 0/49, firmware-ota 0/48, wake-vad-stt-tts 0/48, video-pebble 10/48 (20.8%), map-compass 11/48 (22.9%) — several are probe/sim classes, not live hardware. Gates: 0 fails, 0 false wakes, stop p95, proxy p95 <=900 ms PASS; TTFT p95 487 > 250 ms and accuracy 75.5% < 90% FAIL. Acer proxy (SAPI TTS); phone/Halo mic/BLE/STT/TTS still BUDGET. Full per-feature table in [docs/STRESS-LOG.md](docs/STRESS-LOG.md). Next: feature stress proof, then speed test re-score.

## Feature stress 15-min FINAL — all 20 features (2026-12-27 16:51:36 ET)

**DONE asks 939 fails 0 accuracy 74.7%** · seed 1798390295 · log `D:\halo-feature-stress.csv`. TTFT **191/468 ms** · complete **225/480 ms** · GPU **53 °C / 36.76 W / 3,614 MiB**. Triple-verified: per-feature denominators sum to exactly 939 (19x47 + 46); correct 701/939 = 74.65% -> 74.7%; checkpoint 900 asks at 17:06 + 39 = DONE 939.

Perfect 100% on 12 features incl. ask-memory, make-miniapp, play-narrative, ble-lua-card, mic-lc3-aec, notifications-ancs, teleprompter, notes-transcription, pixel-avatar, miniapp-tuner-photo, ar-studio-sdk, subscription-rejected. Weak named: phone-mode 0/47, firmware-ota 0/47, wake-vad-stt-tts 0/47, video-pebble 7/47 (14.9%), map-compass 10/47 (21.3%), camera-vision 40/47, translation 40/47, battery-sensors 41/47 — several are probe/sim/roadmap classes, not live hardware. Full per-feature table in [docs/STRESS-LOG.md](docs/STRESS-LOG.md). Next: speed test re-score.

## Training run 2 — stopped at step 165/300, checkpoint-150 grading (2026-12-27)

Hard-v4 dataset built and pushed: **2,400 train / 300 val** targeting measured failures (document 30.7%, phone-mode 0%, firmware-ota 0%, wake-vad-stt-tts 0%, map-compass ~21%, video-pebble ~15%, reasoning 75.1%, family-time 75.8%); zero Hindi/Gujarati rows, zero train/val overlap — see [docs/TRAINING-NIGHT2.md](docs/TRAINING-NIGHT2.md).

Run 2 (fresh LoRA, LR 5e-5, cap 300 steps) was **stopped at step 165/300** on 2026-12-27 evening: train loss **0.0000**, eval loss rising (~0.06 -> ~0.13) — memorization/overfitting again, honestly named. Earliest retained **checkpoint-150 exported as Q8_0 GGUF LoRA adapter (~17 MB)**, base stays separate, resident GGUF untouched. Loaded at **4096 context (4.1k), VRAM ~2.9/6.0 GiB**, KV q8_0, MTP, mlock, Vision on, Always-load saved. Early serving: first token ~170 ms, ~87-92 tok/s average generation.

**Pinnacle 15-min grade FINAL: 925 asks / 0 fails, 75.9%, median 232 ms, p95 765 ms**, seed 1798400232 — triple-verified (denominators sum 925; 702/925 = 75.9%; checkpoints 720 + 205 = 925). **Honest regression** vs night-1 83.6%/84.4%: bench-unit collapsed to 32.9%, document 23.8%, translation 12.5%; family-time up to 84.4%. Speed gates pass (232 ≤ 250, 765 ≤ 800). Night-2 eval gate FAILS — **no resident swap**; night-1 adapter remains the trained champion. Full table: [docs/STRESS-LOG.md](docs/STRESS-LOG.md).

## Pinnacle 1-hour failure-mining FINAL — 2026-12-27

**3,706 asks / 0 fails, 76.7%, median 227 ms, p95 758 ms**, seed 1798401488 — triple-verified (denominators sum 3,706; 2,842/3,706 = 76.7%; checkpoints 3,600 + 106 = 3,706). **Loaded-model identity uncertain:** numbers track night-2 checkpoint-150, not the night-1 champion — not claimed as night-1. Failure-mining targets for next training: bench-unit **25.8% (79/306)**, document **22.7% (68/299)**, translation **8.3% (2/24)**, vision-label **77.5%**. Speed gates pass (227 ≤ 250, 758 ≤ 800). Full table: [docs/STRESS-LOG.md](docs/STRESS-LOG.md).
