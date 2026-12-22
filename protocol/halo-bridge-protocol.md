# Halo Jarvis bridge protocol v1

## Transport

- Halo <-> phone: Bluetooth LE through the official Brilliant SDK.
- Phone <-> Acer gateway: HTTPS or HTTP inside Tailscale only. Preferred: Tailscale Serve HTTPS to the gateway bound on Acer loopback.
- Acer gateway <-> Unsloth: loopback OpenAI-compatible API, default `http://127.0.0.1:8888/v1`.

Never expose the gateway or Unsloth through Tailscale Funnel or a public port forward.

## Authentication

Phone requests carry:

```http
Authorization: Bearer <HALO_BRIDGE_TOKEN>
```

The bridge token is distinct from the Unsloth API key. The phone never receives the Unsloth key.

## Endpoints

### `GET /health`

Unauthenticated liveness only. Returns no model, prompt, or network detail.

### `GET /v1/halo/status`

Authenticated. Returns gateway version/uptime and whether Unsloth is reachable, loaded model IDs, and mock state.

### `GET /v1/models`

Authenticated proxy of Unsloth model discovery.

### `POST /v1/halo/ask`

Request:

```json
{
  "prompt": "What am I looking at?",
  "image_base64": "<optional JPEG/PNG/GIF/WebP base64>",
  "mode": "vision",
  "session_id": "phone-bridge"
}
```

Modes: `text`, `voice`, `vision`. Vision requires an image.

Response:

```json
{
  "request_id": "uuid",
  "answer": "Full spoken answer.",
  "display_text": "Short HUD-safe answer.",
  "model": "loaded-model-id",
  "mode": "vision",
  "latency_ms": 1234
}
```

Errors are JSON: `{"error": "..."}` with 400 validation, 401 auth, 413 oversized body, 429 rate limit, 502 upstream protocol error, or 503 upstream unavailable/no model.

## Session memory

The gateway keeps a small in-memory rolling history per `session_id`. Images are not retained in history; only the prompt plus an `[image supplied]` marker is kept. Restarting the gateway clears sessions.

## Limits

Default body limit 8 MiB, image limit 4 MiB, prompt limit 8,000 characters, 60 asks/minute/client IP. Configure through environment variables documented in `services/acer-gateway/.env.example`.

### `POST /v1/halo/ask/stream`

Same body/auth as `/v1/halo/ask`. Response is chunked `text/event-stream`:

```text
event: token
data: {"text": "partial"}

event: done
data: {"answer": "...", "display_text": "...", "model": "...", "latency_ms": 1234, "ttft_ms": 210, "request_id": "...", "mode": "text"}
```

Errors after headers are `event: error` with `{"error": "..."}`. Clients should render/speak first sentence on token events, throttle HUD updates, and fall back to `/v1/halo/ask` if streaming fails before first token.

### `POST /v1/halo/warmup`

Authenticated, empty or `{}` body. Caches loaded-model ID and opens upstream connection. No generation. Call on bridge launch and Halo connect to remove model-discovery/connection setup from first ask.
