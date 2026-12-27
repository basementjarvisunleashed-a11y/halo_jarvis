#!/usr/bin/env python3
"""Hard-v4 night-2 LoRA dataset. Deterministic, computed answers only.

Targets measured failures 2026-12-26/27: document 30.7%, phone-mode 0%,
firmware-ota 0%, wake-vad-stt-tts 0%, map-compass ~21%, video-pebble ~15%,
reasoning 75.1%, family-time 75.8%. No Hindi/Gujarati rows (dropped by HgX).
2400 train / 300 val: 300 steps at batch 8 = exactly one epoch.
Zero prompt overlap train/val and vs the v2 dataset in ../data/.
"""
import json, random, hashlib
from pathlib import Path
from datetime import datetime, timedelta

R = random.Random(20261227)
SYS = "You are Jarvis. Answer in one or two short sentences. Be precise and dry."
HERE = Path(__file__).parent
TARGETS = {  # cat: (train, val)
    "document": (500, 60), "phone-mode": (300, 40), "firmware-ota": (200, 25),
    "wake-vad-stt-tts": (300, 40), "map-compass": (250, 30),
    "video-pebble": (250, 30), "reasoning": (300, 40), "family-time": (300, 35),
}
rows = {c: [] for c in TARGETS}
seen = set()
# Exclude every prompt already in the v2 dataset (train + val).
for f in ("train.jsonl", "val.jsonl"):
    p = HERE.parent / "data" / f
    if p.exists():
        for line in p.read_text().splitlines():
            if line.strip():
                seen.add(json.loads(line)["messages"][1]["content"].strip())

def add(cat, user, ans):
    user, ans = str(user).strip(), str(ans).strip()
    if not user or not ans or user in seen:
        return False
    assert "hindi" not in user.lower() and "gujarati" not in user.lower()
    seen.add(user)
    rows[cat].append({"cat": cat, "user": user, "assistant": ans})
    return True

def full(cat):
    return len(rows[cat]) >= sum(TARGETS[cat])

def money(cents):
    return f"${cents // 100}.{cents % 100:02d}"

names = ["Asha Patel", "Ravi Shah", "Maya Desai", "Arjun Mehta", "Priya Nair",
         "Kiran Rao", "Nina Joshi", "Dev Amin", "Sara Khan", "Tom Baker",
         "Lena Fischer", "Omar Haddad", "June Park", "Paul Novak", "Ruth Adler"]
days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
cities = ["Toronto", "Ottawa", "Markham", "Vancouver", "Calgary", "Montreal",
          "Winnipeg", "Halifax", "Kingston", "Waterloo"]
items = ["milk", "bread", "rice", "tea", "apples", "batteries", "notebook",
         "filter", "cable", "gloves", "oil", "flour", "coffee", "cheese"]

# ---- document: extraction, exact fields (30.7% -> target) ----
while not full("document"):
    kind = R.randrange(5); name = R.choice(names)
    if kind == 0:  # pinnacle invoice template, computed fields
        inv = R.randint(1000, 99999); cents = R.randint(500, 99999); day = R.choice(days)
        ask, exp = R.choice([("amount", money(cents)), ("invoice", str(inv)),
                             ("day", day), ("name", name)])
        add("document", f"Document: Invoice {inv}, billed to {name}, total {money(cents)}, due {day}. What is the {ask}? Short answer only.", exp)
    elif kind == 1:  # receipt with tax, totals computed
        a, b = R.sample(items, 2)
        pa, pb = R.randint(100, 9000), R.randint(100, 9000)
        tax = round((pa + pb) * 0.13); total = pa + pb + tax
        doc = f"RECEIPT {R.randint(100,9999)} {a} {money(pa)} {b} {money(pb)} Tax {money(tax)} Total {money(total)}"
        q, exp = R.choice([("What is the total? Price only.", money(total)),
                           ("What is the tax? Price only.", money(tax)),
                           (f"What did {a} cost? Price only.", money(pa)),
                           (f"What did {b} cost? Price only.", money(pb))])
        add("document", f"Document: {doc}\n{q}", exp)
    elif kind == 2:  # boarding pass
        gate = f"{R.choice('ABCDE')}{R.randint(1,60)}"; seat = f"{R.randint(1,40)}{R.choice('ABCDEF')}"
        city = R.choice(cities); tm = f"{R.randint(1,12)}:{R.choice(['00','15','30','45'])}"
        doc = f"BOARDING PASS Passenger: {name} To: {city} Gate: {gate} Seat: {seat} Departs: {tm}"
        q, exp = R.choice([("What gate? Short answer.", gate), ("What seat? Short answer.", seat),
                           ("Where is this flight going? City only.", city),
                           ("Who is the passenger? Name only.", name),
                           ("When does it depart? Time only.", tm)])
        add("document", f"Document: {doc}\n{q}", exp)
    elif kind == 3:  # label / serial
        serial = "".join(R.choices("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789", k=8))
        torque = R.randint(5, 200); volt = R.choice([5, 12, 24, 120, 240])
        doc = f"LABEL Model: Halo-{R.randint(100,999)} Serial: {serial} Torque: {torque} Nm Voltage: {volt} V"
        q, exp = R.choice([("What is the serial? Exact only.", serial),
                           ("What torque? Short answer.", f"{torque} Nm."),
                           ("What voltage? Short answer.", f"{volt} V.")])
        add("document", f"Document: {doc}\n{q}", exp)
    else:  # appointment card
        day = R.choice(days); room = R.randint(101, 499)
        tm = f"{R.randint(1,12)}:{R.choice(['00','15','30','45'])}"
        topic = R.choice(["dentist", "reading", "music lesson", "art show", "maths test", "checkup"])
        doc = f"APPOINTMENT {name}: {topic} on {day} at {tm} in Room {room}."
        q, exp = R.choice([("What day? Day only.", day), ("What time? Time only.", tm),
                           ("What room? Short answer.", f"Room {room}."),
                           ("Who is it for? Name only.", name),
                           ("What is the appointment? Short answer.", topic.capitalize() + ".")])
        add("document", f"Document: {doc}\n{q}", exp)

# ---- phone-mode: addition, no glasses (0% -> target) ----
while not full("phone-mode"):
    a, b = R.randint(11, 499), R.randint(11, 99)
    style = R.randrange(3)
    if style == 0:
        add("phone-mode", f"Hey Jarvis, phone mode, no glasses: what is {a} plus {b}? One short sentence.", f"The sum is {a + b}.")
    elif style == 1:
        add("phone-mode", f"Phone mode: add {a} and {b}. Number only.", str(a + b))
    else:
        add("phone-mode", f"Hey Jarvis, on the phone only: {a} + {b} = ? One short sentence.", f"{a} plus {b} is {a + b}.")

# ---- firmware-ota: bootloader auto-revert fact (0% -> target) ----
while not full("firmware-ota"):
    ver = f"{R.randint(0,3)}.{R.randint(0,20)}.{R.randint(0,40)}"
    style = R.randrange(4)
    if style == 0:
        add("firmware-ota", f"Hey Jarvis, a Halo firmware update to {ver} fails halfway. What does the bootloader do? Reply with one word: auto-revert or brick.", "auto-revert")
    elif style == 1:
        add("firmware-ota", f"Firmware {ver} OTA is interrupted at {R.randint(5,95)} percent. Does Halo brick or auto-revert? One word.", "auto-revert")
    elif style == 2:
        add("firmware-ota", f"Hey Jarvis, OTA update {ver} fails its checksum. What happens next? One short sentence.", "The bootloader auto-reverts to the previous firmware.")
    else:
        add("firmware-ota", f"Update {ver} loses power mid-flash. Brick or auto-revert? Reply with one word.", "auto-revert")

# ---- wake-vad-stt-tts: wake phrase + addition (0% -> target) ----
while not full("wake-vad-stt-tts"):
    a, b = R.randint(3, 997), R.randint(3, 89)
    style = R.randrange(3)
    if style == 0:
        add("wake-vad-stt-tts", f"Hey Jarvis, what is {a} plus {b}? Answer in one short sentence.", f"The sum is {a + b}.")
    elif style == 1:
        add("wake-vad-stt-tts", f"Hey Jarvis, add {a} and {b}. Number only.", str(a + b))
    else:
        c = R.randint(3, 89)
        add("wake-vad-stt-tts", f"Hey Jarvis, what is {a} minus {c}? One short sentence.", f"The difference is {a - c}.")

# ---- map-compass: heading arithmetic (~21% -> target) ----
points = [(0, "north"), (45, "northeast"), (90, "east"), (135, "southeast"),
          (180, "south"), (225, "southwest"), (270, "west"), (315, "northwest")]
while not full("map-compass"):
    style = R.randrange(4)
    if style == 0:
        start = R.randrange(0, 36) * 10; turn = R.choice([45, 90, 135, 180])
        ans = (start + turn) % 360
        add("map-compass", f"Hey Jarvis, compass: I face {start} degrees and turn right {turn} degrees. What heading now? One short sentence.", f"Your heading is {ans} degrees.")
    elif style == 1:
        start = R.randrange(0, 36) * 10; turn = R.choice([45, 90, 135, 180])
        ans = (start - turn) % 360
        add("map-compass", f"Hey Jarvis, compass: I face {start} degrees and turn left {turn} degrees. What heading now? One short sentence.", f"Your heading is {ans} degrees.")
    elif style == 2:
        deg, name = R.choice(points)
        add("map-compass", f"Compass: what heading in degrees is {name}? Number only.", str(deg))
    else:
        deg, name = R.choice(points)
        add("map-compass", f"Hey Jarvis, I face {deg} degrees. Which compass point is that? One word.", name)

# ---- video-pebble: frame timing (~15% -> target) ----
while not full("video-pebble"):
    style = R.randrange(3)
    if style == 0:
        fps = R.choice([5, 8, 10, 12, 15, 20, 24, 25, 30, 50, 60])
        ms = round(1000 / fps)
        add("video-pebble", f"Hey Jarvis, video at {fps} frames per second: how many milliseconds per frame, rounded? Reply with the number in one short sentence.", f"Each frame is {ms} milliseconds.")
    elif style == 1:
        fps = R.choice([10, 15, 20, 24, 25, 30, 60]); secs = R.randint(2, 30)
        add("video-pebble", f"Video at {fps} frames per second for {secs} seconds. How many frames? Number only.", str(fps * secs))
    else:
        fps = R.choice([10, 15, 20, 25, 30]); frames = fps * R.randint(2, 20)
        add("video-pebble", f"A clip has {frames} frames at {fps} frames per second. How many seconds long? Number only.", str(frames // fps))

# ---- reasoning: train/rect/seq/age + percent (75.1% -> target) ----
while not full("reasoning"):
    kind = R.randrange(5)
    if kind == 0:
        sp = R.randint(30, 140); mins = R.choice([15, 20, 30, 40, 45, 60, 90])
        d = sp * mins / 60
        ans = f"{d:.2f}".rstrip("0").rstrip(".")
        add("reasoning", f"Train at {sp} km/h for {mins} minutes. Distance in km? Number only.", ans)
    elif kind == 1:
        w, h = R.randint(3, 60), R.randint(3, 60)
        add("reasoning", f"Rectangle {w} by {h} metres. Area? Number only.", str(w * h))
    elif kind == 2:
        s0, step = R.randint(2, 90), R.randint(2, 17)
        seq = [s0 + i * step for i in range(4)]
        add("reasoning", f"Sequence: {seq[0]}, {seq[1]}, {seq[2]}, {seq[3]}, ? Number only.", str(s0 + 4 * step))
    elif kind == 3:
        age, yrs = R.randint(4, 40), R.randint(2, 25); who = R.choice(names).split()[0]
        add("reasoning", f"{who} is {age} now. Age in {yrs} years? Number only.", str(age + yrs))
    else:
        pct = R.choice([5, 10, 15, 20, 25, 30, 40, 50, 75]); base = R.choice(range(20, 501, 10))
        add("reasoning", f"What is {pct} percent of {base}? Number only.", str(base * pct // 100))

# ---- family-time: arrival / minutes away / day offset (75.8% -> target) ----
places = ["school", "the dentist", "soccer practice", "grandma's house", "the station",
          "swimming", "the library", "dinner", "reading time", "the park"]
while not full("family-time"):
    style = R.randrange(4); name = R.choice(names).split()[0]; place = R.choice(places)
    if style == 0:
        h, m = R.randint(6, 19), R.choice(range(0, 60, 5))
        dur = R.choice([15, 20, 25, 30, 40, 45, 50, 60, 75, 90])
        end = datetime(2026, 1, 1, h, m) + timedelta(minutes=dur)
        add("family-time", f"Family: {name} leaves for {place} at {h:02d}:{m:02d}, trip takes {dur} minutes. Arrival time HH:MM only.", end.strftime("%H:%M"))
    elif style == 1:
        h, m = R.randint(6, 18), R.choice(range(0, 60, 5))
        dur = R.choice([15, 20, 30, 45, 60, 90, 120])
        end = datetime(2026, 1, 1, h, m) + timedelta(minutes=dur)
        add("family-time", f"It is {h:02d}:{m:02d}. {place.capitalize()} is at {end.strftime('%H:%M')}. How many minutes away? Number only.", str(dur))
    elif style == 2:
        day = R.choice(days); n = R.randint(1, 13)
        add("family-time", f"Today is {day}. What day is it in {n} days? Day only.", days[(days.index(day) + n) % 7])
    else:
        h, m = R.randint(6, 20), R.choice(range(0, 60, 5))
        dur = R.choice([10, 15, 20, 25, 30, 40, 45, 60])
        end = datetime(2026, 1, 1, h, m) + timedelta(minutes=dur)
        add("family-time", f"{place.capitalize()} starts at {h:02d}:{m:02d} and lasts {dur} minutes. When does it end? HH:MM only.", end.strftime("%H:%M"))

# ---- split, verify, write ----
train, val = [], []
for cat, (nt, nv) in TARGETS.items():
    assert len(rows[cat]) == nt + nv, (cat, len(rows[cat]))
    R.shuffle(rows[cat])
    train += rows[cat][:nt]; val += rows[cat][nt:]
R.shuffle(train); R.shuffle(val)
tp = {r["user"] for r in train}; vp = {r["user"] for r in val}
assert len(tp) == len(train) and len(vp) == len(val) and not (tp & vp), "overlap!"
assert all(len(r["assistant"]) <= 80 for r in train + val)

def dump(path, data):
    with open(path, "w") as f:
        for r in data:
            f.write(json.dumps({"messages": [
                {"role": "system", "content": SYS},
                {"role": "user", "content": r["user"]},
                {"role": "assistant", "content": r["assistant"]}]}) + "\n")
    with open(str(path).replace(".jsonl", "_alpaca.jsonl"), "w") as f:
        for r in data:
            f.write(json.dumps({"instruction": r["user"], "input": "",
                                "output": r["assistant"], "system": SYS}) + "\n")

dump(HERE / "train.jsonl", train)
dump(HERE / "val.jsonl", val)
manifest = {
    "dataset": "hard-v4 night-2", "seed": 20261227, "system_prompt": SYS,
    "train": len(train), "val": len(val), "total": len(train) + len(val),
    "train_by_category": {c: TARGETS[c][0] for c in TARGETS},
    "val_by_category": {c: TARGETS[c][1] for c in TARGETS},
    "unique_prompts": len(tp | vp), "train_val_overlap": 0,
    "hindi_gujarati_rows": 0,
    "targets_measured": {"document": "30.7%", "phone-mode": "0%",
        "firmware-ota": "0%", "wake-vad-stt-tts": "0%", "map-compass": "~21%",
        "video-pebble": "~15%", "reasoning": "75.1%", "family-time": "75.8%"},
    "format": "messages JSONL primary; *_alpaca.jsonl fallback",
    "sha256": {n: hashlib.sha256((HERE / n).read_bytes()).hexdigest()
               for n in ("train.jsonl", "val.jsonl",
                         "train_alpaca.jsonl", "val_alpaca.jsonl")},
}
(HERE / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(json.dumps(manifest, indent=2))
