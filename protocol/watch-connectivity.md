# WatchConnectivity contract — Apple Watch <-> iPhone bridge

Version 1. This is the exact message contract between the watch app
(`apps/watch_bridge/`) and the iPhone bridge app (`apps/phone_bridge/`,
Flutter; the iOS side needs a small native WatchConnectivity handler that
forwards into the Flutter layer — see `docs/apple-watch.md`).

## Architecture rule

The watch never talks BLE to Halo and never holds the bridge token.
Watch -> WatchConnectivity -> iPhone bridge -> Halo BLE + Tailscale Acer
gateway -> Unsloth. If the iPhone is unreachable, asks queue on the watch
and deliver when the session becomes reachable again.

## Envelope

Every message is a `[String: Any]` dictionary (WatchConnectivity property
list types only: String, Int, Double, Bool, Array, Dictionary).

| Key       | Type   | Meaning                                             |
|-----------|--------|-----------------------------------------------------|
| `v`       | Int    | Contract version. Currently `1`.                    |
| `type`    | String | Message type, see below.                            |
| `id`      | String | UUID for this message.                              |
| `ts`      | Double | Sender epoch seconds.                               |
| `payload` | Dict   | Type-specific fields.                               |

Unknown `type` values must be ignored. `v` greater than the receiver
supports -> reply `error` with code `unsupported_version`.

## Watch -> iPhone

### `ask`

```json
{
  "v": 1, "type": "ask", "id": "<uuid>", "ts": 0.0,
  "payload": {
    "prompt": "What am I looking at?",
    "mode": "vision",
    "source": "quick-prompt",
    "quick_prompt_id": "look"
  }
}
```

- `mode`: `text` | `voice` | `vision`. `vision` tells the iPhone to
  trigger a Halo photo capture first, then POST `/v1/halo/ask` (or
  `/v1/halo/ask/stream`) with `mode: "vision"` and the image.
- `source`: `dictation` | `quick-prompt` | `typed`.
- `quick_prompt_id`: optional, one of `status`, `look`, `security-plus`,
  `stack`. The iPhone may substitute its configured prompt text.

### `status_request`

Payload: empty. iPhone replies with `status` (and refreshes
application context).

### `cancel`

Payload: `{ "target_id": "<ask message id>" }`. iPhone aborts the
in-flight gateway request if it can; replies `error` code `cancelled`
for that target either way.

### `ping`

Payload: empty. iPhone replies `ack` with `state: "pong"`. Used to
measure watch<->iPhone round trip separately from model latency.

## iPhone -> Watch

### `ack`

```json
{ "payload": { "target_id": "<ask id>", "state": "thinking" } }
```

`state`: `queued` (accepted, iPhone busy) | `sent` (gateway request
started) | `thinking` (model generating) | `pong`.

### `token`

Streaming partial answer, relayed from the gateway SSE `token` events.
Throttled by the iPhone to at most one message per 150 ms, coalescing
deltas.

```json
{ "payload": { "target_id": "<ask id>", "seq": 3, "text_delta": "The Acer is " } }
```

`seq` starts at 1 and increases; the watch appends in order and ignores
duplicates/out-of-order seq <= last applied.

### `answer`

Final answer, from gateway `done` event / ask response.

```json
{
  "payload": {
    "target_id": "<ask id>",
    "answer": "Full spoken answer.",
    "display_text": "Short HUD-safe answer.",
    "model": "loaded-model-id",
    "latency_ms": 1234,
    "ttft_ms": 456,
    "request_id": "<gateway request id>"
  }
}
```

`ttft_ms` optional (streaming path only).

### `status`

```json
{
  "payload": {
    "halo_connected": true,
    "gateway_reachable": true,
    "model": "loaded-model-id",
    "halo_battery_pct": 82
  }
}
```

`model` may be empty string when unknown; `halo_battery_pct` optional
(-1 when unknown). Also sent as **application context** so the watch
(and its complication snapshot) always has the last known state.

### `error`

```json
{ "payload": { "target_id": "<ask id or empty>", "code": "gateway_unreachable", "message": "Acer gateway not reachable over Tailscale." } }
```

## Error codes

| Code                  | Meaning / watch behaviour                              |
|-----------------------|--------------------------------------------------------|
| `iphone_unreachable`  | Watch-side: session not reachable; ask queued locally. |
| `session_not_activated` | WCSession not activated yet; retry after activation. |
| `halo_disconnected`   | Vision ask but Halo BLE not connected on iPhone.       |
| `gateway_unreachable` | iPhone cannot reach Acer gateway (Tailscale/Acer).     |
| `gateway_auth`        | Gateway 401/403 — bridge token wrong on iPhone.        |
| `model_unavailable`   | Gateway 502/503 — Unsloth down or no model loaded.     |
| `timeout`             | Gateway/model exceeded iPhone timeout budget.          |
| `cancelled`           | Ask cancelled by user.                                 |
| `bad_message`         | Malformed envelope/payload.                            |
| `unsupported_version` | Contract `v` too new for receiver.                     |
| `internal`            | Anything else; `message` carries detail.               |

## Transport rules

- **Reachable** (`WCSession.isReachable`): `sendMessage` with reply
  handler; the reply is the `ack`. `token`/`answer`/`error` follow as
  separate `sendMessage` calls from iPhone.
- **Not reachable**: watch queues asks with `transferUserInfo` (FIFO,
  delivered when iPhone app next runs/reachable). Watch UI marks them
  `queued`. iPhone processes queued asks in order on receipt and still
  sends `answer` back the same way (`transferUserInfo` if watch app not
  reachable).
- **Status snapshot**: iPhone calls `updateApplicationContext` with the
  latest `status` payload (throttled, on change only). Watch reads
  `receivedApplicationContext` at launch for instant status/complication.
- One in-flight ask at a time from the watch; a second ask while busy is
  queued on the watch, not sent, until the first resolves or times out
  (watch-side timeout 120 s -> `timeout` error locally).

## Session lifecycle

Both sides: check `WCSession.isSupported()`, set delegate, `activate()`
at app launch. Watch handles `activationDidCompleteWith` (state must be
`.activated` before sending; asks before that queue locally),
`sessionReachabilityDidChange` (flush queue, refresh status), and
`didReceiveMessage` / `didReceiveUserInfo` / `didReceiveApplicationContext`.
iPhone additionally implements `sessionDidBecomeInactive` /
`sessionDidDeactivate` (re-activate for watch switching).
