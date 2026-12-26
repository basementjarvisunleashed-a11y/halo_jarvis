#!/usr/bin/env python3
"""Independent verification of hard-v3 dataset.

Recomputes answers from prompt text alone (regex parse, separate code
path from the generator) for every row type that is machine-checkable,
and checks JSON validity, schema, duplicates, and zero prompt overlap
with train.jsonl / val.jsonl. Exits nonzero on any failure.
"""
import json, re, hashlib, sys
from datetime import datetime, timedelta, date
from pathlib import Path

BASE = Path(__file__).parent / "data"
SYS = "You are Jarvis. Answer in one or two short sentences. Be precise and dry."
fails = []
checked = {"rows": 0, "recomputed": 0}

def load(name):
    rows = []
    for i, line in enumerate((BASE / name).read_text().splitlines(), 1):
        try:
            r = json.loads(line)
        except Exception as e:
            fails.append(f"{name}:{i} invalid JSON: {e}")
            continue
        msgs = r.get("messages", [])
        if [m.get("role") for m in msgs] != ["system", "user", "assistant"]:
            fails.append(f"{name}:{i} bad roles")
            continue
        if msgs[0]["content"] != SYS:
            fails.append(f"{name}:{i} bad system prompt")
        if not msgs[1]["content"].strip() or not msgs[2]["content"].strip():
            fails.append(f"{name}:{i} empty user/assistant")
        rows.append((msgs[1]["content"], msgs[2]["content"]))
    return rows

train = load("train-hard-v3.jsonl")
val = load("val-hard-v3.jsonl")
old_train = {u for u, _ in load("train.jsonl")}
old_val = {u for u, _ in load("val.jsonl")}
allv3 = train + val
checked["rows"] = len(allv3)

prompts = [u for u, _ in allv3]
if len(set(prompts)) != len(prompts):
    fails.append("duplicate prompts inside v3")
overlap_old = set(prompts) & (old_train | old_val)
if overlap_old:
    fails.append(f"{len(overlap_old)} prompts overlap train.jsonl/val.jsonl")
if {u for u, _ in train} & {u for u, _ in val}:
    fails.append("train-hard-v3 / val-hard-v3 prompt overlap")

def expect(user, ans, computed, label):
    checked["recomputed"] += 1
    if str(computed) != ans:
        fails.append(f"{label}: prompt={user!r} answer={ans!r} recomputed={computed!r}")

def fmt(x, d=2):
    s = f"{x:.{d}f}"
    return s.rstrip("0").rstrip(".") if "." in s else s

CONV = {("Nm","lb-ft"):0.737562,("lb-ft","Nm"):1.35582,("km","miles"):0.621371,
        ("miles","km"):1.60934,("kg","lb"):2.20462,("lb","kg"):0.453592,
        ("mm","inches"):0.0393701,("inches","mm"):25.4,("cm","inches"):0.393701,
        ("litres","US gallons"):0.264172,("US gallons","litres"):3.78541,
        ("kPa","psi"):0.145038,("psi","kPa"):6.89476,("bar","psi"):14.5038,
        ("watts","horsepower"):0.00134102,("horsepower","watts"):745.7,
        ("metres","feet"):3.28084,("feet","metres"):0.3048,
        ("grams","ounces"):0.035274,("ounces","grams"):28.3495,
        ("ml","US fl oz"):0.033814,("km/h","mph"):0.621371,("mph","km/h"):1.60934,
        ("litres","ml"):1000,("kg","grams"):1000,("metres","cm"):100,
        ("hours","minutes"):60,("minutes","seconds"):60,("kWh","Wh"):1000,
        ("amps","milliamps"):1000,("volts","millivolts"):1000}

for user, ans in allv3:
    m = re.search(r"spec reads ([\d.]+) (\S+(?: \S+)?)\. Convert to (.+?)\. Number only, (\d)", user)
    if m:
        v, u, to, d = float(m[1]), m[2], m[3], int(m[4])
        expect(user, ans, fmt(v * CONV[(u, to)], d), "bench-convert"); continue
    m = re.search(r"^Convert ([\d.]+) (.+?) into (.+?)\. Short answer with unit, (\d)", user)
    if m:
        expect(user, ans, f"{fmt(float(m[1]) * CONV[(m[2], m[3])], int(m[4]))} {m[3]}.", "bench-convert2"); continue
    m = re.search(r"^How many (.+?) make ([\d.]+) (.+?)\? Number only, (\d)", user)
    if m:
        expect(user, ans, fmt(float(m[2]) * CONV[(m[3], m[1])], int(m[4])), "bench-convert3"); continue
    m = re.search(r"sits at (-?\d+) C\. Convert to Fahrenheit", user)
    if m:
        expect(user, ans, fmt(int(m[1]) * 9 / 5 + 32, 1), "c-to-f"); continue
    m = re.search(r"sits at (-?\d+) F\. Convert to Celsius", user)
    if m:
        expect(user, ans, fmt((int(m[1]) - 32) * 5 / 9, 1), "f-to-c"); continue
    m = re.search(r"Bench: ([\d.]+) V supply draws ([\d.]+) A", user)
    if m:
        expect(user, ans, fmt(float(m[1]) * float(m[2]), 1), "power"); continue
    m = re.search(r"Bench: ([\d.]+) A through a ([\d.]+) ohm", user)
    if m:
        expect(user, ans, fmt(float(m[1]) * float(m[2]), 1), "v-drop"); continue
    m = re.search(r"Bench: ([\d.]+) V across ([\d.]+) ohms", user)
    if m:
        expect(user, ans, fmt(float(m[1]) / float(m[2]), 2), "current"); continue
    m = re.search(r"mass ([\d.]+) kg accelerating at ([\d.]+)", user)
    if m:
        expect(user, ans, fmt(float(m[1]) * float(m[2]), 1), "force"); continue
    m = re.search(r"Bench: ([\d.]+) N applied at ([\d.]+) m", user)
    if m:
        expect(user, ans, fmt(float(m[1]) * float(m[2]), 2), "torque"); continue
    m = re.search(r"Bench: ([\d.]+) km/h in metres per second", user)
    if m:
        expect(user, ans, fmt(float(m[1]) / 3.6, 1), "kmh-ms"); continue
    m = re.search(r"load draws ([\d.]+) W for ([\d.]+) hours", user)
    if m:
        expect(user, ans, fmt(float(m[1]) * float(m[2]), 1), "wh"); continue
    m = re.search(r"Bench: (\d+) asks used ([\d.]+) Wh", user)
    if m:
        expect(user, ans, fmt(int(m[1]) / float(m[2]), 1), "asks-wh"); continue
    m = re.search(r"measured (\d+) of (\d+) expected", user)
    if m:
        expect(user, ans, fmt(int(m[1]) / int(m[2]) * 100, 1), "percent"); continue
    m = re.search(r"is at (\d+:\d+)\. Travel takes (\d+) minutes and you want a (\d+)-minute buffer", user)
    if m:
        arrive = datetime.strptime(m[1], "%H:%M")
        leave = arrive - timedelta(minutes=int(m[2]) + int(m[3]))
        expect(user, ans, leave.strftime("%H:%M"), "leave-by"); continue
    m = re.search(r"Today is \w+ (\d{4}-\d{2}-\d{2})\. What weekday is it in (\d+) days", user)
    if m:
        base = date.fromisoformat(m[1])
        expect(user, ans, (base + timedelta(days=int(m[2]))).strftime("%A"), "weekday"); continue
    m = re.search(r"trip starts (\d{4}-\d{2}-\d{2}) and lasts (\d+) days", user)
    if m:
        base = date.fromisoformat(m[1])
        expect(user, ans, (base + timedelta(days=int(m[2]))).strftime("%Y-%m-%d"), "trip-end"); continue
    m = re.search(r"runs from (\d+:\d+) to (\d+:\d+)\. How many minutes", user)
    if m:
        a = datetime.strptime(m[1], "%H:%M"); b = datetime.strptime(m[2], "%H:%M")
        expect(user, ans, str(int((b - a).total_seconds() // 60)), "duration"); continue
    m = re.search(r"Bedtime routine: (.+), one after another", user)
    if m:
        expect(user, ans, str(sum(int(x) for x in re.findall(r"(\d+) minutes", m[1]))), "routine"); continue
    m = re.search(r"visit is in (\d+) days\. How many full weeks", user)
    if m:
        n = int(m[1]); expect(user, ans, f"{n // 7} weeks and {n % 7} days.", "weeks"); continue
    m = re.search(r"starts (\d+:\d+) and lasts (\d+) minutes\. .+ starts (\d+:\d+)\. How many free", user)
    if m:
        a = datetime.strptime(m[1], "%H:%M") + timedelta(minutes=int(m[2]))
        b = datetime.strptime(m[3], "%H:%M")
        expect(user, ans, str(int((b - a).total_seconds() // 60)), "gap"); continue
    m = re.search(r"child is (\d+) years and (\d+) months old\. How old in (\d+) months", user)
    if m:
        tot = int(m[1]) * 12 + int(m[2]) + int(m[3])
        expect(user, ans, f"{tot // 12} years and {tot % 12} months.", "age"); continue
    m = re.search(r"^Labels: (\w+) \$([\d.]+), (\w+) \$([\d.]+)\. Which item is cheaper", user)
    if m:
        expect(user, ans, (m[1] if float(m[2]) < float(m[4]) else m[3]).capitalize() + ".", "cheaper"); continue
    m = re.search(r"^Labels: \w+ \$([\d.]+), \w+ \$([\d.]+)\. How much more", user)
    if m:
        expect(user, ans, f"${abs(float(m[1]) - float(m[2])):.2f}", "price-diff"); continue
    m = re.search(r"A (\d+) g pack of \w+ costs \$([\d.]+)\. Price per 100 g", user)
    if m:
        expect(user, ans, f"${float(m[2]) / int(m[1]) * 100:.2f}", "unit-price"); continue
    m = re.search(r"is \$([\d.]+) with (\d+)% off", user)
    if m:
        expect(user, ans, f"${float(m[1]) * (1 - int(m[2]) / 100):.2f}", "discount"); continue
    m = re.search(r"You buy (\d+) of \w+ at \$([\d.]+) each, plus 13% tax", user)
    if m:
        expect(user, ans, f"${round(round(float(m[2]) * int(m[1]), 2) * 1.13, 2):.2f}", "tax-total"); continue
    # document receipts: recompute subtotal/discount/tax/total from fields
    if user.startswith("Document: RECEIPT"):
        prices = [float(x) for x in re.findall(r"\w+ \$([\d.]+)", user.split("Subtotal")[0].split("Customer:")[1].split(" ", 2)[-1])]
        sub = float(re.search(r"Subtotal: \$([\d.]+)", user)[1])
        disc = float(re.search(r"Discount: \$([\d.]+)", user)[1])
        tax = float(re.search(r"Tax: \$([\d.]+)", user)[1])
        total = float(re.search(r"Total: \$([\d.]+)", user)[1])
        checked["recomputed"] += 1
        if abs(sum(prices) - sub) > 0.011 or abs((sub - disc) * 0.13 - tax) > 0.011 \
                or abs(sub - disc + tax - total) > 0.011:
            fails.append(f"receipt arithmetic: {user!r}")
        continue
    if user.startswith("Document: ELECTRIC BILL"):
        used = int(re.search(r"Usage: (\d+) kWh", user)[1])
        rate = float(re.search(r"Rate: \$([\d.]+)/kWh", user)[1])
        charge = float(re.search(r"Energy charge: \$([\d.]+)", user)[1])
        fee = float(re.search(r"Service fee: \$([\d.]+)", user)[1])
        total = float(re.search(r"Total due: \$([\d.]+)", user)[1])
        checked["recomputed"] += 1
        if abs(round(used * rate, 2) - charge) > 0.001 or abs(charge + fee - total) > 0.001:
            fails.append(f"bill arithmetic: {user!r}")
        continue
    m = re.search(r"Torque: (\d+) Nm .*Convert the torque to lb-ft", user, re.S)
    if m:
        expect(user, ans, fmt(int(m[1]) * 0.737562, 1), "doc-torque"); continue
    # exact-JSON answers must parse
    if ans.startswith("{"):
        checked["recomputed"] += 1
        try:
            json.loads(ans)
        except Exception:
            fails.append(f"answer not valid JSON: {ans!r}")
        continue

manifest = json.loads((BASE / "manifest-hard-v3.json").read_text())
for name, h in manifest["sha256"].items():
    actual = hashlib.sha256((BASE / name).read_bytes()).hexdigest()
    if actual != h:
        fails.append(f"manifest sha mismatch {name}")
if manifest["train"] != len(train) or manifest["val"] != len(val):
    fails.append("manifest counts mismatch")

print(f"rows={checked['rows']} train={len(train)} val={len(val)} "
      f"recomputed={checked['recomputed']} overlap_old={len(overlap_old)} fails={len(fails)}")
for f in fails[:20]:
    print("FAIL", f)
sys.exit(1 if fails else 0)
