#!/usr/bin/env bash
# 039_Pack.sh - the member Pack with real tools: what is in the new archive, by its own tool; its rights; the archive that it
# takes the place of; what no archive can be made of or in; the endings. What goes wrong meanwhile: 040_PackFault.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
mkdir "$TMP/cwd"; cd "$TMP/cwd" || exit 1
ODD='n $(touch ran) %41'
mkdir -p "$S/docs/empty" "$S/$ODD"
echo in > "$S/docs/in"; echo m > "$S/$ODD/-m"; echo b2 > "$S/a b"; echo no > "$S/other"

kt_test_section "039: the endings"
head_() {
    case $1 in
        zip) printf 'PK\003\004' ;; 7z) printf '7z\274\257\047\034' ;; rar) printf 'Rar!\032\007\001' ;;
        tar.gz) printf '\037\213' ;; tar.bz2) printf 'BZh91AY&SY' ;; tar.xz) printf '\3757zXZ\000' ;; tar.zst) printf '\050\265\057\375' ;; *) echo x ;;
    esac
}
bad=''
for e in ${__FV_FM_PLE[arc]}; do
    fv.fmarc._do _ending "A B${e^^}"; k=$REPLY
    head_ "$k" > "$TMP/cwd/x$e"
    tarchive.kindOf "$TMP/cwd/x$e"
    if [[ "$RESULT $REPLY" != "$k name" ]]; then bad+=" $e: [$k] [$RESULT $REPLY]"; fi
    rm -- "$TMP/cwd/x$e"
done
is "a name of each ending is read as tarchive reads the file" "$bad" ''
c Can pack ''; ENDS=''
for k in zip 7z tar.gz tar.xz tar.zst tar.bz2 tar; do if tarchive.can "$k" create; then ENDS+=" .$k"; fi; done
if [[ -n $ENDS ]]; then is "what can be made here" "$R" "0$ENDS"; else is "why nothing can be made" "${R:0:3}" "1 ${R:2:1}"; fi
c Can pack "$A/x.zi"; r=$R; c Can pack "$A/x.rar"; r+="|$R"; pk_ x.zi docs
is "no kind, a rar" "$r|$R" '1 its name does not say what kind of archive it is to be|1 a rar can only be read|1 its name does not say what kind of archive it is to be'

ANY=''
mode() { local a; a=$(command ls -ldn -- "$1"); a=(${a}); printf '%s %s %s' "${a[0]}" "${a[2]}" "${a[3]}"; }
# (Cygwin shows an x for the rights that a file of a Windows program, 7-Zip, has from its folder)
# (p7zip goes by the umask alone: a right to write that the folder gives to a group by its ACL is not there, FM-N67)
new_() {
    local m
    m=$(mode "$1")
    if (( WIN )); then m=${m//x/-}; if [[ ${__TAR_7Z[how]-} == p7zip && $K != tar* ]]; then m=${m:0:5}-${m:6}; fi; fi
    printf '%s' "$m"
}
for K in tar.gz zip 7z; do
    kt_test_section "039: $K"
    if ! tarchive.can "$K" create; then skip "$K" "$RESULT"; continue; fi
    ANY=$K N="A $K.$K"
    pk_ "$N" docs "$ODD" 'a b'; r=$R
    un_ "$K" "$A/$N"; is "$K: new: the entries with all below them, and no others" "$r|$REPLY" "0 +4|a b=b2 docs/ docs/empty/ docs/in=in $ODD/ $ODD/-m=m "
    : > "$A/any"; is "$K: with the rights of any new file" "$(new_ "$A/$N")" "$(new_ "$A/any")"; rm -- "$A/any"
done
is "nothing was run, nothing is beside them" "$(ls -A "$TMP/cwd")|$(ls -A "$A" | LC_ALL=C grep -vc '^A ')" '|0'

kt_test_section "039: a file of that name is there"
K=$ANY
if [[ -z $K ]]; then skip "a file" "nothing can be made here"; else
rm -- "$A"/A*
echo 'no archive' > "$A/x.$K"; hold_ "x.$K"
pk_ "x.$K" docs; w=$SEEN; stays "told, and no job" '3~*'
REPL=(replace "$w"); touch -t 200101010101 "$A/x.$K"; pk_ "x.$K" docs; stays "a yes to what was there before: told again" '3~*'
REPL=(replace "$SEEN")
OWN=''; fv.fmarc._modeless "$A/x.$K" || { chmod 600 "$A/x.$K"; pk_ "x.$K" docs; REPL=(replace "$SEEN"); OWN=$(mode "$A/x.$K"); }
pk_ "x.$K" docs; r=$R; un_ "$K" "$A/x.$K"; is "a yes: replaced" "$r|$REPLY|$(ls -A "$A")" "0 +4|docs/ docs/empty/ docs/in=in |x.$K"
if [[ -n $OWN ]]; then is "... with its rights" "$(mode "$A/x.$K")" "$OWN"; else skip "... with its rights" "none are shown here"; fi
mkdir "$TMP/to"
if lns "$TMP/to/real.$K" "$A/l.$K"; then
    REPL=(); hold_; pk_ "l.$K" docs; stays "a link that leads to nothing" '1 a link that leads to nothing has this name'
    echo old > "$TMP/to/real.$K"; pk_ "l.$K" docs; REPL=(replace "$SEEN"); pk_ "l.$K" docs; r=$R
    un_ "$K" "$TMP/to/real.$K"; w=0; if [[ -L $A/l.$K ]]; then w=1; fi
    is "a link stays one, its file is replaced" "$r|$REPLY|$w|$(ls -A "$TMP/to")" "0 +4|docs/ docs/empty/ docs/in=in |1|real.$K"
    rm -- "$A/l.$K"; mv "$TMP/to/real.$K" "$TMP/to/real.doc"; lns "$TMP/to/real.doc" "$A/l.$K"
    pk_ "l.$K" docs; is "a link to a file of another name" "$R" '1 it is a link to real.doc, a file of another kind'
    rm -- "$A/l.$K"
else skip "a link" "none can be made here"; fi

kt_test_section "039: what is refused"
REPL=()
mkdir "$A/d.$K"; hold_; pk_ "d.$K" docs; stays "a folder of that name" '1 a folder has this name'; rmdir "$A/d.$K"
if mkfifo "$A/p.$K" 2>/dev/null && [[ -p $A/p.$K ]]; then hold_; pk_ "p.$K" docs; stays "a pipe" '1 it is no regular file'; else skip "a pipe" "none can be made here"; fi
rm -f -- "$A/p.$K"
if ln "$A/x.$K" "$A/y.$K" 2>/dev/null && [[ $A/x.$K -ef $A/y.$K ]]; then
    hold_ "x.$K"; pk_ "x.$K" docs; stays "a file of two names" '1 it has 2 names (hard links)*'; rm -- "$A/y.$K"
else skip "two names" "no hard links here"; fi
hold_ "x.$K"
export KFM_JAIL=$TMP/to; pk_ "n.$K" docs; r=$R; pk_ "x.$K" docs; unset KFM_JAIL; stays "outside the jail" '1 it is outside the jail (KFM_JAIL)'
is "... a new one too" "$r" '1 it is outside the jail (KFM_JAIL)'
pk_ "no/n.$K" docs; stays "a folder that is not there" '1 its folder is not there'
pk_ "n.$K"; r=$R; pk_ "n.$K" docs gone; stays "a source that is not there" '1 *gone*'; is "no name" "$r" '1 nothing is named'
OWN=$S S=$A; pk_ "x.$K" "x.$K"; stays "the file that it is to replace" "1 x.$K is what is to be replaced"
S=$TMP; pk_ "x.$K" cwd a; stays "below one of its sources" '1 it would lie in a, which is packed'; S=$OWN
fi
left; is "nothing is left" "$R" ''
kt_test_log "039_Pack.sh completed"
