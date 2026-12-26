#!/usr/bin/env bash
# 038_EntriesDiff.sh — kfm stage 1 (kcl docs/dev/fm/PLAN.md §5.2): the fast
# getEntriesInfo and the chunk API (entriesBegin / entriesStat / entriesEnd)
# against the getEntriesInfo body they replaced, kept below VERBATIM as the
# reference (only its three function names changed). All five arrays must be
# equal, element by element, on:
#   * odd names: space, leading `-`, a name that IS `-` (GNU stat reads it as
#     standard input), newline, TAB, ESC, `* ? [`, a trailing space, UTF-8,
#     an invalid byte where the runtime keeps it, a backslash (not Windows),
#     dot-entries, links (to a file, to a directory, dangling, a two-link
#     loop), a directory, a FIFO where mkfifo works, an unsearchable
#     directory (not as root, not on NTFS);
#   * call chunks (__TD_STAT_CHUNK 1, 40, the default), PATTERNs, DIR forms
#     (trailing separator, relative under a CDPATH that could steer `cd`,
#     a directory named `-`);
#   * stat answers the real stat never gives (a `stat` function in the
#     test), under the GNU and the BSD format: fields that are not numbers,
#     a line of 4 or 2 tokens, a missing line, a full answer with rc 1 —
#     each kept or dropped the same way; every file-type nibble x 7 modes;
#   * an entry that vanishes after the glob (and the new body's halving
#     costs ~2 log2(n) stat calls, the old one n + 1); DIR removed after
#     the first call;
#   * a `stat` planted in DIR under a PATH with an empty or `.` entry (and
#     set +h); a function named `cd`;
#   * the README's byte-order form (GLOBSORT= once, `local LC_ALL=C`) and a
#     readonly LC_ALL under set -eu (kcl README §1.6).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"
source "$SCRIPT_DIR/symlink_helper.sh"

kt_test_init "EntriesDiff" "$SCRIPT_DIR" "$@"

TDIRECTORY_DIR="$SCRIPT_DIR/.."
UNIT="$TDIRECTORY_DIR/tdirectory.sh"
source "$UNIT"

W="$(cd "$(kt_fixture_tmpdir)" && pwd)"
CALLS="$W/stat_calls.txt"

# ---- the reference: getEntriesInfo before stage 1 (kcl c916dd2), verbatim but
#      for the three function names (tdirectory.getEntriesInfo ->
#      ref.getEntriesInfo, tdirectory._statChunk -> ref._statChunk,
#      tdirectory._infoAdd -> ref._infoAdd). It reads the unit's
#      __TD_STAT_CHUNK and calls the unit's helpers that stage 1 kept. ----------
# shellcheck disable=SC2206,SC2034
ref._statChunk() {
    local IFS=$' \t\n'
    local -a __td_tok=()
    local __td_j __td_k
    __tp_e=$(stat "$__tp_sf" "$__tp_sm" -- "${__td_cp[@]}" 2>/dev/null)
    __td_tok=( $__tp_e )
    if (( ${#__td_tok[@]} == 3 * ${#__td_cn[@]} )); then
        # Indexed, not sliced: `${a[@]:off:3}` walks the array from its start
        # and made a 500-entry listing quadratic.
        for (( __td_j = 0, __td_k = 0; __td_j < ${#__td_cn[@]}; __td_j++, __td_k += 3 )); do
            ref._infoAdd "${__td_cn[__td_j]}" "${__td_tok[__td_k]}" \
                "${__td_tok[__td_k + 1]}" "${__td_tok[__td_k + 2]}" || :
        done
        return 0
    fi
    for (( __td_j = 0; __td_j < ${#__td_cn[@]}; __td_j++ )); do
        __tp_e=$(stat "$__tp_sf" "$__tp_sm" -- "${__td_cp[__td_j]}" 2>/dev/null) || continue
        __td_tok=( $__tp_e )
        if (( ${#__td_tok[@]} == 3 )); then
            ref._infoAdd "${__td_cn[__td_j]}" "${__td_tok[@]}" || :
        fi
    done
}

ref._infoAdd() {
    local __td_m
    if [[ ! "$2" =~ ^[0-9]+$ || ! "$3" =~ ^-?[0-9]+$ ]] || ! tpath._isStatMode "$4"; then
        return 1
    fi
    __td_m=$(( $__tp_sb#$4 ))
    tpath._modeKind "$__td_m"
    __td_on+=( "$1" )
    __td_ok+=( "$__tp_k" )
    __td_os+=( "$2" )
    __td_ot+=( "$3" )
    printf -v __td_m '%o' $(( __td_m & 07777 ))
    __td_om+=( "$__td_m" )
}

ref.getEntriesInfo() {
    local __td_dir="${1:-}" __td_pre="${2:-}" __td_pat="${3:-*}"
    local __td_r __td_pfx __td_p __td_base __td_suf __td_i=0 __td_n __td_len
    local __td_g_dot __td_g_fail __td_g_ext __td_g_null
    local __tp_sf __tp_sm __tp_sb __tp_e __tp_k
    local -a __td_names=() __td_cn=() __td_cp=()
    local -a __td_on=() __td_ok=() __td_os=() __td_ot=() __td_om=()

    if [[ -z "$__td_dir" ]]; then
        tdirectory._debug "Error: Directory path cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    for __td_suf in name kind size mtime mode; do
        if [[ -z "$__td_pre" ]] || tpath._badOutName "${__td_pre}_$__td_suf"; then
            tdirectory._debug "Error: bad output prefix '$__td_pre'"
            tpath._ret "" 2
            return 2
        fi
    done
    tdirectory._trimSeps "$__td_dir"
    if [[ -n "$__td_r" ]]; then
        __td_dir="$__td_r"
    fi
    if [[ ! -d "$__td_dir" ]]; then
        tdirectory._debug "Error: Directory does not exist: $__td_dir"
        tpath._ret "" 1
        return 1
    fi
    # "/" must not become "//": that is a network path on cygwin.
    __td_pfx="$__td_dir/"
    if [[ "$__td_dir" == "/" ]]; then
        __td_pfx="/"
    fi

    # nullglob instead of an `[[ -e ]]` per entry: that probe is a syscall
    # each, a third of the time of a 500-entry listing on Windows. The glob
    # reads the directory itself, so a broken link is matched too.
    tdirectory._globOn
    __td_g_null=1; shopt -q nullglob || __td_g_null=0
    shopt -s nullglob
    for __td_p in "$__td_pfx"*; do
        __td_base="${__td_p##*/}"
        if [[ "$__td_base" == $__td_pat ]]; then
            __td_names+=( "$__td_base" )
        fi
    done
    if (( __td_g_null == 0 )); then shopt -u nullglob; fi
    tdirectory._globOff

    __td_n=${#__td_names[@]}
    if (( __td_n > 0 )) && ! tpath._statInfoFmt; then
        tdirectory._debug "Error: no usable stat"
        tpath._ret "" 1
        return 1
    fi
    while (( __td_i < __td_n )); do
        __td_cn=()
        __td_cp=()
        __td_len=0
        while (( __td_i < __td_n )) \
            && (( ${#__td_cn[@]} == 0 || __td_len < __TD_STAT_CHUNK )); do
            __td_cn+=( "${__td_names[__td_i]}" )
            __td_cp+=( "$__td_pfx${__td_names[__td_i]}" )
            __td_len=$(( __td_len + ${#__td_pfx} + ${#__td_names[__td_i]} + 1 ))
            __td_i=$(( __td_i + 1 ))
        done
        ref._statChunk
    done

    local -n __td_rn="${__td_pre}_name" __td_rk="${__td_pre}_kind" \
        __td_rs="${__td_pre}_size" __td_rt="${__td_pre}_mtime" \
        __td_rm="${__td_pre}_mode"
    __td_rn=( ${__td_on[@]+"${__td_on[@]}"} )
    __td_rk=( ${__td_ok[@]+"${__td_ok[@]}"} )
    __td_rs=( ${__td_os[@]+"${__td_os[@]}"} )
    __td_rt=( ${__td_ot[@]+"${__td_ot[@]}"} )
    __td_rm=( ${__td_om[@]+"${__td_om[@]}"} )
    tpath._ret "${#__td_on[@]}"
}
# ---- end of the reference ------------------------------------------------------

# ARRAY-A ARRAY-B -> rc 0 when equal element by element; else DIFF = the first
# difference
DIFF=''
arreq() {
    local -n __ea="$1" __eb="$2"
    local __i
    if (( ${#__ea[@]} != ${#__eb[@]} )); then
        DIFF="$1/$2 count ${#__ea[@]}/${#__eb[@]}"
        return 1
    fi
    for (( __i = 0; __i < ${#__ea[@]}; __i++ )); do
        if [[ "${__ea[__i]}" != "${__eb[__i]}" ]]; then
            DIFF="$1[$__i] $(printf '%q' "${__ea[__i]}") / $(printf '%q' "${__eb[__i]}")"
            return 1
        fi
    done
}

# TITLE PREFIX-A PREFIX-B [COUNT-A COUNT-B]: all five arrays equal
same() {
    local s bad=''
    kt_test_start "$1"
    for s in name kind size mtime mode; do
        arreq "${2}_$s" "${3}_$s" || bad+=" $DIFF;"
    done
    if [[ $# -ge 5 && "$4" != "$5" ]]; then
        bad+=" RESULT $4/$5"
    fi
    if [[ -z "$bad" ]]; then
        local -n __sn="${2}_name"
        kt_test_pass "$1 (${#__sn[@]} entries)"
    else
        kt_test_fail "$1:$bad"
    fi
}

# DIR PREFIX SLICE [PATTERN]: the chunk API in slices of SLICE, back to front
# (any order must give the same arrays)
chunked() {
    local d="$1" p="$2" sl="$3" n f
    tdirectory.entriesBegin "$d" "$p" "${4:-*}" || return
    n=$RESULT
    for (( f = (n - 1) / sl * sl; f >= 0; f -= sl )); do
        tdirectory.entriesStat "$p" "$f" "$sl" || :
    done
    tdirectory.entriesEnd "$p"
}

# DIR [PATTERN]: ref vs getEntriesInfo vs the chunk API (slices of 3)
diff3() {
    local d="$1" pat="${2:-*}" tag="${3:-}" rn nn cn
    ref.getEntriesInfo "$d" R "$pat"; rn=$RESULT
    tdirectory.getEntriesInfo "$d" N "$pat"; nn=$RESULT
    chunked "$d" C 3 "$pat"; cn=$RESULT
    same "getEntriesInfo == the old body$tag" R N "$rn" "$nn"
    same "entriesBegin/Stat/End == the old body$tag" R C "$rn" "$cn"
}

# ---- the odd-name fixture ------------------------------------------------------
D="$W/odd"
mkdir -p "$D/sub dir" "$D/.hiddendir"
made=( )
mk() {   # NAME CONTENT -> a file, recorded in made when it could be made
    printf '%s' "$2" > "$D/$1" 2>/dev/null || return 0
    if [[ -e "$D/$1" ]]; then made+=( "$1" ); fi
}
mk 'a b.txt' 1
mk '-lead.txt' 22
mk '-' 333
mk $'nl\nx.txt' 4444
mk $'tab\tx.txt' 55555
mk $'esc\e[31m.txt' 666666
mk 'star*q?br[x' 7777777
mk 'trail ' 88888888
mk $'\303\251t\303\251.txt' 9
mk $'\346\227\245\346\234\254.txt' 10
mk '.hidden' 11
if (( ! __TPATH_IS_WINDOWS )); then
    mk 'back\slash' 12
fi
mk $'bad\xffbyte' 13
printf '0123456789' > "$D/target"
links=''
if kt_make_symlink "$D/tolink" target && kt_make_symlink "$D/todir" 'sub dir' \
    && kt_make_symlink "$D/dangling" nowhere; then
    links+=' links'
fi
if kt_make_symlink "$D/loop1" loop2 && kt_make_symlink "$D/loop2" loop1; then
    links+=' loop'
fi
fifo=''
if mkfifo "$D/fifo" 2>/dev/null; then
    fifo=' fifo'
fi

kt_test_start "the fixture: every entry is listed (none dropped), kinds of the special ones"
shopt -s dotglob nullglob
glob=( "$D"/* )
shopt -u dotglob nullglob
tdirectory.getEntriesInfo "$D" N
bad=''
(( RESULT == ${#glob[@]} )) || bad+=" count $RESULT, glob ${#glob[@]};"
declare -A kindof=()
for (( i = 0; i < ${#N_name[@]}; i++ )); do kindof["x${N_name[i]}"]=${N_kind[i]}; done
note=''
for n in "${made[@]}"; do
    if [[ -z "${kindof["x$n"]+x}" ]]; then
        if [[ "$n" == $'bad\xffbyte' ]] && (( __TPATH_IS_WINDOWS )); then
            note=', the runtime maps the byte 0xff (compared as listed)'
        else
            bad+=" $(printf '%q' "$n") missing;"
        fi
    fi
done
want=( "x-=f" "xsub dir=d" "xtarget=f" )
[[ "$links" == *links* ]] && want+=( "xtolink=l" "xtodir=l" "xdangling=l" )
[[ "$links" == *loop* ]] && want+=( "xloop1=l" "xloop2=l" )
[[ -n "$fifo" ]] && want+=( "xfifo=o" )
for w in "${want[@]}"; do
    [[ "${kindof["${w%=*}"]:-?}" == "${w##*=}" ]] || bad+=" ${w%=*}=${kindof["${w%=*}"]:-?};"
done
if [[ -z "$bad" ]]; then
    kt_test_pass "$RESULT entries, ${#made[@]} odd files$links$fifo$note"
else
    kt_test_fail "$bad"
fi

kt_test_start "the name '-' gets its own size, not standard input's"
i=-1
for (( j = 0; j < ${#N_name[@]}; j++ )); do [[ "${N_name[j]}" == - ]] && i=$j; done
if (( i >= 0 )) && [[ "${N_size[i]}" == 3 ]]; then kt_test_pass "size 3"; else kt_test_fail "index $i size ${N_size[i]:-}"; fi

diff3 "$D" '*' ''
saved_chunk=$__TD_STAT_CHUNK
__TD_STAT_CHUNK=1
diff3 "$D" '*' ' (chunk 1: one stat call per name)'
__TD_STAT_CHUNK=40
diff3 "$D" '*' ' (chunk 40: a few names per call)'
__TD_STAT_CHUNK=$saved_chunk
diff3 "$D" '*.txt' ' (PATTERN *.txt)'
diff3 "$D" '-*' ' (PATTERN -*)'
diff3 "$D" '@(t*|*[[:space:]]*)' ' (an extglob PATTERN)'
diff3 "$D/" '*' ' (DIR with a trailing /)'

# DIR forms: relative under a CDPATH that holds a decoy of the same name, and
# a directory named `-` (`cd -` = $OLDPWD)
mkdir -p "$W/rel/d" "$W/cdp/d" "$W/rel/-"
printf 'a' > "$W/rel/d/one"; printf 'bb' > "$W/rel/d/-"
printf 'decoy' > "$W/cdp/d/decoy"
printf 'ccc' > "$W/rel/-/in-dash"; printf 'd' > "$W/rel/-/-"
cd "$W/rel" || exit 1
CDPATH="$W/cdp"
diff3 d '*' ' (relative DIR, a CDPATH decoy)'
diff3 - '*' " (a DIR named '-')"
unset CDPATH
cd "$W" || exit 1
# LINK/.. is the link target's parent for the kernel (the glob, the old
# body's paths), but the link's own directory for a logical cd
if kt_make_symlink "$W/lk" "$D/sub dir"; then
    diff3 "$W/lk/.." '*' ' (DIR = LINK/..: physical, as the kernel reads it)'
else
    kt_test_start "DIR = LINK/.. (skipped)"
    kt_test_pass "SKIP: ENV: no native symlink here"
fi

# ---- an unsearchable directory: the glob lists names, stat answers none -------
U="$W/unsearchable"
mkdir -p "$U"
printf 'x' > "$U/f1"; printf 'y' > "$U/f2"
chmod 0600 "$U" 2>/dev/null || :
if [[ -r "$U" && ! -x "$U" ]]; then
    # Linux, BSD: stat cannot pass it either, all dropped; Cygwin with ACLs:
    # cd refuses, Windows lets stat through, both bodies list the entries
    diff3 "$U" '*' ' (an unsearchable directory)'
    kt_test_start "an unsearchable directory: entriesStat rc 0 (it is there), RESULT = the old body's count"
    ref.getEntriesInfo "$U" R; want=$RESULT
    tdirectory.entriesBegin "$U" C
    tdirectory.entriesStat C 0 10; rc=$?
    if (( rc == 0 && RESULT == want )); then kt_test_pass "rc 0, $RESULT"; else kt_test_fail "rc $rc RESULT '$RESULT' want $want"; fi
else
    kt_test_start "an unsearchable directory (skipped)"
    kt_test_pass "SKIP: ENV: chmod 0600 leaves the directory searchable here (root, or NTFS)"
fi
chmod 0755 "$U" 2>/dev/null || :

# ---- stat answers the real stat never gives (a `stat` function) ----------------
# Under both formats (__TP_STAT, tpath's cached flavour): GNU's hex mode and
# BSD's octal one.
# These files are there, only the fake has no answer for them. Since 2026-12-26
# the unit keeps such an entry, without details (tdirectory._statGone; 042 holds
# that); the old body dropped it: the rule is off for this group.
eval "gone_$(declare -f tdirectory._statGone)"
tdirectory._statGone() {
    tdirectory._statDash "$1" $(( $1 + $# - 1 ))
    __td_bad=$(( __td_bad + $# - 1 ))
}
declare -A FAKE=()
stat() {   # the fake: a line per name from FAKE, nothing (and rc 1) when absent
    local a past=0 rc=0
    printf 'x' >> "$CALLS"
    for a in "$@"; do
        if (( past )); then
            a="${a##*/}"
            if [[ -n "${FAKE[$a]+x}" ]]; then printf '%s\n' "${FAKE[$a]}"; else rc=1; fi
            if [[ "$a" == rcone ]]; then rc=1; fi
        elif [[ "$a" == "--" ]]; then
            past=1
        fi
    done
    return "$rc"
}
fakedir() {   # DIR NAME... -> DIR holds exactly these (empty) files
    local d="$1" n
    shift
    rm -rf -- "$d"; mkdir -p -- "$d"
    for n in "$@"; do : > "$d/$n"; done
}
tpath._statInfoFmt
saved_flavour=$__TP_STAT
ran=''
valid=( ok1 negmt zeros adir hugemode hugesize )
invalid=( badsize negsize badmt dashmt dash2 badmode signmode )
for fl in gnu bsd; do
    __TP_STAT=$fl
    tpath._statInfoFmt
    if [[ $fl == gnu ]]; then
        REG=81a4 REGU=81A4 DIRM=41ed BADM=81g4 HUGE=fffffffffffffffffffff
    else
        REG=100644 REGU=100644 DIRM=40755 BADM=100648 HUGE=7777777777777777777777777
    fi
    FAKE=(
        [ok1]="1 1700000000 $REG"
        [negmt]="22 -100 $REG"
        [zeros]="007 1700000000 $REGU"
        [adir]="0 1700000000 $DIRM"
        [hugemode]="9 1 $HUGE"
        [hugesize]="99999999999999999999999 1 $REG"
        [badsize]="12x 1700000000 $REG"
        [negsize]="-5 1700000000 $REG"
        [badmt]="3 1700000000x $REG"
        [dashmt]="3 - $REG"
        [dash2]="3 --5 $REG"
        [badmode]="4 1700000000 $BADM"
        [signmode]="4 1700000000 -$REG"
        [four]="5 1 2 $REG"
        [two]="6 $REG"
        [rcone]="7 1700000000 $REG"
    )
    fakedir "$W/fakeA" "${valid[@]}" "${invalid[@]}"
    diff3 "$W/fakeA" '*' " ($fl fake stat: fields that are not numbers)"
    kt_test_start "$fl fake stat: the valid entries stay, the invalid ones are dropped"
    tdirectory.getEntriesInfo "$W/fakeA" N
    got=" ${N_name[*]} "; bad=''
    for n in "${valid[@]}"; do [[ "$got" == *" $n "* ]] || bad+=" $n missing;"; done
    for n in "${invalid[@]}"; do [[ "$got" == *" $n "* ]] && bad+=" $n kept;"; done
    tdirectory.entriesBegin "$W/fakeA" C
    tdirectory.entriesStat C 0 100
    (( RESULT == ${#valid[@]} )) || bad+=" entriesStat RESULT $RESULT;"
    if [[ -z "$bad" ]]; then kt_test_pass "${#valid[@]} kept, entriesStat RESULT ${#valid[@]}"; else kt_test_fail "$bad"; fi
    fakedir "$W/fakeB" "${valid[@]}" "${invalid[@]}" four gone
    diff3 "$W/fakeB" '*' " ($fl fake stat: a 4-token line and a missing one)"
    fakedir "$W/fakeC" "${valid[@]}" two
    diff3 "$W/fakeC" '*' " ($fl fake stat: a 2-token line)"
    # A full answer from a stat that fails (rcone: its line, then rc 1): the
    # old body took it from a chunk's one call, but dropped the name in its
    # one-call-per-name retry after a short answer.
    fakedir "$W/fakeD" rcone
    diff3 "$W/fakeD" '*' " ($fl fake stat: one name, a full answer, rc 1)"
    fakedir "$W/fakeE" rcone ok1 gone
    diff3 "$W/fakeE" '*' " ($fl fake stat: a full answer with rc 1, in a retry)"
    kt_test_start "$fl fake stat: rc 1 with a full answer is kept from one call, dropped in a retry"
    tdirectory.getEntriesInfo "$W/fakeD" N; got="${N_name[*]}"
    tdirectory.getEntriesInfo "$W/fakeE" N; got+=" / ${N_name[*]}"
    if [[ "$got" == "rcone / ok1" ]]; then kt_test_pass "$got"; else kt_test_fail "$got"; fi
    # A stat that answers no name at all (rc 1): every name '-' from that one
    # call, no halving (the old body: one more call per name)
    fakedir "$W/fakeF" n1 n2 n3 n4 n5 n6 n7 n8
    diff3 "$W/fakeF" '*' " ($fl fake stat: no name answered)"
    : > "$CALLS"; tdirectory.getEntriesInfo "$W/fakeF" N; got="$RESULT $(<"$CALLS")"
    kt_test_start "$fl fake stat: no name answered costs one call"
    if [[ "$got" == "0 x" ]]; then kt_test_pass "RESULT 0, 1 call"; else kt_test_fail "RESULT and calls: $got"; fi

    # Every file-type nibble x permission sets with the setuid, setgid and
    # sticky bits: the kind table and the octal digits
    FAKE=()
    names=()
    for (( t = 0; t < 16; t++ )); do
        for p in 0 7777 4755 1777 644 2711 7; do
            m=$(( t << 12 | 8#$p ))
            if [[ $fl == gnu ]]; then printf -v v '%x' "$m"; else printf -v v '%o' "$m"; fi
            FAKE["t${t}_p$p"]="$(( t * 1000 + 8#$p )) $(( 1600000000 + t )) $v"
            names+=( "t${t}_p$p" )
        done
    done
    fakedir "$W/kinds" "${names[@]}"
    diff3 "$W/kinds" '*' " ($fl: 16 file types x 7 modes)"
    tdirectory.entriesBegin "$W/kinds" C
    tdirectory.entriesStat C 0 1000
    tdirectory.entriesEnd C
    same "$fl: 16 file types x 7 modes, the chunk API in one slice" R C 112 "$RESULT"
    kt_test_start "$fl: 16 file types x 7 modes: d f l by their nibble, o for the rest"
    got=''
    for (( i = 0; i < ${#N_name[@]}; i++ )); do
        case "${N_name[i]}" in
            t4_p7777|t8_p4755|t10_p644) got+=" ${N_name[i]}=${N_kind[i]}:${N_mode[i]}" ;;
        esac
    done
    kinds=" ${N_kind[*]} "; nd=${kinds//[!d]/}; nf=${kinds//[!f]/}; nl=${kinds//[!l]/}
    if [[ "$got" == " t10_p644=l:644 t4_p7777=d:7777 t8_p4755=f:4755" && ${#nd} == 7 && ${#nf} == 7 && ${#nl} == 7 ]]; then
        kt_test_pass "7 d, 7 f, 7 l, 91 o"
    else
        kt_test_fail "$got; d ${#nd} f ${#nf} l ${#nl}"
    fi
    ran+=" $fl"
done
# An arithmetic error (a mode digit the format's base refuses, let through)
# would abort the whole loop at top level, the cases after it unrun: no FAIL.
kt_test_start "the fake-stat cases ran under both formats"
if [[ "$ran" == " gnu bsd" ]]; then kt_test_pass "gnu bsd"; else kt_test_fail "ran:${ran:- none}"; fi
__TP_STAT=$saved_flavour
tpath._statInfoFmt
unset -f stat
tdirectory._statGone() { gone_tdirectory._statGone "$@"; }

# ---- an entry that vanishes after the glob ----------------------------------
# Two equal directories of 64 files with set mtimes; the stat function removes
# v37 before its first call, so each body sees a short answer.
mkvan() {
    local d="$1" i n
    local -a f=()
    rm -rf -- "$d"; mkdir -p -- "$d"
    for (( i = 0; i < 64; i++ )); do printf -v n 'v%02d' "$i"; printf '%*s' "$i" '' > "$d/$n"; f+=( "$d/$n" ); done
    touch -d '@1700000000' -- "${f[@]}" 2>/dev/null || touch -t 202311142213.20 -- "${f[@]}"
}
mkvan "$W/vanA"; mkvan "$W/vanB"; mkvan "$W/vanC"
VAN=''
stat() {
    printf 'x' >> "$CALLS"
    if [[ -n "$VAN" && -e "$VAN/v37" ]]; then rm -f -- "$VAN/v37"; fi
    command stat "$@"
}
VAN="$W/vanA"; : > "$CALLS"; ref.getEntriesInfo "$VAN" R; rn=$RESULT; rcalls=$(<"$CALLS")
VAN="$W/vanB"; : > "$CALLS"; tdirectory.getEntriesInfo "$VAN" N; nn=$RESULT; ncalls=$(<"$CALLS")
VAN="$W/vanC"; chunked "$VAN" C 64; cn=$RESULT
unset -f stat
same "a vanished entry: getEntriesInfo == the old body" R N "$rn" "$nn"
same "a vanished entry: the chunk API == the old body" R C "$rn" "$cn"
kt_test_start "a vanished entry: v37 dropped, 63 stay"
if (( nn == 63 )) && [[ " ${N_name[*]} " != *" v37 "* ]]; then kt_test_pass "63"; else kt_test_fail "RESULT $nn"; fi
kt_test_start "a vanished entry costs ~2 log2(n) stat calls (64 names: <= 13), not n + 1"
if (( ${#ncalls} <= 13 && ${#rcalls} == 65 )); then
    kt_test_pass "${#ncalls} calls (the old body: ${#rcalls})"
else
    kt_test_fail "${#ncalls} calls (the old body: ${#rcalls})"
fi

# ---- DIR removed after the first stat call --------------------------------------
# Chunk 1: both bodies stat one name per call, so both read g1, then find DIR
# gone; the entries read before stay.
mkgone() {
    rm -rf -- "$1"; mkdir -p -- "$1"
    local n
    local -a f=()
    for n in g1 g2 g3 g4 g5; do printf '%s' "$n" > "$1/$n"; f+=( "$1/$n" ); done
    touch -d '@1700000000' -- "${f[@]}" 2>/dev/null || touch -t 202311142213.20 -- "${f[@]}"
}
GONE=''
stat() {
    local rc=0
    printf 'x' >> "$CALLS"
    command stat "$@" || rc=$?
    if [[ "$(<"$CALLS")" == x ]]; then rm -rf -- "$GONE"; fi
    return "$rc"
}
__TD_STAT_CHUNK=1
GONE="$W/goneA"; mkgone "$GONE"; : > "$CALLS"; ref.getEntriesInfo "$GONE" R; rn=$RESULT
GONE="$W/goneB"; mkgone "$GONE"; : > "$CALLS"; tdirectory.getEntriesInfo "$GONE" N; nn=$RESULT
GONE="$W/goneC"; mkgone "$GONE"; tdirectory.entriesBegin "$GONE" C; : > "$CALLS"
tdirectory.entriesStat C 0 5; crc="$?:$RESULT"
tdirectory.entriesEnd C; cn=$RESULT
__TD_STAT_CHUNK=$saved_chunk
unset -f stat
same "DIR removed after the first stat call: getEntriesInfo == the old body" R N "$rn" "$nn"
kt_test_start "DIR removed after the first stat call: g1 kept, entriesStat rc 1, the rest marked - and dropped"
if [[ "$nn ${N_name[*]-} $crc ${C_name[*]} ${C_kind[*]}" == "1 g1 1: g1 f" ]]; then
    kt_test_pass "g1"
else
    kt_test_fail "$nn ${N_name[*]-} $crc ${C_name[*]} ${C_kind[*]}"
fi

# ---- a `stat` planted in DIR, a PATH that searches the current directory -------
# The old body ran `stat` from the caller's directory; a stat run after the cd
# must be that one, not DIR's. home/ holds a stat too: there both bodies run
# it (a relative PATH entry, the hashed ./stat made absolute).
mkdir -p "$W/plant" "$W/home"
printf 'a' > "$W/plant/a"
realstat="$(type -P stat)"
printf '#!/bin/sh\necho planted >> "%s/marker"\necho "1 1 81a4"\n' "$W" > "$W/plant/stat"
printf '#!/bin/sh\necho home >> "%s/marker"\nexec "%s" "$@"\n' "$W" "$realstat" > "$W/home/stat"
chmod +x "$W/plant/stat" "$W/home/stat"
saved_path=$PATH
planted() {   # TAG PATH-HEAD: diff3 on plant/ from the current directory
    : > "$W/marker"
    PATH="$2$saved_path"
    diff3 "$W/plant" '*' " (a stat planted in DIR, $1)"
    PATH=$saved_path
}
cd "$W" || exit 1
planted "PATH=:\$PATH" ':'
planted "PATH=.:\$PATH" '.:'
kt_test_start "a stat planted in DIR never runs"
if [[ ! -s "$W/marker" ]]; then kt_test_pass "no marker"; else kt_test_fail "$(<"$W/marker")"; fi
set +h
planted "set +h, PATH=:\$PATH" ':'
set -h
kt_test_start "set +h: a stat planted in DIR never runs"
if [[ ! -s "$W/marker" ]]; then kt_test_pass "no marker"; else kt_test_fail "$(<"$W/marker")"; fi
cd "$W/home" || exit 1
planted "PATH=.:\$PATH from a directory with its own stat" '.:'
cd "$W" || exit 1
kt_test_start "PATH=.: from a directory with its own stat: that one runs, for both bodies"
m="$(<"$W/marker")"
if [[ "$m" == *home* && "$m" != *planted* ]]; then kt_test_pass "home only"; else kt_test_fail "${m//$'\n'/ }"; fi

# ---- a function named cd ----------------------------------------------------------
cd() { printf 'decoy '; builtin cd "$@"; }
diff3 "$D" '*' ' (a function named cd)'
unset -f cd

# ---- the caller's locale ----------------------------------------------------------
# The README's form: GLOBSORT= once at the top level (bash 5.3: name order;
# before: a plain variable), a wrapper that pins only the collation.
[[ ${GLOBSORT[@]@a} == *r* ]] || GLOBSORT=
bytewise() {   # the README's wrapper: byte order whatever the caller's locale
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    ref.getEntriesInfo "$D" R; rn=$RESULT
    tdirectory.getEntriesInfo "$D" N; nn=$RESULT
    chunked "$D" C 4; cn=$RESULT
    ordered=1
    for (( i = 1; i < ${#N_name[@]}; i++ )); do
        [[ "${N_name[i - 1]}" < "${N_name[i]}" ]] || ordered=0
    done
}
bytewise
same "under the README byte-order form (GLOBSORT= once, local LC_ALL=C): getEntriesInfo == the old body" R N "$rn" "$nn"
same "under the README byte-order form (GLOBSORT= once, local LC_ALL=C): the chunk API == the old body" R C "$rn" "$cn"
kt_test_start "under the README byte-order form (GLOBSORT= once, local LC_ALL=C): names in byte order"
if (( ordered )); then kt_test_pass "byte order"; else kt_test_fail "$(printf '%q ' "${N_name[@]}")"; fi

# One line per entry, printf %q: the same text in this shell and in a child
# whose LC_ALL is readonly (the value inherited, or unset and readonly).
digest() {   # PREFIX
    local -n __dn="${1}_name" __dk="${1}_kind" __ds="${1}_size" __dt="${1}_mtime" __dm="${1}_mode"
    local __i
    for (( __i = 0; __i < ${#__dn[@]}; __i++ )); do
        printf '%q %s %s %s %s\n' "${__dn[__i]}" "${__dk[__i]}" "${__ds[__i]}" "${__dt[__i]}" "${__dm[__i]}"
    done
}
tdirectory.getEntriesInfo "$D" N
want="$(digest N)"
kt_test_start "a readonly LC_ALL under set -eu: both forms work and agree"
out="$(bash -c '
set -eu
readonly LC_ALL
source "$1"
'"$(declare -f digest)"'
tdirectory.getEntriesInfo "$2" a
digest a
tdirectory.entriesBegin "$2" b
tdirectory.entriesStat b 0 5
tdirectory.entriesStat b 5 1000
tdirectory.entriesEnd b
digest b
' _ "$UNIT" "$D" 2>&1)"
if [[ "$out" == "$want"$'\n'"$want" ]]; then
    kt_test_pass "equal"
else
    kt_test_fail "child output differs: $(printf '%q' "${out:0:300}")"
fi
