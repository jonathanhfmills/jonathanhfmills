#!/usr/bin/env bash
# scan-secrets.sh: report tracked files that contain credential-shaped text.
#
# Read-only. It searches every tracked regular file that is not a symlink, for
# eight fixed patterns (text files only, extended regular expressions, case
# sensitive) and prints `<path>:<line>: <pattern name>` for each matching line.
# It never prints a matched value. Out of scope: untracked files, file names,
# binary files, git history and submodule contents. A short fixed list cannot
# prove that a repository holds no secrets. Exit 0 when nothing matches, 1 on a
# finding or any failure (no work tree, no tracked-file listing, a file that
# cannot be read), 2 on a bad argument.
set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

usage() {
  echo "usage: scan-secrets.sh [--root DIR]" >&2
  exit 2
}

ROOT=""
HAVE_ROOT=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --root)
      [ "$#" -ge 2 ] || usage
      ROOT=$2
      HAVE_ROOT=1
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
    echo "scan-secrets: no such root directory $arg"
    exit 1
  }
fi
top=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || top=""
if [ "$top" != "$ROOT" ]; then
  echo "scan-secrets: not a git work tree: $ROOT"
  exit 1
fi

NAMES=(github-token-ghp github-pat github-token-gho openai-style-key google-api-key private-key slack-token aws-access-key)
RES=(
  'ghp_[A-Za-z0-9]{20,}'
  'github_pat_[A-Za-z0-9_]{20,}'
  'gho_[A-Za-z0-9]{20,}'
  'sk-[A-Za-z0-9]{20,}'
  'AIza[0-9A-Za-z_-]{30,}'
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'
  'xox[bap]-[0-9A-Za-z-]{10,}'
  'AKIA[0-9A-Z]{16}'
)
echo "scan-secrets: patterns: ${NAMES[*]}"

lst=$(mktemp) || exit 1
trap 'rm -f "$lst"' EXIT
if ! git -C "$ROOT" ls-files -z > "$lst" 2>/dev/null; then
  echo "scan-secrets: cannot list tracked files in $ROOT"
  exit 1
fi

files=0
findings=0
failed=0
while IFS= read -r -d '' f; do
  [ -f "$ROOT/$f" ] && [ ! -L "$ROOT/$f" ] || continue
  files=$((files + 1))
  i=0
  while [ "$i" -lt "${#RES[@]}" ]; do
    out=$(grep -I -n -E -e "${RES[$i]}" -- "$ROOT/$f" 2>/dev/null)
    rc=$?
    if [ "$rc" -gt 1 ]; then
      echo "scan-secrets: cannot read $f"
      failed=1
      break
    elif [ "$rc" -eq 0 ]; then
      while IFS= read -r l; do
        echo "$f:${l%%:*}: ${NAMES[$i]}"
        findings=$((findings + 1))
      done <<<"$out"
    fi
    i=$((i + 1))
  done
done < "$lst"
echo "scan-secrets: $files files, ${#RES[@]} patterns, $findings findings"
[ "$failed" -eq 0 ] && [ "$findings" -eq 0 ] || exit 1
exit 0
