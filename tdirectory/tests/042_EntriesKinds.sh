#!/usr/bin/env bash
# 042_EntriesKinds.sh — tdirectory.entriesKinds (the kinds of a listing from
# the directory itself, no entry stat-ed), and the two ways a listing with
# entries stat cannot answer for stays cheap:
#   * entriesKinds: the kinds entriesStat gives, on odd names, folders, links
#     and a FIFO; the other arrays '' and dense; entriesStat afterwards, in
#     slices, ends in getEntriesInfo's arrays; DIR forms; an empty DIR; the
#     refusals (rc, RESULT, nothing changed), a find without -printf;
#   * tdirectory._statNames: N missing names cost ONE more stat call, however
#     many and wherever they are; a name with a newline: the halving, the same
#     answer; the same without a `stat` function (the Windows runtimes: names
#     go to find's input);
#   * a call that is ended or cannot run (Microsoft Defender ended one for the
#     names of C:/Windows/System32 in it): no entry that is there is lost; on
#     the Windows runtimes no name is on a command line;
#   * tdirectory._compactFew against _compact's loop: 0 to 200 dropped entries.
# Where find has no -printf (macOS, the BSDs, busybox) entriesKinds is rc 1:
# the first group is that one test there.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "EntriesKinds" "$SCRIPT_DIR" "$@"

source "$SCRIPT_DIR/../tdirectory.sh"
W="$(cd "$(kt_fixture_tmpdir)" && pwd)"
CALLS="$W/stat_calls.txt"

eq() {   # TITLE EXPECTED ACTUAL
    kt_test_start "$1"
    if [[ "$2" == "$3" ]]; then kt_test_pass "$1"; else kt_test_fail "$1 (expected: '$2', got: '$3')"; fi
}
dump() { declare -p "${1}_name" "${1}_kind" "${1}_size" "${1}_mtime" "${1}_mode" 2>&1 | sed "s/ ${1}_/ X_/"; }   # PREFIX

# ---- entriesKinds ---------------------------------------------------------------
K="$W/kinds"
mkdir -p "$K/dir" "$K/-dir" "$K/.hid" "$K/d x"
for n in a '-dash' 'with space' '[x]*?' '$(id)' "q'\"q" $'new\nline' 'é' .dot 'z ' 'a.b.c'; do
    { printf '%s' "$n" > "$K/$n"; } 2>/dev/null || :
done
ln -s a "$K/lnk" 2>/dev/null || :
ln -s nowhere "$K/dead" 2>/dev/null || :
mkfifo "$K/fifo" 2>/dev/null || :

tdirectory.getEntriesInfo "$K" G; n=$RESULT
tdirectory.entriesBegin "$K" P
if find "$K" -maxdepth 0 -printf '' >/dev/null 2>&1; then
    tdirectory.entriesKinds P; rc=$?
    eq "the kinds of $n odd entries are entriesStat's" "0:$n:$(declare -p G_kind | sed 's/G_/P_/')" "$rc:$RESULT:$(declare -p P_kind)"
    e=''
    for s in size mtime mode; do
        declare -n r="P_$s"
        IFS=''
        if [[ "${#r[@]}:${r[*]}" != "$n:" ]]; then e+=" $s"; fi
        IFS=$' \t\n'
        unset -n r
    done
    eq "size, mtime and mode are '' for every entry" "" "$e"
    tdirectory.entriesStat P 7 100; tdirectory.entriesStat P 0 3; tdirectory.entriesStat P 3 4; tdirectory.entriesEnd P
    eq "entriesStat after it, in slices: getEntriesInfo's arrays" "$n $(dump G)" "$RESULT $(dump P)"

    stat() { printf 'x' >> "$CALLS"; command stat "$@"; }
    : > "$CALLS"
    tdirectory.entriesBegin "$K" P; tdirectory.entriesKinds P
    eq "no stat call" "" "$(<"$CALLS")"
    unset -f stat

    want="$(declare -p P_kind)"
    e=''
    if ln -s kinds "$W/tolink" 2>/dev/null; then
        tdirectory.entriesBegin "$W/tolink" P; tdirectory.entriesKinds P
        if [[ "$(declare -p P_kind)" != "$want" ]]; then e+=' link'; fi
    fi
    mkdir -p "$W/-exec/g"; : > "$W/-exec/f"
    cd "$W" || exit
    tdirectory.entriesBegin kinds P; cd /; tdirectory.entriesKinds P
    if [[ "$(declare -p P_kind)" != "$want" ]]; then e+=' relative'; fi
    cd "$W" || exit
    tdirectory.entriesBegin -exec P; tdirectory.entriesKinds P
    if [[ "${P_name[*]}:${P_kind[*]}" != "f g:f d" ]]; then e+=" -exec[${P_kind[*]}]"; fi
    cd "$SCRIPT_DIR" || exit
    eq "DIR a link to a folder, relative (a cd after entriesBegin), named -exec" "" "$e"

    out="$(bash -c "set -eu; source '$SCRIPT_DIR/../tdirectory.sh'; shopt -s nocasematch; IFS=1
        tdirectory.entriesBegin '$K' P; tdirectory.entriesKinds P; IFS=' '; echo \"\$RESULT \${P_kind[*]}\"" 2>&1)"
    eq "set -eu, nocasematch, a caller's IFS" "$n ${G_kind[*]}" "$out"
else
    tdirectory.entriesKinds P; rc=$?
    eq "a find without -printf: rc 1, RESULT '', no kinds" "1::0" "$rc:$RESULT:${#P_kind[@]}"
fi

mkdir "$W/empty"
tdirectory.entriesBegin "$W/empty" P; tdirectory.entriesKinds P; rc=$?
eq "an empty DIR: rc 0, RESULT 0" "0:0" "$rc:$RESULT"
e=''
RESULT=x; tdirectory.entriesKinds nb; e+="$?:$RESULT "
RESULT=x; tdirectory.entriesKinds '1bad'; e+="$?:$RESULT "
RESULT=x; tdirectory.entriesKinds; e+="$?:$RESULT"
eq "no entriesBegin: rc 1; a bad or missing PREFIX: rc 2; RESULT ''" "1: 2: 2:" "$e"

mkdir "$W/bin"
printf '#!/bin/sh\nprintf "da/"\nexit 1\n' > "$W/bin/find"; chmod +x "$W/bin/find"
tdirectory.entriesBegin "$K" P; tdirectory.entriesStat P 0 2; a="$(dump P)"
sv=$PATH; PATH="$W/bin:$PATH"
tdirectory.entriesKinds P >"$W/out" 2>&1; rc=$?
printf '#!/bin/sh\nprintf "Ua/"\n' > "$W/bin/find"
tdirectory.entriesKinds P >>"$W/out" 2>&1; rc+=$?
PATH=$sv
eq "a find that fails, or cannot tell a kind: rc 1, silent, nothing changed" "11::$a" "$rc:$(<"$W/out"):$(dump P)"

# ---- names stat does not answer for ---------------------------------------------
V="$W/v"; mkdir "$V"
f=(); for (( i = 0; i < 200; i++ )); do printf -v n 'v%03d' "$i"; if (( i == 150 )); then n='v150 with  blanks'; fi; printf '%*s' "$(( i % 7 ))" '' > "$V/$n"; f+=("$n"); done
mkdir "$V/v151d" "$V/v152d"
tpath._statInfoFmt   # (its probe is a stat call)
# miss POS...: V listed with a name that is not there put in at each POS
# (ascending), against its true listing G; CN the stat calls (of the function)
miss() {
    local i n=0 p=" $* "
    : > "$CALLS"
    tdirectory.entriesBegin "$V" P
    P_name=()
    for i in "${!G_name[@]}" "${#G_name[@]}"; do
        while [[ "$p" == *" $n "* ]]; do P_name+=("gone  $n"); n=$(( n + 1 )); done
        if [[ -n "${G_name[i]+x}" ]]; then P_name+=("${G_name[i]}"); n=$(( n + 1 )); fi
    done
    tdirectory.entriesStat P 0 1000; CR=$RESULT; CN=$(<"$CALLS")
    tdirectory.entriesEnd P
    if [[ "$n $RESULT $CR $(dump P)" == "$(( ${#G_name[@]} + $# )) ${#G_name[@]} ${#G_name[@]} $(dump G)" ]]; then MR=same; else MR="differ ($n, $RESULT, $CR)"; fi
}
tdirectory.getEntriesInfo "$V" G
for w in x ''; do
    if [[ -n "$w" ]]; then stat() { printf 'x' >> "$CALLS"; command stat "$@"; }; t='two stat calls'; else unset -f stat; t='no stat function'; fi
    miss 5 77 78 199; eq "4 names that are gone among 202: the rest right ($t)" "$w$w same" "$CN $MR"
    miss 0; a="$CN $MR"; miss 202; eq "the first, the last ($t)" "$w$w same $w$w same" "$a $CN $MR"
    p=(); for (( i = 3; i < 303; i++ )); do p+=("$i"); done
    miss "${p[@]}"; eq "300 of them ($t)" "$w$w same" "$CN $MR"
done
stat() { printf 'x' >> "$CALLS"; command stat "$@"; }
V="$W/nl"; mkdir "$V"
for n in a b c d e f g; do printf '%s' "$n$n" > "$V/$n"; done
{ : > "$V"/$'c\nnl'; } 2>/dev/null || :
if [[ -e "$V"/$'c\nnl' ]]; then
    tdirectory.getEntriesInfo "$V" G
    miss 5
    a=few; if (( ${#CN} > 2 )); then a=more; fi
    eq "a name with a newline there: by halves, the same answer" "more same" "$a $MR"
fi
mkdir -p "$W/three/b"; : > "$W/three/a"; : > "$W/three/c"
e=''
for q in 126 1 137; do
    stat() { return "$q"; }
    tdirectory.entriesBegin "$W/three" P; P_name+=(gone); tdirectory.entriesStat P 0 9; e+="$?:$RESULT:"
    tdirectory.entriesEnd P; e+="${P_name[*]}:${P_kind[*]}:${P_size[*]} "
done
unset -f stat
eq "a call that cannot run or is ended (rc 126, 1, 137): what is there stays, without details; what is gone goes" \
    "0:0:a b c:f d f:   0:0:a b c:f d f:   0:0:a b c:f d f:   " "$e"

if [[ "$OSTYPE" == cygwin* || "$OSTYPE" == msys* ]]; then
    # a find and a stat that note their arguments
    fd=$(type -P find) st=$(type -P stat); mkdir "$W/args"
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> "%s"\nexec "%s" "$@"\n' "$W/args.txt" "$fd" > "$W/args/find"
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> "%s"\nexec "%s" "$@"\n' "$W/args.txt" "$st" > "$W/args/stat"
    chmod +x "$W/args/find" "$W/args/stat"
    sv=$PATH; PATH="$W/args:$PATH"; V="$W/v"
    tdirectory.getEntriesInfo "$V" P; a=$RESULT
    miss 7; PATH=$sv
    e=$(<"$W/args.txt"); if [[ "$e" == *files0-from* && "$e" != *v0* && "$e" != *gone* ]]; then e=''; fi
    eq "the Windows runtimes: no name among the arguments of a program" "202:" "$a:$e"
fi

# ---- _compactFew against the loop -------------------------------------------------
eval "few_$(declare -f tdirectory._compactFew)"
e=''
for q in 0 1 2 63 64 65 150 200; do
    r=()
    for w in loop few; do
        if [[ $w == loop ]]; then tdirectory._compactFew() { return 1; }; else tdirectory._compactFew() { few_tdirectory._compactFew; }; fi
        C_dir=$V C_name=() C_kind=() C_size=() C_mtime=() C_mode=()
        for (( i = 0; i < 200; i++ )); do
            C_name+=("n $i") C_kind+=(f) C_size+=("$i") C_mtime+=("t$i") C_mode+=(644)
        done
        for (( i = 0; i < q; i++ )); do k=$(( i * 37 % 200 )); C_kind[k]=- C_size[k]='' C_mtime[k]='' C_mode[k]=''; done
        tdirectory.entriesEnd C
        r+=("$RESULT $(declare -p C_name C_kind C_size C_mtime C_mode)")
    done
    if [[ "${r[0]}" != "${r[1]}" || "${r[0]}" != "$(( 200 - q )) "* ]]; then e+=" $q"; fi
done
eq "0 to 200 of 200 entries dropped: the same arrays with and without _compactFew" "" "$e"
C_dir=$V C_name=(a b c d) C_kind=(f - f) C_size=(1 '' 3) C_mtime=(1 '' 3) C_mode=(1 '' 3)
tdirectory.entriesEnd C
eq "an entry never stat-ed stays, the - goes" "3:a c d:f f :1 3 " "$RESULT:${C_name[*]}:${C_kind[*]}:${C_size[*]}"
