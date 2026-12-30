#!/usr/bin/env bash
# Unzip - what only unzip needs: its patterns, by a script in its place; an archive with
# the signs of a pattern in its own name; a listing that 7-Zip has made.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Unzip "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
export KCL_7Z=/nowhere/7z

# fake DIR TEXT: an unzip that says TEXT without arguments, else its arguments are lines of DIR/calls
fake() { mkdir -p "$1"; printf '#!/bin/sh\nd=${0%%/*}\n[ $# = 0 ] && { echo "%s"; exit; }\npwd -P >> "$d/calls"; printf "%%s\\n" "$@" >> "$d/calls"\ncat "$d/say"; cat "$d/err" >&2; exit "$(cat "$d/rc")"\n' "$2" > "$1/unzip"; chmod +x "$1/unzip"; : > "$1/say"; : > "$1/err"; echo 0 > "$1/rc"; }
fake info 'UnZip 6.00 of 20 April 2009, by Info-ZIP.'
fake bsd 'Usage: unzip [-aCcfjLlnopqtuvy] [-d dir] zipfile'
# ent NAME RAW: a file, or with a / at RAW's end a folder, in A
ent() { local k=f; if [[ $2 == */ ]]; then k=d; fi; A_name+=("$1") A_raw+=("$2") A_kind+=($k) A_size+=('') A_mtime+=('') A_mode+=('') A_link+=('') A_ld+=('') A_flag+=(''); }
none() { A_name=() A_kind=() A_size=() A_mtime=() A_mode=() A_ld=() A_raw=() A_link=() A_flag=(); }

kt_test_section "020: the call"
zinit; ze x; zend > r.zip; cp r.zip 'a[1].zip'
none; ent -a -a; ent - -; ent 'a[1]' 'a[1]'; ent 'b*?' 'b*?'; ent d d/; ent e e/; ent ' f ' ' f '; ent d/x d//x
WANT="-o
-P
x
FILE
d//x
[-]a
[-]
a\\[1\\]
b\\*\\?
e/
 f "
for i in info bsd; do
    KCL_UNZIP=$TMP/$i/unzip; room; IN=$(cd "$IN" && pwd -P); S=(0 1 2 3 4 5 6); call pick A zip S P
    call extractJob 'a[1].zip' A P "$IN" "$TMP/u/w/l" W; is "$i: it takes the names" "$R" "0 7"
    : > $i/calls; "${W[@]}" > told 2>&1; w=$IN$'\n'${WANT/FILE/"$TMP/a[[]1].zip"}
    if [[ $i == bsd ]]; then w=${w/a\[\[\]/a\[} w=${w/$'\ne/\n'/$'\ne\n'}; fi
    is "$i: the arguments; signs of a pattern as themselves" "$(<$i/calls)" "$w"
done
KCL_UNZIP=$TMP/info/unzip; call extractJob r.zip A P "$IN" "$TMP/u/w/l" W
printf 'Archive:  r.zip\n   creating: e/  \n  inflating: a b  c          \n extracting: x: y  \n    linking: l  -> d  \nfinishing deferred symbolic links:\n  l  -> d\nreplace: no\n' > info/say
printf 'caution\r\n' > info/err; echo 2 > info/rc; r=0; "${W[@]}" > told 2> told.err || r=$?
is "a line per name; stderr; it failed" "$(( r > 0 )) $(tr '\n\r' '|<' < told) $(tr '\n\r' '|<' < told.err)" "1 e/|a b  c|x: y|l| caution|"
printf 'Archive:  r.zip\n    testing: a b      OK\n    testing: x OK     OK\n testing: y\t OK\n    testing: z   bad CRC 1\nAt least one error\n' > info/say; : > info/err; echo 2 > info/rc
call testJob r.zip W; : > info/calls; r=0; "${W[@]}" > told 2> told.err || r=$?
is "a test: what is wrong goes to stderr" "$r $(tr '\n' '|' < told) $(tr -s ' ' < told.err | tr '\n' '|')" "2 a b|x OK|y|  testing: z bad CRC 1|At least one error|"
is "... its arguments" "$(tail -n +2 info/calls | tr '\n' ' ')" "-t -P x $TMP/r.zip "

kt_test_section "020: its status"
# st WANT WHAT DIR STATUS LINE...: testJob, when unzip says LINEs and ends with STATUS
st() { local r=0; printf '%s\n' "${@:5}" > "$3/say"; echo "$4" > "$3/rc"; KCL_UNZIP=$TMP/$3/unzip; call testJob r.zip W; "${W[@]}" > told 2>&1 || r=$?; is "$2" "$r" "$1"; }
E='warning [x.zip]:  zipfile is empty' OK='No errors detected in compressed data of r.zip.' T='    testing: a        OK'
st 0 "an empty one" info 1 "$E"; is "... nothing is said of that" "$(<told)" ""
st 0 "... with a remark" info 1 "Archive:  x.zip" remark "$E"
st 1 "... of FreeBSD's: 1 is any error" bsd 1 "$E"
st 2 "... an error" info 2 "$E"
st 1 "a remark that says so" info 1 "Archive:  r.zip" "$E" "$T"
st 1 "... in part of a line" info 1 "Archive:  r.zip" 'zipfile is empty'
st 1 "... behind something" info 1 "Archive:  r.zip" "x$E"
st 0 "a warning, all is well" info 1 "Archive:  r.zip" "$T" "$OK"
st 1 "... said in a remark" info 1 "Archive:  r.zip" "$OK" "$T" "At least one warning-error was detected in r.zip."
st 2 "... an error all the same" info 2 "Archive:  r.zip" "$T" "$OK"
st 1 "... of FreeBSD's" bsd 1 "Archive:  r.zip" "$T" "$OK"
for i in bsd info; do
    n=$(wc -c < r.zip); head -c $(( n - 30 )) r.zip > cut.zip; printf '%s\n' "$T" "$OK" > $i/say; echo 0 > $i/rc; : > $i/calls
    KCL_UNZIP=$TMP/$i/unzip; tarchive.testJob r.zip W; r=0; "${W[@]}" > told 2>&1 || r=$?; is "a whole one, $i" "$r $(<told)" "0 a"
    : > $i/calls; W[${#W[@]} - 1]=$TMP/cut.zip; for k in "${!W[@]}"; do if [[ ${W[k]} == "$TMP/r.zip" ]]; then W[k]=$TMP/cut.zip; fi; done
    r=0; "${W[@]}" > told 2> told.err || r=$?
    if [[ $i == info ]]; then w="0 a||called"; else w="2 |unzip: the directory of the zip is not there or damaged|"; fi
    if [[ -s $i/calls ]]; then x=called; else x=''; fi
    is "... without its end, and unzip says it is well: that counts only when it is Info-ZIP's: $i" "$r $(<told)|$(<told.err)|$x" "$w"
done
: > info/say; : > info/err
# ex DIR STATUS: the status of unpacking then
ex() { KCL_UNZIP=$TMP/$1/unzip; echo "$2" > "$1/rc"; call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; R=0; "${W[@]}" > told 2>&1 || R=$(( $? > 0 )); }
ex info 1; is "unpacking: a warning" "$R" 0; ex info 2; is "... an error" "$R" 1; ex info 81; is "... another one" "$R" 1; ex bsd 1; is "... of FreeBSD's" "$R" 1; ex bsd 0; is "... none" "$R" 0

kt_test_section "020: links behind all others"
# one DIR N: unzip gets N names a call; the words of extractJob in W
few() { local i; local -a v=(); call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; for i in "${W[@]}"; do v+=("$i"); if [[ $i == -0 ]]; then v+=(-n "$1"); fi; done; W=("${v[@]}"); }
none; ent a/b/c a/b/c; ent a/b/l a/b/l; ent a/f a/f; ent a/l ./a//l; ent e e/; ent f f; ent l l; ent m/n/o/p m/n/o/p; ent z z
for i in 1 3 6; do A_kind[i]=l; done
S=("${!A_name[@]}"); P_take=("${S[@]}") P_skip=() P_why=() P_help=(); KCL_UNZIP=$TMP/info/unzip; : > info/calls; echo 0 > info/rc
few 3; "${W[@]}" > told 2>&1
is "by what is below what, in three calls" "$(grep -vFx -e -o -e -P -e x -e "$IN" -e "$TMP/r.zip" info/calls | tr '\n' ' ') $(grep -cFx "$IN" info/calls)" "m/n/o/p a/b/c a/f e/ f z a/b/l ./a//l l  3"
unset -v KCL_UNZIP
if tool unzip "through a link of the call before"; then
    for x in $'\303\211|\303\251' $'longlinkname|LONGLI~1' 'link|link2'; do
        l=${x%|*}
        zinit; ze "$l" os=3 mode=120777 d=../../out; ze "f 1" os=3 mode=100644 d=1; ze "f 2" os=3 mode=100644 d=1; ze "${x#*|}/x" os=3 mode=100644 d=evil; ze "${x#*|}/y" os=3 mode=100644 d=evil; zend > r.zip
        room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"
        call list r.zip A; S=("${!A_name[@]}"); call pick A zip S P; few 1
        # (Cygwin's own links, which need no right)
        for i in "${!W[@]}"; do case ${W[i]} in MSYS=*|CYGWIN=*) W[i]=${W[i]%%=*}=winsymlinks:sys ;; esac; done
        "${W[@]}" > told 2>&1; is "nothing outside changes: [$x]" "$(ls -A "$TMP/u/out") $(<"$TMP/u/out/x") ${#P_take[@]}" "x old ${#A_name[@]}"
    done
fi

KCL_7Z=/nowhere/7z KCL_UNZIP=$TMP/info/unzip; call can zip extract
kt_test_section "020: listed by 7-Zip, which is not here any more"
for n in $'a\001' $'l\nf' 'b\c' $'\177'; do
    none; ent ok ok; ent "$n" "$n"; S=(0 1); call pick A zip S P; room; W=(old)
    call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; is "$(printf %q "$n")" "$R ${W[*]}" "1 the listing is one of 7-Zip, which is not here now: list it again old"
done

kt_test_section "020: the archive's name"
# path NAME WANT
path() { tarchive._zipPath "/d[1]/$1"; is "[$1]" "$REPLY" "/d[1]/$2"; }
path 'a.zip' 'a.zip'; path 'a[1].zip' 'a[[]1].zip'; path '*?[' '[*][?][[]'; path 'a\b' 'a[\\]b'; tarchive._zipPath '/d/a\b'; is "no sign in it" "$REPLY" '/d/a\b'; path 'a\[1]' 'a[\\][[]1]'; path ']' ']'
unset -v KCL_UNZIP
if tool unzip "an archive with signs in its name"; then
    zinit; ze f os=3 mode=100644 d=decoy; zend > a1.zip; cp a1.zip ax.zip
    zinit; ze f os=3 mode=100644 d=right; zend > r.zip
    N=('a[1].zip' '-x.zip' 'a]' "q'q \$(id).zip"); if (( ! WIN )); then N+=('a*.zip' 'a?.zip' 'b\c.zip' 'b\[1].zip'); fi
    mkdir 'd[1]'
    if (( ! WIN )); then cp a1.zip 'd[1]/bc.zip'; N+=('d[1]/b\c.zip'); fi
    for n in "${N[@]}" 'd[1]/a[1].zip'; do cp r.zip "./$n"; room; unpack "$n"; x=$R; call testJob "$n" W; r=0; "${W[@]}" > told 2>&1 || r=$?; is "[$n]" "$x $(<"$IN/f") $r" "0 whole right 0"; done
fi
kt_test_log "020_Unzip.sh completed"
