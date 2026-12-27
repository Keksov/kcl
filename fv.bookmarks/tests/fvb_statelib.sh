#!/usr/bin/env bash
# fvb_statelib.sh - what 011 and 015 share: a body of answers to the menu and its boxes, run
# in a child bash under each state of a caller's shell. Not a test file. The user writes
# $TMP/part.sh (the body), the files $TMP/f0 (the list), f2 and f3 (copied to list, list2, list3
# in the folder of each run), then:
#
#   fvbs_base      the plain run; $a = its answers, $TMP/base/ its files, base/screens
#   fvbs_states    one test a state: the answers, screens and files are those of the plain run,
#                  nothing on stderr, options, IFS and locale as before; under a readonly
#                  LC_ALL=C (ASCII) the answers only
#
# In part.sh: b the instance on the file `list`; CH a letter; `k EVENT...` = the next events
# after the first one ($K0, which part.sh sets: kbIns or kbF4): cap (the screen goes to SCR), fileX
# (X is copied over list), 'paste TEXT', kbAltX, kbKEY, or a character; `ex VALUE TITLE` runs the
# menu and adds `rc<RESULT>reason dirty|` to OUT, and the file to `files`

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"

fvbs_base() {
    { cat <<'BODY'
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
k() { local x; Q=("evKeyDown~$K0"); for x; do case $x in cap|file*|'paste '*) Q+=("$x") ;; kbAlt*) Q+=("evKeyDown~$x~${x#kbAlt}") ;; kb*) Q+=("evKeyDown~$x") ;; *) Q+=("evKeyDown~kbChar~$x") ;; esac; done; }
TBookmarks.new b list
b.noun = 'pl*ce~'
ex() { RESULT=old; if b.Execute "$FV_DESKTOP" 3 1 "$@"; then r=0; else r=$?; fi; OUT+="$r<$RESULT>${b_data[reason]}${b_data[dirty]}|"; IFS=$' \t\n' command cat list >> files; }
BODY
      cat -- "$TMP/part.sh"
      cat <<'BODY'
b.Save force || :
b.delete
[ "$REPLY" = mine ] || OUT+=REPLY
[ "$__FV_VW_GETEVENT" = src ] || OUT+=SOURCE
state; [ "$s0" = "$ST" ] || OUT+="STATE $s0 -> $ST"
v=$(compgen -v | grep -E '^__fvb|^__bkc|fvbk' || :); OUT+=$v
printf '%s\n' "$OUT"; printf '%s\n' "$SCR" >| screens
BODY
    } > "$TMP/body.sh"
    PRE0=''
    run base '' LC_ALL=C.UTF-8 $'CH=\xd0\xb6'
    a=$(<"$TMP/base.out")
}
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
fvbs_states() {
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
}
