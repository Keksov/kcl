#!/usr/bin/env bash
# 015_EscWaits.sh - the two waits (live check L1, finding A: on a Windows
# console of the Cygwin family the MSYS runtime hands bash a mouse report one
# byte per read, and under load a gap passed FV_ESC_TIMEOUT's 0.02 s):
#   * inside a started sequence (after ESC [, ESC O, a UTF-8 lead byte) every
#     byte waits __FV_KB_TS = max(0.1, the first-byte wait), on every
#     platform: an arrow, an SGR mouse report, a kitty CSI u, an SS3 key and a
#     UTF-8 character dripped a byte per 40 ms are one key each;
#   * the byte after an ESC waits __FV_KB_T: 0.02 off a console (a lone Esc
#     is not delayed), 0.1 on one (__FV_KB_CONS); FV_ESC_TIMEOUT sets it
#     everywhere, and TS follows it above 0.1;
#   * the console check (fv.keyboard._cons) through its seams: the terminal
#     test fv.keyboard._tty (stood in for: no terminal here) and the name file
#     __FV_KB_CTTY (/proc/self/ctty) — the key fd, else FV_TTY_FD, checked
#     once per FV_KEY_FD / FV_TTY_FD pair, fork-free (PATH='').
#   * with the kitty protocol's flags on (__FV_VI_KPUSH 1 and a reply seen,
#     __FV_KB_KITTY >= 0) both waits are 1 s unless FV_ESC_TIMEOUT is set
#     (L-14): the Esc key is CSI 27 u there.
# Which wait was used is read from the globals; the ms bounds are loose
# (runners are loaded; Windows read -t waits in 15.6 ms steps). Writers are
# process substitutions that wait by busy-looping on EPOCHREALTIME, recorded,
# waited for, and killed by the EXIT/INT/TERM trap if the file stops early. A
# timeout with the next byte already there (a loaded reader) is stood in for.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvk_testlib.sh"
fvk_init "$(basename "$0" .sh)" "$@"

kt_test_section "015: the first-byte wait and the in-sequence wait"

FVK_PIDS=()
fvk_reap() {
    local p
    for p in "${FVK_PIDS[@]}"; do kill "$p" 2>/dev/null; wait "$p" 2>/dev/null; done
    FVK_PIDS=()
}
trap 'fvk_reap' EXIT
trap 'fvk_reap; exit 130' INT
trap 'fvk_reap; exit 143' TERM

fvk_now() { local e=$EPOCHREALTIME; REPLY=$(( ${e%[.,]*} * 1000000 + 10#${e##*[.,]} )); }
fvk_busy() {        # US — wait US microseconds without a child process
    local t0
    fvk_now; t0=$REPLY
    while fvk_now; (( REPLY - t0 < $1 )); do :; done
}
# fvk_drip FIRST GAP_US DRIP [TAIL] — FV_KEY_FD = a pipe that gets FIRST at
# once, then each byte of DRIP GAP_US apart, then TAIL right after the last
fvk_drip() {
    if [[ -n ${FVK_WFD-} ]]; then exec {FVK_WFD}<&-; fvk_reap; fi
    rm -f -- "$FVK_TMP/gap"
    exec {FVK_WFD}< <({
        local LC_ALL=C i d=$3 g=0 t; fvk_now; t=$REPLY
        printf '%s' "$1"
        for (( i = 0; i < ${#d}; i++ )); do
            fvk_busy "$2"; printf '%s' "${d:i:1}"
            fvk_now; if (( REPLY - t > g )); then g=$(( REPLY - t )); fi; t=$REPLY
        done
        printf '%s\n' $(( g / 1000 )) > "$FVK_TMP/gap"
        printf '%s' "${4-}"
    } 2>/dev/null)
    FVK_PIDS+=("$!")
    FV_KEY_FD=$FVK_WFD
    fv.keyboard.flush
}
fvk_done() { exec {FVK_WFD}<&-; FVK_WFD=''; fvk_reap; }
# fvk_gap — GAP = the last drip's longest gap in ms, once its writer has noted it (no `wait PID`: bash 5.1-5.3
# can lose the status of a short process substitution and then wait for ever)
fvk_gap() {
    local i
    GAP=''
    for (( i = 0; i < 1000; i++ )); do
        if [[ -e $FVK_TMP/gap ]] && IFS= read -r GAP < "$FVK_TMP/gap"; then return 0; fi
        fvk_busy 10000
    done
    GAP=9999
}
# fvk_get [ARGS] — getKeyEvent ARGS; R = "rc:key", MS = elapsed ms
fvk_get() {
    local t0 rc
    fvk_now; t0=$REPLY
    fv.keyboard.getKeyEvent "$@"; rc=$?
    fvk_now; MS=$(( (REPLY - t0) / 1000 ))
    R="$rc:$FV_KEY"
}
# the console seams: fvk_cons NAME [FD] — the terminal test answers yes (for
# FD only, when given), the controlling terminal is NAME; fvk_uncons — the
# real ones back. Either makes the next reader call check again
FVK_TTYFN=$(declare -f fv.keyboard._tty)
FVK_CTTY0=$__FV_KB_CTTY
fvk_cons() {
    printf '%s\n' "$1" > "$FVK_TMP/ctty"
    __FV_KB_CTTY=$FVK_TMP/ctty __FV_KB_FDOK=''
    if [[ -n ${2-} ]]; then eval "fv.keyboard._tty() { [[ \$1 == $2 ]]; }"
    else fv.keyboard._tty() { return 0; }; fi
}
fvk_uncons() { eval "$FVK_TTYFN"; __FV_KB_CTTY=$FVK_CTTY0 __FV_KB_FDOK=''; }

unset FV_ESC_TIMEOUT FV_TTY_FD
exec {FVK_NUL}</dev/null

# --- a sequence dripped a byte per 40 ms: one key (TS = 0.1 everywhere) ------------------

kt_test_start "off a console, FV_ESC_TIMEOUT unset: the waits are T 0.02, TS 0.1"
FV_KEY_FD=$FVK_NUL
fv.keyboard.getKeyEvent 0
if [[ $__FV_KB_CONS == 0 && $__FV_KB_T == 0.02 && $__FV_KB_TS == 0.1 ]]; then kt_test_pass ok
else kt_test_fail "CONS $__FV_KB_CONS T $__FV_KB_T TS $__FV_KB_TS"; fi

# (the drip's own pace is the premise: on a loaded runner the writer can be late by more than TS, and then
# a split key is right. fvk_drip notes the longest gap; a wrong answer counts only when every gap was short)
fvk_dripkey() {     # TITLE FIRST DRIP WANT_KEY [WANT_CHAR] — the dripped key, then x right after it
    kt_test_start "$1"
    local r1 r2 gap=0 try n
    n=$(LC_ALL=C; echo $(( ${#2} + ${#3} )))
    for (( try = 1; try <= 8; try++ )); do
        fvk_drip "$2" 40000 "$3" x
        fvk_get; r1="$R:$FV_KEY_CHAR:$FV_KEY_LEN"
        fvk_get; r2="$R:$FV_KEY_CHAR"
        fvk_gap; gap=$GAP
        fvk_done
        if [[ $r1 == "0:$4:${5-}:$n" && $r2 == 0:kbChar:x ]]; then kt_test_pass "$r1 (try $try, longest gap $gap ms)"; return; fi
        if (( gap < 90 )); then kt_test_fail "$r1 / $r2 (want 0:$4:${5-}:$n, then x; longest gap $gap ms)"; return; fi
    done
    kt_test_pass "SKIP: ENV: the writer was late 8 times (the last by $gap ms, the wait is 100): $r1 / $r2"
}
fvk_dripkey "an arrow ESC [ then 1;5A a byte per 40 ms: kbCtrlUp, then x" $'\e[' '1;5A' kbCtrlUp
fvk_dripkey "an SGR mouse report ESC [ then <0;10;5M a byte per 40 ms: one kbMouse, then x" $'\e[' '<0;10;5M' kbMouse
fvk_dripkey "a kitty CSI u ESC [ then 97;3u a byte per 40 ms: kbAltA, then x" $'\e[' '97;3u' kbAltA a
fvk_dripkey "an SS3 key ESC O then P after 40 ms: kbF1, then x" $'\eO' P kbF1
fvk_dripkey "a UTF-8 character, its second byte 40 ms late: kbChar ж" $'\xd0' $'\xb6' kbChar ж

kt_test_start "a sequence whose sender stops: ESC [ 1 ; then 0.8 s nothing -> kbUnknown after TS (< 600 ms), the late bytes as keys"
fvk_drip $'\e[1;' 800000 5
fvk_get; r1="$R:$FV_KEY_LEN" m1=$MS
fvk_get; r2="$R:$FV_KEY_CHAR"
fvk_done
if [[ $r1 == 0:kbUnknown:4 && $r2 == 0:kbChar:5 ]] && (( m1 < 600 )); then kt_test_pass "after $m1 ms"
else kt_test_fail "$r1 ($m1 ms) / $r2"; fi


# --- a wait that ends with the byte there ---------------------------------------------------
# (a loaded machine: the reader wakes long after the wait's end, the byte is there, `read -t` still says
# timeout. `read` stood in for: a timed one has the writer send the rest, waits until it is there and answers
# 142, taking nothing. No clock decides: the writer sends the rest only then)
fvk_two() {         # FIRST REST — FV_KEY_FD = a pipe that gets FIRST, then REST and x once $FVK_TMP/go is there
    if [[ -n ${FVK_WFD-} ]]; then exec {FVK_WFD}<&-; fvk_reap; fi
    rm -f -- "$FVK_TMP/go"
    exec {FVK_WFD}< <({
        LC_ALL=C
        printf '%s' "$1"
        for (( i = 0; i < 2000; i++ )); do if [[ -e $FVK_TMP/go ]]; then break; fi; fvk_busy 10000; done
        printf '%s' "$2"
    } 2>/dev/null)
    FVK_PIDS+=("$!")
    FV_KEY_FD=$FVK_WFD TIMEDOUT=0
    fv.keyboard.flush
    read() {
        local a t='' i
        for (( i = 1; i <= $#; i++ )); do if [[ ${!i} == -t ]]; then a=$(( i + 1 )); t=${!a}; fi; done
        if [[ -z $t || $t == 0 ]]; then builtin read "$@"; return; fi
        : > "$FVK_TMP/go"
        for (( i = 0; i < 2000; i++ )); do
            if builtin read -t 0 -u "$FV_KEY_FD"; then break; fi
            fvk_busy 10000
        done
        TIMEDOUT=$(( TIMEDOUT + 1 ))
        return 142
    }
}
for c in $'\e[|<0;10;5M|kbMouse:' $'\e|[A|kbUp:' $'\e|OP|kbF1:' $'\e[1|;5A|kbCtrlUp:' $'\eO|P|kbF1:' $'\xd0|\xb6|kbChar:ж'; do
    IFS='|' read -r a b w <<< "$c"
    printf -v q '%q' "$a"
    kt_test_start "a wait after $q that says timeout with the next byte there: the byte is taken, ${w%:*}, then x"
    fvk_two "$a" "${b}x"
    fvk_get; r1="$FV_KEY:$FV_KEY_CHAR"
    unset -f read
    fvk_get; r2="$R:$FV_KEY_CHAR"
    fvk_done
    if [[ $r1 == "$w" && $r2 == 0:kbChar:x ]] && (( TIMEDOUT > 0 )); then kt_test_pass "$r1, $TIMEDOUT timeouts"
    else kt_test_fail "$r1 / $r2 (want $w, then x), $TIMEDOUT timeouts"; fi
done
kt_test_start "... but another byte than [ and O after a lone ESC is the next key: kbEsc, then x (never Alt+X)"
fvk_two $'\e' x
fvk_get; r1=$R
unset -f read
fvk_get; r2="$R:$FV_KEY_CHAR"
fvk_done
if [[ $r1 == 0:kbEsc && $r2 == 0:kbChar:x && $TIMEDOUT == 1 ]]; then kt_test_pass ok; else kt_test_fail "$r1 / $r2, $TIMEDOUT timeouts"; fi

# --- the byte after an ESC: T ----------------------------------------------------------------

kt_test_start "off a console a lone Esc waits T 0.02 (kbEsc, < 500 ms), then the late key"
fvk_drip $'\e' 800000 x
fvk_get; r1=$R m1=$MS t=$__FV_KB_T
fvk_get; r2="$R:$FV_KEY_CHAR"
fvk_done
if [[ $r1 == 0:kbEsc && $t == 0.02 && $r2 == 0:kbChar:x ]] && (( m1 < 500 )); then kt_test_pass "kbEsc after $m1 ms"
else kt_test_fail "$r1 ($m1 ms, T $t) / $r2"; fi

kt_test_start "on a console (/dev/cons0): T 0.1, TS 0.1; ESC then [A 40 ms later is kbUp; a lone Esc is kbEsc after T"
fvk_cons /dev/cons0
for (( try = 1; try <= 8; try++ )); do      # (as fvk_dripkey: a late writer's answer does not count)
    fvk_drip $'\e' 40000 '[A' x
    fvk_get; r1=$R c=$__FV_KB_CONS t=$__FV_KB_T ts=$__FV_KB_TS
    fvk_get; r2="$R:$FV_KEY_CHAR"
    fvk_gap
    if [[ $r1 == 0:kbUp ]] || (( GAP < 90 )); then break; fi
done
fvk_drip $'\e' 800000 y
fvk_get; r3=$R m3=$MS
fvk_get; r4="$R:$FV_KEY_CHAR"
fvk_done; FV_KEY_FD=$FVK_NUL
if [[ $c == 1 && $t == 0.1 && $ts == 0.1 && $r1 == 0:kbUp && $r2 == 0:kbChar:x && $r3 == 0:kbEsc && $r4 == 0:kbChar:y ]] && (( m3 < 700 )); then
    kt_test_pass "kbEsc after $m3 ms"
else
    kt_test_fail "CONS $c T $t TS $ts: $r1 / $r2 / $r3 ($m3 ms) / $r4"
fi

kt_test_start "on a console FV_ESC_TIMEOUT still sets T; TS = max(0.1, T); a bad value -> 0.1 (debug line says 0.1)"
r=''
for v in 0.05 0.3 2 .1 1234567; do
    FV_ESC_TIMEOUT=$v
    fv.keyboard.getKeyEvent 0
    r+="[$v]=$__FV_KB_T,$__FV_KB_TS "
done
d=$(FV_ESC_TIMEOUT=zz VERBOSE_KKLASS=debug fv.keyboard.pollKeyEvent 2>&1 >/dev/null)
FV_ESC_TIMEOUT=zz; fv.keyboard.getKeyEvent 0 2>/dev/null; r+="[zz]=$__FV_KB_T,$__FV_KB_TS "
unset FV_ESC_TIMEOUT
fv.keyboard.getKeyEvent 0
r+="[unset]=$__FV_KB_T,$__FV_KB_TS"
if [[ $r == '[0.05]=0.05,0.1 [0.3]=0.3,0.3 [2]=2,2 [.1]=.1,0.1 [1234567]=1234567,1234567 [zz]=0.1,0.1 [unset]=0.1,0.1' \
      && $d == *"FV_ESC_TIMEOUT 'zz' is not a positive number of seconds (at most 6 decimals); using 0.1" ]]; then
    kt_test_pass ok
else
    kt_test_fail "$r | debug='$d'"
fi

kt_test_start "off a console FV_ESC_TIMEOUT sets T the same way (0.05 -> 0.05,0.1; 0.5 -> 0.5,0.5)"
fvk_uncons
r=''
for v in 0.05 0.5; do FV_ESC_TIMEOUT=$v; fv.keyboard.getKeyEvent 0; r+="[$v]=$__FV_KB_CONS,$__FV_KB_T,$__FV_KB_TS "; done
unset FV_ESC_TIMEOUT
if [[ $r == '[0.05]=0,0.05,0.1 [0.5]=0,0.5,0.5 ' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

# --- the kitty protocol's flags on: an ESC always begins a sequence (L-14) ----------------

# fvk_kitty KPUSH KITTY [TIMEOUT] — ESC, then [1074;5u a byte per 200 ms; R1 = the first key : its char, MS = its time
fvk_kitty() {
    __FV_VI_KPUSH=$1 __FV_KB_KITTY=$2
    if [[ -n ${3-} ]]; then FV_ESC_TIMEOUT=$3; else unset FV_ESC_TIMEOUT; fi
    fvk_drip $'\e' 200000 '[1074;5u' x
    fvk_get; R1="$R:$FV_KEY_CHAR"
}
kt_test_start "the protocol on: ESC [1074;5u a byte per 200 ms is one kbCtrlD, then x; the waits outside are kept"
for (( try = 1; try <= 4; try++ )); do      # (a writer late by more than 1 s: not the reader's fault)
    fvk_kitty 1 1
    fvk_get; r2="$R:$FV_KEY_CHAR"
    fvk_gap
    if [[ $R1 == 0:kbCtrlD:в ]] || (( GAP < 900 )); then break; fi
done
fvk_done
if [[ $R1 == 0:kbCtrlD:в && $r2 == 0:kbChar:x && $__FV_KB_T == 0.02 && $__FV_KB_TS == 0.1 ]]; then kt_test_pass "longest gap $GAP ms"
else kt_test_fail "$R1 / $r2 (longest gap $GAP ms) T $__FV_KB_T TS $__FV_KB_TS"; fi

kt_test_start "not pushed, no reply seen, or FV_ESC_TIMEOUT set: the ESC is a lone kbEsc after the short wait, as before"
r=''
for a in '0 1' '1 -1' '1 1 0.05'; do
    fvk_kitty $a; r+="$R1 "
    if (( MS >= 900 )); then r+="($MS ms) "; fi
    fvk_done
done
unset FV_ESC_TIMEOUT __FV_VI_KPUSH; __FV_KB_KITTY=-1 FV_KEY_FD=$FVK_NUL
fv.keyboard.getKeyEvent 0
if [[ $r == '0:kbEsc: 0:kbEsc: 0:kbEsc: ' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

# --- the console check -------------------------------------------------------------------

kt_test_start "the check: a pty name (/dev/pty0), an empty or missing name file -> no console; /dev/cons1 -> console"
r=''
for n in /dev/pty0 '' /dev/cons1; do
    fvk_cons "$n"
    fv.keyboard.getKeyEvent 0; r+="[$n]=$__FV_KB_CONS,$__FV_KB_T "
done
fvk_cons /dev/cons0; __FV_KB_CTTY=$FVK_TMP/none
fv.keyboard.getKeyEvent 0; r+="[missing]=$__FV_KB_CONS,$__FV_KB_T"
if [[ $r == '[/dev/pty0]=0,0.02 []=0,0.02 [/dev/cons1]=1,0.1 [missing]=0,0.02' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

kt_test_start "the check: a key fd that is no terminal -> fv.video's FV_TTY_FD is checked; neither a terminal -> no console"
exec {tfd}</dev/null
fvk_cons /dev/cons0 "$tfd"
FV_KEY_FD=$FVK_NUL
fv.keyboard.getKeyEvent 0; r="$__FV_KB_CONS "
FV_TTY_FD=$tfd                          # (a new pair: checked again without help)
fv.keyboard.getKeyEvent 0; r+="$__FV_KB_CONS,$__FV_KB_T "
FV_TTY_FD=''
fv.keyboard.getKeyEvent 0; r+="$__FV_KB_CONS,$__FV_KB_T "
FV_KEY_FD=$tfd
fv.keyboard.getKeyEvent 0; r+="$__FV_KB_CONS"
FV_KEY_FD=$FVK_NUL; unset FV_TTY_FD
exec {tfd}<&-
if [[ $r == '0 1,0.1 0,0.02 1' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

kt_test_start "the check runs once per FV_KEY_FD / FV_TTY_FD pair (a changed name file is not read again until the pair changes)"
fvk_cons /dev/cons0
fv.keyboard.getKeyEvent 0; r="$__FV_KB_CONS "
printf '%s\n' /dev/pty1 > "$FVK_TMP/ctty"
fv.keyboard.getKeyEvent 0; r+="$__FV_KB_CONS "
exec {k2}</dev/null; FV_KEY_FD=$k2
fv.keyboard.getKeyEvent 0; r+="$__FV_KB_CONS"
FV_KEY_FD=$FVK_NUL; exec {k2}<&-
if [[ $r == '1 1 0' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

kt_test_start "the real check on pipes and /dev/null (no terminal): no console, whatever the name file says"
fvk_uncons
printf '%s\n' /dev/cons0 > "$FVK_TMP/ctty"; __FV_KB_CTTY=$FVK_TMP/ctty
fv.keyboard.getKeyEvent 0; r="$__FV_KB_CONS,$__FV_KB_T "
fvk_drip a 0 ''
fv.keyboard.getKeyEvent; r+="$FV_KEY:$__FV_KB_CONS,$__FV_KB_T"
fvk_done
__FV_KB_CTTY=$FVK_CTTY0 __FV_KB_FDOK=''
FV_KEY_FD=$FVK_NUL
if [[ $r == '0,0.02 kbChar:0,0.02' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

kt_test_start "the console path with PATH='' (fork-free): the name file read, T 0.1, keys decoded"
fvk_cons /dev/cons0
printf '%s' $'\e[Ab' > "$FVK_TMP/in.bin"
exec {f1}< "$FVK_TMP/in.bin"
saved=$PATH
PATH=''
FV_KEY_FD=$f1
fv.keyboard.flush
fv.keyboard.getKeyEvent; r="$FV_KEY:$__FV_KB_CONS,$__FV_KB_T "
fv.keyboard.getKeyEvent; r+="$FV_KEY"
PATH=$saved
exec {f1}<&-
FV_KEY_FD=$FVK_NUL
fvk_uncons
if [[ $r == 'kbUp:1,0.1 kbChar' ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

exec {FVK_NUL}<&-
kt_test_log "015_EscWaits.sh completed"
