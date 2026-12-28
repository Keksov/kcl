#!/usr/bin/env bash
# Encode - tlinefile.encode and decode: there and back for TAB, LF, CR, `%`, a
# `%xx` that is the text's own, `#` first and later, the empty text, bytes that
# are not UTF-8, `$(...)`, blanks at the ends; an encoded text is one line
# without a TAB; also under nocasematch and in a UTF-8 locale.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Encode" "$(dirname "$0")" "$@"

UNIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tlinefile.sh"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

# The cases, in a file of their own: the children below run the same ones.
# (a CR written inside a compound is lost by bash 5.3 of Git-bash: one element
# at a time)
cat > "$TMP/cases.sh" <<'CASES'
P=() E=()
add() { P[${#P[@]}]=$1; E[${#E[@]}]=$2; }
add '' ''
add 'plain text' 'plain text'
add $'a\tb' 'a%09b'
add $'a\nb' 'a%0Ab'
add $'a\rb' 'a%0Db'
add $'\t\n\r' '%09%0A%0D'
add $'x\r' 'x%0D'
add $'x\n' 'x%0A'
add $'\n\n' '%0A%0A'
add '%' '%25'
add '%%' '%25%25'
add '100%' '100%25'
add '%09' '%2509'
add '%0A' '%250A'
add '%0a' '%250a'
add '%0D' '%250D'
add '%23' '%2523'
add '%25' '%2525'
add '%2509' '%252509'
add '#' '%23'
add '#x' '%23x'
add '##' '%23#'
add 'a#b#' 'a#b#'
add ' #a' ' #a'
add '  both ends  ' '  both ends  '
add $'\xff' $'\xff'
add $'\xfe\xc3' $'\xfe\xc3'
add $'x\xc3' $'x\xc3'
add $'\xc3\t\xff\n%' $'\xc3%09\xff%0A%25'
add $'\xd0\xb6\t\xd0\xb6' $'\xd0\xb6%09\xd0\xb6'
add $'#\xc3' $'%23\xc3'
add '$(: > evil)`: > evil`' '$(: > evil)`: > evil`'
add '${x} $x *?[a] \n & ~' '${x} $x *?[a] \n & ~'
CASES
# the check: rc 0 and no word, or the first cases that fail
cat > "$TMP/check.sh" <<'CHECK'
source "$CASES"
bad=''
for i in "${!P[@]}"; do
    tlinefile.encode "${P[i]}"; r=$? e=$RESULT
    [ "$r$e" = "0${E[i]}" ] || bad+=" enc$i:$r:$(printf %q "$e")"
    [[ $e != *$'\t'* && $e != *$'\n'* && $e != *$'\r'* && $e != '#'* ]] || bad+=" line$i"
    tlinefile.decode "$e"; r=$? d=$RESULT
    [ "$r$d" = "0${P[i]}" ] || bad+=" dec$i:$r:$(printf %q "$d")"
    # the plain functions say the same
    tlinefile._enc "${P[i]}"; [ "$REPLY" = "${E[i]}" ] || bad+=" _enc$i"
    tlinefile._dec "$REPLY"; [ "$REPLY" = "${P[i]}" ] || bad+=" _dec$i"
done
# any other %xx stays; %23 anywhere is a `#`; lower case is not an escape
for c in '%41 %41' '%00 %00' '%0a %0a' '%0d %0d' '%zz %zz' '% %' '%2 %2' 'a% a%' '%%09 %%09x' 'a%23b a#b' '%250a %0a'; do
    IFS=' ' read -r a w <<< "$c"
    if [[ $c == '%%09 %%09x' ]]; then w=$'%\t'; fi
    tlinefile.decode "$a"
    [ "$RESULT" = "$w" ] || bad+=" [$a]:$(printf %q "$RESULT")"
done
[[ ! -e evil ]] || bad+=" evil"
printf '%s %s' "${#P[@]}" "${bad:-ok}"
CHECK

kt_test_section "002: there and back"
kt_test_start "every case in this shell: direct calls print nothing"
# (not in `$( )`: there a member prints its value)
here=$PWD; cd "$TMP"; CASES=$TMP/cases.sh; source "$TMP/check.sh" > "$TMP/out"; cd "$here"
out=$(<"$TMP/out")
if [[ $out == '33 ok' ]]; then kt_test_pass "$out"; else kt_test_fail "$out"; fi

# child WHAT PRE [VAR=VALUE...]
child() {
    local what=$1 pre=$2
    shift 2
    kt_test_start "$what"
    out=$(cd "$TMP" && env "$@" CASES="$TMP/cases.sh" "$BASH" -c "source '$UNIT'; $pre
source '$TMP/check.sh'" 2>&1 </dev/null)
    if [[ $out == '33 ok' ]]; then kt_test_pass "$out"; else kt_test_fail "$out"; fi
}
child "under nocasematch (%0a is not %0A)" 'shopt -s nocasematch' LC_ALL=C.UTF-8
child "in the C locale" '' LC_ALL=C
child "in a UTF-8 locale" '' LC_ALL=C.UTF-8
child "under a readonly UTF-8 LC_ALL" 'readonly LC_ALL' LC_ALL=C.UTF-8
child "... with nocasematch, set -eu and an odd IFS" 'readonly LC_ALL; shopt -s nocasematch; IFS=%ADab; set -eu' LC_ALL=C.UTF-8
child "with extglob and failglob" 'shopt -s extglob failglob'

kt_test_start "a text of 300 KB, there and back"
printf -v x '%*s' 100000 ''; x=${x// /$'a%\t'}
tlinefile.encode "$x"; e=$RESULT; tlinefile.decode "$e"
if [[ ${#e} == 700000 && $e != *$'\t'* ]] && [ "$RESULT" = "$x" ]; then kt_test_pass ok; else kt_test_fail "${#e} ${#RESULT}"; fi
