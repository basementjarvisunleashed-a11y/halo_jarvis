# Brilliant Labs official open source — inventory

Pulled locally 2026-12-23 (Jarvis machine `~/workspace/brilliant-official/`), shallow clones.
Upstream remains canonical; licences preserved. We document, integrate, and build on — we do not re-license their work.

| Repo | Pinned commit | Size | Licence | What it is |
|---|---|---|---|---|
| brilliantlabsAR/halo-firmware | 427ceaafdca56fa333230f10ceada149b612d595 | 75 MB | Apache-2.0 (Brilliant code; multi-licence Zephyr/Alif tree) | Zephyr firmware: applications, boards, drivers, dts, lib, modules, samples, tests, PAIRING.md, SECURITY.md |
| brilliantlabsAR/noa-app | 19355118f6e164f1583e5dc4c608185fc66aad36 | 73 MB | Apache-2.0 + NOTICE + THIRD_PARTY_NOTICES | Flutter reference host app v1.0.3+122: android/ios/lib/packages/native/docs. Server + TheStage on-device AI not included (cloud/partner brain) |

Official: https://brilliant.xyz/pages/developers · https://docs.brilliant.xyz · https://github.com/brilliantlabsAR

## How Halo Jarvis uses it
- Firmware: Lua HUD contract, BLE services, pairing flow, OTA safety (MCUboot auto-revert) — our HUD pages target this contract; emulator proof in EMULATOR-PROOF.md.
- Noa app: reference BLE/host patterns; our phone bridge is independent Flutter, sovereign brain instead of cloud Noa.
- Gap we fill: local abliterated model, epic speed, tailnet gateway, unlimited memory, Hindi/Gujarati, 13 platforms, transparency.

## Not vendored wholesale
148 MB upstream + binary/toolchain weight does not belong in this repo; pinned commits + links keep provenance exact and updates one clone away. Small extracts, if ever needed, land under third_party/ with licence + PROVENANCE.md (MuseLink pattern).

## Vendored into this repo (2026-12-23, HgX order)
- `third_party/brilliant/halo-firmware` + `third_party/brilliant/noa-app`: 3,390 files pushed to main in 25 batches; final SHA 9cddd84.
- 117 binary/oversized/symlink files listed in `third_party/brilliant/SKIPPED-BINARY.md`, present locally, recoverable from pinned upstream. Nothing skipped claimed pushed.
- Update rule: re-clone upstream, bump pins in PROVENANCE.md, re-vendor. Never edit vendored files in place; build on top.
- Why: future-proof. Official build is the foundation at all times, needed or not.
