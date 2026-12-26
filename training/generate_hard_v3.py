#!/usr/bin/env python3
"""Generate hard-category v3 dataset for Halo Jarvis LoRA run 2.

Deterministic (seed 20261226). Targets the weak categories measured in
the 24-hour pinnacle stress (2026-12-25): translation 0/24, bench-unit
12.3%, document 38.5%, family-time 45.8%, plus small price-compare and
memory/JSON slices to prevent forgetting strong categories.

Every answer is computed by this code (arithmetic, conversions, time,
extraction) or composed from fixed Hindi/Gujarati dictionaries in the
same roman-transliteration style as training/data/train.jsonl.
No model-generated answers. Prompts are deduplicated against
train.jsonl AND val.jsonl (val is never trained on) and within v3.
"""
import json, random, hashlib
from collections import Counter
from datetime import datetime, timedelta, date
from pathlib import Path

R = random.Random(20261226)
SYS = "You are Jarvis. Answer in one or two short sentences. Be precise and dry."
BASE = Path(__file__).parent / "data"

def load_prompts(name):
    p = BASE / name
    if not p.exists():
        return set()
    return {json.loads(l)["messages"][1]["content"] for l in p.read_text().splitlines() if l.strip()}

seen = load_prompts("train.jsonl") | load_prompts("val.jsonl")
out = []

def add(cat, user, ans):
    user, ans = str(user).strip(), str(ans).strip()
    if not user or not ans or user in seen:
        return False
    seen.add(user)
    out.append({"cat": cat, "user": user, "assistant": ans})
    return True

def count(cat):
    return sum(1 for x in out if x["cat"] == cat)

def fmt(x, d=2):
    s = f"{x:.{d}f}"
    return s.rstrip("0").rstrip(".") if "." in s else s

def money(x):
    return f"${x:.2f}"

TARGETS = {"translation": 2800, "bench-unit": 1600, "document": 1200,
           "family-time": 1200, "price-compare": 600, "memory-json": 600}

# ---------------- translation (Hindi/Gujarati, roman transliteration) ----
# (english, hindi, gujarati) nouns — extends the v2 vocabulary.
nouns = [
    ("water","paani","paani"),("food","khaana","khaavanu"),("house","ghar","ghar"),
    ("school","vidyaalay","shaala"),("book","kitaab","chopdi"),("friend","dost","mitra"),
    ("milk","doodh","doodh"),("tea","chai","chaa"),("car","gaadi","gaadi"),
    ("road","sadak","rasto"),("city","sheher","sheher"),("market","bazaar","bajaar"),
    ("shop","dukaan","dukaan"),("phone","phone","phone"),("key","chaabi","chaavi"),
    ("bag","thaila","theli"),("chair","kursi","khurshi"),("table","mez","table"),
    ("window","khidki","baari"),("door","darwaaza","darvaajo"),("son","beta","dikro"),
    ("daughter","beti","dikri"),("mother","maa","baa"),("father","pita","pappa"),
    ("doctor","doctor","doctor"),("train","train","train"),("money","paisa","paisa"),
    ("name","naam","naam"),("help","madad","madad"),("village","gaon","gaam"),
    ("rice","chaawal","chokha"),("bread","roti","rotli"),("apple","seb","safarjan"),
    ("banana","kela","kela"),("mango","aam","keri"),("sugar","cheeni","khaand"),
    ("salt","namak","mithu"),("shirt","kameez","khamees"),("shoes","joote","pagarkha"),
    ("glasses","chashma","chashma"),("watch","ghadi","ghadiyaal"),("pen","kalam","pen"),
    ("paper","kaagaz","kaagal"),("box","dabba","dabbo"),("bottle","botal","botal"),
    ("plate","thali","thaali"),("spoon","chammach","chamchi"),("bed","bistar","palang"),
    ("room","kamra","orodo"),("kitchen","rasoi","rasodu"),("garden","bageecha","bageecho"),
    ("tree","ped","zaad"),("flower","phool","phool"),("rain","baarish","varsaad"),
    ("sun","sooraj","sooraj"),("moon","chaand","chandra"),("dog","kutta","kutro"),
    ("cat","billi","biladi"),("horse","ghoda","ghodo"),("cow","gaay","gaay"),
    ("bicycle","saikal","saikal"),("bus","bus","bus"),("ticket","ticket","ticket"),
    ("letter","patra","patra"),("gift","tohfa","bhet"),("toy","khilona","ramkadu"),
    ("ball","gend","dado"),("game","khel","ramat"),("song","gaana","geet"),
    ("story","kahaani","vaarta"),("photo","tasveer","photo"),("map","naksha","naksho"),
]
colors = [("red","laal","laal"),("blue","neela","vaadli"),("green","hara","leelo"),
          ("yellow","peela","peelo"),("black","kaala","kaalu"),("white","safed","safed"),
          ("orange","narangi","kesari"),("pink","gulaabi","gulaabi")]
adjs = [("big","bada","motu"),("small","chhota","naanu"),("new","naya","navu"),
        ("old","puraana","junu"),("hot","garam","garam"),("cold","thanda","thandu"),
        ("good","accha","saaru"),("fast","tez","zadpi"),("slow","dheere","dheemu")]
nums = [(1,"ek","ek"),(2,"do","be"),(3,"teen","tran"),(4,"chaar","chaar"),(5,"paanch","paanch"),
        (6,"chheh","chha"),(7,"saat","saat"),(8,"aath","aath"),(9,"nau","nav"),(10,"dus","das"),
        (11,"gyarah","agiyaar"),(12,"baarah","baar"),(13,"terah","ter"),(14,"chaudah","chauda"),
        (15,"pandrah","pandar"),(16,"solah","sol"),(17,"satrah","sattar"),(18,"atharah","athaar"),
        (19,"unnees","oganees"),(20,"bees","vees"),(21,"ikkees","ekvees"),(22,"baaees","baavees"),
        (23,"teis","trevees"),(24,"chaubees","chovees"),(25,"pachchees","pachchees"),
        (26,"chhabbees","chhavees"),(27,"sattaaees","sattaavees"),(28,"atthaaees","athaavees"),
        (29,"untees","ogantrees"),(30,"tees","trees")]
days = [("Monday","Somvaar","Somvaar"),("Tuesday","Mangalvaar","Mangalvaar"),
        ("Wednesday","Budhvaar","Budhvaar"),("Thursday","Guruvaar","Guruvaar"),
        ("Friday","Shukravaar","Shukravaar"),("Saturday","Shanivaar","Shanivaar"),
        ("Sunday","Ravivaar","Ravivaar")]
whens = [("today","aaj","aaje"),("tomorrow","kal","kaale"),("now","abhi","hamna"),
         ("later","baad mein","pachhi"),("in the morning","subah","savaare"),
         ("at night","raat ko","raate")]
places = [("near","paas","najik"),("far","door","door"),("here","yahaan","ahiya"),
          ("there","wahaan","tya"),("inside","andar","andar"),("outside","baahar","bahaar")]
# Fixed everyday sentence pairs (english, hindi, gujarati), hand-checked.
phrases = [
    ("I am ready.","Main taiyaar hoon.","Hu taiyaar chhu."),
    ("We are going home.","Hum ghar ja rahe hain.","Ame ghar jaaiye chhiye."),
    ("Please sit here.","Kripya yahaan baithiye.","Maherbaani ahiya beso."),
    ("The food is hot.","Khaana garam hai.","Khaavanu garam chhe."),
    ("I am hungry.","Mujhe bhookh lagi hai.","Mane bhukh laagi chhe."),
    ("I am thirsty.","Mujhe pyaas lagi hai.","Mane taras laagi chhe."),
    ("What is your name?","Aapka naam kya hai?","Tamaaru naam shu chhe?"),
    ("My name is Jarvis.","Mera naam Jarvis hai.","Maaru naam Jarvis chhe."),
    ("Thank you very much.","Bahut dhanyavaad.","Khub aabhaar."),
    ("See you tomorrow.","Kal milte hain.","Kaale maliye."),
    ("Be careful.","Dhyaan se.","Saavdhaan raho."),
    ("Wait for me.","Mera intezaar karo.","Maari raah juo."),
    ("Come with me.","Mere saath aao.","Maari saathe aavo."),
    ("It is raining.","Baarish ho rahi hai.","Varsaad pade chhe."),
    ("The child is happy.","Baccha khush hai.","Baalak khush chhe."),
    ("We need more time.","Humein aur samay chahiye.","Aapne vadhaare samay joiye chhe."),
    ("The door is open.","Darwaaza khula hai.","Darvaajo khullo chhe."),
    ("The door is closed.","Darwaaza band hai.","Darvaajo bandh chhe."),
    ("I do not understand.","Main nahi samjha.","Hu samjyo nathi."),
    ("Please say it again.","Kripya phir se kahiye.","Maherbaani farithi kaho."),
    ("Slowly, please.","Dheere, kripya.","Dheeme, maherbaani."),
    ("The train is late.","Train der se hai.","Train modu chhe."),
    ("We are almost there.","Hum lagbhag pahunch gaye.","Ame lagbhag pahonchi gaya."),
    ("Good morning, everyone.","Sabko shubh prabhaat.","Badhaane shubh savaar."),
    ("Good night, sleep well.","Shubh raatri, acchi neend lo.","Shubh raatri, saari ungh lo."),
    ("The baby is sleeping.","Baccha so raha hai.","Baalak sue chhe."),
    ("Dinner is ready.","Khaana taiyaar hai.","Jamvanu taiyaar chhe."),
    ("Wash your hands.","Apne haath dho lo.","Tamaara haath dhoi lo."),
    ("Put on your shoes.","Apne joote pehno.","Tamaara pagarkha pahero."),
    ("Time to go to school.","Vidyaalay jaane ka samay hai.","Shaalae javaano samay chhe."),
]

def translation_row():
    en, hi, gu = R.choice(nouns)
    lang = R.choice(["Hindi", "Gujarati"])
    w = hi if lang == "Hindi" else gu
    t = R.randrange(12)
    if t == 0:
        wen, whi, wgu = R.choice(whens); ww = whi if lang == "Hindi" else wgu
        add("translation", f"Translate to {lang}: I need the {en} {wen}.",
            f"Mujhe {ww} {w} chahiye." if lang == "Hindi" else f"Mane {ww} {w} joiye chhe.")
    elif t == 1:
        pen, phi, pgu = R.choice(places); pw = phi if lang == "Hindi" else pgu
        add("translation", f"Translate to {lang}: The {en} is {pen}.",
            f"{w.capitalize()} {pw} hai." if lang == "Hindi" else f"{w.capitalize()} {pw} chhe.")
    elif t == 2:
        n, nhi, ngu = R.choice(nums); nw = nhi if lang == "Hindi" else ngu
        add("translation", f"Translate to {lang}: Please bring {n} ({en}).",
            f"Kripya {nw} {w} laaiye." if lang == "Hindi" else f"Maherbaani {nw} {w} laavo.")
    elif t == 3:
        cen, chi, cgu = R.choice(colors); cw = chi if lang == "Hindi" else cgu
        add("translation", f"Colour check — translate to {lang}: My {en} is {cen}.",
            f"Mera {w} {cw} hai." if lang == "Hindi" else f"Maaru {w} {cw} chhe.")
    elif t == 4:
        aen, ahi, agu = R.choice(adjs); aw = ahi if lang == "Hindi" else agu
        add("translation", f"Translate to {lang}: the {aen} {en}. Short phrase only.",
            f"{aw} {w}")
    elif t == 5:
        den, dhi, dgu = R.choice(days); dw = dhi if lang == "Hindi" else dgu
        add("translation", f"Translate to {lang}: We go to the {en} on {den}.",
            f"Hum {dw} ko {w} jaate hain." if lang == "Hindi" else f"Ame {dw} e {w} jaaiye chhiye.")
    elif t == 6:
        pen, phi, pgu = R.choice(phrases); pw = phi if lang == "Hindi" else pgu
        style = R.randrange(3)
        if style == 0:
            add("translation", f"Say in {lang}: {pen}", pw)
        elif style == 1:
            add("translation", f"Family phrase — translate to {lang}: {pen}", pw)
        else:
            add("translation", f"A family member says '{pw}' in {lang}. Translate to English. Short answer.", pen)
    elif t == 7:
        n, nhi, ngu = R.choice(nums[20:]); nw = nhi if lang == "Hindi" else ngu
        add("translation", f"Counting — how do you say {n} in {lang}? One word only.", nw)
    elif t == 8:
        # reverse: transliterated sentence -> english
        wen, whi, wgu = R.choice(whens); ww = whi if lang == "Hindi" else wgu
        sent = f"Mujhe {ww} {w} chahiye." if lang == "Hindi" else f"Mane {ww} {w} joiye chhe."
        add("translation", f"Translate from {lang} to English: {sent}",
            f"I need the {en} {wen}.")
    elif t == 9:
        en2, hi2, gu2 = R.choice(nouns)
        if en2 == en:
            return
        w2 = hi2 if lang == "Hindi" else gu2
        add("translation", f"Translate to {lang}: The {en} and the {en2} are here.",
            f"{w.capitalize()} aur {w2} yahaan hain." if lang == "Hindi"
            else f"{w.capitalize()} ane {w2} ahiya chhe.")
    elif t == 10:
        n, nhi, ngu = R.choice(nums); nw = nhi if lang == "Hindi" else ngu
        cen, chi, cgu = R.choice(colors); cw = chi if lang == "Hindi" else cgu
        add("translation", f"Translate to {lang}: I see {n} ({cen} {en}).",
            f"Main {nw} {cw} {w} dekhta hoon." if lang == "Hindi"
            else f"Hu {nw} {cw} {w} jou chhu.")
    else:
        add("translation", f"Translate '{en}' to {lang}, then say where it is: near. Short answer.",
            f"{w.capitalize()}. " + (f"{w.capitalize()} paas hai." if lang == "Hindi"
                                      else f"{w.capitalize()} najik chhe."))

# ---------------- bench-unit ----------------------------------------------
# (from, to, factor) exact/standard conversion factors.
conv = [("Nm","lb-ft",0.737562),("lb-ft","Nm",1.35582),("km","miles",0.621371),
        ("miles","km",1.60934),("kg","lb",2.20462),("lb","kg",0.453592),
        ("mm","inches",0.0393701),("inches","mm",25.4),("cm","inches",0.393701),
        ("litres","US gallons",0.264172),("US gallons","litres",3.78541),
        ("kPa","psi",0.145038),("psi","kPa",6.89476),("bar","psi",14.5038),
        ("watts","horsepower",0.00134102),("horsepower","watts",745.7),
        ("metres","feet",3.28084),("feet","metres",0.3048),
        ("grams","ounces",0.035274),("ounces","grams",28.3495),
        ("ml","US fl oz",0.033814),("km/h","mph",0.621371),("mph","km/h",1.60934),
        ("litres","ml",1000),("kg","grams",1000),("metres","cm",100),
        ("hours","minutes",60),("minutes","seconds",60),("kWh","Wh",1000),
        ("amps","milliamps",1000),("volts","millivolts",1000)]
parts = ["bolt","bracket","shaft","pipe","panel","motor","pump","wheel","frame",
         "tank","cable","plate","valve","gear","housing","flange","bearing","rotor"]

def bench_row():
    t = R.random()
    if t < 0.55:
        u, to, f = R.choice(conv)
        v = R.choice([R.randint(1, 900), round(R.uniform(0.5, 400), 1),
                      round(R.uniform(0.1, 90), 2)])
        d = R.choice([1, 2, 2, 3])
        ans = fmt(v * f, d)
        style = R.randrange(3)
        if style == 0:
            add("bench-unit", f"Bench check: a {R.choice(parts)} spec reads {v} {u}. Convert to {to}. Number only, {d} decimal places max.", ans)
        elif style == 1:
            add("bench-unit", f"Convert {v} {u} into {to}. Short answer with unit, {d} decimal places max.", f"{ans} {to}.")
        else:
            add("bench-unit", f"How many {to} make {v} {u}? Number only, {d} decimal places max.", ans)
    elif t < 0.65:
        if R.random() < 0.5:
            v = R.randint(-40, 150)
            add("bench-unit", f"Bench check: a {R.choice(parts)} sits at {v} C. Convert to Fahrenheit. Number only.", fmt(v * 9 / 5 + 32, 1))
        else:
            v = R.randint(-40, 300)
            add("bench-unit", f"Bench check: a {R.choice(parts)} sits at {v} F. Convert to Celsius. Number only, 1 decimal place max.", fmt((v - 32) * 5 / 9, 1))
    elif t < 0.75:
        # electrical: P = V*I, V = I*R, I = V/R
        kind = R.randrange(3)
        if kind == 0:
            v, i = R.choice([5, 12, 24, 48, 120, 240]), round(R.uniform(0.5, 30), 1)
            add("bench-unit", f"Bench: {v} V supply draws {i} A. Power in watts? Number only.", fmt(v * i, 1))
        elif kind == 1:
            i, r = round(R.uniform(0.5, 20), 1), R.choice([2, 4, 5, 10, 20, 50, 100])
            add("bench-unit", f"Bench: {i} A through a {r} ohm resistor. Voltage drop in volts? Number only.", fmt(i * r, 1))
        else:
            v, r = R.choice([5, 12, 24, 48]), R.choice([2, 3, 4, 6, 8, 12, 24])
            add("bench-unit", f"Bench: {v} V across {r} ohms. Current in amps? Number only, 2 decimal places max.", fmt(v / r, 2))
    elif t < 0.85:
        # mechanics: F = m*a, torque = F*r, speed km/h -> m/s
        kind = R.randrange(3)
        if kind == 0:
            m, a = R.randint(2, 500), round(R.uniform(0.5, 12), 1)
            add("bench-unit", f"Bench: mass {m} kg accelerating at {a} m/s2. Force in newtons? Number only.", fmt(m * a, 1))
        elif kind == 1:
            f_, r = R.randint(10, 900), round(R.uniform(0.05, 1.5), 2)
            add("bench-unit", f"Bench: {f_} N applied at {r} m lever arm. Torque in Nm? Number only, 2 decimal places max.", fmt(f_ * r, 2))
        else:
            v = R.choice([18, 36, 54, 72, 90, 108, 126, 144])
            add("bench-unit", f"Bench: {v} km/h in metres per second? Number only.", fmt(v / 3.6, 1))
    elif t < 0.93:
        # two-step / rate: Wh from W and hours; tokens per Wh style rates
        if R.random() < 0.5:
            w, h = R.randint(20, 400), round(R.uniform(0.5, 12), 1)
            add("bench-unit", f"Bench: a load draws {w} W for {h} hours. Energy in Wh? Number only.", fmt(w * h, 1))
        else:
            asks, wh = R.randint(100, 5000), round(R.uniform(5, 200), 1)
            add("bench-unit", f"Bench: {asks} asks used {wh} Wh. Asks per Wh? Number only, 1 decimal place max.", fmt(asks / wh, 1))
    else:
        # percent / ratio bench checks
        a, b = R.randint(20, 900), R.randint(20, 900)
        if a == b:
            return
        add("bench-unit", f"Bench: measured {a} of {b} expected. Percent of expected? Number only, 1 decimal place max.", fmt(a / b * 100, 1))

# ---------------- document -------------------------------------------------
names = ["Asha Patel","Ravi Shah","Maya Desai","Arjun Mehta","Priya Nair","Kiran Rao",
         "Nina Joshi","Dev Amin","Sara Khan","Tom Becker","Lena Fischer","Omar Haddad"]
items = ["milk","bread","rice","tea","apples","batteries","notebook","filter","cable",
         "gloves","oil","flour","cheese","yogurt","pasta","soap","towels","paint"]
cities = ["Toronto","Ottawa","Markham","Vancouver","Calgary","Montreal","Winnipeg","Halifax"]

def document_row():
    kind = R.randrange(6)
    name = R.choice(names)
    num = R.randint(10000, 999999)
    if kind == 0:  # receipt with discount + tax, computed fields
        a, b, c = R.sample(items, 3)
        pa, pb, pc = (round(R.uniform(1, 80), 2) for _ in range(3))
        sub = round(pa + pb + pc, 2)
        disc = round(sub * R.choice([0.05, 0.1, 0.15, 0.2]), 2)
        tax = round((sub - disc) * 0.13, 2)
        total = round(sub - disc + tax, 2)
        doc = (f"RECEIPT {num} Store: NorthMart Customer: {name} {a} {money(pa)} "
               f"{b} {money(pb)} {c} {money(pc)} Subtotal: {money(sub)} "
               f"Discount: {money(disc)} Tax: {money(tax)} Total: {money(total)}")
        q, ans = R.choice([
            ("What is the subtotal? Price only.", money(sub)),
            ("How much discount was given? Price only.", money(disc)),
            ("What is the total after discount and tax? Price only.", money(total)),
            (f"What did the {b} cost? Price only.", money(pb)),
            ("Which store issued this? Name only.", "NorthMart"),
            ("What is the receipt number? Number only.", str(num))])
        add("document", f"Document: {doc}\n{q}", ans)
    elif kind == 1:  # appointment card
        day = R.choice(days)[0]
        h, m = R.randint(8, 17), R.choice([0, 15, 30, 45])
        room = R.randint(101, 899)
        doc = (f"APPOINTMENT {num} Patient: {name} Clinic: Maple Health "
               f"Day: {day} Time: {h}:{m:02d} Room: {room} Bring: health card")
        q, ans = R.choice([
            ("What day is the appointment? Day only.", day),
            ("What time? Time only.", f"{h}:{m:02d}"),
            ("Which room? Short answer.", f"Room {room}."),
            ("Who is the patient? Name only.", name),
            ("What should they bring? Short answer.", "A health card.")])
        add("document", f"Document: {doc}\n{q}", ans)
    elif kind == 2:  # shipping label
        city = R.choice(cities)
        weight = round(R.uniform(0.2, 30), 1)
        code = "".join(R.choices("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789", k=10))
        doc = (f"SHIPPING LABEL To: {name}, {city} Tracking: {code} "
               f"Weight: {weight} kg Service: Express Boxes: {R.randint(1, 9)}")
        q, ans = R.choice([
            ("What is the tracking code? Exact only.", code),
            ("Which city is it going to? City only.", city),
            ("What is the weight? Short answer.", f"{weight} kg."),
            ("Who is it addressed to? Name only.", name)])
        add("document", f"Document: {doc}\n{q}", ans)
    elif kind == 3:  # utility bill with computed difference
        used = R.randint(120, 2400)
        rate = R.choice([0.12, 0.15, 0.18, 0.21])
        charge = round(used * rate, 2)
        fee = round(R.uniform(5, 40), 2)
        total = round(charge + fee, 2)
        doc = (f"ELECTRIC BILL Account: {num} Customer: {name} Usage: {used} kWh "
               f"Rate: ${rate}/kWh Energy charge: {money(charge)} "
               f"Service fee: {money(fee)} Total due: {money(total)}")
        q, ans = R.choice([
            ("How much electricity was used? Short answer.", f"{used} kWh."),
            ("What is the total due? Price only.", money(total)),
            ("What is the energy charge? Price only.", money(charge)),
            ("What is the account number? Number only.", str(num))])
        add("document", f"Document: {doc}\n{q}", ans)
    elif kind == 4:  # meeting note with action owner + deadline
        day = R.choice(days)[0]
        topic = R.choice(["budget review","safety audit","design sync","training plan",
                          "release checklist","inventory count"])
        doc = (f"MEETING NOTE {num} Topic: {topic} Owner: {name} "
               f"Deadline: {day} Attendees: {R.randint(3, 14)} Room: {R.randint(101, 499)}")
        q, ans = R.choice([
            ("Who owns the follow-up? Name only.", name),
            ("What is the deadline day? Day only.", day),
            ("What is the topic? Short answer.", topic.capitalize() + ".")])
        add("document", f"Document: {doc}\n{q}", ans)
    else:  # device label, computed conversion asked from doc field
        torque = R.randint(5, 400)
        volt = R.choice([5, 12, 24, 48, 120, 240])
        serial = "".join(R.choices("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789", k=9))
        doc = (f"DEVICE LABEL Model: Halo-{R.randint(100, 999)} Serial: {serial} "
               f"Torque: {torque} Nm Voltage: {volt} V Mass: {R.randint(1, 90)} kg")
        q, ans = R.choice([
            ("What is the serial? Exact only.", serial),
            ("Convert the torque to lb-ft. Number only, 1 decimal place max.",
             fmt(torque * 0.737562, 1)),
            ("What voltage? Short answer.", f"{volt} V.")])
        add("document", f"Document: {doc}\n{q}", ans)

# ---------------- family-time ----------------------------------------------
events = ["school pickup","dinner","bedtime","soccer practice","reading time",
          "the dentist","grandma's call","homework","bath time","the train",
          "piano lesson","library visit","swimming class","family movie"]

def tstr(dt):
    return dt.strftime("%H:%M")  # 24-hour: unambiguous

def family_row():
    t = R.randrange(7)
    ev = R.choice(events)
    if t == 0:  # leave-by: arrival - travel - buffer
        h, m = R.randint(7, 19), R.choice([0, 15, 30, 45])
        travel, buffer_ = R.choice([10, 15, 20, 25, 30, 40, 45]), R.choice([5, 10, 15])
        arrive = datetime(2026, 1, 1, h, m)
        leave = arrive - timedelta(minutes=travel + buffer_)
        add("family-time",
            f"{ev.capitalize()} is at {tstr(arrive)}. Travel takes {travel} minutes and you want a {buffer_}-minute buffer. When do you leave? Time only.",
            tstr(leave))
    elif t == 1:  # date + n days -> weekday + date
        base = date(2026, R.randint(1, 12), R.randint(1, 28))
        n = R.randint(1, 60)
        target = base + timedelta(days=n)
        if R.random() < 0.5:
            add("family-time",
                f"Today is {base.strftime('%A %Y-%m-%d')}. What weekday is it in {n} days? Day only.",
                target.strftime("%A"))
        else:
            add("family-time",
                f"A family trip starts {base.strftime('%Y-%m-%d')} and lasts {n} days. What date does it end? Date only (YYYY-MM-DD).",
                target.strftime("%Y-%m-%d"))
    elif t == 2:  # duration between two times
        h1, m1 = R.randint(6, 14), R.choice([0, 10, 15, 30, 45])
        dur = R.choice([35, 50, 65, 80, 95, 110, 125, 140, 155, 170, 200, 240])
        start = datetime(2026, 1, 1, h1, m1)
        end = start + timedelta(minutes=dur)
        add("family-time",
            f"{ev.capitalize()} runs from {tstr(start)} to {tstr(end)}. How many minutes is that? Number only.",
            str(dur))
    elif t == 3:  # routine sum
        steps = R.sample(["bath", "pyjamas", "teeth", "story", "song", "water"], 3)
        mins = [R.choice([5, 10, 15, 20]) for _ in steps]
        desc = ", ".join(f"{s} {m} minutes" for s, m in zip(steps, mins))
        add("family-time",
            f"Bedtime routine: {desc}, one after another. Total minutes? Number only.",
            str(sum(mins)))
    elif t == 4:  # weeks/days countdown
        total_days = R.randint(8, 120)
        add("family-time",
            f"A family visit is in {total_days} days. How many full weeks is that, and how many extra days? Short answer.",
            f"{total_days // 7} weeks and {total_days % 7} days.")
    elif t == 5:  # overlap / gap between two events
        h, m = R.randint(8, 16), R.choice([0, 30])
        first_len = R.choice([30, 45, 60, 90])
        gap = R.choice([10, 15, 20, 30, 45, 60])
        start = datetime(2026, 1, 1, h, m)
        second = start + timedelta(minutes=first_len + gap)
        ev2 = R.choice([e for e in events if e != ev])
        add("family-time",
            f"{ev.capitalize()} starts {tstr(start)} and lasts {first_len} minutes. {ev2.capitalize()} starts {tstr(second)}. How many free minutes between them? Number only.",
            str(gap))
    else:  # age arithmetic with months
        years, months = R.randint(3, 11), R.randint(0, 11)
        add_months = R.choice([6, 12, 18, 24, 36])
        total = years * 12 + months + add_months
        add("family-time",
            f"A child is {years} years and {months} months old. How old in {add_months} months? Short answer.",
            f"{total // 12} years and {total % 12} months.")

# ---------------- price-compare --------------------------------------------
def price_row():
    t = R.randrange(5)
    a, b = R.sample(items, 2)
    pa, pb = round(R.uniform(0.99, 120), 2), round(R.uniform(0.99, 120), 2)
    if pa == pb:
        return
    if t == 0:
        cheaper = a if pa < pb else b
        add("price-compare",
            f"Labels: {a} {money(pa)}, {b} {money(pb)}. Which item is cheaper? Item only.",
            cheaper.capitalize() + ".")
    elif t == 1:
        add("price-compare",
            f"Labels: {a} {money(pa)}, {b} {money(pb)}. How much more is the pricier one? Price only.",
            money(round(abs(pa - pb), 2)))
    elif t == 2:
        grams = R.choice([250, 400, 500, 750, 1000])
        add("price-compare",
            f"A {grams} g pack of {a} costs {money(pa)}. Price per 100 g? Price only.",
            money(round(pa / grams * 100, 2)))
    elif t == 3:
        pct = R.choice([10, 15, 20, 25, 30, 40, 50])
        add("price-compare",
            f"{a.capitalize()} is {money(pa)} with {pct}% off. Sale price? Price only.",
            money(round(pa * (1 - pct / 100), 2)))
    else:
        n = R.randint(2, 8)
        sub = round(pa * n, 2)
        total = round(sub * 1.13, 2)
        add("price-compare",
            f"You buy {n} of {a} at {money(pa)} each, plus 13% tax. Total? Price only.",
            money(total))

# ---------------- memory-json ----------------------------------------------
def memory_row():
    t = R.randrange(5)
    name = R.choice(names)
    day = R.choice(days)[0]
    item = R.choice(items)
    n = R.randint(2, 9999)
    if t == 0:
        name2 = R.choice([x for x in names if x != name])
        item2 = R.choice([x for x in items if x != item])
        add("memory-json",
            f"Memory cards: [1] {name} brings {item} on {day}. [2] {name2} brings {item2} on {R.choice(days)[0]}. Who brings {item}? Name only.",
            name)
    elif t == 1:
        add("memory-json",
            f"Reply exact JSON only with keys item, day, count: item {item}, day {day}, count {n}.",
            json.dumps({"item": item, "day": day, "count": n}, separators=(",", ":")))
    elif t == 2:
        a, b = R.randint(11, 999), R.randint(11, 999)
        add("memory-json",
            f"Tools are on. Exact product needed: {a} times {b} (check {n}). Reply with the tool line only.",
            f"TOOL:calculator:{a}*{b}")
    elif t == 3:
        add("memory-json",
            f"Memory card: promise to bring {item} for {name} on {day}. What is the promise? Short answer.",
            f"Bring {item} for {name} on {day}.")
    else:
        add("memory-json",
            f"Reply exact JSON only: key ok true, key asks {n}, key errors 0.",
            json.dumps({"ok": True, "asks": n, "errors": 0}, separators=(",", ":")))

GEN = {"translation": translation_row, "bench-unit": bench_row,
       "document": document_row, "family-time": family_row,
       "price-compare": price_row, "memory-json": memory_row}

for cat, target in TARGETS.items():
    attempts = 0
    while count(cat) < target:
        GEN[cat]()
        attempts += 1
        if attempts > target * 60:
            raise SystemExit(f"generator stalled on {cat}: {count(cat)}/{target}")

R.shuffle(out)
train, val = [], []
by = {}
for x in out:
    by.setdefault(x["cat"], []).append(x)
for cat, xs in by.items():
    k = len(xs) // 10
    val += xs[:k]
    train += xs[k:]
R.shuffle(train)
R.shuffle(val)

def write(name, rows):
    with open(BASE / name, "w") as f:
        for x in rows:
            f.write(json.dumps({"messages": [
                {"role": "system", "content": SYS},
                {"role": "user", "content": x["user"]},
                {"role": "assistant", "content": x["assistant"]}]},
                ensure_ascii=False) + "\n")

write("train-hard-v3.jsonl", train)
write("val-hard-v3.jsonl", val)
manifest = {
    "seed": 20261226, "system_prompt": SYS,
    "train": len(train), "val": len(val), "total": len(out),
    "train_by_category": dict(Counter(x["cat"] for x in train)),
    "val_by_category": dict(Counter(x["cat"] for x in val)),
    "deduped_against": ["train.jsonl", "val.jsonl"],
    "format": "messages JSONL",
    "sha256": {n: hashlib.sha256((BASE / n).read_bytes()).hexdigest()
               for n in ["train-hard-v3.jsonl", "val-hard-v3.jsonl"]},
}
(BASE / "manifest-hard-v3.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(json.dumps(manifest, indent=2))
