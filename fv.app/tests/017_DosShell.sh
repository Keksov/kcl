#!/usr/bin/env bash
# 017_DosShell.sh - kfm stage 10 (fm PLAN §7.2) without a terminal: a headless
# application (fva_app), so fv.app.dosShell runs its child with the terminal
# left alone (FV_VIDEO_ON 0) and fv.app.showMainScreen reads the scripted
# terminal. 018_DosShellPty runs both on a real pty. Every assertion here
# runs on every runtime:
#   * dosShell: CMD's status in FV_APP_SHELL_RC (rc 0), its output on this
#     shell's stdout, `-C DIR` (a folder with a space; this shell's PWD
#     kept), `--`, no CMD = $SHELL (else $BASH) after "Type EXIT to
#     return..." on stderr; RESULT kept; the TApplication alias DosShell and
#     cmDosShell through the application's HandleEvent;
#   * the descriptors of FV_APP_SHELL_CLOSE: closed in the child only, no
#     other one; what is no number, not open, or 0 to 2 by any spelling;
#   * the refusals (rc 2, nothing run): -C without DIR, two CMDs, DIR not a
#     folder, the shell not found, a TUI owned by another process; -C DIR
#     without CDPATH, a DIR named - (not OLDPWD);
#   * the traps: INT is `:` while the child runs (a SIGINT to this shell from
#     the child: it lives on, the caller's handler does not run, the child's
#     status 130), then put back exactly: none, a handler, ignored ('');
#     QUIT is left alone (bash ignores SIGQUIT itself: a SIGQUIT from the
#     child does not end this shell); in a subshell the parent's inherited
#     INT text stays inactive;
#   * the repaint: the bytes sent after the child are a full repaint (a fresh
#     VT model fed only them equals the buffer); a size changed meanwhile
#     (FV_SCREEN_W / _H, as initVideo would read it): a cmResizeApp through
#     the application's HandleEvent resizes it, the event variables kept;
#   * showMainScreen: ESC[?1049l, the mouse off, the cursor shown, the wait
#     for a key (mouse events and a resize dropped; the key taken, the rest
#     of the queue left; a pending event and a paste kept), ESC[?1049h, the
#     mouse on only when the events were on, a full repaint after it; a
#     resize meanwhile resizes; the end of input ends the wait; rc 1 and
#     nothing sent without an output fd or on a noalt TUI;
#   * PATH='' (no external command): dosShell and showMainScreen;
#   * the caller's shell state (set -eu, pipefail, nocasematch, failglob,
#     nullglob, odd IFS) kept, the same results.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fva_testlib.sh"
fva_init "$(basename "$0" .sh)" "$@"
source "$FVA_TESTS_DIR/../../fv.video/tests/fvv_vt.sh"

kt_test_section "017: DosShell and the main-screen view, headless"

TMP=$FVW_TMP
UNITF=${FVA_UNIT_FILE:-$FVA_TESTS_DIR/../fv.app.sh}
mkdir -p "$TMP/d x" "$TMP/cwd"
DX=$(cd "$TMP/d x" && pwd)
# (a child that ignores -C must not write into the tree: the test's own cwd is scratch)
cd -- "$TMP/cwd" || exit 1
cat > "$TMP/fakesh" <<EOF
#!$BASH
printf '%s|%s' "\$PWD" "\$#" > '$TMP/sh.txt'
exit 5
EOF
chmod +x "$TMP/fakesh"

# osize — REPLY = the bytes in screen.out; since N — REPLY = the bytes past N
osize() { local LC_ALL=C s=''; { IFS= read -r -d '' s || :; } < "$TMP/screen.out"; REPLY=${#s}; }
since() { local LC_ALL=C s=''; { IFS= read -r -d '' s || :; } < "$TMP/screen.out"; REPLY=${s:$1}; }
# fullrep BYTES — rc 0 when BYTES alone repaint the whole screen (a fresh VT of garbage == the buffer)
fullrep() { vt_init "$FV_SCREEN_W" "$FV_SCREEN_H"; vt_feed "$1" && vt_cmp; }
# painted — a headless application, first-painted
painted() { fva_app "$@"; fva_paint; fv.views._showNow; }

kt_test_start "CMD's status in FV_APP_SHELL_RC (rc 0), its output on stdout, RESULT kept"
painted
RESULT=keep
fv.app.dosShell 'printf out; exit 7' > "$TMP/o1"; rc=$?
out=$(<"$TMP/o1")
if [[ $rc == 0 && $FV_APP_SHELL_RC == 7 && $out == out && $RESULT == keep ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc shell=$FV_APP_SHELL_RC out=[$out] RESULT=[$RESULT]"; fi

kt_test_start "the bytes sent after the child are a full repaint (a fresh VT fed only them == the buffer)"
osize; n0=$REPLY
fv.app.dosShell 'exit 0'
since "$n0"
if fullrep "$REPLY"; then kt_test_pass "ok (${#REPLY} bytes)"; else kt_test_fail "${VT_ERR} (${#REPLY} bytes)"; fi

kt_test_start "-C DIR (a space in it): the child runs there, this shell's PWD kept; -- before CMD"
p0=$PWD
fv.app.dosShell -C "$TMP/d x" -- 'pwd > here.txt; exit 3'; rc=$?
got=$(<"$TMP/d x/here.txt")
if [[ $rc == 0 && $FV_APP_SHELL_RC == 3 && $got == "$DX" && $PWD == "$p0" ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc shell=$FV_APP_SHELL_RC got=[$got] want=[$DX] PWD=[$PWD]"; fi

kt_test_start "no CMD: \$SHELL with no argument, in DIR, after 'Type EXIT to return...' on stderr"
rm -f "$TMP/sh.txt"
SHELL=$TMP/fakesh fv.app.dosShell -C "$TMP/d x" 2> "$TMP/e1" < /dev/null; rc=$?
got=$(<"$TMP/sh.txt") err=$(<"$TMP/e1")
if [[ $rc == 0 && $FV_APP_SHELL_RC == 5 && $got == "$DX|0" && $err == 'Type EXIT to return...' ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc shell=$FV_APP_SHELL_RC got=[$got] err=[$err]"; fi

kt_test_start "no CMD and no SHELL: \$BASH (stdin /dev/null: it reads the end and exits 0)"
( unset SHELL; FV_APP_SHELL_RC=x; fv.app.dosShell < /dev/null 2> "$TMP/e2"; printf '%s|%s' "$?" "$FV_APP_SHELL_RC" > "$TMP/r2" )
got=$(<"$TMP/r2") err=$(<"$TMP/e2")
if [[ $got == '0|0' && $err == 'Type EXIT to return...' ]]; then kt_test_pass "ok"; else kt_test_fail "got=[$got] err=[$err]"; fi

kt_test_start "the alias app.DosShell CMD and cmDosShell through the application's HandleEvent (the shell)"
app.DosShell 'exit 9'; a=$FV_APP_SHELL_RC
rm -f "$TMP/sh.txt"
SHELL=$TMP/fakesh
fva_events 'cmd cmDosShell'
fv.drivers.getEvent; fv.views._virt app HandleEvent 2> "$TMP/e3" < /dev/null
fva_noevents
unset SHELL
got=$(<"$TMP/sh.txt")
if [[ $a == 9 && $FV_APP_SHELL_RC == 5 && $got == "$PWD|0" && $FV_EV_WHAT == evNothing ]]; then kt_test_pass "ok"
else kt_test_fail "alias=$a shell=$FV_APP_SHELL_RC got=[$got] what=$FV_EV_WHAT"; fi

kt_test_start "refusals, rc 2 and nothing run: -C without DIR, two CMDs, DIR not a folder, the shell not found, a TUI owned by another process"
FV_APP_SHELL_RC=none
r=''
fv.app.dosShell -C; r+="$?,"
fv.app.dosShell 'exit 1' 'exit 2'; r+="$?,"
fv.app.dosShell -C "$TMP/nosuch" 'exit 1' 2> "$TMP/e4"; r+="$?,"
SHELL=$TMP/nosuch/sh fv.app.dosShell 2>> "$TMP/e4"; r+="$?,"
FV_VIDEO_ON=1 __FV_VI_PID=1 fv.app.dosShell 'exit 1' 2>> "$TMP/e4"; r+="$?"
FV_VIDEO_ON=0
err=$(<"$TMP/e4")
if [[ $r == 2,2,2,2,2 && $FV_APP_SHELL_RC == none && $err == *"'$TMP/nosuch' is not a folder"* && $err == *"'$TMP/nosuch/sh' not found"* \
    && $err == *'the terminal belongs to process 1'* && $err != *'Type EXIT'* ]]; then kt_test_pass "ok"
else kt_test_fail "rcs=$r shell=$FV_APP_SHELL_RC err=[$err]"; fi

kt_test_start "a size changed meanwhile (FV_SCREEN_W / _H as initVideo reads it): a cmResizeApp through the application's HandleEvent (counted), the application resized, a full repaint; the caller's event variables kept"
osize; n0=$REPLY
FV_SCREEN_W=100 FV_SCREEN_H=30
r0=$__FV_VW_RESIZES seen=''
src=$(declare -f fv.app._appEvent); eval "fva_orig_appEvent${src#fv.app._appEvent}"
fv.app._appEvent() { seen+="$FV_EV_COMMAND/$FV_EV_ID/$FV_EV_INFO "; fva_orig_appEvent "$@"; }
fv.drivers.clearEvent; FV_EV_WHAT=evKeyDown FV_EV_KEY=kbF9
fv.app.dosShell 'exit 0'
ev="$FV_EV_WHAT/$FV_EV_KEY/$FV_EV_COMMAND"
src=$(declare -f fva_orig_appEvent); eval "fv.app._appEvent${src#fva_orig_appEvent}"
fva_b app__fvdesktop; b=$REPLY
since "$n0"
if [[ $b == '0 0 100 29' && $seen == 'cmResizeApp/100/30 ' && $__FV_VW_RESIZES == $(( r0 + 1 )) && $ev == evKeyDown/kbF9/ ]] && fullrep "$REPLY"; then kt_test_pass "ok"
else kt_test_fail "desk [$b] seen [$seen] resizes $r0 -> $__FV_VW_RESIZES event [$ev] ${VT_ERR}"; fi
fva_unapp

# fds — CLOSED: the child's status, and which of the three descriptors opened here it has. (Asked by a program,
# not by `: >&N`: bash keeps a copy of a builtin's own stdout in the first free number from 10 on, which is N then)
HAS='exec 2>/dev/null; for n in %s %s %s; do if env true >&$n; then printf 1; else printf 0; fi; done'
fds() {
    local h
    printf -v h "$HAS" "$fa" "$fb" "$fc"
    fv.app.dosShell "$h" > "$TMP/o6"
    CLOSED=$?/$(<"$TMP/o6")
}
exec {fa}>"$TMP/fa" {fb}>"$TMP/fb" {fc}>"$TMP/fc"
kt_test_start "FV_APP_SHELL_CLOSE empty: the child has every descriptor, as before"
fds
if [[ ${#FV_APP_SHELL_CLOSE[@]} == 0 && $CLOSED == 0/111 ]]; then kt_test_pass "ok"; else kt_test_fail "[$CLOSED] keys [${!FV_APP_SHELL_CLOSE[*]}]"; fi
kt_test_start "... its numbers closed in the child, two in one entry and one in another, and only there"
FV_APP_SHELL_CLOSE[one]="$fa $fc"
fds; a=$CLOSED
FV_APP_SHELL_CLOSE[two]=$fb
fds; b=$CLOSED
printf -v r "$HAS" "$fa" "$fb" "$fc"
r=$(eval "$r")
if [[ $a == 0/010 && $b == 0/000 && $r == 111 ]]; then kt_test_pass "ok"; else kt_test_fail "one [$a] both [$b] here [$r]"; fi
kt_test_start "... what is no number, what is not open, 0 to 2 (also as 01 and 2^32 + 1): passed over, nothing said, the child's stdout there"
touch "$TMP/cwd/7"
FV_APP_SHELL_CLOSE=([a]='' [b]='x -1 $(touch hit) * ?' [c]="0 1 2 01 002 4294967297 4294967298" [d]="$(( fc + 1 )) $(( fc + 2 )) $(( fc + 90 ))"$'\n'"$fa")
IFS=0123456789 fds 2> "$TMP/e6"
err=$(<"$TMP/e6")
fv.app.dosShell "printf said >&2" 2> "$TMP/e6"
err+=$(<"$TMP/e6")
if [[ $CLOSED == 0/011 && $err == said && ! -e $TMP/cwd/hit ]]; then kt_test_pass "ok"; else kt_test_fail "[$CLOSED] err [$err]"; fi
rm -f "$TMP/cwd/7"
FV_APP_SHELL_CLOSE=()
exec {fa}>&- {fb}>&- {fc}>&-

kt_test_start "-C DIR: CDPATH not used; a DIR named - is that folder (not OLDPWD); a folder only CDPATH finds is refused (rc 2)"
mkdir -p "$TMP/cwd/-" "$TMP/cwd/sub" "$TMP/cdp/sub" "$TMP/cdp/only"
CW=$(cd "$TMP/cwd" && pwd)
r=''
OLDPWD=$TMP/cdp fv.app.dosShell -C - 'pwd' > "$TMP/o5"; r+="$?/$FV_APP_SHELL_RC,"
CDPATH=$TMP/cdp fv.app.dosShell -C sub 'pwd' >> "$TMP/o5"; r+="$?/$FV_APP_SHELL_RC,"
CDPATH=$TMP/cdp fv.app.dosShell -C only 'pwd' >> "$TMP/o5" 2> "$TMP/e5"; r+="$?"
got=$(<"$TMP/o5") err=$(<"$TMP/e5")
if [[ $r == 0/0,0/0,2 && $got == "$CW/-"$'\n'"$CW/sub" && $err == *"'only' is not a folder"* ]]; then kt_test_pass "ok"
else kt_test_fail "rcs=$r out=[$got] want [$CW/-|$CW/sub] err=[$err]"; fi

# ---- the traps (a child bash: signals) ----
TRAPRUN="
source '$FVA_TESTS_DIR/fva_testlib.sh'
if [[ -n \${FVA_UNIT_FILE-} ]]; then source '$FVA_TESTS_DIR/../../../kbool.sh'; fi
source '$UNITF'
FVW_TMP='$TMP'
fva_app
"
# (a test runner that starts this file with `&` hands it SIGINT / SIGQUIT
# ignored, which no bash can undo: GNU env --default-signal gives the child
# bash the defaults; without it the SIGQUIT case is skipped)
DEF=()
if env --default-signal=INT,QUIT true 2>/dev/null; then DEF=(env '--default-signal=INT,QUIT'); fi
# trapcase SETUP CMD — in a child bash: SETUP, the traps, dosShell CMD, the
# traps again; OUT = 'BEFORE#rc|shell|alive#AFTER' (and what the handlers printed)
trapcase() {
    OUT=$(DCMD=$2 ${DEF[@]+"${DEF[@]}"} "$BASH" -c "$TRAPRUN
$1
printf '%s#' \"\$(trap -p INT QUIT)\"
fv.app.dosShell \"\$DCMD\"
printf '%s|%s|alive#' \"\$?\" \"\$FV_APP_SHELL_RC\"
printf '%s' \"\$(trap -p INT QUIT)\"" 2>&1 < /dev/null)
}
for setup in '' "trap 'printf H' INT" "trap '' INT" "trap 'printf Q' QUIT" "trap 'printf H' INT; trap '' QUIT"; do
    kt_test_start "the INT trap put back exactly, QUIT untouched; a SIGINT from the child while it runs: this shell lives, the handler does not run, the child 130 (setup: ${setup:-none})"
    trapcase "$setup" 'kill -INT $PPID; kill -INT $$; sleep 2'
    before=${OUT%%#*} after=${OUT##*#} mid=${OUT#*#} mid=${mid%#*}
    if [[ $before == "$after" && $mid == '0|130|alive' ]]; then kt_test_pass "ok"; else kt_test_fail "[$OUT]"; fi
done
kt_test_start "a SIGQUIT from the child while it runs: this shell lives (bash ignores SIGQUIT; no trap of ours), the child's status kept"
if (( ! ${#DEF[@]} )); then kt_test_pass "SKIP: ENV: no env --default-signal (SIGQUIT may be ignored from the start)"
else
    trapcase '' 'kill -QUIT $PPID; exit 4'
    if [[ $OUT == '#0|4|alive#' ]]; then kt_test_pass "ok"; else kt_test_fail "[$OUT]"; fi
fi
kt_test_start "in a subshell: the parent's INT trap text (inherited, not active there) stays inactive after dosShell: a SIGINT ends the subshell"
if (( ! ${#DEF[@]} )); then kt_test_pass "SKIP: ENV: no env --default-signal (SIGINT may be ignored from the start)"
else
    OUT=$("${DEF[@]}" "$BASH" -c "$TRAPRUN
trap 'echo PARENT' INT
( fv.app.dosShell 'exit 0'; printf '[%s]' \"\$(trap -p INT)\"; kill -INT \$BASHPID; echo survived )
echo \" rc=\$?\"" 2>&1 < /dev/null)
    if [[ $OUT == '[] rc=130' ]]; then kt_test_pass "ok"; else kt_test_fail "[$OUT]"; fi
fi

# ---- showMainScreen ----
# (what the view sends first: the main screen, the mouse off, the cursor shown)
VOFF=$'\e[?1049l\e[?1006l\e[?1003l\e[?1002l\e[?1000l\e[?25h'
kt_test_start "showMainScreen: ESC[?1049l, the mouse off, the cursor shown; only a key ends it (moves, releases, the wheel, a press dropped), taken; ESC[?1049h (no mouse on: the headless application's events are off), then a full repaint with the cursor sent again; the rest of the queue left; RESULT kept"
painted
osize; n0=$REPLY
fva_events 'nothing' 'moveup 1 1' 'up 1 1' 'wheel 1 1' 'down 3 3' 'key kbDown' 'key kbUp'
RESULT=keep
fv.app.showMainScreen; rc=$?
since "$n0"; s=$REPLY
rest=$s
if [[ $s == "$VOFF"$'\e[?1049h'* ]]; then rest=${s#"$VOFF"$'\e[?1049h'}; fi
if [[ $rc == 0 && $s == "$VOFF"$'\e[?1049h'* && $rest != $'\e[?1000h'* && $rest == *$'\e[?25'[hl]* && ${#FVA_Q[@]} == 1 && ${FVA_Q[0]} == 'key kbUp' \
    && $RESULT == keep && $FV_EV_WHAT == evNothing && ${#__FV_DR_PEND[@]} == 0 ]] && fullrep "$rest"; then kt_test_pass "ok"
else kt_test_fail "rc=$rc start=$(printf %q "${s:0:60}") left=[${FVA_Q[*]}] RESULT=[$RESULT] what=$FV_EV_WHAT pend=${#__FV_DR_PEND[@]} ${VT_ERR}"; fi

kt_test_start "showMainScreen: the events on (the application's Init turned them on): the mouse on again right after ESC[?1049h"
osize; n0=$REPLY
fva_events 'key kbEnter'
__FV_AP_EVENTS=1
fv.app.showMainScreen
__FV_AP_EVENTS=0
since "$n0"
if [[ $REPLY == "$VOFF"$'\e[?1049h\e[?1000h\e[?1002h\e[?1006h'* ]]; then kt_test_pass "ok"; else kt_test_fail "$(printf %q "${REPLY:0:90}")"; fi

kt_test_start "showMainScreen: a pending event (putEvent) kept, a pending key too (it does not end the view); a paste read meanwhile kept when the slot was free (the pending one first)"
fv.drivers.clearEvent; FV_EV_WHAT=evCommand FV_EV_COMMAND=cmMine FV_EV_INFO=7; fv.drivers.putEvent
fva_events 'cmd cmPasteText abc' 'key kbEnter'
fv.app.showMainScreen
a="${__FV_DR_PEND[0]-}/${__FV_DR_PEND[3]-}/${__FV_DR_PEND[5]-}/${#FVA_Q[@]}"
__FV_DR_PEND=()
fva_events 'resize 80 25' 'cmd cmPasteText abc' 'cmd cmPasteText def' 'key kbEnter'
fv.app.showMainScreen
b="${__FV_DR_PEND[0]-}/${__FV_DR_PEND[3]-}/${__FV_DR_PEND[5]-}/${#FVA_Q[@]}"
__FV_DR_PEND=()
# (a pending key is not the key that ends the view)
fv.drivers.clearEvent; FV_EV_WHAT=evKeyDown FV_EV_KEY=kbF5; fv.drivers.putEvent
fva_events 'key kbEnter'
fv.app.showMainScreen
c="${__FV_DR_PEND[0]-}/${__FV_DR_PEND[1]-}/${#FVA_Q[@]}"
__FV_DR_PEND=()
if [[ $a == evCommand/cmMine/7/0 && $b == evCommand/cmPasteText/abc/0 && $c == evKeyDown/kbF5/0 ]]; then kt_test_pass "ok"
else kt_test_fail "pending kept [$a] paste kept [$b] pending key [$c]"; fi

kt_test_start "showMainScreen: a resize while the main screen shows: after the key a cmResizeApp through the application's HandleEvent (counted), the application resized, a full repaint"
osize; n0=$REPLY
r0=$__FV_VW_RESIZES seen=''
src=$(declare -f fv.app._appEvent); eval "fva_orig_appEvent${src#fv.app._appEvent}"
fv.app._appEvent() { seen+="$FV_EV_COMMAND/$FV_EV_ID/$FV_EV_INFO "; fva_orig_appEvent "$@"; }
fva_events 'resize 100 30' 'key kbEnter'
fv.app.showMainScreen
src=$(declare -f fva_orig_appEvent); eval "fv.app._appEvent${src#fva_orig_appEvent}"
fva_b app__fvdesktop; b=$REPLY
since "$n0"; s=${REPLY#"$VOFF"$'\e[?1049h'}
if [[ $b == '0 0 100 29' && $seen == 'cmResizeApp/100/30 ' && $__FV_VW_RESIZES == $(( r0 + 1 )) ]] && fullrep "$s"; then kt_test_pass "ok"
else kt_test_fail "desk [$b] seen [$seen] resizes $r0 -> $__FV_VW_RESIZES ${VT_ERR}"; fi

kt_test_start "showMainScreen: the end of input ends the wait (both sequences sent, rc 0)"
osize; n0=$REPLY
fva_events
fv.app.showMainScreen; rc=$?
since "$n0"
if [[ $rc == 0 && $REPLY == "$VOFF"$'\e[?1049h'* ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$rc $(printf %q "${REPLY:0:60}")"; fi

kt_test_start "showMainScreen: rc 1, nothing sent, nothing read: no output fd; a TUI on the main screen (noalt)"
osize; n0=$REPLY
fva_events 'key kbEnter'
r=''
FV_VIDEO_OUT_FD='' FV_TTY_FD='' fv.app.showMainScreen; r+="$?,"
FV_VIDEO_ON=1 __FV_VI_ALT=0 fv.app.showMainScreen; r+="$?"
FV_VIDEO_ON=0 __FV_VI_ALT=1
osize
if [[ $r == 1,1 && $REPLY == "$n0" && ${#FVA_Q[@]} == 1 ]]; then kt_test_pass "ok"; else kt_test_fail "rcs=$r bytes $n0 -> $REPLY left=${#FVA_Q[@]}"; fi
fva_unapp

kt_test_start "PATH='': dosShell (CMD and the shell) and showMainScreen run, nothing 'not found'"
out=$( {
    painted
    SHELL=$TMP/fakesh
    PATH=''
    fv.app.dosShell 'exit 6'; r="$?/$FV_APP_SHELL_RC"
    fv.app.dosShell < /dev/null; r+=",$?/$FV_APP_SHELL_RC"
    fva_events 'key kbDown'
    fv.app.showMainScreen; r+=",$?"
    fva_unapp
    printf '%s' "$r"
} 2>&1 )
if [[ $out == 'Type EXIT to return...'$'\n''0/6,0/5,0' ]]; then kt_test_pass "ok"; else kt_test_fail "[$out]"; fi

kt_test_start "the caller's shell state kept (set -eu, pipefail, nocasematch, failglob, nullglob, extglob, odd IFS), the same results"
STATE='printf "%s|" "$(shopt -p nocasematch failglob nullglob extglob)" "$-" "${IFS@Q}"'
OUT=$("$BASH" -c "$TRAPRUN
fva_paint
shopt -s nocasematch failglob nullglob extglob; set -eu -o pipefail; IFS='0123456789-x'
$STATE; printf '#'
fv.app.dosShell -C '$TMP/d x' 'exit 3'; r=\$FV_APP_SHELL_RC
fva_events 'key kbDown'
fv.app.showMainScreen; r+=\",\$?\"
fv.app.dosShell 'exit 0'; r+=\",\$FV_APP_SHELL_RC\"
printf '%s#' \"\$r\"
$STATE" 2>&1 < /dev/null)
before=${OUT%%#*} after=${OUT##*#} mid=${OUT#*#} mid=${mid%#*}
if [[ $mid == '3,0,0' && -n $before && $before == "$after" ]]; then kt_test_pass "ok"; else kt_test_fail "[$OUT]"; fi

kt_test_log "017_DosShell.sh completed"
