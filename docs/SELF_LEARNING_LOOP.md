# Self-Learning Loop — one verified improvement a day, on a branch, never on main

- Document ID: SELFLEARN-1.0
- Status: **plumbing built and executed** (`scripts/self-improve-round.sh`: grant check, budget, gates, branch, commit, push, PR body — all exercised against a throwaway bare repository). The thinking half runs in the runtime as a scheduled automation; **no round has run there yet**.
- Requirement IDs: MEM-01…MEM-04, PR-04, OPS-03, SEC-01, SEC-08 · Tests: AT-16…AT-20, AT-29
- Owner's request: "let it learn from itself and from the internet and develop its own code by itself" (his words, translated)
- Authority: grant **G-1** in `docs/APPROVAL_GRANTS.md` — commit/push to `agent/self-improve-*` and `agent/learning-loop-*`, open a PR; **never** `main`, never a merge.

## 1. The split that makes this safe

A loop that "improves itself" is only acceptable if the part that decides what to change is separate from the
part that publishes it. So the round has two halves:

| Half | Who does it | Why there |
|---|---|---|
| Read sources, pick **one** improvement, write it | the agent, in one scheduled turn | needs judgement and a model |
| Budget, grant, gates, branch, commit, push, PR body | `scripts/self-improve-round.sh` | must not depend on the model behaving |

The script refuses to do anything if the agent has not passed the gates. The agent cannot commit by any other
route: the grant it acts under is written down, scoped and dated.

## 2. The daily round

```text
1. WAKE      a scheduled automation starts one agent turn (cron, once a day)
2. START     scripts/self-improve-round.sh start
             → checks grant G-1 exists and is 'granted'
             → checks the daily budget (1 round/day)
             → opens .self-improve/round.json and prints what to read
3. READ      research/inbox/<today>.md · knowledge/watchlist.json · research/state.json
             · docs/SKILLS_SOURCES.md §10 (what we already rejected and why)
4. IMPROVE   exactly one thing: a new skill, a fix to a script, a doc that was wrong
5. CHECK     scripts/self-improve-round.sh check
             → brain-check (manifests, schemas, folder↔entry consistency)
             → self-code selftest
             → optional trial task (--task T-00x) through scripts/brain-trial.sh
             → counts changed paths; ZERO changes = "no change today", recorded, round closed
6. FINISH    scripts/self-improve-round.sh finish --execute --note "why"
             → git checkout -b agent/self-improve-<date>
             → commit, push that branch, write the PR body (gh opens the PR when available)
             → bumps the round counter, records the outcome
```

`finish` without `--execute` is a dry run that prints the exact git and `gh` commands. That is the default,
so a mistaken invocation costs nothing.

## 3. The gates, and why they are the point

| Gate | Refuses when |
|---|---|
| grant | no `granted` row covering `agent/*` in `docs/APPROVAL_GRANTS.md` |
| budget | `rounds_today >= max_rounds_per_day` (1) |
| branch | a branch with today's name already exists |
| `brain-check` | a manifest is inconsistent, a skill folder is unregistered, an `active` skill has no passed trial |
| self-code selftest | the counting logic in `training/state.json` summaries is broken |
| trial (optional) | the task's `verify` command exits non-zero |
| commit | the tree is empty (nothing to commit → "no change") |

**"No change" is a valid outcome and is recorded as one.** The loop does not have to produce a commit to be
working; inventing a change to look busy is the failure mode this whole project is built to avoid.

## 4. Budgets

In `training/state.json`:

| Field | Value | Meaning |
|---|---|---|
| `rounds.max_rounds_per_day` | 1 | one round a day, hard stop |
| `rounds.rounds_today` | 0 | reset when the date changes |
| `budgets.max_attempts_per_item` | 3 | a trial candidate retires after 3 failures |
| `budgets.max_trials_per_day` | 5 | trials are cheaper than rounds, still bounded |
| `budgets.max_self_code_entries_per_week` | 3 | how fast the agent may grow its own code |

No new library is installed by the loop. If an improvement needs a dependency, it is a proposal to the owner,
not a round.

## 5. Turning it on (the documented mechanism)

The scheduled turn is an OpenClaw automation (alias: cron job), created with the documented CLI — source
https://docs.openclaw.ai/cli/cron and https://docs.openclaw.ai/automation/cron-jobs (accessed 2026-12-12):

```bash
openclaw automations create "0 6 * * *" \
  "Self-improvement round. Run: bash scripts/self-improve-round.sh start, read the sources it lists, make exactly ONE verified improvement, run check, then finish --execute --note '<why>'. If nothing is worth changing, record NO CHANGE and stop. Never touch main, never merge." \
  --name "self-improve-round" \
  --agent main \
  --announce --channel telegram
```

- `"0 6 * * *"` = 06:00 every day in the Gateway's timezone (`OPENCLAW_TZ`, set to `Africa/Cairo` in the compose file).
- `--agent main` puts the round in the main agent's context, where the repo and the skills already are.
- `--announce --channel telegram` delivers the outcome to the owner's phone, so a "no change" day is visible
  rather than silent.

Inspect, pause and resume:

```bash
openclaw automations list
openclaw automations show <job-id>
openclaw automations disable <job-id>      # pause without deleting
openclaw automations enable  <job-id>
openclaw automations remove  <job-id>      # stop entirely
```

## 6. How Mohamed stops it or changes its pace

Three independent switches, from narrowest to widest:

1. **Pause one day / change the time:** edit the cron expression.
   `openclaw automations edit <job-id> --cron "0 9 * * 1-5"` → weekdays at 09:00 only.

2. **Stop the loop entirely:** `openclaw automations remove <job-id>`. Nothing runs; no commit, no PR.
3. **Revoke the permission:** write the revocation into `docs/APPROVAL_GRANTS.md` (date + one line). The script
   re-reads the registry on every `start` and refuses immediately — proven below, not assumed. This is the
   switch that matters if the loop itself misbehaves, because it stops the commit regardless of the schedule.

The collector workflow (`.github/workflows/learning-loop.yml`) is the fourth switch: its schedule can be
disabled in the Actions tab or by removing the `cron:` line.

## 7. What was actually executed (2026-12-12)

Run in a throwaway clone with a bare repository standing in for `origin`, so nothing touched the real repo:

| Step | Result |
|---|---|
| `start` with grant G-1 present | opened `agent/self-improve-2026-12-12` |
| `check` on a clean tree | gates PASS, `changed paths: 0` → **NO CHANGE** recorded, round closed |
| `check` after one edit | gates PASS, `changed paths: 1` |
| `finish` (dry run) | printed the four commands, changed nothing |
| `finish --execute` | branch created, commit made, **pushed to the branch only**; `main` unchanged (`18759e1` before and after); PR body written because `gh`/GitHub was absent |
| second `start` the same day | **REFUSED**: daily round budget reached (1/1) |
| `start` after flipping the grant row to `revoked` | **REFUSED**: no standing grant — revocation takes effect immediately |
| `finish` with no open round | **REFUSED** |

Bugs this exercise caught in the script itself: a global `IFS` broke the budget parse (refused every round),
and an over-broad guard refused to start a branch *from* main. Both fixed and re-tested; the guard now verifies
the branch after checkout instead of forbidding the starting point.

## 8. What is not done yet

- **No round has run inside the runtime.** The automation command above is documented and ready; creating it
  needs the Gateway, and that happens on the machine that holds the repo.

- **No PR has been opened.** There is no GitHub remote or credential in the environment where this pack is
  built; the push path was proven against a local bare repository instead. The first real PR is the runtime's
  first round.

- **The "learn from the internet" half is still the collector's job.** `scripts/research-round.sh` writes
  `research/inbox/<date>.md`; the round reads it. If the collector has not run, the round says so and works from
  `knowledge/watchlist.json` instead of pretending to have read something.

## 9. Sources (accessed 2026-12-12)

- Automations / cron jobs: https://docs.openclaw.ai/automation/cron-jobs and https://docs.openclaw.ai/cli/cron
- The gate commands themselves: `scripts/brain-check.sh`, `scripts/brain-trial.sh`, `self-code/training-summary.py`
- The grant model: `docs/SECURITY_AND_APPROVALS.md` §2.1–§2.2, `docs/APPROVAL_GRANTS.md`
- The doctrine the loop obeys: `AGENTS.md` rule 7, `docs/ENGINEERING_DOCTRINE.md` §5
