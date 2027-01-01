#!/usr/bin/env bash
# fm_testlib.sh — what the fv.fm test files share. Not a test file (the
# ktests runner picks up NNN_*.sh only). It reuses fv.app's test lib (and so
# fv.menus' and fv.views': fvw_errcheck, fvw_forks, the scripted terminal
# fva_events) and fv.video's VT model (fvv_vt.sh), and adds (stage 2; the
# fmt_* helpers of stage 3 are at the end of the file, each with its contract:
# fmt_tree fmt_oddnames fmt_touch fmt_manifest fmt_manifest_diff fmt_tree_diff
# fmt_same_tree fmt_jail fmt_unjail fmt_assert_untouched fmt_slow_tools
# fmt_slow_count fmt_slow_wait fmt_mutate; mutants.sh drives the last one by
# FM_UNIT_FILE=FILE in the environment: fm_init then loads FILE, not fv.fm.sh,
# and the parts that lie beside FILE (the loader looks there first; one that is
# not there is the real one);
# FM_TJOB_FILE=FILE the same for the job runner, kcl/tjob/tjob.sh, and
# FM_TTREECMP_FILE=FILE for the tree compare, kcl/ttreecmp/ttreecmp.sh):
#
#   fm_init NAME "$@"     ktest init + fv.fm (KBOOL_IMAGE=off exported, as
#                         fvdlg_testlib's: no image in the real cache, no
#                         background writer) + $FVW_TMP; the file's stderr is
#                         captured as in fvw_init: anything on it fails one
#                         test at exit. FM_UNIT (fv.fm.sh), FM_PARTS (it and the parts
#                         fv.fm.*.sh, as loaded), FM_TJOB (the job runner's unit),
#                         FM_TTREECMP (the tree compare's), FM_KBOOL, FM_CMD (bin/kfm)
#   fm_mk DIR NAME...     the fixture folder DIR (under $FVW_TMP only) with
#                         an empty file per NAME; a NAME ending in / is a
#                         folder. DIR is made empty first
#   fm_keys FILE KEY...   the bytes a terminal sends for KEY (tab f1 … f12 sf11 sf12
#                         altx ctrlc down up pgdn enter ins space ctrlpgup ctrlpgdn
#                         ctrlr ctrlu altdot altf1 altf2, ctrl:L (Ctrl+letter),
#                         click:X:Y (SGR press + release, 1-based cell),
#                         wheelu:X:Y / wheeld:X:Y, or raw:BYTES) into FILE
#   fm_run [VAR=V...] -- ARG...
#                         fv.fm.main --fv-headless --fv-out $FVW_TMP/fm.out
#                         ARG... in this shell (the VARs set for the call);
#                         FM_RC, FM_NCC (__FV_FM_NCC), FM_ERR (its stderr);
#                         then fm_screen of the frames (80x24 unless an ARG
#                         --fv-size WxH says another)
#   fm_cmd [VAR=V...] -- ARG...
#                         bin/kfm ARG... in a child (env VAR=V... first,
#                         stdin /dev/null); FM_RC, FM_OUT, FM_ERR (the bytes)
#   fm_screen FILE W H    the frames in FILE through the VT model: FM_SCR the
#                         rows ('|' after each), FM_ROW[y] row y, FM_GRID the
#                         grid with attributes (vt_grid), FM_FRAMES the bytes;
#                         FM_VT = the model's error ('' when it read them all)
#   fm_left Y / fm_right Y
#                         REPLY = the name of the left / right panel's item
#                         row Y (1 = the first, screen row Y+1 under the
#                         column titles; 80 columns: from cell 2 / 42, after
#                         the type mark, up to the first `│`), blanks
#                         trimmed at the end

FM_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FM_SUITE_DIR=${FM_SUITE_DIR:-$FM_TESTS_DIR}   # (the folder of the running suite: fileops/tests sets its own)
FM_TJOB_HEAD='^(\[\[ |kk\.(unit|settings|uses) )'   # (the lines of tjob.sh's head, and of ttreecmp.sh's, for grep -E)
source "$FM_TESTS_DIR/../../fv.app/tests/fva_testlib.sh"
source "$FM_TESTS_DIR/../../fv.video/tests/fvv_vt.sh"

fm_init() {
    local name=$1
    shift
    export KBOOL_IMAGE=off
    export KFM_SETTINGS=   # (set, empty: no run of a test reads or writes the user's settings)
    if [[ -n ${FM_UNIT_FILE-} ]]; then source "$FM_TESTS_DIR/../../../kbool.sh" || return; fi   # (a mutant copy is not two folders below kbool.sh: load it first)
    source "${FM_UNIT_FILE:-$FM_TESTS_DIR/../fv.fm.sh}"
    if [[ -n ${FM_TJOB_FILE-} ]]; then
        # (kfm's unit has loaded the real tjob.sh, and kkore takes no second file for a unit's name:
        # the real one's functions go, the copy's lines come in their place but for the unit's head,
        # FM_TJOB_HEAD: a mutant that changes only that is not loaded here, and mutants.sh says so)
        local -a fns
        mapfile -t fns < <(compgen -A function tjob.)
        unset -f "${fns[@]}"
        eval "$(grep -vE "$FM_TJOB_HEAD" "$FM_TJOB_FILE")" || return
    fi
    if [[ -n ${FM_TTREECMP_FILE-} ]]; then
        # (the same for the tree compare's unit)
        local -a fnt
        mapfile -t fnt < <(compgen -A function ttreecmp.)
        unset -f "${fnt[@]}"
        eval "$(grep -vE "$FM_TJOB_HEAD" "$FM_TTREECMP_FILE")" || return
    fi
    kt_test_init "$name" "$FM_SUITE_DIR" "$@"
    FVW_TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    : "${FVW_TMP:?no folder of its own}"
    FVW_ERR=$FVW_TMP/stderr.txt
    exec {FVW_ERRFD}>&2 2>"$FVW_ERR"
    local t
    t=$(trap -p EXIT)
    eval "set -- $t"
    trap "fvw_errcheck; ${3-}" EXIT
    FM_UNIT=${FM_UNIT_FILE:-$(cd "$FM_TESTS_DIR/.." && pwd)/fv.fm.sh}
    local u
    FM_PARTS=("$FM_UNIT")
    for u in "${!__KK_UNITS[@]}"; do if [[ $u == fv.fm.* ]]; then FM_PARTS+=("${__KK_UNITS[$u]}"); fi; done
    FM_TJOB=${FM_TJOB_FILE:-$(cd "$FM_TESTS_DIR/../../tjob" && pwd)/tjob.sh}
    FM_TTREECMP=${FM_TTREECMP_FILE:-$(cd "$FM_TESTS_DIR/../../ttreecmp" && pwd)/ttreecmp.sh}
    FM_KBOOL="$(cd "$FM_TESTS_DIR/../../.." && pwd)/kbool.sh"
    FM_CMD="$(cd "$FM_TESTS_DIR/../../.." && pwd)/bin/kfm"
}

fm_mk() {
    local d=$1 n
    shift
    if [[ $d != "$FVW_TMP"/* ]]; then echo "fm_mk: $d is not under \$FVW_TMP" >&2; return 2; fi
    rm -rf -- "$d"
    mkdir -p -- "$d" || return
    for n; do
        if [[ $n == */ ]]; then mkdir -p -- "$d/$n" || return
        else : > "$d/$n" || return; fi
    done
}

fm_keys() {
    local f=$1 k s='' c
    shift
    for k; do
        case $k in
            tab) s+=$'\t' ;;
            enter) s+=$'\r' ;;
            ctrlc) s+=$'\x03' ;;
            altx) s+=$'\ex' ;;
            down) s+=$'\e[B' ;;
            up) s+=$'\e[A' ;;
            ctrlpgup) s+=$'\e[5;5~' ;;
            ctrlpgdn) s+=$'\e[6;5~' ;;
            ctrlr) s+=$'\x12' ;;
            ctrlu) s+=$'\x15' ;;
            altdot) s+=$'\e.' ;;
            altf1) s+=$'\e[1;3P' ;;
            altf2) s+=$'\e[1;3Q' ;;
            ins) s+=$'\e[2~' ;;
            space) s+=' ' ;;
            pgdn) s+=$'\e[6~' ;;
            f1) s+=$'\eOP' ;;
            f2) s+=$'\eOQ' ;;
            f3) s+=$'\eOR' ;;
            f4) s+=$'\eOS' ;;
            f5) s+=$'\e[15~' ;;
            f6) s+=$'\e[17~' ;;
            f7) s+=$'\e[18~' ;;
            f8) s+=$'\e[19~' ;;
            f9) s+=$'\e[20~' ;;
            f10) s+=$'\e[21~' ;;
            f11) s+=$'\e[23~' ;;
            f12) s+=$'\e[24~' ;;
            sf11) s+=$'\e[23;2~' ;;
            sf12) s+=$'\e[24;2~' ;;
            ctrl:?) printf -v c '%d' "'${k#ctrl:}"; printf -v c '\\x%02x' "$(( c & 31 ))"; printf -v c "$c"; s+=$c ;;
            click:*:*) c=${k#click:}; s+=$'\e[<0;'${c%:*}';'${c#*:}$'M\e[<0;'${c%:*}';'${c#*:}m ;;
            wheel[ud]:*:*) c=${k#wheel?:}; if [[ $k == wheelu* ]]; then s+=$'\e[<64;'; else s+=$'\e[<65;'; fi; s+=${c%:*}';'${c#*:}M ;;
            raw:*) s+=${k#raw:} ;;
            *) echo "fm_keys: unknown key $k" >&2; return 2 ;;
        esac
    done
    printf '%s' "$s" > "$f"
}

FM_RC='' FM_NCC='' FM_ERR='' FM_OUT='' FM_SCR='' FM_GRID='' FM_FRAMES='' FM_VT=''
FM_ROW=()
fm_screen() {
    local s='' y x r
    FM_FRAMES=''
    { IFS= read -r -d '' FM_FRAMES || :; } < "$1"
    vt_init "$2" "$3"
    FM_VT=''
    vt_feed "$FM_FRAMES" || FM_VT=$VT_ERR
    FM_SCR='' FM_ROW=()
    for (( y = 0; y < $3; y++ )); do
        r=''
        for (( x = 0; x < $2; x++ )); do r+=${VT_C[y * $2 + x]}; done
        FM_ROW[y]=$r FM_SCR+="$r|"
    done
    vt_grid
    FM_GRID=$VT_GRID
}

fm_run() {
    local -a env=() args=()
    local w=80 h=24 a prev='' v died
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    for a; do
        if [ "$prev" = --fv-size ]; then w=${a%x*} h=${a#*x}; fi
        prev=$a
    done
    rm -f "$FVW_TMP/fm.out" "$FVW_TMP/fm.rc"
    (
        # (a subshell: the VARs and the call's globals go with it; the
        # results come back through files)
        for v in "${env[@]}"; do export "${v%%=*}=${v#*=}"; done
        fv.fm.main --fv-headless --fv-out "$FVW_TMP/fm.out" "$@" 2>"$FVW_TMP/fm.err"
        r=$?
        printf '%s %s\n' "$r" "$__FV_FM_NCC" > "$FVW_TMP/fm.rc"
    )
    died=$?
    FM_RC='' FM_NCC='' FM_ERR=''
    # (no file: kfm's shell ended before it, by a signal or an exit; its status says which)
    if [[ -f $FVW_TMP/fm.rc ]]; then { read -r FM_RC FM_NCC || :; } < "$FVW_TMP/fm.rc"; else FM_RC=died:$died; fi
    { IFS= read -r -d '' FM_ERR || :; } < "$FVW_TMP/fm.err"
    if [[ -f $FVW_TMP/fm.out ]]; then fm_screen "$FVW_TMP/fm.out" "$w" "$h"; else FM_SCR='' FM_ROW=() FM_GRID='' FM_FRAMES=''; fi
}

fm_cmd() {
    local -a env=()
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    env ${env[@]+"${env[@]}"} "$BASH" "$FM_CMD" "$@" </dev/null >"$FVW_TMP/c.out" 2>"$FVW_TMP/c.err"
    FM_RC=$?
    FM_OUT='' FM_ERR=''
    { IFS= read -r -d '' FM_OUT || :; } < "$FVW_TMP/c.out"
    { IFS= read -r -d '' FM_ERR || :; } < "$FVW_TMP/c.err"
}

fm_left() { REPLY=${FM_ROW[$1 + 1]:2:37}; REPLY=${REPLY%%│*}; REPLY=${REPLY%"${REPLY##*[! ]}"}; }
fm_right() { REPLY=${FM_ROW[$1 + 1]:42:37}; REPLY=${REPLY%%│*}; REPLY=${REPLY%"${REPLY##*[! ]}"}; }

# ---- stage 3: fixtures, manifests, the jail, the slow-tool shim, mutants ----

declare -gA FMT__K=() FMT__S=() FMT__HAVE=()
FMT_SKIP=() FMT_ODD=() FMT_ODD_SKIP=() FMT_DIFF='' FMT_OUTSIDE_BEFORE='' FMT__SH='' FMT__ROOT='' FMT__FL=()

# fmt__under PATH: PATH lies under $FVW_TMP (no .. component): every fixture
# call refuses anything else
fmt__under() { [[ -n ${FVW_TMP-} && $1 == "$FVW_TMP"/* && /$1/ != */../* ]]; }
# fmt__gl / fmt__gl_off: dotglob + nullglob on / the caller's state back
fmt__gl() { FMT__SH=''; shopt -q dotglob || FMT__SH+='dotglob '; shopt -q nullglob || FMT__SH+='nullglob '; shopt -s dotglob nullglob; }
fmt__gl_off() { [[ $FMT__SH != *dotglob* ]] || shopt -u dotglob; [[ $FMT__SH != *nullglob* ]] || shopt -u nullglob; }
# fmt__sortz IN OUT: IN's NUL-separated records in byte order (the unit's
# readonly guard: a readonly LC_ALL is left alone)
fmt__sortz() {
    if [[ ${LC_ALL[@]@a} == *r* ]]; then sort -z -- "$1" > "$2"; else LC_ALL=C sort -z -- "$1" > "$2"; fi
}

# fmt_touch STAMP PATH...   mtime := STAMP, touch -t's [[CC]YY]MMDDhhmm[.ss]:
#   the one form GNU and BSD touch share (-d is GNU's); -h on a link
fmt_touch() {
    local st=$1 p
    shift
    for p; do
        if [[ -L $p ]]; then touch -h -t "$st" -- "$p"; else touch -t "$st" -- "$p"; fi || return
    done
}

# fmt_tree ROOT SPEC...   adds to ROOT (under $FVW_TMP; made if absent). SPEC:
#   f:PATH[=CONTENT]  d:PATH  x:PATH[=CONTENT] (executable)  p:PATH (fifo)
#   l:PATH->TARGET (made in order, as ln -s: under nativestrict a link to a
#   target that does not exist fails on MSYS2 / Cygwin)  size:PATH=BYTES
#   m:PATH=STAMP (fmt_touch of an entry made before)
# PATH is relative and has no '=' / '->' (odd names: fmt_oddnames). rc 0; 2 a
# bad spec or ROOT; 1 a tool failed; 3 a link or fifo this runtime cannot make
# (nativestrict: S11, never a deep copy): the rest is made, FMT_SKIP lists
# the specs left out (the test says SKIP: ENV)
fmt_tree() {
    local root=$1 s k r p c t rc=0 blk i
    shift
    fmt__under "$root" || { echo "fmt_tree: $root is not under \$FVW_TMP" >&2; return 2; }
    FMT_SKIP=()
    mkdir -p -- "$root" || return 1
    for s; do
        k=${s%%:*} r=${s#*:}
        case $k in l) p=${r%%->*} t=${r#*->} ;; m|f|x|size) p=${r%%=*} c=${r#*=}; [[ $r == *=* ]] || c='' ;; *) p=$r ;; esac
        if [[ $s != ?:* && $s != size:* || -z $p || /$p/ == */../* || $p == /* ]]; then echo "fmt_tree: bad spec '$s'" >&2; return 2; fi
        if [[ $p == */* && $k != m ]]; then mkdir -p -- "$root/${p%/*}" || return 1; fi
        case $k in
            f|x) if [[ $k == x && $r != *=* ]]; then c=$'#!/bin/sh\nexit 0\n'; fi
                printf '%s' "$c" > "$root/$p" || return 1
                if [[ $k == x ]]; then chmod +x "$root/$p" || return 1; fi ;;
            d) mkdir -p -- "$root/$p" || return 1 ;;
            size) blk=0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ+/
                for (( i = 0; i < 6; i++ )); do blk+=$blk; done
                { for (( i = 0; i < c / 4096; i++ )); do printf '%s' "$blk"; done; printf '%s' "${blk:0:c % 4096}"; } > "$root/$p" || return 1 ;;
            p) if ! mkfifo -- "$root/$p" 2>/dev/null || [[ ! -p $root/$p ]]; then FMT_SKIP+=("$s"); rc=3; fi ;;
            l) if [[ -e $root/$p || -L $root/$p ]]; then echo "fmt_tree: $p exists" >&2; return 1; fi
                if ! MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$t" "$root/$p" 2>/dev/null || [[ ! -L $root/$p ]]; then
                    if [[ -e $root/$p || -L $root/$p ]]; then rm -rf -- "$root/$p"; fi   # (a deep copy, if a runtime made one)
                    FMT_SKIP+=("$s"); rc=3
                fi ;;
            m) fmt_touch "$c" "$root/$p" 2>/dev/null || { FMT_SKIP+=("$s"); rc=3; } ;;
            *) echo "fmt_tree: bad spec '$s'" >&2; return 2 ;;
        esac
    done
    return $rc
}

# fmt__ls DIR: FMT__HAVE = the names in DIR (dot names too)
fmt__ls() { local e; FMT__HAVE=(); fmt__gl; for e in "$1"/*; do FMT__HAVE["${e##*/}"]=1; done; fmt__gl_off; }

# fmt_oddnames ROOT   an empty file per odd name in ROOT (flat): space, a
# leading '-', newline, TAB, ESC, '* ? [', a trailing space, UTF-8, an invalid
# byte. A name this runtime or file system cannot keep verbatim (a mangled
# twin made instead is removed) is left out. FMT_ODD = the names made,
# FMT_ODD_SKIP = the others; rc 0 (2: ROOT not under $FVW_TMP)
fmt_oddnames() {
    local root=$1 n e
    local -A pre=() want=()
    local -a names=('with space' '-leading dash' $'new\nline' $'tab\there' $'esc\e[31mseq' 'glob*?[x]'
        'trailing space ' $'\xc3\xbcn\xc3\xaf-\xd0\xb8\xd0\xbc\xd1\x8f-\xe6\x97\xa5' $'bad\xffbyte')
    fmt__under "$root" || { echo "fmt_oddnames: $root is not under \$FVW_TMP" >&2; return 2; }
    mkdir -p -- "$root" || return 1
    fmt__ls "$root"
    for e in "${!FMT__HAVE[@]}"; do pre["$e"]=1; done
    for n in "${names[@]}"; do want["$n"]=1; if [[ -z ${pre["$n"]+x} ]]; then { : > "$root/$n"; } 2>/dev/null || :; fi; done
    fmt__ls "$root"
    for e in "${!FMT__HAVE[@]}"; do
        if [[ -z ${pre["$e"]+x} && -z ${want["$e"]+x} ]]; then rm -rf -- "$root/$e"; fi
    done
    FMT_ODD=() FMT_ODD_SKIP=()
    for n in "${names[@]}"; do
        if [[ -n ${FMT__HAVE["$n"]+x} && -z ${pre["$n"]+x} ]]; then FMT_ODD+=("$n"); else FMT_ODD_SKIP+=("$n"); fi
    done
    return 0
}

# fmt__walk DIR: FMT__K["REL"]=KIND for everything below DIR (links are
# entries, never followed); FMT__ROOT = the root
fmt__walk() {
    local e r k
    for e in "$1"/*; do
        r=${e#"$FMT__ROOT"/}
        if [[ -L $e ]]; then k=l; elif [[ -d $e ]]; then k=d; elif [[ -f $e ]]; then k=f; elif [[ -p $e ]]; then k=p; else k=o; fi
        FMT__K["$r"]=$k
        if [[ $k == d ]]; then fmt__walk "$e"; fi
    done
}

# fmt__cksum ROOT: FMT__S["REL"]="CRC SIZE" for each of FMT__FL; cksum with
# many paths per call (chunks of ~12000 characters), never one per file
fmt__cksum() {
    local root=$1 p len=0
    local -a bat=()
    FMT__S=()
    for p in "${FMT__FL[@]}"; do
        if (( ${#bat[@]} && len + ${#p} + ${#root} > 12000 )); then fmt__ck1 "$root" "${bat[@]}"; bat=() len=0; fi
        bat+=("$p") len=$((len + ${#p} + ${#root} + 1))
    done
    if (( ${#bat[@]} )); then fmt__ck1 "$root" "${bat[@]}"; fi
}
# fmt__ck1 ROOT REL...: one cksum run. A name with a newline spans lines of
# the output: lines are joined until the expected path is read. A line that
# does not name the file or starts with '\' (a cksum that escapes such
# names: GNU's '\CRC SIZE ESCAPED-NAME') costs one
# 'cksum < FILE' for that file alone, never a '? ?' that would hide a change
fmt__ck1() {
    local root=$1 b i=0 l j nm a crc sz o
    local -a ln=()
    shift
    cksum -- "${@/#/"$root"/}" > "$FVW_TMP/.fmt.ck" 2>/dev/null
    mapfile -t ln < "$FVW_TMP/.fmt.ck"
    for b; do
        a=$root/$b l=${ln[i]-} j=$((i + 1))
        crc=${l%% *} l=${l#* } sz=${l%% *} nm=${l#* }
        while [[ $nm != "$a" && $j -lt ${#ln[@]} && ${#nm} -lt ${#a} ]]; do nm+=$'\n'${ln[j]}; j=$((j + 1)); done
        if [[ $nm == "$a" && $crc == [0-9]* ]]; then FMT__S["$b"]="$crc $sz"; i=$j; continue; fi
        o=$(cksum < "$a" 2>/dev/null) || o='? ?'
        read -r crc sz _ <<< "$o"
        FMT__S["$b"]="$crc ${sz:-?}"
        i=$((i + 1))
    done
}

# fmt_manifest ROOT OUTVAR   OUTVAR := one line per entry below ROOT (never
# followed through a link), in byte order of the relative path:
#   PATH<TAB>KIND<TAB>SIZE<TAB>TARGET<TAB>CKSUM    ('-' where it has no sense)
# PATH and TARGET are printf %q (no newline or TAB inside), KIND f d l p o,
# SIZE and CKSUM (cksum's CRC) of files. Forks: one sort -z, cksum per chunk
# of files, one readlink per link; none per file. rc 1: ROOT is no folder
fmt_manifest() {
    local root=$1 p k a t q res=''
    [[ $2 =~ ^[A-Za-z_][A-Za-z0-9_]*$ && -d $root ]] || return 1
    local -a sorted=()
    FMT__K=() FMT__FL=() FMT__ROOT=${root%/}
    fmt__gl
    fmt__walk "$FMT__ROOT"
    fmt__gl_off
    if (( ${#FMT__K[@]} )); then
        printf '%s\0' "${!FMT__K[@]}" > "$FVW_TMP/.fmt.in"
        fmt__sortz "$FVW_TMP/.fmt.in" "$FVW_TMP/.fmt.out"
        mapfile -d '' -t sorted < "$FVW_TMP/.fmt.out"
    fi
    for p in "${sorted[@]}"; do if [[ ${FMT__K["$p"]} == f ]]; then FMT__FL+=("$p"); fi; done
    (( ${#FMT__FL[@]} )) && fmt__cksum "$FMT__ROOT"
    for p in "${sorted[@]}"; do
        k=${FMT__K["$p"]} a=$FMT__ROOT/$p
        printf -v q '%q' "$p"
        case $k in
            f) q+=$'\tf\t'${FMT__S["$p"]#* }$'\t-\t'${FMT__S["$p"]%% *} ;;
            l) t=$(readlink -- "$a"; printf x); t=${t%x} t=${t%$'\n'}
                printf -v t '%q' "$t"; q+=$'\tl\t-\t'$t$'\t-' ;;
            *) q+=$'\t'$k$'\t-\t-\t-' ;;
        esac
        res+=${res:+$'\n'}$q
    done
    printf -v "$2" '%s' "$res"
}

# fmt_manifest_diff A B   A, B = manifests (values). Prints (and FMT_DIFF
# holds) '- LINE' for an entry only in A, '+ LINE' only in B, '~ PATH: A => B'
# for one whose fields differ; rc 1 when there is any difference, else 0
fmt_manifest_diff() {
    local -A ma=() mb=()
    local -a la=() lb=()
    local l p
    FMT_DIFF=''
    mapfile -t la < <(printf '%s\n' "$1")
    mapfile -t lb < <(printf '%s\n' "$2")
    for l in "${la[@]}"; do if [[ -n $l ]]; then ma["${l%%$'\t'*}"]=$l; fi; done
    for l in "${lb[@]}"; do if [[ -n $l ]]; then mb["${l%%$'\t'*}"]=$l; fi; done
    for l in "${la[@]}"; do
        [[ -n $l ]] || continue
        p=${l%%$'\t'*}
        if [[ -z ${mb["$p"]+x} ]]; then FMT_DIFF+=${FMT_DIFF:+$'\n'}"- $l"
        elif [[ ${mb["$p"]} != "$l" ]]; then FMT_DIFF+=${FMT_DIFF:+$'\n'}"~ $p: ${l#*$'\t'} => ${mb["$p"]#*$'\t'}"; fi
    done
    for l in "${lb[@]}"; do
        [[ -n $l ]] || continue
        if [[ -z ${ma["${l%%$'\t'*}"]+x} ]]; then FMT_DIFF+=${FMT_DIFF:+$'\n'}"+ $l"; fi
    done
    if [[ -z $FMT_DIFF ]]; then return 0; fi
    printf '%s\n' "$FMT_DIFF"
    return 1
}

# fmt_tree_diff ROOT EXPECTED_VAR   quiet compare: ROOT's manifest against the
# manifest value in EXPECTED_VAR; rc 0 equal, 1 differs (FMT_DIFF: '-' = missing
# from ROOT, '+' = extra in it)
fmt_tree_diff() {
    local now
    fmt_manifest "$1" now || { FMT_DIFF="no folder $1"; return 1; }
    fmt_manifest_diff "${!2}" "$now" >/dev/null
}

# fmt_same_tree ROOT EXPECTED_VAR MSG   the assert: kt_test_pass / kt_test_fail
# with MSG (the diff in the failure); rc as fmt_tree_diff
fmt_same_tree() {
    if fmt_tree_diff "$1" "$2"; then kt_test_pass "$3"; return 0; fi
    kt_test_fail "$3: tree differs [${FMT_DIFF//$'\n'/ ; }]"
    return 1
}

# fmt_jail DIR [OUTSIDE]   DIR made, KFM_JAIL=DIR (physical) exported for the
# test (stage 13's code honours it). With OUTSIDE (a sibling under $FVW_TMP,
# not inside DIR) a canary tree is made there and its manifest kept in
# FMT_OUTSIDE_BEFORE for fmt_assert_untouched. fmt_unjail unsets KFM_JAIL
fmt_jail() {
    local old=$PWD
    fmt__under "$1" || { echo "fmt_jail: $1 is not under \$FVW_TMP" >&2; return 2; }
    mkdir -p -- "$1" && cd -P -- "$1" || return 1
    export KFM_JAIL=$PWD
    cd -- "$old" || return 1
    if [[ -n ${2-} ]]; then
        if [[ $2/ == "$1"/* ]]; then echo "fmt_jail: $2 is inside the jail" >&2; return 2; fi
        fmt_tree "$2" f:keep.txt=outside d:sub f:sub/deep=deep || return
        fmt_manifest "$2" FMT_OUTSIDE_BEFORE
    fi
}
fmt_unjail() { unset KFM_JAIL; }

# fmt_assert_untouched OUTSIDE_DIR BEFORE_VAR   fmt_same_tree for the tree
# outside the jail (BEFORE_VAR: FMT_OUTSIDE_BEFORE or a manifest of your own)
fmt_assert_untouched() { fmt_same_tree "$1" "${2:-FMT_OUTSIDE_BEFORE}" "nothing outside the jail changed"; }

# fmt__which NAME NOT_DIR: REPLY = the first NAME on PATH that is not in NOT_DIR
# and in no folder holding a shim mark (.fmt-shim); no fork
fmt__which() {
    local d IFS=:
    REPLY=''
    for d in $PATH; do
        [[ -n $d && $d != "$2" && ! -e $d/.fmt-shim && -x $d/$1 && ! -d $d/$1 ]] || continue
        REPLY=$d/$1
        return 0
    done
    return 1
}

# fmt_slow_tools DIR SECS [TOOL...]   shims (default: cp; cp mv rm known) in
# DIR, to go first on PATH. PER ITEM: one run of the real tool per source
# operand (cp / mv: the last operand is the destination, unless -t DIR, which
# is also kept; options before the operands; a glued -tDIR, -Xt DIR forms
# are read; rm: every operand), each preceded by a sleep of SECS. The real
# tool and sleep are found by absolute path when the shim is written (never
# by PATH at run time: no recursion; a shim dir already on PATH is skipped).
# DIR/slow.log gets, one line each, 'start TOOL K ITEM' before item K's sleep
# and 'done TOOL K ITEM rc=N' after it (ITEM printf %q; K restarts at 1 for
# each run). The shim's status: the last nonzero item status, else 0. No FIFOs
fmt_slow_tools() {
    local dir=$1 secs=$2 t real sl dst
    shift 2
    if (( ! $# )); then set -- cp; fi
    fmt__under "$dir" || { echo "fmt_slow_tools: $dir is not under \$FVW_TMP" >&2; return 2; }
    mkdir -p -- "$dir" || return 1
    : > "$dir/slow.log" && : > "$dir/.fmt-shim" || return 1
    fmt__which sleep "$dir" || { echo "fmt_slow_tools: no sleep on PATH" >&2; return 1; }
    sl=$REPLY
    for t; do
        fmt__which "$t" "$dir" || { echo "fmt_slow_tools: no $t on PATH" >&2; return 1; }
        real=$REPLY dst=1
        if [[ $t == rm ]]; then dst=0; fi
        {
            printf '#!%s\n' "$BASH"
            printf 'REAL=%q SLEEP=%q LOG=%q SECS=%q TOOL=%q DEST=%d\n' "$real" "$sl" "$dir/slow.log" "$secs" "$t" "$dst"
            cat <<'EOF'
opts=() items=() tgt=0 dd=0 nv=0
for a; do
    if (( nv )); then opts+=("$a"); nv=0
    elif (( dd )); then items+=("$a")
    elif [[ $a == -- ]]; then dd=1
    elif [[ $a == -* && $a != - ]]; then
        opts+=("$a")
        case $a in
            --target-directory=*|-t?*) tgt=1 ;;
            -t|--target-directory|-[!-]*t) nv=1 tgt=1 ;;
        esac
    else items+=("$a"); fi
done
if (( ! ${#items[@]} )); then exec "$REAL" "$@"; fi
if (( DEST && ! tgt && ${#items[@]} > 1 )); then dest=${items[-1]}; unset 'items[-1]'; fi
rc=0 k=0
for it in "${items[@]}"; do
    k=$((k + 1))
    printf 'start %s %s %q\n' "$TOOL" "$k" "$it" >> "$LOG"
    "$SLEEP" "$SECS"
    if [[ -n ${dest-} ]]; then "$REAL" "${opts[@]}" -- "$it" "$dest"; else "$REAL" "${opts[@]}" -- "$it"; fi
    r=$?
    if (( r )); then rc=$r; fi
    printf 'done %s %s %q rc=%s\n' "$TOOL" "$k" "$it" "$r" >> "$LOG"
done
exit $rc
EOF
        } > "$dir/$t" && chmod +x "$dir/$t" || return 1
    done
}

# fmt_slow_count LOG   REPLY = the number of 'start' lines in LOG
fmt_slow_count() {
    local -a ln=()
    local l n=0
    mapfile -t ln < "$1"
    for l in "${ln[@]}"; do if [[ $l == start\ * ]]; then n=$((n + 1)); fi; done
    REPLY=$n
}

# fmt_slow_wait LOG N [SECS=10]   poll (whole seconds) until N items have started; rc 1 on timeout
fmt_slow_wait() {
    local i
    for (( i = 0; i < ${3:-10} * 20; i++ )); do
        fmt_slow_count "$1"
        if (( REPLY >= $2 )); then return 0; fi
        sleep 0.05
    done
    return 1
}

# fmt_mutate UNITFILE SEDEXPR OUTFILE   OUTFILE := UNITFILE through sed -e
# SEDEXPR. rc 0 changed, 3 identical (the expression changed nothing), 1 sed failed.
# The mutant hook: a test run with FM_UNIT_FILE=OUTFILE in its environment has
# fm_init source that file (not ../fv.fm.sh) and FM_UNIT name it (a mutant of a
# part: a folder with all the files, FM_UNIT_FILE its fv.fm.sh), so only what
# loads the unit in-process sees the mutant (bin/kfm children run the real one);
# FM_TJOB_FILE and FM_TJOB are the same for the job runner's unit, tjob.sh,
# FM_TTREECMP_FILE and FM_TTREECMP for the tree compare's, ttreecmp.sh.
# mutants.sh drives it
fmt_mutate() {
    sed -e "$2" "$1" > "$3" || return 1
    if cmp -s "$1" "$3"; then return 3; fi
    return 0
}
