#!/usr/bin/env bash
# Seed charter config fragments into the live Claude/Codex/Agy configs.
# Dry-run by default. Flags: --apply, --no-hooks. Honours HOME override.
set -euo pipefail

APPLY=0; HOOKS=1
for a in "$@"; do
  case "$a" in
    --apply) APPLY=1 ;;
    --no-hooks) HOOKS=0 ;;
    -h|--help) echo "usage: $0 [--apply] [--no-hooks]"; exit 0 ;;
    *) echo "unknown arg: $a" >&2; exit 2 ;;
  esac
done

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SEED="$REPO/config"
CLAUDE_LIVE="$HOME/.claude/settings.json"
CODEX_LIVE="$HOME/.codex/config.toml"
AGY_LIVE="$HOME/.gemini/antigravity-cli/settings.json"
HOOK_PROBE="$HOME/.claude/hooks/hfae/config/.claude/hooks/compas.sh"
TS="$(date +%Y%m%d%H%M%S)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

command -v jq >/dev/null || { echo "jq required" >&2; exit 1; }

# write_live <live> <new> : backup (600), temp, mv
write_live() {
  local live="$1" new="$2" dir
  dir="$(dirname "$live")"; mkdir -p "$dir"
  if [ -f "$live" ]; then
    cp -p "$live" "$live.bak.$TS"; chmod 600 "$live.bak.$TS"
  fi
  cp "$new" "$live.tmp.$$"
  [ -f "$live" ] && chmod --reference="$live" "$live.tmp.$$"
  mv "$live.tmp.$$" "$live"
}

# --- Claude ---
echo "== claude: $CLAUDE_LIVE"
use_hooks=$HOOKS
if [ "$HOOKS" = 1 ] && [ ! -f "$HOOK_PROBE" ]; then
  echo "WARN: hfae clone missing ($HOOK_PROBE); skipping hooks" >&2
  use_hooks=0
fi
if [ -f "$CLAUDE_LIVE" ]; then cp "$CLAUDE_LIVE" "$TMP/c.old"; else echo '{}' > "$TMP/c.old"; fi
jq --slurpfile seed "$SEED/claude/settings.charter.json" --argjson uh "$use_hooks" '
  def ishfae: ((.hooks // []) | any(.command? // "" | contains("hooks/hfae")));
  ($seed[0]) as $s
  | .permissions.deny = (reduce (((.permissions.deny // []) + $s.permissions.deny)[]) as $x ([]; if index($x) == null then . + [$x] else . end))
  | if $uh == 1 then
      .hooks = (reduce ($s.hooks | keys[]) as $ev (
        (.hooks // {});
        .[$ev] = (((.[$ev] // []) | map(select(ishfae | not))) + $s.hooks[$ev])))
    else . end
' "$TMP/c.old" > "$TMP/c.new"
if [ "$APPLY" = 1 ]; then
  if cmp -s "$TMP/c.old" "$TMP/c.new"; then echo "unchanged"; else write_live "$CLAUDE_LIVE" "$TMP/c.new"; echo "applied"; fi
else
  jq 'del(.env)' "$TMP/c.old" > "$TMP/c.old.s"; jq 'del(.env)' "$TMP/c.new" > "$TMP/c.new.s"
  diff -u --label live --label seeded "$TMP/c.old.s" "$TMP/c.new.s" || true
fi

# --- Codex ---
echo "== codex: $CODEX_LIVE"
BLOCK="$SEED/codex/config.charter.toml"
if [ -f "$CODEX_LIVE" ]; then cp "$CODEX_LIVE" "$TMP/x.old"; else : > "$TMP/x.old"; fi
if grep -q '^# >>> charter' "$TMP/x.old"; then
  awk -v blk="$BLOCK" '
    /^# >>> charter/ { while ((getline l < blk) > 0) print l; skip=1; next }
    /^# <<< charter/ { skip=0; next }
    !skip { print }' "$TMP/x.old" > "$TMP/x.new"
else
  { cat "$TMP/x.old"; [ -s "$TMP/x.old" ] && echo; cat "$BLOCK"; } > "$TMP/x.new"
fi
if [ "$APPLY" = 1 ]; then
  if cmp -s "$TMP/x.old" "$TMP/x.new"; then echo "unchanged"; else write_live "$CODEX_LIVE" "$TMP/x.new"; echo "applied"; fi
else
  # show only the charter block region, old vs new
  blockof() { awk '/^# >>> charter/{p=1} p{print} /^# <<< charter/{p=0}' "$1"; }
  blockof "$TMP/x.old" > "$TMP/x.old.b"; blockof "$TMP/x.new" > "$TMP/x.new.b"
  diff -u --label live-block --label seeded-block "$TMP/x.old.b" "$TMP/x.new.b" || true
fi

# --- Agy ---
echo "== agy: $AGY_LIVE"
if [ -f "$AGY_LIVE" ]; then
  jq --slurpfile seed "$SEED/agy/settings.charter.json" '. * $seed[0]' "$AGY_LIVE" > "$TMP/a.new"
  if jq -e --slurpfile n "$TMP/a.new" '. == $n[0]' "$AGY_LIVE" >/dev/null; then echo "unchanged"
  elif [ "$APPLY" = 1 ]; then write_live "$AGY_LIVE" "$TMP/a.new"; echo "applied"
  else
    jq 'del(.env)' "$AGY_LIVE" > "$TMP/a.old.s"; jq 'del(.env)' "$TMP/a.new" > "$TMP/a.new.s"
    diff -u --label live --label seeded "$TMP/a.old.s" "$TMP/a.new.s" || true
  fi
else
  echo "no live agy settings; skipped"
fi

# --- Agents ---
echo "== agents: $REPO/.claude/agents"
AG="$REPO/.claude/agents"; WANT="../config/claude/agents"
if [ -L "$AG" ] && [ "$(readlink "$AG")" = "$WANT" ]; then
  echo "ok: symlink to config/claude/agents"
elif [ -e "$AG" ] || [ -L "$AG" ]; then
  echo "not a symlink to config/claude/agents; will not clobber. Manual: replace $AG with 'ln -s $WANT $AG'"
elif [ "$APPLY" = 1 ]; then
  mkdir -p "$REPO/.claude"; ln -s "$WANT" "$AG"; echo "symlink created"
else
  echo "missing; --apply would create symlink -> $WANT"
fi
[ "$APPLY" = 1 ] || echo "(dry-run; use --apply to write)"
