#!/usr/bin/env bash
# fm critic probes: glob order vs LC_ALL / LC_COLLATE / GLOBSORT; $! of a procsub;
# rename over a read-only target; cp -R of a FIFO. Works only in its own dir.
set -u
R=$(cd -- "$(dirname -- "$0")" && pwd)/w1
kids=()
cleanup() { local p; for p in "${kids[@]}"; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT
trap 'exit 130' INT TERM
rm -rf -- "$R"; mkdir -p -- "$R/g"; cd -- "$R/g" || exit 1
for n in a.txt b.txt Makefile README.md _x Zed é.txt; do : > "$n"; done
touch -d '2020-01-01' a.txt; touch -d '2021-01-01' Zed
lsg() { local f out=(); for f in *; do out+=("$f"); done; printf '%s ' "${out[@]}"; echo; }
o1() { local LC_COLLATE=C; lsg; }
echo "== plain (LANG=${LANG-} LC_ALL=${LC_ALL-unset})"; lsg
echo "== LC_ALL=en_US.UTF-8, local LC_COLLATE=C"; ( export LC_ALL=en_US.UTF-8; o1 )
echo "== LC_ALL=en_US.UTF-8 alone"; ( export LC_ALL=en_US.UTF-8; lsg )
echo "== unset LC_ALL, LANG=en_US.UTF-8, local LC_COLLATE=C"; ( unset LC_ALL; export LANG=en_US.UTF-8; o1 )
echo "== GLOBSORT=-mtime + local LC_COLLATE=C"; ( GLOBSORT=-mtime; o1 )
echo "== exported GLOBSORT reaches a child bash:"; ( export GLOBSORT=nosort; bash -c 'echo "GLOBSORT=${GLOBSORT-unset}"' )
echo "== exported GLOBIGNORE reaches a child bash:"; ( export GLOBIGNORE='*.txt'; bash -c 'for f in *; do printf "%s " "$f"; done; echo' )
cd -- "$R" || exit 1

echo "== \$! after exec {fd}< <(exec env sleep 5)"
exec {fd}< <(exec env LC_ALL=C sleep 5); pid=$!; kids+=("$pid")
sleep 0.3
ps -p "$pid" 2>/dev/null | tail -n +2
kill "$pid"; exec {fd}<&-

echo "== rename over a read-only file"
echo old > ro; chmod 444 ro; ls -l ro | cut -c1-10
echo new > tmp1; mv -- tmp1 ro </dev/null 2>&1; echo "mv rc=$? content=$(cat ro)"
echo old > ro2; chmod 444 ro2; echo new > tmp2; mv -f -- tmp2 ro2 2>&1; echo "mv -f rc=$? content=$(cat ro2)"
echo old > ro3; chmod 444 ro3; echo new > src3; cp -- src3 ro3 2>&1; echo "cp over ro rc=$? content=$(cat ro3)"

echo "== cp -R of a FIFO (no writer)"
mkdir -p fsrc fdst; mkfifo fsrc/ff 2>&1 && {
  timeout -k 5 5 cp -R -P -p -- fsrc/ff fdst/ 2>&1; echo "cp -R rc=$?"; ls -l fdst | tail -n +2 | cut -c1-12
  timeout -k 5 3 cp -P -p -- fsrc/ff fdst/ff2 2>&1; echo "cp (no -R) rc=$? (124 = blocked on the FIFO)"
}
echo "== GNU cp -v line order for a dir merge"
mkdir -p m1/d m2/d; echo new > m1/d/x; echo OLDOLDOLD > m2/d/x; echo keep > m2/d/y
cp -R -v -P -p -- m1/d m2/ 2>&1; echo "m2/d/x now: $(cat m2/d/x)"
