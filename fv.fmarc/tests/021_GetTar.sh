#!/usr/bin/env bash
# 021_GetTar.sh - the member Get on tars: hard links, links, rights, devices, names that a
# zip cannot have here. The rest: 020_Get.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
arcs "$TMP/a" <<'ARCS'
{ th d/ 5 '' '' 555; th d/f 0 '' data; th d/h 1 d/f; th hard 1 d/f; th hard2 1 hard; th dev 3; th pipe 6; th r/ 5 '' '' 755; th r/s/ 5 '' '' 555; th r/s/q 0 '' 77; th n/ 5 '' '' 755; th n/dev 3; th n/k 0 '' 1; tend; } > l.tar
{ th d/ 5 '' '' 755; th d/f 0 '' data; th lf 2 d/f; th lno 2 nowhere; th out 2 ..; tend; } > s.tar
{ th '100%.txt' 0 '' 1; th '%41' 0 '' 2; th '$(touch hit)' 0 '' 3; th -rf 0 '' 4; th ' b ' 0 '' 5; th '*' 0 '' 6; th "it's" 0 '' 7; th 'd%/-x' 0 '' 8; tend; } > odd.tar
{ th $'l\nf' 0 '' 1; th $'t\tb' 0 '' 2; th $'c\rr' 0 '' 3; tend; } > ctl.tar
{ th $'x\377y' 0 '' 1; th ok 0 '' 2; tend; } > byte.tar
{ th README 0 '' 1; th Readme 0 '' 22; th other 0 '' 333; tend; } > fold.tar
{ for i in {100..349}; do th "f$i" 0 ''; done; tend; } > many.tar
{ th a 0 '' data; th b/ 5 '' '' 755; th b/c 0 '' more; tend; } | gzip -c > t.tar.gz
ARCS
A=$TMP/a

kt_test_section "021: tar"
obj
if ! ktool.gnu tar; then skip "tars" "no GNU tar"; else
opn "$A/l.tar"; rd "$P"
g "$P" d; is "a folder that nobody may write to" "$R" "0 / d/ d/f=data d/h=data / "
mkdir -p "$TMP/m"; chmod 555 "$TMP/m"; m=$(ls -ld "$TMP/m"); is "... and it is so again" "$MODE_" "${m:0:10}"; chmod 755 "$TMP/m"
g "$P" hard; is "a hard link; its first name does not come along" "$R" "0 / hard=data / "
g "$P" hard hard2; is "two names of one file" "$R" "0 / hard=data hard2=data / "
DEV='a device, a pipe or a socket'
g "$P" dev; r=$R; g "$P" n pipe; is "a device, a pipe" "$r|$R" "0 / / 0:$DEV||0 / n/ n/k=1 / 0:without 1 entry: dev ($DEV)|1:$DEV|"
rd "${P}r"; g "${P}r" s; is "such a folder below the top" "$R" "0 / s/ s/q=77 / "
rd "${P}r/s"; g "${P}r/s" q; is "... out of it" "$R" "0 / q=77 / "
rd "${P}d"; g "${P}d" f h; is "a file with its hard link" "$R" "0 / f=data h=data / "
g "${P}d" h; is "... the link alone" "$R" "0 / h=data / "
opn "$A/t.tar.gz"; rd "$P"; g "$P" a b; r=$R; rd "${P}b"; g "${P}b" c; is "a tar.gz" "$r|$R" "0 / a=data b/ b/c=more / |0 / c=more / "

opn "$A/odd.tar"; rd "$P"; g "$P"
is "names for a shell or a program" "$R" "0 /  b =5 \$(touch hit)=3 %41=2 *=6 -rf=4 100%.txt=1 d%/ d%/-x=8 it's=7 / "
r=''; for n in '100%.txt' '%41' '$(touch hit)' -rf ' b ' '*'; do g "$P" "$n"; r+="$R|"; done
is "... each by itself" "$r" "0 / 100%.txt=1 / |0 / %41=2 / |0 / \$(touch hit)=3 / |0 / -rf=4 / |0 /  b =5 / |0 / *=6 / |"
rd "${P}d%25"; g "${P}d%25" -x; is "... below such a folder" "$R" "0 / -x=8 / "
is "... nothing was run" "$(find "$TMP" -name hit; ls hit 2>/dev/null)" ''
if can_ $'l\nf'; then opn "$A/ctl.tar"; rd "$P"; g "$P" $'l\nf' $'t\tb' $'c\rr'; is "a line feed, a TAB, a CR" "$R" "0 / c<C>r=3 l<L>f=1 t<T>b=2 / "; else skip "a line feed" "no such name here"; fi
opn "$A/byte.tar"; rd "$P"; n=${N_name[1]}; g "$P" "$n"
if can_ $'x\377y'; then is "a byte that is no UTF-8" "${R%% *} ${#GW[@]} $([[ -f $D/$n ]] && cat "$D/$n")" "0 0 1"
else is "a byte that is no UTF-8, where no file can have it: a reason" "${R%%:*}" "0 / / 0"; fi
opn "$A/fold.tar"; rd "$P"; g "$P" README Readme other
if [[ $WIN == 1 || $OSTYPE == darwin* ]]; then
    w='another name here differs only in its letters'
    is "two names that are one here: neither is taken for the other" "$R" "0 / other=333 / 0:$w|1:$w|"
else is "two names that differ in their letters" "$R" "0 / README=1 Readme=22 other=333 / "; fi
g "$P" Readme; is "... one of them by itself" "$R" "0 / Readme=22 / "
f=$__TAR_FOLD; __TAR_FOLD=0; g "$P" README Readme other; __TAR_FOLD=$f
# (a file system that takes the two for one where the archive's unit does not expect it)
if [[ $WIN == 1 || $OSTYPE == darwin* ]]; then
    w='it came out as one file with another entry'
    is "... seen by what was unpacked" "${R//1 of another size; /}" "0 / other=333 / 0:$w|1:$w|"
fi
# (each with each would be 31125 pairs: more than the comparison looks at)
opn "$A/many.tar"; rd "$P"; g "$P"; r=${R#0 / }; r=${r// /}; is "250 files of one size" "${R: -3} ${#r}" " /  1251"

if lns nothing "$TMP/l"; then
    opn "$A/s.tar"; rd "$P"; g "$P"
    n=0; for l in lf lno out; do if [[ -L $D/$l || ( ! -e $D/$l && $R == *" $l: Cannot create symlink "* ) ]]; then n=$(( n + 1 )); fi; done
    # (Git-bash without the right to make one, MSYS2 for one to nothing)
    is "links: each made as a link, or told" "$n $(<"$D/d/f")" "3 data"
else skip "links" "none can be made here"; fi
c Close; left "$O"; is "nothing is left" "$R" ''
fi
kt_test_log "021_GetTar.sh completed"
