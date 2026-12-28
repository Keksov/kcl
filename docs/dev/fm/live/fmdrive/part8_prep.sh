#!/usr/bin/env bash
# part8_prep.sh [marks] - sourced by the scenarios of LIVE_FM part 8 after the session block: the
# folders of small programs, no RAN, no bookmarks (marks: the three bookmarks of step 8.3)
case ${T-} in
*/Temp/kfmlive)
    mkdir -p "$T/prog" "$T/gone"
    for i in {10..40}; do printf '#!/bin/sh\necho ran >> "%s/RAN"\n' "$T" > "$T/prog/p$i"; done
    chmod +x "$T/prog/"p*
    rm -f "$T/RAN" "$T/settings.bookmarks"
    if [[ ${1-} == marks ]]; then
        { echo '# kbool bookmarks 1'
          for i in left prog gone; do printf 'item=%s\nletter=%s\nvalue=%s\n' "$i" "${i:0:1}" "$T/$i"; done; } > "$T/settings.bookmarks"
    fi
    echo READY > "$R/prep.txt" ;;
*) echo "no session block: T=${T-}" ;;
esac
ran() { if [[ -e $T/RAN ]]; then echo "A PROGRAM WAS RUN"; else echo "nothing was run"; fi > "$R/$1"; }
