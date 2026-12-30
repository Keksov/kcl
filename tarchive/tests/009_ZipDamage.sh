#!/usr/bin/env bash
# ZipDamage - a zip with bytes changed at random: each time an answer, soon: entries, or a
# reason; never a hang, never a word of awk or sh, never half an array.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init ZipDamage "$0" "$@"
cd "$TMP" || exit 1
export KCL_7Z=/nowhere/7z TZ=UTC0

zinit
xut 1000000000; ut=$R; xnt 1100000000; nt=$R; xup x 5
ze f os=3 mode=100644 d=abc x="$ut$nt"; ze d/ os=3 mode=40755; ze d/x x="$R" c=remark; ze $'\217' x="$nt"; ze last
zend c=bye z64=1 > a.zip; zend c=bye > b.zip
RANDOM=${TAR_SEED:-7}
kt_test_start "changed bytes: entries or a reason"
bad='' good=0 n=0
for (( k = 0; k < 40; k++ )); do
    f=a.zip
    if (( k % 2 )); then f=b.zip; fi
    s=$(wc -c < $f)
    # (one to three bytes, half of them in the last 250: the directory and the records)
    cp $f t.zip
    said=''
    for (( j = 0; j <= RANDOM % 3; j++ )); do
        at=$(( RANDOM % 2 ? s - 1 - RANDOM % 250 : RANDOM % s ))
        v=$(( RANDOM % 3 ? RANDOM % 256 : 255 ))
        printf -v o '\\%03o' "$v"
        printf "$o" | dd of=t.zip bs=1 seek="$at" conv=notrunc 2>/dev/null
        said+=" $at=$v"
    done
    # (a machine can stand still for a while: only what is slow each time is the zip's doing)
    for try in 1 2 3 slow; do
        t=$SECONDS
        tarchive.listJob t.zip W; rc=$?
        if (( ! rc )); then "${W[@]}" > out 2> err; fi
        if (( SECONDS - t < 5 )); then break; fi
    done
    if [[ $try == slow ]]; then bad+=" [$f$said: slow]"; fi
    if (( rc )); then R="$rc $RESULT"
    else
        unset -v ${!A_*}
        call listRead out A
        if [[ -s err ]]; then bad+=" [$f$said: $(head -c 200 err)]"; fi
    fi
    case $R in
        "0 ${#A_name[@]}") good=$(( good + 1 ))
            for i in "${A_kind[@]}"; do [[ $i == [fdlo] ]] || bad+=" [$f$said: kind $i]"; done
            for i in "${A_size[@]}" "${A_mtime[@]}" "${A_mode[@]}"; do [[ $i != *[!0-9-]* ]] || bad+=" [$f$said: number $i]"; done ;;
        "1 "?*) n=$(( n + 1 )) ;;
        *) bad+=" [$f$said: $R]" ;;
    esac
done
if [[ -z $bad ]] && (( good && n )); then kt_test_pass "$good listed, $n refused"; else kt_test_fail "$bad ($good listed, $n refused)"; fi
kt_test_log "009_ZipDamage.sh completed"
