#!/usr/bin/env bash
# 039_EntriesChunks.sh — kfm stage 1 (kcl docs/dev/fm/PLAN.md §5.2): the chunk
# API that lists a directory in slices, so an fv app stays responsive:
#
#   entriesBegin DIR PREFIX [PATTERN]  the glob: PREFIX_name, PREFIX_dir;
#                                      the other four arrays emptied
#   entriesStat PREFIX FROM COUNT      details of FROM..FROM+COUNT-1, at the
#                                      same indices; a vanished entry = kind -
#   entriesEnd PREFIX                  the '-' entries dropped: the arrays as
#                                      getEntriesInfo leaves them
#
# The oracle is getEntriesInfo, which 038 holds equal to the body it
# replaced. No timing here: the costs checked are stat calls, counted. A
# drive's root (C:/, C:\, C://) lists as that root on the Windows runtimes
# (kfm stage 4; a SKIP elsewhere).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "EntriesChunks" "$SCRIPT_DIR" "$@"

TDIRECTORY_DIR="$SCRIPT_DIR/.."
UNIT="$TDIRECTORY_DIR/tdirectory.sh"
source "$UNIT"

W="$(cd "$(kt_fixture_tmpdir)" && pwd)"
OUT="$W/stdout.txt"
CALLS="$W/stat_calls.txt"

eq() {   # TITLE EXPECTED ACTUAL
    kt_test_start "$1"
    if [[ "$2" == "$3" ]]; then
        kt_test_pass "$1"
    else
        kt_test_fail "$1 (expected: '$2', got: '$3')"
    fi
}

DIFF=''
arreq() {   # ARRAY-A ARRAY-B -> rc 0 when equal element by element
    local -n __ea="$1" __eb="$2"
    local __i
    if (( ${#__ea[@]} != ${#__eb[@]} )); then
        DIFF="$1/$2 count ${#__ea[@]}/${#__eb[@]}"
        return 1
    fi
    for (( __i = 0; __i < ${#__ea[@]}; __i++ )); do
        if [[ "${__ea[__i]}" != "${__eb[__i]}" ]]; then
            DIFF="$1[$__i] '${__ea[__i]}' / '${__eb[__i]}'"
            return 1
        fi
    done
}

same5() {   # PREFIX-A PREFIX-B -> rc 0 when all five arrays are equal; DIFF
    local s
    for s in name kind size mtime mode; do
        arreq "${1}_$s" "${2}_$s" || return 1
    done
}

aligned() {   # PREFIX N -> rc 0 when the four detail arrays hold indices 0..N-1
    local s
    local -n __an="${1}_name"
    for s in kind size mtime mode; do
        local -n __ad="${1}_$s"
        if (( ${#__an[@]} != $2 || ${#__ad[@]} != $2 )); then
            DIFF="$1_$s has ${#__ad[@]}, names ${#__an[@]}, want $2"
            return 1
        fi
        if (( $2 > 0 )) && [[ -z "${__ad[$2 - 1]+x}" ]]; then
            DIFF="$1_$s[$(( $2 - 1 ))] unset"
            return 1
        fi
        unset -n __ad
    done
}

# --- the fixture: 50 entries, every 10th a directory, distinct sizes --------
X="$W/x"
mkdir -p "$X"
for (( i = 0; i < 50; i++ )); do
    printf -v n 'e%02d' "$i"
    if (( i % 10 == 0 )); then mkdir "$X/$n"; else printf '%*s' "$i" '' > "$X/$n"; fi
done
tdirectory.getEntriesInfo "$X" G
N=$RESULT

# --- entriesBegin -----------------------------------------------------------
P_kind=(stale); P_size=(1); P_mtime=(1); P_mode=(1)
tdirectory.entriesBegin "$X" P > "$OUT" 2>&1
rc=$?
kt_test_start "entriesBegin: the names, RESULT = the count, silent, details emptied"
if (( rc == 0 && RESULT == N && N == 50 )) && [[ -z "$(<"$OUT")" ]] && arreq P_name G_name \
    && (( ${#P_kind[@]} + ${#P_size[@]} + ${#P_mtime[@]} + ${#P_mode[@]} == 0 )); then
    kt_test_pass "$RESULT names, in getEntriesInfo's order"
else
    kt_test_fail "rc $rc RESULT '$RESULT' N $N $DIFF kinds ${#P_kind[@]}"
fi
eq "entriesBegin: PREFIX_dir = DIR" "$X" "$P_dir"
tdirectory.entriesBegin "$X//" P
eq "entriesBegin: PREFIX_dir without trailing separators" "$X" "$P_dir"

# a drive's root (C:/, C:\) on the Windows runtimes: listed as the root, not
# as the bare `C:` (that drive's current directory, which -d refuses)
kt_test_start "entriesBegin / entriesStat of a drive's root (C:/ and C:\\): names, PREFIX_dir C:/"
if (( __TPATH_IS_WINDOWS )) && DRV=$(cygpath -m "$W" 2>/dev/null) && [[ $DRV == [A-Za-z]:/* ]]; then
    DRV=${DRV:0:2} got=''
    for d in "$DRV/" "$DRV\\" "$DRV//"; do
        tdirectory.entriesBegin "$d" R >/dev/null 2>&1; rc=$? n=${RESULT:-0}
        tdirectory.entriesStat R 0 3 >/dev/null 2>&1; rs=$?
        got+="[$rc ${n:+n} $R_dir $rs $(( ${#R_kind[@]} == (n < 3 ? n : 3) ))]"
        (( n > 0 )) || got+='(empty)'
    done
    want="[0 n $DRV/ 0 1][0 n $DRV/ 0 1][0 n $DRV/ 0 1]"
    if [[ $got == "$want" ]]; then kt_test_pass "$DRV/"; else kt_test_fail "got $got want $want"; fi
else
    kt_test_pass "SKIP: ENV, not a Windows runtime (OSTYPE $OSTYPE)"
fi

# --- slices of every size cover the range -------------------------------------
kt_test_start "slices of 1, 2, 3, 7, 16, 49, 50, 64, 100: RESULT per slice, aligned, End = getEntriesInfo"
bad=''
for sl in 1 2 3 7 16 49 50 64 100; do
    tdirectory.entriesBegin "$X" P
    for (( f = 0; f < N; f += sl )); do
        tdirectory.entriesStat P "$f" "$sl" || bad+=" sl=$sl f=$f rc;"
        want=$(( N - f < sl ? N - f : sl ))
        (( RESULT == want )) || bad+=" sl=$sl f=$f RESULT=$RESULT want $want;"
    done
    aligned P "$N" || bad+=" sl=$sl $DIFF;"
    tdirectory.entriesEnd P
    (( RESULT == N )) || bad+=" sl=$sl End RESULT=$RESULT;"
    same5 P G || bad+=" sl=$sl $DIFF;"
done
if [[ -z "$bad" ]]; then kt_test_pass "9 slice sizes"; else kt_test_fail "$bad"; fi

kt_test_start "slices in any order, and overlapping ones, give the same arrays"
bad=''
tdirectory.entriesBegin "$X" P
for f in 30 0 40 20 10; do tdirectory.entriesStat P "$f" 10; done
tdirectory.entriesEnd P; same5 P G || bad+=" scrambled: $DIFF;"
tdirectory.entriesBegin "$X" P
tdirectory.entriesStat P 0 30; tdirectory.entriesStat P 20 30
tdirectory.entriesEnd P; same5 P G || bad+=" overlap: $DIFF;"
if [[ -z "$bad" ]]; then kt_test_pass "equal"; else kt_test_fail "$bad"; fi

# --- out-of-range and malformed FROM / COUNT ------------------------------------
tdirectory.entriesBegin "$X" P
tdirectory.entriesStat P 50 10; r1="$?:$RESULT:${#P_kind[@]}"
tdirectory.entriesStat P 999 5; r2="$?:$RESULT:${#P_kind[@]}"
tdirectory.entriesStat P 0 0; r3="$?:$RESULT:${#P_kind[@]}"
eq "FROM at the end, past it, COUNT 0: rc 0, RESULT 0, nothing stat-ed" \
   "0:0:0 0:0:0 0:0:0" "$r1 $r2 $r3"
tdirectory.entriesStat P 45 100
eq "a range past the end is cut there" "0:5:5:${G_kind[45]}${G_kind[49]}" \
   "$?:$RESULT:${#P_kind[@]}:${P_kind[45]-}${P_kind[49]-}"
tdirectory.entriesBegin "$X" P
tdirectory.entriesStat P 08 2
eq "FROM 08 is decimal 8 (not an octal error)" "0:2:${G_kind[8]}${G_kind[9]}:2" \
   "$?:$RESULT:${P_kind[8]-}${P_kind[9]-}:${#P_kind[@]}"
# In a child under timeout: without the cut at the end, the call would loop
# for 10^18 names and hang the run, not fail it.
if ! kt_need_timeout; then
    kt_test_start "COUNT of 18 digits: the whole list"
    kt_test_pass "SKIP: $KT_TIMEOUT_WHY"
else
    out="$("$KT_TIMEOUT" -k 10 30 "$BASH" -c '
source "$1" || exit
tdirectory.entriesBegin "$2" P >/dev/null
tdirectory.entriesStat P 0 999999999999999999 >/dev/null
printf "%s:%s:%s" "$?" "$RESULT" "${#P_kind[@]}"
' _ "$UNIT" "$X" </dev/null 2>/dev/null)"
    eq "COUNT of 18 digits: the whole list (a child, under timeout)" "0:50:50 rc 0" "$out rc $?"
fi

kt_test_start "a FROM or COUNT that is not a decimal of 1-18 digits is rc 1, silent, nothing changed"
tdirectory.entriesBegin "$X" P
bad=''
for args in '-1|5' 'x|5' '|5' '1|' ' 1|2' '1|-2' '1.5|2' '0|1234567890123456789' '0x1|2'; do
    RESULT=sentinel
    tdirectory.entriesStat P "${args%%|*}" "${args#*|}" > "$OUT" 2>&1; rc=$?
    if (( rc != 1 )) || [[ -n "$RESULT" || -s "$OUT" ]] || (( ${#P_kind[@]} != 0 )); then
        bad+=" '$args': rc $rc RESULT '$RESULT' kinds ${#P_kind[@]};"
    fi
done
if [[ -z "$bad" ]]; then kt_test_pass "9 refusals"; else kt_test_fail "$bad"; fi

# --- refusals: PREFIX, DIR, no Begin ---------------------------------------------
rc_is() {   # TITLE EXPECTED-RC FUNCTION ARGS...
    local title="$1" want="$2" fn="$3"; shift 3
    kt_test_start "$title"
    local rc=0 printed
    "tdirectory.$fn" "$@" > "$OUT" 2>&1 || rc=$?
    printed="$(<"$OUT")"
    if (( rc == want )) && [[ -z "$printed" && -z "$RESULT" ]]; then
        kt_test_pass "$title (rc $rc)"
    else
        kt_test_fail "$title (rc $rc, expected $want; RESULT '$RESULT', printed '$printed')"
    fi
}
for pre in '' 'a-b' '1x' '__td'; do
    rc_is "entriesBegin: PREFIX '$pre' is rc 2" 2 entriesBegin "$X" "$pre"
    rc_is "entriesStat: PREFIX '$pre' is rc 2" 2 entriesStat "$pre" 0 1
    rc_is "entriesEnd: PREFIX '$pre' is rc 2" 2 entriesEnd "$pre"
done
B_name=(keep); B_kind=(k); unset B_dir
rc_is "entriesBegin: an empty DIR is rc 1" 1 entriesBegin "" B
rc_is "entriesBegin: a missing DIR is rc 1" 1 entriesBegin "$W/nosuch" B
rc_is "entriesBegin: a FILE as DIR is rc 1" 1 entriesBegin "$X/e01" B
eq "a refused entriesBegin changes nothing" "keep:k:unset" "${B_name[*]}:${B_kind[*]}:${B_dir-unset}"
unset nb_dir nb_name
rc_is "entriesStat without entriesBegin is rc 1" 1 entriesStat nb 0 1
rc_is "entriesEnd without entriesBegin is rc 1" 1 entriesEnd nb

kt_test_start "an error is reported under VERBOSE_KKLASS=debug"
msg="$(VERBOSE_KKLASS=debug tdirectory.entriesStat nb 0 1 2>&1)" || :
if [[ "$msg" == *"no entriesBegin"* ]]; then kt_test_pass "message"; else kt_test_fail "got '$msg'"; fi

# --- vanishing ------------------------------------------------------------------
V="$W/v"
mkdir -p "$V"
for i in 0 1 2 3 4 5 6 7 8 9; do printf '%*s' "$i" '' > "$V/f$i"; done
tdirectory.entriesBegin "$V" P
rm -f -- "$V/f4"
tdirectory.entriesStat P 0 10; rc=$?
kt_test_start "an entry gone since entriesBegin: kind -, empty details, arrays aligned"
if (( rc == 0 && RESULT == 9 )) && [[ "${P_kind[4]}:${P_size[4]}:${P_mtime[4]}:${P_mode[4]}" == "-:::" \
    && "${P_size[5]}" == 5 ]] && aligned P 10; then
    kt_test_pass "f4 = -"
else
    kt_test_fail "rc $rc RESULT $RESULT kind4 '${P_kind[4]-}' $DIFF"
fi
tdirectory.entriesEnd P
tdirectory.getEntriesInfo "$V" G2
kt_test_start "entriesEnd drops it: the arrays equal getEntriesInfo of the directory now"
if (( RESULT == 9 )) && same5 P G2 && [[ " ${P_name[*]} " != *" f4 "* ]]; then
    kt_test_pass "9 entries"
else
    kt_test_fail "RESULT $RESULT $DIFF"
fi

V2="$W/v2"
mkdir -p "$V2"
for i in 0 1 2 3 4; do printf '%*s' "$i" '' > "$V2/g$i"; done
tdirectory.entriesBegin "$V2" P
tdirectory.entriesStat P 0 2
rm -rf -- "$V2"
RESULT=sentinel
tdirectory.entriesStat P 2 3 > "$OUT" 2>&1; rc=$?
eq "DIR gone between slices: rc 1, RESULT '', silent, the range is -" \
   "1:::ff:---" "$rc:$RESULT:$(<"$OUT"):${P_kind[0]}${P_kind[1]}:${P_kind[2]}${P_kind[3]}${P_kind[4]}"
tdirectory.entriesEnd P
eq "... and entriesEnd keeps the two read before" "2:g0 g1:0 1" "$RESULT:${P_name[*]}:${P_size[*]}"

mkdir -p "$V2"; : > "$V2/h0"; : > "$V2/h1"
tdirectory.entriesBegin "$V2" P
rm -rf -- "$V2"
tdirectory.entriesStat P 0 2; rc=$?
tdirectory.entriesEnd P
eq "DIR gone before any slice: rc 1, entriesEnd leaves nothing" "1:0:0" "$rc:$RESULT:${#P_name[@]}"

# --- a partial listing ------------------------------------------------------------
tdirectory.entriesBegin "$X" P
tdirectory.entriesStat P 0 3
tdirectory.entriesEnd P
kt_test_start "entriesEnd after a partial listing: every name, details only where stat-ed"
if (( RESULT == N )) && arreq P_name G_name && aligned P "$N" \
    && [[ "${P_kind[2]}" == "${G_kind[2]}" && -z "${P_kind[3]}" && -z "${P_size[49]}" ]]; then
    kt_test_pass "$N names, 3 with details"
else
    kt_test_fail "RESULT $RESULT $DIFF kind2 '${P_kind[2]-}' kind3 '${P_kind[3]-}'"
fi

# --- re-Begin, PATTERN, a relative DIR, a local PREFIX ----------------------------
Y="$W/y"
mkdir -p "$Y"; printf 'a' > "$Y/one"; printf 'bb' > "$Y/two"; mkdir "$Y/sub"
tdirectory.entriesBegin "$X" P; tdirectory.entriesStat P 0 50
tdirectory.entriesBegin "$Y" P
kt_test_start "a re-Begin with the same PREFIX starts over"
if (( RESULT == 3 && ${#P_kind[@]} == 0 && ${#P_size[@]} == 0 )) && [[ "$P_dir" == "$Y" ]]; then
    tdirectory.entriesStat P 0 3; tdirectory.entriesEnd P
    tdirectory.getEntriesInfo "$Y" G3
    if same5 P G3; then kt_test_pass "3 entries of the new directory"; else kt_test_fail "$DIFF"; fi
else
    kt_test_fail "RESULT $RESULT kinds ${#P_kind[@]} dir '$P_dir'"
fi

kt_test_start "PATTERN: a glob and an extglob filter the names as getEntriesInfo does"
bad=''
for pat in 'e1*' '@(e0*|e4?)' 'nomatch*'; do
    tdirectory.entriesBegin "$X" P "$pat"; n=$RESULT
    tdirectory.entriesStat P 0 "$n"; tdirectory.entriesEnd P
    tdirectory.getEntriesInfo "$X" G4 "$pat"
    if (( n != RESULT )) || ! same5 P G4; then bad+=" '$pat': $n/$RESULT $DIFF;"; fi
done
if [[ -z "$bad" ]]; then kt_test_pass "3 patterns"; else kt_test_fail "$bad"; fi

kt_test_start "a relative DIR is kept absolute: a cd before entriesStat changes nothing"
cd "$W" || exit 1
tdirectory.entriesBegin x P
cd / || exit 1
tdirectory.entriesStat P 0 50; r=$RESULT
tdirectory.entriesEnd P
cd "$W" || exit 1
if [[ "$P_dir" == "$W/x" ]] && (( r == 50 )) && same5 P G; then
    kt_test_pass "PREFIX_dir $P_dir"
else
    kt_test_fail "PREFIX_dir '$P_dir', stat RESULT $r $DIFF"
fi

kt_test_start "a caller's local PREFIX arrays and PREFIX_dir stay local"
unset L_name L_kind L_size L_mtime L_mode L_dir
lister() {
    local -a L_name=() L_kind=() L_size=() L_mtime=() L_mode=()
    local L_dir=''
    tdirectory.entriesBegin "$X" L
    tdirectory.entriesStat L 0 50
    tdirectory.entriesEnd L
    inner="$RESULT:${#L_kind[@]}:$L_dir"
}
lister
if [[ "$inner" == "50:50:$X" && -z "${L_name+x}${L_dir+x}" ]]; then
    kt_test_pass "nothing global"
else
    kt_test_fail "inner '$inner', L_name ${L_name+set} L_dir ${L_dir+set}"
fi

# --- costs: stat calls, counted (a function named stat shadows the tool) ------------
stat() { printf 'x' >> "$CALLS"; command stat "$@"; }
tdirectory.entriesBegin "$X" P
: > "$CALLS"; tdirectory.entriesStat P 0 50; c1=$(<"$CALLS")
: > "$CALLS"; for f in 0 10 20 30 40; do tdirectory.entriesStat P "$f" 10; done; c2=$(<"$CALLS")
: > "$CALLS"; tdirectory.entriesStat P 50 10; c3=$(<"$CALLS")
saved=$__TD_STAT_CHUNK; __TD_STAT_CHUNK=1
: > "$CALLS"; tdirectory.entriesStat P 7 5; c4=$(<"$CALLS")
__TD_STAT_CHUNK=$saved
: > "$CALLS"; tdirectory.entriesBegin "$X" P; tdirectory.entriesEnd P; c5=$(<"$CALLS")
unset -f stat
eq "stat calls: the whole list 1, five slices 5, an empty range 0, chunk 1 one per name, Begin/End 0" \
   "1 5 0 5 0" "${#c1} ${#c2} ${#c3} ${#c4} ${#c5}"

# --- the contract -------------------------------------------------------------------
eq "inside \$( ) each prints its RESULT once" "50 10 50" \
   "$(tdirectory.entriesBegin "$X" Q) $(tdirectory.entriesBegin "$X" Q >/dev/null; tdirectory.entriesStat Q 0 10) $(tdirectory.entriesBegin "$X" Q >/dev/null; tdirectory.entriesEnd Q)"

kt_test_start "the caller's glob options and IFS are left as they were"
shopt -u dotglob extglob nullglob; shopt -s failglob
IFS=':'
tdirectory.entriesBegin "$X" P; a=$RESULT
tdirectory.entriesStat P 0 50; b=$RESULT
tdirectory.entriesEnd P; c=$RESULT
IFS=$' \t\n'
st="$(shopt -p dotglob extglob nullglob failglob | tr '\n' ' ')"
shopt -u failglob
if [[ "$a:$b:$c" == "50:50:50" && "$st" == "shopt -u dotglob shopt -u extglob shopt -u nullglob shopt -s failglob " ]]; then
    kt_test_pass "options restored, IFS=':' did not matter"
else
    kt_test_fail "$a:$b:$c, options: $st"
fi

out="$(bash -c '
set -eu
source "$1"
V=$2
stat() { if [[ -e "$V/f7" ]]; then rm -f -- "$V/f7"; fi; command stat "$@"; }
tdirectory.getEntriesInfo "$V" a
r1=$RESULT
: > "$V/f7"
tdirectory.entriesBegin "$V" b
tdirectory.entriesStat b 0 100
r2=$RESULT
tdirectory.entriesEnd b
echo "$r1 $r2 $RESULT ${#b_kind[@]}"
' _ "$UNIT" "$V" 2>&1)"
eq "set -eu: a vanished entry ends neither getEntriesInfo nor entriesStat" "8 8 8 8" "$out"

# --- 100 000 names in slices of 2 000 (Linux rows only) ---------------------------
kt_test_start "100 000 names in slices of 2 000: every slice full, End = all, aligned by name and size"
if [[ "$OSTYPE" != linux* ]]; then
    kt_test_pass "SKIP: ENV: the 100 000-name listing runs on the Linux rows only (OSTYPE $OSTYPE)"
else
    H="$W/big"
    mkdir -p "$H"
    (
        cd "$H" || exit 1
        b=()
        for (( i = 0; i < 100000; i++ )); do
            printf -v n 'file_%06d' "$i"; b+=( "$n" )
            if (( ${#b[@]} == 2000 )); then touch -- "${b[@]}" || exit 1; b=(); fi
        done
        # a size marks every 997th name, so a shifted answer cannot pass
        for (( i = 0; i < 100000; i += 997 )); do
            printf -v n 'file_%06d' "$i"; printf '%*s' $(( i % 50 + 1 )) '' > "$n"
        done
    ) || kt_test_fail "fixture"
    bad=''
    tdirectory.entriesBegin "$H" P; n=$RESULT
    (( n == 100000 )) || bad+=" Begin $n;"
    sum=0
    for (( f = 0; f < n; f += 2000 )); do
        tdirectory.entriesStat P "$f" 2000 || bad+=" f=$f rc;"
        sum=$(( sum + RESULT ))
    done
    (( sum == 100000 )) || bad+=" stat-ed $sum;"
    tdirectory.entriesEnd P
    (( RESULT == 100000 )) || bad+=" End $RESULT;"
    for (( i = 0; i < ${#P_name[@]}; i++ )); do
        printf -v n 'file_%06d' "$i"
        if [[ "${P_name[i]}" != "$n" || "${P_kind[i]}" != f ]]; then bad+=" [$i] ${P_name[i]} ${P_kind[i]};"; break; fi
        if (( i % 997 == 0 )); then want=$(( i % 50 + 1 )); else want=0; fi
        if [[ "${P_size[i]}" != "$want" ]]; then bad+=" [$i] size ${P_size[i]} want $want;"; break; fi
    done
    rm -rf -- "$H"
    if [[ -z "$bad" ]]; then kt_test_pass "100 000 in 50 slices"; else kt_test_fail "$bad"; fi
fi
