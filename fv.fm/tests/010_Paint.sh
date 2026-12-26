#!/usr/bin/env bash
# 010_Paint.sh - the panel painter (stage 6; PLAN §4.3, §5.4, §9.1, §9.2,
# X3-X5, X8), headless through fm_run with the unit loaded in this shell
# (mutants.sh reaches every assertion); TZ=UTC for touch and for %(…)T:
#   * full mode (X3) at 80x24: the column titles row, the item rows
#     `T NAME│   SIZE│YYYY-MM-DD HH:MM` exact (type marks `/` `~` `@` `!` `*`
#     `|` and blank; `UP--DIR`, `<DIR>`, bytes, K, G; fixed mtimes by
#     fmt_touch), the divider line with `┴`, the mini status of the focused
#     entry (MC's brief size: UP--DIR, SUB-DIR, SYMLINK);
#   * the size and date formats (X4, X5) on fv.fm._fill directly: 0,
#     9 999 999, 10 000 000 and the K / M / G / T / P steps, the edges, what
#     is not a number, -1 / -2, year 10000; a read empties the caches;
#   * colours per row (X8, the app palette 16-23 through the panel palette):
#     file, folder, executable, link, link to nothing, marked, focused in
#     the active panel, focused and marked; no bar in the other panel (MC);
#     the titles; Tab moves the bar;
#   * the widths: 200x50 (the name column takes the rest), the 9-cell edges
#     of the date and the size columns (70, 72, 36, 38 wide);
#   * brief mode (`fv.fm._set N mode brief`): two columns, titles, the
#     divider line, the focused item in the second column with the cursor
#     there, the top row for a focus beyond the page, the mode set in the
#     middle of a session; refused values;
#   * names never raw (§5.4): ESC, newline, TAB, the format characters,
#     an invalid byte, a combining or zero-width start as `?` in the rows,
#     full and brief, after PgDn / End (every row drawn, dividers in place),
#     the frame bytes without any of them; fv.fm._odd and fv.fm._cut
#     directly; the mini status %q-escapes such a name, not a plain one;
#   * wide (CJK) names cut by cells: the size column stays in place, a wide
#     character the cut would halve leaves a blank; the name cache keyed by
#     the width; a wide title cut by cells from the left;
#   * rule 4: a Down inside the page paints exactly the two rows through the
#     Painter, then the mini status's entry row (SO) right after it; PgDn
#     paints the page; the cursor (CursorX / CursorY) on the focused row in
#     both modes;
#   * INC: ` incomplete ` (a stopped read) and ` cannot read ` (a folder not
#     listed at the start) on the divider line;
#   * rule 2 / §9.2: the key paths (Down, PgDn, Up, Tab, Ins, End, Home, in
#     both modes, odd, hostile and wide names) with PATH=''.
# Links, an executable bit, kind o (other) and names no file system here
# keeps are set in the listing after the read (FM_INJ, RN): the painter's
# input, the same on every runtime; real links where the runtime makes them
# (SKIP: ENV elsewhere).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
# (screens below kfm's minimum are used here: the painter and the cut at 36 and 38 columns. 0x0 = no cover, stage 22)
__FV_FM_MINW=0 __FV_FM_MINH=0

TMP=$FVW_TMP
export TZ=UTC
ESC=$'\e'
# the VT model's FG/BG/BOLD of each panel colour (fv.fm._colors); a link is
# lightgray as a file (MC's skin), a link to nothing bright red
C_FILE=7/4/0 C_DIR=15/4/1 C_EXE=10/4/1 C_LINK=7/4/0 C_MARK=9/4/1 C_FOC=0/6/0 C_FOCM=15/1/1 C_STALE=13/4/0 C_HEAD=11/4/1

# Hooks, inherited by fm_run's subshell:
#   FM_INJ=1   the listing changed after fv.fm._read for these names: huge
#              20 000 000 000 bytes, lk / l1 a link, lkd / l2 a link to a
#              folder, l3 a link to nothing, ex mode 755, oth kind o
#   RN[NAME]   a name of the listing replaced by this one after the read
#              (names no file system here keeps)
#   NOREAD     a folder fv.fm._read refuses (rc 1) but with its 0
#   FM_POST    code eval'd after fv.fm._panels (before the first paint)
#   FM_KEY     code eval'd once in the application's HandleEvent at F11 (a
#              call of the unit's API in the middle of a session)
#   PLOG       a file: one line per Painter call, `ROLE Y1 Y2 Focused CursorX
#              CursorY`, one per mini status draw `bP SO`
FM_INJ=0 FM_POST='' FM_KEY='' PLOG='' NOREAD=''
declare -A RN=()
eval "fm_rd_$(declare -f fv.fm._read)"
fv.fm._read() {
    if [[ -n $NOREAD && $2 == "$NOREAD" && ${3-} != 0 ]]; then return 1; fi
    fm_rd_fv.fm._read "$@" || return
    local -n t_nm=__FMFV_${1}_name t_kd=__FMFV_${1}_kind t_sz=__FMFV_${1}_size t_md=__FMFV_${1}_mode t_ld=__FMFV_${1}_ld
    local t_i
    for t_i in "${!t_nm[@]}"; do
        if [[ -n ${RN[${t_nm[t_i]}]+x} ]]; then t_nm[t_i]=${RN[${t_nm[t_i]}]}; continue; fi
        (( FM_INJ )) || continue
        case ${t_nm[t_i]} in
            huge) t_sz[t_i]=20000000000 ;;
            lk | l1) t_kd[t_i]=l ;;
            lkd | l2) t_kd[t_i]=l t_ld[t_i]=1 ;;
            l3) t_kd[t_i]=l t_ld[t_i]=2 ;;
            ex) t_md[t_i]=755 ;;
            oth) t_kd[t_i]=o ;;
        esac
    done
}
eval "fm_pn_$(declare -f fv.fm._panels)"
fv.fm._panels() { fm_pn_fv.fm._panels "$@" || return; if [[ -n $FM_POST ]]; then eval "$FM_POST"; fi; }
eval "fm_pt_$(declare -f fv.fm._paint)"
fv.fm._paint() {
    fm_pt_fv.fm._paint "$@"
    if [[ -n $PLOG ]]; then
        local -n t_d=${1}_data
        printf '%s %s %s %s %s %s\n' "p${t_d[Num]-}" "$2" "$3" "${t_d[Focused]}" "${t_d[CursorX]-}" "${t_d[CursorY]-}" >> "$PLOG"
    fi
}
eval "fm_bd_$(declare -f fv.fm._barDraw)"
fv.fm._barDraw() {
    fm_bd_fv.fm._barDraw "$@"
    local -n t_b=${1}_data
    if [[ -n $PLOG && ${t_b[Part]} == s && ${FV_DRAW_VIEW-} == "$1" ]]; then printf 'b%s %s\n' "${t_b[Num]}" "${__FV_FM_SO:-0}" >> "$PLOG"; fi
}
eval "fm_ae_$(declare -f fv.fm._appEvent)"
fv.fm._appEvent() {
    if [[ -n $FM_KEY && ( ${FV_EV_KEY-} == kbF11 ) ]]; then eval "$FM_KEY"; FM_KEY=''; fi
    fm_ae_fv.fm._appEvent "$@"
}
# at X Y [W] — REPLY = the cell's FG/BG/BOLD (screen width W, 80)
at() { REPLY=${VT_A[$2 * ${3:-80} + $1]-}; }
# lrow Y / rrow Y — REPLY = the left / right panel's inside on row Y (80 columns)
lrow() { REPLY=${FM_ROW[$1]:1:38}; }
rrow() { REPLY=${FM_ROW[$1]:41:38}; }
# plines ROLE — REPLY = the Painter calls of ROLE in PLOG, '|' after each
plines() {
    local l
    REPLY=''
    while IFS= read -r l; do [[ $l == "$1 "* ]] && REPLY+="${l#"$1 "}|"; done < "$PLOG"
}

FIX=$TMP/fix
fmt_tree "$FIX" d:sub f:a.txt=hello f:zero size:nine=9999999 size:ten=10000000 f:huge f:lk f:lkd f:ex f:oth >/dev/null
for n in sub zero nine ten huge lk lkd ex oth; do fmt_touch 202001020304 "$FIX/$n"; done
fmt_touch 202403051407 "$FIX/a.txt"
fm_keys "$TMP/f10.keys" f10
D1='2020-01-02 03:04'
# the item rows of FIX, in order (`..`, the folders — lkd a link to one —, the files)
WANT=('/..          │UP--DIR│                '
    "~lkd         │  <DIR>│$D1"
    "/sub         │  <DIR>│$D1"
    ' a.txt       │      5│2024-03-05 14:07'
    "*ex          │      0│$D1"
    " huge        │  18.6G│$D1"
    "@lk          │      0│$D1"
    " nine        │9999999│$D1"
    "|oth         │      0│$D1"
    " ten         │9765.6K│$D1"
    " zero        │      0│$D1")
BLANK='             │       │                '

kt_test_section "010: full mode at 80x24 (X3, X4, X5)"
FM_INJ=1
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$FIX"
kt_test_start "rc 0, nothing on stderr, the VT model read every frame byte"
if [[ $FM_RC == 0 && -z $FM_ERR && -z $FM_VT ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] vt [$FM_VT]"; fi

kt_test_start "row 1: the column titles in both panels (Name, Size, Modify time centred, the dividers)"
lrow 1; a=$REPLY; rrow 1; b=$REPLY
want='    Name     │ Size  │  Modify time   '
if [[ $a == "$want" && $b == "$want" ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

kt_test_start "the item rows exact in both panels: type mark, name, size, date; blank rows below with the dividers"
bad=''
for (( i = 0; i < 17; i++ )); do
    w=${WANT[i]-$BLANK}
    lrow $(( i + 2 )); a=$REPLY; rrow $(( i + 2 )); b=$REPLY
    [[ $a == "$w" && $b == "$w" ]] || bad+=" $i:[$a|$b] want [$w]"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "row 19: the divider line (┴ under the column dividers); row 20: the mini status of the focused '..' (UP--DIR, no date)"
lrow 19; a=$REPLY; rrow 19; b=$REPLY; lrow 20; c=$REPLY
if [[ $a == '─────────────┴───────┴────────────────' && $b == "$a" && $c == '..            UP--DIR                 ' ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_start "the title: the folder, cut from the left with … when long"
r=${FM_ROW[0]}
if [[ $r == *'/fix '* ]] && { (( ${#FIX} <= 30 )) || [[ $r == *' …'*'/fix '* ]]; }; then kt_test_pass ok; else kt_test_fail "[$r]"; fi

kt_test_section "010: colours (X8)"
kt_test_start "per row kind (type mark, name, size, date cells): folder, link, file, executable, other; the dividers in the file colour"
bad=''
# row:colour for the left panel (`..` is the focused row)
for rc in 3:$C_LINK 4:$C_DIR 5:$C_FILE 6:$C_EXE 7:$C_FILE 8:$C_LINK 10:$C_FILE; do
    y=${rc%%:*} c=${rc#*:}
    for x in 1 2 15 30; do at "$x" "$y"; [[ $REPLY == "$c" ]] || bad+=" ($x,$y)=$REPLY want $c"; done
    at 14 "$y"; [[ $REPLY == "$C_FILE" ]] || bad+=" div($y)=$REPLY"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "the focused row: the active panel's (left) across the row and its dividers; the other panel shows no bar (MC): its '..' in the folder colour, the dividers in the file colour"
bad=''
for x in 1 2 14 15 22 38; do
    at "$x" 2; [[ $REPLY == "$C_FOC" ]] || bad+=" L($x)=$REPLY"
    c=$C_DIR; if (( x == 14 || x == 22 )); then c=$C_FILE; fi
    at $(( x + 40 )) 2; [[ $REPLY == "$c" ]] || bad+=" R($x)=$REPLY"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "the titles in their own colour, their dividers in the file colour; the divider line and the mini status in the file colour"
at 5 1; a=$REPLY; at 14 1; b=$REPLY; at 3 19; c=$REPLY; at 3 20; d=$REPLY
if [[ $a == "$C_HEAD" && $b == "$C_FILE" && $c == "$C_FILE" && $d == "$C_FILE" ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c] [$d]"; fi


kt_test_section "010: the mini status of a name longer than the name column (ASCII)"
LONG=$TMP/long
fm_mk "$LONG" report00001.txt report00002.txt
fmt_touch 202001020304 "$LONG/report00001.txt"
fmt_touch 202001020304 "$LONG/report00002.txt"
fm_keys "$TMP/k.keys" down f10
fm_run HOME="$TMP" -- --fv-keys "$TMP/k.keys" "$LONG"
kt_test_start "after a Down the mini status shows that name cut to the column (12 cells), its size and date, not the entry before"
lrow 20; a=$REPLY
if [[ $FM_RC == 0 && -z $FM_ERR && $a == "report00001.        0 $D1" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$a] [$FM_ERR]"; fi
fm_keys "$TMP/k.keys" down down f10
fm_run HOME="$TMP" -- --fv-keys "$TMP/k.keys" "$LONG"
kt_test_start "a second Down: the second name"
lrow 20; a=$REPLY
if [[ $FM_RC == 0 && $a == "report00002.        0 $D1" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$a]"; fi
FM_POST='fv.fm._mark 0 1 a.txt nine; fv.fm._focus 0 nine'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$FIX"
kt_test_start "marks: a.txt marked (the marked colour), nine marked and focused (focused + marked), the mini status nine's"
at 2 5; a=$REPLY; at 2 9; b=$REPLY; at 14 9; c=$REPLY; at 2 7; d=$REPLY; lrow 20; e=$REPLY
if [[ $a == "$C_MARK" && $b == "$C_FOCM" && $c == "$C_FOCM" && $d == "$C_FILE" && $e == "nine          9999999 $D1" ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c] [$d] [$e]"; fi

FM_POST=''
fm_keys "$TMP/tab.keys" tab f10
fm_run HOME="$TMP" -- --fv-keys "$TMP/tab.keys" "$FIX"
kt_test_start "Tab: the right panel's focused row in the active colour, the left one's '..' without the bar"
at 2 2; a=$REPLY; at 42 2; b=$REPLY
if [[ $a == "$C_DIR" && $b == "$C_FOC" ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

kt_test_section "010: the mini status follows the focus; rule 4"
PLOG=$TMP/paint.log
: > "$PLOG"
# (no F10: the key input ends right after the Down, rc 255 — the screen as the Down left it)
fm_keys "$TMP/down.keys" down
fm_run HOME="$TMP" -- --fv-keys "$TMP/down.keys" "$FIX"
plines p0; p=$REPLY
plines b0; s=$REPLY
lrow 20; a=$REPLY; lrow 19; b=$REPLY
kt_test_start "Down inside the page: the Painter's last call paints exactly rows 0-1 (Focused 1, the cursor at 1,1), every call before it the page"
pre=${p//'0 17 0 1 0|'/}
if [[ $FM_RC == 255 && $p == '0 17 0 1 0|'*'0 2 1 1 1|' && $pre == '0 2 1 1 1|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$p]"; fi
kt_test_start "right after the Down the mini status shows the new focused entry (lkd, a link to a folder: SUB-DIR), drawn once, its entry row only (SO 1); the divider line kept"
if [[ $a == "lkd           SUB-DIR $D1" && "|$s" == *'|0|1|' && ${s//[!1]/} == 1 && $b == '─────────────┴───────┴────────────────' ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$s] [$b]"; fi

MANY=$TMP/many
names=()
for (( i = 1; i <= 40; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$MANY" "${names[@]}"
: > "$PLOG"
fm_keys "$TMP/pgdn.keys" pgdn f10
fm_run HOME="$TMP" -- --fv-keys "$TMP/pgdn.keys" "$MANY"
plines p0; p=$REPLY
kt_test_start "PgDn: the page painted (rows 0-17, Focused 17, the cursor on its row 16); the screen's first item row f01"
lrow 2; a=$REPLY
if [[ "|$p" == *'|0 17 17 1 16|' && $a == ' f01 '* ]]; then kt_test_pass ok; else kt_test_fail "[$p] [$a]"; fi

kt_test_section "010: brief mode"
kt_test_start "fv.fm._set N mode: full and brief taken, anything else rc 2 with MODE unchanged"
__FV_FM_MODE=(full full)
fv.fm._set 0 mode brief; r1=$?
fv.fm._set 0 mode Brief; r2=$?
fv.fm._set 0 mode wide; r3=$?
m1=${__FV_FM_MODE[0]}
fv.fm._set 0 mode full; r4=$?
if [[ $r1$r2$r3$r4 == 0220 && $m1 == brief && ${__FV_FM_MODE[0]} == full ]]; then kt_test_pass ok; else kt_test_fail "rc $r1 $r2 $r3 $r4 mode [$m1] [${__FV_FM_MODE[0]}]"; fi

: > "$PLOG"
FM_POST='fv.fm._set 0 mode brief; fv.fm._focus 0 f20'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$MANY"
FM_POST=''
plines p0; p=$REPLY
kt_test_start "the left panel in brief mode: two name columns (the second from item 17), titles per column, the divider line; the right one full"
lrow 1; a=$REPLY; lrow 2; b=$REPLY; lrow 19; c=$REPLY; rrow 1; d=$REPLY
if [[ $a == '       Name        │       Name       ' && $b == '/..                │ f17              ' && $c == '───────────────────┴──────────────────' \
    && $d == '    Name     │ Size  │  Modify time   ' ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c] [$d]"; fi
kt_test_start "brief: f20 focused (item 20: the second column, row 3; the active colour), the cursor there (CursorX 21, CursorY 3), the mini status f20's"
at 22 5; a=$REPLY; lrow 20; e=$REPLY
if [[ "|$p" == *'|0 17 20 21 3|' && ${FM_ROW[5]:22:3} == f20 && $a == "$C_FOC" && $e == 'f20                 0 '* ]]; then kt_test_pass ok
else kt_test_fail "[$p] [${FM_ROW[5]:0:40}] [$a] [$e]"; fi

FM_POST='fv.fm._set 0 mode brief; fv.fm._focus 0 f40'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$MANY"
FM_POST=''
kt_test_start "brief, the focus beyond the page (f40, item 40): the top row moves by whole columns, the focus in the last one (f17 first, f40 at column 2, row 6)"
lrow 2; a=$REPLY; at 22 8; b=$REPLY
if [[ $a == ' f17               │ f34              ' && ${FM_ROW[8]:22:3} == f40 && $b == "$C_FOC" ]]; then kt_test_pass ok
else kt_test_fail "[$a] [${FM_ROW[8]:0:40}] [$b]"; fi

fm_keys "$TMP/f11.keys" f11 f10
FM_KEY='fv.fm._set 0 mode brief'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f11.keys" "$MANY"
FM_KEY=''
kt_test_start "fv.fm._set 0 mode brief in the middle of a session (at F11): the column titles, the rows and the divider line drawn again for two columns"
lrow 1; a=$REPLY; lrow 2; b=$REPLY; lrow 19; c=$REPLY
if [[ $FM_RC == 0 && $a == '       Name        │       Name       ' && $b == '/..                │ f17              ' && $c == '───────────────────┴──────────────────' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$a] [$b] [$c]"; fi

kt_test_section "010: widths"
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" --fv-size 200x50 "$FIX"
kt_test_start "200x50: the name column takes the rest (73 cells), size and date at the right; the divider line and the mini status at rows 45 / 46"
r=${FM_ROW[2]} s=${FM_ROW[6]} t=${FM_ROW[45]} u=${FM_ROW[46]}
if [[ $FM_RC == 0 && ${r:1:3} == '/..' && ${r:74:9} == '│UP--DIR│' && ${s:1:6} == '*ex   ' && ${s:74:25} == "│      0│$D1" && ${s:99:1} == '║' \
    && ${t:74:1} == '┴' && ${t:82:1} == '┴' && ${u:1:3} == '.. ' && ${u:75:7} == UP--DIR && ${FM_ROW[44]:74:1} == '│' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [${r:0:100}] [${s:70:30}] [${t:70:16}] [${u:70:16}]"; fi

kt_test_start "the 9-cell edges: 34 cells inside keep the date (name 9), 33 drop it (name 25); 17 keep the size (name 9), 16 drop it (the name only)"
bad=''
# SCREEN-WIDTH:the left panel's `..` row, its inside and the frame
for c in "72:/..      │UP--DIR│                ║" "70:/..                      │UP--DIR║" "38:/..      │UP--DIR║" "36:/..             ║"; do
    w=${c%%:*} r=${c#*:}
    fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" --fv-size "${w}x12" "$FIX"
    [[ $FM_RC == 0 && ${FM_ROW[2]:1:${#r}} == "$r" ]] || bad+=" $w: rc $FM_RC [${FM_ROW[2]:1:${#r}}]"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_section "010: names never raw (§5.4)"
FM_INJ=0
ODD=$TMP/odd
fmt_oddnames "$ODD"
FN=$'esc\e[31mseq'
FM_POST='fv.fm._focus 0 "$FN" || echo "focus rc $?" >&2'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" --fv-size 200x50 "$ODD"
printf -v q '%q' "$FN"
kt_test_start "ESC, newline, TAB in names: '?' in the rows; the frame bytes hold none of them raw"
if [[ $FM_RC == 0 && $FM_SCR == *' esc?[31mseq '* && $FM_SCR == *' new?line '* && $FM_SCR == *' tab?here '* \
    && $FM_FRAMES != *"${ESC}[31mseq"* && $FM_FRAMES != *$'new\nline'* && $FM_FRAMES != *$'tab\there'* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC"; fi
kt_test_start "the mini status of the ESC name: %q-escaped ($q)"
if [[ ${FM_ROW[46]:1:${#q}} == "$q" && ${FM_ROW[46]:1+${#q}:1} == ' ' ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[46]:1:60}]"; fi

FN='with space'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" --fv-size 200x50 "$ODD"
kt_test_start "a plain name with a blank: the mini status shows it as it is (no escape)"
if [[ ${FM_ROW[46]:1:12} == 'with space  ' ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[46]:1:40}]"; fi

FM_POST=''

# hostile names put in the listing after the read (RN), on every runtime:
# HN[i] the name, HW[i] its 13-cell name field (type mark + 12) in full mode
HN=($'\xcc\x81comb' $'\xe2\x80\x8bzwsp' $'\xe2\x80\x8b' $'rlo\xe2\x80\xaeabc' $'ls\xe2\x80\xa8x' $'iso\xe2\x81\xa6x'
    $'bom\xef\xbb\xbfx' $'pua\xef\x83\xbfx' $'zw\xe2\x80\x8bsp' $'bad\xffbyte')
HW=(' ?comb       ' ' ?zwsp       ' ' ?           ' ' rlo?abc     ' ' ls?x        ' ' iso?x       '
    ' bom?x       ' ' pua?x       ' ' zw?sp       ' ' bad?byte    ')
# the raw sequences none of which may reach the terminal
RAWS=($'\xcc\x81' $'\xe2\x80\x8b' $'\xe2\x80\xae' $'\xe2\x80\xa8' $'\xe2\x81\xa6' $'\xef\xbb\xbf' $'\xef\x83\xbf' $'\xff')
HOST=$TMP/host
names=()
for (( i = 1; i <= 30; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
for (( i = 0; i < ${#HN[@]}; i++ )); do names+=("zz$i"); RN[zz$i]=${HN[i]}; done
fm_mk "$HOST" "${names[@]}"
# hfields — REPLY = the HW name fields missing on the left panel's rows ('' = all
# there) and the rows whose dividers are out of place; RAW = the RAWS found in the frames
hfields() {
    local y i f='|'
    REPLY=''
    for (( y = 2; y < 19; y++ )); do
        f+="${FM_ROW[y]:1:13}|"
        [[ ${VT_C[y * 80 + 14]} == '│' && ${VT_C[y * 80 + 22]} == '│' ]] || REPLY+=" misaligned:$y"
    done
    for (( i = 0; i < ${#HW[@]}; i++ )); do [[ $f == *"|${HW[i]}|"* ]] || REPLY+=" [${HW[i]}]"; done
    RAW=''
    for i in "${RAWS[@]}"; do [[ $FM_FRAMES != *"$i"* ]] || RAW+=" $(printf '%q' "$i")"; done
}
fm_keys "$TMP/pp.keys" pgdn pgdn raw:$'\e[F' f10
fm_run HOME="$TMP" -- --fv-keys "$TMP/pp.keys" "$HOST"
hfields; m=$REPLY
kt_test_start "full mode, two PgDn and End: a combining or zero-width start, a name of only U+200B, the format characters (U+200B, U+202E, U+2028, U+2066, U+FEFF, U+F0FF) and an invalid byte all '?', every row drawn with its dividers in place, the focus bar on the last row (End), none of them raw in the frames"
at 2 18; a=$REPLY
if [[ $FM_RC == 0 && -z $m && -z $RAW && $a == "$C_FOC" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC missing$m raw [$RAW] focus [$a] [${FM_ROW[18]:0:40}]"; fi

FM_POST='fv.fm._set 0 mode brief'
fm_run HOME="$TMP" -- --fv-keys "$TMP/pp.keys" "$HOST"
FM_POST=''
f=''
for (( y = 2; y < 19; y++ )); do f+="|${FM_ROW[y]:1:19}|${FM_ROW[y]:21:18}"; done
m=''
for (( i = 0; i < ${#HW[@]}; i++ )); do w=${HW[i]}${__FV_FM_PAD:0:6}; [[ "$f|" == *"|$w|"* || "$f|" == *"|${w:0:18}|"* ]] || m+=" [${HW[i]}]"; done
RAW=''
for i in "${RAWS[@]}"; do [[ $FM_FRAMES != *"$i"* ]] || RAW+=" $(printf '%q' "$i")"; done
kt_test_start "brief mode, the same names after two PgDn and End: each '?' as in full mode, in both columns, the divider in place, none raw"
bad=''
for (( y = 2; y < 19; y++ )); do [[ ${VT_C[y * 80 + 20]} == '│' ]] || bad+=" $y"; done
if [[ $FM_RC == 0 && -z $m && -z $RAW && -z $bad ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC missing$m raw [$RAW] divider$bad"; fi

kt_test_start "fv.fm._odd: a control or format character, an invalid byte, a combining start, U+F0xx: odd; ASCII, a blank, CJK, a combining mark after a letter: not"
bad=''
for n in $'esc\e[31m' $'tab\tx' $'bad\xffbyte' $'rlo\xe2\x80\xaeabc' $'\xcc\x81comb' $'pua\xef\x83\xbfx' $'\xe2\x80\x8b'; do
    fv.fm._odd "$n" || bad+=" $(printf '%q' "$n"):not-odd"
done
for n in plain 'with space' '日本語' $'a\xcc\x81b' 'é'; do
    ! fv.fm._odd "$n" || bad+=" $(printf '%q' "$n"):odd"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "fv.fm._cut NAME W: the odd flag and exactly W cells ('?' for each, a combining mark after a letter kept)"
bad=''
for c in $'3|\xe2\x80\x8b|1/?  ' $'4|a\xcc\x81b|0/a\xcc\x81b  ' $'4|\xcc\x81xy|1/?xy ' $'5|\xe6\x97\xa5\xe6\x97\xa5\xe6\x97\xa5|0/\xe6\x97\xa5\xe6\x97\xa5 ' $'2|ab|0/ab' '0|abc|0/'; do
    w=${c%%|*} n=${c#*|} want=${n#*|} n=${n%%|*}
    fv.fm._cut "$n" "$w"
    [[ $REPLY == "$want" ]] || bad+=" $(printf '%q' "$n")/$w:[$(printf '%q' "$REPLY")]"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
RN=()

kt_test_section "010: wide names cut by cells"
WIDE=$TMP/wide
fm_mk "$WIDE" abcdefghijklmnopqrstuvwxyz 'a日本語のファイル名です' '日本語のファイル名です.txt'
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$WIDE"
kt_test_start "12 name cells: a long ASCII name cut at 12 characters; 'a' + five wide characters + a blank (the sixth would be halved), six wide ones; the size and date columns in place"
bad=''
for y in 3 4 5; do
    for o in 0 40; do
        k=$(( y * 80 + o ))
        [[ ${VT_C[k + 14]} == '│' && ${VT_C[k + 21]} == 0 && ${VT_C[k + 22]} == '│' && ${VT_C[k + 38]} != ' ' ]] || bad+=" row $y+$o"
    done
done
lrow 3; [[ $REPLY == ' abcdefghijkl│      0│'* ]] || bad+=" [ascii $REPLY]"
k=$(( 4 * 80 ))
[[ ${VT_C[k + 2]} == a && ${VT_C[k + 3]} == '日' && ${VT_C[k + 11]} == 'フ' && ${VT_C[k + 13]} == ' ' ]] || bad+=" [a-row ${FM_ROW[4]:1:14}]"
k=$(( 5 * 80 ))
[[ ${VT_C[k + 2]} == '日' && ${VT_C[k + 12]} == 'ァ' ]] || bad+=" [row ${FM_ROW[5]:1:14}]"
if [[ $FM_RC == 0 && -z $FM_VT && -z $bad ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC vt [$FM_VT]$bad"; fi

kt_test_start "the name cache is keyed by the width: 5 cells, 4 cells, 5 again"
__FMFV_0_name=('日本語x') __FMFV_0_kind=(f) __FMFV_0_mode=(644) __FMFV_0_ld=() __FMFV_0_fnm=()
ent() {
    local __fvm_e=0 __fvm_k=$1 __fvm_n=0 __fvm_up='' __fvm_c=1 __fvm_s=''
    local -n __fvm_nm=__FMFV_0_name __fvm_kd=__FMFV_0_kind __fvm_md=__FMFV_0_mode __fvm_ld=__FMFV_0_ld
    fv.fm._ent
    REPLY=$__fvm_s ENTC=$__fvm_c
}
ent 5; a=$REPLY; ent 4; b=$REPLY; ent 5; c=$REPLY
if [[ $a == ' 日本' && $b == ' 日 ' && $c == ' 日本' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_start "the executable mark: any of the three x bits (owner, group, others), not setuid / sticky alone, not a mode that is not octal"
bad=''
__FMFV_0_name=(x)
for c in '100:*3' '010:*3' '001:*3' '0755:*3' '644: 1' '4644: 1' '1000: 1' ': 1' '9: 1' '17777777: 1'; do
    __FMFV_0_mode=("${c%%:*}") __FMFV_0_fnm=()
    ent 4
    [[ ${REPLY:0:1}$ENTC == "${c#*:}" ]] || bad+=" ${c%%:*}:[${REPLY:0:1}$ENTC]"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_section "010: the size and date formats (fv.fm._fill)"
# fill SIZE [MTIME [KIND [LD]]] — REPLY = SIZE-STRING|DATE-STRING of one entry
fill() {
    __FMFV_0_kind=("${3:-f}") __FMFV_0_size=("$1") __FMFV_0_mtime=("${2-}") __FMFV_0_ld=() __FMFV_0_fsz=() __FMFV_0_fdt=() __FV_FM_UP[0]=''
    if [[ -n ${4-} ]]; then __FMFV_0_ld[0]=1; fi
    fv.fm._fill 0 0
    REPLY="${__FMFV_0_fsz[0]}|${__FMFV_0_fdt[0]}"
}
bad=''
for c in 0=0 9999999=9999999 10000000=9765.6K 10239999=9999.9K 10240000=9.7M 1073741824=1024.0M 10737418240=10.0G \
    20000000000=18.6G 1125899906842624=1024.0T 999999999999999999=888.1P 0009=9 1000000000000000000= x1= -5= =; do
    fill "${c%%=*}" 1700000000
    [[ $REPLY == "${c#*=}|2023-11-14 22:13" ]] || bad+=" ${c%%=*}:[$REPLY]"
done
kt_test_start "sizes: bytes up to 9 999 999, then K M G T P with one decimal (cut, not rounded); 19 digits or not a number: blank"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
bad=''
fill 5 0; [[ $REPLY == '5|1970-01-01 00:00' ]] || bad+=" 0:[$REPLY]"
fill 5 x; [[ $REPLY == '5|' ]] || bad+=" x:[$REPLY]"
fill 5 ''; [[ $REPLY == '5|' ]] || bad+=" '':[$REPLY]"
fill 4096 1 d; [[ $REPLY == '<DIR>|1970-01-01 00:00' ]] || bad+=" d:[$REPLY]"
fill 12 1 l 1; [[ $REPLY == '<DIR>|1970-01-01 00:00' ]] || bad+=" ld:[$REPLY]"
fill 12 1 l; [[ $REPLY == '12|1970-01-01 00:00' ]] || bad+=" l:[$REPLY]"
fill 5 -1; [[ $REPLY == '5|1969-12-31 23:59' ]] || bad+=" -1:[$REPLY]"
fill 5 -2; [[ $REPLY == '5|1969-12-31 23:59' ]] || bad+=" -2:[$REPLY]"
fill 5 -3; [[ $REPLY == '5|1969-12-31 23:59' ]] || bad+=" -3:[$REPLY]"
# (musl strftime writes a year past 9999 as +10000: still 16 cells)
fill 5 253402300800; [[ $REPLY == '5|10000-01-01 00:0' || $REPLY == '5|+10000-01-01 00:' ]] || bad+=" y10000:[$REPLY]"
__FMFV_0_kind=(f d) __FMFV_0_size=(1 '') __FMFV_0_mtime=(1 '') __FMFV_0_fsz=() __FMFV_0_fdt=() __FV_FM_UP[0]=1
fv.fm._fill 0 1; [[ ${__FMFV_0_fsz[1]}/${__FMFV_0_fdt[1]} == UP--DIR/ ]] || bad+=" up:[${__FMFV_0_fsz[1]}]"
__FV_FM_UP[0]=''
kt_test_start "dates YYYY-MM-DD HH:MM (TZ=UTC): 0, not a number, empty; -1 / -2 (printf's now / start) the minute before 1970 as -3; year 10000 cut to 16; a folder and a link to one <DIR>, another link its size, '..' UP--DIR"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "a read empties the caches of the last one (_fsz, _fdt, _fnm: an entry's index names another file now)"
RD=$TMP/rd
fm_mk "$RD" 'é1' 'é2'
fv.fm._read 0 "$RD" >/dev/null
__FMFV_0_fnm[0]='12/0/stale' __FMFV_0_fsz[0]=1 __FMFV_0_fdt[0]=x
fv.fm._read 0 "$RD" >/dev/null; r=$?
if [[ $r == 0 && ${#__FMFV_0_fnm[@]} == 0 && ${#__FMFV_0_fsz[@]} == 0 && ${#__FMFV_0_fdt[@]} == 0 ]]; then kt_test_pass ok
else kt_test_fail "rc $r fnm [${__FMFV_0_fnm[*]}] fsz [${__FMFV_0_fsz[*]}]"; fi

kt_test_section "010: INC, links, the title"
CH=$TMP/ch
fmt_tree "$CH" f:c1 f:c2 f:c3 f:c4 f:c5 f:c7 >/dev/null
fm_keys "$TMP/escf10.keys" raw:$'\e[27u' f10
fm_run __FV_FM_SLICE=2 -- --fv-keys "$TMP/escf10.keys" "$CH"
kt_test_start "a read stopped by Esc (INC 1, the left panel): ' incomplete ' on its divider line in the titles' colour after a ─; the right one's plain"
lrow 19; a=$REPLY; rrow 19; b=$REPLY; at 3 19; c=$REPLY; at 1 19; d=$REPLY
if [[ $FM_RC == 0 && $a == '─ incomplete ┴───────┴────────────────' && $b == '─────────────┴───────┴────────────────' && $c == "$C_HEAD" && $d == "$C_FILE" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$a] [$b] [$c] [$d]"; fi

NOREAD=$TMP/nr
fm_mk "$NOREAD" a b
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$NOREAD" "$CH"
kt_test_start "a folder that cannot be read at the start (INC 2): ' cannot read ' on its divider line (13 cells: no ─ before it), only '..' listed; the other panel plain"
lrow 19; a=$REPLY; rrow 19; b=$REPLY; at 1 19; c=$REPLY; lrow 3; d=$REPLY
if [[ $FM_RC == 0 && $a == ' cannot read ┴───────┴────────────────' && $b == '─────────────┴───────┴────────────────' && $c == "$C_HEAD" && $d == "$BLANK" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$a] [$b] [$c] [$d]"; fi
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" --fv-size 200x50 "$NOREAD" "$CH"
kt_test_start "the same at 200x50: '─ cannot read ' and the line on"
a=${FM_ROW[45]:1:20}
if [[ $FM_RC == 0 && $a == '─ cannot read ──────' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$a]"; fi
NOREAD=''

# links: the listing's kinds set after the read on every runtime, then real links where the runtime makes them
for how in set real; do
    LNK=$TMP/lnk_$how
    if [[ $how == set ]]; then fm_mk "$LNK" file dir/ l1 l2 l3; FM_INJ=1
    elif ! fmt_tree "$LNK" f:file d:dir l:'l1->file' l:'l2->dir' l:'l3->nowhere' >/dev/null; then
        kt_test_start "real links (SKIP: ENV where links cannot be made)"
        kt_test_pass "SKIP: ENV no symbolic links here (${FMT_SKIP[*]})"
        continue
    fi
    FM_POST='fv.fm._focus 0 l1'
    fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$LNK"
    FM_POST='' FM_INJ=0
    kt_test_start "links ($how): rows '..' /dir ~l2 (a link to a folder) file @l1 !l3 (a link to nothing), MC's colours (a link lightgray, one to nothing bright red), l1 focused, the mini status SYMLINK"
    bad=''
    for y in 2:/.. 3:/dir 4:'~l2' 5:' file' 6:@l1 7:'!l3'; do lrow "${y%%:*}"; [[ $REPLY == "${y#*:} "* ]] || bad+=" ${y%%:*}:[$REPLY]"; done
    at 2 4; a=$REPLY; at 2 6; b=$REPLY; at 2 7; c=$REPLY; at 15 7; d=$REPLY; lrow 20; e=$REPLY
    if [[ -z $bad && $a == "$C_LINK" && $b == "$C_FOC" && $c == "$C_STALE" && $d == "$C_STALE" && $e == 'l1            SYMLINK '* ]]; then kt_test_pass ok
    else kt_test_fail "$bad [$a] [$b] [$c] [$d] [$e]"; fi
done

TD="$TMP/日本語の長いフォルダ名です日本語の長いフォルダ名ですEND"
fm_mk "$TD" a
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$TD" "$TD"
kt_test_start "a long title with wide characters: cut by cells from the left (… and the path's end), the frame's corners in place"
r=''
for (( x = 0; x < 40; x++ )); do r+=${VT_C[x]}; done
if [[ $FM_RC == 0 && ${VT_C[0]} == '╔' && ${VT_C[39]} == '╗' && $r == *' …'*'END '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r]"; fi

kt_test_section "010: fork-free key paths (§9.2)"
ALL=$TMP/all
fm_mk "$ALL" "${names[@]}" 'a日本語のファイル名です' sub/
fmt_oddnames "$ALL"
for (( i = 0; i < ${#HN[@]}; i++ )); do RN[zz$i]=${HN[i]}; done
fm_keys "$TMP/many.keys" down pgdn raw:$'\e[A' tab down pgdn raw:$'\e[2~' raw:$'\e[F' raw:$'\e[H' tab raw:$'\e[2~' down f10
FM_INJ=1 FM_POST="fv.fm._set 1 mode brief; PATH=''"
fm_run HOME="$TMP" -- --fv-keys "$TMP/many.keys" "$ALL"
FM_POST='' FM_INJ=0 RN=()
kt_test_start "PATH='' from the first paint on: Down, PgDn, Up, Tab, Ins, End, Home in full and brief mode over odd, hostile and wide names: rc 0, nothing on stderr"
if [[ $FM_RC == 0 && -z $FM_ERR && -z $FM_VT && ${FM_ROW[1]:41:38} == '       Name        │       Name       ' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] vt [$FM_VT] [${FM_ROW[1]:41:38}]"; fi

kt_test_log "010_Paint.sh completed"
