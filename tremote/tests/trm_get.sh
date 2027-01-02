#!/usr/bin/env bash
# trm_get.sh - what the files about Get share. Not a test file; sourced behind trm_testlib.sh.
#
#   get PATH [NAME...]    TO = a new empty folder; the entries into it: R = "rc RESULT|REPLY", Y the reasons, L the names they belong to;
#                         WHYS = `NAME: REASON` a line each, in the order of the names
#   tree DIR              T = all below DIR: kinds and names, check sums, sizes and times of the files, where links lead
#   sound DIR             BAD = the files in TO that are not the same as those in DIR, and all that DIR does not have
#   links WHAT            rc 1, the skip said: tar makes no links here (Windows without that right)
#   at Q I                AT = which answer piece I of question Q of a Get was (`end`: its last one), by the log of the one before; for FS_AT
#   over                  left at the other end: R = processes, and what is in its TMPDIR
#   TREMOTE_GET=FILE      that copy of tremote.get.sh instead (for mutants)
#   th, tend              a tar by hand, from tarchive/tests/tar_testlib.sh: th NAME TYPE [LINK [DATA [MODE [TIME]]]]
eval "$(sed -n '/^# zeros N$/,/^tend()/p' "$TRM_TESTS/../../tarchive/tests/tar_testlib.sh")"
if [[ -n ${TREMOTE_GET-} ]]; then eval "$(tail -n +5 "$TREMOTE_GET")"; fi
TOS=0
get() {
    local d=$1 i
    shift
    TOS=$(( TOS + 1 )) TO=$TMP/to/$TOS
    mkdir -p "$TO"
    NM=("$@"); Y=() L=()
    call r.Get "$d" NM "$TO" Y L
    WHYS=''
    if (( ${#NM[@]} )); then L=("${NM[@]}"); fi
    for i in "${!Y[@]}"; do WHYS+="${L[i]}: ${Y[i]}"$'\n'; done
    WHYS=${WHYS%$'\n'}
}
st() { if (( BSD )); then stat -f "$1" -- "${@:3}"; else stat -c "$2" -- "${@:3}"; fi; }
BSD=0; if ! stat -c %s / >/dev/null 2>&1; then BSD=1; fi
if (( BSD )); then ROW=(-f '%z %m %N'); else ROW=(-c '%s %Y %n'); fi
tree() {
    T=$(cd "$1" && { find . -type d; find . -type f -exec cksum {} +; find . -type f -exec stat "${ROW[@]}" {} +; find . -type l -exec sh -c 'for l do echo "$l -> $(readlink "$l")"; done' sh {} +; } | LC_ALL=C sort)
}
sound() {
    local f
    BAD=''
    while IFS= read -r -d '' f; do
        if [[ -L $TO/$f ]]; then [[ -L $1/$f ]] || BAD+=" $f"
        elif [[ -d $TO/$f ]]; then [[ -d $1/$f ]] || BAD+=" $f"
        else cmp -s -- "$TO/$f" "$1/$f" || BAD+=" $f"; fi
    done < <(cd "$TO" && find . ! -name . -print0)
}
links() {
    if [[ -z ${LNK-} ]]; then
        LNK=1
        if (( WIN )); then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native command ln -s nowhere "$TMP/lnk" 2>/dev/null || LNK=0; fi
    fi
    if (( LNK )); then return 0; fi
    skip "$1" "no right to make links here"
    return 1
}
at() {
    local n=0 w q i s rest
    AT=''
    while read -r w q s rest; do
        n=$(( n + 1 )) i=${q#*.*.} q=${q#*.}
        if [[ ${q%%.*} == "$1" && ( $i == "$2" || $2 == end && $s == 0 ) ]]; then AT=$n; fi
    done < "$TMP/log"
}
mkdir -p "$TMP/far"
over() { ended; R+=$(ls -A "$TMP/far"); }
