# FAQ — plain answers

New here? Start with [getting-started.md](getting-started.md).
Broken? [troubleshooting.md](troubleshooting.md).

## The basics

**What is this, in one sentence?**
Software that makes Brilliant Labs Halo glasses talk to an AI model
running on your own computer, instead of a company's cloud.

**Do I still need the Noa app?**
No. Noa is Brilliant Labs' stock app with their cloud AI. Jarvis replaces
that brain with yours. You may use Noa first for firmware updates and to
check the hardware — just close it before pairing with Jarvis, because
only one app can own the Bluetooth connection at a time.

**What does it cost?**
The software is free and open source (MIT). You pay for the glasses,
your computer's electricity, and optionally an Apple Developer account
(~US$99/year) if you want TestFlight installs instead of 7-day free
signing. Tailscale's free tier covers personal use. No AI subscription.

**Which phone do I need?**
iPhone is the main target. iPad works as a bigger console (same app).
Android works as a backup bridge. Apple Watch is an optional companion
that routes through the iPhone.

**Which computer do I need?**
Windows, Mac, or Linux — anything that can run Unsloth and stay on while
you use the glasses. A GPU makes answers much faster. A modern CPU with
a small model works, with slower replies.

**Do the glasses work away from home?**
Yes, as long as your phone has internet and Tailscale is connected, and
your home computer is on and awake. Your phone reaches home over your
private tailnet from anywhere.

**What if my home computer is off?**
Jarvis is unavailable — the brain lives there. There is deliberately no
cloud fallback. The glasses still work with Noa if you switch apps.

## Privacy and security

**Where do my photos and questions go?**
Phone → your computer, over your private Tailscale network. Not to
Brilliant Labs, not to OpenAI, not to us. There is no account and no
telemetry in this stack.

**Can strangers reach my gateway?**
No. It listens only on your computer itself; Tailscale Serve opens it
only to devices signed in to your tailnet, and the phone must also
present its paired token. Never enable Tailscale **Funnel** for the
gateway — Funnel is the public-internet setting, and the install
scripts refuse it.

**What if I lose the glasses or Watch?**
You lose hardware, not accounts. They hold no passwords, keys, or
payment ability. Revoke the phone's token by reinstalling/rotating the
gateway token if the phone is lost too.

**Is it always recording?**
No. Photos happen when you long-click. Voice asks happen when you start
them. Nothing streams continuously. Still, be thoughtful: camera
glasses carry social weight even when idle.

**Can Jarvis spend money or send messages?**
No. This stack answers questions. It holds no wallet, no email, no
shell access on the glasses, and it will not claim an action happened
unless a tool proved it.

## Using it

**How do I ask a question?**
Long-click the glasses button for a photo ask ("What am I looking
at?"), use voice/text in the phone app, or tap a quick prompt / dictate
on the Watch.

**How fast is it, honestly?**
First spoken words target under ~2.5 seconds for a short text ask on a
decent GPU; photo asks take a few seconds. The network parts are
milliseconds — the model thinking is the wait. Smaller model = faster,
less smart. Details: [latency.md](latency.md).

**Why are answers so short?**
Glasses-length by design: a sentence or three, spoken, with short text
paged on the display. Ask for detail when you want it.

**Can it see what I see?**
When you long-click, it sends one photo to your vision model. It is not
continuous video, and the camera is small (640×480) — good for "what is
this / read that sign", not for fine detail in the dark. You need a
vision-capable model loaded for photo asks.

**Does it remember conversations?**
Short rolling context within a session, held in gateway memory. Photos
are not kept in the history. Restarting the gateway clears it.

**Can two people / two phones use it?**
One pair of glasses pairs to one phone at a time. A second phone or the
iPad can pair with the gateway using a fresh pairing code (restart the
gateway to issue one), but only one bridge owns the glasses at once.

## Building and updating

**Why isn't this in the App Store?**
It is an open-source project you build for your own devices. Building
is mostly clicking through Xcode/Flutter — see
[build-the-apps.md](build-the-apps.md). Free Apple ID works with 7-day
reinstalls; paid Developer account gives TestFlight.

**How do I update?**
Pull the repo, rebuild the app, and on Windows use the gateway update
script (it backs up and auto-rolls-back on failure). See the
[runbook](acer-tailscale-runbook.md).

**Which model should I run?**
Start small and fast to prove the loop, then grow. Text-only first;
add a vision model when photo asks matter. The best glasses model is
the one that answers before the moment passes.

**Can I use a different local model server than Unsloth?**
The gateway speaks the OpenAI-compatible API, so any local server that
does too (same `/v1/chat/completions` shape) can be pointed at via
`UNSLOTH_BASE_URL`. Unsloth is the tested path.

**Is it finished?**
Honest answer: the gateway is live and proven; the apps are built and
awaiting wider device proof; physical pairing is the current frontier.
The ledger is [STATUS.md](STATUS.md) and [../FEATURES.md](../FEATURES.md).
Expect rough edges, report them, and never trust a "done" that does not
show its proof — including ours.
