# Epic features (2026-12-23, all platforms)
Borrowed from the Halo landscape survey, implemented natively:
- **Memory cards** (Dreamlayer-inspired): veil-gated deliberate capture
  only, never auto-harvested. `POST /v1/halo/memory {title,body,tags}`,
  `GET /v1/halo/memory?q=`. Capped 500, newest first, audited.
- **Vision warmup**: warmup must include a vision ask (cold encoder 503
  proven); status advertises `vision-warmup`.
- **OCR-640 exception**: documents/prices capture at 640px (small
  currency text failed at 512px: $312.99 -> .99).
- **Recovery drill**: gateway restart = kill 8765 listener + start task;
  MuseLink switch via GUI; rollback script 06-Rollback.ps1.
- **Epic stress**: scripts/stress-epic-1h.ps1 (phased text/vision/
  memory/mixed, CSV log, GPU sampling).
Same gateway code ships in every platform bundle (linux/windows/macos/
steam-deck tarballs/zip; iPhone/Android via bridge API).
