#!/usr/bin/env bash
# fvb_testlib.sh — what the fv.bookmarks test files share. Not a test file (the
# ktests runner picks up NNN_*.sh only).
#
#   fvb_init NAME "$@"    ktest init + the unit (FVB_UNIT_FILE: another copy of
#                         it, for mutants) + a scratch folder ($TMP); the
#                         instance m on "$TMP/list" is made by `fresh`
#   fresh [FILE]          m anew on FILE (default $TMP/list, removed first)
#   call MEMBER ARG...    m.MEMBER; REPLY = "rc reason dirty"
#   rows [INSTANCE]       REPLY = its records: `kind(title,letter,value)`
#                         one after the other, ` ` between them
#   is WHAT WANT          one test: REPLY is WANT
#   same WHAT FILE FILE   one test: the same bytes (cmp)
#   left DIR              REPLY = the names in DIR (dot names too), joined
#   other FILE CODE       a second session: a child bash with the unit and an
#                         instance o on FILE that runs CODE
#   link TARGET NAME      a symlink; rc 1: none can be made here

FVB_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$FVB_TESTS_DIR/../../../ktests/ktest.sh"
UNIT=${FVB_UNIT_FILE:-$(cd "$FVB_TESTS_DIR/.." && pwd)/fv.bookmarks.sh}
KBOOL="$(cd "$FVB_TESTS_DIR/../../.." && pwd)/kbool.sh"
HEAD='# kbool bookmarks 1'

fvb_init() {
    local name=$1
    shift
    source "$KBOOL"
    source "$UNIT"
    kt_test_init "$name" "$FVB_TESTS_DIR" "$@"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
}
fresh() {
    if declare -F m.delete >/dev/null; then m.delete; fi
    if (( $# )); then TBookmarks.new m "$1"; else rm -f -- "$TMP/list"; TBookmarks.new m "$TMP/list"; fi
}
call() {
    local r
    "m.$1" "${@:2}"; r=$?
    REPLY="$r ${m_data[reason]} ${m_data[dirty]}"
}
rows() {
    local i r='' IFS=' '
    local -a a=()
    "${1:-m}.List" a
    for (( i = 0; i < ${#a[@]}; i += 4 )); do
        r+="${a[i]}"
        if [[ -n ${a[i + 1]}${a[i + 2]}${a[i + 3]} ]]; then r+="(${a[i + 1]},${a[i + 2]},${a[i + 3]})"; fi
        r+=' '
    done
    REPLY=${r% }
}
is() {
    local got=$REPLY
    kt_test_start "$1"
    if [ "$got" = "$2" ]; then kt_test_pass ok; else kt_test_fail "[$got] want [$2]"; fi
}
same() {
    kt_test_start "$1"
    if cmp -- "$2" "$3" >/dev/null 2>&1; then kt_test_pass ok; else kt_test_fail "$(od -c "$2" 2>&1 | head -20) want $(od -c "$3" 2>&1 | head -20)"; fi
}
skip() { kt_test_start "SKIP: ENV ($1): $2"; kt_test_pass skip; }
left() {
    local f
    REPLY=''
    while IFS= read -r f; do REPLY+="${REPLY:+ }$f"; done < <(ls -A -- "$1")
}
other() {
    FVB_F=$1 "$BASH" -c "source '$UNIT' || exit 9
TBookmarks.new o \"\$FVB_F\"
$2" </dev/null
}
link() {
    if [[ $OSTYPE == msys* || ( $OSTYPE == cygwin* && -d /mingw64 ) ]]; then MSYS=winsymlinks:nativestrict ln -s -- "$1" "$2" 2>/dev/null
    else ln -s -- "$1" "$2" 2>/dev/null; fi
    [[ -L $2 ]]
}
