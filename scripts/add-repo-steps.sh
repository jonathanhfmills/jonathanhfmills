#!/usr/bin/env bash
# add-repo-steps.sh: print the steps that add a project as a submodule.
#
# Read-only. It checks NAME and URL, then prints the commands to run. It never
# runs git submodule add, never stages and never commits: nothing in the
# workspace changes. Run the printed steps yourself, in order.
#
# Usage: add-repo-steps.sh [--root DIR] NAME URL
#   NAME  one path component, letters, digits, dot, underscore and hyphen, and it
#         starts with a letter or digit. The submodule path is src/NAME.
#   URL   https://..., ssh://... or git@host:path, with only the characters
#         letters, digits and . _ ~ : / @ % + = , - (no quoting is ever needed).
# Option --root DIR sets the workspace root. The default is the parent of the
# directory holding this script, resolved with cd and pwd -P.
# Exit 0 after printing the steps, 1 when a check refuses, 2 on a bad argument.
# Messages go to stdout on purpose, so the Makefile and the tests see one stream.
set -u

ROOT=""
HAVE_ROOT=0
POS=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --root)
      if [ "$#" -lt 2 ]; then
        exit 2
      fi
      ROOT=$2
      HAVE_ROOT=1
      shift 2
      ;;
    -*)
      exit 2
      ;;
    *)
      POS+=("$1")
      shift
      ;;
  esac
done

if [ "${#POS[@]}" -ne 2 ]; then
  echo "usage: add-repo-steps.sh [--root DIR] NAME URL"
  echo "usage: make add-repo-steps REPO_NAME=<name> REPO_URL=<url>"
  exit 2
fi
NAME=${POS[0]}
URL=${POS[1]}

if [ "$HAVE_ROOT" -eq 0 ]; then
  ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
fi
if [ ! -d "$ROOT" ]; then
  echo "add-repo-steps: no such root directory $ROOT"
  exit 1
fi
ROOT=$(cd "$ROOT" && pwd -P)
top=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null)
if [ "$top" != "$ROOT" ]; then
  echo "add-repo-steps: not a git work tree: $ROOT"
  exit 1
fi

if ! [[ "$NAME" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  echo "add-repo-steps: bad name (letters, digits, . _ - only, starting with a letter or digit)"
  exit 1
fi
if ! [[ "$URL" =~ ^(https://|ssh://)[A-Za-z0-9._~:/@%+=,-]+$ ]] && ! [[ "$URL" =~ ^git@[A-Za-z0-9.-]+:[A-Za-z0-9._~/%+=,-]+$ ]]; then
  echo "add-repo-steps: bad url (accepted: https://..., ssh://..., git@host:path)"
  exit 1
fi

P="src/$NAME"
if [ -e "$ROOT/$P" ] || [ -L "$ROOT/$P" ]; then
  echo "add-repo-steps: $P already exists"
  exit 1
fi
if [ -f "$ROOT/.gitmodules" ] && awk -v p="$P" '
  { s = $0; sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s) }
  s ~ /^path[ \t]*=/ { v = s; sub(/^path[ \t]*=[ \t]*/, "", v); if (v == p) f = 1 }
  END { exit f ? 0 : 1 }' "$ROOT/.gitmodules"; then
  echo "add-repo-steps: $P is already listed in .gitmodules"
  exit 1
fi
if [ -n "$(git -C "$ROOT" ls-files -s -- "$P" 2>/dev/null)" ]; then
  echo "add-repo-steps: $P is already in the index"
  exit 1
fi

echo "add-repo-steps: nothing was changed. Run these steps yourself, in order:"
echo "1. git submodule add $URL $P"
echo "2. make verify"
echo "3. git add .gitmodules $P && git commit -m \"chore: Add $NAME submodule\""
echo "Stop at the first step that fails. Review git status before step 3."
exit 0
