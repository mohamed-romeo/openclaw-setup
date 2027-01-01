# T-002 — frontend-design artifact trial

- **goal**: the candidate frontend skill is well-formed, safe to load, and covers the concepts a
  frontend build needs (direction, type, colour, layout, anti-patterns, self-critique, accessibility).

- **input**: `skills/frontend-design/` (anthropics/skills @ c82f95bc).
- **verify**: `python3 scripts/verify-skill-artifact.py --skill "$CANDIDATE_DIR" --rubric training/rubrics/frontend-design.json`
- **pass_condition**: exit 0; every required rubric group covered; no code, no network or destructive
  instruction, no secret shape, all local references resolve.

- **budget**: 3 attempts, 5 minutes.
- **risk**: GREEN (reads a folder, writes nothing).
