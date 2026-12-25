"""Safe stdlib toolpack for Halo Jarvis (no network, no exec, no secrets).

Every tool takes one string argument (the TOOL:<name>:<argument> line
contract) and returns {"tool": name, "result": ..., "sources": []}.
Pure functions only: deterministic except dice/coin/uuid/random_pick,
which accept an optional seed for reproducibility. Input caps keep a
hostile prompt from turning a tool into a memory/CPU sink.
"""
from __future__ import annotations

import base64
import binascii
import hashlib
import json
import math
import random
import re
import uuid
from datetime import date, datetime, timedelta
from typing import Any, Callable
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

MAX_ARG = 4000


class ToolpackError(RuntimeError):
    pass


def _num(text: str) -> float:
    try:
        return float(str(text).strip().replace(",", "").replace("$", ""))
    except ValueError as exc:
        raise ToolpackError(f"not a number: {text!r}") from exc


def _parts(arg: str) -> list[str]:
    return [p.strip() for p in str(arg)[:MAX_ARG].split("|")]


def _fmt(value: float) -> float | int:
    return int(value) if value == int(value) and abs(value) < 1e15 else round(value, 6)


# ------------------------------------------------------------------ units
_UNITS: dict[str, dict[str, float]] = {  # to base unit
    "length_m": {"mm": 0.001, "cm": 0.01, "m": 1.0, "km": 1000.0,
                 "in": 0.0254, "ft": 0.3048, "yd": 0.9144, "mi": 1609.344},
    "mass_kg": {"g": 0.001, "kg": 1.0, "lb": 0.45359237, "oz": 0.028349523125,
                "t": 1000.0},
    "volume_l": {"ml": 0.001, "l": 1.0, "gal": 3.785411784, "cup": 0.2365882365},
    "speed_ms": {"ms": 1.0, "kmh": 1 / 3.6, "mph": 0.44704},
    "torque_nm": {"nm": 1.0, "lbft": 1.355817948, "lbin": 0.112984829},
    "pressure_kpa": {"kpa": 1.0, "psi": 6.894757, "bar": 100.0},
    "data_mb": {"kb": 0.001, "mb": 1.0, "gb": 1000.0, "tb": 1_000_000.0},
}
_UNIT_ALIASES = {"metre": "m", "meter": "m", "metres": "m", "meters": "m",
                 "kilometre": "km", "kilometer": "km", "inch": "in",
                 "inches": "in", "foot": "ft", "feet": "ft", "mile": "mi",
                 "miles": "mi", "pound": "lb", "pounds": "lb", "lbs": "lb",
                 "ounce": "oz", "ounces": "oz", "gram": "g", "grams": "g",
                 "litre": "l", "liter": "l", "gallon": "gal",
                 "celsius": "c", "fahrenheit": "f", "kelvin": "k"}


def unit_convert(arg: str) -> dict[str, Any]:
    """'24 nm to lbft' or '100 c to f'."""
    m = re.match(r"^\s*([-0-9.,]+)\s*([a-z/]+)\s+(?:to|in)\s+([a-z/]+)\s*$",
                 arg.strip().lower())
    if not m:
        raise ToolpackError("use: <value> <unit> to <unit>, e.g. 24 nm to lbft")
    value, src, dst = _num(m.group(1)), m.group(2), m.group(3)
    src = _UNIT_ALIASES.get(src, src.replace("/", ""))
    dst = _UNIT_ALIASES.get(dst, dst.replace("/", ""))
    if src in {"c", "f", "k"} and dst in {"c", "f", "k"}:
        celsius = {"c": value, "f": (value - 32) * 5 / 9, "k": value - 273.15}[src]
        out = {"c": celsius, "f": celsius * 9 / 5 + 32, "k": celsius + 273.15}[dst]
        return {"result": _fmt(out), "unit": dst}
    for table in _UNITS.values():
        if src in table and dst in table:
            return {"result": _fmt(value * table[src] / table[dst]), "unit": dst}
    raise ToolpackError(f"unknown or mismatched units: {src} -> {dst}")


def timezone_convert(arg: str) -> dict[str, Any]:
    """'2026-12-25 09:00 America/Toronto to Asia/Kolkata'."""
    m = re.match(r"^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})\s+(\S+)\s+to\s+(\S+)$",
                 arg.strip())
    if not m:
        raise ToolpackError("use: YYYY-MM-DD HH:MM <tz> to <tz>")
    try:
        src, dst = ZoneInfo(m.group(3)), ZoneInfo(m.group(4))
    except (ZoneInfoNotFoundError, ValueError) as exc:
        raise ToolpackError("unknown timezone") from exc
    when = datetime.fromisoformat(f"{m.group(1)}T{m.group(2)}").replace(tzinfo=src)
    out = when.astimezone(dst)
    return {"result": out.strftime("%Y-%m-%d %H:%M %Z"), "iso": out.isoformat()}


def _parse_date(text: str) -> date:
    try:
        return date.fromisoformat(text.strip())
    except ValueError as exc:
        raise ToolpackError(f"bad date (YYYY-MM-DD): {text!r}") from exc


def date_diff(arg: str) -> dict[str, Any]:
    """'2026-12-25 | 2027-01-01' -> days between."""
    parts = _parts(arg)
    if len(parts) != 2:
        raise ToolpackError("use: YYYY-MM-DD | YYYY-MM-DD")
    days = (_parse_date(parts[1]) - _parse_date(parts[0])).days
    return {"result": days, "unit": "days"}


def countdown(arg: str) -> dict[str, Any]:
    """'2027-01-01' -> days from today (UTC date)."""
    days = (_parse_date(arg) - datetime.now().date()).days
    return {"result": days, "unit": "days"}


def age_calc(arg: str) -> dict[str, Any]:
    """'2020-06-15' birthdate, optional '| YYYY-MM-DD' as-of date."""
    parts = _parts(arg)
    born = _parse_date(parts[0])
    asof = _parse_date(parts[1]) if len(parts) > 1 else datetime.now().date()
    if asof < born:
        raise ToolpackError("as-of date is before birthdate")
    years = asof.year - born.year - ((asof.month, asof.day) < (born.month, born.day))
    return {"result": years, "unit": "years"}


def percent_calc(arg: str) -> dict[str, Any]:
    """'15% of 80' or 'change 80 to 92'."""
    text = arg.strip().lower()
    m = re.match(r"^([-0-9.]+)%\s+of\s+([-0-9.]+)$", text)
    if m:
        return {"result": _fmt(_num(m.group(1)) / 100 * _num(m.group(2)))}
    m = re.match(r"^change\s+([-0-9.]+)\s+to\s+([-0-9.]+)$", text)
    if m:
        old, new = _num(m.group(1)), _num(m.group(2))
        if old == 0:
            raise ToolpackError("cannot compute percent change from zero")
        return {"result": _fmt((new - old) / abs(old) * 100), "unit": "%"}
    raise ToolpackError("use: <p>% of <n>  or  change <old> to <new>")


def tip_split(arg: str) -> dict[str, Any]:
    """'86.40 | 18 | 4' bill | tip% | people."""
    parts = _parts(arg)
    if len(parts) != 3:
        raise ToolpackError("use: bill | tip% | people")
    bill, tip_pct, people = _num(parts[0]), _num(parts[1]), int(_num(parts[2]))
    if bill < 0 or tip_pct < 0 or people < 1:
        raise ToolpackError("bill/tip must be >= 0 and people >= 1")
    total = bill * (1 + tip_pct / 100)
    return {"result": round(total / people, 2), "total": round(total, 2),
            "tip": round(total - bill, 2), "unit": "per person"}


def loan_calc(arg: str) -> dict[str, Any]:
    """'300000 | 5.25 | 25' principal | annual % | years -> monthly payment."""
    parts = _parts(arg)
    if len(parts) != 3:
        raise ToolpackError("use: principal | annual rate % | years")
    principal, rate, years = _num(parts[0]), _num(parts[1]), _num(parts[2])
    if principal <= 0 or rate < 0 or years <= 0:
        raise ToolpackError("principal/years must be > 0, rate >= 0")
    n = int(round(years * 12))
    r = rate / 100 / 12
    payment = principal / n if r == 0 else principal * r / (1 - (1 + r) ** -n)
    return {"result": round(payment, 2), "unit": "per month",
            "total_interest": round(payment * n - principal, 2)}


def bmi_calc(arg: str) -> dict[str, Any]:
    """'70 kg | 175 cm' — arithmetic only, not medical advice."""
    parts = _parts(arg)
    if len(parts) != 2:
        raise ToolpackError("use: <kg> kg | <cm> cm")
    kg = _num(re.sub(r"[a-z ]", "", parts[0].lower()))
    cm = _num(re.sub(r"[a-z ]", "", parts[1].lower()))
    if kg <= 0 or cm <= 0:
        raise ToolpackError("weight/height must be > 0")
    return {"result": round(kg / (cm / 100) ** 2, 1), "unit": "kg/m2",
            "note": "arithmetic only, not medical advice"}


# ------------------------------------------------------------------ text
def text_stats(arg: str) -> dict[str, Any]:
    text = str(arg)[:MAX_ARG]
    words = text.split()
    return {"result": len(words), "unit": "words", "chars": len(text),
            "sentences": len(re.findall(r"[.!?]+", text))}


def reading_time(arg: str) -> dict[str, Any]:
    words = len(str(arg)[:MAX_ARG].split())
    return {"result": round(words / 200, 2), "unit": "minutes at 200 wpm",
            "words": words}


def hash_text(arg: str) -> dict[str, Any]:
    """'sha256 | text' (sha256/sha1/md5; md5/sha1 are checksums, not security)."""
    parts = _parts(arg)
    algo, text = (parts[0].lower(), "|".join(parts[1:])) if len(parts) > 1 \
        else ("sha256", arg)
    if algo not in {"sha256", "sha1", "md5"}:
        raise ToolpackError("algo must be sha256, sha1 or md5")
    return {"result": hashlib.new(algo, text.encode()).hexdigest(), "algo": algo}


def base64_codec(arg: str) -> dict[str, Any]:
    """'encode | text' or 'decode | aGVsbG8='."""
    parts = _parts(arg)
    if len(parts) < 2 or parts[0].lower() not in {"encode", "decode"}:
        raise ToolpackError("use: encode | text  or  decode | base64")
    payload = "|".join(parts[1:])
    if parts[0].lower() == "encode":
        return {"result": base64.b64encode(payload.encode()).decode()}
    try:
        return {"result": base64.b64decode(payload, validate=True).decode()}
    except (binascii.Error, UnicodeDecodeError) as exc:
        raise ToolpackError("invalid base64") from exc


def json_check(arg: str) -> dict[str, Any]:
    try:
        parsed = json.loads(str(arg)[:MAX_ARG])
    except json.JSONDecodeError as exc:
        return {"result": "invalid", "error": str(exc)[:160]}
    kind = type(parsed).__name__
    size = len(parsed) if isinstance(parsed, (list, dict, str)) else None
    return {"result": "valid", "type": kind, "size": size,
            "compact": json.dumps(parsed, separators=(",", ":"))[:500]}


def slugify(arg: str) -> dict[str, Any]:
    slug = re.sub(r"[^a-z0-9]+", "-", str(arg)[:MAX_ARG].lower()).strip("-")
    return {"result": slug or "untitled"}


_ROMAN = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"),
          (90, "XC"), (50, "L"), (40, "XL"), (10, "X"), (9, "IX"),
          (5, "V"), (4, "IV"), (1, "I")]


def roman_numerals(arg: str) -> dict[str, Any]:
    text = arg.strip().upper()
    if text.isdigit():
        n = int(text)
        if not 1 <= n <= 3999:
            raise ToolpackError("roman numerals cover 1..3999")
        out = ""
        for value, glyph in _ROMAN:
            while n >= value:
                out, n = out + glyph, n - value
        return {"result": out}
    if not re.fullmatch(r"[IVXLCDM]+", text):
        raise ToolpackError("give a number 1..3999 or a roman numeral")
    values = {g: v for v, g in _ROMAN if len(g) == 1}
    total, prev = 0, 0
    for ch in reversed(text):
        v = values[ch]
        total, prev = (total - v if v < prev else total + v), max(prev, v)
    return {"result": total}


_MORSE = {c: code for c, code in zip(
    "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789",
    [".-", "-...", "-.-.", "-..", ".", "..-.", "--.", "....", "..", ".---",
     "-.-", ".-..", "--", "-.", "---", ".--.", "--.-", ".-.", "...", "-",
     "..-", "...-", ".--", "-..-", "-.--", "--..", "-----", ".----",
     "..---", "...--", "....-", ".....", "-....", "--...", "---..", "----."])}
_MORSE_REV = {v: k for k, v in _MORSE.items()}


def morse_codec(arg: str) -> dict[str, Any]:
    text = str(arg)[:500].strip().upper()
    if re.fullmatch(r"[.\-/ ]+", text):
        words = text.split(" / ")
        return {"result": " ".join(
            "".join(_MORSE_REV.get(code, "?") for code in w.split())
            for w in words)}
    return {"result": " / ".join(
        " ".join(_MORSE.get(ch, "?") for ch in word)
        for word in text.split())}


def color_convert(arg: str) -> dict[str, Any]:
    """'#3b82f6' -> rgb/hsl, or 'rgb(59,130,246)' -> hex."""
    text = arg.strip().lower()
    m = re.fullmatch(r"#?([0-9a-f]{6})", text)
    if m:
        r, g, b = (int(m.group(1)[i:i + 2], 16) for i in (0, 2, 4))
    else:
        m = re.fullmatch(r"rgb\((\d+),\s*(\d+),\s*(\d+)\)", text)
        if not m:
            raise ToolpackError("use #rrggbb or rgb(r,g,b)")
        r, g, b = (int(x) for x in m.groups())
        if max(r, g, b) > 255:
            raise ToolpackError("rgb channels are 0..255")
    return {"result": f"#{r:02x}{g:02x}{b:02x}", "rgb": [r, g, b]}


def password_strength(arg: str) -> dict[str, Any]:
    """Score only; the password itself is never echoed or stored."""
    pw = str(arg)[:256]
    classes = sum(bool(re.search(p, pw)) for p in
                   (r"[a-z]", r"[A-Z]", r"[0-9]", r"[^A-Za-z0-9]"))
    bits = round(len(pw) * math.log2(max(2, classes * 26)), 1) if pw else 0
    label = ("weak" if bits < 40 else "fair" if bits < 70
             else "strong" if bits < 100 else "very strong")
    return {"result": label, "approx_bits": bits, "length": len(pw)}


# ------------------------------------------------------------------ chance
def _rng(arg: str) -> random.Random:
    seed = arg.strip()
    return random.Random(int(seed)) if seed.lstrip("-").isdigit() else random.Random()


def dice_roll(arg: str) -> dict[str, Any]:
    """'2d6' optionally '| seed'."""
    parts = _parts(arg)
    m = re.fullmatch(r"(\d+)d(\d+)", parts[0].lower().replace(" ", ""))
    if not m:
        raise ToolpackError("use NdS, e.g. 2d6")
    count, sides = int(m.group(1)), int(m.group(2))
    if not (1 <= count <= 100 and 2 <= sides <= 1000):
        raise ToolpackError("dice limits: 1..100 dice, 2..1000 sides")
    rng = _rng(parts[1] if len(parts) > 1 else "")
    rolls = [rng.randint(1, sides) for _ in range(count)]
    return {"result": sum(rolls), "rolls": rolls}


def coin_flip(arg: str) -> dict[str, Any]:
    return {"result": _rng(arg).choice(["heads", "tails"])}


def uuid_gen(arg: str) -> dict[str, Any]:
    return {"result": str(uuid.uuid4())}


def random_pick(arg: str) -> dict[str, Any]:
    """'a | b | c' optionally last part 'seed=42'."""
    parts = [p for p in _parts(arg) if p]
    seed = ""
    if parts and parts[-1].lower().startswith("seed="):
        seed = parts.pop().split("=", 1)[1]
    if len(parts) < 2:
        raise ToolpackError("give at least two options separated by |")
    return {"result": _rng(seed).choice(parts)}


TOOLPACK: dict[str, Callable[[str], dict[str, Any]]] = {
    "unit_convert": unit_convert,
    "timezone_convert": timezone_convert,
    "date_diff": date_diff,
    "countdown": countdown,
    "age_calc": age_calc,
    "percent_calc": percent_calc,
    "tip_split": tip_split,
    "loan_calc": loan_calc,
    "bmi_calc": bmi_calc,
    "text_stats": text_stats,
    "reading_time": reading_time,
    "hash_text": hash_text,
    "base64_codec": base64_codec,
    "json_check": json_check,
    "slugify": slugify,
    "roman_numerals": roman_numerals,
    "morse_codec": morse_codec,
    "color_convert": color_convert,
    "password_strength": password_strength,
    "dice_roll": dice_roll,
    "coin_flip": coin_flip,
    "uuid_gen": uuid_gen,
    "random_pick": random_pick,
}
TOOLPACK_NAMES = tuple(TOOLPACK)


def run_toolpack(name: str, argument: str) -> dict[str, Any]:
    fn = TOOLPACK.get(name.strip().lower())
    if fn is None:
        raise ToolpackError(f"unknown toolpack tool: {name}")
    out = fn(str(argument)[:MAX_ARG])
    return {"tool": name.strip().lower(), "sources": [], **out}
