#!/usr/bin/env bash
# bootstrap-workspace.sh: bring a fresh clone of the workspace to a verified state.
#
# It writes in two ways only: it initialises each submodule that
# verify-workspace.sh reports as missing, then it runs scripts/link-conductor.sh
# of the same root. Before any write it runs verify-workspace.sh and refuses,
# changing nothing, unless every submodule is ok or missing. A drifted, dirty,
# unpinned, unlisted or status-failed submodule, an unreadable manifest, or a
# missing path that is a symlink, sits below a symlink or holds files is a
# refusal. It never moves a submodule that is already present: choosing which
# side of a drift to keep is a human call. A failure during the init loop can
# leave the paths initialised before it. Exit 0 when the final
# verify-workspace.sh run is clean, 1 on a refusal or any failure, 2 on a bad
# argument.
set -u

usage() {
  echo "usage: bootstrap-workspace.sh [--root DIR]" >&2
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

SD=$(cd "$(dirname "$0")" && pwd -P) || exit 1
VER="$SD/verify-workspace.sh"
if [ "$HAVE_ROOT" -eq 1 ]; then
  arg=$ROOT
  ROOT=$(cd "$arg" 2>/dev/null && pwd -P) || {
    echo "bootstrap-workspace: no such root directory $arg"
    exit 1
  }
else
  ROOT=$(cd "$SD/.." && pwd -P) || exit 1
fi

refuse() {
  echo "bootstrap-workspace: refusing, nothing was changed"
  exit 1
}

out=$(bash "$VER" --root "$ROOT" 2>/dev/null)
if ! grep -Eq '^verify-workspace: [0-9]+ submodules, [0-9]+ ok, [0-9]+ findings$' <<<"$out"; then
  echo "$out"
  refuse
fi

missing=""
bad=0
while IFS= read -r line; do
  case "$line" in
    "verify-workspace: "*) continue ;;
  esac
  p=${line%%: *}
  st=${line#*: }
  case "$st" in
    ok) ;;
    missing)
      missing="$missing$p"$'\n'
      ;;
    *)
      echo "$line"
      bad=1
      ;;
  esac
done <<<"$out"

while IFS= read -r p; do
  [ -n "$p" ] || continue
  if [ -L "$ROOT/$p" ]; then
    echo "$p: is a symlink"
    bad=1
    continue
  fi
  if [ -e "$ROOT/$p" ] && { [ ! -d "$ROOT/$p" ] || [ -n "$(ls -A "$ROOT/$p" 2>/dev/null)" ]; }; then
    echo "$p: exists and is not an empty directory"
    bad=1
    continue
  fi
  a=$(dirname "$p")
  while [ "$a" != "." ] && [ ! -d "$ROOT/$a" ]; do
    a=$(dirname "$a")
  done
  if [ "$a" = "." ]; then
    want=$ROOT
  else
    want="$ROOT/$a"
  fi
  have=$(cd "$ROOT/$a" 2>/dev/null && pwd -P)
  if [ "$have" != "$want" ]; then
    echo "$p: a parent directory is a symlink or outside the root"
    bad=1
  fi
done <<<"$missing"

if [ ! -f "$ROOT/scripts/link-conductor.sh" ]; then
  echo "scripts/link-conductor.sh: not found in $ROOT"
  bad=1
fi
if [ "$bad" -ne 0 ]; then
  refuse
fi

while IFS= read -r p; do
  [ -n "$p" ] || continue
  if ! git -C "$ROOT" submodule update --init -- "$p"; then
    echo "bootstrap-workspace: init failed for $p"
    exit 1
  fi
done <<<"$missing"
if ! bash "$ROOT/scripts/link-conductor.sh"; then
  echo "bootstrap-workspace: link-conductor failed"
  exit 1
fi
if ! bash "$VER" --root "$ROOT"; then
  echo "bootstrap-workspace: verify failed after bootstrap"
  exit 1
fi
echo "bootstrap-workspace: done"
exit 0
