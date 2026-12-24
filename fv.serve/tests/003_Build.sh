#!/usr/bin/env bash
# 003_Build.sh - the commands that build views (P5_DESIGN.md §2, §6.2-6.3,
# §8 row 003; stage 5a-3): headless sessions in this shell (fv.serve.main,
# 40x12) over command files, with the test hooks `tview ID` (bounds,
# sfVisible, sfDisabled, Current, owner) and `tlive` (live __fvs_* views,
# __SVFV_* arrays):
#   * every building command → `dump` compared with the expected rows: a
#     centred dialog (the login form: labels, inputs, a password, a check
#     box, a default button), a window at X Y with a number (a two-line text,
#     radio buttons, check boxes, a multi list with its bar, a button);
#   * coordinates (inside the frame: + 1; a button 2 rows), centring;
#   * show: inserted, the first selectable control focused (a disabled one
#     skipped) the first time only; a hidden window shown again; a window
#     brought up; hide;
#   * set / get / getall per kind (§2.2), items set / add, title, enable,
#     focus; close (`closed` with the values, the ids free again, no view or
#     array left); no view left after a session that closes nothing;
#   * dump / show without a screen (the in-process driver): refused;
#   * bad args (field counts, optional words, value shapes), unknown and bad
#     ids, ids in use, wrong kinds;
#   * every range bound of §6.3 (lo-1, lo, hi, hi+1 per kind), the indexes
#     against the items, a non-number and an injection in a number field;
#     a text field that looks like code (shown as it is, never run) and
#     control characters dropped from display texts.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
cd "$TMP" || exit 1
T=$'\t'
__FVS_XCMD=fvsv_xcmd

# L FIELD... — one command line added to CMDS
CMDS=''
L() { local IFS=$'\t'; CMDS+="$*"$'\n'; }
# go — one session (40x12) over CMDS + quit (CMDS emptied): OUT = its events
# without hello and bye, `|` between them, TAB as ⇥, each dump as `dump`;
# DUMP[k] = the k-th dump's rows, `|` after each; RC the session's rc
go() {
    local l d=''
    printf '%squit\n' "$CMDS" > "$TMP/b.cmds"
    CMDS=''
    fvsv_main "$TMP/b.cmds" --fv-size 40x12
    OUT='' DUMP=() RC=$FVSV_RC
    for l in "${FVSV_EV[@]}"; do
        case $l in
            "hello${T}"*) ;;
            "bye${T}quit") ;;
            "row${T}"*) l=${l#row$T}; d+=${l#*$T}'|' ;;
            "dump${T}end") DUMP+=("$d"); d=''; OUT+=${OUT:+|}dump ;;
            *) OUT+=${OUT:+|}${l//$T/⇥} ;;
        esac
    done
}
# ck TITLE GOT WANT
ck() {
    kt_test_start "$1"
    if [[ $2 == "$3" ]]; then kt_test_pass "${2:0:200}"; else kt_test_fail "got [${2:0:700}] want [${3:0:700}]"; fi
}
# scr ROW... — REPLY = the rows, `|` after each (a DUMP entry)
scr() { local IFS='|'; REPLY="$*|"; }
B='░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░'

kt_test_section "003: building, dump"
L dialog d1 '' '' 30 9 Login
L input u d1 8 1 18 32 bob
L label lu d1 1 1 6 '~U~ser' u
L input p d1 8 3 18 32 sec password
L label lp d1 1 3 6 '~P~ass' p
L check c d1 1 5 14 1 Remember
L button ok d1 16 5 10 OK '' default
L show d1
L tview d1
L tview u
L tview ok
L getall d1
L dump
go
scr "$B" \
    '░░░░░╔═[■]══════ Login ═══════════╗░░░░░' \
    '░░░░░║                            ║░░░░░' \
    '░░░░░║  User   bob                ║░░░░░' \
    '░░░░░║                            ║░░░░░' \
    '░░░░░║  Pass   ***                ║░░░░░' \
    '░░░░░║                            ║░░░░░' \
    '░░░░░║  [ ] Remember      OK   ▄  ║░░░░░' \
    '░░░░░║                 ▀▀▀▀▀▀▀▀▀  ║░░░░░' \
    '░░░░░╚════════════════════════════╝░░░░░' \
    "$B" "$B"
ck "the login form (a centred dialog, labels, inputs, a password, a check box, a default button): dump" "${DUMP[0]-}" "$REPLY"
ck "the dialog centred on the desktop ((40-30)/2, (12-9)/2), shown (an owner), its first selectable control focused (u, not the label)" \
    "${OUT%%|view⇥u*}" 'view⇥d1⇥5 1 35 10⇥v=1⇥d=0⇥cur=u⇥own=1'
ck "a control's bounds: X Y inside the frame (+ 1), W; a button 2 rows (its shadow)" \
    "$(x=${OUT#*|}; printf '%s' "${x%%|values*}")" 'view⇥u⇥9 2 27 3⇥v=1⇥d=0⇥cur=⇥own=1|view⇥ok⇥17 6 27 8⇥v=1⇥d=0⇥cur=⇥own=1'
ck "getall: the controls with a value, in their order (labels and buttons have none)" "$(x=${OUT#*values}; printf '%s' "values${x%%|dump*}")" 'values⇥d1⇥u⇥bob⇥p⇥sec⇥c⇥0'
ck "the session's rc" "$RC" 0

L window w1 2 1 30 10 Win 3
L text t1 w1 0 0 20 2 'line one\nline two'
L radio r w1 0 3 12 3 Alpha Beta Gamma
L check c w1 13 3 14 2 One Two
L list l w1 13 5 14 3 multi
L items l set a b c d e
L button b w1 0 6 10 Go cmGo
L show w1
L tview w1
L tview l
L dump
L set r 2
L set c 11
L set l 3 1 4
L get l
L getall w1
L dump
L close w1
L tlive
go
scr "$B" \
    '░░╔═[■]═══════ Win ══════3═[↑]═╗░░░░░░░░' \
    '░░║line one                    ║░░░░░░░░' \
    '░░║line two                    ║░░░░░░░░' \
    '░░║                            ║░░░░░░░░' \
    '░░║ (*) Alpha    [ ] One       ║░░░░░░░░' \
    '░░║ ( ) Beta     [ ] Two       ║░░░░░░░░' \
    '░░║ ( ) Gamma    a           ▲ ║░░░░░░░░' \
    '░░║    Go   ▄    b           ■ ║░░░░░░░░' \
    '░░║ ▀▀▀▀▀▀▀▀▀    c           ▼ ║░░░░░░░░' \
    '░░╚═══════════════════════════─┘░░░░░░░░' \
    "$B"
ck "a window at X Y with its number; a two-line text, radio buttons, check boxes, a list with its bar (the last column), a button: dump" "${DUMP[0]-}" "$REPLY"
scr "$B" \
    '░░╔═[■]═══════ Win ══════3═[↑]═╗░░░░░░░░' \
    '░░║line one                    ║░░░░░░░░' \
    '░░║line two                    ║░░░░░░░░' \
    '░░║                            ║░░░░░░░░' \
    '░░║ ( ) Alpha    [X] One       ║░░░░░░░░' \
    '░░║ ( ) Beta     [X] Two       ║░░░░░░░░' \
    '░░║ (*) Gamma    b           ▲ ║░░░░░░░░' \
    '░░║    Go   ▄    c           ■ ║░░░░░░░░' \
    '░░║ ▀▀▀▀▀▀▀▀▀    d           ▼ ║░░░░░░░░' \
    '░░╚═══════════════════════════─┘░░░░░░░░' \
    "$B"
ck "after set (radio 2, check 11, list focused 3 marked 1 4): dump (the list scrolled to its focused item)" "${DUMP[1]-}" "$REPLY"
ck "the events: bounds (the list W - 1: its bar), first control focused, value / values, closed with the values, nothing left" "$OUT" \
    'view⇥w1⇥2 1 32 11⇥v=1⇥d=0⇥cur=r⇥own=1|view⇥l⇥14 6 27 9⇥v=1⇥d=0⇥cur=⇥own=1|dump|value⇥l⇥3 1 4|values⇥w1⇥r⇥2⇥c⇥11⇥l⇥3 1 4|dump|closed⇥w1⇥cmClose⇥r⇥2⇥c⇥11⇥l⇥3 1 4|live⇥0⇥0'

kt_test_section "003: show, hide, focus"
L dialog d2 0 0 20 6 A
L text t d2 0 0 10 1 hi
L button b1 d2 0 2 8 One
L button b2 d2 10 2 8 Two
L enable b1 0
L show d2
L tview d2
L enable b1 1
L focus b1
L tview d2
L hide d2
L tview d2
L show d2
L tview d2
L dialog d3 0 0 10 4 B
L show d3
L dump
L show d2
L dump
L hide b2
L tview b2
go
ck "show: the first selectable control (b1 disabled: b2); focus; hide; shown again, not refocused" \
    "${OUT//|dump/}" 'view⇥d2⇥0 0 20 6⇥v=1⇥d=0⇥cur=b2⇥own=1|view⇥d2⇥0 0 20 6⇥v=1⇥d=0⇥cur=b1⇥own=1|view⇥d2⇥0 0 20 6⇥v=0⇥d=0⇥cur=b1⇥own=1|view⇥d2⇥0 0 20 6⇥v=1⇥d=0⇥cur=b1⇥own=1|view⇥b2⇥11 3 19 5⇥v=0⇥d=0⇥cur=⇥own=1'
ck "show of a shown window brings it up (row 0: d3's frame over d2's inactive one, then d2's)" "${DUMP[0]:0:20} ${DUMP[1]:0:20}" '╔═[■]════╗ ────────┐ ╔═[■]═══ A ════════╗'

kt_test_section "003: dialog PALETTE (blue / cyan / gray)"
# the four dialogs hold a label and an input; wb is a window (TWindow's
# palette has no entries for them: FV's scroller / error colours)
L dialog db 0 0 20 6 B blue
L label lb db 0 0 8 Lab
L input ib db 0 1 8 5
L dialog dc 0 0 20 6 C cyan
L label lc dc 0 0 8 Lab
L dialog dg 0 0 20 6 G gray
L label lg dg 0 0 8 Lab
L input ig dg 0 1 8 5
L dialog dd 0 0 20 6 D
L label ld dd 0 0 8 Lab
L dialog de 0 0 20 6 E ''
L label le de 0 0 8 Lab
L window wb 0 0 20 6 W
L label lw wb 0 0 8 Lab
L input iw wb 0 1 8 5
L tpal db
L tpal lb
L tpal ib
L tpal dc
L tpal lc
L tpal dg
L tpal lg
L tpal ig
L tpal dd
L tpal ld
L tpal de
L tpal le
L tpal wb
L tpal lw
L tpal iw
go
declare -A PS=() PE=() PF=()
for l in "${FVSV_EV[@]}"; do
    case $l in "pal${T}"*) IFS=$T read -r _ k f s e <<< "$l"; PS[$k]=$s PF[$k]=$f PE[$k]=$e ;; esac
done
ck "the Palette field: blue 0, cyan 1, gray 2; absent and empty = gray (2)" "${PF[db]-} ${PF[dc]-} ${PF[dg]-} ${PF[dd]-} ${PF[de]-}" '0 1 2 2 2'
ck "a blue dialog's label and input are drawn in other colours than a gray one's (the palette is applied before the first draw)" \
    "$([[ ${PS[lb]} != "${PS[lg]}" && ${PS[ib]} != "${PS[ig]}" ]] && echo differ || echo same)" differ
ck "a cyan dialog's label differs from a blue and from a gray one's" \
    "$([[ ${PS[lc]} != "${PS[lb]}" && ${PS[lc]} != "${PS[lg]}" ]] && echo differ || echo same)" differ
ck "an absent / empty PALETTE = gray: the same colours as 'gray'" "$([[ ${PS[ld]} == "${PS[lg]}" && ${PS[le]} == "${PS[lg]}" ]] && echo same || echo differ)" same
ck "a label and an input in a blue (and cyan, gray) dialog are not drawn with ErrorAttr" "${PE[lb]-} ${PE[ib]-} ${PE[lc]-} ${PE[lg]-} ${PE[ig]-}" 'err=0 err=0 err=0 err=0 err=0'
ck "in a window (FV-faithful): the input falls to ErrorAttr, as the README warns" "${PE[iw]-}" 'err=1'

kt_test_section "003: values (§2.2), items, title, enable"
L window w 0 0 40 12 W
L input i w 0 0 10 5
L set i $'ab\x01cdefgh'
L get i
L check c w 0 1 20 3 x y z
L set c 101
L get c
L radio r w 0 4 20 3 p q s
L set r 2
L get r
L list l w 0 7 20 3
L items l set a b c
L set l 2
L get l
L list m w 20 0 18 4 multi
L items m set a b c d
L set m 1 3 0
L get m
L set m '2 1'
L get m
L text t w 0 10 20 1 x
L set t hello
L get t
L title t again
L get t
L label lb w 20 5 10 lab i
L set lb Name
L get lb
L button b w 20 7 10 OK
L set b Go
L get b
L title b Run
L get b
L items l add d e
L get l
L items l set z
L get l
L items r add t
L get r
L items r set u v
L get r
L items c add w
L get c
L enable i 0
L tview i
L enable i 1
L tview i
L getall w
L show w
L title w New
L dump
go
ck "set / get per kind: input (controls dropped, cut to MAXLEN), check, radio, list, multi list (fields or one field), text, label, button; items add keeps the focus, set resets it; radio past its items: 0" \
    "${OUT%%|view*}" 'value⇥i⇥abcde|value⇥c⇥101|value⇥r⇥2|value⇥l⇥2|value⇥m⇥1 0 3|value⇥m⇥2 1|value⇥t⇥hello|value⇥t⇥again|value⇥lb⇥Name|value⇥b⇥Go|value⇥b⇥Run|value⇥l⇥2|value⇥l⇥0|value⇥r⇥2|value⇥r⇥0|value⇥c⇥1010'
ck "enable 0 / 1: sfDisabled; getall after it all" "$(x=${OUT#*|view}; printf '%s' "view${x%|dump}")" \
    'view⇥i⇥1 1 11 2⇥v=1⇥d=1⇥cur=⇥own=1|view⇥i⇥1 1 11 2⇥v=1⇥d=0⇥cur=⇥own=1|values⇥w⇥i⇥abcde⇥c⇥1010⇥r⇥0⇥l⇥0⇥m⇥2 1'
ck "title of a window: its frame" "${DUMP[0]:0:40}" '╔═[■]════════════ New ═════════════[↕]═╗'

kt_test_section "003: close, ids, leftovers"
L dialog d 0 0 20 6 D
L input i d 0 0 10 5 v
L show d
L close d
L get i
L dialog d 0 0 20 6 D
L input i d 0 0 10 5
L list l d 0 1 10 3
L close d
L tlive
L window keep 0 0 20 6 K
L list kl keep 0 0 10 3 multi
L window shown 0 0 20 6 S
L show shown
go
ck "close: closed with the values; its ids free again; a never-shown window closed too; nothing left" "$OUT" \
    'closed⇥d⇥cmClose⇥i⇥v|error⇥5⇥unknown-id⇥i|closed⇥d⇥cmClose⇥i⇥\-⇥l⇥0|live⇥0⇥0'
n=0
for k in "${!__FV_VW_LIVE[@]}"; do if [[ $k == __fvs_* ]]; then n=$(( n + 1 )); fi; done
ck "after a session that closes nothing: no __fvs_* view, no __SVFV_* array, the tables empty" \
    "$n $(( $(compgen -v __SVFV_ | wc -l) )) ${#__FVS_ID2V[@]} ${#__FVS_KIDS[@]} ${#__FVS_PAR[@]}" '0 0 0 0 0'

kt_test_start "dump, show without a screen (the in-process driver): refused"
fvsv_run $'dump\nwindow\tw\t0\t0\t10\t5\tW\nshow\tw\n'
if [[ $FVSV_OUT == 'error⇥1⇥refused⇥no screen|error⇥3⇥refused⇥no desktop' ]]; then kt_test_pass ok; else kt_test_fail "$FVSV_OUT"; fi
fv.serve._reset

kt_test_section "003: bad args, ids, kinds"
# PRE — 10 lines: a window W (input i, check c x y z, radio r p q s, list l
# a b c, multi list m (empty), button b) and a window W2 (input j)
pre() {
    L window W 0 0 40 12 Win
    L input i W 0 0 10 5
    L check c W 0 1 20 3 x y z
    L radio r W 0 4 20 3 p q s
    L list l W 0 7 20 3
    L list m W 20 0 18 4 multi
    L button b W 20 5 10 OK
    L items l set a b c
    L window W2 0 0 10 5 W2
    L input j W2 0 0 5 5
}
# ek TITLE LINE WANT... — after PRE, each LINE (a TAB-joined command) with
# its WANT (the events it writes, `|` between; '' none); SEQ from 11
ek() {
    local t=$1 w='' s=11
    shift
    pre
    while (( $# >= 2 )); do
        CMDS+=$1$'\n'
        if [[ -n $2 ]]; then w+=${w:+|}${2//@/$s}; fi
        s=$(( s + 1 ))
        shift 2
    done
    go
    ck "$t" "$OUT" "$w"
}
j() { local IFS=$'\t'; REPLY="$*"; }
A=() # (LINE WANT) pairs
a() { local w=$1; shift; j "$@"; A+=("$REPLY" "$w"); }
a 'error⇥@⇥bad-args⇥text takes at most 7 fields (got 8)' text t W 0 0 5 1 hi extra
a 'error⇥@⇥bad-args⇥window takes at most 7 fields (got 8)' window w 0 0 10 5 T 1 extra
a 'error⇥@⇥bad-args⇥dialog takes at most 7 fields (got 8)' dialog d 0 0 10 5 T gray extra
a 'error⇥@⇥bad-args⇥input takes at most 8 fields (got 9)' input x W 0 0 5 5 v password extra
a 'error⇥@⇥bad-args⇥button takes at most 8 fields (got 9)' button x W 0 0 5 OK cmOK default extra
a 'error⇥@⇥bad-args⇥label takes at most 7 fields (got 8)' label x W 0 0 5 L i extra
a 'error⇥@⇥bad-args⇥list takes at most 7 fields (got 8)' list x W 0 0 5 3 multi extra
a 'error⇥@⇥bad-args⇥dump takes at most 0 fields (got 1)' dump x
a 'error⇥@⇥bad-args⇥get takes at most 1 fields (got 2)' get i x
a 'error⇥@⇥bad-args⇥set takes at most 2 fields (got 3)' set i a b
a 'error⇥@⇥bad-args⇥enable takes at most 2 fields (got 3)' enable i 1 1
a 'error⇥@⇥bad-args⇥close takes at most 1 fields (got 2)' close W x
a 'error⇥@⇥bad-args⇥items ID set|add ITEM...' items l bogus a
a 'error⇥@⇥bad-args⇥input: field 8 is password or empty' input x W 0 0 5 5 v pass
a 'error⇥@⇥bad-args⇥button: field 8 is default or empty' button x W 0 0 5 OK cmOK def
a 'error⇥@⇥bad-args⇥list: field 7 is multi or empty' list x W 0 0 5 3 many
a 'error⇥@⇥bad-args⇥VALUE: 3 digits 0 / 1' set c 10
a 'error⇥@⇥bad-args⇥VALUE: 3 digits 0 / 1' set c 1a1
a 'error⇥@⇥bad-args⇥VALUE: the focused index, then the marked ones (multi)' set l 1 2
a 'error⇥@⇥bad-args⇥VALUE: the focused index, then the marked ones (multi)' set m
a 'error⇥@⇥bad-args⇥check: at most 32 items' check x W 0 0 5 3 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33
a 'error⇥@⇥bad-args⇥check: at most 32 items' items c add 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33
a 'error⇥@⇥bad-command⇥ok' button x W 0 0 5 OK ok
a '' check x W 0 0 5 3 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32
ek "bad args: field counts per verb, the optional words, value shapes, 32 check items at most, a bad command name" "${A[@]}"
A=()
a 'error⇥@⇥bad-args⇥dialog: field 7 is blue, cyan, gray or empty' dialog d 0 0 10 5 T red
a 'error⇥@⇥bad-args⇥dialog: field 7 is blue, cyan, gray or empty' dialog d 0 0 10 5 T 1
a 'error⇥@⇥bad-args⇥dialog: field 7 is blue, cyan, gray or empty' dialog d 0 0 10 5 T Blue
a 'error⇥@⇥bad-args⇥dialog takes at most 7 fields (got 8)' dialog d 0 0 10 5 T blue extra
a '' dialog d 0 0 10 5 T blue
ek "a bad PALETTE (a word, a number, another case) or a field too many: refused, nothing made, the id still free (the last line makes it)" "${A[@]}"
A=()
a 'error⇥@⇥unknown-id⇥nope' text x nope 0 0 5 1 t
a 'error⇥@⇥bad-id⇥9a' text x 9a 0 0 5 1 t
a 'error⇥@⇥bad-id⇥9w' window 9w 0 0 10 5 T
a 'error⇥@⇥bad-id⇥a b' input 'a b' W 0 0 5 5
a 'error⇥@⇥id-in-use⇥i' input i W 0 0 5 5
a 'error⇥@⇥id-in-use⇥W' window W 0 0 10 5 T
a 'error⇥@⇥id-in-use⇥W2' button W2 W 0 0 5 X
a 'error⇥@⇥unknown-id⇥nope' label x W 0 0 5 L nope
a 'error⇥@⇥bad-id⇥\-' get ''
a 'error⇥@⇥bad-id⇥\-' get
for v in set close show hide focus getall; do a 'error⇥@⇥unknown-id⇥nope' "$v" nope; done
a 'error⇥@⇥unknown-id⇥nope' enable nope 1
a 'error⇥@⇥unknown-id⇥nope' items nope set a
a 'error⇥@⇥unknown-id⇥nope' title nope x
# (an id with a CR inside is no id: bash 5.3 on Windows once made a window W3 of it)
a $'error⇥@⇥bad-id⇥W\r3' window $'W\r3' 0 0 10 5 T
ek "ids: unknown, bad, in use (a window's id for a control too); every verb's unknown id" "${A[@]}"
A=()
a 'error⇥@⇥bad-kind⇥items b: button' items b set a
a 'error⇥@⇥bad-kind⇥set W: window' set W x
a 'error⇥@⇥bad-kind⇥show i: input' show i
a 'error⇥@⇥bad-kind⇥text i: input' text x i 0 0 5 1 t
a 'error⇥@⇥bad-kind⇥close i: input' close i
a 'error⇥@⇥bad-kind⇥getall i: input' getall i
a 'error⇥@⇥bad-kind⇥get W: window' get W
a 'error⇥@⇥bad-kind⇥enable W: window' enable W 1
a 'error⇥@⇥bad-kind⇥title i: input' title i x
a 'error⇥@⇥bad-kind⇥LINK j: not a control of W' label x W 0 0 5 L j
a 'error⇥@⇥bad-kind⇥LINK W2: not a control of W' label x W 0 0 5 L W2
ek "wrong kinds: items on a button, set / get / enable on a window, show / close / getall / title / a parent that is a control, a label's LINK elsewhere" "${A[@]}"

kt_test_section "003: every range bound (§6.3)"
# rb TITLE KIND-LINE... — four lines (lo-1, lo, hi, hi+1) and the two errors
rb() {
    local t=$1 e1=$2 e2=$3
    shift 3
    A=()
    a "error⇥@⇥bad-number⇥$e1" $1
    a '' $2
    a '' $3
    a "error⇥@⇥bad-number⇥$e2" $4
    ek "$t" "${A[@]}"
}
rb "window W: 4..40 (the screen W)" 'W 3 not in 4..40' 'W 41 not in 4..40' \
    'window a1 0 0 3 5 T' 'window a2 0 0 4 5 T' 'window a3 0 0 40 5 T' 'window a4 0 0 41 5 T'
rb "window H: 3..12 (the screen H)" 'H 2 not in 3..12' 'H 13 not in 3..12' \
    'dialog a1 0 0 10 2 T' 'dialog a2 0 0 10 3 T' 'dialog a3 0 0 10 12 T' 'dialog a4 0 0 10 13 T'
rb "window X: 0..39" 'X -1 not in 0..39' 'X 40 not in 0..39' \
    'window a1 -1 0 10 5 T' 'window a2 0 0 10 5 T' 'window a3 39 0 10 5 T' 'window a4 40 0 10 5 T'
rb "window Y: 0..11" 'Y -1 not in 0..11' 'Y 12 not in 0..11' \
    'dialog a1 0 -1 10 5 T' 'dialog a2 0 0 10 5 T' 'dialog a3 0 11 10 5 T' 'dialog a4 0 12 10 5 T'
rb "window NUMBER: 0..9" 'NUMBER -1 not in 0..9' 'NUMBER 10 not in 0..9' \
    'window a1 0 0 10 5 T -1' 'window a2 0 0 10 5 T 0' 'window a3 0 0 10 5 T 9' 'window a4 0 0 10 5 T 10'
rb "control X: 0..998" 'X -1 not in 0..998' 'X 999 not in 0..998' \
    'text a1 W -1 0 5 1 t' 'text a2 W 0 0 5 1 t' 'text a3 W 998 0 5 1 t' 'text a4 W 999 0 5 1 t'
rb "control Y: 0..998" 'Y -1 not in 0..998' 'Y 999 not in 0..998' \
    'button a1 W 0 -1 5 B' 'button a2 W 0 0 5 B' 'button a3 W 0 998 5 B' 'button a4 W 0 999 5 B'
rb "control W: 1..999" 'W 0 not in 1..999' 'W 1000 not in 1..999' \
    'label a1 W 0 0 0 L' 'label a2 W 0 0 1 L' 'label a3 W 0 0 999 L' 'label a4 W 0 0 1000 L'
rb "a list's W: 2..999 (its bar)" 'W 1 not in 2..999' 'W 1000 not in 2..999' \
    'list a1 W 0 0 1 3' 'list a2 W 0 0 2 3' 'list a3 W 0 0 999 3' 'list a4 W 0 0 1000 3'
rb "control H: 1..99" 'H 0 not in 1..99' 'H 100 not in 1..99' \
    'radio a1 W 0 0 5 0 p' 'radio a2 W 0 0 5 1 p' 'radio a3 W 0 0 5 99 p' 'radio a4 W 0 0 5 100 p'
rb "MAXLEN: 1..65535" 'MAXLEN 0 not in 1..65535' 'MAXLEN 65536 not in 1..65535' \
    'input a1 W 0 0 5 0' 'input a2 W 0 0 5 1' 'input a3 W 0 0 5 65535' 'input a4 W 0 0 5 65536'
rb "enable: 0..1" 'ENABLE -1 not in 0..1' 'ENABLE 2 not in 0..1' 'enable i -1' 'enable i 0' 'enable i 1' 'enable i 2'
rb "a radio's index: 0..items-1" 'INDEX -1 not in 0..2' 'INDEX 3 not in 0..2' 'set r -1' 'set r 0' 'set r 2' 'set r 3'
rb "a list's index: 0..items-1" 'INDEX -1 not in 0..2' 'INDEX 3 not in 0..2' 'set l -1' 'set l 0' 'set l 2' 'set l 3'
A=()
a 'error⇥@⇥bad-number⇥INDEX 0 not in 0..-1' set m 0
a "error⇥@⇥bad-number⇥W 'abc'" window z 0 0 abc 5 T
a "error⇥@⇥bad-number⇥H '+5'" text z W 0 0 5 +5 t
a "error⇥@⇥bad-number⇥X 'a[\$(touch PWNED)]'" text z W "a[\$(touch PWNED)]" 0 5 1 t
a "error⇥@⇥bad-number⇥MAXLEN '1e3'" input z W 0 0 5 1e3
a '' text z W 0 0 30 1 "\$(touch PWNED2) \`touch PWNED3\` %s%n"
a "value⇥z⇥\$(touch PWNED2) \`touch PWNED3\` %s%n" get z
a '' text y W 0 1 20 1 $'\x03mid\x02dle'
a 'value⇥y⇥middle' get y
a '' button x W 0 3 12 $'O\x1bK'
a 'value⇥x⇥OK' get x
ek "an empty list's index; non-numbers and an injection in number fields; a text that looks like code (kept as it is); control characters dropped from display texts" "${A[@]}"
ck "no injected command ran (no PWNED files)" "$(ls "$TMP" | grep -c PWNED)" 0

kt_test_log "003_Build.sh completed"
