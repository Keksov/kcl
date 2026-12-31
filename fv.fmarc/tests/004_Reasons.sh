#!/usr/bin/env bash
# 004_Reasons.sh - files that cannot be opened or read: the reason that the box
# will show, from which member it comes, and what is left behind.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
arcs "$TMP/a" <<'ARCS'
mkdir d.zip; : > empty.zip; : > empty.tar; echo 'some text' > no.zip; echo 'some text' > run.tar; echo 'some text' > t.txt
{ printf '\037\213\010'; zeros 60; } > one.gz; cp one.gz bad.tar.gz
zinit; ze docs/a d=1; ze b d=2; zend > good.zip
zinit; ze docs/a d=1; ze b d=2; ze c d=3; zend > big.zip
sz=$(wc -c < big.zip); head -c $(( sz - 30 )) big.zip > cut.zip
{ th d/ 5 '' '' 755; th d/f 0 '' data; tend; } > good.tar; head -c 1100 good.tar > cut.tar
cp good.zip x.docx; cp good.zip locked.zip; chmod 000 locked.zip
cp good.zip x.7z
printf '7z\274\257\047\034garbage and more of it, as long as a header' > bad.7z
b64 odd.7z > odd.7z; b64 eh.7z > eh.7z
ARCS
A=$TMP/a Z7=${KCL_7Z-}

kt_test_section "004: Open says no"
o() { opn "$A/$1"; is "$1: ${2#? }" "$R" "$2"; }
o none.zip '1 the archive is not there'
o d.zip '1 it is no regular file'
if mkfifo "$A/f.zip" 2>/dev/null && [[ -p $A/f.zip ]]; then o f.zip '1 it is no regular file'; else skip "a fifo" "none can be made here"; fi
o empty.zip '1 not an archive that is known here'
o no.zip '1 not an archive that is known here'
o t.txt '1 not an archive that is known here'
o one.gz '1 one compressed file, no archive'
if [[ -r $A/locked.zip ]]; then skip "a file that cannot be read" "it can here"; else o locked.zip '1 the archive is not readable'; fi
left; is "nothing is left of all these" "$R" ''
o x.docx "0 @/a/x.docx//~@/a"; rd "$P"; is "one by its content" "$R" "0 b docs"
o x.7z "0 @/a/x.7z//~@/a"; rd "$P"; is "a zip that is called .7z" "$R" "0 b docs"

kt_test_section "004: the tool that is missing"
# (a copy of the table of what was found out, for the rest of the file)
r7=$( KCL_7Z=/nowhere/7z; opn "$A/odd.7z"; echo "$R"; left "$O"; echo "$R" >| "$TMP/left" )
is "no 7-Zip: the reason of tarchive" "$r7" "1 KCL_7Z names no 7-Zip: /nowhere/7z"
is "... an Open that fails there leaves no variable" "$(<"$TMP/left")" ''
r7=$( unset KCL_7Z PROGRAMFILES; tarchive._tools() { __tar_l=(); }; __TAR_7Z=(); opn "$A/odd.7z"; echo "$R" )
is "... with the package" "$(grep -cE '^1 .*7-?z' <<< "${r7,,}")" 1
rt=$( ktool.gnu() { return 1; }; ktool.lastError() { RESULT='GNU tar is not here: install it'; }; opn "$A/good.tar"; echo "$R" )
is "no GNU tar" "${rt%%tar*}" "1 GNU "
rt=$( ktool.gnu() { return 1; }; ktool.lastError() { RESULT='GNU tar is not here: install it'; }; KCL_7Z=/nowhere/7z; opn "$A/good.zip"; rd "$P"; echo "$R" )
is "... a zip needs neither" "$rt" "0 b docs"

kt_test_section "004: Read says no"
# r_ FILE WANT - opened, not read; and the archive counts as bad: `..` leads out with the reason
r_() {
    opn "$A/$1"; r=$R; rd "$P"
    is "$1: ${2#? }" "${r%% *} $R" "0 $2"
    c Up "$P"; is "$1: Up leads out with it" "$R" "$2~$1"
    c Close; left "$O"; is "$1: nothing is left" "$R" ''
}
# (with 7-Zip it is the tool that fails, without a word)
KCL_7Z=/nowhere/7z
r_ cut.zip '1 the directory at its end is cut off or damaged'
if [[ -n $Z7 ]]; then KCL_7Z=$Z7; else unset -v KCL_7Z; fi
if tarchive.can 7z list; then r_ cut.zip '1 it cannot be read as a zip archive'; fi
if ktool.gnu tar; then
    r_ run.tar '1 it cannot be read as a tar archive'
    r_ bad.tar.gz '1 it cannot be read as a tar.gz archive'
    r_ cut.tar '1 it cannot be read as a tar archive'
    opn "$A/empty.tar"; rd "$P"; is "an empty file called .tar: an empty tar, or a reason" "$([[ $R == '0 ' || $R == '1 it cannot be read as a tar archive' ]] && echo ok || echo "$R")" ok
else skip "tars that are none" "no GNU tar"; fi
if tarchive.can 7z list; then
    r_ eh.7z '1 the names in it are encrypted'
    opn "$A/bad.7z"; rd "$P"; is "bad.7z" "$R" "1 it cannot be read as a 7z archive"
else skip "7z that cannot be read" "$RESULT"; fi

kt_test_section "004: which reason"
# (listRead's answer and the job's: the parser's own goes first)
opn "$A/good.zip"
eval "t_$(declare -f tarchive.listRead)"
W_='' L_=''
tarchive.listRead() { RESULT=$L_; return 1; }
eval "t_$(declare -f fv.fm._jwhy)"; fv.fm._jwhy() { __fvm_w=$W_; }
one() { L_=$1 W_=$2; rd "$P"; is "[$1] and Why [$2]" "$R" "1 $3"; }
one 'the names in it are encrypted' 'boom' 'the names in it are encrypted'
one 'the tool failed, status 2' '' 'it cannot be read as a zip archive'
one 'the tool failed, status 2' 'Wrong password' 'Wrong password'
one 'the tool failed, status 2' 'the tool ended with status 2' 'it cannot be read as a zip archive'
eval "$(declare -f t_tarchive.listRead | sed '1s/t_//')"
eval "$(declare -f t_fv.fm._jwhy | sed '1s/t_//')"
eval "t_$(declare -f tjob.stage)"; tjob.stage() { RESULT=''; return 1; }
rd "$P"; is "no temporary folder" "$R" "1 no temporary folder can be made"
eval "$(declare -f t_tjob.stage | sed '1s/t_//')"
rd "$P"; r=$R; c Up "$P""docs"; is "... that says nothing of the archive: the next Read is good, and so is Up" "$r|$R" "0 b docs|0 @/a/good.zip//~docs"
c Close; left "$O"; is "nothing is left" "$R" ''
kt_test_log "004_Reasons.sh completed"
