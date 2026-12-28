#!/usr/bin/env bash
# 026_Move.sh - move and rename where a rename does it (stage 20; PLAN §6.2 S7,
# §6.4, §6.5), with the unit loaded in this shell (mutants.sh reaches every
# assertion), on fm_copylib.sh's fixtures, fake tools and seams (fmc_mv: J/s,
# J/t, KFM_JAIL = J, the canary outside checked last). After every move `safe`:
# each file content the source had before is whole in s or in t, no `.kfm-*`
# is left, the job is closed.
#   * no copy: with a cp that only fails files, folders, links, odd names go
#     (the same inodes), a batch a folder; into a new name, in the same folder too;
#   * a merge walks down, POLICY as the copy's; the folders it emptied go, a
#     skipped file stays with the folders above it; the questions;
#   * a new name that is a link to a folder: the link is replaced, never gone
#     through, whatever the mv takes; a folder that comes under it meanwhile;
#   * refused: a root, the jail, itself, onto itself, a hard link of it, a name
#     used twice, T/m/m into T, a folder that is not writable; a bad call: rc 2;
#   * late: a name that appeared, a target changed; the source folder swapped for a
#     link before the finish, a folder in it too: nothing elsewhere goes;
#   * a cut mv that copies: never counted as moved; a full stop by cancel; Retry;
#   * the route: one device, two answers of the probe, a device not known, an overlay,
#     mount points;
#   * only the case of a name (where the folder folds it), prog.exe to prog, cut
#     halfway: put back;
#   * kfm: F6, Shift+F6, the key bar, the focus after a rename, the refusals, a
#     panel whose folder went.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
fmc_mv

LATE='appeared in the target during the move' CHANGED='changed in the target during the move'
# mvlog — MVL the fake mv's calls (after fbon), a line each
mvlog() { local a l=''; local -a w=(); MVL=(); mapfile -d '' -t w < "$FB/mv.log" 2>/dev/null; for a in ${w[@]+"${w[@]}"}; do if [[ $a == @@ ]]; then if [[ -n $l ]]; then MVL+=("$l"); fi; l=' '; else l+="$a "; fi; done; if [[ -n $l ]]; then MVL+=("$l"); fi; }

kt_test_section "026: no copy"
fx f:a=A x:run=R d:e f:d/x=DX f:d/s/y=DSY f:d/s/z=DSZ f:.dot=DOT
fmt_oddnames "$S/odd" 2>/dev/null
if (( LNK )); then lnk a "$S/lk"; lnk ../a "$S/d/lk"; fi
fmt_manifest "$S" SB
ln -- "$S/a" "$TMP/a.id" 2>/dev/null
all; fbon none; mov; fboff; mvlog
ok "files, folders, links, odd names: moved with no copy, the same inodes; nothing left" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && ${EE[0]} == "Moved ${#IT[@]}" && ! -e $FB/cp.log ]] && same && fmt__ls "$S" && [[ ${#FMT__HAVE[@]} == 0 ]] && [[ ! -e $TMP/a.id || $T/a -ef $TMP/a.id ]] && safe' "$WHY $FMT_DIFF"
ok "… one mv -n for them all" '[[ ${#MVL[@]} -ge 1 && ${MVL[-1]} == " -n "*" ./ " && ${MVL[-1]} == *"/a "* ]] && n=0 && for x in "${MVL[@]}"; do if [[ $x == *" ./ " ]]; then n=$(( n + 1 )); fi; done && [[ $n == 1 ]]' "${MVL[*]}"
rm -f -- "$TMP/a.id"
fx f:a=A f:d/x=DX; fxt f:b=B; IT=("$S/a"); mov '' new; IT=("$S/d"); mov '' nd
ok "one item to a new name" '[[ ${#EP[@]} == 0 ]] && tis b new nd && cont "$T/new" A && cont "$T/nd/x" DX && gone a d && safe' "$WHY"
IT=("$T/new"); mov '' newer; IT=("$T/nd"); mov '' ne
ok "… in the same folder: a rename" '[[ ${#EP[@]} == 0 && ${RTS[0]} == s ]] && tis b newer ne && safe' "$WHY"
IT=("$T/newer"); mov all b
ok "… over a file there, told so" '[[ ${#EP[@]} == 0 ]] && tis b ne && cont "$T/b" A && safe B' "$WHY"

# (its flags for a new name asked again; then an mv that has none)
VIA() { mkdir "$J/else"; printf OTHER > "$J/else/a"; lnk "$J/else" "$T/lk"; }
if (( LNK )); then
    W1=0; for x in -T -h; do fx f:a=A; VIA; if mv -f "$x" -- "$S/a" "$T/lk" 2>/dev/null && [[ -f $T/lk && ! -L $T/lk ]]; then W1=1; fi; done
    fx f:a=A; VIA; IT=("$S/a"); __FV_FM_MVT=''; mov all lk; T1=$__FV_FM_MVT L1=$__FV_FM_MVL r1=${RTS[*]}
    ok "a new name that is a link to a folder: the link itself replaced" '[[ ${#EP[@]} == 0 && ! -L $T/lk && $r1$L1 == @(s1|c0) && $L1 == "$W1" ]] && cont "$T/lk" A && cont "$J/else/a" OTHER && gone a && safe' "$WHY $r1 $T1 $L1"
    fx f:a=A; VIA; IT=("$S/a"); __FV_FM_MVT=none __FV_FM_MVL=0; mov all lk; r1=${RTS[*]}
    ok "… by an mv that would go through it: a copy" '[[ ${#EP[@]} == 0 && ! -L $T/lk && $r1 == c ]] && cont "$T/lk" A && cont "$J/else/a" OTHER && gone a && safe' "$WHY $r1"
    fx f:a=A; IT=("$S/a"); BFIN='VIA; rm -f -- "$J/else/a"'; mov all lk; r1="${RTS[*]} ${EM[0]-}"; if ! no "$J/else/a"; then r1+=' THROUGH'; fi
    rm -rf -- "$T/lk" "$J/else"; fxt f:lk=old; BFIN='rm -f -- "$T/lk"; VIA'; mov all lk; __FV_FM_MVT=$T1 __FV_FM_MVL=$L1
    ok "… a link that came after it chose, for a free name and for a file: nothing run" '[[ $r1 == "s $LATE" && ${RTS[*]} == s && ${#EP[@]} == 1 && -L $T/lk ]] && em "$S/a" "$CHANGED" && cont "$S/a" A && cont "$J/else/a" OTHER && safe old' "$WHY $r1"
else T1=$__FV_FM_MVT L1=$__FV_FM_MVL; skip "a new name that is a link" "no links here"; fi
r1=''
for x in "$T1" none; do
    fx f:a=A; IT=("$S/a"); fbon x; BFIN='printf "mkdir %q" "$T/new" > "$FB/mvpre"'; __FV_FM_MVT=$x; mov '' new; fboff
    if em "$S/a" && safe; then if cont "$S/a" A && no "$T/new/a"; then r1+=1; elif cont "$T/new/a" A && em "$S/a" "it is new/a in the target now"; then r1+=2; else r1+=0; fi; else r1+="$WHY"; fi
done
__FV_FM_MVT=$T1
ok "a folder that comes under the new name right before mv: listed, where it is named" '[[ $r1 == 12 || ( $T1 != -T && $r1 == 22 ) ]]' "$r1 $T1 ${EM[*]-}"

fx f:d/d/d/k=K; IT=("$S/d"); r1=''
mov '' new; if [[ ${#EP[@]} == 0 ]] && cont "$T/new/d/d/k" K && gone d && safe; then r1+=1; else r1+="[$WHY]"; fi
fx f:d/d/d/k=K; fbon x; BFIN='printf "mkdir %q" "$T/new" > "$FB/mvpre"'; __FV_FM_MVT=none; mov '' new; __FV_FM_MVT=$T1; fboff
if em "$S/d" "it is new/d in the target now" && cont "$T/new/d/d/d/k" K && safe; then r1+=1; else r1+="[$WHY]"; fi
ok "a folder that holds a folder of its own name: a new name for it is no such case, and is told where it is one" '[[ $r1 == 11 ]]' "$r1"

kt_test_section "026: merge"
fm1() { fx f:a=nA f:m/x=nX f:m/y=nY f:m/sub/x=nSX f:m/sub/deep/n=nN f:m/em/e=nE d:m/void; fxt f:a=oA f:m/x=oX f:m/z=oZ f:m/sub/x=oSX f:m/sub/k=oK d:m/em; all; }
fm1; fbon none; mov all; fboff
ok "all: replaced and added, T's own stay; every emptied folder of the source gone" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && ! -e $FB/cp.log ]] && cont "$T/a" nA && cont "$T/m/x" nX && cont "$T/m/y" nY && cont "$T/m/z" oZ && cont "$T/m/sub/x" nSX && cont "$T/m/sub/k" oK && cont "$T/m/sub/deep/n" nN && cont "$T/m/em/e" nE && [[ -d $T/m/void ]] && gone a m && safe oA oX oSX' "$WHY"
fm1; mov skip
ok "skip: the skipped files stay in the source with the folders above them, no error; the rest moved" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && ${EE[0]} == "Moved 1" ]] && cont "$S/a" nA && cont "$S/m/x" nX && cont "$S/m/sub/x" nSX && gone m/y m/sub/deep m/em m/void && cont "$T/m/y" nY && cont "$T/m/sub/x" oSX && safe' "$WHY ${EE[*]-}"
fm1; mov
ok "nobody to ask: listed, the conflicting files stay, the rest moved" '[[ ${#EP[@]} == 2 ]] && em "$S/a" exists && em "$S/m" "moved without 2 entries: " && ! em "$S/m" "source kept" && cont "$S/m/x" nX && cont "$T/m/x" oX && gone m/y && safe' "$WHY"
fm1; asks 4 1 2 5
ok "the question, Cancel at the third: nothing moved, all of it listed, no error box" '[[ $RC == 1 && ${#EE[@]} == 0 && ${#ASK[@]} == 4 && ${ASK[1]} == *"To move: 2 bytes"* && ${#EP[@]} == 2 ]] && em "$S/a" "not moved (cancelled)" && was && wass && safe' "$WHY ${ASK[*]-}"
fm1; asks 4 2 1 2
ok "each: skip, overwrite, skip" '[[ ${#EP[@]} == 0 ]] && cont "$S/a" nA && cont "$T/a" oA && if cont "$T/m/x" nX; then cont "$S/m/sub/x" nSX && gone m/x; else cont "$T/m/sub/x" nSX && cont "$S/m/x" nX && gone m/sub; fi && safe oX oSX' "$WHY"
fx f:m/a=N1 f:f=N2 d:g f:g/i=N3; fxt f:m/a/keep=O1 d:f f:g=O3; all; mov all
ok "a file and a folder of one name: refused both ways, in a merge too; no folder of T is touched" \
    '[[ ${#EP[@]} == 3 ]] && em "$S/f" "a folder of that name" && em "$S/g" "not a folder" && em "$S/m" "moved without 1 entry: a (the target has a folder" && was && wass && safe' "$WHY"
fx f:m/x=nX f:m/y=nY; fxt d:m; IT=("$S/m"); BFIN='printf late > "$S/m/new"'; mov
ok "a file that comes into the source folder meanwhile goes too or stays, never lost" '[[ -e $S/m/new || -e $T/m/new ]] && cont "$T/m/x" nX && safe' "$WHY"

kt_test_section "026: refused"
fx f:a=A f:d/in/x=X f:o/a=OA; ln -- "$S/a" "$S/hl" 2>/dev/null; fmt_manifest "$S" SB
IT=("$S/a" "$S/d"); ENG0=$ENG; snap; cpy IT "$S"
ok "onto itself, twice the same" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "a move onto itself" && em "$S/d" "onto itself" && wass && safe' "$WHY"
IT=("$S/d"); snap; cpy IT "$S/d/in"; r1=${EM[0]-}; cpy IT "$S/d"
ok "a folder into itself, or a folder in it" '[[ $r1 == *"moved into itself" ]] && em "$S/d" "moved into itself" && wass && safe' "$WHY $r1"
IT=("$S/.." "$S/a/" "$S/nothing" a); mov; n=${#EP[@]}; IT=("$J"); mov
ok "the jail, .., a path with a / at its end, nothing there, a relative path" '[[ $RC == 0 && $n == 4 && ${#EP[@]} == 1 ]] && wass && safe' "$WHY $n"
# (__fvm_dr, __fvm_ds: fv.fm._cpChk's look for the drives)
r=''; declare -A __fvmc_sh=(); __fvmc_fd=9 __fvm_ds=0 __fvm_dr=()
for x in / /usr; do fv.fm._mvChk "$x"; r+="$REPLY "; done
for x in "${__fvmc_sh[@]}"; do exec {x}<&-; done
mkdir -p "$J/h"; __fvm_dr=("$J/h/."); declare -A __fvmc_sh=(); __fvmc_fd=9; fv.fm._mvChk "$J/h"; r+=$REPLY; __fvm_dr=()
ok "a root is never moved, whatever the jail, by another name of it neither" '[[ $r == "keep "*" keep" ]]' "$r"
mkdir "$J"/h/{0..64}; for (( i = 0; i < 65; i++ )); do fv.fm._mvChk "$J/h/$i/x"; r1=$REPLY; done
IT=("$J/h/64/x" "$J/h/3/y"); __fvmc_so=1; fv.fm.moveItems IT "$T" '' '' bad; unset __fvmc_so; r1+=" ${#__fvmc_sh[@]}"; fv.fm._mvChk "$J/h/64/x"; r1+=" $REPLY"; fv.fm._mvDrop; unset __fvmc_fd __fvmc_sh __fvm_ds __fvm_dr
ok "64 source folders held at most; a Retry lets go those it does not need" '[[ $r1 == "nohold 1 " ]]' "$r1"
if [[ -e $S/hl && $S/hl -ef $S/a ]]; then
    IT=("$S/a"); snap; cpy IT "$S" hl; r1=${EM[0]-}; cpy IT "$S" hl '' all
    ok "two names of one file (hard links), one to the other: refused, both there" '[[ $r1 == *"onto itself"* && ${EM[0]-} == *"onto itself"* ]] && cont "$S/a" A && cont "$S/hl" A && wass && safe' "$WHY $r1"
fi
IT=("$S/a" "$S/o/a"); mov
ok "two items of one name: the first goes, the second stays" '[[ ${#EP[@]} == 1 ]] && em "$S/o/a" "another item has the same name" && cont "$T/a" A && cont "$S/o/a" OA && safe' "$WHY"
fx f:q=Q; fxt f:m/m/m/x=INNER f:m/m/y=MY f:m/y=TY; IT=("$T/m/m"); mov all
ok "T/m/m into T, where T/m is: refused, not merged into its own parent" '[[ ${#EP[@]} == 1 ]] && em "$T/m/m" "holds it" && was && safe' "$WHY"
if (( MODES )); then
    fx f:ro/a=A f:m/x=X f:m/l/y=Y f:w/f=F; chmod 0555 "$S/ro" "$S/m/l" "$S/w"; fxt f:m/l/z=Z; IT=("$S/ro/a" "$S/m" "$S/w"); mov
    mode "$T/w"; m=$REPLY; mode "$S/m/l"
    ok "a folder that is not writable: nothing is taken out of it, its mode stays; the rest goes, a 0555 folder whole" \
        '[[ ${#EP[@]} == 2 && $m == dr-xr-xr-x && $REPLY == dr-xr-xr-x ]] && em "$S/ro/a" "not moved: its folder is not writable" && em "$S/m" "l (not moved: its folder is not writable)" && cont "$T/m/x" X && cont "$S/m/l/y" Y && cont "$T/w/f" F && gone w && safe' "$WHY $m $REPLY"
    fx f:w/f=F; chmod 0555 "$S/w"; all; DONE=''; eval "t_cb_$(declare -f fv.fm._cfB)"
    fv.fm._cfB() { if [[ -z $DONE ]]; then DONE=1; mode "$S/w"; m=$REPLY; mv -- "$T" "$T-old"; mkdir -- "$T"; fi; t_cb_fv.fm._cfB "$@"; }
    mov; unset -f fv.fm._cfB; eval "$(declare -f t_cb_fv.fm._cfB | sed '1s/t_cb_//')"; mode "$S/w"
    ok "… the target folder replaced in the finish: not moved, its mode as it was" '[[ ${#EP[@]} == 1 && $m == drwx* && $REPLY == dr-xr-xr-x ]] && cont "$S/w/f" F && tis && safe' "$WHY $m $REPLY"
else skip "a folder that is not writable" "no modes here"; fi
fx f:a=A f:d/x=1; IT=("$S/a" "$S/a/b"); r=''; for x in '"$T" b/c' '"$T" ..' '"$T" "" "" bad' '"$T"'; do RC=0; eval "fv.fm.moveItems IT $x" || RC=$?; r+=$RC; done; IT=(); fv.fm.moveItems IT "$T" || r+=$?
ok "a bad call: rc 2, nothing run" '[[ $r == 22222 ]] && wass && clean' "$r"

kt_test_section "026: what changes meanwhile"
fx f:a=nA f:b=nB f:m/x=nX; fxt f:b=oB f:m/x=oX; all; printf '%s\n' "$T/a" > "$FB/mvmode"; BFIN='printf CHG > "$T/b"'; fbon x; mov all; fboff
ok "a name that appears right before mv, a target written after the question: both stay, so do their sources" \
    '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$LATE" && em "$S/b" "$CHANGED" && cont "$T/a" theirs && cont "$S/a" nA && cont "$T/b" CHG && cont "$S/b" nB && cont "$T/m/x" nX && gone m && safe oB oX' "$WHY"
if [[ $OSTYPE == linux* ]]; then
    fx f:p/a=A; IT=("$S/p/a"); fbon x; BFIN='printf "%s -- %q %q; mkdir %q; printf OTHER > %q" "$REALMV" "$S/p" "$J/kept" "$S/p" "$S/p/a" > "$FB/mvpre"'; mov; fboff
    ok "the source folder replaced right before mv: the file asked for goes, not the one of its name (Linux)" 'cont "$T/a" A && cont "$S/p/a" OTHER && no "$J/kept/a"' "$WHY"
fi
if (( LNK )); then
    fx f:p/a=A f:p/m/x=X f:p/m/s/y=Y; mkdir -p "$J/other/m/s"; printf O1 > "$J/other/a"; printf O2 > "$J/other/m/x"; printf O3 > "$J/other/m/s/y"; fmt_manifest "$J/other" OB
    fxt d:m/s; IT=("$S/p/a" "$S/p/m")
    relnkc "$J/other" "$S/p"; BFIN="mv -- \"\$S/p\" \"\$J/kept\"; $REPLY"; mov
    ok "the source folder swapped for a link before the finish: nothing of what it names goes" '[[ ${#EP[@]} == 2 ]] && fmt_tree_diff "$J/other" OB && was && cont "$J/kept/a" A && cont "$J/kept/m/s/y" Y' "$WHY $FMT_DIFF"
    fx f:p/m/x=X f:p/m/s/y=Y; mkdir -p "$J/other"; printf O3 > "$J/other/y"; fxt d:m/s; IT=("$S/p/m")
    relnkc "$J/other" "$S/p/m/s"
    DONE=''
    eval "t_cb_$(declare -f fv.fm._cfB)"
    fv.fm._cfB() { if [[ -z $DONE ]]; then DONE=1; mv -- "$S/p/m/s" "$J/kept"; relnkc "$J/other" "$S/p/m/s"; eval "$REPLY"; fi; t_cb_fv.fm._cfB "$@"; }
    mov
    unset -f fv.fm._cfB; eval "$(declare -f t_cb_fv.fm._cfB | sed '1s/t_cb_//')"
    ok "… a folder in it: no operand through a link" '[[ ${#EP[@]} == 1 ]] && em "$S/p/m" y && cont "$J/other/y" O3 && cont "$J/kept/y" Y && no "$T/m/s/y" && cont "$T/m/x" X' "$WHY"
else skip "swapped for a link" "no links here"; fi
fx f:a=A f:b=B f:c=C; IT=("$S/a" "$S/b" "$S/c"); hold mv 2; mov; TICK=''; fboff
ok "cancel in the finish: what is moved is moved, the rest whole in the source and listed" '[[ $RC == 3 && ${#EP[@]} == 1 ]] && em "$S/c" "not moved (cancelled)" && cont "$T/a" A && cont "$T/b" B && gone a b && cont "$S/c" C && safe' "$WHY"
fx f:m/a=A f:m/b=B f:m/c=C; fxt d:m; IT=("$S/m"); hold mv 1; mov; TICK=''; fboff
ok "… in a merge: moved in part, the source keeps the rest" '[[ $RC == 3 && ${#EP[@]} == 1 ]] && em "$S/m" "moved in part (cancelled)" && safe' "$WHY"
fx f:a=A; all; BSCAN='TICK="fv.fm._jcancel"'; mov; TICK=''
ok "cancel in the scan: nothing" '[[ $RC == 1 ]] && em "$S/a" "not moved (cancelled)" && wass && safe' "$WHY"

# (an mv that finds two file systems: copies, half of it, and is cut)
cutmv() { mkdir -p "$TMP/cut"; { printf '#!%s\nREAL=%q\n' "$BASH" "$REALMV"; cat <<'EOF'
for a; do if [[ $a == --no-copy || $a == -T ]]; then exit 1; fi; done
i=() dd=0; for a; do if (( dd )); then i+=("$a"); elif [[ $a == -- ]]; then dd=1; fi; done
if [[ ${i[1]} != ./ && ${i[1]} != ./new ]]; then exec "$REAL" "$@"; fi
d=${i[1]}; if [[ $d == ./ ]]; then d=./${i[0]##*/}; fi
rm -f -- "$d"; printf cut > "$d"; printf "mv: error writing '%s': No space left on device\n" "$d" >&2; exit 1
EOF
} > "$TMP/cut/mv"; chmod +x "$TMP/cut/mv"; PATH=$TMP/cut:$PATH0; hash -r; M0=$__FV_FM_MVN M1=$__FV_FM_MVT; __FV_FM_MVN='' __FV_FM_MVT=''; }
# (an mv that takes --no-copy: is it asked for, for every entry?)
mkdir -p "$TMP/nc"; { printf '#!%s\nREAL=%q L=%q\n' "$BASH" "$REALMV" "$TMP/nc/log"; cat <<'EOF'
a=() n=0; for x; do if [[ $x == --no-copy ]]; then n=1; else a+=("$x"); fi; done
if [[ $* != */.kfm-mv-* && $* != */m-* ]]; then printf '%s\n' "$n" >> "$L"; fi
exec "$REAL" "${a[@]}"
EOF
} > "$TMP/nc/mv"; chmod +x "$TMP/nc/mv"
fx f:a=A f:m/x=X f:b=nB; fxt d:m f:b=oB; all; M0=$__FV_FM_MVN; __FV_FM_MVN=''; PATH=$TMP/nc:$PATH0; hash -r; mov all; fboff; r1=$__FV_FM_MVN; __FV_FM_MVN=$M0; r=$(sort -u "$TMP/nc/log")
ok "an mv that takes --no-copy: asked for it every time" '[[ $r1 == 1 && $r == 1 && ${#EP[@]} == 0 ]] && cont "$T/b" nB && gone a m b && safe oB' "$WHY $r1 $r"
fx f:a=whole; fxt f:q=Q; IT=("$S/a"); cutmv; mov; r1=${EM[0]-}; rm -f -- "$T/a"
fxt f:a=old; mov all; fboff; __FV_FM_MVN=$M0 __FV_FM_MVT=$M1
ok "an mv that copies and is cut short, for a new name and over a file: not counted as moved, both places named, the source whole" \
    '[[ $r1 == "perhaps cut short"* && ${#EP[@]} == 1 && ${EM[0]} != "" ]] && ! [[ ${EM[0]} == *"not moved (c"* ]] && cont "$S/a" whole' "$r1 / ${EM[*]-}"
fx f:a=nA f:b=nB f:c=nC; fxt f:c=oC; all; : > "$FB/mvonce"; __FV_FM_MVN=0 __FV_FM_MVT=none; fbon x
EERETRY='rm -f -- "$FB/mvonce"'; mov skip; fboff; __FV_FM_MVN=$M0 __FV_FM_MVT=$M1
ok "an mv that fails once: a Retry (or, on Windows, the next round) moves what was left; skip is kept" '[[ ${#EP[@]} == 0 ]] && cont "$T/a" nA && cont "$T/b" nB && cont "$T/c" oC && cont "$S/c" nC && gone a b && safe' "$WHY"
fx f:a=nA f:b=nB; fxt f:a=oA; all; UIF=1 ASK=() ANS=(1 1); BFIN='printf CHG > "$T/a"'
EERETRY='UIF=1 ANS=(5)'; mov; UIF=''
ok "a Retry asks again: an overwrite answered before is not carried" '[[ ${#ASK[@]} == 2 ]] && em "$S/a" "not moved (cancelled)" && cont "$T/a" CHG && cont "$S/a" nA && safe oA' "$WHY ${#ASK[@]}"
fx f:p/a=A; fxt f:a=O; IT=("$S/p/a"); mkdir "$J/other"; printf OTHER > "$J/other/a"
EERETRY='rm -f -- "$T/a"; mv -- "$S/p" "$J/kept"; mv -- "$J/other" "$S/p"'; mov
ok "… its folder replaced by another meanwhile: refused as the first run would, that one's file stays" '[[ $FDTELLS == 0 || ( ${#EP[@]} == 1 && ! -e $T/a ) ]] && { (( ! FDTELLS )) || { em "$S/p/a" "no longer the one" && cont "$S/p/a" OTHER; }; } && cont "$J/kept/a" A' "$WHY"

kt_test_section "026: the route"
fx f:a=A f:d/x=X; all; mov; r1=${RTS[*]}
ok "one file system: a rename" '[[ $r1 == "s s" ]]' "$r1"
fx f:a=A f:d/x=X; all; JIF0=$__FV_FM_JIF; __FV_FM_JIF=0; mov; __FV_FM_JIF=$JIF0
ok "devices not known: copied, the source kept or deleted only after a check that could be made" '[[ ${RTS[*]} == "c c" ]] && cont "$T/a" A && cont "$S/a" A && em "$S/a" "copied; source kept" && safe' "${RTS[*]} $WHY"
if (( ! WIN )); then
    # (an mv that copies: another inode)
    mkdir -p "$TMP/cp1"; printf '#!%s\nfor a; do s=$d d=$a; done\nif [[ $s == */.kfm-mv-* ]]; then cp -- "$s" "$d" && rm -f -- "$s"; exit; fi\nexec %q "$@"\n' "$BASH" "$REALMV" > "$TMP/cp1/mv"; chmod +x "$TMP/cp1/mv"
    fx f:a=A f:d/x=X; all; PATH=$TMP/cp1:$PATH0; hash -r; mov; fboff
    ok "one device number, but mv has to copy the probe: copied, checked, deleted" '[[ ${RTS[*]} == "c c" && ${#EP[@]} == 0 ]] && same && gone a d && safe' "${RTS[*]} $WHY"
fi
if [[ $OSTYPE == linux* ]]; then
    fx f:a=A f:d/x=X; all; printf '794c7630\n' > "$TMP/fst/fs"; mov; printf 'ef53\n' > "$TMP/fst/fs"
    ok "an overlay: a file renamed, a folder copied" '[[ ${RTS[*]} == "s c" && ${#EP[@]} == 0 ]] && same && gone a d && safe' "${RTS[*]} $WHY"
    fx f:a=A f:d/x=X; all; printf 'REAL\n' > "$TMP/fst/fs"; x=$(stat -f -c %t "$T"); mov; printf 'ef53\n' > "$TMP/fst/fs"
    if [[ $x == 794c7630 ]]; then w='s c'; else w='s s'; fi
    ok "… as the file system here really is ($x: $w)" '[[ -n $x && ${RTS[*]} == "$w" && ${#EP[@]} == 0 ]] && same && gone a d && safe' "${RTS[*]} $x $WHY"
fi
fx f:d/x=X; fxt d:o; IT=("$S/d"); eval "t_sc_$(declare -f fv.fm.jobScan)"
fv.fm.jobScan() { local r=0; t_sc_fv.fm.jobScan "$@" || r=$?; __FV_FM_JX[0]=1; return "$r"; }
mov; unset -f fv.fm.jobScan; eval "$(declare -f t_sc_fv.fm.jobScan | sed '1s/t_sc_//')"
ok "a mount point in a folder that is renamed: goes along, no error" '[[ ${RTS[*]} == s && ${#EP[@]} == 0 ]] && cont "$T/d/x" X && gone d && safe' "$WHY"
fx f:d/x=X; fxt f:d/y=Y; IT=("$S/d"); eval "t_mm_$(declare -f fv.fm._mvMnt)"; fv.fm._mvMnt() { :; }; mov; unset -f fv.fm._mvMnt; eval "$(declare -f t_mm_fv.fm._mvMnt | sed '1s/t_mm_//')"
ok "a mount point in a folder to be merged: copied, the source kept whole" '[[ ${RTS[*]} == c ]] && em "$S/d" "copied; source kept: it holds a mount point" && cont "$T/d/x" X && wass && safe' "$WHY"
fx f:d/x=X; fxt f:d/y=Y; IT=("$S/d"); eval "t_sc_$(declare -f fv.fm.jobScan)"
fv.fm.jobScan() { local r=0; t_sc_fv.fm.jobScan "$@" || r=$?; __FV_FM_JX[0]=''; return "$r"; }
MNI0=$__FV_FM_MNI; __FV_FM_MNI=/nonexistent; mov; __FV_FM_MNI=$MNI0; unset -f fv.fm.jobScan; eval "$(declare -f t_sc_fv.fm.jobScan | sed '1s/t_sc_//')"
ok "… not known whether one is in it: copied, never taken entry by entry; every entry's device tells, moved" '[[ ${RTS[*]} == c && ${#EP[@]} == 0 ]] && cont "$T/d/x" X && cont "$T/d/y" Y && gone d && safe' "${RTS[*]} $WHY"
mkdir -p "$S/a b" "$S/d"; __fvm_m=('36 35 98:0 / /elsewhere rw,noatime - ext4 /dev/x rw' "40 35 98:0 /r\\040t ${S// /\\040}/a\\040b/in rw - ext4 /dev/x rw"); r=''
for x in "$S/a b" "$S" "$S/d" "$T"; do if fv.fm._mvMnt "$x"; then r+=1; else r+=0; fi; done; unset __fvm_m
ok "the mount table: a mount point below a folder, its blanks escaped; none beside it" '[[ $r == 1100 ]]' "$r"

kt_test_section "026: the same name, spelled another way"
# rc 0: the folder lists no entry of that spelling, for sure (rc 1)
absent() { local r=0; tdirectory.hasEntry "$1" || r=$?; (( r == 1 )); }
fx f:readme=R f:d/x=X f:two=T2; ln -- "$S/two" "$S/hl2" 2>/dev/null; fmt_manifest "$S" SB
if [[ -e $S/README ]]; then
    for x in 'readme README' 'd D' 'two TWO'; do IT=("$S/${x% *}"); snap; cpy IT "$S" "${x#* }"; r1="${#EP[@]}${RTS[*]}"; done
    ok "only the case, a file, a folder, a file with two names: renamed, the entry's own name" '[[ $r1 == 0r ]] && tdirectory.hasEntry "$S/README" && absent "$S/readme" && tdirectory.hasEntry "$S/D" && cont "$S/D/x" X && tdirectory.hasEntry "$S/TWO" && [[ ! -e $S/hl2 || $S/hl2 -ef $S/TWO ]] && safe' "$WHY $r1"
    IT=("$S/README"); eval "t_ad_$(declare -f fv.fm._mvAdd)"; ADN=0
    fv.fm._mvAdd() { ADN=$(( ADN + 1 )); if (( ADN == 2 )); then printf b > "$FB/mvonce"; PATH=$FB:$PATH0; hash -r; fi; t_ad_fv.fm._mvAdd "$@"; }
    fbon x; rm -f -- "$FB/mvonce"; snap; cpy IT "$S" ReadMe; fboff; rm -f -- "$FB/mvonce"
    ok "… the second of its two renames refused: the old name back, listed" '[[ $ADN == 2 && ${#EP[@]} == 1 ]] && em "$S/README" "could not be renamed" && tdirectory.hasEntry "$S/README" && absent "$S/ReadMe" && safe' "$WHY $ADN"
    # (the old name taken by a folder at that moment, an mv that goes into it)
    ADN=0 M1=$__FV_FM_MVT; __FV_FM_MVT=none; fbon x
    fv.fm._mvAdd() { ADN=$(( ADN + 1 )); if (( ADN == 2 )); then : > "$FB/mvonce"; printf 'mkdir %q' "$S/README" > "$FB/mvpre"; fi; t_ad_fv.fm._mvAdd "$@"; }
    cpy IT "$S" ReadMe; fboff; __FV_FM_MVT=$M1; for x in "$S"/README/.kfm-ren-*; do r1=$x; done
    ok "… and a folder of the old name come meanwhile: its place named" '[[ ${#EP[@]} == 1 ]] && em "$S/README" "it is ${r1##*/} in that now" && cont "$r1" R' "$WHY $ADN $r1 ${EM[*]-}"
    mv -- "$r1" "$S/r"; rmdir -- "$S/README"; mv -- "$S/r" "$S/README"
    # (that folder there before the way back is tried; the folder of both moved away)
    ADN=0; __FV_FM_MVT=none; fbon x
    fv.fm._mvAdd() { ADN=$(( ADN + 1 )); if (( ADN == 2 )); then : > "$FB/mvonce"; mkdir "$S/README"; fi; t_ad_fv.fm._mvAdd "$@"; }
    cpy IT "$S" ReadMe; fboff; __FV_FM_MVT=$M1; for x in "$S"/.kfm-ren-*; do r1=$x; done
    ok "… there before the way back: not gone into, the name it has told" '[[ ${#EP[@]} == 1 ]] && em "$S/README" "its name is ${r1##*/} now" && cont "$r1" R' "$WHY $r1 ${EM[*]-}"
    rmdir -- "$S/README"; mv -- "$r1" "$S/README"
    ADN=0; fv.fm._mvAdd() { ADN=$(( ADN + 1 )); if (( ADN == 2 )) && mv -- "$S" "$S-away" 2>/dev/null; then mkdir "$S"; fi; t_ad_fv.fm._mvAdd "$@"; }
    cpy IT "$S" ReadMe
    if [[ -d $S-away ]]; then
        r1=''; for x in "$S-away"/.kfm-ren-*; do r1=$x; done
        ok "… its folder moved away between the two: that name told" '[[ ${#EP[@]} == 1 && -n $r1 ]] && em "$S/README" "its folder moved meanwhile" "${r1##*/}" && cont "$r1" R' "$WHY $r1 ${EM[*]-}"
        rm -rf -- "$S"; mv -- "$S-away" "$S"; if [[ -f $S/${r1##*/} ]]; then mv -- "$S/${r1##*/}" "$S/README"; fi
    else skip "… its folder moved away between the two" "the OS refused to rename it"; fi
    ADN=0; snap; fv.fm._mvAdd() { ADN=$(( ADN + 1 )); t_ad_fv.fm._mvAdd "$@"; if (( ADN == 2 )); then TICK='fv.fm._jcancel'; fi; }
    cpy IT "$S" ReadMe; TICK=''
    unset -f fv.fm._mvAdd; eval "$(declare -f t_ad_fv.fm._mvAdd | sed '1s/t_ad_//')"
    ok "… cancelled there: one of the two names, the file whole" '{ tdirectory.hasEntry "$S/README" || tdirectory.hasEntry "$S/ReadMe"; } && cont "$S/README" R && safe' "$WHY"
    if (( LNK )); then lnk d "$S/lnk"; IT=("$S/lnk"); snap; cpy IT "$S" LNK; ok "… a link: itself, not what it names" '[[ ${#EP[@]} == 0 && -L $S/LNK ]] && tdirectory.hasEntry "$S/LNK" && tdirectory.hasEntry "$S/D" && safe' "$WHY"; fi
else
    IT=("$S/readme"); snap; cpy IT "$S" README
    ok "a folder that tells case apart: a plain rename" '[[ ${#EP[@]} == 0 && ${RTS[*]} == s ]] && cont "$S/README" R && no "$S/readme" && safe' "$WHY"
fi
if (( WIN )); then
    fx f:prog.exe=EXE; IT=("$S/prog.exe"); snap; cpy IT "$S" prog
    ok "prog.exe to prog" '[[ ${#EP[@]} == 0 ]] && tdirectory.hasEntry "$S/prog" && absent "$S/prog.exe" && safe' "$WHY"
    fx f:prog=P; fxt f:q=Q; IT=("$S/prog"); BFIN='rm -f -- "$S/prog"; printf EXE > "$S/prog.exe"'; mov
    ok "mv prog with only prog.exe there by then: that one is not taken" '[[ ${#EP[@]} == 1 ]] && cont "$S/prog.exe" EXE && no "$T/prog.exe" && no "$T/prog"' "$WHY"
fi

kt_test_section "026: not known whether it is the same name (rc 2, 3): refused, nothing lost"
eval "t_se_$(declare -f tdirectory.sameEntry)"
for r1 in 2 3; do
    fx f:one=1; eval "tdirectory.sameEntry() { RESULT=''; return $r1; }"
    IT=("$S/one"); snap; cpy IT "$S" other
    ok "a new name in the same folder, sameEntry rc $r1: refused, nothing renamed" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"onto itself"* ]] && cont "$S/one" 1 && no "$S/other" && wass && safe' "$WHY"
done
fx d:d d:e; r=''
for x in 0 1 2 3; do
    eval "tdirectory.sameEntry() { RESULT=''; return $x; }"
    __FV_FM_D[0]=$S RESULT=kept rc=0
    fv.fm._rnTo 0 e "$S/d" || rc=$?
    if (( ! rc )); then REPLY=; fi   # (on 0 REPLY is the path: no reason)
    r+="$rc:$REPLY:$RESULT;"
done
unset -f tdirectory.sameEntry; eval "$(declare -f t_se_tdirectory.sameEntry | sed '1s/t_se_//')"
a='1:a folder of that name is there:kept;'
ok "Shift+F6 onto a folder: only sameEntry's 0 lets it through; RESULT kept" '[[ $r == "0::kept;$a$a$a" ]]' "$r"
eval "t_he_$(declare -f tdirectory.hasEntry)"
eval "t_as_$(declare -f fv.fm._cfAs)"; fv.fm._cfAs() { return 0; }
fx f:p=P; r=''
for x in 0 1 2 3; do
    eval "tdirectory.hasEntry() { RESULT=''; return $x; }"
    RESULT=kept
    rc=0; fv.fm._cfIs "$S/p" || rc=$?; r+=$rc
    rc=0; fv.fm._cfIs "$S/p" 1 || rc=$?; r+="$rc:$RESULT;"
done
unset -f tdirectory.hasEntry fv.fm._cfAs
eval "$(declare -f t_he_tdirectory.hasEntry | sed '1s/t_he_//')"; eval "$(declare -f t_as_fv.fm._cfAs | sed '1s/t_as_//')"
ok "an entry in doubt: hasEntry's 0 and 1 as they are, 2 and 3 the rc the caller gives (default 0: there); RESULT kept" '[[ $r == "00:kept;11:kept;01:kept;01:kept;" ]]' "$r"

if [[ -n ${FM_NOUI-} ]]; then fmt_assert_untouched "$TMP/canary"; exit; fi
kt_test_section "026: F6, Shift+F6 in kfm (fm_run, the keys, their end)"
fmc_ui
SF6=$'raw:\e[17;2~'
fv.fm.errNew
fx f:a.txt=A f:b.txt=B f:c.txt=C f:m/in=I
# rows: .. m/ a.txt b.txt c.txt
snap; kui down down ins ins f6 enter; fm_screen "$FVW_TMP/fm.out" 80 24
ku "F6: the marked ones to the other panel; the box; no mark left; the key bar" '[[ ${DLG[0]-} == "Move 2 files to:" && ${DLG[1]-} == "$T" && ${#XP[@]} == 0 && -z ${DUMP[8]-} && $FM_SCR == *"6RenMov"* ]] && tis a.txt b.txt && gone a.txt b.txt && safe'
snap; kui down down f6 ctrl:y raw:"$T/c2.txt" enter
ku "F6 on one with a new name: moved to it" '[[ ${DLG[0]-} == "Move c.txt to:" ]] && cont "$T/c2.txt" C && gone c.txt && safe'
fx f:a.txt=A f:b.txt=B f:c.txt=C f:m/in=I d:k
# rows: .. k/ m/ a.txt b.txt c.txt
snap; kui down down down ins down "$SF6" ctrl:y raw:0.txt enter
ku "Shift+F6: the focused one, not the marked; its name in the line; the focus on the new name" '[[ ${DLG[0]-} == "Rename c.txt to:" && ${DLG[1]-} == c.txt && ${DUMP[18]-} == 0.txt && ${DUMP[8]-} == a.txt ]] && cont "$S/0.txt" C && gone c.txt && cont "$S/a.txt" A && safe'
snap; kui down down down "$SF6" enter
ku "… the name unchanged: nothing, no box" '[[ ${#MSG[@]} == 0 && ${#XP[@]} == 0 ]] && cont "$S/a.txt" A && safe'
snap; kui down down down "$SF6" ctrl:y raw:m/a.txt enter; m1=${MSG[0]-}; kui down down "$SF6" ctrl:y raw:k enter; m2=${MSG[0]-}; kui down down "$SF6" ctrl:y raw:.. enter
ku "a / in the name, a folder's name for a folder, ..: a message, nothing moved" '[[ $m1 == *"no / in it"* && $m2 == *"a folder of that name"* && ${MSG[0]-} == *"Cannot rename"* ]] && cont "$S/a.txt" A && no "$S/m/a.txt" && no "$S/k/m" && safe'
snap; kui "$SF6" f6 down down "$SF6" raw:$'\e[27u'
ku ".. is not renamed nor moved; Esc: nothing" '[[ ${#DLG[@]} == 4 && ${DLG[0]-} == "Rename m to:" ]] && cont "$S/m/in" I && safe'
DIRS=("$S" "$S/m"); snap; kui down down f6 ctrl:y raw:"$T" enter; DIRS=("$S" "$T")
ku "the folder the other panel shows moved: that panel on the nearest one that is there" '[[ ${DUMP[1]-} == "$S" ]] && cont "$T/m/in" I && gone m && safe'

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "026_Move.sh completed"
