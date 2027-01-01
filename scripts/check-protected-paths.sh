#!/usr/bin/env bash
# check-protected-paths — does this change touch something the agent may not
# change on its own?
#
# Usage:  scripts/check-protected-paths.sh <base-ref>      e.g. origin/main
#         scripts/check-protected-paths.sh --files a b c   (explicit list)
#
# Exit codes: 0 = only unprotected files, 10 = protected files touched, 2 = usage/error.
#
# The workflow calls this script from the BASE branch copy, not from the PR,
# so a PR cannot rewrite the guard that judges it.

set -uo pipefail

PROTECTED=(
  ".github/"
  ".devcontainer/"
  "config/"
  "scripts/check-protected-paths.sh"
  "scripts/secret-scan.sh"
  "scripts/posture-check.sh"
  "docs/SECURITY_AND_APPROVALS.md"
  "docs/SELF_IMPROVEMENT.md"
  "docs/THREAT_MODEL.md"
  "docs/LEARNING_LOOP.md"
  "docs/KNOWLEDGE_IN_GIT.md"
  "agent-workspace/skills/"
)

list=""
case "${1:-}" in
  --files) shift; list="$(printf '%s\n' "$@")" ;;
  "") echo "usage: $0 <base-ref> | --files <paths...>"; exit 2 ;;
  *) base="$1"
     git rev-parse --verify "$base" >/dev/null 2>&1 || { echo "unknown ref: $base"; exit 2; }
     list="$(git diff --name-only "$base"...HEAD)" ;;
esac

hits=0
while IFS= read -r f; do
  [ -z "$f" ] && continue
  for p in "${PROTECTED[@]}"; do
    case "$f" in
      "$p"*) printf 'PROTECTED: %s (matches %s)\n' "$f" "$p"; hits=$((hits+1)); break ;;
    esac
  done
done <<< "$list"

if [ "$hits" -gt 0 ]; then
  printf '\n%d protected file(s) touched. This change needs the owner'"'"'s explicit approval before merge.\n' "$hits"
  exit 10
fi
printf 'no protected paths touched\n'
exit 0
