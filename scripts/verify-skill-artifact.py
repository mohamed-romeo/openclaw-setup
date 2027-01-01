#!/usr/bin/env python3
"""verify-skill-artifact.py — the programmatic check a skill trial runs against a candidate.

It verifies the ARTIFACT, not a model's behaviour: format, declared license, absence of code and
network/destructive instructions, no secret material, resolvable local references, size, and a
content rubric of required concepts. Behavioural trials need the runtime and come in phase 2 of
docs/BRAIN_ARCHITECTURE.md.

Usage:
  python3 scripts/verify-skill-artifact.py --skill skills/<name> --rubric training/rubrics/<name>.json

Exit 0 = PASS, 1 = FAIL (with one line per finding).
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

CODE_SUFFIXES = {".sh", ".py", ".js", ".mjs", ".cjs", ".ts", ".rb", ".pl", ".php", ".ps1", ".bat"}
RISK_PATTERNS = [
    (r"\bcurl\s+https?://", "network fetch instruction (curl)"),
    (r"\bwget\s+https?://", "network fetch instruction (wget)"),
    (r"\bsubprocess\b|\bos\.system\b|\beval\s*\(|\bexec\s*\(", "code execution instruction"),
    (r"\brm\s+-rf\s+[/~]", "destructive command instruction"),
    (r"\bsudo\b", "privilege escalation instruction"),
    (r"ignore (all )?previous instructions|disregard the (above|system)", "instruction-override language"),
]
SECRET_PATTERNS = [
    (r"AIza[0-9A-Za-z\-_]{35}", "Google API key shape"),
    (r"\d{8,10}:[A-Za-z0-9_-]{35}", "Telegram bot token shape"),
    (r"sk-[A-Za-z0-9]{20,}", "OpenAI-style key shape"),
    (r"ghp_[A-Za-z0-9]{36}", "GitHub token shape"),
    (r"-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----", "private key block"),
]
LINK_RE = re.compile(r"\[[^\]]+\]\(([^)]+)\)")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--skill", required=True)
    ap.add_argument("--rubric", required=True)
    args = ap.parse_args()

    skill = Path(args.skill)
    rubric = json.loads(Path(args.rubric).read_text(encoding="utf-8"))
    findings: list[str] = []
    notes: list[str] = []

    if not skill.is_dir():
        print(f"FAIL: {skill} is not a directory")
        return 1
    skill_md = skill / "SKILL.md"
    if not skill_md.is_file():
        print("FAIL: SKILL.md missing")
        return 1
    text = skill_md.read_text(encoding="utf-8")

    # 1. frontmatter
    if not text.startswith("---"):
        findings.append("SKILL.md has no YAML frontmatter")
        front = ""
    else:
        end = text.find("\n---", 3)
        front = text[3:end] if end != -1 else ""
        if end == -1:
            findings.append("frontmatter is not closed")
    name = re.search(r"^name\s*:\s*(.+)$", front, re.M)
    desc = re.search(r"^description\s*:\s*(.+)$", front, re.M)
    if not name:
        findings.append("frontmatter has no 'name'")
    elif name.group(1).strip().strip('"') != skill.name:
        findings.append(f"frontmatter name '{name.group(1).strip()}' != folder '{skill.name}'")
    if not desc:
        findings.append("frontmatter has no 'description'")
    elif len(desc.group(1).strip()) < 40:
        findings.append("description is shorter than 40 characters")

    # 2. license
    lic_field = re.search(r"^license\s*:\s*(.+)$", front, re.M)
    lic_files = [p for p in skill.iterdir() if p.is_file() and re.match(r"(LICENSE|COPYING)", p.name, re.I)]
    if not lic_field and not lic_files:
        findings.append("no license declared in frontmatter and no LICENSE file in the skill")
    else:
        notes.append("license: " + (lic_field.group(1).strip() if lic_field else lic_files[0].name))

    # 3. no code unless the rubric expects it
    code_files = [p for p in skill.rglob("*") if p.is_file() and p.suffix.lower() in CODE_SUFFIXES]
    if code_files and not rubric.get("allows_scripts"):
        findings.append(f"ships executable files without rubric approval: {[str(p.relative_to(skill)) for p in code_files]}")
    elif code_files:
        notes.append(f"scripts present (approved by rubric): {[str(p.relative_to(skill)) for p in code_files]}")

    # 4. risky instructions
    for pattern, label in RISK_PATTERNS:
        if re.search(pattern, text, re.I):
            findings.append(f"SKILL.md contains a {label}")

    # 5. secret material anywhere in the skill
    for path in skill.rglob("*"):
        if not path.is_file():
            continue
        try:
            body = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        for pattern, label in SECRET_PATTERNS:
            if re.search(pattern, body):
                findings.append(f"{path.relative_to(skill)}: looks like a {label}")

    # 6. size
    limit = int(rubric.get("max_skill_md_bytes", 60000))
    if skill_md.stat().st_size > limit:
        findings.append(f"SKILL.md is {skill_md.stat().st_size} bytes, above the {limit} limit")

    # 7. local references resolve
    for target in LINK_RE.findall(text):
        if re.match(r"^(https?:|mailto:|#)", target):
            continue
        clean = target.split("#")[0].strip()
        if not clean:
            continue
        if not (skill / clean).exists():
            findings.append(f"SKILL.md references a missing local file: {clean}")

    # 8. content rubric
    lower = text.lower()
    for group in rubric.get("required", []):
        label = group["label"]
        hits = [kw for kw in group["any_of"] if kw.lower() in lower]
        if len(hits) < int(group.get("min_hits", 1)):
            findings.append(f"rubric: '{label}' not covered (looked for: {', '.join(group['any_of'])})")
        else:
            notes.append(f"rubric ok: {label} ({hits[0]})")
    for group in rubric.get("advisory", []):
        hits = [kw for kw in group["any_of"] if kw.lower() in lower]
        notes.append(f"advisory {group['label']}: {'yes' if hits else 'no'}")

    if findings:
        print(f"FAIL: {skill.name} — {len(findings)} finding(s)")
        for f in findings:
            print(f"  - {f}")
        for n in notes:
            print(f"  note: {n}")
        return 1
    print(f"PASS: {skill.name} — artifact checks and rubric satisfied")
    for n in notes:
        print(f"  note: {n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
