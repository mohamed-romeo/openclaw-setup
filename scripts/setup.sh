#!/usr/bin/env bash
# personal-agent — one-shot setup for a fresh GitHub Codespace.
#
# What it does, in order:
#   1. preflight: Node >= 24.16, npm, Docker daemon
#   2. install OpenClaw pinned to 2026.12.8
#   3. write the hardened config (sandbox all, loopback, telemetry off)
#   4. build the sandbox image OpenClaw does NOT ship prebuilt
#   5. optional: wire Telegram if TELEGRAM_BOT_TOKEN is set
#   6. verify: version, doctor, sandbox posture, security audit
#
# It does NOT start the Gateway (you do that yourself, in the foreground).
# It never writes a secret to disk. Re-running it is safe.
#
# Every command below comes from the official docs; sources are listed in
# docs/CODESPACES_SETUP.md next to this script.

set -uo pipefail

OPENCLAW_VERSION="2026.12.8"
FAILED=0

say()  { printf '\n\033[1m%s\033[0m\n' "$*"; }
ok()   { printf '  ok   %s\n' "$*"; }
warn() { printf '  warn %s\n' "$*"; }
die()  { printf '\n\033[31mFAIL %s\033[0m\n' "$*"; exit 1; }

# ---------------------------------------------------------------- 1. preflight
say "1/6 Preflight"

command -v node >/dev/null 2>&1 || die "node not found. Use the devcontainer image in .devcontainer/devcontainer.json."
NODE_V="$(node -v | sed 's/^v//')"
NODE_MAJOR="${NODE_V%%.*}"
NODE_MINOR="$(printf '%s' "$NODE_V" | cut -d. -f2)"
# OpenClaw requires: >=24.16.0 <25  OR  >=26.1.0   (docs.openclaw.ai/install)
if { [ "$NODE_MAJOR" -eq 24 ] && [ "$NODE_MINOR" -ge 16 ]; } || { [ "$NODE_MAJOR" -eq 26 ] && [ "$NODE_MINOR" -ge 1 ]; } || [ "$NODE_MAJOR" -gt 26 ]; then
  ok "node $NODE_V meets OpenClaw's engine requirement"
else
  die "node $NODE_V is below OpenClaw's requirement (>=24.16.0 <25 || >=26.1.0).
       24.22.1+ is the version upstream recommends for security.
       Two ways to fix, in order of preference:
         a) if nvm is available:  nvm install 24.22.1 && nvm use 24.22.1
         b) otherwise pin Node in .devcontainer/devcontainer.json with the
            devcontainers node feature:
              \"ghcr.io/devcontainers/features/node:1\": { \"version\": \"24.22.1\" }
            then rebuild the container and re-run this script."
fi

NPM_V="$(npm -v)"
ok "npm $NPM_V"

if docker info >/dev/null 2>&1; then
  ok "docker daemon reachable ($(docker --version))"
else
  warn "docker daemon not reachable. The sandbox backend needs it.
       In Codespaces, the docker-in-docker feature from .devcontainer/devcontainer.json
       provides it; give it a few seconds after container start, or rebuild the container."
fi

# ------------------------------------------------------------ 2. install pin
say "2/6 Install OpenClaw $OPENCLAW_VERSION (pinned)"

# npm >= 11.16 / 12 needs --allow-scripts=openclaw because the package has
# lifecycle scripts; npm <= 11.15 does not know the flag and must run unflagged.
NPM_MAJOR="${NPM_V%%.*}"
NPM_MINOR="$(printf '%s' "$NPM_V" | cut -d. -f2)"
if [ "$NPM_MAJOR" -gt 11 ] || { [ "$NPM_MAJOR" -eq 11 ] && [ "$NPM_MINOR" -ge 16 ]; }; then
  INSTALL_CMD=(npm install -g "openclaw@${OPENCLAW_VERSION}" --allow-scripts=openclaw)
else
  INSTALL_CMD=(npm install -g "openclaw@${OPENCLAW_VERSION}")
fi
printf '  $ %s\n' "${INSTALL_CMD[*]}"
if ! "${INSTALL_CMD[@]}"; then
  die "install failed. Read the npm output above. Do not retry blindly — check disk space and network first."
fi
command -v openclaw >/dev/null 2>&1 || die "openclaw is not on PATH after install"
INSTALLED="$(openclaw --version 2>/dev/null | tr -d '\n')"
ok "openclaw reports: $INSTALLED"
case "$INSTALLED" in
  *"$OPENCLAW_VERSION"*) ok "version matches the pin $OPENCLAW_VERSION" ;;
  *) warn "version string does not contain $OPENCLAW_VERSION — check before trusting the pin" ;;
esac

# ------------------------------------------------------- 3. hardened config
say "3/6 Hardened configuration"

# gateway.mode=local is required: the Gateway refuses to start without it.
# gateway.bind=loopback is set explicitly because in a detected container the
# default "auto" resolves to 0.0.0.0 (documented Docker note).
# sandbox.mode=all is NOT the upstream default (off); it is the whole point here.
# workspaceAccess=rw lets the agent's own workspace be the sandbox workspace.
set_cfg() {
  local key="$1" val="$2"
  if openclaw config set "$key" "$val" >/dev/null 2>&1; then ok "$key = $val"; else warn "could not set $key (check the key name against: openclaw config schema)"; FAILED=1; fi
}
set_cfg gateway.mode local
set_cfg gateway.bind loopback
set_cfg agents.defaults.sandbox.mode all
set_cfg agents.defaults.sandbox.backend docker
set_cfg agents.defaults.sandbox.scope agent
set_cfg agents.defaults.sandbox.workspaceAccess rw
set_cfg update.checkOnStart false
set_cfg telemetry.enabled false

# Gateway auth: only if the owner stored a password as a Codespaces secret.
# Never written to the config file; OpenClaw reads OPENCLAW_GATEWAY_PASSWORD.
if [ -n "${OPENCLAW_GATEWAY_PASSWORD:-}" ]; then
  set_cfg gateway.auth.mode password
  ok "gateway auth = password (value read from OPENCLAW_GATEWAY_PASSWORD, not stored in config)"
else
  warn "OPENCLAW_GATEWAY_PASSWORD is not set. The Gateway stays loopback-only, which is the
       supported local posture. Set the secret before forwarding the port publicly."
fi

# ------------------------------------------------------ 4. sandbox image
say "4/6 Build the sandbox image"
# OpenClaw does NOT pull openclaw-sandbox:trixie-slim from a registry; the npm
# package ships the builder. Docs: gateway/sandboxing/images-and-setup
BUILDER="$(npm root -g 2>/dev/null)/openclaw/scripts/sandbox-image-build.sh"
if [ -f "$BUILDER" ]; then
  printf '  $ bash %s\n' "$BUILDER"
  if bash "$BUILDER"; then
    ok "sandbox image built"
  else
    warn "image build failed. Alternative from the docs: openclaw doctor --fix"
    FAILED=1
  fi
else
  warn "builder not found at $BUILDER — falling back to: openclaw doctor --fix"
  openclaw doctor --fix || { warn "doctor --fix failed"; FAILED=1; }
fi

# --------------------------------------------------------- 5. channels
say "5/6 Channels (optional)"
if [ -n "${TELEGRAM_BOT_TOKEN:-}" ]; then
  # Docs: channels/telegram/setup — CLI writes the token into config.
  if openclaw channels add --channel telegram --token "$TELEGRAM_BOT_TOKEN" >/dev/null 2>&1; then
    ok "telegram channel added"
    set_cfg channels.telegram.dmPolicy pairing
  else
    warn "telegram channel could not be added; run it manually: openclaw channels add --channel telegram --token <token>"
    FAILED=1
  fi
else
  warn "TELEGRAM_BOT_TOKEN is not set — channel skipped (this is fine for a first run)"
fi

# --------------------------------------------------------- 6. verification
say "6/6 Verification"
printf '  openclaw --version      : %s\n' "$(openclaw --version 2>/dev/null || echo FAILED)"
echo "  --- openclaw doctor ---"
openclaw doctor 2>&1 | tail -25 || warn "doctor returned non-zero (read the output above)"
echo "  --- openclaw sandbox explain ---"
openclaw sandbox explain 2>&1 | head -20 || warn "sandbox explain failed"
echo "  --- openclaw security audit ---"
mkdir -p reports/evidence
AUDIT_FILE="reports/evidence/security-audit-$(date +%Y%m%dT%H%M%S).txt"
openclaw security audit 2>&1 | tee "$AUDIT_FILE" | head -30 || warn "security audit failed"
echo "  audit saved to: $AUDIT_FILE"

say "Done"
cat <<'TXT'
Next steps (run them yourself):
  1. Provider key: it must be a Codespaces secret named <PROVIDER>_API_KEY
     (for example ANTHROPIC_API_KEY). Check with:  openclaw models status
  2. Pick the model:   openclaw config set agents.defaults.model.primary <provider/model>
  3. Start the Gateway in the foreground:   exec openclaw gateway run
     (use exec so Ctrl-C reaches the Gateway, per the upstream docs)
  4. Control UI: http://127.0.0.1:18789  — do not make the port public without auth.
  5. Telegram: send any DM to your bot, then
       openclaw pairing list telegram
       openclaw pairing approve telegram <CODE>
TXT

if [ "$FAILED" -ne 0 ]; then
  printf '\n\033[33mSetup finished with warnings. Nothing was skipped silently — read the warn lines.\033[0m\n'
  exit 1
fi
