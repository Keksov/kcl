#!/usr/bin/env bash
# 030_GetHeld.sh - the member Get when what was just unpacked cannot be moved into the folder: on Windows a scanner
# has it open for a moment. An `mv` of the test's own stands for it: it leaves the entry HELD where it is, HOLDS times.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
arcs "$TMP/a" <<'ARCS'
zinit; ze a d=1; ze b d=22; ze d/x d=333; zend > good.zip
ARCS
mkdir "$TMP/bin"
export MV_LOG=$TMP/mv.log MV_REAL HELD='' HOLDS=0
MV_REAL=$(type -P mv)
printf '#!%s\n' "$BASH" > "$TMP/bin/mv"
cat >> "$TMP/bin/mv" <<'MV'
# mv -n -- ITEM... DIR/
n=0 a=()
if [[ -f $MV_LOG ]]; then n=$(wc -l < "$MV_LOG"); fi
echo "$#" >> "$MV_LOG"
for i in "${@:3:$# - 3}"; do
    if [[ ${i##*/} == "$HELD" ]] && (( n < HOLDS )); then echo "mv: $i: Device or resource busy" >&2; else a+=("$i"); fi
done
if (( ! ${#a[@]} )); then exit 1; fi
"$MV_REAL" -n -- "${a[@]}" "${@: -1}"
(( ${#a[@]} == $# - 3 ))
MV
chmod +x "$TMP/bin/mv"
# (each wait seen; STOP 1: an Esc in it)
SL=0 STOP=0
eval "t_ad_$(declare -f tjob.add)"
tjob.add() {
    if [[ " $* " == *' sleep '* ]]; then
        SL=$(( SL + 1 ))
        if (( STOP )); then AT=$(( RUNS + 1 )) DO='tjob.cancel'; fi
    fi
    t_ad_tjob.add "$@"
}
# h HELD HOLDS NAME... - Get with that `mv`; R, and how often `mv` ran and was waited for
h() {
    HELD=$1 HOLDS=$2
    shift 2
    : > "$MV_LOG"
    SL=0 AT=0
    g "$P" "$@"
    R+=" mv $(grep -c . "$MV_LOG") waits $SL"
}
BUSY='it cannot be brought into the folder: another program may have it open'

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
opn "$TMP/a/good.zip"; rd "$P"
PATH=$TMP/bin:$PATH; hash -r
kt_test_section "030: as on Windows"
__FV_FA_WIN=1
h '' 0 a b d; is "nothing is held: one mv, no wait" "$R" "0 / a=1 b=22 d/ d/x=333 /  mv 1 waits 0"
h d 2 a b d; is "a folder is held for a moment: it comes, no reason" "$R" "0 / a=1 b=22 d/ d/x=333 /  mv 3 waits 2"
h b 99 a b; is "a file is held for long: the other is there, and the reason" "$R" "0 / a=1 / 1:$BUSY| mv 5 waits 4"
STOP=1; h b 99 a b; STOP=0; t "Esc in the wait" "2 / * mv 1 waits 1"
AT=0
# (b is there: put there by the test when the unpacking is done)
g_b() { AT=1 DO='echo mine > "$D/b"'; g "$P" a b; AT=0; }
: > "$MV_LOG"; SL=0 HOLDS=0; g_b
is "the name is there: no wait, and that reason" "$R waits $SL" "0 / a=1 b=mine / 1:it cannot be brought into the folder; another entry may have its name here| waits 0"

kt_test_section "030: as elsewhere"
__FV_FA_WIN=0
h b 99 a b; is "told at once" "$R" "0 / a=1 / 1:it cannot be brought into the folder| mv 1 waits 0"
c Close; left "$O"; is "nothing is left" "$R" ''
fi
kt_test_log "030_GetHeld.sh completed"
