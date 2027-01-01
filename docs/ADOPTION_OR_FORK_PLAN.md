# Adoption or Fork Plan

- Document ID: ADOPT-2.0
- Status: plan (nothing installed)
- Decision: **adopt, do not fork** (`docs/DECISION_RUNTIME.md`)
- Requirement IDs: PR-02, SEC-01, SEC-05, OPS-02, DEP-02 · Tests: AT-01, AT-13, AT-25

## 1. What we adopt as-is

OpenClaw `v2026.12.8`, from the published npm package, pinned by version and verified by its registry integrity hash and provenance attestation. Everything in the product surface that already meets a requirement is used, not rebuilt: Gateway and channel adapters, session model, provider plugin layer, tool policy, sandbox backends, memory tiers, skills loader, scheduler, control UI.

## 2. What we add as a thin layer (no source changes)

| Gap | Layer | Why not upstream config | Requirement |
|---|---|---|---|
| Acceptance evidence collection | `scripts/` wrappers that run the pack's AT-01…AT-28 against the running Gateway and write `reports/evals/<run-id>/` | upstream has its own audit; ours must map to the owner's test IDs | OPS-03, AT-01…AT-28 |
| Hardened baseline | a versioned config file (`config/openclaw.hardened.json5`) plus a diff check at startup | upstream defaults are conservative but sandboxing is **off** and update telemetry is **on**; we must not rely on the operator remembering | SEC-02, SEC-04 |
| Startup posture assertion | a pre-start script that refuses to launch if sandbox mode is not `all`, if the gateway binds non-loopback without auth, or if telemetry is on | the vendor's `security audit` reports drift; we want a hard stop | SEC-05, AT-13 |
| Owner memory seed | a reviewed Markdown set written into the agent workspace after approval | memory is written by the agent; we want a provenance-clean seed | MEM-01 |
| Channel onboarding checklist | `docs/CHANNEL_TELEGRAM.md` + pairing steps | upstream has docs; ours records the owner's specific decisions | CHN-01, AT-08 |
| Backup/restore runbook | `docs/OPERATIONS_UPGRADE_ROLLBACK.md` + a snapshot script | upstream documents storage; we need a tested restore | OPS-01, AT-24 |

None of these touches upstream source. All of them are configuration, scripts or documentation.

## 3. When a fork would be justified (and what it would cost)

A fork becomes justified only if one of these is proven true by a test, not by reading:

1. `AT-13` shows an execution path that reaches the host while sandbox mode is `all` (a real containment bug).
2. `AT-14` shows STOP cannot terminate a process tree, and no configuration or supervisor wrapper fixes it.
3. `AT-11` shows secrets reaching model context or logs with no configuration path to stop it.
4. A required capability (for example a specific channel or a policy hook) has no plugin API.

Cost of a fork: we own merge conflicts with a repository that ships several releases per week (14 advisories in three months), we inherit the security-response burden, and we must maintain the patch across Node major upgrades. That is a permanent cost for a one-person project. The plan is therefore: **wrapper first, configuration second, fork never unless a test forces it.**

## 4. Sync and upgrade plan (if adopted, not forked)

1. Track upstream stable releases; never run `main`.
2. Before upgrading: read the release notes and any new advisories; check that our hardened config still applies to the new schema (`schemaVersions` in package metadata).
3. Upgrade in a disposable copy first; run `openclaw security audit`, `openclaw sandbox explain`, then AT-08, AT-09, AT-10, AT-11, AT-13, AT-14, AT-21, AT-28.
4. Back up state before migration; keep the previous version's snapshot until the new one passes.
5. Record version, commit, date, advisories reviewed and evidence path in `CHANGELOG.md`.

## 5. What we explicitly do not do

- Do not merge Hermes into the loop, and do not run two agent loops.
- Do not copy code between the two projects.
- Do not use the upstream's OAuth clients or any upstream credentials.
- Do not enable ClawHub skills or third-party plugins before the quarantine review.
- Do not enable a second channel before Telegram pairing is proven.
