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
[-]a
[-]
a\\[1\\]
b\\*\\?
e/
 f 
d//x"
for i in info bsd; do
    KCL_UNZIP=$TMP/$i/unzip; room; IN=$(cd "$IN" && pwd -P); S=(0 1 2 3 4 5 6); call pick A zip S P
    call extractJob 'a[1].zip' A P "$IN" "$TMP/u/w/l" W; is "$i: it takes the names" "$R" "0 7"
    : > $i/calls; "${W[@]}" > told 2>&1; w=$IN$'\n'${WANT/FILE/"$TMP/a[[]1].zip"}
    if [[ $i == bsd ]]; then w=${w/a\[\[\]/a\[} w=${w/$'\ne/\n'/$'\ne\n'}; fi
    is "$i: the arguments; signs of a pattern as themselves" "$(<$i/calls)" "$w"
done
KCL_UNZIP=$TMP/info/unzip; call extractJob r.zip A P "$IN" "$TMP/u/w/l" W
printf 'Archive:  r.zip\n   creating: e/  \n  inflating: a b  c          \n extracting: x: y  \n    linking: l  -> d  \nfinishing deferred symbolic links:\n  l  -> d\nreplace: no\n' > info/say
printf 'caution\r\n' > info/err; echo 1 > info/rc; r=0; "${W[@]}" > told 2> told.err || r=$?
is "a line per name; stderr; it failed" "$(( r > 0 )) $(tr '\n\r' '|<' < told) $(tr '\n\r' '|<' < told.err)" "1 e/|a b  c|x: y|l| caution|"
printf 'Archive:  r.zip\n    testing: a b      OK\n    testing: x OK     OK\n testing: y\t OK\n    testing: z   bad CRC 1\nAt least one error\n' > info/say; : > info/err; echo 2 > info/rc
call testJob r.zip W; : > info/calls; r=0; "${W[@]}" > told 2> told.err || r=$?
is "a test: what is wrong goes to stderr" "$r $(tr '\n' '|' < told) $(tr -s ' ' < told.err | tr '\n' '|')" "2 a b|x OK|y|  testing: z bad CRC 1|At least one error|"
is "... its arguments" "$(tail -n +2 info/calls | tr '\n' ' ')" "-t -P x $TMP/r.zip "
printf 'warning [x.zip]:  zipfile is empty\n' > info/say; echo 1 > info/rc; r=0; "${W[@]}" > told 2>&1 || r=$?; is "... an empty one" "$r $(<told)" "0 "
echo 2 > info/rc; r=0; "${W[@]}" > told 2>&1 || r=$?; is "... that is damaged" "$r" "2"

kt_test_section "020: listed by 7-Zip, which is not here any more"
for n in $'a\001' $'l\nf' 'b\c' $'\177'; do
    none; ent ok ok; ent "$n" "$n"; S=(0 1); call pick A zip S P; room; W=(old)
    call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; is "$(printf %q "$n")" "$R ${W[*]}" "1 the listing is one of 7-Zip, which is not here now: list it again old"
done

kt_test_section "020: the archive's name"
# path NAME WANT
path() { tarchive._zipPath "/d[1]/$1"; is "[$1]" "$REPLY" "/d[1]/$2"; }
path 'a.zip' 'a.zip'; path 'a[1].zip' 'a[[]1].zip'; path '*?[' '[*][?][[]'; path 'a\b' 'a\b'; path 'a\[1]' 'a[\\][[]1]'; path ']' ']'
unset -v KCL_UNZIP
if tool unzip "an archive with signs in its name"; then
    zinit; ze f os=3 mode=100644 d=decoy; zend > a1.zip; cp a1.zip ax.zip
    zinit; ze f os=3 mode=100644 d=right; zend > r.zip
    N=('a[1].zip' '-x.zip' 'a]' "q'q \$(id).zip"); if (( ! WIN )); then N+=('a*.zip' 'a?.zip' 'b\c.zip' 'b\[1].zip'); fi
    mkdir 'd[1]'
    for n in "${N[@]}" 'd[1]/a[1].zip'; do cp r.zip "./$n"; room; unpack "$n"; x=$R; call testJob "$n" W; r=0; "${W[@]}" > told 2>&1 || r=$?; is "[$n]" "$x $(<"$IN/f") $r" "0 whole right 0"; done
fi
kt_test_log "020_Unzip.sh completed"
