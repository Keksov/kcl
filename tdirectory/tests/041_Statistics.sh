#!/usr/bin/env bash
# 041_Statistics.sh — tdirectory.getStatistics and its three parts for a
# caller that runs the command itself (a kcl extension).
#
#   getStatistics PREFIX PATH... counts whole trees: files, directories,
#   others, bytes, bytes on the disk, a part that could not be read. The
#   oracles are the byte counts the fixture writes; every form of find's line
#   this system has (-printf, GNU / busybox stat, BSD stat) gives the same.
#   TDIRECTORY_STATS_WAIT (Windows): a find too slow for the sizes, the same sums
#   made without it. Names of more than 255 bytes, at every place they can stand
#   (longname_helper.sh), and paths of more than 1024: nothing falls out.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"
source "$SCRIPT_DIR/symlink_helper.sh"
source "$SCRIPT_DIR/longname_helper.sh"

kt_test_init "Statistics" "$SCRIPT_DIR" "$@"

UNIT="$SCRIPT_DIR/../tdirectory.sh"
source "$UNIT"

W="$(cd "$(kt_fixture_tmpdir)" && pwd)"

eq() {   # TITLE EXPECTED ACTUAL
    kt_test_start "$1"
    if [[ "$2" == "$3" ]]; then
        kt_test_pass "$1"
    else
        kt_test_fail "$1 (expected: '$2', got: '$3')"
    fi
}
# st PATH... — GOT = "rc RESULT | files dirs others size partial"
st() {
    local rc=0
    RESULT=unset
    tdirectory.getStatistics s "$@" > "$W/out" 2>&1 || rc=$?
    GOT="$rc $RESULT | $s_files $s_dirs $s_others $s_size $s_partial"
    if [[ -s "$W/out" ]]; then GOT+=" printed [$(<"$W/out")]"; fi
}

# --- the fixture: d holds 5 files (2506 bytes) and 2 directories ------------
D="$W/d"
mkdir -p "$D/sub/deep" "$W/empty"
printf '%1500s' '' > "$D/.hid"
printf '%1000s' '' > "$D/sub/-a b"
: > "$D/sub/deep/z"
printf 'x\r\n' > "$D/"$'line\nbreak'
printf 'abc' > "$D/é"
printf 'xyz' > "$W/file"

st "$D"
eq "a tree: files, directories (its own too), bytes; RESULT the bytes, silent" "0 2506 | 5 3 0 2506 0" "$GOT"
eq "bytes on the disk: a number that is a multiple of 512" 0 "$(( s_disk % 512 ))"
st "$D" "$W/file"
eq "two paths, one of them a file" "0 2509 | 6 3 0 2509 0" "$GOT"
st "$W/empty"
eq "an empty directory: itself, 0 bytes" "0 0 | 0 1 0 0 0" "$GOT"
st "$D" "$D"
eq "a path given twice is counted twice" "0 5012 | 10 6 0 5012 0" "$GOT"

v=$(tdirectory.getStatistics s "$D")
eq "in \$( ): the bytes printed once" 2506 "$v"

# --- the paths' forms -------------------------------------------------------
mkdir -p "$W/odd/-name" "$W/odd/!"
printf '1' > "$W/odd/-name/a"
printf '22' > "$W/odd/!/b"
printf '333' > "$W/odd/("
cd "$W/odd" || exit 1
st -name '!' '('
eq "relative paths that find would take for its expression: -name, !, (" "0 6 | 3 2 0 6 0" "$GOT"
cd "$W" || exit 1
st d/
eq "a relative path with a trailing separator" "0 2506 | 5 3 0 2506 0" "$GOT"

# --- links ------------------------------------------------------------------
kt_test_start "a symlink to a directory is one of the others, never followed"
if ln -s "$D" "$W/empty/lnk" 2>/dev/null && [[ -L "$W/empty/lnk" ]]; then
    st "$W/empty"
    if [[ "$GOT" == "0 0 | 0 1 1 0 0" ]]; then kt_test_pass ok; else kt_test_fail "[$GOT]"; fi
    rm -f -- "$W/empty/lnk"
else
    kt_test_pass "SKIP: ENV no symlinks here"
    rm -rf -- "$W/empty/lnk"
fi

# --- errors -----------------------------------------------------------------
st "$W/none"
eq "a path that is not there: rc 1, RESULT empty" "1  | 0 0 0 0 1" "$GOT"
st "$W/none" "$W/file"
eq "one of two not there: the rest counted, partial 1" "0 3 | 1 0 0 3 1" "$GOT"
st "$W/file" ''
eq "an empty path: rc 1, nothing counted" "1  | 0 0 0 0 0" "$GOT"
st
eq "no path: rc 1" "1  | 0 0 0 0 0" "$GOT"
rc=0; tdirectory.getStatistics '1x' "$D" || rc=$?
eq "a bad PREFIX: rc 2" 2 "$rc"
rc=0; tdirectory.getStatistics __td_x "$D" || rc=$?
eq "a reserved PREFIX: rc 2" 2 "$rc"
rc=0; tdirectory.statisticsCommand 'a b' "$D" || rc=$?
eq "statisticsCommand, a bad array name: rc 2" 2 "$rc"
P0=$PATH
kt_test_start "no tools on PATH: rc 1"
PATH="$W/empty"; st "$D"; PATH=$P0
if [[ "$GOT" == "1  | 0 0 0 0 0" ]]; then kt_test_pass ok; else kt_test_fail "[$GOT]"; fi

kt_test_start "a directory that cannot be read: the rest counted, partial 1"
mkdir -p "$W/part/no"; printf 'ab' > "$W/part/yes"; printf 'c' > "$W/part/no/x"
chmod 000 "$W/part/no"
if ( : "$W/part/no/"* ; ls "$W/part/no" ) >/dev/null 2>&1; then
    kt_test_pass "SKIP: ENV every directory can be read here (root, or no such rights)"
else
    st "$W/part"
    if [[ "$GOT" == "0 2 | 1 2 0 2 1" ]]; then kt_test_pass ok; else kt_test_fail "[$GOT]"; fi
fi
chmod 755 "$W/part/no"

# --- every form of find's line this system has --------------------------------
st "$D"; form=$__TD_ST_FORM
bad='' forms=''
for f in 1 2 3 4; do
    v=''
    case $f in
        1) v=$(find -P "$W/file" -printf '%y %s %b\n' 2>/dev/null) || : ;;
        2) v=$(stat -c '%f %s %b %B' "$W/file" 2>/dev/null) || : ;;
        3) v=$(stat -f '%Hp %z %b' "$W/file" 2>/dev/null) || : ;;
        4) if [[ "$OSTYPE" == darwin* || "$OSTYPE" == freebsd* ]]; then v='4 3 0'; fi ;;
    esac
    [[ "$v" =~ ^[0-9a-f]+\ 3\ [0-9]+(\ [0-9]+)?$ ]] || continue
    forms+=" $f"
    # (the blocks of a file just written may change for some seconds, FreeBSD:
    # counted by the known form before and after, again when that has changed)
    for i in 1 2 3 4 5 6 7 8; do
        __TD_ST_FORM=$form; st "$D"; disk=$s_disk
        __TD_ST_FORM=$f; st "$D"; v=$GOT n=$s_disk
        __TD_ST_FORM=$form; st "$D"
        if [[ "$s_disk" == "$disk" ]]; then break; fi
        sleep 1
    done
    GOT=$v s_disk=$n
    if [[ "$GOT" != "0 2506 | 5 3 0 2506 0" || "$s_disk" != "$disk" ]]; then bad+=" form $f: [$GOT] disk $s_disk"; fi
done
__TD_ST_FORM=$form
kt_test_start "every form of find's line gives the same sums (here:$forms; found out: $form)"
if [[ -z "$bad" && " $forms " == *" $form "* ]]; then kt_test_pass ok; else kt_test_fail "$bad (disk $disk)"; fi

# (every form: names that look like a line of the output, a link whose target does)
mkdir -p "$W/forge"
printf 'ab' > "$W/forge/"$'a\n1 8 -rw-r--r-- 1 u g 99 Dec 26 21:57 x\n10 99 8\nf 99 8\nE 1\nR\nL 9 9 9'
printf 'c' > "$W/forge/two  blanks -> x"
n=0
if kt_make_symlink "$W/forge/l" $'none\n1 8 -rw-r--r-- 1 u g 99 Dec 26 21:57 //x\n//E 1'; then n=1; else rm -rf -- "$W/forge/l"; fi
bad=''
for f in $forms; do
    __TD_ST_FORM=$f; st "$W/forge"
    if [[ "$GOT" != "0 3 | 2 1 $n 3 0" ]]; then bad+=" form $f: [$GOT]"; fi
done
__TD_ST_FORM=$form
eq "names and a link's target that look like lines of the output" "" "$bad"

# --- long names, long paths -----------------------------------------------------
# lt PATH... — GOT without the variable, then by the quick count where there is one
# (Windows; find never gets the time to tell the sizes): DIFF is that one if it differs
lt() {
    local a
    DIFF=''
    st "$@"; a=$GOT
    if (( __TPATH_IS_WINDOWS )); then
        TDIRECTORY_STATS_WAIT=0.001; st "$@"; unset TDIRECTORY_STATS_WAIT
        if [[ "$GOT" != "$a" ]]; then DIFF=" quick: [$GOT]"; fi
    fi
    GOT=$a
}
L="$W/long 漢"
if ln_tree "$L"; then
    lt "$L"
    eq "names of 271 bytes: two files, a folder with all it holds" "0 51 | 7 4 0 51 0" "$GOT$DIFF"
    lt "$L/e" "$L" "$L/short"
    eq "the same with other paths beside it" "0 63 | 9 5 0 63 0" "$GOT$DIFF"
    lt "$L" "$W/none"
    eq "a path that is not there beside it: a part" "0 51 | 7 4 0 51 1" "$GOT$DIFF"
    # (the glob gives the names as the system tells them: cut at 255 bytes on Windows)
    a=("$L"/D*)
    lt "${a[@]}"
    eq "a folder with such a name as the path itself" "0 24 | 2 2 0 24 0" "$GOT$DIFF"
    lt "${a[0]}/"
    eq "with a trailing separator" "0 24 | 2 2 0 24 0" "$GOT$DIFF"
    a=("$L"/a*)
    lt "${a[@]}"
    eq "two files whose names begin with the same 255 bytes, both given" "0 12 | 2 0 0 12 0" "$GOT$DIFF"
    lt "${a[0]}" "$L/short"
    if (( __TPATH_IS_WINDOWS )); then
        eq "one of the two: not known which, so a part, and the rest counted" "0 10 | 1 0 0 10 1" "$GOT$DIFF"
    else
        eq "one of the two: that one" "0 15 | 2 0 0 15 0" "$GOT$DIFF"
    fi
    lt "$L"/*
    eq "everything in the folder, path by path" "0 51 | 7 3 0 51 0" "$GOT$DIFF"
    rm -f -- "$W"/none
    if (( __TPATH_IS_WINDOWS )); then
        ( cd "$L" && ln_cmd del "a${LN_90}2" )
        lt "${a[0]}"
        eq "a file with such a name as the path itself" "0 5 | 1 0 0 5 0" "$GOT$DIFF"
        ( cd "$L" && ln_cmd attrib +s +r "a$LN_90" )
        lt "$L"
        eq "a file with such a name, system and read-only" "0 44 | 6 4 0 44 0" "$GOT$DIFF"
        ( cd "$L" && ln_cmd attrib -s -r "a$LN_90" )
        # (cut at every place in a letter: 253 to 255 bytes are left)
        mkdir "$W/edge"; em=''; for i in {1..70}; do em+=$'\xf0\x9f\x98\x80'; done
        ( cd "$W/edge" && for i in x xx xxx xxxx; do
            printf "%0${#i}d" 0 > t; ln_cmd copy t "f$i$LN_90"; ln_cmd copy t "f$i$em"
            ln_cmd mkdir "d$i$LN_90"; ln_cmd mkdir "d$i$em"; ln_cmd copy t "d$i$LN_90\\in"; ln_cmd copy t "d$i$em\\in"
          done; rm -f t )
        lt "$W/edge"
        eq "names cut at every place in a letter, files and folders" "0 40 | 16 9 0 40 0" "$GOT$DIFF"
        lt "$W/edge"/*
        eq "... path by path" "0 40 | 16 8 0 40 0" "$GOT$DIFF"
        ln_remove "$W/edge"
    fi
else
    lt "$L"
    eq "names of 255 bytes, the longest this file system has" "0 15 | 3 2 0 15 0" "$GOT$DIFF"
fi
lt "$L/e/$LN_85"
eq "a file of just 255 bytes of name as the path itself" "0 2 | 1 0 0 2 0" "$GOT$DIFF"
ln_remove "$L"
kt_test_start "the fixture with the long names is gone"
if [[ ! -e "$L" ]]; then kt_test_pass ok; else kt_test_fail "$(ls -b "$L" 2>&1 | cut -c1-200)"; fi

# (built from the inside out, and taken apart the same way: no path is long
# before the last `mv`; 8 levels of 181 characters, macOS and FreeBSD stop at 1024)
printf -v N '%0180d' 0
mkdir -p "$W/deep"; printf 1 > "$W/deep/f"
for (( i = 0; i < 8; i++ )); do
    mkdir "$W/up"; printf 1 > "$W/up/f"
    mv "$W/deep" "$W/up/$N"; mv "$W/up" "$W/deep"
done
lt "$W/deep"
eq "a path of 1450 characters below the folder: every file, every folder" "0 9 | 9 9 0 9 0" "$GOT$DIFF"
for (( i = 0; i < 8; i++ )); do
    mv "$W/deep/$N" "$W/up"; rm -rf -- "$W/deep"; mv "$W/up" "$W/deep"
done

# --- many paths: several commands ---------------------------------------------
a=()
for (( i = 0; i < 12; i++ )); do a+=("$D"); done
c0=$__TD_STAT_CHUNK __TD_STAT_CHUNK=$(( (${#D} + 1) * 5 ))
st "${a[@]}"
eq "12 paths in commands of 5: the sums of all, 3 answers" "0 30072 | 60 36 0 30072 0 3" "$GOT $s_answers"
__TD_STAT_CHUNK=1
st "$D" "$W/file"
eq "a limit shorter than any path: one path a command" "0 2509 | 6 3 0 2509 0 2" "$GOT $s_answers"
__TD_STAT_CHUNK=$c0

# --- Windows' find.exe ahead of the real one ----------------------------------
mkdir -p "$W/win/System32" "$W/win/SysWOW64/"
for i in System32 SysWOW64; do
    printf '#!/bin/sh\n: > %q\necho\necho "---------- $2"\nexit 2\n' "$W/ran" > "$W/win/$i/find"
    chmod +x "$W/win/$i/find"
done
PATH="$W/win/System32:$W/win/SysWOW64/:$P0"; st "$D"; PATH=$P0
eq "a find in System32 or SysWOW64 first on PATH is not run" "0 2506 | 5 3 0 2506 0 no" "$GOT $([[ -e $W/ran ]] && echo ran || echo no)"

# (the find's walk is tpath.findTool's, which prints in a subshell: not here)
got=$(__TD_ST_PATH=''; RESULT=keep; tdirectory._statsFind; printf '%s' "$RESULT")
eq "the look for find, in a subshell: nothing printed, the caller's RESULT kept" keep "$got"

# --- the parts, for a caller that runs the command itself ---------------------
tdirectory.statisticsBegin p
tdirectory.statisticsCommand cmd "$D"
eq "statisticsCommand: RESULT the number of words" "${#cmd[@]}" "$RESULT"
# (the blocks may still change here, as above: counted before and after, not
# compared with the count made at the start of this file)
for i in 1 2 3 4 5 6 7 8; do
    st "$D"; disk=$s_disk other=0
    tdirectory.statisticsBegin p
    while IFS= read -r l || [[ -n "$l" ]]; do
        tdirectory.statisticsRead p "$l" || other=$(( other + 1 ))
    done < <("${cmd[@]}" </dev/null)
    st "$D"
    if [[ "$s_disk" == "$disk" ]]; then break; fi
    sleep 1
done
eq "its output read line by line: the same sums, one answer, every line taken" "5 3 0 2506 0 $disk 8 1 0" \
    "$p_files $p_dirs $p_others $p_size $p_partial $p_disk $p_seen $p_answers $other"

tdirectory.statisticsRead p 'N 500'$'\r'
eq "a progress line (its CR dropped): seen = what is counted + 500, the sums as they were" "508 5 2506 1" "$p_seen $p_files $p_size $p_answers"
tdirectory.statisticsRead p 'S 1 2 3 4 5 1'
eq "a second command's sums are added; partial once 1 stays" "6 5 3 2510 1 14 2" "$p_files $p_dirs $p_others $p_size $p_partial $p_seen $p_answers"
bad=''
for l in '' 'N' 'N x' 'S 1 2' 'S 1 2 3 4 5 6 7' 'N 1 2' 'X 1' 'S 1 2 3 4 5 a[$(echo>&2)]' 'find: x' ' N 1'; do
    if tdirectory.statisticsRead p "$l"; then bad+=" [$l]"; fi
done
eq "lines that are not the command's: rc 1, nothing changed" " | 6 5 3 2510 1 14 2" "$bad | $p_files $p_dirs $p_others $p_size $p_partial $p_seen $p_answers"

many="$W/many"; mkdir -p "$many"
for (( i = 0; i < 1100; i++ )); do : > "$many/$i"; done
tdirectory.statisticsBegin p
tdirectory.statisticsCommand cmd "$many"
n=''
while IFS= read -r l; do tdirectory.statisticsRead p "$l"; n+=" $p_seen"; done < <("${cmd[@]}" </dev/null)
kt_test_start "1100 files: the progress every 500 entries, then the sums"
if [[ "$n" == *' 500 1000 1101' ]]; then kt_test_pass ok; else kt_test_fail "[$n]"; fi

# --- TDIRECTORY_STATS_WAIT: find too slow, the bytes from the directories ----------
# (a find whose sizes take 30 s: the kinds alone come at once; the tools beside
# it are the real ones)
if (( __TPATH_IS_WINDOWS )); then
    F="$W/fast Папка ソ"; mkdir -p "$F/a b/no 100%" "$F/é & ^x/deep" "$W/shim"
    printf '%70000s' '' > "$F/a b/no 100%/big one.txt"
    printf '12345' > "$F/a b/.hid"
    printf '1' > "$F/é & ^x/-n"
    printf '22' > "$F/é & ^x/deep/日本 ソ"
    : > "$F/zero"
    for x in timeout cygpath; do
        printf '#!/bin/sh\nexec %q "$@"\n' "$(type -P "$x")" > "$W/shim/$x"
    done
    printf '#!/bin/sh\ncase "$*" in *maxdepth*) ;; *%%b*) echo x >> %q; exec sleep 30 ;; esac\nexec %q "$@"\n' "$W/slow" "$__TD_ST_FIND" > "$W/shim/find"
    chmod +x "$W/shim"/*
    st "$F"; exp=$GOT edisk=$s_disk
    TDIRECTORY_STATS_WAIT=60; st "$F"
    eq "find in time: the count as without the variable, the disk too" "$exp $edisk" "$GOT $s_disk"
    op=$PATH; PATH="$W/shim:$PATH"; TDIRECTORY_STATS_WAIT=0.5
    t0=$SECONDS; st "$F"; t0=$(( SECONDS - t0 ))
    eq "find too slow: the same files, directories and bytes, the disk not known" "$exp []" "$GOT [$s_disk]"
    kt_test_start "it does not wait for that find"
    if [[ -s $W/slow ]] && (( t0 < 20 )); then kt_test_pass ok; else kt_test_fail "$t0 s, slow [$(cat "$W/slow" 2>&1)]"; fi
    st "$F/a b/" "$F/zero" "$W/file" "$W/empty" "$F/é & ^x/-n"
    eq "several paths, files among them, a trailing separator" "0 70009 | 5 3 0 70009 0 []" "$GOT [$s_disk]"
    st "$F" "$W/none"
    eq "a path that is not there: the rest, marked as a part" "${exp% *} 1 []" "$GOT [$s_disk]"
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s "$W/d" "$F/lnk" 2>/dev/null && [[ -L "$F/lnk" ]]; then
        MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s "$W/d/.hid" "$F/lnf"
        TDIRECTORY_STATS_WAIT=''; PATH=$op; st "$F"; exp=$GOT
        TDIRECTORY_STATS_WAIT=0.5; PATH="$W/shim:$PATH"; st "$F"
        eq "links to a directory and to a file: two of the others, not followed" "$exp []" "$GOT [$s_disk]"
        st "$F/lnk"
        eq "a path that is a link: one of the others" "0 0 | 0 0 1 0 0 []" "$GOT [$s_disk]"
    else kt_test_start "links"; kt_test_pass "SKIP: ENV no native links here"; fi
    tdirectory.statisticsBegin p
    tdirectory.statisticsCommand cmd "$many"
    n=''
    while IFS= read -r l; do tdirectory.statisticsRead p "$l"; n+=" $p_seen"; done < <("${cmd[@]}" </dev/null)
    eq "the progress of the count made again" " 500 1000 1101 []" "$n [$p_disk]"
    tdirectory.statisticsRead p 'S 1 0 0 5 512 0'
    eq "sums added to a disk that is not known: it stays so" "1101 5 []" "$p_files $p_size [$p_disk]"
    PATH=$op bad=''
    for x in '' x '1;echo' '1 2' -1 1.; do
        TDIRECTORY_STATS_WAIT=$x; tdirectory.statisticsCommand cmd "$D"
        if [[ "${cmd[10]}" != "" ]]; then bad+=" [$x]:[${cmd[10]}]"; fi
    done
    TDIRECTORY_STATS_WAIT=2.5; tdirectory.statisticsCommand cmd "$D"
    eq "a wait that is not a number of seconds is none" " 2.5" "$bad ${cmd[10]}"
    unset TDIRECTORY_STATS_WAIT
fi

# --- strict mode ----------------------------------------------------------------
v=$(bash -c "set -eu; source '$UNIT'; tdirectory.getStatistics s '$D'; echo \"\$RESULT \$s_files\"
    if tdirectory.getStatistics s '$W/none'; then echo no; else echo \"rc \$?\"; fi" 2>&1)
eq "set -eu" $'2506 5\nrc 1' "$v"
v=$(bash -c "source '$UNIT'; set -euf -o pipefail; IFS=:; tdirectory.getStatistics s '$D'; printf %s \"\$RESULT\"" 2>&1)
eq "set -f, pipefail, an IFS of the caller's" 2506 "$v"

kt_test_log "041_Statistics.sh completed"
