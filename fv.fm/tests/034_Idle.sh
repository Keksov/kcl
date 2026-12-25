#!/usr/bin/env bash
# 034_Idle.sh - the idle rule (fv.fm._appRead, fv.fm._appIdle), headless.
# The event source is a script: fv.drivers.getEvent is replaced, each call is
# one read, the wait it was given is recorded (`-` none: fv.drivers' 0.05 s),
# so ticks are counted and no time is measured. After the signal tests' real
# reads, on a FIFO held open with nothing in it:
#   * quiet: the 21st read in a row without an event waits 0.25 s; a key
#     brings the short wait back;
#   * a resize, handled by the read or pending before it, brings it back too;
#   * a caller's own wait, FV_IDLE_TIMEOUT, a running job: never the long one;
#   * the status line's Update: once after an event, not in a quiet tick;
#     the key bar follows a command disabled or enabled while quiet;
#   * a signal and a key while quiet end the read at once (the quiet wait
#     set to 30 s there: kfm ends long before it).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
FIX=$TMP/fix
fm_mk "$FIX" a b c
fm_keys "$TMP/none.keys"

eval "t_ge_$(declare -f fv.drivers.getEvent)"
eval "t_up_$(declare -f fv.menus._update)"
fv.menus._update() { UPD=$(( UPD + 1 )); t_up_fv.menus._update "$@"; }

# the script's steps (one read each, `idle N` N reads):
#   idle N   nothing came        key K     the key K
#   resize   the WINCH flag set, then the real read (a resize event)
#   flag     nothing came, the WINCH flag set before the next read
#   run CMD  CMD, then nothing came
#   quit     cmQuit
fv.drivers.getEvent() {
    if (( $# )); then WAITS+=("$1"); else WAITS+=(-); fi
    local s a
    if (( IDLE )); then IDLE=$(( IDLE - 1 )); s=none
    else s=${STEPS[SI]-quit} SI=$(( SI + 1 )); fi
    a=${s#* }
    case ${s%% *} in
        idle) IDLE=$(( a - 1 )) ;;
        key) fv.drivers.clearEvent; FV_EV_WHAT=evKeyDown FV_EV_KEY=$a FV_EV_CHAR='' RESULT=evKeyDown; return 0 ;;
        resize) FV_VIDEO_RESIZED=1; t_ge_fv.drivers.getEvent "$@"; return ;;
        flag) FV_VIDEO_RESIZED=1 ;;
        run) eval "$a" ;;
        quit) fv.drivers.clearEvent; FV_EV_WHAT=evCommand FV_EV_COMMAND=cmQuit RESULT=evCommand; return 0 ;;
    esac
    fv.drivers.clearEvent
    FV_EV_WHAT=evNothing RESULT=evNothing
}

# script STEP... — a headless session over the steps; WL the waits run-length
# (`-*20 0.25*5`), UPD the status line's Updates, FM_GRID the last screen, RC
script() {
    STEPS=("$@") SI=0 IDLE=0 WAITS=() UPD=0 FV_VIDEO_RESIZED=0
    fv.fm.main --fv-headless --fv-keys "$TMP/none.keys" --fv-out "$TMP/fm.out" "$FIX" 2>"$TMP/fm.err"
    RC=$?
    ERR=$(<"$TMP/fm.err")
    fm_screen "$TMP/fm.out" 80 24
    local w p='' n=0
    WL=''
    for w in "${WAITS[@]}" ''; do
        if [[ $w == "$p" ]]; then n=$(( n + 1 )); continue; fi
        if (( n )); then WL+="${WL:+ }$p*$n"; fi
        p=$w n=1
    done
}
want() {   # NAME WANT-WAITS
    kt_test_start "$1"
    if [[ $RC == 0 && -z $ERR && $WL == "$2" ]]; then kt_test_pass ok; else kt_test_fail "rc $RC [$ERR] waits [$WL] want [$2]"; fi
}

kt_test_section "034: the wait"
script 'idle 30' 'key kbDown' 'idle 25' quit
want "20 reads of 0.05 s, then 0.25 s (the key's read too); after the key 20 short ones again" '-*20 0.25*11 -*20 0.25*6'
kt_test_start "the status line's Update: in the first idle tick and in the first after the key, in no other"
if [[ $UPD == 2 ]]; then kt_test_pass ok; else kt_test_fail "$UPD Updates"; fi

COLUMNS=60 LINES=16
script 'idle 30' resize 'idle 25' quit
want "a resize seen by a quiet read: the short wait again, 20 reads" '-*20 0.25*11 -*20 0.25*6'
kt_test_start "it was handled: the key bar on the new last row, 60 wide; the status line updated after it"
if [[ ${FM_ROW[15]:0:60} == *1Help*8Delete* && $UPD == 2 ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[15]:0:60}] $UPD"; fi

script 'idle 29' flag resize 'idle 23' quit
want "a resize pending when a quiet read starts: that read is short, and 20 after it" '-*20 0.25*10 -*21 0.25*4'
unset COLUMNS LINES

script 'idle 30' 'run fv.fm._appRead "$__FV_FM_APP" 0.01' 'idle 1' quit
want "a caller's own wait is kept in a quiet kfm" '-*20 0.25*11 0.01*1 0.25*1'

FV_IDLE_TIMEOUT=0.02
script 'idle 30' quit
unset FV_IDLE_TIMEOUT
want "FV_IDLE_TIMEOUT set: never the long wait" '-*31'

script 'idle 30' 'run __FV_FM_JR[st]=run' 'idle 3' 'run __FV_FM_JR[st]=idle' quit
want "a running job: the short wait" '-*20 0.25*11 -*4 0.25*1'

script 'idle 30' 'run __FV_FM_JR[st]=run; UPD=0' 'idle 3' 'run __FV_FM_JR[st]=idle' quit
kt_test_start "a running job: the status line updated in every idle tick"
if [[ $UPD == 4 ]]; then kt_test_pass ok; else kt_test_fail "$UPD Updates"; fi

kt_test_section "034: the key bar while quiet"
script 'idle 30' quit
g0=$FM_GRID
script 'idle 30' 'run fv.views.disableCommands cmFmCopy' 'idle 3' quit
g1=$FM_GRID
kt_test_start "a command disabled in a quiet kfm: the key bar shows it"
if [[ $RC == 0 && -z $ERR && $g1 != "$g0" ]]; then kt_test_pass ok; else kt_test_fail "rc $RC [$ERR] the screen did not change"; fi
script 'idle 30' 'run fv.views.disableCommands cmFmCopy' 'idle 30' 'run fv.views.enableCommands cmFmCopy' 'idle 3' quit
kt_test_start "and enabled again while quiet: the key bar as at the start"
if [[ $RC == 0 && -z $ERR && $FM_GRID == "$g0" ]]; then kt_test_pass ok; else kt_test_fail "rc $RC [$ERR] the screen differs"; fi

kt_test_section "034: a quiet read ends at once"
# child.sh UNIT DIR FIFO MARK OUT KBOOL — kfm headless reading a FIFO (held open by
# itself, so the reads wait), the quiet wait 30 s; MARK gets the pid when a
# read with that wait starts
cat > "$TMP/child.sh" <<'EOS'
source "$6" || exit 9   # (kbool.sh first: a mutant copy of the unit cannot find it)
source "$1" || exit 9
DIR=$2 FIFO=$3 MARK=$4 OUT=$5 __FV_FM_TQ=30
mkfifo "$FIFO" || exit 9
exec {k}<>"$FIFO"
eval "t_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ ${1-} == 30 ]]; then printf '%s\n' "$BASHPID" > "$MARK.tmp" && mv "$MARK.tmp" "$MARK"; fi
    FV_KEY_FD=$k   # (the main's local: the reads are real, on the FIFO)
    t_fv.drivers.getEvent "$@"
}
fv.fm.main --fv-headless --fv-keys /dev/null --fv-out "$OUT" "$DIR"
EOS

# quiet HOW — the child started, waited for until it is in a 30 s read, then
# HOW: term (SIGTERM) or key (F10's bytes into the FIFO); QRC its status,
# QS the seconds from HOW to its end
quiet() {
    rm -f "$TMP/fifo" "$TMP/mark"
    KBOOL_IMAGE=off "$BASH" "$TMP/child.sh" "$FM_UNIT" "$FIX" "$TMP/fifo" "$TMP/mark" "$TMP/q.out" "$FM_KBOOL" </dev/null 2>"$TMP/q.err" &
    local job=$! end=$(( SECONDS + 45 )) pid='' t
    while [[ ! -s $TMP/mark ]] && (( SECONDS < end )); do sleep 0.1; done
    if [[ -s $TMP/mark ]]; then read -r pid < "$TMP/mark"; sleep 0.5; fi
    t=$SECONDS
    if [[ -n $pid ]]; then
        if [[ $1 == term ]]; then kill -TERM "$pid"; else printf '\e[21~' > "$TMP/fifo"; fi
    fi
    # (no `timeout` on macOS: ended here when it has not ended by itself)
    while kill -0 "$job" 2>/dev/null && (( SECONDS < end + 20 )); do sleep 0.1; done
    kill -KILL "$job" 2>/dev/null
    wait "$job"
    QRC=$? QS=$(( SECONDS - t ))
    if [[ -z $pid ]]; then QRC="$QRC, never quiet"; fi
}
quiet term
kt_test_start "SIGTERM into a quiet read: 143, at once (the read would have gone on for 30 s)"
if [[ $QRC == 143 ]] && (( QS < 15 )); then kt_test_pass ok; else kt_test_fail "rc $QRC after ${QS} s [$(<"$TMP/q.err")]"; fi
quiet key
kt_test_start "F10 into a quiet read: rc 0, at once"
if [[ $QRC == 0 ]] && (( QS < 15 )); then kt_test_pass ok; else kt_test_fail "rc $QRC after ${QS} s [$(<"$TMP/q.err")]"; fi

kt_test_log "034_Idle.sh completed"
