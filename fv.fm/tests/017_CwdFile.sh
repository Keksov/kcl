#!/usr/bin/env bash
# 017_CwdFile.sh - `--cwd-file FILE` and the `fm` wrapper (stage 11; PLAN
# §7.5), headless:
#   * FILE holds the active panel's folder and one NUL, nothing else (a
#     longer old content gone): after F10, after Alt+X, after Ctrl+C + F10
#     (Ctrl+C a key, NCC 1), after `cd` (non-ASCII too), the right panel's
#     after Tab; written whenever the active folder changes, so also when
#     the run ends by SIGINT (kill -INT from a key's hook); the start folder
#     is there before the first event (a kill at the first key); a caller's
#     noclobber does not stop the writes; /dev/null is allowed;
#   * refused (255, one stderr line, FILE not made): a FILE that cannot be
#     written (no such folder), an empty FILE, the option without its value,
#     a FILE that is a folder or a FIFO (nothing opened); a DIR that is not
#     a folder and no terminal leave FILE unmade;
#   * bin/kfm takes the option (a child, headless);
#   * examples/kfm.bash's `fm`, sourced in a subshell, a fake `kfm` first on
#     PATH: the caller's shell moves to the folder written (spaces, a
#     leading `-` relative, UTF-8), stays for a folder that does not exist or
#     an empty file, the arguments passed on after `--cwd-file F`, kfm's
#     status returned, the temporary file removed (under set -e too); a failing mktemp: kfm not
#     run, non-zero; the real bin/kfm (headless) through it: `cd sub` in kfm
#     moves the caller.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmcw_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmcw_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
cd "$TMP" || exit 1
S=$TMP/s S2=$TMP/s2 CW=$TMP/cwd
U=$'\xc3\xbcn\xc3\xaf'
fmt_tree "$S" d:sub 'd:sp ace' d:-dash "d:$U" f:a.txt >/dev/null
fmt_tree "$S2" f:x.txt >/dev/null
WR=$FM_TESTS_DIR/../examples/kfm.bash
typ() { local i; for (( i = 0; i < ${#1}; i++ )); do KEYS+=("raw:${1:i:1}"); done; }

# cwdr FILE — REPLY = FILE's text before its first NUL; CWOK=1 when FILE is
# exactly that text and one NUL
cwdr() {
    local n LC_ALL=C
    REPLY='' CWOK=0
    [[ -f $1 ]] || return 0
    if IFS= read -r -d '' REPLY < "$1"; then
        n=$(wc -c < "$1")
        if (( n == ${#REPLY} + 1 )); then CWOK=1; fi
    fi
}
# cw TITLE WANT KEY... — a run on S S2 with --cwd-file CW (an old, longer
# content first) and KEYs; FILE must be WANT + NUL
cw() {
    local t=$1 w=$2
    shift 2
    printf '%s' "$TMP/an/old/and/much/longer/content/than/any/folder/here/0123456789" > "$CW"
    fm_keys "$TMP/k.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" --cwd-file "$CW" "$S" "$S2"
    cwdr "$CW"
    kt_test_start "$t"
    if [[ $FM_RC == 0 && -z $FM_ERR && $CWOK == 1 && $REPLY == "$w" ]]; then kt_test_pass ok
    else kt_test_fail "rc [$FM_RC] err [$FM_ERR] file ok=$CWOK [$REPLY] want [$w]"; fi
}

kt_test_section "017: --cwd-file at the end of a run"
cw "F10: the left panel's folder and a NUL, the old content gone" "$S" f10
cw "Tab, F10: the right panel's" "$S2" tab f10
KEYS=(); typ 'cd sub'; KEYS+=(enter altx)
cw "cd sub, Alt+X: the new folder" "$S/sub" "${KEYS[@]}"
KEYS=(); typ "cd $U"; KEYS+=(enter f10)
cw "cd to a UTF-8 name, F10" "$S/$U" "${KEYS[@]}"
KEYS=(); typ "cd 'sp ace'"; KEYS+=(enter tab tab f10)
cw "cd 'sp ace', Tab twice, F10" "$S/sp ace" "${KEYS[@]}"
cw "Ctrl+C (a key: NCC 1), F10" "$S" ctrlc f10
kt_test_start "… Ctrl+C counted, not a quit"
if [[ $FM_NCC == 1 ]]; then kt_test_pass ok; else kt_test_fail "NCC [$FM_NCC]"; fi

kt_test_section "017: SIGINT"
HK[kbShiftF11]='kill -INT $BASHPID'
printf '%s\n' 'killed -' > "$TMP/fm.rc"
fm_keys "$TMP/k.keys" tab sf11 f10
rm -f -- "$CW"
fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" --cwd-file "$CW" "$S" "$S2"
HK[kbShiftF11]=''
cwdr "$CW"
kt_test_start "kill -INT after Tab: the run ends there (no F10), the file holds the right panel's folder"
if [[ $FM_RC != 0 && $CWOK == 1 && $REPLY == "$S2" ]]; then kt_test_pass "rc [$FM_RC]"
else kt_test_fail "rc [$FM_RC] file ok=$CWOK [$REPLY]"; fi

kt_test_section "017: the start's write"
HK[kbShiftF11]='kill -INT $BASHPID'
printf '%s\n' 'killed -' > "$TMP/fm.rc"
fm_keys "$TMP/k.keys" sf11 f10
rm -f -- "$CW"
fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" --cwd-file "$CW" "$S" "$S2"
HK[kbShiftF11]=''
cwdr "$CW"
kt_test_start "killed at the first key: the file already holds the start folder (written before the first event)"
if [[ $FM_RC != 0 && $CWOK == 1 && $REPLY == "$S" ]]; then kt_test_pass "rc [$FM_RC]"
else kt_test_fail "rc [$FM_RC] file ok=$CWOK [$REPLY]"; fi
fm_keys "$TMP/k.keys" f10
printf '%s' old > "$CW"
fm_cmd SHELLOPTS=braceexpand:hashall:interactive-comments:noclobber -- --fv-headless --fv-keys "$TMP/k.keys" --fv-out /dev/null --cwd-file "$CW" "$S"
cwdr "$CW"
kt_test_start "a caller's noclobber (SHELLOPTS) does not stop the writes (bin/kfm)"
if [[ $FM_RC == 0 && -z $FM_ERR && $CWOK == 1 && $REPLY == "$S" ]]; then kt_test_pass ok
else kt_test_fail "rc [$FM_RC] err [$FM_ERR] file ok=$CWOK [$REPLY]"; fi
printf '%s' old > "$CW"
rm -f -- "$FVW_TMP/fm.rc" "$FVW_TMP/fm.err"
set -o noclobber
fm_run -- --fv-keys "$TMP/k.keys" --cwd-file "$CW" "$S"
set +o noclobber
cwdr "$CW"
kt_test_start "the same in this shell (set -o noclobber around the call; the unit under test)"
if [[ $FM_RC == 0 && -z $FM_ERR && $CWOK == 1 && $REPLY == "$S" ]]; then kt_test_pass ok
else kt_test_fail "rc [$FM_RC] err [$FM_ERR] file ok=$CWOK [$REPLY]"; fi
fm_run -- --fv-keys "$TMP/k.keys" --cwd-file /dev/null "$S"
kt_test_start "--cwd-file /dev/null: allowed"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "017: the refusals"
fm_keys "$TMP/k.keys" f10
for v in "$TMP/nodir/cwd" ''; do
    fm_run -- --fv-keys "$TMP/k.keys" --cwd-file "$v" "$S"
    kt_test_start "--cwd-file '${v#"$TMP"/}': 255, one line on stderr naming it, no file"
    if [[ $FM_RC == 255 && $FM_ERR == "kfm: cannot write the cwd file '$v'"$'\n' && ! -e $TMP/nodir ]]; then kt_test_pass ok
    else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi
done
fm_run -- --fv-keys "$TMP/k.keys" "$S" --cwd-file
kt_test_start "--cwd-file without its value: 255, one line on stderr"
if [[ $FM_RC == 255 && $FM_ERR == kfm:*$'\n' && $FM_ERR != *$'\n'?* ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi
rm -rf -- "$TMP/ff"
fmt_tree "$TMP/ff" d:adir p:fifo >/dev/null
for v in "$TMP/ff/adir" "$TMP/ff/fifo"; do
    kt_test_start "--cwd-file '${v#"$TMP"/}' (not a regular file): 255, one line on stderr, nothing opened"
    if [[ ! -e $v ]]; then kt_test_pass "SKIP: ENV: no fifo here"; continue; fi
    fm_run -- --fv-keys "$TMP/k.keys" --cwd-file "$v" "$S"
    if [[ $FM_RC == 255 && $FM_ERR == "kfm: the cwd file '$v' is not a regular file"$'\n' && -z $FM_SCR ]]; then kt_test_pass ok
    else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi
done
rm -f -- "$CW"
fm_run -- --fv-keys "$TMP/k.keys" --cwd-file "$CW" "$TMP/nosuchdir"
kt_test_start "a DIR that is not a folder: 255, the cwd file not made"
if [[ $FM_RC == 255 && ! -e $CW ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] made [$([[ -e $CW ]] && echo y)] err [$FM_ERR]"; fi
rm -f -- "$CW"
( FV_TTY=$TMP/notty; export FV_TTY; fv.fm.main --cwd-file "$CW" "$S" </dev/null >/dev/null 2>"$TMP/nt.err"; printf '%s' "$?" > "$TMP/nt.rc" )
kt_test_start "no terminal: 255, the cwd file not made"
if [[ $(<"$TMP/nt.rc") == 255 && ! -e $CW && $(<"$TMP/nt.err") == *'no terminal'* ]]; then kt_test_pass ok
else kt_test_fail "rc [$(<"$TMP/nt.rc")] made [$([[ -e $CW ]] && echo y)] err [$(<"$TMP/nt.err")]"; fi

kt_test_section "017: bin/kfm"
rm -f -- "$CW"
fm_keys "$TMP/k.keys" tab f10
fm_cmd -- --fv-headless --fv-keys "$TMP/k.keys" --fv-out "$TMP/kfm.out" --cwd-file "$CW" "$S" "$S2"
cwdr "$CW"
kt_test_start "bin/kfm --cwd-file (headless, Tab, F10): 0, the right panel's folder"
if [[ $FM_RC == 0 && -z $FM_ERR && $CWOK == 1 && $REPLY == "$S2" ]]; then kt_test_pass ok
else kt_test_fail "rc [$FM_RC] err [$FM_ERR] file ok=$CWOK [$REPLY]"; fi

kt_test_section "017: the fm wrapper (examples/kfm.bash)"
mkdir -p -- "$TMP/fake" "$TMP/real" "$TMP/tt"
printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$@" > "$FAKE_LOG"' \
    'if [[ ${1-} == --cwd-file && -n ${FAKE_DIR+x} ]]; then printf "%s\0" "$FAKE_DIR" > "$2"; fi' \
    'exit "${FAKE_RC:-0}"' > "$TMP/fake/kfm"
printf '%s\n' '#!/usr/bin/env bash' "exec ${BASH@Q} ${FM_CMD@Q} \"\$@\"" > "$TMP/real/kfm"
chmod +x "$TMP/fake/kfm" "$TMP/real/kfm"
# wr BIN TMPDIR START ARG... — in a subshell: PATH=BIN:PATH, the wrapper
# sourced, cd START, fm ARG...; W_RC W_PWD, W_LOG (fake kfm's arguments, '|'
# after each), W_LEFT (files left in TMPDIR)
wr() {
    local b=$1 td=$2 st=$3 f
    local -a r=() lg=()
    shift 3
    rm -f -- "$TMP/w.res" "$TMP/fake.log"
    (
        export PATH="$b:$PATH" TMPDIR=$td FAKE_LOG=$TMP/fake.log
        source "$WR" || exit 97
        cd -- "$st" || exit 98
        fm "$@" </dev/null >/dev/null 2>"$TMP/w.err"
        printf '%s\0%s\0' "$?" "$PWD" > "$TMP/w.res"
    )
    mapfile -d '' -t r < "$TMP/w.res" 2>/dev/null || :
    W_RC=${r[0]-none} W_PWD=${r[1]-} W_LOG='' W_LEFT=0
    if [[ -f $TMP/fake.log ]]; then mapfile -t lg < "$TMP/fake.log"; for f in "${lg[@]}"; do W_LOG+=$f'|'; done; fi
    for f in "$td"/*; do if [[ -e $f ]]; then W_LEFT=$(( W_LEFT + 1 )); fi; done
}
export FAKE_DIR="$S/sp ace" FAKE_RC=3
wr "$TMP/fake" "$TMP/tt" "$S" a 'b c'
kt_test_start "a folder with a space: the caller moved, kfm's status 3, the arguments after --cwd-file F, the file removed"
if [[ $W_RC == 3 && $W_PWD == "$S/sp ace" && $W_LOG == --cwd-file\|"$TMP/tt/kfm."*'|a|b c|' && $W_LEFT == 0 ]]; then kt_test_pass ok
else kt_test_fail "rc [$W_RC] pwd [$W_PWD] log [$W_LOG] left $W_LEFT"; fi
rm -f -- "$TMP/w.res"
(
    export PATH="$TMP/fake:$PATH" TMPDIR=$TMP/tt FAKE_LOG=$TMP/fake.log
    source "$WR" || exit 97
    cd -- "$S" || exit 98
    trap 'printf "%s\0%s\0" "$?" "$PWD" > "$TMP/w.res"' EXIT
    set -e
    fm </dev/null >/dev/null 2>"$TMP/w.err"
    printf 'not reached\0' > "$TMP/w.res"
)
r=()
mapfile -d '' -t r < "$TMP/w.res" 2>/dev/null || :
left=0
for f in "$TMP/tt"/*; do if [[ -e $f ]]; then left=$(( left + 1 )); fi; done
kt_test_start "under set -e, kfm's status 3: the caller still moved and the file removed, then set -e ends it with 3"
if [[ ${r[0]-} == 3 && ${r[1]-} == "$S/sp ace" && $left == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc [${r[0]-}] pwd [${r[1]-}] left $left"; fi
export FAKE_DIR=-dash FAKE_RC=0
wr "$TMP/fake" "$TMP/tt" "$S"
kt_test_start "a relative folder with a leading '-': moved there"
if [[ $W_RC == 0 && $W_PWD == "$S/-dash" && $W_LEFT == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc [$W_RC] pwd [$W_PWD] left $W_LEFT"; fi
export FAKE_DIR="$S/$U"
wr "$TMP/fake" "$TMP/tt" "$S"
kt_test_start "a UTF-8 folder: moved there"
if [[ $W_RC == 0 && $W_PWD == "$S/$U" ]]; then kt_test_pass ok; else kt_test_fail "rc [$W_RC] pwd [$W_PWD]"; fi
export FAKE_DIR="$S/missing"
wr "$TMP/fake" "$TMP/tt" "$S"
kt_test_start "a folder that does not exist: the caller stays"
if [[ $W_RC == 0 && $W_PWD == "$S" && $W_LEFT == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc [$W_RC] pwd [$W_PWD] left $W_LEFT"; fi
unset FAKE_DIR
export FAKE_RC=5
wr "$TMP/fake" "$TMP/tt" "$S"
kt_test_start "nothing written: the caller stays, kfm's status 5"
if [[ $W_RC == 5 && $W_PWD == "$S" && $W_LEFT == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc [$W_RC] pwd [$W_PWD] left $W_LEFT"; fi
export FAKE_DIR="$S/sub" FAKE_RC=0
wr "$TMP/fake" "$TMP/nonexistent" "$S"
kt_test_start "mktemp fails (TMPDIR missing): kfm not run, non-zero, the caller stays"
if [[ $W_RC != 0 && $W_RC != none && $W_PWD == "$S" && -z $W_LOG ]]; then kt_test_pass "rc $W_RC"; else kt_test_fail "rc [$W_RC] pwd [$W_PWD] log [$W_LOG]"; fi
unset FAKE_DIR FAKE_RC
KEYS=(); typ 'cd sub'; KEYS+=(enter f10)
fm_keys "$TMP/k.keys" "${KEYS[@]}"
wr "$TMP/real" "$TMP/tt" "$TMP" --fv-headless --fv-keys "$TMP/k.keys" --fv-out "$TMP/kfm.out" "$S" "$S2"
kt_test_start "the real bin/kfm through fm: cd sub in kfm moves the caller to it"
if [[ $W_RC == 0 && $W_PWD == "$S/sub" && $W_LEFT == 0 ]]; then kt_test_pass ok
else kt_test_fail "rc [$W_RC] pwd [$W_PWD] left $W_LEFT err [$(<"$TMP/w.err")]"; fi

kt_test_log "017_CwdFile.sh completed"
