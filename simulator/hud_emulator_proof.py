#!/usr/bin/env python3
"""Prove the Jarvis Halo HUD Lua in the official halo-emulator.

No hardware required. Needs: pip install lupa pillow numpy lz4
Run from anywhere:
    python3 simulator/hud_emulator_proof.py [output_dir]

Checks, in order:
  1. frame_app.lua boots and draws the "Jarvis ready" HUD page.
  2. Click-subscribe (0x11) + injected single click -> glasses send 0x0b 0x01.
  3. Text message (0x0a, TxPlainText framing) redraws the HUD answer page.
Saves hud-ready.png and hud-answer.png (256x256 framebuffer, 2x scaled)
into output_dir (default: simulator/proof/).
"""
import shutil
import struct
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EMU_SRC = ROOT / "vendor/brilliant_sdk/python/packages/halo_emulator/src"
LUA_LIBS = ROOT / "vendor/brilliant_sdk/python/packages/brilliant_msg/src/brilliant_msg/lua"
sys.path.insert(0, str(EMU_SRC))

from halo_emulator import HaloEmulator  # noqa: E402

TEXT_MSG = 0x0A
CLICK_SUBS_MSG = 0x11
CLICK_MSG = 0x0B


def frame(code: int, payload: bytes) -> bytes:
    """data.min.lua framing: [code][uint16 BE length][payload]."""
    return bytes([code]) + struct.pack(">H", len(payload)) + payload


def plain_text(text: str) -> bytes:
    # TxPlainText.pack(): >HHBB x, y, palette_offset, spacing, then UTF-8.
    return struct.pack(">HHBB", 1, 1, 1, 4) + text.encode("utf-8")


def bright_pixels(img) -> int:
    return sum(1 for r, g, b, *_ in img.getdata() if r + g + b > 90)


def main() -> int:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "simulator/proof"
    out.mkdir(parents=True, exist_ok=True)
    prints: list[str] = []

    with tempfile.TemporaryDirectory() as sandbox:
        for lib in LUA_LIBS.glob("*.min.lua"):
            shutil.copy(lib, sandbox)
        shutil.copy(ROOT / "glasses/frame_app.lua", sandbox)

        emu = HaloEmulator(sandbox_dir=sandbox, print_handler=prints.append)
        emu.start("frame_app.lua")
        try:
            time.sleep(0.8)
            assert emu.is_running(), f"HUD exited early: {emu.get_error()}"
            ready = emu.get_framebuffer()
            ready_bright = bright_pixels(ready)
            assert ready_bright > 200, f"ready page looks blank ({ready_bright} bright px)"
            ready.resize((512, 512), resample=0).save(out / "hud-ready.png")
            print(f"PASS boot: ready page drawn ({ready_bright} bright px)")

            emu.clear_bluetooth_sent()
            emu.inject_bluetooth_data(frame(CLICK_SUBS_MSG, b"\x01"))
            time.sleep(0.4)
            emu.inject_button_single()
            time.sleep(0.4)
            sent = emu.get_bluetooth_sent()
            assert bytes([CLICK_MSG, 1]) in sent, f"no single-click report in {sent!r}"
            print("PASS click: subscribe + single click -> 0x0b 0x01 sent to phone")

            emu.inject_bluetooth_data(
                frame(TEXT_MSG, plain_text("Stack: ALL GREEN\nTor Core LND Docker\n21 Sats: ready"))
            )
            time.sleep(0.6)
            answer = emu.get_framebuffer()
            answer_bright = bright_pixels(answer)
            assert answer_bright > 200, f"answer page looks blank ({answer_bright} bright px)"
            assert list(answer.getdata()) != list(ready.getdata()), "answer page did not redraw"
            answer.resize((512, 512), resample=0).save(out / "hud-answer.png")
            print(f"PASS text: answer page drawn ({answer_bright} bright px)")
        finally:
            if emu.is_running():
                emu.stop()

    err = emu.get_error()
    assert err is None, f"emulator error: {err}"
    print("Lua prints:", prints)
    print(f"HUD EMULATOR PROOF OK -> {out}/hud-ready.png, {out}/hud-answer.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
