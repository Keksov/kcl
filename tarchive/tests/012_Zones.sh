#!/usr/bin/env bash
# Zones - the local times of a zip become the right seconds in every zone, over the changes
# of summer time too, through both drivers; exact times are left alone.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Zones "$0" "$@"
cd "$TMP" || exit 1
export TZ
# off TIME: O = the minutes that the zone adds to UTC then, by the clock (%z of macOS is wrong for some years)
off() {
    local h m
    printf -v h '%(%H)T' "$1"; printf -v m '%(%M)T' "$1"
    O=$(( (10#$h * 60 + 10#$m - $1 / 60 % 1440 + 2040) % 1440 - 600 ))
}

SEVEN='' OLD=''
# (OLD is kept: a call with another KCL_7Z forgets it)
if seven "the zones through 7-Zip"; then SEVEN=${KCL_7Z-} OLD=${__TAR_7Z[old]}; else SEVEN=none; fi
for TZ in UTC0 EST5EDT,M3.2.0,M11.1.0 NZST-12NZDT,M9.5.0,M4.1.0/3 '<+0545>-5:45' '<-0930>9:30' Europe/Berlin America/New_York Australia/Lord_Howe Africa/Casablanca; do
    # moments of 1980 to 2039; at each change of the offset the hours around it
    zinit; w='' n=0
    t=320000000
    while (( t < 2200000000 )); do
        ts=("$t")
        off "$t"; a=$O; off $(( t + 5000000 ))
        if (( O != a )) && (( n < 40 )); then
            lo=$(( t / 2 )) hi=$(( t / 2 + 2500000 ))
            while (( hi - lo > 1 )); do m=$(( (lo + hi) / 2 )); off $(( m * 2 )); if (( O == a )); then lo=$m; else hi=$m; fi; done
            # (not in the hour that is there twice: which of the two is not known)
            ts+=($(( hi * 2 - 7400 )) $(( hi * 2 )) $(( hi * 2 + 7400 )))
            off $(( hi * 2 ))
            if (( O > a )); then ts+=($(( hi * 2 - 2 ))); else ts[2]=$(( hi * 2 + 3600 )); fi
        fi
        for s in "${ts[@]}"; do
            printf -v l '%(%Y %m %d %H %M %S)T' "$s"
            read -r Y M D H I S <<< "$l"
            printf -v N1 '%03d' "$n"; n=$(( n + 1 ))
            ze "$N1" y=$(( (Y - 1980) << 9 | 10#$M << 5 | 10#$D )) t=$(( 10#$H << 11 | 10#$I << 5 | 10#$S / 2 ))
            w+="$N1|$(( s / 2 * 2 ))"$'\n'
        done
        t=$(( t + 52000013 ))
    done
    xut 1000000001; ze exact x="$R"
    zend > t.zip
    KCL_7Z=/nowhere/7z listing "$TZ, the zip's directory" t.zip "${w}exact|1000000001" mtime
    if [[ $SEVEN == none ]]; then continue; fi
    if [[ -z $OLD ]]; then listing "$TZ, 7-Zip" t.zip "${w}exact|1000000001" mtime
    else
        # (it does not say that a time is exact)
        call list t.zip A; rows A name mtime; is "$TZ, 7-Zip" "${R%exact|*}" "$w"
    fi
done

TZ=EST5EDT,M3.2.0,M11.1.0
zinit; ze twice y=$(( 46 << 9 | 11 << 5 | 1 )) t=$(( 1 << 11 | 30 << 5 )); zend > t.zip
KCL_7Z=/nowhere/7z listing "an hour that is there twice is the first one" t.zip 'twice|1793511000' mtime

r=''
for i in "0 1970 001 00 00" "0 1969 365 23 08" "1782921599 2026 182 12 09" "951868800 2000 061 09 08" "4107542400 2100 060 08 09"; do tarchive._offset "${i%% *}" "${i#* }"; r+="$REPLY "; done
is "the offset from the fields" "$r" "0 -3120 -13800 32880 29340 "

kt_test_start "without a zone of the shell's: that of the system"
unset -v TZ
zinit; ze x; zend > t.zip
KCL_7Z=/nowhere/7z call list t.zip A
printf -v R '%(%Y-%m-%d %H:%M:%S)T' "${A_mtime[0]}"
if [[ $R == "2026-07-01 12:00:00" ]]; then kt_test_pass "${A_mtime[0]}"; else kt_test_fail "$R"; fi
if [[ $SEVEN != none ]]; then
    zinit; ze x; xut 1000000001; ze y x="$R"; zend > t.zip
    call list t.zip B; is "... through 7-Zip" "${B_mtime[0]}" "${A_mtime[0]}"
    if [[ -z $OLD ]]; then is "... an exact time too" "${B_mtime[1]}" 1000000001; fi
fi
if [[ $SEVEN != none ]]; then
    # native 7-Zip goes by the zone of Windows, whatever TZ says
    b64 odd.7z > o.7z
    cat > tz.sh <<'SH'
source "$1"; f() { local -x TZ=UTC0; tarchive.list "$2" A || A_mtime=("$RESULT"); }
g() { tarchive.list "$2" A || A_mtime=("$RESULT"); }
"$3" "$@"; printf '%s\n' "${A_mtime[@]}" | sort -u | sed '/^$/d'
SH
    zinit; xut 1782907200; ze a x="$R" t=0; zend > t.zip
    for i in t.zip o.7z; do
        if [[ $i == o.7z && ${__TAR_7Z[how]} != native ]]; then skip "times of a 7z" "no native 7-Zip"; continue; fi
        is "$i: a local TZ over an outer one" "$(TZ=JST-9 "$BASH" tz.sh "$UNIT" "$i" f 2>&1)" 1782907200
        is "$i: a readonly TZ" "$(TZ=JST-9 "$BASH" -c 'readonly TZ; . ./tz.sh "$@"' x "$UNIT" "$i" g 2>&1)" 1782907200
    done
fi
kt_test_log "012_Zones.sh completed"
