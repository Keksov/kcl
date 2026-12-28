#!/usr/bin/env bash
# trl_testlib.sh — what the trecentlist test files share. Not a test file (the
# ktests runner picks up NNN_*.sh only).
#
#   trl_init NAME "$@"    ktest init + the unit (TRL_UNIT_FILE: another copy of
#                         it, for mutants) + a scratch folder ($TMP)
#   fresh [FILE [readonly]]  the instance m anew on FILE (default $TMP/list,
#                         removed first)
#   call MEMBER ARG...    m.MEMBER; REPLY = "rc reason"
#   rows [INSTANCE]       REPLY = its records: `value(label,extra)` one after the
#                         other, ` ` between them; `value` alone when the label is
#                         the value and there is no extra
#   want FILE RECORD...   FILE = the first line and each RECORD as Add writes it
#   is WHAT WANT          one test: REPLY is WANT
#   same WHAT FILE FILE   one test: the same bytes (cmp)
#   left DIR              REPLY = the names in DIR (dot names too), joined
#   other FILE CODE       a second session: a child bash with the unit and an
#                         instance o on FILE that runs CODE
#   link TARGET NAME      a symlink; rc 1: none can be made here
#   shim NAME CODE        CODE runs in place of the command NAME after `shims`
#                         (`real "$@"` runs it; F and TMP are set); noshims

TRL_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$TRL_TESTS_DIR/../../../ktests/ktest.sh"
UNIT=${TRL_UNIT_FILE:-$(cd "$TRL_TESTS_DIR/.." && pwd)/trecentlist.sh}
KBOOL="$(cd "$TRL_TESTS_DIR/../../.." && pwd)/kbool.sh"
HEAD='# kbool recent list 1'
TAB=$'\t' LF=$'\n' CR=$'\r'

trl_init() {
    local name=$1
    shift
    source "$KBOOL"
    source "$UNIT"
    kt_test_init "$name" "$TRL_TESTS_DIR" "$@"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    # (every path a test writes or removes is under it)
    if [[ -z $TMP || $TMP == / || ! -d $TMP ]]; then echo "$name: no scratch folder" >&2; exit 1; fi
    mkdir -p -- "$TMP/bin"
    SHIMS=() NDIR=0
    SAVED=$PATH
}
fresh() {
    if declare -F m.delete >/dev/null; then m.delete; fi
    if (( $# )); then TRecentList.new m "$@"; else rm -f -- "$TMP/list"; TRecentList.new m "$TMP/list"; fi
}
call() {
    local r=0
    "m.$1" "${@:2}" || r=$?
    REPLY="$r ${m_data[reason]}"
}
rows() {
    local i r='' IFS=' '
    local -a a=()
    "${1:-m}.List" a
    for (( i = 0; i < ${#a[@]}; i += 3 )); do
        r+="${a[i]}"
        if [[ ${a[i + 1]} != "${a[i]}" || -n ${a[i + 2]} ]]; then r+="(${a[i + 1]},${a[i + 2]})"; fi
        r+=' '
    done
    REPLY=${r% }
}
want() {
    local f=$1 r
    shift
    {
        printf '%s\n' "$HEAD"
        for r; do printf '\n%s\n' "$r"; done
    } > "$f"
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
    TRL_F=$1 "$BASH" -c "source '$KBOOL'; source '$UNIT' || exit 9
TRecentList.new o \"\$TRL_F\"
$2" </dev/null
}
link() {
    if [[ $OSTYPE == msys* || ( $OSTYPE == cygwin* && -d /mingw64 ) ]]; then MSYS=winsymlinks:nativestrict ln -s -- "$1" "$2" 2>/dev/null
    else ln -s -- "$1" "$2" 2>/dev/null; fi
    [[ -L $2 ]]
}
shim() {
    printf '#!%s\nF=%q TMP=%q\nreal() { %q "$@"; }\n%s\n' "$BASH" "$F" "$TMP" "$(PATH=$SAVED type -P "$1")" "$2" > "$TMP/bin/$1"
    chmod +x "$TMP/bin/$1"
    SHIMS+=("$1")
}
shims() { PATH=$TMP/bin:$SAVED; hash -r; }
noshims() {
    local n
    PATH=$SAVED; hash -r
    for n in "${SHIMS[@]}"; do rm -f -- "${TMP:?}/bin/$n"; done
    SHIMS=()
}
# newdir: D = a folder of its own for a case, not made yet; F = D/f. Nothing of
# an earlier case is removed
newdir() { NDIR=$(( NDIR + 1 )); D=${TMP:?}/d$NDIR F=${TMP:?}/d$NDIR/f; }
