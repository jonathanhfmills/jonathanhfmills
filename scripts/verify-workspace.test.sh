#!/usr/bin/env bash
# verify-workspace.test.sh: fixture tests for scripts/verify-workspace.sh.
#
# Each case builds throw-away repositories under mktemp -d and runs the script
# from the same copy as this file. Nothing touches a real checkout. Stdout is
# compared exactly. A case that cannot run here prints a SKIP line. A failing
# case prints FAIL <name> and exits 1. On success the last line is
# "verify-workspace tests: all passed".

set -u

fail() {
  echo "FAIL $1"
  exit 1
}

SELF_DIR=$(cd "$(dirname "$0")" && pwd -P) || exit 1
SCRIPT="$SELF_DIR/verify-workspace.sh"
[ -f "$SCRIPT" ] || fail "script missing at $SCRIPT"

BASE=$(mktemp -d) || exit 1
[ -n "$BASE" ] || exit 1
trap 'rm -rf -- "$BASE"' EXIT

export GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

lines() {
  printf '%s\n' "$@"
}

# Two upstream repositories, one commit each. Only read by the tests.
mk_up() {
  git init -q "$1" || fail "setup init $1"
  echo "$2" > "$1/f" || fail "setup write $1"
  git -C "$1" add f || fail "setup add $1"
  git -C "$1" commit -q -m up || fail "setup commit $1"
}
mk_up "$BASE/up1" one
mk_up "$BASE/up2" two

N=0
FX=""
R=""

# Fresh fixture: superproject R with sub/one (up1) and sub/two (up2), committed.
new_fixture() {
  N=$((N + 1))
  FX="$BASE/case$N"
  R="$FX/R"
  mkdir -p "$FX" || fail "setup mkdir"
  git init -q "$R" || fail "setup init R"
  echo readme > "$R/README" || fail "setup readme"
  git -C "$R" add README || fail "setup add readme"
  git -C "$R" commit -q -m init || fail "setup commit init"
  git -C "$R" -c protocol.file.allow=always submodule add -q "$BASE/up1" sub/one || fail "setup submodule one"
  git -C "$R" -c protocol.file.allow=always submodule add -q "$BASE/up2" sub/two || fail "setup submodule two"
  git -C "$R" commit -q -m "add submodules" || fail "setup commit submodules"
}

# Runs the script. Sets OUT (stdout) and RC.
run_script() {
  OUT=$(bash "$SCRIPT" "$@" 2>/dev/null); RC=$?
}

# check NAME WANT_RC WANT_STDOUT, using OUT and RC from run_script.
check() {
  if [ "$RC" -ne "$2" ]; then
    echo "rc=$RC want=$2" >&2
    printf 'stdout:\n%s\n' "$OUT" >&2
    fail "$1"
  fi
  if [ "$OUT" != "$3" ]; then
    printf 'got:\n%s\nwant:\n%s\n' "$OUT" "$3" >&2
    fail "$1"
  fi
}

# Writes a .gitmodules holding the given stanza text, uncommitted.
write_gitmodules() {
  cat > "$R/.gitmodules"
}

# Common whitespace fixture: section one holds the given path line, section two is clean.
whitespace_case() {  # NAME PATH_LINE
  new_fixture
  cat > "$R/.gitmodules" <<EOF
[submodule "one"]
	$2
	url = ./one
[submodule "two"]
	path = sub/two
	url = ./two
EOF
  run_script --root "$R"
  check "$1" 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a path or section name contains whitespace)")"
}

# 1. clean
new_fixture
git -C "$R" status --porcelain >/dev/null 2>&1
idx0=$(sha256sum "$R/.git/index" | cut -d' ' -f1)
st0=$(git -C "$R" status --porcelain 2>/dev/null)
run_script --root "$R"
check clean 0 "$(lines 'sub/one: ok' 'sub/two: ok' 'verify-workspace: 2 submodules, 2 ok, 0 findings')"
idx1=$(sha256sum "$R/.git/index" | cut -d' ' -f1)
st1=$(git -C "$R" status --porcelain 2>/dev/null)
[ "$idx0" = "$idx1" ] || fail "clean: parent index changed"
[ "$st0" = "$st1" ] || fail "clean: parent status changed"

# 2. dirty
new_fixture
echo x > "$R/sub/one/untracked" || fail "dirty setup"
run_script --root "$R"
check dirty 1 "$(lines 'sub/one: dirty' 'sub/two: ok' 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 3. drifted
new_fixture
P=$(git -C "$R/sub/two" rev-parse HEAD)
git -C "$R/sub/two" commit -q --allow-empty -m drift || fail "drift setup"
H=$(git -C "$R/sub/two" rev-parse HEAD)
run_script --root "$R"
check drifted 1 "$(lines 'sub/one: ok' "sub/two: drifted (pinned ${P:0:12}, head ${H:0:12})" 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 4. drifted and dirty
new_fixture
P=$(git -C "$R/sub/two" rev-parse HEAD)
git -C "$R/sub/two" commit -q --allow-empty -m drift || fail "drift setup"
H=$(git -C "$R/sub/two" rev-parse HEAD)
echo x > "$R/sub/two/untracked" || fail "drift dirty setup"
run_script --root "$R"
check drifted-dirty 1 "$(lines 'sub/one: ok' "sub/two: drifted (pinned ${P:0:12}, head ${H:0:12}) dirty" 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 5. missing
new_fixture
git clone -q "$R" "$FX/R2" || fail "missing clone"
run_script --root "$FX/R2"
check missing 1 "$(lines 'sub/one: missing' 'sub/two: missing' 'verify-workspace: 2 submodules, 0 ok, 2 findings')"

# 6. unpinned
new_fixture
printf '[submodule "ghost"]\n\tpath = sub/ghost\n\turl = ./ghost\n' >> "$R/.gitmodules" || fail "unpinned setup"
run_script --root "$R"
check unpinned 1 "$(lines 'sub/one: ok' 'sub/two: ok' 'sub/ghost: unpinned' 'verify-workspace: 3 submodules, 2 ok, 1 findings')"

# 7. no .gitmodules
PLAIN="$BASE/plain"
git init -q "$PLAIN" || fail "plain init"
echo x > "$PLAIN/f" || fail "plain write"
git -C "$PLAIN" add f || fail "plain add"
git -C "$PLAIN" commit -q -m plain || fail "plain commit"
run_script --root "$PLAIN"
check no-gitmodules 1 "$(lines "verify-workspace: no .gitmodules in $(cd "$PLAIN" && pwd -P)")"

# 8. status-failed
new_fixture
gd=$(git -C "$R/sub/one" rev-parse --absolute-git-dir) || fail "status-failed gitdir"
echo garbage > "$gd/index" || fail "status-failed write"
run_script --root "$R"
check status-failed 1 "$(lines 'sub/one: status-failed' 'sub/two: ok' 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 9. malformed .gitmodules
new_fixture
printf '[submodule "x"\n' > "$R/.gitmodules" || fail "malformed write"
git -C "$R" config -f .gitmodules --get-regexp '^submodule\..*\.path$' >/dev/null 2>&1; mg=$?
if [ "$mg" -eq 0 ] || [ "$mg" -eq 1 ]; then
  fail "malformed: git accepted the file (rc $mg), case not valid"
fi
run_script --root "$R"
check malformed 1 "$(lines "verify-workspace: cannot read .gitmodules in $(cd "$R" && pwd -P)")"

# 10. unreadable .gitmodules
new_fixture
chmod 000 "$R/.gitmodules" || fail "unreadable chmod"
if [ -r "$R/.gitmodules" ]; then
  chmod 600 "$R/.gitmodules"
  echo "SKIP unreadable .gitmodules: still readable after chmod 000 (running as root?)"
else
  run_script --root "$R"
  chmod 600 "$R/.gitmodules"
  check unreadable 1 "$(lines "verify-workspace: cannot read .gitmodules in $(cd "$R" && pwd -P)")"
fi

# 11. empty path value
new_fixture
write_gitmodules <<'EOF'
[submodule "one"]
	path =
	url = ./one
EOF
run_script --root "$R"
check empty-path 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 12. misspelled key
new_fixture
write_gitmodules <<'EOF'
[submodule "one"]
	pth = sub/one
	url = ./one
EOF
run_script --root "$R"
check misspelled-key 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 13. duplicate path key
new_fixture
write_gitmodules <<'EOF'
[submodule "one"]
	path = sub/one
	path = sub/one
	url = ./one
[submodule "two"]
	url = ./two
EOF
run_script --root "$R"
check duplicate-path-key 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 14. double path, no empty section (kills mut4 alone)
new_fixture
write_gitmodules <<'EOF'
[submodule "one"]
	path = sub/one
	path = sub/two
	url = ./one
[submodule "two"]
	path = sub/two
	url = ./two
EOF
run_script --root "$R"
check double-path 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 15. lone empty header (kills mut7 alone)
new_fixture
write_gitmodules <<'EOF'
[Submodule "x"]
EOF
run_script --root "$R"
check lone-empty-header 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 16. two headers on one line (also kills mut9)
new_fixture
write_gitmodules <<'EOF'
[submodule "a"] [submodule "b"]
	path = sub/one
EOF
run_script --root "$R"
check two-headers-one-line 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 17. keyless dotted header beside a good section (kills mut9)
new_fixture
write_gitmodules <<'EOF'
[submodule.y]
[submodule "one"]
	path = sub/one
	url = ./one
EOF
run_script --root "$R"
check keyless-dotted-header 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 18. hash inside a quoted name
new_fixture
write_gitmodules <<'EOF'
[submodule "a#"][submodule "one"]
	path = sub/one
	url = ./one
EOF
run_script --root "$R"
check hash-in-quoted-name 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 19. byte order mark on a lone header (kills mut9)
new_fixture
printf '\xef\xbb\xbf[submodule "x"]\n' > "$R/.gitmodules" || fail "bom write"
run_script --root "$R"
check bom-lone-header 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 20. untracked file hidden by user config (kills mut8)
new_fixture
echo x > "$R/sub/one/untracked" || fail "hidden-untracked setup"
printf '[status]\n\tshowUntrackedFiles = no\n' > "$FX/usercfg" || fail "hidden-untracked cfg"
OUT=$(GIT_CONFIG_GLOBAL="$FX/usercfg" bash "$SCRIPT" --root "$R" 2>/dev/null); RC=$?
check hidden-untracked 1 "$(lines 'sub/one: dirty' 'sub/two: ok' 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 21. path with whitespace (kills mut10 alone)
whitespace_case path-with-space "path = sub/one extra"

# 22. quoted leading space
whitespace_case quoted-leading-space 'path = " sub/one"'

# 23. quoted trailing space
whitespace_case quoted-trailing-space 'path = "sub/one "'

# 24. quoted leading tab (a backslash escape, refused by the whitespace guard first)
whitespace_case quoted-leading-tab 'path = "\tsub/one"'

# 25. newline escape in the value
whitespace_case newline-escape-value 'path = "sub/one\nx"'

# 26. section name with a space
new_fixture
write_gitmodules <<'EOF'
[submodule "a b"]
	path = sub/one
	url = ./one
[submodule "two"]
	path = sub/two
	url = ./two
EOF
run_script --root "$R"
check section-name-space 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a path or section name contains whitespace)")"

# 27. section name with a tab inside
new_fixture
printf '[submodule "a\tb"]\n\tpath = sub/one\n\turl = ./one\n[submodule "two"]\n\tpath = sub/two\n\turl = ./two\n' > "$R/.gitmodules" || fail "tab-name write"
run_script --root "$R"
check section-name-tab 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a path or section name contains whitespace)")"

# 28. forged key line through a newline escape (kills mut11 alone)
new_fixture
write_gitmodules <<'EOF'
[submodule "one"]
	path = "sub/one\nsubmodule.two.path sub/two"
	url = ./one
[submodule "two"]
	path =
	url = ./two
EOF
run_script --root "$R"
check forged-key-line 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a backslash is not supported)")"

# 29. leading-slash path (the old rev-parse lookup fails this)
new_fixture
git -C "$R" commit -q --allow-empty -m subs || fail "leading-slash commit"
git clone -q "$R" "$R/subs" || fail "leading-slash clone"
write_gitmodules <<'EOF'
[submodule "s"]
	path = /subs
	url = ./s
EOF
run_script --root "$R"
check leading-slash 1 "$(lines '/subs: unpinned' 'sub/one: unlisted' 'sub/two: unlisted' 'verify-workspace: 3 submodules, 0 ok, 3 findings')"

# 30. relative root, run from the parent directory
new_fixture
OUT=$(cd "$FX" && bash "$SCRIPT" --root R 2>/dev/null); RC=$?
check relative-root 0 "$(lines 'sub/one: ok' 'sub/two: ok' 'verify-workspace: 2 submodules, 2 ok, 0 findings')"

# 31. symlinked leaf (regression)
new_fixture
git clone -q "$BASE/up1" "$FX/clone1" || fail "symlink-leaf clone"
rm -rf "$R/sub/one" || fail "symlink-leaf rm"
ln -s "$FX/clone1" "$R/sub/one" || fail "symlink-leaf ln"
run_script --root "$R"
check symlinked-leaf 1 "$(lines 'sub/one: missing' 'sub/two: ok' 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 32. symlinked parent directory (regression)
new_fixture
mkdir -p "$FX/outsub" || fail "symlink-parent mkdir"
git clone -q "$BASE/up1" "$FX/outsub/one" || fail "symlink-parent clone one"
git clone -q "$BASE/up2" "$FX/outsub/two" || fail "symlink-parent clone two"
rm -rf "$R/sub" || fail "symlink-parent rm"
ln -s "$FX/outsub" "$R/sub" || fail "symlink-parent ln"
run_script --root "$R"
check symlinked-parent 1 "$(lines 'sub/one: missing' 'sub/two: missing' 'verify-workspace: 2 submodules, 0 ok, 2 findings')"

# 33. empty subsection name beside a good section
new_fixture
write_gitmodules <<'EOF'
[submodule ""]
	path = sub/two
	url = ./x
[submodule "one"]
	path = sub/one
	url = ./one
EOF
run_script --root "$R"
check empty-subsection-name 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 34. empty header beside a good section
new_fixture
write_gitmodules <<'EOF'
[submodule "x"]
[submodule "one"]
	path = sub/one
	url = ./one
EOF
run_script --root "$R"
check empty-header-beside-good 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 35. empty path offset by a double path
new_fixture
write_gitmodules <<'EOF'
[submodule "A"]
	path =
	url = ./a
[submodule "B"]
	path = sub/one
	path = sub/two
	url = ./b
EOF
run_script --root "$R"
check empty-path-offset 1 "$(lines "verify-workspace: cannot trust .gitmodules in $(cd "$R" && pwd -P) (a section has no path)")"

# 36. unlisted gitlink
new_fixture
write_gitmodules <<'EOF'
[submodule "one"]
	path = sub/one
	url = ./one
EOF
run_script --root "$R"
check unlisted 1 "$(lines 'sub/one: ok' 'sub/two: unlisted' 'verify-workspace: 2 submodules, 1 ok, 1 findings')"

# 37. bad argument
OUT=$(bash "$SCRIPT" --bogus 2>/dev/null); RC=$?
check bad-argument 2 ""

# 38. missing root directory
new_fixture
OUTF="$BASE/missing-root.out"; ERRF="$BASE/missing-root.err"
(cd "$FX" && bash "$SCRIPT" --root R-absent >"$OUTF" 2>"$ERRF"); RC=$?
OUT=$(cat "$OUTF")
check missing-root-directory 1 "verify-workspace: no such root directory R-absent"
[ ! -s "$ERRF" ] || fail "missing-root-directory: stderr not empty"

# 39. partial read: cat prints the whole file but exits 1 (kills mut12 alone)
new_fixture
FAKE="$FX/fakebin"
mkdir -p "$FAKE" || fail "partial-read mkdir"
printf '#!/usr/bin/env bash\nhead -n 100 -- "$2"; exit 1\n' > "$FAKE/cat" || fail "partial-read write"
chmod +x "$FAKE/cat" || fail "partial-read chmod"
OUT=$(PATH="$FAKE:$PATH" bash "$SCRIPT" --root "$R" 2>/dev/null); RC=$?
check partial-read 1 "$(lines "verify-workspace: cannot read .gitmodules in $(cd "$R" && pwd -P)")"

echo "verify-workspace tests: all passed"
