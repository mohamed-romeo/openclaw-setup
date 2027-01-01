# T-003-backend-patterns — backend-patterns on 2026-12-12T01:26:34+02:00

- result: **pass** (exit 0, 0s, budget 5m)
- verify: `python3 scripts/verify-skill-artifact.py --skill "$CANDIDATE_DIR" --rubric training/rubrics/backend-patterns.json`

```
PASS: backend-patterns — artifact checks and rubric satisfied
  note: license: MIT
  note: rubric ok: API surface design (rest)
  note: rubric ok: data access layering (repository)
  note: rubric ok: query performance (n+1)
  note: rubric ok: validation and error handling (validation)
  note: rubric ok: caching (cache)
  note: rubric ok: middleware / auth boundary (middleware)
  note: advisory mentions Next.js API routes: yes
  note: advisory mentions Arabic or RTL: no
```
