#!/usr/bin/env bash
# ld_remote.sh -- the remote side of livedrive.ps1's ssh units (LIVE_CHECKS.md step 48: steps
# 29-33 and 41-47 on a Linux terminal over ssh). The driver runs it over its own ssh calls (the
# options vmlab.sh uses); the WT tab's shell writes the evidence files into a remote run folder
# (R=~/ldrun/STAMP), this script hands them to the host and does step 33's kill "from another
# window". Plain bash 4+; GNU base64 and procps' ps (Linux).
#
#     bash ld_remote.sh dump DIR [NAME...]        remove the files NAME of DIR first (the driver's
#                                                 rm of a step's old evidence), then every regular
#                                                 file of DIR: 'F NAME', its bytes in base64 on one
#                                                 line; 'END' last ('NODIR' when DIR is missing)
#     bash ld_remote.sh kill DIR TAG PATTERN      stop the client of step TAG: the one child of the
#                                                 window's shell (DIR/shell.pid) whose command line
#                                                 matches the ERE PATTERN, with SIGTERM (`kill PID`);
#                                                 then watch its descendants end (8 s; left ones get
#                                                 SIGKILL) and the shell live on (4 s). The lines go
#                                                 to DIR/kill_TAG.txt (below)
#
# kill_TAG.txt:  client PID ARGS / desc PID... / killed / gone MS | lingered PID... /
#                shell alive PID | shell gone MS      (MS: milliseconds after the kill)
#                nokill WHY                           (no client stopped)
set -u

name_ok() { [[ $1 =~ ^[A-Za-z0-9._-]+$ && $1 != .* ]]; }

# the descendants of PID (children first), from procps' ps
descendants() {
    local c
    for c in $(ps -o pid= --ppid "$1" 2>/dev/null); do
        printf '%s\n' "$c"
        descendants "$c"
    done
}

now_ms() { local t=${EPOCHREALTIME/[.,]/}; printf '%s' "${t:0:${#t}-3}"; }

cmd=${1-}
case $cmd in
    dump)
        dir=${2-}
        [[ -n $dir ]] || { echo 'usage: ld_remote.sh dump DIR [NAME...]' >&2; exit 2; }
        cd "$dir" 2>/dev/null || { echo NODIR; exit 0; }
        for f in "${@:3}"; do name_ok "$f" && rm -f -- "$f"; done
        for f in *; do
            [[ -f $f ]] && name_ok "$f" || continue
            printf 'F %s\n' "$f"
            base64 -w0 < "$f"
            printf '\n'
        done
        echo END
        ;;
    kill)
        dir=${2-} tag=${3-} pat=${4-}
        [[ -n $dir && -n $pat ]] && name_ok "$tag" || { echo 'usage: ld_remote.sh kill DIR TAG PATTERN' >&2; exit 2; }
        out=$dir/kill_$tag.txt
        : > "$out" || exit 1
        sh=$(cat "$dir/shell.pid" 2>/dev/null)
        [[ $sh =~ ^[0-9]+$ ]] || { echo "nokill no shell.pid in $dir" >> "$out"; exit 0; }
        mapfile -t cands < <(ps -o pid=,args= --ppid "$sh" 2>/dev/null | awk -v p="$pat" '{ a = $0; sub(/^ *[0-9]+ +/, "", a); if (a ~ p) print $1 }')
        if (( ${#cands[@]} != 1 )); then
            echo "nokill ${#cands[@]} children of the shell $sh match /$pat/: $(ps -o pid=,args= --ppid "$sh" 2>/dev/null | tr '\n' ';')" >> "$out"
            exit 0
        fi
        pid=${cands[0]}
        mapfile -t desc < <(descendants "$pid")
        echo "client $pid $(ps -o args= -p "$pid" 2>/dev/null)" >> "$out"
        echo "desc ${desc[*]}" >> "$out"
        t0=$(now_ms)
        kill "$pid" 2>/dev/null || { echo "nokill kill $pid failed" >> "$out"; exit 0; }
        echo killed >> "$out"
        left=("${desc[@]}")
        while (( $(now_ms) - t0 < 8000 )); do
            keep=()
            for p in "${left[@]}"; do kill -0 "$p" 2>/dev/null && keep+=("$p"); done
            left=("${keep[@]}")
            (( ${#left[@]} )) || break
            sleep 0.05
        done
        if (( ${#left[@]} )); then
            echo "lingered ${left[*]}" >> "$out"
            kill -KILL "${left[@]}" 2>/dev/null
        else
            echo "gone $(( $(now_ms) - t0 ))" >> "$out"
        fi
        # the window's shell must live on: watched 4 s with no input
        t1=$(now_ms)
        while (( $(now_ms) - t1 < 4000 )); do
            kill -0 "$sh" 2>/dev/null || { echo "shell gone $(( $(now_ms) - t0 ))" >> "$out"; exit 0; }
            sleep 0.1
        done
        echo "shell alive $sh" >> "$out"
        ;;
    *)
        echo 'usage: ld_remote.sh dump DIR [NAME...] | kill DIR TAG PATTERN' >&2
        exit 2
        ;;
esac
