# OpenClaw setup

This is not an agent codebase. **OpenClaw is the upstream project**; nothing in this repository is agent source code written by the owner. What is here is the setup he built around OpenClaw: a hardened configuration, the install and Docker scripts, the working rules, and the documentation he wrote while getting it running on GitHub Codespaces.

The runtime is `ghcr.io/openclaw/openclaw`, pinned to `2026.12.8`. Everything else is his layer on top.

## What is here

| Path | What it is |
| --- | --- |
| `scripts/setup.sh` | One-shot setup for a fresh Codespace: preflight (Node >= 24.16, npm, Docker), install OpenClaw pinned to 2026.12.8, write the hardened config, build the sandbox image OpenClaw does not ship, optionally wire Telegram, then verify version, doctor, sandbox posture and security audit. It never starts the gateway and never writes a secret to disk. Re-running it is safe. |
| `scripts/docker-gateway-setup.sh` | The Docker gateway fix, in one command: preflight for Docker, Compose v2, the daemon socket, RAM against the 6 GB build floor and disk; secret presence checks that never print values and fail closed when no auth secret is set; uid 1000 ownership; pinned pull; a first-run onboarding guard that only goes interactive on a TTY; `up -d`; a health wait that dumps logs on failure; the sandbox image build; a sandbox-mode report that changes no config; then `compose ps`, 40 log lines and `doctor`. |
| `scripts/docker-compose.openclaw.yml` | Gateway plus CLI sidecar on the Codespaces Docker daemon: pinned image, `user: 1000:1000`, loopback publish on `127.0.0.1:18789`, bind mounts for state and workspace, the Docker socket on the gateway only, secrets interpolated from the environment, node healthcheck on `/healthz`. |
| `config/openclaw.hardened.example.json5` | The hardened configuration: sandbox mode `all`, loopback binding, telemetry off. |
| `AGENTS.md` | The working rules the agent operates under: what it may do, what it must ask for, how it handles secrets, how it reports. |
| `docs/` | The working documentation: install and deployment, Codespaces setup, the sandbox on Codespaces, security and approvals, approval grants, the learning loop and the self-improvement loop, the brain architecture, skills sources, model and provider options, free models catalogue, engineering doctrine, operations and rollback, knowledge in git, the Telegram channel, open questions. |
| `scripts/*.sh`, `scripts/*.py` | The checks and harnesses used alongside it: `secret-scan.sh`, `check-protected-paths.sh`, `posture-check.sh`, `brain-check.sh`, `brain-trial.sh`, `self-improve-round.sh`, `research-round.sh`, `run-dsh-sandboxed.sh`, plus the skill and UI artifact verifiers. |
| `training/`, `tests/`, `self-improve/`, `self-code/`, `skills/`, `plugins/`, `knowledge/`, `research/` | The trial harness and its rubrics, fixtures, results, the skills and plugins it works with, and the state it keeps. |
| `.github/workflows/` | Two workflows: the learning loop and the self-improvement gate. Both use only the automatic `GITHUB_TOKEN`; no other credential is configured. |
| `.devcontainer/` | The Codespace definition the setup script expects. |

## How to run it

```bash
# in a fresh Codespace from this repo's devcontainer
bash scripts/setup.sh
```

Then start the gateway yourself, in the foreground:

```bash
openclaw gateway
```

For the container route instead:

```bash
export OPENCLAW_GATEWAY_TOKEN=...      # or OPENCLAW_GATEWAY_PASSWORD
export GEMINI_API_KEY=...              # or NVIDIA_API_KEY
bash scripts/docker-gateway-setup.sh
```

Secrets come from the environment or from Codespaces secrets. The scripts check that a secret exists and never print its value; the compose file interpolates from the environment, so nothing lands in a file.

## What is his and what is upstream

- **Upstream (not his):** OpenClaw itself - the runtime, the gateway, the sandbox builder, the CLI, the skill format. See the upstream project for its licence and its documentation. `THIRD_PARTY_NOTICES.md` records the third-party material this setup relies on.
- **His:** the hardened configuration, every script in `scripts/`, `AGENTS.md` and the working rules, the documentation in `docs/`, the trial harness under `training/` with its rubrics and fixtures, the two workflows, and the devcontainer.

## Limits, stated plainly

- This is a configuration and operations repository, not a product. Nothing here is a security certification: the scripts check posture and fail closed, but they do not prove the sandbox is airtight.
- The image tag is pinned to `2026.12.8`. Upstream moves; treat the pinned version as what was tested, and read `docs/OPERATIONS_UPGRADE_ROLLBACK.md` before moving it.
- `docs/OPEN_QUESTIONS.md` records the trade-offs that are deliberate rather than bugs - for example, that `skill_workshop` is unavailable while sandbox mode is `all`, so learned skills are managed through the CLI instead.
- The trial harness and its results are the owner's own working material. Where a result was produced by a check that later turned out to be wrong, the note stays in place rather than being tidied away.
