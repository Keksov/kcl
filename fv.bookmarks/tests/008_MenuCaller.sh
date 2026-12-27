#!/usr/bin/env bash
# 008_MenuCaller.sh - Execute and the caller's shell: one body (two levels, pages, a
# letter in both passes, a click, Right, a refusal, a changed file, titles of all
# kinds) in a child bash under each state: nocasematch, failglob, nullglob, noglob,
# an odd IFS, set -eu, noclobber, allexport, the C, a UTF-8 and no locale, a readonly
# LC_ALL. Wanted each time: the same answers and the same screens, nothing on
# stderr, options, IFS and locale as before. In a C locale that cannot be left (a
# readonly LC_ALL=C) fv draws in ASCII, so there the answers only. And: no fork.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"

kt_test_section "008: the caller's state"
cat > "$TMP/body.sh" <<'BODY'
zh=$'\xd0\xb6' ZH=$'\xd0\x96'   # (CH1, CH2: the same two letters, where bash cannot fold them)
state() { ST="[$IFS] $- $BASHOPTS ${#zh} [${LC_ALL-unset}]"; }
state; s0=$ST REPLY=mine
FV_SCREEN_W=60 FV_SCREEN_H=20 FV_APP_HEADLESS=1
exec {fd}>frames
FV_VIDEO_OUT_FD=$fd

I=$IFS; IFS=$' \t\n'; TApplication.new app; fv.app._firstPaint app; IFS=$I
Q=() SCR='' OUT=''
# the event source of this body: one event `WHAT KEY CHAR BASE X Y` an element of Q
src() {
    local IFS='~' y REPLY; local -a e
    if (( ! ${#Q[@]} )); then fv.drivers.clearEvent; return 1; fi
    if [ "${Q[0]}" = cap ]; then
        Q=("${Q[@]:1}")
        for (( y = 0; y < 20; y++ )); do fv.video.getRow "$y"; SCR+="$RESULT"$'\n'; done
    fi
    IFS='~' read -r -a e <<< "${Q[0]}"
    Q=("${Q[@]:1}")
    fv.drivers.clearEvent
    FV_EV_WHAT=${e[0]} FV_EV_KEY=${e[1]-} FV_EV_CHAR=${e[2]-} FV_EV_BASE=${e[3]-} FV_EV_MOUSE_X=${e[4]-} FV_EV_MOUSE_Y=${e[5]-}
}
__FV_VW_GETEVENT=src
k() { local x; Q=(); for x; do case $x in cap) Q+=(cap) ;; kb*) Q+=("evKeyDown~$x") ;; [0-9]*) Q+=("evMouseDown~~~~$x" "evMouseUp~~~~$x") ;; *) Q+=("evKeyDown~kbChar~$x") ;; esac; done; }
TBookmarks.new b list
b.noun = 'pl*ce'
ex() { RESULT=old; if b.Execute "$FV_DESKTOP" 3 1 "$@"; then r=0; else r=$?; fi; OUT+="$r<$RESULT>${b_data[reason]}|"; }
D=$FV_DESKTOP
k cap kbEnter; ex 'a *' '? ['
k kbDown kbRight cap "${CH1-$zh}"; ex
k "${CH2-$ZH}"; ex a b
k $'\xd0\xbb'; ex a b
k K; ex a b
k cap kbPgDn cap kbEnd kbEnter; ex a b
k s cap '6~4'; ex a b
k kbF10; ex a b
k s kbLeft cap kbEsc; ex a b
k; ex a b; __FV_VW_EOF=0
k kbEsc; ex 1 2 3
k kbEsc; if b.Execute "$D" x 1; then :; else OUT+="$?<$RESULT>|"; fi
printf '%s\n' '# kbool bookmarks 1' $'item=* ?\xd0\xb6\xe2\x80\xaeR\xe2\x81\xa6\xef\xbb\xbfz' 'value=%25[a-z]*' > list2 || :
b.delete; TBookmarks.new b list2
k cap kbEnter; ex a b
b.delete
[ "$REPLY" = mine ] || OUT+=REPLY
[ "$__FV_VW_GETEVENT" = src ] || OUT+=SOURCE
state; [ "$s0" = "$ST" ] || OUT+="STATE $s0 -> $ST"
v=$(compgen -v | grep -E '^__fvb|^__bkc|fvbk' || :); OUT+=$v
printf '%s\n' "$OUT"; printf '%s\n' "$SCR" >| screens
BODY
{
    printf '%s\n' "$HEAD" 'item=* a?[b] $(x)' letter=k 'value= * $HOME `x` ' sub=Sub letter=s $'item=\xd0\x96ук' $'letter=\xd0\x96' 'value=%0Azh' \
        'item=A~b~~c' value=/2 end= line= $'item=\xe4\xb8\xad\xe4\xb8\xad%09\xff\xe2\x80\xae|' value=/w $'item=l' $'letter=\xd0\xb6' value=/zhtop
    for (( i = 0; i < 20; i++ )); do printf '%s\n' "item=Item $i 0123456789 0123456789 0123456789 0123456789 0123456789" "value=/v$i"; done
} > "$TMP/f0"
# run NAME PRE [VAR=VALUE...]: the body in a child after PRE
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"; : > "$d/a"; : > "$d/K"; cp -- "$TMP/f0" "$d/list"
    ( cd "$d" && exec env -u LANG -u LC_CTYPE "$@" KBOOL_IMAGE=off "$BASH" -c "$PRE0
source '$KBOOL' && kk.uses fv.app && source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > "$d.out" 2> "$d.err" < /dev/null
}
PRE0='' n=0 WAIT=()
run base '' LC_ALL=C.UTF-8
a=$(<"$TMP/base.out"); a=${a//$'\n'/'~'}
kt_test_start "the body itself"
w='0< * $HOME `x` >none|0<~zh>none|0</zhtop>none|0< * $HOME `x` >none|0< * $HOME `x` >none|0<'
if [[ $a == "$w"'/v19>none|0</w>none|1<>none|1<>none|1<>none|2<>none|2<>|0<%[a-z]*>none|' && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi
kt_test_start "... and its screens"
s=$(<"$TMP/base/screens")
if [[ $s == *'* a?[b] $(x)'*'中中???|'*'Add this pl*ce...'*'A~b~~c'*'* ?ж?R??z'* ]]; then kt_test_pass ok; else kt_test_fail "$s"; fi

# st WHAT PRE [VAR=VALUE...] — queued; `go` runs four at a time and checks them
ST_W=() ST_P=() ST_V=()
st() { ST_W+=("$1") ST_P+=("$2"); if (( $# > 2 )); then shift 2; ST_V+=("$*"); else ST_V+=(LC_ALL=C.UTF-8); fi; }
go() {
    local i e v
    for i in "${!ST_W[@]}"; do
        read -r -a v <<< "${ST_V[i]}"
        PRE0=''
        if [[ ${ST_P[i]} == '0:'* ]]; then PRE0=${ST_P[i]#0:} ST_P[i]=''; fi
        run "s$i" "${ST_P[i]}" "${v[@]}" &
        if (( i % 4 == 3 )); then wait; fi
    done
    wait
    for i in "${!ST_W[@]}"; do
        e=''
        kt_test_start "${ST_W[i]}"
        cmp -s -- "$TMP/s$i.out" "$TMP/base.out" || e+=" answers [$(cat -v "$TMP/s$i.out")]"
        if [[ ${ST_W[i]} != *ASCII* ]]; then cmp -s -- "$TMP/s$i/screens" "$TMP/base/screens" || e+=" screens [$(diff "$TMP/s$i/screens" "$TMP/base/screens" | head -8)]"; fi
        [[ ! -s $TMP/s$i.err ]] || e+=" stderr [$(<"$TMP/s$i.err")]"
        if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
    done
}
st "nocasematch" 'shopt -s nocasematch'
st "failglob" 'shopt -s failglob'
st "nullglob, dotglob, extglob" 'shopt -s nullglob dotglob extglob'
st "noglob, noclobber" 'set -fC'
st "set -eu" 'set -eu'
st "set -eu, pipefail, inherit_errexit, nocasematch, failglob" 'set -euo pipefail; shopt -s inherit_errexit nocasematch failglob'
st "allexport" 'set -a'
st "IFS empty" "IFS=''"
st "IFS of digits" 'IFS=0123456789'
st "IFS of letters and signs" 'IFS=$'"'"'cmBkaeil~/.-'"'"
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL
st "LANG=C.UTF-8 only" '' -u LC_ALL LANG=C.UTF-8
st "a readonly LC_ALL=C.UTF-8, set -eu" 'set -eu' LC_ALL=C.UTF-8
ST_P[${#ST_P[@]} - 1]='0:readonly LC_ALL'
st "a readonly LC_ALL=C.UTF-8 set after the load, set -eu" 'readonly LC_ALL; set -eu'
st "a readonly LC_ALL=C (ASCII; letters as typed)" '0:readonly LC_ALL' LC_ALL=C $'CH1=\xd0\x96' $'CH2=\xd0\xb6'
go

kt_test_section "008: forks"
fvbm_app
file item=A letter=a value=/a sub=S letter=s item=B letter=b value=/b end=
kt_test_start "without PATH the menu works, and says nothing"
saved=$PATH
PATH=''
fva_events 'key kbChar s' 'key kbLeft' 'key kbChar s' 'key kbChar b'
m.Execute "$FV_DESKTOP" 1 1 v t 2>"$TMP/p.err"; r=$?
PATH=$saved
if [[ $r$RESULT == 0/b && ! -s $TMP/p.err ]]; then kt_test_pass ok; else kt_test_fail "$r$RESULT [$(<"$TMP/p.err")]"; fi

kt_test_log "008_MenuCaller.sh completed"
