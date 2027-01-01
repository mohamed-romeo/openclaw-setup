# Open Questions — personal-agent

- Document ID: OQ-2.0
- Rule: ask only what blocks the next safe step; everything else is decided and flagged.

## Blocking

### OQ-01 — Final run machine is still UNKNOWN

The owner has not chosen the host: own PC, VPS, hybrid, or Codespaces-only. The OS, RAM/CPU and whether Docker/Podman exists are all unknown. This decides the isolation grade, the install path and whether a daemon is acceptable. **Blocks the install gate.**

### OQ-02 — Workspace absolute path is still UNKNOWN

Required by the pack's workspace gate and by the runtime's tool roots. Not guessed, not scanned for. **Blocks any file tool.**

### OQ-03 — Codespaces: confirm the account type and whether it is primary

The owner's direction is a GitHub repo that runs on Codespaces: **60 h/month free, 180 h/month for a verified student account**. Confirm which applies, and whether Codespaces is the primary runtime host or a secondary test environment. The design assumes the Gateway is not left running there (quota) and that Docker is available (it usually is).

### OQ-04 — Provider, model and spend ceiling

Unknown. Zero budget by default. Needed before the first real task.

### OQ-05 — Telegram bot

The owner must create the bot and provide the token through a secure local entry path (never chat). Needed before AT-08/AT-21.

### OQ-06 — Approve, correct or reject `docs/DECISION_RUNTIME.md`

Adopting OpenClaw `v2026.12.8` with the hardened configuration. Any install needs this plus a YELLOW approval.

### OQ-07 — The GitHub repo named `instinct` on `mohamed-romeo`

The owner opened a repository called `instinct`. Two issues:

1. **Naming conflict.** The pack forbids naming the product INSTINCT; the product is `personal-agent`. A repo called `instinct` will keep pulling the two identities together. Options: rename the repo to `personal-agent`, or keep the repo name and state in its README that it contains the `personal-agent` product built by the INSTINCT builder.
2. **State unknown.** Visibility (public/private), current contents, and whether it already has commits were not verified; no account access was used. If it is public, nothing sensitive (config, memory seeds, evidence) may be committed to it.

### OQ-08 — RESOLVED 2026-12-12: the learning loop commits on its own, which the doctrine forbids without approval

**Resolution:** the owner asked for the loop and set its limits himself (translated: commit on a branch named
agent/self-improve-<date>, open a PR, and no push to main and no merge). That instruction is recorded as
grant **G-1** in `docs/APPROVAL_GRANTS.md`, the scheduled workflow now pushes `agent/learning-loop-<date>` and
opens a pull request instead of committing to the default branch, and `scripts/self-improve-round.sh` refuses to
start without a `granted` row, refuses any branch that is not `agent/self-improve-*`, and never merges or
force-pushes. Design and executed evidence: `docs/SELF_LEARNING_LOOP.md`.

**What remains open:** creating the daily automation needs the Gateway (`openclaw automations create ...`), so
that step belongs to the machine that holds the repo. The command is written down in `docs/SELF_LEARNING_LOOP.md` §5.

<details><summary>Original entry (kept for history)</summary>

### The learning loop commits on its own, which the engineering doctrine forbids without approval

`AGENTS.md` § Engineering doctrine, rule 7: *"Never commit, push, delete files, or run destructive commands without my explicit approval."* The learning loop (`.github/workflows/learning-loop.yml`) was designed to commit `research/` on a daily schedule, i.e. an unattended commit, which is exactly what that rule forbids.

**State until the owner decides:** the scheduled trigger is commented out in the workflow file, so it can only be started by hand from the Actions tab. No repository variable or secret is needed for that; it is a property of the file.

**The decision:** one of three, and the owner picks.

1. **Grant it narrowly** — a standing grant limited to commits that touch only `research/` and `knowledge/`, written in `docs/APPROVAL_GRANTS.md` with an expiry. The loop then runs on schedule.
2. **Never commit** — the loop uploads the inbox as a workflow artifact (or opens a pull request a human merges) instead of committing. Costs one manual step a day, keeps the rule absolute.
3. **Drop the scheduled loop** — collect only when the agent is asked to.

My recommendation is 2: it keeps the rule the owner just wrote, and the daily step is a merge, not a chore.

</details>

## Decisions taken that the owner may want to change

- **Telemetry off** (`update.checkOnStart: false`) even though it is on upstream by default. Privacy beats convenience; if the owner wants automatic update checks, that is a separate decision.
- **No daemon in the first install.** `onboard --install-daemon` is skipped until the owner decides whether the Gateway should start at boot.
- **Groups disabled, DMs paired.** Enabling a group is a separate decision with its own allowlist.
- **Read-only fallback** if the target host cannot provide a sandbox backend. No host execution "just for now".

## Recorded conflicts and findings

| # | Item | Resolution |
|---|---|---|
| C-01 | v1.1 recommended a custom harness; v1.2 requires adopting an upstream | Reversed with new evidence in `DECISION_RUNTIME.md` §1. The v1.1 folder is kept for history. |
| C-02 | Hermes `releases/latest` returns `v2026.8.31` while the releases list shows `v1.0.2` | Recorded as F-H1; pin from the releases list or by commit, never from `releases/latest`. |
| C-03 | Hermes docs disagree about where `execute_code` runs | Recorded as F-H3; one reason Hermes fails veto 2. |
| C-04 | OpenClaw has **100** published advisories (52 high, 43 medium, 5 low), all patched, 1 in the last 30 days. An earlier draft said 14 — that was a truncated fetch, corrected in `UPSTREAM_AUDIT.md` §1.6. | Pin ≥ `2026.12.8`; run `openclaw security audit` before every promotion; treat the upgrade path as routine maintenance, not an occasional event. |
| C-05 | OpenClaw needs Node 24/26 + Docker; this environment has Node 22 and no Docker | No install here; the install gate moves to the target host. |
| C-06 | Owner profile name (v1.2 §16) vs account name "Mohamed Romeo ." | Treated as the same person; the pack should pick one canonical form. |
| C-07 | Pack requires a Dashboard/Control UI; OpenClaw ships one | No custom UI is built; the Control UI is used. |
