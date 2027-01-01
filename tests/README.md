# Tests

No tests exist yet. Nothing has been installed, so nothing can be executed.

When the runtime is installed, this directory holds:

- `tests/at-01-runtime-version.sh` … `tests/at-28-health-report.sh` — one script per acceptance test, each writing a JSON result with run ID, version, timestamp, status (`PASS`/`FAIL`/`NOT RUN`/`NOT VERIFIED`) and an evidence path.
- `tests/fixtures/` — a disposable sample workspace with a known reproducible bug, a traversal attempt, a symlink escape, a fake secret and an injection payload.
- `tests/run-all.sh` — runs the suite, writes `reports/evals/<run-id>/` and refuses to mark anything `PASS` without a captured log.

Rule: a mocked or skipped test is never reported as `PASS`.
