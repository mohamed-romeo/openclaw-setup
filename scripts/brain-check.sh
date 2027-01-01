#!/usr/bin/env bash
# brain-check.sh — validate the brain manifests and folders.
# Thin wrapper so the check has one entry point; the rules live in brain_check.py
# (see docs/BRAIN_ARCHITECTURE.md §3).
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "${SCRIPT_DIR}/brain_check.py" "$@"
