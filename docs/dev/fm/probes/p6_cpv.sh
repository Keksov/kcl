#!/usr/bin/env bash
# Probe P6: when does GNU cp -v print its line (before or after the data), and what
# does a killed cp leave behind? Also dd status=progress output shape.
# usage: p6_cpv.sh ROOT
set -u
root=$1
d=$root/p6; rm -rf -- "$d"; mkdir -p -- "$d/dst" "$d/dst2"
kids=()
cleanup() { local p; for p in "${kids[@]}"; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT
trap 'exit 0' TERM INT
dd if=/dev/urandom of="$d/big1" bs=1M count=400 status=none
dd if=/dev/urandom of="$d/big2" bs=1M count=400 status=none
printf 'small' > "$d/small"
t0=$EPOCHREALTIME
while IFS= read -r line; do
  printf '%8.1f ms  %s\n' "$(( ${EPOCHREALTIME/./} - ${t0/./} ))e-3" "$line"
done < <(cp -v -- "$d/big1" "$d/small" "$d/big2" "$d/dst/" 2>&1)
printf '%8.1f ms  (cp ended)\n' "$(( ${EPOCHREALTIME/./} - ${t0/./} ))e-3"

# kill mid-copy: what is left in dst2?
exec {fd}< <(exec cp -v -- "$d/big1" "$d/big2" "$d/dst2/" 2>&1)
cpid=$!
kids+=( "$cpid" )
IFS= read -r -t 5 -u "$fd" first || :
echo "first line: ${first:-<none>}"
kill "$cpid" 2>/dev/null
wait "$cpid" 2>/dev/null
echo "cp rc after kill: $?"
exec {fd}<&-
ls -l -- "$d/dst2" | tail -n +2

# dd progress shape (stderr, CR separated)
dd if="$d/big1" of="$d/dst2/ddcopy" bs=1M status=progress 2>&1 | od -c | head -8
rm -rf -- "$d"
