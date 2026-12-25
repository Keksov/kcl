#!/usr/bin/env bash
# 027_ReadonlyLocale.sh - a caller whose LC_ALL is readonly (RA-1): bash
# refuses every change of it (a `local LC_ALL` fails with "readonly
# variable", a plain assignment aborts the whole command), so fv.video
# uses the locale as it is. Each case in a child "$BASH" that makes
# LC_ALL readonly itself (readonly does not cross exec):
#   * readonly LC_ALL=C.UTF-8: the load, initScreen, writes (Cyrillic, box
#     drawing, Latin-1, a wide CJK character, invalid UTF-8, controls),
#     strWidth and the frame are those of a caller with the same LC_ALL
#     not readonly: the UTF-8 mode, the box drawing in the frame;
#   * readonly LC_ALL=C: the ASCII mode (the locale cannot be swapped to a
#     UTF-8 one), the same cells as a C caller with no UTF-8 locale at all;
#     the frame pure ASCII;
#   * the unit loaded first and LC_ALL made readonly after it (C, C.UTF-8,
#     en_US.UTF-8 whether it exists or not): the mode follows the locale
#     in force at initScreen;
#   * readonly empty LC_ALL in a UTF-8 shell (LC_CTYPE): the UTF-8 mode;
#   * a readonly LC_ALL that is unset (readonly LC_ALL, a caller's local -r
#     LC_ALL): the mode of LC_CTYPE (C.UTF-8: UTF-8, C: ASCII);
#   * never an abort, never a "readonly variable" line on stderr.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvv_testlib.sh"
fvv_init "$(basename "$0" .sh)" "$@"

kt_test_section "027: a readonly LC_ALL"

UNIT="$FVV_TESTS_DIR/../fv.video.sh"
check() {
    kt_test_start "$1"
    if [[ $3 == "$2" ]]; then kt_test_pass "ok"; else kt_test_fail "got [$3] want [$2]"; fi
}

# the body every case runs after its setup: the mode, writes, widths, the
# cells, the frame into $1 (stderr joins stdout: a stray message shows)
cat > "$FVV_TMP/body.sh" <<'EOF'
FV_SCREEN_W=24 FV_SCREEN_H=2
fv.video.initScreen; s="ascii=$FV_VIDEO_ASCII "
fv.video.writeStr 1 0 'жук─┐é漢x' 7; s+="w=$RESULT "
fv.video.strWidth 'ёж'; s+="sw=$RESULT "
fv.video.writeStr 0 1 $'a\x01b\xffc\xe2\x94d\xc2\x9be\x1b' 7; s+="w2=$RESULT "
exec {fd}>"$1"; FV_VIDEO_OUT_FD=$fd
fv.video.updateScreen; s+="up=$? "
exec {fd}>&-
printf '%s[%s|%s]' "$s" "${__FV_VS_CH[0]}" "${__FV_VS_CH[1]}"
EOF
# child SETUP OUT — the body after SETUP (the unit loaded inside SETUP)
child() {
    "$BASH" -c "unset LC_ALL LC_CTYPE LANG
$1
source '$FVV_TMP/body.sh'" _ "$2" 2>&1
}

# --- readonly UTF-8 ---------------------------------------------------------------
ref=$(child "export LC_ALL=C.UTF-8; source '$UNIT'" "$FVV_TMP/ref.out")
r=$(child "readonly LC_ALL=C.UTF-8; source '$UNIT'" "$FVV_TMP/ro.out")
check "readonly LC_ALL=C.UTF-8: the UTF-8 mode, the same cells, widths and rc as the same LC_ALL not readonly; no message" "$ref" "$r"
check "readonly LC_ALL=C.UTF-8: the reference is the UTF-8 mode (Cyrillic, box drawing, é one cell each, 漢 two; invalid bytes and controls '?')" \
    "ascii=0 w=9 sw=2 w2=10 up=0" "${r%% \[*}"
fr=$(<"$FVV_TMP/ro.out")
fref=$(<"$FVV_TMP/ref.out")
kt_test_start "readonly LC_ALL=C.UTF-8: the frame is byte for byte the reference's and draws ─┐ as box drawing"
if [[ -n $fr && $fr == "$fref" && $fr == *'жук─┐é漢'* ]]; then kt_test_pass ok
else printf -v v '%q' "$fr"; kt_test_fail "frame [${v:0:300}]"; fi

# the wide fast path's loop (bash 5.1's; forced here on any bash) cuts by bytes:
# it must not run where the locale stays UTF-8
cat > "$FVV_TMP/wide.sh" <<'EOF'
FV_SCREEN_W=14 FV_SCREEN_H=5
fv.video.initScreen; s=''; i=0
for t in 'ж漢xyz' '│漢字│a' '漢xyz' 'a報告文件1.txt'; do fv.video.writeStr 0 "$i" "$t" 7; s+="$RESULT[${__FV_VS_CH[i]}] "; i=$(( i + 1 )); done
printf '%s' "$s"
EOF
wide() { "$BASH" -c "unset LC_ALL LC_CTYPE LANG; $1; source '$UNIT'; __FV_VS_AMP=0; source '$FVV_TMP/wide.sh'" 2>&1; }
c=$'\x01'
check "readonly LC_ALL=C.UTF-8, the loop of bash 5.1: rows of wide and narrow characters have the cells of a caller with LC_ALL not readonly" \
    "6[ж漢${c}xyz        ] 7[│漢${c}字${c}│a       ] 5[漢${c}xyz         ] 14[a報${c}告${c}文${c}件${c}1.txt] / same" \
    "$(wide 'readonly LC_ALL=C.UTF-8')/ $([[ $(wide 'export LC_ALL=C.UTF-8') == "$(wide 'readonly LC_ALL=C.UTF-8')" ]] && echo same)"

# --- readonly C -------------------------------------------------------------------
# the reference: a C caller with no UTF-8 locale at all (ASCII mode)
ref=$(child "export LC_ALL=C; source '$UNIT'; __FV_VS_LOCS=(); fv.video._findloc" "$FVV_TMP/refc.out")
r=$(child "readonly LC_ALL=C; source '$UNIT'" "$FVV_TMP/roc.out")
check "readonly LC_ALL=C: the ASCII mode, the cells of a C caller without a UTF-8 locale; no message" "$ref" "$r"
check "readonly LC_ALL=C: the reference maps box drawing, one '?' per other character" \
    "ascii=1 w=8 sw=2 w2=10 up=0 [ ???-+??x               |a?b?c?d?e?              ]" "$r"
kt_test_start "readonly LC_ALL=C: the frame is pure ASCII"
fr=$(LC_ALL=C; IFS= read -r -d '' o < "$FVV_TMP/roc.out"; [[ -n $o && $o != *[![:ascii:]]* && $o == *'???-+??x'* ]] && printf ok)
if [[ $fr == ok ]]; then kt_test_pass ok; else kt_test_fail "the frame holds non-ASCII bytes or not the text"; fi

# --- made readonly after the load -------------------------------------------------
r=$(child "source '$UNIT'; readonly LC_ALL=C" "$FVV_TMP/l1.out")
check "the unit loaded first, then readonly LC_ALL=C: the ASCII mode at initScreen; no message" \
    "ascii=1 w=8 sw=2 w2=10 up=0 [ ???-+??x               |a?b?c?d?e?              ]" "$r"
r=$(child "source '$UNIT'; readonly LC_ALL=C.UTF-8" "$FVV_TMP/l2.out")
check "the unit loaded first, then readonly LC_ALL=C.UTF-8: the UTF-8 mode; no message" "ascii=0 w=9 sw=2 w2=10 up=0" "${r%% \[*}"
# en_US.UTF-8 differs from the C.UTF-8 the load found (L-1's checks look
# at such a caller); where it does not exist the name is rejected and the
# shell stays in what LC_CTYPE gives: the mode follows the probe either way
r=$("$BASH" -c "unset LC_ALL LANG; export LC_CTYPE=C.UTF-8; source '$UNIT'
readonly LC_ALL=en_US.UTF-8 2>/dev/null
p=\$'\\xd0\\xb6\\xe2\\x94\\x80'; u=\$(( \${#p} == 2 ? 0 : 1 ))
source '$FVV_TMP/body.sh' '$FVV_TMP/l3.out'
printf ' probe=%s' \"\$u\"" 2>&1)
kt_test_start "the unit loaded first, then readonly LC_ALL=en_US.UTF-8 (taken or rejected): the mode follows the locale in force; no message"
if [[ $r == "ascii=0 w=9 sw=2 w2=10 up=0 ["*" probe=0" || $r == "ascii=1 w=8 sw=2 w2=10 up=0 ["*" probe=1" ]]; then kt_test_pass "${r##* }"
else kt_test_fail "got [$r]"; fi

# --- readonly empty LC_ALL ---------------------------------------------------------
r=$(child "export LC_CTYPE=C.UTF-8; readonly LC_ALL=; source '$UNIT'" "$FVV_TMP/e.out")
check "readonly empty LC_ALL in a UTF-8 shell (LC_CTYPE=C.UTF-8): the UTF-8 mode; no message" "ascii=0 w=9 sw=2 w2=10 up=0" "${r%% \[*}"

# --- readonly unset LC_ALL (`readonly LC_ALL`, `local -r LC_ALL`): ${LC_ALL@a}
# would not see it, ${LC_ALL[@]@a} does; the locale comes from LC_CTYPE --------
r=$(child "export LC_CTYPE=C.UTF-8; readonly LC_ALL; source '$UNIT'" "$FVV_TMP/u1.out")
check "readonly unset LC_ALL, LC_CTYPE=C.UTF-8: the UTF-8 mode; no message, no abort" "ascii=0 w=9 sw=2 w2=10 up=0" "${r%% \[*}"
r=$(child "export LC_CTYPE=C; readonly LC_ALL; source '$UNIT'" "$FVV_TMP/u2.out")
check "readonly unset LC_ALL, LC_CTYPE=C: the ASCII mode; no message, no abort" \
    "ascii=1 w=8 sw=2 w2=10 up=0 [ ???-+??x               |a?b?c?d?e?              ]" "$r"
r=$(child "export LC_CTYPE=C; source '$UNIT'; f() { local -r LC_ALL; source '$FVV_TMP/body.sh' '$FVV_TMP/u3.out'; }; f; exit" "$FVV_TMP/u3.out")
check "a caller's local -r LC_ALL (unset) around the calls, LC_CTYPE=C: the ASCII mode; no message, no abort" \
    "ascii=1 w=8 sw=2 w2=10 up=0 [ ???-+??x               |a?b?c?d?e?              ]" "$r"

# --- the guard costs nothing for a caller that is not readonly ----------------------
r=$(child "export LC_ALL=C; source '$UNIT'" "$FVV_TMP/c.out")
check "a C caller (not readonly) still gets UTF-8 semantics through the swap (011's rule)" "ascii=0 w=9 sw=2 w2=10 up=0" "${r%% \[*}"

kt_test_log "027_ReadonlyLocale.sh completed"
