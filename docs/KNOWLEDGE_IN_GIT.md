# Keeping memory and skills in git

- Document ID: GIT-KNOWLEDGE-1.0
- Requirement IDs: MEM-01…MEM-04, OPS-01 · Tests: AT-16, AT-18, AT-24
- Why: a Codespace is disposable. If memory and skills live only in `~/.openclaw`, they die with the machine. If they live in the repository, they survive, they have history, and every change is reviewable.

## 1. What goes in git and what never does

| In git | Never in git |
|---|---|
| `agent-workspace/MEMORY.md`, `USER.md`, `AGENTS.md` | `.env` files of any kind |
| `agent-workspace/memory/YYYY-MM-DD.md` | provider API keys, bot tokens, gateway passwords |
| `agent-workspace/skills/<slug>/` (enabled skills) | `~/.openclaw/` runtime state, sessions, logs |
| `skills-proposals/<slug>/` (not enabled) | browser profiles, cookies, auth stores |
| `research/` (inbox, triage, evidence) | backups containing conversation content |
| `knowledge/watchlist.json` | anything under a path the owner marked private |

`.gitignore` already excludes `.env*`, `.openclaw/`, and security-audit output.

## 2. Point the agent's workspace at the repo

```bash
# one-time, in the Codespace
mkdir -p agent-workspace/skills agent-workspace/memory
openclaw config set agents.defaults.workspace "$PWD/agent-workspace"
openclaw config get agents.defaults.workspace
```

OpenClaw loads workspace skills from `<workspace>/skills` at the highest precedence ("Workspace skills — `/skills`", https://docs.openclaw.ai/skills, accessed 2026-12-11), so an enabled skill is simply a directory there. The commit that adds it is the version record.

Memory files follow OpenClaw's own layout (`MEMORY.md`, `USER.md`, `memory/YYYY-MM-DD.md`, per https://docs.openclaw.ai/concepts/memory-architecture), which means the agent writes them without any custom code.

## 3. The daily rhythm

```bash
# start of a session
git switch main && git pull --ff-only

# during work the agent writes memory/skills under agent-workspace/
# before stopping
bash scripts/secret-scan.sh
git add agent-workspace research
git commit -m "memory: <what changed>"
git push
```

Two rules that avoid most pain:

- **Pull before you write.** A Codespace that sat for a day will otherwise produce conflicts in memory files.
- **Commit small and often.** A 300-line memory commit is unreviewable; ten small ones are not.

## 4. Secret policy

1. Never write a secret into a file that git tracks. Keys live in Codespaces secrets (environment variables) or the runtime's protected store.
2. `scripts/secret-scan.sh` runs before every commit and inside the PR gate. It catches common key shapes and forbidden filenames; it is a seatbelt, not a guarantee.
3. If a secret lands in a commit anyway:
   - **rotate it first** (provider console, BotFather, wherever it came from) — assume it is public the moment it is pushed;
   - then remove it from the working tree and commit;
   - rewriting history is optional cleanup, never the fix.
4. Memory is written by a model, so it can quote something it should not. The scan runs on memory files too; anything that looks like a credential is stripped before commit.

## 5. If the repo is public

Everything committed is world-readable. That is acceptable for skills, generic notes and code. It is not acceptable for project-specific notes, client names, or anything the owner would not put on a billboard. Decide the repo's visibility before the first memory commit — see `docs/SELF_IMPROVEMENT.md` §7 for how visibility also decides whether the merge gate is enforced.

## 6. Restore after a lost Codespace

```bash
git clone <repo> && cd <repo>
bash .devcontainer/setup.sh          # reinstalls the runtime, applies the hardened config
openclaw config set agents.defaults.workspace "$PWD/agent-workspace"
```

Memory, skills and research come back with the clone. What does not come back: the runtime's own state directory (`~/.openclaw`), sessions and logs — which is why nothing durable is allowed to live only there.
