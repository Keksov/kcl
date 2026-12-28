#!/usr/bin/env bash
# 003_File.sh - the file: its bytes after a series of Add, a second session,
# each rule of the reading, whose a file is, the 900 bytes of a record, the file
# deleted, emptied or replaced while the session runs, Add before Load,
# compaction, the mode, the name. Every case has a folder of its own (newdir).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trl_testlib.sh"
trl_init "$(basename "$0" .sh)" "$@"
WANT=$TMP/want WAS=$TMP/was

# start: a new empty folder D; m on F
start() { newdir; mkdir -- "$D"; fresh "$F"; }
# file LINE...: F with exactly these lines, each with its LF; m anew on it
file() {
    newdir; mkdir -- "$D"
    printf '%s\n' "$@" > "$F"
    cp -- "$F" "$WAS"
    fresh "$F"
}

kt_test_section "003: the bytes"
start
kt_test_start "Create and the reads make nothing"
m.Count >/dev/null; m.Load; m.Get 0 >/dev/null; m.List arr >/dev/null; m.Close
if [[ ! -e $F ]]; then kt_test_pass ok; else kt_test_fail "made"; fi
call Add /one; is "the first Add" '0 none'
want "$WANT" "/one$TAB$TAB"; same "... the first line, an empty line, the record" "$F" "$WANT"
m.Add /two 'Two' 'x y'; m.Add /one /one; m.Add $'a\tb\nc\r%' '#l' '#e'
want "$WANT" "/one$TAB$TAB" "/two${TAB}Two${TAB}x y" "/one$TAB$TAB" "a%09b%0Ac%0D%25$TAB%23l$TAB%23e"
same "... one record after the other, nothing rewritten" "$F" "$WANT"

kt_test_section "003: a second session"
other "$F" 'o.List a; for x in "${a[@]}"; do printf "<%q>" "$x"; done' > "$TMP/o"
m.List a; mine=''; for x in "${a[@]}"; do printf -v y '<%q>' "$x"; mine+=$y; done
REPLY=$(<"$TMP/o"); is "it finds the same, the last record of a value only" "$mine"
rows; is "... three of them" $'a\tb\nc\r%(#l,#e) /one /two(Two,x y)'
start
m.Add mine; m.Count >/dev/null; other "$F" 'o.Add theirs'; rows; a=$REPLY; m.Load; rows; REPLY="$a|$REPLY"
is "what another one adds is there after Load" 'mine|mine theirs'
start
printf '%s\n' "$HEAD" "" "f1$TAB$TAB" "" "f2$TAB$TAB" > "$F"
m.Add s1; m.Add s2 lab; other "$F" 'o.Add late; o.Add s1 theirs'
m.Load; rows; is "Load: this session's records on top, whatever others wrote" 's2(lab,) s1 late f2 f1'
m.Load; rows; is "... again" 's2(lab,) s1 late f2 f1'
m.Add f1; other "$F" 'o.Add l2'; m.Load; rows; is "... a new one of this session goes on top of them" 'f1 s2(lab,) s1 l2 late f2'

kt_test_section "003: the reading"
printf -v BOM '\xef\xbb\xbf'
file "$BOM$HEAD$CR" "" "a$TAB$TAB$CR" "b${TAB}B${TAB}x$CR$CR" "" "$CR" "# old$TAB$TAB" "#$TAB$TAB" "cut1" "cut2$TAB" "$TAB$TAB" "${TAB}l${TAB}e" "c${TAB}C${TAB}e1${TAB}e2" "d%0D${TAB}${TAB}%0D"
rows; is "BOM and CRs dropped; empty and # lines, lines with fewer than two TABs, without a value: skipped" $'d\r(d\r,\r) c(C,e1\te2) b(B,x) a'
same "... the file is not written by it" "$F" "$WAS"
file "$HEAD" "" "a${TAB}1$TAB" "b$TAB$TAB" "a${TAB}2$TAB" "%23x$TAB$TAB" "c%d${TAB}1$TAB" "c%25d${TAB}2$TAB"
rows; is "one record a value: the last one counts, also written another way" 'c%d(2,) #x a(2,) b'
file "$HEAD" "" "x$TAB$TAB" "" "y$TAB$TAB" "" "z$TAB$TAB" "" "y$TAB$TAB" "" "z$TAB$TAB"
m.Max = 2; rows; is "the newest Max different values" 'z y'
m.Max = 3; m.Load; rows; is "... 3" 'z y x'
file "$HEAD" "" "a$TAB$TAB"
printf 'b\tB\te' >> "$F"
rows; is "a last line without its LF counts when it has two TABs" 'b(B,e) a'
file "$HEAD" "" "a$TAB$TAB"
printf '\n/work/pro' >> "$F"
m.Add /next
want "$WANT" "a$TAB$TAB"; printf '\n/work/pro\n/next\t\t\n' >> "$WANT"
same "a line a full disk has cut stays a line of its own at the next Add" "$F" "$WANT"
fresh "$F"; rows; is "... and is not read" '/next a'
file "$HEAD" "" "a$TAB$TAB"; printf '\n\0\0\0\nb\t\t\nc\0d\t\t\ne\t\t\n' >> "$F"
rows; is "NUL bytes are dropped, every line stays a line of its own" 'e cd b a'
for (( i = 0; i < 9; i++ )); do printf 'e\t\t\n' >> "$F"; done; m.Max = 2; m.Load
want "$WANT" "cd$TAB$TAB" "e$TAB$TAB"; same "... also when such a file is compacted" "$F" "$WANT"

kt_test_section "003: whose the file is"
# ours WHAT CONTENT [ROWS]: a record goes into it
ours() {
    newdir; mkdir -- "$D"; printf '%b' "$2" > "$F"; fresh "$F"
    call Add x; local a=$REPLY
    fresh "$F"; rows; REPLY="$a|$REPLY"
    is "ours: $1" "0 none|${3-x}"
}
ours "an empty file" ''
ours "the first line" "$HEAD\n"
ours "the first line without its LF" "$HEAD"
ours "... with a CR" "$HEAD\r\n\r\nk\t\t\r\n" 'x k'
ours "a beginning of it: '# kbool r'" '# kbool r'
ours "a longer beginning" '# kbool recent list '
ours "a beginning, then records" '# kbool rec\n\nk\t\t\n' 'x k'
# foreign WHAT CONTENT: never written by any member
foreign() {
    newdir; mkdir -- "$D"; printf '%b' "$2" > "$F"; cp -- "$F" "$WAS"; fresh "$F"
    local a='' r=0
    m.Load || r=$?; a+="$r $(m.reason),"
    call Add x; a+="$REPLY,"; call Add y; a+="$REPLY,"
    call Close; a+="$REPLY,"; call Remove x; a+="$REPLY,"; call Clear; a+="$REPLY"
    REPLY=$a
    if cmp -s -- "$F" "$WAS"; then REPLY+=' same'; else REPLY+=' WRITTEN'; fi
    is "foreign: $1" "1 foreign,1 foreign,1 foreign,0 none,1 foreign,1 foreign same"
    fresh "$F"; call Add z; if ! cmp -s -- "$F" "$WAS"; then REPLY+=' WRITTEN'; fi
    is "... also when Add is the first call" '1 foreign'
}
foreign "another first line" 'mine\n'
foreign "too short a beginning: '# kbool '" '# kbool '
foreign "another version" '# kbool recent list 2\n'
foreign "more after the first line" "$HEAD x\n"
foreign "an empty first line" '\n# kbool recent list 1\n'
foreign "a BOM and nothing else" '\xef\xbb\xbf'
printf -v x '%5000s' ''; foreign "one long line without a LF" "${x// /k}"
printf -v x '%60s' ''; foreign "the first line, 60 CRs, more" "$HEAD${x// /\\r}x\n"
foreign "bytes that are not text" '\x7fELF\x02\x01\x00\x00\x03\x00'

kt_test_section "003: the file changed while the session runs"
start
m.Add a; rm -f -- "$F"; call Add b; is "deleted: made again" '0 none'
want "$WANT" "b$TAB$TAB"; same "... with its first line" "$F" "$WANT"
: > "$F"; call Add c; is "emptied" '0 none'
want "$WANT" "c$TAB$TAB"; same "... the first line first" "$F" "$WANT"
rm -f -- "$F"; rmdir -- "$D"; call Add d; is "the folder gone too" '0 none'
want "$WANT" "d$TAB$TAB"; same "... both made again" "$F" "$WANT"
rows; is "... memory has them all" 'd c b a'
printf 'not ours\n' > "$F"; cp -- "$F" "$WAS"
call Add e; is "replaced by a foreign one: foreign" '1 foreign'
same "... not a byte written" "$F" "$WAS"
call Close; a=$REPLY; call Remove d; a+=",$REPLY"; call Clear; REPLY="$a,$REPLY"
is "... nor by Close, Remove, Clear" '1 foreign,1 foreign,1 foreign'
same "... still the same" "$F" "$WAS"
rm -f -- "$F"; call Add g; is "... and it stays so found until the next Load" '1 foreign'
call Load; a=$REPLY; call Add h; REPLY="$a,$REPLY"; is "... then tried anew" '0 none,0 none'
want "$WANT" "h$TAB$TAB"; same "... the file" "$F" "$WANT"
rows; is "... what did not reach a file is still in memory" 'h g'
start
m.Add a; printf 'not ours\n' > "$F"; cp -- "$F" "$WAS"
call Remove a; is "replaced, Remove first: foreign" '1 foreign'
same "... not touched" "$F" "$WAS"
start
m.Add a; printf 'not ours\n' > "$F"; cp -- "$F" "$WAS"
call Close; a=$REPLY; call Load; a+=",$REPLY"; rows; REPLY="$a,$REPLY"
is "replaced, then Close and Load: foreign, memory stays" '1 foreign,1 foreign,a'
same "... not touched" "$F" "$WAS"
start
printf '%s\n' "$HEAD" "" "old$TAB$TAB" > "$F"; rows; printf 'x\n' > "$F"; call Load; a=$REPLY; rows; REPLY="$a|$REPLY"
is "a Load that fails keeps the list" '1 foreign|old'

kt_test_section "003: Add before Load"
start
printf '%s\n' "$HEAD" "" "f1$TAB$TAB" "" "f2${TAB}L$TAB" > "$F"
printf -v long '%*s' 2000 ''; long=${long// /v}
m.Add s1; call Add "$long"; a=$REPLY; m.Add f1 mine
rows; REPLY="$a ${REPLY//$long/LONG}"
is "one of them too long: all on top of the file's, that one too" '1 toolong f1(mine,) LONG s1 f2(L,)'
m.Load; rows; REPLY=${REPLY//$long/LONG}; is "... also after another Load" 'f1(mine,) LONG s1 f2(L,)'
start
printf '%s\n' "$HEAD" "" "f1$TAB$TAB" "" "f2$TAB$TAB" > "$F"
m.Max = 3; m.Add s1; m.Add s2; rows; is "Max holds with both" 's2 s1 f2'
start
printf '%s\n' "$HEAD" "" "f1$TAB$TAB" > "$F"
m.Add s1; m.Add s2; m.Add s3; m.Max = 2; rows; is "... more of this session than Max" 's3 s2'

kt_test_section "003: 900 bytes"
# put VALUE [LABEL [EXTRA]]: a new file with that record; REPLY = "rc reason
# BYTES" with BYTES those of the record and its two LFs ('-' none)
put() {
    newdir; mkdir -- "$D"; printf '%s\n' "$HEAD" > "$F"; fresh "$F"
    call Add "$@"
    local n
    n=$(( $(wc -c < "$F") - ${#HEAD} - 1 ))
    if (( n == 0 )); then n=-; fi
    REPLY+=" $n"
}
# rec VALUE LABEL EXTRA: F is the first line and that record
rec() { want "$WANT" "$1$TAB$2$TAB$3"; same "... what is left of it" "$F" "$WANT"; }
s() { printf -v REPLY '%*s' "$1" ''; REPLY=${REPLY// /${2-a}}; }
# (LF v TAB l TAB e LF = 4 + the three)
s 10; v=$REPLY; s 20 l; l=$REPLY; s 866 e; e=$REPLY
put "$v" "$l" "$e"; is "900 bytes: whole" '0 none 900'; rec "$v" "$l" "$e"
put "$v" "$l" "${e}e"; is "901: without the extra" '0 none 34'; rec "$v" "$l" ''
m.Get 0 extra; REPLY=${#RESULT}; is "... memory has it" 867
s 886 l; l=$REPLY
put "$v" "$l" x; is "without the extra 900" '0 none 900'; rec "$v" "$l" ''
put "$v" "${l}l" x; is "901: without the label too" '0 none 14'; rec "$v" '' ''
m.Get 0 label; REPLY=${#RESULT}; is "... memory has it" 887
s 896; v=$REPLY
put "$v" zz zz; is "without both 900" '0 none 900'; rec "$v" '' ''
put "${v}a"; is "901: not written, toolong" '1 toolong -'
a=$(m.Count); m.Get 0; REPLY="$a ${#RESULT}"; is "... memory has it" '1 897'
newdir; fresh "$F"; call Add "${v}a"; [[ -e $D ]] && REPLY+=' made'; is "... and no file is made for it" '1 toolong'
# two bytes a character; a `%09` three
zh=$'\xd0\xb6'
s 448 "$zh"; v=$REPLY
put "$v"; is "448 characters of two bytes: 900" '0 none 900'
put "${v}a"; is "... and one byte: toolong" '1 toolong -'
s 433 "$zh"; e=$REPLY
put v l "$e"; is "an extra of 866 bytes in characters of two: whole" '0 none 872'
s 448 "$zh"; e=$REPLY
put v l "$e"; is "... of 896: left out" '0 none 6'
s 298 $'\t'; v=$REPLY
put "${v}ab"; is "298 TABs and two letters are 896 bytes encoded: 900" '0 none 900'
put "${v}abc"; is "... one more: toolong" '1 toolong -'
for a in 'readonly LC_ALL=C.UTF-8' 'readonly LC_ALL=C' ''; do
    newdir
    REPLY=$(LC_ALL=C.UTF-8 "$BASH" -c "$a
source '$KBOOL'; source '$UNIT'; TRecentList.new l '$F'
printf -v x '%*s' 448 ''; x=\${x// /\$'\xd0\xb6'}; printf -v w '%*s' 447 ''; w=\${w// /\$'\xd0\xb6'}
l.Add \"\$x\"; printf '%s ' \$?; l.Add \"\${x}a\" || :; printf '%s ' \$(l.reason); l.Add \"\$w\"\$'\xff'a; printf '%s' \$?; l.Add \"\${x}\"\$'\xff' || :; printf ' %s' \$(l.reason)" 2>&1)
    REPLY+=" $(( $(wc -c < "$F") - ${#HEAD} - 1 ))"
    is "bytes are counted in every locale: ${a:-as usual}" '0 toolong 0 toolong 1800'
done

kt_test_section "003: compaction"
# many N: F with N records v1..vN; m on it, Max 3
many() {
    local i
    newdir; mkdir -- "$D"
    { printf '%s\n' "$HEAD"; for (( i = 1; i <= $1; i++ )); do printf '\nv%d\t\t\n' "$i"; done; } > "$F"
    cp -- "$F" "$WAS"
    fresh "$F"; m.Max = 3
}
many 12; m.Load; same "4 x Max records: not rewritten" "$F" "$WAS"
many 13; call Load; is "one more: Load compacts" '0 none'
want "$WANT" "v11$TAB$TAB" "v12$TAB$TAB" "v13$TAB$TAB"; same "... the newest Max, the newest last" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
rows; is "... memory" 'v13 v12 v11'
file "# kbool r" "" "a$TAB$TAB" "a$TAB$TAB" "b$TAB$TAB" "# c" "a${TAB}A${TAB}e${TAB}f$CR" "b$TAB$TAB" "cut"
m.Max = 1; m.Load
want "$WANT" "b$TAB$TAB"; same "a cut first line is written whole; comments, cut lines and CRs go" "$F" "$WANT"
file "$HEAD" "v2$TAB$TAB" "v1${TAB}%41${TAB}e${TAB}f" "v1${TAB}%41${TAB}e${TAB}f" "v1${TAB}%41${TAB}e${TAB}f" "v1${TAB}%41${TAB}e${TAB}f"
m.Max = 1; m.Load; want "$WANT" "v1${TAB}%41${TAB}e${TAB}f"; same "a record is kept as it is written there" "$F" "$WANT"
start
m.Max = 3; for (( i = 1; i <= 12; i++ )); do m.Add "v$i"; done; cp -- "$F" "$WAS"
call Close; is "Close with 4 x Max" '0 none'; same "... not rewritten" "$F" "$WAS"
m.Add v13; call Close; is "Close of a long file" '0 none'
want "$WANT" "v11$TAB$TAB" "v12$TAB$TAB" "v13$TAB$TAB"; same "... compacted" "$F" "$WANT"
call Add v14; is "... the object can be used further" '0 none'
want "$WANT" "v11$TAB$TAB" "v12$TAB$TAB" "v13$TAB$TAB" "v14$TAB$TAB"; same "... appended" "$F" "$WANT"
many 20; call Close; is "Close of a session that added nothing" '0 none'; same "... the file as it was" "$F" "$WAS"
many 20; fresh "$F" readonly; m.Max = 3; call Load; is "a readonly session loads a long file" '0 none'; same "... and leaves it" "$F" "$WAS"
rows; is "... its newest" 'v20 v19 v18'

kt_test_section "003: Remove and Clear"
file "$HEAD" "" "a$TAB$TAB" "" "b${TAB}B${TAB}x" "" "a${TAB}A$TAB" "" "c$TAB$TAB" "# note" "half"
call Remove a; is "Remove" '0 none'
want "$WANT" "b${TAB}B${TAB}x" "c$TAB$TAB"; same "... every record of it is gone from the file" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
cp -- "$F" "$WAS"
call Remove nothing; is "Remove of what is nowhere" '0 none'; same "... nothing written" "$F" "$WAS"
many 9; call Remove v1; is "Remove of a value older than the newest Max" '0 none'
want "$WANT" "v7$TAB$TAB" "v8$TAB$TAB" "v9$TAB$TAB"; same "... it is gone, the newest Max stay" "$F" "$WANT"
file "$HEAD" "" "a$TAB$TAB" "" "b$TAB$TAB"
m.Load; other "$F" 'o.Remove a'; m.Remove b
want "$WANT"; same "Remove writes the file's records, not memory: what another one removed stays gone" "$F" "$WANT"
file "$HEAD" "" "a$TAB$TAB"
call Clear; is "Clear" '0 none'; want "$WANT"; same "... the first line only" "$F" "$WANT"
shim cp ': > "$TMP/copied"
real "$@"'
shims; m.Clear; noshims
REPLY=''; [[ -e $TMP/copied ]] && REPLY=written
is "... a file with the first line only is not written again" ''
start; call Clear; [[ -e $F ]] && REPLY+=' made'; is "Clear without a file makes none" '0 none'
start; : > "$F"; call Clear; [[ -s $F ]] && REPLY+=' written'; is "Clear of an empty file" '0 none'
file "# kbool recen"; call Clear; want "$WANT"; same "Clear of a cut first line" "$F" "$WANT"

kt_test_section "003: the mode, the name"
# (Windows' own rights show through: there as a file made under umask 077)
( umask 077; mkdir -- "$TMP/ref"; : > "$TMP/ref/f" )
mode() { REPLY=$(ls -ld -- "$1"); REPLY=${REPLY:0:10}; }
mode "$TMP/ref"; dm=$REPLY; mode "$TMP/ref/f"; fm=$REPLY
if [[ $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then dm=drwx------ fm=-rw-------; fi
newdir
( umask 000; TRecentList.new u "$D/a b/c/f" && u.Add x && umask > "$TMP/u" )
want "$WANT" "x$TAB$TAB"; same "missing folders are made" "$D/a b/c/f" "$WANT"
mode "$D/a b"; a=$REPLY; mode "$D/a b/c"; a+=$REPLY; mode "$D/a b/c/f"; REPLY="$a$REPLY $(<"$TMP/u")"
is "... folders 700, the file 600, the umask as before" "$dm$dm$fm 0000"
if chmod 640 "$D/a b/c/f" 2>/dev/null && mode "$D/a b/c/f" && [[ $REPLY == -rw-r----- ]]; then
    fresh "$D/a b/c/f"; m.Add y; m.Remove x; mode "$D/a b/c/f"; is "a rewritten file keeps its mode" -rw-r-----
else skip 'modes are not kept here' 'a rewritten file keeps its mode'; fi
mkdir -- "$TMP/rel" "$TMP/rel/sub"
( cd "$TMP/rel" && TRecentList.new u sub/f && cd / && u.Add x && u.Load && u.Remove x && u.Add y )
want "$WANT" "y$TAB$TAB"; same "a relative FILE is taken where Create was" "$TMP/rel/sub/f" "$WANT"
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    w=$(cygpath -w "$TMP/rel")
    TRecentList.new u "$w\\sub\\w"; u.Add x; u.delete
    want "$WANT" "x$TAB$TAB"; same "X:\\dir\\file" "$TMP/rel/sub/w" "$WANT"
    ( cd "$TMP/rel" && TRecentList.new u 'sub\x' && u.Add x )
    same "a relative name with \\" "$TMP/rel/sub/x" "$WANT"
fi
for n in 'näme ж' '-f' 'a b*?[x]' '$(echo x)' "q'q"; do
    newdir; fresh "$D/$n/$n"; call Add x; a=$REPLY; m.Remove x; m.Add y
    left "$D/$n"; is "a file and a folder with the name $n" "$n"
done

kt_test_section "003: a long file"
# (2000 records of 400 bytes are not long yet for Max 500: read at once by Load and
# by Close. A step whose time grows by the square of the text took 30 s here)
printf -v x '%*s' 390 ''; x=${x// /x}
{ printf '%s\n' "$HEAD"; for (( i = 0; i < 2000; i++ )); do printf '\n%s%s\t\t\n' "$i" "$x"; done; } > "$TMP/long"
TRecentList.new u "$TMP/long"; u.Max = 500
t=$SECONDS
u.Load; a=$?; u.Add new; a+=$?; u.Close; a+=$?; u.Count >/dev/null; a+=" $RESULT"; u.Get 1 >/dev/null; [ "$RESULT" = "1999$x" ] && a+=' same'
t=$(( SECONDS - t ))
REPLY=$a; is "800 KB: read" '000 500 same'
kt_test_start "... without a delay"
if (( t <= 10 )); then kt_test_pass "$t s"; else kt_test_fail "$t s"; fi
u.delete; rm -f -- "$TMP/long"
printf -v x '%*s' 70000 ''; x=${x// /x}
{ printf '%s\n\nold\t\t\n' "$HEAD"; printf '\n%s\t\t\n' "$x"; } > "$TMP/wide"
fresh "$TMP/wide"; m.Add new; rows; is "a line of 70 KB is none of ours" 'new old'

kt_test_log "003_File.sh completed"
