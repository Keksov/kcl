#!/usr/bin/env bash
# 008_Model.sh - the panel model (stage 4; PLAN §5.1-§5.3, §6.9, X1, X2) on
# real folders, in this shell (fm_init loads the unit: mutants.sh reaches
# every assertion); every fixture under the test's temp folder:
#   * the read's order: bytes, with names that differ in case, UTF-8 and the
#     odd names (the oracle: sort -z in C); the same in a child with
#     LC_ALL=en_US.UTF-8 exported, and after an imported or an assigned
#     GLOBSORT=mtime once fv.fm.main ran (bash 5.3; §5.3);
#   * `..`: the first row, kind d, never marked (fv.fm._isUp; a `..` put in
#     _marks by hand dropped); none at `/`; fv.fm._root's drive and UNC
#     roots on the Windows runtimes only; a drive's root (C:/) listed there;
#   * dirs first (X2, a link to a folder is one, kind l kept: _ld; a link to
#     a file or nowhere is not; real links, SKIP where none can be made) and
#     the hidden filter (X1, `..` stays);
#   * marks by name: the mirror at the right rows after a sort, a reverse, a
#     filter and a refresh; vanished and filtered names dropped; _markAll,
#     _markAt t, _markAt past the last row, _mark of a name not shown;
#   * focus by name across sort, filter and refresh, the top row's distance
#     kept; a vanished name: the same row, clamped; fv.fm._focus;
#   * names that are patterns, options, code, quotes, TAB, newline: _find,
#     _mark, _focus exact; truth == mirror across sorts, reverse, refresh;
#     nothing run;
#   * the chunked read: entriesStat once per SLICE (SLICE 0: the default),
#     POLL only between two slices, the display arrays empty while it runs;
#     POLL stopping after the first slice (INC, the arrays aligned, no kind
#     '-' or ''); a vanished entry dropped; a failing entriesStat; _fsz /
#     _fdt emptied; the default POLL (fv.fm._pollEsc) stops a headless
#     kfm's read on Esc or Ctrl+C and leaves another key for the
#     application;
#   * a folder that cannot be listed (missing, gone, no r or no x bit — SKIP
#     where chmod cannot take them —, entriesBegin refusing): _load /
#     _refresh rc 1, every array and setting as it was; _load's 0 form; a
#     headless start with such a folder: `..` only;
#   * fv.fm.main starts with the default settings.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP

# reset — panel 0's settings and the knobs back to their defaults
reset() {
    __FV_FM_SORT[0]=name __FV_FM_REV[0]=0 __FV_FM_DF[0]=1 __FV_FM_HID[0]=1
    __FV_FM_SLICE=2000 __FV_FM_SZT=20000 __FV_FM_POLL=fv.fm._pollEsc
}
# rows — REPLY = panel 0's display names joined by '|'
rows() { local IFS='|'; REPLY="${__FMFV_0_dn[*]}"; }
# mstate — REPLY = NAMES:ROWS: the names marked (value 1) in row order, and
# the mirror's rows, comma-joined; ':extra' when _marks holds a marked name
# that is not shown
mstate() {
    local k n='' r='' c=0 v
    for (( k = 0; k < ${#__FMFV_0_dn[@]}; k++ )); do
        if [[ ${__FMFV_0_marks["${__FMFV_0_dn[k]}"]-} == 1 ]]; then n+=${n:+,}${__FMFV_0_dn[k]} c=$((c + 1)); fi
    done
    for k in "${!__FMFV_0_mk[@]}"; do r+=${r:+,}$k; done
    REPLY="$n:$r"
    for v in "${__FMFV_0_marks[@]}"; do [[ $v == 1 ]] && c=$((c - 1)); done
    if (( c )); then REPLY+=":extra"; fi
}
# aligned N — rc 0 when the five arrays have one length and every kind is
# one of f d l o (no '-', no '')
aligned() {
    local -n a=__FMFV_${1}_name b=__FMFV_${1}_kind c=__FMFV_${1}_size d=__FMFV_${1}_mtime e=__FMFV_${1}_mode
    local k
    (( ${#a[@]} == ${#b[@]} && ${#a[@]} == ${#c[@]} && ${#a[@]} == ${#d[@]} && ${#a[@]} == ${#e[@]} )) || return 1
    for k in "${b[@]}"; do [[ $k == [fdlo] ]] || return 1; done
}
# snap N — REPLY = panel N's model, its settings and RESULT (declare -p)
snap() {
    REPLY=$(declare -p __FMFV_${1}_{name,kind,size,mtime,mode,ld,ord,dn,mk,marks,fsz,fdt,dir} \
        __FV_FM_{SORT,REV,DF,HID,INC,UP,D,FOC,TOP} RESULT 2>&1)
}
# consistent — rc 0 when panel 0's mirror is its truth: row k in _mk iff
# _marks[_dn[k]] is 1, and no name marked that is not shown
consistent() {
    local k c=0 m=0 v
    for (( k = 0; k < ${#__FMFV_0_dn[@]}; k++ )); do
        if [[ ${__FMFV_0_marks["${__FMFV_0_dn[k]}"]-} == 1 ]]; then
            [[ ${__FMFV_0_mk[k]-} == 1 ]] || return 1
            c=$(( c + 1 )) m=$(( m + 1 ))
        elif [[ -n ${__FMFV_0_mk[k]+x} ]]; then return 1; fi
    done
    for v in "${__FMFV_0_marks[@]}"; do [[ $v == 1 ]] && c=$(( c - 1 )); done
    (( c == 0 && ${#__FMFV_0_mk[@]} == m ))
}

kt_test_section "008: the read's order (§5.3)"
reset
fmt_tree "$TMP/ord" f:Makefile f:README.md f:Zed f:_x f:a.txt f:b.txt f:Ab f:ab2 'f:#h' 'f:~t' $'f:\xc3\xa9.txt' f:.dot >/dev/null
fmt_oddnames "$TMP/ord"
# (the oracle lists in C, as the model reads: Cygwin hands an invalid byte
# to a C reader as its private-use character, U+F0FF for \xff, both forms
# naming the same file)
lsc() { local LC_ALL=C; fmt__ls "$1"; }
lsc "$TMP/ord"
printf '%s\0' "${!FMT__HAVE[@]}" > "$TMP/o.in"
fmt__sortz "$TMP/o.in" "$TMP/o.out"
mapfile -d '' -t WANT < "$TMP/o.out"
fv.fm._load 0 "$TMP/ord"; rc=$? n=$RESULT
kt_test_start "names in byte order (case, UTF-8, ${#FMT_ODD[@]} odd names), '..' first; RESULT = the entries"
bad=''
[[ ${__FMFV_0_dn[0]-} == .. ]] || bad+=" row0[${__FMFV_0_dn[0]-}]"
for (( i = 0; i < ${#WANT[@]}; i++ )); do [[ ${__FMFV_0_dn[i + 1]-} == "${WANT[i]}" ]] || bad+=" $((i + 1))"; done
(( ${#__FMFV_0_dn[@]} == ${#WANT[@]} + 1 && rc == 0 && n == ${#WANT[@]} )) || bad+=" count ${#__FMFV_0_dn[@]} rc $rc n $n"
if [[ -z $bad ]]; then kt_test_pass "${#WANT[@]} names"; else kt_test_fail "wrong:$bad"; fi

kt_test_start "the same order in a child with LC_ALL=en_US.UTF-8 exported"
env LC_ALL=en_US.UTF-8 "$BASH" -c 'source "$1"; source "$2"; fv.fm._load 0 "$3"; printf "%s\0" "${__FMFV_0_dn[@]}" > "$4"' \
    _ "$FM_KBOOL" "$FM_UNIT" "$TMP/ord" "$TMP/c1.out" 2>"$TMP/c1.err" </dev/null
mapfile -d '' -t GOT < "$TMP/c1.out"
err=''
while IFS= read -r l || [[ -n $l ]]; do [[ $l == *setlocale* ]] || err+=$l; done < "$TMP/c1.err"
if [[ "${GOT[*]}" == "${__FMFV_0_dn[*]}" && ${#GOT[@]} == "${#__FMFV_0_dn[@]}" && -z $err ]]; then kt_test_pass ok; else kt_test_fail "got [${GOT[*]}] err [$err]"; fi

# a b c d with the mtimes the other way round: GLOBSORT=mtime would list d c b a
fmt_tree "$TMP/gs" f:a f:b f:c f:d m:a=202001010000 m:b=201901010000 m:c=201801010000 m:d=201701010000 >/dev/null
fm_keys "$TMP/f10.keys" f10
gs() {
    "$@" "$BASH" -c 'source "$1"; source "$2"; '"$GSPRE"'
        fv.fm.main --fv-headless --fv-keys "$4" "$3" || exit 7
        fv.fm._load 0 "$3"; IFS="|"; printf "%s" "${__FMFV_0_dn[*]}"' _ "$FM_KBOOL" "$FM_UNIT" "$TMP/gs" "$TMP/f10.keys" 2>&1 </dev/null
}
GSPRE='' o1=$(gs env GLOBSORT=mtime)
GSPRE='GLOBSORT=mtime' o2=$(gs env)
probe=$(cd "$TMP/gs" && "$BASH" -c 'GLOBSORT=mtime; echo *' 2>&1)
kt_test_start "GLOBSORT=mtime imported, or assigned before fv.fm.main: the model still lists in name order (bash ${BASH_VERSION%%(*}; a bare glob there: $probe)"
if [[ $o1 == '..|a|b|c|d' && $o2 == '..|a|b|c|d' ]] && { (( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 503 )) || [[ $probe == 'd c b a' ]]; }; then kt_test_pass ok
else kt_test_fail "[$o1] [$o2] probe [$probe]"; fi

kt_test_section "008: '..'"
kt_test_start "'..' is the last entry of the five (kind d, empty details), UP its index, the first row; never marked"
fmt_tree "$TMP/up" f:a f:b d:c >/dev/null
reset
fv.fm._load 0 "$TMP/up"
u=${__FV_FM_UP[0]}
fv.fm._markAt 0 0; r1=$?
fv.fm._mark 0 1 ..; r2=$?
fv.fm._markAll 0 1
mstate; m=$REPLY
if [[ $u == 3 && ${__FMFV_0_name[3]} == .. && ${__FMFV_0_kind[3]} == d && -z ${__FMFV_0_size[3]} && -z ${__FMFV_0_mtime[3]} \
    && ${#__FMFV_0_name[@]} == 4 && ${__FMFV_0_ord[0]} == 3 && ${__FMFV_0_dn[0]} == .. && $r1 == 1 && $r2 == 1 && $m == 'c,a,b:1,2,3' ]] && aligned 0; then kt_test_pass ok
else kt_test_fail "up [$u] names [${__FMFV_0_name[*]}] ord [${__FMFV_0_ord[*]}] rc $r1 $r2 marks [$m]"; fi

kt_test_start "fv.fm._isUp N I: rc 0 for the '..' entry only (by entry index; none at a root)"
got=''
for i in 3 0 2 '' 03 4; do fv.fm._isUp 0 "$i"; got+=$?; done
__FV_FM_UP[1]=''
fv.fm._isUp 1 ''; got+=$?
fv.fm._load 1 "$TMP/up"
if [[ $got == 0111111 ]]; then kt_test_pass ok; else kt_test_fail "got $got want 0111111"; fi

kt_test_start "a '..' put in _marks by hand: _view neither marks its row nor keeps it"
fv.fm._markAll 0 0
__FMFV_0_marks[..]=1 __FMFV_0_marks[a]=1
fv.fm._view 0; mstate
if [[ -z ${__FMFV_0_mk[0]+x} && -z ${__FMFV_0_marks[..]+x} && $REPLY == 'a:2' ]]; then kt_test_pass ok; else kt_test_fail "mk [${!__FMFV_0_mk[*]}] marks [${!__FMFV_0_marks[*]}] [$REPLY]"; fi

kt_test_start "no '..' at '/' (UP empty)"
fv.fm._load 1 /
if [[ -z ${__FV_FM_UP[1]} && " ${__FMFV_1_dn[*]} " != *' .. '* && ${#__FMFV_1_dn[@]} -gt 0 ]]; then kt_test_pass "${#__FMFV_1_dn[@]} rows"; else kt_test_fail "up [${__FV_FM_UP[1]}] rows [${__FMFV_1_dn[*]}]"; fi
fv.fm._load 1 "$TMP/up"

root() { local OSTYPE=$2; fv.fm._root "$1"; printf '%s' "$?"; }
kt_test_start "fv.fm._root: '/' everywhere; drive and UNC roots only on the Windows runtimes"
got=''
for c in '/ linux-gnu' '/x linux-gnu' 'C: cygwin' 'C:/ msys' 'z:/ cygwin' 'C:/x cygwin' 'C:/ linux-gnu' '1:/ cygwin' \
    '//host cygwin' '//host/share msys' '//host/share/ cygwin' '//host/share/x cygwin' '//host linux-gnu' '// cygwin'; do
    got+=$(root ${c% *} ${c#* })
done
if [[ $got == 01000111000111 ]]; then kt_test_pass ok; else kt_test_fail "got $got want 01000111000111"; fi

kt_test_start "a drive's root (C:/) on the Windows runtimes: listed (rows, no '..')"
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && type -P cygpath >/dev/null; then
    drv=$(cygpath -m "$TMP") drv=${drv:0:3}
    fv.fm._load 1 "$drv"; rc=$? n=$RESULT
    if [[ $drv == [A-Za-z]:/ && $rc == 0 && $n -gt 0 && ${#__FMFV_1_dn[@]} == "$n" && -z ${__FV_FM_UP[1]} ]]; then kt_test_pass "$drv: $n rows"
    else kt_test_fail "[$drv] rc $rc n $n rows ${#__FMFV_1_dn[@]} up [${__FV_FM_UP[1]}]"; fi
    fv.fm._load 1 "$TMP/up"
else
    kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"
fi

kt_test_section "008: dirs first (X2), the hidden filter (X1)"
fmt_tree "$TMP/df" d:b_dir f:a f:c d:A_dir f:B d:z_dir 'l:lnk->b_dir' 'l:flk->a' 'l:dng->nowhere' >/dev/null
# (a link this runtime cannot make is left out: fmt_tree's FMT_SKIP)
L=() lk=''
for n in lnk flk dng; do if [[ -L $TMP/df/$n ]]; then L+=("$n"); lk+=" $n"; else lk+=" -"; fi; done
lk=${lk# }
w1='..|A_dir|b_dir' w2='..|A_dir|B|a|b_dir|c'
if [[ $lk == lnk* ]]; then w1+='|lnk'; fi
w1+='|z_dir|B|a|c'
if [[ $lk == *dng* ]]; then w1+='|dng' w2+='|dng'; fi
if [[ $lk == *flk* ]]; then w1+='|flk' w2+='|flk'; fi
if [[ $lk == lnk* ]]; then w2+='|lnk'; fi
w2+='|z_dir'
reset
fv.fm._load 0 "$TMP/df"; rows; r1=$REPLY
fv.fm._set 0 df 0; rows; r2=$REPLY
kt_test_start "dirs first: the folders (and a link to one), then the rest (a link to a file or to nowhere too), each in name order; off: name order"
if [[ $r1 == "$w1" && $r2 == "$w2" ]]; then kt_test_pass "links: $lk"; else kt_test_fail "[$r1] want [$w1]; [$r2] want [$w2]"; fi

kt_test_start "a real link to a folder: kind l kept (the painter's), _ld 1; a link to nowhere: _ld 2; a link to a file: no _ld"
if [[ $lk == 'lnk flk'* ]]; then
    got=''
    for (( i = 0; i < ${#__FMFV_0_name[@]}; i++ )); do
        n=${__FMFV_0_name[i]}
        if [[ $n == lnk || $n == flk || $n == dng || $n == b_dir ]]; then got+=" $n:${__FMFV_0_kind[i]}:${__FMFV_0_ld[i]-}"; fi
    done
    w=' b_dir:d:'
    nld=1; if [[ $lk == *dng ]]; then w+=' dng:l:2' nld=2; fi
    w+=' flk:l: lnk:l:1'
    if [[ $got == "$w" && ${#__FMFV_0_ld[@]} == "$nld" ]]; then kt_test_pass "$got"; else kt_test_fail "got [$got] want [$w] ld ${#__FMFV_0_ld[@]}"; fi
else
    kt_test_pass "SKIP: ENV no symlinks here ($lk)"
fi

fmt_tree "$TMP/hd" f:.a d:.b f:c d:d >/dev/null
reset
fv.fm._load 0 "$TMP/hd"; rows; r1=$REPLY
fv.fm._set 0 hid 0; rc=$?; rows; r2=$REPLY
fv.fm._set 0 hid 1; rows; r3=$REPLY
kt_test_start "the hidden filter: dot names out ('..' stays), back in"
if [[ $r1 == '..|.b|d|.a|c' && $r2 == '..|d|c' && $r3 == "$r1" && $rc == 0 ]]; then kt_test_pass ok; else kt_test_fail "[$r1] [$r2] [$r3] rc $rc"; fi

kt_test_start "fv.fm._set refuses another key or value (rc 2, nothing changed)"
fv.fm._set 0 hid 2; a=$?
fv.fm._set 0 sort bogus; b=$?
fv.fm._set 0 nosuch 1; c=$?
fv.fm._set 0 sort NAME; d=$?
if [[ $a$b$c$d == 2222 && ${__FV_FM_HID[0]} == 1 && ${__FV_FM_SORT[0]} == name ]]; then kt_test_pass ok; else kt_test_fail "rc $a $b $c $d [${__FV_FM_HID[0]}] [${__FV_FM_SORT[0]}]"; fi

kt_test_section "008: marks by name and the mirror"
fmt_tree "$TMP/mk" f:a=aaaaa f:b=bbbb f:c=ccc f:d=dd f:e=e f:.x=xxxxxx >/dev/null
reset
fv.fm._load 0 "$TMP/mk"
fv.fm._mark 0 1 b d; rc=$?
mstate; m1=$REPLY
fv.fm._set 0 sort size; mstate; m2=$REPLY
fv.fm._set 0 rev 1; mstate; m3=$REPLY
kt_test_start "marked b, d: the mirror on their rows by name, by size (e d c b a .x) and reversed"
# name: .. .x a b c d e; size: .. e d c b a .x; reversed: .. .x a b c d e
if [[ $rc == 0 && $m1 == 'b,d:3,5' && $m2 == 'd,b:2,4' && $m3 == 'b,d:3,5' ]]; then kt_test_pass ok; else kt_test_fail "rc $rc [$m1] [$m2] [$m3]"; fi

fv.fm._set 0 rev 0
fv.fm._set 0 sort name
fv.fm._mark 0 1 .x
rm -f -- "$TMP/mk/d"
: > "$TMP/mk/f"
fv.fm._refresh 0; mstate; m1=$REPLY
fv.fm._set 0 hid 0; mstate; m2=$REPLY
fv.fm._set 0 hid 1; mstate; m3=$REPLY
kt_test_start "a refresh drops the vanished name (d), a filter the hidden one (.x, not back after); nothing else in _marks"
if [[ $m1 == '.x,b:1,3' && $m2 == 'b:2' && $m3 == 'b:3' && ${#__FMFV_0_marks[@]} == 1 && ${__FMFV_0_marks[b]-} == 1 ]]; then kt_test_pass ok
else kt_test_fail "[$m1] [$m2] [$m3] keys [${!__FMFV_0_marks[*]}]"; fi

kt_test_start "_markAt K t toggles one row in both; _mark of a name not shown: rc 1; _markAll 1 / 0"
fv.fm._markAt 0 5 t; mstate; a=$REPLY
fv.fm._markAt 0 5 t; mstate; b=$REPLY
fv.fm._markAt 0 3 0; mstate; c=$REPLY
fv.fm._mark 0 1 nosuch; r=$?
fv.fm._markAt 0 99; r2=$?
fv.fm._markAll 0 1; mstate; d=$REPLY
fv.fm._markAll 0 0; mstate; e=$REPLY
# rows: .. .x a b c e f
if [[ $a == 'b,e:3,5' && $b == 'b:3' && $c == ':' && $r == 1 && $r2 == 1 && $d == '.x,a,b,c,e,f:1,2,3,4,5,6' && $e == ':' && ${#__FMFV_0_marks[@]} == 0 ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c] rc $r $r2 [$d] [$e]"; fi

kt_test_start "_markAt K with K the row count (one past the last row) or -1: rc 1, nothing changed"
fv.fm._mark 0 1 b
mstate; a=$REPLY
k=${#__FMFV_0_ord[@]}
fv.fm._markAt 0 "$k" 2>/dev/null; r1=$?
fv.fm._markAt 0 -1 2>/dev/null; r2=$?
mstate
if [[ $r1 == 1 && $r2 == 1 && $REPLY == "$a" && -z ${__FMFV_0_mk[k]+x} && ${#__FMFV_0_marks[@]} == 1 ]]; then kt_test_pass "K $k"
else kt_test_fail "rc $r1 $r2 [$a] [$REPLY] mk [${!__FMFV_0_mk[*]}] marks [${!__FMFV_0_marks[*]}]"; fi

kt_test_start "_load starts fresh: no marks, the focus on row 0"
fv.fm._mark 0 1 a
__FV_FM_FOC[0]=4 __FV_FM_TOP[0]=2
fv.fm._load 0 "$TMP/mk"; mstate
if [[ $REPLY == ':' && ${#__FMFV_0_marks[@]} == 0 && ${__FV_FM_FOC[0]} == 0 && ${__FV_FM_TOP[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY] foc ${__FV_FM_FOC[0]} top ${__FV_FM_TOP[0]}"; fi

kt_test_section "008: focus by name"
spec=()
for (( i = 1; i <= 30; i++ )); do printf -v n 'f%02d' "$i"; printf -v s '%*s' $(( 31 - i )) ''; spec+=("f:$n=$s"); done
fmt_tree "$TMP/fo" "${spec[@]}" f:.h >/dev/null
reset
fv.fm._load 0 "$TMP/fo"
# name order: .. .h f01 … f30 (f10 on row 11); by size: .. .h f30 f29 … f01 (f10 on row 22)
__FV_FM_FOC[0]=11 __FV_FM_TOP[0]=8
fv.fm._set 0 sort size; a="${__FV_FM_FOC[0]} ${__FV_FM_TOP[0]} ${__FMFV_0_dn[__FV_FM_FOC[0]]}"
fv.fm._set 0 rev 1; b="${__FV_FM_FOC[0]} ${__FV_FM_TOP[0]} ${__FMFV_0_dn[__FV_FM_FOC[0]]}"
kt_test_start "the focused name keeps the focus across a sort and a reverse; the top row 3 above it"
if [[ $a == '22 19 f10' && $b == '10 7 f10' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

fv.fm._set 0 rev 0
fv.fm._set 0 sort name
rm -f -- "$TMP/fo/f10"
fv.fm._refresh 0; a="${__FV_FM_FOC[0]} ${__FV_FM_TOP[0]} ${__FMFV_0_dn[__FV_FM_FOC[0]]}"
__FV_FM_FOC[0]=30 __FV_FM_TOP[0]=30
rm -f -- "$TMP/fo/f30" "$TMP/fo/f29"
fv.fm._refresh 0; b="${__FV_FM_FOC[0]} ${__FV_FM_TOP[0]} ${__FMFV_0_dn[__FV_FM_FOC[0]]}"
kt_test_start "a refresh after the focused name vanished: the same row (f11 now), clamped to the last row when it was past the end"
if [[ $a == '11 8 f11' && $b == '28 28 f28' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

# rows: .. .h f01-f09 f11-f28: f15 on row 15
fv.fm._focus 0 f15
__FV_FM_TOP[0]=12
a="${__FV_FM_FOC[0]} ${__FV_FM_TOP[0]}"
: > "$TMP/fo/e1"; : > "$TMP/fo/e2"
fv.fm._refresh 0; b="${__FV_FM_FOC[0]} ${__FV_FM_TOP[0]} ${__FMFV_0_dn[__FV_FM_FOC[0]]}"
rm -f -- "$TMP/fo/e1" "$TMP/fo/e2"
fv.fm._refresh 0
kt_test_start "a refresh with two new names above the focused one: the focus follows its name two rows down, the top row 3 above it"
if [[ $a == '15 12' && $b == '17 14 f15' ]]; then kt_test_pass ok; else kt_test_fail "[$a] -> [$b]"; fi

__FV_FM_FOC[0]=1 __FV_FM_TOP[0]=0
fv.fm._set 0 hid 0; a="${__FV_FM_FOC[0]} ${__FMFV_0_dn[__FV_FM_FOC[0]]}"
fv.fm._focus 0 f05; r1=$?; b=${__FV_FM_FOC[0]}
fv.fm._focus 0 nosuch; r2=$?; c=${__FV_FM_FOC[0]}
fv.fm._find 0 f05; r3=$? d=$RESULT
fv.fm._find 0 .h; r4=$? e=$RESULT
kt_test_start "the focused dot name filtered out: the same row; _focus / _find by name (rc 1 and -1 for a name not shown)"
if [[ $a == '1 f01' && $r1 == 0 && $b == 5 && $r2 == 1 && $c == 5 && $r3 == 0 && $d == 5 && $r4 == 1 && $e == -1 ]]; then kt_test_pass ok
else kt_test_fail "[$a] $r1 [$b] $r2 [$c] $r3 [$d] $r4 [$e]"; fi

kt_test_section "008: names that are patterns, options or code"
# (in $TMP: a `$(touch PWN)` that ran would leave PWN here or in sp)
HERE=$PWD
cd "$TMP" || exit 1
mkdir -p "$TMP/sp"
SP=() miss=''
for n in '@' '*' ']' 'a]b' '[' 'x[0]' 'x0' '$(touch PWN)' '-n' '-e' "q'1" 'q"2' $'t\tb' $'n\nl' '?' 'a*' 'aa' '!' '-' '=' '%s'; do
    if { : > "$TMP/sp/$n"; } 2>/dev/null && [[ -f $TMP/sp/$n ]]; then SP+=("$n"); else miss+=" $(printf '%q' "$n")"; fi
done
reset
fv.fm._load 0 "$TMP/sp"
bad=''
for n in "${SP[@]}"; do
    fv.fm._find 0 "$n" || bad+=" find($n)"
    [[ ${__FMFV_0_dn[RESULT]-} == "$n" ]] || bad+=" row($n)"
done
# every name marked but x0 and aa (`x[0]` and `a*` as patterns would match them)
MK=()
for n in "${SP[@]}"; do [[ $n == x0 || $n == aa ]] || MK+=("$n"); done
fv.fm._mark 0 1 "${MK[@]}" || bad+=" mark"
consistent || bad+=" name"
fv.fm._set 0 sort size; consistent || bad+=" size"
fv.fm._set 0 sort ext; consistent || bad+=" ext"
fv.fm._set 0 rev 1; consistent || bad+=" rev"
fv.fm._refresh 0; consistent || bad+=" refresh"
fv.fm._mark 0 0 'x[0]' 'a*'; consistent || bad+=" unmark"
k='a]b' k2='x[0]'
[[ ${__FMFV_0_marks[x0]-} != 1 && ${__FMFV_0_marks[aa]-} != 1 && ${__FMFV_0_marks["$k"]-} == 1 && ${__FMFV_0_marks["$k2"]-} != 1 ]] || bad+=" x0/aa/a]b"
for n in "${SP[@]}"; do
    fv.fm._focus 0 "$n" || bad+=" focus($n)"
    [[ ${__FMFV_0_dn[__FV_FM_FOC[0]]} == "$n" ]] || bad+=" foc($n)"
done
kt_test_start "${#SP[@]} names (${miss:+not made here:$miss; }patterns, options, code, quotes, TAB, newline): _find / _mark / _focus exact, truth == mirror across sorts, reverse, refresh; nothing ran"
if [[ -z $bad && ! -e $TMP/PWN && ! -e $TMP/sp/PWN && ${#SP[@]} -ge 15 ]]; then kt_test_pass ok; else kt_test_fail "${bad:-made ${#SP[@]}} pwn $([[ -e $TMP/PWN || -e $TMP/sp/PWN ]] && echo 1)"; fi
cd "$HERE" || exit 1

kt_test_section "008: the chunked read (§5.2)"
fmt_tree "$TMP/ch" f:c1 f:c2 f:c3 f:c4 f:c5 f:c6 f:c7 >/dev/null
eval "fm_es_$(declare -f tdirectory.entriesStat)"
NST=0 STFAIL=0
# (more than 50 calls: a read that cannot advance — failed, so it ends)
tdirectory.entriesStat() {
    NST=$(( NST + 1 ))
    if (( STFAIL && NST == STFAIL || NST > 50 )); then return 1; fi
    fm_es_tdirectory.entriesStat "$@"
}
NPOLL=0 POLLRC=1 POLLRM='' POLLSEE=''
hook() {
    NPOLL=$(( NPOLL + 1 ))
    [[ $1 == 0 ]] || POLLRC=9
    if [[ -n $POLLRM ]]; then rm -f -- "$POLLRM"; POLLRM=''; fi
    POLLSEE+=" ${#__FMFV_0_ord[@]}:${#__FMFV_0_dn[@]}:${#__FMFV_0_mk[@]}"
    return "$POLLRC"
}
reset
__FV_FM_SLICE=2 __FV_FM_POLL=hook
fv.fm._load 0 "$TMP/ch"; n=$RESULT; rows
kt_test_start "SLICE 2 over 7 entries: 4 entriesStat calls, POLL between them only (3 calls, with N), all read"
if [[ $NST == 4 && $NPOLL == 3 && $POLLRC == 1 && $n == 7 && $REPLY == '..|c1|c2|c3|c4|c5|c6|c7' && ${__FV_FM_INC[0]} == 0 ]] && aligned 0; then kt_test_pass ok
else kt_test_fail "stat $NST poll $NPOLL/$POLLRC n $n [$REPLY] inc ${__FV_FM_INC[0]}"; fi

kt_test_start "while POLL runs, _ord, _dn and _mk are empty (no row names a half-read entry); after the read c3 still marked, focused"
fv.fm._mark 0 1 c3
fv.fm._focus 0 c3
NPOLL=0 POLLSEE=''
fv.fm._refresh 0; mstate
if [[ $POLLSEE == ' 0:0:0 0:0:0 0:0:0' && $REPLY == 'c3:3' && ${__FV_FM_FOC[0]} == 3 ]]; then kt_test_pass ok; else kt_test_fail "seen [$POLLSEE] marks [$REPLY] foc ${__FV_FM_FOC[0]}"; fi
fv.fm._markAll 0 0

kt_test_start "SLICE 0 (or -2): the default (one entriesStat for 7), not a loop that never advances"
NST=0 NPOLL=0
__FV_FM_SLICE=0
fv.fm._load 0 "$TMP/ch"; n=$RESULT
a="$NST $NPOLL $n ${__FV_FM_INC[0]}"
NST=0 NPOLL=0
__FV_FM_SLICE=-2
fv.fm._load 0 "$TMP/ch"; n=$RESULT
b="$NST $NPOLL $n ${__FV_FM_INC[0]}"
__FV_FM_SLICE=2
if [[ $a == '1 0 7 0' && $b == "$a" ]]; then kt_test_pass ok; else kt_test_fail "stat poll n inc: [$a] [$b]"; fi

NST=0 NPOLL=0 POLLRC=0
fv.fm._load 0 "$TMP/ch"; n=$RESULT; rows
kt_test_start "POLL stops after the first slice: INC 1, the two entries read kept (and '..'), the arrays aligned, no kind '-' or ''"
if [[ $NST == 1 && $NPOLL == 1 && $n == 2 && $REPLY == '..|c1|c2' && ${__FV_FM_INC[0]} == 1 && ${#__FMFV_0_name[@]} == 3 && ${__FV_FM_UP[0]} == 2 ]] && aligned 0; then kt_test_pass ok
else kt_test_fail "stat $NST poll $NPOLL n $n [$REPLY] inc ${__FV_FM_INC[0]} kinds [${__FMFV_0_kind[*]}]"; fi

NST=0 NPOLL=0 POLLRC=1 POLLRM=$TMP/ch/c6
__FMFV_0_fsz=(x y) __FMFV_0_fdt=(x y)
fv.fm._refresh 0; n=$RESULT; rows
kt_test_start "an entry gone between the glob and its slice (c6) is dropped by entriesEnd: no kind '-'; _fsz / _fdt emptied"
if [[ $n == 6 && $REPLY == '..|c1|c2|c3|c4|c5|c7' && ${__FV_FM_INC[0]} == 0 && ${#__FMFV_0_fsz[@]} == 0 && ${#__FMFV_0_fdt[@]} == 0 ]] && aligned 0; then kt_test_pass ok
else kt_test_fail "n $n [$REPLY] kinds [${__FMFV_0_kind[*]}] fsz ${#__FMFV_0_fsz[@]}"; fi

NST=0 STFAIL=2
fv.fm._refresh 0; n=$RESULT; rows
STFAIL=0
kt_test_start "a failing entriesStat (the second slice): INC 1, the first slice kept, no kind ''"
if [[ $n == 2 && $REPLY == '..|c1|c2' && ${__FV_FM_INC[0]} == 1 ]] && aligned 0; then kt_test_pass ok; else kt_test_fail "n $n [$REPLY] inc ${__FV_FM_INC[0]} kinds [${__FMFV_0_kind[*]}]"; fi

kt_test_start "the default POLL outside an application never stops (SLICE 2: all 6 read)"
reset
__FV_FM_SLICE=2
fv.fm._pollEsc 0; r=$?
fv.fm._load 0 "$TMP/ch"; n=$RESULT
if [[ $r == 1 && $n == 6 && ${__FV_FM_INC[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $r n $n inc ${__FV_FM_INC[0]}"; fi
reset

kt_test_start "headless kfm, SLICE 2, keys Esc F10: the left panel's read stops (Esc taken), the right one's reads all (F10 left for the app: rc 0)"
fm_keys "$TMP/escf10.keys" raw:$'\e[27u' f10
fm_run __FV_FM_SLICE=2 -- --fv-keys "$TMP/escf10.keys" "$TMP/ch"
fm_left 1; a=$REPLY; fm_left 3; b=$REPLY; fm_left 4; c=$REPLY; fm_right 7; d=$REPLY
if [[ $FM_RC == 0 && -z $FM_ERR && $a == .. && $b == c2 && -z $c && $d == c7 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] [$a] [$b] [$c] [$d]"; fi

kt_test_start "the same with Ctrl+C (a key, FM-D14): the left read stops, the key taken (NCC 0: the app never sees it)"
fm_keys "$TMP/ccf10.keys" ctrlc f10
fm_run __FV_FM_SLICE=2 -- --fv-keys "$TMP/ccf10.keys" "$TMP/ch"
fm_left 1; a=$REPLY; fm_left 3; b=$REPLY; fm_left 4; c=$REPLY; fm_right 7; d=$REPLY
if [[ $FM_RC == 0 && $FM_NCC == 0 && -z $FM_ERR && $a == .. && $b == c2 && -z $c && $d == c7 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC ncc $FM_NCC err [$FM_ERR] [$a] [$b] [$c] [$d]"; fi

kt_test_start "fv.fm.main starts with the default settings (SORT REV DF HID set otherwise before it)"
__FV_FM_SORT=(size size) __FV_FM_REV=(1 1) __FV_FM_DF=(0 0) __FV_FM_HID=(0 0) __FV_FM_INC=(1 1)
fm_run -- --fv-keys "$TMP/f10.keys" "$TMP/hd"
got=''
for y in 1 2 3 4 5; do fm_left "$y"; got+="|$REPLY"; fm_right "$y"; got+=",$REPLY"; done
reset
__FV_FM_SORT=(name name) __FV_FM_REV=(0 0) __FV_FM_DF=(1 1) __FV_FM_HID=(1 1) __FV_FM_INC=(0 0)
if [[ $FM_RC == 0 && $got == '|..,..|.b,.b|d,d|.a,.a|c,c' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$got]"; fi

kt_test_section "008: a folder that cannot be listed (rc 1, the panel as it was)"
eval "fm_eb_$(declare -f tdirectory.entriesBegin)"
EBFAIL=''
tdirectory.entriesBegin() {
    if [[ -n $EBFAIL && $1 == "$EBFAIL" ]]; then return 1; fi
    fm_eb_tdirectory.entriesBegin "$@"
}
# panel 0 on ch, c2 marked, c4 focused, sorted by size, reversed
prep() {
    reset
    fv.fm._load 0 "$TMP/ch"
    fv.fm._mark 0 1 c2
    fv.fm._focus 0 c4
    fv.fm._set 0 sort size
    fv.fm._set 0 rev 1
    RESULT=keep
}
prep; snap 0; s0=$REPLY
fv.fm._load 0 "$TMP/none"; r1=$?; snap 0; s1=$REPLY
prep
fmt_tree "$TMP/gone" f:g1 >/dev/null
__FV_FM_D[0]=$TMP/gone
fv.fm._refresh 0
rm -rf -- "$TMP/gone"
RESULT=keep
snap 0; s2a=$REPLY
fv.fm._refresh 0; r2=$?; snap 0; s2=$REPLY
prep
EBFAIL=$TMP/ch
fv.fm._refresh 0; r3=$?; snap 0; s3=$REPLY
fv.fm._load 0 "$TMP/ch"; r4=$?; snap 0; s4=$REPLY
EBFAIL=''
kt_test_start "_load of a missing folder, _refresh of one gone, either refused by entriesBegin: rc 1, every array, setting and RESULT as they were"
if [[ $r1$r2$r3$r4 == 1111 && $s1 == "$s0" && $s2 == "$s2a" && $s3 == "$s0" && $s4 == "$s0" ]]; then kt_test_pass ok
else kt_test_fail "rc $r1 $r2 $r3 $r4 same $([[ $s1 == "$s0" ]] && echo 1)$([[ $s2 == "$s2a" ]] && echo 1)$([[ $s3 == "$s0" ]] && echo 1)$([[ $s4 == "$s0" ]] && echo 1)"; fi

kt_test_start "a folder without its r bit, or without its x bit: rc 1, the panel as it was (SKIP where chmod cannot take them)"
fmt_tree "$TMP/nr" f:a f:b >/dev/null
fmt_tree "$TMP/nx" f:a f:b >/dev/null
chmod 300 "$TMP/nr" 2>/dev/null
chmod 600 "$TMP/nx" 2>/dev/null
if [[ ! -r $TMP/nr && ! -x $TMP/nx ]]; then
    prep; snap 0; s0=$REPLY
    fv.fm._load 0 "$TMP/nr"; r1=$?; snap 0; s1=$REPLY
    fv.fm._load 0 "$TMP/nx"; r2=$?; snap 0; s2=$REPLY
    if [[ $r1$r2 == 11 && $s1 == "$s0" && $s2 == "$s0" ]]; then kt_test_pass ok; else kt_test_fail "rc $r1 $r2 same $([[ $s1 == "$s0" ]] && echo 1)$([[ $s2 == "$s0" ]] && echo 1)"; fi
else
    kt_test_pass "SKIP: ENV chmod leaves the folders readable here (r $([[ -r $TMP/nr ]] && echo 1) x $([[ -x $TMP/nx ]] && echo 1); root or Windows ACLs)"
fi
chmod 700 "$TMP/nr" "$TMP/nx" 2>/dev/null

kt_test_start "_load N DIR 0: DIR not listed — rc 0, RESULT 0, '..' only, INC 2, no marks, focus 0"
prep
fv.fm._load 0 "$TMP/ch" 0; rc=$? n=$RESULT; rows
if [[ $rc == 0 && $n == 0 && $REPLY == .. && ${#__FMFV_0_name[@]} == 1 && ${__FV_FM_INC[0]} == 2 && ${__FV_FM_D[0]} == "$TMP/ch" \
    && ${#__FMFV_0_marks[@]} == 0 && ${__FV_FM_FOC[0]} == 0 && ${#__FMFV_0_ord[@]} == 1 ]] && aligned 0; then kt_test_pass ok
else kt_test_fail "rc $rc n $n [$REPLY] inc ${__FV_FM_INC[0]} marks ${#__FMFV_0_marks[@]}"; fi
reset

kt_test_start "a headless start on a folder entriesBegin refuses: that panel '..' only (not the listing it had), the other listed, rc 0"
# (panel 0 on another listing first: what a start that kept it would show)
fv.fm._load 0 "$TMP/up"
EBFAIL=$TMP/ch
fm_run -- --fv-keys "$TMP/f10.keys" "$TMP/ch" "$TMP/up"
EBFAIL=''
fm_left 1; a=$REPLY; fm_left 2; b=$REPLY; fm_right 1; c=$REPLY; fm_right 2; d=$REPLY
if [[ $FM_RC == 0 && -z $FM_ERR && $a == .. && -z $b && $c == .. && $d == c ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] [$a] [$b] [$c] [$d]"; fi

kt_test_log "008_Model.sh completed"
