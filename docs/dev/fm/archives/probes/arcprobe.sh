#!/usr/bin/env bash
# arcprobe.sh -- stage A0 of kcl/docs/dev/fm/archives/PLAN.md: what the archive
# tools of each CI row do with the calls `tarchive` is going to make. `arc: `
# lines for the CI log; a diagnostic: never fails (exit 0), every tool call
# bounded, fixtures only in a mktemp folder, removed at the end. Sections
# (ARCPROBE_ONLY="V T Z U W S" picks some):
#   V  which tools there are, their versions; the UTF-8 locale found
#   T  tar: listing, `--null -T`, a name `-C…`, delete / append as filters,
#      a prefix by --transform, unsafe names, a link out of the folder, zstd
#   Z  7-Zip: listing and unpacking in the C and in a UTF-8 locale, odd names,
#      case, add / rename / delete into a new file, links, modes, times,
#      encrypted archives, unsafe names, code pages
#   U  unzip: the same reading calls
#   W  what the first runs left open: names, links, changes in place, unzip's patterns,
#      the zip's own directory read by od and awk
#   S  speed: a listing of many entries through awk into a file
(( BASH_VERSINFO[0] >= 5 )) || { echo "arc: bash $BASH_VERSION: older than 5, skipped"; exit 0; }
set -u
base=${RUNNER_TEMP:-${TMPDIR:-/tmp}}
if [[ $base == [A-Za-z]:[/\\]* ]]; then base=$(cygpath -u "$base"); fi
T=$(mktemp -d "$base/arcprobe.XXXXXX") || { echo "arc: no temp dir under $base"; exit 0; }
trap 'cd /; chmod -R u+rwx -- "$T" 2>/dev/null; rm -rf -- "$T"; [[ -e $T ]] && echo "arc: cleanup left $T"' EXIT
trap 'exit 143' TERM INT HUP

want() { [[ -z ${ARCPROBE_ONLY-} || " $ARCPROBE_ONLY " == *" $1 "* ]]; }
say() { printf 'arc: %s\n' "$*"; }
# shq [MAX] -- stdin's lines, plain ASCII ones as they are, others by `printf %q`
shq() {
    local LC_ALL=C l n=0 m=${1:-40}
    while IFS= read -r l || [[ -n $l ]]; do
        (( n++ < m )) || continue
        if [[ $l == *[![:print:]]* ]]; then printf 'arc:     %q\n' "$l"; else printf 'arc:     |%s|\n' "$l"; fi
    done
    (( n <= m )) || echo "arc:     ... $n lines"
    return 0
}
TMO=''
for t in timeout gtimeout; do if "$t" -k 1 5 true 2>/dev/null; then TMO=$t; break; fi; done
# rs SECS CMD... -- bounded; r: with stdin /dev/null
rs() {
    local s=$1; shift
    if [[ -n $TMO ]]; then "$TMO" -k 3 "$s" "$@"
    else perl -e 'alarm shift; exec @ARGV or exit 127' "$s" "$@"; fi
}
r() { rs "$@" </dev/null; }
# names DIR -- everything below DIR, one %q word a line, sorted
names() { ( cd -- "$1" && find . -mindepth 1 -print0 | LC_ALL=C sort -z | while IFS= read -r -d '' f; do LC_ALL=C; printf 'arc:     %q%s\n' "${f#./}" "$( [[ -d $f && ! -L $f ]] && echo / )"; done ); }
fresh() { rm -rf -- "${T:?}/${1:?}"; mkdir -p -- "${T:?}/$1"; }

U8=''
for l in C.UTF-8 C.utf8 en_US.UTF-8 en_US.utf8; do
    if [[ $(LC_ALL=$l bash -c 'x=$'"'"'\303\251'"'"'; echo ${#x}' 2>/dev/null) == 1 ]]; then U8=$l; break; fi
done
WIN=''; case $OSTYPE in cygwin*|msys*) WIN=1 ;; esac
CS=1; : > "$T/cs"; [[ -e $T/CS ]] && CS=0
rm -f "$T/cs"

GT='' BT=''
for t in gtar tar /usr/local/bin/gtar bsdtar; do
    p=$(type -P "$t") || continue
    v=$(r 10 "$p" --version 2>&1 | head -1)
    case $v in
        *'GNU tar'*) [[ -n $GT ]] || GT=$p ;;
        *bsdtar*|*libarchive*) [[ -n $BT ]] || BT=$p ;;
    esac
    say "V $t = $p: $v"
done
SZS=()
for t in 7zz 7z 7za 7zr; do
    p=$(type -P "$t") || continue
    say "V $t = $p: $(r 10 "$p" i 2>&1 | tr -d '\r' | grep -m1 -i '7-zip')"
    SZS+=("$p")
done
if (( ! ${#SZS[@]} )); then
    for p in '/c/Program Files/7-Zip/7z.exe' '/cygdrive/c/Program Files/7-Zip/7z.exe'; do
        [[ -x $p ]] && { SZS+=("$p"); say "V 7z outside PATH: $p: $(r 10 "$p" i 2>&1 | tr -d '\r' | grep -m1 -i '7-zip')"; }
    done
fi
UZ=$(type -P unzip); ZP=$(type -P zip)
say "V unzip = ${UZ:--}: $([[ -n $UZ ]] && r 10 "$UZ" -v 2>&1 | head -1)"
say "V zip = ${ZP:--}"
for t in gzip bzip2 xz zstd awk unrar unar; do printf 'arc: V %s = %s\n' "$t" "$(type -P "$t" || echo -)"; done
say "V bash $BASH_VERSION OSTYPE=$OSTYPE utf8=${U8:-none} casesens=$CS timeout=${TMO:-perl} gnutar=${GT:--} bsdtar=${BT:--} 7z=${#SZS[@]} LC_ALL=${LC_ALL-unset} LANG=${LANG-unset}"

# ---- the tree --------------------------------------------------------------------------
fresh src
cd "$T/src" || exit 0
mk() { mkdir -p -- "$(dirname -- "$1")" 2>/dev/null; printf '%s\n' "$2" > "$1" 2>/dev/null || say "V cannot make $(printf %q "$1")"; }
mk plain.txt plain; mk ' lead' lead; mk -dash dash; mk @at at; mk 'a[1].txt' br; mk 'a1.txt' nobr
mk $'\320\237\321\200.txt' cyr; mk $'tab\there' tab; mk $'new\nline' nl; mk 'q"q' q; mk 'star*q?.txt' st
mk sub/deep/x.txt x; mk run.sh run; mkdir -p empty
[[ -n $WIN ]] || { mk 'back\slash' bs; mk $'bad\377' bad; }
(( CS )) && { mk CASE.txt UPPER; mk case.txt lo; }
chmod 755 run.sh; chmod 600 plain.txt
TZ=UTC0 touch -t 202607011200.00 plain.txt
MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s plain.txt link 2>/dev/null || say "V no symlink"
ln plain.txt zhard 2>/dev/null
cd "$T" || exit 0

# ---- T ---------------------------------------------------------------------------------
sec_T() {
    local tar=$1 k f rc
    say "T ==== $tar"
    r 20 "$tar" -cf "$T/a.tar" -C src . 2>&1 | shq 5
    say "T list, LC_ALL=C TZ=UTC0 --full-time --quoting-style=escape:"
    LC_ALL=C TZ=UTC0 r 20 "$tar" --full-time --numeric-owner --quoting-style=escape -tvf a.tar 2>&1 | shq
    printf './%s\0' ' lead' -dash @at 'a[1].txt' $'\320\237\321\200.txt' $'tab\there' $'new\nline' 'q"q' 'star*q?.txt' link sub > l0
    [[ -n $WIN ]] || printf './%s\0' 'back\slash' $'bad\377' >> l0
    fresh x; LC_ALL=C r 20 "$tar" -xf a.tar -C x --null -T l0 2>&1 | shq 6; say "T unpack by --null -T: rc=${PIPESTATUS[0]}"; names x
    fresh x; printf './zhard\0' > l0; r 20 "$tar" -xf a.tar -C x --null -T l0 2>&1 | shq 3; say "T hard link alone: rc=${PIPESTATUS[0]}"
    fresh x; fresh outside; printf -- '-C../outside\0./a1.txt\0' > l0; r 20 "$tar" -xf a.tar -C x --null -T l0 2>&1 | shq 3; say "T a name -C../outside in a null list: rc=${PIPESTATUS[0]} outside: $(ls outside | wc -l)"
    # changes, as filters
    gzip -c a.tar > a.tgz
    printf './a1.txt\0' > l0
    gzip -dc a.tgz | rs 20 "$tar" -f - --delete --null -T l0 2>e1 | gzip > b.tgz; say "T delete as a filter: rc=${PIPESTATUS[*]} $(head -c 200 e1 | tr '\n' ' ') before $(gzip -dc a.tgz | "$tar" -tf - | wc -l) after $(gzip -dc b.tgz | "$tar" -tf - 2>&1 | wc -l)"
    "$tar" -tzf a.tgz >/dev/null 2>&1 && { r 20 "$tar" -f a.tgz --delete ./a1.txt > e1 2>&1; say "T delete in a compressed file: rc=$? $(head -1 e1)"; }
    # (append with a prefix; links' targets must stay)
    fresh add; mkdir add/d; echo new > "add/n.txt"; echo in > add/d/i.txt; (cd add && MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s n.txt ln 2>/dev/null)
    cp a.tar c.tar; printf '%s\0' n.txt d ln > l0
    r 20 "$tar" -rf c.tar -C add --transform 's,^,docs/,S' --null -T l0 2>&1 | shq 4; say "T append under docs/: rc=${PIPESTATUS[0]}"; "$tar" -tvf c.tar 2>&1 | grep docs/ | shq 8
    rs 20 "$tar" -rf - -C add n.txt < a.tar > d.tar 2>e1; say "T append as a filter: rc=$? $(head -c 160 e1 | tr '\n' ' ')"
    # a colon in the archive's path: a remote host for tar
    cp a.tar 'a:b.tar'; for k in 'a:b.tar' './a:b.tar' "$T/a:b.tar"; do for f in '' --force-local; do r 10 "$tar" ${f:+"$f"} -tf "$k" > o 2> e1; say "T archive ${k/#"$T"/T} ${f:--}: rc=$? lines $(wc -l < o) $(head -1 e1)"; done; done; rm -f 'a:b.tar'
    if [[ -n $WIN ]]; then k=$(cygpath -m "$T"); for f in '' --force-local; do r 10 "$tar" ${f:+"$f"} -tf "$k/a.tar" > o 2> e1; rc=$?; fresh x; r 10 "$tar" ${f:+"$f"} -xf "$k/a.tar" -C "$k/x" > e2 2>&1; say "T C:/ form ${f:--}: list rc=$rc $(head -1 e1), unpack rc=$? $(head -1 e2)"; done; fi
    # an entry twice
    cp a.tar c.tar; echo second > add/plain.txt; r 20 "$tar" -rf c.tar -C add ./plain.txt; fresh x; r 20 "$tar" -xf c.tar -C x ./plain.txt; say "T an entry twice: rc=$? unpacked: $(cat x/plain.txt)"
    # unsafe names; a link out, then a file through it
    mkdir -p ev/in; echo up > ev/up.txt; (cd ev/in && r 20 "$tar" -P -cf ../../ev.tar ../up.txt "$T/src/a1.txt" 2>&1 | shq 3)
    fresh x; r 20 "$tar" -xf ev.tar -C x 2>&1 | shq 4; say "T unsafe names: rc=${PIPESTATUS[0]}"; names x; [[ -e $T/up.txt ]] && { say "T !! wrote ../up.txt"; rm -f "$T/up.txt"; }
    fresh s1; fresh s2; fresh outside; (cd s1 && MSYS=winsymlinks:sys CYGWIN=winsymlinks:sys ln -s ../outside esc); mkdir s2/esc; echo evil > s2/esc/evil.txt
    r 20 "$tar" -cf esc.tar -C s1 esc; r 20 "$tar" -rf esc.tar -C s2 esc/evil.txt
    fresh x; r 20 "$tar" -xf esc.tar -C x 2>&1 | shq 4; say "T through a link out: rc=${PIPESTATUS[0]} outside: $(ls outside | tr '\n' ' ')"
    for k in gzip:z bzip2:j xz:J zstd:-zstd; do
        f=${k#*:}; type -P "${k%%:*}" >/dev/null || continue
        r 20 "$tar" "-$f" -cf "k.$f" -C src sub 2>/dev/null; rc=$?; say "T ${k%%:*}: create rc=$rc, list without a flag: $("$tar" -tf "k.$f" 2>&1 </dev/null | wc -l) lines, first bytes $(od -An -tx1 -N6 "k.$f" | tr -d ' ')"
    done
}

# ---- Z ---------------------------------------------------------------------------------
paths() { tr -d '\r' < "$1" | LC_ALL=C grep '^Path = ' | LC_ALL=C sort; }
sec_Z() {
    local z=$1 f l loc rc xr
    say "Z ==== $z"
    for f in zip 7z; do
        rm -f "a.$f"
        (cd src && LC_ALL=${U8:-C} r 30 "$z" a "-t$f" -ssc -bso0 -bsp0 -bse1 "../a.$f" . 2>&1) | shq 6; say "Z make $f: rc=${PIPESTATUS[0]}"
        for loc in C "$U8"; do
            [[ -n $loc ]] || continue
            LC_ALL=$loc r 20 "$z" l -slt -ba -sccUTF-8 "a.$f" > o 2> e1; rc=$?
            say "Z list $f, LC_ALL=$loc: rc=$rc CR=$(tr -cd '\r' < o | wc -c | tr -d ' ') $(head -c 160 e1 | tr '\r\n' '  ')"
            if [[ $f == zip || $loc == C ]]; then paths o | shq; fi
        done
    done
    say "Z the block of run.sh and link in the zip:"; tr -d '\r' < o >/dev/null; LC_ALL=C r 20 "$z" l -slt -ba a.zip run.sh link 2>&1 | tr -d '\r' | shq 45
    for l in UTC0 EST5; do say "Z time of plain.txt (12:00:00 UTC), TZ=$l: zip $(TZ=$l r 20 "$z" l -slt -ba a.zip plain.txt | tr -d '\r' | grep '^Modified') / 7z $(TZ=$l r 20 "$z" l -slt -ba a.7z plain.txt | tr -d '\r' | grep '^Modified')"; done
    printf '%s\n' ' lead' -dash @at 'a[1].txt' $'\320\237\321\200.txt' $'tab\there' 'q"q' 'star*q?.txt' link sub > l0
    [[ -n $WIN ]] || printf '%s\n' 'back\slash' $'bad\377' >> l0
    for f in zip 7z; do for loc in C "$U8"; do
        [[ -n $loc ]] || continue
        fresh x; (cd x && LC_ALL=$loc r 20 "$z" x -y -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 "../a.$f" @../l0 2>&1) | shq 5; say "Z unpack $f by a list, LC_ALL=$loc: rc=${PIPESTATUS[0]}"; names x
    done; done
    # the names as the listing gave them: as they are, then each in double quotes
    for f in zip 7z; do
        LC_ALL=C r 20 "$z" l -slt -ba -sccUTF-8 "a.$f" | tr -d '\r' | LC_ALL=C sed -n 's/^Path = //p' > l1
        LC_ALL=C sed 's/.*/"&"/' l1 > l2
        for l in l1 l2; do
            fresh x; (cd x && LC_ALL=C r 20 "$z" x -y -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 "../a.$f" "@../$l" 2>&1) | shq 5; rc=${PIPESTATUS[0]}
            (cd src && find . -mindepth 1 -print0 | LC_ALL=C sort -z | tr '\n\0' '\001\n') > n1; (cd x && find . -mindepth 1 -print0 | LC_ALL=C sort -z | tr '\n\0' '\001\n') > n2
            say "Z unpack $f by the listed names ($l: l2 quoted): rc=$rc, not unpacked:"; LC_ALL=C comm -23 n1 n2 | shq 12; LC_ALL=C comm -13 n1 n2 | sed 's/^/new: /' | shq 6
        done
    done
    fresh x; (cd x && LC_ALL=${U8:-C} r 20 "$z" x -y -spd -ssc -bso0 -bsp0 -bse1 ../a.zip -- $'new\nline' run.sh plain.txt 2>&1) | shq 4; say "Z a line feed as an argument: rc=${PIPESTATUS[0]}"; names x
    # shellcheck disable=SC2012
    say "Z modes: $(ls -l x 2>/dev/null | awk 'NR>1{print $1, $NF}' | tr '\n' ';')"
    fresh x; (cd x && LC_ALL=${U8:-C} r 30 "$z" x -y -bso0 -bsp0 -bse1 ../a.zip 2>&1) | shq 4; say "Z unpack the whole zip: rc=${PIPESTATUS[0]} entries $(find x -mindepth 1 -print0 | tr -cd '\0' | wc -c) of $(find src -mindepth 1 -print0 | tr -cd '\0' | wc -c) link: $(readlink x/link)"
    # changes into a new file
    printf 'a1.txt\n' > l0; rm -f n.zip
    r 20 "$z" d a.zip -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 -u- '-u!n.zip' @l0 2>&1 | shq 4; say "Z delete into a new file: rc=${PIPESTATUS[0]}; lines $(r 20 "$z" l -ba a.zip | wc -l) -> $(r 20 "$z" l -ba n.zip 2>/dev/null | wc -l)"
    if (( CS )); then
        printf 'CASE.txt\n' > l0
        for l in '' -ssc; do rm -f n.zip; r 20 "$z" d a.zip -spd ${l:+"$l"} -bso0 -bsp0 -u- '-u!n.zip' @l0 >/dev/null 2>&1; say "Z delete CASE.txt ${l:-(no -ssc)}: rc=$? left: $(r 20 "$z" l -slt -ba n.zip | tr -d '\r' | grep -i '^Path = case' | tr '\n' ' ')"; done
    fi
    fresh add; mkdir -p add/docs/d; echo new > add/docs/n.txt; echo in > add/docs/d/i.txt; rm -f n.zip
    (cd add && r 20 "$z" u ../a.zip -spd -ssc -bso0 -bsp0 -bse1 -u- '-up1q1r2x1y2z1w2!../n.zip' docs 2>&1) | shq 4; say "Z add docs/ into a new file: rc=${PIPESTATUS[0]}"; r 20 "$z" l -slt -ba n.zip 2>/dev/null | tr -d '\r' | grep '^Path = docs' | shq 6
    cp a.zip c.zip; r 20 "$z" rn -spd -ssc -bso0 -bsp0 -bse1 c.zip sub sub2 a1.txt a2.txt 2>&1 | shq 4; say "Z rename a folder and a file: rc=${PIPESTATUS[0]}"; r 20 "$z" l -slt -ba c.zip | tr -d '\r' | grep -E '^Path = (sub|a[12])' | shq 6
    cp a.zip c.zip; rm -f n.zip; r 20 "$z" rn -spd -ssc -bso0 -bsp0 -u- '-u!n.zip' c.zip a1.txt a2.txt >/dev/null 2>&1; say "Z rename into a new file: rc=$? $([[ -s n.zip ]] && echo made || echo 'not made'); the old one $(cmp -s a.zip c.zip && echo untouched || echo changed)"
    printf '"plain.txt"\n' > l0
    for l in "$T" "$( [[ -n $WIN ]] && cygpath -m "$T")"; do
        [[ -n $l ]] || continue
        fresh x; r 20 "$z" x -y -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 "-o$l/x" "$l/a.zip" "@$l/l0" > e1 2>&1; rc=$?; rm -f n.zip
        r 20 "$z" d -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 -u- "-u!$l/n.zip" "$l/a.zip" "@$l/l0" > e2 2>&1; say "Z absolute paths ${l:0:3}..: unpack rc=$rc $(names x | tr '\n' ' ') $(tr -d '\r' < e1 | tr '\n' ' ' | head -c 200); new file rc=$? $([[ -s n.zip ]] && echo made || echo 'not made') $(tr -d '\r' < e2 | tr '\n' ' ' | head -c 200)"
    done
    # (the same with the runtime's own rewriting of arguments off, and with relative names)
    if [[ -n $WIN ]]; then
        for l in "$T" "$(cygpath -m "$T")"; do rm -f n.zip; MSYS2_ARG_CONV_EXCL='*' r 20 "$z" d -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 -u- "-u!$l/n.zip" "$l/a.zip" "@$l/l0" > e2 2>&1; say "Z no rewriting of arguments, ${l:0:3}..: rc=$? $([[ -s n.zip ]] && echo made || echo 'not made') $(tr -d '\r' < e2 | tr '\n' ' ' | head -c 160)"; done
    fi
    fresh w; rm -f n.zip; (cd w && r 20 "$z" d -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 -u- '-u!../n.zip' "$T/a.zip" @../l0 > ../e2 2>&1); say "Z the new file by a relative name: rc=$? $([[ -s n.zip ]] && echo made || echo 'not made')"
    # solid or not; the technical head of an archive
    for f in zip 7z; do say "Z head of a.$f: $(r 20 "$z" l -slt "a.$f" | tr -d '\r' | sed -n '/^--$/,/^------/p' | grep ' = ' | tr '\n' ';')"; done
    # unsafe names
    cp a.zip c.zip; r 20 "$z" rn -bso0 -bsp0 c.zip a1.txt ../up.txt run.sh "$T/abs.txt" >/dev/null 2>&1; say "Z made unsafe names: rc=$?"; r 20 "$z" l -slt -ba c.zip | tr -d '\r' | grep -E 'up\.txt|abs\.txt' | shq 4
    fresh x; (cd x && r 20 "$z" x -y -bso0 -bsp0 -bse1 ../c.zip 2>&1) | shq 4; say "Z unpack them: rc=${PIPESTATUS[0]}: $(find x -name 'up.txt' -o -name 'abs.txt' | tr '\n' ' ')"; [[ -e $T/up.txt || -e $T/abs.txt ]] && say "Z !! wrote outside"
    if [[ -f esc.tar ]]; then rm -rf outside; mkdir outside; fresh x; (cd x && r 20 "$z" x -y -bso0 -bsp0 -bse1 ../esc.tar 2>&1) | shq 4; say "Z through a link out (tar): rc=${PIPESTATUS[0]} outside: $(ls outside | tr '\n' ' ')"; fi
    # encrypted
    rm -f enc.zip enc.7z enh.7z
    (cd src && r 20 "$z" a -tzip -psecret -bso0 -bsp0 ../enc.zip run.sh; r 20 "$z" a -t7z -psecret -bso0 -bsp0 ../enc.7z run.sh; r 20 "$z" a -t7z -psecret -mhe=on -bso0 -bsp0 ../enh.7z run.sh) >/dev/null 2>&1
    for f in enc.zip enc.7z enh.7z; do for l in none -p; do
        fresh x; if [[ $l == none ]]; then set --; else set -- -p; fi
        r 10 "$z" l -slt -ba "$@" $f > o 2> e1; rc=$?
        (cd x && r 10 "$z" x -y "$@" -bso0 -bsp0 -bse1 ../$f > ../e2 2>&1); xr=$?; say "Z $f, password option $l: list rc=$rc $(tr -d '\r' < o | grep '^Encrypted' | head -1); unpack rc=$xr $(tr -d '\r' < e2 | grep -m1 -iE 'password|error'); left: $(ls -s x | tail -n +2 | tr '\n' ' ')"
    done; done
    # an old zip: names in code page 866, no UTF-8 flag
    (cd src && LC_ALL=${U8:-C} r 20 "$z" a -tzip -mcu=off -mcp=866 -bso0 -bsp0 ../o866.zip $'\320\237\321\200.txt') >/dev/null 2>&1; say "Z zip with cp866 names: rc=$?"
    if [[ -s o866.zip ]]; then for loc in C "$U8"; do [[ -n $loc ]] || continue; say "Z   listed, LC_ALL=$loc:"; LC_ALL=$loc r 20 "$z" l -slt -ba -sccUTF-8 o866.zip 2>&1 | tr -d '\r' | grep '^Path' | shq 3; done; fi
    cp a.zip c.zip; head -c 300 a.zip > t.zip; r 20 "$z" t -bso0 -bsp0 t.zip > e1 2>&1; say "Z test a cut zip: rc=$?"
}

# ---- U ---------------------------------------------------------------------------------
DOSZIP='UEsDBBQAAAgAAABg4VyDFtyMAQAAAAEAAAAIAAAA0J/RgC50eHR4UEsDBBQAAAgAAABg4VyDFtyMAQAAAAEAAAAJAAAAY2Fmw6kudHh0eFBLAwQUAAAAAAAAYOFcgxbcjAEAAAABAAAACAAAAGFbMV0udHh0eFBLAwQUAAAIAAAAYOFcgxbcjAEAAAABAAAACgAAAOaXpeacrC50eHR4UEsBAhQAFAAACAAAAGDhXIMW3IwBAAAAAQAAAAgAAAAAAAAAAAAAAIABAAAAANCf0YAudHh0UEsBAhQAFAAACAAAAGDhXIMW3IwBAAAAAQAAAAkAAAAAAAAAAAAAAIABJwAAAGNhZsOpLnR4dFBLAQIUABQAAAAAAABg4VyDFtyMAQAAAAEAAAAIAAAAAAAAAAAAAACAAU8AAABhWzFdLnR4dFBLAQIUABQAAAgAAABg4VyDFtyMAQAAAAEAAAAKAAAAAAAAAAAAAACAAXYAAADml6XmnKwudHh0UEsFBgAAAAAEAAQA2wAAAJ8AAAAAAA=='
UNXZIP='UEsDBBQAAAgAAABg4VyDFtyMAQAAAAEAAAAIAAAA0J/RgC50eHR4UEsDBBQAAAgAAABg4VyDFtyMAQAAAAEAAAAJAAAAY2Fmw6kudHh0eFBLAwQUAAAAAAAAYOFcgxbcjAEAAAABAAAACAAAAGFbMV0udHh0eFBLAwQUAAAIAAAAYOFcgxbcjAEAAAABAAAACgAAAOaXpeacrC50eHR4UEsBAhQDFAAACAAAAGDhXIMW3IwBAAAAAQAAAAgAAAAAAAAAAAAAAIABAAAAANCf0YAudHh0UEsBAhQDFAAACAAAAGDhXIMW3IwBAAAAAQAAAAkAAAAAAAAAAAAAAIABJwAAAGNhZsOpLnR4dFBLAQIUAxQAAAAAAABg4VyDFtyMAQAAAAEAAAAIAAAAAAAAAAAAAACAAU8AAABhWzFdLnR4dFBLAQIUAxQAAAgAAABg4VyDFtyMAQAAAAEAAAAKAAAAAAAAAAAAAACAAXYAAADml6XmnKwudHh0UEsFBgAAAAAEAAQA2wAAAJ8AAAAAAA=='
sec_U() {
    local loc rc f a=a.zip
    say "U ==== $UZ"
    if [[ ! -s a.zip ]]; then
        [[ -n $ZP ]] || { say "U no archive to read"; return; }
        (cd src && LC_ALL=${U8:-C} r 20 "$ZP" -qry ../a.zip . -x $'new\nline' 2>&1) | shq 4
    fi
    for loc in C "$U8"; do
        [[ -n $loc ]] || continue
        say "U unzip -Z -T, LC_ALL=$loc:"; LC_ALL=$loc TZ=UTC0 r 20 "$UZ" -Z -T $a 2>&1 | shq 24
        fresh x; (cd x && LC_ALL=$loc r 20 "$UZ" -qq -o ../$a 'a[[]1[]].txt' $'\320\237\321\200.txt' 'star[*]q[?].txt' '[-]dash' 'sub/*' link 2>&1) | shq 5; say "U unpack by patterns, LC_ALL=$loc: rc=${PIPESTATUS[0]}"; names x
        [[ -s o866.zip ]] && { say "U cp866 names:"; LC_ALL=$loc r 20 "$UZ" -Z1 o866.zip 2>&1 | shq 2; }
    done
    for loc in C ${U8:+"$U8"} en_US.UTF-8; do for l in -Z1 -Z1U -Z1UU -l -lU -lUU -lv '-O UTF-8 -l' '-O UTF-8 -Z1'; do
        # shellcheck disable=SC2086
        say "U names by $l, LC_ALL=$loc: $(LC_ALL=$loc r 10 "$UZ" $l $a 2>&1 | grep -aE -m1 $'\320|#U04|\\?\\?\\?\\.txt|^[^a-z]*\\.txt$|error|invalid|unknown' | LC_ALL=C od -An -c | tr -s ' \n' ' ' | head -c 170)"
    done; done
    # names flagged UTF-8 in the header itself (what python's zipfile and most tools write)
    if (( ${#SZS[@]} )); then
        rm -f u8.zip; (cd src && LC_ALL=${U8:-C} r 20 "${SZS[0]}" a -tzip -mcu=on -bso0 -bsp0 ../u8.zip $'\320\237\321\200.txt') >/dev/null 2>&1; say "U a zip with the UTF-8 flag: rc=$?"
        for loc in C ${U8:+"$U8"}; do for l in -Z1 -l; do say "U u8.zip by $l, LC_ALL=$loc:"; LC_ALL=$loc r 10 "$UZ" $l u8.zip 2>&1 | grep txt | shq 2; done
            fresh x; (cd x && LC_ALL=$loc r 10 "$UZ" -qq -o ../u8.zip) 2>&1 | shq 2; say "U u8.zip unpacked, LC_ALL=$loc:"; names x; done
    fi
    # made by python's zipfile, the names flagged UTF-8, no extra field: "made on DOS/Windows", then "on Unix"
    printf '%s' "$DOSZIP" | base64 -d > dos.zip; printf '%s' "$UNXZIP" | base64 -d > unx.zip
    for f in dos unx; do for loc in C ${U8:+"$U8"}; do
        say "U $f.zip by -Z1, LC_ALL=$loc:"; LC_ALL=$loc r 10 "$UZ" -Z1 $f.zip 2>&1 | shq 6
        fresh x; (cd x && LC_ALL=$loc r 10 "$UZ" -qq -o ../$f.zip) 2>&1 | shq 2; say "U $f.zip unpacked, LC_ALL=$loc:"; names x
    done; done
    if [[ -s enc.zip ]]; then fresh x; (cd x && r 10 "$UZ" -qq -o -P '' ../enc.zip > ../e1 2>&1); rc=$?; say "U encrypted, -P '': rc=$rc $(head -1 e1) left: $(ls -s x | tail -n +2 | tr '\n' ' ')"; fi
    if [[ -s c.zip ]]; then fresh x; cp a.zip c2.zip; for f in "${SZS[@]}"; do "$f" rn -bso0 -bsp0 c2.zip a1.txt ../up.txt >/dev/null 2>&1; break; done; (cd x && LC_ALL=${U8:-C} r 10 "$UZ" -qq -o ../c2.zip > ../e1 2>&1); rc=$?; rm -rf x/sub; say "U a name ../up.txt: rc=$rc $(head -1 e1): $(find x -name up.txt) $([[ -e $T/up.txt ]] && echo '!! wrote outside')"; rm -f "$T/up.txt"; fi
}

# ---- W: what the first two runs left open ----------------------------------------------
sec_W() {
    local z=${SZS[0]-} f l rc k
    say "W ==== 7z=${z:--} unzip=${UZ:--}"
    if [[ -n $z ]]; then
        rm -f w.zip; (cd src && LC_ALL=${U8:-C} r 30 "$z" a -tzip -ssc -bso0 -bsp0 ../w.zip . >/dev/null 2>&1)
        # the names 7z gives back, those that are UTF-8, each in double quotes
        LC_ALL=${U8:-C} r 20 "$z" l -slt -ba -sccUTF-8 w.zip | tr -d '\r' | LC_ALL=C sed -n 's/^Path = //p' | LC_ALL=C grep -v $'\377' | LC_ALL=C sed 's/.*/"&"/' > l2
        for l in C ${U8:+"$U8"}; do
            fresh x; (cd x && LC_ALL=$l r 20 "$z" x -y -spd -ssc -scsUTF-8 -bso0 -bsp0 -bse1 ../w.zip @../l2 2>&1) | shq 5; rc=${PIPESTATUS[0]}
            (cd src && find . -mindepth 1 -print0 | LC_ALL=C sort -z | tr '\n\0' '\001\n') > n1; (cd x && find . -mindepth 1 -print0 | LC_ALL=C sort -z | tr '\n\0' '\001\n') > n2
            say "W by the listed names without the one that is no UTF-8, LC_ALL=$l: rc=$rc, not unpacked:"; LC_ALL=C comm -23 n1 n2 | shq 12; LC_ALL=C comm -13 n1 n2 | sed 's/^/new: /' | shq 6
        done
        # names 7z changes or cannot take from a list, as arguments
        fresh x; (cd x && LC_ALL=${U8:-C} r 20 "$z" x -y -spd -ssc -bso0 -bsp0 -bse1 ../w.zip -- $'bad\377' $'new\nline' ' lead' 2>&1) | shq 4; say "W odd names as arguments: rc=${PIPESTATUS[0]}"; names x
        # links: stored as links with -snl ?
        for l in '' -snl; do for f in zip 7z tar; do rm -f "w1.$f"; (cd src && LC_ALL=${U8:-C} r 20 "$z" a "-t$f" ${l:+"$l"} -bso0 -bsp0 "../w1.$f" link run.sh >/dev/null 2>&1); rc=$?
            fresh x; (cd x && r 20 "$z" x -y -bso0 -bsp0 "../w1.$f" >/dev/null 2>&1); say "W links ${l:-plain} $f: rc=$rc size $(r 20 "$z" l -slt -ba "w1.$f" link | tr -d '\r' | sed -n 's/^Size = //p') attr $(r 20 "$z" l -slt -ba "w1.$f" link | tr -d '\r' | sed -n 's/^Attributes = //p') unpacked: $( [[ -L x/link ]] && echo "link to $(readlink x/link)" || echo file) run.sh $(ls -l x/run.sh 2>/dev/null | cut -c1-10)"; done; done
        # a link out of the folder in a zip, then a file through it
        rm -f w2.zip; (cd s1 2>/dev/null && r 20 "$z" a -tzip -snl -bso0 -bsp0 ../w2.zip esc) >/dev/null 2>&1; (cd s2 2>/dev/null && r 20 "$z" a -tzip -bso0 -bsp0 ../w2.zip esc/evil.txt) >/dev/null 2>&1
        rm -rf outside; mkdir outside; fresh x; (cd x && r 20 "$z" x -y -bso0 -bsp0 -bse1 ../w2.zip 2>&1) | shq 3; say "W 7z, zip with a link out: rc=${PIPESTATUS[0]} outside: $(ls outside | tr '\n' ' ') esc: $(readlink x/esc || echo no link)"
        if [[ -n $UZ ]]; then rm -rf outside; mkdir outside; fresh x; (cd x && r 20 "$UZ" -qq -o ../w2.zip 2>&1) | shq 3; say "W unzip, zip with a link out: rc=${PIPESTATUS[0]} outside: $(ls outside | tr '\n' ' ') esc: $(readlink x/esc || echo no link)"; fi
        # the changes on a copy, in place
        for l in d rn u; do cp w.zip w3.zip; case $l in d) set -- a1.txt ;; rn) set -- a1.txt a2.txt ;; u) echo more > a9.txt; set -- a9.txt ;; esac
            r 20 "$z" $l -spd -ssc -bso0 -bsp0 w3.zip "$@" >/dev/null 2>&1; say "W in place on a copy, $l: rc=$? $(r 20 "$z" l -slt -ba w3.zip | tr -d '\r' | grep -E '^Path = a[0-9]' | tr '\n' ' ') others: $(find . -maxdepth 1 -name 'w3.zip*' | wc -l | tr -d ' ')"; done
    fi
    if [[ -n $UZ && -s w.zip ]]; then
        for f in 'a\[1\].txt' 'a\[1].txt' 'a[[]1].txt' 'a?1?.txt' 'a[1].txt' 'star\*q\?.txt' 'back\\slash' 'back\slash' '-dash' './-dash' ' lead' '@at' 'q"q' $'bad\377' $'\320\237\321\200.txt' $'tab\there' $'new\nline'; do
            fresh x; (cd x && LC_ALL=${U8:-C} r 10 "$UZ" -qq -o ../w.zip "$f" >/dev/null 2>&1); rc=$?; say "W unzip pattern $(printf %q "$f"): rc=$rc $(names x | sed 's/^arc: *//' | tr '\n' ' ')"
        done
        [[ -s dos.zip ]] || { printf '%s' "$DOSZIP" | base64 -d > dos.zip; printf '%s' "$UNXZIP" | base64 -d > unx.zip; }
        for k in $(locale -a 2>/dev/null | grep -iE '^(C|en_US|ru_RU)\.utf-?8$') en_US.UTF-8 ru_RU.UTF-8 UTF-8; do for f in w unx dos; do say "W -Z1 $f.zip LC_ALL=$k: $(LC_ALL=$k r 10 "$UZ" -Z1 $f.zip 2>&1 | LC_ALL=C grep '[^ -~]' | tr -d '\r' | while IFS= read -r l; do LC_ALL=C; printf '%q ' "$l"; done | head -c 200)"; done; done
        # the raw central directory: exact names on every system
        for f in w dos; do say "W the central directory of $f.zip by od and awk:"; od -An -v -tu1 "$f.zip" | LC_ALL=C awk '{ for (i = 1; i <= NF; i++) b[n++] = $i } function u2(o) { return b[o] + 256 * b[o + 1] } function u4(o) { return u2(o) + 65536 * u2(o + 2) }
            END { for (e = n - 22; e >= 0; e--) if (b[e] == 80 && b[e+1] == 75 && b[e+2] == 5 && b[e+3] == 6) break; c = u2(e + 10); o = u4(e + 16)
                for (k = 0; k < c; k++) { nl = u2(o + 28); s = ""; for (i = 0; i < nl; i++) s = s sprintf("%c", b[o + 46 + i]); print "host " b[o + 5] " flags " u2(o + 8) " size " u4(o + 24) " mode " u2(o + 40) " " s; o += 46 + nl + u2(o + 30) + u2(o + 32) } }' 2>&1 | shq 24; done
    fi
}

# ---- S ---------------------------------------------------------------------------------
sec_S() {
    local n=5000 i t0 t1 z
    [[ -z $WIN ]] || n=1500
    fresh big; ( cd big && for (( i = 0; i < n; i += 100 )); do mkdir "d$i"; ( cd "d$i" && eval ': > f'{0..99}';' ); done )
    n=$(find big | wc -l)
    ms() { t1=${EPOCHREALTIME//[!0-9]/}; REPLY=$(( (t1 - t0) / 1000 )); }
    if [[ -n $GT ]]; then
        "$GT" -czf big.tgz big
        t0=${EPOCHREALTIME//[!0-9]/}; LC_ALL=C TZ=UTC0 "$GT" --full-time --numeric-owner --quoting-style=escape -tvzf big.tgz | LC_ALL=C awk '{ s = $3; d = $4; t = $5; sub(/^[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ /, ""); print substr($0, 1, 1) "\t" s "\t" d " " t "\t" $0 }' > o; ms; say "S tar: $n entries listed through awk to a file: $REPLY ms"
        t0=${EPOCHREALTIME//[!0-9]/}; mapfile -t L < o; ms; say "S   mapfile of ${#L[@]} lines: $REPLY ms"
    fi
    for z in ${SZS[@]+"${SZS[@]:0:1}"}; do
        "$z" a -tzip -bso0 -bsp0 big.zip big </dev/null >/dev/null 2>&1
        t0=${EPOCHREALTIME//[!0-9]/}; "$z" l -slt -ba -sccUTF-8 big.zip </dev/null | tr -d '\r' | LC_ALL=C awk 'function out() { if (p != "") print f "\t" s "\t" m "\t" p; p = f = s = m = "" } /^Path = / { out(); p = substr($0, 8) } /^Folder = / { f = substr($0, 10) } /^Size = / { s = substr($0, 8) } /^Modified = / { m = substr($0, 12) } END { out() }' > o; ms; say "S 7z: a zip of $n entries through awk to a file: $REPLY ms, $(wc -l < o) lines"
    done
}

if want T; then if [[ -n $GT ]]; then ( sec_T "$GT" ); else say "T no GNU tar"; fi; fi
if want Z; then if (( ${#SZS[@]} )); then ( sec_Z "${SZS[0]}" ); else say "Z no 7-Zip"; fi; fi
if want U; then if [[ -n $UZ ]]; then ( sec_U ); else say "U no unzip"; fi; fi
if want W; then ( sec_W ); fi
if want S; then ( sec_S ); fi
say "done in $SECONDS s"
exit 0
