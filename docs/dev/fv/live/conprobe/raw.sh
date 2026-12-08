#!/bin/bash
# raw.sh LOG READY — mouse mode on as fv.mouse sets it (1000 1002 1006), then every byte with its
# time, read one at a time as fv.keyboard reads (read -t 0 first, then -n1 [-t]); ends on 'q'
# or after 60 s
log=$1 ready=$2
exec 3>"$log"
stty raw -echo
printf '\e[?1000h\e[?1002h\e[?1006h'
echo "TERM=[${TERM-unset}] NO_COLOR=[${NO_COLOR-unset}] bash $BASH_VERSION" > "$ready"
end=$((SECONDS + 60))
while (( SECONDS < end )); do
    c=''
    if IFS= read -r -n1 -d '' -t 1 c; then
        printf '%s %d\n' "$EPOCHREALTIME" "'$c" >&3
        [[ $c == q ]] && break
    fi
done
printf '\e[?1006l\e[?1002l\e[?1000l'
stty sane
