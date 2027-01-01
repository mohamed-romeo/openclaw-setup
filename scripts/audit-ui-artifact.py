#!/usr/bin/env python3
"""audit-ui-artifact.py — a rubric check for a real HTML page produced by the agent.

This is the behavioural half of the frontend trial: it reads the actual artifact and asks whether it
shows a deliberate visual direction (tokens, a type scale, a spacing scale, a focus state, reduced
motion, responsiveness) or the default generated look the `frontend-design` skill names as tells
(warm-cream + terracotta, near-black tint, all-caps eyebrow, one radius on everything, an arrow on
every button, gradient text, the same card shadow repeated).

Usage:
  python3 scripts/audit-ui-artifact.py --file agent-workspace/login.html --rubric training/rubrics/login-page-design.json
  python3 scripts/audit-ui-artifact.py --file <page> --rubric <rubric> --json

Exit 0 = PASS, 1 = FAIL. The rubric decides which checks are required and how many tells are tolerated,
so the bar is written down and can be argued with, instead of living in the checker.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

HEX = re.compile(r"#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})\b")


def to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def scale_values(text: str, properties: list[str]) -> set[str]:
    """Distinct values used for a set of CSS properties, counting token references as values."""
    pattern = re.compile(r"(?:%s)\s*:\s*([^;}\n]+)" % "|".join(properties))
    values: set[str] = set()
    for decl in pattern.finditer(text):
        chunk = decl.group(1)
        for m in re.finditer(r"var\(\s*(--[\w-]+)", chunk):
            values.add("var:" + m.group(1))
        for m in re.finditer(r"\b([0-9.]+(?:px|rem|em|%|vw|vh))", chunk):
            values.add(m.group(1))
    return values


def dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


def analyse(text: str) -> dict:
    hexes = {f"#{h.lower()}" for h in HEX.findall(text)}
    rgbs = {h: to_rgb(h) for h in hexes}

    # --- required structure -------------------------------------------------
    tokens = re.findall(r"--[a-zA-Z0-9-]+\s*:", text)
    # A scale counts both literal values and token references: a page that uses var(--step-2) for every
    # spacing is doing the right thing, and a checker that only counted literals would punish it.
    font_sizes = scale_values(text, ["font-size"])
    spacings = scale_values(text, ["padding", "padding-block", "padding-inline", "margin",
                                  "margin-block", "margin-inline", "gap", "row-gap", "column-gap"])
    font_family = re.findall(r"font-family\s*:\s*([^;}\n]+)", text)
    has_focus = bool(re.search(r":focus(-visible)?", text))
    has_reduced_motion = bool(re.search(r"prefers-reduced-motion", text))
    has_media = bool(re.search(r"@media", text))
    has_html_lang = bool(re.search(r"<html[^>]*\blang=", text, re.I))

    # --- the tells the frontend-design skill names --------------------------
    tells: list[str] = []

    # A warm cast is what makes a background read as "cream"; a neutral off-white is not the tell.
    # r-b >= 8 keeps #F4F1EA flagged and stops flagging a neutral like #F7F8F6 (v2, 2026-12-12).
    cream = [h for h, c in rgbs.items()
             if c[0] > 232 and c[1] > 226 and c[2] > 210 and (c[0] - c[2]) >= 8]
    if cream:
        tells.append(f"warm cream background candidate: {sorted(cream)[:3]}")

    terracotta = [h for h, c in rgbs.items() if dist(c, (217, 119, 87)) < 45]
    if terracotta:
        tells.append(f"terracotta/clay accent near #D97757: {sorted(terracotta)[:3]}")

    near_black = [h for h, c in rgbs.items() if max(c) <= 20 and min(c) >= 6]
    if near_black:
        tells.append(f"tinted near-black instead of black: {sorted(near_black)[:3]}")

    if re.search(r"text-transform\s*:\s*uppercase", text) and re.search(r"letter-spacing", text):
        tells.append("all-caps label treatment (uppercase + letter-spacing)")

    radii = re.findall(r"border-radius\s*:\s*([0-9.]+(?:px|rem|em|%))", text)
    if len(radii) >= 3 and len(set(radii)) == 1:
        tells.append(f"one border-radius on everything ({radii[0]} x{len(radii)})")

    if re.search(r"(→|&rarr;|&#8594;)", text) and re.search(r"<(button|a)\b", text, re.I):
        tells.append("arrow appended to a button or link label")

    if re.search(r"(-webkit-)?background-clip\s*:\s*text", text):
        tells.append("gradient/clipped text")

    shadows = re.findall(r"box-shadow\s*:\s*([^;}\n]+)", text)
    if shadows and len(shadows) >= 3 and len(set(shadows)) == 1:
        tells.append(f"identical card shadow repeated x{len(shadows)}")

    accent_hues = 0
    for h, c in rgbs.items():
        mx, mn = max(c), min(c)
        if mx - mn > 40 and mx > 90:
            accent_hues += 1

    return {
        "tokens": len(set(tokens)),
        "font_sizes": len(font_sizes),
        "spacings": len(spacings),
        "font_family_declared": bool(font_family),
        "font_family": font_family[0].strip() if font_family else "",
        "focus": has_focus,
        "reduced_motion": has_reduced_motion,
        "media": has_media,
        "html_lang": has_html_lang,
        "accent_hues": accent_hues,
        "tells": tells,
        "hex_count": len(hexes),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--file", required=True)
    ap.add_argument("--rubric", required=True)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    path = Path(args.file)
    if not path.is_file():
        print(f"FAIL: no such file: {path}")
        return 1
    rubric = json.loads(Path(args.rubric).read_text(encoding="utf-8"))
    text = path.read_text(encoding="utf-8", errors="ignore")
    a = analyse(text)

    checks = {
        "design_tokens": (a["tokens"] >= rubric.get("min_tokens", 4),
                          f"{a['tokens']} custom properties (need {rubric.get('min_tokens', 4)})"),
        "type_scale": (a["font_sizes"] >= rubric.get("min_font_sizes", 3),
                       f"{a['font_sizes']} distinct font sizes (need {rubric.get('min_font_sizes', 3)})"),
        "spacing_scale": (a["spacings"] >= rubric.get("min_spacings", 3),
                          f"{a['spacings']} distinct spacing values (need {rubric.get('min_spacings', 3)})"),
        "font_stack": (a["font_family_declared"], f"font-family: {a['font_family'] or 'none'}"),
        "focus_state": (a["focus"], "a :focus or :focus-visible rule"),
        "reduced_motion": (a["reduced_motion"], "a prefers-reduced-motion block"),
        "responsive": (a["media"], "at least one @media query"),
        "html_lang": (a["html_lang"], "<html lang=...> declared"),
        "palette": (a["accent_hues"] >= rubric.get("min_accent_hues", 1),
                    f"{a['accent_hues']} saturated colour(s) in the palette"),
    }

    required = rubric.get("required", list(checks))
    max_tells = int(rubric.get("max_tells", 2))
    failures = [f"{name}: {detail}" for name, (ok, detail) in checks.items() if name in required and not ok]
    tells = a["tells"]

    verdict = "PASS" if not failures and len(tells) <= max_tells else "FAIL"
    report = {
        "file": str(path),
        "rubric": rubric.get("name", Path(args.rubric).stem),
        "verdict": verdict,
        "required_failures": failures,
        "tells": tells,
        "max_tells": max_tells,
        "metrics": {k: v for k, v in a.items() if k != "tells"},
    }

    if args.json:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    else:
        print(f"{verdict}: {path.name} against rubric '{report['rubric']}'")
        for name in required:
            ok, detail = checks[name]
            print(f"  {'ok  ' if ok else 'FAIL'} {name}: {detail}")
        print(f"  tells: {len(tells)} (tolerated: {max_tells})")
        for t in tells:
            print(f"    - {t}")
        if failures:
            print("  required failures:")
            for f in failures:
                print(f"    - {f}")
    return 0 if verdict == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
