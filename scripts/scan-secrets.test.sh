#!/usr/bin/env bash
# scan-secrets.test.sh: fixture tests for scan-secrets.sh (30 cases).
#
# Builds scratch repos under a mktemp directory that a trap removes. It never
# touches the live checkout and never creates a git remote. Fixture tokens are
# assembled at run time from pieces, so no file in the tree holds a literal
# credential-shaped string. Fixture identity is a placeholder (fx, example.invalid).
set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P) || exit 1
SCAN="$HERE/scan-secrets.sh"
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
export GIT_AUTHOR_NAME=fx GIT_AUTHOR_EMAIL=fx@example.invalid
export GIT_COMMITTER_NAME=fx GIT_COMMITTER_EMAIL=fx@example.invalid

RUN36=abcdefghijklmnopqrstuvwxyz0123456789
TOK_GHP="$(printf 'gh%s_' p)$RUN36"
TOK_PAT="$(printf 'github_%s_' pat)$RUN36"
TOK_GHO="$(printf 'gh%s_' o)$RUN36"
TOK_OAI="$(printf 's%s-' k)$RUN36"
TOK_GOOG="$(printf '%s%s' A Iza)$RUN36"
TOK_PRIV="$(printf -- '-----BEGIN %s PRIVATE KEY-----' RSA)"
TOK_SLACK="$(printf 'xox%s-' b)0123456789ab"
TOK_AWS="$(printf 'AK%s' IA)ABCDEFGHIJKLMNOP"
SHORT_GHP="$(printf 'gh%s_' p)abcdefghijklmnopqrs"
SHORT_AWS="$(printf 'AK%s' IA)ABCDEFGHIJKLMNO"
SHORT_PAT="$(printf 'github_%s_' pat)abcdefghijklmnopqrs"
SHORT_GHO="$(printf 'gh%s_' o)abcdefghijklmnopqrs"
SHORT_OAI="$(printf 's%s-' k)abcdefghijklmnopqrs"
SHORT_GOOG="$(printf '%s%s' A Iza)abcdefghijklmnopqrstuvwxyz012"
SHORT_SLACK="$(printf 'xox%s-' b)012345678"

N=0
NAME=""
OUT=""
ERR=""
RC=0

begin() { N=$1; NAME=$2; }
fail() { echo "scan-secrets.test: FAIL case $N $NAME"; exit 1; }
want_rc() { [ "$RC" -eq "$1" ] || fail; }
has_line() { printf '%s\n' "$OUT" | grep -Fxq -- "$1" || fail; }
first_line() { [ "$(printf '%s\n' "$OUT" | head -n 1)" = "$1" ] || fail; }
last_line() { [ "$(printf '%s\n' "$OUT" | tail -n 1)" = "$1" ] || fail; }

run_scan() {
  OUT=$(bash "$SCAN" "$@" 2>"$TMP/stderr"); RC=$?
  ERR=$(<"$TMP/stderr")
}

mkrepo() { mkdir -p "$1" && git -C "$1" init -q || fail; }
commit_all() { git -C "$1" add -A && git -C "$1" -c commit.gpgsign=false commit -q -m fixture || fail; }

pattern_case() {  # pattern_case N NAME TEXT PATTERN-NAME
  begin "$1" "$2"
  local d="$TMP/c$1"
  mkrepo "$d"
  printf '%s\n' "$3" > "$d/a.txt"
  commit_all "$d"
  run_scan --root "$d"
  want_rc 1
  has_line "a.txt:1: $4"
  last_line "scan-secrets: 1 files, 8 patterns, 1 findings"
}

# 1 clean
begin 1 clean
d="$TMP/c1"; mkrepo "$d"; printf 'hello\n' > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 2-9 one token per pattern
pattern_case 2 ghp "$TOK_GHP" github-token-ghp
pattern_case 3 pat "$TOK_PAT" github-pat
pattern_case 4 gho "$TOK_GHO" github-token-gho
pattern_case 5 openai "$TOK_OAI" openai-style-key
pattern_case 6 google "$TOK_GOOG" google-api-key
pattern_case 7 privkey "$TOK_PRIV" private-key
pattern_case 8 slack "$TOK_SLACK" slack-token
pattern_case 9 aws "$TOK_AWS" aws-access-key

# 10 short-ghp
begin 10 short-ghp
d="$TMP/c10"; mkrepo "$d"; printf '%s\n' "$SHORT_GHP" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 11 short-aws
begin 11 short-aws
d="$TMP/c11"; mkrepo "$d"; printf '%s\n' "$SHORT_AWS" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 12 untracked
begin 12 untracked
d="$TMP/c12"; mkrepo "$d"; printf 'hello\n' > "$d/a.txt"; commit_all "$d"
printf '%s\n' "$TOK_GHP" > "$d/untracked.txt"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 13 binary
begin 13 binary
d="$TMP/c13"; mkrepo "$d"; printf 'x\000%s\n' "$TOK_GHP" > "$d/b.bin"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 14 symlink
begin 14 symlink
d="$TMP/c14"; mkrepo "$d"; printf 'hello\n' > "$d/a.txt"
printf '%s\n' "$TOK_GHP" > "$d/secret.txt"
ln -s secret.txt "$d/link.txt"
git -C "$d" add a.txt link.txt && git -C "$d" -c commit.gpgsign=false commit -q -m fixture || fail
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 15 no-value: the output of case 2 never shows the token text
begin 15 no-value
run_scan --root "$TMP/c2"
want_rc 1
has_line "a.txt:1: github-token-ghp"
[ "$(printf '%s\n' "$OUT" | grep -F -c -- "$TOK_GHP")" = 0 ] || fail

# 16 two-files
begin 16 two-files
d="$TMP/c16"; mkrepo "$d"
printf '%s\n' "$TOK_GHP" > "$d/a.txt"; printf '%s\n' "$TOK_GHP" > "$d/b.txt"
commit_all "$d"
run_scan --root "$d"
want_rc 1
has_line "a.txt:1: github-token-ghp"
has_line "b.txt:1: github-token-ghp"
last_line "scan-secrets: 2 files, 8 patterns, 2 findings"

# 17 line-number
begin 17 line-number
d="$TMP/c17"; mkrepo "$d"; printf 'one\ntwo\n%s\n' "$TOK_GHP" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 1
has_line "a.txt:3: github-token-ghp"
last_line "scan-secrets: 1 files, 8 patterns, 1 findings"

# 18 bad-option
begin 18 bad-option
run_scan --bogus
want_rc 2
[ "$ERR" = "usage: scan-secrets.sh [--root DIR]" ] || fail

# 19 root-no-value
begin 19 root-no-value
run_scan --root
want_rc 2

# 20 extra-arg
begin 20 extra-arg
run_scan "$TMP"
want_rc 2

# 21 no-root
begin 21 no-root
run_scan --root "$TMP/missing"
want_rc 1
has_line "scan-secrets: no such root directory $TMP/missing"

# 22 non-git
begin 22 non-git
d="$TMP/c22"; mkdir -p "$d"; res=$(cd "$d" && pwd -P)
run_scan --root "$d"
want_rc 1
has_line "scan-secrets: not a git work tree: $res"

# 23 subdir-root
begin 23 subdir-root
d="$TMP/c23"; mkrepo "$d"; mkdir -p "$d/sub"; printf 'hello\n' > "$d/sub/a.txt"; commit_all "$d"
res=$(cd "$d/sub" && pwd -P)
run_scan --root "$d/sub"
want_rc 1
has_line "scan-secrets: not a git work tree: $res"

# 24 header
begin 24 header
run_scan --root "$TMP/c1"
want_rc 0
first_line "scan-secrets: patterns: github-token-ghp github-pat github-token-gho openai-style-key google-api-key private-key slack-token aws-access-key"

# 25 short-pat
begin 25 short-pat
d="$TMP/c25"; mkrepo "$d"; printf '%s\n' "$SHORT_PAT" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 26 short-gho
begin 26 short-gho
d="$TMP/c26"; mkrepo "$d"; printf '%s\n' "$SHORT_GHO" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 27 short-openai
begin 27 short-openai
d="$TMP/c27"; mkrepo "$d"; printf '%s\n' "$SHORT_OAI" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 28 short-google
begin 28 short-google
d="$TMP/c28"; mkrepo "$d"; printf '%s\n' "$SHORT_GOOG" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 29 short-slack
begin 29 short-slack
d="$TMP/c29"; mkrepo "$d"; printf '%s\n' "$SHORT_SLACK" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 0
last_line "scan-secrets: 1 files, 8 patterns, 0 findings"

# 30 two-in-one-file
begin 30 two-in-one-file
d="$TMP/c30"; mkrepo "$d"; printf '%s\n%s\n' "$TOK_GHP" "$TOK_GHO" > "$d/a.txt"; commit_all "$d"
run_scan --root "$d"
want_rc 1
has_line "a.txt:1: github-token-ghp"
has_line "a.txt:2: github-token-gho"
last_line "scan-secrets: 1 files, 8 patterns, 2 findings"

echo "scan-secrets.test: all 30 cases passed"
exit 0
