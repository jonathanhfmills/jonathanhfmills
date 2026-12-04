#!/usr/bin/env bash
# Snapshot every Lucid memory DB into config/lucid/ (sqlite online backup, safe
# while Lucid is writing in WAL mode), then commit and push the result so the
# data survives loss of this machine. One fixed-name file per DB: git history
# is the version history. NOTE: this repo is public and the snapshots hold raw
# conversation text.
set -euo pipefail

SRC="${LUCID_DIR:-$HOME/.lucid}"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$REPO/config/lucid"

mkdir -p "$DEST"
shopt -s nullglob
for db in "$SRC"/memory*.db; do
    out="$DEST/$(basename "$db")"
    tmp="$out.tmp"
    rm -f "$tmp"
    sqlite3 "$db" ".backup '$tmp'"
    [ "$(sqlite3 "$tmp" 'pragma integrity_check')" = ok ] || { echo "integrity check failed: $db" >&2; rm -f "$tmp"; exit 1; }
    mv "$tmp" "$out"
    echo "backed up $db -> $out"
done

# Commit only config/lucid so unrelated working-tree changes are never swept in.
git -C "$REPO" add -A -- config/lucid
if git -C "$REPO" diff --cached --quiet -- config/lucid; then
    echo "no changes to commit"
    exit 0
fi
git -C "$REPO" -c user.name="Lucid Backup" -c user.email="lucid-backup@localhost" \
    commit -q -m "chore: Back up Lucid memory DBs" -- config/lucid
git -C "$REPO" push -q origin HEAD
echo "pushed"
