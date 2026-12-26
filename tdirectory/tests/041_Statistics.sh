#!/usr/bin/env bash
# 041_Statistics.sh — tdirectory.getStatistics and its three parts for a
# caller that runs the command itself (a kcl extension).
#
#   getStatistics PREFIX PATH... counts whole trees: files, directories,
#   others, bytes, bytes on the disk, a part that could not be read. The
#   oracles are the byte counts the fixture writes; every form of find's line
#   this system has (-printf, GNU / busybox stat, BSD stat) gives the same.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"
source "$SCRIPT_DIR/symlink_helper.sh"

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
for f in 1 2 3; do
    v=''
    case $f in
        1) v=$(find -P "$W/file" -printf '%y %s %b\n' 2>/dev/null) || : ;;
        2) v=$(stat -c '%f %s %b %B' "$W/file" 2>/dev/null) || : ;;
        3) v=$(stat -f '%Hp %z %b' "$W/file" 2>/dev/null) || : ;;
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

# --- the parts, for a caller that runs the command itself ---------------------
tdirectory.statisticsBegin p
tdirectory.statisticsCommand cmd "$D"
eq "statisticsCommand: RESULT the number of words" "${#cmd[@]}" "$RESULT"
other=0
while IFS= read -r l || [[ -n "$l" ]]; do
    tdirectory.statisticsRead p "$l" || other=$(( other + 1 ))
done < <("${cmd[@]}" </dev/null)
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

# --- strict mode ----------------------------------------------------------------
v=$(bash -c "set -eu; source '$UNIT'; tdirectory.getStatistics s '$D'; echo \"\$RESULT \$s_files\"
    if tdirectory.getStatistics s '$W/none'; then echo no; else echo \"rc \$?\"; fi" 2>&1)
eq "set -eu" $'2506 5\nrc 1' "$v"
v=$(bash -c "source '$UNIT'; set -euf -o pipefail; IFS=:; tdirectory.getStatistics s '$D'; printf %s \"\$RESULT\"" 2>&1)
eq "set -f, pipefail, an IFS of the caller's" 2506 "$v"

kt_test_log "041_Statistics.sh completed"
