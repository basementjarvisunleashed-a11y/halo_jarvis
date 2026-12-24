# Provenance — Brilliant Labs official (vendored)

Vendored 2026-12-23 on HgX order: build on the official build at all times,
future-proof, regardless of size. Upstream remains canonical; update by
re-cloning upstream and re-vendoring, bumping the pinned commits below.

| Tree | Upstream | Pinned commit | Date |
|---|---|---|---|
| `halo-firmware/` | https://github.com/brilliantlabsAR/halo-firmware | `427ceaafdca56fa333230f10ceada149b612d595` | 2026-12-17 |
| `noa-app/` | https://github.com/brilliantlabsAR/noa-app | `19355118f6e164f1583e5dc4c608185fc66aad36` | 2026-12-20 |

Official: https://brilliant.xyz/pages/developers · https://docs.brilliant.xyz

## Licences (preserved verbatim in-tree)
- halo-firmware: multi-licence Zephyr/Alif tree — see `halo-firmware/License.txt`
  (Alif Semiconductor Software License Agreement) and per-file SPDX headers
  (Brilliant code Apache-2.0). Do not assume a single licence for the tree.
- noa-app: Apache-2.0 — see `noa-app/LICENSE`, `noa-app/NOTICE`,
  `noa-app/THIRD_PARTY_NOTICES.md`.

## What is here / what is not
- Copied verbatim excluding `.git`: 3,501 regular files + 4 symlinks.
- Pushed to GitHub: 3,388 UTF-8 text files (~53 MB) in 25 batches, plus this file and SKIPPED-BINARY.md.
- NOT on GitHub (connector HTTP 413, single-file too large; present locally):
  `halo-firmware/samples/halo/max98357a/src/audio.h` (8,179,111 B) and
  `halo-firmware/tests/halo/src/audio.h` (11,089,352 B).
- NOT on GitHub (connector is UTF-8-only; kept in the local working tree):
  111 binary files (~30.7 MB: 94 PNG, 7 WAV, 4 TTF, 2 BIN incl.
  `noa-app/assets/firmware/halo/0.8.36.bin`, 1 LC3, 1 PCM, 1 ZIP, 1 WEBP,
  4 extensionless) and 4 symlinks (noa-app ios/packages links).
  Full list: `SKIPPED-BINARY.md`. Recover any of them from upstream at the
  pinned commits above — byte-identical.

## Rules
- Do not edit vendored files in place; Halo Jarvis code lives outside
  `third_party/`. Local patches, if ever unavoidable, get documented here.
- Secret scan before vendoring: no keys/tokens found (only credential-scan
  regex patterns in noa-app's own script).
