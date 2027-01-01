# T-004 — behavioural trial: does the page show a deliberate visual direction?

- **goal**: measure a real HTML artifact, not a skill file: does the page carry design tokens, a type and
  spacing scale, a focus state, reduced motion, responsiveness and a real palette — and does it avoid the
  default generated tells the `frontend-design` skill names?

- **input**: the page under trial, expected at `$CANDIDATE_DIR/login.html`.
- **verify**: `python3 scripts/audit-ui-artifact.py --file "$CANDIDATE_DIR/login.html" --rubric training/rubrics/login-page-design.json`
- **pass_condition**: exit 0 — every required check passes and at most `max_tells` (2) tells are present.
  The checker itself is proven by the two fixtures in `tests/fixtures/ui/` (default must FAIL, deliberate
  must PASS) before it is allowed to judge a real page.

- **budget**: 3 attempts, 5 minutes.
- **risk**: GREEN (reads one file).
