#!/usr/bin/env bash
# 018_ViewEdit.sh - F3 / F4 / Shift+F4 (stage 12; PLAN §7.4, §8.1, FM-D8),
# headless through fm_run with the unit loaded in this shell (mutants.sh
# reaches every assertion). The programs are fake scripts in the test's own
# folder that append their name, cwd, argument count and arguments (NUL
# separated, then an end mark) to a log; the editors also create the file
# named by their last argument. Every run happens in a scratch cwd:
#   * F3: `$PAGER` (an absolute path; a bare name found on PATH; options split
#     at blanks, runs of blanks one separator; a path with blanks that is
#     itself executable is one word), the default `less`; one run in the
#     active panel's folder with the file name as ONE argument; no `Exit
#     status` shown after status 0, shown for another status; on the right
#     panel it is the right panel's folder; F3 on `..` nothing, on a folder
#     (MC: chdir) it is entered, no program run, on a link to nothing a
#     message box (not run);
#   * the odd names (space, leading `-` and `+`, newline, TAB, ESC, `*?[`,
#     `'`, `$(…)`, `;`, UTF-8, a bad byte) reach the program as one argument,
#     `./NAME` when they start with `-` or `+`, never as an option or
#     an expansion (no file made by a name that looks like a command), for F3,
#     F4 and the fvdlg fallback alike;
#   * F4: `${VISUAL:-${EDITOR:-vi}}` (VISUAL first; empty = unset; the default
#     `vi`); F4 on `..` / a folder: nothing; no editor (also PATH=''): a
#     message box, nothing run, no input box for Shift+F4;
#   * Shift+F4: an input box; a name with a space, a leading `-`, UTF-8: the
#     editor runs on it, the file it makes shows in BOTH panels (the other
#     panel on the same folder), the focus and the marks kept; Esc, an empty
#     name, `.`, `..`, `dir/`: nothing run;
#   * no pager: `bin/fvdlg --textbox NAME 0 0` in the panel's folder, found in
#     $KBOOL_HOME/bin first (run by $BASH), else on PATH; neither (PATH=''):
#     a message box; no status shown, whatever fvdlg ended with; the real
#     `bin/fvdlg` is where the unit looks in this tree;
#   * the key bar (F3 View, F4 Edit): a click on an item does what its key does.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
FMN_OPEN=1   # (F3 / F4 / Shift+F4 are the thing under test here)
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmve_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmve_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
# (a program that goes wrong writes here, never in the source tree)
mkdir -p -- "$TMP/cwd"
cd "$TMP/cwd" || exit 1
BIN=$TMP/bin BIN2=$TMP/bin2 BINSP="$TMP/bin sp" FR=$TMP/fakeroot LOGF=$TMP/prog.log
mkdir -p -- "$BIN" "$BIN2" "$BINSP" "$FR/bin"
S=$TMP/s S3=$TMP/s3 O=$TMP/odd
K_ESC=raw:$'\e[27u' K_SF4=raw:$'\e[1;2S'

# mkfake FILE — a fake program: one record in $FAKE_LOG per run (its name, the
# cwd, the argument count, the arguments, an end mark); an editor (a name that
# is not *pager, less or fvdlg) makes its last argument when FAKE_MAKE is set;
# status FAKE_RC
mkfake() {
    printf '%s\n' '#!/usr/bin/env bash' \
        '{ printf "%s\0" "${0##*/}" "$PWD" "$#" "$@" "@@END@@"; } >> "$FAKE_LOG"' \
        'if [[ ${0##*/} != *pager && ${0##*/} != less && ${0##*/} != fvdlg && $# -gt 0 && -n ${FAKE_MAKE-} ]]; then : >> "${@: -1}"; fi' \
        'exit "${FAKE_RC:-0}"' > "$1"
    chmod +x "$1"
}
for f in fakepager fakeeditor fakevisual less vi; do mkfake "$BIN/$f"; done
mkfake "$BINSP/fakepager"
mkfake "$BIN2/fvdlg"
mkfake "$FR/bin/fvdlg"

# S: 0 .., 1 'sp ace', 2 sub, 3 a.txt, 4 b.txt
fmt_tree "$S" d:sub 'd:sp ace' f:a.txt f:b.txt >/dev/null
fmt_tree "$O" 'f:+10' f:- "f:it's" 'f:$(touch PWNED)' 'f:a;touch PWNED2' f:-x.txt >/dev/null
fmt_oddnames "$O"
DIRS=("$S" "$S")
BASE=(PAGER= VISUAL= EDITOR= "FAKE_LOG=$LOGF" FAKE_RC=0 FAKE_MAKE=1 "PATH=$BIN:$PATH")
RUNENV=("${BASE[@]}")
# every run: KBOOL_HOME is the fake root (a stray fvdlg would be the fake, never the real one)
POST='KBOOL_HOME=$FR'

# the F2 hook: the state at that point (the model's dump, the frames so far)
snap() { SN=$(( ${SN:-0} + 1 )); dump "$TMP/d.$SN"; cp -- "$TMP/fm.out" "$TMP/f.$SN"; }
HK[kbF2]=snap
typ() { local i; for (( i = 0; i < ${#1}; i++ )); do KEYS+=("raw:${1:i:1}"); done; }

# envset VAR=V... — a run's environment: BASE and these
envset() { RUNENV=("${BASE[@]}" "$@"); }
# rl KEY... — a run (F10 added): the fakes' log into LOG
rl() {
    rm -f -- "$LOGF" "$TMP"/d.* "$TMP"/f.* "$TMP"/snap.*
    go "$@"
    LOG=()
    if [[ -f $LOGF ]]; then mapfile -d '' -t LOG < "$LOGF"; fi
}
# wr TOOL DIR ARG... — the record one run of a fake must have left
W=()
wr() { local t=$1 d=$2; shift 2; W+=("$t" "$d" "$#" "$@" '@@END@@'); }
# chklog TITLE — LOG = W (and a clean run), then W emptied
chklog() {
    local a b
    printf -v a '%q ' "${W[@]}"
    printf -v b '%q ' "${LOG[@]}"
    kt_test_start "$1"
    if [[ $a == "$b" && $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "log [$b] want [$a] rc [$FM_RC] err [$FM_ERR]"; fi
    W=()
}
# ok TITLE 'CONDITION' — pass when the condition (eval'd) holds
ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [REPLY=$REPLY]"; fi; }
# at N — the dump N into DUMP (DUMP[0] folder 0, DUMP[8] marked names 0,
# DUMP[18] focused name 0), the frames N into FM_ROW
at() { getd "$TMP/d.$1"; fm_screen "$TMP/f.$1" 80 24; }
st0() { REPLY=${FM_ROW[20]:1:38}; }
# count DIR — REPLY = the entries in DIR
count() { local f; REPLY=0; for f in "$1"/*; do if [[ -e $f || -L $f ]]; then REPLY=$(( REPLY + 1 )); fi; done; }
# fixbad NAME — REPLY = what the panel lists for NAME: Cygwin shows a 0xFF byte in a name as U+F0FF (EF 83 BF)
fixbad() { [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C; REPLY=$1; if [[ $OSTYPE == cygwin* && $1 == *$'\xff'* ]]; then REPLY=${1/$'\xff'/$'\xef\x83\xbf'}; fi; }
# fcp -- SRC DST — cp for the runs with PATH='' (the hooks copy the frames): bash only, text without NULs
fcp() { local x; IFS= read -r -d '' x < "$2"; printf '%s' "$x" > "$3"; }

kt_test_section "018: F3 runs the pager"
envset "PAGER=$BIN/fakepager"
rl down down down f3 f2
wr fakepager "$S" a.txt
chklog "F3 on a.txt: PAGER (an absolute path) once, in the panel's folder, the name one argument"
at 1
mini0
ok "no program status shown after 0 (the mini status shows the focused name)" '[ "$REPLY" = a.txt ]'
envset "PAGER=fakepager -R"
rl down down down f3 f2
wr fakepager "$S" -R a.txt
chklog "PAGER='fakepager -R' (a name on PATH): split into words, the file last"
envset "PAGER=fakepager   -R   --long=1"
rl down down down down f3 f2
wr fakepager "$S" -R --long=1 b.txt
chklog "runs of blanks are one separator; b.txt"
envset "PAGER=$BINSP/fakepager"
rl down down down f3 f2
wr fakepager "$S" a.txt
chklog "a PAGER that is one executable file with a blank in its path: one word"
envset
rl down down down f3 f2
wr less "$S" a.txt
chklog "PAGER empty: the default \`less\` (a fake on PATH)"
envset "PAGER=$BIN/fakepager" FAKE_RC=3
rl down down down f3 f2
at 1
st0
ok "status 3: 'Exit status 3' in the left mini status" '[[ $REPLY == *"Exit status 3"* ]]'
envset "PAGER=$BIN/fakepager"
rl tab down down down f3 f2
wr fakepager "$S" a.txt
chklog "on the right panel (Tab): that panel's folder"
DIRS=("$S" "$S/sub")
fmt_tree "$S/sub" f:in.txt >/dev/null
rl tab down f3 f2
wr fakepager "$S/sub" in.txt
chklog "the right panel on another folder: its own folder and file"
DIRS=("$S" "$S")

kt_test_section "018: F3 on '..', a folder, a dead link"
rl f3 f2
chklog "F3 on '..': nothing run"
at 1
ok "… the panel stays" '[ "${DUMP[0]}" = "$S" ]'
rl down f3 f2
chklog "F3 on a folder ('sp ace'): nothing run"
at 1
ok "… the folder is entered (MC)" '[ "${DUMP[0]}" = "$S/sp ace" ]'
INJ[b.txt]='l 2'
SNAP=$TMP/snap
rl down down down down f3 enter f2
SNAP=''
INJ=()
chklog "F3 on a link to nothing: nothing run"
boxtext 1
ok "… a message box says so" '[[ $REPLY == *Cannotopenb.txt*pointstonothing* ]]'
envset "PAGER=$BIN/fakepager" "VISUAL=$BIN/fakevisual"
INJ[b.txt]='o -'
rl down down down down f3 f4 f2
INJ=()
chklog "F3 and F4 on a device / pipe / socket (kind o): nothing run"
INJ[b.txt]='l 1'
rl down f4 f2   # (a link to a folder sorts among the folders: b.txt is row 1)
INJ=()
chklog "F4 on a link to a folder: nothing run"

kt_test_section "018: the odd names reach the program as one argument"
DIRS=("$O" "$O")
ALL=()
# (the names as the shell lists them: Cygwin shows a 0xFF byte as U+F0FF, and the panel lists what the shell does)
for n in "$O"/*; do ALL+=("${n##*/}"); done
printf '%s\0' "${ALL[@]}" > "$TMP/names.z"
fmt__sortz "$TMP/names.z" "$TMP/names.s"
SORTED=()
mapfile -d '' -t SORTED < "$TMP/names.s"
ok "the folder holds the six fixed names and the odd ones this file system keeps (${#SORTED[@]})" '[ "${#SORTED[@]}" -ge 9 ]'
KEYS=() KEYS4=()
for n in "${SORTED[@]}"; do KEYS+=(down f3); KEYS4+=(down f4); done
envset "PAGER=$BIN/fakepager"
rl "${KEYS[@]}"
for n in "${SORTED[@]}"; do fixbad "$n"; a=$REPLY; if [[ $a == [-+]* ]]; then a=./$a; fi; wr fakepager "$O" "$a"; done
chklog "F3 down the folder (${#SORTED[@]} names): each one argument, ./NAME for - and +"
ok "no file made by a name that looks like a command" '[[ ! -e $O/PWNED && ! -e $O/PWNED2 && ! -e PWNED && ! -e PWNED2 ]]'
envset "VISUAL=$BIN/fakevisual"
rl "${KEYS4[@]}"
for n in "${SORTED[@]}"; do fixbad "$n"; a=$REPLY; if [[ $a == [-+]* ]]; then a=./$a; fi; wr fakevisual "$O" "$a"; done
chklog "F4 the same: each one argument"
count "$O"
ok "… the editor made nothing new (its argument was the file)" '[ "$REPLY" = "${#SORTED[@]}" ]'
# the fvdlg fallback: the leading '-' name after --textbox
for i in "${!SORTED[@]}"; do if [[ ${SORTED[i]} == -x.txt ]]; then X=$(( i + 1 )); fi; done
KEYS=(); for (( i = 0; i < X; i++ )); do KEYS+=(down); done
envset PAGER=nosuchpager9
rl "${KEYS[@]}" f3 f2
wr fvdlg "$O" --textbox ./-x.txt 0 0
chklog "no pager: fvdlg --textbox ./-x.txt 0 0 (a leading '-' is not an option)"
DIRS=("$S" "$S")

kt_test_section "018: F4 runs the editor"
envset "VISUAL=$BIN/fakevisual" "EDITOR=$BIN/fakeeditor"
rl down down down f4 f2
wr fakevisual "$S" a.txt
chklog "VISUAL before EDITOR"
envset "EDITOR=$BIN/fakeeditor"
rl down down down f4 f2
wr fakeeditor "$S" a.txt
chklog "VISUAL empty: EDITOR"
envset "EDITOR=fakeeditor -w"
rl down down down f4 f2
wr fakeeditor "$S" -w a.txt
chklog "EDITOR with an option: split"
envset
rl down down down f4 f2
wr vi "$S" a.txt
chklog "neither set: the default \`vi\`"
envset "VISUAL=$BIN/fakevisual"
rl f4 down f4 f2
chklog "F4 on '..' and on a folder: nothing run"
at 1
ok "… the folder was not entered" '[ "${DUMP[0]}" = "$S" ]'
envset "VISUAL=$BIN/fakevisual" FAKE_RC=2
rl down down down f4 f2
at 1
st0
ok "status 2: 'Exit status 2'" '[[ $REPLY == *"Exit status 2"* ]]'
envset "VISUAL=nosuchedit9"
SNAP=$TMP/snap
rl down down down f4 enter f2
SNAP=''
boxtext 1
chklog "F4 with a VISUAL that is not found: nothing run"
ok "… a message box names it" '[[ $REPLY == *Cannotedit*nosuchedit9*wasnotfound* ]]'
envset PATH=
POST='KBOOL_HOME=$FR; cp() { fcp "$@"; }'
SNAP=$TMP/snap
rl down down down f4 enter f2
SNAP='' POST='KBOOL_HOME=$FR'
boxtext 1
chklog "PATH='', no editor set (vi not found): nothing run"
ok "… a message box names vi" '[[ $REPLY == *Cannotedit*vi*wasnotfound* ]]'

kt_test_section "018: Shift+F4, both panels read again, the focus and the marks kept"
fmt_tree "$S3" f:old.txt f:z.txt >/dev/null
DIRS=("$S3" "$S3")
envset "VISUAL=$BIN/fakevisual"
KEYS=(down ins "$K_SF4"); typ 'made.txt'; KEYS+=(enter f2)
rl "${KEYS[@]}"
wr fakevisual "$S3" made.txt
chklog "Shift+F4, 'made.txt', Enter: the editor on that name in the panel's folder"
at 1
lnames; l=$REPLY; rnames; r=$REPLY
ok "the file it made shows in both panels" '[[ $l == *"|made.txt|"* && $r == *"|made.txt|"* ]]'
ok "old.txt stays marked, the focus stays on z.txt" '[ "${DUMP[8]}" = old.txt ] && [ "${DUMP[18]}" = z.txt ]'
rm -f -- "$S3/made.txt"
KEYS=("$K_SF4"); typ 'new file.txt'; KEYS+=(enter f2)
rl "${KEYS[@]}"
wr fakevisual "$S3" 'new file.txt'
chklog "a name with a space: one argument"
at 1
lnames
ok "… made, shown" '[[ $REPLY == *"|new file.txt|"* ]]'
rm -f -- "$S3/new file.txt"
KEYS=("$K_SF4"); typ '-n.txt'; KEYS+=(enter f2)
rl "${KEYS[@]}"
wr fakevisual "$S3" ./-n.txt
chklog "a leading '-': ./-n.txt"
rm -f -- "$S3/-n.txt"
U=$'\xc3\xbcn\xc3\xaf.txt'
KEYS=("$K_SF4"); typ "$U"; KEYS+=(enter f2)
rl "${KEYS[@]}"
wr fakevisual "$S3" "$U"
chklog "a UTF-8 name"
rm -f -- "$S3/$U"
rl "$K_SF4" enter f2
chklog "an empty name: nothing run"
KEYS=("$K_SF4"); typ 'x.txt'; KEYS+=("$K_ESC" f2)
rl "${KEYS[@]}"
chklog "Esc: nothing run"
for n in . .. dir/ a/..; do
    KEYS=("$K_SF4"); typ "$n"; KEYS+=(enter f2)
    rl "${KEYS[@]}"
    chklog "the name [$n]: nothing run"
done
count "$S3"
ok "nothing was made (old.txt, z.txt)" '[ "$REPLY" = 2 ]'
envset "VISUAL=nosuchedit9"
SNAP=$TMP/snap
rl "$K_SF4" enter f2
SNAP=''
boxtext 1
chklog "no editor: nothing run"
ok "… a message box names it" '[[ $REPLY == *Cannotedit*nosuchedit9*wasnotfound* ]]'
nsnap
ok "… and the name was not asked first (one box only)" '[ "$REPLY" = 1 ]'
DIRS=("$S" "$S")

kt_test_section "018: no pager: fvdlg --textbox"
envset PAGER=nosuchpager9
rl down down down f3 f2
wr fvdlg "$S" --textbox a.txt 0 0
chklog "PAGER not found: \$KBOOL_HOME/bin/fvdlg --textbox a.txt 0 0 in the panel's folder"
at 1
mini0
ok "no status shown for it" '[ "$REPLY" = a.txt ]'
envset "PAGER=$TMP/no/such/pager -R"
rl down down down f3 f2
wr fvdlg "$S" --textbox a.txt 0 0
chklog "PAGER a path that is not a file: not run, fvdlg instead"
envset PAGER=nosuchpager9 FAKE_RC=255
rl down down down f3 f2
wr fvdlg "$S" --textbox a.txt 0 0
chklog "… status 255 (Esc): no status shown either"
at 1
mini0
ok "… the mini status shows the focused name" '[ "$REPLY" = a.txt ]'
envset PAGER=nosuchpager9 "PATH=$BIN2:$PATH"
POST='unset KBOOL_HOME'
rl down down down f3 f2
wr fvdlg "$S" --textbox a.txt 0 0
chklog "no KBOOL_HOME: fvdlg found on PATH"
envset PAGER=nosuchpager9
HK[kbF3]='PATH='   # (the listing needs its tools: PATH goes at the key)
POST='unset KBOOL_HOME; cp() { fcp "$@"; }'
SNAP=$TMP/snap
rl down down down f3 enter f2
SNAP=''
boxtext 1
chklog "no pager, no fvdlg (PATH=''): nothing run"
HK[kbF3]=''
ok "… a message box says so" '[[ $REPLY == *Cannotview*nopager*nofvdlg* ]]'
POST='KBOOL_HOME=$FR'
ok "the real bin/fvdlg is where \$KBOOL_HOME/bin points in this tree" '[ -f "$FM_TESTS_DIR/../../../bin/fvdlg" ]'

kt_test_section "018: the key bar"
envset "PAGER=$BIN/fakepager" "VISUAL=$BIN/fakevisual"
rl down down down f2
at 1
ok "the key bar shows 3View and 4Edit" '[[ ${FM_ROW[23]} == *3View* && ${FM_ROW[23]} == *4Edit* ]]'
v=${FM_ROW[23]%%3View*} e=${FM_ROW[23]%%4Edit*}
rl down down down "click:$(( ${#v} + 2 )):24" f2
wr fakepager "$S" a.txt
chklog "a click on '3View': the pager, as F3"
rl down down down "click:$(( ${#e} + 2 )):24" f2
wr fakevisual "$S" a.txt
chklog "a click on '4Edit': the editor, as F4"
