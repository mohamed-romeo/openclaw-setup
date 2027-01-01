#!/usr/bin/env bash
# learning-loop collector — deterministic, no LLM, no secrets printed.
#
# Reads:  knowledge/watchlist.json, research/state.json
# Writes: research/inbox/<UTC date>.md, research/state.json
#
# Runs in GitHub Actions with GITHUB_TOKEN (1,000 requests/hour per repo) or
# locally with any token in GH_TOKEN. Unauthenticated use is limited to 60
# requests/hour, so the script stays small and fails soft on rate limits.

set -uo pipefail

WATCH="knowledge/watchlist.json"
STATE="research/state.json"
DATE_UTC="$(date -u +%F)"
OUT="research/inbox/${DATE_UTC}.md"
API="https://api.github.com"
mkdir -p research/inbox

[ -f "$WATCH" ] || { echo "missing $WATCH"; exit 1; }
[ -f "$STATE" ] || echo '{}' > "$STATE"

auth=()
[ -n "${GH_TOKEN:-}" ] && auth=(-H "Authorization: Bearer ${GH_TOKEN}")
accept=(-H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28")

# api <path> -> body on stdout, empty on failure
api() {
  curl -sS -m 20 "${auth[@]}" "${accept[@]}" "${API}$1" 2>/dev/null || true
}

tmp_state="$(mktemp)"
cp "$STATE" "$tmp_state"
changes=0

{
  echo "# Research inbox — ${DATE_UTC}"
  echo
  echo "Collected by \`scripts/research-round.sh\` at $(date -u +%FT%TZ). Deterministic output: no model was called."
  echo
  echo "| Item | Now | Was | Link |"
  echo "|---|---|---|---|"
} > "$OUT"

# ---------------------------------------------------------------- repositories
while IFS= read -r repo; do
  [ -z "$repo" ] && continue
  meta="$(api "/repos/${repo}")"
  if [ -z "$meta" ] || printf '%s' "$meta" | grep -q '"message": *"API rate limit'; then
    echo "- \`${repo}\`: skipped (no response or rate limited)" >> "$OUT"
    continue
  fi

  pushed="$(printf '%s' "$meta" | jq -r '.pushed_at // "?"')"
  stars="$(printf '%s' "$meta" | jq -r '.stargazers_count // "?"')"
  lic="$(printf '%s' "$meta" | jq -r '.license.spdx_id // "?"')"

  sha="$(api "/repos/${repo}/commits?per_page=1" | jq -r '.[0].sha // ""' 2>/dev/null)"
  tag="$(api "/repos/${repo}/releases/latest" | jq -r '.tag_name // ""' 2>/dev/null)"
  adv="$(api "/repos/${repo}/security-advisories" | jq -r 'if type=="array" then length else 0 end' 2>/dev/null)"

  prev_sha="$(jq -r --arg r "$repo" '.[$r].sha // ""' "$STATE")"
  prev_tag="$(jq -r --arg r "$repo" '.[$r].tag // ""' "$STATE")"

  if [ "$sha" != "$prev_sha" ] || [ "$tag" != "$prev_tag" ]; then
    changes=$((changes + 1))
    {
      echo
      echo "## ${repo}"
      echo
      echo "- commit: \`${sha:0:12}\` (was \`${prev_sha:0:12}\`) — https://github.com/${repo}/commit/${sha}"
      echo "- latest release: \`${tag:-none}\` (was \`${prev_tag:-none}\`) — https://github.com/${repo}/releases"
      echo "- pushed_at: ${pushed} · stars: ${stars} · license: ${lic}"
      echo "- open security advisories published: ${adv} — https://github.com/${repo}/security/advisories"
    } >> "$OUT"
  fi

  jq --arg r "$repo" --arg s "$sha" --arg t "$tag" --arg p "$pushed" \
     '.[$r] = {sha:$s, tag:$t, pushed_at:$p}' "$tmp_state" > "${tmp_state}.new" && mv "${tmp_state}.new" "$tmp_state"
done < <(jq -r '.repos[]?' "$WATCH")

# ---------------------------------------------------------------------- pages
while IFS= read -r url; do
  [ -z "$url" ] && continue
  code="$(curl -sS -m 20 -o /dev/null -w '%{http_code}' "$url" 2>/dev/null || echo 000)"
  echo "- page \`${url}\` → HTTP ${code} (checked $(date -u +%FT%TZ))" >> "$OUT"
done < <(jq -r '.urls[]?' "$WATCH")

if [ "$changes" -eq 0 ]; then
  {
    echo
    echo "_No watched repository changed since the last run._"
    echo
    echo "Next step for the agent: nothing to triage. If this repeats for a week, widen \`knowledge/watchlist.json\`."
  } >> "$OUT"
else
  {
    echo
    echo "## Next step (agent, not the workflow)"
    echo
    echo "Triage this inbox in the Codespace: \`docs/LEARNING_LOOP.md\` §4."
    echo "Nothing here is a skill yet. Nothing here may change policy."
  } >> "$OUT"
fi

mv "$tmp_state" "$STATE"
echo "wrote $OUT (changed repos: $changes)"
