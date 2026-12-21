#!/usr/bin/env bash
# verify-workspace.sh: read-only report on the workspace submodules.
#
# Read-only. For every path listed in .gitmodules it prints one line. The states
# are ok, missing, unpinned, drifted, dirty, status-failed and unlisted. "ok"
# means the checkout is present, sits at the pinned commit and reports no
# changes. Listed paths print first, in .gitmodules order. Unlisted gitlinks
# follow, in index order. The last line gives the totals. Exit 0 when there are
# no findings, 1 on any finding or fatal problem, 2 on a bad argument.
#
# The manifest is .gitmodules plus the gitlinks recorded in the index. A gitlink
# that .gitmodules does not list is reported as unlisted. The pinned commit is
# the one recorded in the index (index pin), read once with git ls-files.
#
# Option --root DIR sets the root. The default is the parent of the directory
# holding this script, resolved with cd and pwd -P.
#
# Scope of dirty: what git status reports inside each submodule with untracked
# files listed in normal mode (the status call sets that mode itself). Settings
# that can hide tracked changes are out of scope and are not pinned here:
# diff.ignoreSubmodules, core.fileMode, the index flags assume-unchanged and
# skip-worktree, a submodule.<name>.ignore setting, and git-ignored files.
#
# A path value or section name that contains whitespace is refused. A backslash
# anywhere in .gitmodules is refused, because git reads escapes and line
# continuations through a backslash and the line-based checks cannot see them.
# Same-name duplicate section headers fail closed: the script refuses to trust
# .gitmodules rather than guess which copy git would use.
#
# Fatal messages go to stdout on purpose, so the Makefile and the tests see one
# stream. The usage line goes to stderr.
#
# This script never runs git submodule update, git checkout, git add, git commit
# or scripts/link-conductor.sh. It never writes to the parent repository.

set -u

usage() {
  echo "usage: verify-workspace.sh [--root DIR]" >&2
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
    *)
      usage
      ;;
  esac
done

if [ "$HAVE_ROOT" -eq 1 ]; then
  arg=$ROOT
  ROOT=$(cd "$arg" 2>/dev/null && pwd -P) || {
    echo "verify-workspace: no such root directory $arg"
    exit 1
  }
else
  ROOT=$(cd "$(dirname "$0")/.." && pwd -P) || exit 1
fi

cannot_read() {
  echo "verify-workspace: cannot read .gitmodules in $ROOT"
  exit 1
}

if [ ! -f "$ROOT/.gitmodules" ]; then
  echo "verify-workspace: no .gitmodules in $ROOT"
  exit 1
fi
# The manifest must be readable before git is asked about it. An unreadable
# file would otherwise look like an empty manifest (git exits 1 for both).
if [ ! -r "$ROOT/.gitmodules" ]; then
  cannot_read
fi

# Paths from .gitmodules, in file order. No pipe here, so the status is seen.
cfg=$(git -C "$ROOT" config -f .gitmodules --get-regexp '^submodule\..*\.path$' 2>/dev/null); crc=$?
if [ "$crc" -ne 0 ] && [ "$crc" -ne 1 ]; then
  cannot_read
fi
paths=$(awk '{print $2}' <<<"$cfg")

# Section names known to git, from every submodule key.
names=$(git -C "$ROOT" config -f "$ROOT/.gitmodules" --name-only --get-regexp '^submodule\.' 2>/dev/null); nrc=$?
if [ "$nrc" -ne 0 ] && [ "$nrc" -ne 1 ]; then
  cannot_read
fi
nstanzas=$(sed 's/^submodule\.\(.*\)\.[^.]*$/\1/' <<<"$names" | sort -u | grep -c .)

# The raw file, read without comment stripping, for the header and backslash counts.
raw=$(cat -- "$ROOT/.gitmodules" 2>/dev/null); hrc=$?
if [ "$hrc" -ne 0 ]; then
  cannot_read
fi

# Counts that check the stanzas against each other. All five run whatever crc is.
nodd=$(printf '%s' "$cfg" | grep -vc -e '^submodule\.[^[:space:]]*\.path\( [^[:space:]]*\)\{0,1\}$')
nback=$(grep -c '\\' <<<"$raw")
npaths=$(grep -c . <<<"$paths")
npnames=$(awk '$2 != "" {print $1}' <<<"$cfg" | sed 's/^submodule\.//; s/\.path$//' | sort -u | grep -c .)
nheaders=$(grep -io '\[[[:space:]]*submodule[^]]' <<<"$raw" | wc -l)

if [ "$nodd" -ne 0 ]; then
  echo "verify-workspace: cannot trust .gitmodules in $ROOT (a path or section name contains whitespace)"
  exit 1
fi
if [ "$nback" -ne 0 ]; then
  echo "verify-workspace: cannot trust .gitmodules in $ROOT (a backslash is not supported)"
  exit 1
fi
if [ "$npaths" -ne "$nstanzas" ]; then
  echo "verify-workspace: cannot trust .gitmodules in $ROOT (a section has no path)"
  exit 1
fi
if [ "$npnames" -ne "$nstanzas" ]; then
  echo "verify-workspace: cannot trust .gitmodules in $ROOT (a section has no path)"
  exit 1
fi
if [ "$nheaders" -ne "$nstanzas" ]; then
  echo "verify-workspace: cannot trust .gitmodules in $ROOT (a section has no path)"
  exit 1
fi

# Gitlinks recorded in the index, read once before the loop so a failed read is seen.
gl=$(git -C "$ROOT" ls-files -s 2>/dev/null); lrc=$?
if [ "$lrc" -ne 0 ]; then
  cannot_read
fi

rootp=$(cd "$ROOT" && pwd -P)
total=0
ok=0

add() {
  if [ -n "$states" ]; then
    states="$states $1"
  else
    states="$1"
  fi
}

while IFS= read -r p; do
  [ -n "$p" ] || continue
  total=$((total + 1))
  pinned=$(awk -F'\t' -v p="$p" '$2 == p { split($1, a, " "); if (a[1] == "160000" && a[3] == "0") print a[2] }' <<<"$gl")
  if [ -z "$pinned" ]; then
    echo "$p: unpinned"
    continue
  fi
  abs=$(cd "$ROOT/$p" 2>/dev/null && pwd -P)
  top=$(git -C "$ROOT/$p" rev-parse --show-toplevel 2>/dev/null)
  if [ ! -d "$ROOT/$p" ] || [ -z "$abs" ] || [ "$top" != "$abs" ] || [ "$abs" != "$rootp/$p" ]; then
    echo "$p: missing"
    continue
  fi
  head=$(git -C "$ROOT/$p" rev-parse HEAD 2>/dev/null)
  states=""
  if [ "$head" != "$pinned" ]; then
    add "drifted (pinned ${pinned:0:12}, head ${head:0:12})"
  fi
  st=$(git --no-optional-locks -C "$ROOT/$p" status --porcelain --untracked-files=normal 2>/dev/null); src=$?
  if [ "$src" -ne 0 ]; then
    add "status-failed"
  else
    if [ -n "$st" ]; then
      add "dirty"
    fi
  fi
  if [ -z "$states" ]; then
    echo "$p: ok"
    ok=$((ok + 1))
  else
    echo "$p: $states"
  fi
done <<<"$paths"

# Gitlinks the manifest does not list. Always a finding, never ok.
gls=$(awk -F'\t' '$1 ~ /^160000 / {print $2}' <<<"$gl")
while IFS= read -r g; do
  [ -n "$g" ] || continue
  if ! grep -Fxq -- "$g" <<<"$paths"; then
    echo "$g: unlisted"
    total=$((total + 1))
  fi
done <<<"$gls"

m=$((total - ok))
echo "verify-workspace: $total submodules, $ok ok, $m findings"
if [ "$m" -eq 0 ]; then
  exit 0
fi
exit 1
