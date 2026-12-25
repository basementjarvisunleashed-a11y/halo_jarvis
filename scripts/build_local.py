#!/usr/bin/env python3
"""Build local gateway bundles for linux/windows/macos/steam-deck.
Artifacts land in dist-local/ (gitignored). Stdlib only."""
import hashlib, pathlib, shutil, tarfile, zipfile
root = pathlib.Path(__file__).resolve().parent.parent
out = root / "dist-local"; out.mkdir(exist_ok=True)
stage = out / "halo-jarvis-gateway"
if stage.exists(): shutil.rmtree(stage)
stage.mkdir()
shutil.copytree(root/"services/acer-gateway/halo_gateway", stage/"halo_gateway")
shutil.copy(root/"services/acer-gateway/run_gateway.py", stage)
shutil.copytree(root/"platforms", stage/"platforms")
for name in ["linux","macos","steam-deck","linux-arm64","raspberry-pi","chromeos","freebsd","android","ios"]:
    with tarfile.open(out/f"halo-jarvis-gateway-{name}.tar.gz", "w:gz") as t:
        t.add(stage, arcname="halo-jarvis-gateway")
with zipfile.ZipFile(out/"halo-jarvis-gateway-windows.zip", "w", zipfile.ZIP_DEFLATED) as z:
    for f in stage.rglob("*"):
        if f.is_file(): z.write(f, f.relative_to(out))
for f in sorted(out.glob("halo-jarvis-gateway-*.*")):
    print(f.name, f.stat().st_size, hashlib.sha256(f.read_bytes()).hexdigest())
