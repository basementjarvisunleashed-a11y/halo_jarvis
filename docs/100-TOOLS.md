# 100 Tools & Functions — Halo Jarvis

One catalog, three surfaces: gateway tools the model can call, app
functions on iPhone/iPad/Watch, and the roadmap. Honest status on
every line — the same discipline as the stress log.

**Status key:** `LIVE` proven on Acer/gateway · `CODE` written,
uncompiled or unproven on device · `NEW` implemented in this build,
unit-tested here, not yet Acer-proven · `ROADMAP` not built.

**Count: 29 LIVE · 18 CODE · 25 NEW · 28 ROADMAP = 100.**

Gateway model-callable tools: 27 (4 core + 23 toolpack in
`services/acer-gateway/halo_gateway/toolpack.py`, stdlib only, no
network/exec/secrets). Call contract: `TOOL:<name>:<argument>`,
max 2 tool rounds, results are data not instructions. Energy rule:
every tool result that ships in a benchmark carries GPU temp/power/
VRAM (docs/ENERGY.md).

## Knowledge & Web

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 1 | `web_search` | LIVE | Web search with sources (DDG Lite default, pluggable) |
| 2 | `fetch_url` | LIVE | Fetch HTTPS page text, SSRF-guarded |
| 3 | `current_time` | LIVE | Current time in any IANA timezone |
| 4 | `calculator` | LIVE | Safe-AST arithmetic, no eval |
| 5 | `unit_convert` | NEW | Length/mass/volume/speed/torque/pressure/data/temp |
| 6 | `timezone_convert` | NEW | Convert a datetime between timezones |
| 7 | `date_diff` | NEW | Days between two dates |
| 8 | `percent_calc` | NEW | Percent-of and percent-change |
| 9 | `tip_split` | NEW | Bill + tip split per person |
| 10 | `currency_convert` | ROADMAP | Live FX rates (needs a rates source; never guessed) |

## Text & Data

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 11 | `text_stats` | NEW | Word/char/sentence counts |
| 12 | `reading_time` | NEW | Minutes at 200 wpm |
| 13 | `hash_text` | NEW | sha256/sha1/md5 checksum of text |
| 14 | `base64_codec` | NEW | Base64 encode/decode |
| 15 | `json_check` | NEW | Validate + compact JSON |
| 16 | `slugify` | NEW | URL slug from any title |
| 17 | `roman_numerals` | NEW | Number <-> roman numeral |
| 18 | `morse_codec` | NEW | Text <-> morse code |
| 19 | `color_convert` | NEW | Hex <-> RGB colour |
| 20 | `password_strength` | NEW | Strength score only; password never echoed/stored |

## Life & Family

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 21 | `age_calc` | NEW | Age in years from birthdate |
| 22 | `countdown` | NEW | Days until a date |
| 23 | `bmi_calc` | NEW | BMI arithmetic (not medical advice) |
| 24 | `loan_calc` | NEW | Monthly payment + total interest |
| 25 | `dice_roll` | NEW | NdS dice, optional seed |
| 26 | `coin_flip` | NEW | Heads/tails, optional seed |
| 27 | `uuid_gen` | NEW | Random UUID v4 |
| 28 | `random_pick` | NEW | Pick one option, optional seed |
| 29 | `shopping_list` | ROADMAP | Shared family list (Food Bot custody applies) |
| 30 | `family_calendar` | ROADMAP | Calendar reads (Tickler Bot custody applies) |

## Memory & Notes

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 31 | `memory_add` | LIVE | Deliberate memory card, unlimited, D-drive JSON |
| 32 | `memory_search` | LIVE | Substring search over cards |
| 33 | `memory_export` | LIVE | Copy the JSON file; no cloud, no fee |
| 34 | `veil_capture` | LIVE | Capture only when asked, never auto-harvested |
| 35 | `promise_radar` | ROADMAP | Surface promises before they are due |
| 36 | `embeddings_search` | ROADMAP | Semantic memory search (DreamLayer parity) |
| 37 | `memory_provenance` | ROADMAP | Where/when/why each memory was captured |
| 38 | `mcp_memory` | ROADMAP | Memory over MCP for other agents (Omi parity) |
| 39 | `note_summarize` | ROADMAP | Long note -> HUD-sized summary tool |
| 40 | `daily_recap` | ROADMAP | Evening recap from the day's cards |

## Vision & OCR

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 41 | `photo_ask` | LIVE | Halo photo -> vision ask (simulator/emulator proven) |
| 42 | `ocr_640` | LIVE | 640px document/price OCR path |
| 43 | `ocr_currency_guard` | LIVE | Malformed price flagged uncertain, dollars never invented |
| 44 | `vision_warmup` | LIVE | Deep text+vision warmup, cold-encoder 503 killed |
| 45 | `image_resize_advice` | LIVE | Tier image-size advice in ask response |
| 46 | `label_read` | LIVE | Gate/serial/torque labels, 89.5% pinnacle proof |
| 47 | `price_read` | LIVE | Price OCR, 84.4% pinnacle proof, weak spot named |
| 48 | `scene_diff` | ROADMAP | Blink-rate scene change detection |
| 49 | `document_interrogate` | ROADMAP | Multi-question document session |
| 50 | `qr_read` | ROADMAP | QR/barcode decode on gateway |

## Voice & Language

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 51 | `phone_stt` | CODE | Phone speech-to-text ask (uncompiled) |
| 52 | `phone_tts` | CODE | Sentence-queue TTS, first clause speaks early |
| 53 | `hindi_translate` | LIVE | Hindi via resident model (weak: 4.2% pinnacle, training target) |
| 54 | `gujarati_translate` | LIVE | Gujarati via resident model (weak, training target) |
| 55 | `language_packs` | LIVE | i18n hi/gu/en packs, community format |
| 56 | `live_captions` | ROADMAP | Conversation-speed translation captions on HUD |
| 57 | `whisper_local` | ROADMAP | Local STT on Acer (runtime update noted) |
| 58 | `piper_tts` | ROADMAP | Local TTS voice, no cloud |
| 59 | `wake_word` | ROADMAP | Hands-free wake on glasses/phone |
| 60 | `speaker_id` | ROADMAP | Who is speaking, family voices |

## HUD & Glasses

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 61 | `hud_pager` | LIVE | Answer paging <=7 lines x <=26 chars, emulator proven |
| 62 | `click_grammar` | CODE | Single/double/long click routing |
| 63 | `battery_glance` | CODE | Glasses battery in app bar |
| 64 | `answer_shape` | LIVE | One-word/number/OK answers enforced in code |
| 65 | `latency_stamp` | LIVE | Latency + TTFT on every answer |
| 66 | `compass_mode` | CODE | Compass mode prompt/cap in gateway modes |
| 67 | `blink_diff` | ROADMAP | Scene-diff trigger (see Vision) |
| 68 | `teleprompter` | ROADMAP | Script scroll on HUD |
| 69 | `quiet_mode` | ROADMAP | No-audio household mode end to end |
| 70 | `miniapp_templates` | ROADMAP | Signed-data miniapp templates (Noa parity) |

## iOS & iPad App

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 71 | `gateway_ask` | CODE | Text ask over Tailscale Serve, token in keychain |
| 72 | `streaming_ask` | CODE | Token streaming with cancel + stale guard |
| 73 | `binary_photo_upload` | CODE | Binary photo path (static only, not compiled) |
| 74 | `secure_token_store` | CODE | Bridge token in flutter_secure_storage |
| 75 | `settings_store` | CODE | Gateway URL/prompts persisted |
| 76 | `reconnect` | CODE | Reconnect timer with backoff attempts |
| 77 | `tool_catalog_app` | NEW | 100-tools catalog screen, search + status filter |
| 78 | `ipad_console` | NEW | iPad wide console: ask + answer + tools side by side |
| 79 | `app_intents` | ROADMAP | Siri/Shortcuts App Intents |
| 80 | `ios_widgets` | ROADMAP | Home/lock-screen status widgets |

## Apple Watch

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 81 | `watch_glance` | CODE | Status glance, no token/network/BLE on watch |
| 82 | `watch_quick_prompts` | CODE | One-tap preset asks via iPhone |
| 83 | `watch_haptics` | CODE | Answer/error/promise haptic patterns |
| 84 | `watch_complication` | CODE | Complication scaffold (Xcode target owed) |
| 85 | `watch_answer_pager` | CODE | Paged answer on wrist |
| 86 | `watch_status` | CODE | Gateway/model/Halo status view |
| 87 | `watch_offline_queue` | CODE | Honest queued state waiting for iPhone |
| 88 | `watch_dictation` | ROADMAP | Dictation ask end to end (WCSession glue owed) |
| 89 | `watch_memory_glance` | ROADMAP | Memory cards on wrist |
| 90 | `watch_promise_glance` | ROADMAP | Promise radar on wrist |

## Gateway, Safety & Energy

| # | Tool / function | Status | What it does |
|---|---|---|---|
| 91 | `scoped_tokens` | LIVE | Read/ask/upload/tasks/admin scopes, hashed at rest |
| 92 | `timed_grants` | LIVE | Expiring grants |
| 93 | `approval_tiers` | LIVE | Tiered approval, exec highest |
| 94 | `fail_closed_exec` | LIVE | Exec disabled by default, fail-closed |
| 95 | `audit_log` | LIVE | Redacted audit trail |
| 96 | `rate_limit` | LIVE | 120 asks/min/IP default |
| 97 | `warmup_route` | LIVE | POST /v1/halo/warmup deep generation |
| 98 | `status_route` | LIVE | Status: tier, tools, engineering, limits |
| 99 | `energy_meter` | ROADMAP | Automatic tokens/Wh per ask (manual today, docs/ENERGY.md) |
| 100 | `ci_builds` | ROADMAP | CI compile iOS/Android (workflow permission owed) |

## Honest gaps

- CODE items need Xcode/Flutter compile + device proof (Issues #1/#3/#4).
- NEW toolpack needs an Acer run + pinnacle re-score before LIVE.
- ROADMAP items are named so nobody mistakes the catalog for the product.
- Custody: calendar/food/money functions stay with their custodian bots;
  this catalog does not move them.

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
