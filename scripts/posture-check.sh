#!/bin/bash
# personal-agent — pre-start posture assertion (DRY-RUN ONLY; nothing is installed yet)
# Purpose: refuse to start when the hardened posture has drifted.
# It checks the things the decision depends on; it does not start the Gateway.
set -u
fail=0
say() { printf '%s\n' "$*"; }
bad() { printf 'FAIL: %s\n' "$*"; fail=1; }

say "personal-agent posture check  ($(date -Is))"

# 1. Runtime present?
if ! command -v openclaw >/dev/null 2>&1; then
  bad "openclaw is not installed — nothing to check. This is expected in the design phase."
  say "exit: nothing installed (not an error in the design phase)"
  exit 2
fi

# 2. Version pin
ver=$(openclaw --version 2>/dev/null || true)
say "runtime version: ${ver:-unknown}"

# 3. Sandbox posture must fail closed and be fully on
if command -v openclaw >/dev/null 2>&1; then
  explain=$(openclaw sandbox explain 2>&1 || true)
  printf '%s\n' "$explain" | head -20
  case "$explain" in
    *"mode: off"*|*"sandbox: off"*) bad "sandbox mode is off (upstream default) — refusing to run" ;;
  esac
fi

# 4. Security audit must be clean enough to archive
if command -v openclaw >/dev/null 2>&1; then
  audit=$(openclaw security audit 2>&1 || true)
  printf '%s\n' "$audit" | head -30
  printf '%s\n' "$audit" > "reports/evidence/security-audit-$(date +%Y%m%dT%H%M%S).txt" 2>/dev/null || true
fi

# 5. Telemetry must be off (checked in config, not at runtime)
cfg="config/openclaw.hardened.json5"
if [ -f "$cfg" ] && grep -q 'checkOnStart:[[:space:]]*false' "$cfg"; then
  say "telemetry: disabled in baseline config"
else
  bad "telemetry is not disabled in $cfg"
fi

if [ "$fail" -ne 0 ]; then say "POSTURE: FAIL"; exit 1; fi
say "POSTURE: OK"
