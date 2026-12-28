#!/usr/bin/env bash
# 037_Count.sh - Space counts a folder, Ctrl+L the statistics (FM-D21; TC's keys):
#   * the engine (fv.fm._count): files, folders, others and bytes of a known
#     tree (dot files, names with a blank, an LF, a leading dash; a link
#     counted as itself, not followed), the same sums by every form of find's
#     line this system has (-printf, GNU stat, BSD stat) and in several
#     batches; the disk's size and free space; a folder that cannot be read:
#     counted as far as it goes and marked so; no awk: rc 2;
#   * the size column of a counted folder (`>` before a part's), 7 cells at most;
#   * Space: the mark, the size in place of <DIR>, in the mini status and in
#     the totals; unmarked: the size stays; a link to a folder and a file are
#     only marked; Ctrl+U takes the size along, Ctrl+R drops it;
#   * the box of Ctrl+L: the marked rows, the focused one, on `..` the panel's
#     folder; text on the command line stays;
#   * a PATH whose System32 (Windows' find.exe) comes first: the same sums; a
#     command of the user's keeps that PATH, and so does main's caller;
#   * a find too slow for the sizes (Windows): the quick count, no `On disk`;
#   * names of more than 255 bytes, below the folder and on the rows themselves:
#     every file in the box;
#   * a count that is short shows no job box, a long one does; Esc cancels it
#     (at once, before the box is due too): the mark stays, no size, nothing
#     left running.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../tdirectory/tests/longname_helper.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
TMP=$FVW_TMP K_ESC=raw:$'\e[27u'
# (a loaded runner: no job box, however long the count takes; the box's own cases set it)
__FV_FM_SZL=60000000
# (nor the quick count in place of a slow find: its own case sets it)
__FV_FM_SZW=''
S=$TMP/s
# docs: 3 files (1500 + 1000 + 0 bytes), 2 folders in it
mkdir -p "$S/docs/sub/deep" "$S/empty"
printf '%1500s' '' > "$S/docs/.hid"
printf '%1000s' '' > "$S/docs/sub/-a b"
: > "$S/docs/sub/deep/z"
printf 'xyz' > "$S/file"
yes() { kt_test_start "$1"; if [[ $2 == 0 ]]; then kt_test_pass ok; else kt_test_fail "$3"; fi; }

kt_test_section "037: the engine"
cnt() { fv.fm._count T "$1" IT; rc=$?; REPLY="$rc ${__FV_FM_SZ[*]:0:4} ${__FV_FM_SZ[*]:5}"; }
IT=("$S/docs" "$S/file")
cnt "$S"; a=$REPLY m=$__TD_ST_FORM bl=${__FV_FM_SZ[4]}
yes "two items: 4 files, 3 folders (docs too), no others, 2503 bytes; find's form known now ($m)" "$([[ $a == '0 4 3 0 2503 0 1' && $m == [1234] ]]; echo $?)" "[$a] m $m"
yes "the disk asked about: its KB and the free ones" "$([[ ${#__FV_FM_SZD[@]} == 2 && ${__FV_FM_SZD[0]} -gt 0 && ${__FV_FM_SZD[1]} -ge 0 && ${__FV_FM_SZD[1]} -le ${__FV_FM_SZD[0]} ]]; echo $?)" "[${__FV_FM_SZD[*]}]"
bad='' forms=''
for f in 1 2 3 4; do
    # (is there this form here at all: its own tool on one file)
    case $f in
        1) v=$(find -P "$S/file" -printf '%y %s %b\n' 2>/dev/null) ;;
        2) v=$(stat -c '%f %s %b %B' "$S/file" 2>/dev/null) ;;
        3) v=$(stat -f '%Hp %z %b' "$S/file" 2>/dev/null) ;;
        4) v=''; if [[ $OSTYPE == darwin* || $OSTYPE == freebsd* ]]; then v='4 3 0'; fi ;;
    esac
    [[ $v =~ ^[0-9a-f]+\ 3\ [0-9]+(\ [0-9]+)?$ ]] || continue
    forms+=" $f"
    # (the blocks of a file just written may change for some seconds, FreeBSD: counted
    # by the known form before and after, once more when that has changed)
    for i in 1 2 3 4 5 6 7 8; do
        __TD_ST_FORM=$m; cnt ''; bl=${__FV_FM_SZ[4]}
        __TD_ST_FORM=$f; cnt ''; b=$REPLY c=${__FV_FM_SZ[4]}
        __TD_ST_FORM=$m; cnt ''
        if [[ ${__FV_FM_SZ[4]} == "$bl" ]]; then break; fi
        sleep 1
    done
    REPLY=$b __FV_FM_SZ[4]=$c
    [[ $REPLY == "$a" && ${__FV_FM_SZ[4]} == "$bl" && ${#__FV_FM_SZD[@]} == 0 ]] || bad+=" form $f: [$REPLY] blocks ${__FV_FM_SZ[4]}"
done
yes "every form of find's line this system has gives the same (forms$forms); no disk asked: none" "$([[ -z $bad && -n $forms ]]; echo $?)" "$bad"
__TD_ST_FORM=$m
IT=() mb=$__FV_FM_JMB
for (( i = 0; i < 12; i++ )); do IT+=("$S/docs"); done
__FV_FM_JMB=$(( (${#S} + 6) * 5 ))
cnt "$S"; b=$REPLY
__FV_FM_JMB=$mb
yes "12 items in 3 batches: the sums over all, the disk once" "$([[ $b == '0 36 36 0 30000 0 3' && ${#__FV_FM_SZD[@]} == 2 ]]; echo $?)" "[$b]"
lk=$TMP/lk; mkdir -p "$lk"
if printf 'q' > "$lk/a"$'\n'"b" 2>/dev/null && [[ -e $lk/a$'\n'b ]] && MSYS=winsymlinks:nativestrict ln -s "$S/docs" "$lk/l" 2>/dev/null && [[ -L $lk/l ]]; then
    IT=("$lk"); cnt ''
    yes "a name with an LF is one file; a link is one of the others, not followed" "$([[ $REPLY == '0 1 1 1 1 0 1' ]]; echo $?)" "[$REPLY]"
else kt_test_start "a name with an LF, a link"; kt_test_pass "SKIP: ENV no such names or links here"; fi
nr=$TMP/nr; mkdir -p "$nr/no"; printf 'ab' > "$nr/f"; printf 'cd' > "$nr/no/g"; chmod 000 "$nr/no"
if [[ ! -r $nr/no ]]; then
    IT=("$nr"); cnt ''
    yes "a folder that cannot be read: the rest counted, the result marked as a part" "$([[ $REPLY == '0 1 2 0 2 1 1' ]]; echo $?)" "[$REPLY]"
else kt_test_start "a folder that cannot be read"; kt_test_pass "SKIP: ENV every folder can be read here"; fi
chmod 755 "$nr/no"
# (awk gone: a shim that fails)
mkdir -p "$TMP/noawk"; printf '#!/bin/sh\nexit 127\n' > "$TMP/noawk/awk"; chmod +x "$TMP/noawk/awk"
IT=("$S/docs") op=$PATH msg=''
eval "t037_$(declare -f fv.fm._msg)"
fv.fm._msg() { msg="$1|$2"; }
PATH=$TMP/noawk:$PATH; hash -r; cnt ''; PATH=$op; hash -r
eval "$(declare -f t037_fv.fm._msg | sed '1s/^t037_//')"
yes "an awk that does not work: rc 2 and a message box, no sums made up" "$([[ $REPLY == 2* && $msg == 'Cannot count: %s|no answer from find and awk' ]]; echo $?)" "[$REPLY] [$msg]"
yes "no job left open" "$([[ ${__FV_FM_JR[st]} == idle ]]; echo $?)" "${__FV_FM_JR[st]}"

kt_test_section "037: the numbers"
__FMFV_0_kind=(d) __FMFV_0_size=(4096) __FMFV_0_mtime=(1) __FMFV_0_ld=() __FV_FM_UP=('' '')
bad=''
for p in '=<DIR>' 0=0 9999999=9999999 10000000=9765.6K 10239999999=9765.6M 0+='>0' 999999+='>999999' 1000000+='>976.5K' 1048575999+='>999.9M'; do
    __FMFV_0_dsz=()
    if [[ -n ${p%%=*} ]]; then __FMFV_0_dsz[0]=${p%%=*}; fi
    fv.fm._fill 0 0
    [[ ${__FMFV_0_fsz[0]} == "${p#*=}" && ${#__FMFV_0_fsz[0]} -le 7 ]] || bad+=" $p:[${__FMFV_0_fsz[0]}]"
done
yes "the size column of a counted folder: a file's formats, \`>\` before a part's, at most 7 cells" "$([[ -z $bad ]]; echo $?)" "$bad"
__FMFV_0_kind=() __FMFV_0_size=() __FMFV_0_mtime=() __FMFV_0_dsz=() __FMFV_0_fsz=() __FMFV_0_fdt=()

kt_test_section "037: the caller's RESULT, and nothing on stdout (tformat)"
# (the box's text and the totals made on the real path, the count and the box itself stood in for)
(
    fv.fm._count() { __FV_FM_SZ=(1234 2000 0 1234567 4096 0 1); __FV_FM_SZD=(2097152 1048576); RESULT=counted; }
    fv.fm._msg() { printf '%s' "${@: -1}" > "$TMP/msg"; }
    fv.fm._targets() { return 1; }
    __FV_FM_D=("$S" "$S")
    fv.fm._stats 0
    printf '%s' "$RESULT" > "$TMP/res"
    __FV_FM_MCN=(3) __FV_FM_MSZ=(1234567) RESULT=keep2
    fv.fm._tot 0 80
    printf '|%s|%s' "$RESULT" "$REPLY" >> "$TMP/res"
) > "$TMP/sub.out" 2>&1
a=$(< "$TMP/res") b=$(< "$TMP/msg")
want=$'\n\nFiles:   1,234\nFolders: 1,999\nSize:    1,234,567 bytes (1.1 MB)\nOn disk: 4,096 bytes (4.0 KB)\nFree:    1.0 GB of 2.0 GB'
yes "Ctrl+L's text and the totals in a subshell: RESULT kept, nothing printed" "$([[ $a == 'counted|keep2| 1,234,567 bytes in 3 files ' && $b == *"$want" && ! -s $TMP/sub.out ]]; echo $?)" "[$a] [$b] [$(< "$TMP/sub.out")]"

kt_test_section "037: Space"
DIRS=("$S" "$S")
# (rows: 0 .., 1 docs, 2 empty, 3 file; the state at each F12: the frames so far)
HK[kbF12]='SN_=$(( ${SN_:-0} + 1 )); cp -- "$TMP/fm.out" "$TMP/z.$SN_"; dump "$TMP/d.$SN_"'
z() { fm_screen "$TMP/z.$1" 80 24; getd "$TMP/d.$1"; }
rm -f -- "$TMP"/z.*
go down space f12 down space f12 down space f12 up up space f12 ctrlu f12 ctrlr f12
r="$FM_RC$FM_ERR"
z 1; l=${FM_ROW[3]:1:22} t=${FM_ROW[19]:1:30} e=${FM_ROW[20]:1:22}
yes "Space on docs: marked, the focus stays; its size in the column and the mini status, 2,500 bytes in the totals" "$([[ $r == 0 && ${DUMP[6]} == 1 && ${DUMP[2]} == 1 && $l == '/docs        │   2500│' && $t == '─ 2,500 bytes in 1 file ──────' && $e == 'docs             2500 ' ]]; echo $?)" "rc $r mk [${DUMP[6]}] foc [${DUMP[2]}] [$l] [$t] [$e]"
z 3; l=${FM_ROW[4]:1:22} t=${FM_ROW[19]:1:30}
yes "Space on empty and on file: 0 bytes shown for the folder, 2,503 bytes in 3" "$([[ ${DUMP[6]} == '1,2,3' && $l == '/empty       │      0│' && $t == '─ 2,503 bytes in 3 files ─────' ]]; echo $?)" "[${DUMP[6]}] [$l] [$t]"
z 4; l=${FM_ROW[3]:1:22} t=${FM_ROW[19]:1:30}
yes "Space on docs again: unmarked, 3 bytes in 2, its size still shown" "$([[ ${DUMP[6]} == '2,3' && $l == '/docs        │   2500│' && $t == '─ 3 bytes in 2 files ┴────────' ]]; echo $?)" "[${DUMP[6]}] [$l] [$t]"
z 5; l=${FM_ROW[3]:41:22} t=${FM_ROW[3]:1:22}
yes "Ctrl+U: the size goes with its panel" "$([[ $l == '/docs        │   2500│' && $t == '/docs        │  <DIR>│' ]]; echo $?)" "[$l] [$t]"
z 6; l=${FM_ROW[3]:1:22}
yes "the active panel's Ctrl+R reads it: <DIR>" "$([[ $l == '/docs        │  <DIR>│' ]]; echo $?)" "[$l]"
INJ[docs]='l 1'
rm -f -- "$TMP"/z.*
go down space f12
INJ=()
z 1; l=${FM_ROW[3]:1:22} t=${FM_ROW[19]:1:30}
yes "a link to a folder is only marked" "$([[ ${DUMP[6]} == 1 && $l == '~docs        │  <DIR>│' && $t == '─ 0 bytes in 1 file ─┴'* ]]; echo $?)" "[${DUMP[6]}] [$l] [$t]"

kt_test_section "037: Ctrl+L"
SNAP=$TMP/snap
# box N — REPLY = snapshot N's rows inside the box, `|` after each, the blanks at both ends dropped
box() {
    local y t s=''
    fm_screen "$TMP/snap.$1" 80 24
    for (( y = 1; y < 23; y++ )); do
        t=${FM_ROW[y]:14:52}
        if [[ ${FM_ROW[y]:13:1} != '║' ]]; then continue; fi
        t=${t#"${t%%[! ]*}"} t=${t%"${t##*[! ]}"}
        s+="$t|"
    done
    REPLY=$s
}
# (Enter closes the box: a typed-ahead Esc cancels the count)
go down ctrl:l enter raw:ab ctrl:l enter f12
nsnap; n=$REPLY; box 1; a=$REPLY; box 2; b=$REPLY
yes "on docs: its name, 3 files, 3 folders, 2,500 bytes, on disk, free" "$([[ $FM_RC == 0 && $n == 2 && $a == *'|docs|'*'|Files:   3|Folders: 3|Size:    2,500 bytes (2.4 KB)|On disk: '*'|Free:    '*' of '*B'|'* && $a != *Others* && $a != *'not counted'* ]]; echo $?)" "rc $FM_RC n $n [$a]"
yes "with text on the command line too: the same box" "$([[ ${b%%|Free:*} == "${a%%|Free:*}" && $b == *'|Free:'* ]]; echo $?)" "[$a] [$b]"
go ctrl:l enter down ins down ins ctrl:l enter
box 1; a=$REPLY; box 2; b=$REPLY
yes "on '..': the panel's folder: 4 files, 4 folders in it, 2,503 bytes" "$([[ $a == *'|Files:   4|Folders: 4|Size:    2,503 bytes (2.4 KB)|'* ]]; echo $?)" "[$a]"
yes "docs and file marked: '1 file and 1 folder', their sums" "$([[ $b == *'|1 file and 1 folder|'*'|Files:   4|Folders: 3|Size:    2,503 bytes (2.4 KB)|'* ]]; echo $?)" "[$b]"

kt_test_section "037: Windows' find first on PATH"
# (a find that answers as Windows' does: two lines for a file, a status not 0)
mkdir -p "$TMP/w/System32" "$TMP/w/plain"
printf '#!/bin/sh\n: > %q\necho\necho "---------- $2"\nexit 2\n' "$TMP/w/ran" > "$TMP/w/System32/find"; chmod +x "$TMP/w/System32/find"
# (p0: this system's PATH without such folders of its own)
P0=$PATH p0=''
IFS=: read -r -a pp <<< "$PATH"
for v in ${pp[@]+"${pp[@]}"}; do if [[ ${v,,} != */system32 && ${v,,} != */system32/ && ${v,,} != */syswow64* ]]; then p0+=:$v; fi; done
p0=${p0#:}
rm -f -- "$TMP"/snap.*
RUNENV=(PATH="$TMP/w/System32:$p0")
go down ctrl:l enter down ctrl:l enter f12
box 1; a=$REPLY; box 2; b=$REPLY
yes "Ctrl+L on docs and on empty: the right sums, that find never run" "$([[ $FM_RC == 0 && $a == *'|Files:   3|Folders: 3|Size:    2,500 bytes (2.4 KB)|'* && $b == *'|Files:   0|Folders: 1|Size:    0 bytes|'* && $a$b != *'not counted'* && ! -e $TMP/w/ran ]]; echo $?)" "rc $FM_RC [$a] [$b] $(ls "$TMP/w")"
SNAP=''
P1=$TMP/w/path; export P1
go 'raw:printf %s "$PATH" > "$P1"' enter
c=''; if [[ -f $P1 ]]; then c=$(< "$P1"); rm -f -- "$P1"; fi
( PATH=$TMP/w/System32:$p0; fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" "$S" "$S" >/dev/null 2>&1; printf %s "$PATH" > "$TMP/w/after" )
d=$(< "$TMP/w/after"); rm -f -- "$P1"
yes "a command typed in kfm has the PATH kfm was started with, and main leaves its caller's as it was" "$([[ $c == "$TMP/w/System32:$p0" && $d == "$c" ]]; echo $?)" "[$c] [$d]"
# (kfm run in a subshell: the tools' PATH is asked for without a line on stdout)
o=$( PATH=$TMP/w/System32:$p0; RESULT=keep; fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" "$S" "$S" 2>/dev/null )
yes "kfm in a subshell prints nothing on stdout" "$([[ -z $o ]]; echo $?)" "[$o]"
RUNENV=()

kt_test_section "037: a find too slow for the sizes"
if (( __TPATH_IS_WINDOWS )); then
    mkdir -p "$TMP/cold"
    for v in timeout cygpath; do printf '#!/bin/sh\nexec %q "$@"\n' "$(type -P "$v")" > "$TMP/cold/$v"; done
    printf '#!/bin/sh\ncase "$*" in *maxdepth*) ;; *%%b*) exec sleep 47 ;; esac\nPATH=%q\nexec find "$@"\n' "$PATH" > "$TMP/cold/find"
    chmod +x "$TMP/cold"/*
    rm -f -- "$TMP"/z.* "$TMP"/snap.*
    SNAP=$TMP/snap RUNENV=(PATH="$TMP/cold:$PATH") __FV_FM_SZW=0.5
    __TD_ST_FORM=$m __TD_ST_PATH=$TMP/cold:$PATH __TD_ST_FIND=$TMP/cold/find
    go down ctrl:l enter space f12
    box 1; a=$REPLY
    z 1
    yes "Ctrl+L: the same files, folders and bytes, no line for the disk; Space: the size" "$([[ $FM_RC == 0 && $a == *'|docs|'*'|Files:   3|Folders: 3|Size:    2,500 bytes (2.4 KB)|Free:    '* && $a != *'On disk'* && $a != *'not counted'* && ${FM_ROW[3]:1:22} == '/docs        │   2500│' ]]; echo $?)" "rc $FM_RC [$a] [${FM_ROW[3]:1:22}]"
    SNAP='' RUNENV=() __FV_FM_SZW=''
fi

kt_test_section "037: names of more than 255 bytes"
# (files without them where the file system has none: ext4, UFS)
S0=$S S=$TMP/ln d0=("${DIRS[@]}")
mkdir -p "$S"
DIRS=("$S" "$S")
if ln_tree "$S/long"; then n=7 d=4 b=51; else n=3 d=2 b=15; fi
IT=("$S/long")
cnt ''; a=$REPLY
yes "the engine: $n files, $d folders, $b bytes, nothing left out" "$([[ $a == "0 $n $d 0 $b 0 1" ]]; echo $?)" "[$a]"
rm -f -- "$TMP"/z.* "$TMP"/snap.*
SNAP=$TMP/snap
go down ctrl:l enter space f12
box 1; a=$REPLY; z 1
yes "Ctrl+L on the folder: all of them in the box; Space: its size" "$([[ $FM_RC == 0 && $a == *"|Files:   $n|Folders: $d|Size:    $b bytes|"* && $a != *'not counted'* && ${FM_ROW[3]:1:22} == "/long        │     $b│" ]]; echo $?)" "rc $FM_RC [$a] [${FM_ROW[3]:1:22}]"
if (( n == 7 )); then
    # (rows: .., D..., e, the two a..., short, the one of 255 bytes)
    DIRS=("$S/long" "$S/long")
    go down ctrl:l enter f12
    box 1; a=$REPLY
    yes "Ctrl+L on a folder whose own name is that long: what it holds" "$([[ $FM_RC == 0 && $a == *'|Files:   2|Folders: 2|Size:    24 bytes|'* && $a != *'not counted'* ]]; echo $?)" "rc $FM_RC [$a]"
    go down down down space down space ctrl:l enter f12
    box 1; a=$REPLY
    yes "Ctrl+L on two marked files with such names (the same first 255 bytes): both" "$([[ $FM_RC == 0 && $a == *'|Files:   2|Folders: 0|Size:    12 bytes|'* && $a != *'not counted'* ]]; echo $?)" "rc $FM_RC [$a]"
fi
S=$S0 SNAP='' DIRS=("${d0[@]}")
ln_remove "$TMP/ln/long"

kt_test_section "037: the box of a long count, cancel"
# (a find of 2.2 s: longer than SZL, shorter than 4 of it; the box counted)
mkdir -p "$TMP/late"
# (a listing reads its details by `find -files0-from` on the Windows runtimes: not slowed)
printf '#!/bin/sh\nif [ "$1" != -files0-from ]; then sleep 2.2; fi\nPATH=%q\nexec find "$@"\n' "$PATH" > "$TMP/late/find"; chmod +x "$TMP/late/find"
eval "t037_$(declare -f fv.fm._jdlg)"
fv.fm._jdlg() { printf x >> "$TMP/boxes"; t037_fv.fm._jdlg "$@"; }
rm -f -- "$TMP"/z.*; : > "$TMP/boxes"
RUNENV=(PATH="$TMP/late:$PATH") __FV_FM_SZL=2000000
# (find's form known: the shim is slow once a count)
__TD_ST_FORM=$m __TD_ST_PATH=$TMP/late:$PATH __TD_ST_FIND=$TMP/late/find
go down space down space f12
__FV_FM_SZL=60000000
z 1
yes "keys typed ahead of a count longer than SZL are the panel's: no box takes them, docs and empty marked" "$([[ $FM_RC == 0 && ${DUMP[6]} == '1,2' && ${DUMP[2]} == 2 && ! -s $TMP/boxes ]]; echo $?)" "rc $FM_RC mk [${DUMP[6]-}] foc [${DUMP[2]-}] boxes [$(< "$TMP/boxes")]"
eval "$(declare -f t037_fv.fm._jdlg | sed '1s/^t037_//')"
mkdir -p "$TMP/slow"
printf '#!/bin/sh\nif [ "$1" != -files0-from ]; then exec sleep 47; fi\nPATH=%q\nexec find "$@"\n' "$PATH" > "$TMP/slow/find"; chmod +x "$TMP/slow/find"
# (the frames so far when the box gets its first key)
eval "t037_$(declare -f fv.fm._jEvent)"
fv.fm._jEvent() { if [[ $FV_EV_WHAT == evKeyDown && ! -e $TMP/shown ]]; then cp -- "$TMP/fm.out" "$TMP/shown"; fi; t037_fv.fm._jEvent "$@"; }
rm -f -- "$TMP"/z.* "$TMP/shown"
RUNENV=(PATH="$TMP/slow:$PATH")
t0=${EPOCHREALTIME//[!0-9]/}
go down space "$K_ESC" f12
el=$(( (${EPOCHREALTIME//[!0-9]/} - t0) / 1000000 ))
z 1
yes "Esc cancels a count before its box is due (60 s here): the mark stays, no size" "$([[ $FM_RC == 0 && ${DUMP[6]} == 1 && ${FM_ROW[3]:1:22} == '/docs        │  <DIR>│' && $el -lt 40 ]]; echo $?)" "rc $FM_RC [$FM_ERR] mk [${DUMP[6]-}] [${FM_ROW[3]:1:22}] ${el}s"
rm -f -- "$TMP"/z.* "$TMP/shown"
__FV_FM_SZL=1
go down space "$K_ESC" f12
fm_screen "$TMP/shown" 80 24; a=$FM_SCR
z 1
yes "a long one has the box: Folder size, Counting, entries, no bar, Cancel; Esc closes it" "$([[ $FM_RC == 0 && $a == *' Folder size '* && $a == *'Counting…'* && $a == *'0 entries'* && $a != *'%'* && $a == *Cancel* && ${FM_ROW[3]:1:22} == '/docs        │  <DIR>│' ]]; echo $?)" "rc $FM_RC [$a]"
RUNENV=()
eval "$(declare -f t037_fv.fm._jEvent | sed '1s/^t037_//')"

kt_test_log "037_Count.sh completed"
