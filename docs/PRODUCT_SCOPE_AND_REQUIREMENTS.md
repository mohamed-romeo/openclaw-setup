# Product Scope and Requirements — personal-agent

- Document ID: PRD-2.0
- Status: design baseline (nothing built)
- Source: `INSTINCT_AGENT_BUILDER_v1.2` (supersedes v1.1). This document turns the pack into testable IDs; it does not restate it.
- Naming rule: the product is **`personal-agent`** (working name). It is **not** called INSTINCT. INSTINCT is the builder.

## 1. Product definition

A general personal agent for one owner: chat + CLI + a phone channel, a Gateway that owns sessions and policy, real tools (research, files, sandboxed execution, browser, git, integrations), durable memory with provenance, versioned skills, approvals enforced in code, and an audit trail. The model is a ready-made provider; there is no training and no weight customisation.

## 2. Confirmed facts and unknowns

| Fact | Value | Status |
|---|---|---|
| Owner | Mohamed Ramadan / Romeo, `Africa/Cairo`, Egyptian Arabic + English technical terms | confirmed |
| Trust model | owner-only, single operator | confirmed |
| Budget | zero until the owner sets a ceiling | confirmed |
| Run machine / OS / host model | **UNKNOWN** | OQ-01 |
| Workspace absolute path | **UNKNOWN** | OQ-02 |
| Provider / model | **UNKNOWN** | OQ-04 |
| Telegram bot | **UNKNOWN** (owner must create it) | OQ-05 |
| Owner's GitHub repo `instinct` on `mohamed-romeo` | reported by the owner's agent; contents and visibility **UNVERIFIED** | OQ-07 |

## 3. Requirements

### Product

| ID | Requirement | Design ref | Test |
|---|---|---|---|
| PR-01 | One primary runtime (OpenClaw) installed at a pinned version, with its exact version/commit recorded | DECISION_RUNTIME §4 | AT-01 |
| PR-02 | One approved provider reachable through the runtime's provider layer; no key in files, chat or logs | TARGET_ARCH §4 | AT-02, AT-11 |
| PR-03 | CLI/Web session that creates and resumes a persistent conversation | TARGET_ARCH §3 | AT-03 |
| PR-04 | Multi-step task with a bounded plan and verified results | TARGET_ARCH §5 | AT-04, AT-27 |
| PR-05 | Provider failure is handled without an unapproved provider switch | TARGET_ARCH §4.3 | AT-05 |
| PR-06 | Phone channel (Telegram first) works as a control channel, never as the host | TARGET_ARCH §6 | AT-08, AT-21 |

### Security

| ID | Requirement | Design ref | Test |
|---|---|---|---|
| SEC-01 | Risk classes GREEN/YELLOW/RED computed in code at the tool boundary; a tool cannot lower its class | SECURITY §2 | AT-09 |
| SEC-02 | Every session runs sandboxed (`sandbox.mode=all`); host execution disabled; unavailable backend blocks execution instead of falling back | SECURITY §4 | AT-13 |
| SEC-03 | Gateway loopback-only by default; remote access needs an authenticated route and explicit approval | SECURITY §5 | AT-28 |
| SEC-04 | No telemetry by default; secrets never in prompts, logs or channels | SECURITY §6 | AT-11 |
| SEC-05 | Startup refuses to run when the posture drifts (sandbox off, non-loopback bind without auth, telemetry on) | SECURITY §5.2 | AT-13, AT-28 |
| SEC-06 | Any boot persistence, daemon or scheduled service is disclosed and approved | OPERATIONS §4 | AT-25 |
| SEC-07 | STOP cancels generation, queued calls, child processes and browser work, and records what it could not stop | SECURITY §7 | AT-14 |
| SEC-08 | Approvals bind an immutable digest and are single-use; material change invalidates them | SECURITY §3 | AT-09, AT-10 |

### Channels

| ID | Requirement | Test |
|---|---|---|
| CHN-01 | Telegram enabled only after the owner creates the bot; unknown senders get a pairing challenge; groups disabled by default | AT-08, AT-21 |
| CHN-02 | Sessions isolated by channel + sender + conversation + agent | AT-22 |
| CHN-03 | Outbound messages require a preview and exact approval for the first send per target | AT-26 |
| CHN-04 | Inbound attachments quarantined; never auto-executed | AT-12 |

### Memory and skills

| ID | Requirement | Test |
|---|---|---|
| MEM-01 | Every memory item carries provenance, confidence, sensitivity, timestamps and a state | AT-16 |
| MEM-02 | Owner correction supersedes a stale fact; history stays auditable | AT-17 |
| MEM-03 | Skills are quarantined on arrival, inspected, tested, approved, versioned, rollback-capable | AT-19, AT-20 |
| MEM-04 | Deletion removes agent-managed copies and states plainly what it cannot delete | AT-18 |

### Operations and delivery

| ID | Requirement | Test |
|---|---|---|
| OPS-01 | Backup/restore runbook with a tested restore | AT-24 |
| OPS-02 | Pinned version; staged upgrade with security audit, acceptance subset and rollback snapshot | AT-25 |
| OPS-03 | Every acceptance claim carries a log, a run ID, a version and a timestamp | all |
| OPS-04 | Uninstall stops services and explains where data lives without silently deleting it | manual check |
| OPS-05 | Health report distinguishes connected / degraded / disconnected / unknown | AT-28 |
| DEP-01 | Documented deployment target with the isolation grade it can actually provide | AT-13 |
| DEP-02 | Workspace root declared, canonicalized and protected before any file tool runs | AT-06, AT-07 |

## 4. MVP boundary

MVP = a running OpenClaw Gateway on the chosen host, sandbox mode `all`, one provider, one CLI/Web session, Telegram paired, file tools inside the workspace, sandboxed terminal, memory surviving restart, one skill through quarantine→enable→rollback, approvals and STOP proven, backup/restore proven, and AT-01…AT-28 executed with evidence.

Out of scope for MVP: multiple channels, subagents, voice, device nodes, public exposure, production deploys, purchases, model training.

## 5. Status

Every acceptance test is `NOT RUN`. No requirement above is claimed as met.
