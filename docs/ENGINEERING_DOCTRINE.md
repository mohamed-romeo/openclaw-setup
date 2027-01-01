# Engineering Doctrine — the owner's rules, mapped, and where they collide with what we already wrote

- Document ID: DOCTRINE-1.0
- Status: adopted. Binding copy: `AGENTS.md` § "Engineering doctrine" (auto-injected into every agent session). This file is the mapping and the conflict register.
- Source: the owner's own text, relayed 2026-12-12 ("Mohamed sent this text as the required way of working for the agent", translated). Only heading levels were changed for nesting; no wording was altered.
- Requirement IDs touched: PR-01, PR-04, OPS-02, OPS-03, SEC-01, SEC-05, SEC-08 · Tests: AT-04, AT-09, AT-25, AT-27

## 1. Why this file exists next to `AGENTS.md`

OpenClaw injects `AGENTS.md` from the agent workspace at the start of every session (documented at https://docs.openclaw.ai/concepts/agent-workspace and in the standing-orders guidance, accessed 2026-12-12). So the doctrine reaches the agent as part of its context without any extra configuration key — there is no separate `agents.defaults.systemPrompt` to set for the main agent, and inventing one would break this project's rule that only documented keys appear in our config.

The two-line reference that rides in the system prompt is therefore in `AGENTS.md` itself, directly under the title, and it points here.

Two copies of the same text is a drift risk. The rule: **`AGENTS.md` is binding; if the copies disagree, `AGENTS.md` wins and both are fixed in one commit.**

## 2. The doctrine, mapped to what we already promised

| Doctrine rule | Already covered by | What changes |
|---|---|---|
| EXPLORE before proposing; no guessing APIs, paths, conventions | OPS-03 (every claim carries a log, run ID, version, timestamp) | Nothing. This is the same evidence rule, stated as behaviour. |
| PLAN, then wait for approval on `>3 files`, auth, payments, DB schema, public APIs | SEC-01 (risk classes computed at the tool boundary), SEC-08 (approval binds a digest, single-use) | **New trigger**: a file-count threshold. Our matrix classifies by risk, not by count. Add it as an extra trigger (§4, conflict 3). |
| Small steps; reuse utilities; no new dependencies without asking | The owner's standing zero-install rule; PR-01 (pinned runtime) | Nothing. The doctrine reinforces it. |
| VERIFY yourself; never claim "done" without the result | OPS-03; the acceptance report's executed-vs-documented split | Nothing. This is the project's core discipline. |
| REPORT what changed, why, what was tested, remaining risks, how to review the diff | PR-04 (bounded plan + verified results); `docs/SELF_IMPROVEMENT.md` (branch + PR, diff budget) | Nothing. |
| Ask 1–3 specific questions when ambiguous; never invent product decisions | `docs/OPEN_QUESTIONS.md` (OQ-01…OQ-07) | Nothing. The doctrine makes it a rule, not a courtesy. |
| Same error twice → stop, explain root cause, propose another approach | `self-improve/state.json` attempt/cycle budgets; `docs/SELF_IMPROVEMENT.md` | Wording should name the numeric budget too (§4, conflict 6). |
| Prefer editing existing code over new abstractions | `docs/ADOPTION_OR_FORK_PLAN.md` (adopt, wrapper-only, no fork) | Nothing. |
| Write tests, or say there are none and add a minimal verification script | `tests/README.md`; AT-01…AT-28 | Interpretation needed: no test runner exists here by design (§4, conflict 5). |
| Use subagents to keep the main context clean | OpenClaw sub-agents exist (https://docs.openclaw.ai/tools/subagents, accessed 2026-12-12) | Allowed, not mandatory — every subagent run spends the same free-tier quota (§4, conflict 4). |
| Minimal and reversible changes; explain trade-offs | `docs/OPERATIONS_UPGRADE_ROLLBACK.md` (one-commit rollback) | Nothing. |
| Never commit, push, delete files, or run destructive commands without explicit approval | SEC-01, SEC-08 | **Real conflicts.** See §4, conflicts 1 and 2 — the biggest one in the doctrine. |

## 3. What the doctrine now governs, and what it does not

- It governs **code and configuration changes** made by the agent, and by anyone working on this repo.
- It does **not** govern document authorship in this design pack. Those documents follow the same evidence rule (source + access date, UNKNOWN recorded), but a doc edit is not a code change and does not need a plan approval.
- It does **not** grant the agent any capability. It is instructions, not permission — same principle as `docs/LEARNING_LOOP.md` §1.

## 4. Conflict register — one line each

1. **"Never commit, push … without my explicit approval" vs the automated learning loop.** `.github/workflows/learning-loop.yml` commits `research/` on a schedule, i.e. an unapproved standing commit. → Until the owner decides, the workflow stays disabled and this is recorded as an open decision, not a silent exception.
2. **"Never commit, push …" vs the owner's delegation to work autonomously.** A delegation to *finish a task* is not a grant to *publish*. → My reading: autonomy covers implementation and verification; commit/push is a separate permission that must be recorded for this project. None is recorded, so default-deny stands: I prepare, main asks, the owner answers on his own channel.
3. **`>3 files` threshold vs our risk-class matrix.** Our approvals are classed GREEN/YELLOW/RED, not counted. → Keep both: the class decides, and the file count is an extra trigger for a plan approval. Add it to `docs/SECURITY_AND_APPROVALS.md` §2.
4. **"Use subagents" vs the free-tier budget.** Every subagent run draws from the same daily quota as the main loop. → Allowed, never required; when used, record the extra cost in the report.
5. **"Run the tests" vs no test runner.** This project forbids installing a framework (zero-install). → Interpret as the doctrine's own fallback: a minimal verification script plus its recorded output. Say so in `tests/README.md` so nobody claims a suite that does not exist.
6. **"Fail twice then stop" vs our numeric budgets.** Compatible, but our budgets are numbers in `self-improve/state.json` and the doctrine is a stop rule. → State both: the numeric budget is the mechanism, the twice rule is the floor.
7. **"Senior engineer working autonomously" vs rule 7.** These only fit together if autonomy means implementation, not publication. → Say it plainly in `AGENTS.md` (done in the repo-specific notes): autonomous in work, conservative in effects.

## 5. The commit/push question — my recommendation

The owner wrote a hard default: no commit, no push, no destructive command without his explicit approval. A chat instruction to a sub-agent does not override that, and it should not be quietly reinterpreted either.

What I recommend, in order:

1. **Keep default-deny.** Nothing is committed or pushed until the owner says so for this project, in his own words, on his own channel.
2. **When he does grant it, grant a shape, not a mood.** The narrowest useful grant: the agent may commit to a branch named `agent/*` and push that branch; it may not push to `main`, may not merge, may not force-push, may not delete branches. That satisfies "let it work alone end to end" while leaving publication to a human, and it is exactly what `docs/SELF_IMPROVEMENT.md` already assumes.
3. **Record the grant where a later agent can find it** — a dated entry with scope, branch pattern, expiry and who granted it — so the next session does not have to re-ask, and cannot quietly widen it.
4. **Keep the destructive list absolute.** Deleting files, resetting git state, rewriting history and changing credentials stay approval-only with no standing grant, whatever else is granted.

## 6. Sources (accessed 2026-12-12)

- `AGENTS.md` auto-injection and workspace files: https://docs.openclaw.ai/concepts/agent-workspace
- Standing orders living in workspace files, injected every session: https://docs.openclaw.ai/llms-full.txt (standing-orders section)
- Sub-agents: https://docs.openclaw.ai/tools/subagents
- The doctrine text itself: the owner's message relayed 2026-12-12, copied verbatim in `AGENTS.md`
