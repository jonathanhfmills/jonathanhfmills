#!/usr/bin/env bash
# Scan the pinned conductor-engine checkout for owner-specific terms.
# The engine must stay agnostic: a fork gets predictable defaults and its own overrides.
# Usage: scripts/check-engine-agnostic.sh [engine_dir]    (default: <repo root>/conductor-engine)
#        scripts/check-engine-agnostic.sh --self-test
# Exit 0: clean. Exit 1: at least one hit. Exit 2: usage error or no file scanned.
set -u

# Owner-specific terms. Add a term here when a new kind of owner-specific text appears.
PATTERN='/home/jon([^A-Za-z0-9_-]|$)|jonathanhfmills|git-orchestrator|Jonathan Mills|hellfireae\.com'
# Engine paths to scan, relative to the engine checkout. Missing paths are skipped.
SCAN_PATHS=(workflow.md docs hooks scripts git-hooks)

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
  local tmp rc fail=0
  tmp="$(mktemp -d)" || return 2
  trap 'rm -rf "$tmp"' RETURN
  mkdir -p "$tmp/good" "$tmp/bad" "$tmp/empty"
  printf 'Generic workflow text.\n' > "$tmp/good/workflow.md"
  printf 'See /home/jon/notes for details.\n' > "$tmp/bad/workflow.md"
  mkdir -p "$tmp/near"
  printf 'Path /home/jon-smith/x is another user.\n' > "$tmp/near/workflow.md"
  scan "$tmp/good" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || { echo "self-test FAIL: clean fixture exited $rc, want 0"; fail=1; }
  scan "$tmp/bad" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 1 ] || { echo "self-test FAIL: seeded fixture exited $rc, want 1"; fail=1; }
  scan "$tmp/near" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 0 ] || { echo "self-test FAIL: near-miss fixture exited $rc, want 0"; fail=1; }
  scan "$tmp/empty" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] || { echo "self-test FAIL: empty fixture exited $rc, want 2"; fail=1; }
  [ "$fail" -eq 0 ] && echo "self-test PASS: clean=0 seeded=1 near-miss=0 empty=2"
  return "$fail"
}

if [ "$#" -gt 1 ]; then echo "usage: $0 [engine_dir | --self-test]" >&2; exit 2; fi
if [ "${1:-}" = "--self-test" ]; then self_test; exit $?; fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scan "${1:-$root/conductor-engine}"
exit $?
