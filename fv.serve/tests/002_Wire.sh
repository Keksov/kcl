#!/usr/bin/env bash
# 002_Wire.sh - fv.serve's wire (P5_DESIGN.md §1, D42 / D43; §8.1 row 002):
#   * fields: the split keeps empty fields (F-P5-1), `\-` and a real empty
#     field are the empty string, the escapes `\t` `\n` `\\`, bad escapes
#     refused (`\q`, `\r`, a lone trailing `\`, `\-` inside a field) with the
#     command not run; the writer (`\-` for ''; `&` kept under 5.2's
#     patsub_replacement); round trips over every byte but NUL and over
#     invalid UTF-8 lead bytes next to 0x01 / 0x7f / a backslash (the split
#     works on bytes); globbing never applies (files shaped like the split's
#     x prefix and the unescape's x suffix are present); the caller's $-,
#     IFS and locale are back after every split / unescape; a caller's
#     nocasematch widens neither escapes nor verbs;
#   * lines: CR before LF dropped (also at the end of the last field: one
#     CR, documented), a CR inside a field kept, comments, blank lines, SEQ
#     numbers, a last line without LF, NUL bytes dropped, unknown commands,
#     too many fields, an echoed field cut to 64 characters; hello / sync /
#     quit (nothing read after quit or a version mismatch);
#   * THE CAP (M1): CAP and CAP + 1 characters (a CR counts; characters, not
#     bytes), a line without LF fed in slices (the partial line never past
#     the cap, `line-too-long` once, the next line served), 65 536 / 65 537 /
#     70 000 characters at the real cap; the reader's TIMEOUT 0; the timed
#     reads both ways (NSPLIT 0 `read -n`, 1 bash < 5.3's split read: the
#     slices, the cap files, TIMEOUT 0 give the same; NSPLIT 0 on bash 5.3+
#     only, where `read -t -n` keeps the LF), fv.serve._cut's cuts
#     (the lost-LF regression), a line in BUF taken by fv.serve._poll; a
#     regular file read untimed on every bash (no -t; a pipe keeps it); a
#     named FIFO split on NSPLIT 1 (not -p on the Windows runtimes);
#   * THE INJECTION CORPUS (§6.3) as every field of every 5a-1 command, as an
#     id (the id table's `unset -v`), as a key / command name: no file
#     appears, the state does not change, a sync token comes back exactly;
#   * THE NUMBER CORPUS (H1): every kind of the range table with -5 -0 0
#     000000 0012 -0012 +5 1000000 1e3, blanks, 0x10, 08, overflow, an
#     arithmetic injection, assignments (PWNED=1, __FVS_NV=99) and the
#     bounds ± 1, against an independent model; at the wire through hello's
#     VERSION; the targets (a caller's __fvs_* name works, the functions' own
#     locals and an unknown kind are server errors), a caller's IFS;
#   * the bash client of §1.6 and the python one of §1.7 (where a python
#     3.8+ runs; else SKIP: ENV) as round trips through the server.
# The commands that build views (5a-3) bring their own rows of the corpora.
# Every corpus loop counts its rounds: an arithmetic error drops the rest of
# a top-level command (H1), so a loop cut short by one must fail, not pass.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
mkdir -p "$TMP/inj"
cd "$TMP/inj" || exit 1
# files a glob must not expand to: also the shapes of the split's x prefix
# and the unescape's x suffix (xaa, xab, abx)
: > 'aa' ; : > 'ab' ; : > 'xaa' ; : > 'xab' ; : > 'abx'

# fields FIELDS... — REPLY = the fields shown as [f][f]... (TAB ⇥, LF ↵, CR ␍)
fields() {
    local f
    REPLY=''
    for f; do f=${f//$'\t'/⇥}; f=${f//$'\n'/↵}; REPLY+="[${f//$'\r'/␍}]"; done
}
# sp TITLE LINE WANT — fv.serve._split LINE: WANT = the fields, or "bad:FIELD"
sp() {
    kt_test_start "$1"
    if fv.serve._split "$2"; then fields "${__FVS_F[@]}"; else REPLY="bad:$REPLY"; fi
    if [[ $REPLY == "$3" ]]; then kt_test_pass "$REPLY"; else kt_test_fail "got [$REPLY] want [$3]"; fi
}

kt_test_section "002: fields and escapes (§1.1)"
sp "two fields" "a${T}b" '[a][b]'
sp "empty fields are kept (F-P5-1: IFS=TAB read -a would give 3)" "set${T}w1${T}${T}x${T}" '[set][w1][][x][]'
sp "a leading empty field is kept" "${T}a" '[][a]'
sp "only TABs: three empty fields" "${T}${T}" '[][][]'
sp "\\- is the empty string (D43, Q2 (b)), also between fields" "a${T}\\-${T}b" '[a][][b]'
sp "the escapes \\t \\n \\\\" 'x\ty\nz\\w' '[x⇥y↵z\w]'
sp "a Windows path written right" 'C:\\data\\new' '[C:\data\new]'
sp "\\\\t is a backslash and t; \\\\\\t a backslash and TAB" "\\\\t${T}\\\\\\t" '[\t][\⇥]'
sp "glob characters stay literal (files aa ab xaa xab abx in the cwd)" "a*${T}a?${T}[ab]${T}*" '[a*][a?][[ab]][*]'
sp "a field that is only * (the split sees x*), *x, a?x" "*${T}*x${T}a?x${T}*" '[*][*x][a?x][*]'
sp "globs around escapes (the unescape's pieces: *, *x, a?)" '*\\*\t*x\\a?' '[*\*⇥*x\a?]'
sp "bad escape \\T, \\N (upper case is no escape)" "a\\T${T}b" 'bad:a\T'
sp "bad escape \\N" 'a\N' 'bad:a\N'
sp "blanks are kept" " a ${T} b " '[ a ][ b ]'
sp "a CR inside a field is kept" $'a\rb' '[a␍b]'
sp "bad escape \\q (C:\\data unescaped): refused, the field named" 'C:\data' 'bad:C:\data'
sp "bad escape \\r (no CR escape in v1)" "ok${T}x\\r" 'bad:x\r'
sp "a lone trailing backslash" "a${T}b\\" 'bad:b\'
sp "a lone backslash" '\' 'bad:\'
sp "three backslashes: a pair and a lone one" '\\\' 'bad:\\\'
sp "\\- inside a field is a bad escape" 'a\-' 'bad:a\-'
sp "\\- followed by text is a bad escape" '\-x' 'bad:\-x'

kt_test_start "the caller's shell state is back after good and bad splits / unescapes: globbing on (no f in \$-), IFS, the locale"
set +f; IFS=$' \t\n'; r=''
for l in "a${T}b" "a${T}b\\q" '*\\*' 'x\'; do
    fv.serve._split "$l"; r+="${-//[!f]/}|${IFS@Q}|${LC_ALL-u};"
    fv.serve._unesc "$l"; r+="${-//[!f]/}|${IFS@Q}|${LC_ALL-u};"
done
w="|$'"' \t\n'"'|$LC_ALL;"
if [[ $r == "$w$w$w$w$w$w$w$w" ]]; then kt_test_pass ok; else kt_test_fail "$r"; fi

kt_test_start "the unescape called alone with globbing on (its pieces *, *x, a? never match the files aa ab xaa xab abx)"
set +f
if fv.serve._unesc '*\\*\t*x\\a?'; then r=$REPLY; else r=bad; fi
if [[ $r == $'*\\*\t*x\\a?' ]]; then kt_test_pass ok; else printf -v r '%q' "$r"; kt_test_fail "$r"; fi

kt_test_start "a caller's nocasematch: \\T and \\N each stay bad escapes (also called alone), HELLO / QUIT no verbs (nocasematch restored after each line)"
printf 'HELLO\nQUIT\nsync\ta\\Tb\nsync\ta\\Nb\nsync\tok\n' > "$TMP/nc.cmds"
shopt -s nocasematch
fv.serve._unesc 'a\Tb'; r="unesc=$?"
fv.serve._unesc 'a\Nb'; r+="$? "
fvsv_runf "$TMP/nc.cmds"
shopt -q nocasematch && r+=on || r+=off
shopt -u nocasematch
r+=" quit=[$__FVS_QUIT] $FVSV_OUT"
if [[ $r == 'unesc=11 on quit=[] error⇥1⇥unknown-command⇥HELLO|error⇥2⇥unknown-command⇥QUIT|error⇥3⇥bad-escape⇥a\\Tb|error⇥4⇥bad-escape⇥a\\Nb|sync⇥ok' ]]; then kt_test_pass "$r"
else kt_test_fail "$r"; fi

# es TITLE VALUE WANT — fv.serve._esc
es() {
    fv.serve._esc "$2"
    kt_test_start "$1"
    if [[ $REPLY == "$3" ]]; then kt_test_pass "[$REPLY]"; else kt_test_fail "got [$REPLY] want [$3]"; fi
}
es "the empty string is written \\-" '' '\-'
es "plain text unchanged" 'abc' 'abc'
es "TAB, LF, backslash" $'a\tb\nc\\d' 'a\tb\nc\\d'
es "a value \\- is written \\\\-" '\-' '\\-'
es "& is kept (5.2's patsub_replacement does not touch it)" 'a&b\&' 'a&b\\&'

kt_test_start "round trip esc -> split over every byte 1..255 (invalid UTF-8 kept), pairs of an invalid lead byte with byte 0x01 / 0x7f / a backslash / TAB, UTF-8 text, the escape look-alikes"
vals=() bad='' n=0
for (( i = 1; i < 256; i++ )); do printf -v o '%03o' "$i"; printf -v c "\\$o"; vals+=("x${c}y" "$c"); done
for a in $'\303' $'\363' $'\346' $'\342\202' $'\377'; do
    for b in $'\001' $'\001\001' $'\177' $'\001\177' '\' '\\' $'\t' 't' '-'; do vals+=("x$a${b}y" "$a$b" "$b$a" "$a$b$a"); done
done
vals+=('é€' '\-' '\\' '\t' '\\t' '&' '-' '#' '' ' ' $'\363\\' $'x\303\001\001y' $'\\\363\\')
for v in "${vals[@]}"; do
    fv.serve._esc "$v"; e=$REPLY
    if ! fv.serve._split "f${T}$e" || (( ${#__FVS_F[@]} != 2 )) || [[ ${__FVS_F[1]} != "$v" ]]; then printf -v v '%q' "$v"; bad+=" $v"; fi
    n=$(( n + 1 ))
done
if [[ -z $bad && $n == "${#vals[@]}" ]]; then kt_test_pass "$n values"; else kt_test_fail "rounds $n bad:$bad"; fi

# (smoke: the next two rows check the result and log the time, they assert
# no bound — timings belong to CI's bench; on a battery laptop the unescape
# took 38 / 80 / 170 / 370 ms for 8 / 16 / 32 / 64 KiB, the split ~1 s at the
# cap; the loop it replaced took 3 s for 32 KiB)
kt_test_start "smoke: a 64 KiB field of 32768 \\\\ pairs unescapes (time logged, not asserted)"
b=$(printf '%32768s' ''); b=${b// /\\\\}
t0=${EPOCHREALTIME/[.,]/}
fv.serve._unesc "$b"; rc=$?
t1=${EPOCHREALTIME/[.,]/}
c=${REPLY//\\/}
if (( rc == 0 && ${#REPLY} == 32768 )) && [[ -z $c ]]; then kt_test_pass "$(( (t1 - t0) / 1000 )) ms"; else kt_test_fail "rc $rc len ${#REPLY}"; fi

kt_test_start "smoke: a 65536-character line of 32768 empty fields splits (time logged, not asserted)"
b=$(printf '%32767s' ''); b=${b// /$T}
t0=${EPOCHREALTIME/[.,]/}
fv.serve._split "$b"; rc=$?
t1=${EPOCHREALTIME/[.,]/}
c=''; for f in "${__FVS_F[@]}"; do c+=$f; done
if (( rc == 0 && ${#__FVS_F[@]} == 32768 )) && [[ -z $c ]]; then kt_test_pass "$(( (t1 - t0) / 1000 )) ms"; else kt_test_fail "rc $rc n ${#__FVS_F[@]}"; fi

kt_test_section "002: lines, SEQ, commands (§1.1, §1.2, §1.4, §1.5)"
fvsv_run $'hello\nhello\t1\nhello\t0001\nhello\t\\-\nhello\t\n'
fvsv_check "hello, hello 1, 0001 (the sign split, 10#), \\- and a real empty VERSION: the hello line" \
    'hello⇥fvserve⇥1⇥80⇥24|hello⇥fvserve⇥1⇥80⇥24|hello⇥fvserve⇥1⇥80⇥24|hello⇥fvserve⇥1⇥80⇥24|hello⇥fvserve⇥1⇥80⇥24'
fvsv_run $'sync\ta\\tb\nsync\t\\-\nsync\t\nsync\nsync\t\\\\-\n'
fvsv_check "sync echoes its token escaped; \\-, a real empty field and an omitted one are the empty token" \
    'sync⇥a\tb|sync⇥\-|sync⇥\-|sync⇥\-|sync⇥\\-'
fvsv_run $'sync\tx\r\nsync\ta\rb\nsync\tz\r\r\nsync\ty\r'
fvsv_check "CR LF: the CR dropped; a CR inside kept; of two CRs one dropped, so the token ends in CR: refused (the reply's CR would be dropped by the client); the last line's CR at EOF dropped" \
    $'sync⇥x|sync⇥a\rb|error⇥3⇥bad-text⇥TOKEN ends in CR|sync⇥y'
fvsv_run $'# a comment\n\n\r\n#\tsync\tno\nbogus1\n  \nbogus2'
fvsv_check "comments, blank lines (and a lone CR) are skipped but numbered; a blank-looking line of spaces is a command; the last line without LF is served" \
    'error⇥5⇥unknown-command⇥bogus1|error⇥6⇥unknown-command⇥  |error⇥7⇥unknown-command⇥bogus2'
fvsv_run $'HELLO\nhello2\n\tx\nSync\tq\n'
fvsv_check "unknown commands (names are case-sensitive; an empty verb is \\-)" \
    'error⇥1⇥unknown-command⇥HELLO|error⇥2⇥unknown-command⇥hello2|error⇥3⇥unknown-command⇥\-|error⇥4⇥unknown-command⇥Sync'
fvsv_run $'hello\t1\t2\nsync\ta\tb\nquit\tnow\nsync\tok\n'
fvsv_check "too many fields: bad-args, the command not run (quit with a field does not quit)" \
    'error⇥1⇥bad-args⇥hello takes at most 1 fields (got 2)|error⇥2⇥bad-args⇥sync takes at most 1 fields (got 2)|error⇥3⇥bad-args⇥quit takes at most 0 fields (got 1)|sync⇥ok'
fvsv_run $'quit\t\\q\nsync\ta\\\nsync\tok\n'
fvsv_check "a bad escape: bad-escape with the field as written, the command not run (quit\\t\\q does not quit)" \
    'error⇥1⇥bad-escape⇥\\q|error⇥2⇥bad-escape⇥a\\|sync⇥ok'
v=$(printf 'v%.0s' {1..100})
fvsv_run "$v${T}x"$'\n'"hello${T}$v"$'\n'"sync${T}$v\\q"$'\n'
fvsv_check "an echoed field is cut to 64 characters (unknown-command, bad-number, bad-escape)" \
    "error⇥1⇥unknown-command⇥${v:0:64}|error⇥2⇥bad-number⇥VERSION '${v:0:64}'|error⇥3⇥bad-escape⇥${v:0:64}"
printf 'sy\0nc\tt\0o\0k\n' > "$TMP/nul.cmds"
fvsv_runf "$TMP/nul.cmds"
fvsv_check "NUL bytes are dropped by bash's read (a field cannot hold NUL)" 'sync⇥tok'
printf 'sync\t\303\251\342\202\254\377\376x\n' > "$TMP/utf.cmds"
fvsv_runf "$TMP/utf.cmds"
fvsv_check "UTF-8 and invalid bytes pass through unchanged" $'sync⇥\303\251\342\202\254\377\376x'
printf 'sync\t\363\\\\\nsync\t\303\\t\001\nsync\t\\\\\346\\\\\n' > "$TMP/inv.cmds"
fvsv_runf "$TMP/inv.cmds"
fvsv_check "an invalid lead byte before a backslash / an escape survives the wire (the split works on bytes)" \
    $'sync⇥\363\\\\|sync⇥\303\\t\001|sync⇥\\\\\346\\\\'

fvsv_run $'sync\ta\nquit\nsync\tafter\nhello\n'
s="quit=$__FVS_QUIT rc=$__FVS_RC seq=$__FVS_SEQ"
fvsv_check "quit: the flag, nothing read after it [$s]" 'sync⇥a'
kt_test_start "quit's state: quit, rc 0, SEQ stops at the quit line"
if [[ $s == 'quit=quit rc=0 seq=2' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi
fvsv_run $'hello\t2\nsync\tafter\n'
s="quit=$__FVS_QUIT rc=$__FVS_RC seq=$__FVS_SEQ"
fvsv_check "hello 2: error SEQ version (a session error: bye error and exit 2 come with the loop), nothing read after it [$s]" \
    'error⇥1⇥version⇥server speaks 1'
kt_test_start "a version mismatch's state: error, rc 2"
if [[ $s == 'quit=error rc=2 seq=1' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_section "002: the line cap (M1)"
CAP0=$__FVS_CAP
__FVS_CAP=100
x95=$(printf 'x%.0s' {1..95}) x96=${x95}x
{ printf 'sync\t%s\n' "$x95" "$x96"; printf 'sync\tok1\n'; printf '%01000d\n' 0; printf 'sync\tok2\n'
  printf 'sync\t%s\r\n' "$x95"; printf 'sync\tok3\n'; } > "$TMP/cap.cmds"
fvsv_runf "$TMP/cap.cmds"
fvsv_check "CAP=100: 100 characters served, 101 refused once, a 1000-character line one error, 100 + CR refused (the CR counts), each next line served" \
    "sync⇥$x95|error⇥2⇥line-too-long⇥more than 100 characters|sync⇥ok1|error⇥4⇥line-too-long⇥more than 100 characters|sync⇥ok2|error⇥6⇥line-too-long⇥more than 100 characters|sync⇥ok3"
e95=$(printf 'é%.0s' {1..95})
{ printf 'sync\t%s\n' "$e95" "${e95}é"; } > "$TMP/cape.cmds"
fvsv_runf "$TMP/cape.cmds"
fvsv_check "the cap counts characters (UTF-8): 95 é after 'sync⇥' served (190 bytes), 96 refused" \
    "sync⇥$e95|error⇥2⇥line-too-long⇥more than 100 characters"
printf 'sync\t%s' "$x95" > "$TMP/cap1.cmds"
fvsv_runf "$TMP/cap1.cmds"
fvsv_check "CAP characters at the end of input without LF: served" "sync⇥$x95"
printf 'sync\t%s' "$x96" > "$TMP/cap2.cmds"
fvsv_runf "$TMP/cap2.cmds"
fvsv_check "CAP + 1 characters at the end of input without LF: line-too-long" 'error⇥1⇥line-too-long⇥more than 100 characters'
# 3- and 4-byte characters at the cap: bash < 5.3 reads bytes (fv.serve._readb),
# a read may end inside a character
c95=$(printf '€%.0s' {1..95}) d95=$(printf '\360\237\230\200%.0s' {1..95})
{ printf 'sync\t%s\n' "$c95" "${c95}€" "$c95"; printf 'sync\t%s€\n' "${c95:1}"; } > "$TMP/cap3.cmds"
fvsv_runf "$TMP/cap3.cmds"
fvsv_check "the cap counts characters (3-byte €): 95 after 'sync⇥' served (290 bytes), 96 refused, 95 again served, 95 ending in € served" \
    "sync⇥$c95|error⇥2⇥line-too-long⇥more than 100 characters|sync⇥$c95|sync⇥$c95"
# (a 4-byte character is 2 in ${#} where wchar_t is UTF-16: the Windows
# runtimes; M of them fill the line to 100 at most, X pads to 100 / 101)
d1=$'\360\237\230\200' w=${#d1}
m=$(( 95 / ${#d1} )) d95=''
for (( i = 0; i < m; i++ )); do d95+=$d1; done
printf -v x0 '%*s' $(( 95 - m * w )) ''; x0=${x0// /x}
{ printf 'sync\t%s\n' "$d95" "${d95}${x0}x" "${x0}${d95}"; } > "$TMP/cap4.cmds"
fvsv_runf "$TMP/cap4.cmds"
fvsv_check "the cap counts characters (4-byte, ${#d1} in \${#}): $m after 'sync⇥' served ($(( 5 + 4 * m )) bytes), one character more refused, padded to 100 ending in one served" \
    "sync⇥$d95|error⇥2⇥line-too-long⇥more than 100 characters|sync⇥${x0}${d95}"
# a field ending in a lead byte right before the LF: bash 5.1 / 5.2's UTF-8
# `read -n` took the LF into the character and read on into the next line
printf 'sync\t\303\nsync\ta\342\202\nsync\t\360\237\230\nsync\t\303\r\nsync\tok\n\303' > "$TMP/lead.cmds"
LEADW=$'sync⇥\303|sync⇥a\342\202|sync⇥\360\237\230|sync⇥\303|sync⇥ok|error⇥6⇥unknown-command⇥\303'
fvsv_runf "$TMP/lead.cmds"
fvsv_check "a lead byte (of 2, 3, 4 bytes) last before the LF, before CR LF, last in the input: each line its own" "$LEADW"

# slices: a writer that sends lines in pieces with pauses; the reader takes
# them with a timeout, as 5a-2's poll will (the partial line kept between
# calls); the partial line is checked after every call. Both timed reads:
# NSPLIT 0 (`read -n`, bash 5.3+) and 1 (the split read of bash < 5.3,
# whose `read -t -n` can eat the LF at a timeout: fv.serve._take)
NS0=$__FVS_NSPLIT
# the paths run: both on bash 5.3+; on 5.1 / 5.2 the split read only (their
# `read -t -n` eats an LF under load: forcing it would bring the flake back)
NSL='0 1'
if (( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 503 )); then NSL=1; fi
for ns in $NSL; do
    __FVS_NSPLIT=$ns
    kt_test_start "CAP=100, lines fed in slices [NSPLIT $ns]: a line in two halves is one line; an over-long one in slices is refused once, PART never exceeds the cap + 2 (SLACK) and holds nothing of a line being discarded; the next line is served"
    fv.serve._reset
    exec {sfd}< <(printf 'sync\tab'; sleep 0.3; printf 'cd\n'; sleep 0.2
        printf 'y%.0s' {1..70}; sleep 0.3; printf 'z%.0s' {1..70}; sleep 0.3; printf 'w%.0s' {1..70}; sleep 0.2
        printf '\nsync\tok\n')
    maxp=0 parts=0 n=0 rc=0 dkept=0
    : > "$TMP/slice.ev"
    while (( n++ < 2000 )); do
        fv.serve._take "$sfd" 0.05; rc=$?
        (( ${#__FVS_PART} > maxp )) && maxp=${#__FVS_PART}
        (( __FVS_DISC && ${#__FVS_PART} )) && dkept=$(( dkept + 1 ))
        if (( rc == 2 )); then (( ${#__FVS_PART} )) && parts=$(( parts + 1 )); continue; fi
        (( rc == 1 )) && break
        fv.serve._line "$REPLY" >> "$TMP/slice.ev"
    done
    exec {sfd}<&-
    mapfile -t ev < "$TMP/slice.ev"
    got=''; for l in "${ev[@]}"; do got+=${got:+|}${l//$T/⇥}; done
    if [[ $got == 'sync⇥abcd|error⇥2⇥line-too-long⇥more than 100 characters|sync⇥ok' ]] && (( maxp <= 102 && parts >= 1 && rc == 1 && dkept == 0 )); then
        kt_test_pass "max PART $maxp, $parts partial reads kept"
    else kt_test_fail "got [$got] max PART $maxp partial reads $parts rc $rc kept while discarding $dkept"; fi
done
# a slice that ends inside a character: 'sync⇥' + 94 € + 2 of the last €'s 3
# bytes, a pause, its last byte + LF: 100 characters, served (PART held 101
# by ${#}: refused under load before SLACK — CI, Git-bash and Cygwin)
c94=$(printf '€%.0s' {1..94})
for ns in $NSL; do
    __FVS_NSPLIT=$ns
    kt_test_start "CAP=100, a slice ends inside a 3-byte character at the cap [NSPLIT $ns]: the 100-character line served, then the next"
    fv.serve._reset
    exec {sfd}< <(printf 'sync\t%s\342\202' "$c94"; sleep 0.4; printf '\254\nsync\tok\n')
    n=0 rc=0 parts=0
    : > "$TMP/slice.ev"
    while (( n++ < 2000 )); do
        fv.serve._take "$sfd" 0.05; rc=$?
        if (( rc == 2 )); then (( ${#__FVS_PART} )) && parts=$(( parts + 1 )); continue; fi
        (( rc == 1 )) && break
        fv.serve._line "$REPLY" >> "$TMP/slice.ev"
    done
    exec {sfd}<&-
    mapfile -t ev < "$TMP/slice.ev"
    got=''; for l in "${ev[@]}"; do got+=${got:+|}${l//$T/⇥}; done
    if [[ $got == "sync⇥$c94€|sync⇥ok" ]] && (( rc == 1 )); then kt_test_pass "$parts partial reads kept"
    else kt_test_fail "got [${got:0:300}] rc $rc partial reads $parts"; fi
done
__FVS_NSPLIT=$NS0

# tfeed FILE [TIMEOUT] — fvsv_runf's events with the reader timed (fv.serve._take FD
# 0.05, rc 2 read on), as 5a-2's poll reads, FILE through a pipe (a file is
# never read split): a split read (NSPLIT 1) brings up to 4096 characters,
# several lines cut from BUF. TIMEOUT '': untimed (`read -n`; bash < 5.3:
# fv.serve._readb)
tfeed() {
    local l fd rc n=0 to=${2-0.05}
    fv.serve._reset
    exec {fd}< <(cat "$1")
    : > "$TMP/tfeed.ev"
    while (( n++ < 100000 )) && [[ -z $__FVS_QUIT ]]; do
        rc=0
        fv.serve._take "$fd" ${to:+"$to"} || rc=$?
        (( rc == 2 )) && continue
        (( rc == 1 )) && break
        fv.serve._line "$REPLY" >> "$TMP/tfeed.ev"
    done
    exec {fd}<&-
    mapfile -t FVSV_EV < "$TMP/tfeed.ev"
    FVSV_OUT=''
    for l in "${FVSV_EV[@]}"; do FVSV_OUT+=${FVSV_OUT:+|}${l//$'\t'/⇥}; done
}
# both timed paths give the untimed reader's events (the cap, CR, the last
# line without LF, NUL, UTF-8 and invalid bytes)
for f in cap cape cap1 cap2 cap3 cap4 lead nul utf inv; do
    fvsv_runf "$TMP/$f.cmds"
    want=$FVSV_OUT
    for ns in $NSL; do
        __FVS_NSPLIT=$ns
        tfeed "$TMP/$f.cmds"
        kt_test_start "the timed reader [NSPLIT $ns] on $f.cmds (CAP=$__FVS_CAP): the untimed reader's events"
        if [[ -n $want && $FVSV_OUT == "$want" ]]; then kt_test_pass "${FVSV_OUT:0:120}"; else kt_test_fail "got [${FVSV_OUT:0:300}] want [${want:0:300}]"; fi
    done
done
# the untimed reader in bytes (fv.serve._readb, NSPLIT 1) also on bash 5.3+
# (NSPLIT forced), over a file and a pipe: the same events
for f in cap cape cap1 cap2 cap3 cap4 lead nul utf inv; do
    __FVS_NSPLIT=$NS0
    fvsv_runf "$TMP/$f.cmds"
    want=$FVSV_OUT
    __FVS_NSPLIT=1
    fvsv_runf "$TMP/$f.cmds"
    got=$FVSV_OUT
    tfeed "$TMP/$f.cmds" ''
    kt_test_start "the untimed reader [NSPLIT 1: bytes] on $f.cmds, a file and a pipe (CAP=$__FVS_CAP): the events of NSPLIT $NS0"
    if [[ -n $want && $got == "$want" && $FVSV_OUT == "$want" ]]; then kt_test_pass "${FVSV_OUT:0:120}"
    else kt_test_fail "file [${got:0:300}] pipe [${FVSV_OUT:0:300}] want [${want:0:300}]"; fi
done
__FVS_NSPLIT=$NS0

# fv.serve._cut (the split read's cutter), the lost-LF regression: the LF a
# split read brings is a byte in BUF, never one a timeout can drop; the cap
# is checked on PART + BUF, also when it is crossed inside BUF
# cutseq — REPLY = each fv.serve._cut until BUF is empty: "rcN:LINE" (LF
# shown as ↵, CR as ␍) then "|PART=..|DISC=.."
cutseq() {
    local r='' l k=0
    while [[ -n $__FVS_BUF ]] && (( k++ < 50 )); do
        if fv.serve._cut; then l=${REPLY//$'\n'/↵}; r+="rc0:${l//$'\r'/␍} "; else r+='rc1 '; fi
    done
    REPLY="${r}PART=$__FVS_PART DISC=$__FVS_DISC"
}
cut1() {
    kt_test_start "$1"
    __FVS_PART=$2 __FVS_BUF=$3 __FVS_DISC=$4
    cutseq
    if [[ $REPLY == "$5" ]]; then kt_test_pass "$REPLY"; else kt_test_fail "got [$REPLY] want [$5]"; fi
}
__FVS_CAP=10
cut1 "_cut: several lines in BUF, one per call (the cap's line served, CAP + 1 refused), a partial left in PART" \
    '' $'ab\ncdef\n0123456789\n0123456789A\nxy' 0 'rc0:ab rc0:cdef rc0:0123456789 rc0:↵ rc1 PART=xy DISC=0'
cut1 "_cut: PART + the head up to LF at the cap: served, the rest kept" \
    '01234' $'56789\nn' 0 'rc0:0123456789 rc1 PART=n DISC=0'
cut1 "_cut: PART + the head up to LF at CAP + 1: refused, the rest kept" \
    '012345' $'6789A\nn' 0 'rc0:↵ rc1 PART=n DISC=0'
cut1 "_cut: PART + BUF without LF at CAP + 2: kept (SLACK: a character cut by a read may count as 3)" \
    '0123456' '789AB' 0 'rc1 PART=0123456789AB DISC=0'
cut1 "_cut: past CAP + 2 inside BUF without LF: DISC, PART emptied" \
    '0123456' '789ABC' 0 'rc1 PART= DISC=1'
cut1 "_cut: a discard goes on over BUF without LF (nothing kept)" \
    '' 'zzzzzzzzzzzzzzzzzzzz' 1 'rc1 PART= DISC=1'
cut1 "_cut: the LF ends a discard (one marker), the next line served" \
    '' $'zz\nok\n' 1 'rc0:↵ rc0:ok PART= DISC=0'
cut1 "_cut: an empty line, a CR kept, LF as the last byte" \
    '' $'\na\r\n' 0 'rc0: rc0:a␍ PART= DISC=0'
__FVS_CAP=$CAP0
kt_test_start "_cut in UTF-8 and C: the bytes kept (é, invalid bytes, an invalid lead byte before a backslash: a UTF-8 %% changes it), the same in both locales"
r=''
for loc in C.UTF-8 C; do
    __FVS_PART='' __FVS_DISC=0 __FVS_BUF=$'\303\251\377x\n\303\251y\n\\\\\346\\\\\n'
    ( LC_ALL=$loc; cutseq; printf '%s|' "$REPLY" ) > "$TMP/cut.loc" 2>/dev/null
    r+="$(<"$TMP/cut.loc")"
done
w=$'rc0:\303\251\377x rc0:\303\251y rc0:\\\\\346\\\\ PART= DISC=0|'
if [[ $r == "$w$w" ]]; then kt_test_pass ok; else kt_test_fail "got [$r]"; fi
__FVS_BUF='' __FVS_PART=''

kt_test_start "the split read over a pipe [NSPLIT 1]: two lines and a part in one read; the line comes from BUF, the part waits in PART across timeouts, its end and the next line come together; then the end"
fv.serve._reset
__FVS_NSPLIT=1
# (each piece where no deadline can cut it: a timed read takes a byte at a
# time and checks its deadline after each, so a piece that comes just
# before one is split anywhere — a slow runner gave rc2[sync⇥bc]. The first
# piece is in the pipe before the first take, whose read ends at its 0.5 s
# with the writer still there; the second is written once two timeouts
# kept the part, and its take waits up to 5 s: its read ends at the
# writer's end)
rm -f "$TMP/w1" "$TMP/r1"
exec {sfd}< <(printf 'sync\ta\nsync\tb'; : > "$TMP/w1"; for (( i = 0; i < 3000; i++ )); do [[ -e $TMP/r1 ]] && break; sleep 0.01; done; printf 'c\nsync\td\n')
for (( i = 0; i < 500; i++ )); do [[ -e $TMP/w1 ]] && break; sleep 0.01; done
r='' n=0 n2=0 to=0.5
while (( n++ < 400 )); do
    fv.serve._take "$sfd" "$to"; rc=$?
    if (( rc == 2 )); then
        [[ $r == *"rc2[$__FVS_PART] " ]] || r+="rc2[$__FVS_PART] "
        if (( ++n2 == 2 )); then : > "$TMP/r1"; to=5; fi
        continue
    fi
    if (( rc == 1 )); then r+="rc1 eof=$__FVS_EOF buf=[$__FVS_BUF]"; break; fi
    r+="rc$rc:$REPLY "
    if [[ -n $__FVS_BUF ]]; then r+="buf[$__FVS_BUF] "; fi
    if (( ! n2 )); then to=0.05; fi
done
: > "$TMP/r1"
exec {sfd}<&-
__FVS_NSPLIT=$NS0
r=${r//$T/⇥} r=${r//$'\n'/↵}
if [[ $r == 'rc0:sync⇥a buf[sync⇥b] rc2[sync⇥b] rc0:sync⇥bc buf[sync⇥d↵] rc0:sync⇥d rc1 eof=1 buf=[]' ]]; then kt_test_pass "$r"; else kt_test_fail "$r"; fi

kt_test_start "a file is never read split [NSPLIT 1]: a timed take reads up to the LF, nothing ahead (the fd's offset: the next line is still there)"
fv.serve._reset
__FVS_NSPLIT=1
printf 'sync\tf1\nsync\tf2\n' > "$TMP/f12.cmds"
exec {sfd}< "$TMP/f12.cmds"
fv.serve._take "$sfd" 0.05; rc=$?
IFS= read -r -u "$sfd" next || next='(none)'
exec {sfd}<&-
s="rc$rc:${REPLY//$T/⇥} buf=[$__FVS_BUF] next=${next//$T/⇥}"
__FVS_NSPLIT=$NS0
fv.serve._reset
if [[ $s == 'rc0:sync⇥f1 buf=[] next=sync⇥f2' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

# takew FD — fv.serve._take FD 0.05 again while it times out (rc 2: a loaded
# runner's writer may come late; CI FreeBSD), 5 s at most
takew() { local k r; for (( k = 0; k < 100; k++ )); do fv.serve._take "$1" 0.05; r=$?; (( r == 2 )) || return $r; done; return 2; }

# (`read` wrapped by a function for the takes: the flags of each read it ran)
kt_test_start "a file is read untimed on every bash [NSPLIT 0 and 1]: a timed take (0.05 and TIMEOUT 0) gives no -t to the read of a regular file; a pipe's still has it"
fv.serve._reset
RDARGS=()
read() { local __a; printf -v __a ' %s' "$@"; if [[ $__a != *' -t 0 '* ]]; then RDARGS+=("$__a "); fi; builtin read "$@"; }
s=''
for ns in 0 1; do
    __FVS_NSPLIT=$ns
    exec {sfd}< "$TMP/f12.cmds"
    RDARGS=(); fv.serve._take "$sfd" 0.05; r1=$?; fv.serve._take "$sfd" 0; r2=$?
    printf -v a '%s' "${RDARGS[@]}"
    exec {sfd}<&-
    fv.serve._reset
    exec {sfd}< <(printf 'sync\tp\n')
    RDARGS=(); takew "$sfd"; r3=$?
    printf -v b '%s' "${RDARGS[@]}"
    exec {sfd}<&-
    fv.serve._reset
    s+="ns$ns:$r1$r2$r3:"
    [[ $a == *' -t '* || $a != *'-u'* ]] && s+="file-timed[$a]" || s+=file-untimed
    [[ $b == *' -t '* ]] && s+=",pipe-timed " || s+=",pipe-untimed[$b] "
done
unset -f read
__FVS_NSPLIT=$NS0
if [[ $s == 'ns0:000:file-untimed,pipe-timed ns1:000:file-untimed,pipe-timed ' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

# (a named FIFO's /dev/fd/N is neither -p nor -S nor -t on the Windows
# runtimes: the split read is chosen by "not a regular file")
ff=$TMP/take.fifo; rm -f -- "$ff"
if mkfifo "$ff" 2>/dev/null; then
    kt_test_start "a named FIFO takes the split read [NSPLIT 1] (-d '' -n 4096), \`read -n\` [NSPLIT 0]; its lines come whole"
    read() { local __a; printf -v __a ' %s' "$@"; if [[ $__a != *' -t 0 '* ]]; then RDARGS+=("$__a "); fi; builtin read "$@"; }
    s=''
    for ns in 1 0; do
        __FVS_NSPLIT=$ns
        fv.serve._reset
        # (the writer keeps its end open until both takes are done, at most
        # 10 s: on macOS a writer that opened, wrote and closed before the
        # reader's blocked open woke left that open waiting for good — a CI
        # 900 s TIMEOUT, found by the gate's hang.txt; as in fv.dlg 014)
        rm -f -- "$TMP/fftaken"
        ( exec 3>"$ff"; printf 'sync\tq1\nsync\tq2\n' >&3
          for (( i = 0; i < 200; i++ )); do [[ -e $TMP/fftaken ]] && break; sleep 0.05; done ) &
        exec {sfd}< "$ff"
        RDARGS=(); takew "$sfd"; r1=$?; l1=$REPLY; takew "$sfd"; r2=$?; l2=$REPLY
        : > "$TMP/fftaken"
        printf -v a '%s' "${RDARGS[@]}"
        exec {sfd}<&-
        wait
        [[ $a == *" -d  -n 4096 "* ]] && k=split || k=line
        s+="ns$ns:$r1$r2:$k:${l1//$T/⇥},${l2//$T/⇥} "
    done
    unset -f read
    rm -f -- "$ff"
    __FVS_NSPLIT=$NS0
    fv.serve._reset
    if [[ $s == 'ns1:00:split:sync⇥q1,sync⇥q2 ns0:00:line:sync⇥q1,sync⇥q2 ' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi
else
    kt_test_start "a named FIFO takes the split read"; kt_test_pass "SKIP: ENV: no mkfifo"
fi

kt_test_start "fv.serve._poll takes the lines waiting in BUF while nothing waits in the pipe (no read -t 0 in their way)"
fv.serve._reset
IFD0=$__FVS_IFD
exec {sfd}< <(sleep 0.5)
__FVS_IFD=$sfd __FVS_BUF=$'sync\tx\nsync\ty\nsync\tz'
fv.serve._poll
s="qt=$__FVS_QT q=${__FVS_Q[0]//$T/⇥},${__FVS_Q[1]//$T/⇥} part=[${__FVS_PART//$T/⇥}] buf=[$__FVS_BUF] more=$__FVS_MORE"
exec {sfd}<&-
__FVS_IFD=$IFD0
fv.serve._reset
if [[ $s == 'qt=2 q=sync⇥x,sync⇥y part=[sync⇥z] buf=[] more=1' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_start "the real cap: 65536 characters served, 65537 and 70000 refused once each, the next line served"
{ printf 'sync\t%065531d\n' 0; printf 'sync\t%065532d\n' 0; printf 'sync\t%070000d\n' 0; printf 'sync\tok\n'; } > "$TMP/big.cmds"
fvsv_runf "$TMP/big.cmds"
z=$(printf '%065531d' 0)
if [[ ${#FVSV_EV[@]} == 4 && ${FVSV_EV[0]} == "sync${T}$z" && $FVSV_OUT == *'|error⇥2⇥line-too-long⇥more than 65536 characters|error⇥3⇥line-too-long⇥more than 65536 characters|sync⇥ok' ]]; then
    kt_test_pass ok
else kt_test_fail "n ${#FVSV_EV[@]} [${FVSV_OUT:65530:200}]"; fi

for ns in $NSL; do
    __FVS_NSPLIT=$ns
    kt_test_start "TIMEOUT 0 [NSPLIT $ns] (read -t 0 reads nothing): nothing waiting yet -> rc 2, no end of input, no line; a waiting line is read; the end -> rc 1"
    fv.serve._reset
    exec {sfd}< <(sleep 0.4; printf 'sync\tlate\n')
    r='' n=0 early=0
    while (( n++ < 400 )); do
        fv.serve._take "$sfd" 0; rc=$?
        if (( rc == 2 )); then (( __FVS_EOF )) && break; early=$(( early + 1 )); sleep 0.02; continue; fi
        r+="rc$rc:${REPLY//$T/⇥}"
        break
    done
    fv.serve._take "$sfd" 0; rc2=$?
    while (( rc2 == 2 && n++ < 800 )); do sleep 0.02; fv.serve._take "$sfd" 0; rc2=$?; done
    exec {sfd}<&-
    r+=" then rc$rc2 eof=$__FVS_EOF seq=$__FVS_SEQ"
    if [[ $r == 'rc0:sync⇥late then rc1 eof=1 seq=0' ]] && (( early >= 1 )); then kt_test_pass "$early empty polls; $r"; else kt_test_fail "early $early: $r"; fi
done
__FVS_NSPLIT=$NS0

kt_test_section "002: the injection corpus (§6.3, F-P5-2)"
CORPUS=('$(touch PWNED)' '`touch PWNED`' 'a[$(touch PWNED)]' 'x;touch PWNED' 'x|touch PWNED' 'x&&touch PWNED'
    '${PWNED:=1}' '${x[$(touch PWNED)]}' 'PWNED[$(touch PWNED)]' '1+a[$(touch PWNED)]' '$((a[$(touch PWNED)]))'
    '%s%n%s' '%n' '%q%b\' '*' '?' '[a]' '-n' '-v' '--' '-e' ']' "'" '"' '\$(touch PWNED)' $'$(touch PWNED)\n'
    $'a\tb[$(touch PWNED)]' '<(touch PWNED)' '>PWNED' 'a b' '~' '!!' 'x#y')
fv.serve._reset
fv.serve._idNew keep dialog > /dev/null
fvsv_state; st0=$REPLY
bad= n=0
for c in "${CORPUS[@]}"; do
    fv.serve._esc "$c"; e=$REPLY
    printf -v q '%q' "$c"
    # every field of every 5a-1 command, the verb included
    printf '%s\n' "$e" "hello${T}$e" "sync${T}$e" "quit${T}$e" "sync${T}$e${T}$e" > "$TMP/inj.cmds"
    __FVS_SEQ=0 __FVS_EOF=0
    fv.serve._feed 0 < "$TMP/inj.cmds" > "$TMP/inj.ev"
    mapfile -t ev < "$TMP/inj.ev"
    fv.serve._esc "${c:0:64}"; e64=$REPLY
    [[ ${ev[0]-} == "error${T}1${T}unknown-command${T}$e64" ]] || bad+=" verb:$q[${ev[0]-}]"
    [[ ${ev[1]-} == "error${T}2${T}bad-number${T}VERSION '"* ]] || bad+=" hello:$q[${ev[1]-}]"
    [[ ${ev[2]-} == "sync${T}$e" ]] || bad+=" sync:$q[${ev[2]-}]"
    [[ ${ev[3]-} == "error${T}4${T}bad-args${T}"* && ${ev[4]-} == "error${T}5${T}bad-args${T}"* && ${#ev[@]} == 5 ]] || bad+=" args:$q"
    # the sync token comes back exactly (unescaped by the server's own split)
    fv.serve._split "${ev[2]-}" && [[ ${__FVS_F[1]-} == "$c" ]] || bad+=" exact:$q"
    # as an id, a key, a command name, a number of every kind
    fv.serve._idNew "$c" dialog > "$TMP/inj.ev" && bad+=" idNew:$q"
    fv.serve._id "$c" >> "$TMP/inj.ev" && bad+=" id:$q"
    fv.serve._idFree "$c"
    fv.serve._keyok "$c" && bad+=" key:$q"
    fv.serve._cmdok "$c" && bad+=" cmd:$q"
    for k in "${!__FVS_RANGE[@]}"; do fv.serve._numf nv "$c" "$k" N && bad+=" num:$k:$q"; done
    mapfile -t ev < "$TMP/inj.ev"
    [[ ${ev[0]-} == "error${T}5${T}bad-id${T}"* && ${ev[1]-} == "error${T}5${T}bad-id${T}"* ]] || bad+=" idmsg:$q[${ev[*]}]"
    fvsv_state
    [[ $REPLY == "$st0" ]] || bad+=" state:$q[$REPLY]"
    n=$(( n + 1 ))
done
kt_test_start "${#CORPUS[@]} corpus values as the verb, hello's VERSION, sync's token, an extra field, an id (idNew / id / idFree), a key and command name, a number of every kind: answered as data, the token exact, no file, no variable, the state unchanged"
if [[ -z $bad && $n == "${#CORPUS[@]}" && ! -e PWNED && ! -e $TMP/PWNED && -z ${PWNED+x} ]]; then kt_test_pass "$n rounds"; else kt_test_fail "rounds $n ${bad:0:600} file:$(ls PWNED "$TMP/PWNED" 2>/dev/null) var:${PWNED-unset}"; fi

kt_test_start "the id table: idNew / id / idFree on good ids, id-in-use, unknown-id, the reverse map follows"
fv.serve._reset
{ fv.serve._idNew w.1 dialog; a=$REPLY; fv.serve._idNew _x-2 input; b=$REPLY
  fv.serve._idNew w.1 dialog; fv.serve._id _x-2; c=$REPLY; fv.serve._idFree w.1; fv.serve._id w.1
  fv.serve._idNew "$(printf 'i%.0s' {1..64})" text; fv.serve._idNew "$(printf 'i%.0s' {1..65})" text; fv.serve._idNew 9a text; } > "$TMP/id.ev"
mapfile -t ev < "$TMP/id.ev"
fvsv_state
i64=$(printf 'i%.0s' {1..64})
s="$a $b $c ${__FVS_V2ID[__fvs_2]-} ${__FVS_V2ID[__fvs_1]-gone} ${__FVS_KIND[$i64]-} ${#ev[@]} ${ev[0]//$T/⇥} ${ev[1]//$T/⇥} ${ev[2]//$T/⇥} ${ev[3]//$T/⇥}"
if [[ $s == "__fvs_1 __fvs_2 __fvs_2 _x-2 gone text 4 error⇥0⇥id-in-use⇥w.1 error⇥0⇥unknown-id⇥w.1 error⇥0⇥bad-id⇥$i64 error⇥0⇥bad-id⇥9a" ]]; then kt_test_pass "$REPLY"; else kt_test_fail "$s"; fi

kt_test_start "names: kb… / cm… patterns (a caller's nocasematch does not widen the prefix)"
r=''
for k in kbF5 kbCtrlA kbA kb 'kb-x' KBF5 "kb$(printf 'a%.0s' {1..24})" "kb$(printf 'a%.0s' {1..25})" 'kbé'; do fv.serve._keyok "$k" && r+=1 || r+=0; done
r+=' '
for k in cmOK cmMy_Cmd cm cmA-b CMOK "cm$(printf 'a%.0s' {1..40})" "cm$(printf 'a%.0s' {1..41})"; do fv.serve._cmdok "$k" && r+=1 || r+=0; done
shopt -s nocasematch; fv.serve._keyok KBF5 && r+=' wide' || r+=' strict'; fv.serve._cmdok CMOK && r+=' wide' || r+=' strict'; shopt -u nocasematch
if [[ $r == '111000100 1100010 strict strict' ]]; then kt_test_pass "$r"; else kt_test_fail "$r"; fi

kt_test_section "002: the number corpus (H1, §6.3)"
# model VALUE LO HI — REPLY = the number, or "bad" (the test's own reading:
# a regex, the digits' value without the sign, then the sign)
model() {
    if [[ ! $1 =~ ^(-?)([0123456789]{1,6})$ ]]; then REPLY=bad; return; fi
    local n=$(( 10#${BASH_REMATCH[2]} ))
    [[ -n ${BASH_REMATCH[1]} ]] && n=$(( -n ))
    if (( n < $2 || n > $3 )); then REPLY=bad; else REPLY=$n; fi
}
NUMS=(-5 -0 0 000000 0012 -0012 +5 1000000 999999 -999999 1e3 ' 5' '5 ' 0x10 08 009 '' - -- --5 '5-' 1.5 99999999999999999999
    -9223372036854775808 'a[$(touch PWNED)]' '1+1' 'x' $'5\n' '٣' 'PWNED=1' '__FVS_NV=99' '__FVS_NV+=99' 'nv=5')
bad='' n=0 m=0 nv0=$__FVS_NV
for k in "${!__FVS_RANGE[@]}"; do
    r=${__FVS_RANGE[$k]}; lo=$(( ${r% *} )) hi=$(( ${r#* } ))
    for v in "${NUMS[@]}" $(( lo - 1 )) "$lo" "$hi" $(( hi + 1 )); do
        n=$(( n + 1 ))
        nv=unset __FVS_BAD=''
        if fv.serve._numf nv "$v" "$k" F; then got=$nv; else got=bad; fi
        model "$v" "$lo" "$hi"
        printf -v q '%q' "$v"
        [[ $got == "$REPLY" ]] || bad+=" $k:$q=$got/$REPLY"
        if [[ $got == bad ]]; then
            [[ $__FVS_BAD == "F '${v:0:64}'" || $__FVS_BAD == "F $v not in $lo..$hi" ]] || bad+=" $k:$q:why[$__FVS_BAD]"
        fi
        m=$(( m + 1 ))
    done
done
kt_test_start "every kind × the corpus and its bounds ± 1 ($m checks): accepted exactly when -?[0-9]{1,6} and in range, the value by the sign split, the refusal names the field; no file"
if [[ -z $bad && $m == $(( ${#__FVS_RANGE[@]} * (${#NUMS[@]} + 4) )) && ! -e PWNED && -z ${PWNED+x} && $__FVS_NV == "$nv0" ]]; then kt_test_pass ok; else kt_test_fail "rounds $m of $n ${bad:0:600}"; fi

kt_test_start "golden rows: 0012 -> 12, -0012 -> -12, 08 -> 8 (not octal), -0 -> 0, 000000 -> 0; W 81 on an 80-column screen; W 'abc'"
r=''
for v in 0012 -0012 08 -0 000000; do fv.serve._num nv "$v" -999999 999999 X; r+="$nv "; done
fv.serve._numf nv 81 win.w W; r+="[$__FVS_BAD] "
fv.serve._numf nv abc win.w W; r+="[$__FVS_BAD]"
if [[ $r == "12 -12 8 0 0 [W 81 not in 4..80] [W 'abc']" ]]; then kt_test_pass "$r"; else kt_test_fail "$r"; fi

kt_test_start "the range follows the screen size (W 120 refused at 80 columns, accepted at 132)"
r=''
fv.serve._numf nv 120 win.w W && r+=ok || r+=no
FV_SCREEN_W=132; fv.serve._numf nv 120 win.w W && r+=" ok" || r+=" no"; fv.serve._numf nv 131 click.x X && r+=" ok" || r+=" no"
FV_SCREEN_W=80
if [[ $r == 'no ok ok' ]]; then kt_test_pass "$r"; else kt_test_fail "$r"; fi

kt_test_start "targets: a caller's __fvs_r / __fvs_d / __fvs_nv receive the value; the functions' own locals (__fvs_num_* / __fvs_numf_*) are refused (rc 2, stderr); an unknown kind: rc 2, stderr, the target untouched"
r=''
t1() { local __fvs_r=x __fvs_d=x __fvs_nv=x; fv.serve._numf __fvs_r 7 ctl.x X; fv.serve._numf __fvs_d 8 ctl.x X; fv.serve._num __fvs_nv 9 0 9 X; r+="$__fvs_r $__fvs_d $__fvs_nv"; }
t1
fv.serve._numf __fvs_num_v 7 ctl.x X 2> "$TMP/t.err"; r+=" rc$?"
fv.serve._num __fvs_numf_r 7 0 9 X 2>> "$TMP/t.err"; r+=" rc$?"
nv=keep; fv.serve._numf nv 7 no.such X 2>> "$TMP/t.err"; r+=" rc$? $nv"
mapfile -t e < "$TMP/t.err"
r+=" ${#e[@]} ${e[2]-}"
if [[ $r == '7 8 9 rc2 rc2 rc2 keep 3 fv.serve: internal: no range for the kind no.such' ]]; then kt_test_pass "$r"; else kt_test_fail "$r [${e[*]}]"; fi

kt_test_start "the range's bounds survive a caller's IFS (IFS=0: LO 0 kept)"
IFS=0; fv.serve._numf nv 0 ctl.x X; r="rc$? $nv"; fv.serve._numf nv 0 index I; r+=" rc$? $nv"; IFS=$' \t\n'
if [[ $r == 'rc0 0 rc0 0' ]]; then kt_test_pass "$r"; else kt_test_fail "$r [$__FVS_BAD]"; fi

: > "$TMP/numw.cmds"
for v in -5 -0 0 000000 +5 1000000 1e3 'a[$(touch PWNED)]' 0001 0012 1; do printf 'hello\t%s\n' "$v" >> "$TMP/numw.cmds"; done
fvsv_runf "$TMP/numw.cmds"
fvsv_check "at the wire: hello VERSION with the corpus (bad-number names VERSION; 0001 is 1; 0012 is a version mismatch and ends the session)" \
    "error⇥1⇥bad-number⇥VERSION -5 not in 1..999999|error⇥2⇥bad-number⇥VERSION -0 not in 1..999999|error⇥3⇥bad-number⇥VERSION 0 not in 1..999999|error⇥4⇥bad-number⇥VERSION 000000 not in 1..999999|error⇥5⇥bad-number⇥VERSION '+5'|error⇥6⇥bad-number⇥VERSION '1000000'|error⇥7⇥bad-number⇥VERSION '1e3'|error⇥8⇥bad-number⇥VERSION 'a[\$(touch PWNED)]'|hello⇥fvserve⇥1⇥80⇥24|error⇥10⇥version⇥server speaks 1"

kt_test_section "002: the clients of §1.6 (bash) and §1.7 (python)"
# §1.6's helpers, verbatim but for the coprocess: FV[1] writes a command
# file, FV[0] reads the events the server wrote
fv_send() {                                # fv_send FIELD... — one command line
    local f l=''
    for f; do
        f=${f//\\/\\\\}; f=${f//$'\t'/\\t}; f=${f//$'\n'/\\n}
        l+=${l:+$'\t'}${f:-'\-'}
    done
    printf '%s\n' "$l" >&"${FV[1]}"
}
fv_unesc() {                               # REPLY = the field $1 unescaped; rc 1 = a bad escape
    local s=$1 o=''
    [[ $s == '\-' ]] && { REPLY=''; return 0; }
    while [[ $s == *\\* ]]; do
        o+=${s%%\\*} s=${s#*\\}
        case ${s:0:1} in t) o+=$'\t' ;; n) o+=$'\n' ;; \\) o+='\' ;; *) return 1 ;; esac
        s=${s:1}
    done
    REPLY=$o$s
}
fv_read() {                                # EV = the next event's fields
    IFS=$'\t' read -r -a EV -u "${FV[0]}" || return
    local i
    for i in "${!EV[@]}"; do [[ ${EV[i]} == *\\* ]] && fv_unesc "${EV[i]}" && EV[i]=$REPLY; done
    return 0
}
# (the CR value is built outside the ( ): MSYS / Cygwin bashes drop the CR of a literal
# $'\r' inside a compound assignment, so $'a\rb' there was ab, fv ledger RA-2)
CR=$'\r'
BV=('' 'a b' $'\t' $'\n' '\' 'C:\data' '\-' '&' 'x\ty' "a${CR}b" '%s%n' 'é€' ' lead' 'trail ' '-' '#hash' '\\t' $'\t\t' '$(touch PWNED)')
exec {cfd}> "$TMP/bash.cmds"
FV=(-1 "$cfd")
for v in "${BV[@]}"; do fv_send sync "$v"; done
fv_send sync 'a' '' 'b'
exec {cfd}>&-
fv.serve._reset
fv.serve._feed 0 < "$TMP/bash.cmds" > "$TMP/bash.ev"
exec {efd}< "$TMP/bash.ev"
FV=("$efd" -1)
bad='' i=0
(( ${#BV[9]} == 3 )) || bad+=" [BV[9] lost its CR: ${#BV[9]} characters]"
while fv_read; do
    if (( i < ${#BV[@]} )); then
        [[ ${#EV[@]} == 2 && ${EV[0]} == sync && ${EV[1]} == "${BV[i]}" ]] || { printf -v q '%q' "${BV[i]}"; bad+=" $q:[${EV[*]}]"; }
    else
        [[ ${EV[*]} == "error $(( ${#BV[@]} + 1 )) bad-args sync takes at most 1 fields (got 3)" ]] || bad+=" last:[${EV[*]}]"
    fi
    i=$(( i + 1 ))
done
exec {efd}<&-
kt_test_start "§1.6's fv_send / fv_read through the server: ${#BV[@]} values come back exactly (IFS=TAB read -a keeps every field: no field is empty on the wire; it is not byte-exact after an invalid UTF-8 lead byte followed by byte 0x01 or 0x7f — README, for 5c-1)"
if [[ -z $bad && $i == $(( ${#BV[@]} + 1 )) && ! -e PWNED ]]; then kt_test_pass "$i events"; else kt_test_fail "events $i:${bad:0:500}"; fi

# §1.7's esc / unesc, verbatim, in a file run with -I (never -c / stdin)
PY='' PYWHY='no python 3.8+'
printf 'import sys\nprint("ok" if sys.version_info >= (3, 8) else "old")\n' > "$TMP/pyv.py"
for p in python3 python; do
    type -P "$p" >/dev/null 2>&1 || continue
    if [[ $(cd "$TMP" && "$p" -I pyv.py 2>/dev/null) == ok* ]]; then PY=$p; break; fi
done
cat > "$TMP/rt.py" <<'EOF'
import sys
_UN = {'t': '\t', 'n': '\n', '\\': '\\'}
def esc(f):
    f = str(f)
    return '\\-' if f == '' else f.replace('\\', '\\\\').replace('\t', '\\t').replace('\n', '\\n')
def unesc(f):                                  # ValueError on every bad escape
    if f == '\\-': return ''
    out, i = [], 0
    while i < len(f):
        if f[i] != '\\': out.append(f[i]); i += 1; continue
        if i + 1 >= len(f) or f[i + 1] not in _UN:     # a lone trailing backslash too
            raise ValueError('bad escape in %r' % f)
        out.append(_UN[f[i + 1]]); i += 2
    return ''.join(out)
VALUES = ['', 'a b', '\t', '\n', '\\', 'C:\\data', '\\-', '&', 'x\\ty', 'a\rb', '%s%n', '\u00e9\u20ac',
          '\udcff\udcfe', ' lead', 'trail ', '-', '#hash', '\\\\t', '\t\t', '$(touch PWNED)']
if sys.argv[1] == 'write':
    with open(sys.argv[2], 'wb') as o:
        for v in VALUES:
            o.write(('\t'.join(map(esc, ['sync', v])) + '\n').encode('utf-8', 'surrogateescape'))
        o.write(b'sync\t\r\n')                 # a real empty field, CR LF as a text-mode pipe writes
else:
    got = []
    with open(sys.argv[2], 'rb') as i:
        for raw in i:
            line = raw.decode('utf-8', 'surrogateescape').rstrip('\n')
            got.append([unesc(x) for x in line.split('\t')])
    want = [['sync', v] for v in VALUES] + [['sync', '']]
    bad = [repr((w, g)) for w, g in zip(want, got) if w != g]
    for b in ('\\q', 'a\\', '\\', 'a\\-', '\\-x', '\\r'):
        try:
            unesc(b); bad.append('accepted ' + repr(b))
        except ValueError:
            pass
    if len(got) != len(want): bad.append('count %d' % len(got))
    print('ok %d' % len(got) if not bad else 'bad ' + ' '.join(bad))
EOF
kt_test_start "§1.7's esc / unesc through the server (surrogateescape bytes, CR LF, a real empty field; ValueError for each bad escape)"
if [[ -z $PY ]]; then
    kt_test_pass "SKIP: ENV: $PYWHY"
else
    o1=$(cd "$TMP" && "$PY" -I rt.py write py.cmds 2>&1)
    fv.serve._reset
    fv.serve._feed 0 < "$TMP/py.cmds" > "$TMP/py.ev"
    o2=$(cd "$TMP" && "$PY" -I rt.py check py.ev 2>&1); o2=${o2%$'\r'}
    if [[ -z $o1 && $o2 == "ok 21" && ! -e PWNED ]]; then kt_test_pass "$PY: $o2"; else kt_test_fail "write [$o1] check [${o2:0:500}]"; fi
fi

kt_test_log "002_Wire.sh completed"
