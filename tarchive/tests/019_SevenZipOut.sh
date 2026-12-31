#!/usr/bin/env bash
# SevenZipOut - what only 7-Zip does when it unpacks: its call, by a script in its
# place; a part of a solid 7z, a rar, encrypted ones; testJob of a zip through each
# program, and of a 7z and a rar.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenZipOut "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1

kt_test_section "019: the call"
# (says `say`, `err` on stderr, ends with `rc`; its folder, its arguments and its list are lines of `calls`)
mkdir f; printf '7-Zip (z) 26.01 (x64) : Copyright (c)\nFormats:\n 0 C...F....  zip      zip\n' > f/i
cat > f/7z <<'SH'
#!/bin/sh
d=${0%/*}
[ "$1" = i ] && { cat "$d/i"; exit; }
{ pwd -P; printf '%s\n' "$@"; } > "$d/calls"
for a; do case $a in -i@*) cat "${a#-i@}" >> "$d/calls" ;; esac; done
cat "$d/say"; cat "$d/err" >&2
exit "$(cat "$d/rc")"
SH
chmod +x f/7z; : > f/say; : > f/err; echo 0 > f/rc
SEVEN_=$SEVEN KCL_7Z=$TMP/f/7z
A_name=(d -a 'b "c"' d/x) A_kind=(d f f f) A_size=('' 1 1 1) A_mtime=(1 1 1 1) A_mode=('' '' '' '') A_link=('' '' '' '') A_ld=('' '' '' '') A_flag=('' '' '' '') A_raw=(d/ -a 'b "c"' 'd\x')
zinit; ze x; zend > r.zip
room; IN=$(cd "$IN" && pwd -P); S=(0 1 2); call pick A zip S P
call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; is "it takes the names" "$R" "0 3"
printf 'Extracting archive: r.zip\r\n- a b\r\nT  c \n-x\n- \\d\nEverything is Ok\n' > f/say; printf 'ERROR: no\r\n' > f/err; echo 2 > f/rc
r=0; "${W[@]}" > told 2> told.err || r=$?
is "the arguments, the folder, the names as listed; no folder that something in it is asked of" "$(<f/calls)" "$IN
x
-spd
-ssc
-y
-p
-bb1
-bsp0
-scsUTF-8
-sccUTF-8
-i@$TMP/u/w/l/$(ls -A "$TMP/u/w/l")
--
$TMP/r.zip
\"-a\"
\"b \"c\"\"
\"d\\x\""
is "a line per name; its status; stderr" "$r $(tr '\n\r' '|<' < told) $(tr '\n\r' '|<' < told.err)" '2 a b| c |\d| ERROR: no|'
echo 255 > f/rc; r=0; "${W[@]}" > /dev/null 2>&1 || r=$?; is "status 255" "$r" 255
call testJob r.zip W; echo 0 > f/rc; r=0; "${W[@]}" > told 2>&1 || r=$?
is "a test" "$r $(tail -n +2 f/calls | tr '\n' ' ')" "0 t -spd -p -bb1 -bsp0 -sccUTF-8 -- $TMP/r.zip "
mkdir "f=g"; cp f/* f=g; KCL_7Z=$TMP/f=g/7z; call testJob r.zip W; r=0; "${W[@]}" > told 2> told.err || r=$?; is "it is in a folder with a = in its name" "$r $(sed 1q told)" "0 a b"
room; call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; rm -r "$IN"; r=0; "${W[@]}" > /dev/null 2>&1 || r=$?; is "DIR is gone" "$(( r > 0 ))" 1
SEVEN=$SEVEN_ IN=$TMP/u/w/in

# tst FILE: R = the status, how many lines on stdout, is there one on stderr
tst() {
    local x r=0 i=0
    call testJob "$1" W
    if [[ $R != "0 ${#W[@]}" ]]; then R="testJob: $R"; return; fi
    "${W[@]}" > told 2> told.err < /dev/null || r=$?
    while IFS= read -r x; do i=$(( i + 1 )); done < told
    R="$r $i $([[ -s told.err ]] && echo err)"
}
# bad WHAT FILE: it is not whole, and stderr says something
bad() { tst "$2"; kt_test_start "$1"; if [[ $R == [1-9]*err ]]; then kt_test_pass "$R $(grep -m 1 '[a-z]' told.err)"; else kt_test_fail "$R"; fi; }
# has FILE: the lines of the last test name it
has() { grep -Fxq -- "$1" told; echo $?; }

if tool 7z "a 7z"; then
    kt_test_section "019: a 7z"
    mkdir d; for i in 1 2 3 4; do for (( k = 0; k < 400; k++ )); do printf '%s\n' "$i$(( k * k * i ))"; done > "d/f$i"; done; mkdir d/e; : > d/0
    "${__TAR_7Z[path]}" a -ms=on s.7z d > made 2>&1 || cat made
    room; unpack s.7z d/f3 d/0 d/e; is "a part of a solid one" "$R" "0 whole whole whole"
    cmp -s d/f3 "$IN/d/f3"; is "... it is right" "$?" 0
    room; unpack s.7z; is "all of it" "$R" "0 whole"
    b64 e.7z > enc.7z; room; unpack enc.7z; is "encrypted: left out, and the folders of it" "$R ${P_why[*]}" "extractJob: 1 nothing to unpack b b e"
    tst s.7z; is "whole" "$R $(sed 's|\\|/|g' told > x; mv x told; has d/f3)" "0 ${R#* } 0"
    n=$(wc -c < s.7z); { head -c 200 s.7z; head -c 1 s.7z | LC_ALL=C tr 7 8; tail -c +202 s.7z; } > x.7z
    bad "damaged data" x.7z
    head -c $(( n - 9 )) s.7z > x.7z; bad "cut off" x.7z
    bad "an encrypted one" enc.7z
    b64 eh.7z > names.7z; bad "encrypted names" names.7z
    if call can rar extract; [[ $R != "0 "* ]]; then skip "a rar" "${R#* }"
    else
        kt_test_section "019: a rar"
        b64 5.rar > new.rar; b64 4.rar > old.rar
        tst new.rar; is "whole" "${R% *}" "0 ${R:2:1}"
        head -c 100 new.rar > x.rar; bad "cut off" x.rar
        room; unpack new.rar win.txt; is "a file" "$R $(<"$IN/win.txt")" "0 whole 12345"
        room; unpack new.rar hl; w=$R; if [[ $w == "0 whole" ]]; then w+=" $(<"$IN/hl")"; fi
        # (p7zip 15 and 16 write an empty file, and call that a success)
        if [[ $HOW == p7zip && $R == "0 size=1" ]]; then is "a hard link: the comparison tells that it is empty" "$w" "$R"
        else is "a hard link brings its first name" "$w" "0 whole data"; fi
        room; unpack old.rar; w="0 ${S[*]/*/whole}"; if [[ $HOW == p7zip ]]; then w=$R; fi
        is "an old one" "$R" "$w"
    fi
fi

for t in 7z unzip; do
    if ! tool $t "testing a zip through $t"; then continue; fi
    kt_test_section "019: testing a zip: $HOW"
    zinit; ze a os=3 mode=100644 d=12345; ze d/ os=3 mode=40755; ze 'd/b  c' os=3 mode=100644 d=123; ze 'x OK' os=3 mode=100644 d=1; zend > t.zip
    tst t.zip; is "$HOW: a whole one" "${R%% *}${R##*[0-9]}$(has a)$(sed 's|\\|/|g' told > x; mv x told; has 'd/b  c')$(has 'x OK')" "0 000"
    zinit; ze a os=3 mode=100644 d=12345 crc=7; ze b os=3 d=1; zend > x.zip; bad "$HOW: a wrong check sum" x.zip
    n=$(wc -c < t.zip); head -c $(( n - 30 )) t.zip > x.zip; bad "$HOW: cut off" x.zip
    b64 e.zip > x.zip; bad "$HOW: an encrypted one: no question, no success" x.zip
    zinit; zend > x.zip; tst x.zip; is "$HOW: an empty one is whole" "$R" "0 0 "
    mkdir -p else; printf 'rest\n' > in; call testJob t.zip W
    { ( cd else && export UNZIP=-l UNZIPOPT=-l; exec "${W[@]}" ) > out 2>&1; IFS= read -r x; } < in; is "$HOW: stdin is left alone, nothing written" "$(ls -A else) $x $(grep -c '^a$' out)" " rest 1"
done
W=(old); call testJob nope W; is "no archive" "$R ${W[*]}" "1 no regular file old"
kt_test_log "019_SevenZipOut.sh completed"
