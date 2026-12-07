#!/usr/bin/env bash
# 005_Modal.sh - modal views (P5_DESIGN.md P5-8, §2.1, §5.3 rules 3 / 5 / 6,
# §6.2, R: H2 / H3 / M3; stage 5b-1): headless sessions in this shell
# (fv.serve.main) over command files:
#   * the critic's probes (H2) as golden outputs: dup.cmds (one `key
#     kbF5`), q.cmds (quit inside an exec: `result … cmCancel`, `bye`),
#     q2.cmds (`bye` only), eof.cmds (stdin's end inside an exec);
#   * exec: the first control focused the first time, the values checked
#     before `result ID COMMAND ID VALUE …` (rule 3), the view alive after
#     it (`exec` again, `get`), a dialog on the desktop brought up, the
#     checks (ids, kinds — a TWindow refused —, fields, no desktop), 33
#     levels refused;
#   * close of the top modal: `result … cmCancel`, then `closed`, both
#     before the next command's reply (rule 5, the queue stops); nested;
#     of a lower one: `not-top-modal`;
#   * M3 (nest.cmds): `already-modal`, `modal`, `not-in-modal`; focus inside
#     the modal; set / get / items on any view; `show` behind every window,
#     not selected, a `show` after the modal brings it up; the modal keeps
#     the focus over a show / hide / close of another window; hide of a
#     modal refused; the Current before an exec hidden or closed inside it:
#     the next window focused after; a nested exec of a dialog on the
#     desktop: the outer modal back in front after it;
#   * quit / stdin's end inside nested execs: every `result … cmCancel`, the
#     innermost first, then `bye` (rule 6);
#   * an exec run from a drained line draws its frames (the drain's hold);
#   * one case per foreign loop (H3, P5-15; with the test hooks: `loop KIND
#     OWN DEPTH`): a menu bar + box, dragView by keys, mouse tracking with a
#     held button (a button in an exec'd dialog), a modal a handler runs
#     (inside an exec too) — a foreign-loop verb inside (answered there), a
#     line that waits (`blocked`, run after the loop: the scripted terminal
#     ends it; the menu's is 007's), a quit behind a blocked head, stdin's
#     end with a blocked head (`bye eof`).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
H='hello⇥fvserve⇥1⇥80⇥24'
Q='bye⇥quit'
L1='loop⇥server⇥1⇥1' L2='loop⇥server⇥1⇥2'
# dialogs as the critic's files make them (centred, 30 x 8)
D1="dialog${T}d1${T}${T}${T}30${T}8${T}One" D2="dialog${T}d2${T}${T}${T}30${T}8${T}Two"

# case_ TITLE WANT LINE... — one session over LINE... (stdin a file), FVSV_OUT == WANT
case_() {
    local t=$1 w=$2
    shift 2
    printf '%s\n' "$@" > "$TMP/c.cmds"
    fvsv_main "$TMP/c.cmds"
    fvsv_check "$t" "$w"
}
# held LINE... — stdin held open after LINE... (a sleeping process
# substitution, the writer's end mark awaited), its fd in HFD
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
# hcase TITLE WANT LINE... — the same with stdin held open and the scripted
# terminal EVS once the lines are read (fvsv_events: the gate; its 'run t_quit'
# ends the session)
EVS=()
hcase() {
    local t=$1 w=$2
    shift 2
    held "$@"
    fvsv_events $# "${EVS[@]}"
    fvsv_main "&$HFD"
    fva_noevents
    unheld
    fvsv_check "$t" "$w"
}
# t5_xcmd — 005's test commands, then fvsv_xcmd's: `tz` → `z CURRENT
# VIEWS` (the desktop's Current, its subviews back to front: a server
# window's id, else #); `tfr` → `frames N` (FR: fv.video.updateScreen
# calls); `tmk` → `mk DEPTHS` (the mark slots set); `tsee N TEXT` → `see
# N 1|0` (TEXT on the screen's row N)
FR=0
t5_xcmd() {
    local k r=''
    case ${__FVS_F[0]} in
        tz)
            local -n __t5_l=${FV_DESKTOP}_views __t5_d=${FV_DESKTOP}_data
            for k in "${__t5_l[@]}"; do r+=" ${__FVS_V2ID[$k]:-#}"; done
            fv.serve._out z "${__FVS_V2ID[${__t5_d[Current]:-.}]:-#}" "${r# }" ;;
        tfr) fv.serve._out frames "$FR" ;;
        tmk) fv.serve._out mk "${!__FVS_MK[*]}" ;;
        tsee) fv.video.getRow "${__FVS_F[1]}"; r=0; if [[ $RESULT == *"${__FVS_F[2]}"* ]]; then r=1; fi; fv.serve._out see "${__FVS_F[1]}" "$r" ;;
        *) fvsv_xcmd ;;
    esac
}

kt_test_section "005: the critic's probes (H2), golden"
case_ "dup.cmds: one key kbF5, the two execs in turn, sync, bye" \
    "$H|key⇥\-⇥\-⇥kbF5⇥\-|result⇥d1⇥cmCancel|result⇥d2⇥cmCancel|sync⇥s1|$Q" \
    "$D1" "$D2" "press${T}kbF5" "exec${T}d1" "press${T}kbEsc" "exec${T}d2" "press${T}kbEsc" "sync${T}s1" quit
case_ "q.cmds: quit inside an exec -> result cmCancel, bye; the lines after quit not run" \
    "$H|result⇥d1⇥cmCancel|$Q" "$D1" "exec${T}d1" quit "dialog${T}after${T}${T}${T}30${T}8${T}X" "sync${T}afterquit"
case_ "q2.cmds: quit, bye only (the lines after it not run)" \
    "$H|$Q" "$D1" quit "dialog${T}d1${T}${T}${T}30${T}8${T}X" "sync${T}afterquit"
case_ "eof.cmds: stdin's end inside an exec -> result cmCancel, bye eof" \
    "$H|result⇥d1⇥cmCancel|bye⇥eof" "$D1" "exec${T}d1"

kt_test_section "005: exec"
# the dialog of t2.cmds: an input q, a default button ok
A=("dialog${T}d2${T}${T}${T}30${T}8${T}Ask" "input${T}q${T}d2${T}2${T}1${T}20${T}32" "button${T}ok${T}d2${T}2${T}3${T}10${T}OK${T}cmOK${T}default")
case_ "t2.cmds: the first control focused (type reaches it), sync inside (changed first), Enter -> result with the values; alive after (get)" \
    "$H|changed⇥d2⇥q⇥hi|sync⇥inside|result⇥d2⇥cmOK⇥q⇥hi|sync⇥after|value⇥q⇥hi|$Q" \
    "${A[@]}" "exec${T}d2" "type${T}hi" "sync${T}inside" "press${T}kbEnter" "sync${T}after" "get${T}q" quit
case_ "the values checked before result (rule 3): typed, then Esc in one burst -> changed, then result cmCancel with them" \
    "$H|changed⇥d2⇥q⇥ab|result⇥d2⇥cmCancel⇥q⇥ab|$Q" "${A[@]}" "exec${T}d2" "type${T}ab" "press${T}kbEsc" quit
case_ "what ends an exec: a button with another command does not (its command event, the modal goes on); the close icon does (cmCancel)" \
    "$H|command⇥e⇥cmFoo⇥f|sync⇥in|result⇥e⇥cmCancel|$Q" \
    "dialog${T}e${T}10${T}5${T}30${T}8${T}E" "button${T}f${T}e${T}2${T}2${T}10${T}Foo${T}cmFoo${T}default" "exec${T}e" \
    "press${T}kbEnter" "sync${T}in" "click${T}13${T}5" quit
case_ "exec again works (the view stays alive); the focus is not moved the second time; the id stays taken" \
    "$H|result⇥d2⇥cmCancel⇥q⇥\-|changed⇥d2⇥q⇥x|result⇥d2⇥cmOK⇥q⇥x|error⇥9⇥id-in-use⇥d2|$Q" \
    "${A[@]}" "exec${T}d2" "press${T}kbEsc" "exec${T}d2" "type${T}x" "press${T}kbEnter" "$D2" quit
fvsv_hooks on
__FVS_XCMD=t5_xcmd
case_ "a dialog on the desktop: brought up for its exec (not selected first), shown when hidden; the desktop's Current back after it" \
    "$H|$L1|z⇥w⇥# v w|$L2|z⇥v⇥# w v|view⇥v⇥0 0 20 6⇥v=1⇥d=0⇥cur=⇥own=1|result⇥v⇥cmCancel|z⇥w⇥# w v|$Q" \
    "dialog${T}v${T}0${T}0${T}20${T}6${T}V" "window${T}w${T}5${T}5${T}20${T}6${T}W" "show${T}v" "show${T}w" tz "hide${T}v" \
    "exec${T}v" tz "tview${T}v" "press${T}kbEsc" tz quit
case_ "a hidden dialog never shown: shown for its exec (in the desktop meanwhile), out of it after" \
    "$H|$L1|$L2|view⇥x⇥0 0 20 6⇥v=1⇥d=0⇥cur=⇥own=1|result⇥x⇥cmCancel|view⇥x⇥0 0 20 6⇥v=1⇥d=0⇥cur=⇥own=|$Q" \
    "dialog${T}x${T}0${T}0${T}20${T}6${T}X" "hide${T}x" "exec${T}x" "tview${T}x" "press${T}kbEsc" "tview${T}x" quit
case_ "the marks: an exec's depth leaves no slot set when it ends (the exit's mkClear), a key in it reported once" \
    "$H|$L1|mk⇥\-|$L2|key⇥d1⇥\-⇥kbF6⇥\-|result⇥d1⇥cmCancel|mk⇥\-|$Q" \
    "$D1" tmk "exec${T}d1" "press${T}kbF6${T}kbEsc" tmk quit
fvsv_hooks off
case_ "exec's checks: no id, a bad id, an unknown id, not a dialog (bad-kind: an input, a TWindow), a second field (bad-args)" \
    "$H|error⇥2⇥bad-id⇥\-|error⇥3⇥bad-id⇥a b|error⇥4⇥unknown-id⇥zz|error⇥6⇥bad-kind⇥exec q: input|error⇥8⇥bad-kind⇥exec w: window|error⇥9⇥bad-args⇥exec takes at most 1 fields (got 2)|$Q" \
    "${A[0]}" exec "exec${T}a b" "exec${T}zz" "input${T}q${T}d2${T}2${T}1${T}20${T}32" "exec${T}q" \
    "window${T}w${T}0${T}0${T}20${T}6${T}W" "exec${T}w" "exec${T}d2${T}x" quit
kt_test_start "no application (the in-process driver): exec refused (no desktop)"
fvsv_run "dialog${T}d${T}0${T}0${T}20${T}6${T}D"$'\n'"exec${T}d"$'\n'
if [[ $FVSV_OUT == 'error⇥2⇥refused⇥no desktop' ]]; then kt_test_pass ok; else kt_test_fail "$FVSV_OUT"; fi
fv.serve._reset
kt_test_start "32 modal views run nested, the 33rd is refused; quit unwinds the 32 (the innermost first)"
L=()
for i in $(seq 1 33); do L+=("dialog${T}m$i${T}${T}${T}20${T}6${T}M$i"); done
for i in $(seq 1 33); do L+=("exec${T}m$i"); done
L+=(quit)
want="$H|error⇥66⇥refused⇥more than 32 modal views"
for i in $(seq 32 -1 1); do want+="|result⇥m$i⇥cmCancel"; done
want+="|$Q"
printf '%s\n' "${L[@]}" > "$TMP/c.cmds"
fvsv_main "$TMP/c.cmds"
if [[ $FVSV_OUT == "$want" ]]; then kt_test_pass "${#FVSV_EV[@]} lines"; else kt_test_fail "got [${FVSV_OUT:0:300}]"; fi

kt_test_section "005: close of a modal (rule 5)"
case_ "close.cmds: close of the running modal -> result cmCancel, closed, then the next reply (sync), the id free" \
    "$H|result⇥d1⇥cmCancel|closed⇥d1⇥cmClose|sync⇥after|error⇥5⇥unknown-id⇥d1|$Q" \
    "$D1" "exec${T}d1" "close${T}d1" "sync${T}after" "get${T}d1" quit
case_ "close of the top modal with values: result and closed carry them; nothing of the queue runs in the ending loop" \
    "$H|changed⇥d2⇥q⇥hi|result⇥d2⇥cmCancel⇥q⇥hi|closed⇥d2⇥cmClose⇥q⇥hi|sync⇥s|error⇥8⇥unknown-id⇥q|$Q" \
    "${A[@]}" "exec${T}d2" "type${T}hi" "close${T}d2" "sync${T}s" "get${T}q" quit
fvsv_hooks on
case_ "nested: close of the inner one (its loop ends first, the next line runs in the outer's), then of the outer" \
    "$H|$L1|$L2|loop⇥server⇥1⇥3|result⇥d2⇥cmCancel|closed⇥d2⇥cmClose|sync⇥in-d1|result⇥d1⇥cmCancel|closed⇥d1⇥cmClose|sync⇥app|$Q" \
    "$D1" "$D2" "exec${T}d1" "exec${T}d2" "close${T}d2" "sync${T}in-d1" "close${T}d1" "sync${T}app" quit
fvsv_hooks off
case_ "close of a modal that is not the top one: not-top-modal (nothing ends); quit unwinds both" \
    "$H|error⇥5⇥not-top-modal⇥d1|sync⇥x|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|$Q" \
    "$D1" "$D2" "exec${T}d1" "exec${T}d2" "close${T}d1" "sync${T}x" quit

kt_test_section "005: the modal rules (M3)"
case_ "nest.cmds: exec of a running modal (already-modal), show of it (modal), focus outside the top modal (not-in-modal), close of a lower one (not-top-modal); quit: the inner result first" \
    "$H|error⇥6⇥already-modal⇥d1|error⇥7⇥modal⇥d1|error⇥8⇥not-in-modal⇥in|error⇥9⇥not-top-modal⇥d1|sync⇥x|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel⇥in⇥\-|$Q" \
    "$D1" "$D2" "input${T}in${T}d1${T}2${T}2${T}20${T}64" "exec${T}d1" "exec${T}d2" "exec${T}d1" "show${T}d1" "focus${T}in" \
    "close${T}d1" "sync${T}x" quit "sync${T}never"
case_ "focus inside the top modal: a control of it (typed into), not the window itself (not-in-modal)" \
    "$H|error⇥6⇥not-in-modal⇥d2|changed⇥d2⇥r⇥z|result⇥d2⇥cmCancel⇥q⇥\-⇥r⇥z|$Q" \
    "${A[@]}" "input${T}r${T}d2${T}2${T}5${T}20${T}32" "exec${T}d2" "focus${T}d2" "focus${T}r" "type${T}z" "press${T}kbEsc" quit
case_ "set / get / items of any view while a modal runs (a window behind it)" \
    "$H|value⇥o⇥set|value⇥l⇥1|result⇥d1⇥cmCancel|$Q" \
    "window${T}w${T}0${T}0${T}30${T}10${T}W" "input${T}o${T}w${T}1${T}1${T}10${T}20" "list${T}l${T}w${T}1${T}3${T}10${T}4" \
    "show${T}w" "$D1" "exec${T}d1" "set${T}o${T}set" "get${T}o" "items${T}l${T}set${T}a${T}b" "set${T}l${T}1" "get${T}l" "press${T}kbEsc" quit
fvsv_hooks on
__FVS_XCMD=t5_xcmd
case_ "show while a modal runs: behind every window (in front of the background), not selected; typing still reaches the modal; a show after it brings the window up and focuses its first control" \
    "$H|$L1|$L2|z⇥d2⇥# w2 d2|z⇥d2⇥# w w2 d2|changed⇥d2⇥q⇥k|result⇥d2⇥cmCancel⇥q⇥k|z⇥w2⇥# w w2|z⇥w⇥# w2 w|view⇥w⇥5 5 25 11⇥v=1⇥d=0⇥cur=wi⇥own=1|$Q" \
    "window${T}w${T}5${T}5${T}20${T}6${T}W" "input${T}wi${T}w${T}1${T}1${T}10${T}20" "window${T}w2${T}30${T}5${T}20${T}6${T}W2" "show${T}w2" \
    "${A[@]}" "exec${T}d2" tz "show${T}w" tz "type${T}k" "press${T}kbEsc" tz "show${T}w" tz "tview${T}w" quit
case_ "hide and close of another window while a modal runs: the modal keeps the focus (typing reaches it)" \
    "$H|$L1|$L2|z⇥d2⇥# w w2 d2|closed⇥w2⇥cmClose|z⇥d2⇥# w d2|changed⇥d2⇥q⇥ab|result⇥d2⇥cmCancel⇥q⇥ab|$Q" \
    "window${T}w${T}5${T}5${T}20${T}6${T}W" "window${T}w2${T}30${T}5${T}20${T}6${T}W2" "show${T}w" "show${T}w2" \
    "${A[@]}" "exec${T}d2" tz "hide${T}w" "close${T}w2" tz "type${T}ab" "press${T}kbEsc" quit
# W3: a window behind; W: the Current before the exec
W3=("window${T}w3${T}40${T}0${T}20${T}6${T}W3" "input${T}i3${T}w3${T}1${T}1${T}10${T}20" "show${T}w3")
W=("window${T}w${T}0${T}0${T}20${T}6${T}W" "input${T}wi${T}w${T}1${T}1${T}10${T}20" "show${T}w")
case_ "the Current before the exec hidden inside it: when the modal ends the focus goes to the next window (w3), as without a modal" \
    "$H|$L1|$L2|result⇥d1⇥cmCancel|z⇥w3⇥# w3 w|ev⇥kbChar|changed⇥w3⇥i3⇥x|$L1|$Q" \
    "${W3[@]}" "${W[@]}" "$D1" "exec${T}d1" "hide${T}w" "press${T}kbEsc" tz "type${T}x" quit
case_ "the Current before the exec closed inside it: the same (w3 focused)" \
    "$H|$L1|$L2|closed⇥w⇥cmClose⇥wi⇥\-|result⇥d1⇥cmCancel|z⇥w3⇥# w3|ev⇥kbChar|changed⇥w3⇥i3⇥y|$L1|$Q" \
    "${W3[@]}" "${W[@]}" "$D1" "exec${T}d1" "close${T}w" "press${T}kbEsc" tz "type${T}y" quit
case_ "a nested exec of a dialog on the desktop: when it ends the outer modal is back in front (z; its title over v on the screen); keys reach it" \
    "$H|$L1|$L2|z⇥d1⇥# v d1|loop⇥server⇥1⇥3|z⇥v⇥# d1 v|result⇥v⇥cmCancel|z⇥d1⇥# v d1|see⇥8⇥1|key⇥d1⇥\-⇥kbF6⇥\-|$L2|result⇥d1⇥cmCancel|$Q" \
    "dialog${T}v${T}0${T}0${T}40${T}12${T}V" "show${T}v" "$D1" "exec${T}d1" tz "exec${T}v" tz "press${T}kbEsc" tz \
    "tsee${T}8${T}One" "press${T}kbF6${T}kbEsc" quit
case_ "hide of a running modal: refused (modal), as its show; it stays visible" \
    "$H|$L1|$L2|error⇥3⇥modal⇥d1|view⇥d1⇥25 8 55 16⇥v=1⇥d=0⇥cur=⇥own=1|error⇥5⇥modal⇥d1|result⇥d1⇥cmCancel|$Q" \
    "$D1" "exec${T}d1" "hide${T}d1" "tview${T}d1" "show${T}d1" "press${T}kbEsc" quit
fvsv_hooks off
__FVS_XCMD=''

kt_test_section "005: quit and stdin's end inside nested execs (rule 6)"
case_ "quit inside nested execs: the inner result first, then the outer, then bye; the line after quit not run" \
    "$H|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|$Q" "$D1" "$D2" "exec${T}d1" "exec${T}d2" quit "sync${T}x"
case_ "stdin's end inside nested execs: the same, bye eof" \
    "$H|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|bye⇥eof" "$D1" "$D2" "exec${T}d1" "exec${T}d2"

kt_test_section "005: an exec from a drained line draws (the drain's hold)"
kt_test_start "the dialog an exec runs is drawn before the next line runs inside it (a frame since the sync), and reaches the frame file"
fvw_wrap FR fv.video.updateScreen
__FVS_XCMD=t5_xcmd
printf '%s\n' "dialog${T}d1${T}${T}${T}30${T}8${T}Zq7" "sync${T}a" tfr "exec${T}d1" tfr "press${T}kbEsc" tfr quit > "$TMP/c.cmds"
FR=0
fvsv_main "$TMP/c.cmds" --fv-out "$TMP/frames.out"
__FVS_XCMD=''
fvw_unwrap fv.video.updateScreen
fr=$(<"$TMP/frames.out")
o=${FVSV_OUT//frames⇥/}
IFS='|' read -r -a f <<< "$o"
if [[ ${#f[@]} == 7 && ${f[2]} -lt ${f[3]} && $fr == *Zq7* ]]; then kt_test_pass "$o"; else kt_test_fail "out [$FVSV_OUT] Zq7 in the frames: $([[ $fr == *Zq7* ]] && echo yes || echo no)"; fi

kt_test_section "005: the foreign loops (H3, P5-15)"
fvsv_hooks on
# the dialog b1 of the mouse cases: at 10 5, its button b (cmOK) at 13..22 on rows 8 / 9
MB=("dialog${T}b1${T}10${T}5${T}30${T}8${T}B" "button${T}b${T}b1${T}2${T}2${T}10${T}Go" "exec${T}b1")
case_ "mouse tracking (a held button in an exec'd dialog): 'mouse'; sync inside; a click releases it: pressed -> result cmOK" \
    "$H|$L1|$L2|loop⇥mouse⇥0⇥2|sync⇥m|$L2|result⇥b1⇥cmOK|sync⇥after|$Q" \
    "${MB[@]}" "tdown${T}15${T}8" "sync${T}m" "click${T}15${T}8" "sync${T}after" quit
EVS=(nothing 'up 15 8' 'run t_quit' nothing)
hcase "mouse tracking: note blocked (once), runs after the button's release (the scripted terminal), in the application's loop" \
    "$H|$L1|$L2|loop⇥mouse⇥0⇥2|blocked⇥5⇥note⇥mouse|$L2|result⇥b1⇥cmOK|note⇥x|$Q" \
    "${MB[@]}" "tdown${T}15${T}8" "note${T}x"
case_ "mouse tracking: a quit behind a blocked head ends the session at once (the button not pressed: cmCancel)" \
    "$H|$L1|$L2|loop⇥mouse⇥0⇥2|result⇥b1⇥cmCancel|$Q" "${MB[@]}" "tdown${T}15${T}8" "note${T}x" quit "sync${T}y"
case_ "mouse tracking a command runs (fv.views.mouseEvent): 'mouse'; sync inside; a quit behind a blocked note ends it" \
    "$H|$L1|loop⇥mouse⇥0⇥1|sync⇥m|mouse-done⇥evNothing|$Q" tmouse "sync${T}m" "note${T}x" quit
case_ "mouse tracking: stdin's end with a blocked head -> bye eof (blocked once)" \
    "$H|$L1|$L2|loop⇥mouse⇥0⇥2|blocked⇥5⇥note⇥mouse|result⇥b1⇥cmCancel|bye⇥eof" "${MB[@]}" "tdown${T}15${T}8" "note${T}x"

case_ "a modal a handler runs (not on the exec stack): 'modal'; sync and press run there, note after it" \
    "$H|$L1|loop⇥modal⇥0⇥1|sync⇥a|result⇥d1⇥cmCancel|note⇥after|$Q" \
    "tmodal${T}d1" "sync${T}a" "press${T}kbEsc" "note${T}after" quit
case_ "a handler's modal inside an exec (3 frames, stack 2): 'modal'; sync runs there, note after it in the exec" \
    "$H|$L1|$L2|loop⇥modal⇥0⇥2|sync⇥a|result⇥d2⇥cmCancel|note⇥in-d1|$L2|result⇥d1⇥cmCancel|note⇥app|$Q" \
    "$D1" "exec${T}d1" "tmodal${T}d2" "sync${T}a" "press${T}kbEsc" "note${T}in-d1" "press${T}kbEsc" "note${T}app" quit
EVS=(nothing nothing 'key kbEsc' 'run t_quit' nothing)
hcase "a handler's modal inside an exec: note blocked (once), runs in the exec after the modal ended (Esc from the terminal)" \
    "$H|$L1|$L2|loop⇥modal⇥0⇥2|blocked⇥4⇥note⇥modal|result⇥d2⇥cmCancel|note⇥x|result⇥d1⇥cmCancel|$Q" \
    "$D1" "exec${T}d1" "tmodal${T}d2" "note${T}x"
case_ "a modal a handler runs: a quit behind a blocked head ends the session (the modal and the exec end with cmCancel)" \
    "$H|$L1|$L2|loop⇥modal⇥0⇥2|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|$Q" "$D1" "exec${T}d1" "tmodal${T}d2" "note${T}x" quit
case_ "a handler's modal inside an exec: stdin's end with a blocked head -> both end (inner first), bye eof" \
    "$H|$L1|$L2|loop⇥modal⇥0⇥2|blocked⇥4⇥note⇥modal|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|bye⇥eof" \
    "$D1" "exec${T}d1" "tmodal${T}d2" "note${T}x" "press${T}kbEsc"

fvsv_status on
# (the menu's blocked line run after the loop: 007's "a blocked head over many wakes")
case_ "a menu box (F10 -> the bar): 'menu'; sync runs inside; Enter Enter chooses One; its command comes before the next reply" \
    "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|sync⇥in-menu|$L1|evc⇥cmOne|command⇥\-⇥cmOne⇥\-|note⇥after|$Q" \
    tmenu "press${T}kbF10" "sync${T}in-menu" "press${T}kbEnter${T}kbEnter" "note${T}after" quit
case_ "a menu box: a quit behind a blocked head ends the session at once (the lines before it dropped)" \
    "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|$Q" tmenu "press${T}kbF10" "note${T}x" "sync${T}y" quit "note${T}z"
case_ "a menu box: note blocked (once), stdin's end with a blocked head -> bye eof" \
    "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|blocked⇥3⇥note⇥menu|bye⇥eof" \
    tmenu "press${T}kbF10" "note${T}x" "sync${T}y" "press${T}kbEsc"

case_ "a drag by keys (Ctrl+F5 -> cmResize -> dragView): 'drag'; sync inside; the arrows move the window; then own again" \
    "$H|$L1|bounds⇥w1⇥10 3 50 15|ev⇥kbCtrlF5|evc⇥cmResize|loop⇥drag⇥0⇥1|sync⇥in-drag|$L1|bounds⇥w1⇥8 3 48 15|$Q" \
    "twin${T}w1" "tbounds${T}w1" "press${T}kbCtrlF5" "sync${T}in-drag" "press${T}kbLeft${T}kbLeft${T}kbEnter" "tbounds${T}w1" quit
EVS=(nothing nothing 'key kbLeft' 'key kbEnter' 'run t_quit' nothing)
hcase "a drag by keys: note blocked (once), runs after the drag ended (the terminal's Left, Enter)" \
    "$H|$L1|ev⇥kbCtrlF5|evc⇥cmResize|loop⇥drag⇥0⇥1|blocked⇥3⇥note⇥drag|$L1|note⇥x|bounds⇥w1⇥9 3 49 15|$Q" \
    "twin${T}w1" "press${T}kbCtrlF5" "note${T}x" "tbounds${T}w1"
case_ "a drag by keys: a quit behind a blocked head ends the session at once" \
    "$H|$L1|ev⇥kbCtrlF5|evc⇥cmResize|loop⇥drag⇥0⇥1|$Q" "twin${T}w1" "press${T}kbCtrlF5" "note${T}x" quit
case_ "a drag by keys: twin blocked (once), the key behind it never runs, stdin's end -> bye eof" \
    "$H|$L1|ev⇥kbCtrlF5|evc⇥cmResize|loop⇥drag⇥0⇥1|blocked⇥3⇥twin⇥drag|bye⇥eof" \
    "twin${T}w1" "press${T}kbCtrlF5" "twin${T}w2" "press${T}kbEnter"
fvsv_status off
fvsv_hooks off

kt_test_log "005_Modal.sh completed"
