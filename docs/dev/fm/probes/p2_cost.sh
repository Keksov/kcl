#!/usr/bin/env bash
# Probe P2: rough cost of listing and sorting N entries (laptop: ORDER OF MAGNITUDE ONLY).
# usage: p2_cost.sh ROOT N
set -u
root=$1 n=$2
trap 'exit 0' TERM INT
source /c/projects/kkbot/kbool/kbool.sh
kk.uses tdirectory tarray
d=$root/p2_$n
if [[ ! -d $d ]]; then
  mkdir -p -- "$d"
  t0=$EPOCHREALTIME
  for (( i = 0; i < n; i++ )); do
    printf -v nm 'file_%06d_%s.txt' $(( (i * 7919) % n )) "$RANDOM"
    printf '%*s' $(( RANDOM % 64 )) '' > "$d/$nm"
  done
  for (( i = 0; i < n / 20; i++ )); do mkdir -- "$d/dir_$i"; done
  t1=$EPOCHREALTIME
  printf 'create %d files: %.0f ms\n' "$n" "$(( (${t1/./} - ${t0/./}) / 1000 ))"
fi
ms() { printf '%-34s %8.1f ms\n' "$1" "$(( (${3/./} - ${2/./}) ))e-3"; }

# 1. glob only (names, in bash's order)
t0=$EPOCHREALTIME
shopt -s nullglob dotglob
g=( "$d"/* )
t1=$EPOCHREALTIME
ms "glob ${#g[@]} names" $t0 $t1

# 2. one stat fork over all paths (no parsing)
t0=$EPOCHREALTIME
out=$(stat -c '%s %Y %f' -- "${g[@]}" 2>/dev/null)
t1=$EPOCHREALTIME
ms "stat (one fork) ${#out} bytes" $t0 $t1

# 3. getEntriesInfo whole
t0=$EPOCHREALTIME
tdirectory.getEntriesInfo "$d" e
t1=$EPOCHREALTIME
cnt=$RESULT
ms "getEntriesInfo $cnt" $t0 $t1

# 4. a dirs-first stable partition (name order kept from the glob)
t0=$EPOCHREALTIME
ord=() fl=()
for (( i = 0; i < cnt; i++ )); do
  if [[ ${e_kind[i]} == d ]]; then ord+=( $i ); else fl+=( $i ); fi
done
ord+=( "${fl[@]}" )
t1=$EPOCHREALTIME
ms "dirs-first partition" $t0 $t1

# 5. sort by size via a sparse indexed array: key = size*1e6 + i
t0=$EPOCHREALTIME
declare -a sp=()
for (( i = 0; i < cnt; i++ )); do sp[e_size[i] * 1000000 + i]=$i; done
srt=( "${sp[@]}" )
t1=$EPOCHREALTIME
ms "sparse-array sort by size" $t0 $t1

# 5b. the same by mtime (keys far apart, insertion order ~ random)
t0=$EPOCHREALTIME
declare -a sp2=()
for (( i = 0; i < cnt; i++ )); do sp2[(e_mtime[i] - 1700000000) * 1000000 + (i * 7919) % cnt]=$i; done
srt2=( "${sp2[@]}" )
t1=$EPOCHREALTIME
ms "sparse-array sort, scrambled keys" $t0 $t1

# 6. sort -z fork (keys "size<TAB>index", NUL separated)
t0=$EPOCHREALTIME
mapfile -d '' -t srt3 < <(for (( i = 0; i < cnt; i++ )); do printf '%020d\t%d\0' "${e_size[i]}" $i; done | LC_ALL=C sort -z)
t1=$EPOCHREALTIME
ms "printf | sort -z (1 fork)" $t0 $t1

# 7. TArray.sort with a comparator on at most 1000 entries
m=$(( cnt < 1000 ? cnt : 1000 ))
idx=( $(seq 0 $(( m - 1 ))) )
bySize() { (( e_size[$1] < e_size[$2] )) && return 0; (( e_size[$1] == e_size[$2] )) && return 1; return 2; }
t0=$EPOCHREALTIME
TArray.sort idx bySize
t1=$EPOCHREALTIME
ms "TArray.sort cmpFn n=$m" $t0 $t1

# 8. a name-sort of the name array (byte mode) at most 1000 entries
nm=( "${e_name[@]:0:m}" )
t0=$EPOCHREALTIME
TArray.sort nm
t1=$EPOCHREALTIME
ms "TArray.sort byte n=$m" $t0 $t1

# 9. per-row display formatting of one page (24 rows): printf size + date
t0=$EPOCHREALTIME
for (( r = 0; r < 22; r++ )); do
  printf -v row '%-40.40s%10d %(%Y-%m-%d %H:%M)T' "${e_name[r]}" "${e_size[r]}" "${e_mtime[r]}"
done
t1=$EPOCHREALTIME
ms "format 22 rows" $t0 $t1
