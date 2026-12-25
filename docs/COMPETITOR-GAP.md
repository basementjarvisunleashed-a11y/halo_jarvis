# Competitor gap — honest analysis and pinnacle-build synthesis

Date: 2026-12-24. No hype. If a claim below is not measured in this repo, it is
labelled as a competitor's claim, a search result, or a roadmap item.

## The uncomfortable truth first

HgX is right to push: **the individual ingredients are commodity.** Local LLM
on a GPU, a gateway, memory cards, a phone bridge, a HUD, translation, OCR —
thousands of people are building each of those. "Jarvis on glasses" is a crowded
name: open-jarvis, OpenJarvis-1.0, Model-jarvis and others exist on GitHub.
Open-source smart glasses are a real category now (Brilliant, MentraOS, Omi),
not a private idea. A feature list does not make this special, and neither do
13 platform folders if most are documented rather than compiled and proven.

What can be special is a **measured, sovereign, always-on combination** that
nobody else has published proof for — and only if the weak spots below are
fixed. Until then, this is a fast local gateway with good proof discipline,
not yet a product that beats Noa, DreamLayer, or MentraOS in a wearer's hands.
The glasses have not even been paired yet. That is the honest state.

## Who else is doing this

### 1. Brilliant Labs — Noa / Narrative (the incumbent on our own hardware)
- Halo $399, launched 2026-10-27. Ask / Make / Play: conversational assistant,
  voice-built mini-apps shared in an app store, Narrative adaptive game.
- Long-term memory is the headline. Free tier is rationed (reported ~25
  conversations/day); Plus $9.99/mo, Pro $39.99/mo for conversational speech,
  deeper memory, higher limits.
- Privacy split: raw sensor data processed/deleted locally per Brilliant, but
  transcripts/descriptions and cloud-assisted AI sit behind the service;
  privacy policy describes encrypted cloud storage and optional Gemini sharing.
- Firmware (Zephyr/Lua, ~73 stars) and Noa app (Flutter, Apache-2.0) are open;
  the server brain and TheStage on-device AI are **not** in the public repo.
- **Beats us today:** real BLE pairing shipping, real voice loop, mini-app
  creation/store, game, polished companion app, users.
- **We can beat them on:** no subscription rationing, no cloud transcript
  retention, abliterated resident model, published latency/stress proof,
  tailnet-only door. None of that matters until pairing + voice work.

### 2. DreamLayer (closest philosophical competitor, same Halo hardware)
- Ambient second memory for Halo: veil-gated capture, localhost Brain,
  ciphertext-blind cloud claim, signed data behaviours (Reality Compiler),
  simulator + Lens Builder, phone hub + Mac/Windows Brain, tiered intelligence
  (phone names instantly offline, Brain explains, cloud opt-in only),
  measured latency budgets (e.g. 350 ms naming), answer stamped with tier.
- Structured memory (relational + embeddings/vector), people/promises/objects,
  incognito gesture, optional face enrolment off by default.
- **Beats us today:** simulator quality, memory architecture depth, plugin/lens
  ecosystem, privacy formalism, product storytelling, offline phone brain.
- **We can beat them on:** resident GPU speed proof (74 ms TTFT median),
  37,130-ask overnight transparency, abliterated-only rule, Windows/Acer-first
  always-on node, vendored official build in-repo. Their Brain is LAN/Mac-first;
  ours is tailnet-anywhere. Their memory is smarter; ours is simpler and
  unlimited but currently substring search only — that gap is real.

### 3. MentraOS / Mentra Live (open OS, shipping glasses)
- Open-source OS (Apache-2.0/MIT per source), Mentra Live + Even Realities G2
  officially supported, thousands of devices shipped, miniapps run on phone
  (v3.0), local STT/TTS fallback offline, Mentra AI with model selector and
  cross-miniapp actions, miniapp store, captions/notes/translation/teleprompter.
- **Beats us today:** shipping hardware, app ecosystem, cross-glasses API,
  offline speech, users and developers.
- **We can beat them on:** Halo-specific depth, sovereign GPU brain vs
  phone/cloud AI, no store gatekeeper, stress transparency. Mentra is a
  platform; we are a single-owner appliance. Different game — do not copy
  their store, copy their offline speech and miniapp action model.

### 4. Meta Ray-Ban / Even Realities G2 (closed incumbents)
- Meta: best camera/audio, Meta AI multimodal, huge ecosystem; cloud AI,
  training on Live AI queries/voice by default in the US per privacy reviews,
  no local model, no self-hosting.
- Even G2: no camera, strong bystander privacy, cloud transcription/AI,
  Even Hub web plugins, no offline AI, no external AI API.
- **Beats us today:** everything consumer — optics, battery, apps, support.
- **We can beat them on:** sovereignty only. Never compete on fashion/camera.

### 5. Omi / Bee / Limitless (memory wearables, not glasses-first)
- Omi: MIT hardware+firmware+app+backend, ~14k stars reported, pendant,
  MCP memory tools; but summaries/chat still server-produced by default,
  not fully local. Bee: Amazon-owned, cheap, 7-day battery, closed.
  Limitless: acquired by Meta, pendant discontinued — the cautionary tale
  for cloud memory: company dies, memory dies.
- **Lesson:** open + local is survival insurance, and MCP-style memory tools
  are now table stakes. Our memory needs an MCP/tool surface, not just REST.

### 6. Generic local-Jarvis projects
- open-jarvis (multi-device personal AI infrastructure, Ollama, glasses as one
  surface), OpenJarvis-1.0 (Gemini Live HUD + local OS control), Model-jarvis
  (on-device Android llama.cpp + sherpa STT + Piper TTS, offline).
- **Beats us today:** Model-jarvis proves full offline voice on a phone;
  open-jarvis thinks in device mesh. **We beat them on:** Halo focus + GPU
  resident speed + stress proof. Voice pipeline is our biggest missing piece
  versus even hobby projects.

## What is truly unique here (measured, not claimed)

1. **Abliterated resident model, speed-first, with numbers:** Huihui
   Qwen3.5-2B abliterated Q4_K_M + BF16 mmproj entirely on RTX 2060 6 GB,
   TTFT median ~74 ms, ~130 tok/s, gateway ask 413 ms, vision OCR 5/5 gate.
   Nobody in the searches above publishes an abliterated-only GPU rule with
   latency proof. Abliterated-only is a values choice competitors will not
   copy — that is a moat and a liability (quality/safety tradeoffs must stay
   honest).
2. **Stress transparency:** 1 h 4,339/0 (median 433 ms, p95 512 ms) and
   overnight 8 h 37,130/0 (median 163 ms, p95 503 ms, GPU 52–58 °C, no
   degradation), method + hourly table published. Competitors claim
   "always-on"; we published the night it stayed on.
3. **Tailnet-only sovereignty:** gateway loopback + Tailscale Serve sole door,
   no Funnel, no cloud fallback by default, scoped tokens, fail-closed exec,
   PIN approval. DreamLayer is localhost/LAN; Noa/Meta/Even are cloud;
   Mentra v2 was cloud, v3 phone-local. Tailnet-anywhere sovereign GPU is
   a distinct architecture.
4. **Unlimited local memory, no rationing:** disk-bound JSON cards on D drive,
   veil-gated capture, export = copy file. Versus Noa tiers and Omi server
   memory. Weakness: substring search, no embeddings/provenance yet.
5. **Vendored official build:** Brilliant firmware + Noa trees in-repo with
   pins/provenance (3,390 UTF-8 files pushed; 117 binary items listed as
   skipped, not hidden). Unusual and useful for future-proofing; also heavy
   and only valuable if kept current.
6. **13 platforms, same gateway code:** Linux/Windows/macOS/Steam Deck/iOS/
   Android/Pi/arm64/FreeBSD/ChromeOS/Wear OS/tvOS/visionOS. Honest label:
   gateway is portable stdlib Python; most platforms are documented, not
   compiled/proven. Counting folders is commodity; proving builds is not.

## What is commodity (stop presenting as special)

- Local LLM chat, translation, calculator/search tools, HUD text paging,
  memory cards, phone bridge, watch glance, i18n packs, platform READMEs,
  feature roadmaps (100-feature lists), simulator existence, MIT licence,
  "Jarvis" branding, Hindi/Gujarati intent without font/TTS proof on glass.

## Where we lose today (fix list, prioritised)

### P0 — trust breakers (fix before any new feature)
1. **Vision price OCR wrong:** 2026-12-24 real-time test read
   "HALO JARVIS $5.49" as "HALO JARVIS.49" — $5 dropped. Earlier $312.99 →
   ".99". Small currency is a known weak spot. Fix: 640 px document/price
   mode actually enforced (not just advice), crop/zoom second pass on price
   regions, dedicated OCR pre-pass (traditional OCR is far faster/cheaper
   than LVLM per edge-OCR research; Qwen-VL precision is good but slow),
   regex validation for currency, answer "uncertain" instead of guessing.
   Gate: 20 price images, exact-match rate published.
2. **Vision latency 1,512 ms** in the same test vs 224–458 ms text. Fix:
   vision warmup that actually generates (current warmup caches model id
   only), smaller image for scene / 640 only for documents, binary photo
   path end-to-end (base64 inflates), encoder prewarm timer, measure TTFT
   vs complete separately. Gate: vision complete p95 < 1 s on Acer.
3. **Ask verbosity:** "Capital of Canada? One word." → "Ottawa. That's the
   only answer." / earlier two-sentence ramble. System prompt + mode caps
   are not enforced. Fix: post-processor for one-word/number-only modes,
   max-tokens per mode already exists — add answer-shape validation and
   retry/shrink, stop sequences. Gate: instruction-following suite published.
4. **Boot does not auto-load model:** restart → VRAM empty → asks 400.
   One-click boot opens Unsloth but model load is manual. Fix: Unsloth
   auto-load/API load call in boot script, health gate that waits for
   VRAM/model ready, status page that says "brain loading" honestly,
   scheduled-task + startup proof after a real reboot. Gate: cold reboot →
   ask succeeds with zero clicks beyond login.
5. **No physical proof:** pairing, BLE, HUD on real glass, mic/speaker
   duplex, Flutter compile — all unproven. This is the whole ballgame.
   Gate: Issue #1/#3/#4 closed with photos/video, not emulator pixels.

### P1 — catch up to DreamLayer/Mentra/Noa
6. **Voice loop:** local STT/TTS (sherpa/Piper class), wake word, streaming
   first-sentence TTS, barge-in. Model-jarvis already does offline voice
   on Android; we have none proven.
7. **Memory depth:** embeddings + vector recall, provenance (when/where/
   source), promise/people/object types, correction/erase, MCP memory
   tools (get/create/edit/delete) like Omi. Substring search will not
   feel like "remember everything."
8. **Miniapp/action model:** Noa Make + Mentra actions. Ours: voice-described
   lens/card templates as signed data (DreamLayer pattern), never code on
   glass. Start with 5 templates: teleprompter, captions, price sweep,
   bench copilot, promise radar.
9. **Offline phone tier:** phone names objects / answers cached asks when
   Acer unreachable, honest queued state. Currently Acer-or-nothing.
10. **CI builds:** workflow permission, Android APK + iOS unsigned in CI,
    platform proof matrix (compiled / emulator / documented) replacing
    the flat "13 platforms" claim.

### P2 — differentiate
11. Latency-adaptive answers (answer length from measured TTFT), multi-ask
    fan-out, blink/scene diffing, aisle sweep — only after P0/P1, each with
    a published benchmark or it is roadmap theatre.
12. Hindi/Gujarati on glass: font or transliteration + phone TTS proof,
    accessibility modes tested with a real user task.
13. Real-life 24/7 stress with accuracy scoring (not just latency/fails):
    complex family/bench/errand prompts, price/document exactness, memory
    recall rate. Publish failures too.

## Pinnacle architecture to beat them

```
Halo (untrusted sensor/display, Lua HUD, veil gate)
  -> iPhone (BLE hub, scoped token, offline tier, STT/TTS, photo resize/crop)
    -> Tailscale Serve (sole door, no Funnel, no cloud fallback)
      -> Acer gateway (stdlib, tiers, tools, memory+MCP, audit, fail-closed)
        -> Unsloth resident abliterated Qwen3.5-2B (GPU, MTP, vision prewarm)
        -> D-drive unlimited memory (cards + embeddings + provenance)
Watch = glance/trigger only. iPad = console. Pi = always-on bridge if Acer sleeps.
```

Rules that make it pinnacle rather than another clone:
- Speed budget per tier, answer stamped with tier + latency (steal
  DreamLayer's honesty, beat their numbers).
- Every claim linked to a test: TTFT, stress, OCR exactness, recall rate,
  reboot-to-ask time. No benchmark, no headline.
- Abliterated-only, resident ≥1 month, simulations for bigger tiers,
  no downloads — already ruled; keep it.
- Memory perfect because local: unlimited, exportable, erasable,
  provenance-stamped, MCP-accessible, never rationed, never cloud.
- Official Brilliant tree vendored and re-pinned on a cadence; build on
  official at all times, never fork silently.
- One core loop in HgX's hands before feature count: pair → ask → HUD →
  photo → voice. Everything else queues behind that.

## Verdict

Today: **special proof, commodity product.** The moat is measured sovereign
speed + transparency + abliterated resident + tailnet architecture. The gap
is everything a wearer touches: pairing, voice, vision accuracy/latency,
memory intelligence, mini-apps, compiled apps. Fix P0, ship the core loop
on real glass, then the numbers finally mean something.

Sources (search results, 2026-12-24): Brilliant/Noa pricing and Ask/Make/Play
(llms.blog, dirtystatic, innovationessence), DreamLayer architecture/simulator
(dreamlayer.app, DevDex), MentraOS v3.0 (GitHub release), Meta/Even privacy
(pryv.ai, techwithspencer), Omi/Bee/Limitless (osshunter, daytapes),
local-Jarvis projects (GitHub), edge OCR vs LVLM (arXiv E-ARMOR summary).
Competitor figures are their claims unless noted measured here.
