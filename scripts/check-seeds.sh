#!/usr/bin/env bash
# Scan tracked charter seed fragments for secret/personal patterns (ADR 0011).
# Scope: config/{claude,codex,agy} *.charter.* files, global instruction files (CLAUDE.md, AGENTS.md, GEMINI.md, rules/*.md) and config/claude/agents.
# Project-scope .claude/rules and .claude/skills are not scanned.
# Prints file:line and the pattern name only, never the matched text.
# CHECK_SEEDS_ROOT overrides the repo root (used for testing).
set -euo pipefail

root="${CHECK_SEEDS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

names=(github-token-ghp github-pat github-token-gho openai-style-key google-api-key env-block auth-json bearer-header home-path custom-endpoints trusted-workspaces)
regexes=('ghp_' 'github_pat_' 'gho_' 'sk-[A-Za-z0-9]{20,}' 'AIza[0-9A-Za-z_-]{30,}' '"env"' 'auth\.json' 'Bearer ' '/home/[A-Za-z0-9_.-]+' 'customEndpoints' 'trustedWorkspaces')

files=()
for d in claude codex agy; do
  dir="$root/config/$d"
  [ -d "$dir" ] || continue
  while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$dir" -type f -name '*.charter.*' -print0)
done
for d in claude codex agy; do
  dir="$root/config/$d"
  [ -d "$dir" ] || continue
  while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$dir" -maxdepth 1 -type f \( -name 'CLAUDE.md' -o -name 'AGENTS.md' -o -name 'GEMINI.md' \) -print0)
  [ -d "$dir/rules" ] && while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$dir/rules" -type f -name '*.md' -print0)
done
agents="$root/config/claude/agents"
if [ -d "$agents" ]; then
  while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$agents" -type f -print0)
fi

hits=0
if [ "${#files[@]}" -gt 0 ]; then
  for i in "${!regexes[@]}"; do
    while IFS= read -r loc; do
      [ -n "$loc" ] || continue
      echo "${loc#"$root"/}: matches ${names[$i]}"
      hits=1
    done < <(grep -nEH -e "${regexes[$i]}" "${files[@]}" | cut -d: -f1,2 || true)
  done
fi

if [ "$hits" -ne 0 ]; then
  echo "check-seeds: FAIL" >&2
  exit 1
fi
echo "check-seeds: clean (${#files[@]} files scanned)"
