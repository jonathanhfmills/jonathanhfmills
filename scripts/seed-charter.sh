#!/usr/bin/env bash
# Seed charter config fragments into the live Claude/Codex/Agy configs.
# Dry-run by default. Honours HOME override.
#   --project   merge hooks and deny rules into <repo>/.claude/settings.json (claude only)
#   --unwire    with --project: remove hfae hook groups and owned deny rules only
#   --no-hooks  skip hook wiring; never removes existing hfae hooks
# Project mode drops the Write|Edit|MultiEdit|NotebookEdit matcher tokens (H7).
# Project backups go to $HOME/.claude/seed-backups/<TS>/ (mode 600).
# CLAUDE_PROJECT_SETTINGS overrides the project target (testing only).
set -euo pipefail

APPLY=0; HOOKS=1; PROJECT=0; UNWIRE=0
for a in "$@"; do
  case "$a" in
    --apply) APPLY=1 ;;
    --no-hooks) HOOKS=0 ;;
    --project) PROJECT=1 ;;
    --unwire) UNWIRE=1 ;;
    -h|--help)
      cat <<'USAGE'
usage: seed-charter.sh [--apply] [--no-hooks] [--project [--unwire]]
  (default)   merge charter seeds into the user-level ~/.claude, ~/.codex and agy configs
  --apply     write changes (dry-run otherwise)
  --no-hooks  do not wire hfae hooks; does NOT remove existing hfae hooks
  --project   merge hooks and deny rules into <repo>/.claude/settings.json (claude only)
  --unwire    with --project: remove only hfae hook groups and owned deny rules
USAGE
      exit 0 ;;
    *) echo "unknown arg: $a" >&2; exit 2 ;;
  esac
done
if [ "$UNWIRE" = 1 ] && [ "$PROJECT" = 0 ]; then echo "--unwire requires --project" >&2; exit 2; fi
if [ "$UNWIRE" = 1 ] && [ "$HOOKS" = 0 ]; then echo "--unwire and --no-hooks conflict" >&2; exit 2; fi

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SEED="$REPO/config"
CLAUDE_LIVE="$HOME/.claude/settings.json"
CODEX_LIVE="$HOME/.codex/config.toml"
AGY_LIVE="$HOME/.gemini/antigravity-cli/settings.json"
# Project wiring runs from the engine pin through conductor/hooks (ADR 0012).
PROJECT_HOOK_PROBE="$REPO/conductor/hooks/compas.sh"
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

# --- Project mode (claude only, tracked <repo>/.claude/settings.json) ---
# Hook groups are matched by command text (conductor/hooks). Only hfae commands are
# removed from groups; other commands in the same group are kept.
JQ_HFAE_DEFS='
def is_hfae: ((.command? // "") | tostring | contains("conductor/hooks"));
def group_has_hfae: (.hooks | type) == "array" and any(.hooks[]; is_hfae);
def strip_group:
  if group_has_hfae then (.hooks |= map(select(is_hfae | not))) | select((.hooks | length) > 0)
  else . end;
def strip_hfae_hooks:
  if any((.hooks // {}) | .[]? | .[]?; group_has_hfae) then
    reduce (.hooks | keys_unsorted[]) as $ev (.;
      if any(.hooks[$ev][]?; group_has_hfae) then
        .hooks[$ev] |= map(strip_group)
        | if (.hooks[$ev] | length) == 0 then del(.hooks[$ev]) else . end
      else . end)
    | if (.hooks | length) == 0 then del(.hooks) else . end
  else . end;
def strip_owned_deny:
  if any((.permissions.deny // [])[]?; . as $x | $owned | index($x) != null) then
    .permissions.deny |= map(select(. as $x | $owned | index($x) == null))
    | if (.permissions.deny | length) == 0 then del(.permissions.deny) else . end
    | if (.permissions | length) == 0 then del(.permissions) else . end
  else . end;
'
JQ_WIRE_BODY='
  (if $uh == 1 then
     strip_hfae_hooks
     | reduce ($ps[0] | keys_unsorted[]) as $ev (.; .hooks[$ev] = ((.hooks[$ev] // []) + $ps[0][$ev]))
   else . end)
  | reduce $owned[] as $x (.; if ((.permissions.deny // []) | index($x)) == null
      then .permissions.deny = ((.permissions.deny // []) + [$x]) else . end)
'

project_mode() {
  local target="${CLAUDE_PROJECT_SETTINGS:-$REPO/.claude/settings.json}"
  local seed="$SEED/claude/settings.charter.project.json"
  local wt='["Write","Edit","MultiEdit","NotebookEdit"]'
  local use_hooks="$HOOKS" have_old=0 bdir="$HOME/.claude/seed-backups/$TS"
  local bfile n removed owned prog

  echo "== claude-project: $target"
  if [ "$UNWIRE" = 0 ] && [ "$HOOKS" = 1 ] && [ ! -f "$PROJECT_HOOK_PROBE" ]; then
    if [ "$APPLY" = 1 ]; then
      # Refuse before any backup or write: deny-only would leave the gate failing open.
      echo "ERROR: engine hooks missing at conductor/hooks (probe $PROJECT_HOOK_PROBE); refusing project apply, which would write deny rules with no hook wiring. Run ./scripts/link-conductor.sh, then: make hooks-verify" >&2
      exit 1
    fi
    echo "WARN: engine hooks missing at conductor/hooks (probe $PROJECT_HOOK_PROBE); dry-run skips hooks. --apply will REFUSE (rc 1) until they exist; run make hooks-verify" >&2
    use_hooks=0
  fi
  if [ -f "$target" ]; then
    have_old=1; cp "$target" "$TMP/p.old"
  elif [ "$UNWIRE" = 1 ]; then
    echo "no project settings; nothing to unwire"; return 0
  else
    echo '{}' > "$TMP/p.old"
  fi
  jq -e 'type == "object"' "$TMP/p.old" >/dev/null 2>&1 \
    || { echo "ERROR: $target is not a JSON object; refusing" >&2; exit 1; }

  # H7: the project wiring carries no Write|Edit|MultiEdit|NotebookEdit matcher.
  removed="$(jq -r --argjson wt "$wt" '[.. | objects | .matcher? // empty | split("|")[] | select(. as $t | $wt | index($t) != null)] | length' "$seed")"
  if [ "$UNWIRE" = 0 ] && [ "$removed" -gt 0 ]; then
    echo "note: H7 skipped $removed Write|Edit|MultiEdit|NotebookEdit matcher token(s) from the template; not wired at project level"
  fi
  jq -n -e --slurpfile s "$seed" --argjson wt "$wt" '
    def narrow: if has("matcher")
      then .matcher |= (split("|") | map(select(. as $t | $wt | index($t) == null)) | join("|"))
      else . end;
    def keep_group: (has("matcher") | not) or (.matcher != "");
    $s[0].hooks | with_entries(.value |= (map(narrow) | map(select(keep_group))))
  ' > "$TMP/ps.json"
  if grep -Eq '/home/[A-Za-z0-9_.-]+' "$TMP/ps.json"; then
    echo "ERROR: seed carries a literal home path; refusing" >&2; exit 1
  fi

  owned="$(jq -c '.permissions.deny // []' "$seed")"
  if [ "$UNWIRE" = 1 ]; then prog="$JQ_HFAE_DEFS strip_hfae_hooks | strip_owned_deny"
  else prog="$JQ_HFAE_DEFS $JQ_WIRE_BODY"; fi
  if ! jq --argjson owned "$owned" --argjson uh "$use_hooks" --slurpfile ps "$TMP/ps.json" \
       "$prog" "$TMP/p.old" > "$TMP/p.new"; then
    echo "ERROR: jq merge failed; target untouched" >&2; exit 1
  fi
  jq -e 'type == "object"' "$TMP/p.new" >/dev/null

  if cmp -s <(jq -S . "$TMP/p.old") <(jq -S . "$TMP/p.new"); then echo "unchanged"; return 0; fi

  # Owned deny entries are not tracked separately, so one already in the target
  # is adopted by the seed and would be removed by --unwire. Say so up front.
  if [ "$UNWIRE" = 0 ] && [ "$have_old" = 1 ]; then
    pre="$(jq -r --argjson owned "$owned" '(.permissions.deny // [])[] | select(. as $d | $owned | index($d) != null)' "$TMP/p.old" | paste -sd, - || true)"
    if [ -n "$pre" ]; then echo "WARN: owned deny already in target: $pre (--unwire would remove it)" >&2; fi
  fi

  if [ "$APPLY" = 0 ]; then
    jq . "$TMP/p.old" > "$TMP/p.old.f"; jq . "$TMP/p.new" > "$TMP/p.new.f"
    diff -u --label project --label seeded "$TMP/p.old.f" "$TMP/p.new.f" || true
    echo "(dry-run; use --apply to write)"
    return 0
  fi

  if [ "$have_old" = 1 ]; then
    mkdir -p "$bdir"; chmod 700 "$bdir"
    bfile="$bdir/project-settings.json"; n=1
    while [ -e "$bfile" ]; do bfile="$bdir/project-settings.$n.json"; n=$((n + 1)); done
    cp -p "$target" "$bfile"; chmod 600 "$bfile"
    echo "backup: $bfile"
  fi
  mkdir -p "$(dirname "$target")"
  cp "$TMP/p.new" "$target.tmp.$$"
  if [ "$have_old" = 1 ]; then chmod --reference="$target" "$target.tmp.$$"; fi
  mv "$target.tmp.$$" "$target"
  echo "applied"
}

if [ "$PROJECT" = 1 ]; then
  project_mode
  exit 0
fi

# --- Claude ---
echo "== claude: $CLAUDE_LIVE"
use_hooks=$HOOKS
if [ -f "$CLAUDE_LIVE" ]; then cp "$CLAUDE_LIVE" "$TMP/c.old"; else echo '{}' > "$TMP/c.old"; fi
jq --slurpfile seed "$SEED/claude/settings.charter.json" --argjson uh "$use_hooks" '
  ($seed[0]) as $s
  | .permissions.deny = (reduce (((.permissions.deny // []) + $s.permissions.deny)[]) as $x ([]; if index($x) == null then . + [$x] else . end))
  | if ($uh == 1 and ((($s.hooks // {}) | length) > 0 or ((.hooks // {}) | length) > 0)) then
      .hooks = (reduce (((((.hooks // {}) | keys) + (($s.hooks // {}) | keys)) | unique)[]) as $ev (
        (.hooks // {});
        (((.[$ev] // []) + (($s.hooks // {})[$ev] // []))) as $g
        | if ($g | length) == 0 then del(.[$ev]) else .[$ev] = $g end))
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
# --- Global instruction files (symlinks into the CLI homes; never clobber) ---
link_instr() {
  local want="$1" live="$2"
  if [ -L "$live" ] && [ "$(readlink "$live")" = "$want" ]; then
    echo "ok: $live"
  elif [ -f "$live" ] && [ ! -s "$live" ] && [ ! -L "$live" ]; then
    if [ "$APPLY" = 1 ]; then rm -f "$live"; ln -s "$want" "$live"; echo "replaced empty file: $live"
    else echo "empty file; --apply would replace with link -> $want: $live"; fi
  elif [ -e "$live" ] || [ -L "$live" ]; then
    echo "exists, not our symlink; will not clobber: $live (want -> $want)"
  elif [ "$APPLY" = 1 ]; then
    mkdir -p "$(dirname "$live")"; ln -s "$want" "$live"; echo "symlink created: $live"
  else
    echo "missing; --apply would link $live -> $want"
  fi
}
echo "== instructions"
link_instr "$SEED/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
link_instr "$SEED/codex/AGENTS.md" "$HOME/.codex/AGENTS.md"
link_instr "$SEED/agy/GEMINI.md" "$HOME/.gemini/GEMINI.md"
link_instr "$SEED/agy/rules/charter-gut-check.md" "$HOME/.gemini/config/rules/charter-gut-check.md"

[ "$APPLY" = 1 ] || echo "(dry-run; use --apply to write)"
