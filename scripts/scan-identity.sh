#!/usr/bin/env bash
# scan-identity.sh: report tracked files that carry the identity of this checkout's owner.
#
# Read-only. It derives four values from the checkout itself, so no personal
# value is written in this file: the owner slug of the origin remote URL (or of
# the URL given with --origin-url, which skips the remote lookup), the
# home directory ($HOME), and the author name and author email of HEAD. It
# searches every tracked regular file that is not a symlink (fixed strings,
# case-sensitive, text files only) and prints `<path>:<line>: <pattern name>`
# for each matching line. It never prints a matched value. A value shorter
# than 4 characters is not searched. Out of scope: file names, binary files,
# untracked files, other cases and spellings of a value, and submodule
# contents. Exit 0 when nothing matches, 1 on a finding or any failure (no work
# tree, no derivable value, a file that cannot be read), 2 on a bad argument.
set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

usage() {
  echo "usage: scan-identity.sh [--root DIR] [--origin-url URL]" >&2
  exit 2
}

ROOT=""
HAVE_ROOT=0
ORIGIN_URL=""
HAVE_URL=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --root)
      [ "$#" -ge 2 ] || usage
      ROOT=$2
      HAVE_ROOT=1
      shift 2
      ;;
    --origin-url)
      [ "$#" -ge 2 ] || usage
      ORIGIN_URL=$2
      HAVE_URL=1
      shift 2
      ;;
    *) usage ;;
  esac
done
if [ "$HAVE_ROOT" -eq 0 ]; then
  ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P) || exit 1
else
  arg=$ROOT
  ROOT=$(cd -- "$arg" 2>/dev/null && pwd -P) || {
    echo "scan-identity: no such root directory $arg"
    exit 1
  }
fi
top=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || top=""
if [ "$top" != "$ROOT" ]; then
  echo "scan-identity: not a git work tree: $ROOT"
  exit 1
fi

names=()
vals=()
add() {
  if [ "${#2}" -ge 4 ]; then
    names+=("$1")
    vals+=("$2")
  fi
}
url=""
if [ "$HAVE_URL" -eq 1 ]; then
  url=$ORIGIN_URL
else
  url=$(git -C "$ROOT" remote get-url origin 2>/dev/null) || url=""
fi
owner=$(printf '%s\n' "$url" | sed -n -E 's#^([A-Za-z][A-Za-z0-9+.-]*://[^/]*/|[^/:@]+@[^:/]+:)([^/]+)/.*#\2#p')
add origin-owner "$owner"
add home-path "${HOME:-}"
add author-name "$(git -C "$ROOT" log -1 --format=%an HEAD 2>/dev/null)"
add author-email "$(git -C "$ROOT" log -1 --format=%ae HEAD 2>/dev/null)"
if [ "${#vals[@]}" -eq 0 ]; then
  echo "scan-identity: no identity values could be derived"
  exit 1
fi
echo "scan-identity: patterns: ${names[*]}"

lst=$(mktemp) || exit 1
trap 'rm -f "$lst"' EXIT
if ! git -C "$ROOT" ls-files -z > "$lst" 2>/dev/null; then
  echo "scan-identity: cannot list tracked files in $ROOT"
  exit 1
fi

files=0
findings=0
failed=0
while IFS= read -r -d '' f; do
  [ -f "$ROOT/$f" ] && [ ! -L "$ROOT/$f" ] || continue
  files=$((files + 1))
  i=0
  while [ "$i" -lt "${#vals[@]}" ]; do
    out=$(grep -I -n -F -e "${vals[$i]}" -- "$ROOT/$f" 2>/dev/null)
    rc=$?
    if [ "$rc" -gt 1 ]; then
      echo "scan-identity: cannot read $f"
      failed=1
      break
    elif [ "$rc" -eq 0 ]; then
      while IFS= read -r l; do
        echo "$f:${l%%:*}: ${names[$i]}"
        findings=$((findings + 1))
      done <<<"$out"
    fi
    i=$((i + 1))
  done
done < "$lst"
echo "scan-identity: $files files, ${#vals[@]} patterns, $findings findings"
[ "$failed" -eq 0 ] && [ "$findings" -eq 0 ] || exit 1
exit 0
