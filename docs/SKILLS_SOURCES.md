# Skills Sources — where the agent's skills come from, and which ones are safe to take

- Document ID: SKILL-SRC-1.0
- Status: audit only. **Nothing installed. Nothing executed.** No skill folder has been downloaded into this repo.
- Requirement IDs: MEM-02 (skills as versioned text), PR-04 (learning loop inputs), SEC-05 (no silent capability growth) · Tests: AT-16, AT-21 (new)
- Owner's question this answers: "the skills on GitHub - how do I get them and which ones are worth it?" (his words, translated)
- Audit date: 2026-12-12 (Africa/Cairo). Every claim below has a link and an access date in §9.

## 1. The standard: what a skill actually is

Agent Skills is an open, published format. A skill is a folder with a required `SKILL.md` holding metadata (`name` and `description` at minimum) plus instructions; it may also carry `scripts/` (executable code), `references/` (documentation) and `assets/` (templates). Agents load them by *progressive disclosure*: only name + description at startup, the full `SKILL.md` when a task matches, and the bundled code or referenced files only if the instructions call for them.

Source: https://agentskills.io/ (accessed 2026-12-12).

That structure is the whole security problem in one sentence: **a skill can carry executable code, and the agent decides to run it based on a description it read.** So the description is the attack surface, and the scripts are the payload.

## 2. How a skill gets in (the only route we will use)

OpenClaw ships a skills CLI with the actions we need: `search`, `install`, `update`, `verify`, `list`, `info`, `check`, `lint` (plus a workshop flow for local drafts). `verify` exists specifically for ClawHub skills, and `info`/`check` are read-only.

Source: https://docs.openclaw.ai/cli/skills (accessed 2026-12-12).

The rule from `docs/LEARNING_LOOP.md` §1 still governs: **a skill is instructions, not permission.** Installing one changes what the agent knows, never what it may do. The Gateway tool policy and the sandbox decide every call, and no skill, however authoritative it reads, may widen either.

## 3. ClawHub's own audit vocabulary (read this before trusting a badge)

ClawHub publishes a per-release audit. The status tells you how to react:

| Status | Meaning (ClawHub's wording) |
|---|---|
| Pass | No visible issue above low risk was found. |
| Review | Read the findings before installing. The release may still be legitimate. |
| Warn | Use extra caution: a high-impact concern or warning signal. |
| Malicious | Do not install. |
| Pending | Audit not finished. |
| Error | Audit could not be completed. |

Separately, **risk level** (Low / Medium / High) describes blast radius: how much power the release has if used as intended. Status and risk level answer different questions ("what should I do?" vs "how much power is here?"), and the docs are explicit that a pass is a strong signal but **not a guarantee**.

Also relevant to us: ClawHub rejects any skill containing `.pyc`/`.pyo`/`.pyd` before its A.I.G scanner runs, because that scanner (v0.2.1) cannot inspect Python bytecode.

Source: https://docs.openclaw.ai/clawhub/security-audits (accessed 2026-12-12). Full per-skill audit page: `https://clawhub.ai/<owner>/skills/<slug>/security-audit`.

## 4. Method — how I actually read this registry

Being precise about method matters here, because a catalog that renders with JavaScript is easy to misreport as "read".

1. ClawHub's public API needs no auth: `GET https://clawhub.ai/api/v1/skills?limit=100&cursor=<nextCursor>`. Paged through 25 pages → **2,475 skill items** in one local dump. Fields include `ownerHandle`, `slug`, `summary`, `stats.downloads`, `latestVersion.{version,license}`, `metadata.{setup,os,systems}`.
2. The API's detail endpoints (`/api/v1/skills/<owner>/<slug>`, `/api/v1/skill/...`) return **404** — the JSON path to a SKILL.md body does not exist publicly.
3. The **HTML skill page is server-rendered**: `https://clawhub.ai/<owner>/<slug>` returns the full `SKILL.md` text plus version, last-updated date, license, audit badge and declared requirements. That is the route I used to read the shortlisted skills. (`https://clawhub.ai/skills/<owner>/<slug>` is a 404; the working shape is `/<owner>/<slug>` and `/<owner>/skills/<slug>`.)
4. Each skill's `/security-audit` page carries the human-readable verdict, which is often **stricter than the badge** — see Cite Holmes in §5.

What I did **not** do: install, download into the repo, or run any skill code. Every "scripts" note below comes from reading the skill text, not from executing it.

## 5. The shortlist, graded

Four candidates were read in full (their `SKILL.md` text) out of 2,475. Downloads are ClawHub's own counter.

| Skill | Owner/slug | Version | Last update | License | Badge | Audit verdict (their words, condensed) | Ships scripts? | External deps |
|---|---|---|---|---|---|---|---|---|
| ia-code-review | `iliaal/compound-eng-code-review` | 5.1.9 | Dec 6, 2026 | MIT-0 | Clean | "benign with medium confidence: scanners found a possible mismatch between the stated code-review purpose and a diagnostic capability, while two referenced sections were only partially analyzed" | No — prose + 4 referenced `.md` files | none |
| Cite Holmes | `docsor1212/cite-holmes` | 7.0.0 | Dec 11, 2026 | MIT-0 | Review | "ClawScan rates this ... **suspicious** because scanners report weaknesses that could let inaccurate references appear verified, alongside network safety and installation supply chain concerns" | **Yes** — `scripts/verify_refs.py`, `server.py`, `run_eval.py`, `netcheck.py`, `build_holdout.py`, `build_retraction_cache.py`, `selfcheck.py`, `run_tests.sh` | Python + network |
| agent-bom scan | `msaad00/agent-bom-scan` | 0.115.9 | Dec 7, 2026 | MIT-0 | Clean | "benign, but confidence is medium and Skillspector reported configuration-path references and external service endpoints ... elevated-privilege wording, and an undeclared provenance check" | No, but requires `pipx install agent-bom` | pipx package + external CVE services |
| Flixa Ship | `deniai/flixa-ship` | 0.12.7 | Dec 10, 2026 | MIT-0 | Clean | "benign ... confidence is medium because only half of the artifact received complete analysis: the skill manifest could not be parsed, a local reference was missing, and dependency inspection was not requested" | No | `flixa` CLI, and it prefers a specific model id |

Also rejected without a full read: `vince-winkintel/gitlab-cli-skills` (10,025 downloads, GitLab-specific — the owner's repo is on GitHub), and the long tail of high-download "web development" skills, which duplicate what the model already does and add no procedure we would rely on.

## 6. The three-way ranking

### Install now (1)

**`iliaal/compound-eng-code-review` v5.1.9** — the only candidate that is prose-only, dependency-free, MIT-0, and whose audit found nothing worse than a purpose/capability mismatch to eyeball. It is genuinely useful for this project: it forces spec-first review, explicit scope freezing, and a coverage ledger, which is exactly the discipline the owner has been demanding ("do not tell me a test passed if it did not run", translated). Before install, read the four files it references — `reviewer-trust-boundary.md`, `scope-and-mode-selection.md`, `scope-resolution.md`, `deep-review.md` — because the page only shows `SKILL.md` itself.

### After review (1)

**`deniai/flixa-ship` v0.12.7** — the workflow prose is sound (read `AGENTS.md`, keep unrelated working-tree changes, narrowest test first, report what was and was not verified) and it hard-codes a sensible permission boundary: stop and ask before deleting, resetting git, pushing, opening PRs, or touching credentials. But it is built around a vendor CLI (`flixa share`, `flixa ship --share`) and prefers one model id, so half of it is unusable here, and its audit admits only half the artifact was analyzed. Take the prose, skip the CLI, and say so in the commit.

### Rejected (2)

**`docsor1212/cite-holmes` v7.0.0** — this hurts, because its goal matches ours almost word for word (every claim graded 🟢/🟡/🔴, citations fetched this session, unreachable ≠ nonexistent, a search budget of ≤6 / ≤15). But its own audit verdict is "suspicious", specifically that the weaknesses "could let inaccurate references appear verified" — a tool that fakes verification is worse than no tool for a project whose whole selling point is honest evidence. It also ships eight scripts that would need reading line by line, and needs network access. Verdict: **do not install.** Take the *rules* from its SKILL.md as a written procedure in `docs/LEARNING_LOOP.md` if we want them; that costs nothing and runs no code.

**`msaad00/agent-bom-scan` v0.115.9** — requires `pipx install agent-bom`. That breaks the owner's zero-install rule on its own. Its audit also flags external vulnerability-data services and elevated-privilege wording. Verdict: **rejected on the install rule alone.**

## 7. Rules for any future skill install

1. **Nothing auto-installs.** A human says yes to a named skill at a named version.
2. **Prose-only by default.** If it ships `scripts/`, it does not go in until someone has read every script and the owner has said yes to running it.
3. **Read `SKILL.md` and every file it references**, in full, before the yes. The reference files are where the instructions the agent will actually follow live.
4. **Pin and record.** Add the skill with owner, slug, version, license, audit status and audit date to a lockfile (`skills.lock.json`, proposed) committed alongside the skill folder.
5. **Quarantine on arrival.** Land a new skill in a disabled state, run `openclaw skills info` + `check` on it, and only then enable it in the agent's config. Enabling is its own commit.
6. **A skill never grants permission.** No install may edit tool policy, sandbox mode, mounts, approvals, or secrets. If a skill says it needs one of those, that is a separate decision with the owner's name on it.
7. **Removal is one commit:** delete the folder, delete the lockfile entry. No leftover hooks.
8. **Skills are re-audited on update.** A new version is a new artifact; the old yes does not carry over.

## 8. What is still UNKNOWN

- **The sub-files of the top pick.** `reviewer-trust-boundary.md`, `scope-and-mode-selection.md`, `scope-resolution.md` and `deep-review.md` were not read; the ClawHub page does not render them.
- **No skill has been executed here.** "Clean" is ClawHub's scanner's opinion. We have run none of this code, so we have no evidence of our own.
- **Whether `openclaw skills install` needs a ClawHub login.** The docs list an auth page; I did not verify whether install works anonymously. UNKNOWN.
- **The "Requires: OpenClaw desktop app" badge** shows on every skill page. It may be a hard dependency or just the label on the install button. UNKNOWN — and it matters, because our target is a Codespace, not the desktop app.
- **2,471 of 2,475 skills were never read.** The shortlist came from keyword + download filters; a good skill with a bad description would have been missed.

## 9. Sources (accessed 2026-12-12 unless noted)

- Agent Skills format (folder layout, progressive disclosure): https://agentskills.io/
- OpenClaw skills CLI (`search`/`install`/`verify`/`info`/`check`/`lint`): https://docs.openclaw.ai/cli/skills
- ClawHub audit statuses, risk levels, A.I.G, `.pyc` rejection: https://docs.openclaw.ai/clawhub/security-audits
- ClawHub public skills API (no auth): https://clawhub.ai/api/v1/skills?limit=100
- Skill pages read in full: https://clawhub.ai/iliaal/compound-eng-code-review · https://clawhub.ai/docsor1212/cite-holmes · https://clawhub.ai/msaad00/agent-bom-scan · https://clawhub.ai/deniai/flixa-ship
- Their audit pages: `https://clawhub.ai/<owner>/skills/<slug>/security-audit` for each of the four above

## 10. Romeo Hub picks — backend and frontend (2026-12-12)

The owner asked for the best backend skill and the best frontend skill from Romeo Hub
(`https://romeohub.pages.dev/`, 156 repos in 9 categories). Method and result below, so the choice
can be re-checked instead of trusted.

### 10.1 Method

1. Read the catalog from the site's own JS bundle (`/assets/index-DpKtDkRC.js`) — the page is an SPA, so a
   plain fetch returns the shell. 156 entries with `owner/name`, category, stars and an Arabic description.

2. The catalog has no "backend" or "frontend" category, so the filter was **content, not category**: for each
   plausible repo, list its git tree and keep the ones that ship actual `SKILL.md` files.
   `anthropics/skills` (20), `mattpocock/skills` (40), `obra/superpowers` (15), `affaan-m/ecc` (1089),
   `e2e-inc/e2e` (17), `janestreet/agent_skills` (1).

3. Read the candidate `SKILL.md` files in full, then pick one per side against the owner's stack
   (Next/React, Arabic UI, clean interfaces) and against content quality rather than star count.

4. Star counts and dates were re-checked against `api.github.com` instead of trusting the catalog:
   `anthropics/skills` 207,102 ★, `affaan-m/ecc` 321,342 ★ — the catalog's numbers match the API, so the
   catalog is not stale on that field.

### 10.2 The picks

| Side | Skill | Source | Pinned at | License |
|---|---|---|---|---|
| Frontend | `frontend-design` | https://github.com/anthropics/skills/tree/c82f95bc9d46711013adb11f692bcd915f559ce0/skills/frontend-design | `c82f95bc` (2026-12-04) | Apache-2.0 (`LICENSE.txt`) |
| Backend | `backend-patterns` | https://github.com/affaan-m/ecc/tree/4adeee6732a12d1540f49a4d50a38ce8c97f9a53/.agents/skills/backend-patterns | `4adeee67` (2026-11-20) | MIT |

**Why `frontend-design`.** It is first-party, prose-only, and it does the thing the owner actually needs:
it forces a visual direction from the brief, then names the exact default treatments that make a page read
as generated (the warm-cream/serif/terracotta kit, the identical rounded-card SaaS grid, the all-caps
eyebrow above every heading, the `→` on every button). It also builds in a two-pass discipline — plan,
critique the plan against the brief, then code — and a quality floor (mobile, keyboard focus, reduced
motion). For a product whose differentiator is looking deliberate, that is more valuable than a component
library.

**Why `backend-patterns`.** It is the only candidate that is explicitly backend and matches the stack:
REST/GraphQL surface design, repository and service layers, N+1 and connection pooling, caching, validation
and error handling, middleware/auth/rate limits, with Next.js API routes named. `mattpocock/skills`
(`domain-modeling`, `tdd`, `code-review`) and `obra/superpowers` (`systematic-debugging`,
`verification-before-completion`) are excellent but they are engineering process, not backend.

### 10.3 What the trials proved, and what they did not

Both ran as `T-002` and `T-003` through `scripts/brain-trial.sh` with
`scripts/verify-skill-artifact.py` as the check: frontmatter and name, declared license, no executable
files, no network/destructive instruction, no secret shape, every local reference resolves, size limit, and
a per-skill rubric of required concepts. Both passed and are `active` in `skills/manifest.json` with the
trial recorded.

**What that does not prove:** that a model following the skill produces better UI or better backend code.
That is a behavioural trial and it needs the runtime and the sandbox, which is phase 2 of
`docs/BRAIN_ARCHITECTURE.md`. Saying "it passed" without that sentence would be the exact overclaim this
project exists to avoid.

### 10.4 Gaps recorded, not hidden

- **No Arabic or RTL guidance in either skill.** Both rubrics check for it as an advisory and both came back
  `no`. A repo-local supplement is needed before either is used for Arabic interfaces.

- **`backend-patterns` ships `agents/openai.yaml` with `allow_implicit_invocation: true`** — the skill can be
  invoked without being asked. Kept as-is and flagged; if implicit invocation turns out to be noisy, that
  file is the switch.

- **`anthropics/skills` has no repository-level license** (`api.github.com` returns `license: null`); the
  skill folder's own `LICENSE.txt` is Apache-2.0, which is what the manifest records.

- **Runners-up, for the record:** `affaan-m/ecc` → `frontend-patterns` (React/Next specifics, but a
  1,089-skill third-party collection), `mattpocock/skills` → `domain-modeling` (design-level, not backend),
  `obra/superpowers` → `test-driven-development` (process, not stack).
