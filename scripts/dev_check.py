#!/usr/bin/env python3
"""Static checks for the Halo Jarvis repo. Does not execute vendor code."""

from __future__ import annotations

import compileall
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = [
    "README.md",
    "docs/architecture.md",
    "docs/STATUS.md",
    "protocol/halo-bridge-protocol.md",
    "services/acer-gateway/run_gateway.py",
    "simulator/halo_sim.py",
]


def main() -> int:
    failures: list[str] = []
    for rel in REQUIRED:
        if not (ROOT / rel).exists():
            failures.append(f"missing {rel}")

    for path in ROOT.rglob("*.json"):
        if "vendor" in path.parts:
            continue
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:
            failures.append(f"invalid JSON {path.relative_to(ROOT)}: {exc}")

    for path in ROOT.rglob("*.ps1"):
        if "vendor" in path.parts:
            continue
        data = path.read_bytes()
        if any(byte > 127 for byte in data):
            failures.append(f"non-ASCII PowerShell script {path.relative_to(ROOT)}")

    if not compileall.compile_dir(ROOT / "services", quiet=1):
        failures.append("Python compile failed under services/")
    if not compileall.compile_dir(ROOT / "simulator", quiet=1):
        failures.append("Python compile failed under simulator/")

    secret_markers = ["sk-unsloth-", "BEGIN PRIVATE KEY", "BEGIN OPENSSH"]
    for path in ROOT.rglob("*"):
        if not path.is_file() or "vendor" in path.parts or "__pycache__" in path.parts:
            continue
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".mp3", ".zip"}:
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        for marker in secret_markers:
            if marker in text and "replace" not in text.lower():
                failures.append(f"possible secret marker {marker} in {path.relative_to(ROOT)}")

    if failures:
        print("DEV CHECK FAILED")
        for failure in failures:
            print(f"- {failure}")
        return 1
    print("DEV CHECK OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
