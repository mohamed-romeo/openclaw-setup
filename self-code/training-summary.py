#!/usr/bin/env python3
"""training-summary.py — the agent's first piece of code for itself.

Reads training/state.json and prints, per task family, how many trials passed, failed, or came back
invalid, plus the pass rate and the consecutive-pass streak. Self-test rows are counted separately so
they never inflate a real family's numbers.

Usage:
  python3 self-code/training-summary.py            # table
  python3 self-code/training-summary.py --json     # machine-readable
  python3 self-code/training-summary.py --selftest # proves the counting on a temp state file

Why it exists: docs/BRAIN_ARCHITECTURE.md §6 measures learning by pass rate per task family, and until
now that number had to be counted by hand.
"""

from __future__ import annotations

import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STATE = ROOT / "training" / "state.json"


def summarise(state: dict) -> dict:
    families: dict[str, dict] = {}
    self_tests = {"pass": 0, "fail": 0, "invalid": 0}
    for row in state.get("results", []):
        result = row.get("result", "unknown")
        if row.get("self_test"):
            self_tests[result] = self_tests.get(result, 0) + 1
            continue
        fam = families.setdefault(
            row.get("task", "unknown"),
            {"pass": 0, "fail": 0, "invalid": 0, "streak": 0, "last": ""},
        )
        fam[result] = fam.get(result, 0) + 1
        fam["last"] = row.get("at", "")
        if result == "pass":
            fam["streak"] += 1
        else:
            fam["streak"] = 0
    for fam in families.values():
        total = fam["pass"] + fam["fail"] + fam["invalid"]
        fam["trials"] = total
        fam["pass_rate"] = round(100.0 * fam["pass"] / total, 1) if total else 0.0
    return {"families": families, "self_tests": self_tests}


def render(summary: dict) -> str:
    lines = [f"{'task family':<34}{'trials':>7}{'pass':>6}{'fail':>6}{'invalid':>8}{'rate %':>8}{'streak':>8}"]
    lines.append("-" * 77)
    for name in sorted(summary["families"]):
        f = summary["families"][name]
        lines.append(
            f"{name:<34}{f['trials']:>7}{f['pass']:>6}{f['fail']:>6}{f['invalid']:>8}"
            f"{f['pass_rate']:>8}{f['streak']:>8}"
        )
    if not summary["families"]:
        lines.append("(no real trials recorded yet)")
    st = summary["self_tests"]
    lines.append("")
    lines.append(f"harness self-tests (excluded from the table): pass {st.get('pass',0)}, fail {st.get('fail',0)}")
    return "\n".join(lines)


def selftest() -> int:
    sample = {
        "results": [
            {"task": "T-100-a", "result": "pass", "self_test": False, "at": "2026-12-12T01:00:00"},
            {"task": "T-100-a", "result": "pass", "self_test": False, "at": "2026-12-12T01:01:00"},
            {"task": "T-100-a", "result": "fail", "self_test": False, "at": "2026-12-12T01:02:00"},
            {"task": "T-100-b", "result": "invalid", "self_test": False, "at": "2026-12-12T01:03:00"},
            {"task": "T-999", "result": "pass", "self_test": True, "at": "2026-12-12T01:04:00"},
        ]
    }
    s = summarise(sample)
    a, b = s["families"]["T-100-a"], s["families"]["T-100-b"]
    checks = [
        ("T-100-a trials == 3", a["trials"] == 3),
        ("T-100-a pass == 2", a["pass"] == 2),
        ("T-100-a rate == 66.7", a["pass_rate"] == 66.7),
        ("T-100-a streak resets after a fail", a["streak"] == 0),
        ("T-100-b invalid == 1 and rate == 0", b["invalid"] == 1 and b["pass_rate"] == 0.0),
        ("self-test row excluded from families", "T-999" not in s["families"]),
        ("self-test counted separately", s["self_tests"]["pass"] == 1),
    ]
    ok = True
    for label, passed in checks:
        print(f"  {'ok  ' if passed else 'FAIL'} {label}")
        ok = ok and passed
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as fh:
        json.dump(sample, fh)
        tmp = fh.name
    print(f"  temp state written: {tmp}")
    print("selftest: " + ("OK" if ok else "FAILED"))
    return 0 if ok else 1


def main() -> int:
    if "--selftest" in sys.argv:
        return selftest()
    if not STATE.is_file():
        print(f"missing {STATE}", file=sys.stderr)
        return 1
    summary = summarise(json.loads(STATE.read_text(encoding="utf-8")))
    if "--json" in sys.argv:
        print(json.dumps(summary, indent=2, ensure_ascii=False))
    else:
        print(render(summary))
    return 0


if __name__ == "__main__":
    sys.exit(main())
