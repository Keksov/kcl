#!/usr/bin/env bash
# 042_EntriesKinds.sh — tdirectory.entriesKinds (the kinds of a listing from
# the directory itself, no entry stat-ed), and the two ways a listing with
# entries stat cannot answer for stays cheap:
#   * entriesKinds: the kinds entriesStat gives, on odd names, folders, links
#     and a FIFO; the other arrays '' and dense; entriesStat afterwards, in
#     slices, ends in getEntriesInfo's arrays; DIR forms; an empty DIR; the
#     refusals (rc, RESULT, nothing changed), a find without -printf;
#   * entriesSizes (Windows runtimes; elsewhere rc 1): the sizes and times of the
#     files are entriesStat's, on names of every kind of character; the modes and
#     the other kinds untouched; no file left behind; the refusals;
#   * tdirectory._statNames: N missing names cost ONE more stat call, however
#     many and wherever they are; a name with a newline: the halving, the same
#     answer; the same without a `stat` function (the Windows runtimes: names
#     go to find's input);
#   * a call that is ended or cannot run (Microsoft Defender ended one for the
#     names of C:/Windows/System32 in it): no entry that is there is lost; on
#     the Windows runtimes no name is on a command line;
#   * names of more than 255 bytes in UTF-8, which the Windows runtimes cut and
#     cannot open: getEntriesInfo, the slices and entriesKinds keep them with
#     their kind, entriesSizes tells their sizes, names that are the same when
#     cut included, entriesFull their whole names (not those of a kind the
#     folder has more or fewer of by now); one that is really gone is dropped;
#   * tdirectory._compactFew against _compact's loop: 0 to 200 dropped entries.
# Where find has no -printf (macOS, the BSDs, busybox) entriesKinds is rc 1:
# the first group is that one test there.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "EntriesKinds" "$SCRIPT_DIR" "$@"

source "$SCRIPT_DIR/../tdirectory.sh"
source "$SCRIPT_DIR/longname_helper.sh"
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

# ---- entriesSizes ---------------------------------------------------------------
Z="$W/sizes é ソ"
mkdir -p "$Z/dir" "$Z/.hdir"
i=0
for n in a '-dash' 'with  two blanks' '[x]!' '$(id)' 'a%b&c^d' 'é' 'ж' 'Софья.txt' 'ソース表' 'Љ' 'Ѐ' '𝄞 clef' 'q"r' 'c:d' 'x|y*z?' 'tail.' 'blank ' .dot 'a.b.c' UPPER; do
    i=$(( i + 1 ))
    { printf '%*s' "$(( i * 111 ))" '' > "$Z/$n"; } 2>/dev/null || continue
    printf -v t '%(%Y%m%d%H%M.%S)T' "$(( 1000000000 + i * 15552001 ))"
    touch -t "$t" "$Z/$n"
done
: > "$Z/zero"; printf '%1234567s' '' > "$Z/big"
ln -s a "$Z/lnk" 2>/dev/null || :
tdirectory.entriesBegin "$Z" P; tdirectory.entriesStat P 0 1000; n=$RESULT
nf=0; w=''
for i in "${!P_name[@]}"; do if [[ ${P_kind[i]} == f ]]; then nf=$(( nf + 1 )); w+="${P_name[i]}:${P_size[i]}:${P_mtime[i]}/"; else w+="${P_name[i]}::/"; fi; done
sz() { GOT=''; for i in "${!P_name[@]}"; do GOT+="${P_name[i]}:${P_size[i]}:${P_mtime[i]}/"; done; }
if (( __TPATH_IS_WINDOWS )); then
    mkdir -p "$W/tmp"; sv=${TMPDIR-}; export TMPDIR="$W/tmp"
    tdirectory.entriesBegin "$Z" P; tdirectory.entriesKinds P; k="${P_kind[*]}"
    P_mode=("${P_mode[@]/*/?}")
    tdirectory.entriesSizes P >"$W/out" 2>&1; rc=$?; r=$RESULT; sz
    eq "sizes and times of $nf files with names of all kinds: entriesStat's; nothing for the folders and links; silent" "0:$nf::$w" "$rc:$r:$(<"$W/out"):$GOT"
    IFS=''; m="${P_mode[*]}"; IFS=$' \t\n'
    eq "the kinds and the modes as they were" "$k:$n" "${P_kind[*]}:${#m}"
    eq "no file left behind" "" "$(ls -A "$W/tmp")"
    e=''
    cd "$W" || exit
    tdirectory.entriesBegin "${Z##*/}/" P; cd /; tdirectory.entriesKinds P; tdirectory.entriesSizes P; sz
    if [[ $GOT != "$w" ]]; then e+=" relative [$GOT]"; fi
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s "$Z" "$W/tosizes" 2>/dev/null; then
        tdirectory.entriesBegin "$W/tosizes" P; tdirectory.entriesKinds P; tdirectory.entriesSizes P; sz
        if [[ $GOT != "$w" ]]; then e+=" link [$GOT]"; fi
    fi
    tdirectory.entriesBegin "$Z" P 'a*'; tdirectory.entriesKinds P; tdirectory.entriesSizes P
    if [[ $RESULT != "${#P_name[@]}" || $RESULT != 3 ]]; then e+=" pattern $RESULT"; fi
    cd "$SCRIPT_DIR" || exit
    eq "DIR relative (a cd after entriesBegin), a link to a folder; a PATTERN" "" "$e"
    tdirectory.entriesBegin "$Z" P; tdirectory.entriesKinds P; : > "$Z/later"; P_name[0]=gone
    tdirectory.entriesSizes P
    eq "a file that is not in the folder stays without a size, a new one is passed over" "0::" "$(( RESULT - nf + ($(IFS=:; [[ ${P_kind[0]} == f ]] && echo 1 || echo 0)) )):${P_size[0]}:${P_mtime[0]}"
    tdirectory.entriesBegin "$W/empty" P; tdirectory.entriesSizes P; rc=$?
    eq "an empty DIR: rc 0, RESULT 0" "0:0" "$rc:$RESULT"
    out="$(bash -c "set -eu; source '$SCRIPT_DIR/../tdirectory.sh'; shopt -s nocasematch; IFS=1
        tdirectory.entriesBegin '$Z' P; tdirectory.entriesKinds P; tdirectory.entriesSizes P; echo \"\$RESULT\"" 2>&1)"
    eq "set -eu, nocasematch, a caller's IFS" "$(( nf + 1 ))" "$out"
    # (the refusals: no gawk beside find, a gawk that fails, no temporary file)
    mkdir -p "$W/zb"; e=''
    for x in find cygpath rm mktemp; do printf '#!/bin/sh\nexec %q "$@"\n' "$(type -P "$x")" > "$W/zb/$x"; chmod +x "$W/zb/$x"; done
    tdirectory.entriesBegin "$Z" P; tdirectory.entriesKinds P; a="$(dump P)"
    PATH="$W/zb:$PATH"
    tdirectory.entriesSizes P; e+="$?:$RESULT "
    printf '#!/bin/sh\nprintf "5 5/a/"\nexit 1\n' > "$W/zb/gawk"; chmod +x "$W/zb/gawk"
    tdirectory.entriesSizes P; e+="$?:$RESULT "
    printf '#!/bin/sh\nexit 1\n' > "$W/zb/mktemp"
    tdirectory.entriesSizes P; e+="$?:$RESULT"
    PATH=${PATH#*:}
    eq "no gawk, a gawk that fails, no temporary file: rc 1, RESULT '', nothing changed, nothing left" "1: 1: 1::$a:" "$e:$(dump P):$(ls -A "$W/tmp")"
    if [[ -n $sv ]]; then TMPDIR=$sv; else unset TMPDIR; fi
else
    tdirectory.entriesBegin "$Z" P; tdirectory.entriesKinds P; a="$(dump P)"
    tdirectory.entriesSizes P >"$W/out" 2>&1; rc=$?
    eq "another system: rc 1, RESULT '', silent, nothing changed" "1:::$a" "$rc:$RESULT:$(<"$W/out"):$(dump P)"
fi
e=''
RESULT=x; tdirectory.entriesSizes nb; e+="$?:$RESULT "
RESULT=x; tdirectory.entriesSizes '1bad'; e+="$?:$RESULT"
eq "entriesSizes: no entriesBegin: rc 1; a bad PREFIX: rc 2; RESULT ''" "1: 2:" "$e"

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

# ---- names of more than 255 bytes -------------------------------------------------
L="$W/long"
# (what the runtime calls the entries: a name is cut there; in byte order)
nD="D$LN_90" n1="a$LN_90" n2="a${LN_90}2"
if (( __TPATH_IS_WINDOWS )); then
    lc=${LC_ALL-}; LC_ALL=C; nD=${nD:0:255} n1=${n1:0:255} n2=${n2:0:255}; LC_ALL=$lc
fi
long() {   # what PREFIX P holds: KIND SIZE a name, told by the name; + for a time
    local i k; GOT=''
    for i in "${!P_name[@]}"; do
        case ${P_name[i]} in "$nD") k=D ;; "$n1"|"$n2") k=a ;; "$LN_85") k=x ;; *) k=${P_name[i]} ;; esac
        GOT+="$k:${P_kind[i]}:"; if [[ ${P_kind[i]} == f ]]; then GOT+="${P_size[i]}"; fi
        GOT+="${P_mtime[i]:+${1-}} "
    done
}
if ln_tree "$L"; then
    lc=${LC_ALL-}; LC_ALL=C
    # (Windows: stat has no answer for the cut ones)
    z1=5 z2=7 t=+; if (( __TPATH_IS_WINDOWS )); then z1='' z2='' t=''; fi
    w="D:d:$t a:f:$z1$t a:f:$z2$t e:d:+ short:f:10+ x:f:3+ "
    tdirectory.getEntriesInfo "$L" P; rc=$?; n=$RESULT; long +
    eq "long names: getEntriesInfo has all 6 entries, a folder is a folder" "0:6:$w" "$rc:$n:$GOT"
    tdirectory.entriesBegin "$L" P
    for i in 0 1 2 3 4 5; do tdirectory.entriesStat P "$i" 1; done
    tdirectory.entriesEnd P; n=$RESULT; long +
    eq "... and entry by entry" "6:$w" "$n:$GOT"
    tdirectory.getEntriesInfo "$L" P 'D*'; long
    eq "... and with a PATTERN" "1:D:d: " "$RESULT:$GOT"
    if (( __TPATH_IS_WINDOWS )); then
        mkdir -p "$W/tmpl"; sv=${TMPDIR-}; export TMPDIR="$W/tmpl"
        w='D:d: a:f:5+ a:f:7+ e:d: short:f:10+ x:f:3+ '
        tdirectory.entriesBegin "$L" P; tdirectory.entriesKinds P; rc=$?; long
        eq "entriesKinds beside a folder with such a name: rc 0, all kinds" "0:D:d: a:f: a:f: e:d: short:f: x:f: " "$rc:$GOT"
        tdirectory.entriesSizes P; rc=$?; n=$RESULT; long +
        eq "entriesSizes: each of the two that are the same when cut has a size of its own" "0:4:$w" "$rc:$n:$GOT"
        # the whole names, of a full listing and a quick one
        long_f() { GOT="$?:$RESULT"; local i; for i in "${!P_full[@]}"; do GOT+=" ${P_name[i]:0:1}${P_kind[i]}${P_size[i]}:${P_full[i]}"; done; }
        w="0:4 Dd:D$LN_90 af5:a$LN_90 af7:a${LN_90}2 ${LN_85:0:1}f3:$LN_85"
        tdirectory.entriesFull P; long_f
        eq "entriesFull: the whole names, of the two that are the same when cut each its own" "$w" "$GOT"
        # (a network path: cmd's `dir` takes none as \\?\UNC\...)
        u=$(cygpath -am "$L"); u=//localhost/${u/:/$}
        if [[ "$(cat "$u/short" 2>/dev/null)" == "$(cat "$L/short")" ]]; then
            tdirectory.entriesBegin "$u" P; tdirectory.entriesKinds P; tdirectory.entriesSizes P; tdirectory.entriesFull P; long_f
            eq "... by a network path too" "$w" "$GOT"
            tdirectory.entriesBegin "$L" P; tdirectory.entriesKinds P; tdirectory.entriesSizes P
        else eq "... by a network path too (SKIP: ENV no //localhost/C\$ here)" 1 1; fi
        ln_cmd 2>/dev/null; ( cd "$L" && printf 1 > t && ln_cmd copy t "a${LN_90}0" && rm -f t )
        tdirectory.entriesFull P; long_f
        eq "... one more of them came: those are not told, the others are" "0:2 Dd:D$LN_90 ${LN_85:0:1}f3:$LN_85" "$GOT"
        ( cd "$L" && ln_cmd del "a${LN_90}0" )
        tdirectory.entriesFull P; long_f
        eq "... it is gone again: told" "$w" "$GOT"
        # (a folder whose name cmd would read as more than a name; DIRCMD of the user's. cmd puts in %OS% itself, in the copy's name)
        mkdir "$W/o %PATH% ^&! (x)"
        ( cd "$W/o %PATH% ^&! (x)" && printf 12 > t && ln_cmd copy t "b %OS% !x! ^& $LN_90" && rm -f t )
        tdirectory.entriesBegin "$W/o %PATH% ^&! (x)" S; tdirectory.entriesStat S 0 9; DIRCMD=/w tdirectory.entriesFull S
        eq "%, &, ! and ^ in the folder's name and in the entry's" "1:b Windows_NT !x! ^& $LN_90" "$RESULT:${S_full[0]-}"
        # (cmd would put in %PATH% itself: by another name)
        mv "$W/o %PATH% ^&! (x)" "$W/o"; ln_remove "$W/o"
        tdirectory.entriesBegin "$W/three" S; tdirectory.entriesStat S 0 9; tdirectory.entriesFull S
        eq "no such name in the listing: 0, no program run" "0:0:0" "$?:$RESULT:${#S_full[@]}"
        # (only long names in the list: asked for by name; robocopy's words are noted)
        S_dir=$L S_name=("$n1" "$n2" "$LN_85") S_kind=(f f f) S_size=('' '' '') S_mtime=('' '' '') S_mode=(1 2 3)
        eval "sm_$(declare -f tdirectory._sizesMasks)"
        tdirectory._sizesMasks() { sm_tdirectory._sizesMasks; MASKS=${#__td_l[@]}; }
        MASKS=x; tdirectory.entriesSizes S
        eq "a list of such names alone: asked for by 3 masks, the same sizes" "3:3:5 7 3:1 2 3" "$MASKS:$RESULT:${S_size[*]}:${S_mode[*]}"
        S_name+=(short) S_kind+=(f) S_size=('' '' '' '') S_mtime=('' '' '' '')
        MASKS=x; tdirectory.entriesSizes S
        eq "a short name in the list: no name on a command line" "0:4:5 7 3 10" "$MASKS:$RESULT:${S_size[*]}"
        unset -f tdirectory._sizesMasks; eval "$(declare -f sm_tdirectory._sizesMasks | sed '1s/^sm_//')"
        eq "no file left behind" "" "$(ls -A "$W/tmpl")"
        if [[ -n $sv ]]; then TMPDIR=$sv; else unset TMPDIR; fi
        # (characters no Windows name holds, which Cygwin puts in its own way; a leading -)
        mkdir "$W/odd"; e=''
        ( cd "$W/odd" && printf 12345678 > t && ln_cmd copy t "-b $LN_90" && rm -f t )
        tdirectory.entriesBegin "$W/odd" S; tdirectory.entriesStat S 0 9
        tdirectory.entriesSizes S; e="$RESULT:${S_kind[*]}:${S_size[*]}"
        eq "a long name with a leading -" "1:f:8" "$e"
        ln_remove "$W/odd"
        # (what is left has 253 to 255 bytes, by the letter at the edge: folders and files)
        mkdir "$W/edge"; em=''; for i in {1..70}; do em+=$'\xf0\x9f\x98\x80'; done
        ( cd "$W/edge" && for i in x xx xxx xxxx; do
            printf "%0${#i}d" 0 > t; ln_cmd copy t "f$i$LN_90"; ln_cmd copy t "f$i$em"; ln_cmd mkdir "d$i$LN_90"; ln_cmd mkdir "d$i$em"
          done; rm -f t )
        tdirectory.entriesBegin "$W/edge" S; tdirectory.entriesKinds S; e=" ${S_kind[*]}"; tdirectory.entriesSizes S; e+=" ${S_size[*]}"
        k=''; for i in "${S_name[@]}"; do k+=" ${#i}"; done
        tdirectory.entriesFull S; r=$RESULT; n=0; for i in "${!S_full[@]}"; do if [[ "${S_full[i]}" == "${S_name[i]:0:240}"* && ${#S_full[i]} -gt 270 ]]; then n=$(( n + 1 )); fi; done
        eq "names cut at every place in a letter: kinds, sizes, whole names" \
            " d d d d d d d d f f f f f f f f         4 4 3 3 2 2 1 1:16:16" "$e:$r:$n"
        case " $k " in *' 253 '*) e=253 ;; *) e= ;; esac; case " $k " in *' 254 '*) e+=' 254' ;; esac; case " $k " in *' 255 '*) e+=' 255' ;; esac
        eq "... of 253, 254 and 255 bytes" '253 254 255' "$e"
        ln_remove "$W/edge"
    fi
    # one that is gone: a name of 255 bytes that nothing in the folder has
    g=${LN_85//漢/字}
    tdirectory.entriesBegin "$L" P; P_name+=("$g"); tdirectory.entriesStat P 0 9; tdirectory.entriesEnd P
    e=$RESULT; for i in "${P_name[@]}"; do if [[ $i == "$g" ]]; then e+=' there'; fi; done
    eq "a name of 255 bytes that is gone is dropped, the others stay" 6 "$e"
    LC_ALL=$lc
    out="$(bash -c "set -eu; source '$SCRIPT_DIR/../tdirectory.sh'; shopt -s nocasematch; IFS=1
        tdirectory.getEntriesInfo '$L' P; IFS=' '; echo \"\$RESULT \${P_kind[*]}\"" 2>&1)"
    eq "set -eu, nocasematch, a caller's IFS" "6 d d f f f f" "${out%% *} $(tr ' ' '\n' <<< "${out#* }" | sort | tr '\n' ' ' | sed 's/ $//')"
else
    kt_test_start "names of more than 255 bytes"; kt_test_pass "SKIP: ENV no such names on this file system"
fi
ln_remove "$L"
if (( ! __TPATH_IS_WINDOWS )); then
    tdirectory.getEntriesInfo "$W" P; P_full=(x); tdirectory.entriesFull P
    eq "entriesFull on another system: rc 1, no names" "1::0" "$?:$RESULT:${#P_full[@]}"
fi
P_dir=''; tdirectory.entriesFull P; e=$?; tdirectory.entriesFull 'a b' 2>/dev/null; e+=:$?
eq "entriesFull without entriesBegin: rc 1; a bad PREFIX: rc 2" 1:2 "$e"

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
