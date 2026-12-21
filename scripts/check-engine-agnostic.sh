#!/usr/bin/env bash
# Scan the pinned conductor-engine checkout for owner-specific terms.
# The engine must stay agnostic: a fork gets predictable defaults and its own overrides.
# The identity terms are derived when the script runs, so no personal value is written here:
# the home directory ($HOME, from the environment), and the owner of the origin remote URL
# and the author name of HEAD, both read from the repository that holds this script. The
# three values need not belong to one person. A value that is missing or shorter than 4
# characters is not searched, so coverage changes if the author of HEAD changes. In a fork
# the script searches for the values its own environment and repository yield.
# The repository name and the owner domain are kept as literals (STATIC_PATTERN below).
# Usage: scripts/check-engine-agnostic.sh [engine_dir]    (default: <repo root>/conductor-engine)
#        scripts/check-engine-agnostic.sh --self-test
# Exit 0: clean. Exit 1: at least one hit. Exit 2: usage error or no file scanned.
set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

# Terms kept as literals. Add a term here when a new kind of owner-specific text appears.
STATIC_PATTERN='git-orchestrator|hellfireae\.com'
# Engine paths to scan, relative to the engine checkout. Missing paths are skipped.
SCAN_PATHS=(workflow.md docs hooks scripts git-hooks)

# Escape the regex metacharacters of one value so grep -E reads it literally.
esc() {
  printf '%s' "$1" | sed 's#[][\\.*^$(){}?+|]#\\&#g'
}

# build_pattern HOME OWNER AUTHOR: print the grep -E pattern for one identity.
# The home term must not run on into a longer name, so /home/ann does not match /home/ann-lee.
build_pattern() {
  local p="$STATIC_PATTERN" v
  if [ "${#1}" -ge 4 ]; then p="$p|$(esc "$1")([^A-Za-z0-9_-]|\$)"; fi
  for v in "$2" "$3"; do
    if [ "${#v}" -ge 4 ]; then p="$p|$(esc "$v")"; fi
  done
  printf '%s' "$p"
}

scan() {
  local engine="$1" p n=0 hits=0 f rc listing
  local -a files=()
  for p in "${SCAN_PATHS[@]}"; do
    [ -e "$engine/$p" ] || continue
    listing="$(find "$engine/$p" -type f -print0 | tr '\0' '\n'; exit "${PIPESTATUS[0]}")" || {
      echo "check-engine-agnostic: find failed under $engine/$p" >&2
      return 2
    }
    while IFS= read -r f; do [ -n "$f" ] && files+=("$f"); done <<< "$listing"
  done
  n=${#files[@]}
  if [ "$n" -eq 0 ]; then
    echo "check-engine-agnostic: no files scanned under $engine" >&2
    return 2
  fi
  grep -nIE -- "$PATTERN" "${files[@]}"
  rc=$?
  case "$rc" in
    0) hits=1 ;;
    1) hits=0 ;;
    *) echo "check-engine-agnostic: grep failed (exit $rc)" >&2; return 2 ;;
  esac
  echo "check-engine-agnostic: scanned $n files, hits: $hits"
  return "$hits"
}

self_test() {
  local tmp rc fail=0 PATTERN
  tmp="$(mktemp -d)" || return 2
  trap 'rm -rf "$tmp"' RETURN
  # Fixture identity: invented values, independent of the checkout the script runs in.
  PATTERN="$(build_pattern /home/fixtureuser fixture.owner "Fixture Author")"
  mkdir -p "$tmp/good" "$tmp/bad" "$tmp/empty" "$tmp/near" "$tmp/owner" "$tmp/dot"
  printf 'Generic workflow text.\n' > "$tmp/good/workflow.md"
  printf 'See /home/fixtureuser/notes for details.\n' > "$tmp/bad/workflow.md"
  printf 'Path /home/fixtureuser-smith/x is another user.\n' > "$tmp/near/workflow.md"
  printf 'Owned by fixture.owner here.\n' > "$tmp/owner/workflow.md"
  printf 'Owned by fixtureXowner here.\n' > "$tmp/dot/workflow.md"
  scan "$tmp/good" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || { echo "self-test FAIL: clean fixture exited $rc, want 0"; fail=1; }
  scan "$tmp/bad" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 1 ] || { echo "self-test FAIL: seeded fixture exited $rc, want 1"; fail=1; }
  scan "$tmp/near" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || { echo "self-test FAIL: near-miss fixture exited $rc, want 0"; fail=1; }
  scan "$tmp/owner" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 1 ] || { echo "self-test FAIL: owner fixture exited $rc, want 1"; fail=1; }
  scan "$tmp/dot" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || { echo "self-test FAIL: escaped-dot fixture exited $rc, want 0"; fail=1; }
  scan "$tmp/empty" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] || { echo "self-test FAIL: empty fixture exited $rc, want 2"; fail=1; }
  [ "$fail" -eq 0 ] && echo "self-test PASS: clean=0 seeded=1 near-miss=0 owner=1 escaped-dot=0 empty=2"
  return "$fail"
}

if [ "$#" -gt 1 ]; then echo "usage: $0 [engine_dir | --self-test]" >&2; exit 2; fi
if [ "${1:-}" = "--self-test" ]; then self_test; exit $?; fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
origin_url="$(git -C "$root" remote get-url origin 2>/dev/null)" || origin_url=""
owner="$(printf '%s\n' "$origin_url" | sed -n -E 's#^([A-Za-z][A-Za-z0-9+.-]*://[^/]*/|[^/:@]+@[^:/]+:)([^/]+)/.*#\2#p')"
author="$(git -C "$root" log -1 --format=%an HEAD 2>/dev/null)" || author=""
PATTERN="$(build_pattern "${HOME:-}" "$owner" "$author")"
scan "${1:-$root/conductor-engine}"
exit $?
