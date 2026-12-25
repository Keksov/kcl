#!/usr/bin/env bash
# 030_CellsOf.sh - fv.video._cellsof TEXTS CELLS (a friend entry: kfm cuts a
# page's names by it), headless:
#   * texts of the two fast paths only (Cyrillic, Greek, Latin-1, box drawing,
#     CJK, kana, Hangul, mixes, glob and `&` characters): rc 0, each element's
#     cells are the walk's (_textw); by the substitution, by the bash 5.1 loop
#     (__FV_VS_AMP=0) and with patsub_replacement off;
#   * one odd element among plain ones refuses the call (rc 1): controls (a
#     \x1f at an element's end too: it is the separator inside), C1, invalid
#     sequences (also bytes that join into a valid one once a character
#     between them is taken out), combining, zero-width and format characters,
#     emoji, a character of ambiguous width class; ASCII mode refuses all;
#   * fv.video._lead (such a row's symbols, one a cell): every continuation cell
#     gets its lead's, one symbol or many, wherever they change;
#   * caller state: IFS, noglob, nocasematch, a C locale, a readonly LC_ALL
#     (its bytes cannot be looked at: rc 1); no fork (PATH='').

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvv_testlib.sh"
fvv_init "$(basename "$0" .sh)" "$@"

kt_test_section "030: the cells of many texts in one pass (_cellsof)"
unset FV_COLORS FV_ASCII
FV_SCREEN_W=40 FV_SCREEN_H=4 fv.video.initScreen

check() {   # TITLE WANT GOT
    kt_test_start "$1"
    if [[ $3 == "$2" ]]; then kt_test_pass "ok"; else kt_test_fail "got [$3] want [$2]"; fi
}
# walk1 TEXT -> REPLY = the walk's cells and markers, no fast path
walk1() {
    local __fvv_t=$1 __fvv_w=0 __fvv_xl='' __fvv_f __fvv_a4=0
    fv.video._san
    if (( ! __fvv_f )); then fv.video._textw; fi
    REPLY="$__fvv_t|$__fvv_xl"
}
walk() { fv.video._g walk1 "$1"; }

GOOD=('Отчёт 2026.txt' '报告文件.txt' 'ж' '字' 'Ж你Ж好 end' '│a│字│' 'café' 'αβγ カタカナ' '한글 파일' 'ＡＢＣ' '「x」。' '&字&' '\字\' '*ж?[x]' '$(ж) `字`' '  字  ' '…–→█▶')
# got -> REPLY = '' when _cellsof GOOD equals the walk, else what differs
got() {
    local i r
    CELLS=(junk junk) REPLY=''
    fv.video._cellsof GOOD CELLS; r=$?
    if [[ $r != 0 || ${#CELLS[@]} != "${#GOOD[@]}" ]]; then REPLY="rc $r, ${#CELLS[@]} elements"; return; fi
    r=''
    for i in "${!GOOD[@]}"; do
        walk "${GOOD[i]}"
        if [[ "${CELLS[i]}|" != "$REPLY" ]]; then r+=" $(printf %q "${GOOD[i]}"): $(printf %q "${CELLS[i]}") want $(printf %q "$REPLY")"; fi
    done
    REPLY=$r
}
got; check "${#GOOD[@]} plain texts: rc 0, the walk's cells" "" "$REPLY"
AMP0=$__FV_VS_AMP
__FV_VS_AMP=0
got; check "the same by the bash 5.1 loop (__FV_VS_AMP=0)" "" "$REPLY"
__FV_VS_AMP=$AMP0
if shopt -q patsub_replacement 2>/dev/null; then
    shopt -u patsub_replacement
    got; check "the same with patsub_replacement off" "" "$REPLY"
    shopt -s patsub_replacement
fi
ONE=('Папка')
fv.video._cellsof ONE CELLS; check "one narrow text" "0 1 Папка" "$? ${#CELLS[@]} ${CELLS[0]}"

bad=''
for a in "$AMP0" 0; do
    __FV_VS_AMP=$a
    for x in $'tab\tж' $'ж\x1f' $'\x1fж' $'ж\x1fж' $'\x01字' $'字\x7f' $'ж\xc2\x85' $'字\xe4\xb8' $'ж\xff' $'\x80ж' $'\xe4\xd0\xb6\xb8\x80' $'\xe3\xe4\xb8\x80\x81\x81' $'\xe4\xe2\x94\x80\xb8\x80' \
        $'e\xcc\x81' $'\xcc\x81字' $'か\xe3\x82\x99' $'ж\xe2\x80\x8b' $'\xe2\x80\xae字' $'\xe2\x81\xa6ж' $'\xef\xbb\xbfж' $'ж\xc2\xad' $'\xd2\x89ж' '😀' '字😀' $'❤\xef\xb8\x8f' $'字\xef\xb8\x8f' 'אב' $'\xef\x80\x81ж' '◼' '⌚' '🇩🇪'; do
        T=('ж' '字' "$x"); fv.video._cellsof T CELLS && bad+=" last:$(printf %q "$x")"
        T=("$x" 'ж' '字'); fv.video._cellsof T CELLS && bad+=" first:$(printf %q "$x")"
        T=("$x"); fv.video._cellsof T CELLS && bad+=" alone:$(printf %q "$x")"
    done
done
__FV_VS_AMP=$AMP0
check "an odd text, alone, first or last among plain ones: rc 1 (31 of them, both ways to the cells)" "" "$bad"

FV_ASCII=1 fv.video.initScreen
fv.video._cellsof GOOD CELLS; r=$?
unset FV_ASCII; fv.video.initScreen
check "ASCII mode (one cell a character there): rc 1" 1 "$r"

# --- the symbols of a row with wide cells --------------------------------------------
lead() {   # TEXT SYMBOLS -> REPLY = '' when _lead's answer is the rule applied cell by cell
    local __fvv_t=$1 __fvv_b=$2 want='' i
    for (( i = 0; i < ${#1}; i++ )); do
        if [[ ${1:i:1} == $'\x01' ]]; then want+=${want:i-1:1}; else want+=${2:i:1}; fi
    done
    fv.video._lead
    REPLY=''; if [[ $__fvv_b != "$want" ]]; then REPLY=" $2 -> $__fvv_b want $want"; fi
}
bad=''
for T in $'字\x01ж字\x01ab' $'字\x01字\x01字\x01' $'ab字\x01' $'ж字\x01│字\x01'; do
    n=${#T}
    printf -v x '%*s' "$n" ''; x=${x// /1}
    lead "$T" "$x"; bad+=$REPLY
    for (( i = 0; i < n; i++ )); do                    # one other symbol; all others from there on
        lead "$T" "${x:0:i}2${x:i+1}"; bad+=$REPLY
        y=${x:i}; lead "$T" "${x:0:i}${y//1/2}"; bad+=$REPLY
    done
    lead "$T" "$(printf '%.*s' "$n" 123456789)"; bad+=$REPLY
done
check "a continuation cell takes its lead's symbol: one symbol, one other at any cell, a change at any cell, all different" "" "$bad"

# --- caller state, forks -----------------------------------------------------------
st() { REPLY="$(printf %q "${IFS-unset}") $- $(shopt -p nocasematch) ${LC_ALL-unset} ${#__FV_VS_B}"; }
r=''
want=''
for s in 'IFS=$'"'"'\x1fж'"'" 'IFS=0' 'IFS=$'"'"'\x01'"'" 'unset IFS' 'set -f' 'set -u' 'shopt -s nocasematch' 'LC_ALL=C'; do
    ( eval "$s"; st; a=$REPLY; fv.video._cellsof GOOD CELLS || exit 1; st; [[ $a == "$REPLY" ]] || { echo "$a -> $REPLY"; exit 2; }
      LC_ALL=${__FV_VS_LOC:-C}; unset IFS; set +u; shopt -u nocasematch; got; [[ -z $REPLY ]] || exit 3; exit 0 )
    r+="$? " want+='0 '
done
check "a caller's IFS (three kinds, unset), noglob, nounset, nocasematch, the C locale: the same cells, the state as it was" "$want" "$r"
if [[ -n $__FV_VS_LOC ]]; then
    r=$( readonly LC_ALL="$__FV_VS_LOC"; T=('ж'); fv.video._cellsof T CELLS; echo "rc $?" )
    check "a readonly LC_ALL (UTF-8: no bytes to look at): rc 1, no message" "rc 1" "$r"
fi
r=$( PATH=''; fv.video._cellsof GOOD CELLS; echo "rc $? ${CELLS[2]}" )
check "no fork (PATH='')" "rc 0 ж" "$r"
