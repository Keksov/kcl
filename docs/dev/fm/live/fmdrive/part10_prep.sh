#!/usr/bin/env bash
# part10_prep.sh - sourced by the scenarios of LIVE_FM part 10 after the session block: three places, a
# folder of small programs (what a second click must not run), settings of its own in the run folder
case ${T-} in
*/Temp/kfmlive)
    export T KFM_SETTINGS="$R/settings"
    mkdir -p "$T/prog" "$T/places/alpha" "$T/places/beta" "$T/places/gone"
    for i in {10..40}; do printf '#!/bin/sh\necho ran >> "%s/RAN"\n' "$T" > "$T/prog/p$i"; done
    chmod +x "$T/prog/"p*
    rm -f "$T/RAN"
    echo READY > "$R/prep.txt" ;;
*) echo "no session block: T=${T-}" ;;
esac
ran() { if [[ -e $T/RAN ]]; then echo "A PROGRAM WAS RUN"; else echo "nothing was run"; fi > "$R/$1"; }
