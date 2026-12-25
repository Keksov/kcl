#!/usr/bin/env bash
# 016_CmdLine.sh - the command line (stage 11; PLAN §7.1-§7.3, Q2, Q9, Q14,
# FM-O3), headless through fm_run with the unit loaded in this shell
# (mutants.sh reaches every assertion). A run's state is taken at each F12 (a
# hook: the line's text and cursor, the active panel, the run status, NCC,
# the history's count, fm_navlib's dump of the model, the frames so far):
#   * the routing table, each key on an empty line and on a line with text:
#     a character goes to the line, Space too (PLAN §8, Q9), but `+` `-` `*`
#     only while it is empty (the masks); Left Right Home End Backspace Del
#     edit the text, on an empty line they are the panel's (Backspace: `..`);
#     Up Down PgUp PgDn Ins are always the panel's; Enter with text runs it,
#     on an empty line (or blanks only, emptied) it is the panel's Enter;
#   * a Ctrl+X prefix ends at a click, a paste, a quick search (Ctrl+S, an
#     Alt key): the next `p` is typed; Ctrl+C in a quick search ends the
#     search only (the line keeps its text);
#   * a paste (bracketed, Shift+Ins) reaches the line, empty or not; a TAB
#     in it is a blank; a line break or a byte that is not UTF-8 refuses it
#     whole (a message box), as a typed byte that is not UTF-8 is refused;
#     Ctrl+X p / t whose names do not fit in MaxLen: refused whole;
#   * the terminal cursor at the line's edit position while a panel has the
#     focus (fv.views.cursorView), hidden while a message box runs;
#   * a command in a folder removed from outside: the message box, `Not
#     run`, the panel on the nearest parent, nothing on stderr; the child's
#     environment: no KBOOL_HOME / LC_CTYPE that kfm exported for itself,
#     OLDPWD the panel's previous folder (unset before one);
#   * the history list in dialog colours (a visible focus bar, not the panel
#     colours); Ctrl+C closes it;
#   * the line keeps sfSelected only for its own calls (Tab twice, then a
#     character is appended, not a replacement of a selected text);
#   * Enter runs the text in the active panel's folder (bash -c, the child
#     the one fork): `Exit status N` in that panel's mini status until the
#     next key, both panels read again (a new file shows, the focus and the
#     marks kept by name), the line emptied;
#   * a lone `cd` moves the panel (relative, `..`, quoted, a backslash, `--`
#     before a leading `-`, non-ASCII, absolute, `~`, `~/W`, bare `cd`, `cd -`
#     twice, `cd -` before any change: nothing, blanks around); anything more
#     (`&&`, an option, two words, `$HOME`, `~user`) runs as a command; a
#     folder that does not exist: the stage-5 message box, the panel stays;
#     the words quote-removed first, then bash's rules (`cd -- -`, `cd '-'`,
#     `cd \-`: the previous folder; `cd '--'`: HOME; `cd "-P"`, `cd '-x'`,
#     `cd "$HOME"`, `cd s*`, `cd sub;x`, `cd a=~/x`: commands); CDPATH as
#     bash reads it; HOME empty: `cd` is a command; the Windows runtimes:
#     `\` a `/`, C:x a command; `cd -` after Ctrl+R / Ctrl+U;
#   * Ctrl+X p / t (P / T the same; Ctrl+P / Ctrl+T: the other panel), Alt+Enter: the
#     names `printf %q` + a blank at the cursor; t without marks: the focused
#     one; Ctrl+X + another key: nothing; the odd names (fmt_oddnames: space,
#     leading -, newline, TAB, ESC, glob characters, UTF-8, a bad byte) back
#     unchanged (as the panel lists them, each a file) through a real
#     `printf '%s\0'` run (the round trip);
#   * the history: Alt+P / Alt+N (past either end: nothing; past the newest:
#     the line's own text), Alt+H the list (Enter takes the focused string,
#     Esc nothing), a repeated command once; an executable's Enter `./NAME`
#     runs and is in it; a file without an x bit does not run;
#   * Ctrl+C empties the line and counts in NCC;
#   * the prompt follows the active panel (`~` for $HOME); the line's cells
#     (prompt, text, blanks) all in the app palette's entry 8 (FM-O3);
#   * PATH='': typing, editing, Ctrl+X, Ctrl+C, a lone `cd -`, the history: the same
#     screen as with a PATH, nothing on stderr (a run reads the panels again:
#     that read needs its tools, as Ctrl+R's does).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmcl_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmcl_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
# (a command that goes wrong writes here, never in the source tree; a
# subfolder, so that `../x` stays in TMP too)
mkdir -p -- "$TMP/cwd"
cd "$TMP/cwd" || exit 1
LEFT=raw:$'\e[D' RIGHT=raw:$'\e[C' HM=raw:$'\e[H' EN=raw:$'\e[F' DEL=raw:$'\e[3~' BS=raw:$'\x7f'
PGUP=raw:$'\e[5~' ALTP=raw:$'\ep' ALTN=raw:$'\en' ALTH=raw:$'\eh' ALTENT=raw:$'\e\r' K_ESC=raw:$'\e[27u'
S=$TMP/s S2=$TMP/s2 H=$TMP/home
# S's rows: 0 .., 1-4 the folders, 5-9 a.txt … e.txt
fmt_tree "$S" d:sub d:sub/in 'd:sp ace' d:-dash $'d:\xc3\xbcn\xc3\xaf' f:a.txt f:b.txt f:c.txt f:d.txt f:e.txt >/dev/null
fmt_tree "$S2" f:x.txt 'f:y z.txt' >/dev/null
fmt_tree "$H" d:hsub d:hsub/deep >/dev/null
U=$'\xc3\xbcn\xc3\xaf'

# the F12 hook: c.N = text, CurPos, the active panel, ST, SN, NCC, the
# history's count; d.N = fm_navlib's dump; f.N = the frames so far
cdump() {
    local __fvm_an t
    CN=$(( ${CN:-0} + 1 ))
    fv.dialogs.getText "$__FV_FM_CMD"; t=$RESULT
    local -n c=${__FV_FM_CMD}_data
    fv.fm._act
    fv.histlist.historyCount "$__FV_FM_HLI"
    printf '%s\0' "$t" "${c[CurPos]}" "$__fvm_an" "$__FV_FM_ST" "$__FV_FM_SN" "$__FV_FM_NCC" "$RESULT" "$(( (${c[State]:-0} & FV_SF_SELECTED) != 0 ))" > "$TMP/c.$CN"
    dump "$TMP/d.$CN"
    cp -- "$TMP/fm.out" "$TMP/f.$CN"
}
HK[kbF12]=cdump
run() { rm -f -- "$TMP"/c.* "$TMP"/d.* "$TMP"/f.* "$TMP"/snap.*; go "$@"; }
typ() { local i; for (( i = 0; i < ${#1}; i++ )); do KEYS+=("raw:${1:i:1}"); done; }

# chk N KEY=VALUE... — REPLY = '' or what differs at the F12 dump N. KEYs: t
# (text) p (CurPos) a (active) st sn ncc h (history count) sel (sfSelected) d0 d1 f0 f1 (focus)
# n0 n1 (focused name) ma0 (marked names) mc0 (how many marked); stp: ST
# matched as a pattern
chk() {
    local n=$1 kv k v g bad=''
    local -a C=()
    shift
    if [[ ! -e $TMP/c.$n ]]; then REPLY=" no dump $n"; return; fi
    mapfile -d '' -t C < "$TMP/c.$n"
    getd "$TMP/d.$n"
    for kv; do
        k=${kv%%=*} v=${kv#*=}
        case $k in
            t) g=${C[0]-} ;; p) g=${C[1]-} ;; a) g=${C[2]-} ;; st) g=${C[3]-} ;; stp) g=${C[3]-}; if [[ $g == $v ]]; then g=$v; fi ;; sn) g=${C[4]-} ;; ncc) g=${C[5]-} ;; h) g=${C[6]-} ;; sel) g=${C[7]-} ;;
            d0) g=${DUMP[0]-} ;; d1) g=${DUMP[1]-} ;; f0) g=${DUMP[2]-} ;; f1) g=${DUMP[3]-} ;; ma0) g=${DUMP[8]-} ;;
            mc0) g=${DUMP[8]-}; if [[ -z $g ]]; then g=0; else g=${g//[!,]/}; g=$(( ${#g} + 1 )); fi ;;
            n0) g=${DUMP[18]-} ;; n1) g=${DUMP[19]-} ;;
            *) g="?$k" ;;
        esac
        [[ $g == "$v" ]] || bad+=" $k=[$g] want [$v]"
    done
    REPLY=$bad
}
# step TITLE N KEY=VALUE...
step() {
    local t=$1
    shift
    kt_test_start "$t"
    chk "$@"
    if [[ -z $REPLY ]]; then kt_test_pass ok; else kt_test_fail "dump $1:$REPLY"; fi
}
# frm N — FM_ROW / VT_A from the frames of dump N
frm() { fm_screen "$TMP/f.$1" 80 24; }

DIRS=("$S" "$S2")
RUNENV=()

kt_test_section "016: the routing, an empty line"
KEYS=(f12 down f12 "$EN" f12 "$HM" f12 pgdn f12 up f12 space f12 ctrlc ins f12 'raw:*' f12 raw:- enter f12 raw:+ enter f12
    "$LEFT" f12 "$RIGHT" f12 "$DEL" f12 ctrl:X raw:p f12 ctrlc f12 "$BS" f12 enter f12)
run "${KEYS[@]}"
step "the start: an empty line, the left panel active, the focus on '..'" 1 t= p=0 a=0 f0=0 d0="$S" ncc=0
step "Down: the panel's" 2 t= f0=1
step "End: the panel's (the last row)" 3 t= f0=9
step "Home: the panel's (the first row)" 4 t= f0=0
step "PgDn: the panel's" 5 t= f0=9
step "Up: the panel's" 6 t= f0=8 n0=d.txt
step "Space: the line's (a blank typed; no mark, the focus stays)" 7 t=' ' p=1 f0=8 ma0=
step "Ctrl+C, Ins: the panel's (marks, moves down)" 8 t= f0=9 ma0=d.txt ncc=1
step "'*': the panel's (the files inverted)" 9 t= mc0=4
step "'-' + Enter: the panel's mask box (all unmarked)" 10 t= mc0=0
step "'+' + Enter: the panel's mask box (all marked)" 11 t= mc0=5
step "Left: not the line's" 12 t= p=0
step "Right: not the line's" 13 t= p=0
step "Del: not the line's" 14 t= p=0
step "Ctrl+X p: the focused name and a blank" 15 t='e.txt ' p=6 f0=9
step "Ctrl+C: the line emptied, NCC 2" 16 t= p=0 ncc=2 f0=9
step "Backspace: the panel up" 17 t= d0="$TMP"
step "Enter: the panel's (into the folder we came from)" 18 t= d0="$S"
kt_test_start "the run: rc 0, nothing on stderr"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "016: the routing, a line with text"
KEYS=(raw:ab f12 "$LEFT" f12 raw:X f12 "$HM" f12 "$EN" f12); typ '+-* '; KEYS+=(f12 "$BS" f12 "$HM" "$DEL" f12 down f12 pgdn f12 up f12 ins f12
    ctrlc f12 space f12 "$BS" raw:a space "$HM" "$DEL" f12 "$PGUP" enter f12 "$RIGHT" raw:q "$EN" ctrl:Y f12)
run "${KEYS[@]}"
step "typed: the line's, the panel unmoved" 1 t=ab p=2 f0=0
step "Left: the line's" 2 t=ab p=1
step "a character at the cursor" 3 t=aXb p=2
step "Home: the line's" 4 p=0 f0=0
step "End: the line's" 5 p=3 f0=0
step "'+' '-' '*' Space: the line's (no mark, no mask box)" 6 t='aXb+-* ' mc0=0 f0=0
step "Backspace: the line's (the panel stays)" 7 t='aXb+-*' d0="$S"
step "Del: the line's" 8 t='Xb+-*' p=0
step "Down: the panel's, the text kept" 9 t='Xb+-*' f0=1
step "PgDn: the panel's" 10 t='Xb+-*' f0=9
step "Up: the panel's" 11 t='Xb+-*' f0=8
step "Ins: the panel's (marks, moves down)" 12 t='Xb+-*' ma0=d.txt f0=9
step "Ctrl+C: the line emptied (NCC 1), the focus and the marks kept" 13 t= ncc=1 f0=9 ma0=d.txt
step "Space on the emptied line: the line's too (no mark)" 14 t=' ' p=1 mc0=1
step "Backspace, 'a', Space, Home, Del: the line's" 15 t=' ' p=0
step "Enter on blanks only: the line emptied, then the panel's Enter (on '..': up)" 16 t= d0="$TMP"
step "Ctrl+Y: the line's (the text deleted)" 17 t= p=0
kt_test_start "the run: rc 0, nothing on stderr"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "016: Enter runs the text"
rm -f -- "$S/made.txt" "$S2/new2.txt" "$S2/where.txt"
KEYS=(down down down down down down down ins up up); typ 'echo hi > made.txt; : > ../s2/new2.txt'; KEYS+=(enter f12)
typ 'exit 3'; KEYS+=(enter f12 raw:x f12 ctrlc tab); typ 'pwd > where.txt'; KEYS+=(enter f12)
run "${KEYS[@]}"
step "a command: run (status 0), the line emptied, the focus (b.txt) and the mark (c.txt) kept, in the history" 1 t= st='Exit status 0' sn=0 n0=b.txt ma0=c.txt d0="$S" h=1
kt_test_start "it ran in the left panel's folder"
r=''; { IFS= read -r r || :; } < "$S/made.txt" 2>/dev/null
if [[ $r == hi ]]; then kt_test_pass ok; else kt_test_fail "made.txt [$r]"; fi
frm 1
lnames; l=$REPLY; rnames; r=$REPLY
kt_test_start "both panels read again (made.txt left, new2.txt right); 'Exit status 0' in the left mini status"
if [[ "|$l" == *'|made.txt|'* && "|$r" == *'|new2.txt|'* && ${FM_ROW[20]:1:38} == *'Exit status 0'* ]]; then kt_test_pass ok
else kt_test_fail "left [$l] right [$r] status [${FM_ROW[20]}]"; fi
step "exit 3: 'Exit status 3'" 2 st='Exit status 3' sn=0 h=2
step "the next key ends the status" 3 st= t=x
frm 3
mini0
kt_test_start "the mini status shows the focused name again"
if [[ $REPLY == b.txt ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[20]}]"; fi
step "on the right panel: run there, its mini status" 4 a=1 sn=1 st='Exit status 0'
kt_test_start "it ran in the right panel's folder"
r=''; { IFS= read -r r || :; } < "$S2/where.txt" 2>/dev/null
if [[ $r == "$S2" ]]; then kt_test_pass ok; else kt_test_fail "where.txt [$r] want [$S2]"; fi
kt_test_start "the run: rc 0, nothing on stderr"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "016: cd"
rm -f -- "$S/sub/m2.txt"
RUNENV=(HOME="$H")
CDS=('cd -' 'cd sub' 'cd ..' "cd 'sp ace'" 'cd -' 'cd "sp ace"' 'cd ..' 'cd sp\ ace' 'cd -- ../-dash' "cd ../$U" 'cd ~'
    "cd '$S'" 'cd' 'cd ~/hsub' 'cd -' '  cd   ..  ' "cd '$S'" 'cd sub && echo x > m2.txt' 'cd -x' 'cd $HOME' "cd 'sp ace' sub" 'cd ~nouser9')
WANT=("$S" "$S/sub" "$S" "$S/sp ace" "$S" "$S/sp ace" "$S" "$S/sp ace" "$S/-dash" "$S/$U" "$H"
    "$S" "$H" "$H/hsub" "$H" "$TMP" "$S" "$S" "$S" "$S" "$S" "$S")
KEYS=()
for c in "${CDS[@]}"; do typ "$c"; KEYS+=(enter f12); done
typ 'cd nope'; KEYS+=(enter enter f12)
SNAP=$TMP/snap
run "${KEYS[@]}"
SNAP=''
for (( i = 0; i < ${#CDS[@]}; i++ )); do
    if (( i < 17 )); then st=st= w="moves the panel"; else st='stp=Exit status *' w='runs as a command, the panel stays'; fi
    step "[${CDS[i]}]: $w" "$(( i + 1 ))" d0="${WANT[i]}" t= "$st"
done
kt_test_start "'cd sub && echo …' ran in the child (sub/m2.txt)"
if [[ -f $S/sub/m2.txt ]]; then kt_test_pass ok; else kt_test_fail "no sub/m2.txt"; fi
step "cd to a folder that does not exist: the panel stays" "$(( ${#CDS[@]} + 1 ))" d0="$S"
boxtext 1
kt_test_start "… and the message box says so"
if [[ $REPLY == *Cannotreadfolder*nope*doesnotexist* ]]; then kt_test_pass ok; else kt_test_fail "box [$REPLY]"; fi
frm 14
kt_test_start "the prompt follows the panel ('~' for HOME: '~/hsub\$' after cd ~/hsub)"
if [[ ${FM_ROW[22]} == '~/hsub$ '* ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[22]}]"; fi
RUNENV=()

# cds TITLE — the CDS run (each `cd …` + Enter + F12; the start: DIRS), then a
# step per CDS[i]: the panel on WANT[i]; RUN[i] 1: ran as a command (a status)
cds() {
    local i st w
    KEYS=()
    for c in "${CDS[@]}"; do typ "$c"; KEYS+=(enter f12); done
    run "${KEYS[@]}"
    for (( i = 0; i < ${#CDS[@]}; i++ )); do
        if [[ ${RUN[i]} == 1 ]]; then st='stp=Exit status *' w='runs as a command, the panel stays'; else st=st= w='moves the panel'; fi
        step "$1 [${CDS[i]}]: $w" "$(( i + 1 ))" d0="${WANT[i]}" t= "$st"
    done
}
kt_test_section "016: cd, the words quote-removed first, then bash's rules"
RUNENV=(HOME="$H")
CDS=('cd sub' 'cd -- -' 'cd -- -dash' "cd '-'" 'cd \-' 'cd "-P"' "cd '--'" 'cd "$HOME"' "cd '$S'" 'cd "--"' "cd '-x'" 'cd s*' 'cd sub;x' 'cd -x;y'
    'cd a=~/x' 'cd #x' 'cd ~/hsub' "cd ''" 'cd ~nouser9/x' 'cd "a' 'cd `pwd`')
WANT=("$S/sub" "$S" "$S/-dash" "$S" "$S/-dash" "$S/-dash" "$H" "$H" "$S" "$H" "$H" "$H" "$H" "$H"
    "$H" "$H" "$H/hsub" "$H/hsub" "$H/hsub" "$H/hsub" "$H/hsub")
RUN=(0 0 0 0 0 1 0 1 0 0 1 1 1 1 1 1 0 1 1 1 1)
cds quoted

kt_test_section "016: cd with CDPATH (bash's lookup: each entry, an empty one and a relative one from the panel's folder; not for ./ ../)"
RUNENV=(HOME="$H" CDPATH="hsub:$S:")
DIRS=("$H" "$S2")
CDS=('cd sub' 'cd ~' 'cd deep' 'cd ~' 'cd hsub' 'cd ..')
WANT=("$S/sub" "$H" "$H/hsub/deep" "$H" "$H/hsub" "$H")
RUN=(0 0 0 0 0 0)
KEYS=()
for c in "${CDS[@]}"; do typ "$c"; KEYS+=(enter f12); done
typ 'cd ./sub'; KEYS+=(enter enter f12)
SNAP=$TMP/snap
run "${KEYS[@]}"
SNAP=''
for (( i = 0; i < ${#CDS[@]}; i++ )); do step "CDPATH [${CDS[i]}]: moves the panel" "$(( i + 1 ))" d0="${WANT[i]}" t= st=; done
step "CDPATH ['cd ./sub']: no lookup (the panel's sub does not exist: the box, the panel stays)" 7 d0="$H"
boxtext 1
kt_test_start "… and the message box says so"
if [[ $REPLY == *Cannotreadfolder*sub*doesnotexist* ]]; then kt_test_pass ok; else kt_test_fail "box [$REPLY]"; fi
DIRS=("$S" "$S2")

kt_test_section "016: cd with HOME empty: a command"
RUNENV=(HOME=)
CDS=('cd' 'cd ~' 'cd ~/x' 'cd --')
WANT=("$S" "$S" "$S" "$S")
RUN=(1 1 1 1)
cds 'HOME empty'
RUNENV=()

if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    kt_test_section "016: cd on the Windows runtimes: \\ is /, C:x a command (never kfm's own folder)"
    CDS=("cd 'sub\\in'" 'cd C:x' "cd '..\\..'" 'cd "C:"x' 'cd //' "cd '\\\\'")
    WANT=("$S/sub/in" "$S/sub/in" "$S" "$S" "$S" "$S")
    RUN=(0 1 0 1 1 1)
    cds windows
else
    kt_test_section "016: cd to a folder whose name holds a backslash (POSIX)"
    BSD=$TMP/bs
    rm -rf -- "$BSD"
    fmt_tree "$BSD" 'd:b\s' >/dev/null
    DIRS=("$BSD" "$BSD")
    CDS=("cd 'b\\s'")
    WANT=("$BSD/b\\s")
    RUN=(0)
    cds posix
    DIRS=("$S" "$S2")
fi

kt_test_section "016: cd - after Ctrl+R (the folder unchanged) and Ctrl+U (the panels' previous folders swapped too)"
KEYS=(); typ 'cd sub'; KEYS+=(enter ctrlr); typ 'cd -'; KEYS+=(enter f12); typ 'cd sub'; KEYS+=(enter ctrlu); typ 'cd -'; KEYS+=(enter f12)
run "${KEYS[@]}"
step "cd sub, Ctrl+R, cd -: back where it was" 1 d0="$S"
step "cd sub, Ctrl+U, cd -: the left panel's previous folder is the right one's (none): it stays" 2 d0="$S2" d1="$S/sub"

kt_test_section "016: Ctrl+X p / t, Alt+Enter"
rm -f -- "$S2/new2.txt" "$S2/where.txt"
KEYS=(tab down down tab down down down down down ctrl:X raw:p f12 ctrl:X ctrl:P f12 ctrl:X raw:t f12 ins ins ctrl:X raw:t f12
    ctrl:X ctrl:T f12 ctrl:X raw:q f12 "$ALTENT" f12 ctrl:X raw:P f12 ctrl:X ctrlc f12 raw:z raw:z "$HM" ctrl:X raw:p f12)
run "${KEYS[@]}"
YZ='y\ z.txt '
step "Ctrl+X p: the focused name" 1 t='a.txt ' n0=a.txt n1='y z.txt'
step "Ctrl+X Ctrl+P: the other panel's focused name, quoted" 2 t="a.txt $YZ"
step "Ctrl+X t, nothing marked: the focused name" 3 t="a.txt ${YZ}a.txt "
step "Ctrl+X t: the marked names in display order" 4 t="a.txt ${YZ}a.txt a.txt b.txt " n0=c.txt
step "Ctrl+X Ctrl+T: the other panel's (none marked: its focused one)" 5 t="a.txt ${YZ}a.txt a.txt b.txt $YZ"
step "Ctrl+X q: nothing" 6 t="a.txt ${YZ}a.txt a.txt b.txt $YZ"
step "Alt+Enter: the focused name" 7 t="a.txt ${YZ}a.txt a.txt b.txt ${YZ}c.txt "
step "Ctrl+X P (Shift): as p" 8 t="a.txt ${YZ}a.txt a.txt b.txt ${YZ}c.txt c.txt "
step "Ctrl+X Ctrl+C: the Ctrl+C (the line emptied)" 9 t= ncc=1
step "inserted at the cursor" 10 t='c.txt zz' p=6
kt_test_start "the run: rc 0, nothing on stderr"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "016: the Ctrl+X prefix ends at a click, a quick search, a paste; Ctrl+C in a quick search"
PASTE=raw:$'\e[200~PASTED\e[201~'
KEYS=(ctrl:X click:10:5 raw:p f12 ctrlc ctrl:X ctrl:S "$K_ESC" raw:p f12 ctrlc ctrl:X "$PASTE" raw:p f12 ctrlc
    ctrl:X raw:$'\ea' "$K_ESC" raw:p f12 ctrlc raw:ab ctrl:S raw:x ctrlc f12 raw:c f12)
run "${KEYS[@]}"
step "Ctrl+X, a click, p: p typed" 1 t=p ncc=0
step "Ctrl+X, Ctrl+S, Esc, p: p typed" 2 t=p ncc=1
step "Ctrl+X, a paste, p: the paste and p" 3 t=PASTEDp ncc=2
step "Ctrl+X, Alt+A (a quick search), Esc, p: p typed" 4 t=p ncc=3
step "Ctrl+C in a quick search: the search ends (counted), the line keeps its text" 5 t=ab ncc=5
step "… the next character is the line's again" 6 t=abc

kt_test_section "016: a paste into the line (bracketed, Shift+Ins)"
SHINS=raw:$'\e[2;2~'
KEYS=("$PASTE" f12 "$HM" raw:$'\e[200~ab\e[201~' f12 ctrlc "$SHINS" f12 raw:x "$SHINS" f12 ctrlc raw:$'\e[200~a\tb\e[201~' f12 ctrlc
    raw:q raw:$'\e[200~x\ny\e[201~' enter f12 raw:$'\e[200~a\xffb\e[201~' enter f12 raw:$'\xff' enter f12)
POST="FV_CLIPBOARD=CLIP"
SNAP=$TMP/snap
run "${KEYS[@]}"
SNAP='' POST=''
step "a paste on an empty line: the line's" 1 t=PASTED p=6
step "a paste at the cursor of a line with text" 2 t=abPASTED p=2
step "Shift+Ins on an empty line: the clipboard" 3 t=CLIP
step "Shift+Ins after text" 4 t=CLIPxCLIP
step "a TAB in a paste: a blank" 5 t='a b'
step "a paste with a line break: refused whole" 6 t=q
step "a paste with a byte that is not UTF-8: refused whole (never a ?)" 7 t=q
step "a typed byte that is not UTF-8: refused" 8 t=q
kt_test_start "… each refusal a message box"
boxtext 1; b1=$REPLY; boxtext 2; b2=$REPLY; boxtext 3; b3=$REPLY; nsnap
if [[ $REPLY == 3 && $b1 == *Notpasted*linebreak* && $b2 == *Notpasted*notUTF-8* && $b3 == *Nottyped*notUTF-8* ]]; then kt_test_pass ok
else kt_test_fail "boxes $REPLY [$b1] [$b2] [$b3]"; fi
fm_screen "$TMP/snap.1" 80 24
kt_test_start "the terminal cursor is hidden while the message box runs (not on the command line)"
if [[ $VT_VIS == l ]]; then kt_test_pass ok; else kt_test_fail "cursor $VT_VIS at $VT_X,$VT_Y"; fi

kt_test_section "016: Ctrl+X p / t whose names do not fit in MaxLen: refused whole"
HK[kbShiftF11]='printf -v "${__FV_FM_CMD}_data[MaxLen]" %s 7'
SNAP=$TMP/snap
run sf11 down down ctrl:X raw:p enter f12 down down down ctrl:X raw:p f12 ctrl:X raw:p enter f12 ctrl:X raw:t enter f12
SNAP=''
HK[kbShiftF11]=''
step "MaxLen 7, 'sp\\ ace ' (8): refused, nothing cut in" 1 t= n0='sp ace'
step "'a.txt ' (6): in" 2 t='a.txt ' n0=a.txt
step "again (room 1): refused" 3 t='a.txt '
step "Ctrl+X t (room 1): refused" 4 t='a.txt '
kt_test_start "… the box says so"
nsnap
if [[ $REPLY == 3 ]] && boxtext 1 && [[ $REPLY == *Notinserted* ]]; then kt_test_pass ok; else kt_test_fail "boxes / [$REPLY]"; fi

kt_test_section "016: the terminal cursor at the line's edit position (fv.views.cursorView)"
# (the prompt `DIR$` then the line, its cell 0 the blank after `$`: the text from cell 1)
curat() {   # N CHARS-BEFORE-THE-CURSOR -> REPLY '' or what differs
    local p
    frm "$1"
    p=${FM_ROW[22]%%\$*}
    REPLY=''
    if [[ $VT_VIS != h || $VT_Y != 22 || $VT_X != $(( ${#p} + 2 + $2 )) ]]; then REPLY=" dump $1: cursor $VT_VIS $VT_X,$VT_Y want h $(( ${#p} + 2 + $2 )),22"; fi
}
run f12 raw:ab f12 "$LEFT" f12 down f12 tab f12 "$HM" f12
r=''
curat 1 0; r+=$REPLY; curat 2 2; r+=$REPLY; curat 3 1; r+=$REPLY; curat 4 1; r+=$REPLY; curat 5 1; r+=$REPLY; curat 6 0; r+=$REPLY
kt_test_start "on the line while the panels keep the focus: empty, after 'ab', Left, a panel's Down, Tab (the other prompt), Home"
if [[ -z $r ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

kt_test_section "016: a command in a folder removed from outside"
G=$TMP/g
rm -rf -- "$G"
fmt_tree "$G" d:gone/inner f:keep.txt >/dev/null
DIRS=("$G/gone" "$S2")
HK[kbShiftF11]="rmdir -- '$G/gone/inner' '$G/gone'"
KEYS=(sf11); typ 'echo hi > hi.txt'; KEYS+=(enter enter f12)
SNAP=$TMP/snap
run "${KEYS[@]}"
SNAP='' HK[kbShiftF11]=''
DIRS=("$S" "$S2")
step "Enter: the message box, 'Not run', the panel on the nearest parent, the line emptied" 1 st='Not run' sn=0 d0="$G" t=
boxtext 1
kt_test_start "… the box says the folder is gone; nothing ran, nothing on stderr"
if [[ $REPLY == *Cannotreadfolder*gone*doesnotexist* && $FM_RC == 0 && -z $FM_ERR && ! -e $G/hi.txt && ! -e $TMP/cwd/hi.txt ]]; then kt_test_pass ok
else kt_test_fail "box [$REPLY] rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "016: the child's environment (bin/kfm, a caller without KBOOL_HOME, LC_*, LANG, OLDPWD)"
E=$TMP/e
rm -rf -- "$E" "$TMP/env1.bin" "$TMP/env2.bin"
fmt_tree "$E" d:sub >/dev/null
ENVC="printf '%s\\0' \"\${KBOOL_HOME-unset}\" \"\${LC_CTYPE-unset}\" \"\${OLDPWD-unset}\" > '$TMP/env"
KEYS=(); typ "${ENVC}1.bin'"; KEYS+=(enter); typ 'cd sub'; KEYS+=(enter); typ "${ENVC}2.bin'"; KEYS+=(enter f10)
fm_keys "$TMP/k.keys" "${KEYS[@]}"
fm_cmd -u KBOOL_HOME -u LC_CTYPE -u LC_ALL -u LANG -u OLDPWD -- --fv-headless --fv-keys "$TMP/k.keys" --fv-out /dev/null "$E" "$E"
e1=() e2=()
mapfile -d '' -t e1 < "$TMP/env1.bin" 2>/dev/null
mapfile -d '' -t e2 < "$TMP/env2.bin" 2>/dev/null
kt_test_start "no KBOOL_HOME, no LC_CTYPE (kbool's own exports); OLDPWD unset before a panel change, then the panel's previous folder"
if [[ $FM_RC == 0 && "${e1[*]-}" == 'unset unset unset' && "${e2[*]-}" == "unset unset $E" ]]; then kt_test_pass ok
else kt_test_fail "rc [$FM_RC] first [${e1[*]-}] second [${e2[*]-}] err [$FM_ERR]"; fi
# the same in this shell (the unit under test loaded here: the mutants reach
# it): KBOOL_HOME exported as kbool.sh does, LC_CTYPE as kk.localeDefault does
rm -f -- "$TMP/env1.bin" "$TMP/env2.bin"
kt_test_start "in-process: KBOOL_HOME and kk.localeDefault's LC_CTYPE not passed on, OLDPWD the panel's"
if [[ ${LC_ALL[@]@a} == *r* ]]; then kt_test_pass "SKIP: ENV: LC_ALL is readonly here"
else
    fm_run "KBOOL_HOME=$KBOOL_HOME" LC_ALL= LC_CTYPE=C.UTF-8 LANG= OLDPWD=/nonexistent -- --fv-keys "$TMP/k.keys" "$E" "$E"
    e1=() e2=()
    mapfile -d '' -t e1 < "$TMP/env1.bin" 2>/dev/null
    mapfile -d '' -t e2 < "$TMP/env2.bin" 2>/dev/null
    if [[ $FM_RC == 0 && "${e1[*]-}" == 'unset unset unset' && "${e2[*]-}" == "unset unset $E" ]]; then kt_test_pass ok
    else kt_test_fail "rc [$FM_RC] first [${e1[*]-}] second [${e2[*]-}] err [$FM_ERR]"; fi
fi

kt_test_section "016: the history list (TFmHist): dialog colours, Ctrl+C closes it"
KEYS=(); typ 'echo 1 > h1.txt'; KEYS+=(enter); typ 'echo 2 > h2.txt'; KEYS+=(enter "$ALTH" ctrlc f12)
SNAP=$TMP/snap
run "${KEYS[@]}"
SNAP=''
step "Ctrl+C in the list: closed, nothing taken, not the panels' Ctrl+C (not counted)" 1 t= ncc=0 h=2
# the list's snapshot: find the row with the newest string (focused) and the
# one with the older string
fm_screen "$TMP/snap.1" 80 24
fy='' ny='' fx=''
for (( y = 0; y < 24; y++ )); do
    if [[ ${FM_ROW[y]} == *'echo 2 > h2.txt'* ]]; then fy=$y; fx=${FM_ROW[y]%%echo 2*}; fx=${#fx}; fi
    if [[ ${FM_ROW[y]} == *'echo 1 > h1.txt'* ]]; then ny=$y; fi
done
fa='' na='' pc=' 7/4/0 15/4/1 10/4/1 11/4/1 0/6/0 11/6/1 9/4/0 '
if [[ -n $fy && -n $ny ]]; then fa=${VT_A[fy * 80 + fx]} na=${VT_A[ny * 80 + fx]}; fi
kt_test_start "the list: a focus bar unlike the other rows, neither in the panel colours"
if [[ -n $fa && $fa != "$na" && $pc != *" $fa "* && $pc != *" $na "* ]]; then kt_test_pass "focus $fa, rows $na"
else kt_test_fail "rows $fy/$ny [${FM_ROW[fy]-}] focus $fa rows $na"; fi

kt_test_section "016: the line selected only for its own calls"
run raw:ab tab tab raw:c f12
step "'ab', Tab, Tab, 'c': appended (the text was not left selected; sfSelected off between calls)" 1 t=abc p=3 sel=0

kt_test_section "016: the odd names through a real run (Ctrl+X t)"
O=$TMP/odd
rm -rf -- "$O" "$TMP/odd.bin"
fmt_oddnames "$O"
DIRS=("$O" "$O")
# (the model's names, Shift+F12: what Ctrl+X t quotes; Cygwin lists a name with a
# bad byte by its U+F0xx alias, the same file — tdirectory's, not stage 11's)
HK[kbShiftF12]='printf "%s\0" "${__FMFV_0_dn[@]:1}" > "$TMP/dn.bin"'
KEYS=(raw:+ enter sf12); typ "printf '%s\\0' "; KEYS+=(ctrl:X raw:t); typ '> ../odd.bin'; KEYS+=(enter f12)
rm -f -- "$TMP/dn.bin"
run "${KEYS[@]}"
HK[kbShiftF12]=''
DIRS=("$S" "$S2")
got=() dn=()
mapfile -d '' -t got < "$TMP/odd.bin" 2>/dev/null
mapfile -d '' -t dn < "$TMP/dn.bin" 2>/dev/null
declare -A seen=()
miss=''
for g in ${got[@]+"${got[@]}"}; do seen["$g"]=1; [[ -e $O/$g ]] || miss+=" nofile[${g@Q}]"; done
for g in ${dn[@]+"${dn[@]}"}; do [[ -n ${seen["$g"]+x} ]] || miss+=" [${g@Q}]"; done
kt_test_start "every odd name back unchanged: the run's names are the panel's, each a file (${#FMT_ODD[@]} made; left out here: ${#FMT_ODD_SKIP[@]})"
if [[ -z $miss && ${#got[@]} == "${#FMT_ODD[@]}" && ${#dn[@]} == "${#FMT_ODD[@]}" && $FM_RC == 0 ]] && chk 1 st='Exit status 0' && [[ -z $REPLY ]]; then kt_test_pass ok
else kt_test_fail "missing:$miss got ${#got[@]} panel ${#dn[@]} rc [$FM_RC] $REPLY"; fi

kt_test_section "016: the history"
KEYS=(); typ 'echo 1 > h1.txt'; KEYS+=(enter); typ 'echo 2 > h2.txt'; KEYS+=(enter); typ 'cd sub'; KEYS+=(enter raw:z)
KEYS+=("$ALTP" f12 "$ALTP" f12 "$ALTP" "$ALTP" f12 "$ALTN" f12 "$ALTN" "$ALTN" f12 "$ALTN" f12 "$ALTP" f12 ctrlc "$ALTH" down enter f12
    "$ALTH" "$K_ESC" f12 ctrlc); typ 'echo 1 > h1.txt'; KEYS+=(enter f12 "$ALTP" f12)
run "${KEYS[@]}"
step "Alt+P: the newest (cd sub)" 1 t='cd sub' h=3 d0="$S/sub"
step "Alt+P again: the one before" 2 t='echo 2 > h2.txt'
step "Alt+P past the oldest: stays" 3 t='echo 1 > h1.txt'
step "Alt+N: newer" 4 t='echo 2 > h2.txt'
step "Alt+N past the newest: the line's own text (z)" 5 t=z
step "Alt+N again: nothing" 6 t=z
step "then Alt+P: the newest again (no step below the own text)" 7 t='cd sub'
step "Alt+H, Down, Enter: the second newest on the line" 8 t='echo 2 > h2.txt'
step "Alt+H, Esc: nothing" 9 t='echo 2 > h2.txt'
step "a repeated command is in the history once, the newest" 10 t= h=3
step "Alt+P: it" 11 t='echo 1 > h1.txt'
kt_test_start "the run: rc 0, nothing on stderr; the commands ran in sub's parent"
if [[ $FM_RC == 0 && -z $FM_ERR && -f $S/h1.txt && -f $S/h2.txt ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] err [$FM_ERR]"; fi

kt_test_section "016: an executable's Enter"
X=$TMP/x
rm -rf -- "$X"
fmt_tree "$X" "x:run.sh=#!/bin/sh"$'\n'"echo ran > ran.txt"$'\n' "f:plain.txt=echo ran > ran2.txt"$'\n' >/dev/null
DIRS=("$X" "$X")
# (rows: 1 plain.txt, 2 run.sh)
run down enter f12 down enter f12 "$ALTP" f12
DIRS=("$S" "$S2")
step "Enter on a file without an x bit: nothing runs" 1 st= h=0
kt_test_start "… (no ran2.txt)"
if [[ ! -e $X/ran2.txt ]]; then kt_test_pass ok; else kt_test_fail "ran2.txt made"; fi
if [[ -x $X/run.sh ]]; then
    step "Enter on an executable runs ./NAME in its folder" 2 st='Exit status 0' h=1
    kt_test_start "it ran (ran.txt), it is in the history"
    if [[ -f $X/ran.txt ]] && chk 3 t='./run.sh' && [[ -z $REPLY ]]; then kt_test_pass ok; else kt_test_fail "ran.txt [$([[ -f $X/ran.txt ]] && echo y)] $REPLY"; fi
else
    kt_test_start "Enter on an executable runs ./NAME"; kt_test_pass "SKIP: ENV: no x bit here"
fi

kt_test_section "016: the prompt, the palette (FM-O3)"
RUNENV=(HOME="$TMP")
run tab raw:abc
RUNENV=()
kt_test_start "the prompt is the active panel's ('~/s2\$'), the text after it"
r=${FM_ROW[22]:9}
if [[ ${FM_ROW[22]} == '~/s2$ abc'* && $r != *[!\ ]* ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[22]}]"; fi
kt_test_start "the prompt, the text and the blanks: one colour (the app palette's entry 8)"
a=${VT_A[22 * 80]} bad=''
for (( x = 0; x < 80; x++ )); do [[ ${VT_A[22 * 80 + x]} == "$a" ]] || bad+=" $x:${VT_A[22 * 80 + x]}"; done
if [[ -z $bad && $a != G/G/G ]]; then kt_test_pass "$a"; else kt_test_fail "prompt $a:$bad"; fi

kt_test_section "016: PATH=''"
KEYS=(); typ 'cd -'; KEYS+=(enter); typ 'echo p'; KEYS+=("$LEFT" "$HM" ctrl:X raw:p "$EN" ctrl:X ctrl:T "$ALTENT" "$BS" ctrlc "$ALTP" "$ALTN" "$ALTP" "$ALTH" "$K_ESC" raw:/)
HK[kbF12]=''
POST=''
go "${KEYS[@]}"
GF=$FM_GRID rcf=$FM_RC ef=$FM_ERR GR=("${FM_ROW[@]}")
POST="PATH=''"
go "${KEYS[@]}"
POST=''
kt_test_start "typing, editing, Ctrl+X p / Ctrl+T, Alt+Enter, Ctrl+C, a lone cd (cd - first: nothing), Alt+P / N / H under PATH='': rc 0, nothing on stderr, the screen as with a PATH"
if [[ $rcf == 0 && $FM_RC == 0 && -z $ef && -z $FM_ERR && -z $FM_VT && $FM_GRID == "$GF" ]]; then kt_test_pass ok
else d=; for (( y = 0; y < 24; y++ )); do [[ ${GR[y]-} == "${FM_ROW[y]-}" ]] || d+=" $y:[${GR[y]-}]/[${FM_ROW[y]-}]"; done
    kt_test_fail "rc $rcf / $FM_RC err [$ef] [$FM_ERR] vt [$FM_VT] rows:$d"; fi
HK[kbF12]=cdump

kt_test_log "016_CmdLine.sh completed"
