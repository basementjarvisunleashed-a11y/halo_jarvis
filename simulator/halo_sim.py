#!/usr/bin/env python3
"""Simulate the phone bridge talking to the Acer gateway.

Examples:
  HALO_BRIDGE_TOKEN=... python3 simulator/halo_sim.py --prompt "Status report"
  HALO_BRIDGE_TOKEN=... python3 simulator/halo_sim.py --image photo.jpg --prompt "What is this?"
  HALO_BRIDGE_TOKEN=... python3 simulator/halo_sim.py --scenario rea --stream
  HALO_BRIDGE_TOKEN=... python3 simulator/halo_sim.py --scenario all
  python3 simulator/halo_sim.py --list-scenarios

Jarvis/REA scenarios are read-only prompt packs. By default each scenario is
sent over the proven text/voice/vision wire modes with a [MODE] prompt tag, so
it works against today's gateway. Pass --wire-mode to send the scenario name
as the gateway `mode` once the gateway accepts skill modes directly.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

# name -> (wire mode today, prompt). All read-only: no shell, no spending,
# no seeds/passwords, model output is never proof an action happened.
SCENARIOS: dict[str, tuple[str, str]] = {
    "rea": (
        "text",
        "[REA] Read-only awareness brief: summarise what Jarvis can see from "
        "status alone, flag anything anomalous, and name what you cannot verify. "
        "Short HUD-safe lines.",
    ),
    "bench": (
        "vision",
        "[BENCH] Bench copilot: identify the component/tool in view, give the "
        "next safe step and one thing not to touch. Ask for a photo if none supplied.",
    ),
    "stack": (
        "text",
        "[STACK] Read-only stack sentinel: report node/Lightning/gateway health "
        "from status only. Never request seeds, passwords, or spending authority.",
    ),
    "drill": (
        "voice",
        "[DRILL] Security+ teach-back: ask one question, wait for my answer, "
        "then grade it in one sentence. Start now.",
    ),
    "family": (
        "text",
        "[FAMILY] Family layer: one gentle, print-worthy caption idea for a "
        "family photo, same outfit and indoor vibe, cartoon only.",
    ),
    "translate": (
        "voice",
        "[TRANSLATE] Translate what I say next into clear English, then give "
        "the original back phonetically. Keep it HUD-short.",
    ),
}


def ask(gateway: str, token: str, payload: dict, stream: bool) -> dict:
    request = urllib.request.Request(
        gateway.rstrip("/") + ("/v1/halo/ask/stream" if stream else "/v1/halo/ask"),
        data=json.dumps(payload).encode(),
        method="POST",
    )
    request.add_header("Content-Type", "application/json")
    if token:
        request.add_header("Authorization", f"Bearer {token}")
    started = time.perf_counter()
    with urllib.request.urlopen(request, timeout=180) as response:
        if not stream:
            return json.loads(response.read())
        first_ms = None
        answer = ""
        done: dict = {}
        for raw in response:
            line = raw.decode("utf-8", "replace").strip()
            if not line.startswith("data:"):
                continue
            data = json.loads(line[5:].strip())
            if first_ms is None:
                first_ms = round((time.perf_counter() - started) * 1000)
            if "text" in data:
                answer += data["text"]
            if "answer" in data:
                done = data
        return {**done, "streamed_answer": answer, "client_ttft_ms": first_ms,
                "client_total_ms": round((time.perf_counter() - started) * 1000)}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--gateway", default=os.getenv("HALO_GATEWAY_URL", "http://127.0.0.1:8765"))
    parser.add_argument("--token", default=os.getenv("HALO_BRIDGE_TOKEN", ""))
    parser.add_argument("--prompt", default=None)
    parser.add_argument("--image", type=Path)
    parser.add_argument("--mode", choices=["text", "vision", "voice"], default=None)
    parser.add_argument("--scenario", choices=[*SCENARIOS, "all"], default=None,
                        help="Jarvis/REA prompt-pack scenario (all = run every scenario)")
    parser.add_argument("--wire-mode", action="store_true",
                        help="Send scenario name as gateway mode (needs gateway skill-mode support)")
    parser.add_argument("--list-scenarios", action="store_true")
    parser.add_argument("--session", default="simulator")
    parser.add_argument("--stream", action="store_true", help="Use SSE streaming ask and report TTFT")
    args = parser.parse_args()

    if args.list_scenarios:
        for name, (wire, prompt) in SCENARIOS.items():
            print(f"{name:10s} wire={wire:6s} {prompt}")
        return 0

    names = list(SCENARIOS) if args.scenario == "all" else [args.scenario]
    results = []
    for name in names:
        if name:
            wire, prompt = SCENARIOS[name]
            if args.prompt:
                prompt = f"[{name.upper()}] {args.prompt}"
            mode = name if args.wire_mode else (args.mode or wire)
            # Vision scenarios without an image degrade to text so the pack
            # still proves end to end; the prompt asks for a photo.
            if mode == "vision" and not args.image:
                mode = "text"
            session = f"{args.session}-{name}"
        else:
            prompt = args.prompt or "Give me a one-sentence Jarvis status report."
            mode = args.mode or ("vision" if args.image else "text")
            session = args.session
        payload = {"prompt": prompt, "mode": mode, "session_id": session}
        if args.image:
            payload["image_base64"] = base64.b64encode(args.image.read_bytes()).decode()
        try:
            result = ask(args.gateway, args.token, payload, args.stream)
        except urllib.error.HTTPError as exc:
            print(exc.read().decode("utf-8", "replace"), file=sys.stderr)
            return 1
        except OSError as exc:
            print(f"Cannot reach gateway: {exc}", file=sys.stderr)
            return 1
        if name:
            result = {"scenario": name, **result}
        results.append(result)

    print(json.dumps(results[0] if len(results) == 1 else
                     {"scenarios": results,
                      "passed": sum(1 for r in results if r.get("answer") or r.get("streamed_answer")),
                      "total": len(results)}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
