#!/usr/bin/env bash
# 036_PaintPage.sh - a page of the panel painted in passes (fv.fm._paintf,
# _cutn, _fills) and the moving keys' short way (fv.fm._clRoute), headless
# through fm_run with the unit loaded in this shell:
#   * the page of a listing made here (kinds, modes, sizes and dates odd and
#     plain, 60 names: ASCII around the column's width, `%`, `&`, newline, ESC,
#     Cyrillic, CJK, mixes, combining, zero-width and format characters,
#     invalid bytes, emoji) equals the page painted row by row (fv.fm._paintr
#     alone, every name by fv.fm._cut, every date by fv.fm._fill): cells,
#     colours, wide flags, markers and the caches; at five screen sizes, full
#     and brief, four top rows, the focus and marks on the page, the panel
#     active or not, a part of the page only; with the bash 5.1 loops
#     (__FV_VS_AMP=0) and in ASCII mode;
#   * what the passes are for: a page of Cyrillic or CJK names calls no
#     fv.fm._cut, one odd name costs one, a page of plain files no
#     fv.fm._fill but for `..`;
#   * Down Up PgDn PgUp End Home go from the command line's routing straight
#     to the current panel (the groups see no key), Left and Right too, and
#     in full mode, where the panel leaves them, the usual way after it; with
#     text in the line Home and Left are the line's; a quick search ends and
#     the key still moves; the other panel after Tab.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
# (screens below kfm's minimum are used here: no cover)
__FV_FM_MINW=0 __FV_FM_MINH=0
TMP=$FVW_TMP
export TZ=UTC
fm_mk "$TMP/odd"
fm_mk "$TMP/cyr"
names=()
for (( i = 1; i <= 40; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$TMP/many" "${names[@]}"

NM=(a 12345678 123456789 1234567890 123456789012 1234567890123 'a_very_long_ascii_name_longer_than_any_column_here_0123456789_0123456789_0123456789.txt'
    '100%s%d%%' 'amp & and \ and "q" $x `y`' 'name with [x] *' $'new\nline' $'esc\e[31m' $'tab\there' '-dash' ' lead' 'trail '
    'Отчёт за год и ещё немного.txt' 'ж' 'Ёлка' '&ж&' 'ж\ж' '報告' '报告文件名字很长很长很长.txt' 'a报告文件名字很长很长很长' 'Ж你Ж好Ж世Ж界' '你a好b世c界d文e件' '한글 파일 이름' 'ＡＢＣ full' 'カタカナファイル' '「x」。、'
    '│box═' 'αβγ' 'café au lait' '…dots –' '→arrow' '▶play'
    $'e\xcc\x81cole' $'\xcc\x81start' $'か\xe3\x82\x99ga' $'\xe3\x82\x99dak' 'half ｱｲ' $'zw\xe2\x80\x8bsp' $'rlo\xe2\x80\xaex' $'iso\xe2\x81\xa6x' $'bom\xef\xbb\xbfx' $'soft\xc2\xadhy' $'cyr\xd2\x89x'
    '😀 smile' $'❤\xef\xb8\x8f you' '🇺🇸 flag' $'字\xef\xb8\x8f vs' $'bad\xff\xe4\xb8' $'\xe4\xd0\xb6\xb8\x80 join' $'pua\xef\x80\x81x' 'אב heb' '◼ sq' $'c1\xc2\x85x' $'us\x1f' $'ж\x1f' $'字字字字字字字字字字字字字字字字字字字字')
eval "o_rd_$(declare -f fv.fm._read)"
fv.fm._read() {
    o_rd_fv.fm._read "$@" || return
    local -n t_nm=__FMFV_${1}_name t_kd=__FMFV_${1}_kind t_sz=__FMFV_${1}_size t_md=__FMFV_${1}_mode t_ld=__FMFV_${1}_ld t_mt=__FMFV_${1}_mtime
    local i
    case $2 in
        */odd)
            t_nm=("${NM[@]}")
            for i in "${!NM[@]}"; do
                t_kd[i]=f t_md[i]=644 t_sz[i]=$(( i * 91 )) t_mt[i]=$(( 1000000000 + i * 7654321 ))
                case $(( i % 13 )) in
                    1) t_md[i]=755 ;; 3) t_kd[i]=d ;; 5) t_kd[i]=l t_ld[i]=$(( i % 3 )) ;; 7) t_kd[i]=o t_sz[i]='' ;;
                    9) t_md[i]='' t_mt[i]='' ;; 11) t_md[i]=100644 ;;
                esac
            done
            t_sz[0]=20000000000 t_mt[0]=-1 t_sz[2]=9999999 t_sz[4]=10000000 t_mt[4]=0 t_sz[6]=007 t_mt[6]=99999999999
            t_sz[8]=junk t_mt[8]=junk t_mt[10]=253402300800 t_sz[12]=0 t_mt[12]=-7200
            t_mt[15]=-1 t_mt[17]=junk t_mt[19]=-2 t_mt[21]='' t_mt[23]=0100 t_mt[24]=1234567890123456 t_sz[26]=12345678 ;;
        */cyr) for (( i = 0; i < 60; i++ )); do t_nm[i]=$PFX$i.txt t_kd[i]=f t_sz[i]=5 t_mt[i]=1000000000 t_md[i]=644; done ;;
        *) return 0 ;;
    esac
    # (`..` after them, as fv.fm._read has it)
    RESULT=${#t_nm[@]}
    __FV_FM_UP[$1]=$RESULT
    t_nm+=(..) t_kd+=(d) t_sz+=('') t_mt+=('') t_md+=('')
}
FM_KEY=''
eval "o_ae_$(declare -f fv.fm._appEvent)"
fv.fm._appEvent() {
    if [[ -n $FM_KEY && ${FV_EV_KEY-} == kbF11 ]]; then eval "$FM_KEY"; fi
    o_ae_fv.fm._appEvent "$@"
}
fm_keys "$TMP/f11.keys" f11 f10

# snap -> SNAP = the cells the panel's painter (or its rows A..B-1) leaves on a
# screen of `#`, the caches emptied before
snap() {
    local k y
    __FMFV_0_fnm=() __FMFV_0_fsz=() __FMFV_0_fdt=()
    fv.video._tcclear
    fv.video.fillRect 0 0 "$__FV_VS_W" "$__FV_VS_H" 1 '#'
    if [[ -n ${1-} ]]; then fv.views.drawPart "$P0" fv.fm._paint "$1" "$2" "$1" "$2"; else fv.views.drawView "$P0"; fi
    SNAP="$(declare -p __FMFV_0_fnm __FMFV_0_fsz __FMFV_0_fdt)"$'\n'
    for (( y = 0; y < __FV_VS_H; y++ )); do
        SNAP+="${__FV_VS_CH[y]}|${__FV_VS_AT[y]}|${__FV_VS_WIDE[y]}"$'\n'
        # (the markers' contents, in column order)
        if [[ ${__FV_VS_CH[y]} == *$'\x02'* ]]; then for (( k = 0; k < __FV_VS_W; k++ )); do SNAP+="${__FV_VS_X["$y $k"]-}"; done; fi
    done
}
SRC=$(declare -f fv.fm._paintf fv.fm._cutn)
slow() { fv.fm._paintf() { return 1; }; fv.fm._cutn() { return 0; }; }
# pages -> $TMP/pg: `N pages` and what differs, passes against row by row
pages() {
    local m t s a n=0 bad='' h IFS=$' \t\n'
    P0=${__FV_FM_P[0]}
    local -n p_d=$P0""_data
    h=${p_d[SizeY]} s=${p_d[State]}
    if [[ -n ${AMP-} ]]; then __FV_VS_AMP=$AMP; fi
    for m in full brief; do
        fv.fm._set 0 mode "$m"
        for t in 0 1 $(( h + 3 )) $(( ${#NM[@]} + 1 - h / 2 )); do
            fv.fm._markAll 0 0
            p_d[TopItem]=$t p_d[Focused]=$(( t + 2 ))
            __FMFV_0_mk[t+1]=1 __FMFV_0_mk[t+2]=1 __FMFV_0_mk[t+4]=1
            p_d[State]=$s
            if (( t == 1 )); then p_d[State]=$(( s & ~FV_SF_ACTIVE )) p_d[Focused]=$(( t + 3 )); fi
            for a in '' "3 $(( h - 1 ))"; do
                if [[ -n $a ]] && (( t != 1 )); then continue; fi
                snap $a; new=$SNAP
                slow; snap $a; eval "$SRC"
                n=$(( n + 1 ))
                if ! [ "$new" = "$SNAP" ]; then bad+=" $m top $t part [$a]"; printf '%s\n----\n%s\n' "$new" "$SNAP" > "$TMP/pg.diff"; fi
            done
        done
    done
    p_d[State]=$s
    printf '%s pages%s\n' "$n" "$bad" > "$TMP/pg"
    __FMFV_0_mk=() p_d[TopItem]=0 p_d[Focused]=0
    fv.fm._set 0 mode full
    fv.views.redraw "$__FV_FM_APP"
}
one() {   # TITLE W H [VAR=V...]
    local t=$1 w=$2 h=$3 r=''
    shift 3
    rm -f "$TMP/pg"
    FM_KEY=pages
    fm_run HOME="$TMP" "$@" -- --fv-keys "$TMP/f11.keys" --fv-size "${w}x$h" "$TMP/odd"
    FM_KEY=''
    { read -r r || :; } 2>/dev/null < "$TMP/pg"
    kt_test_start "$t"
    if [[ $FM_RC == 0 && -z $FM_ERR && $r == '10 pages' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] [$r]"; fi
}
kt_test_section "036: a page in passes = row by row"
one "80x24: 10 pages (full, brief; 4 top rows; focus, marks, not active; a part of a page)" 80 24
kt_test_start "the panels are drawn: the dividers and a name of the page on the screen"
if [[ $FM_SCR == *'│'*'│'* && $FM_SCR == *12345678* && $FM_SCR != *'###'* ]]; then kt_test_pass ok; else kt_test_fail "[${FM_SCR:0:400}]"; fi
one "132x30 (a wide name column)" 132 30
one "60x20 (no date column), the bash 5.1 loops (__FV_VS_AMP=0)" 60 20 AMP=0
one "38x14 (size only), ASCII mode" 38 14 FV_ASCII=1
one "30x12 (names only)" 30 12

kt_test_section "036: what a page costs"
# calls N W -> $TMP/calls: _cut _fill calls of panel 0's page from row 1
for f in _cut _fill; do eval "o_c_$(declare -f fv.fm.$f)"; done
fv.fm._cut() { NCUT=$(( NCUT + 1 )); o_c_fv.fm._cut "$@"; }
fv.fm._fill() { NFILL=$(( NFILL + 1 )); o_c_fv.fm._fill "$@"; }
NCUT=0 NFILL=0
calls() {
    P0=${__FV_FM_P[0]}
    local -n p_d=$P0""_data
    p_d[TopItem]=${TOP:-1} p_d[Focused]=${TOP:-1}
    if [[ -n ${ODD1-} ]]; then __FMFV_0_name[__FMFV_0_ord[4]]=$ODD1; fi
    __FMFV_0_fnm=() __FMFV_0_fsz=() __FMFV_0_fdt=() NCUT=0 NFILL=0
    fv.views.drawView "$P0"
    printf '%s %s\n' "$NCUT" "$NFILL" > "$TMP/calls"
}
got=''
for c in 'Отчёт_|1|' '报告|1|' '报告|0|' $'Имя|1|e\xcc\x81'; do
    IFS='|' read -r PFX TOP ODD1 <<< "$c"
    FM_KEY=calls
    fm_run HOME="$TMP" -- --fv-keys "$TMP/f11.keys" "$TMP/cyr"
    r=''; read -r r < "$TMP/calls"; got+="$r|"
done
FM_KEY=''
kt_test_start "names cut one at a time and entries filled one at a time, a page of: Cyrillic (none), CJK (none), CJK with '..' on top (its entry filled), Cyrillic with one odd name (one cut)"
if [[ $got == '0 0|0 0|0 1|1 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$got]"; fi

kt_test_section "036: the moving keys' way"
eval "o_pe_$(declare -f fv.fm._pEvent)"
fv.fm._pEvent() {
    local w=${FV_EV_WHAT-} k=${FV_EV_KEY-}
    o_pe_fv.fm._pEvent "$@"
    if [[ $w == evKeyDown ]]; then local -n t_d=${1}_data; printf 'p%s:%s:%s ' "${t_d[Num]}" "${k#kb}" "${t_d[Focused]}" >> "$TMP/way"; fi
}
eval "o_ge_$(declare -f fv.views._groupEvent)"
fv.views._groupEvent() {
    if [[ $FV_EV_WHAT == evKeyDown && $1 == "${__FV_FM_APP-}" ]]; then printf 'g:%s ' "${FV_EV_KEY#kb}" >> "$TMP/way"; fi
    o_ge_fv.views._groupEvent "$@"
}
way() {   # KEYS... -> REPLY = the keys' ways (F10's left out)
    : > "$TMP/way"
    fm_keys "$TMP/w.keys" "$@" f10
    fm_run HOME="$TMP" -- --fv-keys "$TMP/w.keys" --fv-size 80x24 "$TMP/many" "$TMP/many"
    REPLY=''
    { IFS= read -r REPLY || :; } < "$TMP/way"
    REPLY=${REPLY%'g:F10'*}
}
END=raw:$'\e[F' HOMEK=raw:$'\e[H' LEFT=raw:$'\e[D' RIGHT=raw:$'\e[C' PGUP=raw:$'\e[5~'
ck() { kt_test_start "$1"; if [[ $FM_RC == 0 && -z $FM_ERR && $REPLY == "$2" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] [$REPLY] want [$2]"; fi; }
way down down up pgdn "$PGUP" "$END" up "$HOMEK"
ck "Down Down Up PgDn PgUp End Up Home: once to the panel each, no group sees them" 'p0:Down:1 p0:Down:2 p0:Up:1 p0:PgDn:18 p0:PgUp:1 p0:End:40 p0:Up:39 p0:Home:0 '
way down "$RIGHT" "$LEFT"
ck "full mode, Right and Left: the panel leaves them, then the usual way; the focus stays" 'p0:Down:1 p0:Right:1 g:Right p0:Right:1 p0:Left:1 g:Left p0:Left:1 '
FM_KEY='fv.fm._set 0 mode brief; FM_KEY=""'
way f11 down "$RIGHT" "$LEFT"
FM_KEY=''
ck "brief mode: Right and Left move by a column, once" "g:F11 p0:F11:0 p0:Down:1 p0:Right:18 p0:Left:1 "
way tab down
[[ $REPLY == *'p1:Down:1 ' && $REPLY != *Down*Down* && $REPLY != *g:Down* ]] && REPLY=ok
ck "after Tab: the right panel's" ok
way down raw:a "$LEFT" "$HOMEK" down
ck "with text in the command line Left and Home are the line's, Down the panel's" 'p0:Down:1 p0:Down:2 '
way ctrl:s raw:f raw:1 down
ck "a quick search (the focus on f10): Down ends it and moves on" 'p0:Down:11 '
