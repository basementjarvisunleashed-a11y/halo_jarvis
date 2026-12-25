# Answer-shape + OCR currency guard (P0, 2026-12-24).
# Model output is not proof: one-word/number asks are enforced in code,
# and a malformed price ("HALO JARVIS.49" for $5.49) is flagged
# uncertain instead of guessed. Never invent the dropped dollars.
from __future__ import annotations

import re

_SHAPES = {"one_word", "number", "ok", "one_line"}
_OCR_HINT = re.compile(
    r"\b(price|cost|label|sign|document|receipt|read|ocr|text|menu|"
    r"boarding|gate|torque|expiry|barcode)\b", re.I)
_CURRENCY_OK = re.compile(r"\$\s?\d{1,3}(?:,\d{3})*\.\d{2}\b|\$\s?\d+\b")
# ".49" / "$.49" with no dollar digit before the dot = dropped dollars.
_CURRENCY_BAD = re.compile(r"(?<!\d)\.\d{2}\b|\$\s?\.\d{2}\b")
_NUMBER = re.compile(r"-?\d[\d,]*(?:\.\d+)?")


def is_ocr_prompt(prompt: str) -> bool:
    return bool(_OCR_HINT.search(prompt))


def detect_shape(prompt: str, explicit: object = None) -> str | None:
    if isinstance(explicit, str) and explicit in _SHAPES:
        return explicit
    p = prompt.lower()
    if "ok only" in p or "say ok" in p:
        return "ok"
    if "number only" in p or "just the number" in p:
        return "number"
    if "one word" in p or "single word" in p:
        return "one_word"
    if "one line" in p or "single line" in p:
        return "one_line"
    return None


def apply_shape(answer: str, shape: str | None) -> str:
    text = answer.strip()
    if shape == "ok":
        return "OK"
    if shape == "number":
        m = _NUMBER.search(text)
        return m.group(0).replace(",", "") if m else text
    if shape == "one_word":
        first = re.split(r"[\s.!?,;:]+", text.strip(" .!?"))[0]
        return first or text
    if shape == "one_line":
        return text.splitlines()[0].strip() if text else text
    return text


def currency_check(prompt: str, answer: str) -> bool:
    """True = uncertain price. Only when the ask is about a price/read
    and the answer carries a malformed or missing currency value."""
    if not re.search(r"\b(price|cost|how much|\$)\b", prompt, re.I):
        # Generic read ask: still flag the dropped-dollars pattern.
        return bool(_CURRENCY_BAD.search(answer)) and not _CURRENCY_OK.search(answer)
    if _CURRENCY_BAD.search(answer) and not _CURRENCY_OK.search(answer):
        return True
    return not _CURRENCY_OK.search(answer)


OCR_SUFFIX = (" OCR exact: transcribe visible text and prices exactly, "
              "currency as $X.XX. If any digit is unclear, say "
              "'uncertain' for that value. Never drop dollar digits.")
