#!/usr/bin/env python3
"""Simulate the phone bridge talking to the Acer gateway.

Examples:
  HALO_BRIDGE_TOKEN=... python3 simulator/halo_sim.py --prompt "Status report"
  HALO_BRIDGE_TOKEN=... python3 simulator/halo_sim.py --image photo.jpg --prompt "What is this?"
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


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--gateway", default=os.getenv("HALO_GATEWAY_URL", "http://127.0.0.1:8765"))
    parser.add_argument("--token", default=os.getenv("HALO_BRIDGE_TOKEN", ""))
    parser.add_argument("--prompt", default="Give me a one-sentence Jarvis status report.")
    parser.add_argument("--image", type=Path)
    parser.add_argument("--mode", choices=["text", "vision", "voice"], default=None)
    parser.add_argument("--session", default="simulator")
    parser.add_argument("--stream", action="store_true", help="Use SSE streaming ask and report TTFT")
    args = parser.parse_args()

    payload = {
        "prompt": args.prompt,
        "mode": args.mode or ("vision" if args.image else "text"),
        "session_id": args.session,
    }
    if args.image:
        payload["image_base64"] = base64.b64encode(args.image.read_bytes()).decode()

    request = urllib.request.Request(
        args.gateway.rstrip("/") + ("/v1/halo/ask/stream" if args.stream else "/v1/halo/ask"),
        data=json.dumps(payload).encode(),
        method="POST",
    )
    request.add_header("Content-Type", "application/json")
    if args.token:
        request.add_header("Authorization", f"Bearer {args.token}")
    try:
        started = time.perf_counter()
        with urllib.request.urlopen(request, timeout=180) as response:
            if args.stream:
                first_ms = None
                answer = ""
                done = {}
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
                result = {**done, "streamed_answer": answer, "client_ttft_ms": first_ms,
                          "client_total_ms": round((time.perf_counter() - started) * 1000)}
            else:
                result = json.loads(response.read())
    except urllib.error.HTTPError as exc:
        print(exc.read().decode("utf-8", "replace"), file=sys.stderr)
        return 1
    except OSError as exc:
        print(f"Cannot reach gateway: {exc}", file=sys.stderr)
        return 1

    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
