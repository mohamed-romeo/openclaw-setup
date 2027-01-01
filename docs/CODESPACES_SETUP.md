# Codespaces Setup — exact, runnable

- Document ID: DEPLOY-CODESPACES-1.0
- Scope: getting a fresh GitHub Codespace to a working OpenClaw Gateway with the hardened posture.
- Status: **not executed end to end.** The environment this was written in cannot run it (Node 22, no Docker). The preflight guard was executed and fails closed as designed — see §7.
- Requirement IDs: PR-01, DEP-01, SEC-02, SEC-05 · Tests: AT-01, AT-13, AT-28

## 1. Files

| File | Purpose |
|---|---|
| `.devcontainer/devcontainer.json` | Node 24 image + Docker-in-Docker feature + host requirements |
| `.devcontainer/preflight.sh` | read-only check after container creation (installs nothing) |
| `.devcontainer/setup.sh` | the one setup script: install, harden, build sandbox image, verify |
| `.gitignore` | keeps state, logs and local env files out of the repo |

## 2. Create the codespace

1. Push this repo to GitHub.
2. On the repo: **Code → Codespaces → Create codespace on main**. The devcontainer definition is picked up automatically.
3. Wait for the container build. `postCreateCommand` runs `preflight.sh`, which only reports versions.

The devcontainer pins the machine class with `hostRequirements`: 2 CPUs, 8 GB memory, 32 GB storage — the Codespaces free-tier size.

## 3. Run the setup

```bash
bash .devcontainer/setup.sh
```

What it does, with the source for each step:

| Step | Command | Source (accessed 2026-12-11) |
|---|---|---|
| Engine check | asserts `node >=24.16.0 <25 \|\| >=26.1.0` | https://docs.openclaw.ai/install |
| Install (npm ≥11.16 / 12) | `npm install -g openclaw@2026.12.8 --allow-scripts=openclaw` | https://docs.openclaw.ai/install (the docs show `@latest`; pinning is standard npm version syntax) |
| Install (npm ≤11.15) | same without `--allow-scripts` | https://docs.openclaw.ai/install ("npm 11.15 and earlier ... must be unflagged") |
| Required mode | `openclaw config set gateway.mode local` | https://docs.openclaw.ai/cli/gateway/running ("Refuses to start unless `gateway.mode=local`") |
| Bind | `openclaw config set gateway.bind loopback` | https://docs.openclaw.ai/gateway/config-gateway (in a detected container, unset `bind` resolves to `0.0.0.0`) |
| Sandbox | `agents.defaults.sandbox.mode all`, `backend docker`, `scope agent`, `workspaceAccess rw` | https://docs.openclaw.ai/gateway/config-agents/sandbox |
| Telemetry | `update.checkOnStart false`, `telemetry.enabled false` | https://docs.openclaw.ai/gateway/telemetry |
| Sandbox image | `bash "$(npm root -g)/openclaw/scripts/sandbox-image-build.sh"` | https://docs.openclaw.ai/gateway/sandboxing/images-and-setup (the image is **not** pulled from a registry) |
| Telegram (optional) | `openclaw channels add --channel telegram --token <token>` | https://docs.openclaw.ai/channels/telegram/setup |
| Verify | `openclaw --version`, `openclaw doctor`, `openclaw sandbox explain`, `openclaw security audit` | https://docs.openclaw.ai/install ("Verify the install"), https://docs.openclaw.ai/start/why-openclaw/the-trust-boundary |

## 4. Start it

```bash
exec openclaw gateway run
```

`exec` matters: the upstream docs state that a foreground Gateway does not follow the lifetime of the process that started it, so a wrapper that does not forward signals leaves it running. Ctrl-C reaches the Gateway directly this way.

Control UI: `http://127.0.0.1:18789`. In Codespaces the port is private by default. **Do not switch it to public** unless you first set a gateway password/token — the Gateway blocks non-loopback binds without auth, but a forwarded port is a different path and should be treated as exposure (AT-28).

## 5. What the owner must provide (secrets)

Nothing secret goes into a file in this repo. All of it goes into **Codespaces secrets**, which the platform injects as environment variables into the codespace.

| Secret name | What it is | Where to create it |
|---|---|---|
| `<PROVIDER>_API_KEY` — e.g. `ANTHROPIC_API_KEY`, `OPENAI_API_KEY` | the model provider key | provider console → API keys |
| `TELEGRAM_BOT_TOKEN` | the bot token from BotFather | Telegram → `@BotFather` → `/newbot` |
| `OPENCLAW_GATEWAY_PASSWORD` | optional: gateway auth password if you ever expose the port | generate locally, store only in Codespaces secrets |

How to add them:

1. GitHub → **Settings → Codespaces → Secrets** (personal) or the repo's **Settings → Secrets and variables → Codespaces** (repo-scoped).
2. **New secret** → name exactly as above → paste the value → save.
3. Select the repository this codespace belongs to.
4. **Stop and restart the codespace** — Codespaces secrets are injected at creation/start, not into a running session.

Rules that keep this safe:

- Never paste a key into the chat with the agent, into a commit, into `.env.example`, or into a config file.
- `openclaw models status` tells you whether the provider credential is visible; it never prints the key.
- OpenClaw reads the key from the environment on the gateway host; for a daemon it also reads `~/.openclaw/.env` — that file is inside the codespace, so treat the codespace as the trust boundary and keep it private.
- Revoke and reissue a key from the provider console if it is ever exposed. Do not try to "clean" git history as the only fix.

## 6. After setup

1. `openclaw models status` — confirm the provider credential is visible.
2. `openclaw config set agents.defaults.model.primary <provider/model>` — e.g. `anthropic/claude-sonnet-4-6` (format from https://docs.openclaw.ai/help/faq-models; the exact model ID must be one your provider account actually serves).
3. `exec openclaw gateway run`.
4. Telegram: DM the bot, then `openclaw pairing list telegram` and `openclaw pairing approve telegram <CODE>`.
5. First real test: ask for a small file change in the workspace, confirm the diff, and check `openclaw security audit` is clean.

## 7. What was actually verified here, and what was not

Verified in the build environment:

- The preflight guard runs and **fails closed**: with Node 22.23.5 the script exits 1 with the exact remediation text. That is the behaviour we want when the engine floor is not met.
- `bash -n` parses both scripts.
- The image tag `mcr.microsoft.com/devcontainers/typescript-node:24` exists in the Microsoft registry (tags list includes `24`, `24-bookworm`, `24-trixie`, `24-bullseye`).
- The feature id `ghcr.io/devcontainers/features/docker-in-docker:4` is the current major version per the devcontainers/features README.

**Not verified** (cannot be, here): the actual install, the `openclaw config set` key acceptance, the sandbox image build, `doctor`, `sandbox explain`, `security audit`, Telegram pairing. Those are the AT items still marked `NOT RUN`.

Two things that are **not documented upstream** and are therefore guesses I have flagged rather than hidden:

1. Whether `mcr.microsoft.com/devcontainers/typescript-node:24` currently ships a Node patch ≥ 24.16. The script asserts it instead of assuming; if it fails, the remediation is in the error message.
2. Whether the exact config key `channels.telegram.dmPolicy` accepts `pairing` via `config set` on this version (the docs show `dmPolicy: "pairing"` in the config file). The script treats a failure as a warning and prints the manual command.

## 8. Costs and limits

- Codespaces free tier: 60 hours/month, 180 hours/month for a verified student account. A running Gateway burns quota; stop the codespace when done.
- The codespace is ephemeral: workspace state must be backed up or committed; `~/.openclaw` lives and dies with it.
- Docker-in-Docker needs a privileged container; that is how Codespaces supports Docker, and it is also why the codespace itself is part of the trust boundary.
