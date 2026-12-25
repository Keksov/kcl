#!/usr/bin/env bash
# 040_StatAll.sh — tdirectory._statRun takes a plain `stat` answer whole
# (tdirectory._statAll: array-wide expansions) and any other entry by entry
# (its loop). The two must agree on every answer and for every state of the
# caller's arrays:
#   * _statAll on given answers, against the loop kept below as the oracle:
#     what it takes (rc 0) is what the loop reads, no entry dropped; what it
#     refuses (rc 1) leaves the arrays as they were. Listed odd answers (a
#     missing or doubled blank, a field short, one too many, an empty line,
#     letters, signs, NUL-free junk), both stat formats, and random damage to
#     plain answers (a fixed seed);
#   * its three ways with the modes: one, two, more; modes that are the start,
#     the end or the kind and bits of each other (listed ones, and 3000 random
#     answers of them);
#   * plain answers ARE taken whole (one mode, 14 modes, times before 1970,
#     sizes past 2^63, one line), so the gain is not lost unnoticed; an answer
#     of fewer than __TD_STAT_WHOLE lines is not (the fixed cost);
#   * the API with _statAll and with it switched off (`return 1`): slices in
#     any order, a range read twice, holes, a range with a hole in the names,
#     a call limit reached inside a range; the same arrays (indices too), the
#     same RESULT, the same stat calls.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "StatAll" "$SCRIPT_DIR" "$@"

TDIRECTORY_DIR="$SCRIPT_DIR/.."
UNIT="$TDIRECTORY_DIR/tdirectory.sh"
source "$UNIT"

W="$(cd "$(kt_fixture_tmpdir)" && pwd)"
CALLS="$W/stat_calls.txt"

ok() {   # TITLE PROBLEM: passes when PROBLEM is empty
    kt_test_start "$1"
    if [[ -z "$2" ]]; then kt_test_pass "$1"; else kt_test_fail "$1: $2"; fi
}

# ---- _statAll on given answers ---------------------------------------------------
# The caller's side of _statAll (tdirectory._statRun's and entriesStat's names)
declare -a __td_xk=() __td_xs=() __td_xt=() __td_xm=()
declare -a L_k=() L_s=() L_t=() L_m=()
declare __td_o='' __td_c=0 __td_f=0 __tp_sb=16

# The oracle: the answer __td_o of __td_c names read word by word, as
# _statRun's loop does; L_k L_s L_t L_m = the details. rc 1 = not taken as
# a full answer, or an entry in it that is dropped (kind -)
loop() {
    local IFS=$' \t\n' k s t u v mp='*[!0-9a-fA-F]*'
    local -a w=()
    set -f; w=( $__td_o ); set +f
    L_k=() L_s=() L_t=() L_m=()
    (( ${#w[@]} == 3 * __td_c )) || return 1
    (( __tp_sb == 8 )) && mp='*[!0-7]*'
    for (( k = 0; k < 3 * __td_c; k += 3 )); do
        s=${w[k]} t=${w[k + 1]} v=${w[k + 2]} u=${w[k + 1]#-}
        if [[ "$s" == *[!0-9]* || -z "$u" || "$u" == *[!0-9]* || "$v" == $mp ]]; then return 1; fi
        v=$(( $__tp_sb#$v ))
        case $(( (v >> 12) & 15 )) in 4) L_k+=( d ) ;; 8) L_k+=( f ) ;; 10) L_k+=( l ) ;; *) L_k+=( o ) ;; esac
        L_s+=( "$s" ) L_t+=( "$t" )
        printf -v v '%o' $(( v & 07777 ))
        L_m+=( "$v" )
    done
}

TOOK=0
# ANSWER COUNT -> rc 0 when _statAll and the loop agree; WHY else. TOOK += 1
# when it was taken whole. FIRST is 0 or 2 by turns (two entries read before)
both() {
    local rc=0 i lrc=0
    __td_o=$1 __td_c=$2 __td_f=$(( 2 - __td_f )) WHY=''
    __td_xk=() __td_xs=() __td_xt=() __td_xm=()
    local was='||||0000'
    if (( __td_f )); then was='f d|1 2|3 4|5 6|2222' __td_xk=( f d ) __td_xs=( 1 2 ) __td_xt=( 3 4 ) __td_xm=( 5 6 ); fi
    tdirectory._statAll || rc=$?
    if (( rc )); then
        if [[ "${__td_xk[*]}|${__td_xs[*]}|${__td_xt[*]}|${__td_xm[*]}|${#__td_xk[@]}${#__td_xs[@]}${#__td_xt[@]}${#__td_xm[@]}" != "$was" ]]; then WHY="refused, but the arrays changed"; return 1; fi
        return 0
    fi
    TOOK=$(( TOOK + 1 ))
    loop || lrc=1
    if (( lrc )); then WHY="taken, the loop does not"; return 1; fi
    for (( i = 0; i < __td_c; i++ )); do
        if [[ "${__td_xk[__td_f + i]-?} ${__td_xs[__td_f + i]-?} ${__td_xt[__td_f + i]-?} ${__td_xm[__td_f + i]-?}" != "${L_k[i]} ${L_s[i]} ${L_t[i]} ${L_m[i]}" ]]; then
            WHY="entry $i: ${__td_xk[__td_f + i]-?} ${__td_xs[__td_f + i]-?} ${__td_xt[__td_f + i]-?} ${__td_xm[__td_f + i]-?}, the loop ${L_k[i]} ${L_s[i]} ${L_t[i]} ${L_m[i]}"
            return 1
        fi
    done
    if (( ${#__td_xk[@]} != __td_f + __td_c || ${#__td_xs[@]} != __td_f + __td_c || ${#__td_xt[@]} != __td_f + __td_c || ${#__td_xm[@]} != __td_f + __td_c )); then
        WHY="the arrays hold ${#__td_xk[@]} ${#__td_xs[@]} ${#__td_xt[@]} ${#__td_xm[@]} entries"; return 1
    fi
}
# TITLE TAKEN(1|0) ANSWER COUNT
one() {
    local t=$TOOK bad=''
    both "$3" "$4" || bad=$WHY
    if [[ -z "$bad" ]] && (( TOOK - t != $2 )); then bad="taken whole: $(( TOOK - t )), expected $2"; fi
    ok "$1" "$bad"
}
rep() { local i; REPLY=''; for (( i = 0; i < $2; i++ )); do REPLY+=${REPLY:+$'\n'}$1; done; }

kt_test_section "040: answers, taken whole or left to the loop"
for sb in 16 8; do
    __tp_sb=$sb
    if (( sb == 16 )); then R=81a4 D=41ed L=a1ff X=81ed B=81g4 fmt=%x; else R=100644 D=40755 L=120777 X=100755 B=100648 fmt=%o; fi
    rep "12 1700000000 $R" 5
    one "base $sb: five plain lines of one mode" 1 "$REPLY" 5
    one "base $sb: one line" 1 "7 5 $D" 1
    one "base $sb: four modes, times before 1970, a size past 2^63, 0" 1 "0 0 $R"$'\n'"99999999999999999999 -1 $L"$'\n'"3 -2208988800 $D"$'\n'"4 4 $X"$'\n'"5 5 $R" 5
    a='' b=''
    for (( i = 0; i < 24; i++ )); do
        printf -v m "$fmt" $(( 0100600 + i % 8 )); a+=${a:+$'\n'}"$i $i $m"
        printf -v m "$fmt" $(( 0100600 + (i < 11 ? 0 : i - 10) )); b+=${b:+$'\n'}"$i $i $m"
    done
    one "base $sb: 8 modes over 24 lines" 1 "$a" 24
    one "base $sb: 14 modes, 13 of them at the end" 1 "$b" 24
    one "base $sb: a mode that is the start of another" 1 "1 2 ${R%?}"$'\n'"3 4 $R"$'\n'"5 6 ${R%?}" 3
    # two modes, where the second one or the first one's kind and bits mislead
    if (( sb == 16 )); then ms=( '81a4 41ed 81a4' '81a4 81a481ed' '81a4 81ed 81a481ed' '43ed 1755 43ed' '41ed 75 41ed' '1 f 1' '1 1f f' 'ffffffffffffffff 81a4' 'ffffffffffffffff 81a4 41ed' )
    else ms=( '100644 40755 100644' '100 100644' '100 644 100644' '100755 755 100755' '100755 75 100755' '41755 1755 41755' '1777777777777777777777 100644' '1777777777777777777777 100644 40755' ); fi
    for r in "${ms[@]}"; do
        read -ra w <<< "$r"; a=''
        for m in "${w[@]}"; do a+=${a:+$'\n'}"1 2 $m"; done
        one "base $sb: the modes $r" 1 "$a" "${#w[@]}"
    done
    # (every file-type nibble, eight at a time)
    for r in 0 8; do
        a=''
        for (( i = r; i < r + 8; i++ )); do printf -v m "$fmt" $(( i << 12 | 04751 )); a+=${a:+$'\n'}"$i 1 $m"; done
        one "base $sb: the file types $r..$(( r + 7 ))" 1 "$a" 8
    done
    p="1 2 $R"$'\n'
    one "base $sb: no answer" 0 '' 1
    one "base $sb: a line short" 0 "$p$p" 3
    one "base $sb: a line too many" 0 "${p}1 2 $R" 1
    one "base $sb: a line of two fields" 0 "${p}1 $R" 2
    one "base $sb: a line of one field" 0 "${p}1" 2
    one "base $sb: a line of four fields" 0 "${p}1 2 3 $R" 2
    one "base $sb: a line of two and one of four fields (the words are right)" 0 "1 $R"$'\n'"1 2 3 $R" 2
    one "base $sb: two fields and the empty lines that make up the length" 0 "1 2"$'\n\n\n'"3 4 $R" 2
    one "base $sb: an empty line before the first" 0 $'\n'"$p$p" 2
    one "base $sb: a doubled blank" 0 "${p}1  2 $R" 2
    one "base $sb: a blank before a line" 0 "$p 1 2 $R" 2
    one "base $sb: a blank after a line" 0 "1 2 $R "$'\n'"1 2 $R" 2
    one "base $sb: two fields and a blank after them" 0 "1 2 "$'\n'"1 2 $R" 2
    one "base $sb: a blank and two fields" 0 " 1 $R"$'\n'"1 2 $R" 2
    one "base $sb: a TAB between two fields" 0 "${p}1"$'\t'"2 $R" 2
    one "base $sb: a letter in a size" 0 "${p}1f 2 $R" 2
    one "base $sb: a negative size" 0 "$p-1 2 $R" 2
    one "base $sb: a negative size and a negative time" 0 "1 -2 $R"$'\n'"-1 2 $R" 2
    one "base $sb: a time of a sign alone" 0 "${p}1 - $R" 2
    one "base $sb: a time of two signs" 0 "${p}1 --2 $R" 2
    one "base $sb: a sign inside a time" 0 "${p}1 2-2 $R" 2
    one "base $sb: a mode that is no number" 0 "${p}1 2 $B" 2
    one "base $sb: a mode with a sign" 0 "${p}1 2 -$R" 2
    one "base $sb: a mode with a ;" 0 "${p}1 2 $R;" 2
    one "base $sb: globs" 0 "${p}* ? [a]" 2
    one "base $sb: bytes past ASCII" 0 "${p}1 2"$'\303\251'" $R" 2
done

# random damage: one to three characters of a plain answer put in, taken out
# or exchanged; the seed is fixed, so a failure repeats
RANDOM=2303
CH=(' ' $'\n' - 0 7 9 a F g x '*' ';' $'\t' ' ' $'\n')
n=0 bad='' TOOK=0
for (( k = 0; k < 3000; k++ )); do
    __tp_sb=$(( k & 1 ? 16 : 8 ))
    c=$(( RANDOM % 4 + 1 )) a='' fmt=%x
    if (( __tp_sb == 8 )); then fmt=%o; fi
    for (( i = 0; i < c; i++ )); do
        printf -v m "$fmt" $(( RANDOM % 3 ? 0100644 : RANDOM ))
        a+=${a:+$'\n'}"$(( RANDOM % 200 )) $(( RANDOM % 300 - 30 )) $m"
    done
    for (( i = RANDOM % 4; i > 0; i-- )); do
        j=$(( RANDOM % ${#a} )) x=${CH[RANDOM % ${#CH[@]}]}
        case $(( RANDOM % 3 )) in 0) a=${a:0:j}$x${a:j} ;; 1) a=${a:0:j}${a:j+1} ;; *) a=${a:0:j}$x${a:j+1} ;; esac
        [[ -n $a ]] || a=1
    done
    # ($( ) never leaves a newline at the end)
    while [[ $a == *$'\n' ]]; do a=${a%$'\n'}; done
    n=$(( n + 1 ))
    both "$a" "$c" || { printf -v x '%q (base %s, %s names): %s' "$a" "$__tp_sb" "$c" "$WHY"; bad+=" $x;"; (( ${#bad} < 600 )) || break; }
done
if [[ -z "$bad" ]] && (( TOOK < 700 || TOOK > 2500 )); then bad="$TOOK of $n taken whole: the mix is off"; fi
ok "$n damaged answers: each as the loop reads it, or left to it ($TOOK taken whole)" "$bad"

# the modes alone, out of a few that are made of one another
bad='' TOOK=0
P16=( 81a4 81a4 81a4 41ed 43ed 1755 755 81a 4 a4 f 75 1ed 6 0 ) P8=( 100644 100644 100644 40755 41755 1755 755 100 644 1006 44 4 7 75 0 )
for (( k = 0; k < 3000; k++ )); do
    c=$(( RANDOM % 6 + 1 )) j=$(( RANDOM % 3 + 1 )) a='' w=()
    if (( k & 1 )); then __tp_sb=16 ms=( "${P16[@]}" ); else __tp_sb=8 ms=( "${P8[@]}" ); fi
    for (( i = 0; i < j; i++ )); do w+=( "${ms[RANDOM % 15]}" ); done
    for (( i = 0; i < c; i++ )); do a+=${a:+$'\n'}"$i $k ${w[RANDOM % j]}"; done
    both "$a" "$c" || { printf -v x '%q (base %s): %s' "$a" "$__tp_sb" "$WHY"; bad+=" $x;"; (( ${#bad} < 600 )) || break; }
done
if [[ -z "$bad" ]] && (( TOOK != 3000 )); then bad="$TOOK of 3000 taken whole"; fi
ok "3000 answers of 1 to 3 modes made of one another: taken whole, as the loop reads them" "$bad"

# ---- the arrays' states --------------------------------------------------------------
kt_test_section "040: only at the end of dense arrays"
# TITLE TAKEN FIRST INDEX...: the four arrays hold exactly the INDEXes
state() {
    local t="$1" want="$2" f="$3" i rc=0 bad='' b
    shift 3
    __td_xk=() __td_xs=() __td_xt=() __td_xm=()
    for i; do __td_xk[i]=k$i __td_xs[i]=1$i __td_xt[i]=2$i __td_xm[i]=3$i; done
    b=$(declare -p __td_xk __td_xs __td_xt __td_xm)
    __td_o="1 2 81a4"$'\n'"3 4 41ed" __td_c=2 __td_f=$f __tp_sb=16
    tdirectory._statAll || rc=$?
    if (( rc != ! want )); then bad="rc $rc"
    elif (( rc )); then [[ "$(declare -p __td_xk __td_xs __td_xt __td_xm)" == "$b" ]] || bad="refused, but the arrays changed"
    elif [[ "${__td_xk[f]-}${__td_xk[f + 1]-} ${__td_xs[f + 1]-} ${__td_xt[f + 1]-} ${__td_xm[f]-} ${#__td_xk[@]}" != "fd 3 4 644 $(( f + 2 ))" ]]; then bad="${__td_xk[*]}"; fi
    ok "$t" "$bad"
}
state "empty arrays, FIRST 0" 1 0
state "FIRST 3 after 0 1 2" 1 3 0 1 2
state "FIRST 3 on empty arrays" 0 3
state "FIRST 1 after 0 1 2 (read again)" 0 1 0 1 2
state "FIRST 3 after 0 1 2 3 (read again)" 0 3 0 1 2 3
state "FIRST 3 after 0 2 (a hole)" 0 3 0 2
state "FIRST 3 after 0 2 4 (as many elements, one behind FIRST)" 0 3 0 2 4
state "FIRST 3 after 0 2 3 (as many elements, one at FIRST)" 0 3 0 2 3
__td_xk=( f f ) __td_xs=( 1 2 ) __td_xt=( 1 2 ) __td_xm=( 1 ) __td_f=2 __td_o='1 2 81a4' __td_c=1
kt_test_start "four arrays of two lengths: refused"
if tdirectory._statAll; then kt_test_fail "taken"; elif (( ${#__td_xk[@]}${#__td_xs[@]}${#__td_xt[@]}${#__td_xm[@]} == 2221 )); then kt_test_pass ok; else kt_test_fail "changed"; fi
unset -v __td_xk __td_xs __td_xt __td_xm __td_o __td_c __td_f __tp_sb

# ---- the API, _statAll on and off ------------------------------------------------------
kt_test_section "040: the slice API with and without it"
eval "tdirectory._statAll.on() $(declare -f tdirectory._statAll | tail -n +2)"
F="$W/f"
mkdir -p "$F/dir a" "$F/dir b"
for (( i = 0; i < 26; i++ )); do printf -v n 'file %02d' "$i"; printf '%*s' "$i" '' > "$F/$n"; done
printf 'x' > "$F/-dash"; printf 'yy' > "$F/"$'nl\nname'; printf 'zzz' > "$F/-"
chmod 755 "$F/file 03" "$F/file 04" 2>/dev/null || :
TAKEN=0
tpath._statInfoFmt   # (its probe is a stat call: before the calls are counted)
tdirectory._statAll() {
    (( FAST )) || return 1
    tdirectory._statAll.on || return
    TAKEN=$(( TAKEN + 1 ))
}
# the real tool, each call logged
stat() { printf 'x' >> "$CALLS"; command stat "$@"; }
# TITLE TAKEN(at least) FROM:COUNT...: these ranges in this order, then
# entriesEnd; PRE is evaluated after entriesBegin
PRE=''
api() {
    local t="$1" want="$2" FAST r out0='' out1='' o tk=0 bad=''
    shift 2
    for FAST in 0 1; do
        : > "$CALLS"; TAKEN=0
        [[ -e "$F/file 09" ]] || printf '%9s' '' > "$F/file 09"
        tdirectory.entriesBegin "$F" P
        o="n $RESULT"
        eval "$PRE"
        for r; do tdirectory.entriesStat P "${r%:*}" "${r#*:}"; o+=" rc $? R $RESULT"; done
        o+=$'\n'"$(declare -p P_name P_kind P_size P_mtime P_mode)"
        tdirectory.entriesEnd P
        o+=$'\n'"E $RESULT $(declare -p P_name P_kind P_size P_mtime P_mode) calls $(<"$CALLS")"
        printf -v "out$FAST" '%s' "$o"
        tk=$TAKEN
    done
    if [[ "$out0" != "$out1" ]]; then bad="differs"$'\n'"$out0"$'\n---\n'"$out1"
    elif (( tk < want || ( want == 0 && tk ) )); then bad="taken whole $tk times, expected $want"; fi
    ok "$t" "$bad"
}
tdirectory.entriesBegin "$F" P; N=$RESULT
api "$N entries, fewer than __TD_STAT_WHOLE: left to the loop" 0 0:1000
__TD_STAT_WHOLE=$N
api "as many entries as __TD_STAT_WHOLE: taken whole" 1 0:1000
__TD_STAT_WHOLE=$(( N + 1 ))
api "one fewer: the loop" 0 0:1000
__TD_STAT_WHOLE=1
api "the whole list in one call" 1 0:1000
api "slices of 10 in order" 4 0:10 10:10 20:10 30:10
api "slices of 1" 3 0:1 1:1 2:1
api "back to front: the last goes by the loop, and so do the rest" 0 20:20 10:10 5:5
api "the middle first, then the start (a hole stays)" 1 0:3 10:4 3:7 14:3
api "a range read twice" 2 0:10 10:10 5:10 0:10
api "as many elements as FROM, but not the first ones" 1 0:4 5:2 6:3
__TD_STAT_CHUNK=30
api "a call limit of 30 characters inside the ranges" 2 0:10 10:25
__TD_STAT_CHUNK=1
api "one name a call" 3 0:4 4:4
__TD_STAT_CHUNK=65536
# (both ways to build a range's names: the switch above does not tell them)
FAST=1 bad=''
tdirectory.entriesBegin "$F" Q; tdirectory.entriesStat Q 0 1000
for r in 3:10 6:2; do
    tdirectory.entriesBegin "$F" P
    unset 'P_name[7]'
    tdirectory.entriesStat P "${r%:*}" "${r#*:}"
    for (( i = ${r%:*}; i < ${r%:*} + ${r#*:}; i++ )); do
        if (( i == 7 )); then [[ "${P_kind[7]-}" == - ]] || bad+=" $r: 7 has the kind '${P_kind[7]-}'"
        elif [[ "${P_kind[i]-} ${P_size[i]-} ${P_mode[i]-}" != "${Q_kind[i]} ${Q_size[i]} ${Q_mode[i]}" ]]; then bad+=" $r: $i is not its own"; fi
    done
done
ok "a hole in the names, inside a range and in a small part of the list: every other entry has its own details" "$bad"
PRE='rm -f -- "$F/file 09"'
api "a name gone since the glob: its slice by the loop, the next one whole" 1 0:20 20:20
PRE=''
# (a line short for the whole list; each half answered in full, but with rc 1:
# the halving takes no such answer)
stat() {
    printf 'x' >> "$CALLS"
    if (( $# > 20 )); then command stat "$@" | tail -n +2; else command stat "$@"; fi
    return 1
}
api "a stat that fails with a full answer for each half: not taken whole" 0 0:1000
unset -f stat

# getEntriesInfo reads the same
FAST=0; tdirectory.getEntriesInfo "$F" P; a="$RESULT $(declare -p P_name P_kind P_size P_mtime P_mode)"
FAST=1; TAKEN=0; tdirectory.getEntriesInfo "$F" P; b="$RESULT $(declare -p P_name P_kind P_size P_mtime P_mode)"
kt_test_start "getEntriesInfo: one answer, taken whole, the same arrays ($N entries)"
if [[ "$a" == "$b" ]] && (( TAKEN == 1 )); then kt_test_pass ok; else kt_test_fail "taken $TAKEN"$'\n'"$a"$'\n'"$b"; fi

for ro in '' 'readonly LC_ALL=C'; do
kt_test_start "integer arrays of the caller's, set -eu, nocasematch, a caller's IFS${ro:+, $ro}"
out="$(bash -c "set -eu; $ro
source '$UNIT'
shopt -s nocasematch; IFS=1; __TD_STAT_WHOLE=1
declare -ai Q_size=() Q_mtime=() Q_mode=()
tdirectory.entriesBegin '$F' Q; tdirectory.entriesStat Q 0 5; tdirectory.entriesStat Q 5 100; tdirectory.entriesEnd Q
IFS=' '; echo \"\$RESULT \${Q_kind[*]} \${Q_size[*]}\"" 2>&1)"
IFS=' '; want="$RESULT ${P_kind[*]} ${P_size[*]}"; IFS=$' \t\n'
if [[ "$out" == "$want" ]]; then kt_test_pass ok; else kt_test_fail "got '$out', want '$want'"; fi
done
