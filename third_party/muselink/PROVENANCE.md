# MuseLink — vendored upstream (MIT)

- Upstream: https://github.com/Aenvo/MuseLink
- Vendored commit: `27a2e84346a697c87d57e97d4729a56afca456e0` (v0.7.3)
- License: MIT, Copyright (c) 2026 Aenvo — see `LICENSE` in this folder.
  The copyright and permission notices are included as the license requires.
- Contents: `muse-connector/` verbatim (React frontend + Tauri/Rust backend,
  ~92,800 lines of Rust, 299 Rust tests), upstream `LICENSE`,
  `THIRD_PARTY_NOTICES.md`, and `UPSTREAM-SECURITY.md`.
- Why: HgX ordered the entire MuseLink engineering extracted into the Halo
  Jarvis build (2026-12-23). Halo's build is added on top of this build:
  the gateway implements its patterns natively
  (`services/acer-gateway/halo_gateway/engineering.py`), the console
  frontend takes its dashboard inspiration
  (`services/acer-gateway/halo_gateway/console.py`), and this vendored
  tree is the reference engine for the Acer sidecar + future ports.
- Do not edit vendored files in place; port patterns into Halo code and
  note the source. Update by re-vendoring a newer upstream commit and
  recording it here.
