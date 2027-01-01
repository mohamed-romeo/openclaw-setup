# Brain Architecture — skills, plugins, self-code, memory, and the loop that keeps what works

- Document ID: BRAIN-1.0
- Status: **phases 1, 2 and 3 implemented and executed**; phase 2's behavioural trial ran on the real login page and returned PASS (0 tells). Phases 4–5 specified.
- Requirement IDs: MEM-01…MEM-04, PR-04, OPS-03, SEC-01, SEC-05 · Tests: AT-16…AT-20, AT-29, AT-30
- The owner's request: "give it a brain, something like Claude Code, where it can install plugins and skills, work through them, learn from them and train on them, and keep writing its own code so it improves itself more and more" (his words, translated)
- Governing rule: `AGENTS.md` § Engineering doctrine. A capability the agent adds for itself is still subject to that doctrine: nothing is committed, pushed or granted without the owner.

## 1. What "the brain" is, and what it is not

Four permanent folders in the repo, each with a manifest, plus one index file that actually reaches the model:

```
AGENTS.md            the index — auto-injected into every session (this is the only part that always loads)
skills/              workspace skills (instructions the agent follows)
plugins/             plugin source (code the runtime loads)
self-code/           code the agent wrote for itself, with a registry and a changelog
memory/              daily memory log, plus MEMORY.md at the root for durable facts
training/            tasks with checkable results, budgets, and every recorded outcome
```

It is **not** fine-tuning, not a weight change, and not a second agent loop. Every one of these surfaces is
text or code that a human can read in the repo and revert with one commit.

## 2. How each surface is actually discovered (documented mechanisms only)

This is the part that is easy to fake, so it is stated exactly. The session bootstrap injects **only**
`AGENTS.md`, `SOUL.md`, `IDENTITY.md`, `USER.md`, `BOOTSTRAP.md` and `MEMORY.md`; it does **not** inject files
from subdirectories. Source: workspace layout section of https://docs.openclaw.ai/llms-full.txt (accessed
2026-12-12).

| Surface | Mechanism that makes it real | What reaches the model | Source |
|---|---|---|---|
| `AGENTS.md` | Workspace bootstrap, injected every session | The whole file (truncated at `bootstrapMaxChars`) | https://docs.openclaw.ai/concepts/agent-workspace |
| `skills/` | Workspace skills loader; highest precedence for this workspace, ahead of project, personal, managed (`~/.openclaw/skills`), bundled and `skills.load.extraDirs` | `name` + `description` at startup; full `SKILL.md` when a task matches | workspace layout + https://agentskills.io/ |
| `plugins/` | `openclaw plugins install ./plugins/<id> --link --no-enable`, then an explicit `enable --accept-capabilities` | Whatever the plugin registers (tools, providers, channels) — only after enable | https://docs.openclaw.ai/cli/plugins |
| `memory/` | Memory tools read it on demand; `memory/YYYY-MM-DD.md` is the documented daily log; `MEMORY.md` at the root is injected in private sessions | Nothing automatically from `memory/`; `MEMORY.md` is injected | workspace layout + https://docs.openclaw.ai/concepts/memory |
| `self-code/` | **Not a runtime concept.** Ours. It becomes real only when something calls it: a skill that documents the CLI, a plugin that wraps it, or a script invoked from a skill | Depends on the wrapper | this document |

The consequence, said plainly: **a folder with no index entry is invisible.** `AGENTS.md` carries a short
pointer to the manifests, and each manifest is the single source of truth for what exists and what state it
is in.

## 3. Manifests and their schema

Each surface has one `manifest.json` with `schema_version`, `kind`, and `entries`. The field list for each is
in that folder's `README.md`, and `scripts/brain-check.sh` enforces it: required keys, allowed `status`
values, a `path` that exists, a `name` that matches its folder, a source with an access date, and — for
skills — `license` present and not `unknown` before `active`.

A manifest entry that fails the check blocks the build. There is no "warnings only" mode, because a manifest
that lies is worse than no manifest.

## 4. The learning loop

### 4.1 States

```
quarantine ──trial──> trial ──pass──> active
                        │
                        └──fail (max_attempts reached)──> retired
```

- `quarantine` — the artifact is in the repo, not loadable, not trusted.
- `trial` — a task with a checkable result is running against it.
- `active` — it passed, it is recorded, it may be loaded.
- `retired` — it failed the budget or was superseded. The folder and the reason stay; the entry stays.

### 4.2 The trial protocol

1. Copy the candidate into a temp workdir (never trial in place).
2. Run the task's `verify` command with `timeout`, in the sandbox, with the budget from `training/state.json`.
3. Record the result row: task id, candidate, exit code, duration, the first failing line, timestamp.
4. Promote **only** on a pass, and only with an explicit `--promote` flag. Promotion moves the folder into
   `skills/<name>/` and flips the manifest entry to `active` in the same step.

5. On failure, increment the attempt counter. At `max_attempts_per_item` the candidate becomes `retired` with
   the reason recorded. The doctrine's "fail twice, stop and explain" is the floor; the budget is the mechanism.

### 4.3 Anti-gaming

- The `verify` command is written **before** the trial and is not editable by the trial.
- A trial that passes by weakening its own check is invalid: the check lives in `training/tasks/`, and the
  trial harness hashes it before running and re-checks the hash after.

- Self-reported success is never recorded. Only an exit code plus output.

### 4.4 No unattended commit

The loop writes files under `skills/`, `training/` and `self-code/`. It does not commit. Default-deny stands
(`docs/APPROVAL_GRANTS.md`), and the learning loop's scheduled trigger is disabled until the owner decides
(OQ-08).

## 5. Writing its own code

`self-code/` is how the agent grows tools instead of only using them.

1. **Write** the smallest script that does the job. Reuse an existing util if one exists (doctrine: prefer
   editing over new abstractions).

2. **Test in the sandbox** with a command that proves the behaviour, not just that it runs.
3. **Register** the entry in `self-code/manifest.json`: id, path, kind, reason, verified-by command and its
   result, rollback instruction, date.

4. **Log** it in `self-code/CHANGELOG.md` with the same facts plus whether it was kept or reverted.
5. **Bound it**: `max_self_code_entries_per_week` in `training/state.json`, and the protected-path guard
   (`scripts/check-protected-paths.sh`) keeps self-code away from `docs/`, `.github/`, `scripts/brain*`,
   `AGENTS.md` and anything security-relevant. A self-code entry that needs to touch one of those is not
   self-code any more — it is a proposal to the owner.

Rollback is one command, written in the entry before the code is kept. If nobody can state the rollback, the
entry does not get registered.

## 6. Training, measured

- A task lives in `training/tasks/<id>.md` with `goal`, `input`, `verify`, `pass_condition`, `budget`, `risk`.
- Results accumulate in `training/state.json`; the ones that taught something get a note in `training/results/`.
- The improvement measure is the **pass rate per task family over time**, computed from `state.json`. A
  capability counts as learned when the same family passes three consecutive trials without the check being
  edited. Until then it is a candidate.

- Repetition alone is not training. If a task cannot fail, it is not a task.

## 7. Phases

### Phase 1 — the skeleton that can be tested today (done)

- Folders, manifests, per-surface READMEs, `training/` with budgets and one task, `scripts/brain-check.sh`,
  `scripts/brain-trial.sh` with a `--self-test` using two fixture candidates (one good, one bad).

- **Verification**: `bash scripts/brain-check.sh` exits 0; `bash scripts/brain-trial.sh --self-test` exits 0
  and prints `good: PASS`, `bad: FAIL`, `promote blocked`.

- **Executed evidence (2026-12-12)**: `brain-check` → OK; `--self-test` → good PASS (exit 0), bad FAIL (exit 7),
  promotion of the bad candidate blocked, and no leak into `skills/`. In a scratch copy of the repo, the full
  lifecycle ran: trial → pass → promotion **blocked** because the candidate ships scripts and
  `--approve-scripts` was absent → rerun with `--approve-scripts` → folder copied into `skills/`, manifest entry
  flipped to `active` with the trial recorded → `brain-check` OK.

- **A real bug this phase caught**: the first `promote` implementation flipped `status` to `active` without
  recording the trial, so `brain-check` then failed the same entry it had just promoted. The validator caught the
  inconsistency in the harness itself, which is the point of having it. Fixed: `promote` now records the trial and
  refuses a candidate that ships scripts unless `--approve-scripts` is given.

- **Risk**: none material — it writes only under `training/`, `skills/` on an explicit promote, and a temp dir,
  and it touches no runtime.

### Phase 2 — a real skill trial on a real task

**Built (2026-12-12), awaiting the artifact.** The behavioural harness is ready; the page it must judge lives
in the Codespace (`agent-workspace/login.html`) and is not reachable from the environment where this pack is
built, so no verdict has been recorded for it yet.

- `scripts/audit-ui-artifact.py` + `training/rubrics/login-page-design.json` + `training/tasks/T-004-login-page-behavioural.md`.
- What the rubric asks of a page: design tokens (≥4 custom properties), a type scale (≥3 distinct sizes), a
  spacing scale (≥3), a declared font stack, a focus state, `prefers-reduced-motion`, an `@media` query,
  `<html lang>`, and at least one saturated palette colour. It fails a page that carries more than 2 of the
  tells the `frontend-design` skill names: warm-cream background, terracotta accent near `#D97757`, tinted
  near-black, all-caps eyebrow, one border-radius on everything, an arrow on every button, gradient text, or
  the same card shadow repeated.

- **The checker is proven before it judges anything real**: `tests/fixtures/ui/default-page.html` (the
  generated default, on purpose) → FAIL with 8 tells and 7 required failures; `tests/fixtures/ui/deliberate-page.html`
  → PASS with 0 tells. A checker that cannot tell those two apart is not allowed near a real page.

- **Executed on the real artifact (2026-12-12)**: `agent-workspace/login.html` (13,352 bytes,
  md5 `f2958cf2d2150090e713a2f081d53bab`), archived at
  `training/artifacts/2026-12-12-login-page/login.html` and run as task `T-004`. **Verdict: PASS.** 12 design
  tokens, 12 distinct font sizes (including a `clamp()` display size), 14 spacing values, `:focus-visible`,
  `prefers-reduced-motion`, 2 media queries, `<html lang="ar" dir="rtl">`, IBM Plex Sans Arabic, and 6
  saturated colours. **Tells: 0** after the v2 cream fix; the recorded row carries v1's single false positive
  (`#F7F8F6`, r-b = 1) and the results file documents both.

- **What the verdict does not say**: it does not say the page looks good. It says the page carries the
  structural evidence of a deliberate direction and none of the named generated-default tells. Whether the
  hierarchy reads well, whether the brand panel earns its space, and whether the copy is right are human calls.

- **Two limits of the checker, stated rather than hidden**: (1) the single-radius tell only fires on literal
  values, so a page that used `var(--radius)` on every element would slip past it — this page uses four
  distinct radii (50%, 16px, 10px, 8px) plus the token, so the blind spot did not apply here; (2) the page
  loads IBM Plex Sans Arabic from `fonts.googleapis.com`, an external request on load — not a rubric item, but
  a real consideration for a login screen.

- **A bug this phase caught in our own tooling**: the first version of the spacing check counted only literal
  values, so a page that used `var(--step-2)` for every spacing scored 0 and would have failed for doing the
  right thing. Fixed: scales now count token references as values. That is the second real defect the
  validators have caught in the harness itself.

### Phase 3 — first self-code entry (done 2026-12-12)

- Built `self-code/training-summary.py`: reads `training/state.json`, prints trials/pass/fail/invalid, pass
  rate and consecutive-pass streak per task family, with `--json` and `--selftest`. Harness self-test rows are
  counted separately so they can never inflate a real family's number.

- **Verification (executed)**: `--selftest` → 7/7 assertions ok (including "a fail resets the streak" and
  "self-test rows are excluded"); the real run printed `T-002-frontend-design 100% (n=2)` and
  `T-003-backend-patterns 100% (n=2)`.

- Registered in `self-code/manifest.json` with the verified-by command, its result, and a one-line rollback;
  logged in `self-code/CHANGELOG.md`; `self_code_this_week` counter set to 1.

- **Risk**: drift into a second codebase. Bounded by the weekly cap and the protected-path guard.

### Phase 4 — first plugin

- `openclaw plugins init` a trivial tool plugin, `validate`, `lint`, `build --check`, `install --link --no-enable`.
- **Verification**: `openclaw plugins list` shows it as installed and not enabled; enabling happens only after
  the owner approves the capability list.

- **Risk**: a plugin runs in-process with the Gateway and shares its trust boundary. This is the highest-risk
  surface of the four, and it is last on purpose.

### Phase 5 — measure, then decide

- Two weeks of `state.json`: pass rate per family, trials per day, self-code entries kept vs reverted.
- **Decision gate**: if nothing improved, the loop is overhead and the owner should hear that plainly rather
  than a story about learning.

## 8. What this design deliberately does not do

- No fine-tuning, no weight changes, no "training" that means anything other than measured task results.
- No skill, plugin or self-code entry can grant itself a permission, widen tool policy, or change the sandbox.
- No unattended commit or push.
- No installing from the internet without the audit in `docs/SKILLS_SOURCES.md` and the owner's yes.
- No deleting a retired skill's folder: the record of what failed is part of the value.

## 9. Risks and controls

| Risk | Control |
|---|---|
| Capability creep through skills with scripts | `capabilities.scripts` in the manifest; `active` blocked until every script is read and approved |
| Prompt injection carried inside a skill's instructions | a skill is untrusted data until trialled; the doctrine's trust boundaries apply inside the skill body too |
| Training on self-graded results | the `verify` command lives outside the trial and is hash-checked |
| Self-code drift | weekly cap, protected-path guard, mandatory rollback line |
| Plugin trust | install `--no-enable`, capability list shown before enable, owner approval recorded |
| Quota burn | `max_trials_per_day`, `max_minutes_per_trial`, subagent cost logged |
| Silent growth of the repo | every surface is a manifest plus text; `brain-check.sh` fails on an unregistered folder |

## 10. Sources (accessed 2026-12-12)

- Workspace layout, bootstrap injection list, `skills/` precedence, `memory/` files: https://docs.openclaw.ai/concepts/agent-workspace and the layout section of https://docs.openclaw.ai/llms-full.txt
- Skills system and lint: https://docs.openclaw.ai/cli/skills
- Skill format (open standard): https://agentskills.io/
- Plugins CLI and authoring: https://docs.openclaw.ai/cli/plugins · https://docs.openclaw.ai/cli/plugins/authoring
- Memory: https://docs.openclaw.ai/concepts/memory
- Our own rules this builds on: `docs/LEARNING_LOOP.md`, `docs/SELF_IMPROVEMENT.md`, `docs/SKILLS_SOURCES.md`, `AGENTS.md`
