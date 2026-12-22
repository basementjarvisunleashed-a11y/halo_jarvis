# Jarvis HUD (glasses-side Lua)

`frame_app.lua` is the on-glasses app for Brilliant Labs Halo (Frame
fallback included). It is uploaded automatically by the phone bridge
(`apps/phone_bridge`) every time the app connects and starts — you do
not install it separately.

It is adapted from the official `vision_api` example's `frame_app.lua`
in the vendored Brilliant SDK (commit `8825583`), keeping the proven
message protocol and adding a Jarvis HUD layout (header, text inside
the 256x256 round display, "Looking..." capture state).

## Protocol (single-byte codes, must match phone side)

Phone -> glasses:

| Code | Message | Meaning |
|---|---|---|
| `0x0a` | TxPlainText | Draw HUD page (newline-separated lines) |
| `0x0d` | TxCaptureSettings | Capture photo and stream it back |
| `0x0e` / `0x0f` | exposure settings | Frame only; ignored on Halo |
| `0x10` | TxCode | Tap subscribe on/off (Frame) |
| `0x11` | TxCode | Click subscribe on/off (Halo) |

Glasses -> phone: `0x09` tap, `0x0b` click (1 single, 2 double, 3 long),
`0x0c` battery, photo stream (via `camera.min.lua`).

Dependencies are the SDK's minified Lua libs (`data.min`, `battery.min`,
`camera.min`, `code.min`, `plain_text.min`), declared as assets in the
phone app's `pubspec.yaml` and uploaded alongside this file.

## Controls

- Long-click (under ~2s; longer powers Halo off): photo ask
- Single click: next HUD page
- Double click: previous HUD page

## Standalone / emulator use

The same file is the phone app's `assets/frame_app.lua` (keep the two
copies identical). For hardware-free iteration, the SDK's
`halo-emulator` can run device-side Lua; the full loop still needs the
phone bridge for BLE + gateway. Not tested on physical Halo yet —
no glasses in hand at time of writing.

## REA mode

Phone control strings `REA:ON` / `REA:OFF` switch the HUD to
reverse-engineering assistant mode: amber "JARVIS REA" header,
"REA capture..." state, TARGET / FINDINGS / NEXT pages paged by
click / double-click, long-click captures for REA. Safety law and
prompt contract: `docs/rea-mode.md`. Proof:
`python3 simulator/rea_scenarios.py`.
