#!/usr/bin/env bash
# which locale and which tar format bring odd names over (bsdtar)
say() { printf 's: %s\n' "$*"; }
T=$(mktemp -d /tmp/tp.XXXXXX); mkdir "$T/r"; cd "$T/r" || exit 0
for f in 'two words' 'Привет' $'\xff\xfe' $'li\nne' 'b\303s' "$(printf 'd%.0s' {1..120})Привет"; do printf x > "./$f"; done
mkdir dir; head -c 9000001 /dev/urandom > dir/up
l() { (cd "$1" && find . | LC_ALL=C sort | LC_ALL=C od -An -c | tr -s ' ' | tr -d '\n'); }
for a in C C.UTF-8; do for b in C C.UTF-8; do for o in '' --format=ustar --format=gnutar --format=pax '--options=hdrcharset=BINARY'; do
    rm -rf "$T/w"; mkdir "$T/w"; LC_ALL=$a tar -cf "$T/a.tar" $o -- * 2>"$T/e1"; x=$?; LC_ALL=$b tar -xf "$T/a.tar" -C "$T/w" 2>"$T/e2"; y=$?
    [[ $(l "$T/r") == "$(l "$T/w")" ]] && n=same || n="NOT the same: $(l "$T/w" | cut -c1-260)"
    say "made in $a, unpacked in $b, ${o:-default}: $x $y, $n | $(head -1 "$T/e1" | cut -c1-90) | $(head -1 "$T/e2" | cut -c1-90)"
done; done; done
cmp dir/up "$T/w/dir/up" && say "contents the same"; rm -rf "${T:?}"
