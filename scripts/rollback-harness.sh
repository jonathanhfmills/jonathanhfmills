#!/usr/bin/env bash
# rollback-harness.sh: S8-pre rollback test for the hfae hooks (plan i42, S8-pre).
# Scratch only: never reads or writes live state, ~/.claude/projects or live settings.
# The live clone is read only (pin check and clone source). Run B uses the live clone via real HOME.
#
# Usage: rollback-harness.sh --archive FILE --archive-sha256 HEX [--scratch DIR] [--live-clone DIR] [--keep]
#   --archive        pre-S6 settings file (restore source)
#   --archive-sha256 recorded sha256 of that file; mismatch exits 2 before anything runs
#   --scratch        empty or absent dir to use (default: fresh mktemp -d)
#   --live-clone     live hfae clone (default: $HOME/.claude/hooks/hfae)
#   --keep           keep scratch on exit (default: removed on EXIT)
# Output: one "PASS|FAIL <step>" line per step, then "rollback-harness: PASS|FAIL".
# Exit: 0 pass, 1 fail, 2 usage or digest error.
set -u

PIN=c85933329a4984752fadb9227d69872c83274b79
HOOK_FILES=(agent-gate-compas.sh agent-gate.sh agent-gate.test.sh compas.sh compas.test.sh compas-validate.jq router.sh router.test.sh)
declare -A HOOK_SHA=(
  [agent-gate-compas.sh]=c21ec47e086940e821d0e6eb5c993e1f406d176c59f713523759f5d700566a86
  [agent-gate.sh]=7644cf5a2890cbf914675e7cc2d03b13e6e2db0eac7cb75262ce5f836a64d825
  [agent-gate.test.sh]=c6a4d7e250e0ba6b2f2ef1c9054b813f0d5d11558286ebee363d0bd613587166
  [compas.sh]=6919757a6073f33df3f759cd8713d236ab562b8c449aed41f904062df618453b
  [compas.test.sh]=be489728c8df6f3df9f14dbe77df725a60e660eae51cfb031955f40358a506dd
  [compas-validate.jq]=17d8fa338a11d7c8b3b458695a4dcf29eb70ba009ca718dcfdc7590185682a49
  [router.sh]=b575a172535f5752dfde0dde5375e3d7412a05c1d6e6ab044727dc044ee731f7
  [router.test.sh]=8fd5c9324fee99452d35bf613a3a2b1f09e9bb93eb732b3705e2c7a2f3bae773
)

REAL_HOME=$HOME
ARCHIVE=""
ARCHIVE_SHA=""
SCRATCH=""
LIVE=$REAL_HOME/.claude/hooks/hfae
KEEP=0
OVERALL=0
CLONE=""
P_EV=()
P_CMD=()
P_FIX=()

usage() {
  echo "usage: rollback-harness.sh --archive FILE --archive-sha256 HEX [--scratch DIR] [--live-clone DIR] [--keep]" >&2
  exit 2
}

sha_of() { # FILE: prints the sha256 hex, nothing on error
  local h _
  read -r h _ < <(sha256sum -- "$1" 2>/dev/null) || return 1
  printf '%s\n' "$h"
}

# ---- arguments and digest (before anything else runs) ----
while (($#)); do
  case $1 in
    --archive) [[ $# -ge 2 ]] || usage; ARCHIVE=$2; shift 2 ;;
    --archive-sha256) [[ $# -ge 2 ]] || usage; ARCHIVE_SHA=$2; shift 2 ;;
    --scratch) [[ $# -ge 2 ]] || usage; SCRATCH=$2; shift 2 ;;
    --live-clone) [[ $# -ge 2 ]] || usage; LIVE=$2; shift 2 ;;
    --keep) KEEP=1; shift ;;
    *) usage ;;
  esac
done
[[ -n $ARCHIVE && -n $ARCHIVE_SHA ]] || usage
ARCHIVE_SHA=${ARCHIVE_SHA,,}
[[ $ARCHIVE_SHA =~ ^[0-9a-f]{64}$ ]] || { echo "digest error: --archive-sha256 is not 64 hex digits" >&2; exit 2; }
[[ -f $ARCHIVE ]] || { echo "digest error: no archive file $ARCHIVE" >&2; exit 2; }
[[ $(sha_of "$ARCHIVE") == "$ARCHIVE_SHA" ]] || { echo "digest error: archive sha256 mismatch for $ARCHIVE" >&2; exit 2; }

# ---- scratch dir ----
if [[ -z $SCRATCH ]]; then
  SCRATCH=$(mktemp -d) || exit 2
else
  if [[ -e $SCRATCH ]] && [[ -n $(find "$SCRATCH" -mindepth 1 -maxdepth 1 -print -quit) ]]; then
    echo "usage: --scratch $SCRATCH must be empty or absent" >&2
    exit 2
  fi
  mkdir -p -- "$SCRATCH" || exit 2
fi
SCRATCH=$(cd -- "$SCRATCH" && pwd -P) || exit 2
CLONE=$SCRATCH/home/.claude/hooks/hfae

cleanup() {
  if ((KEEP)); then
    echo "rollback-harness: scratch kept at $SCRATCH" >&2
  elif [[ -n $SCRATCH && $SCRATCH == /* && $SCRATCH != / ]]; then
    rm -rf -- "$SCRATCH"
  fi
}
trap cleanup EXIT

pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; OVERALL=1; }
finish() {
  if ((OVERALL)); then echo "rollback-harness: FAIL"; exit 1; fi
  echo "rollback-harness: PASS"
  exit 0
}

# ---- pin check: HEAD == PIN and the eight files match their sha256s (read only) ----
pin_check() { # DIR
  local dir=$1 head f got
  [[ -d $dir ]] || { echo "pin: no such dir $dir" >&2; return 1; }
  head=$(git -C "$dir" rev-parse HEAD 2>/dev/null) || head=""
  [[ $head == "$PIN" ]] || { echo "pin: HEAD is ${head:-unknown} in $dir, want $PIN" >&2; return 1; }
  for f in "${HOOK_FILES[@]}"; do
    got=$(sha_of "$dir/config/.claude/hooks/$f") || got=""
    [[ $got == "${HOOK_SHA[$f]}" ]] || { echo "pin: $f sha256 mismatch in $dir" >&2; return 1; }
  done
}

# ---- step 1: scratch env, scratch project with the archive as settings ----
restore_settings() {
  [[ $(sha_of "$ARCHIVE") == "$ARCHIVE_SHA" ]] || { echo "restore: archive digest mismatch" >&2; return 1; }
  cp -- "$ARCHIVE" "$SCRATCH/project/.claude/settings.json" || return 1
  [[ $(sha_of "$SCRATCH/project/.claude/settings.json") == "$ARCHIVE_SHA" ]] || { echo "restore: copy digest mismatch" >&2; return 1; }
}

setup_env() {
  mkdir -p -- "$SCRATCH/home" "$SCRATCH/tmp" "$SCRATCH/suites" "$SCRATCH/fixtures" \
    "$SCRATCH/state/env/compas" "$SCRATCH/state/env/router" "$SCRATCH/state/env/projects" \
    "$SCRATCH/project/.claude" || return 1
  git init -q "$SCRATCH/project" || return 1
  export COMPAS_STATE_DIR=$SCRATCH/state/env/compas
  export ROUTER_STATE_DIR=$SCRATCH/state/env/router
  export ROUTER_TRANSCRIPT_ROOT=$SCRATCH/state/env/projects
  export TMPDIR=$SCRATCH/tmp
  export CLAUDE_PROJECT_DIR=$SCRATCH/project
  restore_settings
}

# ---- step 3: scratch clone at the pin ----
clone_pin() {
  rm -rf -- "$CLONE" || return 1
  mkdir -p -- "$(dirname -- "$CLONE")" || return 1
  git clone -q --no-checkout -- "$LIVE" "$CLONE" || return 1
  git -C "$CLONE" checkout -q --detach "$PIN" || return 1
  pin_check "$CLONE"
}

# ---- step 4: suites from the scratch clone ----
suite_check() { # LABEL WANT_CASES HOOKS_DIR SCRIPT [ARGS...]: needs cases=N fail=0 and rc 0
  local label=$1 want=$2 hooks=$3 rc=0 out line cases fails
  shift 3
  out=$SCRATCH/suites/$label.out
  (cd -- "$hooks" && env -i PATH="$PATH" HOME="$SCRATCH/home" TMPDIR="$SCRATCH/tmp" bash "$@") >"$out" 2>&1 || rc=$?
  line=$(grep -E '^cases=' "$out" | tail -n 1)
  if ! [[ $line =~ ^cases=([0-9]+)\ fail=([0-9]+) ]]; then
    echo "suite $label: no cases=/fail= summary (rc=$rc)" >&2
    return 1
  fi
  cases=${BASH_REMATCH[1]}
  fails=${BASH_REMATCH[2]}
  if [[ $rc -ne 0 || $cases != "$want" || $fails != 0 ]]; then
    echo "suite $label: rc=$rc cases=$cases fail=$fails, want cases=$want fail=0" >&2
    grep '^FAIL' "$out" | head -n 5 >&2
    return 1
  fi
  echo "suite $label: cases=$cases fail=$fails" >&2
}

run_suites() {
  local hooks=$CLONE/config/.claude/hooks ok=0
  suite_check agent-gate 2417 "$hooks" agent-gate.test.sh || ok=1
  suite_check compas 3445 "$hooks" compas.test.sh || ok=1
  suite_check router 3451 "$hooks" router.test.sh || ok=1
  suite_check legacy-only 500 "$hooks" agent-gate.test.sh --legacy-only agent-gate.sh || ok=1
  return $ok
}

# ---- step 5: pairs ----
collect_pairs() { # SETTINGS: fills P_EV, P_CMD, P_FIX (one entry per command and fixture)
  local ev cmd name
  local -a fxs
  P_EV=()
  P_CMD=()
  P_FIX=()
  while IFS= read -r -d '' ev && IFS= read -r -d '' cmd; do
    case $cmd in
      *agent-gate-compas.sh*) fxs=(pretool-agent) ;;
      *'compas.sh" pretool') fxs=(pretool-agent pretool-bash) ;;
      *'compas.sh" subagent-stop') fxs=(subagent-stop) ;;
      *'compas.sh" session-start') fxs=(session-start) ;;
      *) echo "pairs: no fixture for event $ev: $cmd" >&2; return 1 ;;
    esac
    for name in "${fxs[@]}"; do
      P_EV+=("$ev")
      P_CMD+=("$cmd")
      P_FIX+=("$name")
    done
  done < <(jq -j '.hooks | to_entries[] | .key as $ev | .value[] | .hooks[]?
    | select(.type == "command") | select(.command | contains("hooks/hfae"))
    | select(.command | contains("track-sync.py") | not)
    | ($ev, "\u0000", .command, "\u0000")' "$1")
  ((${#P_CMD[@]} > 0))
}

make_fixtures() { # DIR: one minimal payload per event, modelled on the suites' builders
  local dir=$1
  jq -nc --arg c "$SCRATCH/project" '{session_id:"rb-ss",cwd:$c,source:"startup"}' >"$dir/session-start.json" || return 1
  jq -nc --arg c "$SCRATCH/project" '{session_id:"rb-pre",cwd:$c,tool_name:"Agent",tool_input:{subagent_type:"logic",model:"haiku",prompt:"TRACK: t:rb\nbody"}}' >"$dir/pretool-agent.json" || return 1
  jq -nc --arg c "$SCRATCH/project" '{session_id:"rb-pre",cwd:$c,tool_name:"Bash",tool_input:{command:"true"}}' >"$dir/pretool-bash.json" || return 1
  jq -nc --arg c "$SCRATCH/project" '{session_id:"rb-stop",cwd:$c,agent_type:"action",last_assistant_message:"VERDICT: PASS"}' >"$dir/subagent-stop.json" || return 1
}

run_side() { # SIDE BASE INDEX IDX HOME: one run, fresh empty state dir, stdin from the fixture
  local side=$1 base=$2 i=$3 idx=$4 home=$5 st od rc=0
  st=$base/state/$side/$idx
  od=$base/out/$side
  rm -rf -- "$st"
  mkdir -p -- "$st/compas" "$st/router" "$st/projects" "$od" || return 1
  (cd -- "$SCRATCH/project" && env -i PATH="$PATH" HOME="$home" TMPDIR="$SCRATCH/tmp" \
    COMPAS_STATE_DIR="$st/compas" ROUTER_STATE_DIR="$st/router" ROUTER_TRANSCRIPT_ROOT="$st/projects" \
    CLAUDE_PROJECT_DIR="$SCRATCH/project" bash -c "${P_CMD[i]}" \
    <"$base/fixtures/${P_FIX[i]}.json" >"$od/$idx.stdout" 2>"$od/$idx.stderr") || rc=$?
  printf '%s\n' "$rc" >"$od/$idx.rc"
}

pairs_run() { # BASE: fixtures, then run A (scratch home) and run B (live, real home), then compare
  local base=$1 i n idx ok=0
  n=${#P_CMD[@]}
  rm -rf -- "$base/out" "$base/state"
  mkdir -p -- "$base/fixtures" || return 1
  make_fixtures "$base/fixtures" || return 1
  {
    printf 'index\tevent\tfixture\tcommand\n'
    for ((i = 0; i < n; i++)); do
      printf '%02d\t%s\t%s.json\t%s\n' "$i" "${P_EV[i]}" "${P_FIX[i]}" "${P_CMD[i]}"
    done
  } >"$base/fixtures/pairs.tsv"
  for ((i = 0; i < n; i++)); do
    printf -v idx '%02d' "$i"
    run_side A "$base" "$i" "$idx" "$SCRATCH/home" || ok=1
    run_side B "$base" "$i" "$idx" "$REAL_HOME" || ok=1
  done
  for ((i = 0; i < n; i++)); do
    printf -v idx '%02d' "$i"
    if cmp -s -- "$base/out/A/$idx.stdout" "$base/out/B/$idx.stdout" &&
      [[ $(cat -- "$base/out/A/$idx.rc") == "$(cat -- "$base/out/B/$idx.rc")" ]]; then
      continue
    fi
    echo "pairs: mismatch $idx ${P_EV[i]} ${P_FIX[i]}: $(cat -- "$base/out/A/$idx.rc" 2>/dev/null) vs $(cat -- "$base/out/B/$idx.rc" 2>/dev/null)" >&2
    ok=1
  done
  return $ok
}

run_pairs() { # BASE
  [[ $(sha_of "$SCRATCH/project/.claude/settings.json") == "$ARCHIVE_SHA" ]] || { echo "pairs: scratch settings is not the archive" >&2; return 1; }
  [[ $LIVE == "$REAL_HOME/.claude/hooks/hfae" ]] || { echo "pairs: run B needs the live clone at $REAL_HOME/.claude/hooks/hfae" >&2; return 1; }
  collect_pairs "$SCRATCH/project/.claude/settings.json" || { echo "pairs: no hooks/hfae commands or missing fixture" >&2; return 1; }
  pairs_run "$1"
}

# ---- step 6: recovery in scratch ----
recovery() {
  rm -rf -- "$CLONE" || return 1
  clone_pin || { echo "recovery: clone or pin check failed" >&2; return 1; }
  restore_settings || return 1
  run_pairs "$SCRATCH/recovery"
}

# ---- main ----
if setup_env; then pass "1 scratch-env"; else fail "1 scratch-env"; finish; fi

if pin_check "$LIVE"; then pass "2 pin-live"; else fail "2 pin-live"; fi

if clone_pin; then pass "3 scratch-clone"; else fail "3 scratch-clone"; finish; fi

if run_suites; then pass "4 suites"; else fail "4 suites"; fi

if run_pairs "$SCRATCH"; then pass "5 pairs"; else fail "5 pairs"; fi

if recovery; then pass "6 recovery"; else fail "6 recovery"; fi

finish
