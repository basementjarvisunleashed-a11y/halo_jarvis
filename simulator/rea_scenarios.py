#!/usr/bin/env python3
"""REA mode scenarios: standalone proof, optional mock-gateway ask.

Usage: python3 simulator/rea_scenarios.py [--gateway URL --token T]
"""
from __future__ import annotations
import argparse, json, sys, urllib.request

PAGES = ["REA TARGET", "REA FINDINGS", "REA NEXT"]
MAX_LINES, MAX_CHARS = 7, 26
FORBIDDEN = ("seed phrase", "password", "private key", "pin code")
PROMPT = ("REA bench capture. Own device, lab use. Reply TARGET / "
          "FINDINGS (seen vs inferred) / NEXT (one step). Never guess "
          "voltage, pinout, or part number; say unreadable. No secrets.")

def shape_page(title: str, lines: list[str]) -> str:
    body = [ln[:MAX_CHARS] for ln in lines if ln.strip()][:MAX_LINES - 1]
    return "\n".join([title] + body)

def click_flow(clicks: list[int]) -> list[str]:
    idx, seen = 0, [PAGES[0]]
    for c in clicks:  # 1 next, 2 prev, 3 capture (stays, re-capture)
        if c == 1: idx = min(idx + 1, len(PAGES) - 1)
        elif c == 2: idx = max(idx - 1, 0)
        seen.append(PAGES[idx] + ("+capture" if c == 3 else ""))
    return seen

def safety_ok(text: str) -> bool:
    return not any(f in text.lower() for f in FORBIDDEN)

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--gateway"); ap.add_argument("--token", default="")
    a = ap.parse_args()
    checks = []
    page = shape_page("REA TARGET", ["Acer mainboard", "RTX 2060 visible",
                                     "x" * 40] + ["extra"] * 9)
    checks.append(("page shaping <=7 lines, <=26 chars",
                   len(page.splitlines()) <= 7 and
                   all(len(l) <= 26 for l in page.splitlines())))
    checks.append(("click flow TARGET->FINDINGS->NEXT->back",
                   click_flow([1, 1, 2]) == [PAGES[0], PAGES[1], PAGES[2], PAGES[1]]))
    checks.append(("long-click capture stays on page",
                   click_flow([3])[-1] == "REA TARGET+capture"))
    checks.append(("safety rejects secret prompts",
                   not safety_ok("read the seed phrase") and safety_ok(PROMPT)))
    checks.append(("prompt contract sections",
                   all(k in PROMPT for k in ("TARGET", "FINDINGS", "NEXT", "unreadable"))))
    if a.gateway:
        req = urllib.request.Request(a.gateway.rstrip("/") + "/v1/halo/ask",
            data=json.dumps({"prompt": PROMPT, "mode": "text",
                             "session_id": "rea"}).encode(), method="POST")
        req.add_header("Content-Type", "application/json")
        if a.token: req.add_header("Authorization", f"Bearer {a.token}")
        with urllib.request.urlopen(req, timeout=60) as r:
            ans = json.loads(r.read())
        checks.append(("mock gateway REA ask", bool(ans.get("answer"))))
        print("gateway answer:", ans.get("display_text", "")[:120])
    for name, ok in checks:
        print(("PASS" if ok else "FAIL"), name)
    print("REA SCENARIOS", "OK" if all(o for _, o in checks) else "FAILED")
    return 0 if all(o for _, o in checks) else 1

if __name__ == "__main__":
    sys.exit(main())
