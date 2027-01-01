# Sandbox on Codespaces — why the Docker sandbox fails there, and the supported way to run it

- Document ID: SANDBOX-CS-1.0
- Status: research + design. **Nothing here was executed in this environment** (no Docker daemon where this was written). Every claim is either quoted from official docs with an access date, or labelled as our reasoning.
- Requirement IDs: SEC-03 (sandboxed execution), SEC-05 (no silent capability growth), OPS-02 (deployment target) · Tests: AT-22 (new)
- Question answered: the Gateway runs in a GitHub Codespaces container, a Docker daemon runs inside that same container, and creating a sandbox fails with `Cannot resolve sandbox bind sources from this Gateway container ... No such container: 4b49849...`.

## 1. What the error actually says

OpenClaw, when the Gateway runs inside a container, does two things before it starts a sandbox:

1. **It verifies its own container identity** against the Docker daemon it is about to use, before trusting that daemon's mount table.
2. **It translates** managed workspace, agent-workspace and skill paths from the Gateway's filesystem into the Docker host's paths, using that mount table.

The documented rule behind the message: *"OpenClaw refuses sources whose container or Docker daemon it cannot verify."* Source: https://docs.openclaw.ai/gateway/sandboxing/docker-backend (accessed 2026-12-12).

In a Codespace the Gateway is a **plain process** inside the devcontainer, while `dockerd` runs **inside that same devcontainer**. The Gateway detects that it is containerized (its hostname / cgroup belongs to the Codespaces container, the `4b49849…` in the error), then asks the inner daemon to inspect that container — and the inner daemon has never seen it, because from its point of view that container is its own host. Hence `No such container`.

This is a **refusal, not a bug**. OpenClaw will not guess a path mapping, because a wrong guess would mount the wrong host directory into a sandbox that runs untrusted code.

## 2. The documented constraint, verbatim in substance

From the Docker backend page (same URL as above), the "Docker-out-of-Docker (DooD) constraints" list:

- If the Gateway runs in Docker, it creates **sibling** sandbox containers through the host's Docker socket.
- Keep workspace paths in `openclaw.json` **relative to the Gateway filesystem**, e.g. `/home/node/.openclaw/workspace`.
- **Use the Docker daemon that runs the Gateway.** OpenClaw verifies its container identity before trusting the daemon's mount table.
- Managed sources and their visible nested mounts **must come from bind mounts**. Named volumes, tmpfs, and files in the Gateway image are unsupported sources for sibling sandbox mounts.
- A writable sandbox requires a writable Gateway bind; use `workspaceAccess: "ro"` for read-only sources.
- **Restart the Gateway after changing its mounts or Docker connection.**

Read that second bullet as the diagnosis: the pattern OpenClaw supports is *Gateway in a container, sandbox containers as siblings on the same daemon*. Codespaces gives the opposite shape — Gateway as a process, daemon in a container — and that shape has no container to verify.

## 3. Q1 — the official containerized Gateway

OpenClaw publishes a supported Docker deployment: a Compose stack with an `openclaw-gateway` service and an `openclaw-cli` sidecar, driven by `scripts/docker/setup.sh` from a repo checkout.

**Images** (https://docs.openclaw.ai/install/docker, accessed 2026-12-12):

| Purpose | Image |
|---|---|
| Primary registry | `ghcr.io/openclaw/openclaw:latest` |
| Docker Hub mirror | `openclaw/openclaw:latest` |
| Locally built | `openclaw:local` (via `./scripts/docker/setup.sh`) |

Tags: stable releases move `latest` and `main`; version tags look like `2026.9.3`, prereleases like `2026.9.1-beta.1`; trailing-month Gateway releases move `extended-stable`. Variants: `slim`, `main-slim`, `extended-stable-slim`, `latest-browser`, `main-browser`, `extended-stable-browser`. The default image bundles the `codex` and `diagnostics-otel` plugins; a `-browser` variant also ships Chromium for the Gateway-controlled browser. The docs explicitly say to use GHCR or Docker Hub and **avoid unofficial mirrors**.

**Sandbox bootstrap** (same page, "Agent sandbox"):

```bash
export OPENCLAW_SANDBOX=1
export OPENCLAW_DOCKER_SOCKET=/var/run/docker.sock   # default location; override for rootless
./scripts/docker/setup.sh
```

`setup.sh` mounts `docker.sock` **only after sandbox prerequisites pass**; if sandbox setup cannot complete it resets `agents.defaults.sandbox.mode` to `off` rather than leaving a half-configured stack. That fail-closed behaviour is the reason to prefer the script over hand-written Compose when possible.

The sandbox image itself is separate from the Gateway image. Default: `openclaw-sandbox:trixie-slim`, built with `scripts/sandbox-setup.sh` from a source checkout, or the inline `docker build` from https://docs.openclaw.ai/gateway/sandboxing/images-and-setup (accessed 2026-12-12). A source build needs **at least 6 GB RAM** (docs, "OOM-killed during image build (exit 137)").

Day-to-day commands (https://docs.openclaw.ai/install/docker/compose-operations, accessed 2026-12-12): `docker compose up -d openclaw-gateway`, `docker compose ps`, `docker compose logs -f openclaw-gateway`, `docker compose exec openclaw-gateway bash`, `docker compose run --rm openclaw-cli <command>`. The `openclaw-cli` service shares the Gateway's PID and network namespaces on purpose (`pid: "service:openclaw-gateway"`); keep both if you define your own CLI service.

## 4. Q2 — is there a setting that skips the identity resolution?

**No documented one.** I searched the full documentation corpus (40.7 MB, `https://docs.openclaw.ai/llms-full.txt`, accessed 2026-12-12) for the error string and for every plausible knob. What exists, and what each one actually does:

| Knob | What it really does | Does it help here? |
|---|---|---|
| `agents.defaults.sandbox.docker.binds[]` | Operator-supplied sources **keep their host-path contract** — OpenClaw does not translate them | Partly. Only for the paths you list yourself; the managed workspace/skill mounts still need translation, and the identity check still gates the daemon |
| `dangerouslyAllowExternalBindSources: true` | Relaxes the **allowed-roots** check only | No. The docs are explicit that the credential/system deny-list cannot be disabled and this override does not touch verification |
| `workspaceAccess: "none"` | Keeps the host agent workspace out of the sandbox | Reduces what needs translating, but the sandbox still needs a workspace container and a verified daemon |
| `sandbox.mode: "off"` | No sandbox at all | It "works" by removing the isolation. See §8 |

There is no `OPENCLAW_*` variable, config key or flag documented to bypass container-identity verification. The error is the product's fail-closed design, and treating a bypass as the fix would be trading the security property for a green checkmark.

## 5. Q3 — other backends, judged for Codespaces

Capability matrix source: https://docs.openclaw.ai/gateway/sandboxing/supported-capability-matrix (accessed 2026-12-12). Backend pages as cited.

| Backend | What it needs | Works inside a Codespace? | Verdict |
|---|---|---|---|
| `docker` | A daemon OpenClaw can verify | Only if the **Gateway itself is a container on that daemon** (§6) | **Recommended fix** |
| `podman` | Podman ≥ 5.0; sibling containers through the host engine; **no sandboxed browser** | Same nesting problem (docs: "Podman-outside-of-Podman constraints"); rootless keyring quota errors are documented on busy hosts | Not better than Docker here |
| `ssh` | Any SSH-reachable machine with `/bin/sh`, `python3`, GNU `stat -c`, `readlink -f -n` reachable from a **non-interactive** shell; **no sandboxed browser**, no extra host folders | Yes, technically — but it needs a **second machine**, i.e. a paid VPS in practice | Fallback if the container path is refused; breaks the zero-budget rule unless the second machine is already owned |
| `openshell` | `openshell` CLI on the Gateway's PATH, an OpenSSH client, a reachable OpenShell gateway (v0.0.88+) with permission to create sandboxes | Adds another control plane to operate | Overkill for one user |
| `crabbox` | Crabbox ≥ 0.85.1 + a **Daytona lease**; `crabbox exec --check --provider daytona` must report `execution: true` and `currentRepoStop: true` | Cloud leases | **Rejected: paid** |

Also documented, and relevant to any Codespaces answer: sandbox backends isolate **tool execution only** — they do not move the Gateway, native plugins or control-plane RPC into the sandbox (same capability-matrix page).

## 6. Q4 — the exact steps for the recommended fix

Goal: put the Gateway **in a container on the Codespaces-inner Docker daemon**, so the sandbox containers become its siblings and its identity is inspectable. This is the documented DooD shape; the unusual part is only that the "host" is a Codespace.

### 6.1 Prerequisites inside the Codespace

1. Docker daemon reachable inside the codespace (already true in the reported setup). If starting from scratch, the devcontainer needs a Docker-in-Docker feature; the daemon then listens on `/var/run/docker.sock` inside the container.
2. `docker compose` v2 available.
3. **At least 4 cores** on the codespace if you will build the sandbox image locally (docs require ≥6 GB RAM for that build; the 2-core class is the one to avoid). Codespaces machine types run from 2 to 32 cores (https://docs.github.com/en/codespaces/customizing-your-codespace/changing-the-machine-type-for-your-codespace, accessed 2026-12-12).
4. Disk for two images (Gateway + `openclaw-sandbox:trixie-slim`). Codespaces storage is a fixed per-machine allocation, so check `df -h` before pulling.

### 6.2 Bring up the Gateway as a container

With a source checkout (preferred, because `setup.sh` does the prerequisite checks and the fail-closed reset):

```bash
cd /workspaces/<repo>            # the OpenClaw checkout
export OPENCLAW_IMAGE="ghcr.io/openclaw/openclaw:latest"   # or a pinned tag such as 2026.9.3
export OPENCLAW_SANDBOX=1
export OPENCLAW_DOCKER_SOCKET=/var/run/docker.sock
export OPENCLAW_SKIP_ONBOARDING=1        # only if you configure the provider key another way
./scripts/docker/setup.sh
```

Paths checked: `scripts/docker/setup.sh`, `scripts/sandbox-setup.sh` and `docker-compose.yml` all exist on `main` in `openclaw/openclaw` (HTTP 200 from `raw.githubusercontent.com`, checked 2026-12-12). So the scripted flow in this section is real, not inferred from prose.

**Runnable artifacts in this repo:** `scripts/docker-compose.openclaw.yml` (the full stack, pinned to `2026.12.8`, socket on the Gateway only, loopback publish, secrets interpolated from the environment and never written to a file) and `scripts/docker-gateway-setup.sh` (preflight, pull, first-run onboarding guard, `up -d`, health wait, sandbox image build, then `ps` + 40 log lines + `doctor`). One command: `bash scripts/docker-gateway-setup.sh`.

Without a checkout, the equivalent Compose contract (fields taken from the documented env reference and Compose operations page; this is **our** file, not a vendor artifact):

```yaml
services:
  openclaw-gateway:
    image: ghcr.io/openclaw/openclaw:latest
    restart: unless-stopped
    ports:
      - "127.0.0.1:18789:18789"
    environment:
      - OPENCLAW_GATEWAY_TOKEN=${OPENCLAW_GATEWAY_TOKEN}
      - OPENCLAW_STATE_DIR=/home/node/.openclaw
      - OPENCLAW_CONFIG_DIR=/home/node/.openclaw
      - OPENCLAW_TZ=Africa/Cairo
    volumes:
      - /workspaces/<repo>/.openclaw:/home/node/.openclaw            # state: config, credentials
      - /workspaces/<repo>/agent-workspace:/home/node/.openclaw/workspace   # agent workspace
      - /var/run/docker.sock:/var/run/docker.sock                    # the daemon that will run the sandboxes
    user: "1000:1000"
  openclaw-cli:
    image: ghcr.io/openclaw/openclaw:latest
    network_mode: "service:openclaw-gateway"
    pid: "service:openclaw-gateway"
    volumes:
      - /workspaces/<repo>/.openclaw:/home/node/.openclaw
      - /workspaces/<repo>/agent-workspace:/home/node/.openclaw/workspace
      - /var/run/docker.sock:/var/run/docker.sock
    user: "1000:1000"
    entrypoint: ["openclaw"]
```

Why each line matters:

- **The socket.** It is what makes the sandbox containers siblings. Documented warning, on the same page as the sandbox bind rules: *"Binding `/var/run/docker.sock` effectively hands host control to the sandbox; only do this intentionally."* And separately: *"never mount the host Docker socket into agent sandbox containers."* The socket belongs to the **Gateway**, never to a sandbox.
- **Bind mounts, not named volumes.** Documented: managed sources must come from bind mounts; named volumes, tmpfs and image files are unsupported as sibling-sandbox sources. That is why the workspace and state are `/workspaces/...` host paths.
- **`user: "1000:1000"`.** The image runs as `node` (uid 1000) and the docs' EACCES guidance is to make the host bind mounts owned by uid 1000.
- **Loopback publish.** `127.0.0.1:18789` keeps the Control UI off the public internet; Codespaces port forwarding gives you an authenticated HTTPS URL for the same port without binding the Gateway to the world.

### 6.3 Build the sandbox image on the same daemon

```bash
scripts/sandbox-setup.sh        # from a source checkout
# or the inline docker build from docs.openclaw.ai/gateway/sandboxing/images-and-setup
docker image ls | grep openclaw-sandbox
```

### 6.4 Point the agent at the sandbox

```json5
{
  agents: {
    defaults: {
      sandbox: {
        mode: "all",
        backend: "docker",
        scope: "session",
        workspaceAccess: "ro",
        docker: {
          image: "openclaw-sandbox:trixie-slim",
          readOnlyRoot: true,
          tmpfs: ["/tmp", "/var/tmp", "/run"],
          network: "none",
          capDrop: ["ALL"],
        },
      },
    },
  },
}
```

Defaults, per the Docker backend page: `network: "none"`, `readOnlyRoot: true`, `capDrop: ["ALL"]`, image `openclaw-sandbox:trixie-slim`; sandbox containers get an init process and `no-new-privileges`; with `workspaceAccess: "ro"` the workspace mounts read-only at `/agent` and writes to it are rejected.

### 6.5 Verify (and only then call it working)

```bash
docker compose ps                       # gateway healthy
docker compose logs -f openclaw-gateway # no bind-source error at sandbox creation
docker compose exec openclaw-gateway openclaw doctor
docker ps --format '{{.Names}} {{.Image}}'   # a sandbox container appears when a tool runs
```

`openclaw doctor` and the sandbox CLI (`https://docs.openclaw.ai/cli/sandbox`, accessed 2026-12-12) are the documented ways to inspect the effective sandbox policy. **Restart the Gateway after changing its mounts or the Docker connection**; a sandbox that already exists with different mounts will be reported as needing a scoped `sandbox recreate`.

### 6.6 Reaching it from the codespace / phone

Codespaces forwards `127.0.0.1:18789` to a private HTTPS URL. The Control UI token lives in `.env` (`OPENCLAW_GATEWAY_TOKEN`); `docker compose run --rm openclaw-cli dashboard --no-open` prints the URL again. If you keep `gateway.bind` at loopback, the port forward is the only route in — which is the posture we want.

## 7. Q5 — is it possible inside Codespaces at all?

**Yes, but only in the containerized-Gateway shape of §6.** Two statements, kept separate:

- **Not possible:** Gateway as a bare process in the devcontainer + Docker backend. The identity check cannot pass, because the daemon cannot inspect a container it considers its own host. No documented setting changes that (§4).
- **Possible:** Gateway as a container on the Codespaces-inner daemon, with the workspace, state and socket bind-mounted. This is the documented DooD pattern, and Codespaces does run `dockerd` inside the devcontainer (that is the reported setup).

If Codespaces still refuses it (some host configurations do not permit the nesting), the honest alternatives, in order:

1. **A machine you already own**, Gateway as a container there, same Compose file. Zero new cost, best isolation.
2. **A small VPS** — breaks "I am not paying money" (his words, translated). Flagged, not recommended.
3. **`backend: "ssh"`** to any machine you already have SSH access to. No sandboxed browser, no extra host folders.
4. **`sandbox.mode: "off"`** with tool policy + approvals only. This is a real downgrade: every shell command then runs with the Gateway's own privileges inside the Codespace.

## 8. Risks of the recommended fix

| Risk | Why it matters | Mitigation |
|---|---|---|
| Docker socket inside the Gateway container | Control of the inner daemon ≈ control of the Codespace filesystem | Only the Gateway gets the socket; never a sandbox; keep `127.0.0.1` publish; token auth on |
| Nested containers can be unstable | DinD inside a devcontainer is a known-fragile arrangement; cgroup/namespace limits vary by host | Keep the sandbox image small, pin tags, and have §7's fallbacks ready |
| Codespaces is ephemeral | Stopping a codespace destroys the machine; state must live outside it | State and workspace are bind mounts under `/workspaces`, committed or backed up; `docs/KNOWLEDGE_IN_GIT.md` already covers this |
| Quota | 60 h/month free, 180 h/month for verified students; the machine class bills multipliers | Documented in `docs/CODESPACES_SETUP.md`; a containerized Gateway does not change the quota |
| Path drift | DooD translation only works while the mounts are the ones the Gateway saw at start | Restart the Gateway after any mount change; honour the `sandbox recreate` message |
| Image size | Gateway image + sandbox image + browser variant can exceed a small disk | Use `slim` variants; skip `-browser` unless the sandboxed browser is needed |

## 9. What is unverified here

- **None of §6 was executed.** This environment has no Docker daemon, so pulling images, `compose up`, health and sandbox creation are design, not evidence. What *was* executed on the two artifacts: `bash -n` (clean), a YAML parse of the compose file (both services, pinned tag, `user: 1000:1000`, loopback publish, socket only on the Gateway, no socket on the CLI), and six preflight paths of the script — docker missing, daemon down, socket missing, auth secret missing (fails closed), and no-config-without-TTY (stops before hanging instead of blocking on a prompt). The first real run must produce the outputs in §6.5 before anyone calls it fixed.
- **The exact error string is not in the documentation.** I searched `llms-full.txt` (40.7 MB) for it and for `inspectable`; the message exists in the product, not in the docs. The diagnosis in §1 is our reading of the documented rule plus the reported environment, not a quoted vendor explanation.
- **Codespaces host policy for nested containers** was not verified for this account; the reported daemon is evidence that DinD is enabled, not that sibling sandbox containers will be permitted.
- **Machine RAM per core** is not published in the page I read; §6.1 therefore says "4 cores" as a judgment against the documented 6 GB build floor, not as a quoted spec.

## 10. Sources (accessed 2026-12-12)

- Docker backend, DooD constraints, bind rules, defaults: https://docs.openclaw.ai/gateway/sandboxing/docker-backend
- Containerized Gateway, images and tags, sandbox bootstrap: https://docs.openclaw.ai/install/docker
- Compose command table, CLI sidecar namespaces, sandbox accordion: https://docs.openclaw.ai/install/docker/compose-operations
- Docker env reference (`OPENCLAW_SANDBOX`, `OPENCLAW_DOCKER_SOCKET`, `OPENCLAW_EXTRA_MOUNTS`, `OPENCLAW_TZ`, `OPENCLAW_SKIP_ONBOARDING`): https://docs.openclaw.ai/install/docker/environment-variables
- Sandbox image build and the 6 GB floor: https://docs.openclaw.ai/gateway/sandboxing/images-and-setup
- Docker agent sandbox + troubleshooting: https://docs.openclaw.ai/install/docker/sandbox-and-troubleshooting
- Capability matrix: https://docs.openclaw.ai/gateway/sandboxing/supported-capability-matrix
- SSH backend contract: https://docs.openclaw.ai/gateway/sandboxing/ssh-backend
- Podman-outside-of-Podman constraints: https://docs.openclaw.ai/gateway/sandboxing/podman-backend
- OpenShell prerequisites: https://docs.openclaw.ai/gateway/openshell
- Crabbox / Daytona leases: https://docs.openclaw.ai/gateway/sandboxing/crabbox-backend
- Sandbox CLI: https://docs.openclaw.ai/cli/sandbox
- Codespaces machine types (2–32 cores, `standardLinux32gb`): https://docs.github.com/en/codespaces/customizing-your-codespace/changing-the-machine-type-for-your-codespace
- Full docs corpus searched for the error string and for bypass knobs: https://docs.openclaw.ai/llms-full.txt
