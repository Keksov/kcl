#!/usr/bin/env bash
# Throwaway (branch perf-arc only, never main): stage A4a of kcl/docs/dev/fm/archives/A4_CARD.md, what 7-Zip does
# when it CHANGES an archive. A diagnostic: exit 0 always, each call bounded, files only in a mktemp folder.
#
# Output: `arc: QUESTION.CASE [PROGRAM] rc=N VERDICT`, the same case the same words on every row, so
#     sort -k2,2 of all rows puts the answers to one question side by side. Details are further lines of the same
#     case with `| ` behind the program. Names: a byte that is no plain ASCII, and a backslash, as \ooo.
# ARCPROBE_ONLY='Q1* Q3.zip*' picks cases, ARCPROBE_SECS (540) ends the asking, ARCPROBE_7Z names one program.
#
#   Q1 what stays, field by field   Q2 names that cannot be asked for   Q3 d and rn by odd names   Q4 a
#   Q5 INTO   Q6 rn   Q7 empty archives   Q8 statuses   Q9 lists with a backslash, OUT.tmp, open files (Windows)
# The archives are read by our own awk (rdzip, rd7z); `self` lines show that it and the comparison see a change.
(( BASH_VERSINFO[0] >= 5 )) || { echo "arc: bash $BASH_VERSION: older than 5, skipped"; exit 0; }
set -u
base=${RUNNER_TEMP:-${TMPDIR:-/tmp}}
if [[ $base == [A-Za-z]:[/\\]* ]]; then base=$(cygpath -u "$base"); fi
T=$(mktemp -d "$base/arcprobe.XXXXXX") || { echo "arc: no temp dir under $base"; exit 0; }
trap 'cd /; chmod -R u+rwx "$T" 2>/dev/null; rm -rf -- "$T"; [[ -e $T ]] && echo "arc: cleanup left $T"' EXIT
trap 'exit 143' TERM INT HUP
cd "$T" || exit 0
LIMIT=${ARCPROBE_SECS:-540}
TAB=$'\t' LF=$'\n'

say() { printf 'arc: %s\n' "$*"; }
TMO=''
for t in timeout gtimeout; do if "$t" -k 1 5 true 2>/dev/null; then TMO=$t; break; fi; done
# r SECS CMD... : bounded, no stdin
r() {
    local s=$1; shift
    if [[ -n $TMO ]]; then "$TMO" -k 3 "$s" "$@"; else perl -e 'alarm shift; exec @ARGV or exit 127' "$s" "$@"; fi </dev/null
}
WIN=''; case $OSTYPE in cygwin*|msys*) WIN=1 ;; esac
U8=C.UTF-8; [[ $OSTYPE == darwin* ]] && U8=en_US.UTF-8
CS=1; : > cs; [[ -e CS ]] && CS=0; rm -f cs
ROOT=''; [[ -z $WIN && $(id -u) == 0 ]] && ROOT=1

# ==== writing: bytes as formats of printf (\ooo) =================================================================
le() { local i c v=$2; R=''; for (( i = 0; i < $1; i++ )); do printf -v c '\\%03o' $(( v & 255 )); R+=$c; v=$(( v >> 8 )); done; }
les() { local s=''; while (( $# )); do le "$1" "$2"; s+=$R; shift 2; done; R=$s; }
flen() { local LC_ALL=C s=$1 o='\\[0-7][0-7][0-7]'; s=${s//$o/x}; LEN=${#s}; }
# B = the bytes of a format, as numbers
bytes() {
    local LC_ALL=C i=0 c
    B=()
    while (( i < ${#1} )); do
        if [[ ${1:i:4} == '\'[0-7][0-7][0-7] ]]; then c=$(( 8#${1:i+1:3} )); i=$(( i + 4 )); else printf -v c '%d' "'${1:i:1}"; i=$(( i + 1 )); fi
        B+=("$c")
    done
}
CRCT=()
for (( k = 0; k < 256; k++ )); do c=$k; for (( i = 0; i < 8; i++ )); do c=$(( c & 1 ? (c >> 1) ^ 0xEDB88320 : c >> 1 )); done; CRCT[k]=$c; done
crc32() { local c v=$(( 0xffffffff )); bytes "$1"; for c in ${B[@]+"${B[@]}"}; do v=$(( CRCT[(v ^ c) & 255] ^ (v >> 8) )); done; CRC=$(( v ^ 0xffffffff )); }

# zinit [LEN of what is in front]; ent NAME KEY=VALUE...; zfin KEY=VALUE... > FILE
#   d data (as stored)  crc u of the unpacked, when they are others  m method  fl flags  os ver need
#   mode  ea (else by mode)  ia  t y the time of DOS  xc xl extra fields, central and local  c comment
#   dd=1 sizes behind the data, with a mark; dd=2 without one   z=1 sizes in the local header as zip64
zinit() { ZL='' ZC='' ZN=0 ZO=${1:-0}; }
ent() {
    local n=$1 d='' os=3 ver=30 need=10 fl=0 m=0 t=$(( 12 << 11 )) y=$(( 46 << 9 | 7 << 5 | 1 )) xc='' xl='' c='' ia=0 ea='' mode=100644 crc='' u='' dd='' z='' k nl dl r lc ls lu
    shift; for k; do local "$k"; done
    [[ -n $ea ]] || ea=$(( 8#$mode << 16 ))
    [[ -n $crc ]] || { crc32 "$d"; crc=$CRC; }
    flen "$n"; nl=$LEN; flen "$d"; dl=$LEN; u=${u:-$dl}
    lc=$crc ls=$dl lu=$u
    if [[ -n $dd ]]; then lc=0 ls=0 lu=0; fi
    if [[ -n $z ]]; then les 2 1 2 16 8 "$u" 8 "$dl"; xl=$R$xl ls=$(( 0xffffffff )) lu=$ls need=45; fi
    flen "$xl"
    les 4 $(( 0x04034b50 )) 2 "$need" 2 "$fl" 2 "$m" 2 "$t" 2 "$y" 4 "$lc" 4 "$ls" 4 "$lu" 2 "$nl" 2 "$LEN"; r=$R$n$xl$d
    case $dd in 1) les 4 $(( 0x08074b50 )) 4 "$crc" 4 "$dl" 4 "$u"; r+=$R ;; 2) les 4 "$crc" 4 "$dl" 4 "$u"; r+=$R ;; esac
    flen "$xc"; k=$LEN; flen "$c"
    les 4 $(( 0x02014b50 )) 1 "$ver" 1 "$os" 2 "$need" 2 "$fl" 2 "$m" 2 "$t" 2 "$y" 4 "$crc" 4 "$dl" 4 "$u" 2 "$nl" 2 "$k" 2 "$LEN" 2 0 2 "$ia" 4 "$ea" 4 "$ZO"
    ZC+=$R$n$xc$c
    ZL+=$r; flen "$r"; ZO=$(( ZO + LEN )) ZN=$(( ZN + 1 ))
}
zfin() {
    local c='' stub='' tail='' z64='' k r='' len
    for k; do local "$k"; done
    flen "$ZC"; len=$LEN
    if [[ -n $z64 ]]; then
        les 4 $(( 0x06064b50 )) 8 44 2 45 2 45 4 0 4 0 8 "$ZN" 8 "$ZN" 8 "$len" 8 "$ZO"; r=$R
        les 4 $(( 0x07064b50 )) 4 0 8 $(( ZO + len )) 4 1; r+=$R
    fi
    flen "$c"; les 4 $(( 0x06054b50 )) 2 0 2 0 2 "$ZN" 2 "$ZN" 4 "$len" 4 "$ZO" 2 "$LEN"
    # shellcheck disable=SC2059
    printf "$stub$ZL$ZC$r$R$c$tail"
}
xut() { les 2 $(( 0x5455 )) 2 5 1 "${2:-1}" 4 "$1"; }
xnt() { les 2 10 2 32 4 0 2 1 2 24 8 $(( ($1 + 11644473600) * 10000000 + 1234567 )) 8 $(( ($1 + 11644473601) * 10000000 )) 8 $(( ($1 + 11644473602) * 10000000 )); }
xup() { crc32 "$1"; flen "$2"; les 2 $(( 0x7075 )) 2 $(( LEN + 5 )) 1 1 4 "$CRC"; R+=$2; }
DEF='\313\110\315\311\311\127\310\100\047\271\000' DEFK=(m=8 "d=$DEF" crc=190416896 u=24)

# s7 NAME KIND [ATTR|-]; f7 [EXTRA] > FILE: a 7z of empty files. KIND: f file, d folder, a a file that is to go (anti)
s7init() { N7=() K7=() A7=(); }
s7() { N7+=("$1") K7+=("$2") A7+=("${3:-32}"); }
u16() {
    local i=0 c n k
    bytes "$1"; R=''
    while (( i < ${#B[@]} )); do
        c=${B[i++]} n=0
        if (( c >= 240 )); then n=3 c=$(( c & 7 )); elif (( c >= 224 )); then n=2 c=$(( c & 15 )); elif (( c >= 192 )); then n=1 c=$(( c & 31 )); fi
        while (( n-- > 0 )); do c=$(( c << 6 | B[i++] & 63 )); done
        if (( c > 65535 )); then k=$(( 0xD800 | (c - 65536) >> 10 )); printf -v k '\\%03o\\%03o' $(( k & 255 )) $(( k >> 8 )); R+=$k; c=$(( 0xDC00 | (c - 65536) & 1023 )); fi
        printf -v k '\\%03o\\%03o' $(( c & 255 )) $(( c >> 8 )); R+=$k
    done
    R+='\000\000'
}
# n7 N: R = N as a 7z has numbers
n7() { if (( $1 < 128 )); then le 1 "$1"; elif (( $1 < 16384 )); then les 1 $(( 128 | $1 >> 8 )) 1 $(( $1 & 255 )); else les 1 $(( 192 | $1 >> 16 )) 2 $(( $1 & 65535 )); fi; }
# vec 0|1...: R = these bits
vec() { local b=0 m=128 s=''; for c; do if (( c )); then b=$(( b | m )); fi; m=$(( m >> 1 )); if (( ! m )); then le 1 "$b"; s+=$R; b=0 m=128; fi; done; if (( m < 128 )); then le 1 "$b"; s+=$R; fi; R=$s; }
prop() { flen "$2"; n7 "$LEN"; H+=$1$R$2; }
f7() {
    local n=${#N7[@]} i s H c
    local -a one=() fi=() an=() df=()
    n7 "$n"; H='\001\005'$R
    for (( i = 0; i < n; i++ )); do
        one+=(1); case ${K7[i]} in f) fi+=(1) an+=(0) ;; d) fi+=(0) an+=(0) ;; a) fi+=(1) an+=(1) ;; esac
        if [[ ${A7[i]} == - ]]; then df+=(0); else df+=(1); fi
    done
    vec "${one[@]}"; prop '\016' "$R"; vec "${fi[@]}"; prop '\017' "$R"
    if [[ " ${an[*]} " == *' 1 '* ]]; then vec "${an[@]}"; prop '\020' "$R"; fi
    s='\000'; for i in "${N7[@]}"; do u16 "$i"; s+=$R; done; prop '\021' "$s"
    s='\001\000'; for (( i = 0; i < n; i++ )); do le 8 $(( (1782907200 + i + 11644473600) * 10000000 + 1234567 )); s+=$R; done; prop '\024' "$s"
    vec "${df[@]}"; s='\000'$R'\000'; for i in "${A7[@]}"; do if [[ $i != - ]]; then le 4 "$i"; s+=$R; fi; done; prop '\025' "$s"
    H+='\000\000'
    crc32 "$H"; c=$CRC; flen "$H"; les 8 0 8 "$LEN" 4 "$c"; s=$R; crc32 "$s"; le 4 "$CRC"
    # shellcheck disable=SC2059
    printf '7z\274\257\047\034\000\004'"$R$s$H"
}

# ==== reading: `E N FIELD VALUE` for each entry, `A - FIELD VALUE` for the archive ================================
AWK_COMMON='
function num(p, k,   v) { for (v = 0; k-- > 0; ) v = v * 256 + Y[p + k]; return v }
function hx(p, n,   s) { for (s = ""; n > 0; n--) s = s H[Y[p++]]; return s }
function tag(p, n,   s) { for (s = ""; n > 0; n--) s = s C[Y[p++]]; return s }
# short data as it is, long data as its length and two sums
function sum(p, n,   a, b, k) { if (n <= 40) return hx(p, n); a = 1; b = 0; for (k = n; k > 0; k--) { a = (a + Y[p++]) % 65521; b = (b + a) % 65521 } return "len" n "-" a "-" b }
function E(f, v) { print "E\t" N "\t" f "\t" v }
function A(f, v) { print "A\t-\t" f "\t" v }
BEGIN { for (i = 0; i < 256; i++) { H[i] = sprintf("%02x", i); C[i] = i > 31 && i < 127 && i != 92 ? sprintf("%c", i) : sprintf("\\%03o", i) } }
{ for (i = 1; i <= NF; i++) Y[++n] = $i + 0 }
'
AWK_ZIP=$AWK_COMMON'
function sig(p, c, d) { return p > 0 && Y[p] == 80 && Y[p + 1] == 75 && Y[p + 2] == c && Y[p + 3] == d }
function extra(w, p, e,   k, id, q, c) {
    split("", SEEN)
    for (; p + 4 <= e; p = q + k) { id = H[Y[p + 1]] H[Y[p]]; k = num(p + 2, 2); q = p + 4; if (q + k > e) break; c = SEEN[id]++; E(w ".x" id (c ? "#" c : ""), "[" hx(q, k) "]"); if (id == "0001") Z = q }
    if (p < e) E(w ".xrest", "[" hx(p, e - p) "]")
}
END {
    for (e = n - 21; e > 0; e--) if (sig(e, 5, 6) && e + 21 + num(e + 20, 2) <= n) break
    if (e < 1) { A("bad", "no end record"); exit }
    cnt = num(e + 10, 2); size = num(e + 12, 4); off = num(e + 16, 4); z64 = 0; q = e
    if (sig(e - 20, 6, 7)) { q = e - 76; z64 = 1; cnt = num(q + 32, 8); size = num(q + 40, 8); off = num(q + 48, 8) }
    A("comment", "[" tag(e + 22, num(e + 20, 2)) "]"); A("behind", "[" hx(e + 22 + num(e + 20, 2), n - e - 21 - num(e + 20, 2)) "]"); A("zip64", z64)
    d = q - size; base = d - 1 - off; A("offsets", base == 0 ? "from the start of the file" : "from byte " base)
    if (cnt == 0) { A("front", "[" hx(1, d - 1) "]"); exit }
    p = d; first = n
    for (N = 1; N <= cnt; N++) {
        if (!sig(p, 1, 2)) { A("bad", "directory entry " N); exit }
        nl = num(p + 28, 2); xl = num(p + 30, 2); cl = num(p + 32, 2)
        E("name", tag(p + 46, nl)); E("c.os", Y[p + 5]); E("c.ver", Y[p + 4]); E("c.need", num(p + 6, 2)); E("c.flag", hx(p + 9, 1) hx(p + 8, 1)); E("c.meth", num(p + 10, 2))
        E("c.dos", num(p + 14, 2) ":" num(p + 12, 2)); E("c.crc", hx(p + 16, 4)); cs = num(p + 20, 4); us = num(p + 24, 4); E("c.ia", num(p + 36, 2)); E("c.ea", hx(p + 41, 1) hx(p + 40, 1) hx(p + 39, 1) hx(p + 38, 1))
        o = num(p + 42, 4); Z = 0; extra("c", p + 46 + nl, p + 46 + nl + xl); E("c.comment", "[" tag(p + 46 + nl + xl, cl) "]")
        if (Z) { if (us == 4294967295) { us = num(Z, 8); Z += 8 } if (cs == 4294967295) { cs = num(Z, 8); Z += 8 } if (o == 4294967295) o = num(Z, 8) }
        E("c.csize", cs); E("c.usize", us)
        l = base + o + 1; if (l < first) first = l
        if (!sig(l, 3, 4)) { E("bad", "no local header"); AT[N] = 0 }
        else {
            ln = num(l + 26, 2); lx = num(l + 28, 2)
            E("l.need", num(l + 4, 2)); E("l.flag", hx(l + 7, 1) hx(l + 6, 1)); E("l.meth", num(l + 8, 2)); E("l.dos", num(l + 12, 2) ":" num(l + 10, 2)); E("l.crc", hx(l + 14, 4)); E("l.csize", hx(l + 18, 4)); E("l.usize", hx(l + 22, 4))
            E("l.name", tag(l + 30, ln)); extra("l", l + 30 + ln, l + 30 + ln + lx); E("data", "[" sum(l + 30 + ln + lx, cs) "]"); AT[N] = l; FIN[N] = l + 30 + ln + lx + cs
        }
        p += 46 + nl + xl + cl
    }
    A("front", "[" sum(1, first - 1) "]")
    # what is between the data of one entry and the next header: sizes behind the data
    for (N = 1; N <= cnt; N++) if (AT[N]) { m = d; for (k = 1; k <= cnt; k++) if (AT[k] >= FIN[N] && AT[k] < m) m = AT[k]; E("sizes-behind", "[" hx(FIN[N], m - FIN[N]) "]") }
    if (p != q) A("bad", "directory longer than its entries")
}'
AWK_7Z=$AWK_COMMON'
function n7(   f, m, v, i, k) { f = Y[P++]; m = 128; v = 0; k = 1; for (i = 0; i < 8; i++) { if (int(f / m) % 2 == 0) return v + (f % m) * k; v += Y[P++] * k; k *= 256; m /= 2 } return v }
function bits(k,   i, b, m) { m = 0; for (i = 1; i <= k; i++) { if (m < 1) { b = Y[P++]; m = 128 } V[i] = int(b / m) % 2; m /= 2 } }
function all(k,   i) { if (Y[P++]) { for (i = 1; i <= k; i++) V[i] = 1 } else bits(k) }
function u8(c) { if (c < 128) return C[c]; if (c < 2048) return C[192 + int(c / 64)] C[128 + c % 64]; if (c < 65536) return C[224 + int(c / 4096)] C[128 + int(c / 64) % 64] C[128 + c % 64]; return C[240 + int(c / 262144)] C[128 + int(c / 4096) % 64] C[128 + int(c / 64) % 64] C[128 + c % 64] }
function times(f,   i) { all(nf); P++; for (i = 1; i <= nf; i++) if (V[i]) { F[i, f] = hx(P, 8); P += 8 } }
function streams(   t, i, j, k, c, b, id, ni, no, ti, to, s) {
    while ((t = n7()) != 0) {
        if (t == 6) { pp = n7(); np = n7(); while ((t = n7()) != 0) { if (t == 9) for (i = 1; i <= np; i++) ps += n7(); else if (t == 10) { all(np); for (i = 1; i <= np; i++) if (V[i]) P += 4 } else { bad = "pack " t; return } } }
        else if (t == 7) {
            n7(); fo = n7(); P++
            for (i = 1; i <= fo; i++) {
                c = n7(); ti = to = 0; s = ""
                for (j = 1; j <= c; j++) { b = Y[P++]; id = hx(P, b % 16); P += b % 16; ni = no = 1; if (int(b / 16) % 2) { ni = n7(); no = n7() } if (int(b / 32) % 2) { k = n7(); id = id "(" hx(P, k) ")"; P += k } ti += ni; to += no; s = s (j > 1 ? "+" : "") id }
                for (j = 1; j < to; j++) { n7(); n7() }
                k = ti - (to - 1); if (k > 1) for (j = 1; j <= k; j++) n7()
                OUT[i] = to; coders = coders (i > 1 ? " " : "") s; SUBS[i] = 1; HAS[i] = 0
            }
            if (n7() != 12) { bad = "folders"; return }
            for (i = 1; i <= fo; i++) for (j = 1; j <= OUT[i]; j++) { k = n7(); if (j == 1 || k > SZ[i]) SZ[i] = k }
            while ((t = n7()) != 0) { if (t != 10) { bad = "folder " t; return } all(fo); for (i = 1; i <= fo; i++) if (V[i]) { HAS[i] = 1; FC[i] = hx(P, 4); P += 4 } }
        } else if (t == 8) {
            sub8 = 1; t = n7()
            if (t == 13) { for (i = 1; i <= fo; i++) SUBS[i] = n7(); t = n7() }
            k = 0
            for (i = 1; i <= fo; i++) { c = SZ[i]; for (j = 1; j < SUBS[i]; j++) { if (t == 9) US[k + 1] = n7(); c -= US[++k] } if (SUBS[i]) US[++k] = c }
            if (t == 9) t = n7()
            for (; t != 0; t = n7()) {
                if (t != 10) { bad = "sub " t; return }
                c = 0; for (i = 1; i <= fo; i++) if (!(SUBS[i] == 1 && HAS[i])) c += SUBS[i]
                all(c); c = k = 0
                for (i = 1; i <= fo; i++) if (SUBS[i] == 1 && HAS[i]) UC[++k] = FC[i]; else for (j = 1; j <= SUBS[i]; j++) { k++; if (V[++c]) { UC[k] = hx(P, 4); P += 4 } }
            }
        } else { bad = "streams " t; return }
    }
    if (!sub8) for (i = 1; i <= fo; i++) { US[i] = SZ[i]; UC[i] = FC[i] }
}
END {
    if (n < 32 || Y[1] != 55 || Y[2] != 122) { A("bad", "no 7z here"); exit }
    if (!num(21, 8)) { A("files", "no header at all"); exit }
    P = 33 + num(13, 8); if (P + num(21, 8) - 1 < n) A("behind", "[" hx(P + num(21, 8), n - P - num(21, 8) + 1) "]")
    if (Y[P] == 23) { A("bad", "packed header"); exit }
    P++; t = n7()
    if (t == 2) { while ((t = n7()) != 0) { t = n7(); P += t } t = n7() }
    if (t == 4) { streams(); if (bad != "") { A("bad", bad); exit } A("coders", coders); A("packed", sum(33 + pp, ps)); t = n7() }
    if (t != 5) { A("files", "none, next is " t); exit }
    nf = n7()
    for (i = 1; i <= nf; i++) HASD[i] = 1
    while ((t = n7()) != 0) {
        size = n7(); fin = P + size
        if (t == 14) { bits(nf); ne = 0; for (i = 1; i <= nf; i++) if (V[i]) { HASD[i] = 0; EM[++ne] = i; F[i, "kind"] = "folder" } }
        else if (t == 15) { bits(ne); for (i = 1; i <= ne; i++) if (V[i]) F[EM[i], "kind"] = "empty file" }
        else if (t == 16) { bits(ne); for (i = 1; i <= ne; i++) if (V[i]) F[EM[i], "anti"] = 1 }
        else if (t == 17) { P++; for (i = 1; i <= nf; i++) { s = ""; while ((c = num(P, 2)) != 0) { P += 2; if (c >= 55296 && c < 56320 && num(P, 2) >= 56320 && num(P, 2) < 57344) { c = 65536 + (c - 55296) * 1024 + num(P, 2) - 56320; P += 2 } s = s u8(c) } P += 2; F[i, "name"] = s } }
        else if (t == 18) times("ctime"); else if (t == 19) times("atime"); else if (t == 20) times("mtime")
        else if (t == 21) { all(nf); P++; for (i = 1; i <= nf; i++) if (V[i]) { F[i, "attr"] = hx(P + 3, 1) hx(P + 2, 1) hx(P + 1, 1) hx(P, 1); P += 4 } }
        else if (t != 25) A("property" t, "[" hx(P, size) "]")
        P = fin
    }
    k = 0; m = split("ctime atime mtime attr anti", W, " ")
    for (N = 1; N <= nf; N++) {
        if (HASD[N]) { k++; F[N, "kind"] = "file"; E("size", US[k]); E("c.crc", UC[k]) }
        E("name", F[N, "name"] (F[N, "kind"] == "folder" ? "/" : "")); E("kind", F[N, "kind"])
        for (j = 1; j <= m; j++) if ((N, W[j]) in F) E(W[j], F[N, W[j]])
    }
}'
# rd FILE > ...: by its ending
rd() {
    local a=$AWK_ZIP
    if [[ ! -f $1 ]]; then printf 'A\t-\tbad\tno file\n'; return; fi
    [[ $1 == *.7z ]] && a=$AWK_7Z
    od -An -v -tu1 "$1" | LC_ALL=C awk "$a"
}
# cmpr OLD NEW [GONE...]: what is not the same in the entries that stay. OLD, NEW: what rd wrote. First line: OK
# or DIFF and a count; then `FIELD OLD > NEW: ENTRIES`, equal ones together
AWK_CMP='
BEGIN { FS = "\t"; g = split(ENVIRON["GONE"], a, "\n"); for (i = 1; i <= g; i++) GONE[a[i]] = 1 }
{ v = $0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, "", v); if ($1 == "A") { V[w, 0, $3] = v; i = 0 } else { i = $2; if (i > M[w]) M[w] = i; V[w, i, $3] = v }
  if (!(($1, $3) in KNOWN)) { KNOWN[$1, $3] = 1; if ($1 == "A") AF[++na] = $3; else EF[++ne] = $3 } }
function key(w, i, h) { if (h == 1) return V[w, i, "name"] "\t" V[w, i, "c.crc"]; if (h == 2) return V[w, i, "name"]; if (h == 3) return V[w, i, "c.crc"] ~ /[1-9a-f]/ ? V[w, i, "c.crc"] : ""; return "" }
function note(t, who) { if (!(t in L)) { ORD[++no] = t; L[t] = who } else L[t] = L[t] ", " who; CNT[t]++ }
function one(f, w, i) { return ((w, i, f) in V) ? V[w, i, f] : "-" }
function diff(f, i, j, who,   o, n) {
    o = one(f, 0, i); n = one(f, 1, j); if (o == n) return
    if (f ~ /name$/ || length(o) + length(n) <= 140) note(f " " o " > " n, who); else note(f " another value (" length(o) " > " length(n) " characters)", who)
}
END {
    for (i = 1; i <= M[0]; i++) if (V[0, i, "name"] in GONE) { USED[0, i] = 1; gone++; WENT[V[0, i, "name"]] = 1 }
    for (h = 1; h <= 4; h++) for (i = 1; i <= M[0]; i++) if (!((0, i) in USED)) for (j = 1; j <= M[1]; j++) if (!((1, j) in USED) && key(0, i, h) == key(1, j, h) && (h == 4 || key(0, i, h) != "") && (h < 4 || M[0] - gone == M[1])) { USED[0, i] = USED[1, j] = 1; TO[i] = j; stay++; break }
    last = 0
    for (i = 1; i <= M[0]; i++) if (!((0, i) in USED)) note("LOST", V[0, i, "name"]); else if (i in TO) { if (TO[i] < last) order = 1; last = TO[i] }
    for (j = 1; j <= M[1]; j++) if (!((1, j) in USED)) note("NEW", V[1, j, "name"])
    for (k = 1; k <= na; k++) diff(AF[k], 0, 0, "the archive")
    for (k = 1; k <= ne; k++) for (i = 1; i <= M[0]; i++) if (i in TO) diff(EF[k], i, TO[i], V[0, i, "name"])
    if (order) note("ORDER", "another one")
    if (no == 0) print "SAME stay=" stay + 0; else print "CHANGED stay=" stay + 0
    for (k = 1; k <= no; k++) print ORD[k] ": " (CNT[ORD[k]] == stay && stay > 3 ? "all" : L[ORD[k]])
}'
cmpr() {
    local o=$1 n=$2 IFS=$'\n'; shift 2
    GONE="$*" LC_ALL=C awk "$AWK_CMP" w=0 "$o" w=1 "$n"
}
# delta OLD NEW: D = the names that went and came, a line each `-NAME`, `+NAME`, sorted; twice when twice
delta() {
    D=$(LC_ALL=C awk 'BEGIN { FS = "\t" } $3 == "name" || $3 == "bad" { v = $3 == "bad" ? "BAD: " $4 : $4; N[v] += w }
        END { for (v in N) for (i = N[v]; i != 0; i += i > 0 ? -1 : 1) { x = (i > 0 ? "+" : "-") v; for (k = n++; k > 0 && L[k] > x; k--) L[k + 1] = L[k]; L[k + 1] = x }; for (k = 1; k <= n; k++) print L[k] }' w=-1 "$1" w=1 "$2")
}
# desc DUMP NAME: the main fields of an entry
desc() {
    WHO=$2 LC_ALL=C awk -F "$TAB" '{ if ($2 != at) { out(); at = $2; s = ""; me = 0 } if ($3 == "name" && $4 == ENVIRON["WHO"]) me = 1
        if ($3 ~ /^(c\.os|c\.ea|c\.flag|c\.meth|c\.dos|l\.x.*|c\.x.*|c\.usize|kind|size|attr|mtime|anti)$/) s = s " " $3 "=" $4; if ($3 == "data" && length($4) < 60) s = s " data=" $4 }
        function out() { if (me) printf "%s", s; } END { out() }' "$1"
}

# ==== asking ====================================================================================================
O=(-spd -ssc -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1)
ENVV=(TZ=UTC0)
[[ -z $WIN ]] || ENVV+=(MSYS2_ARG_CONV_EXCL='*' MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native)
SECS=20 LOC=$U8 LATE=''

# z ARG...: RC (HANG when it was ended), what it said in $T/said
z() {
    r "$SECS" env LC_ALL="$LOC" "${ENVV[@]}" "$Z" "$@" > "$T/said" 2>&1; RC=$?
    case $RC in 124|137|142) RC=HANG ;; esac
}
# W = the words of the tool, one line, when there are any
word() {
    W=''; [[ -s $T/said ]] || return 0
    W=$(tr -d '\r' < "$T/said" | grep -v -e '^ *$' -e '^7-Zip' -e '^p7zip' -e '^Scanning' -e '^Creating' -e '^Updating' | sed "s,$T,T,g" | head -n 6 | tr '\n' ' ' | LC_ALL=C tr -c '[:print:]' '?' | tr -s '?' | cut -c1-230)
    W=${W%% }; W=${W:+ said: $W}
}
# q CASE: rc 1 when it is not to be asked now
q() {
    local p
    Q=$1
    if [[ -n ${ARCPROBE_ONLY-} ]]; then for p in $ARCPROBE_ONLY; do [[ $Q == $p ]] && break; done; [[ $Q == $p ]] || return 1; fi
    if (( SECONDS > LIMIT )); then
        if [[ $LATE != "${Q%%.*}" ]]; then LATE=${Q%%.*}; out "no time left: from here on nothing of $LATE is asked"; fi
        return 1
    fi
}
out() { say "$Q [$L] $*"; }
more() { local l; while IFS= read -r l; do [[ -z $l ]] || out "| $l"; done <<< "$1"; }
# res WANTED: rc, `as asked` when the names that went and came (D) are these
res() {
    local x=${1-}
    word
    if [[ $D == "$x" ]]; then out "rc=$RC as asked$W"; else out "rc=$RC NOT AS ASKED:$( [[ -z $D ]] && echo ' nothing changed')${D:+ ${D//$LF/ | }}$W"; fi
}
# lst FORMAT...: the list file $T/l, each in double quotes
lst() { local n; for n; do printf "\"$n\"\n"; done > "$T/l"; }
# X = the lines sorted
sorted() {
    local LC_ALL=C k x; local -a a=()
    for x; do for (( k = ${#a[@]}; k > 0; k-- )); do [[ ${a[k-1]} > $x ]] || break; a[k]=${a[k-1]}; done; a[k]=$x; done
    printf -v X '%s\n' "${a[@]}"; X=${X%"$LF"}
}
# M = what a changing call needs: opts FILE CMD. -mhc=off: the header of a 7z is not packed, so that we can read it;
# -mcu=on: new names beyond ASCII in UTF-8 (without it: Q4.zip.name-form). A plain `d` in a zip gets none
opts() { M=(); if [[ $1 == *.7z ]]; then M=(-mhc=off); elif [[ $2 != d ]]; then M=(-mcu=on); fi; }
tests() { z t -spd -y -p -bso0 -bsp0 -bse1 "$1"; }
fresh() { chmod -R u+rwx "${T:?}/$1" 2>/dev/null; rm -rf -- "${T:?}/${1:?}"; mkdir -p "$T/$1"; }
left() { ( cd "$T/$1" && find . -type f | sed 's,^\./,,' | LC_ALL=C sort | tr '\n' ' ' ); }

# ---- the programs -----------------------------------------------------------------------------------------------
say "V $(uname -srm) OSTYPE=$OSTYPE bash $BASH_VERSION root=${ROOT:-0} cased=$CS timeout=${TMO:-perl} awk=$(type -P awk) LC=$U8"
[[ -r /proc/version ]] && say "V $(cut -c1-110 /proc/version)"
ZS=() LS=() SEEN=' '
if [[ -n ${ARCPROBE_7Z-} ]]; then CAND=("$ARCPROBE_7Z"); else mapfile -t CAND < <(type -aP 7zz 7z 7za); fi
if [[ -n $WIN && -z ${ARCPROBE_7Z-} && -n ${PROGRAMFILES-} ]]; then CAND+=("$(cygpath -u "$PROGRAMFILES")/7-Zip/7z.exe"); fi
for p in ${CAND[@]+"${CAND[@]}"}; do
    [[ -x $p ]] || continue
    r 10 "$p" i > said 2>&1
    v=$(tr -d '\r' < said | grep -m1 '7-Zip'); pv=$(tr -d '\r' < said | sed -n 's/.*p7zip Version \([0-9.]*\).*/\1/p' | head -n 1)
    n=$(sed -n 's/^[^0-9]*7-Zip[^0-9]*\([0-9][0-9]*\.[0-9]*\).*/\1/p' <<< "$v")
    if [[ -n $pv ]]; then l="p7zip-$pv"; elif grep -q $'\r' said || (( $(tr -cd '\r' < said | wc -c) )); then l="win-$n"; else l="7zip-$n"; fi
    case $SEEN in *" $l "*) say "V $p: $l, the same as one before"; continue ;; esac
    SEEN+="$l "; ZS+=("$p"); LS+=("$l"); say "V $p = [$l]: $v"
done
(( ${#ZS[@]} )) || { say "V no 7-Zip here"; exit 0; }

# ---- the archives of our own ------------------------------------------------------------------------------------
# hex text, as extra fields' contents
CAFEC='\376\312\003\000abc' CAFEL='\376\312\004\000defg'
xut 1782907201; UTC=$R; les 2 $(( 0x5455 )) 2 13 1 7 4 1782907201 4 1782907202 4 1782907203; UTL=$R
les 2 $(( 0x7875 )) 2 11 1 1 1 4 4 1000 1 4 4 1000; UX=$R; les 2 $(( 0x5855 )) 2 8 4 1782907202 4 1782907201; UXO=$R
xnt 1782907201; NT=$R
# made OUT [VARIANT]: entries as Info-ZIP on Unix (u-), Windows (w-), Java (j-), macOS (m-) and 7-Zip (z-) make them
# (PICK: only first.txt and that one; SKIP: without these)
PICK='' SKIP=()
en() { local s; if [[ -n $PICK && $1 != "$PICK" && $1 != first.txt ]]; then return; fi; for s in ${SKIP[@]+"${SKIP[@]}"}; do [[ $1 == "$s" ]] && return; done; EN+=("$1"); ent "$@"; }
made() {
    local v=${2-} a=644 os=3 c='a remark' x=$CAFEC nm='u-utf\303\251.txt' last=7 stub='' tail='' ac='of the archive'
    if [[ -n $v ]]; then a=600 os=19 c='a remarK' x='\376\312\003\000abd' nm='u-utf\303\250.txt' stub='front' tail='tail' ac=other last=8; fi
    EN=(); zinit ${#stub}
    en first.txt d=first "xc=$UTC$UX" "xl=$UTL$UX"
    en u-file.txt d=ufile mode=100$a ia=1 "xc=$UTC$UX" "xl=$UTL$UX" "c=$c" t=$(( 12 << 11 | 1 ))
    en u-deflated "${DEFK[@]}" need=20 fl=2 mode=104755 "xc=$UTC$UX" "xl=$UTL$UX"
    en u-dir/ mode=40750 ea=$(( 8#40750 << 16 | 16 )) "xc=$UTC$UX" "xl=$UTL$UX"
    en u-dir/in d=udirin os=$os
    en u-link mode=120777 d=u-file.txt "xc=$UTC$UX" "xl=$UTL$UX"
    en u-fifo mode=10644
    en "$nm" d=uutf fl=2048 'c=\303\251'
    en u-cafe d=ucafe "xc=$x" "xl=$CAFEL"
    en u-onlylocal d=uonlyl "xl=$CAFEL"
    en u-onlycentral d=uonlyc "xc=$CAFEC"
    en u-notime d=unotime t=0 y=0
    en mid.txt d=mid
    en w-file.txt d=wfile os=0 ver=20 need=20 ea=32 "xc=$NT"
    en w-hidden.txt d=whidden os=0 ver=20 need=20 ea=35
    en w-dir/ os=0 ver=20 need=20 ea=16
    en w-dirplain/ os=0 ver=20 need=20 ea=0
    en j-file "${DEFK[@]}" os=0 ver=20 need=20 fl=$(( 0x808 )) ea=0 dd=1 'xc=\376\312\000\000' 'xl=\376\312\000\000'
    en j-unmarked "${DEFK[@]}" os=0 ver=20 need=20 fl=8 ea=0 dd=2
    en j-empty 'd=\003\000' m=8 crc=0 u=0 os=0 ver=20 need=20 fl=$(( 0x808 )) ea=0 dd=1
    en m-file d=mfile ver=21 os=3 need=10 "xc=$UXO" "xl=$UXO"
    en m-os19 d=mos19 os=19 ver=21
    en z-os11 d=zos11 os=11 ver=63 need=20 ea=32
    en z-ntunix d=zntunix os=3 ver=63 ea=$(( 8#100640 << 16 | 0x8000 | 32 )) "xc=$NT" need=20
    en last.txt d=last$last
    zfin "c=$ac" "stub=$stub" "tail=$tail" > "$1"
}
made main.zip
rd main.zip > main.d
# self: the checker on archives that differ in known places, and on equal ones
L=own-reader
# saw FIELDS WHAT: does X, what cmpr said, name these and no others
saw() { local w; w=$(tail -n +2 <<< "$X" | sed 's/[ :].*//' | tr '\n' ' '); if [[ $w == "$1 " ]]; then out "$2: seen, all of them"; else out "$2: WRONG, seen: $w"; fi; }
if q self.zip; then
    X=$(cmpr main.d main.d); out "equal archives: $X"
    made other.zip v; rd other.zip > other.d
    X=$(cmpr main.d other.d); saw 'comment behind front name c.os c.crc c.ea c.comment l.crc l.name data c.xcafe' 'nine changes made on purpose'; more "$(tail -n +2 <<< "$X")"
    # (one byte of a local header only, and an entry left out)
    zinit; ent a d=1; ent b d=2; zfin > s1.zip; ZL=${ZL/'\001\012'/'\001\013'}; bytes "$ZL"; B[8]=1; les $(for k in "${B[@]}"; do echo 1 "$k"; done); ZL=$R; zfin > s2.zip
    rd s1.zip > 1.d; rd s2.zip > 2.d; X=$(cmpr 1.d 2.d); saw l.meth 'a byte in a local header'
    zinit; ent a d=1; zfin > s2.zip; rd s2.zip > 2.d; delta 1.d 2.d; X=$(cmpr 1.d 2.d); saw LOST "an entry less (delta: $D)"
fi
if q self.7z; then
    s7init; s7 a f; s7 b d 16; s7 c a; s7 'd\303\251\360\237\230\200' f -; f7 > s1.7z; rd s1.7z > 1.d
    s7init; s7 a f 33; s7 b d 16; s7 c f; s7 'd\303\250\360\237\230\200' f -; f7 > s2.7z; rd s2.7z > 2.d
    X=$(cmpr 1.d 1.d); out "equal archives: $X"; X=$(cmpr 1.d 2.d); saw 'name attr anti' 'three changes made on purpose'
fi

# ==== Q1: what stays =============================================================================================
# same ARCHIVE DUMP GONE CMD...: a copy of ARCHIVE changed by CMD (`d first.txt`); what stays, field by field
PREV=''
same() {
    local a=$1 d=$2 g=$3 x e
    shift 3
    opts "$a" "$1"; e=o.${a##*.}
    fresh w; cp "$a" "w/$e"; [[ $1 == a ]] && echo new > w/new.txt
    ( cd w && z "$1" "${O[@]}" "${M[@]}" "${EXTRA[@]}" "$e" "${@:2}"; echo "$RC" > "$T/rc" ); RC=$(<"$T/rc"); word; x=$RC$W
    rd "w/$e" > n.d
    if cmp -s "$a" "w/$e"; then if [[ $RC != 0 ]]; then tests "$a"; x+=" (test of the original=$RC)"; fi; out "rc=$x; the file is as it was"; return; fi
    C=$(cmpr "$d" n.d ${g:+"$g"})
    tests "w/$e"; word
    x="rc=$x; ${C%%"$LF"*} test=$RC$W"
    # (was it no better before?)
    if [[ $RC != 0 ]]; then tests "$a"; x+=" (before the change: test=$RC)"; fi
    C=$(tail -n +2 <<< "$C")
    if [[ -n $C && $C == "$PREV" ]]; then out "$x; the same changes as in the case before"; return; fi
    out "$x"; more "$C"; PREV=$C
}
EXTRA=()
sec_Q1() {
    local k
    PREV='' SKIP=()
    # one entry that 7-Zip cannot cope with fails the whole archive: which are they? The rest goes on without them
    if q Q1.zip.main.d-first; then
        made main.zip; cp main.zip o.zip; z d "${O[@]}" o.zip first.txt
        if [[ $RC != 0 ]]; then
            word; Q=Q1.zip.main.refused; out "rc=$RC$W; with first.txt alone each of these fails:"; ALL=("${EN[@]}")
            for PICK in "${ALL[@]:1}"; do made s1.zip; cp s1.zip o.zip; z d "${O[@]}" o.zip first.txt; if [[ $RC != 0 ]]; then word; out "| <$PICK> rc=$RC$W"; SKIP+=("$PICK"); fi; done; PICK=''
        fi
    fi
    made main.zip; rd main.zip > main.d
    if q Q1.zip.main.d-first; then same main.zip main.d first.txt d first.txt; fi
    if q Q1.zip.main.d-middle; then same main.zip main.d mid.txt d mid.txt; fi
    if q Q1.zip.main.d-last; then same main.zip main.d last.txt d last.txt; fi
    if q Q1.zip.main.d-absent; then same main.zip main.d '' d nosuch.txt; fi
    if q Q1.zip.main.a; then same main.zip main.d '' a new.txt; fi
    # (first.txt is there under another name: its own line says so)
    if q Q1.zip.main.rn; then same main.zip main.d '' rn first.txt renamed.txt; fi
    # entries of each sort renamed
    SKIP=()
    for k in u-file.txt u-deflated u-dir/ u-link u-onlylocal u-notime w-file.txt w-hidden.txt w-dirplain/ j-file j-unmarked j-empty m-file z-ntunix; do
        if q "Q1.zip.main.rn-one <$k>"; then PICK=$k; made s1.zip; PICK=''; rd s1.zip > 1.d; PREV=''; same s1.zip 1.d '' rn "${k%/}" renamed; fi
    done
    PREV=''
    # one odd thing at a time, `first.txt` goes
    if q Q1.zip.encrypted.rn; then zinit; ent first.txt d=first; ent e-old d=0123456789abcdef fl=1 crc=1234 u=4; zfin > a.zip; rd a.zip > a.d; same a.zip a.d '' rn e-old renamed; fi
    if q Q1.zip.encrypted; then
        zinit; ent first.txt d=first; ent e-old d=0123456789abcdef fl=1 crc=1234 u=4; ent e-aes d=0123456789abcdef0123456789abcdef fl=1 m=99 need=51 crc=0 u=4 'xc=\001\231\007\000\002\000AE\003\010\000' 'xl=\001\231\007\000\002\000AE\003\010\000'; zfin > a.zip; rd a.zip > a.d
        same a.zip a.d first.txt d first.txt
        Q=Q1.zip.encrypted.-p; EXTRA=(-p); same a.zip a.d first.txt d first.txt; EXTRA=()
    fi
    for k in 1 6 9 12 14 93 95 97 200; do
        if q "Q1.zip.method-$k"; then zinit; ent first.txt d=first; ent odd d=0123456789 m=$k need=63 u=30 crc=99; zfin > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    done
    if q Q1.zip.patched-flag; then zinit; ent first.txt d=first; ent odd d=0123456789 fl=32; ent odd2 d=012345678 fl=$(( 0x2001 )) ; zfin > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.zip64; then zinit; ent first.txt d=first; ent big d=123 z=1; ent plain d=1234; zfin z64=1 > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    # a program in front: the offsets count from the start of the file, or from that of the zip
    if q Q1.zip.front-counted; then zinit 8; ent first.txt d=first; ent stays d=stays; zfin 'stub=#!/bin/a' > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.front-uncounted; then zinit 0; ent first.txt d=first; ent stays d=stays; zfin 'stub=#!/bin/a' > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.behind; then zinit; ent first.txt d=first; ent stays d=stays; zfin c=remark tail=foreign > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.gap; then zinit; ent first.txt d=first; ZL+=between ZO=$(( ZO + 7 )); ent stays d=stays; zfin > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.names-differ; then zinit; ent first.txt d=first; ent stays d=stays; ZL=${ZL/stays/sTAys}; zfin > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.twice; then zinit; ent first.txt d=first; ent two d=two1; ent two d=two22; ent z d=z; zfin > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.twice.d-it; then zinit; ent first.txt d=first; ent two d=two1; ent two d=two22; ent z d=z; zfin > a.zip; rd a.zip > a.d; same a.zip a.d two d two; fi
    if q Q1.zip.twice-folded; then zinit; ent first.txt d=first; ent Two d=two1; ent two d=two22; ent two/ mode=40755; zfin > a.zip; rd a.zip > a.d; same a.zip a.d first.txt d first.txt; fi
    # made by 7-Zip itself, and by Info-ZIP where it is
    fresh src; mkdir -p src/dir/deep src/empty; echo first > src/first.txt; echo in > src/dir/in; echo deep > src/dir/deep/x; : > src/none; printf '%4000s' x > src/long; chmod 750 src/dir; chmod 755 src/long; chmod 444 src/dir/in
    ( cd src; export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native; ln -s first.txt link; ln -s dir dlink; TZ=UTC0 touch -t 202607011200.01 long dir/in; TZ=UTC0 touch -t 197001020000.00 none ) 2>/dev/null
    PREV=''
    rm -f a.zip; ( cd src && z a "${O[@]}" -tzip -snl ../a.zip . ); rd a.zip > a.d
    if q Q1.zip.by-7z.d; then same a.zip a.d first.txt d first.txt; fi
    if q Q1.zip.by-7z.rn; then same a.zip a.d '' rn first.txt renamed.txt; fi
    if q Q1.zip.by-infozip.d; then
        # shellcheck disable=SC2209
        if k=$(type -P zip) && rm -f b.zip && ( cd src && r 20 "$k" -qry ../b.zip . ) 2>/dev/null; then rd b.zip > b.d; same b.zip b.d first.txt d first.txt; else out "no zip here"; fi
    fi
    # 7z
    PREV=''
    for k in on off; do
        rm -f a.7z; ( cd src && z a "${O[@]}" -t7z -snl -ms=$k -mhc=off -mtc=on -mta=on ../a.7z . ); rd a.7z > a.d
        if q "Q1.7z.solid-$k.d"; then same a.7z a.d first.txt d first.txt; fi
        if q "Q1.7z.solid-$k.rn"; then same a.7z a.d '' rn first.txt renamed.txt; fi
        if q "Q1.7z.solid-$k.a"; then same a.7z a.d '' a new.txt; fi
    done
    # (packed anew with another method, when it was one block?)
    if q Q1.7z.ppmd.d; then rm -f a.7z; ( cd src && z a "${O[@]}" -t7z -m0=PPMd -mhc=off ../a.7z . ); rd a.7z > a.d; same a.7z a.d first.txt d first.txt; fi
    if q Q1.7z.header-packed.d; then
        rm -f a.7z; ( cd src && z a "${O[@]}" -t7z ../a.7z . ); rd a.7z > b.d; cp a.7z b.7z; z d "${O[@]}" b.7z first.txt; word; rd b.7z > 2.d; out "rc=$RC$W; the header before: $(sed -n "s/^A.-.bad.//p" b.d), after: $(sed -n "s/^A.-.bad.//p" 2.d)"
    fi
    # by hand: attributes of each sort or none, an anti item
    s7init; s7 first.txt f; s7 plain f 32; s7 unix f $(( 8#104755 << 16 | 0x8000 | 32 )); s7 hidden f 35; s7 noattr f -; s7 dir d 16; s7 udir d $(( 8#40700 << 16 | 0x8010 )); s7 dnoattr d -; f7 > h.7z; rd h.7z > h.d
    PREV=''
    if q Q1.7z.by-hand.d; then same h.7z h.d first.txt d first.txt; fi
    if q Q1.7z.by-hand.rn; then same h.7z h.d '' rn first.txt renamed.txt; fi
    s7 anti a; f7 > h.7z; rd h.7z > h.d
    if q Q1.7z.anti.d; then same h.7z h.d first.txt d first.txt; fi
    for k in on off; do
        rm -f e.7z; ( cd src && z a "${O[@]}" -t7z -psecret -ms=$k -mhc=off ../e.7z dir first.txt long ); rd e.7z > e.d
        if q "Q1.7z.encrypted-solid-$k.d"; then same e.7z e.d first.txt d first.txt; Q+=.-p; EXTRA=(-p); same e.7z e.d first.txt d first.txt; EXTRA=(); fi
        if q "Q1.7z.encrypted-solid-$k.rn"; then same e.7z e.d '' rn first.txt renamed.txt; fi
        if q "Q1.7z.encrypted-solid-$k.a"; then same e.7z e.d '' a new.txt; Q+=.-p; EXTRA=(-p); same e.7z e.d '' a new.txt; EXTRA=(); fi
    done
    if q Q1.7z.encrypted-names.d; then
        rm -f e.7z; ( cd src && z a "${O[@]}" -t7z -psecret -mhe=on ../e.7z dir first.txt long ); rd e.7z > e.d
        same e.7z e.d first.txt d first.txt; Q+=.-p; EXTRA=(-p); same e.7z e.d first.txt d first.txt; EXTRA=()
    fi
}

# ==== Q2: names that cannot be asked for =========================================================================
# (`nul\000byte` ends for 7-Zip at the NUL; \302\205 a control character; \357\200\252 is U+F02A, what Windows' 7-Zip shows for `*`)
UNN=('lf\012x' 'cr\015x' 'crend\015' 'ctl\001\033x' 'bad\377x' 'cut\303' 'long\300\257x' 'sur\355\240\200x' 'emoji\360\237\230\200' 'max\364\217\277\277' 'big\364\220\200\200' 'pua\357\200\252x' 'esc\356\276\200x' 'rep\357\277\275x' 'bom\357\273\277x' 'nfde\314\201' 'c1\302\205x'
    'aux.txt' 'dot.' 'blank ' ' lead' 'star*q?' 'q"q' 'a:b' 'bs\134x' '/abs' '../up' './dot' 'a//b' 'C:/x' 'a/./b' 'a/../b' 'tab\011x')
sec_Q2() {
    local n k f os
    # flag: UTF-8 or none; made on Unix or on Windows
    for k in "u8.unix 2048 3" "none.unix 0 3" "u8.win 2048 0" "none.win 0 0"; do
        read -r n f os <<< "$k"
        q "Q2.zip.$n.d" || continue
        zinit; ent first.txt d=first
        i=0; for k in "${UNN[@]}"; do ent "$k" "d=$((i++))" fl="$f" os="$os" "xc=$UTC" "xl=$UTC"; done
        # (code page 866, and a second name in UTF-8 as Info-ZIP on Windows writes it)
        if [[ $f == 0 ]]; then ent '\217\340.txt' d=866 os="$os"; xup '\217\341.txt' '\320\237\321\201.txt'; ent '\217\341.txt' d=867 os="$os" "xc=$R" "xl=$R"; xup 'other' '\320\237.txt'; ent '\217\342.txt' d=868 os="$os" "xc=$R" "xl=$R"; fi
        ent 'nul\000byte' d=nul fl="$f" os="$os"; ent plain d=plain fl="$f" os="$os"
        zfin > a.zip; rd a.zip > a.d
        PREV=''; same a.zip a.d first.txt d first.txt
        if q "Q2.zip.$n.a"; then same a.zip a.d '' a new.txt; fi
        if q "Q2.zip.$n.rn"; then same a.zip a.d '' rn first.txt renamed.txt; fi
    done
    if q Q2.7z.d; then
        s7init; s7 first.txt f; for k in "${UNN[@]}"; do case $k in bad*|cut*|long*|big*) ;; *) s7 "$k" f ;; esac; done; s7 'dir\012x' d 16; f7 > a.7z; rd a.7z > a.d
        PREV=''; same a.7z a.d first.txt d first.txt
        Q=Q2.7z.a; same a.7z a.d '' a new.txt
        Q=Q2.7z.rn; same a.7z a.d '' rn first.txt renamed.txt
    fi
    # the unit's listing cannot show it when names fold together for 7-Zip: is one of them asked for, both go?
    if q Q2.zip.like-names.d; then
        zinit; ent 'x\377' d=1; ent 'x\303\277' d=2 fl=2048; ent 'x\356\277\277' d=3 fl=2048; ent 'l_f' d=4; ent 'l\012f' d=5; ent z d=6; zfin > a.zip; rd a.zip > a.d
        cp a.zip o.zip; lst l_f; z d "${O[@]}" o.zip @l; rd o.zip > n.d; delta a.d n.d; res -l_f
        Q=Q2.zip.like-names.d-latin; cp a.zip o.zip; lst 'x\303\277'; z d "${O[@]}" o.zip @l; rd o.zip > n.d; delta a.d n.d; res '-x\303\277'
    fi
}

# ==== Q3: d and rn by names from a list ==========================================================================
# as listed: SHOWN[n] = the name of the nth entry as 7-Zip lists it, a format
listed() {
    local l i LC_ALL=C o c
    z l -slt -ba -spd -sccUTF-8 "$1"; SHOWN=()
    while IFS= read -r l; do o=''; for (( i = 0; i < ${#l}; i++ )); do c=${l:i:1}; if [[ $c == [' '-~] && $c != '\' ]]; then o+=$c; else printf -v c '\\%03o' "'$c"; [[ ${#c} -gt 4 ]] && printf -v c '\\%03o' $(( $(printf '%d' "'${l:i:1}") & 255 )); o+=$c; fi; done; SHOWN+=("$o"); done < <(tr -d '\r' < "$T/said" | sed -n 's/^Path = //p')
}
N3=('star*q' 'q?m' 'br[1].txt' ' lead' 'trail ' 'dot.' '-dash' '@at' '!x' 'q"q' '"quoted"' 'bs\134s.txt' 'com,ma;' "o'q" 'tab\011x' 'a:b' 'aux.txt' '\320\237\321\200.txt' 'emoji\360\237\230\200' 'pua\357\200\252x' 'Case' 'par/star*' 'd/in')
DECOY=(starXq qXm br1.txt lead trail dot dash at x bs/s.txt case par/starX d/s/x dd d.txt d/in2 e/ e/in e2/ plain)
sec_Q3() {
    local e i n s how
    for e in zip 7z; do
        if [[ $e == zip ]]; then zinit; for n in "${N3[@]}" "${DECOY[@]}"; do case $n in */) ent "$n" mode=40755 fl=2048 ;; *) ent "$n" "d=$n" fl=2048 ;; esac; done; zfin > b.zip
        else s7init; for n in "${N3[@]}" "${DECOY[@]}"; do case $n in */) s7 "${n%/}" d 16 ;; *) s7 "$n" f ;; esac; done; f7 > b.7z; fi
        rd b.$e > b.d; listed b.$e
        for i in "${!N3[@]}"; do
            n=${N3[i]} s=${SHOWN[i]-}
            for how in d rn; do
                q "Q3.$e.$how <$n>" || continue
                opts b.$e $how; cp b.$e o.$e; if [[ $how == d ]]; then lst "$n"; X=-$n; else lst "$n" R.new; sorted "-$n" +R.new; fi
                z $how "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "$X"
                if [[ -n $s && $s != "$n" ]]; then
                    Q+=" as listed <$s>"; cp b.$e o.$e; if [[ $how == d ]]; then lst "$s"; else lst "$s" R.new; fi
                    z $how "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "$X"
                fi
            done
        done
        # folders: `d` has no entry of its own, `e` has one
        opts b.$e d
        if q "Q3.$e.d folder d"; then cp b.$e o.$e; lst d; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "-d/in$LF-d/in2$LF-d/s/x"; fi
        if q "Q3.$e.d folder e"; then cp b.$e o.$e; lst e; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "-e/$LF-e/in"; fi
        if q "Q3.$e.d folder e/"; then cp b.$e o.$e; lst e/; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "-e/$LF-e/in"; fi
        if q "Q3.$e.d a list, one is not there"; then cp b.$e o.$e; lst plain nosuch dd; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "-dd$LF-plain"; fi
        if q "Q3.$e.d only one that is not there"; then cp b.$e o.$e; lst nosuch; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res ''; fi
        if q "Q3.$e.rn one that is not there"; then cp b.$e o.$e; lst nosuch new1 plain new2; z rn "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "+new2$LF-plain"; fi
        if q "Q3.$e.d a list with one emoji"; then cp b.$e o.$e; lst plain 'emoji\360\237\230\200' dd; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; sorted -dd -plain '-emoji\360\237\230\200'; res "$X"; fi
        if q "Q3.$e.d a list with one name that is no UTF-8"; then cp b.$e o.$e; lst plain 'bad\377' dd; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res "-dd$LF-plain"; fi
        # odd names as the new ones, each by itself for each is asked for from a plain one
        for n in "${N3[@]}" 'dot./x' '../up' '/abs' 'sl/' 'sl//x' 'aux'; do
            q "Q3.$e.rn-to <$n>" || continue
            opts c.$e rn
            if [[ $e == zip ]]; then zinit; ent from d=from; ent stays d=s; zfin > c.zip; else s7init; s7 from f; s7 stays f; f7 > c.7z; fi
            lst from "$n"
            rd c.$e > c.d; z rn "${O[@]}" "${M[@]}" c.$e @l; rd c.$e > n.d; delta c.d n.d; sorted -from "+$n"; res "$X"
        done
    done
}

# ==== Q4: a ======================================================================================================
# mk NAME CONTENT: rc 1 when this system cannot have it
mk() { local p; printf -v p -- "$1"; { mkdir -p -- "$(dirname -- "$p")" && printf '%s\n' "$2" > "$p"; } 2>/dev/null && [[ -e $p ]]; }
# adds E ARG...: in $T/s, into a new $T/o.E
adds() { local e=$1; shift; opts x.$e a; rm -f o.$e; cd s || return; z a "${O[@]}" -t$e "${M[@]}" "$@" ../o.$e @../l; cd ..; rd o.$e > n.d; }
sec_Q4() {
    local e n a i
    for e in zip 7z; do
        for n in "${N3[@]}"; do
            q "Q4.$e.a <$n>" || continue
            fresh s; if ! ( cd s && mk "$n" x ); then out "cannot be made here"; continue; fi
            lst "$n"; adds $e; delta none.d n.d; res "+$n"
        done
        if q "Q4.$e.a folder"; then
            fresh s; mkdir -p s/d/empty/e2 's/d/ odd [1]'; echo 1 > s/d/a; echo 2 > 's/d/ odd [1]/-x'; echo no > s/dd; lst d; adds $e; delta none.d n.d
            sorted +d/ +d/empty/ +d/empty/e2/ '+d/ odd [1]/' '+d/ odd [1]/-x' +d/a; res "$X"
        fi
        # names that are no UTF-8, or beyond U+FFFF, at the top (in the list) and deep in a folder (not in the list)
        for a in 'bad\377' 'emoji\360\237\230\200' 'cut\303' 'lf\012x' 'crend\015' 'nfde\314\201'; do
            if q "Q4.$e.a top <$a>"; then fresh s; if ( cd s && mk "$a" x && mk ok y ); then lst "$a" ok; adds $e; delta none.d n.d; sorted "+$a" +ok; res "$X"; else out "cannot be made here"; fi; fi
            if q "Q4.$e.a deep <$a>"; then fresh s; if ( cd s && mk "d/$a" x && mk d/ok y ); then lst d; adds $e; delta none.d n.d; sorted +d/ "+d/$a" +d/ok; res "$X"; else out "cannot be made here"; fi; fi
        done
        if q "Q4.$e.links"; then
            fresh s; ( cd s; echo x > f; mkdir d; echo y > d/in; export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native; ln -s f lf; ln -s d ld; ln -s nothing ln; ln -s "$T/s/f" la; ln f hard ) 2>/dev/null
            n=$(cd s && for a in lf ld ln la; do [[ -L $a ]] && printf '%s ' "$a"; done); lst f d lf ld ln la hard
            for i in -snl ''; do
                Q="Q4.$e.links ${i:-without -snl}"; adds $e ${i:+"$i"}; word; delta none.d n.d; out "rc=$RC links here: ${n:-none}; in the archive: ${D//$LF/ }$W"
                for a in lf ld ln la hard; do out "| $a:$(desc n.d $a)"; done
            done
        fi
        if q "Q4.$e.pipe"; then
            fresh s; mkdir s/d; echo x > s/d/a; if mkfifo s/d/p 2>/dev/null; then lst d; SECS=8; adds $e; SECS=20; delta none.d n.d; word; out "rc=$RC a pipe in a folder: in the archive ${D//$LF/ }$W"; more "p:$(desc n.d d/p)"; else out "no pipe here"; fi
            Q="Q4.$e.pipe -snl"; if [[ -p s/d/p ]]; then SECS=8; adds $e -snl; SECS=20; delta none.d n.d; word; out "rc=$RC a pipe in a folder: in the archive ${D//$LF/ }$W"; fi
        fi
        if q "Q4.$e.socket"; then
            fresh s; mkdir s/d; echo x > s/d/a
            ( cd s/d && perl -MIO::Socket::UNIX -e 'IO::Socket::UNIX->new(Local => "sock", Listen => 1) or exit 1' ) 2>/dev/null
            if [[ -S s/d/sock ]]; then lst d; SECS=8; adds $e; SECS=20; delta none.d n.d; word; out "rc=$RC a socket in a folder: in the archive ${D//$LF/ }$W"; else out "no socket here"; fi
        fi
        if q "Q4.$e.unreadable"; then
            fresh s; mkdir s/d s/d/no; echo x > s/a; echo y > s/d/b; echo z > s/d/c; echo z > s/d/no/in; chmod 000 s/d/b s/d/no
            if cat s/d/b >/dev/null 2>&1; then out "can be read here all the same"; else lst a d; adds $e; delta none.d n.d; word; out "rc=$RC d/b and the folder d/no cannot be read: in the archive ${D//$LF/ }$W"; more "d/b:$(desc n.d d/b)"; fi
            chmod -R u+rwx s
        fi
        if q "Q4.$e.gone"; then fresh s; echo x > s/a; lst a nosuch; adds $e; delta none.d n.d; res +a; Q+=" only"; lst nosuch; adds $e; delta none.d n.d; res ''; fi
        if q "Q4.$e.modes"; then
            fresh s; mkdir s/d; for n in 600 755 4755 444; do echo $n > s/m$n; chmod $n s/m$n; TZ=UTC0 touch -t 202607011200.01 s/m$n; done; chmod 2750 s/d; TZ=UTC0 touch -t 202607011200.01 s/d; TZ=UTC0 touch -t 197506011200.01 s/m600; TZ=UTC0 touch -t 204506011200.01 s/m755
            lst m600 m755 m4755 m444 d; adds $e; out "rc=$RC (12:00:01 UTC of 2026-07-01; m600 of 1975, m755 of 2045; zone UTC0)"; for n in m600 m755 m4755 m444 d/; do out "| $n:$(desc n.d "$n")"; done
        fi
    done
    # how a name beyond ASCII is written. (`opts` is another one for these calls, `mo` puts it back)
    n=$(declare -f opts); mo() { eval "$n"; }
    for a in '' -mcu=on -mcu=off; do for LOC in C "$U8"; do
        q "Q4.zip.name-form ${a:-no option} LC_ALL=$LOC" || continue
        fresh s; ( cd s && mk '\303\251' e; mk '\320\237' P ); lst '\303\251' '\320\237'; opts() { M=(${a:+"$a"}); }; adds zip; mo; word; delta none.d n.d
        out "rc=$RC ${D//$LF/ } flags: $(sed -n "s/^E.[0-9]*.c\.flag.//p" n.d | tr '\n' ' ')os: $(sed -n "s/^E.[0-9]*.c\.os.//p" n.d | tr '\n' ' ')extra: $(sed -n "s/^E.[0-9]*.\([cl]\.x[0-9a-f]*\).*/\1/p" n.d | tr '\n' ' ')$W"
    done; done; LOC=$U8
    # does -p ask, or make an encrypted archive?
    for e in zip 7z; do if q "Q4.$e.a -p"; then fresh s; echo x > s/a; lst a; SECS=8; adds $e -p; SECS=20; word; out "rc=$RC$(desc n.d a) coders: $(sed -n "s/^A.-.coders.//p" n.d)$W"; fi; done
}

# ==== Q5: INTO ===================================================================================================
# base5 E: o.E and its dump b.d: a at the top, x/ without an entry, x/y/ with one and x/y/a in it
base5() {
    if [[ $1 == zip ]]; then zinit; ent a d=topa "c=remark"; ent x/y/ mode=40755; ent x/y/old d=old; ent z d=z; zfin > b.zip; else s7init; s7 a f; s7 x/y d 16; s7 x/y/old f; s7 z f; f7 > b.7z; fi
    cp b.$1 o.$1; rd b.$1 > b.d; opts b.$1 a
}
run() { ( cd "$1" && z "${@:2}"; echo "$RC" > "$T/rc" ); RC=$(<"$T/rc"); }
# junction LINK TARGET (Windows)
junction() { r 10 env MSYS2_ARG_CONV_EXCL='*' "$(cygpath -S)/cmd.exe" /c mklink /J "$(cygpath -w "$(dirname "$1")")\\$(basename "$1")" "$(cygpath -w "$2")" >/dev/null 2>&1; [[ -d $1 ]]; }
# all of a folder in the archive must stay
sec_Q5() {
    local e k i d
    fresh dir; ( cd dir && echo newa > a && mkdir -p sub/empty && echo in > sub/in && mk ' o[1]' odd && mk '\320\237' cyr; export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native; ln -s a lnk ) 2>/dev/null
    k=''; [[ -L dir/lnk ]] && k=1
    for e in zip 7z; do
        if q "Q5.$e.i a, then rn; the top has an a"; then
            base5 $e; lst a sub; run dir a "${O[@]}" "${M[@]}" -snl ../o.$e @../l; rd o.$e > n.d; delta b.d n.d; Q+=': a'; sorted +sub/ +sub/empty/ +sub/in; res "$X"
            Q="Q5.$e.i a, then rn; the top has an a: rn"; lst a x/y/a sub x/y/sub; z rn "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; sorted +x/y/a +x/y/sub/ +x/y/sub/empty/ +x/y/sub/in; res "$X"
        fi
        if q "Q5.$e.i with the old a out of the way"; then
            base5 $e; lst a '~k'; z rn "${O[@]}" "${M[@]}" o.$e @l; i=$RC; lst a; run dir a "${O[@]}" "${M[@]}" ../o.$e @../l; i+=,$RC; lst a x/y/a '~k' a; z rn "${O[@]}" "${M[@]}" o.$e @l; i+=,$RC; rd o.$e > n.d; delta b.d n.d; RC=$i; res +x/y/a; more "$(cmpr b.d n.d)"
        fi
        for k in link junction; do
            q "Q5.$e.ii x/y a $k to DIR" || continue
            [[ $k == junction && -z $WIN ]] && continue
            fresh st; mkdir st/x
            if [[ $k == link ]]; then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native ln -s "$T/dir" st/x/y 2>/dev/null; [[ -L st/x/y ]]; else junction st/x/y dir; fi || { out "cannot be made here"; continue; }
            for i in -snl ''; do
                Q="Q5.$e.ii x/y a $k to DIR ${i:-without -snl}"
                base5 $e; lst x/y/a x/y/sub 'x/y/ o[1]' 'x/y/\320\237'; run st a "${O[@]}" "${M[@]}" ${i:+"$i"} ../o.$e @../l; rd o.$e > n.d; delta b.d n.d
                sorted +x/y/a +x/y/sub/ +x/y/sub/empty/ +x/y/sub/in '+x/y/ o[1]' '+x/y/\320\237'; res "$X"
                if [[ -L dir/lnk ]]; then lst x/y/lnk; run st a "${O[@]}" "${M[@]}" ${i:+"$i"} ../o.$e @../l; rd o.$e > n.d; word; out "| rc=$RC a link in DIR:$(desc n.d x/y/lnk)$W"; fi
            done
            # odd folders, and what else of theirs is on the way
            for d in ' le[1]/ad' '-d/@e' '!x/\320\237' 'st*r/q?' 'q"/dot.' 'par\134t/y'; do
                Q="Q5.$e.ii into <$d> by a $k"
                fresh st; printf -v i -- "$d"; mkdir -p "st/$(dirname -- "$i")" 2>/dev/null
                if [[ $k == link ]]; then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native ln -s "$T/dir" "st/$i" 2>/dev/null; [[ -L st/$i ]]; else junction "st/$i" dir; fi || { out "cannot be made here"; continue; }
                base5 $e; lst "$d/a"; run st a "${O[@]}" "${M[@]}" -snl ../o.$e @../l; rd o.$e > n.d; delta b.d n.d; res "+$d/a"
            done
        done
        if q "Q5.$e.iii by stdin -si"; then
            base5 $e; ( env LC_ALL=$U8 "${ENVV[@]}" ${TMO:+"$TMO" -k 3 20} "$Z" a "${O[@]}" "${M[@]}" -six/y/a o.$e < dir/a > said 2>&1; echo $? > rc ); RC=$(<rc); rd o.$e > n.d; delta b.d n.d; res +x/y/a; more "$(desc n.d x/y/a)"
        fi
        # the same name again
        if q "Q5.$e.same name"; then fresh s; echo newer > s/a; TZ=UTC0 touch -t 200001010000 s/a; base5 $e; lst a; run s a "${O[@]}" "${M[@]}" ../o.$e @../l; rd o.$e > n.d; word; out "rc=$RC an older file a over a: $(cmpr b.d n.d | tail -n +2 | grep -E '^(LOST|NEW|ORDER|c.crc|size|c.comment|data)' | tr '\n' ';')$W"; fi
        if q "Q5.$e.other case"; then fresh s; echo newer > s/A; base5 $e; lst A; run s a "${O[@]}" "${M[@]}" ../o.$e @../l; rd o.$e > n.d; delta b.d n.d; res +A; fi
        if q "Q5.$e.file over folder"; then fresh s; mkdir s/x; echo f > s/x/y; base5 $e; lst x/y; run s a "${O[@]}" "${M[@]}" ../o.$e @../l; rd o.$e > n.d; delta b.d n.d; word; out "rc=$RC ${D//$LF/ | }$W"; tests o.$e; word; out "| test=$RC$W"; fi
        if q "Q5.$e.folder over file"; then fresh s; mkdir s/a; echo f > s/a/in; base5 $e; lst a; run s a "${O[@]}" "${M[@]}" ../o.$e @../l; rd o.$e > n.d; delta b.d n.d; word; out "rc=$RC ${D//$LF/ | }$W"; tests o.$e; word; out "| test=$RC$W"; fi
        if q "Q5.$e.folder over folder"; then fresh s; mkdir -p s/x/y; echo f > s/x/y/new; echo f > s/x/y/old; base5 $e; lst x; run s a "${O[@]}" "${M[@]}" ../o.$e @../l; rd o.$e > n.d; delta b.d n.d; sorted +x/ +x/y/new; res "$X"; fi
    done
}

# ==== Q6: rn =====================================================================================================
# ren WANTED OLD NEW ...
ren() { local e=${Q#Q6.}; e=${e%%.*}; X=$1; shift; cp c.$e o.$e; lst "$@"; z rn "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta c.d n.d; res "$X"; }
# who: which data (or time, in a 7z) is under which name now
who() { local e; for e in a b c d/in; do printf '%s%s ' "$e" "$(awk -F "$TAB" -v w="$e" '$3 == "name" { n[$2] = $4 } $3 == "data" || $3 == "mtime" { v[$2] = v[$2] "=" $4 } END { for (i in n) if (n[i] == w) printf "%s", v[i] }' "$1")"; done; }
sec_Q6() {
    local e
    for e in zip 7z; do
        if [[ $e == zip ]]; then zinit; ent a d=1; ent b d=2; ent c d=3; ent d/in d=4; ent d/s/x d=5; ent e/ mode=40755; ent e/in d=6; ent dd d=7; zfin > c.zip
        else s7init; for i in a b c d/in d/s/x; do s7 $i f; done; s7 e d 16; s7 e/in f; s7 dd f; f7 > c.7z; fi
        rd c.$e > c.d; opts c.$e rn
        if q "Q6.$e.folder without an entry"; then sorted -d/in -d/s/x +n/in +n/s/x; ren "$X" d n; fi
        if q "Q6.$e.folder with an entry"; then sorted -e/ -e/in +n/ +n/in; ren "$X" e n; fi
        if q "Q6.$e.folder with an entry, as e/ n/"; then sorted -e/ -e/in +n/ +n/in; ren "$X" e/ n/; fi
        if q "Q6.$e.folder into another"; then sorted -e/ -e/in +d/s/e/ +d/s/e/in; ren "$X" e d/s/e; fi
        if q "Q6.$e.folder into itself"; then sorted -e/ -e/in +e/e/ +e/e/in; ren "$X" e e/e; fi
        if q "Q6.$e.swap a b, b a"; then ren '' a b b a; more "before: $(who c.d)"; more "after: $(who n.d)"; fi
        if q "Q6.$e.chain a b, b new"; then sorted -a +new; ren "$X" a b b new; more "after: $(who n.d)"; fi
        if q "Q6.$e.chain b new, a b"; then sorted -a +new; ren "$X" b new a b; more "after: $(who n.d)"; fi
        if q "Q6.$e.to a name that is there"; then sorted -a +b; ren "$X" a b; tests o.$e; word; out "| test=$RC$W"; fi
        if q "Q6.$e.folder over a folder"; then sorted -e/ -e/in +d/ +d/in; ren "$X" e d; fi
        if q "Q6.$e.letters only a A"; then sorted -a +A; ren "$X" a A; fi
        if q "Q6.$e.one of a folder and the folder"; then sorted -d/in -d/s/x +n/s/x +q; ren "$X" d/in q d n; fi
    done
}

# ==== Q7: empty archives =========================================================================================
# ways FILE: listed, tested, added to
ways() {
    local a=$1
    if [[ ! -f $a ]]; then out "| no file is left"; return; fi
    out "| $(wc -c < "$a" | tr -d ' ') bytes: $(od -An -v -tx1 -N32 "$a" | tr -d ' \n')"
    z l -slt -ba "$a"; word; out "| list rc=$RC$W"; tests "$a"; word; out "| test rc=$RC$W"
    fresh s; echo x > s/n; lst n; opts "$a" a; run s a "${O[@]}" "${M[@]}" "../$a" @../l; rd "$a" > n.d; delta none.d n.d; Q+=' add'; res +n
}
sec_Q7() {
    local e
    for e in zip 7z; do
        opts x.$e a
        if q "Q7.$e.last one deleted"; then if [[ $e == zip ]]; then zinit; ent a d=1; zfin c=remark > o.zip; else s7init; s7 a f; f7 > o.7z; fi; rd o.$e > b.d; lst a; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta b.d n.d; res -a; more "$(cmpr b.d n.d a | tail -n +2)"; ways o.$e; fi
        if q "Q7.$e.new by an empty list"; then rm -f o.$e; : > l; z a "${O[@]}" -t$e o.$e @l; word; out "rc=$RC$W"; ways o.$e; fi
        if q "Q7.$e.new by -x!"; then rm -f o.$e; fresh s; echo x > s/a; run s a "${O[@]}" -t$e ../o.$e a '-x!a'; word; out "rc=$RC$W"; ways o.$e; fi
        if q "Q7.$e.by hand"; then if [[ $e == zip ]]; then zinit; zfin > o.zip; else les 8 0 8 0 4 0; k=$R; crc32 "$k"; le 4 "$CRC"; printf '7z\274\257\047\034\000\004'"$R$k" > o.7z; fi; out "the smallest one"; ways o.$e; fi
    done
}

# kids PID: KIDS = the processes below it. (7z is a script on some systems)
kids() {
    KIDS=$({ if [[ -n $WIN ]]; then ps -ef | awk '{ print $2, $3 }'; else ps -e -o pid= -o ppid= 2>/dev/null || ps -o pid,ppid; fi; } 2>/dev/null |
        awk -v p="$1" '{ P[NR] = $1; Q[NR] = $2 } END { IN[p] = 1; for (go = 1; go; ) { go = 0; for (i = 1; i <= NR; i++) if ((Q[i] in IN) && !(P[i] in IN) && P[i] > 1) { IN[P[i]] = 1; go = 1; printf "%s ", P[i] } } }')
}

# ==== Q8: statuses ===============================================================================================
sec_Q8() {
    local e k p i i2 how k2 e0
    for e in zip 7z; do
        opts x.$e a
        if [[ $e == zip ]]; then zinit; ent a d=1; ent b d=2; zfin > b.zip; else s7init; s7 a f; s7 b f; f7 > b.7z; fi
        if q "Q8.$e.wrong option"; then for k in -zzz -mfoo=1; do for i in d a; do Q="Q8.$e.wrong option $i $k"; fresh s; echo x > s/n; cp b.$e s/o.$e; [[ $i == d ]] && lst a || lst n; run s $i "${O[@]}" $k o.$e @../l; word; out "rc=$RC$W; the archive is $(cmp -s b.$e s/o.$e && echo 'as it was' || echo changed)"; done; done; fi
        if q "Q8.$e.not an archive"; then fresh s; echo 'no archive' > s/o.$e; lst a; run s d "${O[@]}" o.$e @../l; word; out "rc=$RC$W; left: $(left s)"; fi
        if q "Q8.$e.no such archive"; then fresh s; lst a; run s d "${O[@]}" o.$e @../l; word; out "rc=$RC$W; left: $(left s)"; fi
        if q "Q8.$e.cut off"; then fresh s; if [[ $e == zip ]]; then head -c 60 main.zip > s/o.zip; else head -c 60 b.7z > s/o.7z; fi; cp s/o.$e k; lst first.txt; run s d "${O[@]}" o.$e @../l; word; out "rc=$RC$W; the archive is $(cmp -s k s/o.$e && echo 'as it was' || echo changed)"; fi
        # one wrong byte in the data: does the packing anew see it?
        if q "Q8.$e.damaged"; then
            fresh s; mkdir s/x; printf '%3000s' first > s/x/f1; printf '%3000s' second > s/x/f2; run s/x a "${O[@]}" "${M[@]}" -t$e ../o.$e f1 f2; rm -rf s/x
            printf '\125' | dd of=s/o.$e bs=1 seek=50 conv=notrunc 2>/dev/null; cp s/o.$e k; tests s/o.$e; k2=$RC; lst f2; run s d "${O[@]}" "${M[@]}" o.$e @../l; word; out "rc=$RC (test before: $k2)$W; the archive is $(cmp -s k s/o.$e && echo 'as it was' || echo changed)"; tests s/o.$e; word; out "| test after=$RC$W"
        fi
        if q "Q8.$e.read-only archive"; then fresh s; cp b.$e s/o.$e; chmod 444 s/o.$e; lst a; run s d "${O[@]}" o.$e @../l; word; out "rc=$RC$W; the archive is $(cmp -s b.$e s/o.$e && echo 'as it was' || echo changed); left: $(left s)"; fi
        # no room: a limit on the size of files. (The signal of it ends the program; ignored it is an error like a full disk)
        if q "Q8.$e.full"; then
            : > k; ( trap '' XFSZ; ulimit -f 200 || exit 0; head -c 900000 /dev/zero > k; exit 3 ) 2>/dev/null; k2=$?
            if (( k2 != 3 || $(wc -c < k) > 500000 )) || [[ $L == win-* ]]; then out "no limit on the size of a file here"; else for how in signal error; do for i in new there; do
                Q="Q8.$e.full, $how, $i"; fresh s; head -c 900000 /dev/urandom > s/n; [[ $i == there ]] && cp b.$e s/o.$e; lst n
                ( [[ $how == error ]] && trap '' XFSZ; ulimit -c 0; ulimit -f 200; run s a "${O[@]}" "${M[@]}" -t$e o.$e @../l ) 2>/dev/null; RC=$(<rc); word; rm -f s/n
                out "rc=$RC$W; left: $(left s)$( [[ $i == there ]] && { cmp -s b.$e s/o.$e && echo 'the archive as it was' || echo 'the archive changed'; } )"
            done; done; fi
        fi
        if q "Q8.$e.killed"; then
            fresh s; head -c 24000000 /dev/urandom > big; lst ../big; printf '"big"\n' > l
            for how in TERM KILL; do for i in new there; do
                Q="Q8.$e.killed, $how, $i"; fresh s; [[ $i == there ]] && cp b.$e s/o.$e
                ( cd s && exec env LC_ALL="$U8" "${ENVV[@]}" "$Z" a "${O[@]}" "${M[@]}" -t$e -mx=9 o.$e ../big ) </dev/null > said 2>&1 & p=$!
                # (until something is written, at most 3 s)
                for (( k = 0; k < 60; k++ )); do sleep 0.05; [[ -n $(find s -type f -size +8 2>/dev/null) ]] && break; done
                kill -0 $p 2>/dev/null; e0=$?; kids $p
                kill -$how $p 2>/dev/null; wait $p 2>/dev/null; RC=$?
                k=$(cat s/* 2>/dev/null | wc -c); sleep 0.3; [[ $k == "$(cat s/* 2>/dev/null | wc -c)" ]] && k='' || k=' !! still writing'
                for i2 in $KIDS; do kill -0 "$i2" 2>/dev/null && { k+="; a process under it had to be ended by itself"; kill -9 "$i2" 2>/dev/null; }; done
                out "rc=$RC$( (( e0 )) && echo ' (had ended before)'); left: $(left s | sed 's/tmp[0-9a-fA-F][0-9a-fA-F]*/tmpN/g')$( [[ $i == there ]] && { cmp -s b.$e s/o.$e && echo 'the archive as it was' || echo 'the archive changed'; } )$k"
            done; done; rm -f big
        fi
    done
}

# ==== Q9: Windows' 7-Zip, and OUT.tmp ============================================================================
sec_Q9() {
    local e i h=''
    for e in zip 7z; do
        if [[ $e == zip ]]; then zinit; ent d/in d=1; ent d/in2 d=2; ent stays d=3; zfin > c.zip; else s7init; s7 d/in f; s7 d/in2 f; s7 stays f; f7 > c.7z; fi
        rd c.$e > c.d; opts c.$e a
        if q "Q9.$e.d by d\\134in"; then cp c.$e o.$e; lst 'd\134in'; z d "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta c.d n.d; res -d/in; fi
        if q "Q9.$e.rn to n\\134in"; then cp c.$e o.$e; lst d/in 'n\134in'; z rn "${O[@]}" "${M[@]}" o.$e @l; rd o.$e > n.d; delta c.d n.d; res "+n/in$LF-d/in"; fi
        if q "Q9.$e.a by d\\134in"; then fresh s; mkdir s/d; echo x > s/d/in; lst 'd\134in'; adds $e; delta none.d n.d; res +d/in; fi
        # a file of the user's that has the name 7-Zip uses for its own
        if q "Q9.$e.OUT.tmp is there"; then
            fresh s; cp c.$e s/o.$e; for i in o.$e.tmp o.$e.tmp0 o.$e.tmp1 o.tmp; do echo mine > "s/$i"; done; lst d/in; run s d "${O[@]}" "${M[@]}" o.$e @../l; rd s/o.$e > n.d; delta c.d n.d; res -d/in
            for i in o.$e.tmp o.$e.tmp0 o.$e.tmp1 o.tmp; do [[ $(cat "s/$i" 2>/dev/null) == mine ]] || out "| $i of the user is overwritten or gone"; done; out "| left: $(left s)"
        fi
        # files another program has open and shares with nobody
        if [[ -n $WIN ]] && q "Q9.$e.open"; then
            fresh s; cp c.$e s/o.$e; echo x > s/src; echo y > s/ok; i=$(cygpath -w "$T/s")
            printf '%s\n' "\$a = [IO.File]::Open('$i\\o.$e', 'Open', 'Read', '${h:=None}')" "\$b = [IO.File]::Open('$i\\src', 'Open', 'Read', 'None')" "Set-Content '$i\\ready' 1" "for (\$n = 0; \$n -lt 150 -and -not (Test-Path '$i\\stop'); \$n++) { Start-Sleep -Milliseconds 100 }" > hold.ps1
            "$(cygpath -S)/WindowsPowerShell/v1.0/powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$T/hold.ps1")" </dev/null >/dev/null 2>&1 & p=$!
            for (( i = 0; i < 100; i++ )); do [[ -e s/ready ]] && break; sleep 0.1; done
            if [[ -e s/ready ]]; then
                Q="Q9.$e.open archive, d"; lst d/in; run s d "${O[@]}" "${M[@]}" o.$e @../l; word; out "rc=$RC$W; left: $(left s)"
                Q="Q9.$e.open source, a"; lst src ok; run s a "${O[@]}" "${M[@]}" -t$e n.$e @../l; word; rd s/n.$e > n.d; delta none.d n.d; out "rc=$RC in the archive: ${D//$LF/ }$W"; more "src:$(desc n.d src)"
            else out "no program to hold a file open"; fi
            : > s/stop; wait $p
            Q="Q9.$e.open archive, d"; cmp -s c.$e s/o.$e && out "| the archive is as it was" || out "| the archive is changed"
        fi
        # open, but shared for reading and writing, not for removing: what most programs do
    done
}

: > none.d
for n in "${!ZS[@]}"; do
    Z=${ZS[n]} L=${LS[n]} LATE=''
    for s in Q1 Q2 Q5 Q6 Q8 Q9 Q7 Q3 Q4; do t0=$SECONDS; "sec_$s"; Q=$s.time; out "$(( SECONDS - t0 )) s"; done
done
say "done in $SECONDS s"
exit 0
