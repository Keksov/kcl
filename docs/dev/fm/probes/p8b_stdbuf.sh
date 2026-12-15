#!/usr/bin/env bash
# Probe P8: does GNU cp -v print a file's line BEFORE or AFTER copying its data?
# A FIFO as the source makes the copy as slow as its writer (cp without -R reads a FIFO).
# usage: p8_cpv_order.sh ROOT
set -u
root=$1
d=$root/p8; rm -rf -- "$d"; mkdir -p -- "$d/dst"
wpid='' cpid=''
cleanup() { [[ -n $wpid ]] && kill "$wpid" 2>/dev/null; [[ -n $cpid ]] && kill "$cpid" 2>/dev/null; rm -rf -- "$d"; }
trap cleanup EXIT
trap 'exit 0' TERM INT
mkfifo "$d/slow" || { echo "no mkfifo"; exit 0; }
printf 'a' > "$d/a"
t0=$EPOCHREALTIME
# the writer: 3 chunks, 1 s apart, then closes
( for k in 1 2 3; do printf 'chunk%d\n' "$k"; sleep 1; done > "$d/slow" ) &
wpid=$!
exec {fd}< <(exec stdbuf -oL cp -v -- "$d/a" "$d/slow" "$d/dst/" 2>&1)
cpid=$!
while IFS= read -r -u "$fd" line; do
  printf '%8.1f ms  %s\n' "$(( ${EPOCHREALTIME/./} - ${t0/./} ))e-3" "${line##*/}"
done
exec {fd}<&-
wait "$wpid" 2>/dev/null; wpid=''
printf '%8.1f ms  (end) dst/slow holds %s bytes\n' "$(( ${EPOCHREALTIME/./} - ${t0/./} ))e-3" "$(stat -c %s -- "$d/dst/slow")"
