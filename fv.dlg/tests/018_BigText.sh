#!/usr/bin/env bash
# 018_BigText.sh - a text in bash's here-string band: a here-string (or an
# unquoted here-doc) whose payload with its newline is 65537..65664 BYTES
# hangs bash on Git-bash, MSYS2 and Cygwin (measured 2026-12-08). fv.dlg
# reads a text, a line and a long word that way (fv.dlg._fit, _wrap,
# _wcut): a text of 16384 characters or more goes through printf instead.
# Each case runs in a child bash under timeout(1) (a regression must not
# hang the suite; without one: SKIP: ENV), on a text in the band:
#   * one line of words (65599 bytes): the wrap's rows are the smaller
#     text's pattern (the same first row, the same row after it), they
#     give the text back; the fit: MAXW and as many rows; a msgbox (Enter)
#     returns 0;
#   * 2343 short lines (65603 bytes): a row per line, the text back; the
#     fit: the widest + 1 and 2343 rows;
#   * one ASCII word of 65600 characters and one of 32800 'é' (65600
#     bytes): cut in rows of W, the rest last.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"

kt_test_section "018: a text in the here-string band (64 KiB + 1..128 bytes)"

UNIT="$(cd "$FVDL_TESTS_DIR/.." && pwd)/fv.dlg.sh"
D=$FVW_TMP/band
mkdir -p "$D"

# the child: each case's output in D/CASE.wrap (the row count, the rows),
# D/CASE.fit ("tw th"), D/CASE.box ("rc cmd"); "done CASE" in D/log
cat > "$D/child.sh" <<'EOF'
source "$1" || exit 3
d=$2
rd() { IFS= read -r -d '' X < "$d/$1.txt" || :; }
wr() {
    local -a __fvl_wl=()
    rd "$1"
    fv.video._g fv.dlg._wrap "$X" "$2"
    printf '%s\n' "${#__fvl_wl[@]}" "${__fvl_wl[@]}" > "$d/$1.wrap"
}
ft() {
    local __fvl_tw __fvl_th
    rd "$1"
    fv.video._g fv.dlg._fit "$X" "$2"
    printf '%s\n' "$__fvl_tw $__fvl_th" > "$d/$1.fit"
}
bx() {
    rd "$1"
    fv.dlg.run --fv-headless --fv-keys "$d/keys" --msgbox "$X" 0 0
    printf '%s\n' "$? ${FV_DLG_CMD-}" > "$d/$1.box"
}
printf '\r' > "$d/keys"
wr line 70; ft line 70; bx line; echo "done line" >> "$d/log"
wr lines 70; ft lines 70; echo "done lines" >> "$d/log"
wr word 37; echo "done word" >> "$d/log"
wr uword 37; echo "done uword" >> "$d/log"
EOF

# the texts
printf -v X '%*s' 13120 ''
X=${X// /word }
X=${X%?}
printf '%s' "$X" > "$D/line.txt"
printf -v T 'line %05d: some words here\n' {1..2343}
T=${T%$'\n'}
printf '%s' "$T" > "$D/lines.txt"
printf -v W '%*s' 65600 ''
W=${W// /x}
printf '%s' "$W" > "$D/word.txt"
printf -v U '%*s' 32800 ''
U=${U// /é}
printf '%s' "$U" > "$D/uword.txt"

kt_test_start "the texts are in the band (payload = bytes + the newline)"
s=''
for f in line lines word uword; do
    n=$(wc -c < "$D/$f.txt"); n=${n//[!0-9]/}
    s+="$f=$(( n + 1 )) "
    (( n + 1 >= 65537 && n + 1 <= 65664 )) || s+='(OUT) '
done
if [[ $s != *OUT* ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

rc=''
if kt_need_timeout; then
    "$KT_TIMEOUT" -k 5 150 "$BASH" "$D/child.sh" "$UNIT" "$D" > "$D/out" 2> "$D/err"; rc=$?
fi
# skipped WHAT — rc 0 when there is no timeout(1) (the test passed as SKIP)
skipped() { if [[ -z $rc ]]; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; return 0; fi; return 1; }

kt_test_start "the child completes every case under the timeout (rc 0, nothing on stderr)"
if ! skipped; then
    l=''
    [[ -f $D/log ]] && mapfile -t l < "$D/log"
    if [[ $rc == 0 && ! -s $D/err ]]; then kt_test_pass "${l[*]}"
    else kt_test_fail "rc $rc (124: the here-string hang), completed [${l[*]}], err [$(head -c 300 "$D/err")]"; fi
fi

# rows CASE — R = the rows of D/CASE.wrap, N = their count as written
rows() { R=(); N=''; [[ -f $D/$1.wrap ]] || return 0; mapfile -t R < "$D/$1.wrap"; N=${R[0]}; R=("${R[@]:1}"); }
# joined SEP — J = R joined by SEP
joined() { local r; J=''; for r in "${R[@]}"; do J+=$r$1; done; J=${J%"$1"}; }
# fr FILE — REPLY = FILE's text ('' when absent)
fr() { REPLY=''; if [[ -f $1 ]]; then REPLY=$(< "$1"); fi; }
# cutrows CASE C ROWS REST — D/CASE.wrap is ROWS - 1 rows of 37 C, then REST C
cutrows() {
    local full last r i bad=''
    printf -v full '%37s' ''
    full=${full// /$2}
    printf -v last '%*s' "$4" ''
    last=${last// /$2}
    rows "$1"
    [[ $N == "$3" && ${#R[@]} == "$3" ]] || bad+=" rows $N/${#R[@]}"
    for (( i = 0; i < ${#R[@]}; i++ )); do
        r=$full
        if (( i == ${#R[@]} - 1 )); then r=$last; fi
        if [[ ${R[i]} != "$r" ]]; then bad+=" row $i [${R[i]:0:40}]"; break; fi
    done
    if [[ -z $bad ]]; then kt_test_pass "$N rows"; else kt_test_fail "$bad"; fi
}

kt_test_start "one line of words: the smaller text's pattern, the text back, the fit MAXW and as many rows, msgbox rc 0"
if ! skipped; then
    small=${X:0:6000}
    wsmall() { local -a __fvl_wl=(); fv.video._g fv.dlg._wrap "$small" 70; S=("${__fvl_wl[@]}"); }
    wsmall
    rows line
    joined ''
    bad=''
    [[ $N == "${#R[@]}" && $N -gt 900 ]] || bad+=" count $N/${#R[@]}"
    [[ ${R[0]-} == "${S[0]}" ]] || bad+=" first [${R[0]-}]"
    for (( i = 1; i < ${#R[@]} - 1; i++ )); do
        if [[ ${R[i]} != "${S[1]}" ]]; then bad+=" row $i [${R[i]}]"; break; fi
    done
    [[ $J == "$X" ]] || bad+=" not the text (${#J} chars)"
    fr "$D/line.fit"; f=$REPLY
    fr "$D/line.box"; b=$REPLY
    [[ $f == "70 $N" ]] || bad+=" fit [$f]"
    [[ $b == '0 cmOK' ]] || bad+=" msgbox [$b]"
    if [[ -z $bad ]]; then kt_test_pass "$N rows of [${S[1]}], fit [$f], msgbox [$b]"; else kt_test_fail "$bad"; fi
fi

kt_test_start "2343 short lines: a row per line, the text back, the fit '28 2343'"
if ! skipped; then
    rows lines
    joined $'\n'
    fr "$D/lines.fit"; f=$REPLY
    same=n
    if [[ $J == "$T" ]]; then same=y; fi
    if [[ $N == 2343 && ${#R[@]} == 2343 && $same == y && $f == '28 2343' ]]; then kt_test_pass "$N rows, fit [$f]"
    else kt_test_fail "rows $N/${#R[@]} same text $same fit [$f]"; fi
fi

kt_test_start "one ASCII word of 65600 characters at 37: 1772 rows of 37, the rest (36) last"
if ! skipped; then cutrows word x 1773 36; fi

kt_test_start "one word of 32800 'é' (65600 bytes) at 37: 886 rows of 37, the rest (18) last"
if ! skipped; then cutrows uword é 887 18; fi

unset X T W U small
kt_test_log "018_BigText.sh completed"
