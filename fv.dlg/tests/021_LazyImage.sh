#!/usr/bin/env bash
# 021_LazyImage.sh - bin/fvdlg through a lazy image (kkore README "Lazy
# classes", KBOOL_IMAGE_LAZY=on, format v2; kklass docs/dev LAZY_PLAN stage
# L2): the same headless call from a v2 image and from a v1 image
# (KBOOL_IMAGE_LAZY=off) gives the same status, stdout, stderr and frames,
# byte for byte, for every widget kind (and the title, the scrolling text,
# the no-terminal default); a plain load (KBOOL_IMAGE=off) is the reference
# for two of them. Each image is written once (lazyimg_lib.sh: a foreground
# writer, this file's own folder) and reused; every call must hit.
#   * fv.dlg's eager hints (`kk.lazy --eager TApplication TDesktop
#     TBackground`, the app base every dialog and every fv.serve session
#     loads, and `kk.lazy --eager --own TDlgApp TDialog TFrame TWindow`,
#     the classes every dialog loads, in fv.dlg's own image only — LAZY_PLAN
#     §7.9): the v2 start loads exactly those classes and their ancestors
#     (TProgram, TGroup, TView), the image carries no `__kk_lz_` text for
#     them, every other class stays lazy until a call needs it;
#   * a caller under set -e, set -u and a readonly LC_ALL=C: the sourced
#     face (kk.image fv.dlg; fv.dlg.main) through the v2 image answers as
#     through the v1 image;
#   * the negative control, last: TButton's lazy text damaged in place,
#     the msgbox from the v2 image fails and names the image (so the rows
#     above ran through it, not a plain load).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"
source "$FVDL_TESTS_DIR/lazyimg_lib.sh"
unset -v KBOOL_IMAGE
lzi_setup fvdlg fv.dlg
K=$LZI_T
printf '\r' > "$K/enter.keys"
printf '\033[B\r' > "$K/down.keys"
printf 'abc\r' > "$K/abc.keys"
printf 'xy\r' > "$K/xy.keys"
printf ' \r' > "$K/sp.keys"
printf '' > "$K/none.keys"
printf '30\n60\n' > "$K/gauge.in"
printf 'line one\nline two\n' > "$K/text.txt"
H=(--fv-headless --fv-size 80x24 --fv-out @FRAMES@)

kt_test_section "021: the two images (written once)"
lzi_write off
lzi_write on

kt_test_section "021: every widget kind, the v2 start as the v1 start"
# w NAME STDIN ARG... : the call from both images, compared
w() {
    local n=$1 in=$2
    shift 2
    lzi_run off "$n" "$in" "${H[@]}" "$@"
    lzi_run on "$n" "$in" "${H[@]}" "$@"
    lzi_same "$n (headless, keys)" "$n" on off
}
w msgbox /dev/null --fv-keys "$K/enter.keys" --msgbox Hello 0 0
w msgbox-title /dev/null --fv-keys "$K/enter.keys" --title T --backtitle B --msgbox Hello 0 0
w msgbox-scroll /dev/null --fv-keys "$K/enter.keys" --scrolltext --msgbox 'a\nb\nc\nd\ne\nf\ng\nh\ni\nj\nk' 8 20
w yesno /dev/null --fv-keys "$K/down.keys" --yesno Sure? 0 0
w infobox /dev/null --infobox Wait 0 0
w inputbox /dev/null --fv-keys "$K/abc.keys" --inputbox Name: 0 0 old
w passwordbox /dev/null --fv-keys "$K/xy.keys" --passwordbox Pw: 0 0
w menu /dev/null --fv-keys "$K/down.keys" --menu M 0 0 0 a A b B
w checklist /dev/null --fv-keys "$K/sp.keys" --checklist C 0 0 0 a A off b B on
w radiolist /dev/null --fv-keys "$K/down.keys" --radiolist R 0 0 0 a A on b B off
w gauge "$K/gauge.in" --fv-keys "$K/none.keys" --gauge G 0 0
w textbox /dev/null --fv-keys "$K/enter.keys" --textbox "$K/text.txt" 0 0
lzi_run plain msgbox /dev/null "${H[@]}" --fv-keys "$K/enter.keys" --msgbox Hello 0 0
lzi_same "msgbox, the plain load as the reference" msgbox on plain
lzi_run plain menu /dev/null "${H[@]}" --fv-keys "$K/down.keys" --menu M 0 0 0 a A b B
lzi_same "menu, the plain load as the reference" menu on plain
# no terminal, --no-tty=default: no UI, no class loaded (no frames file)
lzi_run off notty /dev/null --no-tty=default --checklist C 0 0 0 a A on b B off
lzi_run on notty /dev/null --no-tty=default --checklist C 0 0 0 a A on b B off
lzi_same "checklist, no terminal, --no-tty=default (no UI)" notty on off noframes

kt_test_section "021: the eager hint, the sourced face under caller options"
lzi_src on none hint /dev/null "${H[@]}" --fv-keys "$K/enter.keys" --msgbox Hello 0 0
lzi_info hint on
WANT_EAGER="TApplication TBackground TDesktop TDialog TDlgApp TFrame TGroup TProgram TView TWindow"
NLZ=0 BADLZ=""
p=$LZI_IMG_on
while IFS= read -r l; do
    case $l in
        'declare -g __kk_lz_'*=*)
            c=${l#declare -g __kk_lz_} c=${c%%=*}
            NLZ=$(( NLZ + 1 ))
            [[ " $WANT_EAGER " != *" $c "* ]] || BADLZ+=" $c" ;;
    esac
done < <(LC_ALL=C grep -a '^declare -g __kk_lz_' "$p")
kt_test_start "the eager hints (--own too): the v2 start loads exactly $WANT_EAGER; the image has no __kk_lz_ text for them; the $NLZ others are lazy (pending $LZI_PEND), msgbox loads its own"
if [[ $LZI_HIT == 1 && $LZI_EAGER == "$WANT_EAGER" && -z $BADLZ && $LZI_PEND == "$NLZ" ]] && (( NLZ >= 20 )) \
   && [[ $LZI_LOADED == "TButton TStaticText" ]]; then kt_test_pass ok
else kt_test_fail "hit=[$LZI_HIT] eager=[$LZI_EAGER] pending=[$LZI_PEND] lz texts=$NLZ bad=[$BADLZ] loaded=[$LZI_LOADED] err=[$(head -c 300 "$K/hint.on.err")]"; fi

for o in e u ro; do
    case $o in e) t="set -e" ;; u) t="set -u" ;; ro) t="readonly LC_ALL=C" ;; esac
    lzi_src off "$o" "src-$o" /dev/null "${H[@]}" --fv-keys "$K/abc.keys" --inputbox Name: 0 0 old
    lzi_src on "$o" "src-$o" /dev/null "${H[@]}" --fv-keys "$K/abc.keys" --inputbox Name: 0 0 old
    lzi_info "src-$o" on
    on_i="$LZI_HIT/$LZI_PEND/$LZI_LOADED"
    lzi_info "src-$o" off
    kt_test_start "a caller under $t: the v2 start hits with lazy classes pending, loads the inputbox's at its first use ($on_i)"
    if [[ $on_i == 1/*/*TInputLine* && $on_i != 1/0/* && $LZI_HIT == 1 && $LZI_PEND == 0 ]]; then kt_test_pass ok
    else kt_test_fail "on: [$on_i] off: hit=[$LZI_HIT] pending=[$LZI_PEND] err=[$(head -c 300 "$K/src-$o.on.err")]"; fi
    lzi_same "inputbox from a caller under $t" "src-$o" on off
done

lzi_hits "every start above was a hit: both images unchanged (nonce), no writer, no hold"

kt_test_section "021: the negative control (last: the v2 image damaged in place)"
# the bin rows' compare alone cannot tell a v2 start from a plain load:
# a TButton text that no longer parses must break the on msgbox (TDialog,
# the old target, is eager in this image: the --own hint), naming the image
# (the start still hits: the damage is inside a lazy text)
if lzi_damage TButton; then
    lzi_run on msgbox-dmg /dev/null "${H[@]}" --fv-keys "$K/enter.keys" --msgbox Hello 0 0
    lzi_broken "a damaged TButton text in the v2 image: the msgbox fails (rc not 0), stderr names the image and TButton" msgbox-dmg
else
    kt_test_start "the negative control: TButton's lazy text found in the v2 image"
    kt_test_fail "no __kk_lz_TButton text in [$LZI_IMG_on]"
fi

kt_test_log "021_LazyImage.sh completed"
