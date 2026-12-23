# Engineering extraction — MuseLink into Halo Jarvis

HgX order, 2026-12-23: extract everything, take the MIT code, add our
build on top of his build, frontend inspiration included, install
MuseLink on the Acer. Comparison/audit: container install on Jarvis's
Linux machine (bubblewrap, no network), checksums verified, binary
launched to plugin init. MuseLink v0.7.3, MIT, Copyright (c) 2026 Aenvo.

## What landed

| MuseLink pattern | Halo implementation | Proof |
|---|---|---|
| Whole codebase (MIT) | Vendored verbatim `third_party/muselink/` + LICENSE + provenance | 221 files, commit pinned |
| Dashboard frontend | Gateway `/console` dark sidebar workbench: overview cards, ask, tasks/feed, tokens/policy, search; no external assets | served by gateway |
| Raw binary transfer | `POST /v1/halo/photo` raw bytes -> `photo_id`; asks accept `photo_id` | tests |
| Chunked transfer | `POST /v1/halo/uploads`, `PUT .../chunks/{n}`, `POST .../complete`, SHA-256 verified | tests |
| Idempotent dispatch | `POST /v1/halo/tasks` + `Idempotency-Key`, deduped flag | tests |
| DAG + cascade breaker | `depends_on`, blocked->ready, failure cascade-fails dependents | tests |
| Push feed | `GET /v1/halo/feed?since=&wait=` long-poll (kills STATUS polling) | tests |
| Worktree isolation + diff evidence | Task contract fields `isolation: git-worktree`, `evidence: diff-required`; Unsloth mission in `docs/UNSLOTH.md` | docs |
| Indexed search | `GET /v1/halo/index/search?q=` inverted index, `HALO_INDEX_ROOT` | tests |
| Scoped hashed tokens | `POST/GET/DELETE /v1/halo/tokens`, SHA-256 at rest, scopes read/ask/upload/tasks/admin | tests |
| Timed grants | `POST /v1/halo/grants`, memory-only, expiring | tests |
| Approval tiers | read 0, ask/upload 1, tasks 2, admin 3, exec 4 (`GET /v1/halo/policy`) | tests |
| Fail-closed sandbox | Exec disabled in gateway; policy refuses without backend + explicit enable. Full sandbox code lives in vendored MuseLink for the Acer sidecar | tests |
| Audit + redaction | `GET /v1/halo/audit`, actor attribution, secret redaction, optional JSONL `HALO_AUDIT_PATH` | tests |
| Handle/atomic writes | `atomic_write_json` hash-check + fsync + atomic replace (409-style on change) | tests |
| Phone binary path | Dart `uploadPhotoBinary()`; ask body prefers `photo_id` | static |

Legacy bridge token remains admin; scoped tokens are additive. Pairing,
streaming, tools, modes unchanged. Gateway suite: 33 tests green.

## Acer sidecar

MuseLink itself installs on the Acer as the desktop sidecar (portable
build, checksum-verified). Boundaries that do not move: no Funnel for
the Halo gateway, exec stays off until HgX enables it per scope, tokens
scoped per client, Halo remains an untrusted sensor. See
`docs/UNSLOTH.md` for the local model's orders.
