#!/usr/bin/env bash
# scan-identity.test.sh: fixture tests for scripts/scan-identity.sh.
# Every repository used here lives under a mktemp directory. The origin owner
# reaches the script through --origin-url, so no remote is created anywhere.
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
SCAN=${SCAN:-$HERE/scan-identity.sh}
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
FAKEHOME=$T/fakehome
mkdir -p "$FAKEHOME"
URL=https://example.invalid/acme-org/repo.git
PAT='scan-identity: patterns: origin-owner home-path author-name author-email'
PAT3='scan-identity: patterns: home-path author-name author-email'
RC=0

fail() {
  echo "FAIL $1"
  exit 1
}

# nodisclose FILE: true when FILE holds none of the derived values.
nodisclose() {
  ! grep -q -F -e 'acme-org' -e 'Pat Example' -e 'pat@example.invalid' -e "$FAKEHOME" "$1"
}

# want LINE...: write the expected stdout, one line per argument, to $T/want.
want() {
  printf '%s\n' "$@" > "$T/want"
}

# run ARGS...: run the script with the fake home; stdout to $T/out, rc to RC.
run() {
  HOME=$FAKEHOME bash "$SCAN" "$@" > "$T/out" 2>/dev/null
  RC=$?
}

# expect NAME WANT_RC: stdout must equal $T/want, disclose nothing, and rc must match.
expect() {
  nodisclose "$T/out" || fail "$1"
  cmp -s "$T/out" "$T/want" || fail "$1"
  [ "$RC" -eq "$2" ] || fail "$1"
}

# init_fx DIR: repository with the two clean base files, no commit yet.
init_fx() {
  mkdir -p "$1" && HOME=$FAKEHOME git init -q "$1" 2>/dev/null && printf 'plain\n' > "$1/a.txt" && printf 'plain\n' > "$1/b.txt"
}

# commit_fx DIR: stage everything in the fixture and commit with the fixed identity.
commit_fx() {
  HOME=$FAKEHOME git -C "$1" add -A && HOME=$FAKEHOME GIT_AUTHOR_NAME='Pat Example' GIT_AUTHOR_EMAIL='pat@example.invalid' GIT_COMMITTER_NAME='Pat Example' GIT_COMMITTER_EMAIL='pat@example.invalid' git -C "$1" commit -q -m fixture
}

# commit_as DIR NAME EMAIL: stage everything in the fixture and commit with the given identity.
commit_as() {
  HOME=$FAKEHOME git -C "$1" add -A && HOME=$FAKEHOME GIT_AUTHOR_NAME="$2" GIT_AUTHOR_EMAIL="$3" GIT_COMMITTER_NAME="$2" GIT_COMMITTER_EMAIL="$3" git -C "$1" commit -q -m fixture
}

# mk NAME: fixture $T/NAME with the two base files committed.
mk() {
  init_fx "$T/$1" && commit_fx "$T/$1" || fail "fixture $1"
}

# clean: two clean tracked files, the owner passed through --origin-url.
mk C1
run --origin-url "$URL" --root "$T/C1"
want "$PAT" 'scan-identity: 2 files, 4 patterns, 0 findings'
expect clean 0

# org: the owner slug on line 2 of a.txt.
mk ORG
printf 'hello\nsee acme-org here\n' > "$T/ORG/a.txt"
commit_fx "$T/ORG"
run --origin-url "$URL" --root "$T/ORG"
want "$PAT" 'a.txt:2: origin-owner' 'scan-identity: 2 files, 4 patterns, 1 findings'
expect org 1

# home: the fake home path on line 1 of h.txt.
mk HOMEF
printf '%s\n' "$FAKEHOME" > "$T/HOMEF/h.txt"
commit_fx "$T/HOMEF"
run --origin-url "$URL" --root "$T/HOMEF"
want "$PAT" 'h.txt:1: home-path' 'scan-identity: 3 files, 4 patterns, 1 findings'
expect home 1

# name: the author name on line 3 of n.txt.
mk NAMEF
printf 'plain\nplain\nby Pat Example\n' > "$T/NAMEF/n.txt"
commit_fx "$T/NAMEF"
run --origin-url "$URL" --root "$T/NAMEF"
want "$PAT" 'n.txt:3: author-name' 'scan-identity: 3 files, 4 patterns, 1 findings'
expect name 1

# email: the author email on line 1 of e.txt.
mk EMAILF
printf 'pat@example.invalid\n' > "$T/EMAILF/e.txt"
commit_fx "$T/EMAILF"
run --origin-url "$URL" --root "$T/EMAILF"
want "$PAT" 'e.txt:1: author-email' 'scan-identity: 3 files, 4 patterns, 1 findings'
expect email 1

# twoonline: two values on one line of t.txt.
mk TWO
printf 'acme-org and Pat Example\n' > "$T/TWO/t.txt"
commit_fx "$T/TWO"
run --origin-url "$URL" --root "$T/TWO"
want "$PAT" 't.txt:1: origin-owner' 't.txt:1: author-name' 'scan-identity: 3 files, 4 patterns, 2 findings'
expect twoonline 1

# spaces: a path with a space in a directory name.
mk SP
mkdir -p "$T/SP/dir with space"
printf 'acme-org\n' > "$T/SP/dir with space/f.txt"
commit_fx "$T/SP"
run --origin-url "$URL" --root "$T/SP"
want "$PAT" 'dir with space/f.txt:1: origin-owner' 'scan-identity: 3 files, 4 patterns, 1 findings'
expect spaces 1

# untracked: a file that is never added.
mk UT
printf 'acme-org\n' > "$T/UT/u.txt"
run --origin-url "$URL" --root "$T/UT"
want "$PAT" 'scan-identity: 2 files, 4 patterns, 0 findings'
expect untracked 0

# symlink: a tracked link whose target lies outside the fixture.
mk SL
printf 'acme-org\n' > "$T/outside.txt"
ln -s "$T/outside.txt" "$T/SL/l.txt"
commit_fx "$T/SL"
run --origin-url "$URL" --root "$T/SL"
want "$PAT" 'scan-identity: 2 files, 4 patterns, 0 findings'
expect symlink 0

# gitlink: a submodule entry with no repository behind it.
mk GL
GLSHA=$(HOME=$FAKEHOME git -C "$T/GL" rev-parse HEAD)
HOME=$FAKEHOME git -C "$T/GL" update-index --add --cacheinfo "160000,$GLSHA,sub/x" || fail gitlink
HOME=$FAKEHOME GIT_AUTHOR_NAME='Pat Example' GIT_AUTHOR_EMAIL='pat@example.invalid' GIT_COMMITTER_NAME='Pat Example' GIT_COMMITTER_EMAIL='pat@example.invalid' git -C "$T/GL" commit -q -m gitlink || fail gitlink
run --origin-url "$URL" --root "$T/GL"
want "$PAT" 'scan-identity: 2 files, 4 patterns, 0 findings'
expect gitlink 0

# binary: a NUL byte before the owner slug.
mk BN
printf 'x\000acme-org\n' > "$T/BN/bin.dat"
commit_fx "$T/BN"
run --origin-url "$URL" --root "$T/BN"
want "$PAT" 'scan-identity: 3 files, 4 patterns, 0 findings'
expect binary 0

# noorigin: no --origin-url and no origin remote; the owner value is not derivable.
mk NO
run --root "$T/NO"
want "$PAT3" 'scan-identity: 2 files, 3 patterns, 0 findings'
expect noorigin 0

# nopatterns: one commit by a name and an email both shorter than 4 characters, HOME=/, no origin.
init_fx "$T/NP" && commit_as "$T/NP" 'Ab' 'a@b' || fail nopatterns
HOME=/ bash "$SCAN" --root "$T/NP" > "$T/out" 2>/dev/null
RC=$?
want 'scan-identity: no identity values could be derived'
expect nopatterns 1

# notrepo: a plain directory that is not a work tree.
mkdir -p "$T/NR"
run --root "$T/NR"
want "scan-identity: not a git work tree: $(cd "$T/NR" && pwd -P)"
expect notrepo 1

# subdir: a subdirectory of a work tree is not a work tree root.
mk SD
mkdir -p "$T/SD/sub"
run --root "$T/SD/sub"
want "scan-identity: not a git work tree: $(cd "$T/SD/sub" && pwd -P)"
expect subdir 1

# unreadable: a tracked file mode 000 (needs a non-root user to fail the read).
if [ "$(id -u)" -eq 0 ]; then
  fail unreadable-needs-nonroot
fi
mk UR
printf 'secret\n' > "$T/UR/secret.txt"
commit_fx "$T/UR"
chmod 000 "$T/UR/secret.txt"
run --origin-url "$URL" --root "$T/UR"
want "$PAT" 'scan-identity: cannot read secret.txt' 'scan-identity: 3 files, 4 patterns, 0 findings'
expect unreadable 1

# badarg: bad arguments exit 2 with empty stdout.
run --bogus
[ "$RC" -eq 2 ] && [ ! -s "$T/out" ] || fail badarg
run --root
[ "$RC" -eq 2 ] && [ ! -s "$T/out" ] || fail badarg
run --origin-url
[ "$RC" -eq 2 ] && [ ! -s "$T/out" ] || fail badarg

# noroot: --root names a path that does not exist.
run --root "$T/does-not-exist"
want "scan-identity: no such root directory $T/does-not-exist"
expect noroot 1

# relroot: clean fixture named by a relative --root from its parent.
( cd "$T" && HOME=$FAKEHOME bash "$SCAN" --origin-url "$URL" --root C1 > "$T/out" 2>/dev/null )
RC=$?
want "$PAT" 'scan-identity: 2 files, 4 patterns, 0 findings'
expect relroot 0

# readonly: an org run changes neither the index, HEAD, status nor any file.
mk RO
printf 'hello\nsee acme-org here\n' > "$T/RO/a.txt"
commit_fx "$T/RO"
HOME=$FAKEHOME git -C "$T/RO" status --porcelain > /dev/null
snap() {
  HOME=$FAKEHOME git -C "$T/RO" status --porcelain
  HOME=$FAKEHOME git -C "$T/RO" rev-parse HEAD
  (cd "$T/RO" && find . -type f -not -path './.git/*' | sort | xargs sha256sum)
  cksum < "$T/RO/.git/index"
}
snap > "$T/snap1"
run --origin-url "$URL" --root "$T/RO"
want "$PAT" 'a.txt:2: origin-owner' 'scan-identity: 2 files, 4 patterns, 1 findings'
expect readonly 1
snap > "$T/snap2"
cmp -s "$T/snap1" "$T/snap2" || fail readonly

# hist: the owner's commits sit under a bot commit on HEAD; both authors are searched.
mk HB
printf 'plain\n' > "$T/HB/c.txt"
commit_fx "$T/HB"
printf 'plain\n' > "$T/HB/d.txt"
commit_fx "$T/HB"
printf 'Pat Example\npat@example.invalid\n' > "$T/HB/n.txt"
commit_as "$T/HB" 'Bot Example' 'bot@example.invalid'
run --origin-url "$URL" --root "$T/HB"
want 'scan-identity: patterns: origin-owner home-path author-name author-name author-email author-email' 'n.txt:1: author-name' 'n.txt:2: author-email' 'scan-identity: 5 files, 6 patterns, 2 findings'
expect hist 1

# shallowwin: a shallow clone sees HEAD and two earlier commits; it prints the note and searches that window.
mk SW
printf 'plain\n' > "$T/SW/c.txt"
commit_fx "$T/SW"
printf 'plain\n' > "$T/SW/d.txt"
commit_fx "$T/SW"
printf 'Pat Example\npat@example.invalid\n' > "$T/SW/n.txt"
commit_as "$T/SW" 'Bot Example' 'bot@example.invalid'
HOME=$FAKEHOME git -C "$T/SW" rev-parse HEAD~2 > "$T/SW/.git/shallow" || fail shallowwin
run --origin-url "$URL" --root "$T/SW"
want 'scan-identity: patterns: origin-owner home-path author-name author-name author-email author-email' 'scan-identity: note: shallow clone, identities come from the visible history only' 'n.txt:1: author-name' 'n.txt:2: author-email' 'scan-identity: 5 files, 6 patterns, 2 findings'
expect shallowwin 1

# short: an author name and email both shorter than 4 characters are not searched; the owner's values remain.
mk SH
printf 'plain\n' > "$T/SH/c.txt"
commit_fx "$T/SH"
printf 'Ab\na@b\n' > "$T/SH/s.txt"
commit_as "$T/SH" 'Ab' 'a@b'
run --origin-url "$URL" --root "$T/SH"
want 'scan-identity: patterns: origin-owner home-path author-name author-email' 'scan-identity: 4 files, 4 patterns, 0 findings'
expect short 0

# nohist: HEAD's commit object is missing, so the history cannot be read and the scan stops.
mk NH
NHSHA=$(HOME=$FAKEHOME git -C "$T/NH" rev-parse HEAD) || fail nohist
NHOBJ=$T/NH/.git/objects/${NHSHA:0:2}/${NHSHA:2}
[ -f "$NHOBJ" ] || fail nohist
rm -f "$NHOBJ"
run --origin-url "$URL" --root "$T/NH"
want "scan-identity: cannot read history of $(cd "$T/NH" && pwd -P) (no commit at HEAD, or history unreadable)"
expect nohist 1

# brokenref: the branch HEAD names points at an absent object; the history cannot be read.
mk BR
BRREF=$(HOME=$FAKEHOME git -C "$T/BR" symbolic-ref HEAD) || fail brokenref
printf '%s\n' 0000000000000000000000000000000000000000 > "$T/BR/.git/$BRREF" || fail brokenref
HOME=$FAKEHOME git -C "$T/BR" log --format=%an HEAD > /dev/null 2>&1 && fail brokenref
run --origin-url "$URL" --root "$T/BR"
want "scan-identity: cannot read history of $(cd "$T/BR" && pwd -P) (no commit at HEAD, or history unreadable)"
expect brokenref 1

# unborn: a repository with no commit yet; the history cannot be read.
mkdir -p "$T/UB" && HOME=$FAKEHOME git init -q "$T/UB" 2>/dev/null || fail unborn
run --origin-url "$URL" --root "$T/UB"
want "scan-identity: cannot read history of $(cd "$T/UB" && pwd -P) (no commit at HEAD, or history unreadable)"
expect unborn 1

# sortnames, sortmails: a failed sort of one author list stops the scan. The PATH
# shim exits 1 only for the chosen read (mails hold '@', names do not) and hands
# the other read to the real sort.
REALSORT=$(command -v sort) || fail sortshim
mk SF
for c in 'sortnames names' 'sortmails mails'; do
  name=${c% *}
  mkdir -p "$T/$name" || fail "$name"
  cat > "$T/$name/sort" <<EOF || fail "$name"
#!/usr/bin/env bash
in=\$(cat)
kind=names
case \$in in *@*) kind=mails ;; esac
[ "\$kind" != ${c#* } ] || exit 1
printf '%s\n' "\$in" | "$REALSORT" "\$@"
EOF
  chmod +x "$T/$name/sort" || fail "$name"
  PATH=$T/$name:$PATH run --origin-url "$URL" --root "$T/SF"
  want "scan-identity: cannot read history of $(cd "$T/SF" && pwd -P) (no commit at HEAD, or history unreadable)"
  expect "$name" 1
done

# words: the script never adds, commits, pushes, checks out or configures git.
for w in 'git add' 'git commit' 'git push' 'git checkout' 'git config'; do
  n=$(grep -c -F -- "$w" "$HERE/scan-identity.sh")
  [ "$n" = 0 ] || fail words
done

# makefile: text check of the build tree Makefile (never run make here).
MK=$HERE/../Makefile
[ "$(grep -c -x 'scan-identity:' "$MK")" = 1 ] || fail makefile
[ "$(grep -A1 -x 'scan-identity:' "$MK" | sed -n 2p)" = "$(printf '\t@bash scripts/scan-identity.sh')" ] || fail makefile
grep '^\.PHONY:' "$MK" | grep -q -w 'scan-identity' || fail makefile
[ "$(grep -c '@echo "  scan-identity' "$MK")" = 1 ] || fail makefile

echo "scan-identity tests: all passed"
exit 0
