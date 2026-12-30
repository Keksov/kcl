#!/usr/bin/env bash
# 030_Settings.sh - the settings kept for the user (stage 21), with every file
# under this test's own folder: HOME is a fixture, XDG_CONFIG_HOME unset, and
# KFM_SETTINGS names a file or is empty, so the user's own file is never read
# or written:
#   * a change by the menu, by Alt+. and by the swap is written at once and
#     survives a restart;
#   * what names the file (KFM_SETTINGS, XDG_CONFIG_HOME, HOME), when it is off
#     (KFM_SETTINGS empty, headless) and when it is read only (root);
#   * a file of any content: only known keys with known values count;
#   * the write: in place (a symlink stays), the folder made, a failure told
#     once;
#   * the folders and the active side (card 4a): kept at the session's end,
#     opened again without a DIR; a DIR wins; a folder that is gone; names with
#     `%`, LF and bytes outside ASCII.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
export HOME=$TMP/home
unset -v XDG_CONFIG_HOME
mkdir -p -- "$HOME"
FIX=$TMP/fix OTHER=$TMP/other
fm_mk "$FIX" sub/ a.txt .hid
fm_mk "$OTHER" o1 os/
DIRS=("$FIX" "$OTHER")
# (the file as it is at the f12, before the session's end: AT)
AT=$TMP/at
HK[kbF12]='dump "$TMP/d.1"; rm -f -- "$AT"; if [[ -f $KFM_SETTINGS ]]; then cp -- "$KFM_SETTINGS" "$AT" 2>/dev/null || :; fi'
# run FILE KEY...: a session with KFM_SETTINGS=FILE (HOME the fixture)
run() {
    local f=$1
    shift
    fm_keys "$TMP/k.keys" "$@" f12 f10
    rm -f -- "$TMP"/snap.* "$TMP/d.1"
    fm_run HOME="$HOME" KFM_SETTINGS="$f" -- --fv-keys "$TMP/k.keys" "${DIRS[@]}"
    getd "$TMP/d.1"
}
# sets: the two panels' list/sort/reverse/dirs first/dot names (from DUMP)
sets() { REPLY="${DUMP[16]}/${DUMP[10]}/${DUMP[12]}/${DUMP[20]}/${DUMP[14]} ${DUMP[17]}/${DUMP[11]}/${DUMP[13]}/${DUMP[21]}/${DUMP[15]}"; }
# body FILE: its setting lines (no comment, folder, list's letter, side or program), joined
body() {
    local -a a=() b=()
    local l
    mapfile -t a < "$1" 2>/dev/null || :
    for l in ${a[@]+"${a[@]}"}; do
        case $l in '#'*|*.folder=*|*.places=*|active=*|programs.*) ;; *) b+=("$l") ;; esac
    done
    REPLY=${b[*]-}
}
ALTDOT=altdot

kt_test_section "030: a change survives a restart"
S=$TMP/cfg/sub/settings
run "$S" tab f9 raw:rb f9 raw:rs f9 raw:rr f9 raw:ri "$ALTDOT"
sets; a=$REPLY
body "$AT"; b=$REPLY
c=$(< "$AT")
kt_test_start "the right panel by the menu and Alt+.: written at once (the folder made), the left panel's lines unchanged"
if [[ $FM_RC == 0 && -z $FM_ERR && $a == 'full/name/0/1/1 brief/size/1/0/0' && $b == 'left.list=full left.sort=name left.reverse=0 left.foldersfirst=1 left.dotfiles=1 right.list=brief right.sort=size right.reverse=1 right.foldersfirst=0 right.dotfiles=0' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$FM_ERR] [$a] [$b]"; fi
kt_test_start "... the folders and the active side go with that write"
if [[ $c == *$'\n'"left.folder=$FIX"$'\n'*$'\n'"right.folder=$OTHER"$'\n'"right.places=b"$'\n'"active=right" ]]; then kt_test_pass ok; else kt_test_fail "[$c]"; fi
run "$S"
sets; a=$REPLY
kt_test_start "the next session starts with them"
if [[ $FM_RC == 0 && $a == 'full/name/0/1/1 brief/size/1/0/0' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
run "$S" ctrlu
body "$AT"; b=$REPLY
run "$S"
sets; a=$REPLY
kt_test_start "Ctrl+U swaps the settings and the file follows"
if [[ $b == 'left.list=brief left.sort=size left.reverse=1 left.foldersfirst=0 left.dotfiles=0 right.list=full '* && $a == 'brief/size/1/0/0 full/name/0/1/1' ]]; then kt_test_pass ok; else kt_test_fail "[$b] [$a]"; fi
kt_test_section "030: off, and what names the file"
run '' f9 raw:lb
sets; a=$REPLY
kt_test_start "KFM_SETTINGS= : defaults work, nothing read or written below HOME"
if [[ $a == 'brief/name/0/1/1 '* && ! -e $HOME/.config ]]; then kt_test_pass ok; else kt_test_fail "[$a] $(ls -A "$HOME")"; fi
mkdir -p -- "$HOME/.config/kfm"
printf 'left.list=brief\n' > "$HOME/.config/kfm/settings"
fm_keys "$TMP/k.keys" f12 f9 raw:ln f9 raw:ls f10
( unset -v KFM_SETTINGS; fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" "${DIRS[@]}" ) 2>"$TMP/h.err"; r=$?
getd "$TMP/d.1"
a=${DUMP[16]}
b=$(< "$HOME/.config/kfm/settings")
fm_keys "$TMP/k.keys" f9 raw:ls f10
( unset -v KFM_SETTINGS; export FV_APP_HEADLESS=1; exec 7<"$TMP/k.keys" 8>/dev/null; FV_KEY_FD=7 FV_VIDEO_OUT_FD=8 fv.fm.main "${DIRS[@]}" ) 2>>"$TMP/h.err"; r+=$?
kt_test_start "headless (--fv-headless, FV_APP_HEADLESS=1) without KFM_SETTINGS: the user's file neither read nor written"
if [[ $r == 00 && $a == full && $b == 'left.list=brief' && $(< "$HOME/.config/kfm/settings") == 'left.list=brief' && ! -s $TMP/h.err ]]; then kt_test_pass ok
else kt_test_fail "rc $r [$a] [$b] [$(< "$TMP/h.err")]"; fi
# cfg WANT HEADLESS: fv.fm._cfgPath under the caller's variables
cfg() { fv.fm._cfgPath "$1"; REPLY=$__FV_FM_CFG; }
r=$(
    unset -v KFM_SETTINGS
    __FV_FM_UID=1000
    cfg 0; printf '%s|' "$REPLY"
    XDG_CONFIG_HOME=$TMP/xdg; cfg 0; printf '%s|' "$REPLY"
    XDG_CONFIG_HOME=rel/x; cfg 0; printf '%s|' "$REPLY"
    HOME=rel; cfg 0; printf '%s|' "$REPLY"
    unset -v HOME; cfg 0; printf '%s|' "$REPLY"
    KFM_SETTINGS=$TMP/k; cfg 1; printf '%s|' "$REPLY"
    KFM_SETTINGS=named; cd "$TMP"; cfg 1; printf '%s|' "$REPLY"
    KFM_SETTINGS=; cfg 0; printf '%s|' "$REPLY"
)
w="$HOME/.config/kfm/settings|$TMP/xdg/kfm/settings|$HOME/.config/kfm/settings|||$TMP/k|$TMP/named||"
kt_test_start "XDG_CONFIG_HOME when absolute, else HOME/.config; no usable HOME: off; KFM_SETTINGS names a file (headless too) or, empty, turns it off"
if [[ $r == "$w" ]]; then kt_test_pass ok; else kt_test_fail "[$r] want [$w]"; fi
r=$(
    unset -v KFM_SETTINGS
    __FV_FM_UID=0
    cfg 0; fv.fm._cfgRead; printf '%s %s|' "$__FV_FM_CFGRO" "${__FV_FM_MODE[0]}"
    __FV_FM_MODE=(full full); fv.fm._cfgSave; printf '%s|' "$(< "$HOME/.config/kfm/settings")"
    KFM_SETTINGS=$TMP/root.s; cfg 0; fv.fm._cfgSave; [[ -s $TMP/root.s ]] && printf written
)
kt_test_start "root with another user's HOME (sudo): the default file is read, never written; a file KFM_SETTINGS names is written"
if [[ $r == '1 brief|left.list=brief|written' ]]; then kt_test_pass ok; else kt_test_fail "[$r]"; fi
rm -rf -- "$HOME/.config"

kt_test_section "030: any file"
# rd FILE: the settings after fv.fm._cfgRead from the defaults
rd() {
    __FV_FM_SORT=(name name) __FV_FM_REV=(0 0) __FV_FM_DF=(1 1) __FV_FM_HID=(1 1) __FV_FM_MODE=(full full)
    __FV_FM_CFG=$1
    fv.fm._cfgRead
    REPLY="${__FV_FM_MODE[*]}/${__FV_FM_SORT[*]}/${__FV_FM_REV[*]}/${__FV_FM_DF[*]}/${__FV_FM_HID[*]}"
    __FV_FM_CFG=''
}
DEF='full full/name name/0 0/1 1/1 1'
printf 'left.list=brief\r\n# c\r\nright.sort=mtime\r\nleft.reverse=1' > "$TMP/crlf"
rd "$TMP/crlf"
kt_test_start "CR LF line ends, a comment, a last line without its end: read"
if [[ $REPLY == 'brief full/name mtime/1 0/1 1/1 1' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
long=left.sort=size
for (( i = 0; i < 14; i++ )); do long+=$long; done
{
    printf '%s\n' 'left.sort=Size' 'LEFT.sort=size' 'left.sort=' 'left.sort=size ' ' left.sort=size' 'middle.sort=size' 'left.colour=red' \
        'left.reverse=2' 'left.dotfiles=yes' 'left.sort=$(: > evil)' 'left.sort=`: > evil`' '=' '.=' 'left.' 'left.sort' "$long" '*' 'left.list=*'
    printf 'left.\xff\xfe=1\nleft.sort=\xc3\n\xc3\nright.\0list=nothing\nright.dotfiles=0\n'
} > "$TMP/junk"
cd "$TMP" || exit 1
rd "$TMP/junk"
kt_test_start "unknown keys and values, shell text, a very long line, bytes that are not UTF-8, NUL: skipped, the good line read, nothing run"
if [[ $REPLY == 'full full/name name/0 0/1 1/1 0' && ! -e $TMP/evil ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
{ for (( i = 0; i < 255; i++ )); do echo x; done; echo left.sort=size; echo right.sort=size; } > "$TMP/many"
rd "$TMP/many"
kt_test_start "the first 256 lines only"
if [[ $REPLY == 'full full/size name/0 0/1 1/1 1' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
mkdir -p -- "$TMP/adir"
p=''
if mkfifo -- "$TMP/fifo" 2>/dev/null && [[ -p $TMP/fifo ]]; then p=$TMP/fifo; fi
r=''
for f in "$TMP/adir" $p "$TMP/nosuch"; do rd "$f"; r+=$REPLY'|'; done
w="$DEF|$DEF|"
[[ -z $p ]] || w+="$DEF|"
run "${p:-$TMP/adir}" tab
kt_test_start "a folder, a FIFO, no file: the defaults, no message, no hang"
if [[ $r == "$w" && $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "[$r] rc $FM_RC [$FM_ERR]"; fi

kt_test_section "030: the write"
: > "$TMP/plain"
SNAP=$TMP/snap
run "$TMP/adir" f9 raw:lb enter f9 raw:ls enter
sets; a=$REPLY
nsnap; n=$REPLY
b=''
if (( n )); then fm_screen "$TMP/snap.1" 80 24; for y in {6..15}; do b+=${FM_ROW[y]}; done; fi
kt_test_start "a write that fails (a folder in the file's place): one message box a session, naming the file and why; the settings still hold"
if [[ $FM_RC == 0 && $n == 1 && $b == *'not saved'*'not a regular file'*adir* && $a == 'brief/size/0/1/1 '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC boxes $n [$a] [$b]"; fi
run "$TMP/plain/x/settings" f9 raw:lb enter
nsnap; n=$REPLY
b=''
if (( n )); then fm_screen "$TMP/snap.1" 80 24; for y in {6..15}; do b+=${FM_ROW[y]}; done; fi
SNAP=''
kt_test_start "... a folder that cannot be made: the box says so"
if [[ $FM_RC == 0 && $n == 1 && $b == *'folder cannot be made'* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC boxes $n [$b]"; fi
__FV_FM_CFG=$TMP/made/a/settings
fv.fm._cfgSave
__FV_FM_CFG=''
m=$(ls -ld "$TMP/made/a" 2>/dev/null)
kt_test_start "a missing folder is made, for the user only (the mode where the runtime keeps modes)"
if [[ -s $TMP/made/a/settings ]] && { [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || [[ $m == drwx------* ]]; }; then kt_test_pass ok; else kt_test_fail "[$m]"; fi
printf 'right.list=brief\n' > "$TMP/dotfiles"
# (a plain ln -s, not fmt_tree: Cygwin makes its own links without the
# native ones' privilege; Git-bash makes a copy, which -L refuses)
mkdir -p -- "$TMP/ln"
if ln -s -- "$TMP/dotfiles" "$TMP/ln/settings" 2>/dev/null && [[ -L $TMP/ln/settings ]]; then
    run "$TMP/ln/settings" f9 raw:lb
    body "$TMP/dotfiles"; b=$REPLY
    kt_test_start "a symlink of the user's stays one: its target is read and written"
    if [[ -L $TMP/ln/settings && $b == 'left.list=brief '*'right.list=brief '* ]]; then kt_test_pass ok; else kt_test_fail "[$b]"; fi
else
    kt_test_start "SKIP: ENV (no symlinks here): a symlink stays one"
    kt_test_pass skip
fi

kt_test_section "030: the folders and the active side"
K=$TMP/kept
# again CWD FILE KEY...: a session started in CWD without a DIR, its start folder
# in $TMP/cwd (the --cwd-file)
again() {
    local d=$PWD
    cd "$1" || return
    shift
    DIRS=(--cwd-file "$TMP/cwd")
    rm -f -- "$TMP/cwd"
    run "$@"
    cd "$d" || return
    DIRS=("$FIX" "$OTHER")
}
# at: the two panels' folders and the start folder of the last session
at() { local c=''; { IFS= read -r -d '' c < "$TMP/cwd"; } 2>/dev/null || :; REPLY="${DUMP[0]}|${DUMP[1]}|$c"; }
run "$K" down enter tab
a=$(< "$K")
kt_test_start "the session's end writes the folders and the active side (no setting changed)"
if [[ $FM_RC == 0 && $a == *"left.folder=$FIX/sub"$'\n'* && $a == *"right.folder=$OTHER"$'\n'"right.places=b"$'\n'"active=right" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$a]"; fi
again "$TMP" "$K"
at
kt_test_start "without a DIR: both panels in them, the right side active (its prompt, the --cwd-file)"
if [[ $FM_RC == 0 && -z $FM_ERR && $REPLY == "$FIX/sub|$OTHER|$OTHER" && ${FM_ROW[22]} == *'other$'* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$REPLY] [${FM_ROW[22]}]"; fi
printf 'left.list=brief\nleft.folder=%s\nright.folder=%s\nactive=right\n' "$FIX" "$FIX" > "$K"
DIRS=("$OTHER")
run "$K"
DIRS=("$FIX" "$OTHER")
kt_test_start "with a DIR: the folders as given, the left side active; the kept settings apply"
if [[ $FM_RC == 0 && ${DUMP[0]} == "$OTHER" && ${DUMP[1]} == "$OTHER" && ${DUMP[16]} == brief && $(< "$AT") == *'active=right'* && $(< "$K") == *'active=left' ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[0]}] [${DUMP[1]}] [${DUMP[16]}] [$(< "$K")]"; fi
printf 'left.folder=%s\nright.folder=%s\n' "$FIX/gone/deeper" "$OTHER/o1" > "$K"
again "$TMP" "$K"
at
kt_test_start "a kept folder that is gone, or a file now: the nearest parent"
if [[ $FM_RC == 0 && -z $FM_ERR && $REPLY == "$FIX|$OTHER|$FIX" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] [$REPLY]"; fi
printf 'left.folder=/kfm-no-such-folder/x\nright.folder=fix\nactive=up\n' > "$K"
again "$TMP" "$K"
at
kt_test_start "only the root left, or a relative path: the current folder"
if [[ $FM_RC == 0 && -z $FM_ERR && $REPLY == "$TMP|$TMP|$TMP" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] [$REPLY]"; fi
again "$TMP" ''
at
a=$REPLY
mkdir -p -- "$HOME/.config/kfm"
printf 'left.folder=%s\n' "$FIX" > "$HOME/.config/kfm/settings"
fm_keys "$TMP/k.keys" f12 f10
rm -f -- "$TMP/d.1"
( unset -v KFM_SETTINGS; cd "$TMP" && fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" ) 2>"$TMP/h.err"; r=$?
getd "$TMP/d.1"
kt_test_start "KFM_SETTINGS= , and headless without it: the current folder, the user's file not looked at"
if [[ $a == "$TMP|$TMP|$TMP" && $r == 0 && ${DUMP[0]} == "$TMP" && $(< "$HOME/.config/kfm/settings") == "left.folder=$FIX" ]]; then kt_test_pass ok; else kt_test_fail "rc $r [$a] [${DUMP[0]}]"; fi
rm -rf -- "$HOME/.config"
# rt D0 D1: a session that ends with the panels on them (set by the hook), then
# one without a DIR; rc 0 when
# it opens on both
rt() {
    local f=$TMP/names o=${HK[kbF12]}
    rm -f -- "$f"
    W0=$1 W1=$2
    HK[kbF12]+='; __FV_FM_D[0]=$W0; __FV_FM_D[1]=$W1'
    run "$f"
    HK[kbF12]=$o
    again "$TMP" "$f"
    [[ $FM_RC == 0 && -z $FM_ERR && ${DUMP[0]} == "$1" && ${DUMP[1]} == "$2" ]]
}
N=$TMP/n
fm_mk "$N" 'a%0Ab/' 'né %25 x/'
kt_test_start "names holding %0A and %25 literally, blanks, bytes outside ASCII: the same folders again"
if rt "$N/a%0Ab" "$N/né %25 x"; then kt_test_pass ok; else kt_test_fail "[${DUMP[0]}] [${DUMP[1]}]"; fi
p=$N/$'l\nf' q=$N/$'c\rr' w='/c%0Dr'
if mkdir -- "$p" "$q" 2>/dev/null; then
    kt_test_start "a name with a line feed, one with a carriage return: one line each in the file, the same folders again"
    if rt "$p" "$q" && a=$(< "$TMP/names") && [[ $a == *'/l%0Af'$'\n'* && $a == *"$w"$'\n'* ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[0]}] [${DUMP[1]}]"; fi
else
    kt_test_start "SKIP: ENV (no line feed in names here)"
    kt_test_pass skip
fi
u=$N/$'u\xff\xc3'
if [[ $OSTYPE == linux* ]] && mkdir -- "$u" 2>/dev/null; then
    kt_test_start "a name that is not UTF-8: the same folder again"
    if rt "$u" "$u"; then kt_test_pass ok; else kt_test_fail "[${DUMP[0]}]"; fi
fi
printf '# mine\nleft.folder=%s\nright.folder=%s\nactive=left\n' "$FIX" "$OTHER" > "$K"
a=$(< "$K")
run "$K" tab tab
kt_test_start "a file that says these folders and this side already: not rewritten at the end"
if [[ $FM_RC == 0 && $(< "$K") == "$a" ]]; then kt_test_pass ok; else kt_test_fail "[$(< "$K")]"; fi
# (another kfm's write meanwhile, seen at the end only)
o=${HK[kbF12]}
HK[kbF12]+='; printf "right.sort=mtime\n" > "$KFM_SETTINGS"'
run "$K"
HK[kbF12]=$o
body "$K"
kt_test_start "the end's write keeps what another kfm wrote meanwhile"
if [[ $REPLY == *'right.sort=mtime'* && $(< "$K") == *"left.folder=$FIX"* ]]; then kt_test_pass ok; else kt_test_fail "[$(< "$K")]"; fi
SNAP=$TMP/snap
run "$TMP/adir" tab
nsnap; n=$REPLY
SNAP=''
kt_test_start "a write that fails at the end: no box, nothing on stderr, status 0"
if [[ $FM_RC == 0 && -z $FM_ERR && $n == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC boxes $n [$FM_ERR]"; fi

kt_test_log "030_Settings.sh completed"
