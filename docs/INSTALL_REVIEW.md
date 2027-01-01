# Install Review (pre-approval checklist)

- Document ID: INSTALL-REVIEW-1.0
- Status: **incomplete by design** — this is the gate that must be filled in on the target host, with the installer actually read.
- Requirement IDs: DEP-01, SEC-06, OPS-02

## What is already known from the public sources (2026-12-11)

| Item | Value | Source |
|---|---|---|
| Package | `openclaw@2026.12.8` | registry |
| Unpacked size | 339,021,944 B (~323 MiB), 21,779 files | registry |
| Integrity | `sha512-2UpieT7ZfK0gd+hOV25iZeLU1m2+UN0DR0CZyZx28GfTdMK0Wel8326LGniwFp7bao5O+y1xQDCf6570oEB6EA==` | registry |
| Provenance | SLSA attestation published; two registry signatures | registry |
| Lifecycle scripts | present (`--allow-scripts=openclaw` is required by npm 11.16+) | README |
| Engine | node >=24.16.0 <25 || >=26.1.0 | package.json |
| Installers | `install.sh` (curl|bash), `install.ps1`, npm global | README |
| Daemon | `openclaw onboard --install-daemon` installs a background service | README |
| Update telemetry | on by default; disable with `update.checkOnStart: false` | README |

## What must be filled in before approval

- [ ] `install.sh` read end to end: what it downloads, where it writes, what it starts, what it puts on `PATH`.
- [ ] `package.json` lifecycle scripts (`preinstall`/`postinstall`/`prepare`) read: what they execute.
- [ ] Dependency tree size and any native build steps.
- [ ] Exact target path and disk/time cost on the chosen host.
- [ ] Whether a daemon/service is created, and how to remove it (`UNINSTALL`).
- [ ] Rollback: how to return to the previous version and state.
- [ ] The one advisory without a published patch (GHSA-fphf-69cp-h5xw): confirm status in the pinned release notes.
- [ ] Confirmation that the pinned version is ≥ `2026.12.8` and includes all 13 patched advisories.

Until every box is checked and a YELLOW approval exists, no install command runs.
