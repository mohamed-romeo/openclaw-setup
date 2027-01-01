# training/ — the measured loop

The agent does not "practice" by reading. It runs a **task with a checkable result**, records the outcome,
and only keeps what measurably worked. Every trial is a row in `state.json` and, for the ones that matter,
a note in `results/`.

## Files

- `state.json` — budgets, counters for today, and every result.
- `tasks/<id>.md` — a task definition: the goal, the exact verification command, and the pass condition.
- `results/<date>-<id>.md` — what happened, with the command output that proves it.

## Task definition format

| Field | Meaning |
|---|---|
| `id` | `T-###`, unique |
| `goal` | one sentence: the capability being trained |
| `input` | what the agent starts from |
| `verify` | a shell command that exits 0 only on success |
| `pass_condition` | what the exit code plus output must show |
| `budget` | attempts and minutes for this task |
| `risk` | GREEN / YELLOW / RED per `docs/SECURITY_AND_APPROVALS.md` |

## Budgets (from `state.json`)

- `max_attempts_per_item` — after this many failures the item is retired, not retried.
- `max_trials_per_day` — a hard stop so training cannot eat the day.
- `max_minutes_per_trial` — enforced by the harness with `timeout`.
- `max_self_code_entries_per_week` — bounds how fast the agent grows its own code.

## What counts as success

A trial passes only when the `verify` command exits 0 **and** its output shows the thing the task asked for.
"I read the skill and it looks right" is not a result and is never recorded as one.
