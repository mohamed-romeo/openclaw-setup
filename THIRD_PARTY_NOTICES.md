# Third-Party Notices

Status: **draft — must be completed at install time for the exact pinned version.**

## Adopted runtime

- **OpenClaw** — https://github.com/openclaw/openclaw
  - Version at audit: `2026.12.8` (tag `v2026.12.8`), commit `396d1eb4c0e46639fe9b3b4a3c84ab07ace01590` at audit time
  - License: MIT — "Copyright (c) 2026 OpenClaw Foundation"
  - Package: npm `openclaw@2026.12.8`, 21,779 files, `unpackedSize` 339,021,944 B
  - Integrity: `sha512-2UpieT7ZfK0gd+hOV25iZeLU1m2+UN0DR0CZyZx28GfTdMK0Wel8326LGniwFp7bao5O+y1xQDCf6570oEB6EA==`
  - Obligations: reproduce the MIT notice; ship upstream's own third-party notices; do not reuse upstream credentials or OAuth clients.

## Evaluated, not adopted

- **Hermes Agent** (Nous Research) — https://github.com/NousResearch/hermes-agent
  - License: MIT plus a "Third-Party Credentials and Fork Notice" (forks must not reuse Nous Research's Google Cloud OAuth client ID).
  - Not adopted; no code copied.

## Dependencies

Not yet inventoried. At install time: capture the resolved dependency tree for the pinned version and append its licenses here. OpenClaw's package alone is 21,779 files, so this is a real task, not a formality.

## Assets and content

No third-party assets are shipped in this design repository.
