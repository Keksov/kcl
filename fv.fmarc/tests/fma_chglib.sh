#!/usr/bin/env bash
# fma_chglib.sh - what the tests of a change share (Remove, MakeDir, Put, Rename, Pack). Not a test file. Sourced after fma_init and
# fma_getlib.sh, whose AT, DO, RUNS are used here: 1 the run that writes the new archive, 2 that tests it, 3 that lists it.
#
#   mka KIND...       the archives @/a/x.KIND, made by the tools from the files of `src_`, those whose tool is here; KINDS = these
#   one_              mka of a tar, of a zip where no tar can be changed (FreeBSD: no GNU tar); K its kind, X the file;
#                     rc 1: neither, the skips are said
#   pack_ KIND FILE NAME...  FILE = these files of `src_`, by the tool
#   at_ FILE [DIR]    an object on FILE, its folder DIR read; P the place
#   rm_ NAME...       Remove in P; R as of `c`, and ` +N` when it has run a job N times
#   md_ NAME          MakeDir in P
#   put_ NAME...      Put these of the folder S into P, with the words of REPL (a `replace` and what SEEN says); SEEN = its REPLY
#   ren_ NAME NEW     Rename in P
#   pk_ FILE NAME...  Pack these of the folder S into FILE of the folder A, by an object that is not opened; REPL, SEEN as of put_
#   hold_ [FILE]      remembers the folder A, and FILE of it; stays WHAT WANT: a test, R is WANT, a pattern, A has the names it had,
#                     FILE is as it was to the byte, and nothing of an object or a job is left
#   ents              R = the rows of P read again (no `fresh`), ` +N` when that was by a job
#   un_ KIND FILE     REPLY = what its tool unpacks from FILE, as tree_ has it
#   keep_ FILE        remembers FILE; kept WHAT WANT: a test, R is WANT, a pattern, FILE is as it was to the byte,
#                     nothing is beside it, no job is open, and the object reads its list as ever, without a job
A=$TMP/a
mkdir -p "$A"
src_() {
    mkdir -p docs/sub
    echo 1 > 'a b'; echo 2 > '%41x'; echo 3 > '$(echo x)'; echo 4 > keep; echo 5 > docs/in; echo 6 > docs/sub/deep
}
KINDS=()
pack_() (
    k=$1 f=$2
    shift 2
    cd "$TMP/src" || exit 1
    if (( ! $# )); then set -- *; fi
    case $k in
        tar*) ktool.gnu tar && "$RESULT" -cf "$TMP/x.tar" -- "$@"
            case $k in tar) cat "$TMP/x.tar" ;; tar.gz) gzip -c "$TMP/x.tar" ;; esac > "$f" ;;
        *) "${__TAR_7Z[path]}" a "$(wpath "$f")" -- "$@" >/dev/null 2>&1 </dev/null ;;
    esac
)
one_() {
    mka tar
    if (( ! ${#KINDS[@]} )); then mka zip; fi
    K=${KINDS[0]-tar} X=$A/x.${KINDS[0]-tar}
    (( ${#KINDS[@]} ))
}
mka() {
    local k
    mkdir -p "$TMP/src"
    ( cd "$TMP/src" && src_ )
    KINDS=()
    for k; do
        if ! tarchive.can "$k" add; then skip "$k" "$RESULT"; continue; fi
        pack_ "$k" "$A/x.$k"
        if [[ -s $A/x.$k ]]; then KINDS+=("$k"); else kt_test_start "$k"; kt_test_fail "the test cannot make a $k"; fi
    done
}
# (p7zip, in MSYS2 and Cygwin, is a program of the runtime: `a C:/x.zip` works, `x C:/x.zip` finds no such file)
wpath() { if (( WIN )) && [[ ${__TAR_7Z[how]} == native ]]; then cygpath -m -- "$1"; else printf '%s' "$1"; fi; }
at_() {
    opn "$1"
    rd "$P"
    if [[ -n ${2-} ]]; then P=$P$2; rd "$P"; fi
}
did_() { if (( RUNS )); then R+=" +$RUNS"; fi; }
rm_() { GN=("$@") RUNS=0; c Remove "$P" GN; did_; }
md_() { RUNS=0; c MakeDir "$P" "$1"; did_; }
S=$TMP/s SEEN='' REPL=()
put_() { GN=("$@") RUNS=0; c Put "$P" "$S" GN "${REPL[@]}"; SEEN=$REPLY; did_; }
ren_() { RUNS=0; c Rename "$P" "$1" "$2"; did_; }
pk_() { GN=("${@:2}") RUNS=0; c Pack "$A/$1" "$S" GN "${REPL[@]}"; SEEN=$REPLY; did_; }
hold_() { HF=${1:+$A/$1} HS='' HL=$(ls -A "$A"); if [[ -n $HF ]]; then HS=$(cksum < "$HF"); fi; }
stays() {
    local r=$R w=''
    if [[ $r != $2 ]]; then w+=" said [$r] want [$2]"; fi
    if [[ -n $HF && $(cksum < "$HF") != "$HS" ]]; then w+=' the file is another'; fi
    if [[ $(ls -A "$A") != "$HL" ]]; then w+=" there is [$(ls -A "$A")]"; fi
    left; w+=$R
    kt_test_start "$1"
    if [[ -z $w ]]; then kt_test_pass ok; else kt_test_fail "$1:$w"; fi
}
ents() { RUNS=0; rd "$P"; did_; }
un_() {
    D=$TMP/un/$(( ++UNO ))
    mkdir -p "$D"
    case $1 in
        tar) ktool.gnu tar; "$RESULT" -xf - -C "$D" < "$2" ;;
        tar.gz) ktool.gnu tar; gzip -dc "$2" | "$RESULT" -xf - -C "$D" ;;
        *) ( cd "$D" && "${__TAR_7Z[path]}" x "$(wpath "$2")" ) >/dev/null 2>&1 </dev/null ;;
    esac
    tree_
}
UNO=0 KF='' KS='' KL=''
keep_() { KF=$1 KS=$(cksum < "$1") KL=$(ls -A "${1%/*}"); ents; KR=$R; }
kept() {
    local r=$R w='' REPLY
    if [[ $r != $2 ]]; then w+=" said [$r] want [$2]"; fi
    if [[ $(cksum < "$KF") != "$KS" ]]; then w+=' the archive is another'; fi
    if [[ $(ls -A "${KF%/*}") != "$KL" ]]; then w+=" beside it [$(ls -A "${KF%/*}")]"; fi
    jt_
    if [[ -n $REPLY ]] || tjob.isOpen; then w+=' a job is left'; fi
    ents
    if [[ $R != "$KR" ]]; then w+=" it reads [$R] want [$KR]"; fi
    kt_test_start "$1"
    if [[ -z $w ]]; then kt_test_pass ok; else kt_test_fail "$1:$w"; fi
}
