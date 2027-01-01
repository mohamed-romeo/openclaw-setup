# self-code changelog

One entry per change the agent makes to its own code, newest first. The manifest holds the
current state; this file holds the history, including the ones that were reverted and why.

## Format

```
## <YYYY-MM-DD> <id> — <one-line what>
- why:
- changed:
- verified by: <command> → <result>
- rollback: <exact command or commit to revert>
- result: kept | reverted (<reason>)
```

## 2026-12-12 training-summary — pass rate per task family from training/state.json

- why: the brain spec measures learning by pass rate per family; there was no way to read it without hand-counting.
- changed: added `self-code/training-summary.py` (stdlib only, `--json`, `--selftest`).
- verified by: `python3 self-code/training-summary.py --selftest` → 7/7 assertions ok; `python3 self-code/training-summary.py` → table with T-002 100% (n=2) and T-003 100% (n=2), harness self-tests excluded from the families.
- rollback: `rm self-code/training-summary.py` and drop the `training-summary` entry from `self-code/manifest.json`.
- result: kept.
