#!/usr/bin/env bash
# Test - the command of testJob: a whole tar, cut-off ones, damaged data in each
# compression, what tar says; the words.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Test "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "testing a tar"; then
cd "$TMP" || exit 1

# tst FILE: R = the status, how many lines on stdout, how many on stderr
tst() {
    local x r=0 i=0 k=0
    call testJob "$1" W
    if [[ $R != "0 ${#W[@]}" ]]; then R="testJob: $R"; return; fi
    "${W[@]}" > told 2> told.err || r=$?
    while IFS= read -r x; do i=$(( i + 1 )); done < told
    while IFS= read -r x; do k=$(( k + 1 )); done < told.err
    R="$r $i $k"
}
# bad WHAT FILE: it is not whole, and stderr says something
bad() {
    tst "$2"
    kt_test_start "$1"
    if [[ $R != "0 "* && $R != testJob* && $R != *" 0" ]]; then kt_test_pass "$R $(tail -n 1 told.err)"; else kt_test_fail "$R"; fi
}
END='tar: the archive has no end: it is cut off between two entries'

kt_test_section "017: the end of a tar"
{ th a 0 '' data; th d/ 5 '' '' 755; th $'l\nf' 0 '' "$(printf '%0900d' 0)"; } > c.tar
{ cat c.tar; tend; } > t.tar
tst t.tar; is "a whole one: a line per entry" "$R $(tr '\n' '|' < told)" '0 3 0 a|d/|l\nf|'
tst c.tar; is "cut off between two entries: tar has nothing against it" "$R $(<told.err)" "3 3 1 $END"
{ cat c.tar; zeros 100; } > x.tar; tst x.tar; is "... and in the first block of zeros" "$R" "3 3 1"
{ cat c.tar; zeros 512; } > x.tar; tst x.tar; is "one block of zeros is an end" "${R% *}" "0 3"
{ cat t.tar; echo more; } > x.tar; tst x.tar; is "something behind the end" "$R" "0 3 0"
{ cat c.tar; th '** Block of NULs **' 0; } > x.tar; tst x.tar; is "an entry with the name of an end" "$R $(<told.err)" "3 4 1 $END"
{ cat c.tar; th '** End of File **' 0; tend; } > x.tar; tst x.tar; is "... of the other one" "$R $(tail -n 1 told)" "0 4 0 ** End of File **"
{ th 'E 0' 0; th 'block 7: x' 0; tend; } > x.tar; tst x.tar; is "names like tar's own lines" "$R $(tr '\n' '|' < told)" "0 2 0 E 0|block 7: x|"
{ th z 0; th zeros 0 '' "$(printf '%0512d' 0)"; } > x.tar; { head -c 1024 x.tar; zeros 512; } > y.tar
tst y.tar; is "a file of zeros at the end is none" "$R" "3 2 1"
tend > x.tar; tst x.tar; is "an empty archive" "$R" "0 0 0"
head -c 1300 t.tar > x.tar; bad "cut off in a header" x.tar
head -c 2100 t.tar > x.tar; bad "cut off in the data" x.tar
{ head -c 512 t.tar; printf 'no header at all'; tail -c +529 t.tar; } > x.tar
tst x.tar; is "other data in a file of a plain tar: nothing in it tells" "$R" "0 3 0"
{ head -c 1024 t.tar; printf 'no header at all'; tail -c +1041 t.tar; } > x.tar; bad "a damaged header" x.tar
printf 'just a text\n' > x.tar; bad "no tar" x.tar

kt_test_section "017: compressed"
# (the last bytes of the check sum, farther behind the end of the tar than a pipe holds)
{ cat t.tar; head -c 409600 /dev/zero; } > long.tar
call list t.tar A; S=(0 1 2); call pick A tar.gz S P
# got FILE: R = the status of unpacking it, how many lines on stderr, how many files
got() {
    local x r=0 k=0
    rm -rf "${TMP:?}/got"; mkdir -p "$TMP/got/in" "$TMP/got/lists"
    call extractJob "$1" A P "$TMP/got/in" "$TMP/got/lists" W; "${W[@]}" > told 2> told.err || r=$?
    while IFS= read -r x; do k=$(( k + 1 )); done < told.err
    x=$(find "$TMP/got/in" -type f -exec echo x \;); R="$r $k ${x//$'\n'}"
}
for k in "tgz gzip 6" "tbz2 bzip2 5" "txz xz 14" "tzst zstd 2"; do
    read -r f p n <<< "$k"
    if ! type -P "$p" >/dev/null; then skip "a .$f" "no $p here"; continue; fi
    "$p" -c < long.tar > "t.$f"; tst "t.$f"; is "$f" "$R" "0 3 0"
    got "t.$f"; is "$f: unpacked" "$R" "0 0 xx"
    "$p" -c < c.tar > "c.$f"; tst "c.$f"; is "$f, cut off before it was compressed" "$R $(<told.err)" "3 3 1 $END"
    s=$(wc -c < "t.$f"); s=$(( s ))
    head -c $(( s - 1 )) "t.$f" > "x.$f"; bad "$f without its last byte" "x.$f"
    { head -c $(( s - n )) "t.$f"; tail -c "$n" "t.$f" | head -c 1 | LC_ALL=C tr '\000-\377' '\001-\377\000'; tail -c $(( n - 1 )) "t.$f"; } > "x.$f"
    bad "$f with one byte changed in what checks it" "x.$f"
    got "x.$f"; is "$f: ... unpacking it fails" "${R%% *} ${R##* }" "2 xx"
    [[ -s told.err ]]; is "$f: ... and says why" "$?" 0
    IN=$TMP/got/in ST=0; compared; is "$f: ... and nothing else does: by the comparison all is there" "$R" "0 whole whole whole"
    { "$p" -c < c.tar; "$p" -c < /dev/null; head -c $(( s - 1 )) "t.$f"; } > "x.$f"; bad "$f of parts, the last one damaged" "x.$f"
    # (so little that all of it is read before tar fails)
    { head -c 1024 t.tar; printf 'no header at all'; tail -c +1041 t.tar; } | "$p" -c > "x.$f"; bad "$f: a damaged header in it" "x.$f"
    got "x.$f"; is "$f: ... unpacking it fails too" "${R%% *}" 2
    { printf '%01024d' 0; head -c 4096000 /dev/zero; } | "$p" -c > "x.$f"; bad "$f of no tar" "x.$f"
done

kt_test_section "017: tar's status"
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 9.9"; exit ;; esac\ncat "%s/say"; exit "$(cat "%s/end")"\n' "$TMP" "$TMP" > fake
chmod +x fake
# fake WHAT WANT STATUS TEXT
fake() {
    printf '%s' "$4" > say; echo "$3" > end
    KCL_GNU_TAR=$TMP/fake tst t.tar; is "$1" "${R% *}" "$2"
}
fake "ended by a signal in the middle of a line" "137 2" 137 $'block 0: a\nblock 1: b\nblock 2: E'
fake "a failure after its end" "2 1" 2 $'block 0: a\nblock 2: ** Block of NULs **\n'
fake "nothing at all" "3 0" 0 ''

call testJob t.tar W
r=0; printf 'block 0: a\nblock 2: ** Block of NULs **\n' | LC_ALL=C awk "${W[6]}" > told || r=$?
is "ended before tar's status" "$r $(<told)" "2 a"

kt_test_section "017: the words"
mkdir -p else/empty; printf 'rest\n' > in
call testJob t.tar W
{ ( cd else/empty && export TAR_OPTIONS='--exclude=* -v' LC_ALL=C.UTF-8; exec "${W[@]}" ) > out 2>&1; IFS= read -r x; } < in
is "run elsewhere, with options in the environment; stdin is left alone, nothing written" "$(tr '\n' '|' < out)$(ls -A else/empty) $x" 'a|d/|l\nf| rest'
W=(old)
call testJob nope W; is "no archive" "$R ${W[*]}" "1 no regular file old"
KCL_GNU_TAR=/nowhere/tar call testJob t.tar W; is "no tar" "${R%%: *} ${W[*]}" "1 no GNU tar old"
declare -A HASH=()
for w in "" "t.tar" "'' W" "t.tar W x" "t.tar a-b" "t.tar __tar_w" "t.tar HASH"; do eval "call testJob $w"; is "malformed: testJob $w" "$R" "2 "; done
if [[ -f t.txz ]]; then
    call testJob t.txz W; R=$(export XZ_DEFAULTS=--memlimit=1; "${W[@]}" 2>&1); is "no options for xz either" "$? $(wc -l <<< "$R" | tr -d ' ')" "0 3"
fi
cp t.tar ./-x.tar; for f in -x.t*; do tst "$f"; is "[$f]" "$R" "0 3 0"; got "$f"; is "[$f] unpacked" "$R" "0 0 xx"; done
w=$'0 a\nd/\nl\\nf'
tested() { call testJob t.tar W; R=$("${W[@]}" 2>&1); R="$? $R"; }
eachAwk "a tar" tested "$w"
untested() { call testJob c.tar W; R=$("${W[@]}" 2>/dev/null); R="$? $R"; }
eachAwk "a cut-off one" untested "3${w#0}"
call testJob c.tar W; r=0
tjob.new && tjob.add -- "${W[@]}" && tjob.run || r=$?
is "as a job: what is said, and that it failed" "$r $RESULT ${#TJOB_LINES[@]} ${TJOB_LINES[-1]}" "0 1 4 $END"
tjob.end
fi
kt_test_log "017_Test.sh completed"
