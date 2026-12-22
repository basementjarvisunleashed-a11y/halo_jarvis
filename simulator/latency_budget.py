#!/usr/bin/env python3
"""End-to-end latency budget simulation for Halo Jarvis.

Monte Carlo model of the core loop:
  Halo capture -> BLE photo transfer -> phone -> Tailscale -> Acer gateway
  -> Unsloth local model (TTFT + decode) -> first spoken sentence / HUD.

Measured inputs (labelled MEASURED): gateway mock numbers from the stress
harness (sequential p50 0.24 ms / p95 0.45 ms, burst p95 4.22 ms,
stream TTFT p95 12.65 ms; 8,252 mock requests, 0 errors).
Everything else is a labelled ESTIMATE with wide ranges on purpose:
BLE effective throughput, Tailscale RTT, and especially Unsloth
Qwen4-35B-A3B (UD-Q4_K_M) on an RTX 2060 6 GB, where the ~21 GB weights
do not fit VRAM and much of the model runs from system RAM. Real numbers
must be measured on the Acer with an idle GPU; this script ranks where
the seconds live and what each optimization shaves.

Usage: python3 simulator/latency_budget.py [--runs N] [--seed S] [--json]
"""
from __future__ import annotations

import argparse
import json
import math
import random
import statistics

# ---------------------------------------------------------------- helpers

def tri(rng: random.Random, lo: float, mode: float, hi: float) -> float:
    """Triangular sample in milliseconds (or generic units)."""
    return rng.triangular(lo, hi, mode)

def logn(rng: random.Random, median: float, sigma: float) -> float:
    return math.exp(rng.gauss(math.log(median), sigma))

def pct(xs: list[float], p: float) -> float:
    xs = sorted(xs)
    k = (len(xs) - 1) * p / 100.0
    f, c = math.floor(k), math.ceil(k)
    if f == c:
        return xs[int(k)]
    return xs[f] * (c - k) + xs[c] * (k - f)

# ------------------------------------------------------------- components
# All times in milliseconds unless noted. ESTIMATE ranges are deliberately
# wide; MEASURED values come from the mock stress harness.

def capture_ms(rng):            # ESTIMATE: Halo 640x480 global-shutter capture+encode
    return tri(rng, 80, 160, 350)

def jpeg_kb(rng, downscaled: bool) -> float:
    # ESTIMATE: 640x480 JPEG. Downscale/quality-72 path shrinks payload.
    return tri(rng, 18, 32, 55) if downscaled else tri(rng, 45, 85, 160)

def ble_ms(rng, kb: float) -> float:
    # ESTIMATE: BLE 5.3 practical app throughput 0.4-1.4 Mbit/s after
    # connection-interval / MTU / phone-stack overheads (not PHY rate).
    mbps = tri(rng, 0.4, 0.85, 1.4)
    return kb * 8.0 / mbps  # KB -> kbit / (Mbit/s) = ms

def phone_ms(rng, downscale: bool):   # ESTIMATE: decode, optional resize, JSON/base64
    base = tri(rng, 15, 35, 90)
    return base + (tri(rng, 20, 45, 110) if downscale else 0.0)

def tailscale_ms(rng, scenario: str, keepalive: bool) -> float:
    # ESTIMATE RTTs. Request+first-byte ~1.5 RTT warm; cold adds TLS+TCP
    # handshake ~2 extra RTTs when keepalive/warmup is absent.
    rtt = {
        "lan": tri(rng, 2, 5, 12),
        "city": tri(rng, 12, 28, 60),
        "remote": tri(rng, 55, 110, 220),
    }[scenario]
    return rtt * (1.5 if keepalive else 3.5)

def gateway_ms(rng):            # MEASURED mock: p50 0.24, burst p95 4.22
    return logn(rng, 0.4, 0.9)

def ttft_ms(rng, vision: bool, warm: bool, model: str = "35b") -> float:
    if model == "4b":
        # ESTIMATE: Qwen3-VL-4B Q4_K_M entirely on RTX 2060 6 GB,
        # 4096 context, flash attention, warm KV/prefix cache.
        base = logn(rng, 250, 0.45)
        if vision:
            base += logn(rng, 350, 0.5)
        if not warm:
            base += tri(rng, 200, 600, 1800)
        return base
    # ESTIMATE: Qwen4-35B-A3B UD-Q4_K_M, RTX 2060 6 GB, heavy RAM offload.
    base = logn(rng, 1400, 0.55)
    if vision:
        base += logn(rng, 1100, 0.6)
    if not warm:
        base += tri(rng, 600, 1800, 5000)
    return base

def decode_tok_s(rng, model: str = "35b") -> float:
    if model == "4b":
        # ESTIMATE: 4B Q4_K_M fully GPU-resident on RTX 2060.
        return tri(rng, 25, 40, 65)
    # ESTIMATE: A3B active params but RAM-offloaded on RTX 2060 6 GB.
    return tri(rng, 4, 9, 18)

def tts_first_ms(rng):          # ESTIMATE: phone TTS synth to first audio
    return tri(rng, 150, 320, 700)

# ------------------------------------------------------------------ model

def simulate(rng: random.Random, *, vision=True, scenario="city",
             streaming=True, sentence_tts=True, token_cap=220,
             downscale=True, warm=True, keepalive=True, model="35b") -> dict:
    """One end-to-end sample. Returns component + milestone times (ms)."""
    c = {}
    c["capture"] = capture_ms(rng) if vision else tri(rng, 30, 60, 140)
    kb = jpeg_kb(rng, downscale) if vision else 0.0
    c["ble_photo"] = ble_ms(rng, kb) if vision else 0.0
    c["phone"] = phone_ms(rng, downscale and vision)
    c["tailscale"] = tailscale_ms(rng, scenario, keepalive)
    c["gateway"] = gateway_ms(rng)
    c["ttft"] = ttft_ms(rng, vision, warm, model)
    rate = decode_tok_s(rng, model)
    first_sentence_tokens = tri(rng, 8, 12, 18) if model == "4b" else tri(rng, 14, 24, 40)
    total_tokens = min(token_cap, tri(rng, 90, 170, 320)) if token_cap else tri(rng, 200, 380, 650)
    c["decode_first_sentence"] = first_sentence_tokens / rate * 1000
    c["decode_full"] = total_tokens / rate * 1000
    c["tts_first"] = tts_first_ms(rng)

    pre_model = c["capture"] + c["ble_photo"] + c["phone"] + c["tailscale"] + c["gateway"]
    first_token = pre_model + c["ttft"]
    if streaming and sentence_tts:
        first_spoken = first_token + c["decode_first_sentence"] + c["tts_first"]
    else:  # naive: wait for the whole answer, then speak
        first_spoken = first_token + c["decode_full"] + c["tts_first"]
    hud_thinking = c["capture"] + tri(rng, 10, 25, 60)  # instant local HUD state
    full = first_token + c["decode_full"]
    return {**c, "jpeg_kb": kb, "tok_s": rate,
            "hud_thinking": hud_thinking, "first_token": first_token,
            "first_spoken": first_spoken, "full_answer": full}

def run(n: int, seed: int, **kw) -> list[dict]:
    rng = random.Random(seed)
    return [simulate(rng, **kw) for _ in range(n)]

def summarize(samples: list[dict], keys) -> dict:
    return {k: {"p50": pct([s[k] for s in samples], 50),
                "p95": pct([s[k] for s in samples], 95)} for k in keys}

# ------------------------------------------------------------- sensitivity

def sensitivity(samples: list[dict]) -> list[tuple[str, float]]:
    """Pearson correlation of each component with first_spoken (rank proxy)."""
    y = [s["first_spoken"] for s in samples]
    my, sy = statistics.mean(y), statistics.pstdev(y)
    out = []
    for k in ["capture", "ble_photo", "phone", "tailscale", "gateway",
              "ttft", "decode_first_sentence", "tts_first"]:
        x = [s[k] for s in samples]
        mx, sx = statistics.mean(x), statistics.pstdev(x)
        if sx == 0 or sy == 0:
            continue
        r = sum((a - mx) * (b - my) for a, b in zip(x, y)) / (len(x) * sx * sy)
        out.append((k, r))
    return sorted(out, key=lambda t: -abs(t[1]))

# ------------------------------------------------------------------- main

BASELINE = dict(streaming=False, sentence_tts=False, token_cap=None,
                downscale=False, warm=False, keepalive=False)
OPTIMIZED = dict(streaming=True, sentence_tts=True, token_cap=220,
                 downscale=True, warm=True, keepalive=True)

def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--runs", type=int, default=20000)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    n, seed = args.runs, args.seed

    keys = ["capture", "ble_photo", "phone", "tailscale", "gateway", "ttft",
            "decode_first_sentence", "decode_full", "tts_first",
            "hud_thinking", "first_token", "first_spoken", "full_answer"]
    opt = run(n, seed, **OPTIMIZED)
    epic = run(n, seed, model="4b", **OPTIMIZED)
    epic_text = run(n, seed, model="4b", vision=False, **OPTIMIZED)
    base = run(n, seed, **BASELINE)
    result = {
        "runs": n, "seed": seed,
        "optimized_vision_city": summarize(opt, keys),
        "epic_speed_4b_vision_city": summarize(epic, keys),
        "epic_speed_4b_text_city": summarize(epic_text, ["first_token", "first_spoken", "full_answer"]),
        "epic_tok_s": summarize(epic, ["tok_s"]),
        "baseline_naive": summarize(base, ["first_token", "first_spoken", "full_answer"]),
        "sensitivity_first_spoken": sensitivity(opt),
        "jpeg_kb": summarize(opt, ["jpeg_kb"]),
        "tok_s": summarize(opt, ["tok_s"]),
        "scenarios_first_spoken": {},
        "optimizations_shaved_s": {},
    }
    for sc in ["lan", "city", "remote"]:
        s = run(n, seed, scenario=sc, **OPTIMIZED)
        result["scenarios_first_spoken"][sc] = summarize(s, ["first_spoken", "first_token"])
    # One optimization at a time on top of baseline (same seed = paired-ish)
    toggles = {
        "streaming+sentence-early TTS": dict(streaming=True, sentence_tts=True),
        "220-token cap": dict(token_cap=220),
        "photo downscale": dict(downscale=True),
        "warmup (warm model/conn)": dict(warm=True),
        "keepalive": dict(keepalive=True),
    }
    base_p50 = result["baseline_naive"]["first_spoken"]["p50"]
    for name, delta in toggles.items():
        kw = {**BASELINE, **delta}
        s = run(n, seed, **kw)
        p50 = pct([x["first_spoken"] for x in s], 50)
        p95 = pct([x["first_spoken"] for x in s], 95)
        result["optimizations_shaved_s"][name] = {
            "p50_shaved_s": (base_p50 - p50) / 1000,
            "p95_shaved_s": (result["baseline_naive"]["first_spoken"]["p95"] - p95) / 1000,
        }
    result["optimizations_shaved_s"]["ALL combined"] = {
        "p50_shaved_s": (base_p50 - result["optimized_vision_city"]["first_spoken"]["p50"]) / 1000,
        "p95_shaved_s": (result["baseline_naive"]["first_spoken"]["p95"]
                         - result["optimized_vision_city"]["first_spoken"]["p95"]) / 1000,
    }

    if args.json:
        print(json.dumps(result, indent=2))
        return

    def s(ms): return f"{ms/1000:6.2f}s"
    print(f"Halo Jarvis latency budget — Monte Carlo n={n}, seed={seed}")
    print("Vision ask, city Tailscale. MEASURED: gateway mock only. Rest: ESTIMATES.\n")
    print(f"{'component':<26}{'p50':>9}{'p95':>9}")
    for k in keys:
        v = result["optimized_vision_city"][k]
        print(f"{k:<26}{s(v['p50']):>9}{s(v['p95']):>9}")
    print(f"\nJPEG after downscale p50 {result['jpeg_kb']['jpeg_kb']['p50']:.0f} KB; "
          f"decode p50 {result['tok_s']['tok_s']['p50']:.1f} tok/s (ESTIMATE)")
    print("\nFirst spoken sentence by Tailscale scenario (optimized):")
    for sc, v in result["scenarios_first_spoken"].items():
        print(f"  {sc:<7} p50 {s(v['first_spoken']['p50'])}  p95 {s(v['first_spoken']['p95'])}")
    print("\nSensitivity (correlation with first-spoken time):")
    for k, r in result["sensitivity_first_spoken"]:
        print(f"  {k:<26} r={r:+.2f}")
    print("\nSeconds shaved vs naive baseline (first spoken sentence):")
    for name, v in result["optimizations_shaved_s"].items():
        print(f"  {name:<32} p50 {v['p50_shaved_s']:6.2f}s  p95 {v['p95_shaved_s']:6.2f}s")
    b = result["baseline_naive"]["first_spoken"]
    o = result["optimized_vision_city"]["first_spoken"]
    e = result["epic_speed_4b_vision_city"]
    et = result["epic_speed_4b_text_city"]
    print("\nEPIC SPEED: Qwen3-VL-4B Q4_K_M entirely on GPU (ESTIMATES)")
    print(f"  vision first token  p50 {s(e['first_token']['p50'])}  p95 {s(e['first_token']['p95'])}")
    print(f"  vision first spoken p50 {s(e['first_spoken']['p50'])}  p95 {s(e['first_spoken']['p95'])}")
    print(f"  vision full answer  p50 {s(e['full_answer']['p50'])}  p95 {s(e['full_answer']['p95'])}")
    print(f"  text   first token  p50 {s(et['first_token']['p50'])}  p95 {s(et['first_token']['p95'])}")
    print(f"  text   first spoken p50 {s(et['first_spoken']['p50'])}  p95 {s(et['first_spoken']['p95'])}")
    print(f"  decode p50 {result['epic_tok_s']['tok_s']['p50']:.0f} tok/s (ESTIMATE)")
    print(f"\nNaive first-spoken p50 {s(b['p50'])} p95 {s(b['p95'])} -> "
          f"optimized p50 {s(o['p50'])} p95 {s(o['p95'])}")

if __name__ == "__main__":
    main()
