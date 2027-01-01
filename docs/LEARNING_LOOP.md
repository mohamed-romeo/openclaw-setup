# Learning Loop — how the agent learns from the web and from GitHub

- Document ID: LEARN-1.0
- Status: design + runnable collector; the agent-side stages are not executed yet
- Requirement IDs: MEM-01…MEM-04, PR-04, OPS-03 · Tests: AT-16…AT-20
- Owner's request this answers: "it should learn from the internet and keep working on GitHub on the skills, learning from them or from the projects" (his words, translated)

## 1. What "learning" means here — and what it does not

| It is | It is not |
|---|---|
| Notes with citations, written to files | Fine-tuning or weight changes |
| Memory items with provenance | A transcript dump |
| Skill **proposals** that a human promotes | The agent rewriting its own policy |
| Versioned, reversible changes in git | Silent self-modification |

A skill is **instructions, not permission**. OpenClaw's own docs describe skills as "markdown instruction files that teach the agent how and when to use tools" (`docs.openclaw.ai/skills`). Installing or enabling one changes what the agent knows, never what it is allowed to do: the Gateway's tool policy and sandbox still decide every call.

## 2. The four surfaces

| Surface | Path in this repo | Written by | Committed? |
|---|---|---|---|
| Research inbox | `research/inbox/YYYY-MM-DD.md` | the workflow, deterministically | yes |
| Triage notes | `research/triage/<slug>.md` | the agent, in the Codespace | yes |
| Skill proposals | `skills-proposals/<slug>/SKILL.md` | the agent | yes |
| Enabled skills + memory | `agent-workspace/skills/`, `agent-workspace/MEMORY.md`, `agent-workspace/memory/` | the agent, gated | yes |

The agent's workspace is pointed at this repo so that everything durable is a git object (see `docs/KNOWLEDGE_IN_GIT.md`).

## 3. The loop

```text
   ┌─ 0. WATCH ────────────────────────────────────────────────┐
   │  knowledge/watchlist.json: repos, doc pages, skill topics │
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 1. COLLECT (GitHub Actions, no model, no key) ───────────┐
   │  scripts/research-round.sh → research/inbox/<date>.md     │
   │  diffs against research/state.json (last seen SHA/tag)    │
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 2. TRIAGE (agent in the Codespace) ──────────────────────┐
   │  read the inbox, fetch the primary sources, verify claims │
   │  → research/triage/<slug>.md  (what changed, why it matters)│
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 3. PROPOSE ──────────────────────────────────────────────┐
   │  skills-proposals/<slug>/SKILL.md  (frontmatter: status:   │
   │  draft, sources, risk notes, tests to run)                 │
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 4. QUARANTINE → REVIEW → TEST (agent, sandboxed) ────────┐
   │  read the skill's scripts, run fixtures in the sandbox,    │
   │  record evidence; status: quarantined → reviewed → tested  │
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 5. APPROVE (owner only) ─────────────────────────────────┐
   │  status: approved; the owner says yes to this exact skill  │
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 6. ENABLE ───────────────────────────────────────────────┐
   │  copy to agent-workspace/skills/<slug>/ ; commit = version │
   └───────────────────────────┬───────────────────────────────┘
                               v
   ┌─ 7. MONITOR → DEPRECATE / REVOKE ─────────────────────────┐
   │  regression or a new advisory → status: revoked, revert    │
   └───────────────────────────────────────────────────────────┘
```

## 4. Stage by stage

### Stage 0 — watch list

`knowledge/watchlist.json` holds the repos, doc pages and skill topics. Adding a repo is a one-line change; nothing else needs editing.

### Stage 1 — collect (the only automated stage)

Run by `.github/workflows/learning-loop.yml` (schedule + manual dispatch). It calls `scripts/research-round.sh`, which:

- reads each repo's metadata, latest commit, latest release and advisory count from the GitHub REST API;
- compares with `research/state.json` and writes only what changed into `research/inbox/<UTC date>.md`, with a link for every item;
- checks that each watched page still answers (HTTP status);
- writes `state.json` back so the next run has a baseline.

It calls **no model** and needs **no API key**. That is deliberate: the automated part must be boring and cheap; judgment belongs to the agent, where it can be reviewed.

### Stage 2 — triage (agent)

In the Codespace, the agent reads `research/inbox/<date>.md` and, for each item that matters, opens the primary source (the release notes, the diff, the doc page) and writes `research/triage/<slug>.md` containing: what changed, why it matters to this deployment, what it would cost to adopt, and a citation per claim.

### Stage 3 — propose a skill

A proposal is a directory under `skills-proposals/` with a `SKILL.md`:

```markdown
---
name: <slug>
version: 0.1.0
status: draft            # draft | quarantined | reviewed | tested | approved | enabled | deprecated | revoked
source: https://...      # where the idea came from
sources_accessed: 2026-12-11
risk: green              # green | yellow | red — what the skill would touch
requires_tools: [read, exec]
---

# Goal
# When to use / when not to use
# Inputs and preconditions
# Procedure
# Verification (how we know it worked)
# Failure modes
# Security notes      <- must state what it cannot do
# Tests to run
# Changelog
```

### Stage 4 — quarantine, review, test

- **Quarantined** the moment it lands. Nothing in `skills-proposals/` is loadable by the runtime — it is not in a skills directory, so OpenClaw never sees it.
- **Reviewed**: the agent reads every script and command in the proposal and records what it does. Anything that downloads, installs, or reaches the network is called out explicitly.
- **Tested**: run the proposal's procedure in the sandbox against a disposable fixture; capture the evidence path.

### Stage 5 — approve (owner)

The owner approves **this exact skill at this exact version**. Approval is not "yes to skills in general". A changed procedure is a new version and needs a new approval.

### Stage 6 — enable

Copy the directory into `agent-workspace/skills/<slug>/`. OpenClaw loads workspace skills at the highest precedence (`docs.openclaw.ai/skills`: "Workspace skills — `/skills`"). The git commit that adds it **is** the version record; the commit SHA is the skill's version pointer.

### Stage 7 — deprecate / revoke

`status: revoked` in the proposal + deletion of the enabled copy + a commit. Revocation is immediate and does not need approval (it only removes capability). Then re-run the relevant acceptance tests.

## 5. Skill lifecycle rules

| Transition | Who may do it | Evidence required |
|---|---|---|
| draft → quarantined | agent | the file exists in `skills-proposals/` |
| quarantined → reviewed | agent | a review note listing every command and side effect |
| reviewed → tested | agent | a test log path in `research/evidence/` |
| tested → approved | **owner only** | the owner's explicit yes for this version |
| approved → enabled | agent | commit adding `agent-workspace/skills/<slug>/` |
| any → revoked | agent or owner | reason + regression test |

Hard rule: **a skill cannot grant a permission, change a risk class, disable a check, edit this document, or touch the sandbox configuration.** If a proposal needs a new capability, that is a separate configuration change with its own approval.

## 6. Citation format

Every claim the agent keeps must carry: the URL, the access date (`YYYY-MM-DD`), and — for repository content — the commit SHA. Example:

> OpenClaw's sandbox defaults to `off`; `agents.defaults.sandbox.mode` accepts `off | non-main | all`.
> Source: https://docs.openclaw.ai/gateway/config-agents/sandbox (accessed 2026-12-11).

A note without a citation is a hypothesis and is labelled as one.

## 7. What the agent does with a triage note

Three outcomes only:

1. **Nothing** — noted and closed (most common; that is healthy).
2. **Memory update** — a durable fact worth keeping, written with provenance.
3. **Skill proposal** — a procedure worth repeating, which enters stage 3.

There is no fourth outcome where the agent changes its own policy.

## 8. If an LLM step is ever added to the workflow

Not in this version. If it is added:

- the key goes in a **repository secret** (`Settings → Secrets and variables → Actions`), never in the YAML;
- the step must be optional: if the secret is absent, the workflow still completes and only collects;
- the step must not print the response headers or any request body containing the key;
- the model's output is written as a **proposal**, never as an enabled skill.

## 9. Free-tier limits, stated plainly

| Limit | Value | Consequence |
|---|---|---|
| Actions, public repo | standard runners free | the loop is free |
| Actions, private repo | included compute $12/month on GitHub Free ≈ 2,000 min at $0.006/min (docs.github.com billing page, 2026-12-11) | a 2-minute daily job ≈ 60 min/month — fine |
| Schedule interval | minimum 5 minutes; runs on the default branch | daily is plenty |
| Scheduled workflow disable | **public repos: auto-disabled after 60 days with no repository activity** | the loop stops silently if the repo goes quiet — a monthly manual `workflow_dispatch` or any commit keeps it alive |
| `GITHUB_TOKEN` | 1,000 requests/hour per repository | the collector uses ~4 requests per repo; no risk |
| Unauthenticated API | 60 requests/hour | only matters when running the script locally without a token |
| Codespace | 60 h/month free, 180 h/month for verified students | the agent's stages 2–6 happen there; long sessions burn quota |
| Artifact storage | 500 MB on GitHub Free | we commit text only, no artifacts |

## 10. What will not work on the free tier

- An always-on agent: the Codespace sleeps, and Actions jobs are capped. The loop is a daily batch, not a live service.
- A public repo with secrets in it: the collector's output is committed, so anything sensitive in the inbox becomes public. Keep the repo private if it will ever hold project notes.
- More than a few watched repos with unauthenticated local runs (60 req/hour).
- Running the full OpenClaw runtime inside Actions: the package is ~323 MB unpacked and the job would need a provider key. Do the thinking in the Codespace instead.

## 11. Sources (accessed 2026-12-11)

- OpenClaw skills and precedence: https://docs.openclaw.ai/skills
- OpenClaw memory tiers and provenance: https://docs.openclaw.ai/concepts/memory-architecture
- OpenClaw sandbox config: https://docs.openclaw.ai/gateway/config-agents/sandbox
- Agent Skills open format: https://agentskills.io/
- ClawHub registry: https://clawhub.ai/
- GitHub Actions billing and included usage: https://docs.github.com/en/billing/concepts/product-billing/github-actions
- Workflow syntax (`on.schedule`, 5-minute minimum, default branch): https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax
- Scheduled workflow auto-disable after 60 days (public repos): https://docs.github.com/en/actions/how-tos/manage-workflow-runs/disable-and-enable-workflows
- `GITHUB_TOKEN` and its limits: https://docs.github.com/en/actions/concepts/security/github_token and https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api

## 12. The Romeo Hub seed (2026-12-12)

**What Romeo Hub is.** `https://romeohub.pages.dev/` is a catalog page that lists repos as cards. It is a JavaScript single-page app: fetching the URL returns the shell of the page, not the list, so a plain read gets you nothing. The catalog was recovered from the app's own bundle (`/assets/index-DpKtDkRC.js`), which carries the repo entries as data. Read that way: **156 unique `owner/repo` entries**.

**What was seeded.** `knowledge/watchlist.json` now holds **35** of those 156. Each entry has `repo`, `category` (agents / vibe / …), `stars_at_seed`, `discovered_via: https://romeohub.pages.dev/`, `source: https://github.com/<repo>`, and a one-line `why`.

**Why 35 and not 156.** Three reasons, one of them an estimate:

1. Cost per run: the collector makes about 4 GitHub API calls per repo, so 35 repos is roughly 140 calls — well inside `GITHUB_TOKEN`'s 1,000 requests/hour per repository. 156 repos is still inside it, but leaves little headroom if the collector grows.
2. Triage is the real cost: the agent reads a note per repo per run. 156 repos of largely overlapping "agents" content is noise the owner would stop reading. *(This is an estimate, not a measurement.)*
3. The list is meant to be edited by Mohamed, not frozen. The cap is a starting budget, not a limit.

**How to change it.** Edit `knowledge/watchlist.json` directly; the collector walks the `repos` array and `max_repos` is informational. Adding a repo costs one entry; removing one costs a deletion. The full 156-entry extraction is not committed — re-extract it from the bundle if you want it.

**Baseline, so the first run is not 35 "new" repos.** `research/state.json` was filled with each watched repo's current head commit. Result: **26 of 35 filled, 9 failed** on the unauthenticated API — one transient GitHub error and eight `API rate limit exceeded` from the shared IP (60 requests/hour unauthenticated). Those nine are left empty on purpose: the first Actions run, with `GITHUB_TOKEN`, fills them and reports them once as new. That gap is also the concrete argument for running the collector in Actions instead of locally — the token is the difference between 60 and 1,000 requests an hour.

**Field honesty.** `pushed_at` holds the latest commit's committer date from `api.github.com/repos/<repo>/commits?per_page=1`, recorded next to `pushed_at_source` so nobody later mistakes it for GitHub's own `pushed_at`.

**Source (accessed 2026-12-12):** https://romeohub.pages.dev/ (shell) and its bundle `/assets/index-DpKtDkRC.js` (the data).
