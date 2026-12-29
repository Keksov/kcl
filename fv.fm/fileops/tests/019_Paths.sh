#!/usr/bin/env bash
# 019_Paths.sh - the physical path checks (stage 13; PLAN §5.4, §5.5, §6.2 S1
# S6 S7 S8) called directly in this shell (fm_init loads the unit: mutants.sh
# reaches every assertion); every fixture under the test's temp folder, the
# current folder there too:
#   * the join rule (fv.fm._join, fv.fm._epath): `/` + NAME is `/NAME`, a
#     deep folder, C:/, a trailing `/`; names with a leading `-`, a space, a
#     newline, glob characters (nullglob / failglob on), UTF-8 and the odd
#     names, each naming its file; _epath at `/`, bad indices; Enter joins
#     through it (fv.fm._enter, no TUI);
#   * the jail (fv.fm._jail for a source, fv.fm._jailD for a target folder):
#     inside, outside, a sibling whose name starts with the jail's, `..` in
#     the textual path, a link in the middle pointing out (refused), a link
#     as the last component pointing out (an entry inside), a target folder
#     that is a link to outside (refused), the jail root as a source
#     (jailroot) and as a target (allowed), a folder gone, a bare name, the
#     root stop (in one step at '/'), the step limit; KFM_JAIL
#     unset, empty, missing, relative, a file, with
#     a trailing `/`, through a link, a C:/ form; case-folded and 8.3 spellings
#     where the file system has them;
#   * into itself (fv.fm._into): d into d, into d/sub/deeper, into a link
#     inside d that points elsewhere (allowed), a link to d as the source
#     (allowed), d into a sibling, a target reached through a link into d
#     (refused), the same-file result (rc 2), dots, notdir, deep, case / 8.3;
#   * never a delete target (fv.fm._keep): `..` (by name, and by its index:
#     UP forged), no entry, a folder, a file, a walk that cannot finish (the
#     limit 0: kept), links (even to an ancestor), names forged to be the panel's
#     folder or an ancestor, a UNC share root and a drive's root on the
#     Windows runtimes (RESULT kept), the panel's list following its folder;
#   * the Windows runtimes' spellings: the test folder as
#     /c or /cygdrive/c, /proc/cygdrive/c, C:/, c:/, C:\ is one place; the
#     jail and into itself through a link in each (a drive path's `..` is
#     textual to the runtime); `\` as a separator; jails at the runtime's
#     root and at a drive's root against /usr, /usr/bin, /tmp, `/` (the
#     oracle: cygpath -m); into itself across a mount; the runtime's root
#     kept from its parent panel; an unreadable mount table (fail closed).
#     KFM_JAIL=/ and the case probe at `/` (fv.fm._fold's join) on every row;
#   * tpath's third answer (`not known`: seams) refused by each check;
#   * RESULT and stdout: each check leaves the caller's RESULT, prints nothing.
# The walk, the spellings and the mount table themselves are tpath's:
# tpath/tests/023_PhysicalPath.sh, 024_RuntimePath.sh. __TPATH_WALK_MAX is the
# step limit of its walk; fv.fm._kc keeps a panel's list whatever the limit, so
# a test that changes it empties __FV_FM_KK.
# Links: a native one (nativestrict, fmt_tree's way), else the runtime's own
# (`ln -s` without MSYS / CYGWIN: Cygwin's), else on the Windows runtimes a
# junction (`mklink /J` needs no right); none: SKIP: ENV with the reason.
# Nothing here writes outside the fixtures: the canary outside the jail is
# checked last.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
cd -- "$TMP" || exit 1
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi

GOT=''
# chk FN ARG... — GOT += "RC:REASON;" of FN ARG... (FN's REPLY; ours kept)
chk() { local REPLY=''; "$@"; GOT+="$?:$REPLY;"; }
# want WANT — the assert on GOT (kt_test_pass / kt_test_fail), GOT emptied
want() { if [[ $GOT == "$1" ]]; then kt_test_pass ok; else kt_test_fail "got [$GOT] want [$1]"; fi; GOT=''; }
# idx N NAME — REPLY = NAME's entry index in panel N ('' and rc 1: none)
idx() {
    local -n a=__FMFV_${1}_name
    local i
    REPLY=''
    for i in "${!a[@]}"; do if [[ ${a[i]} == "$2" ]]; then REPLY=$i; return 0; fi; done
    return 1
}

# dchk ITEM — GOT += the word with which fv.fm._delChk refuses ITEM, or `on`, and `|`
dchk() {
    GOT+=$(
        fv.fm._delWhy() { REPLY=$1; }
        fv.fm.errAdd() { printf '%s' "$2"; }
        declare -a __fvmd_it=("$1") __fvmd_kd=() __fvmd_ok=(0)
        declare -A __fvmd_rf=()
        __fvmd_ref=''
        fv.fm._delChk
        if (( ${#__fvmd_ok[@]} )); then printf on; fi
    )'|'
}
# cchk MV T ITEM... — GOT += the words of fv.fm._cpChk for ITEMs copied (MV 0) or moved (1) into T, `on` for those that pass, and `|`
cchk() {
    GOT+=$(
        fv.fm._delWhy() { REPLY=$1; }
        fv.fm.errAdd() { printf '%s,' "$2"; }
        declare -a __fvmc_it=("${@:3}") __fvmc_nm=() __fvmc_ok=() __fvmc_mg=() __fvmc_rt=()
        declare -A __fvmc_sh=() __fvmc_rf=()
        for x in "${!__fvmc_it[@]}"; do __fvmc_ok+=("$x"); __fvmc_nm+=("${__fvmc_it[x]##*/}"); done
        __fvmc_mv=$1 __fvmc_t=$2 __fvmc_s='' __fvmc_po=all __fvmc_pf=''
        tjob.hold "$2"; __fvmc_fd=$RESULT
        fv.fm._cpChk
        for x in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do printf 'on,'; done
    )'|'
}

declare -A LK=()
# mkl LINK TARGET — a link at LINK to the folder TARGET (absolute): native
# (nativestrict), else the runtime's own kind, else on the Windows runtimes
# a junction; LK[LINK] = native | own | junction. rc 1: none could be made
# (a deep copy a runtime made instead is removed)
mkl() {
    local c a b
    fmt__under "$1" || return 2
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=native; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    if env -u MSYS -u CYGWIN ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=own; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    (( WIN )) && type -P cygpath >/dev/null || return 1
    c=$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe a=$(cygpath -w "$1") b=$(cygpath -w "$2")
    [[ -x $c && $a != *' '* && $b != *' '* ]] || return 1
    MSYS2_ARG_CONV_EXCL='*' "$c" /c "mklink /J $a $b" >/dev/null 2>&1 </dev/null
    if [[ -L $1 ]]; then LK[$1]=junction; return 0; fi
    return 1
}

# ---- fixtures ----
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
J=$KFM_JAIL
fmt_tree "$TMP/j" d:d/sub/deeper f:f 'd:Long Folder Name/x' >/dev/null
fmt_tree "$TMP/o" d:x f:f >/dev/null
fmt_tree "$TMP/j2" d:x >/dev/null
mkdir -p -- "$TMP/Long Outside Name"
fmt_tree "$TMP/s" d:d/sub/deeper d:e f:f d:x 'd:Long Folder Name/in' >/dev/null
fmt_tree "$TMP/k" d:sub f:f >/dev/null
S=$TMP/s
NOL=''
for l in "$J/out|$TMP/o" "$J/in|$J/d" "$J/self|$J" "$S/d/lnk|$S/e" "$S/ld|$S/d" "$S/x/tod|$S/d" "$TMP/k/ls|$TMP/k/sub" "$TMP/k/up|$TMP"; do
    mkl "${l%|*}" "${l#*|}" || NOL+=" ${l%|*}"
done
LKS=''
for l in "${!LK[@]}"; do LKS+=" ${LK[$l]}"; done
if [[ $LKS == *native* ]]; then LKIND=native; elif [[ $LKS == *own* ]]; then LKIND="the runtime's own"; elif [[ -n $LKS ]]; then LKIND=junction; else LKIND=''; fi
# links — rc 0 when every link was made, else SKIP: ENV for the caller
links() { [[ -z $NOL ]]; }
NOLINK="SKIP: ENV no link could be made here (nativestrict refused, no own kind, no junction):$NOL"
# FOLD 1: this file system folds case (the fixture's names in upper case resolve)
FOLD=0
if [[ -e $TMP/J/F && -d $TMP/S/D/SUB ]]; then FOLD=1; fi
SN=0
if [[ -d $J/LONGFO~1 && -d $S/LONGFO~1 && -d $TMP/LONGOU~1 ]]; then SN=1; fi

kt_test_section "019: the join rule (S1, §5.4)"

kt_test_start "fv.fm._join: '/' + NAME is /NAME (never //NAME), a deep folder, C:/, trailing '/'s dropped, UNC kept"
for c in '/|x' '/a/b|x' '/a/b/|x' '/a/b//|x' '//|x' 'C:/|x' 'C:/w|x' '//host/share|x' '|x'; do
    fv.fm._join "${c%|*}" "${c#*|}"; GOT+="$REPLY;"
done
want '/x;/a/b/x;/a/b/x;/a/b/x;/x;C:/x;C:/w/x;//host/share/x;/x;'

kt_test_start "fv.fm._join: a name taken as it is (leading '-', space, newline, glob characters with nullglob / failglob, UTF-8)"
fmt_tree "$TMP/gl" f:ga f:gb 'f:g*' >/dev/null
bad=''
shopt -s nullglob failglob
for n in '-n' 'a b' $'new\nline' 'g*' '*' '?' '[ab]' $'\xc3\xa9t\xc3\xa9' ' lead' 'trail '; do
    fv.fm._join "$TMP/gl" "$n"
    if ! [ "$REPLY" = "$TMP/gl/$n" ]; then printf -v n '%q' "$n"; bad+=" $n"; fi
done
shopt -u nullglob failglob
fv.fm._join "$TMP/gl" 'g*'
[[ -f $REPLY && $REPLY == "$TMP/gl/g*" ]] || bad+=' g*-file'
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "wrong:$bad"; fi

kt_test_start "fv.fm._epath: every entry of a folder of odd names is its file (from _name, not the display text); '..' joins as D/.."
fmt_tree "$TMP/odd" f:plain d:dir >/dev/null
fmt_oddnames "$TMP/odd"
fv.fm._load 0 "$TMP/odd" >/dev/null
bad='' n=0
for i in "${!__FMFV_0_name[@]}"; do
    fv.fm._epath 0 "$i" || bad+=" rc$i"
    if fv.fm._isUp 0 "$i"; then [[ $REPLY == "$TMP/odd/.." ]] || bad+=" up[$REPLY]"; continue; fi
    n=$((n + 1))
    [[ $REPLY == "$TMP/odd/${__FMFV_0_name[i]}" && ( -e $REPLY || -L $REPLY ) ]] || { printf -v r '%q' "$REPLY"; bad+=" $r"; }
done
if [[ -z $bad && $n -ge 3 ]]; then kt_test_pass "$n names (${#FMT_ODD[@]} odd)"; else kt_test_fail "wrong:$bad (n $n)"; fi

kt_test_start "fv.fm._epath at '/': /NAME, never //NAME; rc 1 and REPLY '' for an index that is no entry (empty, letters, a name, signs, too long, past the end)"
fv.fm._load 1 / >/dev/null
fv.fm._epath 1 0; r0=$? p0=$REPLY
X=0 got=''
for e in '' x X '-1' '1+1' '0x1' 1234567890 99999 ' 0'; do REPLY=z; fv.fm._epath 1 "$e"; got+="$?${REPLY:-.}"; done
sv=${__FV_FM_D[1]}; __FV_FM_D[1]=''; REPLY=z; fv.fm._epath 1 0; got+="$?${REPLY:-.}"; __FV_FM_D[1]=$sv
if [[ $r0 == 0 && $p0 == "/${__FMFV_1_name[0]}" && $p0 != //* && ( -e $p0 || -L $p0 ) && $got == '1.1.1.1.1.1.1.1.1.1.' ]]; then kt_test_pass "$p0"
else kt_test_fail "rc $r0 [$p0] bad [$got]"; fi

kt_test_start "Enter (fv.fm._enter, no TUI) joins the panel's folder and the name: into k/sub; at '/' into /NAME"
fv.fm._load 0 "$TMP/k" >/dev/null
fv.fm._find 0 sub; __FV_FM_FOC[0]=$RESULT
fv.fm._enter 0 1; d1=${__FV_FM_D[0]}
fv.fm._load 0 / >/dev/null
d2='' w2=''
for i in "${!__FMFV_0_name[@]}"; do
    n=${__FMFV_0_name[i]}
    if [[ ${__FMFV_0_kind[i]} == d && $n != .. && -r /$n && -x /$n ]]; then w2=/$n; fv.fm._find 0 "$n"; __FV_FM_FOC[0]=$RESULT; fv.fm._enter 0 1; d2=${__FV_FM_D[0]}; break; fi
done
if [[ $d1 == "$TMP/k/sub" && -n $w2 && $d2 == "$w2" ]]; then kt_test_pass "$d2"; else kt_test_fail "[$d1] [$d2] want [$w2]"; fi

kt_test_start "the case probe (fv.fm._fold) at '/' joins /NAME, never //NAME: its answer is the -e of /NAME in the other case"
fv.fm._load 1 / >/dev/null
sv=${__FV_FM_INC[1]}; __FV_FM_INC[1]=0 __FV_FM_FOLD[1]=''
fv.fm._fold 1; f=${__FV_FM_FOLD[1]} o=0 w=''
for n in "${__FMFV_1_name[@]}"; do
    c=${n^^}; if [ "$c" = "$n" ]; then c=${n,,}; fi
    # (a broken link tells nothing: macOS has /.VolumeIcon.icns)
    if [ "$c" = "$n" ] || [[ ! -e /$n ]]; then continue; fi
    for x in "${__FMFV_1_name[@]}"; do if [ "$x" = "$c" ]; then c=''; break; fi; done
    if [[ -n $c && -e /$c ]]; then o=1; fi
    w=/$c; break
done
__FV_FM_INC[1]=$sv
if [[ $f == "$o" ]]; then kt_test_pass "FOLD $f by [$w]"; else kt_test_fail "FOLD [$f] want [$o] by [$w]"; fi

kt_test_section "019: the jail (S8; KFM_JAIL=$J)"

kt_test_start "inside: an entry, a folder, a deep one (source); a folder below the jail (target)"
chk fv.fm._jail "$J/f"; chk fv.fm._jail "$J/d"; chk fv.fm._jail "$J/d/sub/deeper"; chk fv.fm._jailD "$J/d/sub"; chk fv.fm._jailD "$J/d/sub/deeper"
want '0:;0:;0:;0:;0:;'

kt_test_start "outside: a sibling tree, a sibling whose name starts with the jail's, the jail's parent, '/'"
chk fv.fm._jail "$TMP/o/f"; chk fv.fm._jail "$TMP/j2/x"; chk fv.fm._jailD "$TMP/j2"; chk fv.fm._jailD "$TMP/j2/x"; chk fv.fm._jailD "$TMP"; chk fv.fm._jail "$TMP/k"
want '1:outside;1:outside;1:outside;1:outside;1:outside;1:outside;'

kt_test_start "'..' in the textual path: physical (J/../o/f and J/d/../../o/x out; J/d/sub/../.. is the jail; J/d/../f in)"
chk fv.fm._jail "$J/../o/f"; chk fv.fm._jail "$J/d/../../o/x"; chk fv.fm._jailD "$J/.."; chk fv.fm._jailD "$J/d/sub/../.."; chk fv.fm._jail "$J/d/../f"; chk fv.fm._jail "$J/d/sub/../../../j2/x"
want '1:outside;1:outside;1:outside;0:;0:;1:outside;'

kt_test_start "a link in the middle pointing outside (J/out -> o): J/out/f, J/out/x/new refused; J/out as a target refused (followed)"
if links; then
    chk fv.fm._jail "$J/out/f"; chk fv.fm._jail "$J/out/x/new"; chk fv.fm._jailD "$J/out"; chk fv.fm._jailD "$J/out/x"; chk fv.fm._jailD "$J/out/"
    want '1:outside;1:outside;1:outside;1:outside;1:outside;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "a link as the last component: J/out (-> outside) and J/self (-> the jail) are entries inside; J/self as a target is the jail"
if links; then
    chk fv.fm._jail "$J/out"; chk fv.fm._jail "$J/self"; chk fv.fm._jailD "$J/self"; chk fv.fm._jail "$J/self/f"
    want '0:;0:;0:;0:;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "a link inside pointing inside (J/in -> J/d): J/in/sub and J/in as a target allowed"
if links; then
    chk fv.fm._jail "$J/in/sub"; chk fv.fm._jailD "$J/in"; chk fv.fm._jail "$J/in"
    want '0:;0:;0:;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "the jail root: refused as a source (jailroot; J/, J/., J/d/.. are dots), allowed as a target (J, J/)"
chk fv.fm._jail "$J"; chk fv.fm._jail "$J/"; chk fv.fm._jail "$J/."; chk fv.fm._jail "$J/d/.."; chk fv.fm._jail "$J/d/sub/../.."; chk fv.fm._jailD "$J"; chk fv.fm._jailD "$J/"
want '1:jailroot;1:dots;1:dots;1:dots;1:dots;0:;0:;'

kt_test_start "a source whose folder is gone, a target that is no folder: notdir"
chk fv.fm._jail "$J/nope/x"; chk fv.fm._jailD "$J/nope"; chk fv.fm._jailD "$J/f"; chk fv.fm._jailD ''
want '1:notdir;1:notdir;1:notdir;1:notdir;'

kt_test_start "a bare name: from the current folder (in the jail: inside; in its parent: outside)"
cd -- "$J" || exit 1
chk fv.fm._jail f
cd -- "$TMP" || exit 1
chk fv.fm._jail f; chk fv.fm._jail j
want '0:;1:outside;1:jailroot;'

kt_test_start "the walk stops at the root ('/' -ef '/..'; a drive's root on the Windows runtimes): outside, not deep; '/..' there: path"
chk fv.fm._jailD /; chk fv.fm._jail /zz-no-such; chk fv.fm._jailD /..
if (( WIN )); then want '1:outside;1:outside;1:path;'; else want '1:outside;1:outside;1:outside;'; fi

kt_test_start "KFM_JAIL=/ (L1: the jail test before the root stop): '/', /usr, a top-level name inside; the walk of '/' to '/' is 0"
for v in / /usr; do KFM_JAIL=/ chk fv.fm._jailD "$v"; done
KFM_JAIL=/ chk fv.fm._jail /zz-no-such; tpath.isInside / /; GOT+="$?;"
if (( ! WIN )); then KFM_JAIL=/ chk fv.fm._jailD "$J/d"; KFM_JAIL=/ chk fv.fm._jail "$J/f"; GOT+='|'; else GOT+='0:;0:;|'; fi
want '0:;0:;0:;0;0:;0:;|'

kt_test_start "'//' is the root of the network on the Windows runtimes, not '/': KFM_JAIL=// holds none of /usr, '/', a file; KFM_JAIL=/ does not hold '//' (elsewhere '//' is '/')"
KFM_JAIL=// chk fv.fm._jailD /usr; KFM_JAIL=// chk fv.fm._jailD /; KFM_JAIL=/ chk fv.fm._jailD //; KFM_JAIL=// chk fv.fm._jailD //
KFM_JAIL=// dchk "$S/f"; KFM_JAIL=// dchk "$S/d"; KFM_JAIL='\\' chk fv.fm._jailD /usr; KFM_JAIL='\bin' chk fv.fm._jailD /usr
if (( WIN )); then want '1:outside;1:outside;1:outside;0:;outside|outside|1:outside;1:jail;'; else want '0:;0:;0:;0:;on|on|1:jail;1:jail;'; fi

kt_test_start "the step limit: a walk past it is refused (deep: 3 steps for 4 levels, 0); 4 steps reach the jail; a bad limit is the default (256)"
__TPATH_WALK_MAX=3 chk fv.fm._jailD "$J/d/sub/deeper"; __TPATH_WALK_MAX=0 chk fv.fm._jailD "$J"; __TPATH_WALK_MAX=4 chk fv.fm._jailD "$J/d/sub/deeper"
__TPATH_WALK_MAX='1+1' chk fv.fm._jailD "$J/d/sub/deeper"; __TPATH_WALK_MAX='' chk fv.fm._jailD "$J/d/sub/deeper"; __TPATH_WALK_MAX=3 chk fv.fm._jail "$J/d/sub/deeper/x"
want '1:deep;1:deep;0:;0:;0:;1:deep;'

kt_test_start "the limit 1: '/' is the root in one step"
if (( ! WIN )); then __TPATH_WALK_MAX=1 chk fv.fm._jailD /; __TPATH_WALK_MAX=2 chk fv.fm._jail /zz-no-such; else GOT+='1:outside;1:outside;'; fi
want '1:outside;1:outside;'

kt_test_start "KFM_JAIL unset: every path allowed, REPLY ''"
unset KFM_JAIL
chk fv.fm._jail "$TMP/o/f"; chk fv.fm._jailD /; chk fv.fm._jailD "$TMP/nope"; chk fv.fm._jail "$J"
export KFM_JAIL=$J
want '0:;0:;0:;0:;'

kt_test_start "KFM_JAIL set but empty, missing, relative, a file: every path refused (fail closed: jail)"
for v in '' "$TMP/nojail" j ./j "$J/f"; do KFM_JAIL=$v chk fv.fm._jail "$J/f"; KFM_JAIL=$v chk fv.fm._jailD "$J"; done
want '1:jail;1:jail;1:jail;1:jail;1:jail;1:jail;1:jail;1:jail;1:jail;1:jail;'

kt_test_start "KFM_JAIL with a trailing '/', and spelled with '..': the same jail"
KFM_JAIL=$J/ chk fv.fm._jail "$J/f"; KFM_JAIL=$J/ chk fv.fm._jail "$J"; KFM_JAIL=$J/d/.. chk fv.fm._jailD "$J/d"; KFM_JAIL=$J/d/.. chk fv.fm._jail "$TMP/o/f"
want '0:;1:jailroot;0:;1:outside;'

kt_test_start "KFM_JAIL through a link (J/in -> J/d): the folder it names (J/d/sub in, J/f out)"
if links; then
    KFM_JAIL=$J/in chk fv.fm._jail "$J/d/sub"; KFM_JAIL=$J/in chk fv.fm._jail "$J/f"; KFM_JAIL=$J/in chk fv.fm._jail "$J/d"
    want '0:;1:outside;1:jailroot;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "KFM_JAIL as a drive path (C:/…): absolute on the Windows runtimes, relative (refused) elsewhere"
if (( WIN )) && type -P cygpath >/dev/null; then
    m=$(cygpath -m "$J")
    KFM_JAIL=$m chk fv.fm._jailD "$J/d"; KFM_JAIL=$m chk fv.fm._jail "$TMP/o/f"; KFM_JAIL=${m:0:2}/ chk fv.fm._jailD "$J/d"
    want '0:;1:outside;0:;'
    kt_test_log "drive form: $m"
else
    KFM_JAIL=C:/ chk fv.fm._jailD "$J"
    want '1:jail;'
fi

kt_test_start "case: a path spelled in another case is the same place (-ef), where the file system folds"
if (( FOLD )); then
    chk fv.fm._jailD "$TMP/J/D/SUB"; chk fv.fm._jail "$TMP/J/F"; chk fv.fm._jail "$TMP/O/F"; chk fv.fm._jail "$TMP/J"; chk fv.fm._jailD "$TMP/J2"
    KFM_JAIL=$TMP/J chk fv.fm._jailD "$J/d"; KFM_JAIL=$TMP/J chk fv.fm._jail "$J"
    want '0:;0:;1:outside;1:jailroot;1:outside;0:;1:jailroot;'
else kt_test_pass "SKIP: ENV this file system does not fold case"; fi

kt_test_start "8.3 aliases (LONGFO~1): inside and outside resolve physically, where the volume has them"
if (( SN )); then
    chk fv.fm._jailD "$J/LONGFO~1"; chk fv.fm._jail "$J/LONGFO~1/x"; chk fv.fm._jail "$J/LONGFO~1"; chk fv.fm._jailD "$TMP/LONGOU~1"
    want '0:;0:;0:;1:outside;'
else kt_test_pass "SKIP: ENV no 8.3 names on this volume"; fi

kt_test_section "019: into itself (S6)"

kt_test_start "d into d, into d/sub, into d/sub/deeper (and with a trailing '/'): itself"
chk fv.fm._into "$S/d" "$S/d"; chk fv.fm._into "$S/d" "$S/d/sub"; chk fv.fm._into "$S/d" "$S/d/sub/deeper"; chk fv.fm._into "$S/d" "$S/d/sub/"
want '1:itself;1:itself;1:itself;1:itself;'

kt_test_start "d into a sibling, a file anywhere, a folder elsewhere: allowed"
chk fv.fm._into "$S/d" "$S/e"; chk fv.fm._into "$S/d" "$S/x"; chk fv.fm._into "$S/f" "$S/e"; chk fv.fm._into "$S/d/sub" "$S/e"; chk fv.fm._into "$S/e" "$S/d/sub"
want '0:;0:;0:;0:;0:;'

kt_test_start "the same file: the source's folder is the target (rc 2, same), also through '..'"
chk fv.fm._into "$S/d" "$S"; chk fv.fm._into "$S/f" "$S"; chk fv.fm._into "$S/d/sub" "$S/d"; chk fv.fm._into "$S/d" "$S/d/.."; chk fv.fm._into "$S/d" "$S/"
want '2:same;2:same;2:same;2:same;2:same;'

kt_test_start "links: into a link inside d pointing elsewhere (allowed); a link to d as the source (copied as a link: allowed)"
if links; then
    chk fv.fm._into "$S/d" "$S/d/lnk"; chk fv.fm._into "$S/ld" "$S/d/sub"; chk fv.fm._into "$S/ld" "$S/d"; chk fv.fm._into "$S/x/tod" "$S/d"
    want '0:;0:;0:;0:;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "a target reached through a link into d (x/tod -> d): refused (physical); x/tod/.. is d's folder (same)"
if links; then
    chk fv.fm._into "$S/d" "$S/x/tod/sub"; chk fv.fm._into "$S/d" "$S/x/tod"; chk fv.fm._into "$S/d" "$S/x/tod/.."; chk fv.fm._into "$S/d/sub" "$S/x/tod/sub/deeper"
    want '1:itself;1:itself;2:same;1:itself;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "dots (a source ending in '..', '.', '/'), notdir (a target that is a file or gone), deep (the limit 1)"
chk fv.fm._into "$S/d/.." "$S/e"; chk fv.fm._into "$S/." "$S/e"; chk fv.fm._into "$S/d/" "$S/e"; chk fv.fm._into "$S/d" "$S/f"; chk fv.fm._into "$S/f" "$S/nope"
__TPATH_WALK_MAX=1 chk fv.fm._into "$S/d" "$S/d/sub/deeper"
want '1:dots;1:dots;1:dots;1:notdir;1:notdir;1:deep;'

kt_test_start "case: a target (or a source) spelled in another case is still inside the source"
if (( FOLD )); then
    chk fv.fm._into "$S/d" "$TMP/S/D/SUB"; chk fv.fm._into "$S/D" "$S/d/sub/deeper"; chk fv.fm._into "$S/d" "$TMP/S"
    want '1:itself;1:itself;2:same;'
else kt_test_pass "SKIP: ENV this file system does not fold case"; fi
kt_test_start "8.3: 'Long Folder Name' into LONGFO~1/in, LONGFO~1 into 'Long Folder Name': itself"
if (( SN )); then
    chk fv.fm._into "$S/Long Folder Name" "$S/LONGFO~1/in"; chk fv.fm._into "$S/LONGFO~1" "$S/Long Folder Name"
    want '1:itself;1:itself;'
else kt_test_pass "SKIP: ENV no 8.3 names on this volume"; fi

kt_test_section "019: never a delete target (S7)"

fv.fm._load 0 "$TMP/k" >/dev/null
idx 0 sub; isub=$REPLY; idx 0 f; if_=$REPLY; idx 0 ls; ils=$REPLY; idx 0 up; iup=$REPLY

kt_test_start "'..' and an index that is no entry: kept"
chk fv.fm._keep 0 "${__FV_FM_UP[0]}"; chk fv.fm._keep 0 ''; chk fv.fm._keep 0 x; chk fv.fm._keep 0 999
want '0:keep;0:keep;0:keep;0:keep;'

kt_test_start "the panel's '..' row by its index (fv.fm._isUp: UP forged onto sub), whatever its name: kept"
sv=${__FV_FM_UP[0]}; __FV_FM_UP[0]=$isub
chk fv.fm._keep 0 "$isub"
__FV_FM_UP[0]=$sv
want '0:keep;'

kt_test_start "a folder and a file: S7 has nothing against them (rc 1, REPLY ''); a folder whose check cannot finish (the limit 0): kept"
chk fv.fm._keep 0 "$isub"; chk fv.fm._keep 0 "$if_"
__FV_FM_KK=('' ''); __TPATH_WALK_MAX=0 chk fv.fm._keep 0 "$isub"; __TPATH_WALK_MAX=0 chk fv.fm._keep 0 "$if_"
__FV_FM_KK=('' '')
want '1:;1:;0:keep;1:;'

kt_test_start "links (to a folder in the panel, to an ancestor): removed as links (S2), not kept"
if links; then
    chk fv.fm._keep 0 "$ils"; chk fv.fm._keep 0 "$iup"
    want '1:;1:;'
else kt_test_pass "$NOLINK"; fi

kt_test_start "names forged into the arrays (no listing has them): the panel's folder (../k), an ancestor, '.', '..': kept"
n=${#__FMFV_0_name[@]}
__FMFV_0_name+=('../k' "../../${TMP##*/}" . .. '../k/sub')
chk fv.fm._keep 0 "$n"; chk fv.fm._keep 0 "$((n + 1))"; chk fv.fm._keep 0 "$((n + 2))"; chk fv.fm._keep 0 "$((n + 3))"; chk fv.fm._keep 0 "$((n + 4))"
want '0:keep;0:keep;0:keep;0:keep;1:;'
fv.fm._load 0 "$TMP/k" >/dev/null

kt_test_start "the panel's S7 list (fv.fm._kc) follows its folder: k from k/sub is an ancestor (kept), from o it is not"
__FV_FM_UP[1]='' __FV_FM_D[1]=$TMP/k/sub __FMFV_1_name=('../../k'); chk fv.fm._keep 1 0
__FV_FM_D[1]=$TMP/o __FMFV_1_name=('../k'); chk fv.fm._keep 1 0
__FV_FM_D[1]=$TMP/k/sub __FMFV_1_name=('../../k'); chk fv.fm._keep 1 0
want '0:keep;1:;0:keep;'
fv.fm._load 1 "$TMP/k" >/dev/null

kt_test_start "the Windows runtimes: a drive's root (/c or /cygdrive/c, /proc/cygdrive/c) and a UNC share root (//host/share) kept; RESULT kept"
if (( WIN )) && type -P cygpath >/dev/null; then
    l=$(cygpath -m "$TMP") l=${l:0:1} l=${l,}
    if [[ /cygdrive/$l -ef /proc/cygdrive/$l ]]; then dp=/cygdrive; else dp=/; fi
    __FV_FM_UP[1]='' __FMFV_1_name=("$l")
    __FV_FM_D[1]=$dp; RESULT=zz; chk fv.fm._keep 1 0; r1=$RESULT
    __FV_FM_D[1]=/proc/cygdrive; chk fv.fm._keep 1 0
    __FV_FM_D[1]=//kfm-no-such-host.invalid __FMFV_1_name=(share); chk fv.fm._keep 1 0
    __FV_FM_D[1]=$TMP __FMFV_1_name=(k); RESULT=zz; chk fv.fm._keep 1 0; r2=$RESULT
    GOT+="$r1$r2"
    want '0:keep;0:keep;0:keep;1:;zzzz'
    kt_test_log "drive root: $dp + $l"
    fv.fm._load 1 "$TMP/k" >/dev/null
else
    kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"
fi

kt_test_section "019: the Windows runtimes' spellings (drive paths, '\\', mounts)"

WC=0
if (( WIN )) && type -P cygpath >/dev/null; then WC=1; fi
SKW="SKIP: ENV not a Windows runtime ($OSTYPE)"
if (( WC )); then
    m=$(cygpath -m "$TMP") w=$(cygpath -w "$TMP") R=$(cygpath -m /) R=${R%/}
    l=${m:0:1} l=${l,} rl=${R:0:1} rl=${rl,}
    if [[ /cygdrive/$l -ef /proc/cygdrive/$l ]]; then dps=/cygdrive; else dps=''; fi
    # SP: the test folder as the runtime takes it: POSIX, the cygdrive prefix
    # (either case of the letter), /proc/cygdrive, C:/, c:/, C:\ (M1)
    SP=("$TMP" "$dps/$l${m:2}" "$dps/${l^}${m:2}" "/proc/cygdrive/$l${m:2}" "$m" "$l${m:1}" "$w")
    # under A X — rc 0 when X (cygpath -m: the runtime's own answer) is the
    # folder A (C:/… form) or below it, case folded: the oracle for M2
    under() { local a x; a=${1,,} a=${a%/} x=$(cygpath -m "$2"); x=${x,,} x=${x%/}; [[ $x == "$a" || $x == "$a"/* ]]; }
    # ou A X — W += the jail's answer for X when A is the jail
    ou() { if under "$1" "$2"; then W+='0:;'; else W+='1:outside;'; fi; }
    kt_test_log "spellings: ${SP[*]:0:6} and the backslash form; runtime root $R; cygdrive prefix ${dps:-/}"
fi

kt_test_start "the jail through J/out (-> o) in every spelling of the path and of KFM_JAIL: refused (H1: a drive path's '..' is textual to the runtime)"
if (( WC )) && links; then
    W=''
    for P in "${SP[@]}"; do
        chk fv.fm._jail "$P/j/out/f"; chk fv.fm._jailD "$P/j/out/x"; chk fv.fm._jailD "$P/j/out"; chk fv.fm._jail "$P/j/d/sub"; chk fv.fm._jailD "$P/j/in"
        KFM_JAIL=$P/j chk fv.fm._jailD "$J/d"; KFM_JAIL=$P/j chk fv.fm._jail "$J/out/f"; KFM_JAIL=$P/j chk fv.fm._jail "$J"
        # (KFM_JAIL through the link and '..': physically the test folder, so o is inside)
        KFM_JAIL=$P/j/out/.. chk fv.fm._jailD "$TMP/o"; KFM_JAIL=$P/j/out/.. chk fv.fm._jailD "$J/d"
        W+='1:outside;1:outside;1:outside;0:;0:;0:;1:outside;1:jailroot;0:;0:;'
        # (S7: k/up -> the test folder; up/../<test folder>/k is the panel's folder physically, k/k textually)
        __FV_FM_UP[1]='' __FV_FM_D[1]=$P/k __FMFV_1_name=("up/../${TMP##*/}/k"); chk fv.fm._keep 1 0
        W+='0:keep;'
    done
    fv.fm._load 1 "$TMP/k" >/dev/null
    want "$W"
elif (( WC )); then kt_test_pass "$NOLINK"; else kt_test_pass "$SKW"; fi

kt_test_start "into itself through s/x/tod (-> s/d) in every spelling: refused (H1); a link to d as the source: allowed"
if (( WC )) && links; then
    W=''
    for P in "${SP[@]}"; do
        chk fv.fm._into "$P/s/d" "$P/s/x/tod/sub"; chk fv.fm._into "$S/d" "$P/s/x/tod"; chk fv.fm._into "$P/s/d" "$S/x/tod/sub"; chk fv.fm._into "$P/s/ld" "$S/d/sub"; chk fv.fm._into "$J" "$P/j/out/.."
        W+='1:itself;1:itself;1:itself;0:;2:same;'
    done
    want "$W"
elif (( WC )); then kt_test_pass "$NOLINK"; else kt_test_pass "$SKW"; fi

kt_test_start "'\\' is a separator (M1): the last component, the dots test, '..' and KFM_JAIL with '\\'"
if (( WC )); then
    chk fv.fm._jail "$w\\j\\d\\.."; chk fv.fm._jail "$J\\."; chk fv.fm._into "$w\\s\\d\\.." "$S/e"; chk fv.fm._jail "$w\\j"
    chk fv.fm._jail "$J\\f"; chk fv.fm._jail "$w\\j\\d\\sub"; chk fv.fm._jail "$w\\j\\d\\..\\..\\o\\f"; chk fv.fm._jailD "$w\\j\\d\\..\\..\\o"
    chk fv.fm._into "$w\\s\\d" "$w\\s\\d\\sub"; KFM_JAIL="$w\\j" chk fv.fm._jailD "$J/d"; KFM_JAIL="${w:0:2}\\" chk fv.fm._jailD "$J/d"
    want '1:dots;1:dots;1:dots;1:jailroot;0:;0:;1:outside;1:outside;1:itself;0:;0:;'
else kt_test_pass "$SKW"; fi

kt_test_start "a jail at the runtime's root (C:/…, '/', C:\\…) holds /usr, /usr/bin, '/', and /tmp only where it lies there; the test folder only where it lies there (M2)"
if (( WC )); then
    # (the table unread first: drive paths only, so the walk reads it for the drive roots)
    W='' GOT='' __TPATH_MOK='' __TPATH_DRV=()
    T=("$m/j" "$J" "/proc/cygdrive/$l${m:2}/j" "$w\\j" /usr /usr/bin /tmp / "$R")
    for v in "$R" / "$(cygpath -w "$R")"; do
        for P in "${T[@]}"; do KFM_JAIL=$v chk fv.fm._jailD "$P"; done
        for P in "$J" "$J" "$J" "$J" /usr /usr/bin /tmp / /; do ou "$R" "$P"; done
    done
    want "$W"
else kt_test_pass "$SKW"; fi

kt_test_start "a jail at a drive's root (C:/, C:\\, /c or /cygdrive/c, /proc/cygdrive/c) holds /usr, /tmp, '/' and the runtime's root (M2); the drive's root as a target is the jail"
if (( WC )); then
    W='' GOT=''
    T=("$J" /usr /tmp / "$R" "${R:0:2}/" "/proc/cygdrive/$rl")
    for v in "${R:0:2}/" "${R:0:2}\\" "$dps/$rl" "/proc/cygdrive/$rl"; do
        for P in "${T[@]}"; do KFM_JAIL=$v chk fv.fm._jailD "$P"; done
        for P in "$J" /usr /tmp / / / /; do ou "${R:0:2}/" "$P"; done
    done
    want "$W"
else kt_test_pass "$SKW"; fi

kt_test_start "into itself across a mount (M2): the parent of a mount's source and the mount point (/tmp on Git-bash, /bin, /usr/bin, /usr/lib)"
if (( WC )); then
    W='' n=0 ms=''
    for M in /tmp /bin /usr/bin /usr/lib; do
        [[ -d $M ]] || continue
        src=$(cygpath -m "$M") src=${src%/}
        if [ "${src,,}" = "${R,,}$M" ]; then continue; fi
        P=${src%/*} x=${src:0:1}
        # (the parent as a source in C:/ and /proc/cygdrive spellings — its POSIX one may be '/': dots —, as a target in C:/, POSIX, C:\)
        chk fv.fm._into "$P" "$M"; chk fv.fm._into "/proc/cygdrive/${x,}${P:2}" "$M"
        chk fv.fm._into "$M" "$P"; chk fv.fm._into "$M" "$(cygpath -u "$P")"; chk fv.fm._into "$M" "$(cygpath -w "$P")"
        W+='1:itself;1:itself;2:same;2:same;2:same;' n=$((n + 1)) ms+=" $M=$src"
    done
    if (( n )); then want "$W"; kt_test_log "mounts:$ms"; else kt_test_pass "SKIP: ENV no mount here whose source differs from the root's"; fi
else kt_test_pass "$SKW"; fi

kt_test_start "a mount that folds case (posix=0: /tmp on Git-bash) spelled in capitals is that mount: into itself refused (its source, the parent of that), outside a jail at '/'"
if (( WC )); then
    U=''
    # (from the table itself, not from what tpath made of it)
    while read -r a b x o _; do
        if [[ ,$o, == *,posix=0,* && $a != ?: && $b != *\\* && ${b^^} != "$b" && ${b^^} -ef $b ]]; then U=$b; fi
    done < /proc/mounts
    if [[ -n $U ]]; then
        src=$(cygpath -m "$U") src=${src%/} P=${src%/*}
        unset KFM_JAIL
        cchk 0 "${U^^}" "$src" "$P"; cchk 1 "${U^^}" "$P"; chk fv.fm._into "$src" "${U^^}"; chk fv.fm._into "$P" "${U^^}"
        W='itself,itself,|itself,|1:itself;1:itself;'
        f=$(mktemp "$U/n2.XXXXXX")
        KFM_JAIL=/ chk fv.fm._jailD "${U^^}"; KFM_JAIL=/ dchk "${U^^}/${f##*/}"; KFM_JAIL=$P dchk "${U^^}/${f##*/}"
        ou "$R" "$U"; if [[ ${W##*;1:} == 'outside;' ]]; then W+='outside|on|'; else W+='on|on|'; fi
        rm -f -- "$f"
        export KFM_JAIL=$J
        want "$W"
    else kt_test_pass "SKIP: ENV no mount here that folds case"; fi
else kt_test_pass "$SKW"; fi

kt_test_start "a drive that came after the drives were looked for: its root is never deleted nor moved, a jail at '/' does not hold it"
if (( WC )); then
    unset KFM_JAIL
    __TPATH_DRV=(/zz); dchk "$dps/$rl"
    __TPATH_DRV=(/zz); cchk 1 "$TMP/k" "$dps/$rl/."; cchk 1 "$TMP/k" "$dps/$rl"
    __FV_FM_UP[1]='' __FV_FM_D[1]=${dps:-/} __FMFV_1_name=("$rl") __FV_FM_KK=('' ''); __TPATH_DRV=(/zz); chk fv.fm._keep 1 0
    __TPATH_DRV=(/zz); KFM_JAIL=/ chk fv.fm._jailD "$dps/$rl/"
    # (another drive: the runtime's own is found above its `/` too)
    x=''
    for a in {a..z}; do if [[ $a != "$rl" && -d /proc/cygdrive/$a && -d $dps/$a ]]; then x=$a; fi; done
    if [[ -n $x ]]; then
        __TPATH_DRV=(/zz); dchk "$dps/$x"
        __TPATH_DRV=(/zz); cchk 1 "$TMP/k" "$dps/$x"
        __FMFV_1_name=("$x") __FV_FM_KK=('' ''); __TPATH_DRV=(/zz); chk fv.fm._keep 1 0
    else GOT+='keep|keep,|0:keep;'; fi
    # (the drive that holds the target, $TMP, is `itself`: the runtime's own or,
    # as on CI's Git-bash, another one)
    a=$(cygpath -m "$TMP/k") a=${a:0:1} a=${a,,}
    kt_test_log "another drive: ${x:-none}, the target on $a"
    W='keep|dots,|'; if [[ $a == "$rl" ]]; then W+='itself,|0:keep;'; else W+='keep,|0:keep;'; fi
    if [[ / -ef $dps/$rl/ ]]; then W+='0:;'; else W+='1:outside;'; fi
    if [[ -n $x && $a == "$x" ]]; then W+='keep|itself,|0:keep;'; else W+='keep|keep,|0:keep;'; fi
    export KFM_JAIL=$J
    want "$W"
    fv.fm._load 1 "$TMP/k" >/dev/null
else kt_test_pass "$SKW"; fi

kt_test_start "a Windows form (//?/C:/…) and '\\x': no source and no target (path); no such panel path comes from fv.fm._abs but the first"
if (( WC )); then
    KFM_JAIL=$J chk fv.fm._jail "//?/$m/j/f"; chk fv.fm._into "$S/d" "//?/$m/s/d/sub"; chk fv.fm._into "//./$m/s/d" "$S/e"; chk fv.fm._into "$S/d" "\\${w:3}\\s\\d"
    fv.fm._abs '\bin'; GOT+="$REPLY;"; fv.fm._abs '\\?\C:\w'; GOT+="$REPLY;"
    want "1:path;1:path;1:path;1:path;$PWD/\\bin;//?/C:/w;"
else kt_test_pass "$SKW"; fi

kt_test_start "the runtime's root from its parent panel (/c/… or /cygdrive/c/…, C:/…, C:\\…, /proc/cygdrive/c/…): kept (M2)"
if (( WC )); then
    Rp=${R%/*} Rb=${R##*/}
    for D in "$(cygpath -u "$Rp/")" "$Rp" "$(cygpath -w "$Rp/")" "/proc/cygdrive/$rl${Rp:2}"; do
        __FV_FM_UP[1]='' __FV_FM_D[1]=$D __FMFV_1_name=("$Rb"); chk fv.fm._keep 1 0
    done
    want '0:keep;0:keep;0:keep;0:keep;'
    fv.fm._load 1 "$TMP/k" >/dev/null
else kt_test_pass "$SKW"; fi

kt_test_start "the table unreadable: a POSIX path cannot be placed (the jail refuses: jail / path; into: path; S7 keeps); drive paths still checked"
if (( WC )); then
    __TPATH_MTAB=$TMP/no-such-mtab __TPATH_MOK='' __FV_FM_KK=('' '')
    KFM_JAIL=$J chk fv.fm._jailD "$J/d"; KFM_JAIL=$m/j chk fv.fm._jailD "$m/j/d"; KFM_JAIL=$m/j chk fv.fm._jailD "$J/d"; KFM_JAIL=$m/j chk fv.fm._jail "$m/o/f"
    chk fv.fm._into "$S/d" "$S/e"; chk fv.fm._into "$m/s/d" "$m/s/d/sub"
    __FV_FM_UP[1]='' __FV_FM_D[1]=$TMP/k __FMFV_1_name=(sub); chk fv.fm._keep 1 0
    __FV_FM_D[1]=$m/k; chk fv.fm._keep 1 0
    GOT+="$__TPATH_MOK|$(( ${#__TPATH_DRV[@]} > 0 ))"
    want "1:jail;0:;1:path;1:outside;1:path;1:itself;0:keep;1:;0|1"
    __TPATH_MTAB=/proc/mounts __TPATH_MOK='' __FV_FM_KK=('' '')
    fv.fm._load 1 "$TMP/k" >/dev/null
else kt_test_pass "$SKW"; fi

kt_test_section "019: what tpath cannot tell is refused; the caller's RESULT"

fv.fm._load 0 "$TMP/k" >/dev/null
idx 0 sub; isub=$REPLY
# seam NAME BODY - tpath.NAME replaced by BODY, the real one as real_NAME; unseam NAME - back
seam() { eval "real_$1() $(declare -f "tpath.$1" | sed 1d)"; eval "tpath.$1() { $2; }"; }
unseam() { eval "tpath.$1() $(declare -f "real_$1" | sed 1d)"; unset -f "real_$1"; }

kt_test_start "tpath.isInside answering 3 (not known; a seam), with each reason and with none, or 2: the jail refuses, into itself refuses"
seam isInside 'RESULT=$SR; return "$SC"'
W=''
for SC in 3 2; do
    for SR in path notdir deep ''; do
        chk fv.fm._jail "$J/d"; chk fv.fm._jailD "$J/d"; chk fv.fm._into "$S/d" "$S/e"
        w=${SR:-notdir}; if (( SC == 2 )); then w=notdir; fi
        W+="1:$w;1:$w;1:$w;"
    done
done
unseam isInside
chk fv.fm._jailD "$J/d"
want "${W}0:;"

kt_test_start "tpath.physicalAncestors not reaching the root (3), tpath.driveRoots and tpath.isRoot failing (2; seams): every folder is kept"
seam physicalAncestors 'real_physicalAncestors "$@"; RESULT=deep; return 3'
__FV_FM_KK=('' ''); chk fv.fm._keep 0 "$isub"; chk fv.fm._keep 0 "$isub"
unseam physicalAncestors
seam driveRoots 'RESULT=""; return 2'
__FV_FM_KK=('' ''); chk fv.fm._keep 0 "$isub"
unseam driveRoots
seam isRoot 'RESULT=""; return 2'
__FV_FM_KK=('' ''); chk fv.fm._keep 0 "$isub"
unseam isRoot
__FV_FM_KK=('' ''); chk fv.fm._keep 0 "$isub"
want '0:keep;0:keep;0:keep;0:keep;1:;'

kt_test_start "the merge check of a move: S/m/m, a folder to merge into T/m, goes on; tpath.isInside not knowing (3) or failing (2; seams): holds; a T/m that holds it: holds"
unset KFM_JAIL
mkdir -p "$TMP/mg/s/m" "$TMP/mg/t/m/m"
cchk 1 "$TMP/mg/t" "$TMP/mg/s/m"; cchk 1 "$TMP/mg/t" "$TMP/mg/t/m/m"
seam isInside 'RESULT=deep; return "$SC"'
for SC in 3 2; do cchk 1 "$TMP/mg/t" "$TMP/mg/s/m"; done
cchk 0 "$TMP/mg/t" "$TMP/mg/s/m"
unseam isInside
export KFM_JAIL=$J
want 'on,|holds,|holds,|holds,|on,|'

kt_test_start "the drives are looked for once per check, however many folders the items are in; a look that failed keeps every folder; none for files or a copy"
unset KFM_JAIL
mkdir -p "$TMP"/dr/{a,b,c}/x "$TMP/dr/t"; : > "$TMP/dr/a/f"
seam driveRoots 'printf "look,"; real_driveRoots "$@"'
cchk 1 "$TMP/dr/t" "$TMP"/dr/{a,b,c}/x; cchk 0 "$TMP/dr/t" "$TMP"/dr/{a,b,c}/x; dchk "$TMP/dr/a/x"; dchk "$TMP/dr/a/f"
GOT+=$(
    fv.fm._delWhy() { REPLY=$1; }
    fv.fm.errAdd() { printf '%s,' "$2"; }
    __fvmd_it=("$TMP"/dr/{a,b,c}/x) __fvmd_kd=() __fvmd_ok=(0 1 2) __fvmd_ref=''; declare -A __fvmd_rf=()
    fv.fm._delChk; printf '%s' "${#__fvmd_ok[@]}"
)'|'
unseam driveRoots
seam driveRoots 'RESULT=""; return 2'
cchk 1 "$TMP/dr/t" "$TMP/dr/a/x" "$TMP/dr/a/f"; dchk "$TMP/dr/a/x"; dchk "$TMP/dr/a/f"
unseam driveRoots
export KFM_JAIL=$J
want 'look,on,on,on,|on,on,on,|look,on|on|look,3|keep,on,|keep|on|'

kt_test_start "an empty path: dots for a source, notdir for a folder; no folder in the panel: kept"
chk fv.fm._jail ''; chk fv.fm._jailD ''; chk fv.fm._into '' "$S/e"; chk fv.fm._into "$S/d" ''; chk fv.fm._into '' ''
declare -A __fvm_jd=(); __fvm_j=$J; chk fv.fm._jailc ''; unset __fvm_jd __fvm_j
sv=${__FV_FM_D[0]}; __FV_FM_D[0]='' __FV_FM_KK=('' '') __FV_FM_KR[0]=0; r=0; fv.fm._kc 0 || r=$?; GOT+="$r"; __FV_FM_D[0]=$sv __FV_FM_KK=('' '')
want '1:dots;1:notdir;1:dots;1:notdir;1:dots;0:dots;1'

kt_test_start "each check leaves the caller's RESULT, and prints nothing in a subshell (where getRuntimePath and getPhysicalPath print)"
# seen: every check, with a yes and with a no
seen() {
    local -A __fvm_jd=() __fvmc_sh=()
    local __fvm_j=$J __fvmc_fd=9 __fvm_ds=0 REPLY='' x
    local -a __fvm_dr=() __fvm_m=('1 2 3 4 /zz/mount x')
    local r0
    for x in "$J/d" "$TMP/o"; do fv.fm._jail "$x"; fv.fm._jailD "$x"; fv.fm._jailc "$x"; fv.fm._into "$S/d" "$x"; fv.fm._into "$x" "$S/e"; fv.fm._mvMnt "$x"; done
    fv.fm._jailOk; fv.fm._into "$S/d" "$S/d/sub"
    __FV_FM_KK=('' ''); fv.fm._kc 0; fv.fm._kc 0; fv.fm._keep 0 "$isub"; fv.fm._keep 0 "${__FV_FM_UP[0]}"
    fv.fm._mvChk "$J/d"; for x in "${__fvmc_sh[@]}"; do exec {x}<&-; done
    # (tjob.hold answers in RESULT: what the checks have left there is put back)
    r0=$RESULT; tjob.hold "$J/d"; x=$RESULT RESULT=$r0; tjob.held "$J/d" "$x"; tjob.held "$J" "$x"; tjob.heldPath "$J/d" "$__TJ_FDP/$x"; exec {x}<&-
    # (the fd that names no folder: the kept physical path)
    local __TJ_FDP=$TMP/nofd __TJ_FD=''
    r0=$RESULT; tjob.hold "$J/d"; x=$RESULT RESULT=$r0; tjob.held "$J/d" "$x"; tjob.held "$J" "$x"; exec {x}<&-; unset "__TJ_HP[$x]"
}
RESULT=mine; seen > "$TMP/seen.out"; r1=$RESULT
out=$(seen; printf .)
if [[ $r1 == mine && ! -s $TMP/seen.out && $out == . ]]; then kt_test_pass ok; else kt_test_fail "RESULT [$r1] out [$(< "$TMP/seen.out")] [$out]"; fi
__FV_FM_KK=('' '')

kt_test_section "019: the fixtures"
kt_test_start "the links were made (kind: ${LKIND:-none}), nothing outside the jail changed"
kt_test_log "links:$LKS${NOL:+ (not made:$NOL)}; fold $FOLD; 8.3 $SN"
kt_test_pass "${LKIND:-SKIP: ENV no links here}"
fmt_assert_untouched "$TMP/canary"

kt_test_log "019_Paths.sh completed"
