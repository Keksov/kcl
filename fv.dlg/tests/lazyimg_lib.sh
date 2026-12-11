#!/usr/bin/env bash
# lazyimg_lib.sh — the lazy-image compare (kkore README "Lazy classes",
# KBOOL_IMAGE_LAZY; kklass docs/dev LAZY_PLAN stage L2) that fv.dlg's
# 021_LazyImage.sh and fv.serve's 016_LazyImage.sh share. Not a test file
# (the ktests runner picks up NNN_*.sh only). Source it after the unit's
# test lib's init ($FVW_TMP set). Each test file writes its two images once
# (one per setting, in a folder of its own under $FVW_TMP, never the real
# per-user cache) and runs every call from both:
#
#   lzi_setup CMD UNIT     LZI_ROOT (the kbool root), LZI_CMD (bin/CMD),
#                          LZI_UNIT, LZI_D (the image folder), LZI_T (the
#                          call files), LZI_ENV (the children's image
#                          settings: the folder, every other image variable
#                          unset, no debug: VERBOSE_KKLASS is keyed); the
#                          EXIT trap gains the writer guard (lzi_guard)
#   lzi_write MODE         one test: UNIT's image written with
#                          KBOOL_IMAGE_LAZY=MODE (on: format v2, off: v1) by a
#                          foreground `kk.image --rebuild UNIT` in a child
#                          started from a script beside the test (the same
#                          key bin/CMD's start uses: bin/ holds no unit
#                          either); LZI_IMG_MODE / LZI_NONCE_MODE
#   lzi_run MODE NAME IN ARG...
#                          bin/CMD ARG... in a child, stdin IN: MODE on | off
#                          (a start through that image) or plain
#                          (KBOOL_IMAGE=off: no image); the files
#                          $LZI_T/NAME.MODE.{rc,out,err,frames} (@FRAMES@ in
#                          an ARG is the frames file)
#   lzi_same TITLE NAME A B [noframes]
#                          one test: the runs A and B of NAME gave the same
#                          rc, stdout, stderr and frames, byte for byte (the
#                          frames not empty; noframes: a call without them)
#   lzi_src MODE OPT NAME IN ARG...
#                          a caller that sources kbool.sh under OPT (none,
#                          e: set -e, u: set -u, ro: readonly LC_ALL=C), runs
#                          `kk.image UNIT` with KBOOL_IMAGE_LAZY=MODE (plain:
#                          KBOOL_IMAGE=off) and UNIT.main ARG...; the files
#                          as lzi_run's, plus NAME.MODE.info: "hit N" (the
#                          images the start sourced), "pending N" (the lazy
#                          classes after the start), "eager C..."
#                          (the classes loaded at the start, sorted),
#                          "loaded C..." (the lazy classes the call loaded)
#   lzi_hits TITLE         one test: both images unchanged (nonce), no
#                          background writer marker, no hold, two images in
#                          the folder — every start above was a hit (a miss
#                          writes; a refused start leaves a hold)
#   lzi_damage CLASS       the negative control's damage, in place (call it
#                          last): the first `declare` of CLASS's lazy text
#                          in the v2 image becomes `decl(re` (a syntax error,
#                          the same length; the mtime kept). rc 1: no lazy
#                          text of CLASS. Fork-light: awk finds the byte
#                          offset (C locale), dd writes 7 bytes, touch -r
#                          puts the mtime back (every CI row has the three)
#   lzi_broken TITLE NAME [OUT]
#                          one test: the on run of NAME (after lzi_damage)
#                          fails — rc not 0 (OUT given: stdout holds OUT
#                          instead) — and stderr names the v2 image and the
#                          class that cannot be loaded: the call really went
#                          through that image's lazy text
#   lzi_guard              kills the background writers of $LZI_D (their
#                          markers; on /proc, also any writer whose command
#                          line names $LZI_D/), LZI_LEFT = their pids; at
#                          EXIT a leftover writer fails one test

# lzi_nonce FILE -> LZI_N: the image's nonce ('' none; field 7 of line 2),
# LZI_H1: its first line
lzi_nonce() {
    local - l2="" IFS
    local -a a=()
    LZI_N='' LZI_H1=''
    [[ -f $1 ]] || return 0
    { IFS= read -r LZI_H1; IFS= read -r l2; } < "$1"
    set -f
    IFS=$'\x1f'
    a=(${l2#"#P"$'\x1f'})
    LZI_N=${a[7]-}
}

lzi_setup() {
    LZI_CMD_NAME=$1 LZI_UNIT=$2
    LZI_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
    LZI_CMD=$LZI_ROOT/bin/$1
    LZI_D=$FVW_TMP/lzimg LZI_T=$FVW_TMP/lzi
    mkdir -p "$LZI_T"
    LZI_ENV=(-u KBOOL_IMAGE -u KBOOL_IMAGE_CHECK -u KBOOL_IMAGE_CHAIN -u KBOOL_IMAGE_LAZY
        -u VERBOSE_KKLASS -u KBOOL_CONFIG "KBOOL_IMAGE_DIR=$LZI_D" "FV_TTY=$FVW_TMP/none/tty")
    # w.sh ROOT UNIT: the image written in the foreground; p.sh ROOT UNIT:
    # its path, rc 0 when the next start would use it
    cat > "$LZI_T/w.sh" <<'EOS'
source "$1/kbool.sh" || exit 9
kk.image --rebuild "$2" >/dev/null || exit 8
EOS
    cat > "$LZI_T/p.sh" <<'EOS'
source "$1/kbool.sh" || exit 9
kk.image --path "$2"
EOS
    # src.sh ROOT UNIT MODE OPT INFO ARG... (lzi_src); UNIT.main runs as a
    # plain command (under set -e a failure ends the script: no info then)
    cat > "$LZI_T/src.sh" <<'EOS'
case $4 in e) set -e ;; u) set -u ;; ro) readonly LC_ALL=C ;; esac
source "$1/kbool.sh" || exit 9
lzi_u=$2 lzi_m=$3 lzi_i=$5
shift 5
if [[ $lzi_m == plain ]]; then KBOOL_IMAGE=off kk.image "$lzi_u" || exit 8
else KBOOL_IMAGE_LAZY=$lzi_m kk.image "$lzi_u" || exit 8; fi
declare -A lzi_p0=()
lzi_e=() lzi_l=() lzi_h=0
if [[ ${__KK_IMG_LOADED[@]@a} == A ]]; then lzi_h=${#__KK_IMG_LOADED[@]}; fi
for lzi_c in "${!_KKLASS_LAZY[@]}"; do lzi_p0[$lzi_c]=1; done
for lzi_c in "${!_KKLASS_CLASS_SOURCE[@]}"; do [[ -n ${lzi_p0[$lzi_c]-} ]] || lzi_e+=("$lzi_c"); done
"$lzi_u.main" "$@"
lzi_r=$?
for lzi_c in "${!lzi_p0[@]}"; do [[ -z ${_KKLASS_LAZY_DONE[$lzi_c]+x} ]] || lzi_l+=("$lzi_c"); done
# (env: a readonly LC_ALL refuses a prefix assignment, not env's argument)
lzi_s() { (( $# )) || return 0; printf ' %s' $(printf '%s\n' "$@" | env LC_ALL=C sort); }
{ echo "hit $lzi_h"; echo "pending ${#lzi_p0[@]}"; echo "eager$(lzi_s "${lzi_e[@]}")"; echo "loaded$(lzi_s "${lzi_l[@]}")"; } > "$lzi_i"
exit "$lzi_r"
EOS
    # the writer guard at EXIT (as 013_Image's): a miss would leave a
    # detached background writer for up to 130 s
    LZI_PG=""
    if [[ -r /proc/$BASHPID/stat ]]; then
        { read -r LZI_PG < "/proc/$BASHPID/stat"; } 2>/dev/null
        LZI_PG=${LZI_PG##*) }; LZI_PG=${LZI_PG#* }; LZI_PG=${LZI_PG#* }; LZI_PG=${LZI_PG%% *}
        [[ $LZI_PG != *[!0-9]* ]] || LZI_PG=""
    fi
    local t
    t=$(trap -p EXIT)
    eval "set -- $t"
    trap "lzi_exitcheck; ${3-}" EXIT
}

lzi_kill() {   # PID GROUP SIGNAL
    if [[ -n $2 && $2 != *[!0-9]* && $2 != 0 && $2 != "$LZI_PG" ]]; then kill "-$3" -- "-$2" 2>/dev/null; fi
    kill "-$3" "$1" 2>/dev/null
}

lzi_guard() {
    local f d e p q n bt bo bp bg bq
    local -a all=() a=()
    LZI_LEFT=""
    for f in "$LZI_D"/*.bg; do
        [[ -e $f ]] || continue
        bt="" bo="" bp="" bg="" bq=""
        { IFS=' ' read -r bt bo bp bg bq < "$f"; } 2>/dev/null || :
        [[ -n $bp && $bp != *[!0-9]* ]] && all+=("$bp ${bq:--}")
    done
    if [[ -d /proc/$BASHPID ]]; then
        for d in /proc/[0-9]*; do
            [[ ${d#/proc/} != "$BASHPID" && -r $d/cmdline ]] || continue
            a=()
            { mapfile -t -d '' a < "$d/cmdline"; } 2>/dev/null || continue
            [[ " ${a[*]} " == *"kimgbg.sh --kbool-image-writer"*"$LZI_D/"* ]] && all+=("${d#/proc/} -")
        done
    fi
    for e in "${all[@]}"; do
        p=${e%% *} q=${e#* }
        kill -0 "$p" 2>/dev/null || continue
        [[ " $LZI_LEFT " == *" $p "* ]] || LZI_LEFT+=" $p"
        lzi_kill "$p" "$q" TERM
        for (( n = 0; n < 30; n++ )); do kill -0 "$p" 2>/dev/null || break; sleep 0.1; done
        lzi_kill "$p" "$q" KILL
    done
}

lzi_exitcheck() {
    [[ -n ${LZI_D-} ]] || return 0
    lzi_guard
    if [[ -n $LZI_LEFT ]]; then
        kt_test_start "no background writer outlives the test file"
        kt_test_fail "leftover writer(s):$LZI_LEFT"
    fi
}

lzi_write() {
    local m=$1 r p
    env "${LZI_ENV[@]}" "KBOOL_IMAGE_LAZY=$m" "$BASH" "$LZI_T/w.sh" "$LZI_ROOT" "$LZI_UNIT" \
        </dev/null >/dev/null 2>"$LZI_T/w.$m.err"
    r=$?
    env "${LZI_ENV[@]}" "KBOOL_IMAGE_LAZY=$m" "$BASH" "$LZI_T/p.sh" "$LZI_ROOT" "$LZI_UNIT" \
        </dev/null >"$LZI_T/w.$m.out" 2>>"$LZI_T/w.$m.err" || r="$r/path $?"
    p=''
    { IFS= read -r p || :; } < "$LZI_T/w.$m.out"
    lzi_nonce "$p"
    printf -v "LZI_IMG_$m" '%s' "$p"
    printf -v "LZI_NONCE_$m" '%s' "$LZI_N"
    local want='# kbool image v1 '
    [[ $m == on ]] && want='# kbool image v2 '
    kt_test_start "the $LZI_UNIT image with KBOOL_IMAGE_LAZY=$m: written (format v${want:15:1}), valid for the next start"
    if [[ $r == 0 && -f $p && $LZI_H1 == "$want"* && -n $LZI_N ]]; then kt_test_pass ok
    else kt_test_fail "rc=$r path=[$p] head=[${LZI_H1:0:40}] err=[$(head -c 400 "$LZI_T/w.$m.err")]"; fi
}

lzi_run() {
    local m=$1 n=$2 in=$3
    shift 3
    local -a env=("${LZI_ENV[@]}")
    if [[ $m == plain ]]; then env+=(KBOOL_IMAGE=off); else env+=("KBOOL_IMAGE_LAZY=$m"); fi
    rm -f "$LZI_T/$n.$m.frames"
    env "${env[@]}" "$BASH" "$LZI_CMD" "${@//@FRAMES@/$LZI_T/$n.$m.frames}" \
        <"$in" >"$LZI_T/$n.$m.out" 2>"$LZI_T/$n.$m.err"
    printf '%s\n' "$?" > "$LZI_T/$n.$m.rc"
}

lzi_src() {
    local m=$1 o=$2 n=$3 in=$4
    shift 4
    local -a env=("${LZI_ENV[@]}")
    rm -f "$LZI_T/$n.$m.frames" "$LZI_T/$n.$m.info"
    env "${env[@]}" "$BASH" "$LZI_T/src.sh" "$LZI_ROOT" "$LZI_UNIT" "$m" "$o" "$LZI_T/$n.$m.info" \
        "${@//@FRAMES@/$LZI_T/$n.$m.frames}" <"$in" >"$LZI_T/$n.$m.out" 2>"$LZI_T/$n.$m.err"
    printf '%s\n' "$?" > "$LZI_T/$n.$m.rc"
}

# lzi_info NAME MODE -> LZI_HIT LZI_PEND LZI_EAGER LZI_LOADED (from NAME.MODE.info)
lzi_info() {
    local l
    LZI_HIT='' LZI_PEND='' LZI_EAGER='' LZI_LOADED=''
    [[ -f $LZI_T/$1.$2.info ]] || return 1
    while IFS= read -r -d $'\n' l; do
        case $l in
            'hit '*) LZI_HIT=${l#hit } ;;
            'pending '*) LZI_PEND=${l#pending } ;;
            eager*) LZI_EAGER=${l#eager} LZI_EAGER=${LZI_EAGER# } ;;
            loaded*) LZI_LOADED=${l#loaded} LZI_LOADED=${LZI_LOADED# } ;;
        esac
    done < "$LZI_T/$1.$2.info"
    return 0
}

lzi_same() {
    local t=$1 n=$2 a=$3 b=$4 x d="" rc=""
    local -a xs=(rc out err frames)
    [[ ${5-} != noframes ]] || xs=(rc out err)
    for x in "${xs[@]}"; do
        cmp -s "$LZI_T/$n.$a.$x" "$LZI_T/$n.$b.$x" || d+=" $x"
    done
    [[ ${5-} == noframes || -s $LZI_T/$n.$a.frames ]] || d+=" (no frames)"
    { IFS= read -r rc || :; } < "$LZI_T/$n.$a.rc"
    x=" and frames"
    [[ ${5-} != noframes ]] || x=" (no frames)"
    kt_test_start "$t: $a and $b give the same status ($rc), stdout, stderr$x"
    if [[ -z $d ]]; then kt_test_pass ok
    else kt_test_fail "differ:$d | $a: rc=$(<"$LZI_T/$n.$a.rc") err=[$(head -c 300 "$LZI_T/$n.$a.err")] | $b: rc=$(<"$LZI_T/$n.$b.rc") err=[$(head -c 300 "$LZI_T/$n.$b.err")]"; fi
}

lzi_hits() {
    local m p f bad="" n=0
    for m in on off; do
        p=LZI_IMG_$m p=${!p}
        lzi_nonce "$p"
        p=LZI_NONCE_$m
        [[ -n ${!p} && $LZI_N == "${!p}" ]] || bad+=" $m: nonce [${!p}] -> [$LZI_N]"
    done
    for f in "$LZI_D"/*; do
        case $f in
            *.img) n=$(( n + 1 )) ;;
            *.bg|*.hold) bad+=" ${f##*/}" ;;
        esac
    done
    (( n == 2 )) || bad+=" images: $n"
    kt_test_start "$1"
    if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
}

lzi_damage() {
    local f=$LZI_IMG_on k="declare -g __kk_lz_$1='" o
    LZI_DCLASS=$1
    [[ -f $f ]] || return 1
    o=$(LC_ALL=C awk -v k="$k" 'index($0, k) == 1 { print n + length(k); exit } { n += length($0) + 1 }' "$f")
    [[ -n $o && $o != *[!0-9]* ]] || return 1
    touch -r "$f" "$LZI_T/damage.ref" || return 1
    printf 'decl(re' | dd of="$f" bs=1 seek="$o" conv=notrunc 2>/dev/null || return 1
    touch -r "$LZI_T/damage.ref" "$f"
}

lzi_broken() {
    local t=$1 n=$2 want=${3-} rc="" out="" err="" ok=1
    { IFS= read -r rc || :; } < "$LZI_T/$n.on.rc"
    { IFS= read -r -d '' out || :; } < "$LZI_T/$n.on.out"
    { IFS= read -r -d '' err || :; } < "$LZI_T/$n.on.err"
    if [[ -n $want ]]; then [[ $out == *"$want"* ]] || ok=0
    else [[ $rc != 0 ]] || ok=0; fi
    [[ $err == *"$LZI_IMG_on"* && $err == *"class $LZI_DCLASS cannot be loaded"* ]] || ok=0
    kt_test_start "$t"
    if (( ok )); then kt_test_pass ok
    else kt_test_fail "rc=$rc out=[${out:0:300}] err=[${err:0:400}] image=[$LZI_IMG_on]"; fi
}
