#!/usr/bin/env bash
# 016_LazyImage.sh - bin/fvserve through a lazy image (kkore README "Lazy
# classes", KBOOL_IMAGE_LAZY=on, format v2; kklass docs/dev LAZY_PLAN stage
# L2): the same headless session from a v2 image and from a v1 image
# (KBOOL_IMAGE_LAZY=off) gives the same status, event lines, stderr and
# frames, byte for byte: hello alone, a `dlg` of every widget kind fv.serve
# takes (fv.dlg's: the gauge is refused), and the builder's dialog, window
# and menu bar; a plain load (KBOOL_IMAGE=off) is the reference for two.
# The harness is fv.dlg's (fv.dlg/tests/lazyimg_lib.sh: each image written
# once, this file's own folder; every start must hit).
#   * the eager hints (fv.serve's `kk.lazy --eager TServeApp TDesktop
#     TBackground`, fv.dlg's TApplication TDesktop TBackground): the v2
#     start loads exactly the classes hello needs (those and TProgram,
#     TGroup, TView), the image carries no `__kk_lz_` text for them, every
#     other class stays lazy — fv.dlg's own-image hint (`kk.lazy --eager
#     --own TDlgApp TDialog TFrame TWindow`, LAZY_PLAN §7.9) does not hold
#     here, fv.dlg is a dependency of this request: those four stay lazy
#     (no session loads TDlgApp, hello none of them);
#   * a caller under set -e, set -u and a readonly LC_ALL=C: the sourced
#     face (kk.image fv.serve; fv.serve.main) through the v2 image answers as
#     through the v1 image;
#   * the negative control, last: TDialog's lazy text damaged in place, the
#     dlg msgbox from the v2 image answers 255 and stderr names the image (so
#     the rows above ran through it, not a plain load).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"
source "$FVSV_TESTS_DIR/../../fv.dlg/tests/lazyimg_lib.sh"
unset -v KBOOL_IMAGE
lzi_setup fvserve fv.serve
K=$LZI_T
T=$'\t'
printf 'line one\nline two\n' > "$K/text.txt"
H=(--fv-headless --fv-size 80x24 --fv-out @FRAMES@)
# mk NAME LINE... : the session hello, LINE..., quit in $K/NAME.cmds
SN=()
mk() { local n=$1; shift; printf '%s\n' hello "$@" quit > "$K/$n.cmds"; SN+=("$n"); }
mk hello
mk dlg-msgbox "dlg${T}m${T}--msgbox${T}Hello${T}0${T}0" "press${T}kbEnter"
mk dlg-yesno "dlg${T}m${T}--yesno${T}Sure?${T}0${T}0" "press${T}kbTab" "press${T}kbEnter"
mk dlg-infobox "dlg${T}m${T}--infobox${T}Wait${T}0${T}0"
mk dlg-inputbox "dlg${T}m${T}--inputbox${T}Name${T}0${T}0${T}ab" "type${T}xy" "press${T}kbEnter"
mk dlg-passwordbox "dlg${T}m${T}--passwordbox${T}Pw${T}0${T}0" "type${T}xy" "press${T}kbEnter"
mk dlg-menu "dlg${T}m${T}--menu${T}M${T}0${T}0${T}0${T}a${T}A${T}b${T}B" "press${T}kbDown" "press${T}kbEnter"
mk dlg-checklist "dlg${T}m${T}--checklist${T}C${T}0${T}0${T}0${T}a${T}A${T}off${T}b${T}B${T}on" "press${T}kbSpace" "press${T}kbEnter"
mk dlg-radiolist "dlg${T}m${T}--radiolist${T}R${T}0${T}0${T}0${T}a${T}A${T}on${T}b${T}B${T}off" "press${T}kbDown" "press${T}kbEnter"
mk dlg-textbox "dlg${T}m${T}--textbox${T}$K/text.txt${T}0${T}0" "press${T}kbEnter"
mk dialog "dialog${T}d1${T}${T}${T}30${T}8${T}One"
mk window "window${T}w${T}5${T}3${T}30${T}10${T}W"
mk menubar "menubar${T}sub${T}~F~ile${T}item${T}~O~pen${T}F3${T}kbF3${T}cmOpen${T}0${T}end"

kt_test_section "016: the two images (written once)"
lzi_write off
lzi_write on

kt_test_section "016: hello, every dlg kind, the builder: the v2 start as the v1 start"
for n in "${SN[@]}"; do
    lzi_run off "$n" "$K/$n.cmds" "${H[@]}"
    lzi_run on "$n" "$K/$n.cmds" "${H[@]}"
    lzi_same "$n (a headless session)" "$n" on off
done
lzi_run plain hello "$K/hello.cmds" "${H[@]}"
lzi_same "hello, the plain load as the reference" hello on plain
lzi_run plain dlg-msgbox "$K/dlg-msgbox.cmds" "${H[@]}"
lzi_same "dlg msgbox, the plain load as the reference" dlg-msgbox on plain

kt_test_section "016: the eager hints, the sourced face under caller options"
lzi_src on none hint "$K/hello.cmds" "${H[@]}"
lzi_info hint on
WANT_EAGER="TApplication TBackground TDesktop TGroup TProgram TServeApp TView"
NLZ=0 BADLZ="" DLGAPP=0 OWNLZ="" OWNN=0
while IFS= read -r l; do
    case $l in
        'declare -g __kk_lz_'*=*)
            c=${l#declare -g __kk_lz_} c=${c%%=*}
            NLZ=$(( NLZ + 1 ))
            [[ $c != TDlgApp ]] || DLGAPP=1
            [[ " TDlgApp TDialog TFrame TWindow " != *" $c "* ]] || { OWNLZ+=" $c"; OWNN=$(( OWNN + 1 )); }
            [[ " $WANT_EAGER " != *" $c "* ]] || BADLZ+=" $c" ;;
    esac
done < <(LC_ALL=C grep -a '^declare -g __kk_lz_' "$LZI_IMG_on")
kt_test_start "the eager hints: the v2 start loads exactly $WANT_EAGER; the image has no __kk_lz_ text for them; the $NLZ others (fv.dlg's own-image TDlgApp TDialog TFrame TWindow among them) are lazy (pending $LZI_PEND); hello loads none"
if [[ $LZI_HIT == 1 && $LZI_EAGER == "$WANT_EAGER" && -z $BADLZ && $LZI_PEND == "$NLZ" && $DLGAPP == 1 && $OWNN == 4 && -z $LZI_LOADED ]] && (( NLZ >= 20 )); then kt_test_pass ok
else kt_test_fail "hit=[$LZI_HIT] eager=[$LZI_EAGER] pending=[$LZI_PEND] lz texts=$NLZ bad=[$BADLZ] TDlgApp lazy=$DLGAPP own lazy=[$OWNLZ] loaded=[$LZI_LOADED] err=[$(head -c 300 "$K/hint.on.err")]"; fi

for o in e u ro; do
    case $o in e) t="set -e" ;; u) t="set -u" ;; ro) t="readonly LC_ALL=C" ;; esac
    lzi_src off "$o" "src-$o" "$K/dlg-inputbox.cmds" "${H[@]}"
    lzi_src on "$o" "src-$o" "$K/dlg-inputbox.cmds" "${H[@]}"
    lzi_info "src-$o" on
    on_i="$LZI_HIT/$LZI_PEND/$LZI_LOADED"
    lzi_info "src-$o" off
    kt_test_start "a caller under $t: the v2 start hits with lazy classes pending, loads the inputbox's at its first use ($on_i)"
    if [[ $on_i == 1/*/*TInputLine* && $on_i != 1/0/* && $LZI_HIT == 1 && $LZI_PEND == 0 ]]; then kt_test_pass ok
    else kt_test_fail "on: [$on_i] off: hit=[$LZI_HIT] pending=[$LZI_PEND] err=[$(head -c 300 "$K/src-$o.on.err")]"; fi
    lzi_same "dlg inputbox from a caller under $t" "src-$o" on off
done

lzi_hits "every start above was a hit: both images unchanged (nonce), no writer, no hold"

kt_test_section "016: the negative control (last: the v2 image damaged in place)"
# the bin rows' compare alone cannot tell a v2 start from a plain load: a
# TDialog text that no longer parses must break the dlg msgbox (the session
# goes on: `answer m 255`), naming the image
if lzi_damage TDialog; then
    lzi_run on dlg-msgbox-dmg "$K/dlg-msgbox.cmds" "${H[@]}"
    lzi_broken "a damaged TDialog text in the v2 image: the dlg msgbox answers 255, stderr names the image and TDialog" dlg-msgbox-dmg "answer${T}m${T}255"
else
    kt_test_start "the negative control: TDialog's lazy text found in the v2 image"
    kt_test_fail "no __kk_lz_TDialog text in [$LZI_IMG_on]"
fi

kt_test_log "016_LazyImage.sh completed"
