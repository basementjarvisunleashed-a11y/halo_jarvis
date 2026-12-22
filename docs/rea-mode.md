# REA mode — reverse-engineering assistant on Halo

REA turns the glasses into a bench copilot: look at your own hardware,
capture it, and get structured findings plus the next step on the HUD
while both hands stay on the device.

## Safety law (absolute)

- **Own devices and lab only.** REA is for hardware you own or are
  authorised to test. Never point it at someone else's device, lock,
  or system to defeat its protections.
- **No seeds, passwords, private keys, or PINs on the glasses** — not
  displayed, not captured, not spoken. If a secret enters frame, stop
  and reframe.
- **Model output is a hypothesis, never proof.** Every finding must be
  verified with a meter, datasheet, or repeatable test before acting.
- No spending authority, no shell access, no cloud fallback — the
  platform law in `docs/security.md` applies unchanged.

## HUD pages

Phone sends control strings `REA:ON` / `REA:OFF` (never drawn; header
turns amber, capture state reads "REA capture..."). Pages are plain
text, max 7 lines, short lines for the 256x256 round display:

1. **REA TARGET** — what the model thinks it is looking at: device,
   board, chip markings, connectors, visible damage.
2. **REA FINDINGS** — observations ranked by confidence, each labelled
   `seen` (in frame) or `inferred` (model guess).
3. **REA NEXT** — one next step only: probe point, datasheet to pull,
   cable to reseat, measurement to take.

## Click flows

| Input | REA meaning |
|---|---|
| Long-click (<~2s) | Capture for REA (vision ask with REA contract) |
| Single click | Next page: TARGET → FINDINGS → NEXT |
| Double click | Previous page |
| Phone/Watch quick prompt "REA" | Toggle REA:ON / REA:OFF |

## Capture-for-REA prompt contract

The phone bridge sends mode `vision` with this prompt shape (session
`rea` so bench context rolls):

```
REA bench capture. Own device, lab use. Reply in exactly three short
sections: TARGET (device/board/chip IDs visible), FINDINGS (ranked,
label seen vs inferred), NEXT (one next step). Never guess a voltage,
pinout, or part number you cannot read; say unreadable. No secrets.
```

Gateway `display_text` carries the HUD-safe short form; the phone
pages it into TARGET/FINDINGS/NEXT and speaks the full answer.

## Proof

`simulator/rea_scenarios.py` runs standalone scenarios (page shaping,
click flow, safety rejection, prompt contract) and optionally against
a mock gateway. Physical-glasses proof remains a delivery-day gate.
