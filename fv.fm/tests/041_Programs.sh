#!/usr/bin/env bash
# 041_Programs.sh - the programs of F3 / F4 set in kfm (stage 25a; PLAN §8.7):
# `programs.viewer` / `programs.editor` of the settings file, and the file's
# rules. Every file is under this test's own folder, the programs are fake
# scripts that record their name, cwd, argument count and arguments:
#   * a program's text: blanks, `"`, an executable file as one word, a command
#     on PATH or an absolute path, a relative one not found; `$(…)` and `*`
#     are text;
#   * F3, F4, Shift+F4: a set one goes before $PAGER / $VISUAL / $EDITOR, an
#     empty one leaves them; one that cannot run: a box, never another program,
#     and no copy of a long name;
#   * two sessions, a failed write, a file cut, emptied or removed meanwhile;
#     unknown lines, their order, 256 lines; the setter and what the write tells;
#   * root and a file that is not root's: its programs are neither taken nor
#     changed.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd"
cd "$TMP/cwd" || exit 1
BIN=$TMP/bin BINSP="$TMP/bin sp" FR=$TMP/fakeroot LOGF=$TMP/prog.log D=$TMP/d S=$TMP/settings
mkdir -p -- "$BIN" "$BINSP" "$FR/bin" rel 'my dir'
# mkfake FILE — one record in $FAKE_LOG per run: its name, the cwd, the
# argument count, the arguments, an end mark
mkfake() {
    printf '%s\n' '#!/usr/bin/env bash' \
        '{ printf "%s\0" "${0##*/}" "$PWD" "$#" "$@" "@@END@@"; } >> "$FAKE_LOG"' > "$1"
    chmod +x "$1"
}
for f in fakepager fakeeditor fakevisual setviewer seteditor bedit my; do mkfake "$BIN/$f"; done
mkfake "$BINSP/fakepager"
mkfake "$FR/bin/fvdlg"
mkfake rel/prog
mkfake 'my dir/prog'
fmt_tree "$D" d:sub f:a.txt f:b.txt >/dev/null
DIRS=("$D" "$D")
RUNENV=(PAGER=fakepager VISUAL=fakevisual EDITOR=fakeeditor "FAKE_LOG=$LOGF" "PATH=$BIN:$PATH" "KFM_SETTINGS=$S")
POST_A='KBOOL_HOME=$FR'
POST=$POST_A
K_SF4=raw:$'\e[1;2S'
ORIG_OWN=$(declare -f fv.fm._cfgOwn)

# cfg LINE... — the settings file, as kfm would leave it (with its end mark)
cfg() { printf '%s\n' "$@" active=left > "$S"; }
# rl KEY... — a run (F10 added): the fakes' log into LOG
rl() {
    rm -f -- "$LOGF" "$TMP"/snap.*
    go "$@"
    LOG=()
    if [[ -f $LOGF ]]; then mapfile -d '' -t LOG < "$LOGF"; fi
}
# wr TOOL ARG... — the record one run of a fake in $D must have left
W=()
wr() { local t=$1; shift; W+=("$t" "$D" "$#" "$@" '@@END@@'); }
# chklog TITLE — LOG = W (and a clean run), then W emptied
chklog() {
    local a='' b=''
    if (( ${#W[@]} )); then printf -v a '%q ' "${W[@]}"; fi
    if (( ${#LOG[@]} )); then printf -v b '%q ' "${LOG[@]}"; fi
    kt_test_start "$1"
    if [[ $a == "$b" && $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "log [$b] want [$a] rc [$FM_RC] err [$FM_ERR]"; fi
    W=()
}
# ok TITLE 'CONDITION' — pass when the condition (eval'd) holds
ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [REPLY=$REPLY]"; fi; }
# box N — REPLY = the text inside snapshot N's screen, blanks and frames removed
box() {
    local y t=''
    REPLY=''
    [[ -f $TMP/snap.$1 ]] || return 0
    fm_screen "$TMP/snap.$1" 80 24
    for (( y = 1; y < 22; y++ )); do t+=${FM_ROW[y]:9:62}; done
    REPLY=${t//[ ║]/}
}
# has LINE — the settings file holds exactly that line
has() {
    local -a a=()
    local l
    mapfile -t a < "$S" 2>/dev/null || :
    for l in ${a[@]+"${a[@]}"}; do if [[ $l == "$1" ]]; then return 0; fi; done
    return 1
}
# slurp — REPLY = the settings file's text
slurp() { REPLY=''; { IFS= read -r -d '' REPLY < "$S" || :; } 2>/dev/null; }

kt_test_section "041: a program's text"
# pg TEXT — REPLY = fv.fm._pgm's status, and the words when it is 0
pg() {
    local -a __fvm_tw=()
    local r=0 w=''
    PATH=$BIN:$PATH fv.fm._pgm "$1" || r=$?
    if (( ! r )); then printf -v w '[%s]' "${__fvm_tw[@]}"; fi
    REPLY=$r$w
}
pg 'fakepager  "a b"  c"d e"f "" '\''$(touch PWNED)'\'' $HOME * ~ \x "  "'
w='0[fakepager][a b][cd ef][]['\''$(touch][PWNED)'\''][$HOME][*][~][\x][  ]'
ok 'split at blanks, `"` anywhere in a word, `""` an empty word; quotes, $, ~, *, \ are text' '[[ $REPLY == "$w" && ! -e PWNED ]]'
pg 'fakepager "a'; a=$REPLY
pg '""'; a+=" $REPLY"
pg 'nosuchprog9 -x'; a+=" $REPLY"
ok 'an open quote: 2; an empty first word, a name not on PATH: 1' '[[ $a == "2 1 1" ]]'
pg "$BINSP/fakepager"; a=$REPLY
pg "\"$BINSP/fakepager\" -x"; b=$REPLY
ok 'an executable file with a blank in its path: one word; quoted it takes arguments' '[[ $a == "0[$BINSP/fakepager]" && $b == "0[$BINSP/fakepager][-x]" ]]'
a=''
for t in rel/prog ./rel/prog 'my dir/prog' 'rel\prog'; do pg "$t"; a+="$REPLY "; done
ok 'a relative path is not found, as a whole executable file too (never `my` for `my dir/prog`)' '[[ $a == "1 1 1 1 " ]]'

kt_test_section "041: F3, F4, Shift+F4"
cfg 'programs.viewer=setviewer -R' 'programs.editor=seteditor "a b" $(touch PWNED3) * ""'
rl down down f3 f4 "$K_SF4" raw:new.txt enter
wr setviewer -R a.txt
wr seteditor 'a b' '$(touch' 'PWNED3)' '*' '' a.txt
wr seteditor 'a b' '$(touch' 'PWNED3)' '*' '' new.txt
chklog 'set programs win over $PAGER / $VISUAL, Shift+F4 too; their words reach them as text'
ok '... nothing was expanded or run' '[[ ! -e $D/PWNED3 ]]'
cfg 'programs.viewer=   ' 'programs.editor='
rl down down f3 f4
wr fakepager a.txt
wr fakevisual a.txt
chklog 'blanks only, or empty: $PAGER and $VISUAL as before'

cfg 'programs.viewer=nosuchviewer9 -R' 'programs.editor=seteditor "x'
SNAP=$TMP/snap
rl down f3 f11 enter down f3 enter f4 enter "$K_SF4" enter
SNAP=''
chklog 'one not found, one with an open quote: nothing run, no other program, no fvdlg'
box 1
ok 'F3: a box names the text and the menu item' '[[ $REPLY == *Cannotview:nosuchviewer9-Rwasnotfound\(F9,Options,Viewerandeditor\)* && $REPLY != *programs.* ]]'
box 2; a=$REPLY
box 3; b=$REPLY
ok 'F4, Shift+F4: the open quote, told before a name is asked' \
    '[[ $a == *Cannotedit:a\"isnotclosedinseteditor\"x\(F9,Options,Viewerandeditor\)* && $b == *Cannotedit:a\"isnotclosed* && $b != *Newfile* ]]'
HK[kbF11]='printf "%s" "${__FV_FM_D[0]}" > "$TMP/in"'
rl down f3 f11
HK[kbF11]=''
ok 'F3 on a folder goes in all the same' '[[ $(< "$TMP/in") == "$D/sub" ]]'
cfg 'programs.viewer=rel/prog' 'programs.editor=nosuchedit9'
SNAP=$TMP/snap
rl down down f3 enter f4 enter
SNAP=''
box 1; a=$REPLY
box 2; b=$REPLY
ok 'a relative path at F3, an unknown name at F4: the boxes, nothing run' \
    '[[ ${#LOG[@]} == 0 && $a == *rel/progwasnotfound* && $b == *Cannotedit:nosuchedit9wasnotfound* ]]'
# (a name too long for the runtime, faked: what would copy it must not run)
POST="$POST_A; "'fv.fm._lgNames() { __fvml_fn[${__fvm_tg[0]}]=long; }; fv.fm._lgView() { echo x >> "$TMP/lg"; return 1; }'
rm -f -- "$TMP/lg"
rl down down f3 enter
a=$([[ -e $TMP/lg ]] && echo copied)
cfg 'programs.viewer=setviewer'
rl down down f3
b=$([[ -e $TMP/lg ]] && echo copied)
POST=$POST_A
ok 'a long name: with a viewer that cannot run no copy is made; with one that can, it is' '[[ -z $a && $b == copied ]]'

if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    w=$(cygpath -w "$BINSP/fakepager")
    cfg "programs.viewer=$w" "programs.editor=\"$w\" -w"
    rl down down f3 f4
    wr fakepager a.txt
    wr fakepager -w a.txt
    chklog 'X:\...\name with a blank in the path runs, as one word and quoted with arguments'
    pg 'bin\nosuch'; a=$REPLY
    pg "${w#?:}"; a+=" $REPLY"
    ok 'a `\` path that is not absolute, with or without a root: not found' '[[ $a == "1 1" ]]'
    w=$(cygpath -m "$BINSP/fakepager")
    pg "\"$w\" -x"
    ok 'X:/... is absolute' '[[ $REPLY == "0[$w][-x]" ]]'
    # (\\localhost\C$\...: an administrator's share, not on every machine)
    a=//localhost/${w%%:*}\$${w#?:} b='\'
    if [[ -f $a && -x $a ]]; then
        pg "\"${a//\//"$b"}\" -x"
        ok '\\server\share\... is absolute' '[[ $REPLY == "0[$a][-x]" ]]'
    else kt_test_start 'SKIP: ENV no \\localhost share to run from'; kt_test_pass skip; fi
    a=$(KFM_SETTINGS='X:\some dir\set'; fv.fm._cfgPath 1; printf '%s' "$__FV_FM_CFG")
    ok 'KFM_SETTINGS=X:\...: its folder is told' '[[ $a == "X:/some dir/set" ]]'
else
    kt_test_start 'SKIP: ENV not a Windows runtime (X:\ paths)'; kt_test_pass skip
fi

kt_test_section "041: two sessions, a failed write"
# other KEY VALUE — a second kfm, in a shell of its own: reads the file, sets
# one value and writes
other() {
    env -u KBOOL_HOME "$BASH" -c 'export KBOOL_IMAGE=off; source "$1" || exit 1; fv.fm._cfgPath 1; fv.fm._cfgInit; fv.fm._cfgRead
        __FV_FM_D=("${__FV_FM_KF[@]}"); fv.fm._cfgSet "$2" "$3" && fv.fm._cfgSave' _ "$FM_UNIT" "$1" "$2" </dev/null
}
cfg 'programs.editor=seteditor' 'left.dotfiles=1'
HK[kbF11]='other programs.editor bedit; HK[kbF11]='\'''\'
rl down down f4 f11 altdot f4
HK[kbF11]=''
wr seteditor a.txt
wr bedit a.txt
chklog 'B sets the editor while A is open: A has its own until it writes, then B'\''s'
ok '... the file holds B'\''s editor and A'\''s change' 'has programs.editor=bedit && has left.dotfiles=0'
cfg 'programs.editor=seteditor' 'left.dotfiles=1'
HK[kbF11]='other programs.editor ""; HK[kbF11]='\'''\'
rl down down f11 altdot f4
HK[kbF11]=''
wr fakevisual a.txt
chklog 'B clears the editor: it stays empty'
ok '... also in the file' 'has programs.editor= && has left.dotfiles=0'

# A sets an editor; its write fails (a folder in the file's place); then the
# file is back with the old value, and later B writes a new one
cfg 'programs.editor=seteditor'
HK[kbF11]='fv.fm._cfgSet programs.editor bedit; rm -f -- "$S"; mkdir -- "$S"'
HK[kbF12]='rmdir -- "$S"; cfg programs.editor=seteditor'
HK[kbShiftF11]='slurp; printf "%s" "$REPLY" > "$TMP/first"; cfg programs.editor=fakeeditor'
rl down down f11 altdot enter f12 altdot sf11 altdot f4
HK[kbF11]='' HK[kbF12]='' HK[kbShiftF11]=''
ok 'after a failed write the value set holds: the next write stores it' '[[ $(< "$TMP/first") == *programs.editor=bedit$'\''\n'\''* ]]'
wr fakeeditor a.txt
chklog '... and once written, a later value of B'\''s is not undone'

kt_test_section "041: the file"
# ses — a session without panels on $S: read as at a start
ses() {
    __FV_FM_CFG=$S __FV_FM_CFGRO='' __FV_FM_CFGE=''
    fv.fm._cfgInit
    fv.fm._cfgRead
    __FV_FM_D=(/a /b) __FV_FM_KA=left
}
save() { local r=0; fv.fm._cfgSave quiet || r=$?; REPLY=$r; }
long=x.long=0123456789
for (( i = 0; i < 11; i++ )); do long+=${long#x.long=}; done
printf '%s\r\n' '# mine=1' 'programs.viewer=v1' 'programs.editor=old' 'programs.editor=e1 -w' "$long" 'x.new=50%25 %0A off' \
    $'y=\xff\xc3' 'left.sort=size' 'left.colour=red' 'future-key=a=b' 'no key' 'active=right' > "$S"
ses; save; slurp; one=$REPLY
ses; save; slurp; two=$REPLY
save; slurp; three=$REPLY
ok 'three writes, the same bytes' '[[ -n $one && $one == "$two" && $two == "$three" ]]'
w=$'# kfm settings (written by kfm): one key=value per line\nprograms.viewer=v1\nprograms.editor=e1 -w\nleft.list=full\nleft.sort=size\n'
w+=$'left.reverse=0\nleft.foldersfirst=1\nleft.dotfiles=1\nleft.folder=/a\nleft.places=a\nright.list=full\nright.sort=name\nright.reverse=0\n'
w+=$'right.foldersfirst=1\nright.dotfiles=1\nright.folder=/b\nright.places=b\nx.new=50%25 %0A off\ny=\xff\xc3\nleft.colour=red\nfuture-key=a=b\nactive=left\n'
ok 'order: header, programs, panels, the unknown lines as they were, active=; comments and a too long line gone' '[[ $one == "$w" ]]'
# (A has read the file; then it is damaged: A's next write is the whole one)
bad=''
for how in emptied removed nokey cutsort cuteditor; do
    printf '%s' "$one" > "$S"
    ses
    case $how in
        emptied) : > "$S" ;;
        removed) rm -f -- "$S" ;;
        nokey) printf '%s' "${one/$'programs.editor=e1 -w\n'/}" > "$S" ;;
        cutsort) a=${one%%right.sort=*}; printf '%s' "${a/e1 -w/other}right.sort=" > "$S" ;;
        cuteditor) a=${one%%programs.editor=*}; printf '%s' "${a/v1/v2}programs.editor=e" > "$S" ;;
    esac
    save; slurp
    if [[ $REPLY != "$one" ]]; then bad+=" $how"; fi
done
ok 'emptied, removed, without the key, cut short (no active=): the values and unknown lines are written again' '[[ -z $bad ]]'
bad=''
for how in header editor; do
    printf '%s' "$one" > "$S"
    ses
    if [[ $how == header ]]; then printf '# kfm set' > "$S"
    else a=${one%%programs.editor=*}; printf '%s' "${a/v1/v2}programs.editor=e" > "$S"; fi
    fv.fm._cfgEnd; slurp
    if [[ $REPLY != "$one" ]]; then bad+=" $how"; fi
done
ok '... at the end of the session too, also cut in its first line' '[[ -z $bad ]]'
# (a file made by hand while kfm is open: neither the first line nor active=)
bad=''
for how in save end; do
    rm -f -- "$S"
    ses
    printf '%s\n' '' 'programs.editor=mine -w' 'programs.viewer=less -R' 'u.hand=1' > "$S"
    if [[ $how == save ]]; then save; else fv.fm._cfgEnd; fi
    if ! { has 'programs.editor=mine -w' && has 'programs.viewer=less -R' && has u.hand=1 && has active=left; }; then bad+=" $how"; fi
done
ok 'a new file written by hand while kfm is open: its programs and lines stay' '[[ -z $bad && $__FV_FM_PGE == "mine -w" ]]'
cfg 'programs.editor=e1' u.a=1
ses
cfg 'programs.editor=e1' u.b=2
save
ok 'the unknown lines of another kfm replace those read before' 'has u.b=2 && ! has u.a=1'
shopt -s nocasematch
printf '%s\n' left.sort=Size left.list=BRIEF right.sort=ext active=left > "$S"
ses; save
r=0; fv.fm._cfgSet PROGRAMS.Editor x || r=$?
shopt -u nocasematch
ok 'a caller with nocasematch: values and keys count letter for letter' '[[ $r == 2 ]] && has left.sort=name && has left.list=full && has right.sort=ext'
cfg 'programs.editor=e1'
ses
if chmod 200 "$S" && ! [[ -r $S ]]; then
    save; a="$REPLY $__FV_FM_CFGW"
    chmod 600 "$S"
    ok 'a file that cannot be read is not written over' '[[ $a == "1 it cannot be read" ]] && has programs.editor=e1'
else chmod 600 "$S"; kt_test_start 'SKIP: ENV every file can be read here'; kt_test_pass skip; fi
{
    printf '%s\n' 'programs.viewer=v1' 'programs.editor=e1'
    for s in left right; do printf "$s.%s\n" list=brief sort=ext reverse=1 foldersfirst=0 dotfiles=0 folder=/q; done
    for (( i = 1; i <= 300; i++ )); do printf 'u%s=%s\n' "$i" "$i"; done
} > "$S"
ses; save
mapfile -t L < "$S"
ok '300 unknown lines: 256 lines written, every known key and active= among them' \
    '[[ ${#L[@]} == 256 && ${L[255]} == active=left && ${L[1]} == programs.viewer=v1 && ${L[15]} == right.folder=/b && ${L[16]} == right.places=b && ${L[17]} == u1=1 && ${L[254]} == u238=238 ]]'

kt_test_section "041: the setter and what a write tells"
cfg 'programs.editor=e1'
ses
a=''
printf -v long '%16384s' ''
for t in 'left.sort size' 'programs.nosuch x' "programs.editor $long"; do r=0; fv.fm._cfgSet "${t%% *}" "${t#* }" || r=$?; a+=$r; done
v=$'a%25 %\nb\rc'
r=0; fv.fm._cfgSet programs.editor "$v" || r=$?; a+=$r
slurp; b=$REPLY
ok 'the setter: a panel'\''s key, an unknown one, a line too long: 2; it writes nothing' '[[ $a == 2220 && $b == $'\''programs.editor=e1\nactive=left\n'\'' ]]'
save; a=$REPLY
ses
ok 'a value with %, LF and CR: encoded in the file, read back the same' '[[ $a == 0 && $__FV_FM_PGE == "$v" ]] && has "programs.editor=a%2525 %25%0Ab%0Dc"'
fv.fm._cfgSet programs.editor e2
a=''
__FV_FM_CFG=''; save; a+=$REPLY
__FV_FM_CFG=$S __FV_FM_CFGRO=1; save; a+=$REPLY
__FV_FM_CFG=$TMP/cwd __FV_FM_CFGRO=''; save; a+="$REPLY $__FV_FM_CFGW ${#__FV_FM_CFGP[@]}"
__FV_FM_CFG=$S; save; a+=" $REPLY ${#__FV_FM_CFGP[@]}"
ok 'off or read only: 2; a failed write: 1 and why, still pending; a write that works: 0' '[[ $a == "221 it is not a regular file 1 0 0" ]] && has programs.editor=e2'
# the end: folders and side as the file has them
cfg '# kept' 'programs.editor=e1' 'left.folder=/a' 'right.folder=/b'
ses; fv.fm._cfgEnd
a=$(has '# kept' && echo kept)
fv.fm._cfgSet programs.editor e3; fv.fm._cfgEnd
ok 'the end writes when a value is pending, not else' '[[ $a == kept ]] && has programs.editor=e3'

kt_test_section "041: root"
__FV_FM_UID=0
# (a file that is not root's: the ownership test says so)
fv.fm._cfgOwn() { return 1; }
printf '%s\n' $'programs.viewer=setviewer\r' 'left.dotfiles=1' 'left.folder=/a' 'right.folder=/b' 'active=left' > "$S"
HK[kbF11]='fv.fm._cfgSet programs.editor bedit'
HK[kbF12]='r=0; fv.fm._cfgSave quiet || r=$?; echo "$r" > "$TMP/rc"'
rl down down f3 altdot f11 f4 f12
HK[kbF11]='' HK[kbF12]=''
wr fakepager a.txt
wr bedit a.txt
chklog 'root, another'\''s file: its viewer is not used; a value set in the session is'
a=$(< "$TMP/rc")
ok '... the panels'\'' settings are written, its programs line stays byte for byte, none is added; the write says 2' \
    '[[ $a == 2 ]] && has $'\''programs.viewer=setviewer\r'\'' && has left.dotfiles=0 && ! has programs.editor=bedit && ! has programs.editor='
printf '%s\n' '# kept' 'left.folder=/a' 'right.folder=/b' 'active=left' > "$S"
ses; fv.fm._cfgSet programs.editor bedit; fv.fm._cfgEnd
ok '... such a value alone is no reason to write at the end' 'has "# kept"'
rm -f -- "$S"
ses; fv.fm._cfgSet programs.editor bedit; save
ok 'root, no file yet: the value is saved' '[[ $REPLY == 0 ]] && has programs.editor=bedit'
eval "$ORIG_OWN"
cfg 'programs.viewer=setviewer'
rl down down f3
wr setviewer a.txt
chklog 'root, a file of its own (the real test): used'
__FV_FM_UID=''

kt_test_log "041_Programs.sh completed"
