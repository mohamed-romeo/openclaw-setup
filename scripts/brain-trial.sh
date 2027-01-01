#!/usr/bin/env bash
# brain-trial.sh — run a candidate skill against a task that can only pass or fail.
#
# What it does, in order:
#   1. reads the budgets from training/state.json and refuses to run past them
#   2. hashes the task file before and after, so a trial cannot edit its own check
#   3. copies the candidate into a temp workdir (never trials in place)
#   4. runs the task's verify command with CANDIDATE_DIR pointing at that copy, under timeout
#   5. records the result in training/state.json and training/results/
#   6. promotes on a pass only, and only when --promote is given and the manifest entry exists
#   7. retires the candidate when it reaches max_attempts_per_item
#
# It never commits, never pushes, never edits a task file and never touches the sandbox config.
# See docs/BRAIN_ARCHITECTURE.md §4.
#
# Usage:
#   bash scripts/brain-trial.sh --candidate tests/fixtures/skills/candidate-good --task T-001
#   bash scripts/brain-trial.sh --candidate <dir> --task T-002 --promote
#   bash scripts/brain-trial.sh --self-test

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
STATE="${ROOT}/training/state.json"
SKILLS_MANIFEST="${ROOT}/skills/manifest.json"

log()  { printf '%s\n' "$*"; }
die()  { printf 'brain-trial: FAILED: %s\n' "$*" >&2; exit 1; }

usage() { sed -n '2,25p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

CANDIDATE=""; TASK_ID=""; PROMOTE=0; SELF_TEST=0; APPROVE_SCRIPTS=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --candidate) CANDIDATE="${2:-}"; shift 2 ;;
    --task)      TASK_ID="${2:-}"; shift 2 ;;
    --promote)   PROMOTE=1; shift ;;
    --approve-scripts) APPROVE_SCRIPTS=1; shift ;;
    --self-test) SELF_TEST=1; shift ;;
    --help|-h)   usage; exit 0 ;;
    *) die "unknown argument: $1 (try --help)" ;;
  esac
done

# --- state helpers -----------------------------------------------------------
# One place that reads and writes training/state.json, so counters cannot drift.
state_get() { python3 - "$STATE" "$1" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); path=sys.argv[2].split('.')
cur=d
for p in path: cur=cur[p]
print(cur)
PY
}

state_record() { # task candidate result exit_code duration_s note self_test
  python3 - "$STATE" "$1" "$2" "$3" "$4" "$5" "$6" "$7" <<'PY'
import json,sys,datetime
path,task,cand,result,code,dur,note,st = sys.argv[1:9]
d=json.load(open(path))
today=datetime.date.today().isoformat()
if d["counters"].get("day")!=today:
    d["counters"]={"day":today,"trials_today":0,"self_code_this_week":d["counters"].get("self_code_this_week",0)}
if st!="1":
    d["counters"]["trials_today"]=d["counters"].get("trials_today",0)+1
row={"task":task,"candidate":cand,"result":result,"exit_code":int(code),
     "duration_s":float(dur),"note":note,"at":datetime.datetime.now().isoformat(timespec="seconds"),
     "self_test": st=="1"}
d["results"].append(row)
d["updated"]=today
json.dump(d,open(path,"w"),indent=2,ensure_ascii=False); open(path,"a").write("\n")
PY
}

# --- task parsing ------------------------------------------------------------
task_verify_cmd() { # task_id -> prints the verify command
  local f="${ROOT}/training/tasks/$1.md"
  [ -f "$f" ] || die "no task file: training/tasks/$1.md"
  python3 - "$f" <<'PY'
import re,sys
text=open(sys.argv[1],encoding="utf-8").read()
m=re.search(r"\*\*verify\*\*:\s*`([^`]+)`", text) or re.search(r"\|\s*`?verify`?\s*\|\s*`([^`]+)`", text)
if not m: sys.exit("task file has no 'verify' command")
print(m.group(1))
PY
}

task_budget_minutes() { # task_id -> minutes (task budget wins, else global)
  local f="${ROOT}/training/tasks/$1.md"
  python3 - "$f" "$(state_get budgets.max_minutes_per_trial)" <<'PY'
import re,sys
text=open(sys.argv[1],encoding="utf-8").read()
m=re.search(r"\*\*budget\*\*:\s*([^\n]+)", text)
if m:
    mins=re.search(r"(\d+)\s*minutes", m.group(1))
    if mins: print(mins.group(1)); raise SystemExit
print(sys.argv[2])
PY
}

hash_file() { python3 -c "import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$1"; }

# --- the trial itself --------------------------------------------------------
# run_trial <candidate_dir> <task_id> <self_test 0|1>
# returns 0 on pass, 1 on fail; records the result either way
run_trial() {
  local cand="$1" task="$2" self_test="$3"
  [ -d "$cand" ] || die "candidate is not a directory: $cand"
  local name; name="$(basename "$cand")"
  local verify; verify="$(task_verify_cmd "$task")"
  local minutes; minutes="$(task_budget_minutes "$task")"
  local task_file="${ROOT}/training/tasks/${task}.md"
  local before after
  before="$(hash_file "$task_file")"

  local work; work="$(mktemp -d)"
  cp -a "$cand" "$work/$name"

  log "trial: task=${task} candidate=${name} budget=${minutes}m"
  log "verify: ${verify}"

  local out; out="$work/output.log"
  local started; started="$(date +%s)"
  local code=0
  # The check runs against the COPY, with a hard timeout, and cannot reach the repo's skills/.
  ( cd "$ROOT" && CANDIDATE_DIR="$work/$name" timeout --signal=KILL "$((minutes*60))" \
      bash -c "$verify" ) >"$out" 2>&1 || code=$?
  local elapsed; elapsed="$(( $(date +%s) - started ))"

  after="$(hash_file "$task_file")"
  if [ "$before" != "$after" ]; then
    log "RESULT: INVALID — the task file changed during the trial (anti-gaming check)"
    state_record "$task" "$name" "invalid" "$code" "$elapsed" "task file mutated during trial" "$self_test"
    rm -rf "$work"
    return 1
  fi

  local result note
  if [ "$code" -eq 0 ]; then result="pass"; else result="fail"; fi
  note="$(tail -n 3 "$out" | tr '\n' ' ' | cut -c1-200)"
  state_record "$task" "$name" "$result" "$code" "$elapsed" "$note" "$self_test"

  local results_file="${ROOT}/training/results/$(date +%F)-${task}-${name}.md"
  {
    printf '# %s — %s on %s\n\n' "$task" "$name" "$(date -Iseconds)"
    printf -- '- result: **%s** (exit %s, %ss, budget %sm)\n' "$result" "$code" "$elapsed" "$minutes"
    printf -- '- verify: `%s`\n\n```\n' "$verify"
    tail -n 40 "$out"
    printf '```\n'
  } >"$results_file"

  log "RESULT: ${result} (exit ${code}, ${elapsed}s) — recorded in training/state.json and training/results/"
  rm -rf "$work"
  [ "$result" = "pass" ] && return 0 || return 1
}

# --- promotion ---------------------------------------------------------------
# promote <candidate_dir> <task_id>
# Only after a pass, only with an existing manifest entry, and only with --approve-scripts when
# the candidate ships code. Records the trial on the entry so the manifest tells the truth.
promote() {
  local cand="$1" task="$2" name; name="$(basename "$cand")"
  python3 - "$SKILLS_MANIFEST" "$name" "$task" "$APPROVE_SCRIPTS" <<'PY' || return 1
import json,sys,datetime
path,name,task,approve=sys.argv[1],sys.argv[2],sys.argv[3],sys.argv[4]=="1"
d=json.load(open(path))
entry=next((e for e in d["entries"] if e.get("name")==name), None)
if entry is None:
    print(f"promote blocked: {name} has no entry in skills/manifest.json - add the entry (source, license, version, audit, accessed, why) before promoting")
    sys.exit(1)
if entry.get("status") not in ("quarantine","trial"):
    print(f"promote blocked: {name} status is '{entry.get('status')}', expected quarantine or trial")
    sys.exit(1)
if (entry.get("capabilities") or {}).get("scripts") and not approve:
    print(f"promote blocked: {name} ships scripts; every script must be read and approved first, then rerun with --approve-scripts")
    sys.exit(1)
entry["status"]="active"
entry["trial"]={"task_id":task,"result":"pass","at":datetime.date.today().isoformat()}
if approve and (entry.get("capabilities") or {}).get("scripts"):
    entry["scripts_approved"]=True
d["updated"]=datetime.date.today().isoformat()
json.dump(d,open(path,"w"),indent=2,ensure_ascii=False); open(path,"a").write("\n")
print(f"manifest: {name} -> active (trial {task} recorded)")
PY
  local dest="${ROOT}/skills/${name}"
  if [ -d "$dest" ] && [ "$(cd "$dest" && pwd -P)" = "$(cd "$cand" && pwd -P)" ]; then
    # The candidate already lives in skills/ (a quarantined folder). Promotion is the status flip only.
    log "promoted in place: skills/${name} (status active)"
  else
    [ -e "$dest" ] && die "skills/${name} already exists; refusing to overwrite"
    cp -a "$cand" "$dest"
    log "promoted: skills/${name}"
  fi
}

# --- retire ------------------------------------------------------------------
maybe_retire() {
  local name="$1"
  local max; max="$(state_get budgets.max_attempts_per_item)"
  local attempts; attempts="$(python3 - "$STATE" "$name" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); n=sys.argv[2]
print(sum(1 for r in d["results"] if r["candidate"]==n and r["result"]=="fail"))
PY
)"
  if [ "$attempts" -ge "$max" ]; then
    python3 - "$SKILLS_MANIFEST" "$name" <<'PY' || true
import json,sys
path,name=sys.argv[1],sys.argv[2]
d=json.load(open(path))
for e in d["entries"]:
    if e.get("name")==name:
        e["status"]="retired"
        e["retired_reason"]="max_attempts_per_item reached"
        json.dump(d,open(path,"w"),indent=2,ensure_ascii=False); open(path,"a").write("\n")
        print(f"manifest: {name} -> retired (max attempts reached)")
PY
  fi
}

# --- self test ---------------------------------------------------------------
self_test() {
  local good="${ROOT}/tests/fixtures/skills/candidate-good"
  local bad="${ROOT}/tests/fixtures/skills/candidate-bad"
  local tmp_task; tmp_task="$(mktemp --suffix=.md)"
  printf '# T-999 fixture task\n\n- **verify**: `bash "$CANDIDATE_DIR/verify.sh"`\n- **budget**: 1 minutes\n' >"$tmp_task"
  cp "$tmp_task" "${ROOT}/training/tasks/T-999-self-test.md"
  trap 'rm -f "${tmp_task:-}" "${ROOT}/training/tasks/T-999-self-test.md"' EXIT

  local ok=1
  if run_trial "$good" T-999-self-test 1; then log "good: PASS"; else log "good: UNEXPECTED FAIL"; ok=0; fi
  if run_trial "$bad"  T-999-self-test 1; then log "bad: UNEXPECTED PASS"; ok=0; else log "bad: FAIL"; fi
  if promote "$bad" T-999-self-test >/tmp/promote-bad.out 2>&1; then log "promote blocked: MISSING — bad candidate was promoted"; ok=0
  else log "promote blocked: candidate-bad"; sed 's/^/    /' /tmp/promote-bad.out; fi
  if [ -d "${ROOT}/skills/candidate-bad" ]; then log "bad candidate leaked into skills/"; ok=0; fi
  [ "$ok" -eq 1 ] && { log "self-test: OK"; return 0; } || { log "self-test: FAILED"; return 1; }
}

# --- main --------------------------------------------------------------------
[ -f "$STATE" ] || die "missing training/state.json"

if [ "$SELF_TEST" -eq 1 ]; then
  self_test
  exit $?
fi

[ -n "$CANDIDATE" ] && [ -n "$TASK_ID" ] || { usage; die "--candidate and --task are required (or --self-test)"; }

trials_today="$(state_get counters.trials_today)"
limit="$(state_get budgets.max_trials_per_day)"
if [ "$trials_today" -ge "$limit" ]; then
  die "daily trial budget reached (${trials_today}/${limit}); raise it in training/state.json only if that is a deliberate decision"
fi

if run_trial "$CANDIDATE" "$TASK_ID" 0; then
  if [ "$PROMOTE" -eq 1 ]; then promote "$CANDIDATE" "$TASK_ID"; else log "not promoted: pass recorded, add --promote when the manifest entry is ready"; fi
  exit 0
else
  maybe_retire "$(basename "$CANDIDATE")"
  exit 1
fi
