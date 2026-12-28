#!/usr/bin/env bash
# 009_Sort.sh - the panel model's sort modes (stage 4; PLAN §5.3) on
# injected listings (no huge files; fm_init loads the unit in this shell, so
# mutants.sh reaches every assertion):
#   * name, unsorted, ext (the extensions in bytes: case and UTF-8; a dot
#     name has none), size, mtime; each reversed; dirs first on and off;
#     `..` first in every mode; ties in name order (reversed: backwards);
#   * size / mtime keys of 128 TiB (140737488355328) and mtimes before 1970
#     through the sparse sort (no fork: a logging `sort` shim first on PATH
#     sees no call);
#   * the `sort -z` path, one call each: a key range past 2^62 / M, a
#     19-digit key, keys with a leading zero (octal to bash), non-number
#     keys (after the numbers, in name order) —
#     the caller returns normally, nothing on stderr; SZT lowered: the same
#     order as the sparse sort's, ties past index 9 in name order; a SZT or
#     SLICE that is not a number: the default, no arithmetic on it;
#   * links (kind l) to a folder among the folders for dirs first, to a file
#     not; the last dot's extension (a.z.b: b); no rows: focus 0;
#   * 2000 entries of one extension: order kept, no fork (no timing);
#   * fv.fm._ssort under set -o posix in en_US.UTF-8 (SKIP where the test
#     builtin does not collate); the sort found on PATH: not in System32 /
#     SysWOW64, not a folder; none: name order.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP

# the sort shim: every call logged, then the real sort
mkdir -p "$TMP/shim"
: > "$TMP/shim/.fmt-shim"
fmt__which sort "$TMP/shim" || { kt_test_fail "no sort on PATH"; exit 1; }
printf '#!%s\nprintf "x\\n" >> %q\nexec %q "$@"\n' "$BASH" "$TMP/shim/log" "$REPLY" > "$TMP/shim/sort"
chmod +x "$TMP/shim/sort"
PATH="$TMP/shim:$PATH"
# nsort — REPLY = the sort calls logged so far; the log emptied
nsort() {
    local -a l=()
    if [[ -f $TMP/shim/log ]]; then mapfile -t l < "$TMP/shim/log"; fi
    REPLY=${#l[@]}
    : > "$TMP/shim/log"
}

# inj SPEC... — panel 0's listing := the SPECs NAME/KIND/SIZE/MTIME[/1] (in
# that order: name order; a 5th field 1: a link to a folder, _ld), `..`
# appended (UP), the focus on row 0, the settings at their defaults; then
# fv.fm._view
inj() {
    local s
    __FMFV_0_name=() __FMFV_0_kind=() __FMFV_0_size=() __FMFV_0_mtime=() __FMFV_0_mode=() __FMFV_0_dn=() __FMFV_0_ld=()
    for s; do
        IFS=/ read -r -a f <<< "$s"
        __FMFV_0_name+=("${f[0]}") __FMFV_0_kind+=("${f[1]}") __FMFV_0_size+=("${f[2]-}") __FMFV_0_mtime+=("${f[3]-}") __FMFV_0_mode+=(644)
        if [[ ${f[4]-} == 1 ]]; then __FMFV_0_ld[${#__FMFV_0_name[@]} - 1]=1; fi
    done
    __FV_FM_UP[0]=${#__FMFV_0_name[@]}
    __FMFV_0_name+=(..) __FMFV_0_kind+=(d) __FMFV_0_size+=('') __FMFV_0_mtime+=('') __FMFV_0_mode+=('')
    __FV_FM_FOC[0]=0 __FV_FM_TOP[0]=0 __FV_FM_SORT[0]=name __FV_FM_REV[0]=0 __FV_FM_DF[0]=1 __FV_FM_HID[0]=1 __FV_FM_SZT=20000
    fv.fm._view 0
}
# order MODE REV DF — REPLY = the rows joined by '|' after those settings
order() {
    __FV_FM_SORT[0]=$1 __FV_FM_REV[0]=$2 __FV_FM_DF[0]=$3
    fv.fm._view 0
    local IFS='|'
    REPLY="${__FMFV_0_dn[*]}"
}
# want MODE REV DF EXPECTED — one assertion
want() {
    order "$1" "$2" "$3"
    kt_test_start "sort $1, reversed $2, dirs first $3"
    if [[ $REPLY == "$4" ]]; then kt_test_pass "$REPLY"; else kt_test_fail "got [$REPLY] want [$4]"; fi
}

kt_test_section "009: the modes (one listing)"
# name order (bytes): .f B.c a.txt c d1 e.tar.gz z.c
inj .f/f/5/-100 B.c/f/10/100 a.txt/f/30/300 c/f/20/200 d1/d/0/50 e.tar.gz/f/10/400 z.c/f/20/0
nsort
want name 0 1 '..|d1|.f|B.c|a.txt|c|e.tar.gz|z.c'
want name 1 1 '..|d1|z.c|e.tar.gz|c|a.txt|B.c|.f'
want name 0 0 '..|.f|B.c|a.txt|c|d1|e.tar.gz|z.c'
want name 1 0 '..|z.c|e.tar.gz|d1|c|a.txt|B.c|.f'
want unsorted 0 1 '..|d1|.f|B.c|a.txt|c|e.tar.gz|z.c'
# sizes: .f 5, B.c 10 = e.tar.gz 10, c 20 = z.c 20, a.txt 30 (ties: name order)
want size 0 1 '..|d1|.f|B.c|e.tar.gz|c|z.c|a.txt'
want size 1 1 '..|d1|a.txt|z.c|c|e.tar.gz|B.c|.f'
want size 0 0 '..|d1|.f|B.c|e.tar.gz|c|z.c|a.txt'
want size 1 0 '..|a.txt|z.c|c|e.tar.gz|B.c|.f|d1'
# mtimes: .f -100, z.c 0, d1 50, B.c 100, c 200, a.txt 300, e.tar.gz 400
want mtime 0 1 '..|d1|.f|z.c|B.c|c|a.txt|e.tar.gz'
want mtime 1 1 '..|d1|e.tar.gz|a.txt|c|B.c|z.c|.f'
want mtime 0 0 '..|.f|z.c|d1|B.c|c|a.txt|e.tar.gz'
# extensions: '' (.f, c, d1) < c (B.c, z.c) < gz < txt
want ext 0 1 '..|d1|.f|c|B.c|z.c|e.tar.gz|a.txt'
want ext 1 1 '..|d1|a.txt|e.tar.gz|z.c|B.c|c|.f'
want ext 0 0 '..|.f|c|d1|B.c|z.c|e.tar.gz|a.txt'
__FV_FM_HID[0]=0
want size 0 1 '..|d1|B.c|e.tar.gz|c|z.c|a.txt'
__FV_FM_HID[0]=1
nsort
kt_test_start "no sort fork for any of them (the sparse sort)"
if [[ $REPLY == 0 ]]; then kt_test_pass ok; else kt_test_fail "$REPLY sort calls"; fi

kt_test_section "009: extensions in bytes, ties"
# extensions C D c é: bytes order C D c é
inj B.c/f/1/1 w.D/f/1/1 x.C/f/1/1 $'y.\xc3\xa9'/f/1/1 zz/f/1/1
want ext 0 1 $'..|zz|x.C|w.D|B.c|y.\xc3\xa9'
inj a/f/7/7 b/f/7/7 c/f/7/7 d/d/7/7 e/f/7/7
want size 0 1 '..|d|a|b|c|e'
want size 1 1 '..|d|e|c|b|a'
want mtime 0 0 '..|a|b|c|d|e'

kt_test_section "009: big and negative keys (§5.3)"
inj a/f/140737488355328/-2208988800 b/f/0/1700000000 c/f/140737488355327/-1 d/f/5/0
nsort
order size 0 1; s1=$REPLY
order mtime 0 1; s2=$REPLY
nsort
kt_test_start "sizes of 128 TiB and mtimes before 1970: the sparse sort (no fork), in key order"
if [[ $s1 == '..|b|d|c|a' && $s2 == '..|a|c|d|b' && $REPLY == 0 ]]; then kt_test_pass ok; else kt_test_fail "[$s1] [$s2] forks $REPLY"; fi

# call — the view inside a function that must come back (a bad subscript
# or an arithmetic error would unwind it: BACK stays empty)
call() { BACK=''; order "$@"; BACK=1; }

inj a/f/999999999999999999/1 b/f/0/1 c/f/5/1
nsort
call size 0 1
nsort
kt_test_start "a key range past 2^62 / M: one sort -z, in key order, the caller returns"
if [[ $BACK == 1 && $REPLY == 1 && ${__FMFV_0_dn[*]} == '.. b c a' ]]; then kt_test_pass ok; else kt_test_fail "back [$BACK] forks $REPLY [${__FMFV_0_dn[*]}]"; fi

inj a/f/9223372036854775807/1 b/f/0/1 c/f/-9223372036854775807/1
call size 0 1
nsort
kt_test_start "19-digit keys (beyond the sparse sort's 18): one sort -z, in key order"
if [[ $BACK == 1 && $REPLY == 1 && ${__FMFV_0_dn[*]} == '.. c b a' ]]; then kt_test_pass ok; else kt_test_fail "back [$BACK] forks $REPLY [${__FMFV_0_dn[*]}]"; fi

cd "$TMP" || exit 1
inj a/f/x/1 b/f/7/1 'c/f/$(:>pwned)/1' d/f//1 e/f/3/1 f/f/012/1 g/f/1e3/1 h/f/a[0]/1
call size 0 1
nsort
kt_test_start "non-number keys (x, \$(…), '', 012, 1e3, a[0]): one sort -z, numbers first in key order, the rest in name order; the caller returns, nothing ran"
# (012 is a number for sort -n: 12; for the sparse sort a leading zero is not one)
if [[ $BACK == 1 && $REPLY == 1 && ${__FMFV_0_dn[*]} == '.. e b f a c d g h' && ! -e $TMP/pwned ]]; then kt_test_pass ok; else kt_test_fail "back [$BACK] forks $REPLY [${__FMFV_0_dn[*]}]"; fi
order size 1 1
kt_test_start "the same reversed: read backwards"
if [[ ${__FMFV_0_dn[*]} == '.. h g d c a f b e' ]]; then kt_test_pass ok; else kt_test_fail "[${__FMFV_0_dn[*]}]"; fi
nsort

inj a/f/09/1 b/f/5/1 c/f/011/1 d/f/7/1
call size 0 1
nsort
kt_test_start "keys with a leading zero (09, 011: octal to bash's arithmetic): one sort -z, read as decimals, the caller returns"
if [[ $BACK == 1 && $REPLY == 1 && ${__FMFV_0_dn[*]} == '.. b d a c' ]]; then kt_test_pass ok; else kt_test_fail "back [$BACK] forks $REPLY [${__FMFV_0_dn[*]}]"; fi
order size 1 1
kt_test_start "(that order reversed)"
if [[ ${__FMFV_0_dn[*]} == '.. c a d b' ]]; then kt_test_pass ok; else kt_test_fail "[${__FMFV_0_dn[*]}]"; fi
nsort

kt_test_section "009: the threshold (SZT)"
inj a/f/50/9 b/f/7/3 c/f/50/1 d/d/2/2 e/f/-4/8 f/f/7/0 g/f/0/5
order size 0 1; p1=$REPLY
order mtime 1 0; p2=$REPLY
nsort; n1=$REPLY
__FV_FM_SZT=3
order size 0 1; q1=$REPLY
order mtime 1 0; q2=$REPLY
nsort; n2=$REPLY
__FV_FM_SZT=7
order size 0 1; nsort; n3=$REPLY
__FV_FM_SZT=6
order size 0 1; nsort; n4=$REPLY
__FV_FM_SZT=20000
kt_test_start "SZT 3 over 7 entries: sort -z (one call per sort), the sparse sort's order; 7 entries with SZT 7: sparse, SZT 6: sort -z"
if [[ $p1 == '..|d|e|g|b|f|a|c' && $p2 == '..|a|e|g|b|d|c|f' && $q1 == "$p1" && $q2 == "$p2" && $n1 == 0 && $n2 == 2 && $n3 == 0 && $n4 == 1 ]]; then kt_test_pass ok
else kt_test_fail "[$p1] [$p2] [$q1] [$q2] forks $n1 $n2 $n3 $n4"; fi

spec=()
for (( i = 0; i < 12; i++ )); do printf -v n 'n%02d' "$i"; spec+=("$n/f/$(( i == 5 ? 0 : 1 ))/1"); done
inj "${spec[@]}"
__FV_FM_SZT=1
order size 0 1; t1=$REPLY
order size 1 1; t2=$REPLY
__FV_FM_SZT=20000
nsort
kt_test_start "sort -z ties over 12 entries (indices past 9): name order, reversed backwards"
if [[ $t1 == '..|n05|n00|n01|n02|n03|n04|n06|n07|n08|n09|n10|n11' && $t2 == '..|n11|n10|n09|n08|n07|n06|n04|n03|n02|n01|n00|n05' && $REPLY == 2 ]]; then kt_test_pass ok
else kt_test_fail "[$t1] [$t2] forks $REPLY"; fi

kt_test_start "a SZT or SLICE that is not a number falls back to the default (no arithmetic error)"
__FV_FM_SZT='x[$(touch '"$TMP"'/pw2)]'
call size 0 1
__FV_FM_SZT=20000
b1=$BACK
rd() { BACK=''; fv.fm._read 0 "$TMP/shim"; BACK=$RESULT; }
__FV_FM_SLICE='y[$(:>pw3)]'
rd
__FV_FM_SLICE=2000
if [[ $b1 == 1 && $BACK == 3 && ! -e $TMP/pw2 && ! -e $TMP/pw3 ]]; then kt_test_pass ok; else kt_test_fail "back [$b1] [$BACK]"; fi


kt_test_section "009: links to folders (dirs first), extensions with two dots, empty"
# bl and dl kind l: bl a link to a folder (_ld 1), dl to a file
inj a/f/1/1 bl/l/5/5/1 c/d/1/1 dl/l/2/2 e/f/3/3
want name 0 1 '..|bl|c|a|dl|e'
want name 0 0 '..|a|bl|c|dl|e'
want size 0 1 '..|c|bl|a|dl|e'
want size 1 1 '..|bl|c|e|dl|a'
# the last dot's extension: a.z.b -> b, c.d -> d, e.c -> c (the first dot's
# would put a.z.b last: z.b)
inj a.z.b/f/1/1 c.d/f/1/1 e.c/f/1/1 .g.a/f/1/1
want ext 0 1 '..|.g.a|a.z.b|e.c|c.d'
kt_test_start "no rows at all (a root with nothing shown): RESULT 0, the focus and the top row 0"
__FMFV_0_name=() __FMFV_0_kind=() __FMFV_0_size=() __FMFV_0_mtime=() __FMFV_0_mode=() __FMFV_0_ld=()
__FV_FM_UP[0]='' __FV_FM_FOC[0]=3 __FV_FM_TOP[0]=2
fv.fm._view 0
if [[ $RESULT == 0 && ${__FV_FM_FOC[0]} == 0 && ${__FV_FM_TOP[0]} == 0 && ${#__FMFV_0_dn[@]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "rows $RESULT foc ${__FV_FM_FOC[0]} top ${__FV_FM_TOP[0]}"; fi

kt_test_section "009: one extension for 2000 entries"
spec=()
for (( i = 0; i < 2000; i++ )); do printf -v n 'f%04d.x' "$i"; spec+=("$n/f/1/1"); done
inj .z/f/1/1 "${spec[@]}" g.a/f/1/1 h.y/f/1/1
order ext 0 1
bad=''
[[ ${__FMFV_0_dn[0]}${__FMFV_0_dn[1]}${__FMFV_0_dn[2]}${__FMFV_0_dn[2003]} == '...zg.ah.y' ]] || bad+=" ends"
for (( i = 0; i < 2000; i++ )); do printf -v n 'f%04d.x' "$i"; [[ ${__FMFV_0_dn[i + 3]} == "$n" ]] || { bad+=" $i"; break; }; done
order ext 1 1
[[ ${__FMFV_0_dn[1]}${__FMFV_0_dn[2]}${__FMFV_0_dn[2001]}${__FMFV_0_dn[2003]} == 'h.yf1999.xf0000.x.z' ]] || bad+=" rev"
nsort
kt_test_start "2000 names of extension x among '', a and y: the buckets in byte order, each in name order (reversed: backwards); no fork"
if [[ -z $bad && ${#__FMFV_0_dn[@]} == 2004 && $REPLY == 0 ]]; then kt_test_pass ok; else kt_test_fail "wrong:$bad rows ${#__FMFV_0_dn[@]} forks $REPLY"; fi

kt_test_section "009: fv.fm._ssort in posix mode, the sort found on PATH"
# (posix mode makes the test builtin's `<` collate: _ssort turns it off)
got=$(export LC_ALL=en_US.UTF-8 2>/dev/null; set -o posix; if [ a \< B ]; then printf coll; fi
    a=(b a B A '_' é); fv.fm._ssort a; printf ' %s' "${a[@]}"; shopt -qo posix && printf ' posix')
kt_test_start "_ssort with set -o posix in en_US.UTF-8: still byte order, posix mode kept for the caller"
if [[ $got != coll* ]]; then kt_test_pass "SKIP: ENV the test builtin does not collate here in posix mode ([$got])"
elif [[ $got == 'coll A B _ a b é posix' ]]; then kt_test_pass ok
else kt_test_fail "[$got]"; fi

# fakes: a `sort` in System32 and SysWOW64 folders (marks a file, answers
# nothing), a folder named sort; all before the shim on PATH
mkdir -p "$TMP/w/System32" "$TMP/w/SysWOW64" "$TMP/w/d/sort"
for d in System32 SysWOW64; do
    printf '#!%s\n: > %q\n' "$BASH" "$TMP/w/$d.ran" > "$TMP/w/$d/sort"
    chmod +x "$TMP/w/$d/sort"
done
inj a/f/50/9 b/f/7/3 c/f/50/1 d/d/2/2 e/f/-4/8 f/f/7/0 g/f/0/5
P0=$PATH
nsort
PATH="$TMP/w/d:$TMP/w/System32:$TMP/w/SysWOW64:$P0" __FV_FM_SZT=3
call size 0 1; a=$REPLY
PATH="$TMP/w/System32:$TMP/w/d" __FV_FM_SZT=3
call size 0 1; b=$REPLY
PATH=$P0 __FV_FM_SZT=20000
nsort
kt_test_start "sort -z skips a sort in System32 / SysWOW64 and a folder named sort (the shim after them runs once); none left: name order, the caller returns"
if [[ $a == '..|d|e|g|b|f|a|c' && $b == '..|d|a|b|c|e|f|g' && $BACK == 1 && $REPLY == 1 && ! -e $TMP/w/System32.ran && ! -e $TMP/w/SysWOW64.ran ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] back [$BACK] shim $REPLY ran $(ls "$TMP/w" | tr '\n' ' ')"; fi

# (fv.fm._sortz itself: its callers' RESULT, and no line of tpath's in a subshell)
t009() {
    local -a __fvm_c=(0 1) __fvm_kv=(7 3) __fvm_nm=(b a) __fvm_d=() __fvm_kd=() __fvm_ld=()
    local __fvm_g=1 __fvm_rv=0 __fvm_df=0
    RESULT=keep
    fv.fm._sortz
    printf '%s|%s' "$RESULT" "${__fvm_c[*]}"
}
a=$(t009)
kt_test_start "_sortz leaves RESULT alone and prints nothing of its own, in a subshell"
if [[ $a == 'keep|1 0' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi

kt_test_log "009_Sort.sh completed"
