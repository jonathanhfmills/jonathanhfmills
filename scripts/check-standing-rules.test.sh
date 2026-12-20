#!/usr/bin/env bash
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/check-standing-rules.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

canon1='- Any edit after a PASS or GO voids it; fix wording first, re-gate the exact bytes.'
changed1='- Any edit after a PASS or GO voids it; fix wording first, re-gate the exact copy.'
canon2='- Never put any identifying form of a client in persisted text or prompts.'
extra='- Engine work happens in a separate clone; never branch, edit or commit in the conductor-engine checkout.'

# write_tree DIR CLAUDE_MODE AGY_BULLET1 CODEX_BULLET1
# CLAUDE_MODE: plain | extra | nofirst | nohead | absent | reversed | dup
write_tree() {
  local d=$1 cm=$2 ab1=$3 cb1=$4
  mkdir -p "$d/config/claude" "$d/config/codex" "$d/config/agy"
  if [ "$cm" != absent ]; then
    {
      if [ "$cm" != nohead ]; then echo '## Standing rules'; fi
      if [ "$cm" = reversed ]; then
        echo "$canon2"
        echo "$canon1"
      elif [ "$cm" = dup ]; then
        echo "$canon1"
        echo "$canon1"
        echo "$canon2"
      else
        if [ "$cm" != nofirst ]; then echo "$canon1"; fi
        echo "$canon2"
        if [ "$cm" = extra ]; then echo "$extra"; fi
      fi
      echo '## Orientation'
      echo 'Shared orientation text.'
    } > "$d/config/claude/CLAUDE.md"
  fi
  {
    echo '## Standing rules'
    echo "$cb1"
    echo "$canon2"
    echo '## Orientation'
    echo 'Shared orientation text.'
  } > "$d/config/codex/AGENTS.md"
  {
    echo '## Standing rules'
    echo "$ab1"
    echo "$canon2"
    echo '## Orientation'
    echo 'Shared orientation text.'
  } > "$d/config/agy/GEMINI.md"
}

pass=0
fail=0
# run_case LETTER EXP_RC EXP_WORD ROOT (empty ROOT runs the real tree)
run_case() {
  local letter=$1 exp=$2 word=$3 root=$4 out rc first
  if [ -n "$root" ]; then
    out=$(CHECK_STANDING_RULES_ROOT="$root" bash "$script" 2>&1); rc=$?
  else
    out=$(env -u CHECK_STANDING_RULES_ROOT bash "$script" 2>&1); rc=$?
  fi
  read -r first _ <<< "$out"
  if [ "$rc" -eq "$exp" ] && [ "$first" = "$word" ]; then
    echo "PASS $letter exp=$exp got=$rc"
    pass=$((pass + 1))
  else
    echo "FAIL $letter exp=$exp got=$rc"
    fail=$((fail + 1))
  fi
}

write_tree "$tmp/a" plain "$canon1" "$canon1"
run_case a 0 'ok:' "$tmp/a"
write_tree "$tmp/b" extra "$canon1" "$canon1"
run_case b 0 'ok:' "$tmp/b"
write_tree "$tmp/c" plain "$changed1" "$canon1"
run_case c 1 'drift:' "$tmp/c"
write_tree "$tmp/d" plain "$canon1" "$changed1"
run_case d 1 'drift:' "$tmp/d"
write_tree "$tmp/e" nofirst "$canon1" "$canon1"
run_case e 1 'drift:' "$tmp/e"
write_tree "$tmp/f" nohead "$canon1" "$canon1"
run_case f 2 'missing:' "$tmp/f"
write_tree "$tmp/g" absent "$canon1" "$canon1"
run_case g 2 'missing:' "$tmp/g"
run_case h 0 'ok:' ''
write_tree "$tmp/i" reversed "$canon1" "$canon1"
run_case i 1 'drift:' "$tmp/i"
write_tree "$tmp/j" dup "$canon1" "$canon1"
run_case j 1 'drift:' "$tmp/j"

echo "RESULT pass=$pass fail=$fail"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
exit 0
