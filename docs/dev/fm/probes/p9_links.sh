#!/usr/bin/env bash
# Probe P9: cp -R -P of symlinks on a Windows runtime, MSYS / CYGWIN unset vs winsymlinks:nativestrict.
# usage: p9_links.sh ROOT
set -u
root=$1
trap 'exit 0' TERM INT
d=$root/p9; rm -rf -- "$d"; mkdir -p -- "$d/src/d" "$d/o1" "$d/o2"
echo x > "$d/src/d/f"
export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict
ln -s -- "$d/src/d" "$d/src/abs" || echo "ln abs failed"
ln -s -- d "$d/src/rel" || echo "ln rel failed"
ln -s -- missing "$d/src/broken" || echo "ln broken failed"
unset MSYS CYGWIN
for n in abs rel broken; do
  cp -R -P -p -- "$d/src/$n" "$d/o1/" 2>&1; rc=$?
  if [[ -L $d/o1/$n ]]; then k=link; elif [[ -d $d/o1/$n ]]; then k=DIR-deep-copy; elif [[ -e $d/o1/$n ]]; then k=file; else k=missing; fi
  echo "unset:        $n rc=$rc -> $k"
done
for n in abs rel broken; do
  MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict cp -R -P -p -- "$d/src/$n" "$d/o2/" 2>&1; rc=$?
  if [[ -L $d/o2/$n ]]; then k=link; elif [[ -d $d/o2/$n ]]; then k=DIR-deep-copy; elif [[ -e $d/o2/$n ]]; then k=file; else k=missing; fi
  echo "nativestrict: $n rc=$rc -> $k"
done
# rm -rf of a link to a dir: link only?
MSYS=winsymlinks:nativestrict rm -rf -- "$d/o2/abs"; [[ -e $d/src/d/f ]] && echo "rm -rf link: target kept"
# the staging dir as the case-fold probe
mkdir -- "$d/o2/.fvfm-job-abc1"
[[ -e $d/o2/.FVFM-JOB-ABC1 ]] && echo "case probe via staging dir: folds" || echo "case probe via staging dir: does not fold"
# -ef across case
: > "$d/o2/Readme"; [[ $d/o2/Readme -ef $d/o2/README ]] && echo "-ef: Readme == README (same file)"
# 8.3 short name resolution
mkdir -p -- "$d/o2/Long Folder Name"; [[ -e $d/o2/LONGFO~1 ]] && echo "8.3 alias LONGFO~1 resolves" || echo "8.3 alias does not resolve"
rm -rf -- "$d"
