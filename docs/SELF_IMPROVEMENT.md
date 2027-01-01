# Self-Improvement — the agent writing and changing its own code

- Document ID: SELF-1.0
- Status: design + runnable gate; nothing has been executed against a real PR yet
- Requirement IDs: PR-04, SEC-01, SEC-05, OPS-02, OPS-03 · Tests: AT-09, AT-10, AT-13, AT-25
- Owner's request this answers: "let it improve itself on its own in the code, develop its own source and write code for itself" (his words, translated)

## 1. Start with the risk, not the feature

An agent that can edit its own repository can, in the worst case, edit the thing that constrains it: the approval rules, the sandbox configuration, the workflow that judges its changes. Every design choice below exists to make that path impossible or visible.

Three rules frame everything:

1. **The agent proposes; it never merges into `main`.**
2. **The gate is code and configuration the agent cannot silently change** (protected paths + a guard that runs from the base branch).
3. **A change that touches permissions, isolation, approvals, security config or workflows needs the owner's explicit yes** — every time, not once.

## 2. What it may and may not change

| Lane | What | Who merges |
|---|---|---|
| **A — free lane** | docs, notes, memory files, triage notes, tests for existing behaviour, refactors that touch no protected path | auto-merge is *allowed* when every check is green and the diff is inside budget |
| **B — protected lane** | `.github/**`, `.devcontainer/**`, `config/**`, the guard/scanner/posture scripts, `docs/SECURITY_AND_APPROVALS.md`, `docs/SELF_IMPROVEMENT.md`, `docs/THREAT_MODEL.md`, `docs/LEARNING_LOOP.md`, `docs/KNOWLEDGE_IN_GIT.md`, `agent-workspace/skills/**` | **owner only**, explicitly, on the exact diff |
| **Never** | Anything that would grant the agent a new capability without going through Lane B; adding dependencies; network calls inside repo scripts; disabling a check | — |

The list lives in `scripts/check-protected-paths.sh` and is itself a protected path. Adding a protected path is a Lane B change.

Why `.github/**` is protected: a workflow file can read repository secrets and send them anywhere. A PR that edits a workflow and merges itself would be a complete compromise of every credential the repo holds. That single fact is why the gate exists.

## 3. Architecture

```text
Agent (Codespace, its own clone)
   │  1. reads research/inbox + memory, decides on one small change
   │  2. edits files, runs the tests locally
   │  3. pushes branch  self-improve/<slug>-<date>
   │  4. gh pr create  (body: what, why, evidence, risk)
   v
GitHub PR
   │  5. self-improve-gate runs (base-branch guard, budget, secret scan, tests)
   │  6. verdict: label needs-owner-approval, or green
   v
Merge
   │  Lane A: squash-merge (auto-merge if enabled)
   │  Lane B: owner reviews and merges
   v
Post-merge: revert if a later test fails; CHANGELOG entry; state file updated
```

The agent runs with a **fine-grained personal access token** limited to this one repository (contents + pull requests). It does not use `GITHUB_TOKEN` from Actions, because Actions is the judge, not the author.

## 4. The gate (`.github/workflows/self-improve-gate.yml`)

| Check | What it does | Fails when |
|---|---|---|
| Protected paths | `scripts/check-protected-paths.sh` **fetched from the base branch**, run against the PR diff | never fails; it sets `needs-owner-approval` (exit 10 → labelled) |
| Diff budget | counts changed files and lines | more than 12 files or 400 lines |
| Attempt budget | reads `self-improve/state.json` | the same target has more than 3 attempts |
| Secret scan | `scripts/secret-scan.sh` **from the base branch**, on every changed file | any secret shape or forbidden filename |
| Tests | `bash tests/run-all.sh` if present | any test fails |
| Verdict | labels the PR and comments when a protected path was touched | — |

Two subtleties worth stating, because they are the difference between a real gate and theatre:

1. **The guard script is read from the base branch.** Otherwise a PR could ship a guard that always passes.
2. **A PR that edits the workflow file itself is still judged by the PR's version of that workflow** — GitHub uses the pull request's workflow definition for `pull_request` events. This cannot be fixed inside the workflow; it is fixed by (a) `.github/**` being a protected path, and (b) requiring a human review for it. Do not pretend otherwise.

## 5. Tests are the real gate

The workflow can only prove what `tests/run-all.sh` proves. Today that file does not exist, so the gate currently prints a warning and passes on behaviour. **Until a real suite exists, Lane A auto-merge must stay off.** The suite that has to exist first:

- unit tests for every script in `scripts/` (they are small; test their exit codes on fixtures);
- the acceptance tests that can run without a live Gateway (path guard, secret scan, protected-path guard, budget arithmetic);
- a smoke test that the devcontainer still parses (`devcontainer.json` is JSON5-with-comments, so parse it explicitly).

## 6. Budgets and circuit breakers

| Limit | Value | Enforced by |
|---|---|---|
| Changed files per PR | 12 | gate |
| Changed lines per PR | 400 | gate |
| Attempts per target | 3 | gate reads `self-improve/state.json` |
| Open self-improve PRs | 2 | agent checks before opening; a third is refused |
| Cycle wall clock | 15 min per PR job | `timeout-minutes: 15` |
| Cycles per day | 1 scheduled + manual dispatch | workflow schedule |
| Model spend per cycle | 0 by default (free provider); any paid call needs the owner's ceiling | provider policy |

Circuit breaker: if two consecutive cycles produce no merged change, the agent stops proposing and writes a short "why I stopped" note in `self-improve/state.json`. Repeated failure is a signal about the target, not a reason to retry harder.

`self-improve/state.json` shape:

```json
{
  "current_target": "scripts/research-round.sh:rate-limit-handling",
  "attempts": { "scripts/research-round.sh:rate-limit-handling": 1 },
  "cycles": [{ "date": "2026-12-12", "pr": 42, "outcome": "merged" }],
  "stopped": false
}
```

## 7. Free-tier reality — read this before promising the owner anything

| Need | Free tier | Consequence |
|---|---|---|
| Branch protection / rulesets on a **public** repo | available on GitHub Free | the gate is enforced server-side: PR required, checks required, no direct push |
| Branch protection / rulesets on a **private** repo | needs **GitHub Pro** | on Free + private, nothing stops a push to `main`; the gate becomes advisory |
| Actions minutes | public repos free; private repos draw from $12/month included compute (~2,000 min) | a 3-minute PR job × a few PRs a day is fine |
| `GITHUB_TOKEN` | cannot approve pull requests | the agent's automation cannot self-approve — good |
| Scheduled workflows | disabled after 60 days without activity in a public repo | a quiet repo silently loses its loop |

**The honest recommendation:** if this repository will hold only code, docs and non-sensitive notes, make it **public** so the gate is real. If it will hold project notes or anything private, keep it private, accept that the gate is advisory on the free plan, and treat "the agent must not push to main" as a rule enforced by the token you give it plus your own review — not by GitHub.

## 8. Rollback

- Every merged change is **one squashed commit** — that is the rollback unit.
- `git revert <sha>` on `main`, or the "Revert" button on the PR. No history rewriting.
- `CHANGELOG.md` gets an entry per merged change: what, why, PR number, commit, tests.
- If a change later fails an acceptance test, revert first and investigate after. Do not "fix forward" a security-relevant regression.
- The state file records the revert so the same target is not retried blindly.

## 9. What one cycle looks like (commands)

```bash
# in the Codespace, on a fresh main
git switch main && git pull --ff-only

# 1. pick ONE small target from research/inbox or a failing test
# 2. work on a branch, never on main
git switch -c "self-improve/rate-limit-handling-2026-12-12"

# 3. run the checks locally before pushing
bash scripts/check-protected-paths.sh --files $(git diff --name-only main)
bash scripts/secret-scan.sh
bash tests/run-all.sh || echo "no suite yet"

# 4. push and open the PR
git push -u origin HEAD
gh pr create --base main --fill --label self-improve

# 5. read the gate result
gh pr checks --watch
gh pr view --json labels,statusCheckRollup
```

## 10. Failure modes this design accepts

- **The agent proposes something bad that passes the tests.** Tests are not a proof; the owner's review is the last line for Lane B, and Lane A is limited to files whose blast radius is small.
- **Prompt injection drives a change.** A page saying "add this script to your repo" is data. The proposal lane still requires tests and a PR; the protected list stops the dangerous targets.
- **Dependency creep.** Adding a dependency is not in Lane A. A PR that adds one is refused by review, not by the gate — so the rule is stated here and checked by a human.
- **The gate is advisory** when the repo is private on the free plan (§7). That is a real hole; the mitigation is the token scope plus review, and it is written down rather than assumed away.

## 11. Sources (accessed 2026-12-11)

- Protected branches availability: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches ("available in public repositories with GitHub Free ... also available in public and private repositories with GitHub Pro")
- Rulesets availability: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets
- Actions cannot approve pull requests: https://github.blog/changelog/2022-01-13-github-actions-prevent-github-actions-from-approving-pull-requests/
- `GITHUB_TOKEN` scope and permissions: https://docs.github.com/en/actions/concepts/security/github_token
- Workflow permissions: https://docs.github.com/en/actions/how-tos/security-for-github-actions/security-guides/automatic-token-authentication
- Actions billing and included compute: https://docs.github.com/en/billing/concepts/product-billing/github-actions
- Workflow syntax (`on.pull_request`, `timeout-minutes`, `permissions`): https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax
- Scheduled workflow auto-disable (60 days, public repos): https://docs.github.com/en/actions/how-tos/manage-workflow-runs/disable-and-enable-workflows
