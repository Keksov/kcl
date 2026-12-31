#!/usr/bin/env bash
# 006_Caller.sh - the members under every shell option, IFS and locale that a caller
# may have set: the same answers, and the caller's own state afterwards. Each case is a
# subshell of its own.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
arcs "$TMP/a" <<'ARCS'
zinit; ze $'d\302\205/B*' d=1; ze 'd2/x y/$(touch hit)/f' d=22; ze $'d%41/f\ng/i'; ze ../up; ze 'q?' d=1; zend > 'a [b]*$(touch hit).zip' 2>/dev/null || zend > 'a [b]$(touch hit).zip'
echo text > run.zip
ARCS
cd "$TMP/a" || exit 1
for f in *; do if [[ $f == a* ]]; then Z=$TMP/a/$f; fi; done
obj   # (loaded, and one object of the plugin)
c Close

# all members, on one archive; the answers into $1
round() {
    local a d
    local -a none=() some=('x y') deep=('$(touch hit)')
    {
        opn "$Z"; echo "$R"; rd "$P"; printf '%s/' "${N_name[@]}"; printf '%s/' "${N_kind[@]}" "${N_size[@]}"; echo
        for d in "${N_name[@]}"; do
            c Enter "$P" "$d"; echo "$R"; a=$PL_
            if [[ $R != 0* ]]; then continue; fi
            c Has "$a"; echo "$R"; rd "$a"; echo "$R"; c Title "$a"; echo "$R"; c Up "$a"; echo "$R"
        done
        c Enter "$P" d2; rd "$PL_"; c Enter "${P}d2" 'X Y'; echo "$R"; c Enter "${P}d2" 'x y'; echo "$R"
        a=$PL_; rd "$a"; echo "$R"; c Enter "$a" '$(touch hit)'; echo "$R"; rd "$PL_" fresh; echo "$R"
        c Title "$P"; echo "$R"; c Source; echo "$R"; c Can view "$P"; echo "$R"
        c Can count "$P"; echo "$R"; c Count "$P" none; echo "$R"; c Count "${P}d2" some; echo "$R"; c Count "$a" deep; echo "$R"
        c Up "$P"; echo "$R"; c Has "${P}D%2F"; echo "$R"; c Close; left "$O"; echo "left:$R"
        opn "$TMP/a/run.zip"; echo "$R"; opn "${Z//\/a\//\/A\/}//%"; echo "$R"
    } >| "$1" 2>| "$1.err"
}
# state: what a caller has, but for what a call may change
state() { local IFS=' '; set +o; shopt; printf '[%q]' "$OLDIFS" "${LC_ALL-unset}"; ulimit -n; }
ON=100; round "$TMP/want"
kt_test_log "$(<"$TMP/want")"
is "the answers as they are" "$(grep -c . "$TMP/want")/$(<"$TMP/want.err")" "$(( $(wc -l < "$TMP/want") ))/"
is "... with content" "$(grep -cE '^(0 B[*]?|left:x)' "$TMP/want") $(sed -n 1p "$TMP/want" | cut -c1-6)" "1 0 @/a/"
is "... after Close no variable of the object is left" "$(grep -a ^left: "$TMP/want")" 'left:'

# try WHAT CODE: round after CODE
try() {
    rm -f "$TMP/got" "$TMP/s0" "$TMP/s1"
    (
        ON=100 DIRECT=1
        eval "$2"
        OLDIFS=$IFS; state >| "$TMP/s0"
        round "$TMP/got"
        OLDIFS=$IFS; state >| "$TMP/s1"
    ) 2> "$TMP/try.err"
    kt_test_start "$1"
    if ! cmp -s "$TMP/want" "$TMP/got"; then kt_test_fail "$1: $(diff "$TMP/want" "$TMP/got" 2>&1 | head -n 6 | tr '\n' '~') $(head -c 300 "$TMP/got.err")"
    elif ! cmp -s "$TMP/s0" "$TMP/s1"; then kt_test_fail "$1: the caller's state: $(diff "$TMP/s0" "$TMP/s1" | head -n 6 | tr '\n' '~')"
    elif [[ -s $TMP/got.err || -s $TMP/try.err ]]; then kt_test_fail "$1: said $(head -c 300 "$TMP/got.err" "$TMP/try.err")"
    else kt_test_pass ok; fi
}
try "nocasematch" 'shopt -s nocasematch'
try "nullglob, failglob off, dotglob, extglob" 'shopt -s nullglob dotglob extglob globstar'
try "failglob" 'shopt -s failglob'
try "set -f, IFS a letter" 'set -f; IFS=a/'
try "set -u, IFS empty" 'set -u; IFS='
try "set -C, set -a, no extglob" 'set -Ca; shopt -u extglob'
if locale -a 2>/dev/null | grep -qi '^c.utf-\{0,1\}8$'; then
    try "C.UTF-8" 'LC_ALL=C.UTF-8'
    try "a readonly one" 'LC_ALL=C.UTF-8; readonly LC_ALL'
fi
try "C, readonly" 'LC_ALL=C; readonly LC_ALL'
try "posix mode" 'set -o posix'
is "nothing of a name was run" "$(find "$TMP" "$PWD" -name hit)" ''
kt_test_log "006_Caller.sh completed"
