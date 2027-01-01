# Approval Grants — the registry, and the commit/push text prepared but NOT granted

- Document ID: GRANTS-1.0
- Status: **one grant recorded (G-1, commit/push to `agent/*` branches and open PRs).** Everything else in this file grants nothing.
- Requirement IDs: SEC-01, SEC-08 · Tests: AT-09, AT-10
- Related: `docs/SECURITY_AND_APPROVALS.md` §2.1–§2.2, `docs/ENGINEERING_DOCTRINE.md` §5

## 1. Why a registry instead of a conversation

A grant given in a chat is invisible to the next session, easy to over-read, and impossible to audit later. A grant written here names its scope, its limits and its expiry, so a later agent can act inside it without re-asking and cannot quietly widen it. The default with no entry is deny.

## 2. Registry

| # | Granted on | Granted by | Scope | Expires | Entry |
|---|---|---|---|---|---|
| G-1 | 2026-12-12 | Mohamed, in his own words relayed the same day (translated): "if it works, let it commit on a branch named agent/self-improve-<date>, open a PR, and no push to main and no merge" | commit and push to branches matching `agent/self-improve-*` and `agent/learning-loop-*`, and open a pull request from them; nothing else | 2027-01-11 (30 days) | granted |

### G-1 in full

- **What it permits:** create a branch matching `agent/self-improve-<date>` or `agent/learning-loop-<date>`, commit
  to it, push that branch, and open a pull request against `main`.

- **What it forbids:** any push to `main` or a protected branch; merging or approving a pull request; force-push;
  deleting or renaming branches; tags and releases; changing repository settings, secrets, collaborators or
  workflow permissions; deleting files; rewriting history.

- **Why it exists:** the owner asked for a self-improvement loop that commits its own verified work and opens a
  PR for him, explicitly ruling out pushing to `main` or merging. This row is that instruction written down with
  its limits, so the loop can act without re-asking and cannot widen itself.

- **Revocation:** one message from the owner. Write the revocation here with its date; it takes effect before the
  next push.

- **Enforced by:** `scripts/self-improve-round.sh` refuses to `start` without a granted row, refuses any branch
  that is not `agent/self-improve-*`, refuses to commit from `main`, and never runs a force-push or a merge.
  `scripts/check-protected-paths.sh` still guards `docs/`, `.github/` and the security-relevant files.

## 3. Prepared text for a commit/push grant — NOT GRANTED

This is the wording to use **if** the owner decides to let the agent publish its own work. It is written, reviewed and left unexecuted. The owner's agreement, dated, is what turns it into an entry in §2; this block alone grants nothing.

```text
GRANT — agent branch publishing
Granted on:        <YYYY-MM-DD>
Granted by:        <owner's name>, on <channel> (authenticated owner channel only)
Grantee:           personal-agent, running as <agent/session identity>
Scope:             branch pattern agent/* in repository <owner>/<repo>
Permitted:         create a branch matching agent/*; commit to it; push that branch to origin
Forbidden:         pushing to main or any protected branch; merging or approving a pull
                   request; force-push of any kind; deleting or renaming branches; creating
                   or moving tags; publishing a release; changing repository settings,
                   secrets, collaborators or workflow permissions
Still requires an
exact approval:    deleting files, resetting git state, rewriting history, changing
                   credentials, anything RED in SECURITY_AND_APPROVALS §2
Expires:           <YYYY-MM-DD>, or 30 days from the grant date if no date is written
Review:            every push ends in a pull request that a human merges; the grant never
                   covers the merge
Revocation:        the owner revokes in one message; the revocation is written here with its
                   date and takes effect immediately, before any further push
Recorded by:       <who wrote this entry, and the source message>
```

### Why these limits

- `agent/*` keeps the agent's work on branches a human can inspect, and keeps `main` a human decision.
- No force-push and no history rewrite means a mistake is recoverable by looking at what was actually pushed.
- No tags and no releases means the grant cannot publish a version or trigger a release workflow by accident.
- An expiry means the grant has to be renewed on purpose, not inherited forever by silence.
- The pull-request step is the review point the doctrine asks for ("show me how to review the diff").

## 4. What is deliberately not in the template

- **Merging.** The owner asked for autonomy in the work, not in the publication. A merge is where the change becomes the product.
- **Destructive actions.** Deletion, resets and history rewrites stay approval-only with no standing grant, whatever else is granted.
- **Secrets and settings.** Reading or exporting secrets, and changing repository settings or workflow permissions, stay RED forever.
- **Other repositories.** A grant names one repository. It does not travel.

## 5. Current state, plainly

- The only grant is G-1, and it has not been exercised: no branch has been pushed and no PR opened from this
  environment (there is no remote and no credentials here; the loop runs where the repository is checked out).

- No commit has been made by this work.
- The learning loop's automatic commit is the only place in the design that would commit without asking, and it is disabled until the owner decides (see `docs/OPEN_QUESTIONS.md` OQ-08).
