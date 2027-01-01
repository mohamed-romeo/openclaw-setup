#!/usr/bin/env bash
#
# docker-gateway-setup.sh — bring up the OpenClaw Gateway as a container on the
# Codespaces Docker daemon (DooD pattern) and prove it is healthy.
#
# What it does, in order:
#   1. preflight: docker, compose v2, daemon reachable, docker socket, RAM, disk
#   2. preflight: auth secret and provider key present (values are never printed)
#   3. state/workspace directories exist and are owned by uid 1000
#   4. pull the pinned Gateway image
#   5. first-run onboarding if there is no config yet (interactive, TTY only)
#   6. docker compose up -d openclaw-gateway
#   7. wait for the container health check to report healthy
#   8. build the default sandbox image (openclaw-sandbox:trixie-slim) if missing
#   9. report the sandbox mode and print: compose ps, last 40 log lines, doctor
#
# It writes no secret to any file, and it never runs `docker compose config`
# (that command resolves interpolation and would print the secrets).
#
# Usage:
#   bash scripts/docker-gateway-setup.sh [--skip-pull] [--no-sandbox-image] [--help]
#
# Sources for every step are cited above the command that uses them.
# All URLs accessed 2026-12-12.

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.openclaw.yml"

# Bind sources default to the repo root; override with INSTINCT_ROOT to point the
# Gateway at another checkout. Same variable the compose file reads.
# Source: https://docs.openclaw.ai/gateway/sandboxing/docker-backend (DooD constraints)
INSTINCT_ROOT="${INSTINCT_ROOT:-${REPO_ROOT}}"
export INSTINCT_ROOT

GATEWAY_CONTAINER="openclaw-gateway"
GATEWAY_PORT="${OPENCLAW_GATEWAY_PORT:-18789}"
SANDBOX_IMAGE="openclaw-sandbox:trixie-slim"
HEALTH_TIMEOUT_SECONDS="${HEALTH_TIMEOUT_SECONDS:-180}"
SKIP_PULL=0
BUILD_SANDBOX_IMAGE=1

log()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[33m    WARN: %s\033[0m\n' "$*"; }
die()  { trap - ERR; printf '\033[31m\nFAILED: %s\033[0m\n' "$*" >&2; exit 1; }

on_error() {
  local status=$?
  printf '\033[31m\nFAILED at line %s (exit %s).\033[0m\n' "${1}" "${status}" >&2
  printf 'Diagnose with:\n' >&2
  printf '  docker compose -f %s ps\n' "${COMPOSE_FILE}" >&2
  printf '  docker compose -f %s logs --tail 80 %s\n' "${COMPOSE_FILE}" "${GATEWAY_CONTAINER}" >&2
  exit "${status}"
}
trap 'on_error ${LINENO}' ERR

for arg in "$@"; do
  case "${arg}" in
    --skip-pull)        SKIP_PULL=1 ;;
    --no-sandbox-image) BUILD_SANDBOX_IMAGE=0 ;;
    --help|-h)
      sed -n '2,30p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) die "unknown argument: ${arg} (try --help)" ;;
  esac
done

compose() { docker compose -f "${COMPOSE_FILE}" "$@"; }

# ---------------------------------------------------------------------------
# 1. Tooling and daemon
# ---------------------------------------------------------------------------

log "Preflight: docker, compose v2, daemon, socket"

# Source: https://docs.openclaw.ai/install/docker ("Prerequisites: Docker Desktop
# (or Docker Engine) + Docker Compose v2")
command -v docker >/dev/null 2>&1 \
  || die "docker CLI not found. In a Codespace, add a Docker-in-Docker feature to .devcontainer/devcontainer.json and rebuild the container."
docker compose version >/dev/null 2>&1 \
  || die "docker compose v2 not available. Install the compose plugin (the docker-in-docker devcontainer feature ships it)."

COMPOSE_MAJOR="$(docker compose version --short 2>/dev/null | sed 's/^v//' | cut -d. -f1 || true)"
if [ -n "${COMPOSE_MAJOR}" ] && [ "${COMPOSE_MAJOR}" -lt 2 ] 2>/dev/null; then
  die "docker compose v1 found; v2 is required."
fi
info "compose: $(docker compose version --short 2>/dev/null || echo unknown)"

# Source: https://docs.openclaw.ai/install/docker/sandbox-and-troubleshooting
#         (a gateway container that cannot reach its daemon is the first thing to check)
docker info >/dev/null 2>&1 \
  || die "the Docker daemon is not reachable. Start it in the codespace (docker-in-docker feature) and retry."

DOCKER_SOCKET_PATH="/var/run/docker.sock"
[ -n "${DOCKER_HOST:-}" ] && DOCKER_SOCKET_PATH="${DOCKER_HOST#unix://}"
# Source: https://docs.openclaw.ai/install/docker/environment-variables
#         (OPENCLAW_DOCKER_SOCKET overrides the socket path)
[ -n "${OPENCLAW_DOCKER_SOCKET:-}" ] && DOCKER_SOCKET_PATH="${OPENCLAW_DOCKER_SOCKET}"
[ -S "${DOCKER_SOCKET_PATH}" ] \
  || die "no Docker socket at ${DOCKER_SOCKET_PATH}. The Gateway needs it to create sibling sandbox containers."
info "docker socket: ${DOCKER_SOCKET_PATH}"

# ---------------------------------------------------------------------------
# 2. RAM and disk
# ---------------------------------------------------------------------------

# Source: https://docs.openclaw.ai/install/docker/sandbox-and-troubleshooting
#         ("OOM-killed during image build (exit 137): needs at least 6 GB RAM")
MEM_TOTAL_KB="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
MEM_TOTAL_GB=$(( MEM_TOTAL_KB / 1024 / 1024 ))
if [ "${MEM_TOTAL_GB}" -lt 6 ]; then
  warn "only ${MEM_TOTAL_GB} GB RAM detected; the sandbox image build needs about 6 GB. Skipping the image build."
  BUILD_SANDBOX_IMAGE=0
else
  info "RAM: ${MEM_TOTAL_GB} GB"
fi

DISK_FREE_GB="$(df -Pk "${INSTINCT_ROOT}" 2>/dev/null | awk 'NR==2 {print int($4/1024/1024)}' || echo 0)"
if [ "${DISK_FREE_GB}" -lt 5 ]; then
  warn "only ${DISK_FREE_GB} GB free under ${INSTINCT_ROOT}; two images may not fit."
else
  info "disk free: ${DISK_FREE_GB} GB"
fi

# ---------------------------------------------------------------------------
# 3. Secrets: presence only, never the value
# ---------------------------------------------------------------------------

log "Preflight: secrets and provider keys (values are not printed)"

# Source: https://docs.openclaw.ai/install/docker/environment-variables
#         (OPENCLAW_GATEWAY_TOKEN; OPENCLAW_GATEWAY_PASSWORD is the password-auth alternative)
if [ -z "${OPENCLAW_GATEWAY_TOKEN:-}" ] && [ -z "${OPENCLAW_GATEWAY_PASSWORD:-}" ]; then
  die "no Gateway auth secret in the environment. Export OPENCLAW_GATEWAY_PASSWORD (or OPENCLAW_GATEWAY_TOKEN) as a Codespaces secret first; an unauthenticated Gateway on a forwarded port is not acceptable."
fi
[ -n "${OPENCLAW_GATEWAY_PASSWORD:-}" ] && info "auth: password auth (OPENCLAW_GATEWAY_PASSWORD is set)"
[ -n "${OPENCLAW_GATEWAY_TOKEN:-}" ]    && info "auth: token auth (OPENCLAW_GATEWAY_TOKEN is set)"

if [ -z "${GEMINI_API_KEY:-}" ] && [ -z "${NVIDIA_API_KEY:-}" ]; then
  warn "neither GEMINI_API_KEY nor NVIDIA_API_KEY is set; the Gateway will start but the agent has no model to call."
else
  [ -n "${GEMINI_API_KEY:-}" ] && info "provider: GEMINI_API_KEY is set"
  [ -n "${NVIDIA_API_KEY:-}" ] && info "provider: NVIDIA_API_KEY is set"
fi

if [ -f "${REPO_ROOT}/.env" ]; then
  # docker compose loads .env from the project directory automatically. We do not
  # rely on it, and secrets in files are against this project's rules.
  warn "a .env file exists in ${REPO_ROOT}; compose will read it. Prefer Codespaces secrets and delete it."
fi

# ---------------------------------------------------------------------------
# 4. State and workspace directories
# ---------------------------------------------------------------------------

log "Preparing bind sources under ${INSTINCT_ROOT}"

# Source: https://docs.openclaw.ai/gateway/sandboxing/docker-backend
#         (managed sources must be bind mounts; state and workspace live on the host)
# Source: https://docs.openclaw.ai/install/docker/compose-operations
#         (image runs as node uid 1000; host mounts must be owned by 1000:1000)
mkdir -p "${INSTINCT_ROOT}/.openclaw" "${INSTINCT_ROOT}/agent-workspace"
if [ "$(id -u)" = "0" ]; then
  chown -R 1000:1000 "${INSTINCT_ROOT}/.openclaw" "${INSTINCT_ROOT}/agent-workspace"
elif [ "$(id -u)" != "1000" ]; then
  if ! sudo -n chown -R 1000:1000 "${INSTINCT_ROOT}/.openclaw" "${INSTINCT_ROOT}/agent-workspace" 2>/dev/null; then
    warn "could not chown to 1000:1000 without a password. If the Gateway reports EACCES, run:"
    warn "  sudo chown -R 1000:1000 ${INSTINCT_ROOT}/.openclaw ${INSTINCT_ROOT}/agent-workspace"
  fi
fi
info "state:     ${INSTINCT_ROOT}/.openclaw -> /home/node/.openclaw"
info "workspace: ${INSTINCT_ROOT}/agent-workspace -> /home/node/.openclaw/workspace"

# ---------------------------------------------------------------------------
# 5. Pull the pinned image
# ---------------------------------------------------------------------------

if [ "${SKIP_PULL}" -eq 0 ]; then
  log "Pulling the pinned Gateway image"
  # Source: https://docs.openclaw.ai/install/docker (image registry and tags)
  compose pull openclaw-gateway
else
  log "Skipping pull (--skip-pull)"
fi

# ---------------------------------------------------------------------------
# 6. First-run onboarding, only when there is no config yet
# ---------------------------------------------------------------------------

log "Checking for an existing Gateway config"

CONFIG_PATH="${INSTINCT_ROOT}/.openclaw/openclaw.json"
if [ ! -f "${CONFIG_PATH}" ]; then
  warn "no config at ${CONFIG_PATH} (first run)."
  # Source: https://docs.openclaw.ai/install/docker ("Manual flow": onboarding runs
  # through openclaw-gateway with --no-deps --entrypoint node)
  if [ -t 0 ]; then
    info "starting interactive onboarding; answer its prompts, then this script continues"
    docker compose -f "${COMPOSE_FILE}" run --rm --no-deps --entrypoint node \
      "${GATEWAY_CONTAINER}" dist/index.js onboard --mode local --no-install-daemon
  else
    die "no config yet and no TTY for interactive onboarding. Run once in a terminal:
  docker compose -f ${COMPOSE_FILE} run --rm --no-deps --entrypoint node ${GATEWAY_CONTAINER} dist/index.js onboard --mode local --no-install-daemon"
  fi
else
  info "config found: ${CONFIG_PATH}"
fi

# ---------------------------------------------------------------------------
# 7. Start the Gateway
# ---------------------------------------------------------------------------

log "Starting the Gateway container"
# Source: https://docs.openclaw.ai/install/docker/compose-operations
#         (start: docker compose up -d openclaw-gateway)
compose up -d openclaw-gateway

# ---------------------------------------------------------------------------
# 8. Wait for health
# ---------------------------------------------------------------------------

log "Waiting for health (up to ${HEALTH_TIMEOUT_SECONDS}s)"

# Source: https://docs.openclaw.ai/llms-full.txt (the Gateway reserves /health and
#         /healthz on its main port and answers them with JSON)
# The healthcheck itself is defined in the compose file; this only reads its state.
deadline=$(( SECONDS + HEALTH_TIMEOUT_SECONDS ))
health="unknown"
while [ "${SECONDS}" -lt "${deadline}" ]; do
  if ! docker inspect "${GATEWAY_CONTAINER}" >/dev/null 2>&1; then
    die "container ${GATEWAY_CONTAINER} does not exist after 'compose up'. Check: docker compose -f ${COMPOSE_FILE} ps -a"
  fi
  state="$(docker inspect -f '{{.State.Status}}' "${GATEWAY_CONTAINER}" 2>/dev/null || echo unknown)"
  health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "${GATEWAY_CONTAINER}" 2>/dev/null || echo unknown)"
  case "${state}:${health}" in
    running:healthy) break ;;
    exited:*|dead:*)
      printf '\n--- last 40 log lines ---\n'
      docker logs --tail 40 "${GATEWAY_CONTAINER}" 2>&1 || true
      die "the Gateway container exited. Common causes: a bad auth secret, a config the release rejects, or an unwritable state directory (see the log above)."
      ;;
  esac
  sleep 3
done

if [ "${health}" != "healthy" ]; then
  printf '\n--- last 40 log lines ---\n'
  docker logs --tail 40 "${GATEWAY_CONTAINER}" 2>&1 || true
  die "the Gateway did not report healthy within ${HEALTH_TIMEOUT_SECONDS}s (last state: ${health})."
fi
info "healthy"

# ---------------------------------------------------------------------------
# 9. Sandbox image
# ---------------------------------------------------------------------------

if [ "${BUILD_SANDBOX_IMAGE}" -eq 1 ]; then
  log "Sandbox image ${SANDBOX_IMAGE}"
  if docker image inspect "${SANDBOX_IMAGE}" >/dev/null 2>&1; then
    info "already present"
  else
    # Source: https://docs.openclaw.ai/gateway/sandboxing/images-and-setup
    #         ("openclaw doctor --fix locates this builder in the installed package")
    # Run inside the Gateway container: it is the only service with the Docker
    # socket, and it ships the docker CLI the sandbox backend uses.
    # Source: https://docs.openclaw.ai/gateway/sandboxing/docker-backend
    info "missing; running the packaged builder through doctor --fix (this can take several minutes)"
    if ! compose exec -T "${GATEWAY_CONTAINER}" openclaw doctor --fix; then
      warn "doctor --fix did not complete; the sandbox image is still missing."
    fi
    if docker image inspect "${SANDBOX_IMAGE}" >/dev/null 2>&1; then
      info "built"
    else
      warn "could not build ${SANDBOX_IMAGE}. Sandbox tool calls will fail until it exists. Manual build:"
      warn "  docker compose -f ${COMPOSE_FILE} exec ${GATEWAY_CONTAINER} bash scripts/sandbox-setup.sh   # source checkout"
      warn "  openclaw doctor --fix                                                                        # npm install"
    fi
  fi
else
  log "Skipping the sandbox image step"
fi

# ---------------------------------------------------------------------------
# 10. Sandbox mode: report, never change
# ---------------------------------------------------------------------------

log "Sandbox mode"
# Source: https://docs.openclaw.ai/gateway/config-agents/sandbox
#         (agents.defaults.sandbox.mode: off | non-main | all)
SANDBOX_MODE="$(compose exec -T "${GATEWAY_CONTAINER}" openclaw config get agents.defaults.sandbox.mode 2>/dev/null | tr -d '\r' | tail -1 || true)"
SANDBOX_BACKEND="$(compose exec -T "${GATEWAY_CONTAINER}" openclaw config get agents.defaults.sandbox.backend 2>/dev/null | tr -d '\r' | tail -1 || true)"
info "mode:    ${SANDBOX_MODE:-<unset>}"
info "backend: ${SANDBOX_BACKEND:-<unset>}"
case "${SANDBOX_MODE}" in
  all|non-main) : ;;
  *)
    warn "sandbox is not enabled, so nothing runs in a container. This script does not change your config; enable it deliberately with:"
    warn "  docker compose -f ${COMPOSE_FILE} exec ${GATEWAY_CONTAINER} openclaw config set agents.defaults.sandbox.mode all"
    ;;
esac
if [ -n "${SANDBOX_BACKEND}" ] && [ "${SANDBOX_BACKEND}" != "docker" ]; then
  warn "backend is '${SANDBOX_BACKEND}', not 'docker'; this compose file only arranges the Docker backend."
fi

# ---------------------------------------------------------------------------
# 11. Verification block
# ---------------------------------------------------------------------------

log "docker compose ps"
# Source: https://docs.openclaw.ai/install/docker/compose-operations
compose ps

log "Last 40 log lines"
docker logs --tail 40 "${GATEWAY_CONTAINER}" 2>&1 || true

log "openclaw doctor"
# Source: https://docs.openclaw.ai/gateway/doctor (health check and migrations)
compose exec -T "${GATEWAY_CONTAINER}" openclaw doctor 2>&1 | tail -60 || warn "doctor exited non-zero; read its output above."

log "Done"
cat <<EOF
    Control UI:  http://127.0.0.1:${GATEWAY_PORT}/   (Codespaces: forward this port, then open the private URL)
    Auth:        the password or token you exported; it was never written to disk
    CLI:         docker compose -f ${COMPOSE_FILE} run --rm openclaw-cli <command>
    Logs:        docker compose -f ${COMPOSE_FILE} logs -f ${GATEWAY_CONTAINER}
    Sandboxes:   docker ps --filter ancestor=${SANDBOX_IMAGE}   (a sandbox appears when a tool runs)

    What this script did NOT do: it did not enable the sandbox mode for you, it did
    not verify that a sandbox container actually starts, and it changed no config.
    To prove the sandbox works, enable the mode (see above) and run one shell tool,
    then confirm a sandbox container appears in 'docker ps'.
EOF
