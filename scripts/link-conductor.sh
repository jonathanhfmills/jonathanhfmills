#!/usr/bin/env bash
# Symlinks the shared conductor engine (conductor-engine/) into the project's own conductor/; creates any missing pieces.
# conductor/ holds the real, git-tracked track store (tracks/, tracks.md, archive/); the engine always supplies the rest.
# Idempotent: correct symlinks are left alone; an existing real file/dir or wrong link is an error, never overwritten.
# Usage: ./scripts/link-conductor.sh (run from anywhere, resolves the project root from the script location)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

[ -f conductor-engine/workflow.md ] || { echo "error: conductor-engine/ is missing or the engine submodule is not initialized (run git submodule update --init conductor-engine)" >&2; exit 1; }

mkdir -p conductor/tracks conductor/archive
if [ ! -e conductor/tracks.md ]; then
  printf '# Tracks Registry\n' > conductor/tracks.md
fi

# Engine entries, relative to conductor-engine/; links are relative to conductor/
fail=0
for name in workflow.md index.md product.md product-guidelines.md tech-stack.md agents hooks code_styleguides; do
  [ -e "conductor-engine/$name" ] || continue
  link="conductor/$name"
  target="../conductor-engine/$name"
  if [ -L "$link" ] && [ "$(readlink "$link")" = "$target" ]; then
    continue
  fi
  if [ -e "$link" ] || [ -L "$link" ]; then
    echo "error: $link already exists and is not a symlink to $target; refusing to overwrite" >&2
    fail=1
    continue
  fi
  ln -s "$target" "$link"
  echo "linked $link -> $target"
done

# Governance docs live in the engine; the workspace root links to them (conductor-engine/LICENSE.md is added once a license is chosen)
for name in SECURITY.md CONTRIBUTING.md LICENSE.md CODE_OF_CONDUCT.md SUPPORT.md; do
  [ -e "conductor-engine/$name" ] || continue
  target="conductor-engine/$name"
  if [ -L "$name" ] && [ "$(readlink "$name")" = "$target" ]; then
    continue
  fi
  if [ -e "$name" ] || [ -L "$name" ]; then
    echo "error: $name already exists and is not a symlink to $target; refusing to overwrite" >&2
    fail=1
    continue
  fi
  ln -s "$target" "$name"
  echo "linked $name -> $target"
done

exit "$fail"
