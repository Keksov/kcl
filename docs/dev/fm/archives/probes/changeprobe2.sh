#!/usr/bin/env bash
# Throwaway (branch perf-arc only, never main): the second probe of stage A4 (kcl/docs/dev/fm/archives, A4_FACTS.md §5).
# A diagnostic: exit 0 always, each call bounded, files only in a mktemp folder.
# Output: `arc: Q.case [program] rc=N verdict`; further lines of a case have `| ` behind the program. Bytes that are no
# plain ASCII, and a backslash, as \ooo. ARCPROBE_ONLY='R1* R3.zip*' picks cases, ARCPROBE_SECS (540) ends the asking,
# ARCPROBE_7Z names one program.
#   R1 INTO: cat, d, a from the root by the long name, rn    R2 full disk, then t    R3 time of a renamed DOS entry
#   R4 links of 7-Zip for Windows in a listing    R5 rights of OUT    R6 a path over 260    R7 find before createJob
#   R8 -sae: does the program work on exactly OUT   (where it is known, all other calls have it)
(( BASH_VERSINFO[0] >= 5 )) || { echo "arc: bash $BASH_VERSION: older than 5, skipped"; exit 0; }
set -u
base=${RUNNER_TEMP:-${TMPDIR:-/tmp}}
if [[ $base == [A-Za-z]:[/\\]* ]]; then base=$(cygpath -u "$base"); fi
T=$(mktemp -d "$base/arcprobe.XXXXXX") || { echo "arc: no temp dir under $base"; exit 0; }
T=$(cd "$T" && pwd -P) T2=''
clean() { local d; cd /; for d in "$T" ${T2:+"$T2"}; do chmod -R u+rwx "$d" 2>/dev/null; rm -rf -- "$d"; [[ ! -e $d ]] || echo "arc: cleanup left $d"; done; }
trap clean EXIT
trap 'exit 143' TERM INT HUP
cd "$T" || exit 0
LIMIT=${ARCPROBE_SECS:-540} LF=$'\n' TAB=$'\t'
say() { printf 'arc: %s\n' "$*"; }
TMO=''; for t in timeout gtimeout; do if "$t" -k 1 5 true 2>/dev/null; then TMO=$t; break; fi; done
r() { # SECS CMD... : bounded, no stdin
    local s=$1; shift
    if [[ -n $TMO ]]; then "$TMO" -k 3 "$s" "$@"; else perl -e 'alarm shift; exec @ARGV or exit 127' "$s" "$@"; fi </dev/null
}
WIN=''; case $OSTYPE in cygwin*|msys*) WIN=1 ;; esac
U8=C.UTF-8; [[ $OSTYPE == darwin* ]] && U8=en_US.UTF-8
ROOT=''; [[ -z $WIN && $(id -u) == 0 ]] && ROOT=1
ENVV=(LC_ALL=$U8); [[ -z $WIN ]] || ENVV+=(MSYS2_ARG_CONV_EXCL='*' MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native)
[[ -z $WIN ]] || export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native
BASIC=(-spd -ssc -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1)
vis() { LC_ALL=C awk 'BEGIN { for (i = 1; i < 256; i++) O[sprintf("%c", i)] = i } { s = ""; for (i = 1; i <= length($0); i++) { c = substr($0, i, 1); s = s (c >= " " && c < "\177" && c != "\\" ? c : sprintf("\\%03o", O[c])) } print s }'; }
sum() { cksum < "$1" 2>/dev/null; } # (there is no cmp on each row)

# ---- one call. z CWD ARG...: RC (HANG when it was ended); what it said is added to $T/said
ZONE=UTC0
z() {
    local d=$1; shift
    ( cd "$d" && r 25 env "${ENVV[@]}" TZ="$ZONE" "$Z" "$@" ) >> "$T/said" 2>&1; RC=$?
    case $RC in 124|137|142) RC=HANG ;; esac
}
word() { # W = what was said, one line
    W=$(tr -d '\r' < "$T/said" | grep -v -e '^ *$' -e '^7-Zip' -e '^p7zip' -e '^Scan' -e '^---' | head -n 4 | vis | tr '\n' ' ' | cut -c1-260); W=${W:+ said: $W}; : > "$T/said"
}
p() { REPLY=$1; if [[ -n $NAT ]]; then REPLY=$(cygpath -m "$1"); fi; } # a path as the program takes it
out() { say "$Q [$L] $*"; }
more() { local l; while IFS= read -r l; do [[ -z $l ]] || out "| $l"; done <<< "$1"; }
q() {
    local x; Q=$1; : > "$T/said"
    if [[ -n ${ARCPROBE_ONLY-} ]]; then for x in $ARCPROBE_ONLY; do [[ $Q != $x ]] || break; done; [[ $Q == $x ]] || return 1; fi
    if (( SECONDS > LIMIT )); then out 'no time left'; return 1; fi
}
opt() { M=(); if [[ $1 == zip ]]; then M=(-mcu=on); fi; }
lst() { local f=$1 n; shift; for n; do printf '"%s"\n' "$n"; done > "$T/$f"; }

# sl FILE: a line per entry, NAME and what -slt says of it but for the place in the archive and the time of reading
sl() {
    p "$1"
    r 25 env "${ENVV[@]}" TZ="$ZONE" "$Z" l -slt -ba -spd -sccUTF-8 -- "$REPLY" 2>&1 | tr -d '\r' | LC_ALL=C awk -v nat="$NAT" '
        function flush() { if (name != "") print name "\t" s; name = s = "" }
        /^Path = / { flush(); name = substr($0, 8); if (nat) gsub(/\\/, "/", name); next }
        /^(Size|Modified|Attributes|CRC|Comment|Characteristics|Host OS|Version|Folder|Symbolic Link|Encrypted) = ./ { k = index($0, " = "); v = substr($0, k + 3); sub(/ : UTF8/, "", v); if (v != "-") s = s " " substr($0, 1, k - 1) "=" v }
        END { flush() }'
}
# delta WANTED GOT: D = the lines of only one of them, `-` or `+` in front
delta() { D=$(LC_ALL=C awk '{ N[$0] += w } END { for (l in N) for (i = N[l]; i != 0; i += i > 0 ? -1 : 1) print (i > 0 ? "+" : "-") l }' w=-1 "$1" w=1 "$2" | LC_ALL=C sort | head -n 8 | tr '\t' ' ' | vis | sed 's/00000*/0~/g' | cut -c1-300); }

# ---- a small zip of our own: entries of no data, or of DATA with its sum. le N V: R = V in N bytes
le() { local i c; R=''; for (( i = 0; i < $1; i++ )); do printf -v c '\\%03o' $(( $2 >> 8 * i & 255 )); R+=$c; done; }
les() { local s=''; while (( $# )); do le "$1" "$2"; s+=$R; shift 2; done; R=$s; }
zinit() { ZL='' ZC='' ZN=0 ZO=0; }
ent() { # NAME DATE TIME [OS EA DATA LEN CRC]
    local os=${4:-3} ea=${5:-$(( 8#100644 << 16 ))} d=${6-} len=${7:-0} crc=${8:-0} n=${#1}
    les 4 $(( 0x04034b50 )) 2 10 2 0 2 0 2 "$3" 2 "$2" 4 "$crc" 4 "$len" 4 "$len" 2 "$n" 2 0; ZL+=$R$1$d
    les 4 $(( 0x02014b50 )) 1 20 1 "$os" 2 10 2 0 2 0 2 "$3" 2 "$2" 4 "$crc" 4 "$len" 4 "$len" 2 "$n" 2 0 2 0 2 0 2 0 4 "$ea" 4 "$ZO"; ZC+=$R$1
    ZO=$(( ZO + 30 + n + len )) ZN=$(( ZN + 1 )) ZD=$(( ${ZD:-0} + 46 + n ))
}
# shellcheck disable=SC2059
zfin() { les 4 $(( 0x06054b50 )) 2 0 2 0 2 "$ZN" 2 "$ZN" 4 "$ZD" 4 "$ZO" 2 0; printf "$ZL$ZC$R" > "$1"; ZD=0; }
# rz FILE: `NAME DOS-TIME SECONDS(of that clock, as UTC) NTFS UT OFFSET` for each entry; then `dir OFFSET SIZE`
rz() {
    od -An -v -tu1 "$1" | LC_ALL=C awk '
    function num(p, k,   v) { for (v = 0; k-- > 0; ) v = v * 256 + Y[p + k]; return v }
    function days(y, m, d) { if (m < 3) { y--; m += 12 } return 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + d - 719469 }
    { for (i = 1; i <= NF; i++) Y[++n] = $i + 0 }
    END {
        for (e = n - 21; e > 0; e--) if (num(e, 4) == 101010256) break
        if (e < 1) { print "no end record"; exit }
        c = num(e + 10, 2); d = num(e + 16, 4); q = d + 1
        for (i = 1; i <= c; i++) {
            s = ""; nl = num(q + 28, 2); xl = num(q + 30, 2); for (k = 0; k < nl; k++) s = s sprintf("%c", Y[q + 46 + k])
            t = num(q + 12, 2); y = num(q + 14, 2); nt = ut = "-"
            for (x = q + 46 + nl; x + 4 <= q + 46 + nl + xl; x += 4 + num(x + 2, 2)) {
                if (num(x, 2) == 10) nt = sprintf("%.1f", (num(x + 16, 4) * 4294967296 + num(x + 12, 4)) / 10000000 - 11644473600)
                if (num(x, 2) == 21589) ut = num(x + 5, 4)
            }
            printf "%s %d-%02d-%02dT%02d:%02d:%02d %.0f %s %s %d\n", s, 1980 + int(y / 512), int(y / 32) % 16, y % 32, int(t / 2048), int(t / 32) % 64, t % 32 * 2, days(1980 + int(y / 512), int(y / 32) % 16, y % 32) * 86400 + int(t / 2048) * 3600 + int(t / 32) % 64 * 60 + t % 32 * 2, nt, ut, num(q + 42, 4)
            q += 46 + nl + xl + num(q + 32, 2)
        }
        print "dir", d, n
    }'
}

# ---- the programs -----------------------------------------------------------------------------------------------
say "V $(uname -srm) OSTYPE=$OSTYPE bash $BASH_VERSION root=${ROOT:-0} timeout=${TMO:-perl} T=$T"
ZS=() LS=() SEEN=' '
if [[ -n ${ARCPROBE_7Z-} ]]; then CAND=("$ARCPROBE_7Z"); else mapfile -t CAND < <(type -aP 7zz 7z 7za); fi
if [[ -n $WIN && -z ${ARCPROBE_7Z-} && -n ${PROGRAMFILES-} ]]; then CAND=("$(cygpath -u "$PROGRAMFILES")/7-Zip/7z.exe" ${CAND[@]+"${CAND[@]}"}); fi
for c in ${CAND[@]+"${CAND[@]}"}; do
    [[ -x $c ]] || continue
    if [[ ${c,,} == *chocolatey* ]]; then say "V $c: a starter, passed over"; continue; fi
    r 10 "$c" i > said 2>&1
    pv=$(tr -d '\r' < said | sed -n 's/.*p7zip Version \([0-9.]*\).*/\1/p' | head -n 1)
    n=$(tr -d '\r' < said | grep -m1 '7-Zip' | sed 's/^[^0-9]*7-Zip[^0-9]*\([0-9][0-9]*\.[0-9]*\).*/\1/')
    if [[ -n $pv ]]; then l=p7zip-$pv; elif [[ -n $(tr -cd '\r' < said) ]]; then l=win-$n; else l=7zip-$n; fi
    if [[ $SEEN == *" $l "* ]]; then continue; fi
    SEEN+="$l "; ZS+=("$c"); LS+=("$l"); say "V $c = [$l]"
done
: > said
(( ${#ZS[@]} )) || { say 'V no 7-Zip here'; exit 0; }

# ---- the sources: `s dir` with links, `p dir` without
CYR=$'\320\237' BAD=$'bad\377'
tree() { # FOLDER LINKS
    local d=$1/$CYR n
    mkdir -p "$d/d/empty" "$d/$CYR$CYR/e e"
    ( cd "$d" || exit
      for n in ' lead' 'br[1]' -dash @at "o'q" "$CYR.txt" 'star*' 'q?' 'q"q' plain "$CYR$CYR/e e/f" d/in d/suid d/private "d/$BAD" d/tab$'\t'x; do printf '%s' "$n" > "./$n"; done
      chmod 4755 d/suid; chmod 600 d/private; chmod 750 d/empty
      if [[ -n $2 ]]; then ln -s plain lf; ln -s d ld; ln -s nothing ln; ln -s in d/lf; ln -s empty d/ld; ln -s ../nothing d/ln; ln -s / d/la; fi
      find . -type d ! -name . -o -type f | while IFS= read -r n; do touch -t 200102030405.07 "$n"; done ) 2>/dev/null
}
tree 's dir' 1; tree 'p dir' ''
mkdir -p seed/x/y "seed/z z/$CYR[1]"; for n in top x/y/old x/y/gone "z z/$CYR[1]/old"; do echo "$n" > "seed/$n"; done
if [[ -n $WIN && -n ${GITHUB_ACTIONS-} ]]; then # a folder on the other drive (elsewhere: nothing is written there)
    case $(cygpath -m "$T") in [Cc]:*) x=D:/ ;; *) x=C:/Windows/Temp ;; esac
    T2=$(mktemp -d "$(cygpath -u "$x")/arcprobe.XXXXXX" 2>/dev/null) || T2=''
fi

# from DIR NAME...: what is to be packed; ref.d = the listing of what `a` in DIR makes of it
from() {
    DIR=$1; shift; NAMES=("$@"); lst ln "${NAMES[@]}"; rm -f "ref.$E"; p "$T/ref.$E"; X=$REPLY; p "$T/ln"
    z "$DIR" a "-t$E" "${O[@]}" "${M[@]}" -snl "$X" "@$REPLY"; REFRC=$RC; sl "$T/ref.$E" > ref.d
}
# way INTO [LOGICAL]: seed.E, without x/y/gone, with NAMES of DIR in INTO, by the long names. As asked: just that, each entry
# as it was in the seed or as `a` in DIR stores it, so no entry of a parent folder either
way() {
    local into=$1 root=/ rel n rcs f=o.$E; local -a a=() b=()
    if [[ -n ${2-} ]]; then rel=$DIR; else rel=$(cd "$DIR" && pwd -P) || { out 'pwd -P: no answer'; return; }; fi
    if [[ -n $NAT ]]; then rel=$(cygpath -m "$rel"); root=${rel%%/*}/; rel=${rel#?:}; fi
    rel=${rel#/}; rel=${rel:+$rel/}
    for n in "${NAMES[@]}"; do a+=("$rel$n"); b+=("$rel$n" "$into/$n"); done
    lst la "${a[@]}"; lst lb "${b[@]}"; lst lg x/y/gone
    rm -f "$f"; cat "${SEED:-seed.$E}" > "$f"; sl "$T/$f" > seed.d; p "$T/$f"; X=$REPLY; p "$T"
    z "$T" d "${O[@]}" "$X" "@$REPLY/lg"; rcs=$RC
    z "$root" a "${O[@]}" "${M[@]}" -snl "$X" "@$REPLY/la"; rcs+=,$RC
    z "$root" rn "${O[@]}" "${M[@]}" "$X" "@$REPLY/lb"; rcs+=,$RC
    { grep -v "^x/y/gone$TAB" seed.d; I="$into/" LC_ALL=C awk '{ print ENVIRON["I"] $0 }' ref.d; } > want.d
    sl "$T/$f" > got.d; delta want.d got.d; word
    z "$T" t "${O[@]}" -p "$X"
    if [[ -z $D && $rcs$REFRC == 0,0,00 ]]; then out "rc=$rcs as asked, $(grep -c . ref.d) entries, t=$RC"; else out "rc=$rcs NOT AS ASKED ($(( $(grep -c . ref.d) )) entries wanted, a in DIR rc=$REFRC), t=$RC$W"; more "$D"; fi
    : > said
}

for (( zi = 0; zi < ${#ZS[@]}; zi++ )); do
    Z=${ZS[zi]} L=${LS[zi]} NAT='' P7=''; case $L in win*) NAT=1 ;; p7*) P7=1 ;; esac
    src="$T/s dir/$CYR"; if [[ -n $P7 ]]; then src="$T/p dir/$CYR"; fi
    names=(' lead' 'br[1]' -dash @at "o'q" "$CYR.txt" plain d "$CYR$CYR"); [[ -n $NAT ]] || names+=('star*' 'q?' 'q"q')
    [[ -n $P7 ]] || for n in lf ld ln; do [[ ! -L $src/$n ]] || names+=("$n"); done
    # which calls know -sae: the ones for a name that is not there change nothing
    O=("${BASIC[@]}"); Q=R8.known; p "$T"; TP=$REPLY; x='' n=''; lst lg zz; lst lb zz yy; lst lf top; rm -f k.zip; z "$T/seed" a -tzip "${O[@]}" "$TP/k.zip" "@$TP/lf"
    for k in a d rn t l; do
        : > said
        case $k in a) z "$T/seed" a -tzip "${O[@]}" -sae "$TP/k.zip" "@$TP/lf" ;; d) z "$T" d "${O[@]}" -sae "$TP/k.zip" "@$TP/lg" ;; rn) z "$T" rn "${O[@]}" -sae "$TP/k.zip" "@$TP/lb" ;; *) z "$T" $k "${O[@]}" -sae "$TP/k.zip" ;; esac
        x+=" $k rc=$RC"; if [[ $RC != 0 ]]; then word; x+=$W; [[ $k == l ]] || n=1; fi
    done
    [[ -n $n ]] || O+=(-sae); out "$x; -sae in the other calls: $([[ -n $n ]] && echo no || echo yes)"
    for E in zip 7z; do
        opt $E; rm -f seed.$E; p "$T/seed.$E"; X=$REPLY; lst ls top x "z z"; p "$T/ls"; z "$T/seed" a "-t$E" "${O[@]}" "${M[@]}" "$X" "@$REPLY"
        SEED=''
        if [[ -z ${ARCPROBE_ONLY-} || $ARCPROBE_ONLY == *R1* ]]; then
            Q=R1.$E.sources; from "$src" "${names[@]}"; word
            out "a in DIR rc=$REFRC, $(grep -c . ref.d) entries, links on the disk: $(find "$src" -type l | wc -l | tr -d ' ')$W"
            if [[ $E == zip ]]; then more "$(grep -e '^d/suid' -e '^d/private' -e '^lf' -e '^d/ln' -e '^d/bad' -e '^d/empty' ref.d | tr '\t' ' ' | vis | cut -c1-230)"; fi
            for n in x/y new/two "z z/$CYR[1]" "-n/@w o'q"; do if q "R1.$E.into <$(vis <<< "$n")>"; then way "$n"; fi; done
            # the first part of the long name is in the archive too
            rel=$src; if [[ -n $NAT ]]; then rel=$(cygpath -m "$src"); rel=${rel#?:}; fi; rel=${rel#/}; first=${rel%%/*}
            for n in "$first" "$first/other" "$rel/plain" "$rel/d/own"; do
                case $n in "$first") k='a file of the name of the first part' ;; */other) k='a file in the first part' ;; */plain) k='a file of just that long name' ;; *) k='a file below a long name' ;; esac
                if q "R1.$E.there: $k"; then cat seed.$E > there.$E; lst lb top "$n"; p "$T/there.$E"; X=$REPLY; p "$T/lb"; z "$T" rn "${O[@]}" "${M[@]}" "$X" "@$REPLY"; SEED=there.$E; way x/y; SEED=''; fi
            done
            if q "R1.$E.DIR below a link, pwd -P"; then
                if [[ -L lnk ]] || ln -s "${src%/*}" lnk 2>/dev/null && [[ -L lnk ]]; then DIR=$T/lnk/$CYR; way x/y; if q "R1.$E.DIR below a link, by that name"; then way x/y 1; fi; else out 'no link here'; fi
                rm -f lnk
            fi
            if q "R1.$E.DIR below a folder that cannot be read"; then
                if [[ -n $WIN$ROOT ]]; then out 'can be read here all the same'; else
                    mkdir -p np/dir; echo a > np/dir/a; chmod 311 np; from "$T/np/dir" a; way x/y; chmod 711 np; rm -rf np
                fi
            fi
            if q "R1.$E.DIR on another drive"; then
                if [[ -z $T2 ]]; then out 'no other drive asked'; else mkdir -p "$T2/$CYR d/s"; echo a > "$T2/$CYR d/a"; echo b > "$T2/$CYR d/s/b"; from "$T2/$CYR d" a s; way x/y; fi
            fi
            if q "R1.$E.DIR is the root"; then
                n=''; [[ -n $WIN$P7 ]] || n=$(find / -maxdepth 1 -type l 2>/dev/null | head -n 1)
                if [[ -z $n && -z $WIN ]]; then for x in /srv /mnt /media /opt; do if [[ -d $x && -r $x && -z $(ls -A "$x") ]]; then n=$x; break; fi; done; fi
                if [[ -z $n ]]; then out 'nothing small there, not asked'; else from / "${n#/}"; way x/y; more "with $n"; fi
            fi
        fi
        if q "R6.$E.path over 260"; then
            if [[ -z $WIN ]]; then out 'Windows only'; else
                d=$T/long f=''; for k in 1 2 3 4 5; do f+=/$k$CYR$(printf '%050d' "$k"); done
                if mkdir -p "$d$f/s" 2>/dev/null && echo a > "$d$f/a" && echo b > "$d$f/s/b"; then find "$d" -depth -exec touch -t 200102030405.07 {} \;
                    [[ -z $NAT ]] || more "LongPathsEnabled: $(MSYS2_ARG_CONV_EXCL='*' r 10 reg query 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' /v LongPathsEnabled 2>&1 | tr -d '\r' | grep -o '0x.*')"
                    for k in "$d$f" "$d"; do
                        if [[ $k == "$d" ]]; then n=("${f:1:53}"); n=("${n[0]%%/*}"); else n=(a s); fi
                        from "$k" "${n[@]}"; word; p "$k"; more "DIR has ${#REPLY} characters: a in DIR rc=$REFRC, $(grep -c . ref.d) entries$W"; way x/y
                    done
                else out 'cannot be made here'; fi
                rm -rf long
            fi
        fi
        if q "R4.$E.links of this 7-Zip for Windows, -snl"; then
            if [[ -z $NAT ]]; then out 'not this program'; elif [[ ! -L $src/lf ]]; then out 'no links here'; else
                mapfile -t arr < <(cd "$src" && find lf ld ln -type l 2>/dev/null); from "$src" "${arr[@]}"; was=("$Z" "$L")
                out "rc=$REFRC, on the disk: ${arr[*]}"
                for (( x = 0; x < ${#ZS[@]}; x++ )); do Z=${ZS[x]} NAT=''; [[ ${LS[x]} != win* ]] || NAT=1; more "by ${LS[x]}:"; more "$(sl "$T/ref.$E" | tr '\t' ' ' | vis | cut -c1-260)"; done
                Z=${was[0]} L=${was[1]} NAT=1
            fi
        fi
        if q "R5.$E.rights and owner of OUT"; then
            for k in 600 640 664 755; do
                rm -f m.$E; cat seed.$E > m.$E; chmod $k m.$E; n=$k; if [[ -n $ROOT ]]; then chown 1234:1235 m.$E; fi
                x=$(ls -lin m.$E | awk '{ print $1, $2, $4, $5 }'); lst lg x/y/gone; p "$T"; z "$T" d "${O[@]}" "$REPLY/m.$E" "@$REPLY/lg"
                n=$(ls -lin m.$E | awk '{ print $1, $2, $4, $5 }'); word
                out "$k umask $(umask): rc=$RC before ${x#* }, after ${n#* }, $( [[ ${x%% *} == "${n%% *}" ]] && echo 'the same file' || echo 'a new file')$W"
            done
        fi
    done

    # R8: OUT is ex/NAME. A line per name and way: the status, the files that are there then, is OUT as it should be
    has() { local e; e=$(sl "$T/ex/$1" | cut -f1 | LC_ALL=C sort | tr '\n' ' '); if [[ $e == "$2 " ]]; then H='OUT right'; else H="OUT WRONG: ${e:-no entries }"; fi; H="[$(cd ex && find . -type f | sed 's,^./,,' | LC_ALL=C sort | tr '\n' ' ')] $H"; }
    clear() { rm -rf ex; mkdir -p ex/a.b ex/src; echo a > ex/src/one; echo b > ex/src/two; mv ex/src exsrc 2>/dev/null || rm -rf ex/src; }
    for E in zip 7z; do
        for n in new new.tmp new.zip a.b/new; do
            [[ $E$n != zipnew.zip ]] || n=new.7z
            for k in without -t -sae '-t -sae'; do
                q "R8.$E.<$n> $k" || continue
                w=() sa=''; [[ $k != -t* ]] || w=("-t$E"); if [[ $k == *-sae ]]; then w+=(-sae); sa=-sae; [[ ${O[*]} == *-sae* ]] || { out 'not known here'; continue; }; fi
                opt $E; lst lf one two; lst lg one; lst lb one six; clear; X=$TP/ex/$n
                z "$T/exsrc" a "-t$E" "${BASIC[@]}" "${M[@]}" ${sa:+"$sa"} "$X" "@$TP/lf"; has "$n" 'one two'; x="a rc=$RC $H"
                rm -f pure.$E; z "$T/exsrc" a "-t$E" "${BASIC[@]}" "${M[@]}" "$TP/pure.$E" "@$TP/lf"
                clear; cat pure.$E > "ex/$n"; z "$T" d "${BASIC[@]}" ${w[@]+"${w[@]}"} "$X" "@$TP/lg"; has "$n" two; x+="; d rc=$RC $H"
                clear; cat pure.$E > "ex/$n"; z "$T" rn "${BASIC[@]}" "${M[@]}" ${w[@]+"${w[@]}"} "$X" "@$TP/lb"; has "$n" 'six two'; word; out "$x; rn rc=$RC $H$W"
            done
            # the names in the folder while it works, and what a limit for the file (a signal) leaves
            q "R8.$E.<$n> at work" || continue
            [[ -e big ]] || head -c 12000000 /dev/urandom > big
            lst lf big; clear; cat pure.$E > "ex/$n"; ( z "$T" a "-t$E" "${O[@]}" "${M[@]}" -mx=1 "$TP/ex/$n" "@$TP/lf"; echo "$RC" > rc ) & k=$!
            x=' '; while kill -0 $k 2>/dev/null; do for w in ex/* ex/a.b/*; do if [[ -f $w && $x != *" ${w#ex/} "* ]]; then x+="${w#ex/} "; fi; done; done; wait $k
            word; x="rc=$(<rc), seen:$x$W"
            if [[ -z $WIN ]]; then clear; cat pure.$E > "ex/$n"; ( ulimit -c 0; ulimit -f 1; z "$T" a "-t$E" "${O[@]}" "${M[@]}" -mx=1 "$TP/ex/$n" "@$TP/lf"; echo "$RC" > rc ) 2>/dev/null; : > said; has "$n" 'one two'; x+="; ended by a signal rc=$(<rc): $H"; fi
            out "$x"
        done
    done

    # R2: breaks at each KB. f1 is made so long that the second entry starts at 2048
    if q R2.zip.good; then
        if [[ -n $WIN ]]; then out 'no limit for files here'; else
            rm -rf full; mkdir full; head -c 2000 /dev/urandom > full/a1; head -c 2500 /dev/urandom > full/a2; for k in {10..39}; do echo "$k" > full/b$k; done
            mapfile -t arr < <(cd full && ls | cat); lst lf "${arr[@]}"; opt zip
            p "$T"; TP=$REPLY; full() { rm -f f.zip; z "$T/full" a -tzip "${O[@]}" "${M[@]}" "$TP/f.zip" "@$TP/lf"; }
            full; k=$(rz f.zip | awk '$1 == "a2" { print $6 }'); head -c $(( 4048 - ${k:-2048} )) /dev/urandom > full/a1; full; cp f.zip good.zip
            G=$(rz good.zip); read -r x DS ES <<< "${G##*"$LF"}"; if [[ $x != dir ]]; then DS=0 ES=0; fi; out "rc=$RC a2 at $(awk '$1 == "a2" { print $6 }' <<< "$G"), directory at $DS, $ES bytes"
            where() { if (( $1 >= ES )); then K=enough; elif (( $1 > DS )); then K='in the directory'; elif (( $1 == DS )); then K='before the directory'; elif grep -q " $1\$" <<< "$G"; then K='between two entries'; else K='in an entry'; fi; }
            for how in 'a, new' 'd, in place'; do
                Q="R2.zip.full disk, $how"
                for (( k = 1; k * 1024 < ES + 1024; k++ )); do
                    rm -f f.zip f.zip.tmp; where $(( k * 1024 )); lst lg b39
                    if [[ $how == a* ]]; then ( trap '' XFSZ; ulimit -f $k; z "$T/full" a -tzip "${O[@]}" "${M[@]}" "$TP/f.zip" "@$TP/lf"; echo "$RC" > "$T/rc" )
                    else cp good.zip f.zip; ( trap '' XFSZ; ulimit -f $k; z "$T" d "${O[@]}" "$TP/f.zip" "@$TP/lg"; echo "$RC" > "$T/rc" ); fi
                    n=$(<rc); word; x='nothing left'
                    if [[ -e f.zip ]]; then if [[ $(sum f.zip) == "$(sum good.zip)" ]]; then x='whole, as without a limit or before'; else z "$T" t "${O[@]}" -p "$TP/f.zip"; x="$(( $(wc -c < f.zip) )) bytes, t=$RC"; word; fi; fi
                    out "$k KB, $K: rc=$n $x$( [[ -e f.zip.tmp ]] && echo ', f.zip.tmp there')$W"
                done
            done
        fi
    fi
    # R3: 2026-07-15, 2026-01-15 12:00:02 and 2026-10-25 02:30:00 (an hour that Berlin has twice)
    zinit; ent jul $(( 46 << 9 | 7 << 5 | 15 )) $(( 12 << 11 | 1 )); ent jan $(( 46 << 9 | 1 << 5 | 15 )) $(( 12 << 11 | 1 )); ent oct $(( 46 << 9 | 10 << 5 | 25 )) $(( 2 << 11 | 30 << 5 )); zfin dos.zip
    for k in Europe/Berlin CET-1CEST,M3.5.0,M10.5.0/3 UTC0; do
        if [[ -n $NAT && $k != UTC0 ]]; then continue; fi # (it does not heed TZ)
        q "R3.zip.rn, TZ=$k" || continue
        ZONE=$k; opt zip; cat dos.zip > t.zip; sl "$T/t.zip" > old.d; lst lb jul Jul jan Jan oct Oct; p "$T"
        z "$T" rn "${O[@]}" "${M[@]}" "$REPLY/t.zip" "@$REPLY/lb"; word; out "rc=$RC (July here: $(TZ=$k date -d '2026-07-15 12:00:00Z' +%z 2>/dev/null || TZ=$k date -r 1784116800 +%z))$W"
        times() { sed -n 's/^\([A-Za-z]*\).* Modified=\([-0-9]* [:.0-9]*\).*/\1 \2/p' "$1" | tr '\n' ';'; }
        sl "$T/t.zip" > new.d; more "listed before: $(times old.d)"; more "listed after: $(times new.d)"; ZONE=UTC0; sl "$T/t.zip" > new.d; more "after, by TZ=UTC0: $(times new.d)"; ZONE=UTC0
        more "$(rz t.zip | awk '$1 != "dir" { print "own reader:", $1, "DOS", $2, "NTFS", $4, $4 == "-" ? "" : "NTFS less DOS clock: " $4 - $3 }')"
    done
    # a link as 7-Zip for Windows stores it (a file and a folder of reparse data), written by us
    if q R4.zip.made by hand; then
        zinit; ent ln 23791 24576 0 $(( 0x420 )) '\035\000\000\240\013\000\000\000\002\000\000\000nothing' 19 2357115461; ent ld/ 23791 24576 0 $(( 0x410 )); ent f 23791 24576 0 32; zfin hand.zip
        z "$T" t "${O[@]}" -p "$(p "$T/hand.zip"; echo "$REPLY")"; word; out "t=$RC$W"; more "$(sl "$T/hand.zip" | tr '\t' ' ' | vis)"
    fi
done

# ---- R7 ---------------------------------------------------------------------------------------------------------
# LIST is the one 7-Zip gets, "NAME" a line. KINDS: what is good; with p7zip without -o -type l
L=find Z=''
STOP='exec find "$@" ! \( -type f -o -type d -o -type l \) -exec sh -c '\''printf "%s\n" "$1"; kill "$PPID"'\'' sh {} \;'
QUIT='find "$@" ! \( -type f -o -type d -o -type l \) -print -quit'
PIPE='find "$@" ! \( -type f -o -type d -o -type l \) -print'
ask() { ( cd odd && LC_ALL=C sed 's,^"\(.*\)"$,./\1,' ../lo | tr '\n' '\0' | r2 xargs -0 sh -c "$1" sh 2>"$T/said" ); }
r2() { if [[ -n $TMO ]]; then "$TMO" 20 "$@"; else perl -e 'alarm shift; exec @ARGV' 20 "$@"; fi; }
FROM=$PATH
for via in '' busybox; do
    PATH=$FROM L=find
    if [[ -n $via ]]; then
        type -P busybox >/dev/null || continue
        L=busybox-find; mkdir bb; for n in find xargs; do ln -s "$(type -P busybox)" bb/$n; done; PATH=$T/bb:$PATH; hash -r
    fi
    q R7.find || continue
    rm -rf odd; out "$(type -P find) $(type -P xargs): $(find --version 2>&1 | head -n 1 | vis | cut -c1-60)"
    odd=(-x '!' '(' ')' ' b ' "o'q" 'a"b' 'st*r' 'back\slash' "$CYR" -print dir)
    [[ -z $WIN ]] || odd=(-x '!' '(' ')' ' b ' "o'q" "$CYR" -print dir)
    mkdir -p odd/dir/sub "odd/(two"; for n in "${odd[@]}"; do [[ $n == dir ]] || echo x > "odd/$n"; done; echo x > odd/dir/sub/f; ln -s nothing odd/dir/sub/l 2>/dev/null
    lst lo "${odd[@]}"
    for k in STOP QUIT PIPE; do
        w=${!k}; rm -f odd/dir/sub/p "odd/(two/p"; lst lo "${odd[@]}"
        x=$(ask "$w"); Q="R7.$k"; word; out "only good ones: <$(vis <<< "$x")>$W"
        if mkfifo odd/dir/sub/p "odd/(two/p" 2>/dev/null; then
            lst lo "${odd[@]}" '(two' "${odd[@]}"; x=$(ask "$w"); word; out "two pipes, one asked for twice, in $(( $(grep -c . <<< "$x") )) lines: <$(vis <<< "$x" | tr '\n' '|')>$W"
            for n in {1..3000}; do printf '"-x"\n'; done > many; { cat many; printf '"(two"\n'; cat many; printf '"dir"\n'; } > lo; x=$(ask "$w"); word; out "behind 3000 names: <$(vis <<< "$x" | tr '\n' '|')>$W"
        else out 'no pipes here'; fi
        w=${w/ -o -type l/}; rm -f odd/dir/sub/p "odd/(two/p"; lst lo "${odd[@]}"; x=$(ask "$w"); word; out "for p7zip: <$(vis <<< "$x")>, $( [[ -L odd/dir/sub/l ]] && echo 'a link is there' || echo 'no link here')$W"
    done
    Q=R7.words; out "sed 's,^\"\\(.*\\)\"\$,./\\1,' LIST | tr '\\n' '\\0' | xargs -0 sh -c STOP sh, STOP: $STOP"
done
PATH=$FROM
say "V done in $SECONDS s"
