# Hardware latency simulation — Halo, iPhone, Apple Watch

> **Estimates only.** Nothing in this document is measured on Halo, iPhone,
> or Apple Watch hardware. It is a deterministic planning simulation whose
> constants must be replaced with device traces. Mock gateway numbers and
> these hardware estimates must never be presented as end-to-end glasses
> latency.

Run it:

```bash
python3 simulator/hardware_latency.py --trials 8000
python3 simulator/hardware_latency.py --scene busy --trials 8000
python3 simulator/hardware_latency.py --model-ttft-ms 1800 --decode-tokens-s 25
python3 simulator/hardware_latency.py --json
python3 simulator/hardware_latency.py --self-test
```

The simulator models button classification, BLE connection events and MTU,
JPEG size by resolution/quality/scene, capture/encode, phone image
downscaling in an isolate, HUD redraw/paging, WatchConnectivity relay and
token throttling, and iPhone TTS start. Model TTFT and decode rate are inputs
only; the GPU/model path is simulated elsewhere.

## Fastest safe configuration found

| Area | Recommendation | Why |
|---|---|---|
| General vision capture | **480×360, JPEG quality ~60** | Fastest setting passing the simulator's general-vision utility floor; estimated 30.2 KiB, capture+BLE p50 715 ms / p95 765 ms |
| OCR / REA capture | **640×480, JPEG quality ~60** | Keeps full sensor width for text/part detail while avoiding q72/q90 transfer cost; estimated 53.2 KiB, capture+BLE p50 1,164 ms / p95 1,227 ms |
| BLE | Negotiate the largest MTU available, target **≥247**; use **7.5–15 ms** connection interval during an ask and **≥4 packets/event** | Packets/event and interval dominate photo time; nominal PHY rate does not rescue a one-packet-per-event link |
| HUD geometry | Keep **26 chars × 6 lines + footer** | Fits the round display's safe chord; larger pages save almost no redraw time |
| HUD stream throttle | **80 ms**, coalescing/dropping stale frames | Estimated mid-stream update delay p50 90 / p95 142 ms vs 110 / 180 ms at current 120 ms |
| Watch token throttle | **100 ms** instead of current 150 ms | Saves exactly 50 ms of first-token delay in the current timer design |
| TTS | Warm the engine at bridge start; speak at the first clause of at least six words or first sentence, whichever completes first | Estimated first audio from first token p50 382 ms vs 543 ms waiting for a full sentence at 35 tok/s |
| Phone optimizer | Keep the current **≤512 KiB no-op gate** | Normal Halo frames avoid decode/re-encode; capture smaller on Halo instead of forcing every frame through the phone isolate |

These are configuration recommendations, not changes already applied to the
phone/Watch/glasses code.

## Baseline assumptions

The headline run used 8,000 trials per cell, a “typical” scene, and this BLE
baseline:

- ATT MTU 247, therefore 244-byte payloads
- 15 ms connection interval
- 4 packets per connection event
- 2M PHY, 88% efficiency, 1.5% packet retry estimate
- Effective throughput estimate: **55.9 KiB/s**
- Placeholder model input for end-to-end rows: 1,200 ms TTFT
- Placeholder decode input for TTS rows: 35 tokens/s

Current bridge settings reflected in the model: 640×480 capture, 26×6 HUD
pager plus footer, 120 ms HUD throttle, 150 ms Watch token throttle, and an
image optimizer that returns frames at or below 512 KiB untouched.

## BLE photo transfer dominates the hardware path

For an estimated 81.7 KiB 640×480 q72 JPEG:

| MTU | Interval | Packets/event | Effective KiB/s | Transfer p50 | Transfer p95 |
|---:|---:|---:|---:|---:|---:|
| 185 | 15 ms | 4 | 41.7 | 2,002 ms | 2,013 ms |
| 247 | 30 ms | 2 | 14.0 | 5,932 ms | 5,968 ms |
| 247 | 15 ms | 2 | 28.0 | 2,974 ms | 2,994 ms |
| 247 | 15 ms | 4 | 55.9 | 1,492 ms | 1,510 ms |
| 247 | 7.5 ms | 4 | 111.8 | 754 ms | 766 ms |
| 247 | 15 ms | 8 | 111.8 | 757 ms | 769 ms |
| 512 | 15 ms | 4 | 116.6 | 723 ms | 735 ms |

The catastrophic fallback is also modelled: MTU 23, 30 ms interval, and one
packet/event gives roughly 145 seconds for that frame. That is not a
prediction for Halo; it shows why verifying negotiated MTU and packets/event
with a BLE trace is the first hardware measurement to take.

Key consequence: moving from 2 to 4 packets/event at MTU 247/15 ms saves about
**1.48 seconds p50** on a q72 frame in this model. Moving from 4 to 8, or
halving the interval to 7.5 ms, saves about another **0.74 seconds**. Those
are larger wins than any HUD or Watch throttle change.

iOS/peripheral negotiation controls the real interval, MTU, PHY, and packets
per event; the app may request preferences but cannot simply dictate them.
Battery cost must be measured before holding a fast interval while idle. The
safe pattern is fast parameters during capture/ask, relaxed parameters when
idle if the stack permits.

## Capture resolution and JPEG quality

Baseline BLE, typical scene, capture+encode+BLE:

| Capture | Estimated JPEG | p50 | p95 | General utility* | OCR utility* |
|---|---:|---:|---:|---:|---:|
| 320×240 q60 | 13.8 KiB | 382 ms | 424 ms | 0.67 | 0.51 |
| 480×360 q50 | 21.8 KiB | 557 ms | 605 ms | 0.75 | 0.67 |
| **480×360 q60** | **30.2 KiB** | **715 ms** | **765 ms** | **0.81** | 0.72 |
| 512×384 q65 | 41.0 KiB | 913 ms | 967 ms | 0.86 | 0.79 |
| **640×480 q60** | **53.2 KiB** | **1,164 ms** | **1,227 ms** | **0.92** | **0.92** |
| 640×480 q72 | 81.7 KiB | 1,686 ms | 1,753 ms | 1.00 | 1.00 |
| 640×480 q90 | 165.7 KiB | 3,228 ms | 3,297 ms | 1.00 | 1.00 |

\* Utility is a relative constraint score invented for the simulator, not an
accuracy measurement. It prevents the optimizer from recommending a tiny,
unreadable frame merely because it is fast. Real utility must be scored with
the actual vision model on representative scenes, labels, boards, and text.

Scene entropy matters. At 2,000 trials/cell, 480×360 q60 capture+BLE was
p50 511 ms for a simple scene and 1,005 ms for a busy scene. The corresponding
640×480 q72 values were 1,138 ms and 2,502 ms. Smaller capture is therefore
also variance insurance.

Practical capture policy:

1. Default “what am I looking at?” asks: 480×360 q60.
2. OCR, REA, labels, part numbers, and small text: 640×480 q60 first.
3. Escalate to q72 only after an unreadable/uncertain result or an explicit
   detail request.
4. Avoid q90 for interactive asks; in the model it costs about 1.54 seconds
   more than q72 at 640×480 with no utility-score gain.

The Halo Lua currently forces resolution 640 and uses the quality supplied by
the phone capture settings. Supporting the policy above requires plumbing the
selected resolution through the capture message; that code change is outside
this simulation's write scope.

## Click latency

Estimated press-to-phone and press-to-HUD acknowledgement:

| Gesture | To phone p50/p95 | To HUD ack p50/p95 |
|---|---:|---:|
| Single, immediate classification | 55 / 79 ms | 94 / 122 ms |
| Single, waits to rule out double | 334 / 411 ms | 372 / 450 ms |
| Double | 419 / 529 ms | 457 / 566 ms |
| Long | 687 / 844 ms | 726 / 882 ms |

If single-click paging currently waits for double-click disambiguation, that
wait is worth roughly **278 ms p50** before the HUD acknowledgement. Possible
designs to test on hardware:

- Act on single click immediately and treat a following click as another
  single/double according to a carefully designed state machine.
- Move paging to tap/swipe-like input if Halo exposes a lower-latency event.
- Show an optimistic HUD state before classification completes.

Do not change gesture semantics blindly: immediate single-click action can
break double-click behaviour. Measure the actual Halo button event timing
first. Long-click threshold is also an estimate; it must remain safely below
the hardware power-off hold.

## HUD redraw, page size, and throttle

Estimated redraw time is nearly flat across page sizes because connection
wait, Lua drawing, and display refresh dominate the tiny text payload:

| Geometry | Chars/page | Redraw p50/p95 | Pages at 240 chars | Pages at 480 chars |
|---|---:|---:|---:|---:|
| 20×5 | 100 | 47 / 63 ms | 3 | 5 |
| 24×6 | 144 | 50 / 66 ms | 2 | 4 |
| **26×6** | **156** | **50 / 66 ms** | **2** | **4** |
| 26×7 | 182 | 52 / 69 ms | 2 | 3 |
| 30×7 | 210 | 52 / 69 ms | 2 | 3 |

30 chars/line is not recommended: the existing pager notes that 26 chars
keeps Dogica text inside the round display's safe chord. Saving a page is not
worth clipped text.

Mid-stream HUD update delay, excluding sentence-boundary forced renders:

| Throttle | Delay p50 | Delay p95 | Queue risk |
|---:|---:|---:|---|
| 40 ms | 70 ms | 104 ms | High |
| 60 ms | 80 ms | 123 ms | High |
| **80 ms** | **90 ms** | **142 ms** | Medium |
| 100 ms | 100 ms | 161 ms | Low |
| 120 ms current | 110 ms | 180 ms | Low |

80 ms is the fastest setting the model calls reasonably safe, provided the
bridge coalesces to the newest text and drops stale redraws instead of
queueing every frame. If redraws are strictly awaited/queued, 100 ms is the
safer choice and still saves about 10 ms median / 19 ms p95 versus 120 ms.

## WatchConnectivity relay

Reachable `sendMessage` relay estimate: **p50 38 ms / p95 104 ms / p99
159 ms** one way.

Queued `transferUserInfo` is not a latency path. The simulator's illustrative
queued distribution gives p50 4,579 ms / p95 20,056 ms, and real delivery can
take minutes when the phone app is unreachable or suspended. Interactive asks
should show “queued” honestly rather than pretending the Watch is live.

Current Watch token relay starts its timer on the first delta and flushes
after the full throttle, so first-token delay includes the entire throttle:

| Watch throttle | First token p50 | First token p95 | Max token messages / 4 s |
|---:|---:|---:|---:|
| 50 ms | 88 ms | 156 ms | 80 |
| 80 ms | 118 ms | 186 ms | 50 |
| **100 ms** | **138 ms** | **206 ms** | **40** |
| 150 ms current | 188 ms | 256 ms | 27 |
| 250 ms | 288 ms | 356 ms | 16 |

100 ms saves exactly 50 ms versus current settings while retaining useful
coalescing. An even better design is to flush the first token immediately,
then throttle subsequent deltas; that would remove the throttle from
first-token latency entirely while keeping message count bounded.

## Phone downscale isolate

Estimated optimizer cost:

| Path | p50 | p95 |
|---|---:|---:|
| Current 640×480 q72, ≤512 KiB no-op | <1 ms | <1 ms |
| Forced 640→480 q60 re-encode | 168 ms | 228 ms |
| Forced 640→512 q65 re-encode | 179 ms | 240 ms |
| Oversized 1920×1440→1024 q72 | 1,121 ms | 1,626 ms |

Forcing every Halo frame through the isolate would add roughly 170 ms median
before upload and would not recover the BLE time already spent transferring
the larger original. Capture at the target size on Halo. Keep the phone
optimizer as a guardrail for genuinely oversized frames.

## iPhone TTS start

At a placeholder 35 tokens/s decode rate and a warm TTS engine, time from
first model token to first audible speech:

| Strategy | p50 | p95 |
|---|---:|---:|
| First five words | 279 ms | 404 ms |
| **First clause** | **382 ms** | **522 ms** |
| First sentence, current | 543 ms | 730 ms |
| Full answer | 2,850 ms | 3,759 ms |

TTS start alone is estimated at p50 86 ms warm versus 418 ms cold, with cold
p95 above 1.2 seconds. Warm the engine/voice/audio route when the bridge
starts and after route changes. First-clause speech saves about **161 ms p50**
versus first-sentence speech in this model; five-word fragments are faster
still but risk unnatural prosody and speaking a fragment whose meaning is
reversed by the rest of the sentence.

## End-to-end hardware illustration

With placeholder 1,200 ms model TTFT included:

| Path | p50 | p95 |
|---|---:|---:|
| Long-click → first HUD token, 640×480 q72 | 3,628 ms | 3,796 ms |
| Long-click → first HUD token, **480×360 q60** | **2,655 ms** | **2,816 ms** |
| Long-click → first HUD token, 512×384 q65 | 2,854 ms | 3,018 ms |
| Watch look → first Watch token, 480×360 q60 | 2,845 ms | 3,025 ms |
| Single click → HUD acknowledgement | 94 ms | 122 ms |

Changing only capture from 640×480 q72 to 480×360 q60 saves an estimated
**973 ms p50 / 980 ms p95** before the model sees the image. BLE parameter
improvement can save another roughly 0.74–1.48 seconds on larger frames if
the real link is currently event-starved.

## What to measure on real hardware

Replace estimates in this order:

1. Negotiated MTU, PHY, connection interval, packets/event, retry rate, and
   actual JPEG byte sizes for simple/typical/busy scenes.
2. Button press → BLE event → phone handler → HUD acknowledgement for
   single, double, and long clicks.
3. Capture command → first photo byte → last photo byte on iPhone.
4. HUD send → Lua draw complete → visible refresh, including whether writes
   queue or coalesce.
5. Watch reachable relay, first-token relay, and queued delivery behaviour.
6. Cold/warm TTS first-audio time on speaker, AirPods, and Halo audio routes.
7. Vision accuracy at 480×360 q60 versus 640×480 q60/q72 for general, OCR,
   and REA tasks.

Until those traces exist, the honest claim is narrow: the model identifies
photo bytes and BLE event throughput as the dominant hardware levers, with
capture policy worth about a second and BLE event parameters potentially
worth another second or more. HUD, Watch, and TTS tuning are worthwhile
tens-to-hundreds of milliseconds, not substitutes for fixing the photo path.
