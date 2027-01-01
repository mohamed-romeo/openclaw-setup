# Optional second harness — DeepSeek Harness (`dsh`) as a separate tool

- Document ID: OPT-DSH-1.0
- Status: optional experiment, **not part of the product**
- Requirement IDs: PR-01, SEC-05, SEC-11 · Tests: AT-01, AT-13
- Owner's request this answers: adding DeepSeek Harness as an extra tool alongside OpenClaw.

## 0. The one rule

`dsh` is a **standalone tool in its own directory**, with its own home, its own credentials and its own process. It is **not** the runtime, **not** a second agent loop inside the product, and **not** something the Personal Agent calls. v1.2 §2 forbids merging two runtimes into one loop; this document keeps them physically and logically apart.

If it is ever used for a task, the output is treated as **untrusted text** that the OpenClaw agent may read — never as instructions and never as a tool result.

## 1. What it is (verified 2026-12-11)

| Field | Value | Source |
|---|---|---|
| Repository | https://github.com/deepseek-ai/deepseek-harness | GitHub |
| Head commit at audit | `741a7ae1a55f760398cf93ae3fd9dbd97cb07e90` | `api.github.com/.../commits?per_page=1` |
| npm package | `@deepseek-ai/dsh` | registry |
| npm `latest` | **`0.2.2-rc.5`** (a release candidate) | `registry.npmjs.org/-/package/@deepseek-ai/dsh/dist-tags` |
| npm `alpha` | `0.3.0-alpha.1` | same |
| Engine requirement | **`node >=24.9.0`** | package `engines` in the registry document |
| Binary | `dsh` | package `bin` |
| License | MIT | README / GitHub API |
| Status | "developer preview ... THERE WILL BE COMPATIBILITY-BREAKING CHANGES" | README |

Note on your "Node 24.9+": confirmed — the published package declares `>=24.9.0`. Note also that even the `latest` dist-tag is a release candidate, and the repository's release branch already mentions `0.3.0-alpha.1`. There is no stable release to pin to.

## 2. Install (isolated, pinned)

The upstream README documents two paths: `npx @deepseek-ai/dsh web`, or clone + `pnpm install && pnpm run build && pnpm dsh web`. Neither keeps it out of your global npm prefix, so use a local prefix — standard npm behaviour, not an upstream-documented path:

```bash
mkdir -p ~/tools/dsh
npm install --prefix ~/tools/dsh @deepseek-ai/dsh@0.2.2-rc.5
~/tools/dsh/node_modules/.bin/dsh --version
```

Keep its state separate from OpenClaw's:

```bash
export DSH_HOME="$HOME/tools/dsh/home"     # the Harness home, its own profiles and plugins
mkdir -p "$DSH_HOME"
```

Do not put `~/tools/dsh/node_modules/.bin` on the global `PATH`. Call it by full path so nothing else picks it up by accident.

## 3. It needs a paid key — this cannot run on a zero budget

DeepSeek's API has no free tier: usage is deducted from a topped-up or granted balance ("the corresponding fees will be directly deducted from your topped-up balance or granted balance", https://api-docs.deepseek.com/quick_start/pricing, accessed 2026-12-11).

Concrete list prices for `deepseek-flash` (same page):

| | Off-peak | Peak |
|---|---|---|
| Input, cache miss, per 1M tokens | $0.15 | $0.30 |
| Output, per 1M tokens | $0.60 | $1.20 |

Peak hours are 01:00–04:00 and 06:00–10:00 UTC, Monday–Friday; off-peak is half price. So the cheapest realistic session costs cents, not zero — and it requires a card and a top-up. **That alone rules `dsh` out for the owner's current constraint.**

## 4. The vetoes, restated (why this is an experiment, not a candidate)

From the audit (`docs/UPSTREAM_AUDIT.md` §3) and the vendor's own words:

| Veto | Result | Evidence |
|---|---|---|
| All execution surfaces mappable | **FAIL** | "Everything is a plugin ... including the model adapter, the tool registry, the session log, and the agent loop itself"; "there is no privileged core". Every plugin can add a surface. |
| Proven confinement of every surface | **FAIL** | `SAFETY.md`: "It has not undergone a security audit and must not be treated as secure or production-ready"; "Sandboxing, approval prompts, and permission controls can reduce risk, but they do not guarantee isolation". |
| Pin and upgrade safely | **FAIL for now** | developer preview; `latest` is `0.2.2-rc.5`, `alpha` is `0.3.0-alpha.1`; breaking changes are announced as expected. |

Consequences in a Codespace, specifically:

- `dsh web` starts a **Web UI on 127.0.0.1:3080** and opens a browser. In Codespaces a forwarded port is a network path out; treat any forwarded `dsh` port as public exposure.
- It can **execute model-generated code and commands** and **load third-party plugins** (SAFETY.md). Without a proven sandbox, that is exactly what this project refuses to allow by default.
- It reads the network, processes, credentials and files it is given. Give it as little as possible.

## 5. If it is installed anyway: run it inside bwrap

The only boundary available on a machine without Docker is bubblewrap, and it is already used for OpenClaw's fallback worker. `scripts/run-dsh-sandboxed.sh` wraps `dsh` with: only `~/tools/dsh` writable, no home directory, network **on** (it must reach the API), a private `/tmp`, and `--die-with-parent`.

```bash
bash scripts/run-dsh-sandboxed.sh --version
bash scripts/run-dsh-sandboxed.sh web --no-open    # then do not forward the port
```

This is a mitigation, not a security claim: a userspace namespace is not a hypervisor, and it does not make the preview software safe.

## 6. Removing it in one step

```bash
pkill -f 'tools/dsh' 2>/dev/null || true
rm -rf "$HOME/tools/dsh"
```

That deletes the package, its home (`DSH_HOME` lives inside it), its config, plugins and any session data it wrote there. Verify:

```bash
command -v dsh || echo "dsh: gone"
ls "$HOME/tools/dsh" 2>/dev/null || echo "directory: gone"
```

Nothing else in the repo references it, so no other cleanup is needed. If a forwarded port was opened for it in Codespaces, close it in the Ports tab.

## 7. What it may be used for

Legitimate, low-risk uses that justify the experiment at all:

- comparing how a different harness structures plugins and sessions, as input to our own design;
- running a single, disposable prompt where the output is copied by hand.

What it may **not** be used for: anything with the owner's credentials, any channel, any scheduled job, any task where its output drives a tool call, or anything the product depends on.

## 8. Sources (accessed 2026-12-11)

- Repository and README (install paths, developer-preview banner): https://github.com/deepseek-ai/deepseek-harness
- `SAFETY.md` (no security audit, no isolation guarantee): https://github.com/deepseek-ai/deepseek-harness/blob/master/SAFETY.md
- Architecture ("everything is a plugin", no privileged core): https://github.com/deepseek-ai/deepseek-harness/blob/master/docs/architecture.md
- Package metadata, engines, dist-tags: https://registry.npmjs.org/@deepseek-ai/dsh/latest and https://registry.npmjs.org/-/package/@deepseek-ai/dsh/dist-tags
- DeepSeek API pricing (paid, no free tier): https://api-docs.deepseek.com/quick_start/pricing
