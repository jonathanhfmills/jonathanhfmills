#!/usr/bin/env bash
# add-repo-steps.test.sh: checks scripts/add-repo-steps.sh and its Makefile target.
#
# Read-only on the workspace. Every fixture lives in one mktemp directory that
# is removed on exit. The script under test is SCRIPT: it defaults to the
# sibling add-repo-steps.sh and the environment may override it.
set -u

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
SCRIPT=${SCRIPT:-$HERE/add-repo-steps.sh}
MK=$HERE/../Makefile
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

URL_FOO=https://example.invalid/o/foo

fail() {
  echo "FAIL $1"
  exit 1
}

# run_script ARGS...: run the script, stdout goes to $TMP/out, status to RC.
run_script() {
  bash "$SCRIPT" "$@" >"$TMP/out" 2>/dev/null
  RC=$?
}

# expect NAME WANT_RC [LINE...]: exact status and exact stdout, one LINE per line.
expect() {
  local name=$1 wrc=$2
  shift 2
  [ "$RC" -eq "$wrc" ] || fail "$name"
  : >"$TMP/want"
  local l
  for l in "$@"; do
    printf '%s\n' "$l" >>"$TMP/want"
  done
  cmp -s "$TMP/want" "$TMP/out" || fail "$name"
}

# ok_steps CASE REPO URL: the five lines of an accepted add, status 0.
ok_steps() {
  expect "$1" 0 \
    "add-repo-steps: nothing was changed. Run these steps yourself, in order:" \
    "1. git submodule add $3 src/$2" \
    "2. make verify" \
    "3. git add .gitmodules src/$2 && git commit -m \"chore: Add $2 submodule\"" \
    "Stop at the first step that fails. Review git status before step 3."
}

# Fixture: .gitmodules lists src/listed (not on disk); src/gl is a gitlink in
# the index (not on disk); src/exists is a directory; src/link is a dangling link.
FX=$TMP/fx
mkdir -p "$FX/src/exists" || fail setup
git -C "$FX" init -q || fail setup
: >"$FX/src/exists/file"
printf '[submodule "listed"]\n\tpath = src/listed\n\turl = https://example.invalid/o/listed\n' >"$FX/.gitmodules"
git -C "$FX" add .gitmodules || fail setup
GIT_AUTHOR_NAME='Fixture Person' GIT_AUTHOR_EMAIL=fx@example.invalid \
GIT_COMMITTER_NAME='Fixture Person' GIT_COMMITTER_EMAIL=fx@example.invalid \
  git -C "$FX" commit -q -m base || fail setup
HEAD_SHA=$(git -C "$FX" rev-parse HEAD) || fail setup
git -C "$FX" update-index --add --cacheinfo "160000,$HEAD_SHA,src/gl" || fail setup
ln -s no-such-target "$FX/src/link" || fail setup

# ok-https, ok-scp, ok-ssh
run_script --root "$FX" foo "$URL_FOO"
ok_steps ok-https foo "$URL_FOO"

run_script --root "$FX" foo git@example.invalid:o/foo.git
ok_steps ok-scp foo git@example.invalid:o/foo.git

run_script --root "$FX" foo ssh://git@example.invalid/o/foo.git
ok_steps ok-ssh foo ssh://git@example.invalid/o/foo.git

# usage: one, three and zero positional arguments
run_script foo
expect usage 2 \
  "usage: add-repo-steps.sh [--root DIR] NAME URL" \
  "usage: make add-repo-steps REPO_NAME=<name> REPO_URL=<url>"

run_script foo "$URL_FOO" extra
expect usage 2 \
  "usage: add-repo-steps.sh [--root DIR] NAME URL" \
  "usage: make add-repo-steps REPO_NAME=<name> REPO_URL=<url>"

run_script
expect usage 2 \
  "usage: add-repo-steps.sh [--root DIR] NAME URL" \
  "usage: make add-repo-steps REPO_NAME=<name> REPO_URL=<url>"

# badopt: options are read before the name and url checks
run_script --bogus
expect badopt 2

run_script --root
expect badopt 2

run_script -x "$URL_FOO"
expect badopt 2

run_script --root "$FX" foo -oProxy
expect badopt 2

# badname
for n in . .. 'a;b' 'a/b' 'a b' ''; do
  run_script --root "$FX" "$n" "$URL_FOO"
  expect badname 1 "add-repo-steps: bad name (letters, digits, . _ - only, starting with a letter or digit)"
done

# badurl
for u in 'http://example.invalid/o/foo' 'https://example.invalid/a;b' 'https://example.invalid/a b' 'ext::sh -c id' 'git@example.invalid:o/a;b' ''; do
  run_script --root "$FX" foo "$u"
  expect badurl 1 "add-repo-steps: bad url (accepted: https://..., ssh://..., git@host:path)"
done

# exists-dir, exists-link, listed, indexed
run_script --root "$FX" exists "$URL_FOO"
expect exists-dir 1 "add-repo-steps: src/exists already exists"

run_script --root "$FX" link "$URL_FOO"
expect exists-link 1 "add-repo-steps: src/link already exists"

run_script --root "$FX" listed "$URL_FOO"
expect listed 1 "add-repo-steps: src/listed is already listed in .gitmodules"

run_script --root "$FX" gl "$URL_FOO"
expect indexed 1 "add-repo-steps: src/gl is already in the index"

# nodotgit: a plain directory, and a subdirectory of the fixture
mkdir "$TMP/plain" || fail setup
PLAIN_RP=$(cd "$TMP/plain" && pwd -P)
run_script --root "$TMP/plain" foo "$URL_FOO"
expect nodotgit 1 "add-repo-steps: not a git work tree: $PLAIN_RP"

SUB_RP=$(cd "$FX/src/exists" && pwd -P)
run_script --root "$FX/src/exists" foo "$URL_FOO"
expect nodotgit 1 "add-repo-steps: not a git work tree: $SUB_RP"

# noroot
run_script --root "$TMP/no-such-dir" foo "$URL_FOO"
expect noroot 1 "add-repo-steps: no such root directory $TMP/no-such-dir"

# relroot: a relative --root, run from the fixture's parent
( cd "$TMP" && bash "$SCRIPT" --root fx foo "$URL_FOO" >"$TMP/out" 2>/dev/null )
RC=$?
ok_steps relroot foo "$URL_FOO"

# readonly: an accepted run changes no status, HEAD, .gitmodules or .git/config
git -C "$FX" status --porcelain >"$TMP/st1" || fail readonly
git -C "$FX" rev-parse HEAD >"$TMP/hd1" || fail readonly
sha256sum "$FX/.gitmodules" "$FX/.git/config" >"$TMP/sh1" || fail readonly
run_script --root "$FX" foo "$URL_FOO"
[ "$RC" -eq 0 ] || fail readonly
git -C "$FX" status --porcelain >"$TMP/st2" || fail readonly
git -C "$FX" rev-parse HEAD >"$TMP/hd2" || fail readonly
sha256sum "$FX/.gitmodules" "$FX/.git/config" >"$TMP/sh2" || fail readonly
cmp -s "$TMP/st1" "$TMP/st2" || fail readonly
cmp -s "$TMP/hd1" "$TMP/hd2" || fail readonly
cmp -s "$TMP/sh1" "$TMP/sh2" || fail readonly
[ ! -e "$FX/src/foo" ] || fail readonly

# words: no non-comment line runs a git write or a submodule add; each
# phrase line only echoes it
NONC=$(grep -v -E '^[[:space:]]*#' "$SCRIPT")
for phrase in 'git submodule add' 'git add' 'git commit'; do
  bad=$(printf '%s\n' "$NONC" | grep -F "$phrase" | grep -c -v -F 'echo ')
  [ "$bad" -eq 0 ] || fail words
done
hits=$(printf '%s\n' "$NONC" | grep -E -c 'git p[u]sh|git conf[i]g|git rem[o]te|git cl[o]ne|git check[o]ut|git fet[c]h|submodule upd[a]te|git -C "\$ROOT" (add|commit)')
[ "$hits" -eq 0 ] || fail words

# makefile: text checks only, make is never run here
mk_count=$(grep -c -x 'add-repo-steps:' "$MK")
[ "$mk_count" -eq 1 ] || fail makefile
next_line=$(grep -A1 -x 'add-repo-steps:' "$MK" | tail -n 1)
[ "$next_line" = "$(printf '\t@bash scripts/add-repo-steps.sh "$(REPO_NAME)" "$(REPO_URL)"')" ] || fail makefile
grep -E '^\.PHONY:' "$MK" | grep -q -w 'add-repo-steps' || fail makefile
echo_count=$(grep -F '@echo' "$MK" | grep -c -F 'add-repo-steps')
[ "$echo_count" -eq 1 ] || fail makefile
grep -F '@echo' "$MK" | grep -F 'add-repo-steps' | grep -q -F 'read-only' || fail makefile

echo "add-repo-steps tests: all passed"
