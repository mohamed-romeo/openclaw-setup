# Install and Deployment

- Document ID: DEPLOY-2.0
- Status: plan only — **nothing has been installed**
- Requirement IDs: PR-01, DEP-01, DEP-02, SEC-06, OPS-02
- Tests: AT-01, AT-13, AT-25, AT-28

## 1. Target decision (still open)

| Mode | Fit | Notes |
|---|---|---|
| Local workstation | best file access, needs sandbox | OS unknown (OQ-01) |
| VPS / server | always-on Gateway + phone channel | costs money; zero budget by default |
| Hybrid | Gateway on a server, execution worker local/paired | most secure, most moving parts |
| Codespaces | owner's stated delivery target | 60 h/month free, 180 h/month for verified students; Docker available; ephemeral |

The design works for any of them; the install steps differ only in the host package manager and the sandbox backend. **No decision is made here.**

## 2. Preconditions (all must be true before an install)

1. Owner approves `docs/DECISION_RUNTIME.md` (OQ-06).
2. Owner names the host and the workspace path (OQ-01, OQ-02).
3. `docs/INSTALL_REVIEW.md` is completed: installer read, package hash recorded, size/disk confirmed, lifecycle scripts understood.
4. A YELLOW approval exists for the exact command, target path, disk/time cost and risks.
5. Node 24.16+/26.1+ and Docker/Podman are present, or the owner approves installing them.

## 3. Install sequence (after approval)

1. Pin: `openclaw@2026.12.8` (verify registry integrity + provenance attestation).
2. Install into a disposable test location first, not the final home.
3. Run `openclaw onboard` **without** `--install-daemon`; decide separately whether a daemon is wanted (SEC-06).
4. Apply `config/openclaw.hardened.json5` (sandbox `all`, loopback, telemetry off, pinned model reference).
5. Run `openclaw security audit` and `openclaw sandbox explain`; archive both outputs.
6. Start the Gateway on loopback; create one session; run AT-01, AT-03.
7. Pair Telegram only after the owner creates the bot (OQ-05); run AT-08, AT-21.
8. Record everything in `CHANGELOG.md` and `reports/ACCEPTANCE_REPORT.md`.

## 3.5 Codespaces path (ready to run)

The concrete, command-level runbook is `docs/CODESPACES_SETUP.md`, with the devcontainer definition and the single setup script in `.devcontainer/`. It pins `openclaw@2026.12.8`, applies the hardened config, builds the sandbox image and verifies the posture.

## 4. Codespaces specifics

- The free quota is the real constraint: keep sessions short, stop the codespace when idle, never rely on it as an always-on Gateway.
- Codespaces provides Docker, which is what makes `sandbox.mode=all` provable there.
- The workspace is ephemeral: state must be committed or backed up, and secrets must come from Codespaces secrets, not from files in the repo.
- A public port forward is public exposure; it needs the same auth + approval as any other remote route.

## 5. What this environment cannot do

No Node 24/26, no Docker, no installs allowed → no install, no runtime, no sandbox evidence here. See `reports/BUILDER_CAPABILITY_AUDIT.md`.
