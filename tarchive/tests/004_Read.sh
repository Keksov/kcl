#!/usr/bin/env bash
# Read - listRead: the parsed listing into the arrays; a cut-off one, a tool that
# failed, coded names, names for the arrays; no command per entry.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Read "$0" "$@"
OUT=$TMP/out
F=(kind size mtime mode ld raw link flag)
# out STATUS CODED: two entries
out() { printf 'TARCHIVE 1 %s 2 %s\n%b\n%b\nEND\n' "$1" "$2" "${3:-a\\bb\\b}" 'f\bl\b\n1\b\b\n5\b-6\b\n644\b777\b\n\b2\b\n./a\bb\b\n\bx y\b\n\bu\b' > "$OUT"; }

out 0 0
unset -v ${!A_*}
call listRead "$OUT" A; is "two entries" "$R" "0 2"
rows A name "${F[@]}"; is "... and their arrays" "$R" $'a|f|1|5|644||./a||\nb|l||-6|777|2|b|x y|u'
is "no other name was made" "${!A_*}" "A_flag A_kind A_ld A_link A_mode A_mtime A_name A_raw A_size"

printf 'TARCHIVE 1 0 0 0\nEND\n' > "$OUT"
call listRead "$OUT" A; is "no entry" "$R" "0 0"
is "... the arrays are empty" "${#A_name[@]} ${#A_flag[@]} ${#A_raw[@]}" "0 0 0"

kt_test_section "004: coded names"
# (BEL and 1 to 4; a BEL of its own before a digit; %, \ and blanks are themselves)
out 0 1 '\a1\a2\a3\a4\b\a11\a12 \\\\n%%\r*\b'
call listRead "$OUT" A
is "BEL BS TAB LF, a BEL before a digit, CR" "${A_name[0]}${A_name[1]}" $'\a\b\t\n\a1\a2 \\\\n%%\r*'
out 0 0 '\001\177\001\b\303\251\377\303\b'
call listRead "$OUT" A
is "bytes as they are: 1, 127, no UTF-8" "${A_name[0]}|${A_name[1]}" $'\001\177\001|\303\251\377\303'

kt_test_section "004: no listing"
A_name=(old) A_flag=(old)
out 0 0; t=$(<"$OUT") bad='' n=0
for (( i = 0; i < ${#t}; i++ )); do
    printf '%s' "${t:0:i}" > "$OUT"
    call listRead "$OUT" A
    n=$(( n + 1 ))
    [[ $R == "1 the listing is cut off" ]] || bad+=" $i:$R"
done
is "cut off after each of its $n bytes" "$bad" ""
no() { out "$1" 0; call listRead "$OUT" A; is "status $1" "$R" "1 $2"; }
no 2 "the tool failed, status 2"
no 127 "the tool failed, status 127"
no cut "the listing is cut off"
no odd "the tool listed something that is not understood"
for h in 'TARCHIVE 2 0 2 0' 'TARCHIVE 1 0 a[$(echo>&2)] 0' 'TARCHIVE 1 0 2' 'x' 'TARCHIVE 1 0 3 0 0'; do
    out 0 0; { printf '%s\n' "$h"; sed 1d "$OUT"; } > "$OUT.2"
    call listRead "$OUT.2" A; is "the head [$h]" "$R" "1 the listing is cut off"
done
out 0 0; sed 5d "$OUT" > "$OUT.2"; call listRead "$OUT.2" A; is "a line missing" "$R" "1 the listing is cut off"
call listRead "$TMP/nope" A; is "no file" "$R" "1 the listing is not there or not readable"
call listRead "$TMP" A; is "a folder" "$R" "1 the listing is not there or not readable"
is "the arrays are as they were after all that" "${A_name[*]} ${A_flag[*]}" "old old"

kt_test_section "004: names for the arrays"
out 0 0 'a[$(echo ran >&2)]\bb\b'
for p in '' '1a' 'a b' 'a-b' 'a[0]' __tar_x __TAR_x __kk_x RESULT REPLY this 'x$(echo)'; do
    call listRead "$OUT" "$p"; is "refused: [$p]" "$R" "2 "
done
declare -ai I_name=(); declare -A S_kind=(); declare -r C_flag=x; declare -al L_raw=(); declare -ac U_name=()
for p in I S C L U; do call listRead "$OUT" "$p"; is "refused: ${p}_ has an integer, associative, readonly, lower-case or capitals one" "$R" "2 "; done
f() { local -a X_name; call listRead "$OUT" X; R+=" ${X_name[1]}"; }
f; is "arrays local to the caller" "$R ${X_name+left}" "0 2 b "
call listRead "$OUT"; is "one word" "$R" "2 "
call listRead "$OUT" A B; is "three words" "$R" "2 "
call listRead '' A; is "no file name" "$R" "2 "

kt_test_section "004: no command per entry"
# lines N: how many commands a read of N entries runs
lines() {
    awk -v n="$1" 'function b(s, i) { for (i = 0; i < n; i++) printf "%s%s\010", s, (s == "n" ? i : ""); print "" }
        BEGIN { print "TARCHIVE 1 0 " n " 1"; b("n"); for (j = 0; j < 8; j++) b("x"); print "END" }' > "$OUT"
    ( exec 2> "$TMP/trace"; set -x; tarchive.listRead "$OUT" T; tarchive.folder T '' Q ) >/dev/null
    R=$(( $(wc -l < "$TMP/trace") ))
}
lines 4; a=$R; lines 3000
kt_test_start "3000 entries take as many commands as 4, but for folder's halving"
if (( a > 50 && R < a + 400 )); then kt_test_pass "$a $R"; else kt_test_fail "$a $R"; fi
kt_test_log "004_Read.sh completed"
