# Jarvis modes

The gateway `mode` field selects a Jarvis persona. Base modes stay
compatible: `text`, `voice`, `vision` (vision requires `image_base64`).
Feature modes add a mode-specific system prompt and a HUD display limit;
an image may accompany any mode.

| Mode | Purpose | HUD limit |
|---|---|---:|
| `rea` | Real-estate / surroundings awareness, risks, next actions; never invents prices or legal facts | 280 |
| `bench` | Engineering copilot, one safe step at a time, proof before claims | 240 |
| `stack` | Read-only Bitcoin/Lightning/gateway/model status; no spending or seed actions | 200 |
| `drill` | Security+ teach-back: one question, grade, correct, memory hook | 280 |
| `family` | Warm, simple, child-safe answers | 200 |
| `translate` | Translation first, names/numbers preserved | 280 |
| `compass` | Orientation in the fewest words; unknown heading stated | 160 |
| `memory` | Session recall prompt, uncertainty labelled, no fabricated facts | 240 |

Example:

```json
{"prompt": "What am I looking at?", "mode": "rea", "session_id": "phone-bridge"}
```

Works on both `/v1/halo/ask` and `/v1/halo/ask/stream`. The response
echoes `mode`; `display_text` is truncated to the mode HUD limit.
`GET /v1/halo/status` lists all modes. Unknown modes return HTTP 400.

Honest status: mode prompts and HUD rules are implemented and mock-tested;
real-model behaviour per mode is proof-pending on the Acer model.
