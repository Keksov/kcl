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
# Which wait was used is read from the globals; the ms bounds are loose
# (runners are loaded; Windows read -t waits in 15.6 ms steps). Writers are
# process substitutions that wait by busy-looping on EPOCHREALTIME, recorded,
# waited for, and killed by the EXIT/INT/TERM trap if the file stops early.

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
    exec {FVK_WFD}< <({
        local LC_ALL=C i d=$3
        printf '%s' "$1"
        for (( i = 0; i < ${#d}; i++ )); do fvk_busy "$2"; printf '%s' "${d:i:1}"; done
        printf '%s' "${4-}"
    } 2>/dev/null)
    FVK_PIDS+=("$!")
    FV_KEY_FD=$FVK_WFD
    fv.keyboard.flush
}
fvk_done() { exec {FVK_WFD}<&-; FVK_WFD=''; fvk_reap; }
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

fvk_dripkey() {     # TITLE FIRST DRIP WANT_KEY [WANT_CHAR] — the dripped key, then x right after it
    kt_test_start "$1"
    fvk_drip "$2" 40000 "$3" x
    fvk_get; local r1="$R:$FV_KEY_CHAR:$FV_KEY_LEN" r2
    fvk_get; r2="$R:$FV_KEY_CHAR"
    fvk_done
    local LC_ALL=C n=$(( ${#2} + ${#3} ))
    if [[ $r1 == "0:$4:${5-}:$n" && $r2 == 0:kbChar:x ]]; then kt_test_pass "$r1"; else kt_test_fail "$r1 / $r2 (want 0:$4:${5-}:$n, then x)"; fi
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
fvk_drip $'\e' 40000 '[A' x
fvk_get; r1=$R c=$__FV_KB_CONS t=$__FV_KB_T ts=$__FV_KB_TS
fvk_get; r2="$R:$FV_KEY_CHAR"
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
