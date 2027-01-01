# T-004-login-page-behavioural — 2026-12-12-login-page on 2026-12-12T05:49:14+02:00

- result: **pass** (exit 0, 0s, budget 5m)
- verify: `python3 scripts/audit-ui-artifact.py --file "$CANDIDATE_DIR/login.html" --rubric training/rubrics/login-page-design.json`

```
PASS: login.html against rubric 'login-page-design'
  ok   design_tokens: 12 custom properties (need 4)
  ok   type_scale: 12 distinct font sizes (need 3)
  ok   spacing_scale: 14 distinct spacing values (need 3)
  ok   font_stack: font-family: var(--font)
  ok   focus_state: a :focus or :focus-visible rule
  ok   reduced_motion: a prefers-reduced-motion block
  ok   responsive: at least one @media query
  ok   html_lang: <html lang=...> declared
  ok   palette: 6 saturated colour(s) in the palette
  tells: 1 (tolerated: 2)
    - warm cream background candidate: ['#f7f8f6']
```

## Re-check with checker v2 (2026-12-12, after tightening the cream detector)

The recorded row above came from v1, whose cream test flagged any near-white whose blue channel was
below its red. `#F7F8F6` (r-b = 1) tripped it. v2 requires a warm cast (r-b >= 8), which keeps the
default fixture's `#F4F1EA` (r-b = 10) failing and stops flagging a neutral off-white.

Verdict is unchanged (PASS); the tell count drops from 1 to 0.

```
PASS: login.html against rubric 'login-page-design'
  ok   design_tokens: 12 custom properties (need 4)
  ok   type_scale: 12 distinct font sizes (need 3)
  ok   spacing_scale: 14 distinct spacing values (need 3)
  ok   font_stack: font-family: var(--font)
  ok   focus_state: a :focus or :focus-visible rule
  ok   reduced_motion: a prefers-reduced-motion block
  ok   responsive: at least one @media query
  ok   html_lang: <html lang=...> declared
  ok   palette: 6 saturated colour(s) in the palette
  tells: 0 (tolerated: 2)
```
