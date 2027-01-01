# Target Architecture — personal-agent on OpenClaw

- Document ID: ARCH-2.0
- Status: design baseline
- Requirement IDs: PR-01…PR-06, SEC-01…SEC-08, CHN-01…CHN-04
- Tests: AT-01, AT-03, AT-13, AT-21, AT-22, AT-28

## 1. Topology

```text
Phone (Telegram)  ──┐
CLI / Web Control UI ─┼──> OpenClaw Gateway (loopback, one trust boundary)
                      │        ├── channel adapters (pairing, allowlists, rate limits)
                      │        ├── sessions (channel+sender+conversation+agent)
                      │        ├── agent loop + model router  ──> provider (secret ref)
                      │        ├── tool policy + approvals (code-enforced)
                      │        └── state: workspace files + SQLite index
                      │
                      └──> sandbox worker (docker/podman, mode=all)
                              ├── no network by default
                              ├── read-only root, caps dropped, non-root
                              ├── only the workspace bind
                              └── process tree killed on stop/timeout
```

Everything in that diagram is upstream OpenClaw. Our additions are configuration, startup assertions, scripts and documentation — no source changes (`ADOPTION_OR_FORK_PLAN.md`).

## 2. Why this shape

- The Gateway is the control plane and the single trust boundary; the phone is a client, never the host (v1.2 §4 and the owner's rule).
- The sandbox is the execution boundary. It is opt-in upstream, so our configuration turns it on for **all** sessions and the startup assertion refuses to run otherwise.
- Memory and skills live in the agent workspace as files plus one index, which makes them inspectable, backup-able and deletable — the properties MEM-01…MEM-04 need.

## 3. Sessions and channels

Session key = channel + sender + conversation + agent. An unpaired sender gets a pairing challenge and cannot reach tools. Groups stay disabled until the owner explicitly enables an allowlisted group with a mention gate. Telegram is the first phone channel; every other channel is a separate later decision with its own review.

## 4. Provider layer

One provider in the MVP, configured through the runtime's model configuration with a **secret reference**, never a literal. The provider, model, endpoint/region, data class sent, and cost ceiling are displayed at session start. A provider failure pauses the run; no silent fallback to a different provider (PR-05).

## 5. Task loop and budgets

`RECEIVED → AUTHENTICATED → CLASSIFIED → PLANNED → (AWAITING_APPROVAL) → EXECUTING → VERIFYING → COMPLETED/FAILED/CANCELLED`. Each transition emits an event. Per-run budgets: steps, wall time, tool calls, output size, and provider cost when reported. Exhaustion stops the run (AT-27).

## 6. Device and phone boundary

The phone is a control/companion channel (D0/D1 in the pack's device levels). No device node, no camera, no screen capture, no OS control in the MVP. Running the Gateway on the phone is explicitly out of scope.

## 7. State and storage

OpenClaw's workspace: agent instructions (`AGENTS.md`), memory files (`MEMORY.md`, `USER.md`, `memory/YYYY-MM-DD.md`), the SQLite index, session transcripts, config, and the state DB. Backups snapshot the workspace and the state DB together (`OPERATIONS_UPGRADE_ROLLBACK.md`).

## 8. Deployment targets

| Target | Isolation grade | Status |
|---|---|---|
| GitHub Codespaces (owner's stated delivery target) | Docker backend available → sandbox `all` provable | planned (OQ-03) |
| Owner's PC/VPS (OS unknown) | depends on Docker/Podman availability; probed at install | UNKNOWN (OQ-01) |
| This audit VM | **none** (no Docker, Node 22) → execution blocked, read-only at best | not a deployment target |

## 9. Degraded modes

No sandbox backend → execution blocked, research/read-only only. No provider → pause, no switch. No state DB → refuse to start (policy and audit depend on it). Gateway cannot bind loopback → refuse to start.
