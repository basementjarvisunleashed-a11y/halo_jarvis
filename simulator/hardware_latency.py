#!/usr/bin/env python3
"""Hardware latency simulator for Halo + iPhone + Apple Watch.

This is a planning model, not a measurement.  It estimates the parts of the
loop that happen before/after the Acer model:

* Halo button classification and BLE click delivery
* JPEG capture/encode and BLE photo transfer at several MTUs
* phone-side image downscale in a Dart isolate
* HUD text transfer/redraw and paging
* WatchConnectivity reachable/queued relay and token throttling
* iPhone TTS start after sentence/clause streaming

Every distribution below is an explicit estimate.  Replace the constants with
device traces when Halo/iPhone/Watch hardware is available; do not present
these numbers as measured glasses latency.

Examples:
    python3 simulator/hardware_latency.py
    python3 simulator/hardware_latency.py --trials 20000 --json
    python3 simulator/hardware_latency.py --scene busy --model-ttft-ms 1800
"""

from __future__ import annotations

import argparse
import json
import math
import random
import statistics
from dataclasses import asdict, dataclass
from typing import Iterable


# ---------------------------------------------------------------------------
# Estimate constants.  Units are milliseconds unless the name says otherwise.
# ---------------------------------------------------------------------------

# JPEG bytes/pixel for a typical detailed scene.  These are deliberately
# labelled estimates: actual Halo encoder quality semantics and scene entropy
# must be measured from captured files.
JPEG_BYTES_PER_PIXEL = {
    40: 0.085,
    50: 0.125,
    60: 0.175,
    65: 0.210,
    72: 0.270,
    80: 0.360,
    90: 0.550,
}
SCENE_COMPLEXITY = {"simple": 0.62, "typical": 1.00, "busy": 1.55}

# Current bridge settings found in the repository.
CURRENT = {
    "capture_width": 640,
    "capture_height": 480,
    "hud_chars_per_line": 26,
    "hud_lines_per_page": 6,       # plus footer; Lua draws at most 7 lines
    "hud_throttle_ms": 120,
    "watch_token_throttle_ms": 150,
    "optimizer_max_bytes": 512 * 1024,
    "optimizer_max_width": 1024,
    "optimizer_quality": 72,
}


@dataclass(frozen=True)
class BleLink:
    """A BLE connection estimate.

    ``mtu`` is the negotiated ATT MTU.  A notification/write payload is
    modelled as MTU-3.  ``packets_per_event`` is the number of ATT packets
    the peripheral/central actually move per connection event; in practice
    this is often more important than the nominal 1M/2M PHY rate.
    """

    mtu: int = 247
    connection_interval_ms: float = 15.0
    packets_per_event: int = 4
    phy_mbps: float = 2.0
    efficiency: float = 0.88
    retry_rate: float = 0.015

    @property
    def payload_bytes(self) -> int:
        return max(1, self.mtu - 3)

    @property
    def event_limited_kib_s(self) -> float:
        return (
            self.payload_bytes
            * self.packets_per_event
            * self.efficiency
            / (self.connection_interval_ms / 1000.0)
            / 1024.0
        )

    @property
    def phy_limited_kib_s(self) -> float:
        # Rough payload ceiling after link-layer/ATT overhead.  The event
        # limit normally binds first for small MTU / few packets per event.
        return self.phy_mbps * 1_000_000 / 8 / 1024 * 0.72

    @property
    def effective_kib_s(self) -> float:
        return min(self.event_limited_kib_s, self.phy_limited_kib_s)


@dataclass
class Summary:
    p50: float
    p95: float
    p99: float
    mean: float

    @classmethod
    def from_samples(cls, samples: Iterable[float]) -> "Summary":
        values = sorted(samples)
        if not values:
            raise ValueError("cannot summarise an empty sample set")

        def pct(q: float) -> float:
            pos = (len(values) - 1) * q
            lo = math.floor(pos)
            hi = math.ceil(pos)
            if lo == hi:
                return values[lo]
            return values[lo] * (hi - pos) + values[hi] * (pos - lo)

        return cls(pct(0.50), pct(0.95), pct(0.99), statistics.fmean(values))

    def rounded(self, digits: int = 1) -> dict[str, float]:
        return {k: round(v, digits) for k, v in asdict(self).items()}


class Estimator:
    def __init__(self, seed: int = 22) -> None:
        self.rng = random.Random(seed)

    def tri(self, lo: float, mode: float, hi: float) -> float:
        return self.rng.triangular(lo, hi, mode)

    def lognormal_ms(self, median: float, sigma: float, cap: float) -> float:
        return min(cap, self.rng.lognormvariate(math.log(median), sigma))

    # -- image size / capture ------------------------------------------------

    @staticmethod
    def jpeg_bytes(width: int, height: int, quality: int, scene: str) -> int:
        # Interpolate if a caller asks for a quality not in the table.
        points = sorted(JPEG_BYTES_PER_PIXEL.items())
        if quality <= points[0][0]:
            bpp = points[0][1]
        elif quality >= points[-1][0]:
            bpp = points[-1][1]
        else:
            bpp = points[-1][1]
            for (q0, b0), (q1, b1) in zip(points, points[1:]):
                if q0 <= quality <= q1:
                    bpp = b0 + (b1 - b0) * (quality - q0) / (q1 - q0)
                    break
        return int(700 + width * height * bpp * SCENE_COMPLEXITY[scene])

    def capture_encode_ms(self, width: int, height: int, quality: int) -> float:
        megapixels = width * height / 1_000_000
        # Sensor readout + ISP/JPEG encode estimate.  Quality has a smaller
        # effect than pixel count; transfer size is where quality dominates.
        base = 55 + 260 * megapixels + 0.55 * quality
        return self.tri(base * 0.72, base, base * 1.65)

    # -- BLE -----------------------------------------------------------------

    def ble_transfer_ms(self, nbytes: int, link: BleLink, *, setup: bool = True) -> float:
        packets = math.ceil(nbytes / link.payload_bytes)
        # Retransmissions add whole packets/events, not a smooth percentage.
        retries = 0
        # Binomial approximation is plenty for a planning simulator.
        expected_retries = packets * link.retry_rate
        retries = int(expected_retries)
        if self.rng.random() < expected_retries - retries:
            retries += 1
        events = math.ceil((packets + retries) / link.packets_per_event)
        # The first event is accounted for by the wait below; subsequent
        # events are spaced by the connection interval.  Counting
        # events*interval plus a separate wait would double-count it,
        # especially for one-packet HUD text.
        event_time = max(0, events - 1) * link.connection_interval_ms
        phy_time = nbytes / (link.phy_limited_kib_s * 1024) * 1000
        transfer = max(event_time, phy_time) / link.efficiency
        # First packet waits for a connection event; stack scheduling jitter.
        wait = self.rng.uniform(0, link.connection_interval_ms)
        jitter = self.lognormal_ms(4, 0.55, 45)
        return (self.tri(4, 9, 24) if setup else 0) + wait + transfer + jitter

    def click_ms(self, kind: str, link: BleLink) -> float:
        """Button press to iPhone handler, excluding HUD acknowledgement."""
        if kind == "single_immediate":
            classify = self.tri(18, 32, 70)       # debounce only
        elif kind == "single_disambiguated":
            classify = self.tri(230, 300, 430)    # waits to rule out double
        elif kind == "double":
            classify = self.tri(280, 380, 560)
        elif kind == "long":
            classify = self.tri(480, 650, 900)    # must remain below power-off
        else:
            raise ValueError(f"unknown click kind: {kind}")
        ble_event = self.rng.uniform(0, link.connection_interval_ms)
        phone_stack = self.lognormal_ms(7, 0.65, 80)
        return classify + ble_event + phone_stack

    def hud_redraw_ms(self, chars: int, lines: int, link: BleLink) -> float:
        # TxPlainText is small; cost is connection-event wait + phone stack +
        # Lua parse/text drawing + display refresh, not raw byte throughput.
        payload = chars + lines + 8
        ble = self.ble_transfer_ms(payload, link, setup=False)
        lua_draw = self.tri(5 + 1.1 * lines, 10 + 1.8 * lines, 24 + 3.2 * lines)
        refresh = self.tri(4, 9, 22)
        return ble + lua_draw + refresh

    # -- phone image optimizer ----------------------------------------------

    def downscale_isolate_ms(
        self,
        source_bytes: int,
        source_width: int,
        source_height: int,
        target_width: int,
        quality: int,
    ) -> float:
        """Current optimizer: no-op at <=512 KiB; isolate only above gate."""
        if source_bytes <= CURRENT["optimizer_max_bytes"]:
            return self.tri(0.01, 0.05, 0.30)  # length check only
        if target_width >= source_width:
            target_height = source_height
        else:
            target_height = round(source_height * target_width / source_width)
        src_mp = source_width * source_height / 1_000_000
        dst_mp = target_width * target_height / 1_000_000
        spawn_copy = self.tri(4, 9, 28) + source_bytes / (180 * 1024)  # ms-ish copy
        decode = self.tri(35, 75, 170) * max(0.25, src_mp / 0.307)
        resize = self.tri(12, 30, 85) * max(0.2, dst_mp / 0.307)
        encode = self.tri(18, 42, 115) * max(0.2, dst_mp / 0.307) * (0.75 + quality / 160)
        return spawn_copy + decode + resize + encode

    def forced_reencode_ms(
        self, source_width: int, source_height: int, target_width: int, quality: int
    ) -> float:
        """What forcing every Halo frame through the isolate would cost."""
        # Bypass the current byte gate by pretending the source is oversized.
        return self.downscale_isolate_ms(
            CURRENT["optimizer_max_bytes"] + 1,
            source_width,
            source_height,
            target_width,
            quality,
        )

    # -- WatchConnectivity ----------------------------------------------------

    def watch_relay_ms(self, reachable: bool = True) -> float:
        if reachable:
            # sendMessage while both apps are awake/reachable.
            return self.lognormal_ms(38, 0.62, 420)
        # transferUserInfo is a queue, not a latency channel.  This sample is
        # only a lower-tail illustration; real delay can be minutes.
        return self.lognormal_ms(4500, 0.9, 120_000)

    @staticmethod
    def watch_token_delay_ms(throttle_ms: float) -> float:
        # Current WatchTokenRelay starts a timer on the first delta and
        # flushes after the full interval, so first-token delay is the
        # throttle itself (plus relay), not throttle/2.
        return throttle_ms

    # -- TTS ------------------------------------------------------------------

    def tts_start_ms(self, *, warm: bool = True, route_change: bool = False) -> float:
        if warm:
            start = self.lognormal_ms(85, 0.55, 420)
        else:
            start = self.lognormal_ms(420, 0.65, 1800)
        if route_change:
            start += self.tri(80, 190, 520)
        return start

    def speech_ready_ms(
        self,
        strategy: str,
        *,
        decode_tokens_s: float,
        warm_tts: bool = True,
    ) -> float:
        """Time from first model token to first audible speech (estimate)."""
        if strategy == "first_sentence":
            words = self.tri(7, 11, 18)
        elif strategy == "first_clause":
            words = self.tri(5, 7, 11)
        elif strategy == "first_five_words":
            words = 5
        elif strategy == "full_answer":
            words = self.tri(45, 70, 110)
        else:
            raise ValueError(strategy)
        # Roughly 1.3 model tokens per English word.
        generate = words * 1.3 / decode_tokens_s * 1000
        detect = self.tri(1, 4, 18)
        return generate + detect + self.tts_start_ms(warm=warm_tts)


def samples(fn, trials: int) -> Summary:
    return Summary.from_samples(fn() for _ in range(trials))


def vision_utility(width: int, quality: int, task: str) -> float:
    """Relative usefulness score, 0..1, for constraint checking only."""
    resolution = min(1.0, (width / 640) ** (0.85 if task == "ocr" else 0.45))
    quality_factor = min(1.0, 0.52 + quality / 150)
    return resolution * quality_factor


def build_report(args: argparse.Namespace) -> dict:
    est = Estimator(args.seed)
    trials = args.trials
    scene = args.scene
    baseline_link = BleLink()
    report: dict = {
        "label": "ESTIMATES ONLY - not measured on Halo/iPhone/Watch hardware",
        "assumptions": {
            "scene": scene,
            "trials_per_cell": trials,
            "seed": args.seed,
            "current_bridge": CURRENT,
            "baseline_ble": {
                **asdict(baseline_link),
                "payload_bytes": baseline_link.payload_bytes,
                "effective_kib_s": round(baseline_link.effective_kib_s, 1),
            },
            "model_ttft_ms_input": args.model_ttft_ms,
            "model_decode_tokens_s_input": args.decode_tokens_s,
        },
    }

    # BLE link sensitivity for a representative 640x480 q72 frame.
    frame_bytes = est.jpeg_bytes(640, 480, 72, scene)
    report["ble_photo_transfer_640x480_q72"] = {
        "estimated_jpeg_kib": round(frame_bytes / 1024, 1),
        "links": [],
    }
    for mtu in (23, 185, 247, 512):
        for interval in (7.5, 15, 30, 45):
            for packets in (1, 2, 4, 8):
                link = BleLink(mtu, interval, packets)
                s = samples(lambda link=link: est.ble_transfer_ms(frame_bytes, link), trials)
                report["ble_photo_transfer_640x480_q72"]["links"].append(
                    {
                        "mtu": mtu,
                        "interval_ms": interval,
                        "packets_per_event": packets,
                        "effective_kib_s": round(link.effective_kib_s, 1),
                        "transfer_ms": s.rounded(),
                    }
                )

    # Capture settings: size, capture/encode, BLE, and utility.
    capture_rows = []
    for width, height in ((320, 240), (480, 360), (512, 384), (640, 480)):
        for quality in (40, 50, 60, 65, 72, 80, 90):
            nbytes = est.jpeg_bytes(width, height, quality, scene)
            total = samples(
                lambda w=width, h=height, q=quality, n=nbytes: (
                    est.capture_encode_ms(w, h, q)
                    + est.ble_transfer_ms(n, baseline_link)
                ),
                trials,
            )
            capture_rows.append(
                {
                    "resolution": f"{width}x{height}",
                    "quality": quality,
                    "estimated_jpeg_kib": round(nbytes / 1024, 1),
                    "capture_plus_ble_ms": total.rounded(),
                    "general_utility": round(vision_utility(width, quality, "general"), 3),
                    "ocr_utility": round(vision_utility(width, quality, "ocr"), 3),
                }
            )
    report["capture_settings_baseline_ble"] = capture_rows

    # Click and HUD acknowledgement.
    report["click_to_phone_ms"] = {
        kind: samples(lambda kind=kind: est.click_ms(kind, baseline_link), trials).rounded()
        for kind in ("single_immediate", "single_disambiguated", "double", "long")
    }
    report["click_to_hud_ack_ms"] = {
        kind: samples(
            lambda kind=kind: est.click_ms(kind, baseline_link)
            + est.hud_redraw_ms(18, 1, baseline_link),
            trials,
        ).rounded()
        for kind in ("single_immediate", "single_disambiguated", "double", "long")
    }

    # HUD page geometry.  30 chars is included as a warning case: it may not
    # fit the round display's safe chord even if it is faster to page through.
    hud_rows = []
    for chars, lines in ((20, 5), (24, 6), (26, 6), (26, 7), (30, 7)):
        page_chars = chars * lines
        redraw = samples(
            lambda c=page_chars, l=lines: est.hud_redraw_ms(c, l, baseline_link), trials
        )
        hud_rows.append(
            {
                "chars_per_line": chars,
                "lines_per_page": lines,
                "chars_per_page": page_chars,
                "redraw_ms": redraw.rounded(),
                "pages_for_240_chars": math.ceil(240 / page_chars),
                "pages_for_480_chars": math.ceil(480 / page_chars),
                "safe_chord": chars <= 26,
            }
        )
    report["hud_pages"] = hud_rows

    # HUD token throttle: perceived delay to a mid-stream update and number
    # of BLE redraws during a four-second token stream.  Sentence boundaries
    # already force a render in current code, so this is the non-boundary path.
    throttle_rows = []
    for throttle in (0, 40, 60, 80, 100, 120, 180, 250):
        redraw = samples(lambda: est.hud_redraw_ms(156, 6, baseline_link), trials)
        # A token arriving uniformly inside a throttle window waits half the
        # window on average, then pays redraw.  First token can render at once
        # in current code because lastHudMs starts far in the past.
        perceived_p50 = throttle / 2 + redraw.p50
        perceived_p95 = throttle * 0.95 + redraw.p95
        throttle_rows.append(
            {
                "throttle_ms": throttle,
                "midstream_update_delay_p50_ms": round(perceived_p50, 1),
                "midstream_update_delay_p95_ms": round(perceived_p95, 1),
                "max_redraws_per_4s_stream": math.ceil(4000 / max(1, throttle)) if throttle else None,
                "queue_risk": (
                    "high" if throttle < redraw.p95 else
                    "medium" if throttle < redraw.p95 * 1.5 else "low"
                ),
            }
        )
    report["hud_throttles"] = throttle_rows

    # Watch relay and token throttle.
    report["watch_relay_ms"] = {
        "reachable_send_message": samples(lambda: est.watch_relay_ms(True), trials).rounded(),
        "queued_transfer_user_info_illustrative": samples(
            lambda: est.watch_relay_ms(False), trials
        ).rounded(),
    }
    watch_rows = []
    reachable = samples(lambda: est.watch_relay_ms(True), trials)
    for throttle in (0, 50, 80, 100, 150, 250):
        watch_rows.append(
            {
                "throttle_ms": throttle,
                "first_token_extra_delay_ms": throttle,
                "first_token_total_p50_ms": round(throttle + reachable.p50, 1),
                "first_token_total_p95_ms": round(throttle + reachable.p95, 1),
                "max_token_messages_per_4s_stream": (
                    math.ceil(4000 / throttle) if throttle else None
                ),
            }
        )
    report["watch_token_throttles"] = watch_rows

    # Phone optimizer.
    report["image_optimizer_ms"] = {
        "current_640x480_q72_noop": samples(
            lambda: est.downscale_isolate_ms(frame_bytes, 640, 480, 1024, 72), trials
        ).rounded(),
        "forced_640_to_480_q60": samples(
            lambda: est.forced_reencode_ms(640, 480, 480, 60), trials
        ).rounded(),
        "forced_640_to_512_q65": samples(
            lambda: est.forced_reencode_ms(640, 480, 512, 65), trials
        ).rounded(),
        "oversized_1920x1440_to_1024_q72": samples(
            lambda: est.downscale_isolate_ms(900 * 1024, 1920, 1440, 1024, 72), trials
        ).rounded(),
    }

    # TTS strategies, measured from first model token.
    report["tts_from_first_token_ms"] = {
        strategy: samples(
            lambda strategy=strategy: est.speech_ready_ms(
                strategy, decode_tokens_s=args.decode_tokens_s, warm_tts=True
            ),
            trials,
        ).rounded()
        for strategy in ("first_five_words", "first_clause", "first_sentence", "full_answer")
    }
    report["tts_start_only_ms"] = {
        "warm": samples(lambda: est.tts_start_ms(warm=True), trials).rounded(),
        "cold": samples(lambda: est.tts_start_ms(warm=False), trials).rounded(),
        "warm_route_change": samples(
            lambda: est.tts_start_ms(warm=True, route_change=True), trials
        ).rounded(),
    }

    # End-to-end hardware portions.  Model TTFT/decode are inputs, not claims.
    def photo_path(width: int, height: int, quality: int, *, watch: bool = False) -> float:
        nbytes = est.jpeg_bytes(width, height, quality, scene)
        total = est.click_ms("long", baseline_link)
        if watch:
            total += est.watch_relay_ms(True)  # ask reaches iPhone
        total += est.capture_encode_ms(width, height, quality)
        total += est.ble_transfer_ms(nbytes, baseline_link)
        total += est.downscale_isolate_ms(nbytes, width, height, 1024, 72)
        total += args.model_ttft_ms
        total += est.hud_redraw_ms(156, 6, baseline_link)
        if watch:
            total += est.watch_token_delay_ms(100) + est.watch_relay_ms(True)
        return total

    report["end_to_end_estimate_ms"] = {
        "photo_640x480_q72_click_to_first_hud_token": samples(
            lambda: photo_path(640, 480, 72), trials
        ).rounded(),
        "photo_480x360_q60_click_to_first_hud_token": samples(
            lambda: photo_path(480, 360, 60), trials
        ).rounded(),
        "photo_512x384_q65_click_to_first_hud_token": samples(
            lambda: photo_path(512, 384, 65), trials
        ).rounded(),
        "watch_look_480x360_q60_to_first_watch_token": samples(
            lambda: photo_path(480, 360, 60, watch=True), trials
        ).rounded(),
        "text_click_to_hud_ack": samples(
            lambda: est.click_ms("single_immediate", baseline_link)
            + est.hud_redraw_ms(18, 1, baseline_link),
            trials,
        ).rounded(),
    }

    # Constrained recommendation search.  "Safe" means utility floors, not
    # merely the smallest/fastest image.
    candidates = []
    for row in capture_rows:
        if row["general_utility"] >= 0.80:
            candidates.append(("general", row))
        if row["ocr_utility"] >= 0.88:
            candidates.append(("ocr_rea", row))
    recommendations = {}
    for task in ("general", "ocr_rea"):
        rows = [r for name, r in candidates if name == task]
        best = min(rows, key=lambda r: r["capture_plus_ble_ms"]["p95"])
        recommendations[task] = best
    report["recommendations"] = {
        "capture_general": recommendations["general"],
        "capture_ocr_rea": recommendations["ocr_rea"],
        "ble": {
            "request_mtu": "largest negotiated, target >=247; 512 if stack/peripheral allow",
            "connection_interval_ms": "7.5-15 during capture/ask; relax when idle for battery",
            "packets_per_event": ">=4; verify with BLE trace, this dominates photo time",
            "phy": "2M if both sides support it; do not sacrifice packets/event for PHY",
        },
        "hud": {
            "geometry": "26 chars x 6 lines + footer (current safe chord)",
            "throttle_ms": 80,
            "why": "saves ~20 ms median / ~38 ms p95 vs 120 ms in this model; coalesce/drop stale HUD frames rather than queueing every redraw",
        },
        "watch": {
            "token_throttle_ms": 100,
            "why": "saves exactly 50 ms first-token delay vs current 150 ms; still coalesces a 4 s stream to <=40 token messages",
        },
        "tts": {
            "strategy": "warm engine at bridge start; speak first clause >=6 words or first sentence, whichever completes first",
            "avoid": "five-word fragments as the default (prosody/false-start risk)",
        },
        "optimizer": "keep current <=512 KiB no-op gate; capture smaller on Halo instead of forcing phone re-encode",
    }
    return report


def fmt(summary: dict) -> str:
    return f"p50 {summary['p50']:.0f} / p95 {summary['p95']:.0f} / p99 {summary['p99']:.0f} ms"


def print_report(report: dict) -> None:
    print(report["label"])
    a = report["assumptions"]
    print(
        f"scene={a['scene']} trials/cell={a['trials_per_cell']} "
        f"baseline BLE MTU {a['baseline_ble']['mtu']}, "
        f"{a['baseline_ble']['connection_interval_ms']} ms, "
        f"{a['baseline_ble']['packets_per_event']} pkt/event, "
        f"~{a['baseline_ble']['effective_kib_s']} KiB/s"
    )

    print("\nBLE photo transfer, 640x480 q72 "
          f"(~{report['ble_photo_transfer_640x480_q72']['estimated_jpeg_kib']} KiB JPEG)")
    wanted = {
        (23, 30, 1), (185, 15, 4), (247, 30, 2), (247, 15, 2),
        (247, 15, 4), (247, 7.5, 4), (247, 15, 8), (512, 15, 4),
    }
    for row in report["ble_photo_transfer_640x480_q72"]["links"]:
        key = (row["mtu"], row["interval_ms"], row["packets_per_event"])
        if key in wanted:
            print(
                f"  MTU {row['mtu']:>3}  {row['interval_ms']:>4} ms  "
                f"{row['packets_per_event']} pkt/ev  {row['effective_kib_s']:>6} KiB/s  "
                f"{fmt(row['transfer_ms'])}"
            )

    print("\nCapture + BLE by setting (baseline BLE)")
    for row in report["capture_settings_baseline_ble"]:
        if row["quality"] in (50, 60, 65, 72, 90):
            print(
                f"  {row['resolution']:>7} q{row['quality']:<2} "
                f"{row['estimated_jpeg_kib']:>6} KiB  {fmt(row['capture_plus_ble_ms'])}  "
                f"utility general {row['general_utility']:.2f} OCR {row['ocr_utility']:.2f}"
            )

    print("\nClick -> phone / click -> HUD ack")
    for kind in report["click_to_phone_ms"]:
        print(
            f"  {kind:<24} phone {fmt(report['click_to_phone_ms'][kind])}; "
            f"HUD ack {fmt(report['click_to_hud_ack_ms'][kind])}"
        )

    print("\nHUD pages")
    for row in report["hud_pages"]:
        print(
            f"  {row['chars_per_line']}x{row['lines_per_page']} "
            f"({row['chars_per_page']} chars/page) redraw {fmt(row['redraw_ms'])}; "
            f"pages@240={row['pages_for_240_chars']} pages@480={row['pages_for_480_chars']} "
            f"safe_chord={row['safe_chord']}"
        )

    print("\nHUD throttle (mid-stream, non-sentence-boundary)")
    for row in report["hud_throttles"]:
        print(
            f"  {row['throttle_ms']:>3} ms  delay p50 {row['midstream_update_delay_p50_ms']:.0f} / "
            f"p95 {row['midstream_update_delay_p95_ms']:.0f} ms  queue={row['queue_risk']}"
        )

    print("\nWatch")
    print(f"  reachable relay {fmt(report['watch_relay_ms']['reachable_send_message'])}")
    print(
        "  queued relay illustrative "
        f"{fmt(report['watch_relay_ms']['queued_transfer_user_info_illustrative'])} "
        "(can be minutes; not a latency path)"
    )
    for row in report["watch_token_throttles"]:
        print(
            f"  token throttle {row['throttle_ms']:>3} ms  first token p50 "
            f"{row['first_token_total_p50_ms']:.0f} / p95 {row['first_token_total_p95_ms']:.0f} ms"
        )

    print("\nPhone image optimizer")
    for name, summary in report["image_optimizer_ms"].items():
        print(f"  {name:<38} {fmt(summary)}")

    print("\nTTS from first model token (warm engine)")
    for name, summary in report["tts_from_first_token_ms"].items():
        print(f"  {name:<18} {fmt(summary)}")
    print(f"  start only warm {fmt(report['tts_start_only_ms']['warm'])}; "
          f"cold {fmt(report['tts_start_only_ms']['cold'])}")

    print("\nEnd-to-end estimates (model TTFT is an input, not a claim)")
    for name, summary in report["end_to_end_estimate_ms"].items():
        print(f"  {name:<55} {fmt(summary)}")

    rec = report["recommendations"]
    print("\nFastest safe configuration (model recommendation)")
    for task in ("capture_general", "capture_ocr_rea"):
        row = rec[task]
        print(
            f"  {task}: {row['resolution']} q{row['quality']}, "
            f"~{row['estimated_jpeg_kib']} KiB, capture+BLE {fmt(row['capture_plus_ble_ms'])}"
        )
    print(f"  BLE: {rec['ble']}")
    print(f"  HUD: {rec['hud']['geometry']}, throttle {rec['hud']['throttle_ms']} ms")
    print(f"  Watch token throttle: {rec['watch']['token_throttle_ms']} ms")
    print(f"  TTS: {rec['tts']['strategy']}")
    print(f"  Optimizer: {rec['optimizer']}")


def self_test() -> None:
    est = Estimator(1)
    assert est.jpeg_bytes(640, 480, 72, "typical") > est.jpeg_bytes(480, 360, 60, "typical")
    assert BleLink(247, 15, 4).effective_kib_s > BleLink(23, 30, 1).effective_kib_s
    assert est.downscale_isolate_ms(80 * 1024, 640, 480, 1024, 72) < 1
    assert Estimator.watch_token_delay_ms(150) == 150
    print("hardware_latency self-test OK")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--trials", type=int, default=4000)
    parser.add_argument("--seed", type=int, default=22)
    parser.add_argument("--scene", choices=sorted(SCENE_COMPLEXITY), default="typical")
    parser.add_argument("--model-ttft-ms", type=float, default=1200,
                        help="placeholder model TTFT included only in end-to-end rows")
    parser.add_argument("--decode-tokens-s", type=float, default=35,
                        help="placeholder decode rate for TTS sentence timing")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    if args.trials < 100:
        parser.error("--trials must be at least 100 for stable percentiles")
    report = build_report(args)
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print_report(report)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
