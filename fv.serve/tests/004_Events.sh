#!/usr/bin/env bash
# 004_Events.sh - the events out (P5_DESIGN.md §5, P5-6, Q6 / Q7, stage
# 5a-4): headless sessions in this shell (fv.serve.main) over command files,
# the input injected by press / type / click, by the scripted terminal
# (fva_events) and by a key fd (--fv-keys &N):
#   * `key WIN VIEW KEY CHAR` for a key no view took (Q6: a handled key, Tab
#     or a character into an input, writes none), the focused control; none
#     without a server window (`\-`); an Alt + letter carries its character;
#   * `command WIN COMMAND SOURCE`: the default button by Enter, a button
#     clicked (its id, its window), a command with no source (`\-`);
#   * `click WIN VIEW X Y BUTTONS DOUBLE`: on a control (in its cells), on a
#     window's empty part (in the window's), outside every window (the
#     screen's; BUTTONS, double); a click on a window that is not selected
#     selects it and writes nothing;
#   * `changed WIN ID VALUE` (Q7): input, check, radio, list; once per burst
#     (`type bob`: one), a slow typist one per key, a burst that moves the
#     focus reports every field (a burst on the key fd; the scripted
#     terminal with keys waiting); the client's `set` / `items` none;
#   * `closed WIN cmClose ID VALUE …` by the user (the close icon; Alt+F3
#     with a status line), its ids freed;
#   * the ordering of §5.3: 1 (in order), 2 (a command after press waits for
#     its consequences: Enter on a default button → `command` first), 3
#     (`changed` before that window's `command` / `closed` of the same
#     dispatch, keys still waiting), 4 (`sync` after everything before it), 7
#     (a user's key between replies); D45: a timed take of lines already
#     in the pipe that runs out is taken again (the first key finds them run);
#   * the marks (P5-6): one slot per server loop depth (the slots driven
#     directly; the critic's dup.cmds with keys inside two execs: each key
#     once; WIN the modal), none in a foreign loop (a menu box, a drag by keys);
#   * the injected input's checks: key names against FV's key table, `type`
#     without control characters, `click`'s numbers and its `double`.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
H='hello⇥fvserve⇥1⇥80⇥24'
Q='bye⇥quit'

# the dialog d (10 2, 40 x 14; its interior from 11 3) of most cases: u at
# 12 4, p 12 6, the check c 12 8, the radio r 12 9, the text t 31 4, the
# default button ok 12 12, the button f (cmFoo) 25 12; the close icon 12..14
# on row 2. `show` focuses u.
B=("dialog${T}d${T}10${T}2${T}40${T}14${T}D" "input${T}u${T}d${T}1${T}1${T}20${T}30"
    "input${T}p${T}d${T}1${T}3${T}20${T}30${T}${T}password" "check${T}c${T}d${T}1${T}5${T}14${T}1${T}box"
    "radio${T}r${T}d${T}1${T}6${T}14${T}2${T}x${T}y" "text${T}t${T}d${T}20${T}1${T}10${T}1${T}hi"
    "button${T}ok${T}d${T}1${T}9${T}10${T}OK${T}${T}default" "button${T}f${T}d${T}14${T}9${T}10${T}Foo${T}cmFoo"
    "show${T}d")
VD='u⇥\-⇥p⇥\-⇥c⇥0⇥r⇥0'

# case_ TITLE WANT LINE... — one session over LINE... (stdin a file), FVSV_OUT == WANT
case_() {
    local t=$1 w=$2
    shift 2
    printf '%s\n' "$@" > "$TMP/c.cmds"
    fvsv_main "$TMP/c.cmds"
    fvsv_check "$t" "$w"
}
# evonly — FVSV_OUT = only the event lines of 5a-4 (and blocked / sync)
evonly() {
    local l o=''
    for l in "${FVSV_EV[@]}"; do
        case ${l%%$T*} in key|command|click|changed|closed|blocked|sync) o+=${o:+|}${l//$T/⇥} ;; esac
    done
    FVSV_OUT=$o
}
# held LINE... — stdin held open after LINE... (a sleeping process
# substitution, its end mark awaited), its fd in HFD; unheld closes it
HFD='' HPID=''
held() {
    local i
    rm -f "$TMP/held.done"
    exec {HFD}< <(printf '%s\n' "$@"; : > "$TMP/held.done"; exec sleep 30)
    HPID=$!
    for (( i = 0; i < 500; i++ )); do [[ -e $TMP/held.done ]] && break; sleep 0.01; done
}
unheld() {
    exec {HFD}<&-
    kill "$HPID" 2>/dev/null
    HFD='' HPID=''
}
t_quit() { __FVS_QUIT=quit; }
# (the scripted terminal's gate, t_gate / fvsv_events: the test lib's: a key
# handed out before the client's lines are read is the protocol's — §5.3
# rule 7 — but it finds no window)
# scr TITLE WANT SPEC... — the dialog d on a held stdin, then the scripted
# terminal: SPEC... once the dialog is up (the gate), then the session's end
# (t_quit)
scr() {
    local t=$1 w=$2
    shift 2
    held "${B[@]}"
    fvsv_events ${#B[@]} nothing "$@" 'run t_quit' nothing
    fvsv_main "&$HFD"
    fva_noevents
    unheld
    fvsv_check "$t" "$w"
}
# fast on|off — the scripted terminal as a fast one: while its next spec is a
# key or a mouse event, a key is waiting (fv.keyboard.pollKeyEvent answers
# so), as bytes of a burst wait on a real key fd
fast() {
    local src
    if [ "$1" = on ]; then
        src=$(declare -f fv.keyboard.pollKeyEvent)
        eval "__t_poll${src#fv.keyboard.pollKeyEvent}"
        fv.keyboard.pollKeyEvent() { [[ ${FVA_Q[0]-} == key\ * || ${FVA_Q[0]-} == down\ * || ${FVA_Q[0]-} == up\ * ]]; }
    else
        src=$(declare -f __t_poll)
        eval "fv.keyboard.pollKeyEvent${src#__t_poll}"
        unset -f __t_poll
    fi
}

kt_test_section "004: key (Q6)"
case_ "a key no view took: key WIN VIEW KEY CHAR, VIEW the focused control; an Alt + letter carries its character" \
    "$H|key⇥d⇥u⇥kbF5⇥\-|key⇥d⇥u⇥kbAltQ⇥q|sync⇥s|$Q" "${B[@]}" "press${T}kbF5${T}kbAltQ" "sync${T}s" quit
case_ "handled keys write none (Tab moves the focus, a character goes into the input); Esc on a modeless dialog: its cmCancel, no source" \
    "$H|changed⇥d⇥p⇥x|command⇥\-⇥cmCancel⇥\-|sync⇥s|$Q" "${B[@]}" "press${T}kbTab" "type${T}x" "press${T}kbEsc" "sync${T}s" quit
case_ "no server window: key \\- \\-" "$H|key⇥\-⇥\-⇥kbF5⇥\-|$Q" "press${T}kbF5" quit
scr "from the scripted terminal: an unhandled key and character" \
    "$H|key⇥d⇥u⇥kbF6⇥\-|changed⇥d⇥u⇥a|$Q" 'key kbF6' 'key kbChar a'

kt_test_section "004: command"
case_ "Enter on the default button (§5.3 rule 2: before the next reply), a click on another button: COMMAND, its id, its window" \
    "$H|command⇥d⇥cmOK⇥ok|command⇥d⇥cmFoo⇥f|sync⇥s|$Q" "${B[@]}" "press${T}kbEnter" "click${T}26${T}12" "sync${T}s" quit
scr "from the scripted terminal: a command nobody handled (no source) and the default button by Enter" \
    "$H|command⇥\-⇥cmBar⇥\-|command⇥d⇥cmOK⇥ok|$Q" 'cmd cmBar' 'key kbEnter'

kt_test_section "004: click"
case_ "on a control (in its cells), on the window's empty part (in the window's), outside every window (the screen's; BUTTONS 2, double)" \
    "$H|click⇥d⇥t⇥0⇥0⇥1⇥0|click⇥d⇥\-⇥36⇥12⇥1⇥0|click⇥\-⇥\-⇥70⇥22⇥2⇥1|$Q" "${B[@]}" "click${T}31${T}4" "click${T}46${T}14" \
    "click${T}70${T}22${T}2${T}double" quit
case_ "a click on a window that is not selected selects it (nothing written); the next is a click there" \
    "$H|click⇥w1⇥\-⇥5⇥4⇥1⇥0|$Q" "window${T}w1${T}0${T}1${T}30${T}10${T}A" "window${T}w2${T}40${T}1${T}30${T}10${T}B" \
    "show${T}w1" "show${T}w2" "click${T}5${T}5" "click${T}5${T}5" quit
scr "from the scripted terminal: a press and a release on the text" "$H|click⇥d⇥t⇥1⇥0⇥1⇥0|$Q" 'down 32 4' 'up 32 4'

kt_test_section "004: changed (Q7) and the values"
case_ "input, check (a click), radio (a key), list (keys); the client's set / items write none" \
    "$H|changed⇥d⇥u⇥ab|changed⇥d⇥c⇥1|changed⇥d⇥r⇥1|sync⇥a|changed⇥w⇥m⇥1|changed⇥w⇥m⇥0|sync⇥b|value⇥u⇥xyz|value⇥m⇥2|$Q" \
    "${B[@]}" "type${T}ab" "click${T}12${T}8" "focus${T}r" "press${T}kbDown" "set${T}r${T}0" "set${T}c${T}0" "sync${T}a" \
    "window${T}w${T}50${T}1${T}25${T}8${T}W" "list${T}m${T}w${T}1${T}1${T}20${T}5" "items${T}m${T}set${T}a${T}b${T}c" "show${T}w" \
    "press${T}kbDown" "press${T}kbUp" "set${T}m${T}2" "items${T}m${T}add${T}d" "set${T}u${T}xyz" "sync${T}b" "get${T}u" "get${T}m" quit
case_ "a burst: type bob → one changed" "$H|changed⇥d⇥u⇥bob|$Q" "${B[@]}" "type${T}bob" quit
case_ "a slow typist (each key its own burst) → one per key" "$H|changed⇥d⇥u⇥b|changed⇥d⇥u⇥bo|changed⇥d⇥u⇥bob|$Q" \
    "${B[@]}" "type${T}b" "type${T}o" "type${T}b" quit
scr "a slow typist at the scripted terminal (nothing waits between its keys) → one per key" \
    "$H|changed⇥d⇥u⇥a|changed⇥d⇥u⇥ab|$Q" 'key kbChar a' 'key kbChar b'
fast on
scr "a fast burst that moves the focus (J o Tab s, the keys waiting): every touched field, in order" \
    "$H|changed⇥d⇥u⇥Jo|changed⇥d⇥p⇥s|$Q" 'key kbChar J' 'key kbChar o' 'key kbTab' 'key kbChar s'
fast off
kt_test_start "a burst on the key fd (John Tab secret, one write once the dialog is up): one changed per field, after the last key"
TMARK=$TMP/chg.mark DMARK=$TMP/dlg.mark
rm -f "$TMARK" "$DMARK"
src=$(declare -f fv.serve._chg)
eval "__t_chg${src#fv.serve._chg}"
fv.serve._chg() { __t_chg "$@"; : > "$TMARK"; }
src2=$(declare -f fv.serve._line)
eval "__t_line${src2#fv.serve._line}"
fv.serve._line() { __t_line "$@"; if (( __FVS_SEQ == ${#B[@]} )); then : > "$DMARK"; fi; }
# (the keys written once the building lines have run, all in one write —
# in the pipe before the session starts is not enough: a poll's timed take
# can time out under load and the keys' turn comes first, t_gate's note;
# the key fd's end after them, as a file's; the quit only once the burst's
# values were checked: no timing)
exec {KFD}< <(for (( i = 0; i < 3000; i++ )); do [[ -e $DMARK ]] && break; sleep 0.01; done; printf 'John\tsecret')
KPID=$!
exec {HFD}< <(printf '%s\n' "${B[@]}"; for (( i = 0; i < 3000; i++ )); do [[ -e $TMARK ]] && break; sleep 0.01; done; printf 'quit\n'; exec sleep 6)
HPID=$!
fvsv_main "&$HFD" --fv-keys "&$KFD"
unheld
exec {KFD}<&-
kill "$KPID" 2>/dev/null
eval "fv.serve._chg${src#fv.serve._chg}"
eval "fv.serve._line${src2#fv.serve._line}"
unset -f __t_chg __t_line
if [[ $FVSV_OUT == "$H|changed⇥d⇥u⇥John|changed⇥d⇥p⇥secret|$Q" ]]; then kt_test_pass ok; else kt_test_fail "got [$FVSV_OUT]"; fi

kt_test_section "004: closed by the user"
case_ "the close icon: closed WIN cmClose with the values (changed first), the ids freed and free again" \
    "$H|changed⇥d⇥u⇥zz|closed⇥d⇥cmClose⇥u⇥zz⇥p⇥\-⇥c⇥0⇥r⇥0|error⇥12⇥unknown-id⇥u|sync⇥s|$Q" \
    "${B[@]}" "type${T}zz" "click${T}13${T}2" "get${T}u" "${B[0]}" "sync${T}s" quit
fvsv_status on
case_ "Alt+F3 with a status line (its cmClose, no source): closed" "$H|closed⇥d⇥cmClose⇥$VD|sync⇥s|$Q" \
    "${B[@]}" "press${T}kbAltF3" "sync${T}s" quit
fvsv_status off
scr "from the scripted terminal: the close icon pressed and released" "$H|closed⇥d⇥cmClose⇥$VD|$Q" 'down 13 2' 'up 13 2'

kt_test_section "004: the ordering (§5.3)"
case_ "rules 1, 2, 4: a value, a key, a command, each written before the next command's reply; sync after all" \
    "$H|changed⇥d⇥u⇥abc|sync⇥a|key⇥d⇥u⇥kbF5⇥\-|command⇥d⇥cmOK⇥ok|sync⇥b|$Q" \
    "${B[@]}" "type${T}abc" "sync${T}a" "press${T}kbF5${T}kbEnter" "sync${T}b" quit
fast on
scr "rule 3: changed before that window's command, with keys still waiting (z Enter F5)" \
    "$H|changed⇥d⇥u⇥z|command⇥d⇥cmOK⇥ok|key⇥d⇥u⇥kbF5⇥\-|$Q" 'key kbChar z' 'key kbEnter' 'key kbF5'
scr "rule 3: changed before that window's closed, with keys still waiting (z, the close icon, F5)" \
    "$H|changed⇥d⇥u⇥z|closed⇥d⇥cmClose⇥u⇥z⇥p⇥\-⇥c⇥0⇥r⇥0|key⇥\-⇥\-⇥kbF5⇥\-|$Q" 'key kbChar z' 'down 13 2' 'up 13 2' 'key kbF5'
fast off
kt_test_start "rule 7: a user's key between two replies (the scripted terminal between two commands)"
held "${B[@]}" "sync${T}a"
fvsv_events $(( ${#B[@]} + 1 )) 'key kbF7' 'run t_more' nothing 'run t_quit' nothing
t_more() { __FVS_Q[__FVS_QT]="sync${T}b" __FVS_QT=$(( __FVS_QT + 1 )); }
fvsv_main "&$HFD"
fva_noevents
unheld
if [[ $FVSV_OUT == "$H|sync⇥a|key⇥d⇥u⇥kbF7⇥\-|sync⇥b|$Q" ]]; then kt_test_pass ok; else kt_test_fail "got [$FVSV_OUT]"; fi
kt_test_start "D45: the first timed take of the dialog's lines runs out with them in the pipe: taken again, the terminal's first key (no gate) finds the dialog"
# (the take stubbed: the first timed take gives rc 2 and reads nothing — the
# 0.01 s ran out under load —, the others read untimed: the lines are there)
src=$(declare -f fv.serve._take)
eval "__t_take${src#fv.serve._take}"
TOUT=1
fv.serve._take() { if (( $# > 1 && TOUT > 0 )); then TOUT=$(( TOUT - 1 )); return 2; fi; __t_take "$1"; }
held "${B[@]}"
fva_events 'key kbF5' 'run t_quit' nothing
fvsv_main "&$HFD"
fva_noevents
unheld
eval "fv.serve._take${src#fv.serve._take}"
unset -f __t_take
if [[ $FVSV_OUT == "$H|key⇥d⇥u⇥kbF5⇥\-|$Q" && $TOUT == 0 ]]; then kt_test_pass ok; else kt_test_fail "got [$FVSV_OUT] tout $TOUT"; fi

kt_test_section "004: the marks (P5-6)"
kt_test_start "one slot per server loop depth: a mark of depth 2 is not read at depth 1, it is at depth 2; mkClear empties it; a foreign loop sets none"
t_slots() {
    local __fvs_own=1 o=''
    fv.serve._reset
    fv.drivers.clearEvent
    FV_EV_WHAT=evKeyDown FV_EV_KEY=kbF6
    __FVS_STK=(app d1); fv.serve._got
    __FVS_STK=(app); fv.serve._evts > "$TMP/s.ev"; o+="[$(<"$TMP/s.ev")]"
    __FVS_STK=(app d1); fv.serve._evts > "$TMP/s.ev"; o+="[$(<"$TMP/s.ev")]"
    fv.serve._got; fv.serve._mkClear 2; fv.serve._evts > "$TMP/s.ev"; o+="[$(<"$TMP/s.ev")]"
    __fvs_own=0; fv.serve._got; __fvs_own=1; fv.serve._evts > "$TMP/s.ev"; o+="[$(<"$TMP/s.ev")]"
    __FVS_STK=()
    fv.serve._reset
    REPLY=${o//$T/⇥}
}
t_slots
if [[ $REPLY == '[][key⇥\-⇥\-⇥kbF6⇥\-][][]' ]]; then kt_test_pass "$REPLY"; else kt_test_fail "$REPLY"; fi
fvsv_hooks on
case_ "dup.cmds with keys inside: F5 in the application, F6 in exec d1, F8 in exec d2 — each key once" \
    "$H|loop⇥server⇥1⇥1|ev⇥kbF5|key⇥\-⇥\-⇥kbF5⇥\-|loop⇥server⇥1⇥2|key⇥d1⇥\-⇥kbF6⇥\-|result⇥d1⇥cmCancel|key⇥d2⇥\-⇥kbF8⇥\-|result⇥d2⇥cmCancel|sync⇥s1|$Q" \
    "dialog${T}d1${T}${T}${T}30${T}8${T}One" "dialog${T}d2${T}${T}${T}30${T}8${T}Two" "press${T}kbF5" "exec${T}d1" "press${T}kbF6${T}kbEsc" "exec${T}d2" "press${T}kbF8${T}kbEsc" "sync${T}s1" quit
fvsv_status on
kt_test_start "none in a foreign loop: a menu box open (keys inside it), a drag by keys (the arrows): only the key after them"
printf '%s\n' tmenu "press${T}kbF10" "press${T}kbDown${T}kbEsc" "press${T}kbF6" "twin${T}w1" \
    "press${T}kbCtrlF5" "press${T}kbLeft${T}kbLeft${T}kbEnter" "press${T}kbF7" "sync${T}s" quit > "$TMP/c.cmds"
fvsv_main "$TMP/c.cmds"
evonly
if [[ $FVSV_OUT == 'key⇥\-⇥\-⇥kbF6⇥\-|key⇥\-⇥\-⇥kbF7⇥\-|sync⇥s' ]]; then kt_test_pass ok; else kt_test_fail "got [$FVSV_OUT] all [${FVSV_EV[*]//$T/⇥}]"; fi
fvsv_status off
fvsv_hooks off

kt_test_section "004: the injected input's checks"
case_ "press: every key name checked first (FV's key table: no key of a refused line is injected); no key: bad-args" \
    "$H|error⇥1⇥bad-key⇥kbBogus|error⇥2⇥bad-key⇥kbf5|error⇥3⇥bad-key⇥kbChar|error⇥4⇥bad-args⇥press KEY...|sync⇥s|$Q" \
    "press${T}kbF5${T}kbBogus" "press${T}kbf5" "press${T}kbChar" press "sync${T}s" quit
case_ "type: a control character refused (bad-text, nothing typed); more than one field: bad-args" \
    "$H|error⇥10⇥bad-text⇥a control character (press its key)|error⇥11⇥bad-text⇥a control character (press its key)|error⇥12⇥bad-args⇥type takes at most 1 fields (got 2)|sync⇥s|$Q" \
    "${B[@]}" "type${T}a\\tb" "type${T}a"$'\x01' "type${T}a${T}b" "sync${T}s" quit
case_ "click: X / Y / BUTTONS checked (bad-number), the 5th field is double or empty (bad-args), at most 4 fields" \
    "$H|error⇥1⇥bad-number⇥X 80 not in 0..79|error⇥2⇥bad-number⇥Y '-'|error⇥3⇥bad-number⇥BUTTONS 8 not in 1..7|error⇥4⇥bad-args⇥click: field 4 is double or empty|error⇥5⇥bad-args⇥click takes at most 4 fields (got 5)|error⇥6⇥bad-number⇥X ''|$Q" \
    "click${T}80${T}0" "click${T}0${T}-" "click${T}0${T}0${T}8" "click${T}0${T}0${T}1${T}triple" "click${T}0${T}0${T}1${T}double${T}x" click quit

kt_test_log "004_Events.sh completed"
