# T-001 — prove the trial harness itself

- **goal**: the trial harness can take a candidate skill, run a verification against it, record pass or fail,
  and refuse to promote a failing candidate.

- **input**: `tests/fixtures/skills/candidate-good/` and `tests/fixtures/skills/candidate-bad/`.
- **verify**: `bash scripts/brain-trial.sh --self-test`
- **pass_condition**: exit 0, and the printed report shows `good: PASS`, `bad: FAIL`, and
  `promote blocked: candidate-bad`.

- **budget**: 3 attempts, 5 minutes.
- **risk**: GREEN (writes only under `training/` and a temp dir).
