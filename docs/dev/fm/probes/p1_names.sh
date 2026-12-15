#!/usr/bin/env bash
# Probe P1: odd names through tdirectory.getEntriesInfo (fixture under $1).
set -u
root=$1
trap 'exit 0' TERM INT
source /c/projects/kkbot/kbool/kbool.sh
kk.uses tdirectory
d=$root/p1
rm -rf -- "$d"; mkdir -p -- "$d"
names=(
  'plain.txt'
  'with space.txt'
  '-leading-dash'
  $'new\nline'
  $'tab\there'
  $'esc\e[31mred'
  $'bad\xffutf8'
  $'lat1\xe9'
  '中文名字.txt'
  'emoji😀.txt'
  'trailing space '
  'trailing.dot.'
  'star*q?colon:'
  'back\slash'
  'CaseName'
  'casename'
)
for n in "${names[@]}"; do
  if : > "$d/$n" 2>/dev/null; then printf 'made   %q\n' "$n"; else printf 'FAILED %q\n' "$n"; fi
done
mkdir -p -- "$d/sub dir"
tdirectory.getEntriesInfo "$d" e
echo "count=$RESULT"
for (( i = 0; i < RESULT; i++ )); do
  printf '%s %s %s %q\n' "${e_kind[i]}" "${e_size[i]}" "${e_mode[i]}" "${e_name[i]}"
done
# raw bytes of the names as the glob returns them (od of a NUL-joined list)
printf '%s\0' "${e_name[@]}" > "$root/p1_names.bin"
# symlinks
if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "sub dir" "$d/lnk" 2>/dev/null && [[ -L "$d/lnk" ]]; then
  echo "native symlink: yes"
  MSYS=winsymlinks:nativestrict ln -s -- loop1 "$d/loop2" 2>/dev/null; MSYS=winsymlinks:nativestrict ln -s -- loop2 "$d/loop1" 2>/dev/null
  tdirectory.getEntriesInfo "$d" e 'l*'
  for (( i = 0; i < RESULT; i++ )); do printf '%s %q -d:%s\n' "${e_kind[i]}" "${e_name[i]}" "$([[ -d $d/${e_name[i]} ]] && echo y || echo n)"; done
else
  echo "native symlink: no (copy mode or refused)"
fi
# case-insensitivity
: > "$d/abc.txt"
[[ -e "$d/ABC.TXT" ]] && echo "case: insensitive lookup" || echo "case: sensitive lookup"
mv -- "$d/abc.txt" "$d/ABC.txt" 2>&1 && ls -- "$d" | grep -i '^abc' | sed 's/^/after mv: /'
