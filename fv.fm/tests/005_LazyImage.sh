#!/usr/bin/env bash
# 005_LazyImage.sh - bin/kfm through a lazy image (kkore README "Lazy
# classes", KBOOL_IMAGE_LAZY=on, format v2): the same headless session from a
# v2 image and from a v1 image (KBOOL_IMAGE_LAZY=off) gives the same status,
# stdout, stderr and frames, byte for byte; a plain load (KBOOL_IMAGE=off) is
# the reference for one. The harness is fv.dlg's (fv.dlg/tests/lazyimg_lib.sh:
# each image written once, in this file's own folder; every start must hit).
#   * the eager hint (`kk.lazy --eager --own TFmApp TFmWindow TFilePanel TFmBar TFmPrompt TCmdLine
#     TInputLine TApplication TDesktop TBackground TWindow TFrame TListViewer
#     TStatusLine`, PLAN §11 stage 2; TFmPrompt, TInputLine stage 11): the v2 start loads exactly those,
#     their parents (TProgram TGroup TView) and the static tdirectory, tformat and
#     tpath; the image carries no `__kk_lz_` text for the hint's classes; a
#     start + Tab + Down + Alt+X loads no lazy class, the others stay lazy;
#   * a caller under set -e, set -u and a readonly LC_ALL=C: the sourced face
#     (kk.image fv.fm; fv.fm.main) through the v2 image answers as through
#     the v1 image.
# No damaged-image control (fv.serve 016's): these sessions load no lazy
# class, so a damaged lazy text would not show; the sourced rows' "hit 1"
# and lzi_hits (both images unchanged, every start a hit) say the starts
# went through the images.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/../../fv.dlg/tests/lazyimg_lib.sh"
unset -v KBOOL_IMAGE
lzi_setup kfm fv.fm
K=$LZI_T
FIX=$K/fix OTHER=$K/other
fm_mk "$FIX" a.txt b.txt sub/ $'esc\e[31mred' 'two words'
fm_mk "$OTHER" o1 o2/
: > "$K/none.in"
H=(--fv-headless --fv-size 80x24 --fv-out @FRAMES@)
# mk NAME KEY... : the key file $K/NAME.keys
SN=()
mk() { local n=$1; shift; fm_keys "$K/$n.keys" "$@"; SN+=("$n"); }
mk quit f10
mk tab-quit tab down altx
mk ctrlc ctrlc pgdn f10
mk eof tab

kt_test_section "005: the two images (written once)"
lzi_write off
lzi_write on

kt_test_section "005: sessions: the v2 start as the v1 start"
for n in "${SN[@]}"; do
    lzi_run off "$n" "$K/none.in" "${H[@]}" --fv-keys "$K/$n.keys" "$FIX" "$OTHER"
    lzi_run on "$n" "$K/none.in" "${H[@]}" --fv-keys "$K/$n.keys" "$FIX" "$OTHER"
    lzi_same "$n (a headless session)" "$n" on off
done
lzi_run plain tab-quit "$K/none.in" "${H[@]}" --fv-keys "$K/tab-quit.keys" "$FIX" "$OTHER"
lzi_same "tab-quit, the plain load as the reference" tab-quit on plain
kt_test_start "the sessions' status: 0 for the quits, 255 for the end of the keys"
r="$(<"$K/quit.on.rc") $(<"$K/tab-quit.on.rc") $(<"$K/ctrlc.on.rc") $(<"$K/eof.on.rc")"
if [[ $r == '0 0 0 255' ]]; then kt_test_pass ok; else kt_test_fail "[$r]"; fi

kt_test_section "005: the eager hint, the sourced face under caller options"
lzi_src on none hint "$K/none.in" "${H[@]}" --fv-keys "$K/tab-quit.keys" "$FIX" "$OTHER"
lzi_info hint on
# (HINT: fv.fm's hint and the parents; tdirectory, tformat, tpath and tlinefile
# (trecentlist's), the static classes of fv.fm's kk.uses and of its units, keep a lazy
# text in the image but are loaded by the start all the same — kkore README: a v2
# start loads the classes of the instances the units made)
HINT="TApplication TBackground TCmdLine TDesktop TFilePanel TFmApp TFmBar TFmPrompt TFmWindow TFrame TGroup TInputLine TListViewer TProgram TStatusLine TView TWindow"
WANT_EAGER="$HINT tdirectory tformat tlinefile tpath"
NLZ=0 BADLZ="" LZN="" LZE=0
while IFS= read -r l; do
    case $l in
        'declare -g __kk_lz_'*=*)
            c=${l#declare -g __kk_lz_} c=${c%%=*}
            NLZ=$(( NLZ + 1 )) LZN+=" $c"
            [[ " $HINT " != *" $c "* ]] || BADLZ+=" $c"
            [[ " tdirectory tformat tlinefile tpath " != *" $c "* ]] || LZE=$(( LZE + 1 )) ;;
    esac
done < <(LC_ALL=C grep -a '^declare -g __kk_lz_' "$LZI_IMG_on")
kt_test_start "the eager hint: the v2 start loads exactly $WANT_EAGER; the image has no __kk_lz_ text for the hint's; the others ($LZN) are lazy but tdirectory tformat tlinefile tpath (pending $LZI_PEND); start + Tab + Down + Alt+X loads none"
if [[ $LZI_HIT == 1 && $LZI_EAGER == "$WANT_EAGER" && -z $BADLZ && $LZI_PEND == $(( NLZ - LZE )) && -z $LZI_LOADED && $(<"$K/hint.on.rc") == 0 ]] && (( NLZ - LZE >= 5 )); then kt_test_pass ok
else kt_test_fail "hit=[$LZI_HIT] eager=[$LZI_EAGER] pending=[$LZI_PEND] lz texts=$NLZ [$LZN] bad=[$BADLZ] loaded=[$LZI_LOADED] rc=[$(<"$K/hint.on.rc")] err=[$(head -c 300 "$K/hint.on.err")]"; fi

for o in e u ro; do
    case $o in e) t="set -e" ;; u) t="set -u" ;; ro) t="readonly LC_ALL=C" ;; esac
    lzi_src off "$o" "src-$o" "$K/none.in" "${H[@]}" --fv-keys "$K/ctrlc.keys" "$FIX" "$OTHER"
    lzi_src on "$o" "src-$o" "$K/none.in" "${H[@]}" --fv-keys "$K/ctrlc.keys" "$FIX" "$OTHER"
    lzi_info "src-$o" on
    on_i="$LZI_HIT/$LZI_PEND"
    lzi_info "src-$o" off
    kt_test_start "a caller under $t: the v2 start hits with lazy classes pending ($on_i), the v1 start with none"
    if [[ $on_i == 1/* && $on_i != 1/0 && $LZI_HIT == 1 && $LZI_PEND == 0 ]]; then kt_test_pass ok
    else kt_test_fail "on: [$on_i] off: hit=[$LZI_HIT] pending=[$LZI_PEND] err=[$(head -c 300 "$K/src-$o.on.err")]"; fi
    lzi_same "Ctrl+C, PgDn, F10 from a caller under $t" "src-$o" on off
done

lzi_hits "every start above was a hit: both images unchanged (nonce), no writer, no hold"

kt_test_log "005_LazyImage.sh completed"
