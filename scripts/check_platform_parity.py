#!/usr/bin/env python3
"""Simultaneous-update parity gate: all 13 platforms, same version, app each."""
import json, pathlib, sys
root=pathlib.Path(__file__).resolve().parent.parent
ver=json.loads((root/"platforms/VERSION.json").read_text())
bad=[]
for slug in ver["platforms"]:
    for rel in [f"platforms/{slug}/README.md", f"apps/platform_apps/{slug}/README.md", f"apps/platform_apps/{slug}/app.json"]:
        if not (root/rel).exists(): bad.append(f"missing {rel}")
    try:
        app=json.loads((root/f"apps/platform_apps/{slug}/app.json").read_text())
        if app["version"]!=ver["version"]: bad.append(f"{slug} version {app['version']} != {ver['version']}")
    except Exception as e: bad.append(f"{slug} app.json: {e}")
    if "simultaneous" not in (root/f"platforms/{slug}/README.md").read_text().lower(): bad.append(f"{slug} README missing simultaneous rule")
print("PARITY FAIL", bad) if bad else print(f"PARITY OK {len(ver['platforms'])} platforms v{ver['version']}")
sys.exit(1 if bad else 0)
