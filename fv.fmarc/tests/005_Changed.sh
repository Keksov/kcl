#!/usr/bin/env bash
# 005_Changed.sh - the archive is changed, replaced, damaged or removed while it is
# open: when it is listed again, what stays after a failure, and that Up always
# leads out. Without a screen; the same with keys: 013_Leave.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
arcs "$TMP/a" <<'ARCS'
zinit; ze d1/d2/d3/f d=1; ze a1 d=1; zend > one
zinit; ze d1/d2/x3/f d=1; ze a2 d=1; zend > two
zinit; ze d1/f d=1; ze a3 d=1; zend > flat
zinit; ze top d=1; zend > top
echo 'some text' > text
{ th d1/ 5 '' '' 755; th d1/t 0 '' data; tend; } > tar
{ th old1 0 '' data; tend; } > tar1; { th new1 0 '' data; tend; } > tar2
ARCS
A=$TMP/a Z=$TMP/a/a.zip
JOBS=0 AFTER=''
eval "t_$(declare -f tjob.run)"
tjob.run() { local r=0; JOBS=$(( JOBS + 1 )); t_tjob.run "$@" || r=$?; eval "$AFTER"; return "$r"; }
# j WHAT WANT: the jobs since the last one
j() { is "$1" "$R, $JOBS" "$2"; JOBS=0; }

kt_test_section "005: when it is listed again"
cp "$A/one" "$Z"; opn "$Z"; rd "$P"; j "the first Read" "0 a1 d1, 1"
rd "${P}d1"; j "another folder" "0 d2, 0"
cat "$Z" >/dev/null; rd "$P"; j "only read by somebody: no" "0 a1 d1, 0"
touch -r "$Z" "$A/ref"
cat "$A/two" > "$Z"; touch -r "$A/ref" "$Z"
rd "$P"; j "other bytes, the same size, inode and time of change (touch): yes" "0 a2 d1, 1"
cp "$A/one" "$A/new"; touch -r "$Z" "$A/new"; mv -f "$A/new" "$Z"
rd "$P"; j "another file under the name, the same size and time: yes" "0 a1 d1, 1"
rd "$P" fresh; j "\`fresh\`: always" "0 a1 d1, 1"
is "one listing is kept, not the old one too" "$(compgen -v | grep -c "^__FV_FA_L[01]_${O}_name\$")" 1
# (the fraction of a second: the file is written again until both times are in one second)
# (asked of stat itself, not of the unit)
tm() { if [[ $__FV_FA_STAT == bsd ]]; then stat -L -f '%m %c %Fm %Fc' "$Z"; else stat -L -c '%Y %Z %y %z' "$Z"; fi; }
ok='' n=0
while (( n++ < 15 )); do
    cat "$A/one" > "$Z"; rd "$P"; i1=$(tm)
    cat "$A/two" > "$Z"; i2=$(tm)
    if [[ $i1 != *.*([0-9])[1-9]* ]]; then ok=none; break; fi
    read -r x1 y1 _ <<< "$i1"; read -r x2 y2 _ <<< "$i2"
    if [[ $x1 == "$x2" && $y1 == "$y2" && $i1 != "$i2" ]]; then ok=1; break; fi
done
JOBS=0
if [[ $ok == 1 ]]; then rd "$P"; j "the same size in the same second: yes" "0 a2 d1, 1"
else skip "the same size in the same second" "${ok:+the times have whole seconds here}${ok:-it took longer than a second each time}"; fi

kt_test_section "005: the identity is that of before the listing"
cat "$A/one" > "$Z"
AFTER='cat "$A/two" > "$Z"'; rd "$P"; AFTER=''; j "changed while it was listed: what was read is shown" "0 a1 d1, 1"
rd "$P"; j "... and the next Read sees the change" "0 a2 d1, 1"
rd "$P"; j "... once" "0 a2 d1, 0"

kt_test_section "005: how a file is told"
is "a form of stat was found" "$([[ $__FV_FA_STAT == gnu || $__FV_FA_STAT == bsd ]] && echo yes)" yes
real=$(type -P stat) keep=$__FV_FA_STAT
mkdir -p "$TMP/bin"
if [[ $keep == gnu ]]; then
    # (a stat of BSD: no -c, the times by %Fm and %Fc)
    printf '#!/bin/sh\necho "$2" >> "%s"\n[ "$2" = -f ] || exit 1\nexec "%s" -L -c "%%d %%i %%s %%Y.5 %%Z.5" "$4" "$5"\n' "$TMP/asked" "$real" > "$TMP/bin/stat"; chmod +x "$TMP/bin/stat"
    __FV_FA_STAT=''; r=$( PATH=$TMP/bin:$PATH; hash -r; opn "$Z"; rd "$P"; rd "$P"; rd "${P}d1"; echo "$R $__FV_FA_STAT $JOBS $(tr '\n' ' ' < "$TMP/asked")" )
    is "that of BSD, probed once" "$r" "0 d2 bsd 1 -c -f -f -f "
else skip "that of BSD, probed" "it is BSD's here"; fi
printf '#!/bin/sh\necho no\nexit 0\n' > "$TMP/bin/stat"; chmod +x "$TMP/bin/stat"
__FV_FA_STAT=''; r=$( PATH=$TMP/bin:$PATH; hash -r; opn "$Z"; rd "$P"; rd "$P"; rd "${P}d1"; echo "$R $__FV_FA_STAT $JOBS" )
is "none that can be used: listed at every Read" "$r" "0 d2 none 3"
__FV_FA_STAT=$keep JOBS=0

kt_test_section "005: the folder is gone, or the archive is another"
cat "$A/one" > "$Z"; rd "${P}d1/d2/d3"; j "three folders deep" "0 f, 1"
cat "$A/two" > "$Z"; rd "${P}d1/d2/d3" fresh; j "the deepest is gone: a reason" "1 this folder is not in the archive, 1"
c Up "${P}d1/d2/d3"; is "... Up: the one above it" "$R" "0 @/a/a.zip//d1/d2~d3"
cat "$A/flat" > "$Z"; rd "${P}d1/d2/d3" fresh; JOBS=0
c Up "${P}d1/d2/d3"; is "two are gone: the nearest that is there, by the new listing" "$R" "0 @/a/a.zip//d1~d2"
cat "$A/top" > "$Z"; rd "${P}d1/d2/d3" fresh; JOBS=0
c Up "${P}d1/d2/d3"; is "all are gone: the top" "$R" "0 @/a/a.zip//~d1"
c Up "${P}d1"; is "... from the first one too" "$R" "0 @/a/a.zip//~d1"
left "$O"; is "no array of Up's own is left" "$(grep -c '__FV_FA_T' <<< "$R")" 0
cat "$A/one" > "$Z"; rd "${P}d1/d2/d3"; cat "$A/two" > "$Z"
c Up "${P}d1/d2/d3"; r=$R; rd "${P}d1/d2"; is "changed without a Read: Up by the old listing, Read by the new" "$r|$R" "0 @/a/a.zip//d1/d2~d3|0 x3"
if ktool.gnu tar; then
    cat "$A/tar" > "$Z"; rd "${P}d1"; is "a tar in its place, still called .zip" "$R" "0 t"
    c Up "${P}d1"; is "... Up" "$R" "0 @/a/a.zip//~d1"
    cat "$A/one" > "$A/k.tar"; O1=$O P1=$P; opn "$A/k.tar"; rd "$P"; r=$R; cat "$A/text" > "$A/k.tar"; rd "$P"
    is "a zip called .tar, then a text: the reason names the kind of now" "$r|$R" "0 a1 d1|1 it cannot be read as a tar archive"
    c Close; O=$O1 P=$P1
fi

kt_test_section "005: it cannot be read any more"
cat "$A/one" > "$Z"; rd "${P}d1/d2"; JOBS=0
cat "$A/text" > "$Z"; rd "${P}d1/d2" fresh; WHY='1 not an archive that is known here'; j "a text: the reason" "$WHY, 0"
c Enter "${P}d1/d2" d3; is "... the rows are the old ones, and Enter knows them" "$R" "0 @/a/a.zip//d1/d2/d3"
rd "${P}d1/d2/d3"; is "... but they cannot be read" "$R" "$WHY"
c Up "${P}d1/d2"; is "... Up leads out with the reason, from below" "$R" "$WHY~a.zip"
c Up "$P"; is "... and from the top" "$R" "$WHY~a.zip"
cat "$A/one" > "$Z"; rd "${P}d1/d2"; r=$R; c Up "${P}d1/d2"; is "whole again: Read clears it" "$r|$R" "0 d3|0 @/a/a.zip//d1~d2"
rm -f "$Z"; WHY='1 the archive is not there'
c Up "${P}d1/d2"; is "removed: Up leads out at once" "$R" "$WHY~a.zip"
rd "${P}d1/d2" fresh; is "... Read" "$R" "$WHY"
mkdir "$Z"; c Up "${P}d1/d2"; is "a folder in its place" "$R" "1 it is no regular file~a.zip"; rmdir "$Z"
cat "$A/one" > "$Z"; rd "$P"; is "there again" "$R" "0 a1 d1"

kt_test_section "005: a job that is cancelled"
JOBS=0 AFTER='tjob.cancel'; rd "${P}d1" fresh; AFTER=''; j "Read says no" "1 it was cancelled, 1"
c Up "${P}d1"; is "... that is no fault of the archive: Up goes up" "$R" "0 @/a/a.zip//~d1"
c Enter "$P" d1; is "... the folder of before is kept" "$R" "0 @/a/a.zip//d1"
c Up "${P}d1/d2"; r=$R; JOBS=0; rd "${P}d1"; j "... and the whole listing" "0 d2, 0"
is "... Up goes by it" "$r" "0 @/a/a.zip//d1~d2"
cat "$A/two" > "$Z"; JOBS=0 AFTER='tjob.cancel'; rd "$P"; AFTER=''; JOBS=0; rd "$P"; j "... the next Read lists again" "0 a2 d1, 1"
cat "$A/text" > "$Z"; rd "$P"; cat "$A/two" > "$Z"; AFTER='tjob.cancel'; rd "$P"; AFTER=''
c Up "$P"; is "after a failure a cancel clears nothing" "$R" "1 not an archive that is known here~a.zip"
rd "$P"
cat "$A/one" > "$Z"; rd "${P}d1/d2" fresh; cat "$A/two" > "$Z"; AFTER='tjob.cancel'; rd "${P}d1"; AFTER=''
c Up "${P}d1/d2"; is "another archive that was not listed to the end: Up leads out, no word" "$R" "1~a.zip"
rd "${P}d1/d2"; r=$R; c Up "${P}d1/d2"; is "... until it was listed" "$r|$R" "0 x3|0 @/a/a.zip//d1~d2"
AFTER='tjob.cancel'; rd "${P}d1/d2" fresh; AFTER=''; c Up "${P}d1/d2"; is "... the same archive, listed again and not to the end: up" "$R" "0 @/a/a.zip//d1~d2"
rd "$P"

kt_test_section "005: two objects on one archive"
O1=$O; opn "$Z"; O2=$O; rd "${P}d1"
cat "$A/one" > "$Z"; JOBS=0; rd "$P"; r=$R; O=$O1; rd "$P"; j "each lists for itself" "0 a1 d1, 2"
c Close; O=$O2; c Up "${P}d1"; is "one closed: the other goes on" "$r|$R" "0 a1 d1|0 @/a/a.zip//~d1"
c Close; left; is "nothing is left, no job and no folder of one" "$R" ''
if lns "$A/one" "$A/l.zip"; then
    opn "$A/l.zip"; r=$R; rd "$P"; r+="|$R"; rm "$A/l.zip"; lns "$A/two" "$A/l.zip"; rd "$P"
    is "a link: its own name; turned to another file: the new content" "$r|$R" "0 @/a/l.zip//~@/a|0 a1 d1|0 a2 d1"
else skip "a link" "none can be made here"; fi
kt_test_log "005_Changed.sh completed"
