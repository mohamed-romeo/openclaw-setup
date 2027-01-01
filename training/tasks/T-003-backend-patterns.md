# T-003 — backend-patterns artifact trial

- **goal**: the candidate backend skill is well-formed, safe to load, and covers API design, data access,
  query performance, validation/errors, caching and the middleware/auth boundary.

- **input**: `skills/backend-patterns/` (affaan-m/ecc @ 4adeee67).
- **verify**: `python3 scripts/verify-skill-artifact.py --skill "$CANDIDATE_DIR" --rubric training/rubrics/backend-patterns.json`
- **pass_condition**: exit 0; every required rubric group covered; no code, no network or destructive
  instruction, no secret shape, all local references resolve.

- **budget**: 3 attempts, 5 minutes.
- **risk**: GREEN (reads a folder, writes nothing).
