#!/usr/bin/env bash
# 024_RuntimePath.sh - tpath.getRuntimePath: a path in the form whose `..` is
# physical on the Windows runtimes.
#   * the test folder as /c or /cygdrive/c, /proc/cygdrive/c, C:/, c:/, C:\ is
#     one path; elsewhere PATH as it is;
#   * the real mount table: read once, the cygdrive prefix, the drives;
#   * a made-up table: the longest mount point by whole components, case kept,
#     escaped blanks, UNC sources, `..` above the start or into another mount
#     refused; a mount with posix=0 in any letter case, the others in their own;
#   * `//`, the root of the network, is not `/`; the Windows forms `\x`, `\\?\` and
#     `\\.\` refused. The spelling needs no Windows: with OSTYPE set as there it runs on
#     every system, but for the paths below a drive (/proc/cygdrive/x);
#   * an unreadable table: a POSIX path cannot be placed, isInside says rc 3;
#   * the drive letter under a Turkish locale, the table under a readonly
#     LC_ALL, the caller's nocasematch.
# (Moved from kfm's 019_Paths.sh; kfm's jail and its other checks stay there.)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../../ktests/ktest.sh"

kt_test_init "RuntimePath" "$SCRIPT_DIR" "$@"

UNIT="$(cd "$SCRIPT_DIR/.." && pwd)/tpath.sh"
source "$UNIT"

TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
cd -- "$TMP" || exit 1
mkdir -p k/sub j/d
WIN=0 WC=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
if (( WIN )) && type -P cygpath >/dev/null; then WC=1; fi
SKW="SKIP: ENV not a Windows runtime ($OSTYPE)"

GOT=''
# chk PATH... - GOT += "RC:RESULT;" of getRuntimePath for each
chk() { local p r; for p; do r=0; RESULT=__unset__; tpath.getRuntimePath "$p" >/dev/null 2>&1 || r=$?; GOT+="$r:$RESULT;"; done; }
want() { if [[ $GOT == "$1" ]]; then kt_test_pass ok; else kt_test_fail "got [$GOT] want [$1]"; fi; GOT=''; }
# unread [TABLE] - the mount table not read yet, TABLE its path
unread() { __TPATH_MTAB=${1:-/proc/mounts} __TPATH_MOK=''; }

kt_test_section "024: spellings"
kt_test_start "the test folder in every spelling is one path /proc/cygdrive/x/… (a trailing '\\' kept as '/', a relative path from \$PWD); elsewhere PATH as it is"
if (( WC )); then
    m=$(cygpath -m "$TMP") w=$(cygpath -w "$TMP") l=''
    l=${m:0:1} l=${l,}
    if [[ /cygdrive/$l -ef /proc/cygdrive/$l ]]; then dps=/cygdrive; else dps=''; fi
    SP=("$TMP" "$dps/$l${m:2}" "$dps/${l^}${m:2}" "/proc/cygdrive/$l${m:2}" "$m" "$l${m:1}" "$w")
    W=/proc/cygdrive/$l${m:2} E=''
    for P in "${SP[@]}"; do chk "$P"; E+="0:$W;"; done
    chk "$w\\"; E+="0:$W/;"
    cd -- "$TMP/k" || exit 1
    chk 'sub\x'; E+="0:$W/k/sub/x;"
    cd -- "$TMP" || exit 1
    want "$E"
else
    W=''
    for P in 'C:\x' 'C:/x' /usr/../x 'a\b' 'C:x' /proc/cygdrive/c /a//b/./c //x; do chk "$P"; W+="0:$P;"; done
    want "$W"
fi

kt_test_start "the answer names the same folder, and taken again it is itself"
if (( WC )); then
    bad=''
    MO=(); if [[ -d /TMP ]]; then MO+=(/TMP /TMP/); fi
    for P in "${SP[@]}" / // /// /usr /usr/bin /tmp ${MO[@]+"${MO[@]}"} k k/sub/ j/../k .; do
        tpath.getRuntimePath "$P"; x=$RESULT
        [[ $x -ef $P ]] || bad+=" [$P]=[$x]"
        tpath.getRuntimePath "$x"; [[ $RESULT == "$x" ]] || bad+=" [$x]=[$RESULT]"
    done
    if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "wrong:$bad"; fi
else kt_test_pass "$SKW"; fi

kt_test_section "024: the mount table"
kt_test_start "the real table: read (MOK 1), the cygdrive prefix (/ or /cygdrive), the drives /proc/cygdrive/x; read once"
if (( WC )); then
    unread; tpath.getRuntimePath /usr
    a="$__TPATH_MOK|$__TPATH_CYP|"
    tpath.driveRoots A
    if [[ " ${__TPATH_DRV[*]} " == *" /proc/cygdrive/$l "* ]]; then a+="drive|"; fi
    __TPATH_MTAB=$TMP/no-such; tpath.getRuntimePath /usr/x; a+="$?"
    unread
    if [[ $a == "1|${dps:-/}|drive|0" ]]; then kt_test_pass "${#__TPATH_MP[@]} mounts: ${__TPATH_MP[*]}"; else kt_test_fail "$a"; fi
else kt_test_pass "$SKW"; fi

printf '%s\n' 'C:/rt / ntfs binary 1 1' 'E:/b /usr/bin ntfs binary 1 1' 'F:/u /usr ntfs binary 1 1' 'D:/x\040y /data\040z ntfs binary 1 1' \
    'C: /zz/c ntfs binary,posix=0,user,noumount,auto 1 1' '//srv/share/sub /net smbfs binary 1 1' 'none /proc proc binary 1 1' 'G:/q relpt ntfs binary 1 1' > "$TMP/mtab"
OS=$OSTYPE
if (( ! WIN )); then OSTYPE=cygwin; fi
unread "$TMP/mtab"

kt_test_start "a made-up table: the longest mount point by whole components, case kept, escaped blanks, UNC sources, the cygdrive prefix, /proc and /dev kept, '..' above the start refused"
chk /usr/bin/a /usr/binx/a /usr /usr/ / /etc/x '/data z/f' /net/a /zz /zz/ /zz/q/w /USR/bin/a /proc/x /dev/null /proc \
    /proc/cygdrive/C/w 'C:\w\v' c: C:/ 'C:x' /usr/bin/../.. /usr/bin/a/.. C:/.. //h/s/.. /usr/bin/./.. //h/s/x //h '\\h\s\x' '/usr\bin\a'
W='0:/proc/cygdrive/e/b/a;0:/proc/cygdrive/f/u/binx/a;0:/proc/cygdrive/f/u;0:/proc/cygdrive/f/u/;0:/proc/cygdrive/c/rt/;0:/proc/cygdrive/c/rt/etc/x;'
W+='0:/proc/cygdrive/d/x y/f;0://srv/share/sub/a;0:/zz;0:/zz/;0:/proc/cygdrive/c/rt/zz/q/w;'
W+='0:/proc/cygdrive/c/rt/USR/bin/a;0:/proc/x;0:/dev/null;0:/proc;0:/proc/cygdrive/c/w;0:/proc/cygdrive/c/w/v;0:/proc/cygdrive/c;0:/proc/cygdrive/c/;'
W+='1:;1:;0:/proc/cygdrive/e/b/a/..;1:;1:;1:;0://h/s/x;0://h;0://h/s/x;0:/proc/cygdrive/e/b/a;'
want "$W"

kt_test_start "… and below the cygdrive prefix, a drive that is there; a relative path from \$PWD (placed under / = C:/rt here)"
if (( WC )); then
    chk /zz/c/w /zz/C/w /zz/c /zz/c/a/../.. relpt
    GOT+="$__TPATH_MOK|$__TPATH_CYP|${#__TPATH_MP[@]}"
    want "0:/proc/cygdrive/c/w;0:/proc/cygdrive/c/w;0:/proc/cygdrive/c;1:;0:/proc/cygdrive/c/rt${TMP}/relpt;1|/zz|5"
else kt_test_pass "$SKW"; fi

kt_test_start "repeated slashes and a '.' in the middle do not hide a mount point; three slashes are one, two (the network's root) are not; a '.' at the end stays"
chk /usr//bin/a //usr /usr/./bin/a /./usr/bin ///usr//.//bin/a // /// /usr/bin/. 'C:\\w\.\v' //h//s/./x //h//s/.. //h/ //h//
want '0:/proc/cygdrive/e/b/a;0://usr;0:/proc/cygdrive/e/b/a;0:/proc/cygdrive/e/b;0:/proc/cygdrive/e/b/a;0://;0:/proc/cygdrive/c/rt/;0:/proc/cygdrive/e/b/.;0:/proc/cygdrive/c/w/v;0://h/s/x;1:;0://h/;0://h/;'

kt_test_start "'..' that leads from one mount into another, or in a /proc or /dev path: refused; one that stays in its mount is kept"
chk /usr/../data\ z/f /etc/../usr/x /etc/../usr/bin /usr/x/../bin/a /proc/x/.. /proc/../usr /dev/../x /etc/../zz '/usr\..\etc'
chk /etc/../opt/x /usr/x/../y /usr/x/.. /net/a/../b C:/a/../b /usr/bin..x/y /etc/..x
want '1:;1:;1:;1:;1:;1:;1:;1:;1:;0:/proc/cygdrive/c/rt/etc/../opt/x;0:/proc/cygdrive/f/u/x/../y;0:/proc/cygdrive/f/u/x/..;0://srv/share/sub/a/../b;0:/proc/cygdrive/c/a/../b;0:/proc/cygdrive/f/u/bin..x/y;0:/proc/cygdrive/c/rt/etc/..x;'

kt_test_start "the same answers under nocasematch, an IFS of letters and slashes, set -f, no brace expansion; '/PROC', '/ZZ' and '/DEV' are names like any other"
shopt -s nocasematch; IFS='/:cu'; set -f +B
unread "$TMP/mtab"
chk /usr/bin/a /USR/bin/a /PROC/x /DEV/x /ZZ /PROC/CYGDRIVE/c/x c:/w
shopt -u nocasematch; IFS=$' \t\n'; set +f -B
want '0:/proc/cygdrive/e/b/a;0:/proc/cygdrive/c/rt/USR/bin/a;0:/proc/cygdrive/c/rt/PROC/x;0:/proc/cygdrive/c/rt/DEV/x;0:/proc/cygdrive/c/rt/ZZ;0:/proc/cygdrive/c/rt/PROC/CYGDRIVE/c/x;0:/proc/cygdrive/c/w;'

kt_test_start "a '\\' at the start (the current drive's root to the runtime), also among three slashes and more; //?/ //./ //../ and '..' as a share: refused; any two slashes are a share's"
unread "$TMP/mtab"
chk '\bin' '\' '\\\bin' '\\/bin' '//\bin' '/\/bin' '//?/C:/w' '\\?\C:\w' '//./C:/w' //? //. //.. //../x //h/.. //h/../s/x
chk '\\' '/\h\s' '\/h/s/x' 'a\..\b'
want "1:;1:;1:;1:;1:;1:;1:;1:;1:;1:;1:;1:;1:;1:;1:;0://;0://h/s;0://h/s/x;0:/proc/cygdrive/c/rt$TMP/a/../b;"

# (posix=0: Git-bash's /tmp; `posix=01` is no such option; two mounts of one length and two cases)
printf '%s\n' 'C:/rt / ntfs binary,auto 1 1' 'E:/t /tmp ntfs binary,noacl,posix=0,usertemp 1 1' 'E:/b /bin ntfs binary,noacl,auto 1 1' \
    'E:/d /Disk/One ntfs posix=0,binary 1 1' 'E:/k /тест ntfs binary,posix=0 1 1' 'E:/o /own ntfs binary,posix=01 1 1' \
    'E:/s /same ntfs posix=0 1 1' 'F:/s /SAME ntfs binary 1 1' 'C: /zz/c ntfs binary,posix=0,user,noumount,auto 1 1' > "$TMP/mtab2"
CASES=(/tmp/x /TMP/x /Tmp /tMP/ /tmpx /TMPX/y /TMP/A/../b '/TMP\a' /BIN/x /bin/x /DISK/oNE/I /disk/On /disk /OWN/x /own/x)
WCASES='0:/proc/cygdrive/e/t/x;0:/proc/cygdrive/e/t/x;0:/proc/cygdrive/e/t;0:/proc/cygdrive/e/t/;0:/proc/cygdrive/c/rt/tmpx;0:/proc/cygdrive/c/rt/TMPX/y;'
WCASES+='0:/proc/cygdrive/e/t/A/../b;0:/proc/cygdrive/e/t/a;0:/proc/cygdrive/c/rt/BIN/x;0:/proc/cygdrive/e/b/x;0:/proc/cygdrive/e/d/I;0:/proc/cygdrive/c/rt/disk/On;0:/proc/cygdrive/c/rt/disk;'
WCASES+='0:/proc/cygdrive/c/rt/OWN/x;0:/proc/cygdrive/e/o/x;'
kt_test_start "a mount with posix=0 is found in any letter case, whole components only; one without it in its own; '..' into it or above it in another case refused"
unread "$TMP/mtab2"
chk "${CASES[@]}"; chk /TMP/.. /etc/../TMP/x /TMP/../tmp/x
want "${WCASES}1:;1:;1:;"

kt_test_start "… not sure: refused, no other place: a mount point in letters that are not ASCII and another such word, one in the path that may be an i, k or s; two mounts that differ in case"
chk /тест/x /ТЕСТ/x /Тест /папка $'/D\xc4\xb1sk/One/x' $'/dis\xe2\x84\xaa/one' $'/D\xc4\xb0SK/one' /Same/x /same/x /SAME/x
want '0:/proc/cygdrive/e/k/x;1:;1:;1:;1:;1:;1:;0:/proc/cygdrive/e/s/x;0:/proc/cygdrive/e/s/x;1:;'
kt_test_start "… and sure: another word in such letters, or such a letter beside the mount point's name"
chk /тест1 /папка1/usr /tmpж/x /тmp /disk/oneж /diskж/one /
want '0:/proc/cygdrive/c/rt/тест1;0:/proc/cygdrive/c/rt/папка1/usr;0:/proc/cygdrive/c/rt/tmpж/x;0:/proc/cygdrive/c/rt/тmp;0:/proc/cygdrive/c/rt/disk/oneж;0:/proc/cygdrive/c/rt/diskж/one;0:/proc/cygdrive/c/rt/;'

# lm SETUP - CASES in a child with SETUP
lm() {
    bash -c "$1; source '$UNIT'; OSTYPE=cygwin __TPATH_MTAB='$TMP/mtab2'; for p; do r=0; tpath.getRuntimePath \"\$p\" >/dev/null || r=\$?; printf '%s:%s;' \"\$r\" \"\$RESULT\"; done" _ "${CASES[@]}" 2>&1
}
kt_test_start "… the same in a readonly C locale, under nocasematch, set -eu, an IFS of letters"
GOT="$(lm 'export LC_ALL=C; readonly LC_ALL')$(lm 'shopt -s nocasematch; set -eu -f; IFS=timk/')"; want "$WCASES$WCASES"
kt_test_start "… and under a Turkish locale, a readonly one too (I and i are one letter in a mount point)"
out="$(LC_ALL=tr_TR.UTF-8 bash -c 'x=I; printf %s "${x,}"' 2>/dev/null)"
if [[ $out == i || -z $out ]]; then kt_test_pass "SKIP: ENV no Turkish locale here"
else GOT="$(lm 'export LC_ALL=tr_TR.UTF-8')$(lm 'export LC_ALL=tr_TR.UTF-8; readonly LC_ALL')$(lm 'export LC_ALL=tr_TR.UTF-8; shopt -s nocasematch')"; want "$WCASES$WCASES$WCASES"; fi

# lc SETUP - the answers for a drive I: and a mount in a child with SETUP
lc() { bash -c "$1; source '$UNIT'; OSTYPE=cygwin __TPATH_MTAB='$TMP/mtab'; for p in 'I:\\x' i:/x I: /proc/cygdrive/I/x /usr/bin/a '/data z/I'; do tpath.getRuntimePath \"\$p\" || echo rc\$?; printf '%s;' \"\$RESULT\"; done" 2>&1; }
W='/proc/cygdrive/i/x;/proc/cygdrive/i/x;/proc/cygdrive/i;/proc/cygdrive/i/x;/proc/cygdrive/e/b/a;/proc/cygdrive/d/x y/I;'
kt_test_start "the drive I: in a readonly C locale, and a caller's locale left as it is"
GOT=$(lc 'export LC_ALL=C; readonly LC_ALL'); want "$W"
kt_test_start "the drive I: under a Turkish locale (its lower case is not another letter)"
out="$(LC_ALL=tr_TR.UTF-8 bash -c 'x=I; printf %s "${x,}"' 2>/dev/null)"
if [[ $out == i || -z $out ]]; then kt_test_pass "SKIP: ENV no Turkish locale here"
else GOT=$(lc 'export LC_ALL=tr_TR.UTF-8'); GOT+=$(lc 'export LC_ALL=tr_TR.UTF-8; readonly LC_ALL'); want "$W$W"; fi

kt_test_start "a table with drive rows only: no mount to place a POSIX path, the prefix unused (fail closed)"
printf '%s\n' 'C: /zz/c ntfs binary 1 1' > "$TMP/mtab"
unread "$TMP/mtab"
chk /zz/c/w /usr C:/w; GOT+="$__TPATH_MOK|$__TPATH_CYP"
want '1:;1:;0:/proc/cygdrive/c/w;0|/zz'

kt_test_start "the table unreadable: a POSIX path cannot be placed, a drive path can"
unread "$TMP/no-such-mtab"
chk /usr C:/w /proc/x; GOT+="$__TPATH_MOK"
want '1:;0:/proc/cygdrive/c/w;0:/proc/x;0'
OSTYPE=$OS
unread

kt_test_start "… isInside and physicalAncestors: rc 3, path (never rc 1), DIR's and BASE's; by drive paths they answer; the drives are known"
if (( WC )); then
    unread "$TMP/no-such-mtab"
    i() { local r=0; tpath.isInside "$@" || r=$?; GOT+="$r:$RESULT;"; }
    i "$TMP/j/d" "$m/j"; i "$m/j/d" "$TMP/j"; i "$m/j/d" "$m/j"; i "$m/k" "$m/j"; i C:x "$m"; i "$m" C:x
    A=(old); r=0; tpath.physicalAncestors "$TMP" A || r=$?; GOT+="$r:$RESULT:${#A[@]};"
    tpath.driveRoots A; GOT+=$(( RESULT > 0 ))
    unread
    want '3:path;3:path;0:;1:;3:path;3:path;3:path:0;1'
else kt_test_pass "$SKW"; fi

kt_test_section "024: walks in every spelling"
# (the oracle: cygpath -m, the runtime's own answer)
under() { local a x; a=${1,,} a=${a%/} x=$(cygpath -m "$2"); x=${x,,} x=${x%/}; [[ $x == "$a" || $x == "$a"/* ]]; }
kt_test_start "isInside for /usr, /usr/bin, /tmp, '/' and the test folder in the runtime's root and in its drive's root, each BASE in four spellings"
if (( WC )); then
    R=$(cygpath -m /) R=${R%/} W=''
    rl=${R:0:1} rl=${rl,}
    for B in "$R" / "$(cygpath -w "$R")" "/proc/cygdrive/$rl${R:2}"; do
        for P in "$m/j" "$TMP/j" "$w\\j" /usr /usr/bin /tmp / "$R"; do i "$P" "$B"; if under "$R" "$P"; then W+='0:;'; else W+='1:;'; fi; done
    done
    for B in "${R:0:2}/" "${R:0:2}\\" "$dps/$rl" "/proc/cygdrive/$rl"; do
        for P in "$TMP/j" /usr /tmp / "$R" "${R:0:2}/"; do i "$P" "$B"; if under "${R:0:2}/" "$P"; then W+='0:;'; else W+='1:;'; fi; done
    done
    want "$W"
else kt_test_pass "$SKW"; fi

kt_test_start "getPhysicalPath takes a drive path; PWD stays"
if (( WC )); then
    tpath.getPhysicalPath "$m/k"; x=$RESULT; tpath.getPhysicalPath "$w\\k"
    if [[ $x == /* && $x -ef $TMP/k && $RESULT == "$x" && $PWD == "$TMP" && . -ef $TMP ]]; then kt_test_pass "$x"; else kt_test_fail "[$x] [$RESULT] PWD [$PWD]"; fi
else kt_test_pass "$SKW"; fi

kt_test_log "024_RuntimePath.sh completed"
