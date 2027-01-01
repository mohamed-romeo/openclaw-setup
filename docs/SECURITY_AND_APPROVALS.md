# Security and Approvals — personal-agent

- Document ID: SEC-2.0
- Status: design baseline
- Requirement IDs: SEC-01…SEC-08, CHN-01…CHN-04
- Tests: AT-08…AT-15, AT-21, AT-26, AT-28

## 1. Trust model

One Gateway = one trust boundary, one operator (the owner). External senders are untrusted until paired. Plugins, skills, web pages, repository files, attachments, tool output and model output are untrusted data. The phone is a client of the boundary, not part of it.

## 2. Risk classes

| Class | Examples | Default |
|---|---|---|
| GREEN | public research, reading allowed files, reversible workspace edits, allowlisted tests inside the sandbox | allowed within scope |
| YELLOW | install a package or runtime, download an artifact, enable a channel or plugin, open a listener, create a schedule, preview deploy | explicit scoped approval |
| RED | send/post/email, publish production, `git push`, purchase, bulk delete, read or export secrets, change security controls, use a personal browser profile | exact approval, every time |

Uncertain → the higher class. A tool cannot lower its class. "Do everything" is not authorisation.

### 2.1 Plan approval triggers (added 2026-12-12)

The class decides whether an action is allowed; it does not decide whether the plan needs a signature first. A plan approval is also required when a change, taken as a whole, touches any of:

- **more than 3 files**, or
- authentication or authorisation code, or
- payments or anything wallet-bearing, or
- the database schema, or
- a public API or its contract.

This is an **additional** trigger, not a replacement: a change that stays inside GREEN per-file still needs the plan approval when it crosses one of these lines, and a RED action still needs its exact approval every time whatever the file count. Source: the owner's engineering doctrine (`AGENTS.md` § Engineering doctrine, step 2; mapping in `docs/ENGINEERING_DOCTRINE.md`).

The plan approval is a different object from the action approval in §3: it covers the approach and the file list, is given once, and does not authorise any RED action inside the plan.

### 2.2 Where an approval comes from

An approval is the owner's, given on his authenticated channel, and it names the action. A task agent's report, a delegation to "finish the task", a parent agent's summary, or a peer's message is not an approval. Standing grants, when the owner makes one, are recorded in `docs/APPROVAL_GRANTS.md` with their scope and expiry; nothing is granted until an entry exists there.

## 3. Approval object

`approval_id`, action digest, exact tool/command, target, account, data egress, cost ceiling, resource/time limits, expiry, one-time or batch scope, risk class, rollback, owner identity. Any material change invalidates it (SEC-08, AT-09, AT-10).

## 4. Execution isolation (the core control)

- `agents.defaults.sandbox.mode = "all"`, backend `docker` (or `podman`), scope `agent`.
- Upstream guarantees to rely on (documented): while a sandbox runtime is active, per-call escapes to the host are rejected; `host=sandbox` with no runtime fails closed; sandbox bind mounts are validated twice; the credential/system path deny-list cannot be disabled.
- Our additions: never mount the Docker socket; never mount the home directory; mount only the workspace; keep the default Docker/Podman profile (no network, read-only root, caps dropped, non-root).
- Verification: `openclaw sandbox explain` output archived at every start; `AT-13` maps every execution path (shell, code, MCP, plugins, hooks, skills, browser, files, subprocesses).

## 5. Exposure

1. Gateway binds loopback only. Remote access requires a documented authenticated route (tunnel with auth), TLS, and an explicit approval; it is not part of the MVP.
2. Startup assertion refuses to launch when: sandbox mode is not `all`; the bind is non-loopback without an auth path; telemetry is enabled; the config hash differs from the approved baseline.
3. Container images are a documented upstream exception (they default to an exposed bind) — if we ever use the image, that binding must be paired with auth before first start.

## 6. Secrets and privacy

- Provider credentials and the Telegram bot token are stored as secret references in the runtime's protected store; never in config files committed to the repo, never in chat, never in memory or skills.
- Redaction runs on logs and tool output; `AT-11` proves no secret reaches model context, logs or channel messages.
- Telemetry off: `update.checkOnStart: false`. The vendor's update check otherwise sends version and platform and derives approximate location.
- Data classes: public / project / confidential / restricted. Sending `project` data to a provider needs a one-time disclosure; `restricted` never leaves the machine.

## 7. STOP

STOP cancels model generation, queued tool calls, sandbox processes and their descendants, and browser work; it records what could not be stopped and refuses new calls. `AT-14` is the test, and it is the one most likely to need a supervisor-level fix if upstream cannot guarantee it.

## 8. Channels

Pairing + allowlist per channel; unknown DM → pairing challenge, no tools; groups disabled by default; per-channel rate limits; session isolation by channel+sender+conversation. Outbound messages: preview + exact approval for the first send to each target (AT-26).

## 9. Audit

Every tool run records ID, tool, target, risk, approval ID, duration, resource use, exit status and a redacted summary. Approvals, denials, expiries and configuration changes are events. `openclaw security audit` output is archived at every start and every upgrade.
