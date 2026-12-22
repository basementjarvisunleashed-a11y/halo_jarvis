# Latency layers — transport & photo (chopped)

Speed is the law. Labels: MEASURED = mock/simulator numbers already in
repo; ESTIMATE = modelled, to verify on hardware.

## Capture-size policy (image_optimizer.dart)

| Policy | Size | Quality | Use |
|---|---|---|---|
| general | 480x360 | q60 | what-am-I-looking-at |
| reaOcr | 640x480 | q60 | REA / OCR detail |

- Cheap JPEG SOF sniff decides; in-policy frames skip decode entirely.
- ESTIMATE (hardware sim): 480x360 q60 capture+BLE p50 715 ms vs
  640x480 q72 p50 1,686 ms — **~973 ms shaved** per vision ask.
- ESTIMATE: REA 640x480 q60 p50 1,164 ms — **~522 ms shaved**, detail kept.
- Ideal: capture at policy size on Halo itself, saving phone re-encode
  (ESTIMATE p50 168 ms when forced). Phone policy is the safety net.

## Connection reuse (gateway_client.dart)

- One long-lived http.Client, `Connection: keep-alive` on every call.
- ESTIMATE: **~70 ms/ask** vs fresh TCP+TLS over Tailscale (sim keepalive
  saving); more on remote/relayed paths.

## DNS/TLS warmup

- `warmUp()` on launch/settings/Halo-connect: MagicDNS resolve + TLS
  handshake + pooled connection before the first ask.
- `connectionWarm` (55 s window) lets UI re-warm before asking.
- ESTIMATE: **50–300 ms** off the first ask; zero after.

## Request compression: rejected, on purpose

- Body is base64 JPEG: already compressed, +33% base64 overhead. Gzip
  would burn phone CPU for ~0 bytes and gateway has no decode path.
- Responses accept gzip (small JSON/SSE; negligible but free).
- Real fix if ever needed: binary multipart upload kills the +33%
  base64 tax — ESTIMATE 10–30 ms on vision asks, gateway change required.

## Retry only pre-token

- Non-stream ask: one retry on transport failure, never on HTTP error.
- Stream ask: one retry only before first token; after a token, errors
  propagate (no duplicate speech).
- ESTIMATE: saves a full failed-ask cycle, **seconds**, on transient
  Tailscale/BLE-adjacent drops; costs nothing on the happy path.

## Remaining fat (next layers)

1. Binary image upload (kill base64 +33%).
2. Capture at 480x360 on-glasses (kill phone re-encode).
3. HTTP/2 or persistent SSE control channel for status/warmup.
4. Pre-warm on Halo button-down, before capture completes.
