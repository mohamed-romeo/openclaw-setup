#!/usr/bin/env bash
# secret-scan — blocks obvious secrets before they reach a commit.
#
# Usage:
#   scripts/secret-scan.sh            # scan the working tree (tracked + untracked, excluding .git)
#   scripts/secret-scan.sh --staged   # scan what is staged for commit
#
# Exit 1 on a finding. This is a seatbelt, not a guarantee: it catches common
# shapes, not every secret. The real rule is in docs/KNOWLEDGE_IN_GIT.md §4.

set -uo pipefail

mode="${1:-tree}"
shift || true
explicit_files=("$@")
fail=0

report() { printf 'SECRET-SCAN: %s\n' "$*"; fail=1; }

# 1) Filenames that must never be committed
deny_names='(^|/)\.env$|(^|/)\.env\.(local|production|development)$|\.pem$|\.key$|(^|/)id_(rsa|ed25519|ecdsa)$|(^|/)credentials(\.json)?$|(^|/)\.npmrc$|(^|/)auth\.json$'

if [ "$mode" = "--files" ]; then
  files="$(printf '%s\n' "${explicit_files[@]}")"
elif [ "$mode" = "--staged" ]; then
  if ! git rev-parse --git-dir >/dev/null 2>&1; then
    printf 'secret-scan: --staged requires a git repository\n'; exit 2
  fi
  files="$(git diff --cached --name-only --diff-filter=ACM)"
else
  if git rev-parse --git-dir >/dev/null 2>&1; then
    files="$(git ls-files; git ls-files --others --exclude-standard)"
  else
    # no git repo: scan the tree so a design-phase run still means something
    files="$(find . -path ./.git -prune -o -type f -print | sed 's|^\./||')"
  fi
fi

while IFS= read -r f; do
  [ -z "$f" ] && continue
  if printf '%s' "$f" | grep -Eq "$deny_names"; then
    report "forbidden filename staged/tracked: $f"
  fi
done <<< "$files"

# 2) Content patterns
scan_text() {  # $1 = label, $2 = text
  local label="$1" text="$2"
  printf '%s' "$text" | grep -Eq 'AIza[0-9A-Za-z_-]{35}'                 && report "$label: Google API key shape"
  printf '%s' "$text" | grep -Eq 'sk-[A-Za-z0-9]{20,}'                   && report "$label: OpenAI-style key shape"
  printf '%s' "$text" | grep -Eq 'sk-or-v1-[A-Za-z0-9]{20,}'             && report "$label: OpenRouter key shape"
  printf '%s' "$text" | grep -Eq 'gsk_[A-Za-z0-9]{20,}'                  && report "$label: Groq key shape"
  printf '%s' "$text" | grep -Eq 'gh[pousr]_[A-Za-z0-9]{20,}'            && report "$label: GitHub token shape"
  printf '%s' "$text" | grep -Eq 'github_pat_[A-Za-z0-9_]{20,}'          && report "$label: GitHub fine-grained token shape"
  printf '%s' "$text" | grep -Eq '[0-9]{8,10}:[A-Za-z0-9_-]{30,}'        && report "$label: Telegram bot token shape"
  printf '%s' "$text" | grep -Eq -- '-----BEGIN [A-Z ]*PRIVATE KEY-----' && report "$label: private key block"
  printf '%s' "$text" | grep -Eqi 'api[_-]?key["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][A-Za-z0-9_\-]{16,}' && report "$label: hardcoded api_key assignment"
}

if [ "$mode" = "--staged" ]; then
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    [ -f "$f" ] || continue
    scan_text "$f" "$(git show ":$f" 2>/dev/null | head -c 200000)"
  done <<< "$(git diff --cached --name-only --diff-filter=ACM)"
else
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    [ -f "$f" ] || continue
    case "$f" in *.png|*.jpg|*.jpeg|*.gif|*.pdf|*.zip|*.gz|*.webp) continue ;; esac
    scan_text "$f" "$(head -c 200000 "$f")"
  done <<< "$files"
fi

if [ "$fail" -ne 0 ]; then
  printf '\nBlocked. Remove the value, rotate it if it was real, and see docs/KNOWLEDGE_IN_GIT.md §4.\n'
  exit 1
fi
printf 'secret-scan: clean (%s)\n' "$mode"
