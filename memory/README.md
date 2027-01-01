# memory/ — the agent's own memory surface

OpenClaw's documented workspace layout puts the **daily memory log** here as `memory/YYYY-MM-DD.md`
and the **curated long-term memory** in `MEMORY.md` at the workspace root. The session bootstrap injects
`AGENTS.md`, `SOUL.md`, `IDENTITY.md`, `USER.md`, `BOOTSTRAP.md` and `MEMORY.md` — it does **not** inject
files from subdirectories, so nothing in this folder reaches a prompt unless a tool reads it.

Sources (accessed 2026-12-12): https://docs.openclaw.ai/concepts/agent-workspace and the workspace
layout section of https://docs.openclaw.ai/llms-full.txt.

## Rules for this folder

- One file per day: `memory/YYYY-MM-DD.md`. Append, never rewrite history.
- Durable facts that should survive a session go to `MEMORY.md` at the workspace root, not here.
- This folder is committed to git so a dead Codespace costs nothing (`docs/KNOWLEDGE_IN_GIT.md`).
- Nothing here may contain a secret, a token, a password, or a full API response that carries one.
  `scripts/secret-scan.sh` runs before any commit.

- The agent may write here without asking. It may not delete a file here without an exact approval.
