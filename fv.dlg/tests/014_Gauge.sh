#!/usr/bin/env bash
# 014_Gauge.sh - --gauge TEXT H W [PERCENT] (stage 4d, design §4.3 / §5.1,
# R7): the percentages read from stdin while the dialog runs.
#   * the protocol (fv.dlg._gLine, line by line): a number line sets the
#     percentage (blanks around it, leading zeros), clamped 0..100 (250 ->
#     100, -5 -> 0, +5 -> 5); garbage lines ignored ("12abc", "", "4 2"); CRLF; an
#     XXX block: its next line the percentage, the lines up to the closing
#     XXX the new prompt (newline-joined, `\n` escapes applied), taken at
#     the closing XXX; a block whose percentage line is not a number keeps
#     the percentage; PERCENT on the command line clamped; not an integer
#     refused;
#   * headless runs (the real event loop, stdin a process substitution):
#     the keyboard read paces Idle (keys from a pipe that stays open: Idle
#     polls stdin), a writer that flushes `4` and later `2\n` gives 42 (no
#     lost digit, no 4 shown), CRLF lines, the end of stdin -> rc 0 cmOK,
#     nothing printed, RESULT ''; the keyboard's end of input (a key file
#     that ran out) does not end a gauge: stdin read to its end, rc 0;
#     Esc during a slow writer -> 255 at once (the dialog stays responsive
#     while stdin is idle); redraw only on change (the same percentage
#     three times: one meter redraw; the same prompt again: no text
#     redraw); a held key (events faster than the idle timeout: Idle does
#     not run) still moves the meter (TDlgApp.GetEvent polls after an
#     event, at most every 0.1 s); a flood of lines read in time-budgeted
#     slices (Esc still answers at once); the keys from stdin's own pipe
#     (--fv-keys /dev/stdin) refused; every writer / key process ended
#     with the test;
#   * how stdin is read: the split read (bash < 5.3, forced on every bash
#     by __FV_DL_NSPLIT 1) — writes that split lines anywhere give only
#     whole lines (no 1, 2, 102, XXX50 shown), the last one without LF at
#     the end, with the keys open and without; a flood read in budgeted
#     polls with whole lines kept for the next one; a line over 4096
#     dropped even when it came whole; Idle's poll reads a short line a
#     byte at a time (no slice wait); stdin a regular file: read untimed
#     (in=file), with and without keys;
#   * the screen: the box, the prompt from cell 2 of row 1, the meter on
#     the row above the bottom frame (████░░░ 42%), the meter in the static
#     text's colour, --fv-ascii (#:), the auto size (40 wide at least), a
#     resize lays it out again (the meter follows);
#   * stdin a terminal (the _isTerm seam; the real pty in the last section):
#     255 and one line before any screen change (no frame written); stdin
#     closed: 255; the host application: refused; a session: works;
#     --no-tty=default without a terminal: stdin read to its end, rc 0;
#   * a readonly LC_ALL (C, C.UTF-8; RA-1): the gauge reads in both read
#     modes, a msgbox answers Enter, an inputbox gives back a UTF-8 answer,
#     no 'readonly variable' line from the units;
#   * the command bin/fvdlg in a pipeline: `printf ... | fvdlg --gauge`;
#   * on a real pty (MSYS2 / Cygwin / Linux; util-linux script(1), ENV
#     elsewhere): stdin the terminal -> 255 + one line and nothing sent to
#     the terminal; stdin a pipe -> the gauge drawn, rc 0, the terminal
#     restored; Ctrl+C during a gauge -> 130, restored, no process left.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FVDL_TESTS_DIR/../../.." && pwd)"
CMD=$ROOT/bin/fvdlg

# ---- the protocol, line by line --------------------------------------------------
# lines LINE... -> REPLY = "pct|text|blk" after feeding the lines to a fresh
# gauge state (percentage 0, prompt P)
lines() {
    local l
    __FV_DL_G=([pct]=0 [spct]=0 [text]=P [ntext]=0 [blk]=0 [bpct]='' [btxt]='' [bn]=0)
    local -A __fvl_o=()
    for l; do fv.dlg._gLine "$l"; done
    REPLY="${__FV_DL_G[pct]}|${__FV_DL_G[text]}|${__FV_DL_G[blk]}"
}
pl() {
    local title=$1 want=$2
    shift 2
    lines "$@"
    kt_test_start "protocol: $title"
    if [[ $REPLY == "$want" ]]; then kt_test_pass "$REPLY"; else kt_test_fail "got [$REPLY] want [$want]"; fi
}

kt_test_section "014: the protocol"
pl "a number line" '42|P|0' 42
pl "the last number wins" '70|P|0' 10 40 70
pl "blanks and a tab around, leading zeros" '7|P|0' $' \t007  '
pl "more than 100 -> 100, many digits too" '100|P|0' 250
pl "a long number -> 100" '100|P|0' 000000000000000000099999999999
pl "a negative number -> 0" '0|P|0' 50 -5
pl "garbage ignored (12abc, empty, '4 2', 1.5, +, -)" '30|P|0' 30 12abc '' '4 2' 1.5 + -
pl "a leading '+' taken (whiptail and dialog take +5)" '5|P|0' 30 +5
pl "CRLF: the CR dropped" '55|P|0' $'55\r'
pl "XXX block: percentage and a two-line prompt, \\n escapes" $'60|Copying a\nb\nc|0' XXX 60 'Copying a\nb' c XXX
pl "XXX with CRLF lines" $'61|new|0' $'XXX\r' $'61\r' $'new\r' $'XXX\r'
pl "XXX block, the percentage line not a number: kept" '20|T2|0' 20 XXX abc T2 XXX
pl "XXX block, an empty prompt" '33||0' XXX 33 XXX
pl "an XXX prefix line is a marker (dialog's rule)" '44|T|0' 'XXXstart' 44 T 'XXX end'
pl "an open block changes nothing yet" '10|P|2' 10 XXX 90 'half'
pl "lower-case xxx is garbage" '10|P|0' 10 xxx 90x

kt_test_start "PERCENT on the command line: parsed, not an integer refused (255, one line)"
fvdl_parse --gauge t 0 0 42; p1=$REPLY
fvdl_parse --gauge t 0 0; p2=$REPLY
fvdl_parse --gauge t 0 0 4x; p3=$REPLY
fvdl_parse --gauge t 0 0 -7; p4=$REPLY
if [[ $p1 == '0|gauge|t|0|0|42||' && $p2 == '0|gauge|t|0|0||' && $p3 == "1|PERCENT must be an integer (got '4x')" && $p4 == '0|gauge|t|0|0|-7||' ]]; then kt_test_pass ok
else kt_test_fail "[$p1] [$p2] [$p3] [$p4]"; fi

# ---- headless runs ----------------------------------------------------------------
# grun KEYS WRITER ARG... — fv.dlg.run --fv-headless --fv-out $TMP/g.out ARG...
# with stdin from the function WRITER (a process substitution) and the keys
# from the function KEYS (a process substitution; '' = no --fv-keys: the
# keyboard's input ends at once). G_RC G_CMD G_RES G_ERR G_PCT G_POLLS
# G_SHOWS G_TSHOWS G_MS (the call's time), G_LEFT (a writer / key process
# still alive after the call and a wait: named)
grun() {
    local kf=$1 wf=$2 t0 p i
    shift 2
    rm -f "$TMP/kp" "$TMP/sp"
    : > "$TMP/g.out"
    t0=$EPOCHREALTIME
    if [[ -n $kf ]]; then
        fv.dlg.run --fv-headless --fv-out "$TMP/g.out" --fv-keys <(printf '%s' "$BASHPID" > "$TMP/kp"; "$kf" 2>/dev/null) "$@" \
            < <(printf '%s' "$BASHPID" > "$TMP/sp"; "$wf" 2>/dev/null) 2>"$TMP/g.err"
    else
        fv.dlg.run --fv-headless --fv-out "$TMP/g.out" "$@" < <(printf '%s' "$BASHPID" > "$TMP/sp"; "$wf" 2>/dev/null) 2>"$TMP/g.err"
    fi
    G_RC=$? G_CMD=$FV_DLG_CMD G_RES=$RESULT
    G_MS=$(( (${EPOCHREALTIME/[.,]/} - ${t0/[.,]/}) / 1000 ))
    G_ERR=$(<"$TMP/g.err")
    G_PCT=${__FV_DL_G[pct]-} G_POLLS=${__FV_DL_G[polls]-} G_SHOWS=${__FV_DL_G[shows]-} G_TSHOWS=${__FV_DL_G[tshows]-}
    G_EPOLLS=${__FV_DL_G[epolls]-}
    G_LEFT=''
    for p in kp sp; do
        [[ -s $TMP/$p ]] || continue
        p=$(<"$TMP/$p")
        for (( i = 0; i < 100; i++ )); do kill -0 "$p" 2>/dev/null || break; sleep 0.05; done
        if kill -0 "$p" 2>/dev/null; then G_LEFT+="$p "; kill -KILL "$p" 2>/dev/null; fi
    done
    __FV_VW_EOF=0
}
# pcts -> REPLY = the meter percentages the frame file shows, in order
pcts() {
    local LC_ALL=C s r=''
    s=$(<"$TMP/g.out")
    while [[ $s =~ \ ([\ 0-9][\ 0-9][0-9])%(.*) ]]; do r+="${BASH_REMATCH[1]// /} "; s=${BASH_REMATCH[2]}; done
    REPLY=$r
}
k_open() { sleep 2.5; }
k_esc() { sleep 0.6; printf '\033'; }
w_42() { printf '10\n'; sleep 0.3; printf 4; sleep 0.4; printf '2\n'; sleep 0.3; }
w_crlf() { printf '15\r\n'; sleep 0.2; printf 'XXX\r\n65\r\nCRLF text\r\nXXX\r\n'; sleep 0.2; }
w_slow() { printf '30\n'; sleep 1.4; printf '90\n'; }
w_same() { printf '42\n'; sleep 0.2; printf '42\n'; sleep 0.2; printf ' 42\n'; sleep 0.2; printf 'XXX\n42\nGo\nXXX\n'; sleep 0.2; }
w_fast() { printf '5\n'; printf 4; sleep 0.3; printf '7\n80\n'; }
w_end() { printf '25\n'; }
k_hold() { local s; printf -v s '%30000s' ''; printf '%s' "${s// /x}" 2>/dev/null; sleep 2.5; }
w_held() { printf '10\n'; sleep 0.3; printf '60\n'; sleep 0.4; }
w_flood() { local i s=''; for (( i = 0; i < 20000; i++ )); do s+="$(( i % 101 ))"$'\n'; done; printf '%s' "$s"; sleep 0.5; }
k_esc3() { sleep 0.3; printf '\033'; }

kt_test_section "014: headless runs"
grun k_open w_42 --gauge 'Copying...' 0 0
pcts; p=$REPLY
kt_test_start "Idle polls stdin while the keys stay open; '4' then later '2\\n' gives 42 (no 4 shown); the end of stdin: rc 0 cmOK, RESULT '', nothing printed"
if [[ $G_RC == 0 && $G_CMD == cmOK && -z $G_RES && -z $G_ERR && $G_PCT == 42 && ( $p == '0 10 42 ' || $p == '0 42 ' ) && $G_POLLS -gt 5 && -z $G_LEFT ]]; then kt_test_pass "frames: $p polls $G_POLLS, ${G_MS} ms"
else kt_test_fail "rc $G_RC $G_CMD [$G_RES] err [$G_ERR] pct $G_PCT frames [$p] polls $G_POLLS left [$G_LEFT]"; fi

kt_test_start "the gauge ends at stdin's end, not at the keys' (it returned before the key pipe closed)"
if (( G_MS < 2300 )); then kt_test_pass "${G_MS} ms"; else kt_test_fail "${G_MS} ms (the key pipe stays open 2.5 s)"; fi

grun k_open w_crlf --gauge 'Start' 8 50 5
pcts; p=$REPLY
kt_test_start "CRLF lines and an XXX block with CRLF: 15, then 65 and the new prompt"
if [[ $G_RC == 0 && $G_PCT == 65 && ( $p == '5 15 65 ' || $p == '5 65 ' ) && ${__FV_DL_G[text]} == 'CRLF text' && $G_TSHOWS == 1 && -z $G_LEFT ]]; then kt_test_pass "frames: $p"
else kt_test_fail "rc $G_RC pct $G_PCT frames [$p] text [${__FV_DL_G[text]}] tshows $G_TSHOWS left [$G_LEFT]"; fi

grun '' w_fast --gauge 'No keys' 0 0
pcts; p=$REPLY
kt_test_start "the keyboard's end of input (no key file) does not end a gauge: stdin read to its end (partial line kept), rc 0 cmOK"
if [[ $G_RC == 0 && $G_CMD == cmOK && $G_PCT == 80 && $p == *' 80 ' && $p != *' 4 '* && $p != *' 47 '* && -z $G_ERR && -z $G_LEFT ]]; then kt_test_pass "frames: $p"
else kt_test_fail "rc $G_RC $G_CMD pct $G_PCT frames [$p] err [$G_ERR] left [$G_LEFT]"; fi

grun k_esc w_slow --gauge 'Slow' 0 0
kt_test_start "Esc during a slow writer: 255 at once (the dialog stays responsive while stdin is idle), 30 shown, the writer ended"
if [[ $G_RC == 255 && $G_CMD == cmCancel && $G_PCT == 30 && -z $G_ERR && -z $G_LEFT ]] && (( G_MS < 1300 )); then kt_test_pass "${G_MS} ms"
else kt_test_fail "rc $G_RC $G_CMD pct $G_PCT ${G_MS} ms err [$G_ERR] left [$G_LEFT]"; fi

grun k_open w_same --gauge 'Go' 0 0
kt_test_start "redraw only on change: 42 three times (separate polls) -> one meter redraw; the same prompt again -> no text redraw"
if [[ $G_RC == 0 && $G_SHOWS == 1 && $G_TSHOWS == 0 && $G_POLLS -gt 3 && -z $G_LEFT ]]; then kt_test_pass "shows $G_SHOWS tshows $G_TSHOWS polls $G_POLLS"
else kt_test_fail "rc $G_RC shows $G_SHOWS tshows $G_TSHOWS polls $G_POLLS left [$G_LEFT]"; fi

kt_test_start "an idle gauge polls at the keyboard read's pace (FV_IDLE_TIMEOUT 0.05 s): about 20 polls a second, not a busy loop"
grun k_open w_slow --gauge 'Pace' 0 0
# (1.4 s of idle stdin: ~28 polls at 0.05 s; a busy loop would make thousands)
if [[ $G_RC == 0 ]] && (( G_POLLS >= 5 && G_POLLS <= 60 )); then kt_test_pass "$G_POLLS polls in ${G_MS} ms"
else kt_test_fail "rc $G_RC polls $G_POLLS in ${G_MS} ms"; fi

grun k_hold w_held --gauge 'Held key' 0 0
# (how many polls come after events depends on the runner's speed — a fast
# one drains the keys before the writer's 60: the count is shown, the poll
# logic itself is pinned straight below)
kt_test_start "a held key (30000 keys waiting): the meter still reaches 60, rc 0 at stdin's end"
if [[ $G_RC == 0 && $G_CMD == cmOK && $G_PCT == 60 && -z $G_LEFT ]] && (( G_MS < 2300 )); then kt_test_pass "epolls $G_EPOLLS polls $G_POLLS, ${G_MS} ms"
else kt_test_fail "rc $G_RC $G_CMD pct $G_PCT epolls [$G_EPOLLS] polls $G_POLLS ${G_MS} ms left [$G_LEFT]"; fi

# TDlgApp.GetEvent straight (fv.app._progGetEvent and fv.dlg._gTick stubbed):
# the override is in the elision table; on=0: TProgram's as it is; on=1: an
# event with the last poll 0.1 s old -> a poll, the event and RESULT kept;
# the next event at once -> no poll (throttle); evNothing -> no poll (Idle
# polls); more=1 -> the read does not wait (timeout 0)
ge_src=$(declare -f fv.app._progGetEvent); tk_src=$(declare -f fv.dlg._gTick)
GE_ARGS=() TICKS=0
fv.app._progGetEvent() { GE_ARGS+=("${*:2}"); FV_EV_WHAT=$GE_WHAT FV_EV_KEY=kbX RESULT=$GE_WHAT; return 0; }
fv.dlg._gTick() { TICKS=$(( TICKS + 1 )); RESULT=tick; __FV_DL_G[last]=${EPOCHREALTIME/[.,]/}; }
__FV_DL_G=([on]=0 [eof]=0 [more]=0 [last]=0 [epolls]=0)
GE_WHAT=evKeyDown
fv.dlg._appGetEvent app 0.05; a1="$TICKS|${GE_ARGS[0]}"
__FV_DL_G[on]=1
fv.dlg._appGetEvent app 0.05; a2="$TICKS|${GE_ARGS[1]}|$RESULT|$FV_EV_WHAT|$FV_EV_KEY"
fv.dlg._appGetEvent app 0.05; a3=$TICKS
__FV_DL_G[last]=0 GE_WHAT=evNothing
fv.dlg._appGetEvent app 0.05; a4=$TICKS
__FV_DL_G[more]=1 GE_WHAT=evKeyDown
fv.dlg._appGetEvent app 0.05; a5="$TICKS|${GE_ARGS[4]}"
__FV_DL_G[last]=0 __FV_DL_G[eof]=1
fv.dlg._appGetEvent app 0.05; a6=$TICKS
eval "$ge_src"; eval "$tk_src"
__FV_DL_G=() FV_EV_WHAT=evNothing
kt_test_start "TDlgApp.GetEvent: in the elision table; on=0 TProgram's; an event after 0.1 s -> a poll (the event, RESULT kept); throttled; evNothing / eof -> none; more -> timeout 0"
want='fv.dlg._appGetEvent|TDlgApp|0|0.05|1|0.05|evKeyDown|evKeyDown|kbX|1|1|2|0|2'
got="${__FV_VW_IMPL[TDlgApp.GetEvent]-}|${TDlgApp_class_method_owner[GetEvent]-}|$a1|$a2|$a3|$a4|$a5|$a6"
if [[ $got == "$want" ]]; then kt_test_pass ok; else kt_test_fail "got [$got] want [$want]"; fi

grun k_esc3 w_flood --gauge 'Flood' 0 0
kt_test_start "a flood of 20000 lines: read in time-budgeted slices, Esc at 0.3 s still answers (255 well before the flood is read whole)"
if [[ $G_RC == 255 && $G_CMD == cmCancel && -z $G_LEFT ]] && (( G_MS < 2000 )); then kt_test_pass "${G_MS} ms, polls $G_POLLS"
else kt_test_fail "rc $G_RC $G_CMD ${G_MS} ms polls $G_POLLS left [$G_LEFT]"; fi

: > "$TMP/r.out"
fv.dlg.run --fv-headless --fv-out "$TMP/r.out" --fv-keys /dev/stdin --gauge t 0 0 < <(printf '10\n'; sleep 0.2) 2>"$TMP/r.err"; r=$?
wait
mapfile -t e < "$TMP/r.err"
kt_test_start "the keys from stdin's own pipe (--fv-keys /dev/stdin): 255, one line, before any screen change"
if [[ $r == 255 && ${#e[@]} == 1 && ${e[0]} == 'fv.dlg.run: --gauge reads its percentages from stdin, which is also the key input (FV_KEY_FD '*'): give the keys another fd' && ! -s $TMP/r.out ]]; then kt_test_pass ok
else kt_test_fail "rc $r err [${e[*]}] frame bytes $(wc -c < "$TMP/r.out")"; fi

# ---- how stdin is read --------------------------------------------------------------
# the split read (bash < 5.3: `read -t` can eat the LF, fv.dlg._gPoll's note)
# forced on every bash (__FV_DL_NSPLIT 1): lines cut out of what the reads
# gave, writes that split lines anywhere (`1` / `0⏎2` / `0⏎XX` / `X⏎5` /
# `0⏎text⏎XXX⏎7` / `7` and the end); the shown percentages only those of
# whole lines (no 1, 2, 102, 1020, XXX50 ...)
kt_test_section "014: how stdin is read"
w_split() { printf 1; sleep 0.3; printf '0\n2'; sleep 0.3; printf '0\nXX'; sleep 0.3; printf 'X\n5'; sleep 0.3; printf '0\nsplit text\nXXX\n7'; sleep 0.3; printf 7; }
okframes() {   # okframes ALLOWED... — every frame in REPLY (pcts) is one of ALLOWED
    local f a ok
    for f in $REPLY; do
        ok=0
        for a; do if [[ $f == "$a" ]]; then ok=1; break; fi; done
        (( ok )) || return 1
    done
    return 0
}
ns0=$__FV_DL_NSPLIT
__FV_DL_NSPLIT=1
for keys in '' k_open; do
    grun "$keys" w_split --gauge 'Split' 0 0
    pcts; p=$REPLY
    kt_test_start "the split read ($([[ -n $keys ]] && echo "Idle's poll, the keys open" || echo "no keys: the 0.25 s reads")): writes that split lines -> only whole lines taken, the last one without LF at the end"
    if [[ $G_RC == 0 && $G_CMD == cmOK && ${__FV_DL_G[in]} == split && $G_PCT == 77 && ${__FV_DL_G[text]} == 'split text' && $p == *' 77 ' && -z $G_ERR && -z $G_LEFT ]] && okframes 0 10 20 50 77; then kt_test_pass "frames: $p"
    else kt_test_fail "rc $G_RC $G_CMD in ${__FV_DL_G[in]} pct $G_PCT text [${__FV_DL_G[text]}] frames [$p] err [$G_ERR] left [$G_LEFT]"; fi
done

# a flood with the keys open: the budget stops polls with whole lines left in
# the buffer (more=1); they run first at the next poll, none lost: the last
# line's percentage is the meter's, after a line over the cap (5001 digits
# that would read as 45, dropped up to its LF even though it came whole)
w_flood2() { local i s='' z; for (( i = 0; i < 6000; i++ )); do s+="$(( i % 101 ))"$'\n'; done; printf -v z '%04999d' 0; printf '%s12\n%s45\n' "$s" "$z"; sleep 0.2; printf '63\n'; }
w_cap() { local z; printf -v z '%04999d' 0; printf '12\n'; sleep 0.3; printf '%s' "$z"; sleep 0.3; printf '45\n'; sleep 0.3; printf '%s46\n' "$z"; sleep 0.3; printf '33\n'; }
grun k_open w_flood2 --gauge 'Flood' 0 0
f1="$G_RC|$G_PCT|${__FV_DL_G[in]}|$G_LEFT|$G_POLLS"
grun '' w_cap --gauge 'Cap' 0 0
pcts; p=$REPLY
kt_test_start "the split read: a flood read in budgeted polls (whole lines kept for the next poll, the last percentage reached); a line over 4096 dropped up to its LF, in pieces (45) and whole in one write (46)"
if [[ $f1 == 0\|63\|split\|\|* && ${f1##*|} -gt 1 && $G_RC == 0 && $G_PCT == 33 && $p != *' 45 '* && $p != *' 46 '* ]]; then kt_test_pass "flood: polls ${f1##*|}; cap frames: $p"
else kt_test_fail "flood [rc|pct|in|left|polls = $f1] cap: rc $G_RC pct $G_PCT frames [$p]"; fi

# Idle's split poll with one short line waiting reads it a byte at a time
# (3 reads, 4 probes: the last finds nothing), no 4096 slice that would wait
# its 0.01 s (a timer tick on Windows); the poll's time: the best of 5
gs_src=$(declare -f fv.dlg._gShow)
fv.dlg._gShow() { :; }
best=999999 cnt=''
exec {sv0}<&0
for k in 1 2 3 4 5; do
    exec {pf}< <({ printf '42\n'; sleep 0.5; } 2>/dev/null)
    for (( i = 0; i < 200; i++ )); do read -t 0 -u "$pf" && break; sleep 0.01; done
    exec 0<&"$pf"
    __FV_DL_G=([pct]=0 [spct]=0 [text]=P [ntext]=0 [blk]=0 [bpct]='' [btxt]='' [bn]=0 [part]='' [skip]=0 [eof]=0 [on]=0
        [polls]=0 [probes]=0 [reads]=0 [more]=0 [in]='')
    t0=${EPOCHREALTIME/[.,]/}
    fv.dlg._gPoll 0
    t1=${EPOCHREALTIME/[.,]/}
    exec 0<&"$sv0" {pf}<&-
    (( t1 - t0 < best )) && best=$(( t1 - t0 ))
    cnt+="${__FV_DL_G[pct]}:${__FV_DL_G[reads]}:${__FV_DL_G[probes]} "
done
exec {sv0}<&-
eval "$gs_src"
kt_test_start "the split read, Idle's poll: one short line waiting is read a byte at a time (42, 3 reads, 4 probes), no slice wait (best of 5 under 8 ms)"
# (a run may also give 0:1:1: under load the timed read of a byte already
# waiting can time out — the poll ends, the next one reads the line; CI
# MSYS2 once in 5. Every run one of the two, at least one the full read)
cok=1
for k in $cnt; do [[ $k == 42:3:4 || $k == 0:1:1 ]] || cok=0; done
if (( cok )) && [[ $cnt == *42:3:4* ]] && (( best < 8000 )); then kt_test_pass "best $best us"
else kt_test_fail "pct:reads:probes [$cnt] best $best us"; fi
__FV_DL_NSPLIT=$ns0

# stdin a regular file (every bash): read untimed (in=file), the lines and a
# last one without LF, the keys open (Idle's poll) and without keys
printf '10\n20\nXXX\n30\nfile text\nXXX\n40' > "$TMP/gfile"
: > "$TMP/f.out"
fv.dlg.run --fv-headless --fv-out "$TMP/f.out" --gauge 'File' 0 0 < "$TMP/gfile" 2>"$TMP/f.err"
f1="$?|${__FV_DL_G[pct]}|${__FV_DL_G[text]}|${__FV_DL_G[in]}|$(<"$TMP/f.err")"
__FV_VW_EOF=0
fv.dlg.run --fv-headless --fv-out "$TMP/f.out" --fv-keys <(sleep 1) --gauge 'File' 0 0 < "$TMP/gfile" 2>"$TMP/f.err"
f2="$?|${__FV_DL_G[pct]}|${__FV_DL_G[text]}|${__FV_DL_G[in]}|$(<"$TMP/f.err")"
__FV_VW_EOF=0
kt_test_start "stdin a regular file: read untimed (in=file), every line and the last one without LF; with and without keys"
if [[ $f1 == '0|40|file text|file|' && $f2 == "$f1" ]]; then kt_test_pass ok; else kt_test_fail "no keys [$f1] keys [$f2]"; fi

# ---- the reads of stdin are in the C locale -----------------------------------------
# (the read audit, R2 group 3: bash's `read` in UTF-8 (a) on 5.1 / 5.2 takes a
# lone lead byte + LF as one bad character and runs on into the next line,
# (b) a timed read that times out inside a character loses the bytes after
# its first — 5.3 too. The reads are `LC_ALL=C read`; -n counts bytes; the cap
# of 4096 stays in characters: SLACK 2 on a partial line, exact on a whole one)
kt_test_section "014: the reads of stdin in the C locale"
eu=$'\xe2\x82\xac'
ns1=$__FV_DL_NSPLIT
nsl=1
(( ! ns1 )) && nsl='1 0'
# (a euro sign split `e2 82 | ac` by a pause of 0.7 s, longer than every poll
# timeout: if no poll falls inside the pause the row passes the same; the
# writer ends, so the gauge ends at stdin's end)
w_euro() { printf 'XXX\n50\nEuro \342\202'; sleep 0.7; printf '\254\nXXX\n'; sleep 0.2; }
for ns in $nsl; do
    __FV_DL_NSPLIT=$ns
    for keys in '' k_open; do
        grun "$keys" w_euro --gauge 'Euro' 0 0
        pcts; p=$REPLY
        kt_test_start "a euro sign split by a pause (e2 82 | ac) in the prompt keeps its bytes: $([[ $ns == 1 ]] && echo 'the split read' || echo 'the line read'), $([[ -n $keys ]] && echo "Idle's poll" || echo 'the 0.25 s reads')"
        if [[ $G_RC == 0 && $G_PCT == 50 && ${__FV_DL_G[text]} == "Euro $eu" && -z $G_ERR && -z $G_LEFT ]]; then kt_test_pass "frames: $p"
        else
            printf -v bytes '%s' "$(printf '%s' "${__FV_DL_G[text]}" | od -An -tx1 | tr -d ' \n')"
            kt_test_fail "rc $G_RC pct $G_PCT text bytes [$bytes] err [$G_ERR] left [$G_LEFT]"
        fi
    done
done
__FV_DL_NSPLIT=$ns1

# stdin a regular file (the untimed `file` mode): a prompt line ends in a lone
# lead byte (\303) before its LF; no merge with the next protocol line (bash
# 5.1 / 5.2 ran 'Z\303⏎42' and 'foo\303⏎XXX' together)
printf '10\nZ\303\n42\nXXX\n15\nfoo\303\nXXX\n77\n' > "$TMP/glead"
: > "$TMP/f.out"
fv.dlg.run --fv-headless --fv-out "$TMP/f.out" --gauge 'Lead' 0 0 < "$TMP/glead" 2>"$TMP/f.err"
f1="$?|${__FV_DL_G[pct]}|${__FV_DL_G[in]}"; ftext=${__FV_DL_G[text]}
__FV_VW_EOF=0
kt_test_start "stdin a regular file, a line ends in a lone lead byte (\\303) before LF: no merge with the next line (42, then the block closed: 77 and the prompt 'foo\\303')"
if [[ $f1 == '0|77|file' && $ftext == $'foo\303' && ! -s $TMP/f.err ]]; then kt_test_pass ok
else printf -v bytes '%s' "$(printf '%s' "$ftext" | od -An -tx1 | tr -d ' \n')"; kt_test_fail "[$f1] text bytes [$bytes] err [$(head -c 200 "$TMP/f.err")]"; fi

# the cap in characters, bytes read cut anywhere: fv.dlg._gPoll's state fed
# from a pipe, the lines it finds recorded (fv.dlg._gLine stubbed: the length
# in characters : the last character); BLIND 1, so the split read's slices
# are the first 4096 bytes, the next 4096, ... and the cut falls where the
# row puts it. The writer's pause is longer than the 0.25 s read: a partial
# line is kept across polls; a poll after the pause reads on, same result
gl_src=$(declare -f fv.dlg._gLine); gsh_src=$(declare -f fv.dlg._gShow)
fv.dlg._gShow() { :; }
fv.dlg._gLine() { GL+="${#1}:${1: -1} "; }
# mkrep VAR N CHAR — VAR = CHAR N times
mkrep() { local s; printf -v s '%*s' "$2" ''; printf -v "$1" '%s' "${s//' '/$3}"; }
# gcap MODE WRITER — REPLY = the lines gcap's poll loop found (at most 40 polls)
gcap() {
    local pf sv i
    GL=''
    __FV_DL_G=([pct]=0 [spct]=0 [text]=P [ntext]=0 [blk]=0 [bpct]='' [btxt]='' [bn]=0 [part]='' [skip]=0 [eof]=0 [on]=0
        [polls]=0 [probes]=0 [reads]=0 [more]=0 [in]=$1)
    exec {sv}<&0
    exec {pf}< <("$2" 2>/dev/null)
    exec 0<&"$pf"
    for (( i = 0; i < 40; i++ )); do
        fv.dlg._gPoll 1
        (( __FV_DL_G[eof] )) && break
    done
    exec 0<&"$sv" {pf}<&- {sv}<&-
    REPLY=$GL
}
mkrep FA 4094 f; mkrep FB 4093 f; mkrep XA 4095 x; mkrep XB 4096 x
mkrep E4096 4096 "$eu"; mkrep E4097 4097 "$eu"
# (the filler line + LF is 4095 / 4094 bytes: the euro sign's 2nd byte is byte
# 8192 of the stream, the end of the second 4096-byte slice)
w_s1() { printf '%s\n%s\342\202' "$FA" "$XA"; sleep 0.4; printf '\254\nok\n'; }
w_s2() { printf '%s\n%s\342\202' "$FB" "$XB"; sleep 0.4; printf '\254\nok\n'; }
w_s3() { printf '%s\n%s\342\202' "$FA" "$XA"; sleep 0.4; printf '\254'; }
w_s4() { printf '%s\n%s\342\202' "$FB" "$XB"; sleep 0.4; printf '\254'; }
w_s5() { printf '%s\nok\n' "$E4096"; }
w_s6() { printf '%s\nok\n' "$E4097"; }
w_l1() { printf '%s\342\202' "$XB"; sleep 0.4; printf '\254\nok\n'; }
__FV_DL_NSPLIT=1
gcap split w_s1; r1=$REPLY
gcap split w_s2; r2=$REPLY
gcap split w_s3; r3=$REPLY
gcap split w_s4; r4=$REPLY
gcap split w_s5; r5=$REPLY
gcap split w_s6; r6=$REPLY
__FV_DL_NSPLIT=$ns1
kt_test_start "the split read, the cap in characters: a line of 4095 x + a euro sign (4096 characters, a slice ends inside the euro sign: the partial line held 4097) is served, then the next line"
if [[ $r1 == "4094:f 4096:€ 2:k " ]]; then kt_test_pass ok; else kt_test_fail "got [$r1]"; fi
kt_test_start "the split read: 4096 x + a euro sign (4097 characters, the partial line 4098 at the cut) is dropped, the next line served"
if [[ $r2 == "4093:f 2:k " ]]; then kt_test_pass ok; else kt_test_fail "got [$r2]"; fi
kt_test_start "the split read: the last line without LF at stdin's end, 4096 characters ending in a euro sign cut at a slice: served (exact check on a whole line)"
if [[ $r3 == "4094:f 4096:€ " ]]; then kt_test_pass ok; else kt_test_fail "got [$r3]"; fi
kt_test_start "the split read: the last line without LF, 4097 characters: dropped"
if [[ $r4 == "4093:f " ]]; then kt_test_pass ok; else kt_test_fail "got [$r4]"; fi
kt_test_start "the split read: a line of 4096 euro signs (12288 bytes, slices cut it inside a character): served; one of 4097 dropped (the cap counts characters, not bytes)"
if [[ $r5 == "4096:€ 2:k " && $r6 == "2:k " ]]; then kt_test_pass ok; else kt_test_fail "4096: [$r5] 4097: [$r6]"; fi

# the line read (bash 5.3+: the split read is used on 5.1 / 5.2): 4096 x + the
# first two bytes of a euro sign, a pause, the last byte: the partial line
# (4098 characters by ${#}) is kept, the whole line served
kt_test_start "the line read: 4096 x + e2 82, a pause, ac + LF: the partial line is kept (SLACK), the line is 4097 characters, the next line served"
if (( ns1 )); then kt_test_pass "SKIP: ENV: bash < 5.3 (the line read is not used there)"
else
    gcap line w_l1
    if [[ $REPLY == "4097:€ 2:k " ]]; then kt_test_pass ok; else kt_test_fail "got [$REPLY]"; fi
fi
eval "$gl_src"; eval "$gsh_src"
__FV_DL_G=()

# a caller whose LC_ALL is readonly (RA-1; a child shell each: readonly
# does not cross exec): no unit can swap the locale, each uses it as it is.
# Under readonly C the reads run in C (bytes, as wanted) and the screen is
# in ASCII mode; under readonly C.UTF-8 the reads run in UTF-8 and the
# screen in the UTF-8 mode. The gauge reads its percentages and prompt in
# both read modes; a msgbox answers Enter with rc 0; an inputbox gives back
# a typed UTF-8 answer; no 'readonly variable' line on stderr. Also a
# readonly LC_ALL that is unset (`readonly LC_ALL`: the locale from
# LC_CTYPE, UTF-8 or C)
cat > "$TMP/ro.sh" <<'EOF'
export KBOOL_IMAGE=off
readonly LC_ALL=$3
source "$1" || exit 9
if [[ $2 == split ]]; then __FV_DL_NSPLIT=1; fi
fv.dlg.run --fv-headless --fv-out /dev/null --gauge 'Ro' 0 0 < <(printf '10\n'; sleep 0.2; printf '40\nXXX\n50\nhello\nXXX\n'; sleep 0.2)
echo "rc=$? pct=${__FV_DL_G[pct]} text=${__FV_DL_G[text]}"
EOF
for L in C C.UTF-8; do
    for mode in native split; do
        out=$("$BASH" "$TMP/ro.sh" "$FVDL_TESTS_DIR/../fv.dlg.sh" "$mode" "$L" 2>"$TMP/ro.err")
        err=$(<"$TMP/ro.err")
        kt_test_start "a readonly LC_ALL=$L caller ($mode read): the gauge reads its percentages (rc 0, 50, the prompt), no 'readonly variable' message"
        if [[ $out == 'rc=0 pct=50 text=hello' && $err != *readonly* ]]; then kt_test_pass ok
        else kt_test_fail "out [$out] err [$(head -c 300 <<< "$err")]"; fi
    done
done
cat > "$TMP/ro2.sh" <<'EOF'
export KBOOL_IMAGE=off
case $2 in
    unset:*) unset LC_ALL; export LC_CTYPE=${2#unset:}; readonly LC_ALL ;;
    *) readonly LC_ALL=$2 ;;
esac
source "$1" || exit 9
printf '\r' > "$3/ro_k1"
fv.dlg.run --fv-headless --fv-keys "$3/ro_k1" --fv-out /dev/null --msgbox 'Hi' 6 30
printf 'msgbox rc=%s|' "$?"
printf '\xd0\x96\xe2\x82\xac\r' > "$3/ro_k2"
fv.dlg.run --fv-headless --fv-keys "$3/ro_k2" --fv-out /dev/null --inputbox 'Name:' 8 40 init
printf 'inputbox rc=%s [%s]' "$?" "$RESULT"
EOF
for L in C.UTF-8 C unset:C.UTF-8 unset:C; do
    out=$("$BASH" "$TMP/ro2.sh" "$FVDL_TESTS_DIR/../fv.dlg.sh" "$L" "$TMP" 2>"$TMP/ro.err")
    err=$(<"$TMP/ro.err")
    kt_test_start "a readonly LC_ALL=$L caller: a msgbox answers Enter (rc 0), an inputbox gives back the typed 'Ж€' (rc 0); no 'readonly variable' message"
    if [[ $out == 'msgbox rc=0|inputbox rc=0 [Ж€]' && $err != *readonly* ]]; then kt_test_pass ok
    else kt_test_fail "out [$out] err [$(head -c 300 <<< "$err")]"; fi
done

# ---- the screen ------------------------------------------------------------------
# the snap is taken at each change shown (fv.dlg._gShow wrapped)
src=$(declare -f fv.dlg._gShow)
eval "__o_gShow${src#fv.dlg._gShow}"
fv.dlg._gShow() { __o_gShow; fvdl_snap; }
w_42only() { printf '42\n'; }
grun '' w_42only --gauge 'Copying files' 6 50
fvdl_box; b=$REPLY
fvdl_find 'Copying files'; t=$REPLY
fvdl_row 13; r13=$REPLY
fvdl_find ' 42%'; m=$REPLY
kt_test_start "the box 6 x 50 centred, the prompt at cell 2 of row 1, the meter on row H-2 from cell 2: 17 of 41 cells done, then ' 42%'"
want=$(printf '%*s' 17 ''); want=${want// /█}; w2=$(printf '%*s' 24 ''); want+="${w2// /░}  42%"
if [[ $b == '15 9 65 15' && $t == '17 10' && $r13 == *"║ $want ║"* && $m == '59 13' ]]; then kt_test_pass "$b"
else kt_test_fail "box [$b] text [$t] meter at [$m] row 13 [$r13]"; fi

kt_test_start "the meter in the static text's colour (the dialog's entry 6: TView has no palette)"
IFS='|' read -r -a A <<< "$FVDL_SNAPA"
a13=${A[13]} a10=${A[10]}
if [[ ${a13:17:1} == "${a10:17:1}" && ${a13:40:1} == "${a10:17:1}" && -n ${a13:17:1} ]]; then kt_test_pass "symbol ${a13:17:1}"
else kt_test_fail "meter [${a13:17:5}] text [${a10:17:5}]"; fi

grun '' w_42only --fv-ascii --gauge 'A' 6 30
kt_test_start "--fv-ascii: the meter in # and : (8 of 21 cells done)"
# (ASCII frames draw | : the snap's row separator — the snap searched whole)
if [[ $FVDL_SNAP == *' ########:::::::::::::  42% '* ]]; then kt_test_pass ok; else kt_test_fail "snap [${FVDL_SNAP:0:2000}]"; fi

grun '' w_42only --gauge 'Copying...' 0 0
fvdl_box; b=$REPLY
kt_test_start "auto size 0 0: 40 wide at least, the prompt's rows + 4 high"
if [[ $b == '20 9 60 14' ]]; then kt_test_pass "$b"; else kt_test_fail "box [$b]"; fi
fv.dlg._gShow() { __o_gShow; }

# a resize (the scripted terminal): the box laid out again, the meter on its
# new row H-2 and as wide as the box allows
rz() { fvdl_snap; RZ=$FVDL_SNAP; : > "$TMP/rzdone"; }
fvdl_events 'resize 60 20' 'run rz'
# (stdin open until the snapshot is taken, at most 5 s — a fixed 0.4 s let a
# slow runner end the gauge before the scripted events ran: an empty box)
rm -f -- "$TMP/rzdone"
fv.dlg.run --fv-headless --gauge 'Resize me' -1 -1 37 < <(printf '%s' "$BASHPID" > "$TMP/sp"
    for (( i = 0; i < 100; i++ )); do [[ -e $TMP/rzdone ]] && break; sleep 0.05; done; sleep 0.1)
r=$? FVDL_SNAP=$RZ
fva_noevents; __FV_VW_EOF=0
p=$(<"$TMP/sp"); for (( i = 0; i < 100; i++ )); do kill -0 "$p" 2>/dev/null || break; sleep 0.05; done
fvdl_box; b=$REPLY
fvdl_find ' 37%'; m=$REPLY
kt_test_start "a resize: the -1 -1 box takes the new screen, the meter follows (row H-2, its percentage at the right end)"
if [[ $r == 0 && $b == '0 0 60 20' && $m == '54 18' ]]; then kt_test_pass "$b meter at $m"
else kt_test_fail "rc $r box [$b] meter at [$m]"; fi

# stdin a named FIFO: open (the check dups fd 0; `-e /dev/fd/0` is false for
# a FIFO on Git-bash, MSYS2 and Cygwin — found by the P5 design critic)
ff=$TMP/g.fifo; rm -f -- "$ff"
if mkfifo "$ff" 2>/dev/null; then
    FVDL_SNAP=''
    # (the writer keeps its end open until the gauge has drawn, at most 10 s:
    # on macOS a writer that opened, wrote and closed before the reader's
    # blocked open woke left that open waiting for good — CI timeouts, found
    # by the gate's hang.txt; the bytes stay in the pipe after the close)
    rm -f -- "$TMP/ffshown"
    fv.dlg._gShow() { __o_gShow; fvdl_snap; : > "$TMP/ffshown"; }
    ( exec 3>"$ff"; printf '64\n' >&3
      for (( i = 0; i < 200; i++ )); do [[ -e $TMP/ffshown ]] && break; sleep 0.05; done ) &
    fv.dlg.run --fv-headless --gauge 'From a FIFO' 6 40 < "$ff" 2>"$TMP/ff.err"
    r=$?
    fv.dlg._gShow() { __o_gShow; }
    wait; rm -f -- "$ff"
    fvdl_find ' 64%'; m=$REPLY
    kt_test_start "stdin a named FIFO: read (not refused as 'not open'), the meter at 64, rc 0 at its end"
    if [[ $r == 0 && -n $m && ! -s $TMP/ff.err ]]; then kt_test_pass "meter at $m"
    else kt_test_fail "rc $r meter at [$m] err [$(head -c 200 "$TMP/ff.err")]"; fi
else
    kt_test_start "stdin a named FIFO"; kt_test_pass "SKIP: ENV: no mkfifo"
fi

# ---- refusals, faces ---------------------------------------------------------------
kt_test_section "014: refusals and faces"
src=$(declare -f fv.dlg._isTerm)
eval "__o_isTerm${src#fv.dlg._isTerm}"
fv.dlg._isTerm() { if [[ $1 == 0 ]]; then return 0; fi; __o_isTerm "$@"; }
: > "$TMP/r.out"
fv.dlg.run --fv-headless --fv-out "$TMP/r.out" --gauge t 0 0 < /dev/null 2>"$TMP/r.err"; r=$?
fv.dlg._isTerm() { __o_isTerm "$@"; }
mapfile -t e < "$TMP/r.err"
fvdl_live
kt_test_start "stdin a terminal (the _isTerm seam): 255, one line, before any screen change (no frame written, no view)"
if [[ $r == 255 && ${#e[@]} == 1 && ${e[0]} == 'fv.dlg.run: --gauge reads its percentages from stdin, which is a terminal (pipe them in: ... | fvdlg --gauge TEXT H W)' && ! -s $TMP/r.out && -z $REPLY && -z $FV_APP ]]; then kt_test_pass ok
else kt_test_fail "rc $r err [${e[*]}] frame bytes $(wc -c < "$TMP/r.out") live [$REPLY]"; fi

fv.dlg.run --fv-headless --gauge t 0 0 <&- 2>"$TMP/r.err"; r=$?
mapfile -t e < "$TMP/r.err"
kt_test_start "stdin closed: 255, one line"
if [[ $r == 255 && ${#e[@]} == 1 && ${e[0]} == 'fv.dlg.run: --gauge reads its percentages from stdin, which is not open' ]]; then kt_test_pass ok
else kt_test_fail "rc $r err [${e[*]}]"; fi

fv.dlg.run --fv-headless --gauge t 0 0 x 2>"$TMP/r.err" < /dev/null; r=$?
mapfile -t e < "$TMP/r.err"
kt_test_start "PERCENT not an integer: 255, one line"
if [[ $r == 255 && ${e[0]-} == "fv.dlg.run: PERCENT must be an integer (got 'x')" && ${#e[@]} == 1 ]]; then kt_test_pass ok; else kt_test_fail "rc $r err [${e[*]}]"; fi

# the host application: refused
hostcase() {
    (
        fva_app 80 24
        fva_paint
        fv.dlg.run --gauge t 0 0 < /dev/null 2>"$TMP/h.err"; r=$?
        printf '%s|%s' "$r" "$(<"$TMP/h.err")"
        fva_unapp
    )
}
out=$(hostcase)
kt_test_start "inside a running fv application: refused (255, one line: its Idle does not read stdin)"
if [[ $out == "255|fv.dlg.run: --gauge needs fvdlg's own application or a session (the running fv application's Idle does not read stdin)" ]]; then kt_test_pass ok
else kt_test_fail "got [$out]"; fi

fv.dlg.begin --fv-headless 2>"$TMP/s.err"; r1=$?
fv.dlg.run --gauge 'In a session' 0 0 < <(printf '20\n60\n'); r2=$?
p=${__FV_DL_G[pct]}
fv.dlg.end; r3=$?
__FV_VW_EOF=0
wait
kt_test_start "a session: the gauge runs on the session's application (Idle is TDlgApp's), rc 0"
if [[ $r1 == 0 && $r2 == 0 && $r3 == 0 && $p == 60 && ! -s $TMP/s.err && -z $FV_APP ]]; then kt_test_pass ok
else kt_test_fail "begin $r1 run $r2 pct $p end $r3 err [$(<"$TMP/s.err")]"; fi

FV_TTY=$TMP/none/tty fv.dlg.run --no-tty=default --gauge t 0 0 < <(printf '10\n20\n30\n'; sleep 0.2; printf '40\n'); r=$?
wait
kt_test_start "--no-tty=default without a terminal: stdin read to its end, rc 0, RESULT '', no UI"
if [[ $r == 0 && -z $RESULT && $FV_DLG_CMD == cmOK && -z $FV_APP ]]; then kt_test_pass ok; else kt_test_fail "rc $r [$RESULT] $FV_DLG_CMD"; fi

kt_test_start "the command in a pipeline: printf ... | fvdlg --fv-headless --gauge: rc 0, nothing on stdout / stderr, the last percentage drawn"
{ printf '10\n'; sleep 0.2; printf '50\n'; } | "$BASH" "$CMD" --fv-headless --fv-out "$TMP/c.out" --gauge 'Copying...' 0 0 >"$TMP/c.o" 2>"$TMP/c.e"
r=$?
cp "$TMP/c.out" "$TMP/g.out"; pcts; p=$REPLY
if [[ $r == 0 && ! -s $TMP/c.o && ! -s $TMP/c.e && $p == *' 50 ' ]]; then kt_test_pass "frames: $p"
else kt_test_fail "rc $r out [$(<"$TMP/c.o")] err [$(<"$TMP/c.e")] frames [$p]"; fi

# ---- the real pty ------------------------------------------------------------------
source "$FVDL_TESTS_DIR/../../fv.video/tests/fvv_pty.sh"
PTY_TITLES=(
    "pty: stdin the terminal -> 255 and one line, nothing sent to the terminal"
    "pty: stdin a pipe -> the gauge drawn (its prompt, 100% at the end), rc 0, the terminal restored, no process left"
    "pty: Ctrl+C during a gauge -> 130, the terminal restored, the writer gone"
)
pty_all() {
    FVP_ROOT=$TMP/pty
    mkdir -p "$FVP_ROOT"
    fvp_case term "
'$BASH' '$CMD' --gauge 'Qg1 term' 0 0 2> err1
printf '%s' \$? > rc1
: > \"\$D/ready\"
"
    fvp_run term ready
    fvp_file term rc1; local r1=$REPLY
    fvp_file term err1; local e1=$REPLY
    fvp_ts term; local ts=$REPLY
    kt_test_start "${PTY_TITLES[0]}"
    if [[ $r1 == 255 && $e1 == 'fvdlg: --gauge reads its percentages from stdin, which is a terminal (pipe them in: ... | fvdlg --gauge TEXT H W)' && $ts != *$'\e['* ]]; then kt_test_pass ok
    else kt_test_fail "rc [$r1] err [$e1] ts has ESC: $([[ $ts == *$'\e['* ]] && echo yes || echo no)"; fi

    fvp_case pipe "
: > \"\$D/ready\"
{ printf '10\n'; sleep 0.4; printf '55\n'; sleep 0.4; printf '100\n'; sleep 0.2; } | '$BASH' '$CMD' --gauge 'Qg2 pipe' 0 0
printf '%s' \"\${PIPESTATUS[1]}\" > rc2
"
    fvp_run pipe ready
    fvp_file pipe rc2; local r2=$REPLY
    fvp_ts pipe; ts=$REPLY
    fvp_restored pipe; local bad=$REPLY
    kt_test_start "${PTY_TITLES[1]}"
    # (the terminal gets only the changed cells: 10% -> 55% sends "55"; the
    # whole " 100%" is new)
    if [[ $r2 == 0 && $ts == *'Qg2 pipe'* && $ts == *'100%'* && -z $bad ]]; then kt_test_pass ok
    else kt_test_fail "rc [$r2] restored [$bad] prompt: $([[ $ts == *'Qg2 pipe'* ]] && echo y) 100: $([[ $ts == *'100%'* ]] && echo y)"; fi

    # (the command's face in this shell, its first poll marked: the feeder
    # types Ctrl+C once the gauge runs)
    fvp_case ctrlc "
trap : INT
kk.uses fv.dlg || exit 92
src=\$(declare -f fv.dlg._gShow); eval \"__o_gs\${src#fv.dlg._gShow}\"
fv.dlg._gShow() { __o_gs; [[ -e \$D/shown ]] || : > \"\$D/shown\"; }
{ printf '10\n'; sleep 6; printf '90\n'; } | { fv.dlg.main --gauge 'Qg3 ctrlc' 0 0; exit; }
printf '%s' \"\${PIPESTATUS[1]}\" > rc3
"
    fvp_run ctrlc wait:shown sleep:0.4 'type:\003'
    fvp_file ctrlc rc3; local r3=$REPLY
    fvp_restored ctrlc; bad=$REPLY
    kt_test_start "${PTY_TITLES[2]}"
    if [[ $r3 == 130 && -z $bad ]]; then kt_test_pass ok; else kt_test_fail "rc [$r3] restored [$bad]"; fi
}
if fvp_detect; then pty_all; else for t in "${PTY_TITLES[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done; fi

kt_test_log "014_Gauge.sh completed"
