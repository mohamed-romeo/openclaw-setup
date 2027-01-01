# DECISION_RUNTIME — Adopt OpenClaw as the primary runtime

- Document ID: ADR-RUNTIME-2.0
- Status: **proposed** — owner approval required before any install (OQ-06)
- Date: 2026-12-11
- Requirement IDs: PR-01, PR-02, SEC-01…SEC-06, DEP-01, DEP-02, OPS-02
- Acceptance tests affected: AT-01, AT-08, AT-11, AT-13, AT-14, AT-21, AT-25, AT-28
- Evidence: `docs/UPSTREAM_AUDIT.md`, `reports/BUILDER_CAPABILITY_AUDIT.md`

## 1. Why the previous recommendation is reversed

The v1.1 ADR recommended building a minimal harness because, on the evidence then available, neither upstream could be confined in the audit environment. Two things changed:

1. **The rule changed.** v1.2 §2 makes adoption the default and permits a from-scratch harness only if *every* candidate fails a hard requirement. The v1.1 reasoning ("we can build a smaller thing we can review") is no longer a sufficient reason to build.
2. **The evidence changed.** OpenClaw documents a sandbox contract that **fails closed**: with a sandbox runtime active, per-call escapes to the host are rejected; an explicit `host=sandbox` with no runtime configured errors instead of silently running on the host; sandbox binds are validated twice (normalized, then through the deepest existing ancestor); and the credential/system path deny-list cannot be disabled. That is a stronger isolation contract than Hermes offers and stronger than what a first-version custom harness would have shipped.

The honest caveat, stated up front: **OpenClaw cannot be run in this audit environment** (needs Node 24/26 and a Docker/Podman backend). The decision is therefore an adoption *plan* whose security claims are documentary until the install gate and the acceptance tests run.

## 2. Hard vetoes first (v1.2 §5)

| # | Veto | OpenClaw | Hermes | Evidence |
|---|---|---|---|---|
| 1 | Unknown remote senders must not invoke owner tools | **PASS** | PARTIAL | OpenClaw: DM pairing default, allowlists, group mention gate, operator roles. Hermes: allowlists required, but a 2026-12-02 advisory was a gateway→host-shell path. |
| 2 | Host execution must be disableable; untrusted code confined | **PASS (conditional)** | **FAIL** | OpenClaw: `sandbox.mode=all` + docker/podman, fail-closed routing. Hermes: code exec/MCP/plugins/hooks/skills run in the agent process; whole-process needs its Docker image or OpenShell. |
| 3 | Secrets must stay out of prompts, logs, channels | **PARTIAL** | PARTIAL | both document redaction and secret references; neither is verifiable without running. |
| 4 | Must stop/cancel work and children | **UNKNOWN** | UNKNOWN | AT-14 is the test; neither vendor documents a guarantee we can rely on. |
| 5 | License/dependency obligations satisfiable | **PASS (with inventory)** | PASS (with notice) | MIT both; OpenClaw's 21,779-file package needs a third-party inventory. |
| 6 | Must not require unauthenticated public exposure | **PASS** | PARTIAL | OpenClaw: loopback default, refuses non-loopback bind without an auth path. |
| 7 | Must pin and upgrade safely | **PASS (with process)** | PARTIAL | OpenClaw: tagged releases + npm integrity/provenance. Hermes: `releases/latest` returned a stale tag (F-H1). |

No OpenClaw veto is a FAIL. Vetoes 3 and 4 are conditions carried into the install gate and the acceptance suite.

## 3. Weighted scorecard (v1.2 §5 weights)

Score 0–5 per criterion; weighted = (score/5) × weight.

| Criterion | Weight | OpenClaw | Hermes | Note |
|---|---:|---:|---:|---|
| Agent loop / task orchestration | 10 | 4 | 4 | both mature; OpenClaw has goals/sessions/resume |
| Model / provider flexibility | 8 | 5 | 5 | both treat models as swappable |
| Tools and MCP/plugin contracts | 8 | 5 | 4 | OpenClaw plugin SDK + ClawHub + `openclaw policy` |
| Channels / Gateway and owner auth | 12 | 5 | 4 | OpenClaw: 20+ channels, pairing, operator roles, loopback default |
| Memory and Skills | 10 | 5 | 5 | OpenClaw: tiered memory with provenance classes and promotion gates; Hermes: strong learning loop |
| Scheduler and subagents | 7 | 4 | 5 | Hermes documents cron + subagents more explicitly |
| Browser / filesystem / terminal | 8 | 5 | 5 | OpenClaw documents an SSRF policy and root-bounded file ops |
| Security controls and isolation | 18 | 4 | 2 | OpenClaw's fail-closed sandbox contract vs Hermes' in-process paths |
| Installation / deployment fit | 7 | 3 | 2 | OpenClaw: Node 24/26 + 323 MiB; Hermes: Python 3.14 + 1.6 GB repo |
| Maintenance, release quality, docs, license | 7 | 4 | 4 | OpenClaw: Foundation, extensive docs, but 100 advisories since June 2026 (all patched, 1 in the last 30 days) → high churn; Hermes: 3 releases in a day, stale latest endpoint |
| Observability, backups, migrations, rollback | 5 | 4 | 4 | OpenClaw: `security audit`, schema versions; restore untested for both |
| **Weighted total** | **100** | **89.2** | **68.6** | |
| Security ≥ 4/5 required | — | **4 ✔** | **2 ✘** | Hermes fails the security floor regardless of total |
| **Verdict** | | **SELECT** | **REJECT** | |

OpenClaw clears the 75/100 threshold and the 4/5 security floor. Hermes fails both the veto table and the security floor.

## 4. Decision

**Adopt OpenClaw, pinned to release `v2026.12.8` (commit `396d1eb4c0e46639fe9b3b4a3c84ab07ace01590` at audit time), configured as a hardened single-operator deployment. Do not fork. Do not build a custom harness. Do not merge Hermes into the loop.**

Non-negotiable configuration for the adopted deployment (each item is a requirement, not a preference):

| # | Setting | Why | Requirement |
|---|---|---|---|
| 1 | `agents.defaults.sandbox.mode = "all"`, `backend = "docker"` (or `podman`) | every session sandboxed; no host exec | SEC-02, AT-13 |
| 2 | Gateway bound to loopback only; remote access only through an authenticated tunnel with explicit approval | no unauthenticated exposure | SEC-03, AT-28 |
| 3 | Telegram enabled only after the owner creates the bot and pairs; unknown senders get a pairing challenge; groups disabled | phone is a control channel, not an open door | CHN-01, AT-08, AT-21 |
| 4 | `update.checkOnStart: false` | the vendor's update check sends version/platform and derives approximate location; our default is no telemetry | SEC-04 |
| 5 | No automatic updates; pin the version; upgrade only through the reviewed procedure | reproducible and reversible | OPS-02, AT-25 |
| 6 | `openclaw security audit` and `openclaw sandbox explain` run at install and before every upgrade; output archived | drift detection with stable check IDs | SEC-05, AT-13 |
| 7 | Skills only from reviewed sources; ClawHub installs quarantined and inspected first | community skills are untrusted content | MEM-03, AT-19 |
| 8 | Model/provider configured with a secret reference, never a literal in config or chat | no credentials in files, prompts or logs | SEC-04, AT-11 |

## 5. Why the alternatives were rejected

- **Hermes as primary:** veto 2 FAIL by the vendor's own documentation (in-process code execution, MCP, plugins, hooks, skills; whole-process wrap requires its Docker image or OpenShell), plus two high-severity advisories in the last month in exactly the gateway/host-exec area, plus a stale `releases/latest` endpoint that would silently pin an old build.
- **Custom minimal harness:** no longer permissible. It would need to re-implement channels, gateway auth, memory tiers, skills, scheduler and a sandbox contract that OpenClaw already ships and tests, and the maintenance cost would fall entirely on one person.
- **Merging OpenClaw and Hermes loops:** forbidden by v1.2 §2 and by architecture rule 1.
- **Read-only prototype:** kept as the fallback if the install gate finds the sandbox unavailable on the target host. It is not the plan.

## 6. Security, privacy, cost, license consequences

- Security: the boundary becomes OpenClaw's sandbox contract, verified by `AT-13` and by `openclaw sandbox explain`. Residual risk: the sandbox is off by default upstream, so a configuration drift reopens host execution; the security audit and a config hash check at startup are the mitigation.
- Security churn, stated plainly: 100 published advisories between 2026-06-30 and 2026-11-19, all patched, 52 of them high, and one in the last 30 days. They cluster in exec approvals, sandbox mounts and owner authorization — the same controls this deployment leans on. The consequence is not "don't adopt"; it is "pin, upgrade on a schedule, and run `openclaw security audit` before every promotion".
- Privacy: telemetry off; provider routing disclosed; memory provenance classes give us `owner`/`agent`/`untrusted`/`system` separation out of the box.
- Cost: zero software cost (MIT, no hosted tier). The only recurring cost is the model provider, which stays zero until the owner sets a ceiling.
- License: MIT. Obligation: ship `THIRD_PARTY_NOTICES.md` for the exact pinned version; do not reuse upstream credentials.
- Operations: one process (Gateway) plus sandboxed workers; state in the OpenClaw workspace; backup is a directory snapshot plus the state DB.

## 7. Rollback / reconsideration

- If the install gate finds the sandbox cannot be enabled on the target host → do not deploy execution; run read-only (L1) and report.
- If AT-14 (STOP) or AT-11 (secrets) fails and cannot be mitigated by configuration → reconsider Hermes with an external whole-process wrap, or a narrow worker, as a documented second option.
- Reconsider if OpenClaw publishes an advisory without a patch that affects our configuration, or if the pinned version falls more than one release behind security fixes. The upstream publishes several releases a week, so "more than one release behind" in practice means "more than a few days behind" — the upgrade procedure has to be routine, not occasional.
- Reversal cost today is zero (nothing installed). It rises after the install gate.
