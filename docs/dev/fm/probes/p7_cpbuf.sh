#!/usr/bin/env bash
# Probe P7: is cp -v's stdout line-buffered into a pipe (live per-file progress) or block-buffered?
# usage: p7_cpbuf.sh ROOT
set -u
root=$1
d=$root/p7; rm -rf -- "$d"; mkdir -p -- "$d"
trap 'exit 0' TERM INT
src=$root/p2_1000
run() {   # LABEL CMD...
  local label=$1; shift
  rm -rf -- "$d/out"; mkdir -p -- "$d/out"
  local t0=$EPOCHREALTIME n=0 first='' last='' now
  while IFS= read -r line; do
    now=$(( ${EPOCHREALTIME/./} - ${t0/./} ))
    n=$(( n + 1 )); [[ -z $first ]] && first=$now; last=$now
  done < <("$@" 2>&1)
  local end=$(( ${EPOCHREALTIME/./} - ${t0/./} ))
  printf '%-28s lines=%5d first=%7.1f ms last=%7.1f ms end=%7.1f ms\n' "$label" "$n" "${first:-0}e-3" "${last:-0}e-3" "${end}e-3"
}
run 'cp -rv (pipe)' cp -rv -- "$src" "$d/out/"
run 'stdbuf -oL cp -rv' stdbuf -oL cp -rv -- "$src" "$d/out/"
run 'rm -rv (pipe)' rm -rv -- "$d/out"
rm -rf -- "$d"
