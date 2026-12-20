#!/usr/bin/env bash
set -u
root="${CHECK_STANDING_RULES_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# load REL: sets SECTION to the "- " bullets of the Standing rules section of root/REL.
# Returns 2 after printing a missing: line when the file or its section is absent or empty.
load() {
  local f="$root/$1"
  if [ ! -f "$f" ] || ! grep -q '^## Standing rules$' "$f"; then
    echo "missing: $1 has no Standing rules section"
    return 2
  fi
  SECTION=$(awk '
    /^## Standing rules$/ { in_s = 1; next }
    in_s && /^## / { in_s = 0 }
    in_s && /^- / { print }
  ' "$f")
  if [ -z "$SECTION" ]; then
    echo "missing: $1 Standing rules section has no bullets"
    return 2
  fi
  return 0
}

load config/claude/CLAUDE.md || exit 2
claude_sec=$SECTION
load config/codex/AGENTS.md || exit 2
codex_sec=$SECTION
load config/agy/GEMINI.md || exit 2
agy_sec=$SECTION

if [ "$codex_sec" != "$agy_sec" ]; then
  echo "drift: config/codex/AGENTS.md and config/agy/GEMINI.md Standing rules differ"
  exit 1
fi

shared=$(grep -Fx -f <(printf '%s\n' "$codex_sec") <<< "$claude_sec")
if [ "$shared" != "$codex_sec" ]; then
  echo "drift: config/claude/CLAUDE.md shared Standing rules bullets differ from config/codex/AGENTS.md (missing, reordered or repeated)"
  exit 1
fi

n=$(printf '%s\n' "$codex_sec" | wc -l)
echo "ok: $n shared Standing rules bullets match"
exit 0
