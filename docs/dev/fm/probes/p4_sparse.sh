#!/usr/bin/env bash
# Probe P4: does a sparse-indexed-array sort stay ~linear up to 100k random keys? (memory only, ROUGH)
set -u
trap 'exit 0' TERM INT
ms() { printf '%-44s %8.1f ms\n' "$1" "$(( (${3/./} - ${2/./}) ))e-3"; }
for n in 10000 30000 100000; do
  keys=()
  RANDOM=42
  for (( i = 0; i < n; i++ )); do keys[i]=$(( (RANDOM * 32768 + RANDOM) * 8 )); done
  t0=$EPOCHREALTIME
  declare -a sp=()
  for (( i = 0; i < n; i++ )); do sp[keys[i] * 1000000 + i]=$i; done
  out=( "${sp[@]}" )
  t1=$EPOCHREALTIME
  ms "random keys n=$n" $t0 $t1
  unset sp
  # ascending keys (already sorted input)
  t0=$EPOCHREALTIME
  declare -a sp=()
  for (( i = 0; i < n; i++ )); do sp[i * 1000 + 7]=$i; done
  out=( "${sp[@]}" )
  t1=$EPOCHREALTIME
  ms "ascending keys n=$n" $t0 $t1
  unset sp
  # descending keys
  t0=$EPOCHREALTIME
  declare -a sp=()
  for (( i = 0; i < n; i++ )); do sp[(n - i) * 1000 + 7]=$i; done
  out=( "${sp[@]}" )
  t1=$EPOCHREALTIME
  ms "descending keys n=$n" $t0 $t1
  unset sp
done
