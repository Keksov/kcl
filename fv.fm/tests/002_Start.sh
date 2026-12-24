#!/usr/bin/env bash
# 002_Start.sh - kfm's first frame, headless (stage 2; PLAN §3, §4.2, §4.3,
# §5.3, §7.1, X6, X9): a fixture folder (under the test's temp folder only)
# with odd names — ESC (`esc\e[31mred`), a newline, `_x`, capitals — and a
# subfolder; the frames read back through fv.video's VT model:
#   * the layout: the two panels side by side (a frame each, titled with the
#     folder; the left one active: double lines), the command line on row
#     H-2 with the prompt `DIR$ ` ($HOME as `~`), the key bar on row H-1
#     (`1Help 2Menu … 10Quit`), no menu bar (X6), at 80x24 and at 100x30;
#   * the panels' names: `..`, the folders, then the files (stage 4, X2),
#     each in byte order (§5.3: `Makefile
#     README.md Zed _x a.txt …`), the control characters as `?`, and the
#     frame bytes never carry the name's ESC sequence raw;
#   * X9: no folder = $PWD in both, one = both, two = left and right; a
#     relative folder and `a/../b` shown as the absolute logical path;
#   * byte order whatever the caller exports: bin/kfm with LC_ALL=en_US.UTF-8
#     and GLOBSORT=-name (bash 5.3 imports it; §5.3) lists the same order;
#   * an empty folder: no error; a screen below the minimum (20x6): the cover;
#   * folder paths holding ESC and a newline: the titles and the prompts
#     show `?`, the frame bytes never hold them raw.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
ESC=$'\e'
FIX=$TMP/fix
fm_mk "$FIX" Makefile README.md Zed _x a.txt b.txt "esc${ESC}[31mred" $'new\nline' sub/ 'two words'
fm_mk "$TMP/empty"
fm_mk "$TMP/other" o1 o2/
fm_keys "$TMP/f10.keys" f10
KEYBAR=' 1Help  2Menu  3View  4Edit  5Copy  6RenMov  7Mkdir  8Delete  9PullDn  10Quit   '
# (stage 4: `..` first, then the folders (X2), then the files, each in bytes)
WANT=(.. sub Makefile README.md Zed _x a.txt b.txt 'esc?[31mred' 'new?line' 'two words')

kt_test_section "002: the layout (80x24)"
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$FIX"
kt_test_start "rc 0 (F10), nothing on stderr, the VT model read every frame byte"
if [[ $FM_RC == 0 && -z $FM_ERR && -z $FM_VT && -n $FM_FRAMES ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] vt [$FM_VT]"; fi

kt_test_start "row 0: two frames side by side titled with the folder (cut from the left with …: its end shows), the left one active (double lines), the right one not"
r=${FM_ROW[0]}
if [[ ${r:0:1} == '╔' && ${r:39:1} == '╗' && ${r:40:1} == '┌' && ${r:79:1} == '┐' && $r == *'/fix '* ]]; then kt_test_pass "$r"; else kt_test_fail "[$r]"; fi

kt_test_start "rows 1-20: the panels' sides; row 21: their bottoms"
bad=''
for (( y = 1; y <= 20; y++ )); do
    r=${FM_ROW[y]}
    [[ ${r:0:1} == '║' && ${r:39:1} == '║' && ${r:40:1} == '│' && ${r:79:1} == '│' ]] || bad+=" $y:[$r]"
done
r=${FM_ROW[21]}
[[ ${r:0:1} == '╚' && ${r:39:1} == '╝' && ${r:40:1} == '└' && ${r:79:1} == '┘' ]] || bad+=" 21:[$r]"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "row 22: the command line, the prompt '~/fix\$ ' (HOME = the test folder) and blanks; row 23: the key bar"
want=$(printf '%-80s' '~/fix$ ')
if [[ ${FM_ROW[22]} == "$want" && ${FM_ROW[23]} == "$KEYBAR" ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[22]}] [${FM_ROW[23]}]"; fi

kt_test_start "the names in both panels (the 17 item rows): '..', the folders, the files, each in byte order (§5.3, X2), control characters as '?', nothing more"
bad=''
for (( i = 0; i < 17; i++ )); do
    fm_left $(( i + 1 )); l=$REPLY
    fm_right $(( i + 1 )); r=$REPLY
    w=${WANT[i]-}
    [[ $l == "$w" && $r == "$w" ]] || bad+=" $i:[$l|$r] want [$w]"
done
if [[ -z $bad ]]; then kt_test_pass "${WANT[*]}"; else kt_test_fail "$bad"; fi

kt_test_start "the frame bytes never hold the name's ESC sequence nor its newline raw (fv.video's checked path)"
if [[ $FM_FRAMES != *"${ESC}[31mred"* && $FM_FRAMES != *$'new\nline'* && $FM_FRAMES == *'esc?[31mred'* ]]; then kt_test_pass ok; else kt_test_fail "raw name in the frames"; fi

kt_test_start "no menu bar (X6): row 0 is the panels' frames, no ' File ' item"
if [[ ${FM_ROW[0]} != *' File '* && ${FM_ROW[0]:0:1} == '╔' ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[0]}]"; fi

kt_test_section "002: X9, the folders"
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" "$FIX" "$TMP/other"
kt_test_start "two folders: the left panel DIR1's names, the right one DIR2's"
fm_left 3; a=$REPLY; fm_right 1; b=$REPLY; fm_right 2; c=$REPLY; fm_right 3; d=$REPLY; fm_right 4; e=$REPLY
if [[ $FM_RC == 0 && $a == Makefile && $b == .. && $c == o2 && $d == o1 && -z $e ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$a] [$b] [$c] [$d] [$e]"; fi

kt_test_start "no folder: \$PWD in both panels; the prompt shows it"
( cd "$TMP/other" && fm_run HOME=/nonexistent -- --fv-keys "$TMP/f10.keys" )
fm_screen "$TMP/fm.out" 80 24
P=$(cd "$TMP/other" && pwd)
fm_left 3; a=$REPLY; fm_right 3; b=$REPLY
# (a prompt over two thirds of the row is cut from the left with '…')
if [[ $a == o1 && $b == o1 ]] && [[ ${FM_ROW[22]} == "$P\$ "* || ( ${FM_ROW[22]} == '…'*'/other$ '* && $P == *"${FM_ROW[22]:1:20}"* ) ]]; then kt_test_pass "${FM_ROW[22]%%  *}"
else kt_test_fail "[$a] [$b] [${FM_ROW[22]}]"; fi
kt_test_start "the cut prompt: two thirds of the row (53 characters with the '…'), the rest blank"
p="${FM_ROW[22]%%\$ *}\$ "
if (( ${#P} + 2 <= 53 )) || (( ${#p} == 53 )); then kt_test_pass "${#p}"; else kt_test_fail "${#p}: [$p]"; fi

kt_test_start "a relative folder and 'sub/..' are shown as the absolute logical path (the prompt)"
( cd "$TMP" && fm_run HOME=/nonexistent -- --fv-keys "$TMP/f10.keys" fix/sub/.. other )
fm_screen "$TMP/fm.out" 80 24
P=$(cd "$TMP" && pwd)
fm_right 3; b=$REPLY
if [[ ${FM_ROW[22]} == "$P/fix\$ "* || ( ${FM_ROW[22]} == '…'*"/fix\$ "* && ${FM_ROW[22]} != *'/sub'* && ${FM_ROW[22]} != *'..'* ) ]] && [[ $b == o1 ]]; then kt_test_pass "${FM_ROW[22]%%  *}"; else kt_test_fail "[${FM_ROW[22]}] [$b]"; fi

kt_test_start "an empty folder: empty panels but '..', rc 0, nothing on stderr"
fm_run -- --fv-keys "$TMP/f10.keys" "$TMP/empty"
fm_left 1; a=$REPLY; fm_left 2; b=$REPLY
if [[ $FM_RC == 0 && -z $FM_ERR && $a == .. && -z $b && ${FM_ROW[23]} == "$KEYBAR" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$a] [$b] err [$FM_ERR]"; fi

kt_test_section "002: other sizes"
fm_run HOME="$TMP" -- --fv-keys "$TMP/f10.keys" --fv-size 100x30 "$FIX"
kt_test_start "100x30: the frames end on row 27, the prompt on row 28, the key bar on row 29; the panels 50 columns each"
r0=${FM_ROW[0]} r27=${FM_ROW[27]}
if [[ $FM_RC == 0 && ${r0:0:1} == '╔' && ${r0:49:1} == '╗' && ${r0:50:1} == '┌' && ${r0:99:1} == '┐' && ${r27:0:1} == '╚' && ${r27:50:1} == '└' \
    && ${FM_ROW[28]} == '~/fix$ '* && ${FM_ROW[29]} == ' 1Help '*' 10Quit '* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$r0] [$r27] [${FM_ROW[28]}] [${FM_ROW[29]}]"; fi

fm_run -- --fv-keys "$TMP/f10.keys" --fv-size 20x6 "$FIX"
kt_test_start "20x6, below the minimum: rc 0, nothing on stderr, the cover's two lines (cut to the width) and nothing else"
want='The window is too s|20x6, needs 40x12'
t=''
for r in "${FM_ROW[@]}"; do r=${r#"${r%%[! ]*}"} r=${r%"${r##*[! ]}"}; [[ -z $r ]] || t+=${t:+|}$r; done
if [[ $FM_RC == 0 && -z $FM_ERR && -z $FM_VT && $t == "$want" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] vt [$FM_VT] [$t]"; fi

kt_test_section "002: a folder path with ESC or a newline (the title and the prompt)"
DE="$TMP/dir${ESC}[32mx" DN="$TMP/nl"$'\n'"dir"
mkdir -p "$DE" "$DN"
fm_keys "$TMP/tab10.keys" tab f10
fm_run HOME=/nonexistent -- --fv-keys "$TMP/f10.keys" --fv-size 200x30 "$DE" "$DN"
a0=${FM_ROW[0]} a28=${FM_ROW[28]} af=$FM_FRAMES arc=$FM_RC
fm_run HOME=/nonexistent -- --fv-keys "$TMP/tab10.keys" --fv-size 200x30 "$DE" "$DN"
kt_test_start "DIR1 and DIR2 holding ESC [32m and a newline: the titles and both prompts show them as '?', the frame bytes never hold them raw"
if [[ $arc == 0 && $FM_RC == 0 && $a0 == *"dir?[32mx"* && $a0 == *'nl?dir'* && $a28 == *'dir?[32mx$ '* && ${FM_ROW[28]} == *'nl?dir$ '* \
    && $af$FM_FRAMES != *"${ESC}[32mx"* && $af$FM_FRAMES != *$'nl\ndir'* ]]; then kt_test_pass ok
else kt_test_fail "rc $arc/$FM_RC [$a0] [$a28] [${FM_ROW[28]}]"; fi

kt_test_section "002: byte order whatever the caller exports (§5.3)"
fm_cmd LC_ALL=en_US.UTF-8 GLOBSORT=-name HOME="$TMP" -- --fv-headless --fv-keys "$TMP/f10.keys" --fv-out "$TMP/cmd.out" "$FIX"
fm_screen "$TMP/cmd.out" 80 24
# (a runtime without the locale warns once on stderr: setlocale; that is bash's, not kfm's)
err=''
while IFS= read -r l || [[ -n $l ]]; do [[ $l == *setlocale* ]] || err+=$l$'\n'; done < "$FVW_TMP/c.err"
bad=''
for (( i = 0; i < ${#WANT[@]}; i++ )); do
    fm_left $(( i + 1 ))
    [[ $REPLY == "${WANT[i]}" ]] || bad+=" $i:[$REPLY]"
done
kt_test_start "bin/kfm under LC_ALL=en_US.UTF-8 and GLOBSORT=-name: the same byte order (bash ${BASH_VERSION%%(*})"
if [[ $FM_RC == 0 && -z $err && -z $bad ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] $bad"; fi

kt_test_log "002_Start.sh completed"
