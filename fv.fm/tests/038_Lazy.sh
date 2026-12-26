#!/usr/bin/env bash
# 038_Lazy.sh - details on demand (fv.fm._lazy, _det, _need, _lzTick) and the
# count shown while a folder is read (fv.fm._slices, _rdshow), headless. The
# event source is a script as in 034, no time is measured:
#   * a quick listing: the names, kinds and order of a full one, no entry
#     stat-ed; which listings are quick (LAZ, the runtime, the sort order);
#   * the rows of the page and of the next page get their details in idle
#     ticks, nothing else does; the screen is then that of a full read; the
#     reads do not wait meanwhile; a page further down gets them when shown;
#   * a mark, a run, a group, a sort by size or time read what they need: totals
#     and orders are those of a full read; Esc in it: nothing changed;
#   * Ctrl+R keeps the marks and their totals; Ctrl+U; an entry without a stat
#     answer stays, without a size;
#   * the slices: 64 first, more when they are quick; `Reading K of N, Esc
#     stops` in the panel, at the start on the first row, gone afterwards.
# Where find has no -printf no listing is quick: those cases are left out.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
FIX=$TMP/fix
N=()
for (( i = 1; i <= 90; i++ )); do printf -v n 'f%02d' "$i"; N+=("$n"); done
fm_mk "$FIX" d1/ m/ zd/ "${N[@]}"
for (( i = 0; i < 90; i++ )); do
    printf '%*s' "$(( (i * 37 + 5) % 91 ))" '' > "$FIX/${N[i]}"
    printf -v n '%(%Y%m%d%H%M.%S)T' "$(( (i * 53) % 91 * 60 + 1700000000 ))"
    touch -t "$n" "$FIX/${N[i]}"
done
printf '#!/bin/sh\n' > "$FIX/f03"; chmod +x "$FIX/f03"
fm_keys "$TMP/none.keys"

eval "t_ge_$(declare -f fv.drivers.getEvent)"
eval "t_es_$(declare -f tdirectory.entriesStat)"
STN=0 STL=''
tdirectory.entriesStat() { STL+=" $1:$2:$3"; t_es_tdirectory.entriesStat "$@" || return; STN=$(( STN + RESULT )); }
fv.drivers.getEvent() {
    if (( $# )); then WAITS+="$1 "; else WAITS+='- '; fi
    local s a
    if (( IDLE )); then IDLE=$(( IDLE - 1 )); s=none
    else s=${STEPS[SI]-quit} SI=$(( SI + 1 )); fi
    a=${s#* }
    case ${s%% *} in
        idle) IDLE=$(( a - 1 )) ;;
        key) fv.drivers.clearEvent; FV_EV_WHAT=evKeyDown FV_EV_KEY=$a FV_EV_CHAR='' RESULT=evKeyDown; return 0 ;;
        run) eval "$a" ;;
        quit) fv.drivers.clearEvent; FV_EV_WHAT=evCommand FV_EV_COMMAND=cmQuit RESULT=evCommand; return 0 ;;
    esac
    fv.drivers.clearEvent
    FV_EV_WHAT=evNothing RESULT=evNothing
}
script() {   # STEP...: a session on FIX and its folder m (or DL, DR); RC, ERR, FM_GRID, FM_ROW
    STEPS=("$@") SI=0 IDLE=0 WAITS='' FV_VIDEO_RESIZED=0 STN=0 STL='' OUTV=''
    fv.fm.main --fv-headless --fv-keys "$TMP/none.keys" --fv-out "$TMP/fm.out" "${DL:-$FIX}" "${DR:-$FIX/m}" 2>"$TMP/fm.err"
    RC=$?
    ERR=$(<"$TMP/fm.err")
    fm_screen "$TMP/fm.out" 80 24
}
ok() {   # NAME PROBLEM: passes when PROBLEM is empty and the session was clean
    kt_test_start "$1"
    if [[ -z $2 && ${RC:-0} == 0 && -z ${ERR-} ]]; then kt_test_pass ok; else kt_test_fail "${2:-} rc ${RC-} [${ERR-}]"; fi
}
model() { declare -p __FMFV_0_{name,kind,ord,dn,ld} __FV_FM_UP; }
tot() { REPLY="${__FV_FM_MCN[0]}/${__FV_FM_MSZ[0]}"; }
stop() { return 0; }

GLOBSORT=
__FV_FM_LAZ=0; fv.fm._load 0 "$FIX"; full=$(model); ffull=$(declare -p __FMFV_0_{size,mtime,mode})
LZ0=${__FV_FM_LZ[0]}
QUICK=0
tdirectory.entriesBegin "$FIX" T; if tdirectory.entriesKinds T; then QUICK=1; fi

kt_test_section "038: which listings are quick"
e=''
if [[ $LZ0 != 0 ]]; then e+=' LAZ=0'; fi
for q in "1 $QUICK" "93 $QUICK" '94 0' 'x[$(:>pw)] auto' ' auto'; do
    __FV_FM_LAZ=${q% *} w=${q##* }
    if [[ $w == auto ]]; then w=0; if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then w=$QUICK; fi; fi
    fv.fm._load 0 "$FIX"
    if [[ ${__FV_FM_LZ[0]} != "$w" ]]; then e+=" $q:${__FV_FM_LZ[0]}"; fi
done
__FV_FM_LAZ=1
for q in size mtime; do __FV_FM_SORT[0]=$q; fv.fm._load 0 "$FIX"; if [[ ${__FV_FM_LZ[0]} != 0 ]]; then e+=" sort $q"; fi; done
__FV_FM_SORT[0]=name
if [[ -e pw ]]; then e+=' ran'; fi
ok "LAZ entries or more (93 there), not sorted by size or time; LAZ '' or odd: 64 on the Windows runtimes, else never" "$e"

if (( QUICK )); then
kt_test_section "038: a quick listing"
STN=0 STL=''; fv.fm._load 0 "$FIX"; e=''
if [[ $(model) != "$full" ]]; then e+=' model differs'; fi
if [[ -n $STL ]]; then e+=" stat [$STL]"; fi
if [[ "${__FMFV_0_mode[*]}" == *[!'? ']* || ${#__FMFV_0_mode[@]} != "${#__FMFV_0_name[@]}" ]]; then e+=" modes [${__FMFV_0_mode[*]}]"; fi
ok "names, kinds and order of a full read, no entry stat-ed, every mode ?" "$e"
fv.fm._need 0; e=''
if [[ $(declare -p __FMFV_0_{size,mtime,mode}) != "$ffull" || $(model) != "$full" || ${__FV_FM_LZ[0]} != 0 ]]; then e='differ'; fi
ok "fv.fm._need: the five arrays of a full read" "$e"

kt_test_section "038: the rows shown"
__FV_FM_LAZ=0; script 'idle 12' quit; g0=$FM_GRID
script 'key kbEnd' 'idle 12' quit; g1=$FM_GRID
__FV_FM_LAZ=1
script quit; e=''
if [[ -n $STL ]]; then e+=" stat [$STL]"; fi
if [[ ${FM_ROW[7]} != *f02* || ${FM_ROW[7]:0:40} == *2023-* ]]; then e+=" [${FM_ROW[7]}]"; fi
ok "the first paint: the names, no size and no date yet, nothing stat-ed" "$e"
count() { local v; OUTV=0; for v in "${__FMFV_0_mode[@]}"; do if [[ $v == '?' ]]; then OUTV=$(( OUTV + 1 )); fi; done; }
script 'idle 12' 'run count; OUTV+=" ${#__FMFV_0_mode[@]} ${__FV_FM_LZ[0]}"' quit; e=''
if [[ $FM_GRID != "$g0" ]]; then e+=' the screen differs'; fi
# (a page has 17 rows: the first two are 34, one of them `..`)
if [[ $STN != 33 || $OUTV != '60 94 1' ]]; then e+=" read $STN [$OUTV]"; fi
ok "idle ticks: the screen of a full read; two pages (33 entries) stat-ed, no more" "$e"
e=''
if ! [[ $WAITS =~ ^-\ (0\ )+(-\ )+$ ]]; then e="[$WAITS]"; fi
ok "the reads do not wait while there is something to read, then they do" "$e"
script 'idle 12' 'key kbEnd' 'idle 12' quit; e=''
if [[ $FM_GRID != "$g1" ]]; then e+=' the screen differs'; fi
ok "End, and idle ticks: the last page's rows too" "$e"

kt_test_section "038: what needs the details"
script 'run fv.fm._mark 0 1 f50 f07 zd; tot; OUTV=$REPLY$STL' quit; e=''
if [[ $OUTV != "3/$(( (49 * 37 + 5) % 91 + (6 * 37 + 5) % 91 )) fmlz:0:1 fmlz:0:1 fmlz:0:1" ]]; then e="[$OUTV]"; fi
ok "a mark reads its entry: the totals" "$e"
__FV_FM_LAZ=0; fv.fm._load 0 "$FIX"; fv.fm._markAll 0 1; tot; a=$REPLY
for q in size mtime; do fv.fm._set 0 sort "$q"; a+=" ${__FMFV_0_dn[*]}"; done
fv.fm._set 0 sort name
__FV_FM_LAZ=1; fv.fm._load 0 "$FIX"; fv.fm._markAll 0 1; tot; b=$REPLY
for q in size mtime; do fv.fm._load 0 "$FIX"; fv.fm._set 0 sort "$q"; b+=" ${__FMFV_0_dn[*]}"; __FV_FM_SORT[0]=name; done
RC=0 ERR=''; e=''; if [[ $a != "$b" ]]; then e="[$a] [$b]"; fi
ok "all marked, sorted by size, by time: as after a full read" "$e"

fv.fm._load 0 "$FIX"; a="$(model) $(declare -p __FMFV_0_{size,mode,marks})"
__FV_FM_SLICE=10 __FV_FM_POLL=stop e=''
fv.fm._set 0 sort size; if [[ ${__FV_FM_SORT[0]} != name ]]; then e+=' sort'; fi
fv.fm._markAll 0 1; tot; if [[ $REPLY != 0/0 ]]; then e+=" marks $REPLY"; fi
fv.fm._sel 0 i; tot; if [[ $REPLY != 0/0 ]]; then e+=" sel $REPLY"; fi
if [[ "$(model) $(declare -p __FMFV_0_{size,mode,marks})" != "$a" || ${__FV_FM_LZ[0]} != 1 || ${__FV_FM_INC[0]} != 0 ]]; then e+=' changed'; fi
__FV_FM_SLICE='' __FV_FM_POLL=fv.fm._pollEsc
ok "stopped by Esc: the order, the marks and the listing as they were" "$e"

fv.fm._mark 0 1 f10 f11; tot; a=$REPLY
fv.fm._refresh 0; tot; e=''
if [[ $a != 2/* || $REPLY != "$a" || ${__FV_FM_LZ[0]} != 0 ]]; then e="[$a] [$REPLY] ${__FV_FM_LZ[0]}"; fi
fv.fm._markAll 0 0; fv.fm._refresh 0; if [[ ${__FV_FM_LZ[0]} != 1 ]]; then e+=' not quick again'; fi
ok "read again with marks: a full read, the same totals; without: a quick one" "$e"

fv.fm._load 1 "$FIX/m"; fv.fm._swap; e="${__FV_FM_LZ[*]}"; fv.fm._det 1 1
if [[ $e == '0 1' && ${__FMFV_1_mode[1]} != '?' ]]; then e=''; fi
ok "Ctrl+U: the other panel's listing is the quick one now" "$e"

stat() {   # (f20 is there, but stat cannot read it)
    local -a a=()
    local x r=0
    for x; do if [[ $x == f20 ]]; then r=1; else a+=("$x"); fi; done
    command stat "${a[@]}" || r=1
    return "$r"
}
fv.fm._load 0 "$FIX"; fv.fm._det 0 "${!__FMFV_0_name[@]}"; e='not there'
unset -f stat
for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == f20 ]]; then e="${__FMFV_0_kind[i]}:${__FMFV_0_size[i]}:${__FMFV_0_mode[i]}"; fi; done
if [[ $e == f:: && "${__FMFV_0_mode[*]}" != *'?'* ]]; then e=''; fi
ok "an entry stat has no answer for stays, without a size, and is not asked for again" "$e"

if [[ -x $FIX/f03 ]]; then
    eval "t_ex_$(declare -f fv.fm._exec)"
    fv.fm._exec() { OUTV=$2; }
    script 'run fv.fm._focus 0 f03' 'run fv.fm._enter 0 1' quit; e=''
    if [[ $OUTV != ./f03 ]]; then e="[$OUTV]"; fi
    ok "Enter on an executable file whose mode was not read yet runs it" "$e"
    fv.fm._exec() { t_ex_fv.fm._exec "$@"; }
fi
fi

kt_test_section "038: slices, and the count"
__FV_FM_LAZ=0 RC=0 ERR=''
STL='' __FV_FM_SLT=800000000; fv.fm._load 0 "$FIX"; e=''
if [[ $STL != ' __FMFV_0:0:64 __FMFV_0:64:512' ]]; then e="[$STL]"; fi
__FV_FM_SLT=1; STL=''; fv.fm._load 0 "$FIX"
if [[ $STL != ' __FMFV_0:0:64 __FMFV_0:64:16 __FMFV_0:80:16' ]]; then e+=" [$STL]"; fi
__FV_FM_SLT=200000
ok "SLICE '': 64 entries, then eight times as many when it was quick, 16 when it was very slow" "$e"

__FV_FM_SLICE=40 __FV_FM_RDW=0
script quit; e=''
out=$(<"$TMP/fm.out")
if [[ $out != *'Reading 40 of 93, Esc stops'* || $FM_GRID == *Reading* ]]; then e='no count, or it stays'; fi
ok "the start: the count while the first folder is read, gone from the first frame" "$e"
DL=$FIX/m DR=$FIX; script quit; DL='' DR='' e=''
out=$(<"$TMP/fm.out")
if [[ $out != *'Reading 40 of 93, Esc stops'* || $FM_GRID == *Reading* ]]; then e='no count, or it stays'; fi
ok "the same for the right panel's folder" "$e"
# (the frames up to the last count of the second read)
eval "t_us_$(declare -f fv.video.updateScreen)"
fv.video.updateScreen() {
    t_us_fv.video.updateScreen "$@" || return
    if [[ -n $__FV_FM_RDT ]] && (( SI )); then cp "$TMP/fm.out" "$TMP/mid.out"; fi
}
script 'run fv.fm._reread 0' 'idle 1' quit; e=''
if [[ $FM_GRID == *Reading* ]]; then e=' it stays'; fi
fm_screen "$TMP/mid.out" 80 24
if [[ ${FM_ROW[20]:0:40} != *'Reading 80 of 93, Esc stops '* || ${FM_ROW[20]:40} == *Reading* ]]; then e+=" [${FM_ROW[20]}]"; fi
ok "Ctrl+R: the count in the panel's entry row, on the screen while the read runs" "$e"
__FV_FM_RDW=60000000
script 'run fv.fm._reread 0' quit; e=''; out=$(<"$TMP/fm.out"); if [[ $out == *Reading* ]]; then e='shown'; fi
ok "a read shorter than RDW shows nothing" "$e"
