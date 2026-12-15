#!/usr/bin/env bash
# Probe P3: cheaper bulk listing shapes than getEntriesInfo's per-entry helper (ROUGH laptop numbers).
# usage: p3_fast.sh DIR
set -u
d=$1
trap 'exit 0' TERM INT
ms() { printf '%-44s %8.1f ms\n' "$1" "$(( (${3/./} - ${2/./}) ))e-3"; }
shopt -s nullglob dotglob

# A. glob relative names inside the dir (no long prefix), one stat fork with relative paths
t0=$EPOCHREALTIME
names=()
pushd -- "$d" >/dev/null
names=( * )
out=$(stat -c '%s %Y %f' -- "${names[@]}" 2>/dev/null)
popd >/dev/null
t1=$EPOCHREALTIME
ms "A glob+stat relative (${#names[@]})" $t0 $t1

# B. split into tokens
t0=$EPOCHREALTIME
tok=( $out )
t1=$EPOCHREALTIME
ms "B split ${#tok[@]} tokens" $t0 $t1

# C. one tight loop: kind + size + mtime arrays, no function call per entry
t0=$EPOCHREALTIME
kind=() size=() mtime=() mode=()
n=${#names[@]}
for (( i = 0, k = 0; i < n; i++, k += 3 )); do
  size[i]=${tok[k]}
  mtime[i]=${tok[k+1]}
  (( m = 16#${tok[k+2]} ))
  case $(( m & 0170000 )) in
    16384) kind[i]=d ;; 32768) kind[i]=f ;; 40960) kind[i]=l ;; *) kind[i]=o ;;
  esac
  mode[i]=$(( m & 07777 ))
done
t1=$EPOCHREALTIME
ms "C tight loop over $n entries" $t0 $t1

# D. GNU find -printf, NUL separated, one fork, no argv
if find "$d" -maxdepth 0 -printf '' 2>/dev/null; then
  t0=$EPOCHREALTIME
  mapfile -d '' -t rec < <(find "$d" -mindepth 1 -maxdepth 1 -printf '%y %s %T@ %m %P\0' 2>/dev/null)
  t1=$EPOCHREALTIME
  ms "D find -printf + mapfile (${#rec[@]})" $t0 $t1
fi

# E. kinds only from the glob with [[ -d ]] per entry (no stat at all)
t0=$EPOCHREALTIME
pushd -- "$d" >/dev/null
dk=()
for (( i = 0; i < n; i++ )); do [[ -d ${names[i]} ]] && dk[i]=d || dk[i]=f; done
popd >/dev/null
t1=$EPOCHREALTIME
ms "E [[ -d ]] per entry" $t0 $t1

# F. directories by a second glob with a trailing slash (one glob)
t0=$EPOCHREALTIME
pushd -- "$d" >/dev/null
dirs=( */ )
popd >/dev/null
t1=$EPOCHREALTIME
ms "F glob */ (${#dirs[@]} dirs)" $t0 $t1
