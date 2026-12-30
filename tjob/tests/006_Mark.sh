#!/usr/bin/env bash
# Mark - tjob.new -m MARK: the names on the disk (.MARK-job-PID-N, in it .MARK-mf-PID-N) and
# the runner's own messages (MARK: …) have it, `kcl` without; what is removed must have this
# job's own MARK in its name, in this shell and in the watchdog; the entry of the tools'
# environment is the unit's own whatever the MARK. FM_TJOB_FILE=FILE: that copy of the unit.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Mark" "$(dirname "$0")" "$@"

KBOOL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"
UNIT=${FM_TJOB_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"}
source "$KBOOL"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
: "${TMP:?no folder of its own}"
mkdir -p -- "$TMP/dst"
# later TEST… - rc 0 once it holds, 20 s at most
later() { local n; for (( n = 0; n < 200; n++ )); do if "$@"; then return 0; fi; sleep 0.1; done; return 1; }
gone() { [[ ! -e $1 && ! -L $1 ]]; }

kt_test_start "the MARKs that can be: 1 to 32 ASCII letters, digits, _ and -, the first no -; any other word: rc 2, RESULT '', no job"
bad='' M32=abcdefghijklmnopqrstuvwxyz012345
for m in a A 0 _ kfm my-tool T_1-x "$M32"; do RESULT=x; tjob.new -m "$m" || bad+=" {$m: rc $?}"; if [[ $RESULT != x ]]; then bad+=" {$m: RESULT}"; fi; tjob.end; done
for m in '' - -a a/b ../a . a.b 'a b' '*' é a$'\n' "${M32}6" 'a:b'; do
    RESULT=x r=0; tjob.new -m "$m" || r=$?
    if [[ $r != 2 || -n $RESULT ]] || tjob.isOpen; then bad+=" {${m@Q}: rc $r RESULT [$RESULT]}"; tjob.end; fi
done
RESULT=x r=0; tjob.new -m || r=$?; if [[ $r != 2 || -n $RESULT ]]; then bad+=" {-m alone: rc $r}"; fi
RESULT=x r=0; tjob.new -s -m || r=$?; if [[ $r != 2 || -n $RESULT ]] || tjob.isOpen; then bad+=" {-s -m: rc $r}"; fi
tjob.new -m x -s || bad+=" {-m x -s: rc $?}"; tjob.end
tjob.new -s -m x || bad+=" {-s -m x: rc $?}"; tjob.end
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

for m in kcl kfm T_1-x; do
    kt_test_start "MARK $m$(if [[ $m == kcl ]]; then echo ', the default'; fi): the staging folder, the job's own in it, the messages"
    bad=''
    if [[ $m == kcl ]]; then tjob.new; else tjob.new -m "$m"; fi
    tjob.stage "$TMP/dst"; S=$RESULT
    if [[ ! $S =~ ^"$TMP/dst/.$m-job-$BASHPID-"[0-9]+$ || ! -d $S ]]; then bad+=" {stage [$S]}"; fi
    tjob.folder; F=$RESULT
    if [[ ! $F =~ ^"$S/.$m-mf-$BASHPID-"[0-9]+$ || ! -d $F ]]; then bad+=" {folder [$F]}"; fi
    # (the folder of -c is not the one its fd is on; the staging folder an operand names is not there)
    mkdir -p -- "$TMP/a" "$TMP/b"
    tjob.hold "$TMP/a"; h=$RESULT
    tjob.add -c "$TMP/b" "$h" -- true
    tjob.add -k -c "$TMP/a" "$h" -- touch "./${S##*/}/x"
    tjob.run
    if [[ "${TJOB_STATUS[*]}" != '125 125' || ${#TJOB_LINES[@]} != 2 \
        || ${TJOB_LINES[0]} != "$m: the folder is no longer the one it was asked in: nothing run" \
        || ${TJOB_LINES[1]} != "$m: the staging folder is not there: nothing run" ]]; then bad+=" {status ${TJOB_STATUS[*]}: $(printf '[%s]' "${TJOB_LINES[@]}")}"; fi
    exec {h}<&-
    tjob.add -- sh -c 'env | grep -E "^__[A-Z_]*JOB="'
    tjob.run
    if [[ ${TJOB_LINES[2]-} != "__TJOB=$BASHPID-"* || ${#TJOB_LINES[@]} != 3 || ${TJOB_LINES[2]} == *"$m"* ]]; then bad+=" {environment: $(printf '[%s]' "${TJOB_LINES[@]:2}")}"; fi
    tjob.end || bad+=" {end $?}"
    if [[ -n $(ls -A -- "$TMP/dst") ]]; then bad+=" {left $(ls -A -- "$TMP/dst")}"; fi
    if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
done

kt_test_start "a folder with another MARK is not the job's: tjob.isStage says no, tjob.end refuses it, it stays"
O=$TMP/dst/.other-job-$BASHPID-1
mkdir -- "$O"; : > "$O/theirs"
bad=''
tjob.new -m mine; tjob.stage "$TMP/dst"; S=$RESULT
if ! tjob.isStage "$S"; then bad+=" {its own: no}"; fi
# (the state changed by hand: what a wrong path in it would do)
__TJ_JOB[stage]=$O
if tjob.isStage "$O"; then bad+=" {isStage yes}"; fi
r=0; tjob.end || r=$?
tjob.get why
if [[ $r != 1 || $RESULT != refused || ! -f $O/theirs || ! -d $S ]]; then bad+=" {end rc $r why $RESULT}"; fi
rmdir -- "$S"
for m in min mine- mine-job mine-job-1 mine2 MINE; do
    x=$TMP/dst/.$m-job-1-1
    mkdir -p -- "$x"
    tjob.new -m mine; __TJ_JOB[stage]=$x __TJ_JOB[T]=$TMP/dst
    if tjob.isStage "$x"; then bad+=" {$m taken for mine}"; fi
    __TJ_JOB[stage]=''; tjob.end
    rmdir -- "$x"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

# killed MARK NAME - a child shell whose job has MARK and whose watchdog is told of dst/NAME, killed
killed() {
    { bash -c "
source '$KBOOL'
source '$UNIT'
tjob.new -m '$1' || exit
tjob.stage '$TMP/dst' || exit
if [[ -n '$2' ]]; then rmdir -- \"\$RESULT\"; tjob._wd 's $TMP/dst/$2'; fi
kill -KILL \$\$" </dev/null >"$TMP/out" 2>&1; } 2>/dev/null
}
kt_test_start "the shell killed: the watchdog removes the folder with its job's MARK, and never one with another"
killed mine ''
gone_all() { local f; for f in "$TMP/dst"/.mine-job-*; do if [[ -e $f ]]; then return 1; fi; done; }
r1=0; later gone_all || r1=1
mkdir -- "$TMP/dst/.mine-job-1-1"
killed mine .mine-job-1-1; r2=0; later gone "$TMP/dst/.mine-job-1-1" || r2=1
killed mine "${O##*/}"
mkdir -- "$TMP/dst/.mine-job-1-2"; killed mine2 .mine-job-1-2
sleep 3
if [[ $r1 == 0 && $r2 == 0 && -f $O/theirs && -d $TMP/dst/.mine-job-1-2 ]]; then kt_test_pass ok; else kt_test_fail "$r1 $r2 [$(<"$TMP/out")] $(ls -A -- "$TMP/dst")"; fi
