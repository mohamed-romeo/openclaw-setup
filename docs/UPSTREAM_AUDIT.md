# Upstream Runtime Audit — OpenClaw vs Hermes Agent

- Audit date: 2026-12-11, 21:20–21:25 UTC
- Method: official repositories, official docs, GitHub REST API and the npm registry. **No clone, no install, no installer execution** (owner rule for this phase).
- Requirement IDs: PR-01, PR-02, SEC-01…SEC-06, DEP-01, DEP-02 · Acceptance tests: AT-01, AT-08, AT-13, AT-21, AT-28
- Skill applied: `skills/runtime-evaluation.SKILL.md`

## 1. Candidate A — OpenClaw

### 1.1 Identity

| Field | Value | Source (accessed 2026-12-11) |
|---|---|---|
| Repository | https://github.com/openclaw/openclaw | GitHub |
| Default branch | `main` | `api.github.com/repos/openclaw/openclaw` |
| Head commit | `396d1eb4c0e46639fe9b3b4a3c84ab07ace01590`, committed 2026-12-11T21:00:01Z | `.../commits?per_page=1` |
| Latest stable release | tag `v2026.12.8`, published 2026-12-10T21:49:18Z | `.../releases?per_page=5` |
| Newest prerelease | `v2026.12.9-beta.3`, 2026-12-10T18:01:45Z (not for adoption) | same |
| License | MIT, "Copyright (c) 2026 OpenClaw Foundation" | `raw.githubusercontent.com/openclaw/openclaw/main/LICENSE` |
| Package | npm `openclaw@2026.12.8`, `unpackedSize` 339,021,944 B (~323 MiB), 21,779 files, sha512 integrity + two registry signatures + SLSA provenance attestation | `registry.npmjs.org/openclaw/latest` |
| Engine | `node >=24.16.0 <25 || >=26.1.0`; README recommends 24.22.1+/26.12.1+ "for security" | package.json / registry |
| Repo size | 23,027,059 KB reported by the API (includes full history and platform assets; the installable package is the 323 MiB above) | API `size` |
| Activity | pushed 2026-12-11T20:21:11Z; 396,016 stars; 83,153 forks; 10,348 open issues | API |
| Governance | OpenClaw Foundation, an independent 501(c)(3); no paid tier or hosted service; OpenAI is a donor, not an owner | README |

### 1.2 Install surface

- One-line installers: `curl -fsSL https://openclaw.ai/install.sh | bash` (macOS/Linux/WSL2) and `iwr -useb https://openclaw.ai/install.ps1 | iex` (Windows). "It provisions a supported Node.js runtime when needed."
- Package path: `npm install -g openclaw@latest --allow-scripts=openclaw` (npm 12 / 11.16+; the flag is required because the package has lifecycle scripts).
- First run: `openclaw onboard --install-daemon` — **installs a background daemon**. That is a startup-persistence action and must be disclosed and approved (SEC-06, OPS-05).
- Development path is a pnpm workspace; plain `npm install` at the repo root is unsupported.

Assessment: two of the three paths execute a remote script or lifecycle script. Both are YELLOW and both must be reviewed line by line before execution. The `--allow-scripts` flag is a deliberate acknowledgement that install-time code runs.

### 1.3 Security defaults and sandbox scope (the decisive evidence)

From `docs.openclaw.ai/start/why-openclaw/the-trust-boundary` (accessed 2026-12-11):

- The Gateway "owns channel connections, config, credentials, and the control-plane API. It binds to loopback by default and refuses non-loopback binds without a working auth path."
- "Sandboxing is off by default. Out of the box, OpenClaw is a personal assistant for one trusted operator, and exec runs on the gateway host without prompts."
- `tools.exec.host` "resolves to the gateway host, a sandbox, or a paired node. **While a sandbox runtime is active, per-call escapes to the host are rejected. An explicit `host=sandbox` with no runtime configured fails instead of silently running on the host.**"
- Backends: Docker and Podman, SSH, OpenShell, and `crabbox`. "The default Docker and Podman profile has no network, a read-only root, all capabilities dropped, and a non-root user."
- Sandbox bind mounts "are validated twice, once on the normalized path and again after resolving through the deepest existing ancestor, so symlink-based bypass attempts are rejected. The deny-list of credential and system paths cannot be disabled."
- Verification commands exist: `openclaw sandbox explain` (prints the effective execution posture) and `openclaw security audit` (flags drift with stable check IDs).

From `docs.openclaw.ai/gateway/sandboxing/modes-scope-and-backend`: mode default `off` (values `off`/`non-main`/`all`), scope default `agent`, backend default `docker`; a role policy of `sandbox: "required"` cannot be bypassed even by an administrator, and "unavailable backends block execution".

From `docs.openclaw.ai/gateway/security`: "OpenClaw ships with conservative defaults. On a regular host install the Gateway binds to loopback; most chat channels answer an unknown DM sender with a pairing code instead of processing the message; and group access is allowlisted, usually behind a mention gate." One documented exception: "container images default to an exposed bind (pair that with auth)".

This is the strongest single fact in the audit: **the sandbox contract fails closed.** That is exactly the property our security requirements demand, and it is stronger than a terminal-only sandbox.

### 1.4 Privacy defaults — a finding that needs a config change

README, quoted: "The daily update check is on by default. The Foundation's update service records version and platform details and derives approximate location from the request. Anonymous feature statistics are opt-in. Identifier-free installation counts and update outcomes can be reported without feature opt-in... Set `update.checkOnStart: false` to stop Gateway update telemetry and automatic updates."

Our privacy requirement is no telemetry by default (SEC-04). Therefore the adopted configuration must set `update.checkOnStart: false`; this is a mandatory hardening step, not an optional preference. Automatic updates are also undesirable for a pinned deployment (OPS-02).

### 1.5 Capability map

| Area | Evidence |
|---|---|
| Channels | 20+ documented: Discord, iMessage, Slack, Teams, Telegram, WhatsApp, Google Chat, Signal and more; pairing and allowlists; group mention gate |
| Gateway / control plane | loopback by default, operator roles (`operator.admin` etc.), rate limits, session isolation per channel+sender+conversation |
| Providers | models and harnesses are plugins ("Claude, Codex, local models are plugins you can swap"); hosted and local providers |
| Tools / plugins | plugin SDK, ClawHub registry, MCP support, typed tool contracts, per-agent tool policy (`openclaw policy`) |
| Memory | "Memory Core": plain files + one SQLite index; tiers (instructions, curated core, episodic, prospective, review); **provenance classes** `owner` / `agent` / `untrusted` / `system`; supersession keys; promotion gates; no hidden state; recall is budgeted |
| Skills | `SKILL.md` + YAML frontmatter, precedence-ordered sources, "Skill Workshop" with change history and undo, ClawHub community skills |
| Scheduler / subagents | scheduled jobs, goals, subagents documented in the product surface |
| Browser | browser control with a documented SSRF policy ("Browser control risks"), relay authentication |
| Files / exec | root-bounded file access with atomic writes and archive-extraction helpers; `tools.exec.host` routing |
| Observability | structured events, security audit with stable check IDs, Postgres/SQLite state with schema versions |

### 1.6 Security advisories (corrected count)

**Correction:** an earlier pass of this audit reported 14 advisories. That number came from a truncated page fetch. The GitHub API with `per_page=100` returns **100 published advisories** for `openclaw/openclaw` on 2026-12-11:

- Severity: **52 high, 43 medium, 5 low** (104 vulnerability entries across those 100 advisories).
- Published range: **2026-06-30 → 2026-11-19**.
- **Every one of them lists a patched version** (`patched_versions` is empty for zero advisories).
- Only **1** was published in the last 30 days (since 2026-11-11), severity high.

Reading: this is a young project with a very large surface (20+ channels, plugins, MCP, browser, sandbox, device nodes) that went through heavy security review in June and September 2026 and patched everything it published. That is a good sign for response speed and a warning about churn in exactly the areas we depend on (exec approvals, sandbox mounts, owner authorization).

The table below keeps the advisories that matter most to this deployment; it is not the full 100.

| GHSA | Severity | Published | Summary | Patched in |
|---|---|---|---|---|
| GHSA-pw3x-g8v8-fvj2 | high | 2026-11-19 | delegation could skip approval for restricted agents | 2026.10.33 / 2026.11.4 |
| GHSA-62qm-6fjj-6g23 | high | 2026-09-11 | "Dreaming" could widen restricted sender authority | 2026.8.1 |
| GHSA-3mq7-q27j-mq7q | high | 2026-09-11 | exec approvals could outlive their reviewed working directory | 2026.8.1 |
| GHSA-9m4p-cqp4-jppq | high | 2026-09-11 | WhatsApp login tool could reach non-owner turns | 2026.8.1 |
| GHSA-5rx7-34fw-64qg | medium | 2026-09-11 | Unicode fallback could escape `workspaceOnly` roots | 2026.8.1 |
| GHSA-7jfq-rmfm-29wp | medium | 2026-09-11 | file-transfer approvals could widen durable authority | 2026.8.1 |
| GHSA-vhpg-cq3w-v8p9 | medium | 2026-09-11 | OpenAI-compatible transport could send provider credentials to the wrong endpoint | 2026.8.1 |
| GHSA-v7hh-7676-rg67 | medium | 2026-09-11 | Slack file downloads could miss conversation authorization | 2026.8.1 |
| GHSA-5j57-84cx-r295 | medium | 2026-09-11 | iOS deep-link logs could expose unattended credentials | 2026.8.11 |
| GHSA-m78m-7h3q-q938 | medium | 2026-09-11 | browser relay auth could exhaust shared pending capacity | 2026.8.2 |
| GHSA-rx8p-qcpv-c7vr | medium | 2026-09-11 | Prometheus diagnostics could omit `operator.read` enforcement | 2026.9.3 |
| GHSA-xvwp-wmh2-fq48 | medium | 2026-09-11 | Discord asset uploads could skip sender media policy | 2026.9.3 |
| GHSA-g24w-m94m-59qc | low | 2026-09-11 | webhook TaskFlow cancellation could target unrelated sessions | 2026.8.1 |
| GHSA-fphf-69cp-h5xw | medium | 2026-09-11 | structured attachments could hide unvalidated host paths | listed (corrected: the earlier "no patched version" note came from a truncated fetch) |

Reading of this table: 13 of 14 are patched; the advisories cluster in exactly the areas we care about (approval widening, path-root escape, credential routing), which is normal for a project of this age and size but means **the pinned version must be at or above `2026.12.8`** and the upgrade cadence must be real. One advisory has no published patched version, so its status must be checked in the release notes before adoption and re-checked at install time.

### 1.7 Veto evaluation (v1.2 §5)

| # | Hard veto | Result | Evidence |
|---|---|---|---|
| 1 | Cannot prevent unknown remote senders from invoking owner tools | **PASS** | DM pairing by default, allowlists, group mention gate, operator roles; `AT-08`/`AT-21` must still prove it |
| 2 | Cannot disable host-level execution or confine untrusted code | **PASS with a condition** | sandbox mode `all` + docker/podman backend; host escapes rejected while a sandbox is active; `host=sandbox` fails closed; credential deny-list not disableable. Condition: the host must provide Docker/Podman (Codespaces does; this audit VM does not, where execution is correctly *blocked*, not degraded) |
| 3 | Cannot protect secrets from prompts, logs, channel exposure | **PARTIAL** | SecretRefs, a dedicated "Secrets, storage and logs" guide, redaction; not verifiable without running (`AT-11`) |
| 4 | Cannot stop/cancel active work or child processes | **UNKNOWN** | not documented as a guarantee in what was read; `AT-14` must prove it |
| 5 | License/dependency obligations cannot be met | **PASS with obligations** | MIT; 21,779 files and a large dependency tree need a third-party notice inventory |
| 6 | Requires public exposure without auth/pairing | **PASS** | loopback default, refuses non-loopback bind without an auth path; container images are the documented exception and must be handled (`AT-28`) |
| 7 | Cannot be pinned and upgraded safely | **PASS with process** | tagged releases, npm integrity + provenance, schema versions in package metadata; `AT-25` |

No veto is a FAIL. Two are PARTIAL/UNKNOWN and are carried as conditions.

## 2. Candidate B — Hermes Agent

### 2.1 Identity (re-verified today)

| Field | Value | Source |
|---|---|---|
| Head commit | `bbc3fbe4eff6b2edb5716ed908f6182d6b297a9d` (2026-12-11T06:09:42Z) | `api.github.com/repos/NousResearch/hermes-agent/commits?per_page=1` |
| Latest release (list) | **`v1.0.2`**, published 2026-12-11T08:05:57Z; `v1.0.1` the same day | `.../releases?per_page=5` |
| Latest release (endpoint) | `v2026.8.31` ("v0.21.0"), published 2026-08-31 | `.../releases/latest` |
| License | MIT + "Third-Party Credentials and Fork Notice" (no reuse of Nous' Google OAuth client ID) | `raw.../main/LICENSE` |
| Footprint | repo `size` 1,690,862 KB; install script provisions Python 3.14, Node, pnpm, ripgrep, FFmpeg | README / API |
| Activity | pushed 2026-12-11T20:13:08Z; 270,656 stars; 55,354 open issues | API |

**Finding F-H1:** `releases/latest` returned `v2026.8.31` while the releases list shows `v1.0.2` published the same morning. The two endpoints disagree; anyone pinning from `releases/latest` would install a months-old build with known advisories. Recorded, unresolved.

**Finding F-H2:** three releases in one day (`v1.0.0`, `v1.0.1`, `v1.0.2`) plus canary builds. Fast-moving is good for fixes and bad for a pinned personal deployment.

### 2.2 Security posture

Quoted from `github.com/NousResearch/hermes-agent/security` (accessed 2026-12-11):

- "The only security boundary against an adversarial LLM is the operating system. Nothing inside the agent process constitutes containment."
- Under terminal-backend isolation, file tools route through the backend, but "everything the agent does in its own Python process" is not confined: "the code-execution tool (spawned as a host subprocess), MCP subprocesses ..., plugin loading, hook dispatch, and skill loading".
- Whole-process wrapping is supported only via "its own Docker image and Compose setup" or "NVIDIA OpenShell".
- Plugins "run with full agent privileges"; skills "execute arbitrary Python at import time"; the approval gate is "a denylist over shell strings"; redaction is a heuristic.

**Finding F-H3 (documentation conflict):** the tools docs say the Docker backend routes "every terminal, file, and `execute_code` call" through `docker exec`; the security policy says `execute_code` is a host subprocess that terminal isolation does not confine. Unresolved without source inspection.

### 2.3 Open security advisories (3)

| GHSA | Severity | Published | Summary | Patched in |
|---|---|---|---|---|
| GHSA-8hwc-9vw4-p6q9 | high | 2026-12-02 | messaging gateway: any allowed chat user could run host shell commands through `/goal gate add` | 0.21.1 |
| GHSA-p22p-9ph6-gmrh | high | 2026-11-19 | Desktop screen env file from the terminal backend sets arbitrary env vars for agent-machine processes | 0.23.2 |
| GHSA-rfch-f32v-386j | medium | 2026-12-07 | plugin enable-gate bypass: a plugin installed with `--no-enable` executes by declaring an enabled plugin's name (incomplete fix of GHSA-mcfc-hp25-cjv7) | 0.23.4 |

The first is the exact failure class our veto 1 exists for (a chat user reaching host shell). The third shows a fix that was itself incomplete. Both are patched, but they describe a system where the *default* posture is host execution with in-process screening.

### 2.4 Veto evaluation

| # | Veto | Result | Evidence |
|---|---|---|---|
| 1 | Unknown senders cannot invoke owner tools | PARTIAL | adapters require allowlists and the policy says fail-open is a bug; a 2026-12-02 advisory was exactly a gateway→host-shell path |
| 2 | Host execution can be disabled / untrusted code confined | **FAIL** | code execution, MCP, plugins, hooks and skills run in the agent process; whole-process needs its Docker image or OpenShell |
| 3 | Secrets protected | PARTIAL | env scrubbing documented; in-process components can read memory, by the project's own statement |
| 4 | Stop/cancel | UNKNOWN | not guaranteed in docs |
| 5 | License | PASS with conditions | MIT + no OAuth client reuse |
| 6 | No public exposure without auth | PARTIAL | network adapters require allowlists; editor/IPC surfaces rely on OS permissions |
| 7 | Pin and upgrade safely | PARTIAL | F-H1 stale `releases/latest`; three releases in a day; curl-pipe installer provisions toolchains |

Result: **FAIL on veto 2.** Rejected as primary runtime.

## 3. Comparison summary

| Dimension | OpenClaw | Hermes |
|---|---|---|
| Primary posture | Gateway control plane + opt-in sandbox that fails closed | Personal agent + terminal backends; in-process code paths |
| Sandbox contract | `host=sandbox` fails closed; escapes rejected while sandbox active; binds double-validated; credential deny-list fixed | terminal-only isolation documented as insufficient by the vendor itself |
| Default exposure | loopback bind, DM pairing, group allowlist | allowlist-required adapters, more surfaces |
| Channels | 20+ | broad |
| Memory | tiered + provenance classes + supersession + promotion gates | persistent memory, session search, self-improving skills |
| Skills | `SKILL.md`, precedence, Workshop undo, ClawHub | skills execute Python at import |
| Footprint | 323 MiB package, 21.8k files, Node 24/26 | ~1.6 GB repo, Python 3.14 + Node + pnpm + FFmpeg |
| Advisories | 100 (52 high / 43 medium / 5 low), all patched, 1 in the last 30 days | 3 (2 high), all patched, one an incomplete fix |
| License | MIT (Foundation) | MIT + credential notice |
| Privacy default | update telemetry **on** (disable with `update.checkOnStart: false`) | not assessed in detail |

## 4. What was not verified (and cannot be, in this phase)

No code was read, so every claim about *where* a code path executes is documentary. No installer was inspected line by line. No runtime was started, so stop/cancel, secret redaction, sandbox effectiveness and channel pairing are `NOT VERIFIED`. The next gate (`docs/INSTALL_REVIEW.md`) exists to close exactly these gaps before any install.

## 5. Sources (all accessed 2026-12-11)

- OpenClaw repository and README: https://github.com/openclaw/openclaw
- OpenClaw API metadata / head commit / releases: `https://api.github.com/repos/openclaw/openclaw`, `.../commits?per_page=1`, `.../releases?per_page=5`
- OpenClaw license: https://raw.githubusercontent.com/openclaw/openclaw/main/LICENSE
- OpenClaw package: https://registry.npmjs.org/openclaw/latest
- OpenClaw security: https://docs.openclaw.ai/gateway/security
- OpenClaw trust boundary: https://docs.openclaw.ai/start/why-openclaw/the-trust-boundary
- OpenClaw sandbox modes: https://docs.openclaw.ai/gateway/sandboxing/modes-scope-and-backend
- OpenClaw memory: https://docs.openclaw.ai/concepts/memory-architecture
- OpenClaw skills: https://docs.openclaw.ai/skills
- OpenClaw advisories: `https://api.github.com/repos/openclaw/openclaw/security-advisories`
- Hermes repository: https://github.com/NousResearch/hermes-agent
- Hermes security policy: https://github.com/NousResearch/hermes-agent/security
- Hermes tools docs: https://hermes-agent.nousresearch.com/docs/user-guide/features/tools
- Hermes advisories: `https://api.github.com/repos/NousResearch/hermes-agent/security-advisories`
- Hermes releases: `https://api.github.com/repos/NousResearch/hermes-agent/releases?per_page=5` and `.../releases/latest`
