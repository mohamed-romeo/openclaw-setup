# Changelog — personal-agent

## 0.11.0 — 2026-12-12 (self-learning loop, safely)

- Added `scripts/self-improve-round.sh` (`start` / `check` / `finish` / `abort`): grant check against `docs/APPROVAL_GRANTS.md`, daily budget, gates (`brain-check`, self-code selftest, optional trial), branch `agent/self-improve-<date>`, commit, push, PR body. Dry run by default; never `main`, never a merge, never a force-push.
- Recorded grant **G-1** from the owner's own words: commit/push to `agent/self-improve-*` and `agent/learning-loop-*` and open a PR, expires 2027-01-11, with the forbidden list written out.
- Added `docs/SELF_LEARNING_LOOP.md`: the round, the gates, the budgets, the documented `openclaw automations create` command, and three ways for Mohamed to stop or slow it — including revoking the grant, which the script re-reads every round.
- `.github/workflows/learning-loop.yml`: schedule restored, and the commit step now pushes `agent/learning-loop-<date>` and opens a PR with `gh` (no third-party action), instead of pushing the default branch.
- `training/state.json`: `rounds` budget (1/day) and `rounds_log`.
- Executed against a throwaway bare repository: start → check (NO CHANGE on a clean tree) → check after an edit → finish dry run → finish `--execute` (branch pushed, `main` unchanged at `18759e1`, PR body written). Negative paths: second round the same day refused (1/1), revoked grant refused immediately, finish without an open round refused. Two script bugs found and fixed (a global `IFS` broke the budget parse; an over-broad guard refused to branch from main).
- Not done: the daily automation is not created (needs the Gateway), and no PR has been opened from here (no remote or credentials in this environment).

## 0.10.3 — 2026-12-12 (behavioural verdict on the real login page)

- Ran `T-004-login-page-behavioural` on the agent's actual `agent-workspace/login.html` (13,352 bytes, md5 `f2958cf2d2150090e713a2f081d53bab`, archived under `training/artifacts/2026-12-12-login-page/`). **Verdict: PASS** — 12 design tokens, 12 font sizes (incl. a `clamp()`), 14 spacing values, `:focus-visible`, `prefers-reduced-motion`, 2 media queries, `lang="ar" dir="rtl"`, IBM Plex Sans Arabic, 6 saturated colours, and 0 of the named generated-default tells after the v2 fix.
- Tightened the cream detector (`r-b >= 8`) after it flagged the neutral `#F7F8F6`; regression-checked that the default fixture's `#F4F1EA` still fails. The recorded row came from v1 with that one false positive; the results file documents both runs and the verdict is unchanged.
- Documented two checker limits: the single-radius tell only sees literal values (this page uses four distinct radii, so it did not apply), and the page fetches Google Fonts on load.
- `docs/BRAIN_ARCHITECTURE.md`: phases 1–3 marked implemented and executed, with what the verdict does and does not say.
- No commit, no push.

## 0.10.2 — 2026-12-12 (behavioural trial harness + first self-code)

- `scripts/audit-ui-artifact.py` + `training/rubrics/login-page-design.json` + `training/tasks/T-004-login-page-behavioural.md`: the behavioural half of the frontend trial. It judges a real HTML page on tokens, type scale, spacing scale, font stack, focus state, reduced motion, responsiveness, `lang`, and palette, and fails it on more than 2 of the generated-default tells the skill names.
- Proven before use: `tests/fixtures/ui/default-page.html` → FAIL (8 tells, 7 required failures); `tests/fixtures/ui/deliberate-page.html` → PASS (0 tells). The real page (`agent-workspace/login.html`) is in the Codespace and unreachable from here, so no verdict is recorded for it yet.
- Caught and fixed a real defect in our own checker: it counted only literal spacing values, so a page using `var(--step-2)` scored 0. Scales now count token references as values.
- Phase 3 done: `self-code/training-summary.py` — pass rate, streak and counts per task family from `training/state.json`, with `--json` and `--selftest`. `--selftest` 7/7; real run shows T-002 and T-003 at 100% (n=2). Registered in `self-code/manifest.json` with verified-by, result and rollback, logged in `self-code/CHANGELOG.md`, counter bumped to 1.
- `docs/BRAIN_ARCHITECTURE.md` updated with the real results and the pending artifact.
- No commit, no push.

## 0.10.1 — 2026-12-12 (Romeo Hub picks: frontend-design + backend-patterns)

- Picked and trialled two skills from Romeo Hub: `frontend-design` (anthropics/skills @ `c82f95bc`, Apache-2.0) and `backend-patterns` (affaan-m/ecc @ `4adeee67`, MIT). Both are `active` in `skills/manifest.json` with the trial recorded.
- Added `scripts/verify-skill-artifact.py` and per-skill rubrics in `training/rubrics/`: frontmatter, license, no code, no network/destructive instruction, no secret shape, resolvable local references, size, and required-concept coverage.
- Added tasks `T-002-frontend-design` and `T-003-backend-patterns`; both passed. Stated plainly in `docs/SKILLS_SOURCES.md` §10.3 that this proves the artifact, not model behaviour — the behavioural trial needs the runtime (phase 2).
- `scripts/brain-trial.sh`: promotion now works in place for a candidate already inside `skills/`, and the task budget parser reads "3 attempts, 5 minutes".
- Recorded gaps: neither skill mentions Arabic/RTL; `backend-patterns` ships `agents/openai.yaml` with `allow_implicit_invocation: true`; `anthropics/skills` has no repo-level license while the skill folder is Apache-2.0.
- No commit, no push.

## 0.10.0 — 2026-12-12 (the brain: skills, plugins, self-code, memory, training)

- Added `docs/BRAIN_ARCHITECTURE.md`: the four permanent surfaces plus the index that actually reaches the model, each with its **documented** discovery mechanism (workspace bootstrap injects only `AGENTS.md`, `SOUL.md`, `IDENTITY.md`, `USER.md`, `BOOTSTRAP.md`, `MEMORY.md`; `skills/` is the highest-precedence workspace skill location; plugins go through `openclaw plugins install --link --no-enable`; `self-code/` is ours and is only real through a wrapper).
- Added `skills/`, `plugins/`, `self-code/`, `memory/`, `training/` with a manifest, a README schema per surface, and budgets (`max_attempts_per_item`, `max_trials_per_day`, `max_minutes_per_trial`, `max_self_code_entries_per_week`).
- Added `scripts/brain_check.py` + `scripts/brain-check.sh`: validates every manifest, every entry path, every `SKILL.md` frontmatter, the active-requires-a-passed-trial rule, the script-approval rule, and the counters against their budgets.
- Added `scripts/brain-trial.sh`: copies a candidate to a temp dir, runs the task's `verify` under `timeout` with `CANDIDATE_DIR`, hash-checks the task file before and after (anti-gaming), records the result in `training/state.json` and `training/results/`, promotes only on a pass with `--promote` (and `--approve-scripts` when the candidate ships code), retires at the attempt budget.
- Added fixture candidates `tests/fixtures/skills/candidate-good` and `candidate-bad`, and task `T-001`.
- Executed: `brain-check` OK; `--self-test` good PASS / bad FAIL / promote blocked; full promote lifecycle in a scratch copy including the script-approval block. The validator caught a real bug in the first `promote` (status flipped without the trial recorded); fixed and re-tested.
- No commit, no push. The learning loop's schedule stays commented out (OQ-08).

## 0.9.1 — 2026-12-12 (approval triggers, grant template, loop disabled)

- `docs/SECURITY_AND_APPROVALS.md`: new §2.1 — the risk class decides whether an action is allowed, and a **plan approval** is additionally required when a change touches more than 3 files, auth, payments, the DB schema, or a public API. Classification is not replaced by the count; both apply. New §2.2 — an approval comes from the owner on his authenticated channel, never from a task agent's report or a delegation to "finish the task".
- Added `docs/APPROVAL_GRANTS.md`: an empty registry plus the commit/push grant text, prepared and **not granted** — scope `agent/*` only, `main`/merge/force-push/branch deletion/tags/releases/repo settings forbidden, expiry 30 days, revocation in one message, pull request merged by a human.
- `docs/OPEN_QUESTIONS.md` OQ-08: the learning loop's unattended commit against doctrine rule 7, with three options and a recommendation (upload an artifact or open a PR instead of committing).
- `.github/workflows/learning-loop.yml`: the cron trigger is commented out with a header explaining why; only manual dispatch remains. YAML still parses (checked).
- Still no commit and no push.

## 0.9.0 — 2026-12-12 (engineering doctrine)

- Added `AGENTS.md` at the repo root with the owner's "Agentic Engineering, not Vibe Coding" text verbatim under "Engineering doctrine" (only the two sub-heading levels were changed for nesting; verified character-for-character against the source). OpenClaw injects `AGENTS.md` from the agent workspace into every session, so this is how the doctrine reaches the agent's system prompt; there is no separate `agents.defaults.systemPrompt` to set, and inventing one would break the documented-keys-only rule.
- Added `docs/ENGINEERING_DOCTRINE.md`: the doctrine mapped to PR-01, PR-04, OPS-02, OPS-03, SEC-01, SEC-05, SEC-08 and AT-04/09/25/27, plus a seven-line conflict register and the recommendation on the commit/push question.
- The two-line system-prompt reference sits under the `AGENTS.md` title and points at the mapping doc.
- No commit and no push: the owner has not approved either for this project, and the doctrine he just sent makes that approval explicit.

## 0.8.2 — 2026-12-12 (runnable DooD stack for Codespaces)

- Added `scripts/docker-compose.openclaw.yml`: Gateway + CLI sidecar on the Codespaces Docker daemon. Image pinned to `ghcr.io/openclaw/openclaw:2026.12.8` (tag verified to exist on Docker Hub), `user: "1000:1000"`, loopback publish `127.0.0.1:18789`, bind mounts for state and workspace under `${INSTINCT_ROOT}`, `/var/run/docker.sock` on the Gateway only, secrets interpolated from the environment (nothing written to a file), node-based healthcheck against the reserved `/healthz` path.
- Added `scripts/docker-gateway-setup.sh` (`set -euo pipefail`, one command): preflight (docker, compose v2, daemon, socket, RAM vs the 6 GB build floor, disk), secret presence checks that never print values and fail closed without an auth secret, uid-1000 ownership, pinned pull, first-run onboarding guard (interactive only with a TTY, otherwise a clear instruction instead of a hang), `up -d`, health wait with log dump on failure, sandbox image build via the packaged builder, sandbox-mode report that changes no config, then `compose ps` + 40 log lines + `doctor`.
- Every command carries its source link in a comment. The script never runs `docker compose config` (it would print the resolved secrets).
- Executed evidence: `bash -n` clean, compose file parses (both services, pinned tag, socket only on the Gateway), and six preflight/failure paths tested with a stubbed docker — docker missing, daemon down, socket missing, auth missing (fails closed), no-config-without-TTY. Not executed: pull, `compose up`, health, sandbox creation (no Docker daemon here).

## 0.8.1 — 2026-12-12 (sandbox on Codespaces)

- Added `docs/SANDBOX_ON_CODESPACES.md`: the `Cannot resolve sandbox bind sources from this Gateway container` failure decoded against the documented DooD rule (OpenClaw verifies its container identity against the daemon before trusting that daemon's mount table), and the supported fix — run the **Gateway itself as a container** on the Codespaces-inner Docker daemon so sandbox containers become its siblings.
- Answers the five questions with sources: official images (`ghcr.io/openclaw/openclaw:latest`, `openclaw/openclaw`, `openclaw:local`, tag/variant list), `OPENCLAW_SANDBOX=1` + `OPENCLAW_DOCKER_SOCKET`, and the sandbox image `openclaw-sandbox:trixie-slim` (≥6 GB RAM to build).
- No bypass exists: searched the 40.7 MB docs corpus; `sandbox.docker.binds` keeps a host-path contract, `dangerouslyAllowExternalBindSources` only relaxes allowed roots, `workspaceAccess: none` only reduces translation. Recorded as a fail-closed design, not a bug.
- Backends compared for Codespaces: docker (recommended), podman (same nesting problem, no sandboxed browser), ssh (needs a second machine, no browser, no extra folders), openshell (extra control plane), crabbox (Daytona leases = paid, rejected).
- Includes the Compose contract, ownership (uid 1000), loopback publish, the socket warning, the four verification commands, and the risk table. Explicitly states none of it was executed here (no Docker daemon in this environment).

## 0.8.0 — 2026-12-12 (skills sources audit + Romeo Hub seed)

- Added `docs/SKILLS_SOURCES.md`: the Agent Skills format, the only install route (`openclaw skills search/install/verify/info/check`), ClawHub's audit vocabulary (Pass/Review/Warn/Malicious/Pending/Error + Low/Medium/High risk), and four skills read in full out of 2,475 — ranked install now / after review / rejected, with the audit verdict quoted for each.
- Verdict: install now = `iliaal/compound-eng-code-review` 5.1.9 (prose-only, no deps, MIT-0). After review = `deniai/flixa-ship` 0.12.7 (good prose, vendor CLI). Rejected = `docsor1212/cite-holmes` 7.0.0 (its own audit calls it **suspicious**, specifically that weaknesses could let inaccurate references appear verified; ships 8 scripts) and `msaad00/agent-bom-scan` 0.115.9 (`pipx install` breaks the zero-install rule).
- Recorded the method, including that the ClawHub JSON detail endpoints 404 and the HTML skill page is the only route to a SKILL.md body, and that nothing was installed or executed.
- `docs/LEARNING_LOOP.md` §12: the Romeo Hub seed — 156 unique repos recovered from the SPA's JS bundle, 35 seeded into `knowledge/watchlist.json` with the cap rationale and the edit instructions.
- `research/state.json` baselined to each repo's current head commit: 26 of 35 filled, 9 left empty after the unauthenticated API rate-limited us (documented, and used as the argument for running the collector in Actions with `GITHUB_TOKEN`).

## 0.7.0 — 2026-12-11 (NVIDIA Nemotron 3 Ultra)

- Added NVIDIA as the top free option in `docs/FREE_MODELS_CATALOG.md`: bundled provider `nvidia`, `NVIDIA_API_KEY`, base URL `https://integrate.api.nvidia.com/v1`, model ref `nvidia/nvidia/nemotron-3-ultra-550b-a55b` (1,048,576 context, 8,192 output), `openclaw models set nvidia/nvidia/nemotron-3-ultra-550b-a55b`.
- Evidence that it is genuinely free: build.nvidia.com/llms.txt — "All models offer a free trial tier with no credit card required"; the model page lists "Free Endpoint: Available" and "Function Calling: Supported". OpenClaw's provider page: NVIDIA "serves open models for free" and costs default to 0.
- Stated honestly: NVIDIA publishes **no rate limits** (community reports ~40 RPM, unverified), the free access is described as a *trial* tier, and structured output is **not supported** on Ultra.
- Added a head-to-head table (Ultra vs Gemini 4 Hydrogen vs Groq gpt-oss-120b) and a one-hour bake-off procedure, because no document can rank model quality for this agent.
- Recorded a source conflict instead of picking a side: OpenClaw says Ultra is 550B/55B, build.nvidia.com says 561B.

## 0.6.0 — 2026-12-11 (free models catalog)

- Added `docs/FREE_MODELS_CATALOG.md`: every free model OpenClaw can actually use, ranked, with exact model refs, context, tool support, real limits, card requirement, Codespaces secret name and a config block per provider.
- Gemini free-tier models taken from the pricing page's per-model free column; the `gemini-4-argon` deprecation trap is flagged (after 2026-12-15 it routes to the paid `gemini-4-carbon`).
- OpenRouter free list pulled live from `https://openrouter.ai/api/v1/models` and filtered to zero-price models that advertise tool support (12 models).
- Recorded what looks free but is not: Mistral (no API on free), Cerebras (card), Hugging Face (no credits), Z.AI ("limited-time free" is cached-input storage, not the model), GitHub Models (retired), Nous Portal (community plugin only).

## 0.5.0 — 2026-12-11 (optional second harness + model catalog)

- Added `docs/OPTIONAL_SECOND_HARNESS.md` and `scripts/run-dsh-sandboxed.sh`: DeepSeek Harness as a standalone, isolated, removable experiment — install pinned to `@deepseek-ai/dsh@0.2.2-rc.5`, `engines.node >=24.9.0`, paid key required, vetoes restated, one-step removal.
- Added `docs/MODEL_OPTIONS.md` with the DeepSeek provider block: `deepseek/deepseek-flash` (V4.1 Flash), base URL `https://api.deepseek.com`, `DEEPSEEK_API_KEY` from env, 1,000,000 context, $0.15/$0.60 per 1M off-peak, `openclaw models set deepseek/deepseek-flash`.
- Two corrections recorded rather than silently applied: the context is documented as 1,000,000 (not 1,048,576), and $0.15/$0.60 is the off-peak rate while OpenClaw's catalog shows the peak rate ($0.30/$1.20).
- README now states that `dsh` is an experimental optional tool, not part of the product.

## 0.4.0 — 2026-12-11 (learning loop + self-improvement)

- Added `docs/LEARNING_LOOP.md` and a deterministic collector: `scripts/research-round.sh` (GitHub API diffs vs `research/state.json`), `knowledge/watchlist.json`, `.github/workflows/learning-loop.yml` (daily cron + manual dispatch, commits only `research/`).
- Added `docs/SELF_IMPROVEMENT.md`, `.github/workflows/self-improve-gate.yml`, `scripts/check-protected-paths.sh` (guard executed from the base branch), `self-improve/state.json` (attempt/cycle budgets).
- Added `scripts/secret-scan.sh` with tree / staged / explicit-file modes, and `docs/KNOWLEDGE_IN_GIT.md` (memory and skills in git, secret policy, restore after a dead Codespace).
- `setup.sh` now creates `agent-workspace/` and points `agents.defaults.workspace` at it.
- **Corrected a factual error from 0.2.0:** OpenClaw has 100 published advisories (52 high / 43 medium / 5 low, all patched, 1 in the last 30 days), not 14 — the earlier figure came from a truncated fetch. Fixed in `docs/UPSTREAM_AUDIT.md` §1.6, `DECISION_RUNTIME.md`, `THREAT_MODEL.md` and `OPEN_QUESTIONS.md`.
- Executed here (real, not claimed): the collector ran against the GitHub API and produced `research/inbox/2026-12-11.md`; `check-protected-paths.sh` was tested with safe, protected and nested-protected inputs (exit 0 / 10 / 10); `secret-scan.sh` caught planted Google-key and Telegram-token shapes and passed a clean tree; both workflows parse as YAML.

## 0.3.0 — 2026-12-11 (Codespaces delivery kit)

- Added `.devcontainer/devcontainer.json` (Node 24 image, Docker-in-Docker feature, 2 CPU / 8 GB host requirements), `.devcontainer/preflight.sh` and the single setup script `.devcontainer/setup.sh`.
- Added `docs/CODESPACES_SETUP.md`: exact commands, per-step official sources, secrets checklist, and the two items that are not documented upstream (flagged, not hidden).
- Setup pins `openclaw@2026.12.8`, sets `gateway.mode=local`, `gateway.bind=loopback`, sandbox `all`/`docker`/`agent`/`rw`, disables update checks and telemetry, builds the sandbox image that OpenClaw does not ship prebuilt, and verifies with `doctor`, `sandbox explain` and `security audit`.
- Verified here: the preflight guard fails closed on Node 22.23.5 with actionable remediation; both scripts pass `bash -n`; the image tag and the docker-in-docker feature id exist. Not verified: the install itself and everything downstream (no Node 24 / Docker in this environment).
- Added `.gitignore` for state, logs and local env files.

## 0.2.0 — 2026-12-11 (design revision under v1.2)

- Re-read and applied `INSTINCT_AGENT_BUILDER_v1.2` (supersedes v1.1).
- **Reversed the v1.1 runtime decision.** New evidence: OpenClaw documents a fail-closed sandbox contract; Hermes fails the "confine untrusted code" veto by its own security policy. See `docs/DECISION_RUNTIME.md`.
- Added `docs/UPSTREAM_AUDIT.md` with fresh evidence for both candidates: commit SHAs, releases, licenses, install surfaces, footprint, security defaults, sandbox scope and all open security advisories.
- Added `docs/ADOPTION_OR_FORK_PLAN.md` (adopt, wrapper-only, no fork), `docs/THREAT_MODEL.md`, `docs/INSTALL_REVIEW.md`, `docs/OPERATIONS_UPGRADE_ROLLBACK.md`.
- Added the hardened baseline `config/openclaw.hardened.example.json5` (sandbox `all`, `host=sandbox`, telemetry off) and `.env.example` with names only.
- Recorded: final run machine UNKNOWN, workspace path UNKNOWN, owner's GitHub repo `instinct` (mohamed-romeo) unverified and a naming conflict.
- Environment re-verified: Ubuntu 22.04, 1 vCPU, 2 GB, Node 22.23.5 (below OpenClaw's 24.16 floor), no Docker/Podman, bwrap 0.6.1 working, temporary VM.
- Nothing installed, downloaded, built or executed from upstream. All acceptance tests `NOT RUN`.

## 0.1.0 — 2026-12-11 (v1.1 era, kept for history)

- Decision then: minimal custom harness. Superseded by 0.2.0.
