# "Hey Jarvis" Wake Word — iPhone · iPad · Watch · Halo

On-device, privacy-first, speed-measured. No cloud wake service, no
always-uploaded audio, no downloaded wake model.

## The honest constraint

iOS does not let a third-party app run an always-on background
microphone wake word like "Hey Siri". Anyone promising that on iOS
is selling something. So Halo Jarvis wake is layered by surface:

| Surface | Wake trigger | Status |
|---|---|---|
| Halo glasses | Long-click = photo ask, click grammar | CODE (BLE unproven) |
| iPhone | App foregrounded + on-device STT partials match "Hey Jarvis" | CODE (`lib/wake_word.dart`) |
| iPad | Same, console always-on at the bench/desk | CODE |
| Apple Watch | Tap / complication / dictation; phrase stripped if spoken | CODE (`WakeWord.swift`) |
| Dedicated wake engine (Porcupine-class) | Always-on, tiny model | ROADMAP — needs model + licence decision, no download without HgX's word |

## Privacy law

- Audio never leaves the phone before the wake phrase.
- Matching happens in on-device recognizer partials
  (`speech_to_text` on iOS uses Apple's on-device recognition where
  available); transcripts before the phrase are discarded, not stored.
- After the phrase, only the ask text/photo goes to the Acer gateway
  over Tailscale Serve — identical to a typed ask. No cloud fallback.
- Cooldown (3 s default) prevents double-trigger on the same utterance.
- Watch holds no token, no network, no BLE — wake there is explicit
  tap/dictation, asks route through iPhone.

## Phrases

`hey jarvis` · `hi jarvis` · `ok jarvis` · `jarvis suno` (Hindi) ·
`jarvis sambhal` (Gujarati transliteration). Same list in Dart and
Swift; HUD font is Latin so transliteration is the honest path.

## Latency budget

| Stage | Budget | Notes |
|---|---|---|
| Phrase end -> trigger | < 300 ms | Partial-transcript match, pure string scan |
| Trigger -> ask sent | < 100 ms | Existing gateway client, keep-alive |
| Ask -> first token | ~74 ms TTFT median (Acer proof) | Resident abliterated 2B |
| First spoken sentence | < 2.5 s | Sentence-queue TTS already in app |

Wake adds no model round: the detector is a state machine
(idle/armed/listening/triggered/cooldown), unit-testable without a
microphone. Energy: foreground STT is the cost; measure tokens/Wh
and battery drain on device before claiming always-on is cheap
(docs/ENERGY.md rule — GPU temp/power/VRAM on every benchmark).

## Implementation

- `apps/phone_bridge/lib/wake_word.dart` — detector + phrase matcher.
- `apps/watch_bridge/WatchBridge/WakeWord.swift` — phrase stripper,
  wired into dictation submit in `ContentView.swift`.
- Halo: long-click is the physical wake; voice wake on glasses
  needs the mic duplex proof (Issue #4) first.

## Gaps, named

- Not compiled: no Xcode/Flutter device proof yet (Issues #1/#3/#4).
- Background wake on iPhone/iPad is not possible for third-party
  apps; foreground + Halo click + Watch tap is the real design.
- False-accept/false-reject rates are unmeasured — measure on
  device with family voices before tuning phrases.

Footer: @basementjarvisu · basementjarvisunleashed@gmail.com
