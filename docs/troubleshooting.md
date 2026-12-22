# Troubleshooting — symptom → cause → fix

Find your symptom. Fixes are ordered cheapest-first. When in doubt,
prove each link separately: gateway health page, then phone browser,
then app, then glasses. Setup context: [getting-started.md](getting-started.md).

## Quick health checks (do these first)

1. On the home computer: open `http://127.0.0.1:8765/health`.
   Reply `{"ok": true, ...}` = gateway alive.
2. On the phone (Tailscale connected): open
   `https://your-computer.your-tailnet.ts.net:8443/health`.
   Same reply = private path alive.
3. In Unsloth: a model is loaded and the API key exists
   (Settings → API).

Whichever check fails first is where your problem lives.

## Glasses and Bluetooth

| Symptom | Likely cause | Fix |
|---|---|---|
| Glasses never appear / won't pair | Noa (or another Halo app) still owns Bluetooth | Close/disconnect Noa fully, then pair in the Jarvis bridge |
| Pairing worked yesterday, fails today | iPad or second phone grabbed the glasses | Disconnect the other device; only one bridge owns Halo at a time |
| Connects, then drops when phone locks | iOS background Bluetooth limits; app killed by OS | Keep the bridge app in the foreground for asks; disable aggressive battery saving for it; this is a known platform constraint, not your fault |
| HUD blank / no ready page | Glasses asleep, flat battery, or Lua app not pushed | Charge, wake with the button, reconnect from the app |
| Button clicks do nothing | Bridge app not connected, or click subscription lost after reconnect | Reconnect in the app; check the app shows Halo connected before clicking |
| Photo ask never returns a photo | Camera capture failed or BLE transfer stalled | Move phone closer, retry; check glasses battery; bright light helps the small camera |
| Display blurry | Focus adjustment / fit | Adjust the display focus; reseat the glasses; prescription inserts if you wear glasses |

## Phone app and pairing

| Symptom | Likely cause | Fix |
|---|---|---|
| "Pairing code not accepted" (401) | Wrong code typed | Re-check the 8 digits; codes are exact, no spaces |
| "Pairing closed" (403) | Code already used, or gateway started without one | Restart the gateway with a fresh `HALO_PAIRING_CODE`, then pair. One code = one device |
| Pairing the iPad fails after iPhone worked | Single-use code already spent | Expected. Restart gateway with a new code for the second device |
| "Check gateway" fails, health page works in phone browser | Wrong address typed in app (http vs https, missing `:8443`, trailing path) | Address must be exactly `https://your-computer.your-tailnet.ts.net:8443` |
| App worked, now unauthorized (401) on asks | Gateway token rotated/reinstalled; phone holds the old one | Re-pair with a fresh code |
| iOS app stops launching after a week | Free Apple ID 7-day signing expiry | Re-run from Xcode, or move to TestFlight (paid Developer account, 90-day builds) |
| Build error mentioning a plugin (`speech_to_text`, `flutter_tts`, `flutter_secure_storage`, `image`) | Plugin version drift on first `flutter pub get` | `flutter pub upgrade`, check the plugin's changelog for API changes, adjust the call site; this is the known first-compile risk |
| Xcode signing errors | Team/bundle ID not set, or bundle ID taken | Set your team and a unique bundle ID on every target (iPhone + Watch) |
| Watch app installs but shows unreachable | iPhone app not running / WatchConnectivity session inactive | Open the bridge app on the iPhone once; keep phone nearby; asks queue and send when reachable |
| Android won't scan for glasses | Missing Bluetooth/location permission | Grant both; Android requires location permission for BLE scans on many versions |

## Gateway and Tailscale

| Symptom | Likely cause | Fix |
|---|---|---|
| `127.0.0.1:8765/health` fails on the computer | Gateway not running | Windows: check the `HaloJarvisGateway` scheduled task and logs. Mac/Linux/Docker: restart `run_gateway.py` and read its console output |
| Health works on computer, phone browser can't load it | Tailscale off on phone, wrong account, or Serve not configured | Same Tailscale account everywhere; run the Serve step again; `tailscale serve status` should show HTTPS 8443 → 127.0.0.1:8765 |
| Serve step fails / certificate errors | MagicDNS or HTTPS certificates not enabled for the tailnet | Enable both in the Tailscale admin console, then re-run |
| Scripts refuse: "Funnel detected" | Something on the machine is Funnel-exposed | Never Funnel the gateway. Remove the Funnel entry for the gateway port; other services' Funnel entries are left alone by current scripts |
| Works at home, fails away | Phone Tailscale disconnected, or home computer asleep/off | Reconnect Tailscale; set the computer to stay awake while serving (plugged in, sleep off) |
| Everything works but slowly, streaming stutters | Tailscale relay (DERP) instead of direct connection | Check `tailscale status`/ping diagnostics for "relay"; fix NAT/UDP on the home router if you can; relay adds 50–200 ms per round trip |
| Gateway starts then exits (Windows) | Secrets decrypt failure, Python missing, or port taken | Read the gateway log in the install folder; re-run preflight; the installer detects Unsloth's bundled Python if system Python is only the Microsoft Store stub |
| Port 8765 already in use | Another gateway copy still running | Stop the old process/task before starting a new one |

## Model and answers

| Symptom | Likely cause | Fix |
|---|---|---|
| Asks fail with model/upstream errors | Unsloth closed, no model loaded, or wrong API key/port | Open Unsloth, load a model, confirm key in Settings → API and base URL `http://127.0.0.1:8888/v1` (or your actual port) |
| Text works, photo ask fails or ignores the image | Loaded model is text-only | Load a vision-capable model with its vision projector |
| Answers are canned "mock" text | Gateway still in mock mode (`HALO_MOCK_MODEL=1`) | Restart the gateway without mock mode; mock proves wiring only |
| First answer very slow, later ones fine | Model loading / cold cache | Normal. Use the app after gateway warmup; keep the model loaded |
| Every answer slow (10s+) | Model too big for the GPU, GPU busy with other work, or very long answers | Smaller/faster quantized model; close other GPU jobs; ask shorter questions; see [latency.md](latency.md) |
| Answers cut off mid-sentence | Answer length cap reached | Expected for glasses-length replies; ask "continue" or request detail explicitly |
| Answer confidently wrong | Local models hallucinate, especially small ones | Verify anything important; bigger model helps; Jarvis never claims actions happened without tool proof |
| 429 / "too many requests" during testing | Gateway rate limit (default 120/min) | Pace test scripts; normal glasses use never hits this |

## Still stuck?

1. Re-run the three health checks at the top and note exactly which
   one fails.
2. Read the gateway log (Windows install folder, or the terminal running
   `run_gateway.py`).
3. Check [STATUS.md](STATUS.md) — your issue may be a known gap with a
   planned fix rather than your setup.
4. Open a GitHub issue with: symptom, which health check fails, gateway
   log lines, phone/OS, model name. **Never paste tokens, API keys,
   pairing codes, or your tailnet name into an issue.**
