#!/usr/bin/env bash
# 008_Menus.sh - the status line and the menu bar (P5_DESIGN.md §2.1 rows
# `status` / `menubar`, Q3 (b), §8 row 008, stage 5b-3): headless sessions
# in this shell (fv.serve.main) over command files:
#   * `status TEXT KEY COMMAND …`: the line on the last row (`dump`), the
#     desktop above it; its keys (shown, hidden, click-only), a click on an
#     item and Alt+F3 → cmClose (`closed`) through `press` / `click`; a
#     second `status` replaces it (the old keys free again), none removes
#     it; TProgram's default line replaced;
#   * `menubar WORD…`: fv.menus.menuBar's list, the bar on row 0, the
#     desktop below it; a mapped key, Alt + a hot letter + Enter → its
#     `command⇥\-⇥cmX⇥\-`; replace, remove; both at once;
#   * the windows keep their bounds (desktop-relative) when the desktop is
#     re-laid; centred windows centred on the new desktop;
#   * cmQuit (a status key, a menu item, a button) → `command`, the session
#     goes on (the client decides: `quit`);
#   * the checks before anything changes: the triples' count, fv.menus'
#     parser's reason (`bad-args`, nothing on stderr), key names (`bad-key`),
#     command names (`bad-command`), control characters dropped from texts;
#     no application: `refused`;
#   * the foreign-loop rule (P5-15): `menubar` / `status` while a menu box is
#     open → `blocked`, run after the menu closed; a quit behind it; stdin's
#     end with it blocked (`bye eof`).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
H='hello⇥fvserve⇥1⇥80⇥24'
Q='bye⇥quit'

# t8_xcmd — 008's test commands, then fvsv_xcmd's: `tdesk` → `desk AX AY BX
# BY` (the desktop's bounds); `trow N` → `row N TEXT` (one screen row, its
# trailing blanks cut)
t8_xcmd() {
    case ${__FVS_F[0]} in
        tdesk) fv.views.getBounds "$FV_DESKTOP"; fv.serve._out desk "$RESULT" ;;
        trow)
            fv.video.getRow "${__FVS_F[1]}"
            local r=$RESULT
            while [[ $r == *' ' ]]; do r=${r% }; done
            fv.serve._out row "${__FVS_F[1]}" "$r" ;;
        *) fvsv_xcmd ;;
    esac
}
__FVS_XCMD=t8_xcmd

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

SL="status${T}~F2~ Save${T}kbF2${T}cmSave${T}~Alt-X~ Exit${T}kbAltX${T}cmQuit${T}${T}kbF9${T}cmNine${T}Click${T}${T}cmClick"
ROW23='row⇥23⇥ F2 Save  Alt-X Exit  Click'
MB="menubar${T}sub${T}~F~ile${T}item${T}~O~pen${T}F3${T}kbF3${T}cmOpen${T}0${T}line${T}item${T}E~x~it${T}${T}${T}cmQuit${T}0${T}end${T}item${T}~H~elp${T}${T}kbF1${T}cmHelp${T}"
W="window${T}w${T}5${T}3${T}30${T}10${T}W"
BG=$(printf '░%.0s' {1..80})
ROWBG="row⇥23⇥$BG"

kt_test_section "008: status"
case_ "the line on the last row, the desktop above it (0 0 80 23); a window keeps its bounds; removed: the desktop back to 24 rows" \
    "$H|desk⇥0 0 80 24|view⇥w⇥5 3 35 13⇥v=1⇥d=0⇥cur=⇥own=1|desk⇥0 0 80 23|$ROW23|view⇥w⇥5 3 35 13⇥v=1⇥d=0⇥cur=⇥own=1|desk⇥0 0 80 24|$ROWBG|$Q" \
    "$W" "show${T}w" tdesk "tview${T}w" "$SL" tdesk "trow${T}23" "tview${T}w" status tdesk "trow${T}23" quit
case_ "its keys (shown, hidden) → command \\- cmX \\-; a key it does not have → key; a click on an item → its command" \
    "$H|command⇥\-⇥cmSave⇥\-|command⇥\-⇥cmNine⇥\-|key⇥\-⇥\-⇥kbF3⇥\-|command⇥\-⇥cmClick⇥\-|command⇥\-⇥cmSave⇥\-|sync⇥s|$Q" \
    "$SL" "press${T}kbF2" "press${T}kbF9${T}kbF3" "click${T}23${T}23" "click${T}2${T}23" "sync${T}s" quit
case_ "cmQuit from a status key: a command event, the session goes on until the client's quit" \
    "$H|command⇥\-⇥cmQuit⇥\-|sync⇥after|$Q" "$SL" "press${T}kbAltX" "sync${T}after" quit
case_ "a second status replaces the first (its text, its keys; the old ones free again); the desktop stays 0 0 80 23" \
    "$H|row⇥23⇥ F4 Go|desk⇥0 0 80 23|command⇥\-⇥cmGo⇥\-|key⇥\-⇥\-⇥kbF2⇥\-|sync⇥s|$Q" \
    "$SL" "status${T}~F4~ Go${T}kbF4${T}cmGo" "trow${T}23" tdesk "press${T}kbF4${T}kbF2" "sync${T}s" quit
case_ "removed: its keys are keys again, row 23 the desktop's" \
    "$H|key⇥\-⇥\-⇥kbF2⇥\-|$ROWBG|$Q" "$SL" status "press${T}kbF2" "trow${T}23" quit
fvsv_status on
case_ "TProgram's default line (F10, Alt+F3 …) replaced: F10 is a key now, the new item works" \
    "$H|key⇥\-⇥\-⇥kbF10⇥\-|command⇥\-⇥cmGo⇥\-|row⇥23⇥ F4 Go|sync⇥s|$Q" \
    "status${T}~F4~ Go${T}kbF4${T}cmGo" "press${T}kbF10${T}kbF4" "trow${T}23" "sync${T}s" quit
fvsv_status off
case_ "Alt+F3 with a status that has kbAltF3 cmClose: the window closed by the user (closed); without it: a key" \
    "$H|closed⇥w⇥cmClose|key⇥w⇥\-⇥kbAltF3⇥\-|sync⇥s|$Q" \
    "status${T}${T}kbAltF3${T}cmClose" "$W" "show${T}w" "press${T}kbAltF3" "status${T}Go${T}kbF4${T}cmGo" "$W" "show${T}w" "press${T}kbAltF3" "sync${T}s" quit

kt_test_section "008: menubar"
case_ "the bar on row 0, the desktop below it (0 1 80 24); a window keeps its bounds (one row lower on the screen); removed: back to row 0" \
    "$H|row⇥0⇥ File  Help|desk⇥0 1 80 24|view⇥w⇥5 3 35 13⇥v=1⇥d=0⇥cur=⇥own=1|desk⇥0 0 80 24|view⇥w⇥5 3 35 13⇥v=1⇥d=0⇥cur=⇥own=1|$Q" \
    "$W" "show${T}w" "$MB" "trow${T}0" tdesk "tview${T}w" menubar tdesk "tview${T}w" quit
case_ "a mapped key, Alt + the hot letter then Enter (the box), a top-level item's key → command \\- cmX \\-" \
    "$H|command⇥\-⇥cmOpen⇥\-|command⇥\-⇥cmOpen⇥\-|command⇥\-⇥cmHelp⇥\-|sync⇥s|$Q" \
    "$MB" "press${T}kbF3" "press${T}kbAltF${T}kbEnter" "press${T}kbF1" "sync${T}s" quit
case_ "cmQuit from a menu item (File > Exit): a command event, the session goes on" \
    "$H|command⇥\-⇥cmQuit⇥\-|sync⇥after|$Q" "$MB" "press${T}kbAltF" "type${T}x" "sync${T}after" quit
case_ "F10 with kbF10 cmMenu in the status line: no bar → command \\- cmMenu \\-; with a bar it opens it (sync inside, Enter chooses Go)" \
    "$H|command⇥\-⇥cmMenu⇥\-|sync⇥in|command⇥\-⇥cmGo⇥\-|sync⇥c|$Q" \
    "status${T}${T}kbF10${T}cmMenu" "press${T}kbF10" "menubar${T}item${T}~G~o${T}${T}${T}cmGo${T}0" "press${T}kbF10" "sync${T}in" "press${T}kbEnter" "sync${T}c" quit
case_ "a second menubar replaces the first (its row, its keys: kbF3 a key again)" \
    "$H|row⇥0⇥ Go|command⇥\-⇥cmGo⇥\-|key⇥\-⇥\-⇥kbF3⇥\-|sync⇥s|$Q" \
    "$MB" "menubar${T}item${T}~G~o${T}${T}kbF4${T}cmGo${T}0" "trow${T}0" "press${T}kbF4${T}kbF3" "sync${T}s" quit
case_ "both: the desktop 0 1 80 23; a centred window centred on it; the bar removed, then the line: back to 0 0 80 24" \
    "$H|desk⇥0 1 80 23|view⇥c⇥25 6 55 16⇥v=1⇥d=0⇥cur=⇥own=1|desk⇥0 0 80 23|desk⇥0 0 80 24|$Q" \
    "$SL" "$MB" tdesk "window${T}c${T}${T}${T}30${T}10${T}C" "show${T}c" "tview${T}c" menubar tdesk status tdesk quit

kt_test_section "008: the checks"
case_ "status: not triples → bad-args; a bad key → bad-key; a bad / empty command → bad-command; the line before kept" \
    "$H|error⇥2⇥bad-args⇥status TEXT KEY COMMAND ...: the fields come as triples (got 2)|error⇥3⇥bad-key⇥kbBogus|error⇥4⇥bad-key⇥F2|error⇥5⇥bad-command⇥Save|error⇥6⇥bad-command⇥\-|$ROW23|$Q" \
    "$SL" "status${T}a${T}kbF2" "status${T}a${T}kbBogus${T}cmA" "status${T}a${T}F2${T}cmA" "status${T}a${T}kbF2${T}Save" "status${T}a${T}kbF2${T}" "trow${T}23" quit
case_ "menubar: fv.menus' reason (bad-args, nothing on stderr), bad key, bad command; the bar before kept" \
    "$H|error⇥2⇥bad-args⇥menubar: a 'sub' without its 'end'|error⇥3⇥bad-args⇥menubar: 'bogus' is not item, line, sub or end|error⇥4⇥bad-args⇥menubar: 'item' takes TEXT PARAM KEY CMD HELPCTX (left over: a)|error⇥5⇥bad-key⇥kbNope|error⇥6⇥bad-command⇥Open|error⇥7⇥bad-args⇥menubar: item 'a': '\$(touch P)' is not a command name (letters, digits, _)|row⇥0⇥ File  Help|$Q" \
    "$MB" "menubar${T}sub${T}x" "menubar${T}bogus" "menubar${T}item${T}a" "menubar${T}item${T}a${T}${T}kbNope${T}cmA${T}0" \
    "menubar${T}item${T}a${T}${T}${T}Open${T}0" "menubar${T}item${T}a${T}${T}${T}\$(touch P)${T}0" "trow${T}0" quit
kt_test_start "no file made by a command-name field (the text is data)"
if [[ ! -e P && ! -e $TMP/P ]]; then kt_test_pass ok; else kt_test_fail "P exists"; rm -f P; fi
case_ "control characters dropped from the texts (status and menu)" \
    "$H|row⇥23⇥ ab|row⇥0⇥ cd|$Q" \
    "status${T}a"$'\x01'"b${T}kbF2${T}cmA" "menubar${T}item${T}c"$'\x02'"d${T}${T}${T}cmB${T}0" "trow${T}23" "trow${T}0" quit
fvsv_run "status${T}a${T}kbF2${T}cmA"$'\n'"menubar"$'\n'
fvsv_check "no application (the in-process driver): refused" "error⇥1⇥refused⇥no application|error⇥2⇥refused⇥no application"
case_ "cmQuit from a button: a command event (its id, its window), the session goes on" \
    "$H|command⇥w⇥cmQuit⇥b|sync⇥s|$Q" "$W" "button${T}b${T}w${T}1${T}1${T}10${T}Q${T}cmQuit" "show${T}w" "press${T}kbEnter" "sync${T}s" quit

kt_test_section "008: a menu box open (the foreign-loop rule)"
case_ "sync runs in the box; a quit behind a blocked menubar ends the session at once" \
    "$H|sync⇥in|$Q" "$MB" "press${T}kbAltF" "sync${T}in" "menubar" "status" quit
case_ "menubar blocked (once), stdin's end with it blocked → bye eof" \
    "$H|blocked⇥3⇥menubar⇥menu|bye⇥eof" "$MB" "press${T}kbAltF" "menubar" "press${T}kbEsc"
kt_test_start "status blocked (once), run after the box closed (the terminal's Enter chose Open: its command first)"
held "$MB" "press${T}kbAltF" "$SL" "trow${T}23"
fvsv_events 4 nothing nothing nothing 'key kbEnter' nothing 'run t_quit' nothing
fvsv_main "&$HFD"
fva_noevents
unheld
if [[ $FVSV_OUT == "$H|blocked⇥3⇥status⇥menu|command⇥\-⇥cmOpen⇥\-|$ROW23|$Q" ]]; then kt_test_pass ok; else kt_test_fail "got [$FVSV_OUT]"; fi

__FVS_XCMD=''
kt_test_log "008_Menus.sh completed"
