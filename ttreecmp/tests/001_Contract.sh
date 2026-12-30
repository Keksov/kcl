#!/usr/bin/env bash
# Contract - what this unit keeps of the kcl-wide contract (kcl/README.md section 1):
# it loads, and re-loads, under `set -eu`, without any fv.* unit and without a word; a
# tree and its copy are read and compared under `set -eu` and under a readonly LC_ALL,
# a copy that lacks a file is not complete; a second load changes nothing of the last
# compare's answers; the unit loaded from an image (lazy and not) works the same; a caller's
# ERR trap under `set -E` hears nothing of a call that returns 0. The answers one by one:
# 002_Calls.sh. FM_TTREECMP_FILE=FILE (the mutant harness,
# fv.fm/tests/mutants.sh): that copy is loaded in place of ttreecmp.sh, whole, by every
# test here, but where the unit is asked for by its name.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Contract" "$(dirname "$0")" "$@"

REAL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/ttreecmp.sh"
UNIT=${FM_TTREECMP_FILE:-$REAL}
KBOOL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"
# (a copy is not two folders below kbool.sh: that one first)
PRE=''
if [[ -n ${FM_TTREECMP_FILE-} ]]; then PRE="source '$KBOOL'"; source "$KBOOL"; fi
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
: "${TMP:?no folder of its own}"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass ok; else kt_test_fail "$err"; fi

expect_clean() {   # TITLE SNIPPET [BEFORE]
    local out rc err errf="$TMP/setu.err"
    kt_test_start "$1"
    out="$(bash -c "set -eu
${3-}
$PRE
source '$UNIT'
$2
printf OK" 2>"$errf" </dev/null)"; rc=$?
    err="$(<"$errf")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass ok; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
# a tree s, its copy c, whole but for item y, which lacks a file
mkdir -p -- "$TMP/t" "$TMP/s/x/sub" "$TMP/s/y" "$TMP/c/x/sub" "$TMP/c/y"
for f in s/x/a c/x/a; do printf 'aa' > "$TMP/$f"; done
for f in s/x/sub/b c/x/sub/b; do printf 'bbb' > "$TMP/$f"; done
for f in s/y/a c/y/a s/y/lost; do printf 'c' > "$TMP/$f"; done
READ="
SRC=('$TMP/s/x' '$TMP/s/y') COPY=('$TMP/c/x' '$TMP/c/y')
tjob.new
tjob.stage '$TMP/t'
REPLY=mine
ttreecmp.read SRC A
[[ \$RESULT == 7 ]]
ttreecmp.read COPY B
[[ \$RESULT == 6 && \$REPLY == mine ]]"
COMPARE="
ttreecmp.compare A B -
[[ \$RESULT == 1 && \$REPLY == mine && -z \${TTREECMP_VERDICT[0]} && \${TTREECMP_VERDICT[1]} == missing=1 ]]
[[ \${#TTREECMP_FILES[@]} == 2 && \"\${TTREECMP_FOLDERS[*]}\" == '$TMP/s/x/sub $TMP/s/x' ]]
[[ \"\${TTREECMP_DIFF_ITEM[*]} \${TTREECMP_DIFF_PATH[*]} \${TTREECMP_DIFF_KIND[*]}\" == '1 lost m' ]]
ttreecmp.why 1
[[ \$RESULT == '1 missing in the copy' ]]"
JOB="$READ$COMPARE
tjob.end"
expect_clean "the unit loads under set -eu" ":"
expect_clean "loading it twice is a no-op" "source '$UNIT'"
UNIT=$REAL expect_clean "kk.uses ttreecmp by name" "kk.uses ttreecmp; declare -F ttreecmp.read >/dev/null" "source '$KBOOL'"
expect_clean "a tree and its copy read and compared under set -eu: the whole one complete, its files and folders told, the one that lacks a file not" "$JOB"
expect_clean "… the same without an open job for the compare" "$READ
tjob.end$COMPARE"
expect_clean "a second load changes nothing of the last compare's answers" "$JOB
source '$UNIT'
[[ \${#TTREECMP_VERDICT[@]} == 2 && \${TTREECMP_VERDICT[1]} == missing=1 && \${#TTREECMP_FILES[@]} == 2 && \${#TTREECMP_FOLDERS[@]} == 2 && \${#TTREECMP_DIFF_ITEM[@]} == 1 ]]"
expect_clean "the same under a readonly LC_ALL" "$JOB" "readonly LC_ALL=C"
expect_clean "a failing call returns to the caller under set -e, and leaves nothing that could be taken for complete" "$JOB
ttreecmp.read SRC A || [ \"\$?\" = 3 ]
[[ \${#A_r[@]}\${#A_i[@]} == 00 ]]
ttreecmp.compare A B || [ \"\$?\" = 2 ]
[[ \${#TTREECMP_VERDICT[@]}\${#TTREECMP_FILES[@]}\${#TTREECMP_FOLDERS[@]} == 000 ]]
ttreecmp.why x || [ \"\$?\" = 2 ]
ttreecmp.why 0 || [ \"\$?\" = 2 ]
if ttreecmp.read SRC __tc_m; then exit 9; else [ \"\$?\" = 2 ]; fi"

kt_test_start "the caller's ERR trap under set -E: a call that returns 0 is no error of anything in it (whole copies; one unreadable stat; without a job), one that fails is the caller's own"
out="$(bash -c "$PRE
source '$UNIT'
$READ
tjob.end
h() { E+=\"[\${FUNCNAME[*]:1}]\"; }
E=''
set -E
trap h ERR
tjob.new
tjob.stage '$TMP/t'
__TC_JPV='' __TC_JSF=''
ttreecmp.read SRC A
__TC_JPV=0
ttreecmp.read COPY B
ttreecmp.compare A B -
tjob.end
ttreecmp.compare -a 0 A B -
ttreecmp.why 1
x=\$E E=''
ttreecmp.why 9
trap - ERR
printf '%s|%s' \"\$x\" \"\${E:+heard}\"" 2>&1 </dev/null)"
if [[ $out == '|heard' ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

# (the image folder is this test's own; the first start writes it, the second is loaded from it)
if [[ -z ${FM_TTREECMP_FILE-} ]]; then
    for lz in off on; do
        kt_test_start "from an image (KBOOL_IMAGE_LAZY=$lz): the same answers"
        ( umask 077 && mkdir -p -- "$TMP/img.$lz" )
        out=''
        for i in 1 2; do
            out+="$(env -u KBOOL_IMAGE -u KBOOL_IMAGE_CHECK -u KBOOL_IMAGE_CHAIN KBOOL_IMAGE_DIR="$TMP/img.$lz" KBOOL_IMAGE_LAZY="$lz" bash -c "set -eu
source '$KBOOL'
kk.image ttreecmp
if [[ -n \${__KK_UNIT_PID[ttreecmp]+x} ]]; then printf 'loaded '; else printf 'image '; fi
$JOB
printf 'OK '" 2>&1 </dev/null)"
        done
        if [[ $out == 'loaded OK image OK ' ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi
    done
fi

kt_test_start "loaded alone it loads no fv.* unit, and nothing named fv.* or FV_* is there"
out="$(bash -c "
source '$KBOOL'
source '$UNIT' || exit
for u in \"\${!__KK_UNITS[@]}\"; do [[ \$u != fv.* ]] || printf ' %s' \"\$u\"; done
compgen -A function fv.
compgen -v __FV_
compgen -v FV_
declare -F ttreecmp.compare >/dev/null && printf OK" 2>&1 </dev/null)"
if [[ $out == OK ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_start "loading and a compare leave only the unit's own names behind (ttreecmp.*, __TC_*, TTREECMP_*), none of its locals"
out="$(bash -c "
source '$KBOOL'
kk.uses tjob
compgen -v | LC_ALL=C sort > '$TMP/v0'
compgen -A function | LC_ALL=C sort > '$TMP/f0'
source '$UNIT'
$JOB
compgen -v | LC_ALL=C sort > '$TMP/v1'
compgen -A function | LC_ALL=C sort > '$TMP/f1'" 2>&1 </dev/null)"
newv="$(LC_ALL=C comm -13 "$TMP/v0" "$TMP/v1" | grep -vE '^(__TC_[A-Z]+|TTREECMP_[A-Z_]+|SRC|COPY|[AB]_[rxipkz]|BASH_REMATCH|RESULT|REPLY|KK_UNIT_DIR|LC_CTYPE|__kk_ft|__kk_[a-z_]+|__KK_SITE_[A-Z0-9]+)$' | tr '\n' ' ')"
newf="$(LC_ALL=C comm -13 "$TMP/f0" "$TMP/f1" | grep -vE '^ttreecmp\.' | tr '\n' ' ')"
if [[ -z $out && -s $TMP/f1 && -z $newv && -z $newf ]]; then kt_test_pass ok; else kt_test_fail "[$out] variables [$newv] functions [$newf]"; fi

# (README.md "Calls")
kt_test_start "the public calls are there; every other function of the unit is private (ttreecmp._…)"
pub=" read compare why findPrints "
bad=''
for f in $pub; do declare -F "ttreecmp.$f" >/dev/null || bad+=" no:$f"; done
while IFS= read -r f; do
    f=${f#ttreecmp.}
    [[ $f == _* || $pub == *" $f "* ]] || bad+=" more:$f"
done < <(compgen -A function ttreecmp.)
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG bash -c "$PRE
source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1 </dev/null)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi
