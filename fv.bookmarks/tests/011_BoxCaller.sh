#!/usr/bin/env bash
# 011_BoxCaller.sh - the boxes of `Add this ...` and the caller's shell: one body (a
# submenu from the list, a letter used twice, small and capital in UTF-8, an empty
# value, a write that fails, another session's change with each answer, odd texts) in a
# child bash under each state of 008. Wanted each time: the same answers, screens and
# files, nothing on stderr, options, IFS and locale as before; under a readonly
# LC_ALL=C (ASCII) the answers only. And: no fork before OK.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"

kt_test_section "011: the caller's state"
cat > "$TMP/body.sh" <<'BODY'
zh=$'\xd0\xb6'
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
    if [[ -n ${__FV_DR_PEND[*]-} ]]; then fv.drivers.getEvent 0; return; fi
    if (( ! ${#Q[@]} )); then fv.drivers.clearEvent; return 1; fi
    case ${Q[0]} in
        cap) Q=("${Q[@]:1}")
            for (( y = 0; y < 20; y++ )); do fv.video.getRow "$y"; SCR+="$RESULT"$'\n'; done ;;
        file*) y=${Q[0]#file}; Q=("${Q[@]:1}"); IFS=$' \t\n' command cp -- "$y" list ;;
    esac
    fv.drivers.clearEvent
    if [[ ${Q[0]} == 'paste '* ]]; then
        FV_EV_WHAT=evCommand FV_EV_COMMAND=cmPasteText FV_EV_INFO=${Q[0]#paste }
    else
        IFS='~' read -r -a e <<< "${Q[0]}"
        FV_EV_WHAT=${e[0]} FV_EV_KEY=${e[1]-} FV_EV_CHAR=${e[2]-} FV_EV_BASE=${e[3]-} FV_EV_MOUSE_X=${e[4]-} FV_EV_MOUSE_Y=${e[5]-}
    fi
    Q=("${Q[@]:1}")
}
__FV_VW_GETEVENT=src
k() { local x; Q=(evKeyDown~kbIns); for x; do case $x in cap|file*|'paste '*) Q+=("$x") ;; kbAlt*) Q+=("evKeyDown~$x~${x#kbAlt}") ;; kb*) Q+=("evKeyDown~$x") ;; *) Q+=("evKeyDown~kbChar~$x") ;; esac; done; }
TBookmarks.new b list
b.noun = 'pl*ce~'
ex() { RESULT=old; if b.Execute "$FV_DESKTOP" 3 1 "$@"; then r=0; else r=$?; fi; OUT+="$r<$RESULT>${b_data[reason]}${b_data[dirty]}|"; IFS=$' \t\n' command cat list >> files; }
E=kbEnter
k cap "$E";                                                                          ex '/a * ? [ $x' $'\xd0\x96* ?[a]'
k cap kbAltS cap kbDown kbDown "$E" cap "$E";                                          ex $'/\xff\t\n\xd0' $'b~\t\xd0\xb6 \xe4\xb8\xad'
k kbAltL "paste $CH" "$E" cap y;                                                     ex /twice t
k kbTab kbTab kbTab kbDel "$E" cap "$E" 'paste /late *' cap "$E";                        ex /v $' \xd0\x97 v '
__FV_BK_FAILMV=1; k "$E" cap "$E";                                                     ex /x X; __FV_BK_FAILMV=''
k filelist2 "$E" cap "$E";                                                             ex /y Y
k "$E" w;                                                                            ex /z Z
k kbAltS kbDown "$E" filelist2 "$E" cap "$E" cap kbEsc;                                  ex /z Z
__FV_BK_FAILMV=1; k "$E" "$E"; ex /x X; __FV_BK_FAILMV=''; k file"$PWD"/list3 "$E" t;    ex /y Y
k kbAltS;                                                                          ex /eof eof; __FV_VW_EOF=0
b.Save force || :
b.delete
[ "$REPLY" = mine ] || OUT+=REPLY
[ "$__FV_VW_GETEVENT" = src ] || OUT+=SOURCE
state; [ "$s0" = "$ST" ] || OUT+="STATE $s0 -> $ST"
v=$(compgen -v | grep -E '^__fvb|^__bkc|fvbk' || :); OUT+=$v
printf '%s\n' "$OUT"; printf '%s\n' "$SCR" >| screens
BODY
L=("$HEAD" item=One letter=$'\xd0\x96' value=/1 'sub=S * [' letter=s $'item=\xd0\xb1' letter=b value=/b sub= end= end= '# kept')
printf '%s\n' "${L[@]}" > "$TMP/f0"
printf '%s\n' "$HEAD" sub=New end= "${L[@]:1}" > "$TMP/f2"
printf '%s\n' "$HEAD" item=Three value=/3 > "$TMP/f3"
# run NAME PRE [VAR=VALUE...]: the body in a child after PRE
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"; : > "$d/a"; : > "$d/K"; cp -- "$TMP/f0" "$d/list"; cp -- "$TMP/f2" "$d/list2"; cp -- "$TMP/f3" "$d/list3"
    ( cd "$d" && exec env -u LANG -u LC_CTYPE "$@" KBOOL_IMAGE=off "$BASH" -c "$PRE0
source '$KBOOL' && kk.uses fv.app && source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > "$d.out" 2> "$d.err" < /dev/null
}
PRE0=''
run base '' LC_ALL=C.UTF-8 $'CH=\xd0\xb6'
a=$(<"$TMP/base.out")
kt_test_start "the body itself"
if [[ $a == '1<>none0|1<>none0|1<>none0|1<>none0|1<>write1|1<>changed1|1<>none0|1<>changed0|1<>write1|1<>none0|1<>none0|' && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi
kt_test_start "... its files"
s=$(<"$TMP/base/files")
if [[ $s == *$'\nitem=\xd0\x96* ?[a]\nletter=a\nvalue=/a * ? [ $x\n'* && $s == *$'\nitem=b~%09\xd0\xb6 \xe4\xb8\xad\nletter=b\nvalue=/\xff%09%0A\xd0\nend=\nend=\n'* \
    && $s == *$'\nitem=t\nletter=\xd0\xb6\nvalue=/twice\n'* && $s == *$'\nitem= \xd0\x97 v \nletter=\xd0\xb7\nvalue=/late *\n'* ]]; then kt_test_pass ok; else kt_test_fail "$(cat -v <<< "$s")"; fi
kt_test_start "... its screens"
s=$(<"$TMP/base/screens")
if [[ $s == *'Add this pl*ce~ ═'*'║    S * ['*'║      (no name)'*'The letter '$'\xd0\xb6'' is used here already,'*'The pl*ce~ is empty.'*'could not be written.'*'has changed the'*'choose the'* ]]; then kt_test_pass ok; else kt_test_fail "$s"; fi

# st WHAT PRE [VAR=VALUE...] — queued; `go` runs four at a time and checks them
ST_W=() ST_P=() ST_V=()
st() { ST_W+=("$1") ST_P+=("$2"); if (( $# > 2 )); then shift 2; ST_V+=("$*"); else ST_V+=(LC_ALL=C.UTF-8); fi; }
go() {
    local i e v
    for i in "${!ST_W[@]}"; do
        read -r -a v <<< "${ST_V[i]}"
        PRE0=''
        if [[ ${v[*]} != *CH=* ]]; then v+=($'CH=\xd0\xb6'); fi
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
        [[ ${ST_W[i]} == *ASCII* ]] || cmp -s -- "$TMP/s$i/files" "$TMP/base/files" || e+=" files [$(diff "$TMP/s$i/files" "$TMP/base/files" | cat -v | head -8)]"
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
st "IFS of letters and signs" 'IFS=$'"'"'cmBkbaeilv~/.-'"'"
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL
st "LANG=C.UTF-8 only" '' -u LC_ALL LANG=C.UTF-8
st "a readonly LC_ALL=C.UTF-8, set -eu" 'set -eu' LC_ALL=C.UTF-8
ST_P[${#ST_P[@]} - 1]='0:readonly LC_ALL'
st "a readonly LC_ALL=C.UTF-8 set after the load, set -eu" 'readonly LC_ALL; set -eu'
st "a readonly LC_ALL=C (ASCII; letters as typed)" '0:readonly LC_ALL' LC_ALL=C $'CH=\xd0\x96'
go

kt_test_section "011: forks"
fvbm_app
file item=A letter=a value=/a sub=S letter=s end=
kt_test_start "without PATH the boxes work until OK, and say nothing"
saved=$PATH
PATH=''
fva_events 'key kbIns' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'key kbAltL l' 'text ~' 'key kbEnter' 'key kbEsc' 'key kbEsc'
m.Execute "$FV_DESKTOP" 1 1 v t 2>"$TMP/p.err"; r=$?
PATH=$saved
if [[ $r$RESULT == 1 && ! -s $TMP/p.err && ${#FVA_Q[@]} == 0 && $__FV_VW_EOF == 0 ]]; then kt_test_pass ok; else kt_test_fail "$r$RESULT [$(<"$TMP/p.err")]"; fi

kt_test_log "011_BoxCaller.sh completed"
