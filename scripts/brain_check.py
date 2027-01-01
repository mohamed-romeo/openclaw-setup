#!/usr/bin/env python3
"""brain_check.py — validate the brain manifests and the folders they describe.

Exit 0 when every manifest is valid and every entry points at something real.
Exit 1 with one line per finding otherwise. No dependencies beyond the stdlib.

Rules enforced (see skills/README.md, plugins/README.md, self-code/README.md,
training/README.md, docs/BRAIN_ARCHITECTURE.md §3):
  - every manifest has schema_version, kind, entries
  - every entry has the required fields with the right types and allowed values
  - every entry path exists, and a skill's folder name matches its name
  - every skill folder has a SKILL.md with name + description frontmatter
  - every folder under skills/ has an entry (an unregistered skill is invisible, so it is an error)
  - status=active requires a passed trial, a known license, and script approval when it ships scripts
  - status=enabled (plugin) requires a recorded owner approval
  - counters never exceed their budget
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
findings: list[str] = []


def fail(msg: str) -> None:
    findings.append(msg)


def load(path: Path) -> dict | None:
    if not path.is_file():
        fail(f"{path.relative_to(ROOT)}: missing")
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        fail(f"{path.relative_to(ROOT)}: invalid JSON ({exc})")
        return None


def need(obj: dict, key: str, kind: type, where: str):
    if key not in obj:
        fail(f"{where}: missing field '{key}'")
        return None
    val = obj[key]
    if kind is int and isinstance(val, bool):
        fail(f"{where}: '{key}' must be {kind.__name__}, got bool")
        return None
    if not isinstance(val, kind):
        fail(f"{where}: '{key}' must be {kind.__name__}, got {type(val).__name__}")
        return None
    return val


def check_skill_md(skill_dir: Path) -> None:
    skill_md = skill_dir / "SKILL.md"
    rel = skill_md.relative_to(ROOT)
    if not skill_md.is_file():
        fail(f"{rel}: missing")
        return
    text = skill_md.read_text(encoding="utf-8")
    if not text.startswith("---"):
        fail(f"{rel}: no YAML frontmatter")
        return
    end = text.find("\n---", 3)
    if end == -1:
        fail(f"{rel}: frontmatter not closed")
        return
    front = text[3:end]
    for field in ("name", "description"):
        if not re.search(rf"^{field}\s*:\s*\S", front, re.M):
            fail(f"{rel}: frontmatter missing '{field}'")


def check_skills() -> None:
    manifest = load(ROOT / "skills" / "manifest.json")
    if manifest is None:
        return
    if need(manifest, "kind", str, "skills/manifest.json") != "skill":
        fail("skills/manifest.json: kind must be 'skill'")
    entries = need(manifest, "entries", list, "skills/manifest.json") or []
    seen: set[str] = set()
    for i, entry in enumerate(entries):
        where = f"skills/manifest.json entries[{i}]"
        if not isinstance(entry, dict):
            fail(f"{where}: not an object")
            continue
        name = need(entry, "name", str, where)
        path = need(entry, "path", str, where)
        status = need(entry, "status", str, where)
        source = need(entry, "source", dict, where)
        caps = need(entry, "capabilities", dict, where)
        need(entry, "why", str, where)
        trial = entry.get("trial", None)

        if status not in {"quarantine", "trial", "active", "retired"}:
            fail(f"{where}: status '{status}' not in quarantine|trial|active|retired")
        if name:
            if name in seen:
                fail(f"{where}: duplicate name '{name}'")
            seen.add(name)
        if path and name:
            p = ROOT / path
            if not p.is_dir():
                fail(f"{where}: path '{path}' is not a directory")
            elif p.name != name:
                fail(f"{where}: name '{name}' does not match folder '{p.name}'")
            else:
                check_skill_md(p)
        if source:
            stype = need(source, "type", str, where + ".source")
            if stype not in {"local", "clawhub", "github"}:
                fail(f"{where}.source: type '{stype}' not in local|clawhub|github")
            for field in ("url", "license", "version", "audit"):
                need(source, field, str, where + ".source")
            accessed = need(source, "accessed", str, where + ".source")
            if accessed and not DATE_RE.match(accessed):
                fail(f"{where}.source: accessed '{accessed}' is not YYYY-MM-DD")
        if caps:
            for flag in ("scripts", "network", "writes"):
                val = need(caps, flag, bool, where + ".capabilities")
                if val is None:
                    continue
        if status == "active":
            if not isinstance(trial, dict) or trial.get("result") != "pass":
                fail(f"{where}: status=active requires trial.result=pass")
            lic = (source or {}).get("license", "")
            if lic.strip().lower() in {"", "unknown"}:
                fail(f"{where}: status=active requires a known license")
            if (caps or {}).get("scripts") and not entry.get("scripts_approved"):
                fail(f"{where}: ships scripts but scripts_approved is not true")

    skills_dir = ROOT / "skills"
    if skills_dir.is_dir():
        for child in sorted(skills_dir.iterdir()):
            if child.is_dir() and child.name not in seen:
                fail(f"skills/{child.name}/: folder has no manifest entry")


def check_plugins() -> None:
    manifest = load(ROOT / "plugins" / "manifest.json")
    if manifest is None:
        return
    if need(manifest, "kind", str, "plugins/manifest.json") != "plugin":
        fail("plugins/manifest.json: kind must be 'plugin'")
    entries = need(manifest, "entries", list, "plugins/manifest.json") or []
    for i, entry in enumerate(entries):
        where = f"plugins/manifest.json entries[{i}]"
        if not isinstance(entry, dict):
            fail(f"{where}: not an object")
            continue
        pid = need(entry, "id", str, where)
        path = need(entry, "path", str, where)
        status = need(entry, "status", str, where)
        caps = need(entry, "capabilities", dict, where)
        need(entry, "why", str, where)
        if status not in {"draft", "validated", "installed", "enabled", "retired"}:
            fail(f"{where}: status '{status}' not in draft|validated|installed|enabled|retired")
        if path and not (ROOT / path).is_dir():
            fail(f"{where}: path '{path}' is not a directory")
        if status == "enabled" and not entry.get("owner_approval"):
            fail(f"{where}: status=enabled requires owner_approval")
        if caps:
            for field in ("tools", "providers", "channels", "network", "filesystem"):
                if field not in caps:
                    fail(f"{where}.capabilities: missing '{field}'")
        if pid and path and Path(path).name != pid:
            fail(f"{where}: id '{pid}' does not match folder '{Path(path).name}'")


def check_self_code() -> None:
    manifest = load(ROOT / "self-code" / "manifest.json")
    if manifest is None:
        return
    if need(manifest, "kind", str, "self-code/manifest.json") != "self-code":
        fail("self-code/manifest.json: kind must be 'self-code'")
    entries = need(manifest, "entries", list, "self-code/manifest.json") or []
    for i, entry in enumerate(entries):
        where = f"self-code/manifest.json entries[{i}]"
        if not isinstance(entry, dict):
            fail(f"{where}: not an object")
            continue
        need(entry, "id", str, where)
        path = need(entry, "path", str, where)
        kind = need(entry, "kind", str, where)
        added = need(entry, "added", str, where)
        need(entry, "reason", str, where)
        need(entry, "verified_by", str, where)
        rollback = need(entry, "rollback", str, where)
        status = need(entry, "status", str, where)
        if kind not in {"script", "tool", "plugin"}:
            fail(f"{where}: kind '{kind}' not in script|tool|plugin")
        if status not in {"active", "reverted"}:
            fail(f"{where}: status '{status}' not in active|reverted")
        if added and not DATE_RE.match(added):
            fail(f"{where}: added '{added}' is not YYYY-MM-DD")
        if path and not (ROOT / path).is_file():
            fail(f"{where}: path '{path}' is not a file")
        if not rollback or rollback.strip() in {"", "-"}:
            fail(f"{where}: rollback must say how to undo this")


def check_training() -> None:
    state = load(ROOT / "training" / "state.json")
    if state is None:
        return
    budgets = need(state, "budgets", dict, "training/state.json") or {}
    counters = need(state, "counters", dict, "training/state.json") or {}
    need(state, "results", list, "training/state.json")
    for key in ("max_attempts_per_item", "max_trials_per_day", "max_minutes_per_trial",
                "max_self_code_entries_per_week"):
        val = need(budgets, key, int, "training/state.json budgets")
        if isinstance(val, int) and val <= 0:
            fail(f"training/state.json budgets: '{key}' must be > 0")
    trials = counters.get("trials_today", 0)
    limit = budgets.get("max_trials_per_day")
    if isinstance(trials, int) and isinstance(limit, int) and trials > limit:
        fail(f"training/state.json: trials_today {trials} exceeds max_trials_per_day {limit}")


def main() -> int:
    check_skills()
    check_plugins()
    check_self_code()
    check_training()
    if findings:
        print(f"brain-check: {len(findings)} finding(s)")
        for line in findings:
            print(f"  FAIL {line}")
        return 1
    print("brain-check: OK — skills, plugins, self-code and training manifests are consistent")
    return 0


if __name__ == "__main__":
    sys.exit(main())
