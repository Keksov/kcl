#!/usr/bin/env bash
# 022_Verify.sh - verify and errors (stage 16; PLAN §6.6, §6.8, S3, S4,
# FM-D4), with the unit loaded in this shell (mutants.sh reaches every
# assertion). Every fixture is under the test's temp folder, KFM_JAIL is the
# fixture folder (fmt_jail) all along, the canary tree outside it checked
# last. Fake tools (bash scripts in the test's temp folder, put on PATH by
# the test that needs them): fo (stdout and stderr lines, a status), find
# (the real one, then a chosen status, or a sleep; junk records, cut output,
# many records), stat (the real one with a
# line dropped, a bad line, a status; or BSD's `-f %z` form only; or none).
#   * the batch output file (__TJ_OF): stdout into it, stderr to TJOB_LINES; the caller's
#     noclobber; a __TJ_OF swapped for a link or a folder, or one that cannot be
#     opened: refused (126), nothing written through it; tjob.sink: in the
#     job's one manifest folder of the staging folder, exclusive, a staged
#     entry of the folder's name passed over and left as it was;
#   * the manifest against the tree as bash's glob sees it (kinds — find's
#     own letters —, sizes, relative paths) on both paths (-printf, and
#     -print0 + bash's tests + stat, GNU and BSD forms), names with LF made to
#     fake a record of the other form (NUL safety), odd names, links (one to
#     a folder), a FIFO, an empty folder, an item not there (gone); several
#     find batches; refusals (rc 2: relative, trailing /, twice, one inside
#     another, a bad M or ITEMS name; rc 3: no job, batches waiting, no
#     staging folder), nothing run; cancel during find and during the parse
#     (a work batch: its open file closed);
#   * what is not complete comes from the file system: a folder that cannot
#     be read or entered (000, 644, 311: unreadable), a find batch that fails
#     (every other item of it error, a gone one among them too), stat answers
#     that cannot be trusted (`?`), junk records (a size not digits, a path
#     of no item, an item's record twice) skipped, output cut (its last
#     record dropped, the batch's items error);
#   * the compare: an exact copy placed whole (all complete, TTREECMP_FILES every
#     non-folder entry, TTREECMP_FOLDERS every folder bottom-up), the same with an empty P (all
#     kept), with `-` (all of B placed), without one (refused), -a MAX, each kind of mismatch keeping its whole item out of TTREECMP_FILES / TTREECMP_FOLDERS,
#     extras information only (TTREECMP_EXTRA), H1: a late conflict, a merge's skipped
#     or kept target (placed paths, a prefix that is not a folder), case
#     folding (README / Readme one file), the copy the source or a hard link
#     to it, a link copied as a link; `?` and `-` never equal, counts that
#     differ, bad names; a big compare in a job cancelled between its parts;
#   * the error list: tool messages attached by name (bounded; the index
#     grown with TJOB_LINES, rebuilt for a new one), one row a path (texts joined),
#     the hook, headless errEnd (no view, no output), a retry round (the
#     failed items each once, the same answers, the engine's own errEnd
#     returning at once), a hook that fails and lists nothing (the list
#     kept);
#   * TFmErrors in kfm (fm_run, the scripted terminal, an F12 hook): the
#     summary, the rows sanitized (names and messages), 64 wide and centred,
#     on a small screen inside the desktop, Retry failed then Close (the
#     counts of the whole operation), Esc / Ctrl+C / Enter close, no hook no
#     Retry, a long list with a scroll bar; the manifest's `Verifying…` rows.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
# (screens below kfm's minimum are used here: the error box on a 6- and 8-row screen. 0x0 = no cover, stage 22)
__FV_FM_MINW=0 __FV_FM_MINH=0
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd" "$TMP/run"
cd "$TMP/cwd" || exit 1
R=$TMP/run
PROC=0
if [[ -r /proc/$BASHPID/stat ]]; then PROC=1; fi
NONCE=kfmt022-$BASHPID-$EPOCHSECONDS
RFIND=$(type -P find) RSTAT=$(type -P stat)

# ---- fake tools ----------------------------------------------------------------
# fo OUT ERR RC — OUT to stdout, ERR to stderr (printf %b each), exit RC
BIN=$TMP/bin
mkdir -p -- "$BIN"
{
    printf '#!%s\n' "$BASH"
    printf '%s\n' 'printf "%b" "$1"; printf "%b" "$2" >&2; exit "${3:-0}"'
} > "$BIN/fo" && chmod +x "$BIN/fo" || exit 1
# find (in FB): the real find with the arguments; FEXIT=N: then exit N when
# FFAIL is empty or one argument is FFAIL; FSLEEP=FILE: its pid there, then
# a 60 s sleep (the nonce in its environment), nothing found; VANISH=PATH:
# PATH removed first (an item gone between kfm's -e and find's walk). The
# batch's own output file is find's last path (kfm's end mark): FJUNK=PATH
# (-printf only): junk records around the real ones, before them `f1x2 PATH`
# (a size not digits), after them `f7 /kfm-nowhere/x` (no item's path) and
# `f1 LASTx` (a path that only begins like the last item's), the last
# item's own record again, then the end mark's; FTRUNC=1: after
# the real records a last one cut (`f3 LAST/partial`, no NUL), no end mark;
# FBIG=N: after the real records N more, files in the last item; FPBAD=1: a
# find that takes -printf but not kfm's format: `-printf FMT` runs as
# -print0; FPNUL=1: FreeBSD's find, whose format ends at `\0` (a C string):
# `-printf FMT` runs with FMT cut there, records with no NUL
FB=$TMP/fbin
mkdir -p -- "$FB"
{
    printf '#!%s\n' "$BASH"
    printf 'RFIND=%q NONCE=%q\n' "$RFIND" "$NONCE"
    cat <<'EOF'
if [[ -n ${FSLEEP-} ]]; then for a; do if [ "$a" = -maxdepth ]; then exec "$RFIND" "$@"; fi; done; printf '%s' "$$" > "$FSLEEP"; export KFMT_NONCE=$NONCE; exec sleep 60; fi
if [[ -n ${VANISH-} ]]; then rm -rf -- "$VANISH"; fi
if [[ -n ${FPBAD-} ]]; then
    a=() s=0
    for x; do if (( s )); then s=0; elif [ "$x" = -printf ]; then a+=(-print0) s=1; else a+=("$x"); fi; done
    exec "$RFIND" "${a[@]}"
fi
if [[ -n ${FPNUL-} ]]; then
    a=() s=0
    for x; do if (( s )); then s=0 a+=("${x%%\\0*}"); elif [ "$x" = -printf ]; then a+=(-printf) s=1; else a+=("$x"); fi; done
    exec "$RFIND" "${a[@]}"
fi
if [[ -n ${FJUNK-}${FTRUNC-}${FBIG-} ]]; then
    a=("$@")
    for (( i = 1; i < ${#a[@]}; i++ )); do if [[ ${a[i]} == -* ]]; then break; fi; done
    f=("${a[@]:i}")
    if [[ -n ${FJUNK-} ]]; then printf 'f1x2 %s\0' "$FJUNK"; fi
    "$RFIND" "${a[@]:0:i-1}" "${f[@]}"; r=$?
    for (( j = 0; j < ${FBIG:-0}; j++ )); do printf 'f1 %s/big%s\0' "${a[i-2]}" "$j"; done
    if [[ -n ${FJUNK-} ]]; then printf 'f7 /kfm-nowhere/x\0f1 %sx\0d0 %s\0' "${a[i-2]}" "${a[i-2]}"; fi
    if [[ -n ${FTRUNC-} ]]; then printf 'f3 %s/partial' "${a[i-2]}"; exit "$r"; fi
    "$RFIND" -P "${a[i-1]}" "${f[@]}"
    exit "$r"
fi
"$RFIND" "$@"; r=$?
if [[ -n ${FEXIT-} ]]; then
    if [[ -z ${FFAIL-} ]]; then exit "$FEXIT"; fi
    for a; do if [ "$a" = "$FFAIL" ]; then exit "$FEXIT"; fi; done
fi
exit "$r"
EOF
} > "$FB/find" && chmod +x "$FB/find" || exit 1
# stat (in SB): SMODE gnu-drop (the real stat's output less its last line, rc
# SRC), gnu-bad (the first line `12a`), gnu-rc (all lines, rc 1), bsd
# (only `-f %z` is known; `-c` refused), none (every call fails); every
# other mode knows `-c %s` only. The sizes come from the real stat in its
# own flavour (RSA: GNU `-c %s` or BSD `-f %z`, probed here; none: the
# tests of the fake skip)
RSA=()
printf kfmx > "$TMP/st.probe"
if [[ $("$RSTAT" -c %s -- "$TMP/st.probe" 2>/dev/null) == 4 ]]; then RSA=(-c %s)
elif [[ $("$RSTAT" -f %z -- "$TMP/st.probe" 2>/dev/null) == 4 ]]; then RSA=(-f %z); fi
RSN=''; (( ${#RSA[@]} )) || RSN='SKIP: ENV no stat here that gives a size'
SB=$TMP/sbin
mkdir -p -- "$SB"
{
    printf '#!%s\n' "$BASH"
    printf 'RSTAT=%q\n' "$RSTAT"
    declare -p RSA
    cat <<'EOF'
case ${SMODE-} in
    none) exit 1 ;;
    bsd) if [ "$1" = -f ] && [ "$2" = %z ]; then shift 2; exec "$RSTAT" "${RSA[@]}" "$@"; fi; exit 1 ;;
esac
if ! { [ "$1" = -c ] && [ "$2" = %s ]; }; then exit 1; fi
shift 2
o=$("$RSTAT" "${RSA[@]}" "$@"); r=$?
mapfile -t l <<< "$o"
case ${SMODE-} in
    gnu-drop) unset 'l[${#l[@]}-1]'; printf '%s\n' "${l[@]}"; exit "${SRX:-0}" ;;
    gnu-bad) l[0]=12a; printf '%s\n' "${l[@]}"; exit 0 ;;
    gnu-rc) printf '%s\n' "${l[@]}"; exit 1 ;;
esac
printf '%s\n' "${l[@]}"; exit "$r"
EOF
} > "$SB/stat" && chmod +x "$SB/stat" || exit 1
export PATH="$BIN:$PATH"

# ---- helpers ----------------------------------------------------------------------
ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [${3-}]"; fi; }
t_pid() { REPLY=''; if [[ -s $1 ]]; then { IFS= read -r -d '' REPLY || :; } < "$1"; fi; }
t_alive() { kproc.alive "$1"; }
# t_gone FILE — wait up to 5 s (wall clock) for the pid in FILE to end
t_gone() {
    local e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 ))
    while t_pid "$1"; t_alive "$REPLY"; do
        if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then return 1; fi
        sleep 0.05
    done
}
t_reap() {
    local f
    for f in "$R"/*.pid; do [[ -e $f ]] || continue; t_pid "$f"; if t_alive "$REPLY"; then kill -KILL "$REPLY" 2>/dev/null; fi; done
}
t=$(trap -p EXIT)
eval "set -- $t"
trap "t_reap; ${3-}" EXIT
set --
TICK=''
t_tick() { if [[ -n $TICK ]]; then eval "$TICK"; fi; }
__FV_FM_JTICK=t_tick
# t_clean — the pid files gone, the job closed, the knobs back (__TC_JPV as
# probed here: no fake find meets kfm's probe; __TC_JSF probed again)
t_clean() { rm -f -- "$R"/*; fv.fm.jobEnd >/dev/null 2>&1 || :; __TC_JPV=$JPF0 __TC_JSF='' __TJ_MB=65536; }
# t_stages — REPLY = the .kfm-job-* entries in T
t_stages() { local e; REPLY=''; fmt__gl; for e in "$T"/.kfm-job-*; do REPLY+="${e##*/} "; done; fmt__gl_off; }
# t_job — a job with a staging folder in T: S its path
t_job() { fv.fm.jobNew Verify || return 1; fv.fm.jobStage "$T" || return 1; S=$REPLY; }
# mset M — REPLY = M's entries as sorted lines `ITEM|REL(%q)|KIND|SIZE`
mset() {
    local LC_ALL=C
    local -n mi=${1}_i mp=${1}_p mk=${1}_k mz=${1}_z
    local j x
    local -a l=()
    for (( j = 0; j < ${#mi[@]}; j++ )); do printf -v x '%s|%q|%s|%s' "${mi[j]}" "${mp[j]}" "${mk[j]}" "${mz[j]}"; l+=("$x"); done
    REPLY=''
    if (( ${#l[@]} )); then REPLY=$(printf '%s\n' "${l[@]}" | LC_ALL=C sort); fi
}
# expect ITEMS — REPLY = what the manifest of the array ITEMS must hold, from
# bash's own glob of each item (fmt__walk: links never followed; a FIFO p)
# and `wc -c` per file, in mset's form; both in the C locale, as kfm's tools
# run (Cygwin converts a name by the locale: a byte that is not UTF-8 is
# U+F0xx in C, the byte itself in a UTF-8 locale)
expect() {
    local LC_ALL=C
    local -n it=$1
    local k p r kd s x
    local -a l=()
    for (( k = 0; k < ${#it[@]}; k++ )); do
        p=${it[k]}
        if [[ -L $p ]]; then l+=("$k|''|l|")
        elif [[ -d $p ]]; then
            l+=("$k|''|d|")
            FMT__K=() FMT__ROOT=$p
            fmt__gl; fmt__walk "$p"; fmt__gl_off
            for r in "${!FMT__K[@]}"; do
                kd=${FMT__K[$r]} s=''
                if [[ $kd == f ]]; then s=$(wc -c < "$p/$r"); s=${s//[!0123456789]/}; fi
                printf -v x '%s|%q|%s|%s' "$k" "$r" "$kd" "$s"
                l+=("$x")
            done
        elif [[ -f $p ]]; then s=$(wc -c < "$p"); l+=("$k|''|f|${s//[!0123456789]/}")
        elif [[ -e $p ]]; then l+=("$k|''|o|"); fi
    done
    REPLY=''
    if (( ${#l[@]} )); then REPLY=$(printf '%s\n' "${l[@]}" | LC_ALL=C sort); fi
}
# sdiff A B — REPLY = the lines only in A (`-`) or only in B (`+`)
sdiff() {
    REPLY=$(diff <(printf '%s\n' "$1") <(printf '%s\n' "$2") | grep '^[<>]' | tr '\n' ' ')
}
# bottomup ARRAY — rc 0: no entry is followed by one inside it
bottomup() {
    local -n a=$1
    local i j
    for (( i = 0; i < ${#a[@]}; i++ )); do
        for (( j = i + 1; j < ${#a[@]}; j++ )); do if [[ ${a[j]} == "${a[i]}"/* ]]; then return 1; fi; done
    done
}
# inarr ARRAY VALUE — rc 0: VALUE is an element
inarr() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [ "$x" = "$2" ]; then return 0; fi; done; return 1; }
# inpat ARRAY PATTERN — rc 0: an element matches PATTERN
inpat() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [[ $x == $2 ]]; then return 0; fi; done; return 1; }
q=\'

# ---- fixtures ----
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
T=$KFM_JAIL
O=$TMP/o
mkdir -p -- "$O"
SRC=$T/src DST=$T/dst
fmt_tree "$SRC" f:d/a=abc size:d/big=70000 d:d/sub f:d/sub/b=12345 d:d/empty f:'d/- lead'=x 'f:d/sp ace=yy' f:top=top >/dev/null
# (links: native ones, else the runtime's own — Cygwin's — where native
# ones cannot be made; LNKN 1: native, copied under nativestrict)
LNK=1 LNKN=1
if ! fmt_tree "$SRC" 'l:d/lnk->a' 'l:d/sub/up->../a' 'l:d/dl->sub' >/dev/null 2>&1; then
    LNK=0 LNKN=0
    rm -rf -- "$SRC/d/lnk" "$SRC/d/sub/up" "$SRC/d/dl"
    if (cd -- "$SRC/d" && env -u MSYS -u CYGWIN ln -s a lnk && env -u MSYS -u CYGWIN ln -s ../a sub/up && env -u MSYS -u CYGWIN ln -s sub dl) 2>/dev/null \
        && [[ -L $SRC/d/lnk && -L $SRC/d/sub/up && -L $SRC/d/dl ]]; then LNK=1
    else rm -rf -- "$SRC/d/lnk" "$SRC/d/sub/up" "$SRC/d/dl"; fi
fi
FIFO=1
fmt_tree "$SRC" p:d/fifo >/dev/null || FIFO=0
fmt_oddnames "$SRC/d/odd"
# (paths with an LF made to fake records, a folder `q⏎` (`x⏎f999 `) holding
# the folders of $SRC/d's own path: split at its LF, `$SRC/d/q⏎$SRC/d/a` is
# the line `$SRC/d/a` — another entry's full path, -print0's form — and
# `$SRC/d/x⏎f999 $SRC/d/zz` the line `f999 $SRC/d/zz` — -printf's form, an
# entry that is not there; and a folder `nl⏎dir` with a file)
NLOK=1
for n in $'q\n'"$SRC/d/a" $'x\nf999 '"$SRC/d/zz" $'nl\ndir/in'; do
    if ! { mkdir -p -- "$SRC/d/${n%/*}" && printf 'n' > "$SRC/d/$n"; } 2>/dev/null || ! [[ -f $SRC/d/$n ]]; then NLOK=0; fi
done
NLN=''; (( NLOK )) || NLN=' (SKIP: ENV no names with an LF here)'
# (JPF0: this find's -printf writes kfm's format: tried on a file of 4 bytes,
# its record NUL-ended and alone — FreeBSD's find ends the format at `\0`:
# its records have no NUL)
JPF0=0 v='' w=''
printf kfmx > "$TMP/fp.probe"
if "$RFIND" -P "$TMP/fp.probe" -printf '%y%s %p\0' > "$TMP/fp.out" 2>/dev/null && { IFS= read -r -d '' v && ! IFS= read -r -d '' w; } < "$TMP/fp.out" && [[ $v == "f4 $TMP/fp.probe" && -z $w ]]; then JPF0=1; fi
IS=("$SRC/d" "$SRC/top" "$SRC/missing")

kt_test_section "022: the batch output file (__TJ_OF) and tjob.sink (S4)"
t_clean
t_job
# (a staged entry named as the next manifest folder: passed over)
n=$(( __TJ_K + 1 ))
: > "$S/.kfm-mf-$BASHPID-$n"
tjob.sink; rc=$?; K1=$RESULT D=${__TJ_JOB[mfd]}
ok "tjob.sink: an empty plain file m-K in the job's one manifest folder, .kfm-mf-PID-K in the staging folder (a staged entry of that name passed over, left a file)" \
    '[[ $rc == 0 && $D == "$S/.kfm-mf-$BASHPID-$(( n + 1 ))" && -d $D && ! -L $D && $K1 == "$D/m-"* && -f $K1 && ! -s $K1 && ! -L $K1 && -f $S/.kfm-mf-$BASHPID-$n ]]' "$rc [$D] [$K1]"
rm -f -- "$S/.kfm-mf-$BASHPID-$n"
tjob.sink; K0=$RESULT
ok "… the next file in the same folder" '[[ ${__TJ_JOB[mfd]} == "$D" && $K0 == "$D/m-"* && $K0 != "$K1" && -f $K0 ]]' "[${__TJ_JOB[mfd]}] [$K0]"
n=$(( __TJ_K + 1 ))
if (( FIFO )) && mkfifo -- "$D/m-$n" 2>/dev/null && [[ -p $D/m-$n ]]; then
    # (a reader waits on the FIFO: an tjob.sink that opened it for writing would
    # meet it there and the reader would note it; one that passes it over
    # leaves the reader blocked in its open, killed after; bounded: 5 s)
    FF=$D/m-$n
    ( exec 3< "$FF"; : > "$R/opened" ) & sp=$!
    tjob.sink; rc=$?; y=$RESULT
    e=$(( SECONDS + 5 ))
    while [[ $y != "$D/m-$(( n + 1 ))" && ! -e $R/opened ]] && t_alive "$sp" && (( SECONDS < e )); do sleep 0.05; done
    if t_alive "$sp"; then kill -KILL "$sp" 2>/dev/null; fi
    wait "$sp" 2>/dev/null
    ok "tjob.sink: an entry there with the next name (a FIFO) is passed over (never opened) and left a FIFO; the next number made" \
        '[[ $rc == 0 && $y == "$D/m-$(( n + 1 ))" && ! -e $R/opened && -p $D/m-$n ]]' "$rc [$y] opened $([[ -e $R/opened ]] && echo yes) fifo $([[ -p $D/m-$n ]] && echo yes)"
else
    : > "$D/m-$n"
    tjob.sink; rc=$?
    ok "tjob.sink: a file there with the next name is passed over and left as it was (no FIFO here)" '[[ $rc == 0 && $RESULT == "$D/m-$(( n + 1 ))" && -f $D/m-$n ]]' "$rc $RESULT"
fi
tjob.sink; K2=$RESULT
tjob.add -o "$K2" -- fo 'out1\nout2\n' 'err1\n' 0
set -C
fv.fm.jobRun; rc=$?
set +C
y=$(< "$K2")
ok "a batch with __TJ_OF: its stdout into the file (the caller's noclobber on), its stderr to TJOB_LINES as messages" '[[ $rc == 0 && ${TJOB_STATUS[0]} == 0 && $y == $'"'"'out1\nout2'"'"' && "${TJOB_LINES[*]}" == err1 ]]' "rc $rc TJOB_STATUS ${TJOB_STATUS[*]} [$y] TJOB_LINES [${TJOB_LINES[*]-}]"
: > "$O/target"
tjob.sink; K3=$RESULT
rm -f -- "$K3"
{ MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$O/target" "$K3" 2>/dev/null && [[ -L $K3 ]]; } || { rm -f -- "$K3"; env -u MSYS -u CYGWIN ln -s -- "$O/target" "$K3" 2>/dev/null; }
if [[ -L $K3 ]]; then
    tjob.add -o "$K3" -- fo 'leak\n' '' 0
    fv.fm.jobRun; rc=$?
    ok "a __TJ_OF swapped for a link: refused (126, 'fo: no output file'), nothing written through it" '[[ ${TJOB_STATUS[1]} == 126 && ! -s $O/target && "${TJOB_LINES[*]}" == *"fo: no output file"* ]]' "TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}] target $(wc -c < "$O/target")"
    rm -f -- "$K3"
else
    kt_test_start "a __TJ_OF swapped for a link"; kt_test_pass "SKIP: ENV no link could be made here"
fi
tjob.sink; K4=$RESULT
rm -f -- "$K4"; mkdir -- "$K4"
b=${#__TJ_O[@]}
tjob.add -o "$K4" -- fo 'leak\n' '' 0
fv.fm.jobRun; rc=$?
ok "a __TJ_OF swapped for a folder: refused (126, 'fo: no output file'), the tool not run" '[[ ${TJOB_STATUS[b]} == 126 && -d $K4 && "${TJOB_LINES[*]}" == *"fo: no output file"* && "${TJOB_LINES[*]}" != *leak* ]]' "TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
tjob.sink; K5=$RESULT
chmod 444 "$K5" 2>/dev/null
if ! [[ -w $K5 ]]; then
    b=${#__TJ_O[@]}
    tjob.add -o "$K5" -- fo 'leak\n' '' 0
    fv.fm.jobRun; rc=$?
    ok "a __TJ_OF that cannot be opened (read-only): status 126, the tool not run (nothing of it in TJOB_LINES or the file)" '[[ ${TJOB_STATUS[b]} == 126 && "${TJOB_LINES[*]}" != *leak* && ! -s $K5 ]]' "TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
else
    kt_test_start "a __TJ_OF that cannot be opened"; kt_test_pass "SKIP: ENV a read-only file stays writable here (root)"
fi
chmod 644 "$K5" 2>/dev/null
fv.fm.jobEnd
ok "tjob.sink without a staging folder: rc 1" '! tjob.sink && [[ -z $RESULT ]]'

kt_test_section "022: the manifest"
for pf in 1 0; do
    t_clean
    if (( pf && ! JPF0 )); then kt_test_start "the manifest with -printf"; kt_test_pass "SKIP: ENV this find's -printf does not write kfm's format"; continue; fi
    __TC_JPV=$pf
    w='-printf'; (( pf )) || w='-print0, kinds by bash, sizes by stat'
    t_job
    ttreecmp.read IS MA; rc=$?; n=$REPLY
    mset MA; got=$REPLY
    expect IS; want=$REPLY
    sdiff "$want" "$got"
    ok "ttreecmp.read ($w): every entry as bash's glob sees it, kinds and sizes (odd names ${#FMT_ODD[@]}, links $LNK, a FIFO $FIFO, an LF in names $NLOK), the item not there gone, REPLY the count$NLN" \
        '[[ $rc == 0 && $got == "$want" && -n $want && $n == ${#MA_i[@]} && "${MA_x[*]}" == "  gone" && "${MA_r[*]}" == "${IS[*]}" ]]' "rc $rc x [${MA_x[*]}] diff [$REPLY]"
    bad=''
    for p in ${MA_p[@]+"${MA_p[@]}"}; do
        case $p in zz|q|x|nl|dir|dir/in|f999*) bad+="[$p]" ;; esac
        if [[ $p != *$'\n'* && $p == *"$SRC"* ]]; then bad+="[$p]"; fi
    done
    sok=1; fmt__gl; for e in "$S"/*; do [ "$e" = "${__TJ_JOB[mfd]}" ] || sok=0; done; fmt__gl_off
    ok "… NUL-safe: the names made to fake records are one entry each (the LF kept), no entry 'a' twice, none named after a fake path$NLN" \
        '[[ -z $bad ]] && { (( ! NLOK )) || { inarr MA_p $'"'"'q\n'"'"'"$SRC/d/a" && inarr MA_p $'"'"'x\nf999 '"'"'"$SRC/d/zz" && inarr MA_p $'"'"'nl\ndir/in'"'"'; }; }' "bad $bad"
    a=0; for p in "${MA_p[@]}"; do if [ "$p" = a ]; then a=$(( a + 1 )); fi; done
    ok "… 'a' listed once" '[[ $a == 1 ]]' "$a"
    ok "… the batches: one find (__TJ_Q 2) and kfm's work after it (__TJ_Q 3)$( (( pf )) || echo ', then one stat and the work again'), status 0, no message; the staging folder holds only the job's manifest folder" \
        '[[ "${__TJ_Q[*]}" == "2 3"$( (( pf )) || echo " 2 3") && "${TJOB_STATUS[*]}" == "0 0"$( (( pf )) || echo " 0 0") && ${#TJOB_LINES[@]} == 0 && $sok == 1 ]]' "__TJ_Q ${__TJ_Q[*]} TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
    fv.fm.jobEnd
done
if [[ -n $RSN ]]; then
    kt_test_start "-print0 with a BSD stat"; kt_test_pass "$RSN"
else
    t_clean
    __TC_JPV=0
    SMODE=bsd PATH="$SB:$PATH" t_job
    SMODE=bsd PATH="$SB:$PATH" ttreecmp.read IS MA; rc=$?
    mset MA; got=$REPLY
    expect IS; want=$REPLY
    sdiff "$want" "$got"
    ok "-print0 with a BSD stat (only \`-f %z\`): the flavour probed (2), the sizes as GNU's" '[[ $rc == 0 && $__TC_JSF == 2 && $got == "$want" ]]' "rc $rc __TC_JSF $__TC_JSF diff [$REPLY]"
    fv.fm.jobEnd
fi
# (the probes, ttreecmp._probe: once a session, by the batch's very call on a
# file of the job's, the output parsed)
t_clean
__TC_JPV=''
t_job
ttreecmp.read IS MA; rc=$?
mset MA; got=$REPLY
expect IS; want=$REPLY
sdiff "$want" "$got"
sj=''
if (( ! JPF0 )); then
    sj=0
    if [ "${RSA[0]-}" = -c ]; then sj=1; elif [ "${RSA[0]-}" = -f ]; then sj=2; fi
fi
ok "the probes with this host's tools: __TC_JPV as this test finds -printf ($JPF0), __TC_JSF only where that is 0 (as this test finds stat: '$sj'), the manifest right" \
    '[[ $rc == 0 && $__TC_JPV == "$JPF0" && $__TC_JSF == "$sj" && ( $got == "$want" || -n $RSN ) ]]' "rc $rc __TC_JPV $__TC_JPV __TC_JSF $__TC_JSF diff [$REPLY]"
fv.fm.jobEnd
t_clean
__TC_JPV=''
t_job
set -C
ttreecmp.read IS MA; rc=$?
set +C
ok "… the same under the caller's noclobber (set -C)" '[[ $rc == 0 && $__TC_JPV == "$JPF0" && $__TC_JSF == "$sj" ]]' "rc $rc __TC_JPV $__TC_JPV __TC_JSF $__TC_JSF"
fv.fm.jobEnd
for fm in FPBAD FPNUL; do
    t_clean
    __TC_JPV=''
    t_job
    declare -x "$fm=1"
    PATH="$FB:$PATH" ttreecmp.read IS MA; rc=$?
    unset "$fm"
    mset MA; got=$REPLY
    expect IS; want=$REPLY
    sdiff "$want" "$got"
    ok "a find that takes -printf but writes another format ($fm; FPNUL: FreeBSD's, no NUL): __TC_JPV 0, -print0 and stat instead, the manifest right" \
        '[[ $rc == 0 && $__TC_JPV == 0 && "${MA_x[*]}" == "  gone" && ( $got == "$want" || -n $RSN ) ]]' "rc $rc __TC_JPV $__TC_JPV x [${MA_x[*]}] diff [$REPLY]"
    fv.fm.jobEnd
done
for sm in gnu-bad gnu-rc; do
    if [[ -n $RSN ]]; then kt_test_start "the stat probe ($sm)"; kt_test_pass "$RSN"; continue; fi
    t_clean
    __TC_JPV=0
    SMODE=$sm PATH="$SB:$PATH" t_job
    SMODE=$sm PATH="$SB:$PATH" ttreecmp.read IS MA; rc=$?
    zs=''
    for j in "${!MA_k[@]}"; do if [[ ${MA_k[j]} == f ]]; then zs+="${MA_z[j]} "; fi; done
    ok "the stat probe: a stat that writes something else than the size (gnu-bad: \`12a\`) or fails (gnu-rc) is none (__TC_JSF 0): every size ?" \
        '[[ $rc == 0 && $__TC_JSF == 0 && $zs =~ ^(\?\ )+$ ]]' "rc $rc __TC_JSF $__TC_JSF sizes [$zs]"
    fv.fm.jobEnd
done
t_clean
__TC_JPV=1
(( JPF0 )) || __TC_JPV=0
__TJ_MB=1
t_job
ttreecmp.read IS MA; rc=$?
mset MA; got=$REPLY
ok "items over B bytes each: a find batch (and file) per item present, the records joined as one find's" '[[ $rc == 0 && $got == "$want" && ${#__TJ_O[@]} -ge 2 && ${__TJ_OF[0]} != "${__TJ_OF[1]}" ]]' "rc $rc batches ${#__TJ_O[@]}"
fv.fm.jobEnd

t_clean
t_job
n0=${#__TJ_O[@]}
MA_r=(stale) MA_x=(stale) MB_r=(stale) MB_i=(9)
r=''
for it in 'rel/x' "$SRC/d/" "$SRC/d|$SRC/d" "$SRC/d|$SRC/d/sub" "$SRC/d/sub|$SRC/d" "$SRC|$SRC/top" '/'; do
    IFS='|' read -r -a IB <<< "$it"
    ttreecmp.read IB MB; r+="$?"
done
for m in __tc_x 1abc '' 'a-b'; do ttreecmp.read IS "$m"; r+="$?"; done
for m in __tc_ci 1abc ''; do ttreecmp.read "$m" MA; r+="$?"; done
ok "refused, rc 2, nothing run: a relative item, one ending in /, one twice, one inside another (either order), /, a bad M name, a bad ITEMS name; M emptied (L-c)" '[[ $r == 22222222222222 && ${#__TJ_O[@]} == "$n0" && ${#MB_r[@]}${#MB_i[@]}${#MA_r[@]}${#MA_x[@]} == 0000 ]]' "$r M [${MB_r[*]-}] [${MA_r[*]-}]"
tjob.add -- fo '' '' 0
mz=''
MA_r=(stale) MA_i=(9)
ttreecmp.read IS MA; r=$?; mz+=${#MA_r[@]}${#MA_i[@]}
fv.fm.jobRun
fv.fm.jobEnd
MA_r=(stale) MA_i=(9)
ttreecmp.read IS MA; r+=$?; mz+=${#MA_r[@]}${#MA_i[@]}
fv.fm.jobNew Verify
MA_r=(stale) MA_i=(9)
ttreecmp.read IS MA; r+=$?; mz+=${#MA_r[@]}${#MA_i[@]}
fv.fm.jobEnd
ok "rc 3: batches waiting, no open job, no staging folder; M emptied each time" '[[ $r == 333 && $mz == 000000 ]]' "$r M [$mz]"

kt_test_section "022: not complete, from the file system"
t_clean
CH=$T/ch
fmt_tree "$CH" f:a/x=1 d:a/locked f:a/locked/in=22 f:b/y=3 f:c/z=4 >/dev/null
chmod 000 "$CH/a/locked"
IC=("$CH/a" "$CH/b" "$CH/c")
if [[ -r $CH/a/locked ]]; then
    chmod 755 "$CH/a/locked"
    kt_test_start "a folder that cannot be read"; kt_test_pass "SKIP: ENV chmod 000 left the folder readable (root, or NTFS)"
else
    # (find fails on it: the other items of its batch are `error`, M1)
    for pf in 1 0; do
        if (( pf && ! JPF0 )); then continue; fi
        t_clean
        __TC_JPV=$pf
        t_job
        ttreecmp.read IC MA; rc=$?
        ok "a folder inside that cannot be read (__TJ_PF $pf): its item unreadable, the other items of the failed find batch error" '[[ $rc == 0 && "${MA_x[*]}" == "unreadable error error" ]]' "rc $rc x [${MA_x[*]}] TJOB_STATUS ${TJOB_STATUS[*]}"
        fv.fm.jobEnd
    done
    # (read but not enter, enter but not read: -r and -x both needed)
    for md in 644 311; do
        chmod "$md" "$CH/a/locked"
        t_clean
        __TJ_MB=1
        t_job
        ttreecmp.read IC MA; rc=$?
        ok "a folder inside with mode $md (a find batch per item): its item unreadable, the others complete" '[[ $rc == 0 && "${MA_x[*]}" == "unreadable  " ]]' "rc $rc x [${MA_x[*]}] TJOB_STATUS ${TJOB_STATUS[*]}"
        fv.fm.jobEnd
    done
    chmod 755 "$CH/a/locked"
fi
t_clean
t_job
FEXIT=1 PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$?
ok "find's status 1 with no reason the tests show: every item of its batch error" '[[ $rc == 0 && "${MA_x[*]}" == "error error error" ]]' "rc $rc x [${MA_x[*]}]"
fv.fm.jobEnd
t_clean
__TJ_MB=1
t_job
FEXIT=1 FFAIL=$CH/b PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$?
ok "… with a find batch per item: only the failed batch's item" '[[ $rc == 0 && "${MA_x[*]}" == " error " ]] && { (( ! __TC_JPV )) || [[ ${#__TJ_O[@]} == 4 ]]; }' "rc $rc x [${MA_x[*]}] batches ${#__TJ_O[@]}"
fv.fm.jobEnd
t_clean
fv.fm.jobNew -s Verify; fv.fm.jobStage "$T"; S=$REPLY
FEXIT=1 PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$?
ok "… in a -s job: a manifest's failing batch never stops it (only a tool's does) — rc 0, the batch's items error" '[[ $rc == 0 && "${MA_x[*]}" == "error error error" ]]' "rc $rc x [${MA_x[*]}]"
fv.fm.jobEnd
# (M1, the critic's e2: an item gone between kfm's -e and find's walk — find
# fails on it — and another item in the same batch: that one is error too)
fmt_tree "$T/v" f:x/a=1 f:y/b=2 >/dev/null
IV=("$T/v/x" "$T/v/y")
t_clean
t_job
VANISH=$T/v/x PATH="$FB:$PATH" ttreecmp.read IV MA; rc=$?
ok "an item gone during the walk (gone) and the next item of the same failed find batch (error, not complete)" '[[ $rc == 0 && "${MA_x[*]}" == "gone error" ]]' "rc $rc x [${MA_x[*]}] TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
if (( JPF0 )); then
    t_clean
    __TC_JPV=1
    t_job
    ttreecmp.read IC MA; n0=$REPLY
    mset MA; want=$REPLY
    fv.fm.jobEnd
    t_clean
    __TC_JPV=1
    t_job
    FJUNK=${IC[0]} PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$? n=$REPLY
    mset MA; got=$REPLY
    ok "junk records (a size not digits, a path of no item, the last item's own path again): skipped, the manifest as without them" '[[ $rc == 0 && $n == "$n0" && $got == "$want" && "${MA_x[*]}" == "  " ]]' "rc $rc n $n/$n0 x [${MA_x[*]}] diff [$(sdiff "$want" "$got"; printf '%s' "$REPLY")]"
    fv.fm.jobEnd
    t_clean
    __TC_JPV=1
    t_job
    FTRUNC=1 PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$? n=$REPLY
    mset MA; got=$REPLY
    ok "output cut (a last record with no NUL, no end mark): that record dropped, the batch's items error" '[[ $rc == 0 && $n == "$n0" && $got == "$want" && "${MA_x[*]}" == "error error error" ]]' "rc $rc n $n/$n0 x [${MA_x[*]}]"
    fv.fm.jobEnd
else
    kt_test_start "junk records"; kt_test_pass "SKIP: ENV this find's -printf does not write kfm's format"
fi
for sm in gnu-drop:0 gnu-drop:1 gnu-bad:0 gnu-rc:0 none:0; do
    if [[ -n $RSN && $sm != none:0 ]]; then kt_test_start "stat that cannot be trusted ($sm)"; kt_test_pass "$RSN"; continue; fi
    t_clean
    __TC_JPV=0
    # (a stat that passes the flavour probe, then fails in the batch; none:
    # the probe finds no stat)
    sj=0
    if ! [ "$sm" = none:0 ]; then __TC_JSF=1 sj=1; fi
    SMODE=${sm%:*} SRX=${sm#*:} PATH="$SB:$PATH" t_job
    SMODE=${sm%:*} SRX=${sm#*:} PATH="$SB:$PATH" ttreecmp.read IC MA; rc=$?
    zs=''
    for j in "${!MA_k[@]}"; do if [[ ${MA_k[j]} == f ]]; then zs+="${MA_z[j]} "; fi; done
    w='^\? \? \? \? $'
    if [[ $sm == gnu-bad:* ]]; then w='^\? [12] 1 1 $'; fi
    ok "stat that cannot be trusted ($sm): its batch's files sized ? (gnu-bad: the bad line's file only), never a wrong number" '[[ $rc == 0 && $zs =~ $w && $__TC_JSF == "$sj" ]]' "rc $rc sizes [$zs] __TC_JSF $__TC_JSF"
    fv.fm.jobEnd
done


# (a batch the job runner refuses, tjob.add rc 2: the manifest is not made —
# rc 3, M empty, never a manifest of what did not run. refused TOOL N: from
# now on the Nth batch of TOOL is refused)
refused() {
    TA_TOOL=$1 TA_N=$2 TA_C=0
    eval "t_ta_$(declare -f tjob.add)"
    tjob.add() {
        if [[ " $* " == *" -- $TA_TOOL "* ]]; then TA_C=$(( TA_C + 1 )); if (( TA_C == TA_N )); then RESULT=''; return 2; fi; fi
        t_ta_tjob.add "$@"
    }
}
refused_off() { eval "$(declare -f t_ta_tjob.add | sed '1s/t_ta_//')"; }
# mf_refused TOOL N — a manifest of IC with that batch refused: RC, N0 (REPLY),
# ML the sizes of M's arrays (stale before), TA_C the batches of TOOL seen
mf_refused() {
    t_job
    MA_r=(stale) MA_x=(stale) MA_i=(9) MA_p=(stale) MA_k=(f) MA_z=(1)
    refused "$1" "$2"
    ttreecmp.read IC MA; RC=$? N0=$REPLY
    refused_off
    ML="${#MA_r[@]}${#MA_x[@]}${#MA_i[@]}${#MA_p[@]}${#MA_k[@]}${#MA_z[@]}"
    fv.fm.jobEnd
}
t_clean
mf_refused find 1
ok "a find batch the runner refuses: rc 3, M empty — no item reported gone" '[[ $RC == 3 && $N0 == 0 && $ML == 000000 && $TA_C == 1 ]]' "rc $RC n $N0 M $ML x [${MA_x[*]-}] seen $TA_C"
t_clean
__TJ_MB=1
mf_refused find 2
ok "… the second of the find batches (one per item): rc 3, M empty" '[[ $RC == 3 && $N0 == 0 && $ML == 000000 && $TA_C == 2 ]]' "rc $RC n $N0 M $ML x [${MA_x[*]-}] seen $TA_C"
t_clean
__TC_JPV=0 __TC_JSF=1
mf_refused stat 1
ok "a stat batch the runner refuses (-print0 + stat): rc 3, M empty — no manifest with sizes missing" '[[ $RC == 3 && $N0 == 0 && $ML == 000000 && $TA_C == 1 ]]' "rc $RC n $N0 M $ML z [${MA_z[*]-}] seen $TA_C"
t_clean
__TC_JPV=0 __TC_JSF=1 __TJ_MB=1
mf_refused stat 2
ok "… the second of the stat batches (one per file), the others taken: rc 3, M empty" '[[ $RC == 3 && $N0 == 0 && $ML == 000000 && $TA_C -ge 2 ]]' "rc $RC n $N0 M $ML z [${MA_z[*]-}] seen $TA_C"
t_clean
# (M3: the records read a part a poll — a cancel between them: the open
# file closed, rc 1, the staging folder gone)
if (( JPF0 )); then
    t_clean
    __TC_JPV=1
    t_job
    fds() { local f; REPLY=''; for f in /dev/fd/*; do REPLY+="${f##*/} "; done; }
    fds; f0=$REPLY
    QS=''
    TICK='if [[ -n ${__tcw_fd-} ]]; then QS+="${__TJ_JOB[q]}:${__tcw_fd} "; tjob.cancel; fi'
    FBIG=20000 PATH="$FB:$PATH" ttreecmp.read IC MC; rc=$?
    TICK=''
    fds
    ok "cancel while the records are read (the file open, a work batch): rc 1, the file closed, the staging folder gone" '[[ $rc == 1 && $QS == 3:* && $REPLY == "$f0" && ! -e $S ]]' "rc $rc QS [$QS] fds [$f0] [$REPLY]"
    fv.fm.jobEnd
fi
t_clean
t_job
TICK='if [[ -s $R/f.pid ]]; then tjob.cancel; fi'
MA_r=(stale) MA_i=(9)
FSLEEP=$R/f.pid PATH="$FB:$PATH" ttreecmp.read IS MA; rc=$?
TICK=''
t_gone "$R/f.pid"; g=$?
t_stages; st=$REPLY
ok "cancel during the manifest's find: rc 1, find killed, the staging folder (and its files) gone, M empty" '[[ $rc == 1 && $g == 0 && -z $st && ! -e $S && ${#MA_r[@]}${#MA_i[@]} == 00 ]]' "rc $rc gone $g stages [$st]"
t_reap
fv.fm.jobEnd

kt_test_section "022: the compare (S3)"
t_clean
rm -rf -- "$DST"; mkdir -p -- "$DST"
if (( LNKN )); then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict cp -R -P -p -- "$SRC/d" "$SRC/top" "$DST/" 2>/dev/null
else env -u MSYS -u CYGWIN cp -R -P -p -- "$SRC/d" "$SRC/top" "$DST/" 2>/dev/null; fi
# (cp -R -P makes each link as it meets it, in its own order: under
# nativestrict one whose target is not copied yet fails on MSYS2 / Cygwin
# (fmt_tree's note) — the copy's links made again here, after their targets,
# the way the source's were)
if (( LNK )); then
    for l in lnk:a sub/up:../a dl:sub; do
        p=$DST/d/${l%%:*}
        [[ -L $p ]] && continue
        rm -rf -- "$p"
        if (( LNKN )); then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "${l#*:}" "$p" 2>/dev/null
        else env -u MSYS -u CYGWIN ln -s -- "${l#*:}" "$p" 2>/dev/null; fi
    done
fi
ID=("$DST/d" "$DST/top" "$DST/missing")
# (P: what the job placed — here each item whole, `.`)
PW_i=(0 1 2) PW_p=(. . .)
t_job
ttreecmp.read IS MA
ttreecmp.read ID MB
ttreecmp.compare MA MB PW; rc=$?; n=$REPLY
nf=0 nd=0 fbad='' dbad=''
for j in "${!MA_i[@]}"; do
    [[ ${MA_i[j]} == 2 ]] && continue
    p=${MA_r[MA_i[j]]}${MA_p[j]:+/${MA_p[j]}}
    if [[ ${MA_k[j]} == d ]]; then nd=$(( nd + 1 )); inarr TTREECMP_FOLDERS "$p" || dbad+="[$p]"; else nf=$(( nf + 1 )); inarr TTREECMP_FILES "$p" || fbad+="[$p]"; fi
done
# (cbad: what the copy lacks, by bash's own tests: a test-side check)
cbad=''
for j in "${!MA_i[@]}"; do
    [[ ${MA_i[j]} == 2 ]] && continue
    p=${ID[MA_i[j]]}${MA_p[j]:+/${MA_p[j]}}
    [[ -e $p || -L $p ]] || cbad+="[$p]"
done
ok "an exact copy (cp -R -P -p), each item placed whole: items 0 and 1 complete, the missing item gone (REPLY 2), nothing extra (TTREECMP_EXTRA 0 0 0)" '[[ $rc == 0 && $n == 2 && -z ${TTREECMP_VERDICT[0]} && -z ${TTREECMP_VERDICT[1]} && ${TTREECMP_VERDICT[2]} == gone && "${TTREECMP_EXTRA[*]}" == "0 0 0" ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_EXTRA [${TTREECMP_EXTRA[*]}] copy lacks [$cbad]"
ok "… TTREECMP_FILES = every non-folder source entry (the LF names whole), TTREECMP_FOLDERS = every source folder, nothing else" '[[ -z $fbad && -z $dbad && ${#TTREECMP_FILES[@]} == "$nf" && ${#TTREECMP_FOLDERS[@]} == "$nd" ]]' "TTREECMP_FILES ${#TTREECMP_FILES[@]}/$nf TTREECMP_FOLDERS ${#TTREECMP_FOLDERS[@]}/$nd miss F $fbad D $dbad"
ok "… TTREECMP_FOLDERS bottom-up (no folder before one inside it), the item's own folder last of its item" 'bottomup TTREECMP_FOLDERS && (( ${#TTREECMP_FOLDERS[@]} )) && [[ ${TTREECMP_FOLDERS[${#TTREECMP_FOLDERS[@]}-1]} == "$SRC/d" ]]'
bad=''; for p in "${TTREECMP_FILES[@]}"; do if [[ $p != "$SRC/"* ]]; then bad+="[$p]"; fi; done
ok "… only source paths" '[[ -z $bad ]]' "$bad"
P0_i=() P0_p=()
ttreecmp.compare MA MB P0; rc=$?; n=$REPLY
ok "the same copy with no P (nothing placed by the job): nothing verified — every item kept=N (the gone one gone), TTREECMP_FILES TTREECMP_FOLDERS empty" '[[ $rc == 0 && $n == 0 && ${TTREECMP_VERDICT[0]} == kept=* && ${TTREECMP_VERDICT[1]} == kept=1 && ${TTREECMP_VERDICT[2]} == gone && ${#TTREECMP_FILES[@]} == 0 && ${#TTREECMP_FOLDERS[@]} == 0 ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
fv.fm.jobEnd
# (the mismatches, one per item)
t_clean
M=$T/m
rm -rf -- "$M"
fmt_tree "$M" f:s/i0/a=aa f:s/i0/b=bb f:s/i1/a=aa f:s/i2/a=aa d:s/i2/k f:s/i3/a=aa f:s/i4/a=aa f:s/i5/a=aa >/dev/null
cp -R -p -- "$M/s" "$M/c"
rm -f -- "$M/c/i0/b"
printf 'aaa' > "$M/c/i1/a"
rm -rf -- "$M/c/i2/k"; : > "$M/c/i2/k"
: > "$M/c/i3/new"
rm -rf -- "$M/c/i5"
IA=("$M/s/i0" "$M/s/i1" "$M/s/i2" "$M/s/i3" "$M/s/i4" "$M/s/i5")
IB=("$M/c/i0" "$M/c/i1" "$M/c/i2" "$M/c/i3" "$M/c/i4" "$M/c/i5")
PM_i=(0 1 2 3 4 5) PM_p=(. . . . . .)
t_job
ttreecmp.read IA MA
ttreecmp.read IB MB
ttreecmp.compare MA MB PM; rc=$?; n=$REPLY
ok "one mismatch per item: missing=1, size=1, kind=1, an extra entry (complete: TTREECMP_EXTRA 1, M2), complete, the copy gone (missing=2); REPLY 2" \
    '[[ $rc == 0 && $n == 2 && "${TTREECMP_VERDICT[*]}" == "missing=1 size=1 kind=1   missing=2" && "${TTREECMP_EXTRA[*]}" == "0 0 0 1 0 0" ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_EXTRA [${TTREECMP_EXTRA[*]}]"
ok "… TTREECMP_FILES and TTREECMP_FOLDERS hold items 3 and 4's entries only: a mismatch anywhere keeps the whole item's source" '[[ "${TTREECMP_FILES[*]}" == "$M/s/i3/a $M/s/i4/a" && "${TTREECMP_FOLDERS[*]}" == "$M/s/i4 $M/s/i3" ]]' "TTREECMP_FILES [${TTREECMP_FILES[*]}] TTREECMP_FOLDERS [${TTREECMP_FOLDERS[*]}]"
w=''
for k in 0 1 2 3 4 5; do ttreecmp.why "$k"; w+="$REPLY|"; done
ok "ttreecmp.why in words" '[[ $w == "1 missing in the copy|1 of another size in the copy|1 of another kind in the copy|||2 missing in the copy|" ]]' "$w"
ttreecmp.why x; rc=$?
ok "ttreecmp.why of a word that is not an item number: rc 1, REPLY ''" '[[ $rc == 1 && -z $REPLY ]]'
fv.fm.jobEnd
# (H1: what the job placed decides. a: a late conflict — mv -n left the
# staged copy, the target y1 was there before, the same size; b: a merge
# that skipped a (or kept an older target), placed b and sub; c: two items
# copied to names equal ignoring case — one file where the case is folded;
# d: the copy the source itself, or a hard link to it; e: a link item copied
# as a link — the same name, another folder, its target the same file)
t_clean
H=$T/h
rm -rf -- "$H"
fmt_tree "$H" f:s/y0=yy f:s/y1=yy f:t/y0=yy f:t/y1=yy f:s/d/a=1 f:s/d/b=22 f:s/d/sub/c=333 f:s/d/sub/cd=4444 f:t/d/a=9 f:t/d/b=22 f:t/d/sub/c=333 f:t/d/sub/cd=4444 \
    f:s1/README=aa f:s2/Readme=bb d:t2 f:x=xx f:s/h=hh >/dev/null
cp -p -- "$H/s1/README" "$H/t2/README"
cp -p -- "$H/s2/Readme" "$H/t2/Readme"
CF=0; if [[ $H/t2/README -ef $H/t2/Readme ]]; then CF=1; fi
# (H1': folding needs no locale — Unicode case (Été / été), NFC / NFD,
# two folders — each pair one file only where the file system folds it)
NFC=$'\xc3\xa9' NFD=$'e\xcc\x81'
mkdir -p -- "$H/s3" "$H/s4" "$H/s5" "$H/s6" "$H/t3" "$H/t4" "$H/s7/DIR" "$H/s8/dir" "$H/t5/DIR" "$H/t5/dir"
printf cc > "$H/s3/Été"; printf dd > "$H/s4/été"
cp -p -- "$H/s3/Été" "$H/t3/Été"; cp -p -- "$H/s4/été" "$H/t3/été"
printf ee > "$H/s5/x$NFC"; printf ff > "$H/s6/x$NFD"
cp -p -- "$H/s5/x$NFC" "$H/t4/x$NFC"; cp -p -- "$H/s6/x$NFD" "$H/t4/x$NFD"
printf 1 > "$H/s7/DIR/a"; printf 22 > "$H/s7/DIR/b"; printf 1 > "$H/s8/dir/a"; printf 22 > "$H/s8/dir/b"
cp -p -- "$H/s7/DIR/a" "$H/s7/DIR/b" "$H/t5/DIR/"; cp -p -- "$H/s8/dir/a" "$H/s8/dir/b" "$H/t5/dir/"
CU=0; if [[ $H/t3/Été -ef $H/t3/été ]]; then CU=1; fi
CN=0; if [[ $H/t4/x$NFC -ef $H/t4/x$NFD ]]; then CN=1; fi
CD=0; if [[ $H/t5/DIR -ef $H/t5/dir ]]; then CD=1; fi
mkdir -p -- "$H/s9"; printf zz > "$H/s9/mid"; cp -p -- "$H/s9/mid" "$H/t2/mid"
HL=0; if ln -- "$H/s/h" "$H/t/h" 2>/dev/null && [[ $H/s/h -ef $H/t/h ]]; then HL=1; fi
AL=0
if ln -s -- "$H/x" "$H/s/la" 2>/dev/null &&
    ln -s -- "$H/x" "$H/t/la" 2>/dev/null &&
    [[ -L $H/s/la && -L $H/t/la && $H/s/la -ef $H/t/la ]]; then AL=1; fi
JA=("$H/s/y0" "$H/s/y1") JB=("$H/t/y0" "$H/t/y1")
KA=("$H/s/d") KB=("$H/t/d")
CA=("$H/s1/README" "$H/s2/Readme") CB=("$H/t2/README" "$H/t2/Readme")
DA=("$H/s/y0" "$H/s/h") DB=("$H/s/y0" "$H/t/h")
EA=("$H/s/la") EB=("$H/t/la")
UA=("$H/s3/Été" "$H/s4/été") UB=("$H/t3/Été" "$H/t3/été")
NA=("$H/s5/x$NFC" "$H/s6/x$NFD") NB=("$H/t4/x$NFC" "$H/t4/x$NFD")
GA=("$H/s7/DIR" "$H/s8/dir") GB=("$H/t5/DIR" "$H/t5/dir")
C3A=("$H/s1/README" "$H/s9/mid" "$H/s2/Readme") C3B=("$H/t2/README" "$H/t2/mid" "$H/t2/Readme")
t_job
for m in J K C D E U N G C3; do ttreecmp.read "${m}A" "M${m}A"; ttreecmp.read "${m}B" "M${m}B"; done
fv.fm.jobEnd
P1_i=(0) P1_p=(.)
ttreecmp.compare MJA MJB P1; rc=$?; n=$REPLY
ok "H1 a: a late conflict (item 1 not in P, its target there before, the same size): kept=1, its source out of TTREECMP_FILES; item 0 placed whole: complete" \
    '[[ $rc == 0 && $n == 1 && "${TTREECMP_VERDICT[*]}" == " kept=1" && "${TTREECMP_FILES[*]}" == "$H/s/y0" ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_FILES [${TTREECMP_FILES[*]}]"
ttreecmp.why 1
ok "… ttreecmp.why: '1 in the copy not put there by this job'" '[[ $REPLY == "1 in the copy not put there by this job" ]]' "$REPLY"
w=''
for pp in 'b sub' 'a b sub' 'a b su' 'a b sub/c' ''; do
    P2_i=() P2_p=()
    for p in $pp; do P2_i+=(0) P2_p+=("$p"); done
    ttreecmp.compare MKA MKB P2; w+="${TTREECMP_VERDICT[0]}|"
done
ok "H1 b: a merge, the target's a there before (the same size) — placed b and sub: a kept (kept=1); a b sub: complete; a b su (a prefix that is not a folder): sub/c and sub/cd kept; a b sub/c: sub/cd kept (a path covers what is inside it, not a longer name); nothing placed: kept=4" \
    '[[ $w == "kept=1||kept=2|kept=1|kept=4|" ]]' "$w"
PD_i=(0 1) PD_p=(. .)
ttreecmp.compare MCA MCB PD; rc=$?
if (( CF )); then
    ok "H1 c: two items copied to README and Readme where the case is folded (one file): both alias, nothing in TTREECMP_FILES" '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == "alias alias" && ${#TTREECMP_FILES[@]} == 0 ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
    ttreecmp.why 1
    ok "… ttreecmp.why names the alias" '[[ $REPLY == *"its copy is the same file as another"* ]]' "$REPLY"
else
    ok "H1 c: README and Readme two files here (the case kept): complete, no alias" '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == " " && ${#TTREECMP_FILES[@]} == 2 ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
fi
# (H1': the compare in the C locale — no case folding there: the groups and
# -ef find them all the same)
w='' want=''
for m in C U N G; do
    LC_ALL=C ttreecmp.compare "M${m}A" "M${m}B" PD
    w+="$m:${TTREECMP_VERDICT[*]}|"
    f=CF; case $m in U) f=CU ;; N) f=CN ;; G) f=CD ;; esac
    if (( $f )); then want+="$m:alias alias|"; else want+="$m: |"; fi
done
ok "H1': under LC_ALL=C, README / Readme, Été / été, NFC / NFD é, DIR / dir (files then folders): alias where the file system made each pair one (here $CF$CU$CN$CD), else complete" '[[ $w == "$want" ]]' "[$w] want [$want]"
# (a group of three: the pair that is one file the first and the last)
P3_i=(0 1 2) P3_p=(. . .)
LC_ALL=C ttreecmp.compare MC3A MC3B P3
w=${TTREECMP_VERDICT[*]} want='  '
(( ! CF )) || want='alias  alias'
ok "… a group of three of one size (README, mid, Readme): every pair checked — the first and the last alias where folded, the middle complete" '[[ $w == "$want" ]]' "[$w] want [$want]"
# (-a MAX: the checks a compare makes at most; a group past them is alike)
PJ_i=(0 1) PJ_p=(. .)
ttreecmp.compare -a 0 MJA MJB PJ; w="${TTREECMP_VERDICT[*]}|"; ttreecmp.why 0; w+="$REPLY|${#TTREECMP_FILES[@]}|"
ttreecmp.compare -a 1 MJA MJB PJ; w+="${TTREECMP_VERDICT[*]}|"
ok "-a 0: a group (two files of one size) not checked — both alike (fail-safe), ttreecmp.why says so, TTREECMP_FILES empty; -a 1: its one check made, complete" '[[ $w == "alike alike|too many copies alike to check|0| |" ]]' "$w"
ttreecmp.compare -a -1 MJA MJB PJ; w="${TTREECMP_VERDICT[*]}|$REPLY|"; ttreecmp.compare MJA MJB PJ; w+="${TTREECMP_VERDICT[*]}|$REPLY"
ok "-a -1: nobody looks, no item is alike; without -a the default, enough for two" '[[ $w == " |2| |2" ]]' "$w"
# (P has to be said: `-` all of B placed by the job)
ttreecmp.compare MJA MJB -; w="$?${TTREECMP_VERDICT[*]}|$REPLY|${#TTREECMP_FILES[@]}"
ttreecmp.compare -a 0 MJA MJB -; w+="/$?${TTREECMP_VERDICT[*]}"
ttreecmp.compare MJA MJB; w+="/$?${#TTREECMP_VERDICT[@]}${#TTREECMP_FILES[@]}"
ttreecmp.compare MJA MJB ''; w+="/$?"
ttreecmp.compare MJA MJB - PJ; w+="/$?"
ok "P '-': every item placed whole; no P, an empty name, a word too many: rc 2, TTREECMP_VERDICT TTREECMP_FILES empty" '[[ $w == "0 |2|2/0alike alike/200/2/2" ]]' "$w"
w=''
for x in '' x 1x +1 01 -; do ttreecmp.compare -a "$x" MJA MJB PJ; w+=$?; done
ttreecmp.compare -a; w+=$?
ok "ttreecmp.compare -a without a number: rc 2" '[[ $w == 2222222 ]]' "$w"
ttreecmp.compare MDA MDB PD; rc=$?
if (( HL )); then
    ok "H1 d: the copy the source itself, the copy a hard link to the source: both alias" '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == "alias alias" && ${#TTREECMP_FILES[@]} == 0 ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
else
    ok "H1 d: the copy the source itself: alias (SKIP the hard link: ENV no ln here)" '[[ $rc == 0 && ${TTREECMP_VERDICT[0]} == alias* ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
fi
if (( AL )); then
    ttreecmp.compare MEA MEB P1; rc=$?
    ok "H1 e: a link copied as a link, both to the same file: not an alias (the link itself compared, never its target): complete" '[[ $rc == 0 && -z ${TTREECMP_VERDICT[0]} && "${TTREECMP_FILES[*]}" == "$H/s/la" ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_FILES [${TTREECMP_FILES[*]}]"
else
    kt_test_start "H1 e: a link copied as a link"; kt_test_pass "SKIP: ENV no symbolic links here"
fi
# (made by hand: sizes `?`, kinds `-`, flags; paths that are nowhere)
hand() { HA_r=(/kfm-no/a /kfm-no/b /kfm-no/c /kfm-no/d /kfm-no/e) HA_x=('' '' unreadable error '') HA_i=(0 1 2 3 4) HA_p=('' '' '' '' '') HA_k=(f - f f f) HA_z=('?' '' 1 1 1)
    HB_r=(/kfm-no/A1 /kfm-no/B1 /kfm-no/C1 /kfm-no/D1 /kfm-no/E1) HB_x=('' '' '' '' error) HB_i=(0 1 2 3 4) HB_p=('' '' '' '' '') HB_k=(f - f f f) HB_z=('?' '' 1 1 1)
    HP_i=(0 1 2 3 4) HP_p=(. . . . .); }
hand
ttreecmp.compare HA HB HP; rc=$?
ok "never equal: a size ? on both sides, a kind - on both; the source's flags and the copy's (copy-…) keep their items; TTREECMP_FILES empty" \
    '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == "size=1 kind=1 unreadable error copy-error" && ${#TTREECMP_FILES[@]} == 0 ]]' "rc $rc TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_FILES [${TTREECMP_FILES[*]-}]"
hand
HB_r=(/A /B /C /D)
ttreecmp.compare HA HB HP; r=$?
hand
ttreecmp.compare HA __tc_x HP; r+=$?
ttreecmp.compare '' HB HP; r+=$?
ttreecmp.compare HA HB 1x; r+=$?
ok "ttreecmp.compare refuses: item counts that differ, a bad name, a bad P name (rc 2), TTREECMP_VERDICT TTREECMP_FILES TTREECMP_FOLDERS empty" '[[ $r == 2222 && ${#TTREECMP_VERDICT[@]} == 0 && ${#TTREECMP_FILES[@]} == 0 ]]' "$r"
# (M-a: a P that is not whole and dense, or one with a bad entry: rc 2 — never
# read as more than it says)
qp() { ttreecmp.compare HA HB Q; r+=$?; }
hand
r=''
Q_i=(0 1) Q_p=(.); qp
Q_i=(0) Q_p=(. .); qp
Q_i=([1]=0) Q_p=([1]=.); qp
Q_i=(0 1) Q_p=([0]=. [2]=.); qp
Q_i=(5) Q_p=(.); qp
Q_i=(00) Q_p=(.); qp
Q_i=(-1) Q_p=(.); qp
for p in '' /a a/ a//b ./a a/.. .. a/./b; do Q_i=(0) Q_p=("$p"); qp; done
n=${#TTREECMP_VERDICT[@]}
Q_i=(0 1) Q_p=(. a/b); ttreecmp.compare HA HB Q; r+=$?
ok "a bad P: rc 2, TTREECMP_VERDICT empty — P_i and P_p of other lengths, either sparse, an item number out of range or not plain (00, -1), a path empty, with a / at an end, //, a . or .. part; a P in normal form: rc 0" '[[ $r == 2222222222222220 && $n == 0 ]]' "$r"
# (M3: a big compare in a job is a work batch: cancel between its parts)
big() {
    local i
    BA_r=(/kfm-no/a) BA_x=('') BA_i=() BA_p=() BA_k=() BA_z=()
    for (( i = 0; i < 5000; i++ )); do BA_i[i]=0 BA_p[i]=f$i BA_k[i]=f BA_z[i]=1; done
    BB_r=(/kfm-no/b) BB_x=('') BB_i=("${BA_i[@]}") BB_p=("${BA_p[@]}") BB_k=("${BA_k[@]}") BB_z=("${BA_z[@]}")
    BP_i=(0) BP_p=(.)
}
big
t_clean
t_job
TICK='if [[ ${__TJ_JOB[q]-} == 3 ]]; then QS+="${__TJ_JOB[wn]}/${__TJ_JOB[wm]} "; tjob.cancel; fi'
QS=''
ttreecmp.compare BA BB BP; rc=$?
TICK=''
ok "… in a job: a work batch (__TJ_Q 3), polled in parts (its progress n of N), cancel between them: rc 1, TTREECMP_VERDICT TTREECMP_FILES empty, the staging folder gone" \
    '[[ $rc == 1 && $QS =~ ^([0-9]+)/([0-9]+)\ $ ]] && (( BASH_REMATCH[1] > 0 && BASH_REMATCH[1] < BASH_REMATCH[2] )) && [[ ${#TTREECMP_VERDICT[@]} == 0 && ${#TTREECMP_FILES[@]} == 0 && ! -e $S && -z ${__TJ_JOB[wk]} ]]' "rc $rc QS [$QS] TTREECMP_VERDICT ${#TTREECMP_VERDICT[@]} TTREECMP_FILES ${#TTREECMP_FILES[@]}"
fv.fm.jobEnd
unset BA_i BA_p BA_k BA_z BB_i BB_p BB_k BB_z

kt_test_section "022: the error list"
fv.fm.errNew
TJOB_LINES=("cp: cannot open '/x/b.txt2' for reading: Gone" "cp: cannot open '/x/b.txt' for reading: Permission denied" "cp: /x/n?l: Is a directory" "mv: cannot move '/x/q' to '/t/q': Busy")
fv.fm.errAdd /x/b.txt 'kfm says'
fv.fm.errAdd /x/b.tx
fv.fm.errAdd $'/x/n\nl' nl
fv.fm.errAdd /x/q
fv.fm.errAdd /x/none 'no line'
ok "errAdd: the tool message of the line that names the path (not a longer name's; the LF matched as TJOB_LINES keeps it, ?), kfm's text kept beside it" \
    '[[ "${__FV_FM_ET[*]}" == "Permission denied  Is a directory Busy " && "${__FV_FM_EM[*]}" == "kfm says  nl  no line" && ${__FV_FM_EP[2]} == $'"'"'/x/n\nl'"'"' ]]' "ET [${__FV_FM_ET[*]}] EM [${__FV_FM_EM[*]}]"
fv.fm.errRetry nosuchfunction a; rc=$?
fv.fm.errRetry; rc2=$?
ok "errRetry of something that is not a function: rc 2, no hook" '[[ $rc == 2 && $rc2 == 2 && ${#__FV_FM_EH[@]} == 0 ]]'
nv=${#__FV_VW_LIVE[@]}
fv.fm.errEnd Copied 10 2>"$R/ee"; rc=$?
ok "errEnd without a live application: rc 0, no dialog (no view made, nothing on stderr), the list kept" '[[ $rc == 0 && ${#__FV_FM_EP[@]} == 5 && ${#__FV_VW_LIVE[@]} == "$nv" && ! -s $R/ee ]]' "rc $rc views ${#__FV_VW_LIVE[@]}/$nv stderr [$(< "$R/ee")]"
fv.fm.errNew
ok "errNew: the list and the hook emptied" '[[ ${#__FV_FM_EP[@]}${#__FV_FM_EM[@]}${#__FV_FM_ET[@]}${#__FV_FM_EH[@]} == 0000 ]]'
# (M4: one row a path; the index grows with TJOB_LINES, a new TJOB_LINES starts it over)
TJOB_LINES=("cp: cannot stat '/x/a': Gone")
fv.fm.errAdd /x/a one
fv.fm.errAdd /x/c
fv.fm.errAdd /x/a two
fv.fm.errAdd /x/a one
TJOB_LINES+=("rm: cannot remove '/x/c': Busy")
fv.fm.errAdd /x/c three
fv.fm.errAdd /x/a
TJOB_LINES=("other: line")
fv.fm.errAdd /x/c
ok "errAdd of a path listed already: its row (EM joined by '; ', the same text once; ET the first message found — a TJOB_LINES line added since —, kept by a later call with none)" \
    '[[ "${__FV_FM_EP[*]}" == "/x/a /x/c" && ${__FV_FM_EM[0]} == "one; two" && ${__FV_FM_EM[1]} == three && "${__FV_FM_ET[*]}" == "Gone Busy" ]]' "EP [${__FV_FM_EP[*]}] EM [${__FV_FM_EM[*]}] ET [${__FV_FM_ET[*]}]"
fv.fm.errNew
TJOB_LINES=("mv: cannot move '/x/a' to '/t/a': Full")
fv.fm.errAdd /x/a
fv.fm.errAdd /t/a
ok "… a new job's TJOB_LINES (its lines not the ones indexed): indexed again" '[[ "${__FV_FM_ET[*]}" == "Full Full" ]]' "ET [${__FV_FM_ET[*]}]"
fv.fm.errNew
fv.fm.jobEnd >/dev/null 2>&1 || :
TJOB_LINES=("cp: cannot stat '/x/q': E")
fv.fm.errAdd /x/q
a="$__FV_FM_EXN ${#__FV_FM_EX[@]}"
fv.fm.jobNew Verify; b="$__FV_FM_EXN ${#__FV_FM_EX[@]}"; fv.fm.jobEnd
ok "jobNew empties errAdd's TJOB_LINES index" '[[ $a != "0 0" && $b == "0 0" ]]' "[$a] [$b]"
fv.fm.errNew
# fe A1 A2 LIST — the fake engine: its call into R/fe.N (N, A1, A2, EIN, the
# items), the items with `bad` in them failed again, its hook again, its errEnd
FE_N=0
fe() {
    local -n fe_it=$3
    local p
    FE_N=$(( FE_N + 1 ))
    printf '%s\0' "$FE_N" "$1" "$2" "$__FV_FM_EIN" "${fe_it[@]}" > "$R/fe.$FE_N"
    fv.fm.errNew
    fv.fm.errRetry fe "$1" "$2"
    for p in "${fe_it[@]}"; do if [[ $p == *bad* ]]; then fv.fm.errAdd "$p" "still bad"; fi; done
    fv.fm.errEnd Copied "${#fe_it[@]}"
    printf '%s' "$?" > "$R/fe.$FE_N.rc"
}
t_clean
fv.fm.errNew
fv.fm.errRetry fe 'answer one' 'over write'
fv.fm.errAdd "$T/ok1" x
fv.fm.errAdd "$T/bad 2" y
fv.fm._eretry; rc=$?
FR=(); mapfile -d '' -t FR < "$R/fe.1" 2>/dev/null
ok "_eretry: the hook called once with its answers and the failed items (in order), EIN 1 meanwhile and 0 after; its own errEnd returned at once (0); the new list its own" \
    '[[ $rc == 0 && $FE_N == 1 && "${FR[*]}" == "1 answer one over write 1 $T/ok1 $T/bad 2" && $(< "$R/fe.1.rc") == 0 && $__FV_FM_EIN == 0 && "${__FV_FM_EP[*]}" == "$T/bad 2" && "${__FV_FM_EH[*]}" == "fe answer one over write" ]]' "rc $rc N $FE_N [${FR[*]-}] EP [${__FV_FM_EP[*]}]"
fv.fm.errNew
fv.fm._eretry; rc=$?
ok "_eretry with no hook: rc 1, nothing called" '[[ $rc == 1 && $FE_N == 1 ]]'
FE_N=0
fv.fm.errNew
fv.fm.errRetry fe a b
fv.fm.errAdd "$T/ok1" x
fv.fm.errAdd "$T/bad 2" y
fv.fm.errAdd "$T/ok1" z
fv.fm._eretry; rc=$?
FR=(); mapfile -d '' -t FR < "$R/fe.1" 2>/dev/null
ok "_eretry of a path added twice: the hook gets it once" '[[ $rc == 0 && "${FR[*]}" == "1 a b 1 $T/ok1 $T/bad 2" ]]' "rc $rc [${FR[*]-}]"
# (L5: a hook that fails and lists nothing: the list as it was)
fz() { FE_N=$(( FE_N + 1 )); return 1; }
FE_N=0
fv.fm.errNew
fv.fm.errRetry fz q
TJOB_LINES=("cp: cannot open '/x/a' for reading: Denied")
fv.fm.errAdd /x/a m
fv.fm.errAdd /x/b
fv.fm._eretry; rc=$?
fv.fm.errAdd /x/a n
ok "_eretry with a hook that fails (rc 1) and lists nothing: the list, its messages and the hook as they were (a path's row found again)" \
    '[[ $rc == 0 && $FE_N == 1 && "${__FV_FM_EP[*]}" == "/x/a /x/b" && "${__FV_FM_EM[*]}" == "m; n " && ${__FV_FM_ET[0]} == Denied && "${__FV_FM_EH[*]}" == "fz q" ]]' "rc $rc N $FE_N EP [${__FV_FM_EP[*]}] EM [${__FV_FM_EM[*]}] EH [${__FV_FM_EH[*]}]"
fv.fm.errNew
# (a hook that lists some and fails: the rest come back; one that returns 0:
# its list is the truth)
fh() { FE_N=$(( FE_N + 1 )); fv.fm.errNew; fv.fm.errAdd /x/b again; return 1; }
FE_N=0
fv.fm.errRetry fh
fv.fm.errAdd /x/a m; fv.fm.errAdd /x/b n; fv.fm.errAdd /x/c
fv.fm._eretry; rc=$?
ok "_eretry with a hook that lists one and fails: its row, then every path it did not list (their texts kept), its hook kept" \
    '[[ $rc == 0 && $FE_N == 1 && "${__FV_FM_EP[*]}" == "/x/b /x/a /x/c" && "${__FV_FM_EM[*]}" == "again m " && "${__FV_FM_EH[*]}" == fh ]]' "rc $rc EP [${__FV_FM_EP[*]}] EM [${__FV_FM_EM[*]}] EH [${__FV_FM_EH[*]}]"
fg() { FE_N=$(( FE_N + 1 )); return 0; }
fv.fm.errNew; fv.fm.errRetry fg; fv.fm.errAdd /x/a m; fv.fm._eretry
ok "… a hook that returns 0 and lists nothing (it ran every item): the list empty" '[[ ${#__FV_FM_EP[@]} == 0 && $FE_N == 2 ]]' "EP [${__FV_FM_EP[*]}]"
fv.fm.errNew

kt_test_section "022: TFmErrors in kfm (fm_run, the scripted terminal)"
# terr — the F12 hook: ROUND1 eval'd (errNew, the hook, errAdd…), then errEnd VERB TOTAL
ROUND1=''
terr() { FE_N=0; eval "$ROUND1"; fv.fm.errEnd Copied "${ETOT:-120}"; printf '%s' "$?|$FE_N" > "$R/terr"; }
HK[kbF12]=terr
# esnap — the dialog as it waits: its summary, its rows, its buttons, the
# list's focus, the frames so far — appended to R/esnap.N; its width,
# column, height and row in R/ew.N
ES=0
esnap() {
    local d=${FV_DESKTOP}__fvfmerr
    ES=$(( ES + 1 ))
    local -n sd=${d}__fvsum_data ld=${d}__fvlist_data
    printf '%s\0' "${sd[Text]-}" "${ld[Focused]-}" "${__FV_VW_LIVE[${d}__fvretry]:+retry}" "${__FV_VW_LIVE[${d}__fvlistbar]:+bar}" "${__FMFV_err[@]}" > "$R/esnap.$ES"
    local -n dd=${d}_data
    printf '%s %s %s %s' "${dd[SizeX]-}" "${dd[OriginX]-}" "${dd[SizeY]-}" "${dd[OriginY]-}" > "$R/ew.$ES"
    cp -- "$FVW_TMP/fm.out" "$R/frames.$ES" 2>/dev/null
}
# etui EVENT… — fm_run on T with F12 first (ESIZE: --fv-size ESIZE); TE the hook's result
etui() {
    ES=0
    rm -f -- "$R"/esnap.* "$R"/ew.* "$R"/frames.* "$R"/fe.* "$R/terr"
    fva_events 'key kbF12' "$@"
    fm_run HOME=/nonexistent -- ${ESIZE:+--fv-size "$ESIZE"} "$T" "$T"
    fva_noevents
    __FV_VW_EOF=0
    TE=''; [[ -f $R/terr ]] && TE=$(< "$R/terr")
}
# getsnap N — SN = esnap N's fields
getsnap() { SN=(); mapfile -d '' -t SN < "$R/esnap.$1" 2>/dev/null || :; }
# boxrow N TEXT — rc 0: a row of frames N's screen holds TEXT
boxrow() { local y; fm_screen "$R/frames.$1" 80 24; for (( y = 0; y < 24; y++ )); do if [[ ${FM_ROW[y]} == *"$2"* ]]; then return 0; fi; done; return 1; }
ROUND1='fv.fm.errNew; fv.fm.errRetry fe A1 A2
TJOB_LINES=("cp: cannot open '"'"'$T/b.txt'"'"' for reading: Permission denied")
fv.fm.errAdd "$T/b.txt" "not copied"
fv.fm.errAdd "$T/bad"$'"'"'\e[31mred'"'"' "1 missing in the copy"
fv.fm.errAdd "$T/ok3"'
etui 'run esnap' 'key kbAltR r' 'run esnap' 'key kbEnter'
getsnap 1; S1=("${SN[@]}")
getsnap 2; S2=("${SN[@]}")
ok "the dialog: 'Copied 117 of 120; 3 failed', rows 'name — message' (the tool's message first, else kfm's), the list focused (row 0), [Retry failed] there; 64 wide, 3 + 8 high, centred" \
    '[[ ${S1[0]-} == "Copied 117 of 120; 3 failed" && ${S1[1]-} == 0 && ${S1[2]-} == retry && -z ${S1[3]-} && ${S1[4]-} == "b.txt — Permission denied" && ${S1[5]-} == "bad?[31mred — 1 missing in the copy" && ${S1[6]-} == "ok3 — failed" ]] && [[ $(< "$R/ew.1") == "64 8 11 5" ]]' "snap1 [${S1[*]-}] rc $FM_RC err [$FM_ERR] width/column/height/row [$(< "$R/ew.1")]"
ok "… drawn: the title, the summary and a row on the screen; the ESC of a name never reaches it (?)" \
    'boxrow 1 "Copied 117 of 120; 3 failed" && boxrow 1 "b.txt — Permission denied" && boxrow 1 "bad?[31mred" && boxrow 1 "Retry failed" && boxrow 1 "Close" && [[ $FM_FRAMES != *$'"'"'\e[31mred'"'"'* ]]'
FR=(); mapfile -d '' -t FR < "$R/fe.1" 2>/dev/null
ok "Alt+R: the hook once, with its answers and the 3 failed items; the dialog again with the whole operation's counts (Copied 119 of 120; 1 failed); Enter closes it (Close the default): errEnd rc 0" \
    '[[ "${FR[*]-}" == "1 A1 A2 1 $T/b.txt $T/bad"$'"'"'\e[31mred'"'"'" $T/ok3" && ${S2[0]-} == "Copied 119 of 120; 1 failed" && ${S2[4]-} == "bad?[31mred — still bad" && ${#S2[@]} == 5 && $TE == "0|1" && ! -e $R/esnap.3 ]]' \
    "fe [${FR[*]-}] snap2 [${S2[*]-}] TE [$TE]"
# (L8: a desktop smaller than the dialog: it fits, at 0 0)
ESIZE=40x8
etui 'run esnap' 'key kbEnter'
ESIZE=''
getsnap 1
ok "a 40x8 screen (a desktop 40x6): the dialog 40 wide, 6 high, at column 0 row 0; Enter closes it" '[[ $(< "$R/ew.1") == "40 0 6 0" && ${SN[0]-} == "Copied 117 of 120; 3 failed" && $TE == "0|0" ]]' "[$(< "$R/ew.1")] snap [${SN[*]-}] TE [$TE] rc $FM_RC err [$FM_ERR]"
for k in kbEsc kbCtrlC kbEnter; do
    etui "key $k" 'run esnap'
    ok "$k closes it: no retry, errEnd rc 0, the dialog gone before the next event" '[[ $TE == "0|0" && ! -e $R/fe.1 ]] && getsnap 1 && [[ -z ${SN[0]-} ]]' "TE [$TE] snap [${SN[*]-}]"
done
# (a message longer than the 64 of the box: wider, 100 at most and never the
# screen's last four columns)
ROUND1='fv.fm.errNew; fv.fm.errAdd "$T/words.txt" "refused: the target folder is outside the jail (KFM_JAIL)"'
etui 'run esnap' 'key kbEnter'
getsnap 1
ok "a long message: the box as wide as it needs (74 of 80), the row whole" \
    '[[ $(< "$R/ew.1") == "74 3 "* && ${SN[4]-} == "words.txt — refused: the target folder is outside the jail (KFM_JAIL)" ]] && boxrow 1 "outside the jail (KFM_JAIL)"' "[$(< "$R/ew.1")] snap [${SN[*]-}]"
printf -v x '%0150d' 0
ROUND1="fv.fm.errNew; fv.fm.errAdd \"\$T/f1\" $x"
w=''
for ESIZE in 80x24 200x50; do etui 'run esnap' 'key kbEnter'; w+="$(< "$R/ew.1"),"; done
ESIZE=''
ok "… longer than the screen: 76 of 80 columns; 100 of 200" '[[ $w == "76 2 "*",100 50 "*"," ]]' "[$w]"
ROUND1='fv.fm.errNew
fv.fm.errAdd "$T/f1" $'"'"'cut\e[1m'"'"'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'
etui 'run esnap' 'key kbAltR r' 'run esnap' 'key kbEnter'
getsnap 1
ok "no hook: no [Retry failed] (Alt+R does nothing), Enter closes" '[[ ${SN[0]-} == "Copied 119 of 120; 1 failed" && -z ${SN[2]-} && $TE == "0|0" && ! -e $R/fe.1 ]] && ! boxrow 1 Retry' "snap [${SN[*]-}] TE [$TE]"
ok "… kfm's text through the sanitizer too: its ESC a ?, cut to the row" '[[ ${SN[4]-} == "f1 — cut?[1mxxx"* && ${SN[4]} != *$'"'"'\e'"'"'* ]] && (( ${#SN[4]} < 75 ))' "row [${SN[4]-}] ${#SN[4]}"
ROUND1='fv.fm.errNew; fv.fm.errRetry fe A1 A2; for (( i = 0; i < 25; i++ )); do fv.fm.errAdd "$T/item$i" "reason $i"; done'
ETOT=25
etui 'run esnap' 'key kbDown' 'key kbDown' 'run esnap' 'key kbEnter'
ETOT=''
getsnap 1; S1=("${SN[@]}")
getsnap 2
ok "25 errors: 'Copied 0 of 25; 25 failed', 25 rows, a scroll bar, Down moves the list's focus (the list has it)" \
    '[[ ${S1[0]-} == "Copied 0 of 25; 25 failed" && ${S1[3]-} == bar && ${#S1[@]} == 29 && ${S1[28]-} == "item24 — reason 24" && ${SN[1]-} == 2 && $TE == "0|0" ]]' "snap1 [${S1[*]:0:5}] focus [${SN[1]-}] TE [$TE]"
# the manifest's rows in the progress box
eval "t_js_$(declare -f fv.fm._jset)"
fv.fm._jset() { printf '%s\0' "$1$2" >> "$R/jset.log"; t_js_fv.fm._jset "$@"; }
tman() { fv.fm.jobNew Verify; fv.fm.jobStage "$T"; ttreecmp.read IS MA; printf '%s' "$?|${MA_x[*]}" > "$R/tman"; fv.fm.jobEnd; }
HK[kbF12]=tman
rm -f -- "$R/jset.log" "$R/tman"
fva_events 'key kbF12'
fm_run HOME=/nonexistent -- "$T" "$T"
fva_noevents
__FV_VW_EOF=0
JS=(); mapfile -d '' -t JS < "$R/jset.log" 2>/dev/null
y=''; [[ -f $R/tman ]] && y=$(< "$R/tman")
ok "a manifest in the box: rc 0, its rows 'Verifying…' and 'n of N' (the items, then the files where stat runs)" '[[ $y == "0|  gone" ]] && inarr JS "0Verifying…" && inpat JS "1* of *"' "[$y] rows [${JS[*]-}]"
eval "$(declare -f t_js_fv.fm._jset | sed '1s/t_js_//')"
HK[kbF12]=''

kt_test_section "022: the end"
t_stages
ok "no staging folder left in T; nothing outside the jail touched" '[[ -z $REPLY ]] && fmt_tree_diff "$TMP/canary" FMT_OUTSIDE_BEFORE' "[$REPLY] $FMT_DIFF"
t_clean
t_reap

kt_test_log "022_Verify.sh completed"
