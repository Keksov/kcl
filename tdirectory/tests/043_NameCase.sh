#!/usr/bin/env bash
# 043_NameCase.sh - names and their case: foldsCase, hasEntry, sameEntry, on
# every system. Every call of the tables runs in a subshell under `set -eu`,
# and what it prints is part of the answer (they never print).
#   * foldsCase: the answer against an own probe of this file system; the
#     other kind of folder through a seam (a hard link and a list without it:
#     folds; tdirectory._otherCase replaced: does not); names that are gone,
#     broken links, another file of the other spelling, 16 tries; the case
#     changed in ASCII only, `ж` by the locale; a readonly LC_ALL;
#   * hasEntry: names that a bracket expression reads in its own way, a
#     newline, multibyte and broken UTF-8, glob characters in the folder part;
#   * sameEntry: hard links, `prog` for prog.exe, two links that lead nowhere;
#   * the caller's shell options, `set -f`, GLOBIGNORE and IFS: the same
#     answers, and each as before.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "NameCase" "$SCRIPT_DIR" "$@"

UNIT="$SCRIPT_DIR/../tdirectory.sh"
source "$UNIT"
source "$SCRIPT_DIR/symlink_helper.sh"

T="$(cd "$(kt_fixture_tmpdir)" && pwd)"
cd -- "$T" || exit 1
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi

eq() {   # TITLE EXPECTED GOT
    kt_test_start "$1"
    if [[ $3 == "$2" ]]; then kt_test_pass ok; else kt_test_fail "[$3], expected [$2]"; fi
}
skip() { kt_test_start "$1"; kt_test_pass "SKIP: ENV $2"; }
GOT=''
# c MEMBER ARG... - GOT += "RC:RESULT;", and what the call printed, if anything
c() {
    rm -f -- "$T/.ans"
    ( set -eu; rc=0; RESULT=__unset__
      tdirectory."$@" || rc=$?
      printf '%s:%s;' "$rc" "$RESULT" > "$T/.ans" ) > "$T/.out" 2>&1
    if [[ -s $T/.ans ]]; then GOT+="$(<"$T/.ans")"; else GOT+='died;'; fi
    if [[ -s $T/.out ]]; then GOT+="printed[$(<"$T/.out")]"; fi
}
done_() { eq "$1" "$2" "$GOT"; GOT=''; }   # TITLE EXPECTED
mk() { { : > "$1"; } 2>/dev/null && [[ -e $1 ]]; }
# broken LINK - a link that leads nowhere
broken() {
    : > "$1.tgt"
    kt_make_symlink "$1" "$1.tgt" || { rm -f -- "$1.tgt"; return 1; }
    rm -f -- "$1.tgt"
    [[ -L $1 && ! -e $1 ]]
}
# The names a folder lists (the tests' own view)
lists() { local f; for f in "$1"/* "$1"/.*; do if [[ ${f##*/} == "$2" ]]; then return 0; fi; done; return 1; }

# FOLDS: does this file system take two spellings for one
mkdir probe
: > probe/Probe
FOLDS=0
if [[ -e probe/pROBE && probe/pROBE -ef probe/Probe ]]; then FOLDS=1; fi
if (( FOLDS )); then SYS=0; else SYS=1; fi   # the rc foldsCase owes here

# ---- foldsCase -------------------------------------------------------------
kt_test_section "043: foldsCase"
mkdir d one hid empty digits
: > d/abc; : > d/file; : > one/Zed; : > one/123; : > hid/.abc; : > digits/123; : > digits/456
c foldsCase d; c foldsCase "$T/d/"; c foldsCase one; c foldsCase hid
done_ "this file system (folds: $FOLDS): a folder by listing it, a hidden name too" "$SYS:;$SYS:;$SYS:;$SYS:;"
NM=(123 .. Zed)
c foldsCase one NM
done_ "... with the caller's names, those without a letter passed over" "$SYS:;"
c foldsCase nope; c foldsCase d/abc
done_ "no folder: rc 3 notdir" "3:notdir;3:notdir;"
EMPTY=()
NONE=(123 ..)
c foldsCase empty; c foldsCase digits; c foldsCase d EMPTY; c foldsCase d NONE
done_ "no name to try it with: rc 3 noname" "3:noname;3:noname;3:noname;3:noname;"
c foldsCase; c foldsCase ''; c foldsCase d NM x
SCALAR=abc
c foldsCase d SCALAR; c foldsCase d NOSUCH; c foldsCase d 1x; c foldsCase d RESULT; c foldsCase d __td_x; c foldsCase d ''
done_ "bad calls: rc 2 and ''" "2:;2:;2:;2:;2:;2:;2:;2:;2:;"
declare -A ASSOC=([k]=Zed)
c foldsCase one ASSOC
done_ "an associative array of names" "$SYS:;"

# A name as kfm's staging folder has it: a leading dot, digits
mkdir -p st/.kfm-job-4711-1
NM=(.kfm-job-4711-1)
c foldsCase st/ NM
done_ "a dot name with digits in the caller's array" "$SYS:;"

# A folder that folds, on every system: a hard link is the other spelling, and
# the list does not have it
mkdir hard
: > hard/abc
H=1
if [[ ! -e hard/ABC ]]; then ln hard/abc hard/ABC 2>/dev/null || H=0; fi
if (( H )); then
    NM=(abc)
    c foldsCase hard NM
    done_ "the other spelling is the same file and not listed: folds" "0:;"
else skip "a hard link" "no hard link here"; fi
NM=(abc ABC)
c foldsCase d NM
done_ "both spellings in the list: does not fold, whatever the folder says" "1:;"
if (( ! FOLDS )); then
    c foldsCase hard
    done_ "... and listed by the unit" "1:;"
    mkdir two; : > two/abc; : > two/ABC
    NM=(abc)
    c foldsCase two NM
    done_ "the other spelling is another file, not listed: not known" "3:noname;"
    : > two/def; NM=(abc def)
    c foldsCase two NM
    done_ "... the next name decides" "1:;"
else skip "a case-sensitive folder" "this file system folds"; fi

# A folder that does not fold, on every system: the other case of a name is a
# name that is not there (the seam: tdirectory._otherCase)
eval "real_$(declare -f tdirectory._otherCase)"
tdirectory._otherCase() { if [[ $1 == *[a-z]* ]]; then __td_r=$1.none; else __td_r=$1; fi; }
NM=(abc)
c foldsCase d NM
done_ "the other spelling is not there: does not fold" "1:;"
NM=(gone abc)
c foldsCase d NM
done_ "a name that is gone: the next one" "1:;"
NM=(gone)
c foldsCase d NM
done_ "... and no other: noname, not 'does not fold'" "3:noname;"
NM=(gone1 gone2 gone3 gone4 gone5 gone6 gone7 gone8 gone9 g10 g11 g12 g13 g14 g15 abc)
c foldsCase d NM
done_ "the 16th name is still tried" "1:;"
NM=(gone1 gone2 gone3 gone4 gone5 gone6 gone7 gone8 gone9 g10 g11 g12 g13 g14 g15 g16 abc)
c foldsCase d NM
done_ "... the 17th is not" "3:noname;"
NM=(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 abc)
c foldsCase d NM
done_ "names without a letter are no tries" "1:;"
# the other spelling is there, but is another file
tdirectory._otherCase() { if [[ $1 == abc ]]; then __td_r=file; else __td_r=$1.none; fi; }
NM=(abc)
c foldsCase d NM
done_ "the other spelling is another file (-ef): not known" "3:noname;"
: > d/def; NM=(abc def)
c foldsCase d NM
done_ "... the next name decides" "1:;"
rm -f -- d/def
if broken d/dead; then
    tdirectory._otherCase() { if [[ $1 == abc ]]; then __td_r=dead; else __td_r=$1.none; fi; }
    NM=(abc)
    c foldsCase d NM
    done_ "the other spelling is a link that leads nowhere: not known" "3:noname;"
    tdirectory._otherCase() { __td_r=$1.none; }
    NM=(dead)
    c foldsCase d NM
    done_ "a name that is such a link: not tried" "3:noname;"
    rm -f -- d/dead
else skip "a broken link" "no link can be made here"; fi
eval "$(declare -f real_tdirectory._otherCase | sed '1s/real_//')"
unset -f real_tdirectory._otherCase

kt_test_section "043: the other case of a name"
oc() { local __td_r; tdirectory._otherCase "$1"; GOT+="$__td_r;"; }
oc abc; oc ABC; oc aBc; oc a1-z; oc 123
done_ "ASCII: upper case, lower case where it is that already" "ABC;abc;ABC;A1-Z;123;"
oc 'жa'; oc 'жA'
done_ "a name with an ASCII letter changes in ASCII only" "жA;жa;"
u=0
if ( LC_ALL=C.UTF-8; x=ж; [[ ${x^^} == Ж ]] ) 2>/dev/null; then u=1; fi
if (( u )); then
    W=$(LC_ALL=C.UTF-8; oc ж; oc Ж; printf '%s' "$GOT")
    eq "a name with none: by the locale" "Ж;ж;" "$W"
else skip "a name without ASCII letters" "no UTF-8 locale here"; fi
if locale -a 2>/dev/null | grep -qi '^tr_TR\.utf'; then
    W=$(LC_ALL=tr_TR.UTF-8; oc i; oc I; oc file; printf '%s' "$GOT")
    eq "a Turkish locale takes no part" "I;i;FILE;" "$W"
else skip "a Turkish locale" "none here"; fi
W=$(
    exec 2>&1
    readonly LC_ALL=C.UTF-8
    set -eu
    NM=(Zed)
    rc=0; tdirectory.foldsCase one NM || rc=$?
    printf '%s:%s;' "$rc" "$RESULT"
    rc=0; tdirectory.hasEntry one/Zed || rc=$?
    printf '%s:%s;' "$rc" "$RESULT"
    rc=0; tdirectory.sameEntry one/Zed one/123 || rc=$?
    printf '%s:%s;' "$rc" "$RESULT"
)
eq "a readonly LC_ALL ends no call and no message comes" "$SYS:;0:;1:;" "$W"

# ---- hasEntry --------------------------------------------------------------
kt_test_section "043: hasEntry"
mkdir e e/sub
: > e/abc; : > e/.hidden
c hasEntry e/abc; c hasEntry "$T/e/abc"; c hasEntry e/sub; c hasEntry e/.hidden; c hasEntry e
done_ "a file, a folder, a hidden file" "0:;0:;0:;0:;0:;"
c hasEntry e/ABC; c hasEntry e/ab; c hasEntry e/abcd; c hasEntry nope/abc; c hasEntry e/abc/x
done_ "not of that spelling, not there, no such folder: rc 1" "1:;1:;1:;1:;1:;"
cd e || exit 1
c hasEntry abc; c hasEntry c; c hasEntry ./abc
done_ "a name alone" "0:;1:;0:;"
cd "$T" || exit 1
c hasEntry; c hasEntry ''; c hasEntry a b; c hasEntry /; c hasEntry .; c hasEntry ..; c hasEntry e/; c hasEntry e/.; c hasEntry e/..; c hasEntry e/sub/
done_ "no entry of a folder is named: rc 2" "2:;2:;2:;2:;2:;2:;2:;2:;2:;2:;"
if (( WIN )); then
    c hasEntry 'e\abc'; c hasEntry 'e\ABC'; c hasEntry 'e\'; c hasEntry C:; c hasEntry C:/
    done_ "Windows: '\\' is a slash, a drive is no entry" "0:;1:;2:;2:;2:;"
    if command -v cygpath >/dev/null 2>&1; then
        w=$(cygpath -m "$T/e")
        c hasEntry "$w/abc"; c hasEntry "$w/ABC"; c hasEntry "${w//\//\\}\\abc"
        done_ "Windows: a drive path, either separator" "0:;1:;0:;"
    else skip "a drive path" "no cygpath"; fi
else skip "Windows path forms" "not a Windows runtime"; fi
broken e/dead && { c hasEntry e/dead; c hasEntry e/DEAD; done_ "a link that leads nowhere is an entry" "0:;1:;"; }

mkdir n
made=0 W=''
for name in ']' 'a]' '[' 'a[' '[a]' '\' 'b\' '^' 'c^' '!' 'd!' '-' 'e-' '*' 'f*' '?' 'g?' ' ' 'h ' '"' "'" '$' '`' '.x' '..x' $'nl\n' $'\n' 'ж' 'aж' 'é' 'z~' '{' '}' '(' '|' '&' ';' '<' '#' '%' '=' ':'; do
    # (what the folder lists is the truth: a name may be refused or changed)
    rm -rf -- n; mkdir n
    mk "n/$name" || continue
    if ! lists n "$name"; then continue; fi
    made=$(( made + 1 ))
    c hasEntry "n/$name"; c hasEntry "n/q$name"
    if [[ $GOT != "0:;1:;" ]]; then W+="[$name]$GOT"; fi
    GOT=''
    cd n || exit 1
    case $name in
        .|..) ;;
        *) c hasEntry "$name"; if [[ $GOT != "0:;" ]]; then W+="[$name alone]$GOT"; fi; GOT='' ;;
    esac
    cd "$T" || exit 1
done
eq "names a bracket expression reads in its own way, newlines, multibyte ($made names)" "" "${W-}"
W=''
# only the last character differs: each must be its own
rm -rf -- n; mkdir n; : > 'n/x]'
c hasEntry 'n/x['; c hasEntry 'n/x!'; c hasEntry 'n/x^'; c hasEntry 'n/x-'; c hasEntry 'n/x]'
done_ "the last character is that character" "1:;1:;1:;1:;0:;"
W=''
for name in $'a\xd0' $'b\xff' $'c\x80'; do
    rm -rf -- n; mkdir n
    mk "n/$name" || continue
    if ! lists n "$name"; then continue; fi
    R=$(LC_ALL=C.UTF-8; GOT=''; c hasEntry "n/$name"; printf '%s' "$GOT")
    if [[ $R != '0:;' ]]; then W+="[${name@Q}]$R"; fi
done
eq "a name that ends in broken UTF-8" "" "$W"
# a locale of another charset, where the system has one: the C locale of the
# glob makes the caller's charset no matter
W='' n=0
rm -rf -- n; mkdir n; : > 'n/aж'
for loc in ru_RU.CP1251 zh_CN.GBK ja_JP.SJIS; do
    [[ -z $( exec 2>&1; LC_ALL=$loc; : ) ]] || continue   # (bash says so)
    n=$(( n + 1 ))
    R=$(LC_ALL=$loc; GOT=''; c hasEntry 'n/aж'; printf '%s' "$GOT")
    if [[ $R != '0:;' ]]; then W+="[$loc]$R"; fi
done
if (( n )); then eq "a name read under another charset ($n locales)" "" "$W"
else skip "another charset" "no such locale here"; fi
mkdir 'g*' gx 'h[i]' hi 'b k'
: > 'g*/in'; : > gx/only; : > 'h[i]/in'; : > hi/only; : > 'b k/in'
c hasEntry 'g*/in'; c hasEntry 'g*/only'; c hasEntry 'h[i]/in'; c hasEntry 'h[i]/only'; c hasEntry 'b k/in'
done_ "glob characters and blanks in the folder part are literal" "0:;1:;0:;1:;0:;"
W=$(
    exec 2>&1
    readonly GLOBIGNORE='*'
    set -eu
    rc=0; tdirectory.hasEntry e/abc || rc=$?
    printf '%s:%s;' "$rc" "$RESULT"
)
eq "a readonly GLOBIGNORE that hides the name: not known, not 'no'" "3:globignore;" "$W"
W=$(
    exec 2>&1
    readonly GLOBIGNORE='*/sub'   # hides Q and not P
    set -eu
    rc=0; tdirectory.sameEntry e/abc e/sub || rc=$?
    printf '%s:%s;' "$rc" "$RESULT"
)
eq "... sameEntry too: not 'an entry of its own'" "3:globignore;" "$W"

# ---- sameEntry -------------------------------------------------------------
kt_test_section "043: sameEntry"
mkdir s s/dir
: > s/abc; : > s/other
c sameEntry; c sameEntry s/abc; c sameEntry '' s/abc; c sameEntry s/abc ''; c sameEntry s/abc s/; c sameEntry s/. s/abc; c sameEntry a b c
done_ "bad calls: rc 2" "2:;2:;2:;2:;2:;2:;2:;"
c sameEntry s/abc s/nope; c sameEntry s/abc s/abc; c sameEntry s/abc s/other; c sameEntry s/nope s/abc
done_ "Q not there, Q an entry of its own, P not there" "1:;1:;1:;1:;"
if ln s/other s/hl 2>/dev/null; then
    c sameEntry s/other s/hl
    done_ "two hard links are two entries" "1:;"
else skip "hard links" "none here"; fi
c sameEntry s/abc s/ABC; c sameEntry s/dir s/DIR
if (( FOLDS )); then done_ "another case of a file and a folder: the same entry" "0:;0:;"
else done_ "another case where the folder does not fold: nothing is there" "1:;1:;"; fi
if (( FOLDS )); then
    c sameEntry s/nope s/ABC
    done_ "... but not where P is no entry" "1:;"
fi
if broken s/dl; then
    c sameEntry s/dl s/DL
    if (( FOLDS )); then done_ "a link that leads nowhere under its other spelling" "0:;"
    else done_ "a link that leads nowhere: nothing under another spelling" "1:;"; fi
else skip "a broken link" "no link can be made here"; fi
: > s/prog.exe
if [[ -e s/prog ]]; then
    c sameEntry s/prog.exe s/prog; c hasEntry s/prog
    done_ "'prog' that prog.exe answers for is that entry" "0:;1:;"
else skip "prog for prog.exe" "not on this system"; fi

# Q there and not listed, on every system: the listing replaced for Q
eval "real_$(declare -f tdirectory._hasEntry)"
# ("Q" is a name with a capital: no pattern, which nocasematch would reach)
tdirectory._hasEntry() { local n=${1##*/}; if [ "${n,,}" != "$n" ]; then return 1; fi; real_tdirectory._hasEntry "$1"; }
mkdir f
: > f/abc; : > f/other
if ln f/abc f/Alias 2>/dev/null; then
    c sameEntry f/abc f/Alias
    done_ "Q is no entry and is the file P: the same" "0:;"
else skip "a hard link" "none here"; fi
: > f/Zzz
c sameEntry f/other f/Zzz
done_ "Q is no entry and is another file: not the same" "1:;"
if broken f/lnk && { [[ -L f/LNK ]] || broken f/LNK; } && broken f/Two; then
    c sameEntry f/lnk f/LNK
    done_ "two spellings of one link that leads nowhere" "0:;"
    c sameEntry f/lnk f/Two
    done_ "two links under two names are two" "1:;"
    W=$(shopt -s nocasematch; c sameEntry f/lnk f/LNK; c sameEntry f/lnk f/Two; shopt -q nocasematch && printf 'kept;'; printf '%s' "$GOT")
    eq "... under nocasematch" "kept;0:;1:;" "$W"
else skip "two broken links" "no link can be made here"; fi
eval "$(declare -f real_tdirectory._hasEntry | sed '1s/real_//')"
unset -f real_tdirectory._hasEntry

# ---- the caller's shell ----------------------------------------------------
kt_test_section "043: the caller's shell options"
mkdir z z/g
: > z/.only; : > z/g/Mixed; : > z/g/x
state() { shopt -p; set +o; printf '%s|' "$-" "${IFS-unset}" "${GLOBIGNORE-unset}"; }
NM=(Mixed)
# all - GOT of every member on the same things, direct calls in this shell
all() {
    local a rc
    A=''
    for a in 'foldsCase z' 'foldsCase z/g' 'foldsCase z/g NM' 'hasEntry z/.only' 'hasEntry z/g/Mixed' 'hasEntry z/g/mixed' 'hasEntry z/g/x' \
             'sameEntry z/g/x z/g/X' 'sameEntry z/g/Mixed z/g/x'; do
        rc=0; RESULT=__unset__
        # (eval: no `case`, which nocasematch reaches, and no splitting by IFS)
        eval "tdirectory.$a || rc=\$?"
        A+="$rc:$RESULT;"
    done
}
if (( FOLDS )); then X=0; else X=1; fi
want="$SYS:;$SYS:;$SYS:;0:;0:;1:;0:;$X:;1:;"
all
eq "the answers with the options as they come" "$want" "$A"
# under SETUP UNDO - the same answers, and the shell's state as SETUP left it
under() {
    local before after
    eval "$1"
    before=$(state)
    all
    after=$(state)
    eval "$2"
    eq "under: $1: the answers" "$want" "$A"
    eq "under: $1: the shell as before" "$before" "$after"
}
under 'set -f' 'set +f'
under 'shopt -s nocasematch' 'shopt -u nocasematch'
under 'shopt -s nocaseglob' 'shopt -u nocaseglob'
under 'shopt -s nullglob' 'shopt -u nullglob'
under 'shopt -s dotglob' 'shopt -u dotglob'
under 'shopt -s failglob' 'shopt -u failglob'
under 'shopt -s extglob' 'shopt -u extglob'
if shopt -q globskipdots 2>/dev/null; then under 'shopt -u globskipdots' 'shopt -s globskipdots'; fi
under "GLOBIGNORE='*'" 'unset GLOBIGNORE; shopt -u dotglob'
under "GLOBIGNORE='*'; shopt -u dotglob" 'unset GLOBIGNORE; shopt -u dotglob'
under "GLOBIGNORE=''; shopt -s dotglob" 'unset GLOBIGNORE; shopt -u dotglob'
under 'shopt -s dotglob nullglob failglob nocaseglob nocasematch' 'shopt -u dotglob nullglob failglob nocaseglob nocasematch'
under "IFS='abcx/.'" "IFS=\$' \t\n'"
under "IFS=''" "IFS=\$' \t\n'"
under 'set -eu' 'set +eu'
under 'set -u; unset GLOBIGNORE' 'set +u'
W=$(shopt -s failglob; set -f; rc=0; tdirectory.foldsCase empty || rc=$?; printf '%s:%s' "$rc" "$RESULT")
eq "an empty folder under failglob and set -f" "3:noname" "$W"
