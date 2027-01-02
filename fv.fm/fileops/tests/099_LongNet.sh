#!/usr/bin/env bash
# 099_LongNet.sh - entries whose name is longer than the Windows runtimes' 255 bytes, in a
# folder that is reached by a network path (//localhost/C$/...). cmd's `dir` and `del` take
# no \\?\UNC\ path, so the whole names, the sizes, the links in a folder and the delete of a
# file go through Windows PowerShell there (tdirectory.entriesFull, fv.fm's __FV_FM_LGS).
# 040 has the same keys on a drive. Elsewhere, and without such a share: one SKIP.
#   * F8, F5, F6, Shift+F6 and F3 by the panel, of two rows that look alike the one meant;
#   * F8: read-only, hidden, open in a program (stays, told, still read-only), deep down, odd names;
#     a folder `X.` beside `X`: refused, as source and as target, on a drive too; a share that cannot
#     be reached any more is not a delete;
#   * links: refused; a folder with one in it is moved without it, and its source stays, also when
#     PowerShell does not run;
#   * a source written to meanwhile stays; a copy and a move to a network path, and from one share
#     to another of the same volume, where `move` would copy.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_longlib.sh"

O=''
if ln_windows && fresh; then
    W=$(cygpath -w "$S")
    O=${W/:/$}; O=//localhost/${O//\\//}
    # (the same folder, not one of that name somewhere else)
    if [[ $(cat "$O/short" 2>/dev/null) != 0123456789 ]]; then O=''; fi
fi
if [[ -z $O ]]; then
    kt_test_start "names longer than 255 bytes on a network path"; kt_test_pass "SKIP: ENV not a Windows runtime, or no //localhost/C\$ here"
else
fmt_jail "$TMP/lo"
NOT='not deleted: Windows could not do it (open in a program, no right to it, or no room?)'
DOT='its name is too long, and it or a folder in its path (or in that of the target) ends in a dot or a space'
LNK='a link, and its name is too long'

kt_test_section "099: by the panel"
DS=$O
do_ down down down down f8 raw:y
yes "F8: of two that look alike that one; the question shows the whole name" "D#90/ e/ a#90:5 short:10 #85:3||Delete a${LN_90}2?|" "$R|$ERR_$MSG|$ASK"
fresh; do_ down down down down f5 enter
yes "F5: that one of the two" "$all|a2#90:7|" "$R|$U|$ERR_$MSG"
do_ down f6 enter
tree "$T"
yes "F6 on a folder, to a drive: all of it is there, the source gone" "e/ a#90:5 a2#90:7 short:10 #85:3|D#90/ a2#90:7||3 3 31 0" "$R|$U|$ERR_$MSG|$REPLY"
fresh; do_ down down down "$SF6" raw:r.txt enter
yes "Shift+F6: that one of the two" "D#90/ e/ a2#90:7 r.txt:5 short:10 #85:3|" "$R|$ERR_$MSG"
printf '#!/bin/sh\nprintf "%%s|" "${1##*/}" >> "%s"\ncat "$1" >> "%s"\n' "$TMP/pg" "$TMP/pg" > "$TMP/pager"; chmod +x "$TMP/pager"
fresh; RUNENV=("PAGER=$TMP/pager"); rm -f "$TMP/pg"
do_ down down down down f3
yes "F3 shows a copy of the right file" "long-name|1234567|" "$(cat "$TMP/pg" 2>/dev/null)|$ERR_$MSG"
RUNENV=() DS=''

kt_test_section "099: delete"
fresh; wcmd '%SystemRoot%\System32\attrib +r +h !KA! & %SystemRoot%\System32\attrib +r !KB!' "a$LN_90" "D$LN_90\\in"
it=("$O/a$LN_90" "$O/D$LN_90" "$O/short"); kd=(f d f); fv.fm.delItems it "$O" kd; em; a=$REPLY; ls_ "$S"
yes "a read-only hidden file, a folder with a read-only file in it and an ordinary file: gone" "|e/ a2#90:7 #85:3" "$a|$REPLY"
# (held for reading: only the delete fails. A rename tells when it is held)
fresh; wcmd '%SystemRoot%\System32\attrib +r !KA!' "a$LN_90"
exec {hf}> >( cd "$S" && exec env LC_ALL=C.UTF-8 MSYS2_ARG_CONV_EXCL='*' "${SYSTEMROOT//\\//}/System32/cmd.exe" /d /c "(set /p x=) 9< a$LN_90" >/dev/null 2>&1 )
hp=$!
for (( i = 0; i < 100; i++ )); do if ! ( cd "$S" && ln_cmd ren "a$LN_90" "a$LN_90" ); then break; fi; sleep 0.1; done
yes "(a program has the file open)" 1 "$(( i < 100 ))"
it=("$O/a$LN_90"); kd=(f); fv.fm.delItems it "$O" kd; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"
exec {hf}>&-
wait "$hp" 2>/dev/null
( cd "$S" && ln_cmd del "a$LN_90" ); ls_ "$S"
yes "a read-only file open in a program: it stays, told, and is still read-only" "$NOT|$all|$all" "$a|$REPLY"
# (the whole path far over the 260 characters that Windows has without \\?\)
fresh; printf -v d '%0100d' 0; mkdir -p "$S/$d/$d/$d"; o="b %PATH% ^& !x! \$a [1] (1) it's $LN_90"
wcmd 'move !KA! !KB!' "a$LN_90" "\\\\?\\$W\\$d\\$d\\$d\\$o"; wcmd 'copy short !KA!' "\\\\?\\$W\\$d\\$d\\$d\\${o}2"
n_() { local -a L_full=(); tdirectory.entriesBegin "$1" L; tdirectory.entriesKinds L; tdirectory.entriesFull L; REPLY="${L_full[*]}"; }
n_ "$O/$d/$d/$d"; a=$REPLY
it=("$O/$d/$d/$d/$o"); kd=(f); fv.fm.delItems it "$O/$d/$d/$d" kd; em; a+="|$REPLY"; n_ "$S/$d/$d/$d"
yes "deep down, with %, ^, &, !, \$, ' and brackets in the name: that one" "$o ${o}2||${o}2" "$a|$REPLY"
# (`if exist` and \\server\share without \\?\ take `X.` for `X`)
fresh; printf 1 > "$S/t"
for i in X X.; do wcmd 'mkdir !KA! & copy t !KB!' "\\\\?\\$W\\$i" "\\\\?\\$W\\$i\\f$LN_90"; done
rm -f "$S/t"; w() { wcmd 'dir /b /a !KA! >n.txt' "\\\\?\\$W\\$1"; REPLY=$(wc -l < "$S/n.txt"); REPLY=$(( REPLY )); }
w X; a=$REPLY; w X.; a+=$REPLY
it=("$O/X./f$LN_90"); kd=(f); fv.fm.delItems it "$O/X." kd; em; a+="|$REPLY"
it=("$S/X./f$LN_90"); fv.fm.delItems it "$S/X." kd; em; a+="|$REPLY"
w X; a+="|$REPLY"; w X.; a+=$REPLY
yes "in a folder \`X.\` beside \`X\`, there and on the drive: refused, both files stay" "11|$DOT|$DOT|11" "$a"
lg "a$LN_90"; fv.fm.moveItems it "$S/X."; em; a=$REPLY; fv.fm.copyItems it "$O/X."; em; a+="|$REPLY"
w X; a+="|$REPLY"; w X.; a+=$REPLY; ls_ "$S"
yes "such a folder as the target of F6 and F5: refused, nothing comes into either" "$DOT|$DOT|11|1" "$a|$([[ $REPLY == *' a#90:5 '* ]] && echo 1)"
wcmd 'rd /s /q !KA!' "\\\\?\\$W\\X."
# patch FROM TO - the engines' sh text with FROM replaced, which must be there
sv=$__FV_FM_LGS
patch() { __FV_FM_LGS=${sv/"$1"/"$2"}; if [[ $__FV_FM_LGS == "$sv" ]]; then yes "(patched: $1)" 1 0; fi; }
fresh; patch 'ff|ed) zap' 'ff|ed) s="\\\\?\\UNC\\localhost\\no-such-share\\x\\a"; zap'
it=("$O/a$LN_90"); kd=(f); fv.fm.delItems it "$O" kd; __FV_FM_LGS=$sv; em; a=$REPLY
for i in "$O/a$LN_90" "$O/n$LN_90" "//localhost/no-such-share/x/a$LN_90"; do fv.fm._lgAt "$i"; a+=" $?"; done
yes "a share that cannot be reached: not told as deleted; there, gone, unknown" "$NOT 0 1 2" "$a"

kt_test_section "099: links, copies, moves"
fresh; mkdir -p "$TMP/lo/real"; echo keep > "$TMP/lo/real/f"
( cd "$S" && ln_cmd mklink /j "J$LN_90" "$(cygpath -w "$TMP/lo/real")"; ln_cmd mklink /j "D$LN_90\\sub\\j" "$(cygpath -w "$TMP/lo/real")" )
ls_ "$S"
if [[ $REPLY == *'J#90/'* ]]; then
    it=("$O/J$LN_90"); kd=(f); fv.fm.delItems it "$O" kd; em; a=$REPLY; fv.fm.moveItems it "$T"; em; a+="|$REPLY"; ls_ "$T"
    yes "a link: refused, what it leads to is there" "$LNK|$LNK||keep" "$a|$REPLY|$(<"$TMP/lo/real/f")"
    it=("$O/D$LN_90"); fv.fm.moveItems it "$T"; em; a=$REPLY; tree "$T"; a+="|$REPLY"
    wcmd 'dir !KA! >n.txt' "D$LN_90\\sub\\j\\f" && a+="|source there"
    yes "a folder with a link in it: moved without it, which is told, and the source stays" "copied without the links in it; source kept|2 3 24 0|source there" "$a"
    for i in 'exit 0;' 'exit 1;' '[;'; do
        ln_remove "$T"; mkdir "$T"; patch 'trap { exit 3 };' "$i"
        fv.fm.moveItems it "$T"; __FV_FM_LGS=$sv; em; a=$REPLY
        wcmd 'dir !KA! >n.txt' "D$LN_90\\sub\\j\\f" && a+="|source there"
        yes "... when PowerShell ends with \`$i\`: not moved, the source stays" "${NOT/deleted/moved}|source there|" "$a|$(ls -A "$T")"
    done
else kt_test_start "a link with such a name"; kt_test_pass "SKIP: ENV mklink /j made none"; fi
fresh; it=("$O/a$LN_90" "$O/D$LN_90"); fv.fm.moveItems it "$T"; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"
yes "a file and a folder moved to a drive: the source deleted" "|e/ a2#90:7 short:10 #85:3|D#90/ a#90:5" "$a|$REPLY"
fresh; it=("$O/a$LN_90"); fv.fm.moveItems it "$T" new.txt; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"
yes "a file moved so and renamed" "|D#90/ e/ a2#90:7 short:10 #85:3|new.txt:5" "$a|$REPLY"
# (the step that deletes the source, kept waiting until an empty folder has come into it)
fresh; patch 'if [ "$op" = src ]; then
' 'if [ "$op" = src ]; then KA="\"$s\\late\""; run "mkdir !KA!"
'
it=("$O/D$LN_90"); fv.fm.moveItems it "$T"; __FV_FM_LGS=$sv; em; a=$REPLY; tree "$S"
yes "a folder that got a new empty one in it after its copy: the source stays, told" "copied; source kept: it changed after that|7 5 51 0" "$a|$REPLY"
# (what that step compares, by itself: the text up to its first operation, and nothing of the rest)
fresh; mkdir -p "$TMP/lo/real" "$S/p/q"
d_() { sh -c "${sv%%'if [ "$op" = rd ]'*}"'dirs "$1"; echo " $?"' kfm x "$(dirname "$(type -P cygpath)")" "$(cygpath -u "$SYSTEMROOT")/System32" "\\\\?\\UNC\\localhost\\${W/:/$}\\$1"; }
a=$(d_ p); b=$(d_ p); ( cd "$S/p" && ln_cmd mklink /j late "$(cygpath -w "$TMP/lo/real")" ); c=$(d_ p); e=$(d_ nothing)
yes "a folder's list: the same twice, another one with a link in it, none for a folder that is not there" "1 41|1|1 40| 3" \
    "${a:+1} ${a##* }|$([[ $a == "$b" ]] && echo 1)|$([[ ${a% *} != "${c% *}" ]] && echo 1) ${c##* }|$e"
( cd "$S/p" && ln_cmd rd late )
# (one volume by two names: no rename goes from one to the other, `move` would copy to the name in T)
P=//127.0.0.1/${O#//localhost/}; P=${P%/s}/t
if [[ -d $P ]]; then
    fresh; it=("$O/a$LN_90" "$O/D$LN_90"); patch 'then put "$s" "$t"; exit; fi' 'then exit 19; fi'
    fv.fm.moveItems it "$P"; __FV_FM_LGS=$sv; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"; a+="|$REPLY"; tree "$T"
    yes "from one share to another of the same volume: by the staging folder, not by \`move\`" "|e/ a2#90:7 short:10 #85:3|D#90/ a#90:5|3 3 29 0" "$a|$REPLY"
else kt_test_start "to another share"; kt_test_pass "SKIP: ENV no //127.0.0.1/C\$ here"; fi
fresh; P=${O%/s}/t; lg "a$LN_90" "D$LN_90"; fv.fm.copyItems it "$P"; em; a=$REPLY; ls_ "$T"; a+="|$REPLY"
lg "a${LN_90}2"; fv.fm.moveItems it "$P"; em; a+="|$REPLY"; ls_ "$T"; a+="|$REPLY"; ls_ "$S"
yes "to a network path: a file and a folder copied, a file moved" "|D#90/ a#90:5||D#90/ a#90:5 a2#90:7|D#90/ e/ a#90:5 short:10 #85:3" "$a|$REPLY"
yes "no folder of kfm's stays" "" "$(ls -A "$S" "$T" | grep -a kfm)"
ln_remove "$S"; ln_remove "$T"
fi
ln_remove "$TMP/lo"
kt_test_log "099_LongNet.sh completed"
