#!/usr/bin/env bash
# 023_PhysicalPath.sh - the members for physical paths on every system:
# getPhysicalPath, isInside, physicalAncestors, driveRoots, isRoot (and what
# getRuntimePath has in common with them; its spellings: 024_RuntimePath.sh).
#   * links: in the middle of the path, as DIR, as BASE, a `..` after one; on
#     the Windows runtimes a junction where no other link can be made;
#   * `/`, BASE itself, a sibling whose name starts with BASE's, a file, a
#     folder that is not there, names with a newline, a blank, `*`, a leading `-`;
#   * the step limit (`deep`), and that rc 3 is never rc 1;
#   * the caller: its working folder (also a deleted and a renamed one), PWD,
#     OLDPWD, `set -P`, CDPATH, IFS, nocasematch, `set -f`, `set -eu`, a readonly
#     LC_ALL / CDPATH / OLDPWD, REPLY, stdout in a subshell, the array's name.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../../ktests/ktest.sh"

kt_test_init "PhysicalPath" "$SCRIPT_DIR" "$@"

UNIT="$(cd "$SCRIPT_DIR/.." && pwd)/tpath.sh"
source "$UNIT"

T="$(cd "$(kt_fixture_tmpdir)" && pwd -P)"
cd -- "$T" || exit 1
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi

eq() {   # TITLE EXPECTED GOT
    kt_test_start "$1"
    if [[ $3 == "$2" ]]; then kt_test_pass ok; else kt_test_fail "[$3], expected [$2]"; fi
}
GOT=''
# c MEMBER ARG... - GOT += "RC:RESULT;", and what the call printed, if anything
c() {
    local rc=0
    RESULT=__unset__
    tpath."$@" > "$T/.out" 2>&1 || rc=$?
    GOT+="$rc:$RESULT;"
    if [[ -s $T/.out ]]; then GOT+="printed[$(<"$T/.out")]"; fi
}
# done_ TITLE EXPECTED - the assert on GOT, GOT emptied
done_() { eq "$1" "$2" "$GOT"; GOT=''; }

LINK=''
# mkl LINK TARGET - a link to the folder TARGET (absolute): native, else the
# runtime's own kind, else on the Windows runtimes a junction (no right needed)
mkl() {
    local x a b
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LINK=native; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    if env -u MSYS -u CYGWIN ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LINK=own; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    mkj "$1" "$2"
}
# mkj LINK TARGET - a junction (the Windows runtimes); rc 1: none can be made
mkj() {
    local x a b
    (( WIN )) && type -P cygpath >/dev/null || return 1
    x=$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe a=$(cygpath -w "$1") b=$(cygpath -w "$2")
    [[ -x $x && $a != *' '* && $b != *' '* ]] || return 1
    MSYS2_ARG_CONV_EXCL='*' "$x" /c "mklink /J $a $b" >/dev/null 2>&1 </dev/null
    [[ -L $1 ]] || return 1
    LINK=junction
}

# ---- fixtures ----
mkdir -p -- a/b/c/d a/bc/x o/in/deep 'odd/a b/s' 'odd/g*/s' odd/gx "odd/-/s" odd/-P/s odd/s
: > a/file
NL=$'odd/new\nline\n'
NLOK=0
if mkdir -p -- "$NL/s" 2>/dev/null && [[ -d $NL/s ]]; then NLOK=1; fi
# l/mid -> o/in (so l/mid/.. is o, by the text l), l/base -> a/b, l/up -> a/b/c
mkdir l
LOK=1
mkl "$T/l/mid" "$T/o/in" && mkl "$T/l/base" "$T/a/b" && mkl "$T/l/c" "$T/a/b/c" || LOK=0
NOLINK="SKIP: ENV no link can be made here"
JOK=0
if mkj "$T/l/j" "$T/o/in" && mkj "$T/l/jb" "$T/a/b"; then JOK=1; fi

# RT the root of the walk upward from here: on the Windows runtimes the drive's (`/` is a folder of it)
RT=/
if (( WIN )); then tpath.getRuntimePath "$T"; if [[ $RESULT == /proc/cygdrive/* ]]; then RT=${RESULT:0:16}/; fi; fi

kt_test_section "023: getPhysicalPath"
c getPhysicalPath "$T/a/b"; c getPhysicalPath a/b; c getPhysicalPath a/b/; c getPhysicalPath a/b/../bc; c getPhysicalPath .
done_ "a folder: absolute, relative, a slash at the end, '..', '.'" "0:$T/a/b;0:$T/a/b;0:$T/a/b;0:$T/a/bc;0:$T;"
c getPhysicalPath /; done_ "'/'" "0:/;"
c getPhysicalPath nope; c getPhysicalPath a/file; c getPhysicalPath a/file/..; done_ "no such folder, a file: rc 1 and ''" "1:;1:;1:;"
c getPhysicalPath ''; c getPhysicalPath; c getPhysicalPath a b; done_ "an empty argument, none, two: rc 2 and ''" "2:;2:;2:;"
if (( LOK )); then
    c getPhysicalPath l/mid; c getPhysicalPath l/mid/deep; c getPhysicalPath "$T/l/mid/.."; c getPhysicalPath l/mid/../in
    done_ "links ($LINK): as DIR, in the middle, '..' after one (physical)" "0:$T/o/in;0:$T/o/in/deep;0:$T/o;0:$T/o/in;"
else kt_test_start "links"; kt_test_pass "$NOLINK"; fi
W=''
for n in 'a b' 'g*' - -P; do c getPhysicalPath "$T/odd/$n/s"; W+="0:$T/odd/$n/s;"; done
OLDPWD=$T/o
cd "$T/odd" || exit 1
for n in 'a b' 'g*' - -P; do c getPhysicalPath "$n"; W+="0:$T/odd/$n;"; done
OLDPWD=$T/o; c getPhysicalPath -; W+="0:$T/odd/-;"
cd "$T" || exit 1
done_ "names with a blank, a '*', '-' (a folder, not OLDPWD) and a leading '-', absolute and relative" "$W"
if (( NLOK )); then c getPhysicalPath "$NL"; done_ "a newline in the name and at its end" "0:$T/$NL;"
else kt_test_start "a newline in the name"; kt_test_pass "SKIP: ENV no such name here"; fi

# where STATEMENTS... - GOT += "folder|PWD|OLDPWD or unset|" after them
where() { local f=other d; for d in "$T" "$T/a" "$T/o/in"; do if [[ . -ef $d ]]; then f=${d#"$T"}; fi; done; GOT+="[$f|$PWD|${OLDPWD-unset}]"; }
if (( LOK )); then
    cd "$T/l/mid" || exit 1; OLDPWD=$T/zz
    c getPhysicalPath "$T/a"; where
    c getPhysicalPath deep; where
    c getPhysicalPath ../../a; where
    # (`pwd`: the shell's own idea of its folder, which `cd ..` starts from, not only PWD)
    set -P; c getPhysicalPath "$T/a"; set +P; where; GOT+="$(pwd);"
    c getPhysicalPath nope; where
    cd "$T" || exit 1
    w="[/o/in|$T/l/mid|$T/zz]"
    done_ "the working folder (through a link), PWD and OLDPWD as before, under 'set -P' too; '..' of a relative DIR physical" "0:$T/a;${w}0:$T/o/in/deep;${w}0:$T/a;${w}0:$T/a;${w}$T/l/mid;1:;$w"
else kt_test_start "the working folder through a link"; kt_test_pass "$NOLINK"; fi
cd "$T/a" || exit 1
out="$(unset OLDPWD; tpath.getPhysicalPath "$T/o" >/dev/null; printf '%s %s %s' "$RESULT" "$PWD" "${OLDPWD-unset}")"
eq "... an OLDPWD that is unset stays unset" "$T/o $T/a unset" "$out"
out="$(export OLDPWD="$T/zz" CDPATH=/zz; tpath.getPhysicalPath "$T/o" >/dev/null; env | grep -E '^(OLD)?PWD=|^CDPATH=' | LC_ALL=C sort)"
eq "... and in a child's environment" "CDPATH=/zz"$'\n'"OLDPWD=$T/zz"$'\n'"PWD=$T/a" "$out"
cd "$T" || exit 1
CDPATH=$T/odd c getPhysicalPath s; CDPATH=$T/a:$T/odd c getPhysicalPath b
done_ "CDPATH is not searched" "1:;1:;"
out="$(bash -c "source '$UNIT'; cd '$T' || exit; readonly CDPATH='$T/odd'; tpath.getPhysicalPath s >/dev/null; echo \"\$? [\$RESULT]\"; tpath.getPhysicalPath a >/dev/null; echo \"\$? [\$RESULT] \$PWD\"" 2>&1)"
eq "... a readonly one neither, no message" "1 []"$'\n'"0 [$T/a] $T" "$out"
out="$(bash -c "source '$UNIT'; cd '$T' || exit; readonly OLDPWD; tpath.getPhysicalPath a/b >/dev/null; echo \"\$? [\$RESULT] \$PWD\"" 2>&1)"
[[ $out == "0 [$T/a/b] $T" || $out == "1 [] $T" ]]; eq "a readonly OLDPWD: the path or rc 1, the working folder as it was, no message" 0 "$?"

# the working folder deleted, renamed, replaced
out="$(
    mkdir gone && cd gone || exit
    if ! rmdir ../gone 2>/dev/null || [[ -d ../gone ]]; then echo SKIP; exit; fi
    p=$PWD
    tpath.getPhysicalPath "$T/a/b" >/dev/null; echo "$? $RESULT"
    if [[ $PWD == "$p" ]] && ! [[ . -ef $T/a/b ]]; then echo stays; else echo "moved to $PWD"; fi
    tpath.getPhysicalPath nope >/dev/null; echo "$? [$RESULT]"
    if (( NLOK )); then tpath.getPhysicalPath "$T/$NL" >/dev/null; [[ $RESULT == "$T/$NL" ]]; echo $?; else echo 0; fi
)" 2>/dev/null
if [[ $out == SKIP ]]; then kt_test_start "the working folder deleted"; kt_test_pass "SKIP: ENV the working folder cannot be deleted here"
else eq "the working folder deleted: the answer all the same (a newline at its end kept), the shell still in it" "0 $T/a/b"$'\n'stays$'\n'"1 []"$'\n'0 "$out"; fi
mkdir -p ren/sub
out="$(
    cd ren || exit
    if ! mv ../ren ../ren2 2>/dev/null || [[ -d ../ren ]]; then echo SKIP; exit; fi
    p=$PWD
    tpath.getPhysicalPath "$T/a/b" >/dev/null; echo "$? $RESULT"
    # (another folder of the old name: PWD names that one now)
    mkdir -p "$T/ren/sub"
    if [[ . -ef $T/ren2 ]]; then b=2; else b=1; fi
    tpath.getPhysicalPath "$T/a/b" >/dev/null; echo "$? $RESULT"
    if [[ . -ef $T/ren2 ]]; then a=2; else a=1; fi
    if [[ $a == "$b" && $PWD == "$p" ]]; then echo stays; else echo "moved: $b $a $PWD"; fi
    tpath.getPhysicalPath sub >/dev/null; echo "$?"
    if [[ $RESULT == /* && $RESULT -ef ./sub ]]; then echo it; else echo "not it: $RESULT"; fi
)" 2>/dev/null
if [[ $out == SKIP ]]; then kt_test_start "the working folder renamed"; kt_test_pass "SKIP: ENV the working folder cannot be renamed here"
else eq "the working folder renamed, another one put at its path: the shell stays in it, a relative DIR is taken from it" "0 $T/a/b"$'\n'"0 $T/a/b"$'\n'stays$'\n'0$'\n'it "$out"; fi
out="$(cd a/b && PWD=/nowhere/x; tpath.getPhysicalPath "$T/o" >/dev/null; echo "$? $RESULT $PWD"; if [[ . -ef $T/a/b ]]; then echo stays; fi)"
eq "a PWD that is not the working folder: the same" "0 $T/o /nowhere/x"$'\n'stays "$out"

kt_test_section "023: isInside"
c isInside a/b/c a/b; c isInside "$T/a/b/c/d" "$T/a"; c isInside a/b "$T"; done_ "below BASE, relative and absolute" "0:;0:;0:;"
c isInside a/b a/b; c isInside a/b/ "$T/a/b"; c isInside a/b a/b/c/..; done_ "DIR is BASE" "0:;0:;0:;"
c isInside a/bc a/b; c isInside a/bc/x a/b; c isInside a/b a/bc; done_ "a sibling with BASE's name as a prefix, and the other way: rc 1" "1:;1:;1:;"
c isInside a a/b; c isInside o a; done_ "BASE's parent, another folder: rc 1" "1:;1:;"
c isInside "$RT" "$RT"; c isInside a "$RT"; c isInside "$RT" a; c isInside / /; done_ "the root: in itself, holds every folder, lies in none" "0:;0:;1:;0:;"
c isInside // /; c isInside / //; c isInside // //; c isInside a //
if (( WIN )); then W='1:;1:;0:;1:;'; else W='0:;0:;0:;0:;'; fi
done_ "'//': the root of the network on the Windows runtimes, beside '/' (its '..' is '//..', never '///..'); '/' elsewhere" "$W"
if (( WIN )); then GOT='1:;'; else c isInside /.. a; fi
done_ "'/..' is '/'" "1:;"
c isInside a/b/../../o a; c isInside a/b/../../o/in o; c isInside a/b/.. a; done_ "'..' in the path" "1:;0:;0:;"
if (( LOK )); then
    c isInside l/mid l; c isInside l/mid/deep l; c isInside l/mid/deep o; c isInside "$T/l/mid" "$T/o/in"
    done_ "a link in the path ($LINK): where it leads counts, not where it stands" "1:;1:;0:;0:;"
    c isInside l/mid/.. o; c isInside l/mid/.. l; c isInside l/mid/../../a a; done_ "'..' after a link" "0:;1:;0:;"
    c isInside a/b/c l/base; c isInside a/b "$T/l/base/"; c isInside a/bc l/base; c isInside l/c l/base; done_ "BASE is a link to a folder" "0:;0:;1:;0:;"
    c isInside a l/mid/../../a; c isInside o l/mid/..; c isInside a l/mid/..; done_ "... and with '..' after a link" "0:;0:;1:;"
else kt_test_start "links"; kt_test_pass "$NOLINK"; fi
if (( JOK )); then
    m=$(cygpath -m "$T") w=$(cygpath -w "$T")
    W=''
    for P in "$T" "$m" "$w"; do
        c isInside "$P/l/j/deep" "$T/l"; c isInside "$P/l/j/deep" "$P/o"; c isInside "$P/l/j/.." "$T/o"; c isInside "$T/a/b/c" "$P/l/jb"; c isInside "$T/o" "$P/l/j/.."; c isInside "$T/l" "$P/l/j/.."
        W+='1:;0:;0:;0:;0:;1:;'
    done
    done_ "a junction in the path and in BASE, in every spelling (a drive path's '..' is textual to the runtime)" "$W"
else kt_test_start "a junction"; kt_test_pass "SKIP: ENV no junction here ($OSTYPE)"; fi
c isInside a/nope a; c isInside a/file a; c isInside a a/nope; c isInside a a/file; c isInside nope nope2
done_ "DIR or BASE missing or a file: rc 3, notdir" "3:notdir;3:notdir;3:notdir;3:notdir;3:notdir;"
c isInside '' a; c isInside a ''; c isInside a; c isInside; c isInside a a a; done_ "an empty argument, a wrong number: rc 2 and ''" "2:;2:;2:;2:;2:;"
__TPATH_WALK_MAX=3 c isInside a/b/c/d a; __TPATH_WALK_MAX=4 c isInside a/b/c/d a; __TPATH_WALK_MAX=3 c isInside a/b/c/d o; __TPATH_WALK_MAX=0 c isInside a a
done_ "the step limit: 3 steps for 4 levels, 4, no answer either way: rc 3, deep" "3:deep;0:;3:deep;3:deep;"
for v in '1+1' '' 'x' -1 1234567; do __TPATH_WALK_MAX=$v c isInside a/b/c/d a; done
done_ "a limit that is no number is the default" "0:;0:;0:;0:;0:;"
__TPATH_WALK_MAX=1 c isInside / /; __TPATH_WALK_MAX=1 c isInside "$RT" a; __TPATH_WALK_MAX=1 c physicalAncestors "$RT" A; GOT+=${#A[@]}
done_ "the root is reached in one step ('/..', never '//..': a share's path on the Windows runtimes)" "0:;1:;0:1;1"
cd "$T/odd" || exit 1
W=''
for n in 'a b' 'g*' - -P; do c isInside "$n/s" "$n"; c isInside "$n" "$n/s"; c isInside "$T/odd/$n/s" "$n"; c isInside gx "$n"; W+='0:;1:;0:;1:;'; done
cd "$T" || exit 1
done_ "names with a blank, a '*', '-' and a leading '-'" "$W"
if (( NLOK )); then c isInside "$NL/s" "$NL"; c isInside "$NL" "$NL/s"; c isInside "$NL/s" $'odd/new'; done_ "a name with a newline" "0:;1:;3:notdir;"
else kt_test_start "a name with a newline"; kt_test_pass "SKIP: ENV no such name here"; fi

kt_test_section "023: physicalAncestors, driveRoots"
A=(old values 'x y'); c physicalAncestors a/b/c A
r=$RESULT; bad=''
if [[ $r != "${#A[@]}" || ! ${A[0]} -ef a/b/c || ! ${A[1]} -ef a/b || ! ${A[2]} -ef a || ! ${A[3]} -ef $T ]]; then bad+=" order"; fi
x=${A[${#A[@]} - 1]}
if (( WIN )); then [[ $x -ef /proc/cygdrive/${x:15:1} || $x -ef / ]] || bad+=" root"; else [[ $x -ef / ]] || bad+=" root"; fi
for x in "${A[@]}"; do if [[ $x -ef o || $x -ef l ]]; then bad+=" [$x]"; fi; done
eq "DIR, then its ancestors up to the root, RESULT their number; the old values gone" "0:$r;" "$GOT$bad"; GOT=''
if (( LOK )); then
    c physicalAncestors l/mid/deep A; r=$RESULT; bad=''
    if [[ ! ${A[1]} -ef o/in || ! ${A[2]} -ef o || ! ${A[3]} -ef $T ]]; then bad+=" chain"; fi
    for x in "${A[@]}"; do if [[ $x -ef l ]]; then bad+=" l"; fi; done
    eq "through a link ($LINK): the folders above its target, not the one it stands in" "0:$r;" "$GOT$bad"; GOT=''
else kt_test_start "through a link"; kt_test_pass "$NOLINK"; fi
__TPATH_WALK_MAX=2 c physicalAncestors a/b/c A; GOT+="${#A[@]}"; if [[ ${A[0]} -ef a/b/c && ${A[1]} -ef a/b ]]; then GOT+=' walked'; fi
done_ "the limit reached: rc 3, deep, ARR what was walked" "3:deep;2 walked"
A=(old); c physicalAncestors nope A; GOT+="${#A[@]}"; A=(old); c physicalAncestors a/file A; GOT+="${#A[@]}"; done_ "no folder: rc 3, notdir, ARR empty" "3:notdir;03:notdir;0"
A=(old); c physicalAncestors '' A; c physicalAncestors a; c physicalAncestors; c physicalAncestors a A A; GOT+="${A[*]}"; done_ "an empty DIR, a wrong number of arguments: rc 2, ARR as it was" "2:;2:;2:;2:;old"
readonly ROA=(r); declare -A HA=([k]=v)
W=''
for n in '' 1a 'a[0]' 'x y' RESULT REPLY IFS __tp_a __tp_x __tp_out __tp_r __TPATH_DRV __kk_status ROA HA; do
    c physicalAncestors a "$n"; c driveRoots "$n"; W+='2:;2:;'
done
GOT+="${ROA[*]} ${HA[k]}"
done_ "ARR no name, one of the unit's own, a readonly one, an associative one: rc 2, nothing printed" "${W}r v"
out="$(bash -c "set -eu; source '$UNIT'; tpath.physicalAncestors '$T/a' new; echo \"\$RESULT \${#new[@]}\"; f() { local -a loc; tpath.physicalAncestors '$T/a' loc; echo \"\${#loc[@]}\"; }; f; echo \"\${loc-none}\"" 2>&1)"
n=${out%% *}
eq "ARR a name that is not there yet, a caller's local, under set -eu" "$n $n"$'\n'"$n"$'\n'none "$out"
A=(old); c driveRoots A; r=$RESULT
if (( WIN )); then
    bad=''; for x in "${A[@]}"; do [[ $x == /proc/cygdrive/[a-z] && -d $x ]] || bad+=" [$x]"; done
    if (( r < 1 )); then bad+=' none'; fi
    eq "driveRoots: /proc/cygdrive/x of each drive, RESULT their number" "0:${#A[@]};" "$GOT$bad"
else eq "driveRoots: none on this system" "0:0;0" "$GOT${#A[@]}"; fi
GOT=''
c driveRoots; c driveRoots A A; c getRuntimePath; c getRuntimePath ''; c getRuntimePath a b; done_ "a wrong number of arguments, an empty path: rc 2" "2:;2:;2:;2:;2:;"

kt_test_start "a drive that comes after the drives were looked for (Windows runtimes): driveRoots has it, a walk ends at its root, not in the runtime's '/'"
if (( WIN )); then
    __TPATH_DRV=(); c isInside "$RT" /; __TPATH_DRV=(/zz); c isInside "$T" /; w="$GOT"; GOT=''
    __TPATH_DRV=(); c isInside "$T" "$RT"
    __TPATH_DRV=(); c physicalAncestors "$RT" A; GOT+="${#A[@]};"
    __TPATH_DRV=(/zz); tpath.driveRoots A; if [[ " ${A[*]} " == *" ${RT%/} "* && " ${A[*]} " != *" /zz "* ]]; then GOT+=has; fi
    # (the runtime's root may be a drive's; the test folder may lie in it)
    W='1:;1:;'
    if [[ / -ef $RT ]]; then W='0:;0:;'; elif [[ $T/ == "$(cd / && pwd -P)"* ]] && tpath.isInside "$T" "$(cygpath -m /)"; then W='1:;0:;'; fi
    if [[ $w$GOT == "${W}0:;0:1;1;has" ]]; then kt_test_pass ok; else kt_test_fail "[$w$GOT] want [${W}0:;0:1;1;has]"; fi
    GOT=''
else kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"; fi

kt_test_section "023: isRoot"
# (`//`: 0 also where it is the network's root. kfm's 008_Model.sh had 1 for it: a root is never deleted, so 0 only refuses more)
# root OSTYPE DIR... - GOT += the rc of each
root() { local OSTYPE=$1 p; shift; for p; do tpath.isRoot "$p" && GOT+=0 || GOT+=$?; done; }
root linux-gnu / // //// /x C: C:/ //host //host/share '\' ' /'; done_ "elsewhere: slashes only" 0001111111
root cygwin / // C: C:/ c:/ C:// 1:/ C:/x C:x //host //host/ //host/share //host/share/ //host//share// //host/share/x /host/share
done_ "the Windows runtimes: a drive's and a share's root too" 0000001110000011
root msys 'C:\' '\' '\\host\share' '\\host\share\' '\\host\share\x' 'C:\x' '/\'; done_ "... '\\' counts as '/'" 0000110
root cygwin /.. . .. x /x/ 'C:/.' '//host/share/..' ' ' '*' $'/\n'; done_ "the spelling alone: no '..', no '.', no file system" 1111111111
GOT=''; c isRoot ''; c isRoot; c isRoot / /; done_ "an empty argument, a wrong number: rc 2 and ''" "2:;2:;2:;"
RESULT=keep; tpath.isRoot /; tpath.isRoot /x || :; eq "RESULT stays as it was" keep "$RESULT"

kt_test_section "023: the caller"
out="$(tpath.isInside "$T/a" "$T"; tpath.isInside "$T" "$T/a"; tpath.isInside "$T/nope" "$T"; tpath.physicalAncestors "$T/a" A; tpath.physicalAncestors "$T/nope" A
    tpath.driveRoots A; tpath.isRoot /; tpath.isRoot /x; tpath.isInside '' x; tpath.getPhysicalPath "$T/nope"; tpath.getPhysicalPath ''; tpath.getRuntimePath ''; printf .)"
eq "in a subshell the four print nothing, the two print nothing on a miss" . "$out"
out="$(tpath.getPhysicalPath "$T/a"; printf .)"; eq "... getPhysicalPath its value, once" "$T/a." "$out"
if (( ! WIN )); then out="$(tpath.getRuntimePath 'x/..\y'; printf .)"; eq "... getRuntimePath too; here PATH as it is" 'x/..\y.' "$out"; fi
REPLY=keep
c getPhysicalPath a; c getRuntimePath a; c isInside a "$T"; c physicalAncestors a A; c driveRoots A; c isRoot a
eq "REPLY is left alone" keep "$REPLY"; GOT=''
# all SETTING - the six under a setting of the caller: "rc:RESULT" each, and the setting itself
all() {
    bash -c "source '$UNIT'; cd '$T' || exit; $1
r=0; tpath.getPhysicalPath a/b || r=\$?; echo \"\$r:\$RESULT\"
r=0; tpath.getRuntimePath '$T/a' || r=\$?; echo \"\$r:\$RESULT\"
r=0; tpath.isInside a/b/c a/b || r=\$?; echo \"\$r:\$RESULT\"
r=0; tpath.isInside a/bc a/b || r=\$?; echo \"\$r:\$RESULT\"
r=0; tpath.isInside a/nope a/b || r=\$?; echo \"\$r:\$RESULT\"
r=0; tpath.physicalAncestors a/b arr || r=\$?; echo \"\$r:\$RESULT:\${#arr[@]}\"
r=0; tpath.driveRoots arr || r=\$?; echo \"\$r:\$RESULT:\${#arr[@]}\"
r=0; tpath.isRoot / || r=\$?; tpath.isRoot /x || r+=\$?; echo \"\$r\"
$2" 2>&1
}
W=$(all '' '')
kt_test_log "${W//$'\n'/ }"
eq "the plain answers (the measure of the ones below)" "0:$T/a/b 0: 1: 3:notdir 01" "$(set -- $W; echo "$1 $3 $4 $5 $8")"
eq "set -eu" "$W" "$(all 'set -eu' '')"
eq "set -eu and inherit_errexit, posix mode" "$W" "$(all 'shopt -s inherit_errexit; set -eu -o posix' '')"
eq "an IFS of slashes, colons and letters" "$W" "$(all "IFS='/:abcprot'" "[[ \$IFS == '/:abcprot' ]] || echo IFS")"
eq "nocasematch, extglob, nullglob, failglob, set -f, no brace expansion" "$W" "$(all 'shopt -s nocasematch extglob nullglob failglob; set -f +B' 'shopt -q nocasematch || echo off')"
eq "a readonly LC_ALL" "$W" "$(all 'export LC_ALL=C; readonly LC_ALL' '')"
out="$(LC_ALL=tr_TR.UTF-8 bash -c 'x=I; printf %s "${x,}"' 2>/dev/null)"
if [[ $out == i || -z $out ]]; then kt_test_start "a Turkish locale"; kt_test_pass "SKIP: ENV no Turkish locale here"
else eq "a Turkish locale" "$W" "$(all 'export LC_ALL=tr_TR.UTF-8' '')"; fi

kt_test_log "links: ${LINK:-none}, junctions $JOK, newline $NLOK"
kt_test_log "023_PhysicalPath.sh completed"
