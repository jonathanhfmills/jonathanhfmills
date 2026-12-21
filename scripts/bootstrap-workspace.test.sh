#!/usr/bin/env bash
# bootstrap-workspace.test.sh: fixture tests for bootstrap-workspace.sh.
# Every repository used here lives under a mktemp -d directory. The real
# orchestrator checkout and its submodules are never touched.
set -u

HERE=$(cd "$(dirname "$0")" && pwd -P) || exit 1
BOOTSTRAP=${BOOTSTRAP:-$HERE/bootstrap-workspace.sh}

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT

fail() {
  echo "FAIL $1"
  exit 1
}

export GIT_CONFIG_GLOBAL="$T/gitconfig"
export GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t
export GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t
export GIT_COMMITTER_EMAIL=t@example.invalid
printf '[protocol "file"]\n\tallow = always\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"

# Upstream repositories: one commit each.
mkup() { # DIR FILE
  mkdir -p "$1" || exit 1
  git -C "$1" init -q || exit 1
  echo "$2" > "$1/$2" || exit 1
  git -C "$1" add -- "$2" || exit 1
  git -C "$1" commit -q -m init || exit 1
}
mkup "$T/U1" one.txt
mkup "$T/U2" two.txt
mkup "$T/UE" workflow.md

# Root repository with three submodules and a copy of link-conductor.sh.
R=$T/R
git init -q "$R" || exit 1
mkdir -p "$R/scripts" || exit 1
cp -p "$HERE/link-conductor.sh" "$R/scripts/link-conductor.sh" || exit 1
echo root > "$R/README.md" || exit 1
git -C "$R" add -A || exit 1
git -C "$R" commit -q -m root || exit 1
git -C "$R" submodule add -q "$T/U1" sub/one || exit 1
git -C "$R" submodule add -q "$T/U2" sub/two || exit 1
git -C "$R" submodule add -q "$T/UE" conductor-engine || exit 1
git -C "$R" commit -q -m "add submodules" || exit 1

snap() { # DIR: sha256 of the names, types and sizes, .git pruned
  (cd "$1" && find . -mindepth 1 \( -name .git -prune \) -o -printf '%p %y %s\n' | sort) | sha256sum | cut -d' ' -f1
}
cfgsnap() { # DIR: submodule config entries of the local repository
  git -C "$1" config --local --get-regexp '^submodule\.' 2>/dev/null
  true
}
run() { # DIR: runs bootstrap, sets RC and OUT (stdout only)
  OUT=$(bash "$BOOTSTRAP" --root "$1" 2>/dev/null); RC=$?
}
refusal() { # CASE DIR SNAP CFG: the common refusal contract for the last run
  [ "$RC" -eq 1 ] || fail "$1"
  grep -qxF 'bootstrap-workspace: refusing, nothing was changed' <<<"$OUT" || fail "$1"
  [ "$(snap "$2")" = "$3" ] || fail "$1"
  [ "$(cfgsnap "$2")" = "$4" ] || fail "$1"
}
holds() { # CASE TEXT: stdout of the last run contains TEXT
  grep -qF -- "$2" <<<"$OUT" || fail "$1"
}

c_fresh() {
  F1=$T/F1
  git clone -q "$R" "$F1" || fail fresh
  run "$F1"
  [ "$RC" -eq 0 ] || fail fresh
  [ "$(tail -n 1 <<<"$OUT")" = "bootstrap-workspace: done" ] || fail fresh
  V=$(bash "$HERE/verify-workspace.sh" --root "$F1" 2>/dev/null); VRC=$?
  [ "$VRC" -eq 0 ] || fail fresh
  [ "$(tail -n 1 <<<"$V")" = "verify-workspace: 3 submodules, 3 ok, 0 findings" ] || fail fresh
  [ -L "$F1/conductor/workflow.md" ] || fail fresh
  [ "$(readlink "$F1/conductor/workflow.md")" = "../conductor-engine/workflow.md" ] || fail fresh
}

c_noop() {
  B=$(snap "$F1"); C=$(cfgsnap "$F1")
  run "$F1"
  [ "$RC" -eq 0 ] || fail noop
  [ "$(snap "$F1")" = "$B" ] || fail noop
  [ "$(cfgsnap "$F1")" = "$C" ] || fail noop
}

c_partial() {
  F2=$T/F2
  git clone -q "$R" "$F2" || fail partial
  git -C "$F2" submodule update --init -- conductor-engine sub/one >/dev/null 2>&1 || fail partial
  run "$F2"
  [ "$RC" -eq 0 ] || fail partial
  V=$(bash "$HERE/verify-workspace.sh" --root "$F2" 2>/dev/null); VRC=$?
  [ "$VRC" -eq 0 ] || fail partial
  [ "$(tail -n 1 <<<"$V")" = "verify-workspace: 3 submodules, 3 ok, 0 findings" ] || fail partial
}

c_drifted() {
  F3=$T/F3
  git clone -q "$R" "$F3" || fail drifted
  git -C "$F3" submodule update --init >/dev/null 2>&1 || fail drifted
  git -C "$F3/sub/two" commit -q --allow-empty -m drift || fail drifted
  git -C "$F3" submodule deinit -q -f sub/one || fail drifted
  B=$(snap "$F3"); C=$(cfgsnap "$F3")
  run "$F3"
  refusal drifted "$F3" "$B" "$C"
  holds drifted 'sub/two: drifted'
  [ ! -e "$F3/sub/one/.git" ] || fail drifted
}

c_dirty() {
  F3b=$T/F3b
  git clone -q "$R" "$F3b" || fail dirty
  git -C "$F3b" submodule update --init >/dev/null 2>&1 || fail dirty
  echo x > "$F3b/sub/two/untracked.txt" || fail dirty
  git -C "$F3b" submodule deinit -q -f sub/one || fail dirty
  B=$(snap "$F3b"); C=$(cfgsnap "$F3b")
  run "$F3b"
  refusal dirty "$F3b" "$B" "$C"
  holds dirty 'sub/two: dirty'
  [ ! -e "$F3b/sub/one/.git" ] || fail dirty
}

c_unpinned() {
  F4=$T/F4
  git clone -q "$R" "$F4" || fail unpinned
  printf '[submodule "sub/ghost"]\n\tpath = sub/ghost\n\turl = %s\n' "$T/U1" >> "$F4/.gitmodules" || fail unpinned
  B=$(snap "$F4"); C=$(cfgsnap "$F4")
  run "$F4"
  refusal unpinned "$F4" "$B" "$C"
  holds unpinned 'sub/ghost: unpinned'
}

c_unlisted() {
  F5=$T/F5
  git clone -q "$R" "$F5" || fail unlisted
  git -C "$F5" config -f .gitmodules --remove-section submodule.sub/two || fail unlisted
  B=$(snap "$F5"); C=$(cfgsnap "$F5")
  run "$F5"
  refusal unlisted "$F5" "$B" "$C"
  holds unlisted 'sub/two: unlisted'
}

c_status_failed() {
  F6=$T/F6
  git clone -q "$R" "$F6" || fail status-failed
  git -C "$F6" submodule update --init >/dev/null 2>&1 || fail status-failed
  idx=$(git -C "$F6/sub/one" rev-parse --absolute-git-dir) || fail status-failed
  printf garbage > "$idx/index" || fail status-failed
  git -C "$F6" submodule deinit -q -f sub/two || fail status-failed
  B=$(snap "$F6"); C=$(cfgsnap "$F6")
  run "$F6"
  refusal status-failed "$F6" "$B" "$C"
  holds status-failed 'sub/one: status-failed'
}

c_nogitmodules() {
  P=$T/P
  git init -q "$P" || fail nogitmodules
  echo a > "$P/a" || fail nogitmodules
  git -C "$P" add -- a || fail nogitmodules
  git -C "$P" commit -q -m a || fail nogitmodules
  B=$(snap "$P"); C=$(cfgsnap "$P")
  run "$P"
  refusal nogitmodules "$P" "$B" "$C"
  holds nogitmodules "verify-workspace: no .gitmodules in $(cd "$P" && pwd -P)"
}

c_nolink() {
  F7=$T/F7
  git clone -q "$R" "$F7" || fail nolink
  rm -f "$F7/scripts/link-conductor.sh" || fail nolink
  B=$(snap "$F7"); C=$(cfgsnap "$F7")
  run "$F7"
  refusal nolink "$F7" "$B" "$C"
  holds nolink "scripts/link-conductor.sh: not found in $(cd "$F7" && pwd -P)"
  [ ! -e "$F7/sub/one/.git" ] || fail nolink
}

c_symleaf() {
  F8=$T/F8
  git clone -q "$R" "$F8" || fail symleaf
  mkdir "$T/OUT1" || fail symleaf
  rmdir "$F8/sub/one" || fail symleaf
  ln -s "$T/OUT1" "$F8/sub/one" || fail symleaf
  B=$(snap "$F8"); C=$(cfgsnap "$F8")
  run "$F8"
  refusal symleaf "$F8" "$B" "$C"
  holds symleaf 'sub/one: is a symlink'
  [ -z "$(ls -A "$T/OUT1")" ] || fail symleaf
}

c_symparent() {
  F9=$T/F9
  git clone -q "$R" "$F9" || fail symparent
  rm -rf "$F9/sub" || fail symparent
  mkdir "$T/OUT2" || fail symparent
  ln -s "$T/OUT2" "$F9/sub" || fail symparent
  B=$(snap "$F9"); C=$(cfgsnap "$F9")
  run "$F9"
  refusal symparent "$F9" "$B" "$C"
  holds symparent 'sub/one: a parent directory is a symlink or outside the root'
}

c_nonempty() {
  F10=$T/F10
  git clone -q "$R" "$F10" || fail nonempty
  echo k > "$F10/sub/one/keep.txt" || fail nonempty
  B=$(snap "$F10"); C=$(cfgsnap "$F10")
  run "$F10"
  refusal nonempty "$F10" "$B" "$C"
  holds nonempty 'sub/one: exists and is not an empty directory'
  [ -f "$F10/sub/one/keep.txt" ] || fail nonempty
}

c_linkfail() {
  F11=$T/F11
  git clone -q "$R" "$F11" || fail linkfail
  mkdir -p "$F11/conductor" || fail linkfail
  echo x > "$F11/conductor/workflow.md" || fail linkfail
  run "$F11"
  [ "$RC" -eq 1 ] || fail linkfail
  holds linkfail 'bootstrap-workspace: link-conductor failed'
  ! grep -qxF 'bootstrap-workspace: done' <<<"$OUT" || fail linkfail
}

c_finalverify() {
  F12=$T/F12
  git clone -q "$R" "$F12" || fail finalverify
  printf '#!/usr/bin/env bash\ntouch "$(dirname "$0")/../sub/one/stray.txt"\n' > "$F12/scripts/link-conductor.sh" || fail finalverify
  run "$F12"
  [ "$RC" -eq 1 ] || fail finalverify
  holds finalverify 'sub/one: dirty'
  holds finalverify 'bootstrap-workspace: verify failed after bootstrap'
  ! grep -qxF 'bootstrap-workspace: done' <<<"$OUT" || fail finalverify
}

c_badarg() {
  OUT=$(bash "$BOOTSTRAP" --bogus 2>/dev/null); RC=$?
  [ "$RC" -eq 2 ] && [ -z "$OUT" ] || fail badarg
  OUT=$(bash "$BOOTSTRAP" --root 2>/dev/null); RC=$?
  [ "$RC" -eq 2 ] && [ -z "$OUT" ] || fail badarg
}

c_noroot() {
  OUT=$(bash "$BOOTSTRAP" --root "$T/nope" 2>/dev/null); RC=$?
  [ "$RC" -eq 1 ] && [ "$OUT" = "bootstrap-workspace: no such root directory $T/nope" ] || fail noroot
}

c_relroot() {
  F14=$T/F14
  git clone -q "$R" "$F14" || fail relroot
  (cd "$T" && bash "$BOOTSTRAP" --root F14 >/dev/null 2>&1); RC=$?
  [ "$RC" -eq 0 ] || fail relroot
  [ -L "$F14/conductor/workflow.md" ] || fail relroot
}

c_initfail() {
  F13=$T/F13
  git clone -q "$R" "$F13" || fail initfail
  rm -rf "$T/U2" || fail initfail
  run "$F13"
  [ "$RC" -eq 1 ] || fail initfail
  holds initfail 'bootstrap-workspace: init failed for sub/two'
}

c_words() {
  for w in '--remote' '--force' 'checkout' 'git add' 'git commit'; do
    grep -qF -- "$w" "$BOOTSTRAP" && fail words
  done
  true
}

c_makefile() {
  MK=$HERE/../Makefile
  printf '\t@bash scripts/bootstrap-workspace.sh\n\t@$(MAKE) --no-print-directory hooks-verify\n' > "$T/want.mk" || fail makefile
  awk '/^bootstrap:/ {f = 1; next} f && n < 2 {print; n++}' "$MK" > "$T/got.mk" || fail makefile
  diff "$T/want.mk" "$T/got.mk" >/dev/null || fail makefile
  grep '^\.PHONY' "$MK" | tr ' ' '\n' | grep -qx 'bootstrap' || fail makefile
  [ "$(grep -cE '^[[:space:]]+@echo "  bootstrap[[:space:]]' "$MK")" -eq 1 ] || fail makefile
}

c_fresh
c_noop
c_partial
c_drifted
c_dirty
c_unpinned
c_unlisted
c_status_failed
c_nogitmodules
c_nolink
c_symleaf
c_symparent
c_nonempty
c_linkfail
c_finalverify
c_badarg
c_noroot
c_relroot
c_initfail
c_words
c_makefile

echo "bootstrap-workspace tests: all passed"
