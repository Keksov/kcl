#!/usr/bin/env bash
# 011_Nav.sh - navigation (stage 7; PLAN §5.4, §5.5, §6.9, §8.1), headless
# through fm_run with the unit loaded in this shell (mutants.sh reaches every
# assertion), the keys from a file; folders under the test's temp folder:
#   * Enter on a folder goes in (the window title, the command line's prompt
#     and the listing follow, the focus on row 0); Enter on `..` and Ctrl+PgUp
#     (from any row) go up with the focus on the folder we came from, found
#     by name; Ctrl+PgDn goes into the focused folder, does nothing on
#     `..`, and shows a box on a file that is no archive; Enter on a file does
#     nothing (stage 11); the marks do not follow into a folder; the other
#     panel and Tab (Enter in the right panel) are independent;
#   * the join rule and the roots: `/usr` up is `/`, Enter on `usr` there is
#     `/usr` (never `//usr`), Ctrl+PgUp at `/` (and at a drive's root on the
#     Windows runtimes) does nothing, no `..` row there;
#   * the page after going up: the focused folder in the middle of the page
#     (full and brief mode), clamped at the end of the list;
#   * a folder that cannot be read is a message box naming it and why and the
#     panel stays as it was: gone between listing and Enter ("does not
#     exist"), no permission (chmod; SKIP: ENV where it has no effect), "is
#     not a folder", "cannot be listed"; a link to nothing: "points to
#     nothing"; a link to a file: nothing; a link to a folder is entered
#     (links as the listing's kinds, injected; real links where the runtime
#     makes them: the path keeps the link's name, `..` goes to the parent
#     in the path; SKIP: ENV elsewhere);
#   * Ctrl+R: the active panel only, the focus (by name), the marks and the
#     settings kept; a current folder that is gone: the nearest parent that
#     exists (two levels too), the focus on the folder we came from; the
#     prompt and the title follow;
#   * odd names (space, leading `-`, newline, TAB, ESC, glob characters,
#     UTF-8) as folders: entered, the path joined from the listing's name,
#     back up with the focus on it.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
FIX=$TMP/fix OTHER=$TMP/other
mkfix() {
    fmt_tree "$FIX" d:sub d:sub/deep f:sub/in.txt d:zdir f:.hid f:a.txt f:b.txt >/dev/null
    fmt_tree "$OTHER" f:o1 f:o2 d:os f:os/x >/dev/null
}
mkfix
DIRS=("$FIX" "$OTHER")

kt_test_section "011: Enter, .., Ctrl+PgUp, Ctrl+PgDn"
go
G0=$FM_GRID
go down enter
G1=$FM_GRID
ttl0; t=$REPLY
lnames; n=$REPLY
mini0; m=$REPLY
ttl1; t1=$REPLY
rnames; rn=$REPLY
kt_test_start "Enter on a folder: the title, the listing, the prompt and the focus (row 0, '..') follow; the other panel untouched"
if [[ $FM_RC == 0 && -z $FM_ERR && $t == *"/fix/sub" && $n == '..|deep|in.txt|' && ${FM_ROW[22]} == *'/fix/sub$ '* && $m == '..' \
    && $t1 == *"/other" && $rn == '..|os|o1|o2|' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] [$t] [$n] [${FM_ROW[22]}] [$m] [$t1] [$rn]"; fi

go down enter enter
G2=$FM_GRID
ttl0; t=$REPLY
lnames; n=$REPLY
mini0; m=$REPLY
kt_test_start "Enter on '..': back in the parent, the focus on the folder we came from (by name, not row 0), prompt and title follow"
if [[ $FM_RC == 0 && $t == *"/fix" && $n == '..|sub|zdir|.hid|a.txt|b.txt|' && ${FM_ROW[22]} == *'/fix$ '* && $m == sub ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$t] [$n] [${FM_ROW[22]}] [$m]"; fi

go down enter down ctrlpgup
kt_test_start "Ctrl+PgUp from another row (deep): up as Enter on '..' does (the same screen), not the page's first item"
if [[ $FM_RC == 0 && $FM_GRID == "$G2" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC: screen differs from Enter on '..'"; fi

go down ctrlpgdn
kt_test_start "Ctrl+PgDn: into the focused folder (the screen of Enter), not the page's last item"
if [[ $FM_RC == 0 && $FM_GRID == "$G1" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC: screen differs from Enter"; fi

go ctrlpgdn
kt_test_start "Ctrl+PgDn on '..' does nothing"
if [[ $FM_RC == 0 && $FM_GRID == "$G0" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC: the screen changed"; fi

go down down down
G3=$FM_GRID
SNAP=$TMP/snap
go down down down ctrlpgdn enter enter
SNAP=''
nsnap; ns=$REPLY
kt_test_start "Ctrl+PgDn on a file that is no archive (.hid): a box, closed the panel is as it was; Enter on it: nothing"
if [[ $FM_RC == 0 && $ns == 1 && -z $FM_ERR && $FM_GRID == "$G3" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR]: the screen changed"; fi

go down enter down enter
ttl0; t=$REPLY
lnames; n=$REPLY
go down enter down enter ctrlpgup ctrlpgup
ttl0; t2=$REPLY
mini0; m=$REPLY
kt_test_start "two levels: in, in (/fix/sub/deep: nothing in it), Ctrl+PgUp twice: /fix with the focus on sub"
if [[ $t == *"/fix/sub/deep" && $n == '..|' && $t2 == *"/fix" && $m == sub ]]; then kt_test_pass ok; else kt_test_fail "[$t] [$n] [$t2] [$m]"; fi

go tab down enter
ttl0; t=$REPLY
ttl1; t1=$REPLY
rnames; rn=$REPLY
kt_test_start "Tab, Enter in the right panel: it goes in (title, prompt), the left one stays"
if [[ $FM_RC == 0 && $t == *"/fix" && $t1 == *"/other/os" && $rn == '..|x|' && ${FM_ROW[22]} == *'/other/os$ '* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$t] [$t1] [$rn] [${FM_ROW[22]}]"; fi

kt_test_section "011: marks, the page after going up"
HK[kbF11]='fv.fm._mark 0 1 a.txt b.txt; HK[kbF11]=""'
HK[kbShiftF12]='dump "$TMP/d.0"; HK[kbShiftF12]=""'
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
HK[kbShiftF11]='dump "$TMP/d.2"; HK[kbShiftF11]=""'
go f11 sf12 down enter f12 enter sf11
getd "$TMP/d.0"
m0=${DUMP[8]-?}
getd "$TMP/d.1"
a=${DUMP[8]-?} m1=${DUMP[6]-?}
getd "$TMP/d.2"
kt_test_start "the marks go with the folder: two names marked in /fix, in sub nothing is marked, back in /fix the marks are gone (a fresh read)"
if [[ $m0 == *a.txt* && $m0 == *b.txt* && $a == '' && $m1 == '' && ${DUMP[8]-?} == '' && ${DUMP[6]-?} == '' && ${DUMP[0]-} == "$FIX" ]]; then kt_test_pass ok
else kt_test_fail "[$m0] [$a] [$m1] [${DUMP[*]}]"; fi
HK=()

PAR=$TMP/par
names=()
for (( i = 1; i <= 60; i++ )); do printf -v n 'd%02d' "$i"; names+=("$n/"); done
fm_mk "$PAR" "${names[@]}"
DIRS=("$PAR" "$OTHER")
HK[kbF11]='fv.fm._focus 0 d40; HK[kbF11]=""'
go f11 enter enter
lnames 17; n=$REPLY
mini0; m=$REPLY
kt_test_start "going up to the 41st row: the page is centred on it (d32 first, d40 in the middle), not started at it"
if [[ $FM_RC == 0 && $n == d32\|* && $n == *'|d40|'* && $n == *'|d48|' && $m == d40 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n] [$m]"; fi

HK[kbF11]='fv.fm._focus 0 d60; HK[kbF11]=""'
go f11 enter enter
lnames 17; n=$REPLY
mini0; m=$REPLY
kt_test_start "going up to the last row: the page stays full (d44 … d60), the top row clamped"
if [[ $FM_RC == 0 && $n == d44\|* && $n == *'|d60|' && $m == d60 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n] [$m]"; fi

HK[kbF11]='fv.fm._set 0 mode brief; fv.fm._focus 0 d40; HK[kbF11]=""'
go f11 enter enter
lnames 17; n=$REPLY
mini0; m=$REPLY
kt_test_start "brief mode: going up shows the focused row's column first (d34, 17 rows a column), the focus on d40"
if [[ $FM_RC == 0 && $n == d34\|* && $m == d40 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n] [$m]"; fi
HK=()
DIRS=("$FIX" "$OTHER")

kt_test_section "011: the roots and the join rule"
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
HK[kbShiftF11]='dump "$TMP/d.2"; HK[kbShiftF11]=""'
DIRS=(/usr "$OTHER")
go ctrlpgup ctrlpgup f12 enter sf11
getd "$TMP/d.1"
d1=${DUMP[0]-?} f1=${DUMP[18]-?}
getd "$TMP/d.2"
kt_test_start "/usr: Ctrl+PgUp is '/' with the focus on usr; Ctrl+PgUp again does nothing (a root); Enter on usr joins to /usr, not //usr"
if [[ $FM_RC == 0 && -z $FM_ERR && $d1 == / && $f1 == usr && ${DUMP[0]-} == /usr ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$d1] [$f1] [${DUMP[0]-}]"; fi
HK=()

DIRS=(/ "$OTHER")
go
# (/proc has the date of now: it may change between the two runs)
G0=${FM_GRID//[0123456789]/#}
lnames 30; n=$REPLY
go ctrlpgup
ttl0; t=$REPLY
kt_test_start "at '/': no '..' row; Ctrl+PgUp changes nothing (title '/', the screen as it was)"
if [[ $FM_RC == 0 && $n != '..|'* && -n $n && $t == / && ${FM_GRID//[0123456789]/#} == "$G0" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n] [$t]"; fi
DIRS=("$FIX" "$OTHER")

kt_test_start "a drive's root (C:/) on the Windows runtimes: no '..', Ctrl+PgUp changes nothing (SKIP: ENV elsewhere)"
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ -d C:/ ]]; then
    DIRS=(C:/ "$OTHER")
    go
    G0=$FM_GRID
    lnames 2; n=$REPLY
    go ctrlpgup
    ttl0; t=$REPLY
    if [[ $FM_RC == 0 && -z $FM_ERR && $t == C:/ && $FM_GRID == "$G0" && $n != '..|'* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$n]"; fi
    DIRS=("$FIX" "$OTHER")
else kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"; fi

kt_test_section "011: a folder that cannot be read: the box, the panel stays"
rmdir "$FIX/zdir" 2>/dev/null; mkdir -p "$FIX/zdir"
HK[kbF11]="rmdir '$FIX/zdir'; HK[kbF11]=''"
SNAP=$TMP/snap
go down down f11 enter enter
SNAP=''
nsnap; ns=$REPLY
boxtext 1; bt=$REPLY
ttl0; t=$REPLY
lnames; n=$REPLY
mini0; m=$REPLY
kt_test_start "gone between listing and Enter: a message box 'Cannot read folder PATH: does not exist'"
if [[ $FM_RC == 0 && $ns == 1 && $bt == "Cannotreadfolder$FIX/zdir:doesnotexist" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC snaps $ns [$bt]"; fi
kt_test_start "... after the box is closed the panel is as it was: title and prompt /fix, the listing kept (zdir still shown), the focus on zdir"
if [[ $t == *"/fix" && ${FM_ROW[22]} == *'/fix$ '* && $n == '..|sub|zdir|.hid|a.txt|b.txt|' && $m == zdir ]]; then kt_test_pass ok; else kt_test_fail "[$t] [${FM_ROW[22]}] [$n] [$m]"; fi
HK=()
mkdir -p "$FIX/zdir"

kt_test_start "no permission (chmod 000): the box says 'permission denied', the panel stays (SKIP: ENV where chmod has no effect: Git-bash, root)"
mkdir -p "$TMP/np/sub" "$TMP/np/locked"
chmod 000 "$TMP/np/locked" 2>/dev/null
if [[ -r $TMP/np/locked || -x $TMP/np/locked ]]; then
    kt_test_pass "SKIP: ENV chmod leaves the folder readable here (root or Windows ACLs)"
else
    DIRS=("$TMP/np" "$OTHER")
    SNAP=$TMP/snap
    go down enter enter
    SNAP=''
    nsnap; ns=$REPLY
    boxtext 1; bt=$REPLY
    ttl0; t=$REPLY
    mini0; m=$REPLY
    if [[ $FM_RC == 0 && $ns == 1 && $bt == "Cannotreadfolder$TMP/np/locked:permissiondenied" && $t == *"/np" && $m == locked ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC snaps $ns [$bt] [$t] [$m]"; fi
    DIRS=("$FIX" "$OTHER")
fi
chmod 755 "$TMP/np/locked" 2>/dev/null

kt_test_section "011: link kinds (the listing's kinds, injected), not-a-folder, cannot be listed"
INJD=$TMP/inj
fmt_tree "$INJD" f:a_isfile d:b_nolist/in d:c_lnk f:c_lnk/inside f:d_ghost f:e_flk >/dev/null
mkdir -p "$INJD/c_lnk"
INJ[a_isfile]='d -' INJ[c_lnk]='l 1' INJ[d_ghost]='l 2' INJ[e_flk]='l -'
NOREAD=$INJD/b_nolist
DIRS=("$INJD" "$OTHER")
SNAP=$TMP/snap
go down enter enter down enter enter down enter enter down enter enter down enter
SNAP=''
nsnap; ns=$REPLY
boxtext 1; b1=$REPLY
boxtext 2; b2=$REPLY
boxtext 3; b3=$REPLY
ttl0; t=$REPLY
mini0; m=$REPLY
kt_test_start "a file listed as a folder: 'is not a folder'; a folder the read refuses: 'cannot be listed'; a link to a folder entered and left (focus back on it); a link to nothing: 'points to nothing'; a link to a file: nothing"
if [[ $FM_RC == 0 && -z $FM_ERR && $ns == 3 && $b1 == "Cannotreadfolder$INJD/a_isfile:isnotafolder" && $b2 == "Cannotreadfolder$INJD/b_nolist:cannotbelisted" \
    && $b3 == 'Cannotopend_ghost:thelinkpointstonothing' && $t == *"/inj" && $m == e_flk ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] snaps $ns [$b1] [$b2] [$b3] [$t] [$m]"; fi

go down down down enter
ttl0; t=$REPLY
lnames; n=$REPLY
kt_test_start "Enter on a link to a folder (kind l, a folder behind it): the path keeps its name, the folder's contents are listed"
if [[ $FM_RC == 0 && $t == *"/inj/c_lnk" && $n == '..|inside|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$n]"; fi
INJ=() NOREAD=''
DIRS=("$FIX" "$OTHER")

kt_test_start "real links (SKIP: ENV where the runtime cannot make them): a link to a folder is entered by its name, '..' goes to the parent in the path; a dangling link says so"
fmt_tree "$TMP/rl" d:real d:real/inner f:real/inner/x 'l:lk->real/inner' 'l:gh->nowhere' >/dev/null
rc=$?
if (( rc == 3 )); then kt_test_pass "SKIP: ENV no symlinks here (${FMT_SKIP[*]})"
else
    DIRS=("$TMP/rl" "$OTHER")
    HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
    HK[kbShiftF11]='dump "$TMP/d.2"; HK[kbShiftF11]=""'
    SNAP=$TMP/snap
    go down enter f12 ctrlpgup sf11 down down enter enter
    SNAP=''
    getd "$TMP/d.1"
    d1=${DUMP[0]-?}
    getd "$TMP/d.2"
    d2=${DUMP[0]-?} f2=${DUMP[18]-?}
    nsnap; ns=$REPLY
    boxtext 1; b1=$REPLY
    mini0; m=$REPLY
    # (rows: .. gh lk real — lk and real are folders first, then gh the link to nothing:
    #  `down` = lk; in; Ctrl+PgUp back to /rl with lk focused; two Downs = gh)
    if [[ $FM_RC == 0 && $d1 == "$TMP/rl/lk" && $d2 == "$TMP/rl" && $f2 == lk && $ns == 1 && $b1 == 'Cannotopengh:thelinkpointstonothing' && $m == gh ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC [$d1] [$d2] [$f2] snaps $ns [$b1] [$m]"; fi
    DIRS=("$FIX" "$OTHER")
fi
HK=()

kt_test_section "011: Ctrl+R"
HK[kbF11]="fv.fm._focus 0 b.txt; fv.fm._mark 0 1 b.txt; : > '$FIX/aaa.new'; rm -f '$FIX/a.txt'; : > '$OTHER/zzz.new'; HK[kbF11]=''"
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go f11 ctrlr f12
getd "$TMP/d.1"
lnames; n=$REPLY
rnames; rn=$REPLY
mini0; m=$REPLY
kt_test_start "Ctrl+R: the active panel is read again (a new file shown, a removed one gone), the focus stays on b.txt, its mark kept, the other panel not read"
if [[ $FM_RC == 0 && $n == '..|sub|zdir|.hid|aaa.new|b.txt|' && $m == b.txt && ${DUMP[18]-} == b.txt && ${DUMP[8]-} == b.txt \
    && $rn == '..|os|o1|o2|' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$n] [$m] [${DUMP[*]}] [$rn]"; fi
rm -f "$FIX/aaa.new" "$OTHER/zzz.new"; mkfix

HK[kbF11]="fv.fm._set 0 sort size; fv.fm._set 0 rev 1; fv.fm._focus 0 b.txt; : > '$FIX/aaa.new'; : > '$OTHER/zzz.new'; HK[kbF11]=''"
go f11 tab ctrlr f12
getd "$TMP/d.1"
lnames; n=$REPLY
rnames; rn=$REPLY
kt_test_start "Ctrl+R after Tab: the right panel is read, the left is not; the left's settings and focus kept as they were"
if [[ $FM_RC == 0 && $n != *aaa.new* && $rn == '..|os|o1|o2|zzz.new|' && ${DUMP[2]-} != 0 && ${DUMP[10]-} == size && ${DUMP[12]-} == 1 && ${DUMP[18]-} == b.txt ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$n] [$rn] [${DUMP[*]}]"; fi
rm -f "$FIX/aaa.new" "$OTHER/zzz.new"; mkfix
HK=()

VAN=$TMP/van
rm -rf "$VAN"; fmt_tree "$VAN" d:a/b/c f:a/b/c/leaf >/dev/null
HK[kbF11]="rm -rf '$VAN/a/b/c'; HK[kbF11]=''"
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
DIRS=("$VAN/a/b" "$OTHER")
go down enter f11 ctrlr f12
getd "$TMP/d.1"
ttl0; t=$REPLY
lnames; n=$REPLY
kt_test_start "the current folder (…/b/c) removed: Ctrl+R goes up to the nearest folder that exists (…/b), the title and the prompt follow"
if [[ $FM_RC == 0 && $t == *"/van/a/b" && ${FM_ROW[22]} == *'/van/a/b$ '* && ${DUMP[0]-} == "$VAN/a/b" && $n == '..|' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$t] [${FM_ROW[22]}] [${DUMP[0]-}] [$n]"; fi

rm -rf "$VAN"; fmt_tree "$VAN" d:a/b/c f:a/b/c/leaf >/dev/null
HK[kbF11]="rm -rf '$VAN/a'; HK[kbF11]=''"
DIRS=("$VAN" "$OTHER")
go down enter down enter down enter f11 ctrlr f12
getd "$TMP/d.1"
ttl0; t=$REPLY
lnames; n=$REPLY
kt_test_start "three levels in (a/b/c), the top one removed: Ctrl+R lands in the first parent that exists ($VAN), listed as it is now"
if [[ $FM_RC == 0 && $t == *"/van" && ${DUMP[0]-} == "$VAN" && $n == '..|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [${DUMP[0]-}] [$n]"; fi

HK=()
DIRS=("$FIX" "$OTHER")

kt_test_section "011: odd names as folders"
ODD=$TMP/odd
fmt_oddnames "$ODD"
ONAMES=()
for n in "${FMT_ODD[@]}"; do
    rm -f -- "$ODD/$n"
    { mkdir -- "$ODD/$n" && : > "$ODD/$n/inside.txt"; } 2>/dev/null && ONAMES+=("$n")
done
IDX=0
HK[kbF11]='fv.fm._focus 0 "${ONAMES[IDX]}"'
HK[kbF12]='dump "$TMP/d.in.$IDX"'
HK[kbShiftF11]='dump "$TMP/d.up.$IDX"; IDX=$(( IDX + 1 ))'
DIRS=("$ODD" "$OTHER")
ks=()
for n in "${ONAMES[@]}"; do ks+=(f11 enter f12 enter sf11); done
go "${ks[@]}"
bad='' made=0
for (( i = 0; i < ${#ONAMES[@]}; i++ )); do
    n=${ONAMES[i]}
    getd "$TMP/d.in.$i"
    di=${DUMP[0]-?} fi=${DUMP[18]-?}
    getd "$TMP/d.up.$i"
    du=${DUMP[0]-?} fu=${DUMP[18]-?}
    if [[ $di != "$ODD/$n" || $fi != .. || $du != "$ODD" || $fu != "$n" ]]; then
        # (a name the listing gives in another form than the file system's: the Windows runtimes' bad byte)
        if [[ $n == *$'\xff'* && ( $OSTYPE == cygwin* || $OSTYPE == msys* ) ]]; then continue; fi
        bad+=" #$i[$(printf '%q' "$n")]: in [$(printf '%q' "$di")] focus [$fi] up [$(printf '%q' "$du")] focus [$(printf '%q' "$fu")]"
    else made=$(( made + 1 )); fi
done
kt_test_start "each odd-named folder (${#ONAMES[@]} here: spaces, '-', newline, TAB, ESC, glob characters, UTF-8): Enter joins the path from the listing's name, Ctrl+PgUp comes back with the focus on it, nothing on stderr"
if (( ${#ONAMES[@]} )); then
    if [[ $FM_RC == 0 && -z $FM_ERR && -z $bad ]]; then kt_test_pass "$made names"; else kt_test_fail "rc $FM_RC err [$FM_ERR] $bad"; fi
else kt_test_pass "SKIP: ENV no odd name can be made here"; fi
HK=()

kt_test_log "011_Nav.sh completed"
