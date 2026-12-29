#!/usr/bin/env bash
# tc_testlib.sh - what the ttreecmp test files 010_ and later share. Not a test file (the ktests
# runner picks up NNN_*.sh only). The fixture folder, the job, the clean-up and the checks of what
# a test leaves behind are kcl/tjob/tests/tj_testlib.sh's (tj_init, tj_new, tj_stage, tj_end, TICK,
# ok, T O R TMP …); no fv.* unit is loaded.
# FM_TTREECMP_FILE=FILE (the mutant harness, fv.fm/tests/mutants.sh): that copy of the unit,
# loaded whole. FM_FIRSTFAIL=1: the first failed test ends the file (rc 1).
#
#   tc_init "$0" "$@"   tj_init, the odd names (ODD), the probe of this host's find (JPF0)
#   tc_clean            t_clean, and the unit's and the splitter's knobs back (__TC_JPV as probed here:
#                       no fake find meets the unit's probe; __TC_JSF probed again)
#   t_job               a job with a staging folder in T: S its path
#   tc_tree ROOT SPEC…  a fixture tree below TMP: f:P[=TEXT] d:P size:P=N p:P (a FIFO) l:P->TARGET
#                       (native links, else the runtime's own); rc 3: a FIFO or a link that cannot be made
#   tc_odd DIR          an empty file per odd name this file system keeps: ODD
#   tc_read ITEMS M     ttreecmp.read, repeated when bash lost a status
#   mset, expect, sdiff, bottomup, inarr, inpat: below
#   FB, SB              folders with a fake find and a fake stat, to go first on PATH

export TJ_SUITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$TJ_SUITE_DIR/../../tjob/tests/tj_testlib.sh"
TC_UNIT=${FM_TTREECMP_FILE:-"$(cd "$TJ_SUITE_DIR/.." && pwd)/ttreecmp.sh"}
# (sourced here, outside every function: it declares its globals)
source "$TC_UNIT" || exit 1

tc_init() {
    local v='' w=''
    tj_init "$@"
    RFIND=$(type -P find) RSTAT=$(type -P stat)
    tc_fakes
    # (JPF0: this find's -printf writes the unit's format: tried on a file of 4 bytes, its record
    # NUL-ended and alone - FreeBSD's find ends the format at `\0`: its records have no NUL)
    JPF0=0
    printf kfmx > "$TMP/fp.probe"
    if "$RFIND" -P "$TMP/fp.probe" -printf '%y%s %p\0' > "$TMP/fp.out" 2>/dev/null && { IFS= read -r -d '' v && ! IFS= read -r -d '' w; } < "$TMP/fp.out" && [[ $v == "f4 $TMP/fp.probe" && -z $w ]]; then JPF0=1; fi
}
tc_clean() { t_clean; __TC_JPV=$JPF0 __TC_JSF='' __TJ_MB=65536 __TJ_MN=200; }
t_job() { tj_new || return 1; tj_stage "$T" || return 1; S=$REPLY; }
# tc_read ITEMS M - ttreecmp.read in the open job; in a new one, up to 3 times, when bash lost the
# status of a batch (254: tjob's README, "A lost status"): a test counts batches and flags
tc_read() {
    local i r=0
    for i in 1 2 3; do
        r=0
        ttreecmp.read "$@" || r=$?
        if (( i == 3 )) || [[ " ${TJOB_STATUS[*]-} " != *' 254 '* ]]; then return "$r"; fi
        tj_end; t_job
    done
}

# ---- trees ------------------------------------------------------------------------
tc_tree() {
    local root=$1 s k p v rc=0
    tj_under "$root" || { echo "tc_tree: $root" >&2; return 2; }
    shift
    mkdir -p -- "$root" || return 1
    for s; do
        k=${s%%:*} p=${s#*:} v=''
        case $k in f|size) if [[ $p == *=* ]]; then v=${p#*=} p=${p%%=*}; fi ;; l) v=${p#*->} p=${p%%->*} ;; esac
        if [[ $p == */* ]]; then mkdir -p -- "$root/${p%/*}" || return 1; fi
        case $k in
            f) printf '%s' "$v" > "$root/$p" || return 1 ;;
            size) printf '%*s' "$v" '' > "$root/$p" || return 1 ;;
            d) mkdir -p -- "$root/$p" || return 1 ;;
            p) if ! mkfifo -- "$root/$p" 2>/dev/null || [[ ! -p $root/$p ]]; then rm -f -- "$root/$p"; rc=3; fi ;;
            l) tc_link "$v" "$root/$p" || rc=3 ;;
        esac
    done
    return $rc
}
# tc_link TARGET LINK - native, else the runtime's own; LNKN 0 once one was not native
LNKN=1
tc_link() {
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$1" "$2" 2>/dev/null && [[ -L $2 ]]; then return 0; fi
    if [[ -e $2 && ! -L $2 ]]; then rm -rf -- "$2"; fi
    if env -u MSYS -u CYGWIN ln -s -- "$1" "$2" 2>/dev/null && [[ -L $2 ]]; then LNKN=0; return 0; fi
    if [[ -e $2 && ! -L $2 ]]; then rm -rf -- "$2"; fi
    return 1
}
ODD=()
tc_odd() {
    local n
    local -A have=()
    mkdir -p -- "$1"
    ODD=()
    for n in 'with space' '-leading dash' $'new\nline' $'tab\there' $'esc\e[31mseq' 'glob*?[x]' '*' '[' ']' '@' '$(touch pwned)' '`x`' \
        'a]=1' $'cr\r' $'cr\rin' '$x' "q'q" 'd"d' 'b\s' $'\xc3\xbcn\xc3\xaf-\xe6\x97\xa5' $'bad\xffbyte'; do
        { printf x > "$1/$n"; } 2>/dev/null || continue
        tj_gl
        have=(); for e in "$1"/*; do have[k${e##*/}]=1; done
        tj_gl_off
        if [[ -n ${have[k$n]+x} ]]; then ODD+=("$n"); else rm -f -- "$1/$n"; fi
    done
}
# tc_walk DIR REL - TC_K[path below the item] = its kind, by bash's own glob
declare -A TC_K=()
tc_walk() {
    local e k
    for e in "$1"/*; do
        if [[ -L $e ]]; then k=l; elif [[ -d $e ]]; then k=d; elif [[ -f $e ]]; then k=f; elif [[ -p $e ]]; then k=p; else k=o; fi
        TC_K[$2${e##*/}]=$k
        if [[ $k == d ]]; then tc_walk "$e" "$2${e##*/}/"; fi
    done
}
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
# bash's own glob of each item (tc_walk: links never followed; a FIFO p)
# and `wc -c` per file, in mset's form; both in the C locale, as the job's tools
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
            TC_K=()
            tj_gl; tc_walk "$p" ''; tj_gl_off
            for r in "${!TC_K[@]}"; do
                kd=${TC_K[$r]} s=''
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

# tc_fixture - SRC, the tree the manifests are read of, IS its items (one of them not there): files, a
# file of 70000 bytes, folders, an empty one, links (LNK 1), a FIFO (FIFO 1), odd names (d/odd: ODD),
# and paths with an LF made to fake records (NLOK 1; NLN what to say of it)
tc_fixture() {
local n
SRC=$T/src DST=$T/dst
tc_tree "$SRC" f:d/a=abc size:d/big=70000 d:d/sub f:d/sub/b=12345 d:d/empty f:'d/- lead'=x 'f:d/sp ace=yy' f:top=top
# (links: native ones, else the runtime's own — Cygwin's — where native
# ones cannot be made; LNKN 1: native, copied under nativestrict)
LNK=1
if ! tc_tree "$SRC" 'l:d/lnk->a' 'l:d/sub/up->../a' 'l:d/dl->sub'; then LNK=0; rm -rf -- "$SRC/d/lnk" "$SRC/d/sub/up" "$SRC/d/dl"; fi
FIFO=1
tc_tree "$SRC" p:d/fifo || FIFO=0
tc_odd "$SRC/d/odd"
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
IS=("$SRC/d" "$SRC/top" "$SRC/missing")
}

# ---- the fake tools -----------------------------------------------------------------
tc_fakes() {
# find (in FB): the real find with the arguments; FEXIT=N: then exit N when
# FFAIL is empty or one argument is FFAIL; FSLEEP=FILE: its pid there, then
# a 60 s sleep (the nonce in its environment), nothing found; VANISH=PATH:
# PATH removed first (an item gone between the unit's -e and find's walk). The
# batch's own output file is find's last path (the unit's end mark): FJUNK=PATH
# (-printf only): junk records around the real ones, before them `f1x2 PATH`
# (a size not digits), after them `f7 /tc-nowhere/x` (no item's path) and
# `f1 LASTx` (a path that only begins like the last item's), the last
# item's own record again, then the end mark's; FTRUNC=1: after
# the real records a last one cut (`f3 LAST/partial`, no NUL), no end mark;
# FBIG=N: after the real records N more, files in the last item; FPBAD=1: a
# find that takes -printf but not the unit's format: `-printf FMT` runs as
# -print0; FPNUL=1: FreeBSD's find, whose format ends at `\0` (a C string):
# `-printf FMT` runs with FMT cut there, records with no NUL; FDUP=PATH: after the real
# records one more of PATH (a folder that changed under find); FPRE=PATH: one of PATH before
# the real ones; FONCE=FILE: FEXIT only
# the first time (FILE made then)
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
if [[ -n ${FJUNK-}${FTRUNC-}${FBIG-}${FDUP-}${FPRE-} ]]; then
    a=("$@")
    for (( i = 1; i < ${#a[@]}; i++ )); do if [[ ${a[i]} == -* ]]; then break; fi; done
    f=("${a[@]:i}")
    if [[ -n ${FPRE-} ]]; then if [[ ${f[0]} == -printf ]]; then printf 'f1 %s\0' "$FPRE"; else printf '%s\0' "$FPRE"; fi; fi
    if [[ -n ${FJUNK-} ]]; then printf 'f1x2 %s\0' "$FJUNK"; fi
    "$RFIND" "${a[@]:0:i-1}" "${f[@]}"; r=$?
    for (( j = 0; j < ${FBIG:-0}; j++ )); do printf 'f1 %s/big%s\0' "${a[i-2]}" "$j"; done
    if [[ -n ${FJUNK-} ]]; then printf 'f7 /tc-nowhere/x\0f1 %sx\0d0 %s\0' "${a[i-2]}" "${a[i-2]}"; fi
    if [[ -n ${FDUP-} ]]; then if [[ ${f[0]} == -printf ]]; then printf 'f1 %s\0' "$FDUP"; else printf '%s\0' "$FDUP"; fi; fi
    if [[ -n ${FTRUNC-} ]]; then printf 'f3 %s/partial' "${a[i-2]}"; exit "$r"; fi
    "$RFIND" -P "${a[i-1]}" "${f[@]}"
    exit "$r"
fi
"$RFIND" "$@"; r=$?
if [[ -n ${FEXIT-} && ! ( -n ${FONCE-} && -e ${FONCE-} ) ]]; then
    if [[ -n ${FONCE-} ]]; then : > "$FONCE"; fi
    if [[ -z ${FFAIL-} ]]; then exit "$FEXIT"; fi
    for a; do if [ "$a" = "$FFAIL" ]; then exit "$FEXIT"; fi; done
fi
exit "$r"
EOF
} > "$FB/find" && chmod +x "$FB/find" || exit 1
# stat (in SB): SMODE gnu-cr (each line ends in a CR), gnu-empty (the first line empty), gnu-254 (all
# lines, status 254 the first time: SONCE made then), gnu-drop (the real stat's output less its last line, rc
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
    gnu-cr) printf '%s\r\n' "${l[@]}"; exit 0 ;;
    gnu-empty) l[0]=''; printf '%s\n' "${l[@]}"; exit 0 ;;
    gnu-254) printf '%s\n' "${l[@]}"; if [[ -e $SONCE ]]; then exit 0; fi; : > "$SONCE"; exit 254 ;;
esac
printf '%s\n' "${l[@]}"; exit "$r"
EOF
} > "$SB/stat" && chmod +x "$SB/stat" || exit 1
}

# ---- a call, its status and what it leaves alone ----------------------------------------
# row RC RESULT CALL... - the call made with a word in RESULT and one in REPLY: its status, what
# RESULT is then (`=` as it was; else the text), REPLY as it was, no output. What is not so goes to
# `bad`; NOW the call while it runs (an error in an arithmetic expansion, a write to a readonly
# variable unwind to the top level, past this function)
bad='' NOW=''
row() {
    local want_rc=$1 want=$2 rc=0
    shift 2
    RESULT='r before' REPLY='p before' NOW=${NOW:-$*}
    "$@" > "$TMP/row.out" 2>&1 || rc=$?
    if [[ $NOW == "$*" ]]; then NOW=''; fi
    if [ "$want" = = ]; then want='r before'; fi
    if [[ $rc != "$want_rc" ]]; then bad+=" {$*: rc $rc, not $want_rc}"; fi
    if [[ $RESULT != "$want" ]]; then bad+=" {$*: RESULT [$RESULT], not [$want]}"; fi
    if [[ $REPLY != 'p before' ]]; then bad+=" {$*: REPLY [$REPLY], not kept}"; fi
    if [[ -s $TMP/row.out ]]; then bad+=" {$*: printed [$(<"$TMP/row.out")]}"; fi
}
# empty M... - each of these manifests is six empty indexed arrays
empty() {
    local m k v
    for m; do for k in r x i p k z; do v=$(declare -p "${m}_$k" 2>&1); if [[ $v != "declare -a"*"=()" ]]; then bad+=" {${m}_$k is [$v]}"; fi; done; done
}
# nothing - the last compare has no answers
nothing() {
    if (( ${#TTREECMP_VERDICT[@]} + ${#TTREECMP_EXTRA[@]} + ${#TTREECMP_FILES[@]} + ${#TTREECMP_FOLDERS[@]} + ${#TTREECMP_DIFF_ITEM[@]} + ${#TTREECMP_DIFF_PATH[@]} + ${#TTREECMP_DIFF_KIND[@]} )); then bad+=" {the arrays of a compare are not empty${1:+: $1}}"; fi
}
# done_ TITLE - one test: the rows since the last one
done_() {
    if [[ -n $NOW ]]; then bad+=" {$NOW: did not return}"; fi
    kt_test_start "$1"; if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
    bad='' NOW=''
}
