#!/usr/bin/env bash
# GetHostile - a server that lies: a list that leads out or makes no sense, tars made by hand. Nothing is written outside of the folder, and
# nothing comes into it that is not as the list has it.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init GetHostile "$0" "$@"
source "$TRM_TESTS/trm_get.sh"
umask 022
D=$TMP/srv B=$TMP/bin
mkdir -p "$D" "$B" "$TMP/out"; echo old > "$TMP/out/x"
# (the find there prints $TMP/l1, the second time and later $TMP/l2 when there is one; the tar $TMP/tar)
printf '#!/bin/sh\nif [ -e "%s/l1.was" ] && [ -e "%s/l2" ]; then cat "%s/l2"; else cat "%s/l1"; fi; : > "%s/l1.was"\n' "$TMP" "$TMP" "$TMP" "$TMP" "$TMP" > "$B/find"
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 1"; exit ;; esac\ncat "%s/tar"\n' "$TMP" > "$B/tar"; chmod +x "$B"/*
TRemote.new r
r.Init me@host; r.Limit = 60
# row KIND SIZE NAME [INODE [TIME]]: one entry of a list; KIND f d l p. lie FILE: the list of those so far
ROWS='' NAMES='' CNT=0
row() {
    local m
    case $1 in f) m='81a4 644' ;; d) m='41ed 755' ;; l) m='a1ff 777' ;; p) m='11a4 644' ;; *) m=$1 ;; esac
    CNT=$(( CNT + 1 )) ROWS+="$m $2 ${5:-1000000000} ${4:-$CNT}"$'\n' NAMES+="$3"$'\n'
}
lie() { printf 'B %s\n%s%sE 0\n' "$CNT" "$ROWS" "$NAMES" > "$1"; ROWS='' NAMES='' CNT=0; }
on() { fs FS_PATH="$B"; r.Close; r.Connect; }
# (local tars: GNU's, and that of the BSDs where there is one)
outside() { O="$(<"$TMP/out/x") $(ls -A "$TMP/out") $(cd "$TMP" && find . -name 'evil*' ! -path './tar*' | tr '\n' ' ')$(ls -A "$TMP/to" | grep '^\.')"; }

kt_test_section "015: a list that lies"
on
# refused WHAT NAMES... - the list $TMP/l1
refused() { rm -f "$TMP/l1.was"; if [[ ${r_data[_st]} != ready ]]; then r.Connect; fi; get "$D" "${@:2}"; outside; is "$1" "$R $(ls -A "$TO")$O" "1 the list of $D on host makes no sense|away old x "; }
{ th evil 0 '' 1; tend; } > "$TMP/tar"
row f 1 =./../evil; lie "$TMP/l1"; refused "\`..\`"
row d 0 =./a; row f 1 =./a/../../evil; lie "$TMP/l1"; refused "... further in"
row d 1 =./..; row f 1 =./../evil; lie "$TMP/l1"; refused "... as a folder of the list"
row f 1 =/evil; lie "$TMP/l1"; refused "an absolute path"
row f 1 =.//evil; lie "$TMP/l1"; refused "... in disguise"
row f 1 =./; lie "$TMP/l1"; refused "no name"
row f 1 =./.; lie "$TMP/l1"; refused "a dot"
row f 1 '#2e2f2e2e2f0a'; lie "$TMP/l1"; refused "\`..\` in hex"
row f 1 '#2e2f2'; lie "$TMP/l1"; refused "no hex"
row f 1 =./evil; lie "$TMP/l1"; refused "a name that was not asked for" a
row f 1 =./a; row f 1 =./a; lie "$TMP/l1"; refused "one name twice"
row f 1 =./a/b; lie "$TMP/l1"; refused "no folder above it"
row l 1 =./a; row f 1 =./a/b; lie "$TMP/l1"; refused "a link above it"
row d 1 =./a; row d 1 =./b; row f 1 =./a/evil; lie "$TMP/l1"; refused "not folder by folder"
row f '1+x[$(echo>evil)]' =./a; lie "$TMP/l1"; refused "a size that is none"
row f 9999999999999999999 =./a; lie "$TMP/l1"; refused "one of 19 digits"
row f 1 =./a x; lie "$TMP/l1"; refused "a file number that is none"
row 'x1a4 644' 1 =./a; lie "$TMP/l1"; refused "a mode that is none"
printf 'B 2\n81a4 644 1 1 1\n=./a\nE 0\n' > "$TMP/l1"; refused "a row less than it says"
echo 'find: what' > "$TMP/l1"; refused "something else"
m=$__TRM_MAX __TRM_MAX=2; for i in 1 2 3; do row f 1 "=./$i"; done; lie "$TMP/l1"; r.Connect; get "$D"; __TRM_MAX=$m
is "more than it may have" "$R" "1 more than 2 entries: $D on host|"

# tars WHAT WANT NAMES... - $TMP/tar against $TMP/l1; WANT: reasons, `|`, files here
tars() {
    rm -f "$TMP/l1.was"; if [[ ${r_data[_st]} != ready ]]; then r.Connect; fi
    get "$D" "${@:3}"; outside
    is "$HOW: $1" "${R#0 *|}$WHYS|$(cd "$TO" && find . ! -type d | LC_ALL=C sort | tr '\n' ' ')|$O" "$2|old x "
}
hostile() {
    HOW=$1
    kt_test_section "015: a hostile tar, unpacked by $1"
    # (an `ok` in each: that the good comes is tested too, and no `cat` is taken)
    good() { th ./ok 0 '' 1; }
    row f 1 =./ok; row f 1 =./a; lie "$TMP/l1"
    { good; th ./a 0 '' 1; th ../evil 0 '' 1; th ./../../evil 0 '' 1; th "$TMP/evil" 0 '' 1; th "$TMP/out/x" 0 '' new; th a/../../evil 0 '' 1; tend; } > "$TMP/tar"
    tars "names that lead out" '|./a ./ok '
    { good; th ./a 0 '' 1; th ./evil 0 '' 1; th ./c 5 '' '' 755; th ./c/evil 0 '' 1; tend; } > "$TMP/tar"
    tars "names that nobody has asked for" '|./a ./ok '
    { good; th ./a 0 '' 22; tend; } > "$TMP/tar"; tars "another size" 'a: only a part of it came, or another file|./ok '
    { good; th ./a 0 '' ''; tend; } > "$TMP/tar"; tars "nothing in it" 'a: only a part of it came, or another file|./ok '
    { good; th ./a 0 '' 1 644 900000000; tend; } > "$TMP/tar"; tars "another time" 'a: a file of another time came|./ok '
    { good; th ./a 5 '' '' 755; tend; } > "$TMP/tar"; tars "a folder for a file" 'a: something else came|./ok '
    { good; tend; } > "$TMP/tar"; tars "one that is not in it" 'a: it has not come|./ok '
    { good; th ./a 0 '' 1; } | head -c 1100 > "$TMP/tar"; tars "cut off, and whole by the numbers of the pieces" 'a: it has not come|./ok '
    { good; th ./a 3; tend; } > "$TMP/tar"; get "$D"; is "$HOW: a device" "${WHYS%% (*}|$(ls "$TO")" "a: $(if [[ $WHYS == *'else came'* ]]; then echo something else came; else echo it has not come; fi)|ok"
    { good; th ./a 6; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; is "$HOW: a FIFO" "$(ls "$TO")" ok
    { good; th ./a 1 ../../out/x; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; outside; is "$HOW: a hard link to a file outside" "$(ls "$TO") $O" "ok old x "
    { good; th ./a 1 "$TMP/out/x"; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; outside; is "$HOW: ... by its full path" "$(ls "$TO") $O" "ok old x "
    { good; th ./a 2 ../../../out/x; th ./a 0 '' 1; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; outside; is "$HOW: a link, then a file through it" "$(cd "$TO" && find . -type l) $O" " old x "
    row f 1 =./ok; row d 1 =./d; row f 4 =./d/x; lie "$TMP/l1"
    { good; th ./d 2 "$TMP/out"; th ./d/x 0 '' new1; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; outside
    is "$HOW: a link to a folder outside for a folder, then a file through it" "$(cd "$TO" && find . -type l) $O" " old x "
    { good; th ./d 2 ../../../out; th ./d/x 0 '' new1; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; outside
    is "$HOW: ... by dots" "$(cd "$TO" && find . -type l) $O" " old x "
    { good; th ./d 5 '' '' 755; th ./d/x 0 '' new1; th ./d/evil 0 '' 1; th ./d/evil2 2 "$TMP/out"; th ./d/evil2/x 0 '' new; tend; } > "$TMP/tar"
    tars "names in a folder that the list does not have" '|./d/x ./ok '
    { good; th ./d 5 '' '' 755; th ./d/x 0 '' new; tend; } > "$TMP/tar"; tars "one of a folder that is not right is not in it" 'd: ?1 not of the size they have there: x|./ok '
    { good; th ./d 0 '' new; tend; } > "$TMP/tar"; tars "a file for a folder" 'd: 1 missing: x; 1 came as something else: the folder itself|./ok '
    if (( FOLD )); then
        row f 1 =./ok; row f 3 =./A; row f 3 =./a; row d 0 =./D; row f 1 =./D/x; row d 0 =./d; row f 1 =./d/y; lie "$TMP/l1"
        { good; th ./A 0 '' one; th ./a 0 '' two; th ./D 5 '' '' 755; th ./D/x 0 '' 1; th ./d 5 '' '' 755; th ./d/y 0 '' 1; tend; } > "$TMP/tar"
        rm -f "$TMP/l1.was"; get "$D"
        is "$HOW: two names that are one here: neither comes" "$(ls "$TO") ${Y[1]}|${Y[2]}|$(( ${#Y[3]} > 0 && ${#Y[4]} > 0 ))" "ok another entry has its name here|another entry has its name here|1"
        row f 1 =./ok; row d 0 =./d; row f 3 =./d/A; row f 3 =./d/a; lie "$TMP/l1"
        { good; th ./d 5 '' '' 755; th ./d/A 0 '' one; th ./d/a 0 '' two; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"
        is "$HOW: ... in a folder" "$(ls -A "$TO/d")|${Y[1]%%:*}" "|?2 whose names are one here"
    fi
    if (( WIN )); then
        # (`a\b`, `..\evil`)
        row f 1 '#2e2f615c62'; row f 1 '#2e2f2e2e5c6576696c'; row d 1 =./d; row f 1 '#2e2f642f2e2e5c2e2e5c6576696c'; row f 1 =./ok; lie "$TMP/l1"
        { good; th './a\b' 0 '' 1; th './..\evil' 0 '' 1; th ./d 5 '' '' 755; th './d/..\..\evil' 0 '' 1; tend; } > "$TMP/tar"; rm -f "$TMP/l1.was"; get "$D"; outside
        is "$HOW: Windows: a backslash" "$(cd "$TO" && find . | LC_ALL=C sort | tr '\n' ' ')$O|${Y[0]}|${Y[1]}|${Y[2]%%:*}" ". ./d ./ok old x |this system can have no backslash in a name|this system can have no backslash in a name|?1 with a backslash in the name, which this system cannot have"
    fi
}
mkdir "$TMP/case"; : > "$TMP/case/low"; FOLD=0; if [[ -e $TMP/case/LOW ]]; then FOLD=1; fi
if ktool.gnu tar; then hostile "GNU tar"; else skip "GNU tar" "none here"; fi
bsd=''
for x in bsdtar tar; do if [[ -z $bsd ]] && x=$(type -P "$x") && [[ $("$x" --version 2>/dev/null) == bsdtar* && $x != *[Ss]ystem32* ]]; then bsd=$x; fi; done
if [[ -n $bsd ]]; then
    tremote._tar() { __trm_k=bsd __trm_t=$bsd; }
    hostile "the tar of the BSDs"
else skip "the tar of the BSDs" "none here"; fi

kt_test_section "015: no tar"
rm "$B/find"; printf a > "$D/a"; printf b > "$D/b"; mkdir "$D/d"; on
tremote._tar() { __trm_k='' __trm_t='no GNU tar: why'; }
get "$D" a b d; is "none here: files come, one by one" "$WHYS|$(ls "$TO")" $'d: no GNU tar: why|a\nb'
unset -f tremote._tar; eval "$(sed -n '/^tremote._tar() {/,/^}/p' "${UNIT%/*}/tremote.get.sh")"
printf '#!/bin/sh\nexit 127\n' > "$B/tar"
get "$D" a b; has "a tar there that does nothing" "$R|$WHYS" "0 2||a: it has not come"
r.delete
over; is "nothing is left at the other end" "$R" ''
t_done
