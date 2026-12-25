#!/usr/bin/env bash
# 031_RowCache.sh - updateScreen's compiled rows (__FV_VS_RUN, _runc): a
# narrow row's colour runs are compiled once per first column, SGR before
# them and symbols. Headless, the frames' bytes against a frame made cell by
# cell here, and through the VT model:
#   * random rows (undefined symbols, two symbols of one look, quotes, `$`,
#     backslashes and Cyrillic in the text): the exact bytes; the second time
#     from the cache (_runc not called) the same bytes;
#   * the cache holds SGR strings: a palette entry, the default symbol, the
#     colour depth and initScreen (first and later ones) change them, and the
#     next frame shows the new colours;
#   * parts of rows, fresh and cached: the terminal shows the buffer;
#   * at most 256 rows kept, more than that drawn right.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvv_testlib.sh"
fvv_init "$(basename "$0" .sh)" "$@"
source "$FVV_TESTS_DIR/fvv_vt.sh"

kt_test_section "031: the compiled rows of updateScreen"
unset FV_COLORS COLORTERM FV_ASCII

check() {   # TITLE WANT GOT
    kt_test_start "$1"
    if [[ $3 == "$2" ]]; then kt_test_pass "ok"; else kt_test_fail "got [$(printf %q "$3")] want [$(printf %q "$2")]"; fi
}
eval "o_$(declare -f fv.video._runc)"
NC=0
fv.video._runc() { NC=$(( NC + 1 )); o_fv.video._runc "$@"; }
# want -> REPLY = a forced frame of the buffer (narrow rows, no cursor), cell by cell
want() {
    local x y c a s g l=''
    REPLY=''
    for (( y = 0; y < __FV_VS_H; y++ )); do
        c=${__FV_VS_CH[y]} a=${__FV_VS_AT[y]}
        REPLY+=$'\e['"$(( y + 1 ));1H"
        for (( x = 0; x < ${#a}; x++ )); do
            s=${a:x:1} g=${__FV_VS_SGR[$s]:-${__FV_VS_SGR[0]}}
            if [[ $g != "$l" ]]; then REPLY+=$g l=$g; fi
            REPLY+=${c:x:1}
        done
    done
    REPLY+=$'\e[?25l'
}
# full -> OUT = the bytes of a forced frame, REPLY = `same` when they are want's
full() {
    vt_capture fv.video.updateScreen force; OUT=$VT_OUT
    want
    if [[ $OUT == "$REPLY" ]]; then REPLY=same; else REPLY="got $(printf %q "${OUT:0:300}") want $(printf %q "${REPLY:0:300}")"; fi
}
FV_SCREEN_W=30 FV_SCREEN_H=6; fv.video.initScreen
fv.video.definePalette y 7 0      # (the look of 0, the default symbol)
fv.video.definePalette z 1 2 1
SY=(0 1 1 1 2 z y Q q)            # (q, Q: Q is defined, q is not)
rows() {   # new random rows
    local x y t a
    for (( y = 0; y < __FV_VS_H; y++ )); do
        t="'\"\$x \${y} \`z\` \\ Отчёт │ $RANDOM                              "; t=${t:0:30} a=''
        while (( ${#a} < 30 )); do printf -v x '%*s' $(( 1 + RANDOM % 7 )) ''; a+=${x// /${SY[RANDOM % ${#SY[@]}]}}; done
        fv.video.writeBuf 0 "$y" "$t" "${a:0:30}" || NBAD=$(( NBAD + 1 ))
    done
}
NBAD=0
RANDOM=31
r='' w=''
for (( i = 0; i < 12; i++ )); do rows; full; r+="$REPLY " w+='same '; done
check "12 frames of random rows: the bytes of a frame made cell by cell" "$w (72 0)" "$r ($NC $NBAD)"
n=$NC a=$OUT
full; r="$REPLY $(( NC - n ))"; if [[ $OUT == "$a" ]]; then r+=' equal'; fi
check "the same frame again: the same bytes, nothing compiled" "same 0 equal" "$r"
for (( y = 0; y < 6; y++ )); do fv.video.getRow "$y"; a=$REPLY; printf -v t '%-30s' "other text $y"; fv.video.writeBuf 0 "$y" "$t" "$a"; done
full
check "other text in the same colours: its own cells, nothing compiled" "same 0" "$REPLY $(( NC - n ))"

# --- the colours change -------------------------------------------------------------
fv.video.writeBuf 0 5 'every look in one row, in five' '111110000022222yyyyyQQQQQzzzzz'
full
E=$'\e'
fv.video.definePalette z 11 12
full; r=$REPLY; [[ $OUT == *"${E}[0;38;5;11;48;5;12m"* && $OUT != *"${E}[0;1;38;5;1;48;5;2m"* ]] && r+=' new'
check "a palette entry changed: the next frame has its new colours, not the old" "same new" "$r"
fv.video.definePalette 0 200 100
full; r=$REPLY; [[ $OUT == *"${E}[0;38;5;200;48;5;100m"* ]] && r+=' new'
check "the default symbol changed: undefined symbols show the new one" "same new" "$r"
fv.video.setColorDepth 16
full; r=$REPLY; [[ $OUT != *'38;5;'* && $OUT == *"${E}[0;93;104m"* ]] && r+=' 16'
check "setColorDepth 16: 16-colour SGRs only" "same 16" "$r"
fv.video.setColorDepth 256
full; r=$REPLY; [[ $OUT == *"${E}[0;38;5;11;48;5;12m"* ]] && r+=' 256'
check "back to 256" "same 256" "$r"
# initScreen: the default palette built (the first time at a depth) or taken from its cache
r=''
A=$(printf '%030d' 0); A=${A//0/3}
for d in 16 16 256 256; do
    fv.video.definePalette 3 1 2 1
    fv.video.writeBuf 0 2 'abcdefghijabcdefghijabcdefghij' "$A"
    full; r+="$REPLY "
    if [[ $d == 256 ]]; then unset FV_COLORS; else FV_COLORS=$d; fi
    fv.video.initScreen
    fv.video.writeBuf 0 2 'abcdefghijabcdefghijabcdefghij' "$A"
    full; r+="$REPLY "; [[ $OUT != *"${E}[0;1;"* ]] && r+='default '
done
unset FV_COLORS
check "initScreen after a changed entry, twice at 16 and at 256 colours: the default colours again" \
    "same same default same same default same same default same same default " "$r"

# --- parts of rows, the terminal ------------------------------------------------------
FV_SCREEN_W=30 FV_SCREEN_H=6; fv.video.initScreen
vt_init 30 6
bad=''
frame() { vt_capture fv.video.updateScreen && vt_feed "$VT_OUT" && vt_cmp; }
rows; frame || bad+=" first: $VT_ERR"
for (( i = 0; i < 40; i++ )); do
    for (( k = 0; k < 3; k++ )); do
        x=$(( RANDOM % 25 )) y=$(( RANDOM % 6 )) l=$(( 1 + RANDOM % 5 ))
        t='ж─ab c' a=''
        while (( ${#a} < l )); do a+=${SY[RANDOM % 4]}; done
        fv.video.writeBuf "$x" "$y" "${t:0:l}" "$a"
    done
    if (( i % 9 == 8 )); then fv.video.definePalette 1 "$i" $(( i + 100 )); fi
    if (( i % 2 )); then fv.video.setCursorType 1; fv.video.setCursorPos "$(( i % 30 ))" 3; else fv.video.setCursorType 0; fi
    frame || { bad+=" frame $i: $VT_ERR"; break; }
done
check "40 frames of parts of rows, the palette changed now and then, a cursor on and off: the terminal shows the buffer" "" "$bad"

r=''
fv.video.setCursorType 0
n=$NC
for (( i = 0; i < 60; i++ )); do rows; vt_capture fv.video.updateScreen force; (( ${#__FV_VS_RUN[@]} <= 256 )) || r+="${#__FV_VS_RUN[@]} "; done
full; r+=$REPLY; if (( NC - n > 300 )); then r+=' new rows'; fi
check "360 rows of other colours: at most 256 kept, the last frame right" "same new rows" "$r"
