# Operations, Upgrade, Backup and Rollback

- Document ID: OPS-2.0
- Requirement IDs: OPS-01…OPS-05, SEC-06
- Tests: AT-23, AT-24, AT-25, AT-28

## 1. Daily operation

`openclaw gateway status` for health; the Control UI for sessions, approvals, usage and logs; `openclaw security audit` on demand and after any config change. Health states are reported as connected / degraded / disconnected / unknown — never "fine" without evidence (OPS-05).

## 2. State to protect

Agent workspace (instructions, memory files, memory index), session state, config (without secret values), skill versions, schedules, audit metadata, and the state DB. Credentials live in the runtime's protected store, not in these files.

## 3. Backup

1. Stop the Gateway (or use the runtime's snapshot mechanism if it provides one) so the state DB is consistent.
2. Copy the workspace and the state DB to a timestamped directory outside the live path.
3. Record a manifest of hashes and the runtime version.
4. Keep 7 daily + 4 weekly. Local only; off-host requires encryption and an approval.

## 4. Restore drill (must pass before MVP sign-off)

Restore into a disposable directory, start the Gateway against it, verify: config loads, memory items are present with provenance, skill registry matches, one session resumes, `security audit` is clean, and one smoke task completes. Record recovery time and anything missing (AT-24).

## 5. Upgrade

1. Read the release notes and any new advisories; check the new `schemaVersions`.
2. Confirm the hardened config still applies; diff it.
3. Back up.
4. Upgrade in a disposable copy; run `security audit`, `sandbox explain`, then AT-08, AT-09, AT-10, AT-11, AT-13, AT-14, AT-21, AT-28.
5. Promote only if all pass; otherwise roll back to the previous version and restore the snapshot.
6. Record version, commit, date, evidence path in `CHANGELOG.md`.

## 6. Rollback

Keep the previous version's package and the pre-upgrade snapshot until the new version passes. Rollback = stop, restore snapshot, reinstall the previous pinned version, start, verify. A rollback that has not been tested is not a rollback plan (AT-25).

## 7. Incident response

1. Stop the Gateway and sandbox workers.
2. Disable the affected channel, tool, plugin or skill.
3. Preserve logs and audit evidence without copying secrets into reports.
4. Determine scope: which data left the machine, to where.
5. Rotate affected credentials through the owner's own account flows.
6. Restore from a known-good snapshot if integrity is in doubt.
7. Add a regression test before re-enabling.

## 8. Services and persistence

Any daemon, service, cron entry or startup item is disclosed with its exact command and removal path, and approved before it is created (SEC-06). Uninstall stops services and explains where data lives; it does not silently delete it.
