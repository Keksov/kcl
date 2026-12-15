#!/usr/bin/env bash
# Probe P5: cost of file operations per fork on this runtime (ROUGH laptop numbers).
# usage: p5_ops.sh ROOT
set -u
root=$1
trap 'exit 0' TERM INT
ms() { printf '%-48s %8.1f ms\n' "$1" "$(( (${3/./} - ${2/./}) ))e-3"; }
src=$root/p5_src; d1=$root/p5_d1; d2=$root/p5_d2; d3=$root/p5_d3
rm -rf -- "$src" "$d1" "$d2" "$d3"; mkdir -p -- "$src" "$d1" "$d2" "$d3"
for (( i = 0; i < 100; i++ )); do printf 'x%.0s' {1..100} > "$src/f$i"; done
shopt -s nullglob
f=( "$src"/* )

t0=$EPOCHREALTIME
for p in "${f[@]}"; do cp -p -- "$p" "$d1/" || echo "cp failed $p"; done
t1=$EPOCHREALTIME
ms "100 x cp (one fork per file)" $t0 $t1

t0=$EPOCHREALTIME
cp -p -- "${f[@]}" "$d2/"
t1=$EPOCHREALTIME
ms "1 x cp of 100 files" $t0 $t1

# bash-only copy of a small text file (no fork): read -N + printf, NOT byte-safe for NUL
t0=$EPOCHREALTIME
for p in "${f[@]}"; do
  IFS= read -r -d '' -N 1048576 buf < "$p" || :
  printf '%s' "$buf" > "$d3/${p##*/}"
done
t1=$EPOCHREALTIME
ms "100 x in-bash copy (read -N, no fork)" $t0 $t1

# cp -v to a pipe: per-file progress lines from ONE process
t0=$EPOCHREALTIME
rm -rf -- "$d2"; mkdir -p -- "$d2"
cnt=0
while IFS= read -r line; do cnt=$(( cnt + 1 )); done < <(cp -v -p -- "${f[@]}" "$d2/" 2>&1)
t1=$EPOCHREALTIME
ms "1 x cp -v, $cnt progress lines read" $t0 $t1

# one rm per file vs one rm for all
t0=$EPOCHREALTIME
for p in "$d1"/*; do rm -f -- "$p"; done
t1=$EPOCHREALTIME
ms "100 x rm" $t0 $t1
t0=$EPOCHREALTIME
rm -f -- "$d2"/*
t1=$EPOCHREALTIME
ms "1 x rm of 100" $t0 $t1

# device numbers: same drive vs another drive (cross-device detection with one stat)
stat -c '%d %m %n' -- "$root" /c /tmp / 2>&1
[[ -d /d ]] && stat -c '%d %m %n' -- /d 2>&1
df -P -- "$root" /tmp 2>&1 | tail -n +2
