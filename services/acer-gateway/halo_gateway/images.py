# Image pipeline: stdlib dimension sniffing (no Pillow dependency).
# Vision prefill scales with pixels; phone resizes to tier target
# (512 epic, 640 OCR exception). Gateway reports dims so clients
# can prove resize happened instead of silently shipping 4K frames.
from __future__ import annotations

import struct


def image_dimensions(raw: bytes) -> tuple[int, int] | None:
    if raw.startswith(b"\x89PNG\r\n\x1a\n") and len(raw) >= 24:
        w, h = struct.unpack(">II", raw[16:24])
        return w, h
    if raw.startswith(b"\xff\xd8"):
        i = 2
        while i + 9 < len(raw):
            if raw[i] != 0xFF:
                return None
            marker = raw[i + 1]
            if marker in (0xC0, 0xC1, 0xC2):  # SOF0/1/2
                h, w = struct.unpack(">HH", raw[i + 5:i + 9])
                return w, h
            if marker in (0xD8, 0x01) or 0xD0 <= marker <= 0xD7:
                i += 2
                continue
            length = struct.unpack(">H", raw[i + 2:i + 4])[0]
            i += 2 + length
    if raw[:6] in (b"GIF87a", b"GIF89a") and len(raw) >= 10:
        w, h = struct.unpack("<HH", raw[6:10])
        return w, h
    return None


def resize_advice(dims: tuple[int, int] | None, target: int) -> str | None:
    if not dims:
        return None
    longest = max(dims)
    if longest <= target:
        return None
    return (f"image {dims[0]}x{dims[1]} exceeds {target}px tier target; "
            f"resize phone-side to {target}px (640 OCR exception) "
            "to cut vision prefill")
