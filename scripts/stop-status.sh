#!/usr/bin/env bash
# Stop hook: show open GitHub issues and track plan progress every time Claude stops.
# Informational only: always exits 0 and never blocks the stop.
cd "$(dirname "$0")/.." || exit 0

out=""
add() { out+="$1"$'\n'; }

add "== GitHub issues (open) =="
for repo in jonathanhfmills/jonathanhfmills HellFireAE/HellFireAE; do
  add "-- $repo"
  rows=$(env -u GITHUB_TOKEN timeout 10 gh issue list --repo "$repo" --state open --limit 15 \
    --json number,title,updatedAt --template '{{range .}}#{{.number}}  {{.title}}  (updated {{timeago .updatedAt}}){{"\n"}}{{end}}' 2>&1) \
    || rows="(gh failed: ${rows%%$'\n'*})"
  add "${rows:-(none)}"
done

add "== Track plans =="
for p in conductor/tracks/*/plan.md; do
  [ -f "$p" ] || continue
  done_n=$(grep -cE '^\s*- \[x\]' "$p"); todo_n=$(grep -cE '^\s*- \[ \]' "$p")
  [ "$todo_n" -eq 0 ] && continue
  next=$(grep -m1 -E '^\s*- \[ \]' "$p" | sed -E 's/^\s*- \[ \] *//' | cut -c1-90)
  add "$(basename "$(dirname "$p")"): ${done_n} done, ${todo_n} open. Next: ${next}"
done

python3 -c 'import json,sys; print(json.dumps({"systemMessage": sys.stdin.read()}))' <<<"$out"
exit 0
