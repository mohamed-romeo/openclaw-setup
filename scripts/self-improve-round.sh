#!/usr/bin/env bash
# self-improve-round.sh — the deterministic half of the daily self-improvement round.
#
# The thinking half is an agent turn (the runtime's scheduled automation wakes the agent with a prompt).
# This script owns the parts that must not depend on the model behaving: budget, grant, gates, git
# plumbing, and the record. It never touches main, never force-pushes, never merges.
#
# Usage:
#   bash scripts/self-improve-round.sh start            # checks grant + budget, opens a round
#   bash scripts/self-improve-round.sh check [--task ID] # runs the gates, records the result
#   bash scripts/self-improve-round.sh finish [--execute] [--note "why"]  # branch + commit + push + PR body
#   bash scripts/self-improve-round.sh abort            # drops the local branch and the round file
#
# `finish` is a DRY RUN unless --execute is passed. --execute requires a git remote named origin.
# The grant it relies on is recorded in docs/APPROVAL_GRANTS.md; with no granted entry, start refuses.
#
# Sources (accessed 2026-12-12):
#   docs/BRAIN_ARCHITECTURE.md §4-§6, docs/SECURITY_AND_APPROVALS.md §2.1-§2.2, AGENTS.md rule 7.

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
STATE="${ROOT}/training/state.json"
GRANTS="${ROOT}/docs/APPROVAL_GRANTS.md"
SCRATCH="${ROOT}/.self-improve"
ROUND="${SCRATCH}/round.json"
# The push target. Default is the normal `origin`; SELF_IMPROVE_REMOTE exists so the plumbing can be
# exercised against a throwaway bare repository without touching a real one.
REMOTE="${SELF_IMPROVE_REMOTE:-origin}"

log() { printf '%s\n' "$*"; }
die() { printf 'self-improve-round: REFUSED: %s\n' "$*" >&2; exit 1; }

cmd="${1:-}"; shift || true
EXECUTE=0; NOTE=""; TASK=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --execute) EXECUTE=1; shift ;;
    --note) NOTE="${2:-}"; shift 2 ;;
    --task) TASK="${2:-}"; shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done

today() { date +%F; }
branch_name() { printf 'agent/self-improve-%s' "$(today)"; }

# --- the grant ---------------------------------------------------------------
# A grant is a row in the registry table of docs/APPROVAL_GRANTS.md that covers this branch pattern.
grant_ok() {
  python3 - "$GRANTS" <<'PY'
import re, sys
from pathlib import Path
path = Path(sys.argv[1])
if not path.is_file():
    print("no grant file"); raise SystemExit(1)
text = path.read_text(encoding="utf-8")
# registry rows look like: | G-1 | 2026-12-12 | owner | ...scope... | 2027-01-11 | granted |
rows = [l for l in text.splitlines() if l.strip().startswith("|") and "agent/" in l and "granted" in l.lower()]
if not rows:
    print("no granted row covering agent/*")
    raise SystemExit(1)
row = rows[0]
cells = [c.strip() for c in row.strip().strip("|").split("|")]
if len(cells) >= 6 and cells[-1].lower() == "granted":
    print(f"grant {cells[0]} covers: {cells[3]}")
    raise SystemExit(0)
print("grant row is not in state 'granted'")
raise SystemExit(1)
PY
}

# --- the budget --------------------------------------------------------------
rounds_state() { # prints "<used> <max>"
  python3 - "$STATE" "$(today)" <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); today = sys.argv[2]
r = d.setdefault("rounds", {"day": today, "rounds_today": 0, "max_rounds_per_day": 1})
if r.get("day") != today:
    r["day"] = today; r["rounds_today"] = 0
print(r.get("rounds_today", 0), r.get("max_rounds_per_day", 1))
PY
}

bump_rounds() {
  python3 - "$STATE" "$(today)" <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); today = sys.argv[2]
r = d.setdefault("rounds", {"day": today, "rounds_today": 0, "max_rounds_per_day": 1})
if r.get("day") != today:
    r["day"] = today; r["rounds_today"] = 0
r["rounds_today"] = r.get("rounds_today", 0) + 1
json.dump(d, open(sys.argv[1], "w"), indent=2, ensure_ascii=False); open(sys.argv[1], "a").write("\n")
PY
}

record_round() { # outcome note
  python3 - "$STATE" "$(today)" "$1" "$2" <<'PY'
import json, sys, datetime
d = json.load(open(sys.argv[1]))
d.setdefault("rounds_log", []).append({
    "date": sys.argv[2], "outcome": sys.argv[3], "note": sys.argv[4],
    "at": datetime.datetime.now().isoformat(timespec="seconds"),
})
json.dump(d, open(sys.argv[1], "w"), indent=2, ensure_ascii=False); open(sys.argv[1], "a").write("\n")
PY
}

require_round() { [ -f "$ROUND" ] || die "no open round; run 'start' first"; }

# --- commands ----------------------------------------------------------------
do_start() {
  cd "$ROOT"
  log "== self-improvement round $(today)"
  grant_ok || die "no standing grant for agent/self-improve-* in docs/APPROVAL_GRANTS.md — nothing may be committed"
  IFS=' ' read -r used max <<<"$(rounds_state)"
  [ "$used" -lt "$max" ] || die "daily round budget reached (${used}/${max}); one round a day is the rule"
  local br; br="$(branch_name)"
  if git rev-parse --verify --quiet "$br" >/dev/null; then die "branch $br already exists"; fi
  if git rev-parse --abbrev-ref HEAD | grep -qxE 'main|master'; then :; else
    log "note: you are on '$(git rev-parse --abbrev-ref HEAD)', not main — finish will still create $br from HEAD"
  fi
  mkdir -p "$SCRATCH"
  python3 - "$ROUND" "$br" <<'PY'
import json, sys, datetime
json.dump({"branch": sys.argv[2], "started": datetime.datetime.now().isoformat(timespec="seconds"),
           "gate": None, "task": None}, open(sys.argv[1], "w"), indent=2)
PY
  log "round open: $br"
  log "read first (this is the 'learn from outside' half):"
  log "  - research/inbox/$(today).md   (collector output, if the loop ran)"
  log "  - knowledge/watchlist.json     (watched repos; research/state.json holds their last seen sha)"
  log "  - docs/SKILLS_SOURCES.md §10   (what we already judged about third-party skills)"
  log "then make ONE improvement, and run: $0 check"
}

do_check() {
  cd "$ROOT"; require_round
  log "== gates"
  local ok=1
  if bash scripts/brain-check.sh; then log "gate brain-check: PASS"; else log "gate brain-check: FAIL"; ok=0; fi
  if python3 self-code/training-summary.py --selftest >/tmp/round-selftest.log 2>&1; then
    log "gate self-code selftest: PASS"
  else
    log "gate self-code selftest: FAIL (see /tmp/round-selftest.log)"; ok=0
  fi
  if [ -n "$TASK" ]; then
    if bash scripts/brain-trial.sh --candidate "training/artifacts/$(ls -t training/artifacts 2>/dev/null | head -1)" --task "$TASK" >/tmp/round-trial.log 2>&1; then
      log "gate trial $TASK: PASS"
    else
      log "gate trial $TASK: FAIL (see /tmp/round-trial.log)"; ok=0
    fi
  fi
  local changed; changed="$(git status --porcelain | wc -l | tr -d ' ')"
  log "changed paths: $changed"
  python3 - "$ROUND" "$ok" "$TASK" "$changed" <<'PY'
import json, sys
p=sys.argv[1]; d=json.load(open(p))
d["gate"]={"passed": sys.argv[2]=="1", "task": sys.argv[3] or None, "changed_paths": int(sys.argv[4])}
json.dump(d, open(p,"w"), indent=2)
PY
  [ "$ok" -eq 1 ] || die "a gate failed; fix it or abort the round (nothing was committed)"
  if [ "$changed" -eq 0 ]; then
    log "NO CHANGE: nothing to improve today. Recording that instead of inventing a change."
    record_round "no-change" "gates passed, no files changed"
    rm -rf "$SCRATCH"
    exit 0
  fi
  log "gates passed with $changed changed path(s); run: $0 finish"
}

do_finish() {
  cd "$ROOT"; require_round
  local br; br="$(python3 -c "import json;print(json.load(open('$ROUND'))['branch'])")"
  local passed; passed="$(python3 -c "import json;print((json.load(open('$ROUND')).get('gate') or {}).get('passed'))")"
  [ "$passed" = "True" ] || die "gates have not passed for this round; run 'check' first"
  case "$br" in agent/self-improve-*) : ;; *) die "refusing: branch '$br' is not agent/self-improve-*" ;; esac
  # Starting from main is the normal case: the commit happens on $br, never on main. What must be refused
  # is a commit that lands on main, so the branch is verified right after it is created (below).
  local changed; changed="$(git status --porcelain)"
  [ -n "$changed" ] || { log "nothing to commit"; record_round "no-change" "finish called with a clean tree"; rm -rf "$SCRATCH"; exit 0; }

  local title body
  title="self-improve: round $(today)"
  body="$(printf 'Automated self-improvement round.\n\nGate results: brain-check PASS, self-code selftest PASS%s.\nChanged:\n%s\n\n%s\n\nNo merge, no push to main: this branch only.\n' \
    "${TASK:+ , trial $TASK PASS}" "$(printf '%s\n' "$changed" | sed 's/^/  /')" "${NOTE:-No note supplied.}")"

  if [ "$EXECUTE" -eq 0 ]; then
    log "DRY RUN — would run:"
    log "  git checkout -b $br"
    log "  git add -A && git commit -m \"$title\""
    log "  git push -u $REMOTE $br"
    log "  gh pr create --base main --head $br --title \"$title\" --body-file .self-improve/pr-body.md"
    log "re-run with --execute to do it."
    return 0
  fi

  git remote get-url "$REMOTE" >/dev/null 2>&1 || [ -d "$REMOTE" ] || die "no git remote '$REMOTE'; cannot push"
  mkdir -p "$SCRATCH"; printf '%s\n' "$body" >"$SCRATCH/pr-body.md"
  git checkout -b "$br"
  [ "$(git rev-parse --abbrev-ref HEAD)" = "$br" ] || die "could not switch to $br; refusing to commit"
  git add -A
  git commit -m "$title" >/dev/null
  git push -u "$REMOTE" "$br"
  log "pushed: $br"
  if command -v gh >/dev/null 2>&1 && git remote get-url "$REMOTE" 2>/dev/null | grep -q github.com; then
    gh pr create --base main --head "$br" --title "$title" --body-file "$SCRATCH/pr-body.md" && log "PR opened"
  else
    log "no gh or no GitHub remote: PR body written to .self-improve/pr-body.md"
  fi
  bump_rounds
  record_round "committed" "$br"
  rm -rf "$SCRATCH"
}

do_abort() {
  cd "$ROOT"
  local br=""; [ -f "$ROUND" ] && br="$(python3 -c "import json;print(json.load(open('$ROUND'))['branch'])")"
  if [ -n "$br" ] && git rev-parse --verify --quiet "$br" >/dev/null; then
    git checkout - >/dev/null 2>&1 || true
    git branch -D "$br" || true
    log "deleted local branch $br (never pushed)"
  fi
  rm -rf "$SCRATCH"
  log "round aborted; nothing was committed or pushed"
}

case "$cmd" in
  start)  do_start ;;
  check)  do_check ;;
  finish) do_finish ;;
  abort)  do_abort ;;
  *) sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
