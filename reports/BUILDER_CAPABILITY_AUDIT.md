# Builder Capability Audit — v1.2 build phase

- Report ID: CAP-2.0
- Audit time: 2026-12-11 23:22 EET (21:22 UTC), re-verified after a sandbox restart
- Raw evidence: `reports/evidence/capability-probe.txt`.
- Rules followed: no installs, no downloads, no builds, no secrets read, no personal directories inspected, no package-manager installs.
- Requirement IDs: DEP-01, SEC-02, OPS-01 · Acceptance tests referenced: AT-01, AT-13, AT-14 (all `NOT RUN`)

## 1. Environment verdict

| Question | Answer | Evidence |
|---|---|---|
| What is this environment? | A temporary, single-tenant VM (kernel reports a `modal` host; PID 1 is a runtime supervisor, not init). **Not the owner's machine.** | `uname -sr` → `Linux 7.3.4`; `ps` PID 1 = `runch-agent`; no `/.dockerenv` |
| OS / arch | Ubuntu 22.04.5 LTS, x86_64 | `/etc/os-release` |
| CPU / RAM / disk | 1 vCPU, 1993 MB RAM, 497 GB free | `nproc`, `free -m`, `df -h` |
| User | `uid=1000(sandbox)`, unprivileged, `NoNewPrivs=1`, no seccomp filter | `id`, `/proc/self/status` |
| Escalation | `sudo` blocked by no-new-privs | `sudo -n true` |
| Container runtime | **none**: no docker, podman, nerdctl, buildah, runc, crun, nsjail, firejail | `command -v` sweep |
| Userspace sandbox | **bubblewrap 0.6.1 present and working** | wrap probe: `/home` and `/etc/shadow` absent inside, DNS/TCP dead, Python runs |
| cgroup control | cgroup v2 mounted, **not writable** → no per-tree CPU/memory/disk accounting | `mkdir /sys/fs/cgroup/...` → permission denied |
| Node | v22.23.5, npm 10.9.9, **no nvm/fnm/volta, no Node 24 or 26** | `node --version`, `command -v` |
| Python / git / sqlite | 3.10.12 / 2.34.1 / 3.37.2 | version commands |
| Network | outbound HTTPS works (`registry.npmjs.org` → 200) | `curl -w %{http_code}` |
| Browser | `google-chrome 157` binary present, no display, not launched | `command -v`, `--version` |
| Durability | none. The sandbox restarted once during this work and shell state was lost; the task agent that owns it expires within 24 h. | observed restart at 23:21 EET |

## 2. What this means for the build (the part that decides the plan)

1. **OpenClaw cannot run here.** Its published package requires `node >=24.16.0 <25 || >=26.1.0` (`registry.npmjs.org/openclaw/latest` → `engines`), and this environment has Node 22.23.5 with no version manager. Installing Node 24/26 is a YELLOW action, and the owner's rule for this phase is no installs at all.
2. **OpenClaw's sandbox cannot be proven here either.** Its sandbox backends are `docker`, `podman`, `ssh`, `openshell`, `crabbox`; none is available. Its design fails closed in that case (an explicit `host=sandbox` with no runtime errors instead of running on the host), which is the correct behaviour, but it means no execution evidence can be produced in this environment.
3. **Hermes cannot be evaluated by running it here** for the same reasons plus its Python 3.14 installer.
4. **bwrap is the only real boundary available**, so it stays the fallback isolation path if the chosen runtime ever needs a local worker, and it is what makes a "restricted minimal worker" feasible without Docker.
5. Therefore this phase delivers **design, evidence and gates**, not a running agent. The pack anticipates exactly this case: "if no execution environment is available, do not pretend you built software locally; hand over the repo/source and the setup that can be run in a connected environment, and state what it requires" (from the brief, translated)

## 3. What a real run needs (checklist for the next environment)

| Need | Why | Where it is satisfied |
|---|---|---|
| Node 24.16+ or 26.1+ | OpenClaw engine requirement | Codespaces image (or `nvm install 24`) |
| Docker or Podman (rootless ok) | OpenClaw sandbox backends | Codespaces provides a Docker daemon; a VPS does too |
| ~1 GB free disk + ~330 MB unpacked package | OpenClaw npm footprint (`unpackedSize` 339,021,944 bytes, 21,779 files) | any normal machine |
| A pinned release | reproducibility | `openclaw@2026.12.8` |
| A provider credential | model access | owner decision (OQ-04), never pasted in chat |
| A Telegram bot token | first phone channel | owner-created (OQ-05) |

## 4. Unknowns that stay unknown

- The owner's final run machine, its OS, and whether it is local, VPS or hybrid. **UNKNOWN.**
- The absolute workspace path. **UNKNOWN.**
- Whether the owner's GitHub repository `instinct` (account `mohamed-romeo`) is public or private, and what it currently contains. **UNVERIFIED** — it was reported by the owner's agent, not inspected; no account access was used.
- Provider, model and spend ceiling. **UNKNOWN.**
- Telegram bot existence and ownership. **UNKNOWN.**

## 5. Limits of this audit

No personal directory, browser profile, credential store, `.env` or SSH key was read. No package was installed or downloaded. No repository was cloned. The Chrome binary was identified by version only.
