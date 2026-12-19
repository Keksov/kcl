#!/usr/bin/env bash
# 023_Delete.sh - delete on the job runner (stage 17; PLAN §6.2 S1 S2 S7 S8,
# §6.7, §6.8, §6.9, §5.5), with the unit loaded in this shell (mutants.sh
# reaches every assertion). Every fixture is under the test's temp folder,
# KFM_JAIL is the fixture folder (fmt_jail) but where a test says so, TMPDIR
# (where the rm flag probe makes its folder) a folder of the test's, the
# current folder a scratch one, the canary tree outside the jail checked
# last. A fake rm (FB/rm, first on PATH only where a test puts it) plays GNU,
# BSD (-x only), busybox (no flag), uutils (takes the flags, ignores them), a
# noisy and a lazy rm, a rm that cannot remove `stubborn*` items, a GNU rm
# that stops at a mount point, and one that swaps the items' folder for a
# link to a folder outside after its first item; a fake mkdir fails, makes
# the probe's folder a link, or swaps it; a seam on jobScan marks items as
# holding a mount point or being one (JX 1, 2: no real mount here).
#   * fv.fm.delItems called directly: files; deep and wide trees (several
#     batches: their argv `rm -rf FLAGS -- ./NAME…`, no trailing `/`); odd names
#     (space, LF, leading `-`, glob characters, invalid UTF-8: the ones this
#     file system keeps); a link to a folder outside the panel's folder and
#     the jail: only the link goes, the target's manifest unchanged (S2); a
#     link to a file; a dangling link; read-only files inside; an item that
#     cannot be removed (a folder without w, where the OS honours it): in the
#     error list with rm's message, then Retry once it can; `.` / `..` / a
#     trailing `/` refused; outside the jail, the jail itself, a bad
#     KFM_JAIL refused; the folder renamed and replaced under a held fd; an
#     item swapped for a link after the question (KINDS); an item gone
#     before; S7's walk that does not finish keeps every real folder, a
#     folder it lists as an ancestor (a seam) is refused; the re-check forks
#     nothing;
#   * the rm flag probe (once a session, in TMPDIR, nothing of the user's):
#     GNU --one-file-system and --preserve-root=all, BSD -x, busybox none,
#     uutils' flags taken, a noisy, lazy or failing rm not taken; a probe
#     that cannot make its folder: unproven, not run again; its folder a
#     link: not used; its folder swapped: the other one not removed; its
#     tools by env with none of the shell's fds; the mount question with a
#     flag or without (No skips, not listed, not counted; Yes deletes; Esc
#     ends it all, the refusals listed; a change while it is open is caught
#     by the second re-check); `holds` / `is a mount point` (JX 1 / 2, the
#     scan's records); a Retry in the error box keeps the Yes, one after the
#     delete returned asks again, a folder replaced is asked again; a known
#     flag is not probed again;
#   * Retry never weaker: a refused item is listed again, never run; the
#     folder's path swapped between batches (the next batch not run) and in
#     a batch: nothing outside deleted; a link to the jail, to an ancestor,
#     a dangling one rm cannot remove; a share's root refused as a root; no
#     fd left behind;
#   * cancel in the middle (a slow rm, headless): what was deleted is gone,
#     the rest stays and is listed, the panel's model read again; a Retry
#     cancelled the same (only what is still there listed); cancel
#     during the scan: nothing deleted, the refusals listed; a bad call: rc 2;
#   * F8 in kfm (fm_run, the keys, their end): the focused item, the marked
#     ones (not the focused), a non-empty folder; the focus on the neighbour
#     of a deleted name, both panels read again; the note under the question;
#     the box `Deleting…`; `..` never; an item swapped for a link, the
#     panel's folder replaced, a file the panel shows turned into a full
#     folder, an empty folder filled, after the question: refused, nothing
#     else touched; Retry through the error box; no hook naming the held fd
#     after F8, its fd closed; `kfm cannot tell` where find cannot see mount
#     points, shown whole on a 40x24 desktop.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd" "$TMP/tmpd" "$TMP/r"
cd "$TMP/cwd" || exit 1
export TMPDIR=$TMP/tmpd
R=$TMP/r
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi

ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "${3:-$2} [rc $RC EP ${EP[*]-} EM ${EM[*]-}]"; fi; }
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
J=$KFM_JAIL
JAILV=$KFM_JAIL
O=$TMP/o
# cnt DIR — REPLY = the entries in DIR (dot names too)
cnt() { local f; REPLY=0; fmt__gl; for f in "$1"/*; do REPLY=$(( REPLY + 1 )); done; fmt__gl_off; }
declare -A LK=()
# mkl LINK TARGET — a link at LINK to TARGET (absolute): native
# (nativestrict), else the runtime's own kind, else on the Windows runtimes a
# junction (folders only). rc 1: none could be made (a deep copy a runtime
# made is removed)
mkl() {
    local c a b
    fmt__under "$1" || return 2
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=native; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    if env -u MSYS -u CYGWIN ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=own; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    (( WIN )) && [[ -d $2 ]] && type -P cygpath >/dev/null || return 1
    c=$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe a=$(cygpath -w "$1") b=$(cygpath -w "$2")
    [[ -x $c && $a != *' '* && $b != *' '* ]] || return 1
    MSYS2_ARG_CONV_EXCL='*' "$c" /c "mklink /J $a $b" >/dev/null 2>&1 </dev/null
    if [[ -L $1 ]]; then LK[$1]=junction; return 0; fi
    return 1
}
NOLINK='SKIP: ENV no link could be made here (nativestrict refused, no own kind, no junction)'

# ---- seams ----------------------------------------------------------------------
# the questions: ASTUB 1 — fv.fm._ask answers from ANS (0 Yes, 1 No, 2 Esc;
# 2 when ANS is empty), no box; 0 — the real box. Each question's TEXT into
# ask.log either way; ASKDO eval'd once at the next question (a change
# while it is open)
ASTUB=1 ANS=() ASKDO=''
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() {
    local r=0
    if [[ -n $ASKDO ]]; then eval "$ASKDO"; ASKDO=''; fi
    if (( ASTUB )); then r=${ANS[0]-2}; ANS=(${ANS[@]+"${ANS[@]:1}"})
    else t_ask_fv.fm._ask "$@" || r=$?; fi
    printf '%s\0' "$2" >> "$R/ask.log"
    return "$r"
}
# the mount seam: after the real scan, each scanned item whose name matches
# the glob MNT gets JX 1 (another device under it), MNT2 JX 2 (the item
# itself on another device than its folder); TOPS the scan's TOP argument
MNT='' MNT2='' TOPS=''
eval "t_js_$(declare -f fv.fm.jobScan)"
fv.fm.jobScan() {
    local t_r=0 t_k
    TOPS=${2-}
    t_js_fv.fm.jobScan "$@" || t_r=$?
    if [[ -n $MNT$MNT2 ]]; then
        local -n t_ci=$1
        for t_k in "${!t_ci[@]}"; do
            if [[ -n $MNT && ${t_ci[t_k]##*/} == $MNT ]]; then __FV_FM_JX[t_k]=1; fi
            if [[ -n $MNT2 && ${t_ci[t_k]##*/} == $MNT2 ]]; then __FV_FM_JX[t_k]=2; fi
        done
    fi
    return "$t_r"
}
# errEnd's arguments into ee.log (VERB TOTAL), then the real one; EERETRY
# non-empty: one Retry (fv.fm._eretry) first, as the box's [Retry failed]
# does while the delete still runs (its Yes fds open), the code eval'd before
EERETRY=''
eval "t_ee_$(declare -f fv.fm.errEnd)"
fv.fm.errEnd() {
    printf '%s\0' "$1 $2" >> "$R/ee.log"
    if [[ -n $EERETRY ]] && (( ! __FV_FM_EIN )); then eval "$EERETRY"; EERETRY=''; fv.fm._eretry || :; fi
    t_ee_fv.fm.errEnd "$@"
}
# JTICK: TICK eval'd after each headless poll (cancel)
TICK=''
t_tick() { if [[ -n $TICK ]]; then eval "$TICK"; fi; }
__FV_FM_JTICK=t_tick

# the fake rm: FB/rm, its mode in FB/mode — gnu (--one-file-system,
# --preserve-root=all), bsd (-x only), bb (neither: busybox), uu (takes them
# all and ignores them: uutils), noisy (takes both, writes a line), lazy
# (takes both, does nothing with a flag), sad (takes both, deletes, fails
# quietly), swapdir (gnu, but once the item named `a` is removed the folder
# FB/swapdir's first line names is renamed (-old) and a link to its second
# line made at its path: FB/.linked); an item
# named stubborn* is not removed while FB/.stub-on exists (rm's own message,
# status 1); with a flag honoured, an item named mnt* while FB/.mnt-on exists
# is left as rm leaves a mount point it does not cross (GNU's message, status
# 1). The real rm's own flags (RF, RP, probed below) are what it passes on.
# Each call's argv into FB/rm.log, its fds above 2 (but 255, bash's own)
# into FB/fds.log. The fake mkdir: FB/mkdir (a byte into FB/mk.log a call),
# FB/mkmode — pass (the real one), fail (status 1, nothing made), link (a
# `.kfm-rx-*` folder made as a link — a junction — to FB/mkc instead), swap
# (making the probe's `.kfm-rx-*/s`: its folder renamed (-moved) and another
# made at its path with a file `keep` in it first, FB/.swapped)
FB=$TMP/fb
mkdir -p -- "$FB" "$FB/mkc"
fmt__which rm "$FB" || exit 1
REALRM=$REPLY
fmt__which mkdir "$FB" || exit 1
REALMKDIR=$REPLY
__FV_FM_JRX='' __FV_FM_JRP=''
fv.fm._delRx
RF=$__FV_FM_JRX RP=$__FV_FM_JRP
if [[ $RF == [-?] ]]; then RF=''; fi
if [[ $RP == - ]]; then RP=''; fi
RFW=''
if [[ -n $RF ]]; then RFW+="$RF|"; fi
if [[ -n $RP ]]; then RFW+="$RP|"; fi
# rxreset — the flags back to the real rm's (RF, RP)
rxreset() { __FV_FM_JRX=${RF:--} __FV_FM_JRP=${RP:--}; }
{
    printf '#!%s\n' "$BASH"
    printf 'REAL=%q RF=%q RP=%q FB=%q\n' "$REALRM" "$RF" "$RP" "$FB"
    cat <<'EOF'
mode=gnu
if [[ -f $FB/mode ]]; then IFS= read -r mode < "$FB/mode"; fi
printf '@@\0' >> "$FB/rm.log"; printf '%s\0' "$@" >> "$FB/rm.log"
fds=''
for f in /proc/self/fd/*; do f=${f##*/}; if [[ $f != [012] && $f != 255 ]]; then fds+="$f "; fi; done
printf '%s\n' "$fds" >> "$FB/fds.log"
args=() items=() dd=0 fl=0 pr=0
for a; do
    if (( dd )); then items+=("$a"); continue; fi
    case $a in
        --) dd=1 ;;
        --one-file-system)
            case $mode in gnu|uu|noisy|lazy|sad|swapdir) fl=1 ;; *) printf 'rm: illegal option -- -\nusage: rm [-f | -i] [-dIPRrvWx] file ...\n' >&2; exit 64 ;; esac ;;
        -x)
            case $mode in bsd|uu|noisy|lazy|sad) fl=1 ;; *) printf "rm: invalid option -- 'x'\n" >&2; exit 1 ;; esac ;;
        --preserve-root=all)
            case $mode in gnu|uu|swapdir) pr=1 ;; *) printf "rm: unrecognized option '--preserve-root=all'\n" >&2; exit 1 ;; esac ;;
        *) args+=("$a") ;;
    esac
done
if [[ $mode == lazy ]] && (( fl )); then exit 0; fi
if [[ $mode == sad ]] && (( fl )); then "$REAL" -rf -- "${items[@]}"; exit 1; fi
if [[ $mode == noisy ]]; then printf 'rm: note: removing\n' >&2; fi
if [[ $mode == uu ]]; then fl=0 pr=0; fi
if (( fl )) && [[ -n $RF ]]; then args+=("$RF"); fi
if (( pr )) && [[ -n $RP ]]; then args+=("$RP"); fi
rc=0
for it in ${items[@]+"${items[@]}"}; do
    if [[ -e $FB/.stub-on && ${it##*/} == stubborn* ]]; then printf "rm: cannot remove '%s': Operation not permitted\n" "$it" >&2; rc=1; continue; fi
    if (( fl )) && [[ -e $FB/.mnt-on && ${it##*/} == mnt* ]]; then printf "rm: skipping '%s/inner', since it's on a different device\n" "$it" >&2; rc=1; continue; fi
    "$REAL" "${args[@]}" -- "$it" || rc=$?
    if [[ $mode == swapdir && ${it##*/} == a && ! -e $FB/.swapped ]]; then
        : > "$FB/.swapped"
        { IFS= read -r sd; IFS= read -r od; } < "$FB/swapdir"
        if mv -- "$sd" "$sd-old" 2>>"$FB/swap.err"; then
            if ! { ln -s -- "$od" "$sd" 2>/dev/null && [[ -L $sd ]]; } && [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
                if [[ -e $sd && ! -L $sd ]]; then "$REAL" -rf -- "$sd"; fi
                MSYS2_ARG_CONV_EXCL='*' "$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe" /c "mklink /J $(cygpath -w "$sd") $(cygpath -w "$od")" >/dev/null 2>&1 </dev/null
            fi
            if [[ -L $sd ]]; then : > "$FB/.linked"; fi
        fi
    fi
done
exit "$rc"
EOF
} > "$FB/rm" && chmod +x "$FB/rm" || exit 1
{
    printf '#!%s\n' "$BASH"
    printf 'REAL=%q FB=%q\n' "$REALMKDIR" "$FB"
    cat <<'EOF'
mode=pass
if [[ -f $FB/mkmode ]]; then IFS= read -r mode < "$FB/mkmode"; fi
printf x >> "$FB/mk.log"
for a; do :; done
case $mode in
    fail) exit 1 ;;
    link)
        if [[ ${a##*/} == .kfm-rx-* ]]; then
            if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$FB/mkc" "$a" 2>/dev/null && [[ -L $a ]]; then exit 0; fi
            if [[ -e $a && ! -L $a ]]; then exit 1; fi
            if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
                MSYS2_ARG_CONV_EXCL='*' "$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe" /c "mklink /J $(cygpath -w "$a") $(cygpath -w "$FB/mkc")" >/dev/null 2>&1 </dev/null
            fi
            [[ -L $a ]] && exit 0
            exit 1
        fi ;;
    swap)
        if [[ $a == */.kfm-rx-*/s && ! -e $FB/.swapped ]]; then
            : > "$FB/.swapped"
            mv -- "${a%/s}" "${a%/s}-moved" && "$REAL" -- "${a%/s}" && printf keep > "${a%/s}/keep"
        fi ;;
esac
exec "$REAL" "$@"
EOF
} > "$FB/mkdir" && chmod +x "$FB/mkdir" || exit 1
fbmode() { printf '%s\n' "$1" > "$FB/mode"; : > "$FB/rm.log"; : > "$FB/fds.log"; "$REALRM" -f -- "$FB/.swapped" "$FB/.linked" "$FB/swap.err"; }
fbmode gnu

# del ITEMS [REF [KINDS [YES]]] — fv.fm.delItems (the logs emptied first): RC;
# EP / EM / ET the error list; ASKS the questions; EE errEnd's calls
EP=() EM=() ET=() ASKS=() EE=()
RC=0
del() {
    "$REALRM" -f -- "$R/ask.log" "$R/ee.log"
    RC=0
    fv.fm.delItems "$@" || RC=$?
    EP=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}) EM=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"}) ET=(${__FV_FM_ET[@]+"${__FV_FM_ET[@]}"})
    ASKS=() EE=()
    if [[ -f $R/ask.log ]]; then mapfile -d '' -t ASKS < "$R/ask.log"; fi
    if [[ -f $R/ee.log ]]; then mapfile -d '' -t EE < "$R/ee.log"; fi
}
# rmb — RMB = the rm batches' argv of the last job (JQ 0), one string each
# (words joined by `|`), RMN their count, RMW their weights (space-joined)
rmb() {
    local b k s
    RMB=() RMN=0 RMW=''
    for (( b = 0; b < ${#__FV_FM_JO[@]}; b++ )); do
        [[ ${__FV_FM_JQ[b]} == 0 ]] || continue
        s=''
        for (( k = __FV_FM_JO[b]; k < __FV_FM_JO[b] + __FV_FM_JN[b]; k++ )); do s+=${__FV_FM_JA[k]}'|'; done
        RMB+=("$s") RMN=$(( RMN + 1 )) RMW+=${RMW:+ }${__FV_FM_JW[b]}
    done
}
# stages — REPLY = the .kfm-rx-* entries in TMPDIR (the probe's folder)
rxleft() { local e; REPLY=''; fmt__gl; for e in "$TMPDIR"/.kfm-rx-*; do REPLY+="${e##*/} "; done; fmt__gl_off; }
# gone PATH… — rc 0: none is there (-e or -L)
gone() { local p; for p; do if [[ -e $p || -L $p ]]; then return 1; fi; done; }
# there PATH… — rc 0: each is there
there() { local p; for p; do if ! [[ -e $p || -L $p ]]; then return 1; fi; done; }

fmt_tree "$O" d:x f:x/in=inside f:f=outfile >/dev/null
fmt_manifest "$O" OB
# fx — the fixture: J emptied, then the SPECs (fmt_tree's); M0 its manifest
fx() { fm_mk "$J" || return; if (( $# )); then fmt_tree "$J" "$@" >/dev/null || return; fi; fmt_manifest "$J" M0; }
# after WANT... — rc 0: J's manifest is M0 less the entries named (each
# with everything under it)
after() {
    local now l p w keep exp=''
    fmt_manifest "$J" now
    while IFS= read -r l; do
        [[ -n $l ]] || continue
        p=${l%%$'\t'*} keep=1
        for w; do printf -v w '%q' "$w"; if [[ $p == "$w" || $p == "$w"/* ]]; then keep=0; break; fi; done
        if (( keep )); then exp+=${exp:+$'\n'}$l; fi
    done < <(printf '%s\n' "$M0")
    [[ $now == "$exp" ]] || { fmt_manifest_diff "$exp" "$now" >/dev/null; return 1; }
}

kt_test_section "023: fv.fm.delItems, the basics (KFM_JAIL = the fixture)"
kt_test_start "the rm flag of this host's rm (probed once): GNU --one-file-system, BSD -x, or none (busybox: -); the probe's folder gone from TMPDIR"
rxleft
if [[ $__FV_FM_JRX == --one-file-system || $__FV_FM_JRX == -x || $__FV_FM_JRX == - ]] && [[ -z $REPLY ]]; then kt_test_pass "$__FV_FM_JRX"; else kt_test_fail "JRX [$__FV_FM_JRX] left [$REPLY]"; fi

fx f:a.txt f:b.txt f:c.txt d:sub f:sub/s
IT=("$J/a.txt" "$J/c.txt")
del IT "$J"
ok "two files: rc 0, both gone, nothing else changed, no error, errEnd 'Deleted 2'" '[[ $RC == 0 && ${#EP[@]} == 0 && "${EE[*]-}" == "Deleted 2" ]] && after a.txt c.txt' "rc $RC EP [${EP[*]-}] EE [${EE[*]-}] $FMT_DIFF"
rmb
ok "… one rm batch: rm -rf FLAGS -- ./NAME… (pinned to the held folder; S2: '--', no trailing /); a scan batch before it, TOP the folder (J/.)" '[[ $RMN == 1 && ${RMB[0]} == "rm|-rf|$RFW--|./a.txt|./c.txt|" && ${__FV_FM_JQ[0]} == 1 && $TOPS == "$J/." ]]' "[${RMB[*]-}] JQ [${__FV_FM_JQ[*]}] TOPS [$TOPS]"
ok "… the job closed (jobEnd: st idle), the Retry hook set: fv.fm._delRetry with the folder" '[[ ${__FV_FM_JR[st]} == idle && "${__FV_FM_EH[*]}" == "fv.fm._delRetry $J" ]]' "st ${__FV_FM_JR[st]} EH [${__FV_FM_EH[*]}]"

# a deep tree (40 levels) and a wide one (300 files), several batches (JMN 2)
spec=(d:deep)
p=deep
for (( i = 0; i < 40; i++ )); do p+=/l$i; spec+=("f:$p/f$i"); done
spec+=(d:wide)
for (( i = 0; i < 300; i++ )); do spec+=("f:wide/w$i"); done
fx "${spec[@]}" f:k1 f:k2 f:k3 d:keep f:keep/x
IT=("$J/deep" "$J/wide" "$J/k1" "$J/k2" "$J/k3")
__FV_FM_JMN=2
del IT "$J"
__FV_FM_JMN=200
rmb
ok "a deep tree (40 levels) and a wide one (300 files) with three files, 2 items a batch: rc 0, all gone, 'keep' kept" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && after deep wide k1 k2 k3' "rc $RC $FMT_DIFF"
ok "… three batches: deep wide | k1 k2 | k3, each rm -rf FLAGS -- ./NAME…; the weights the scan's entries (deep 81, wide 301)" \
    '[[ $RMN == 3 && ${RMB[0]} == "rm|-rf|$RFW--|./deep|./wide|" && ${RMB[1]} == "rm|-rf|$RFW--|./k1|./k2|" && ${RMB[2]} == "rm|-rf|$RFW--|./k3|" && $RMW == "382 2 1" ]]' "[${RMB[*]-}] RMW [$RMW]"

fx f:keep.txt
fmt_oddnames "$J"
fmt_manifest "$J" M0
IT=()
for n in "${FMT_ODD[@]}"; do IT+=("$J/$n"); done
del IT "$J"
cnt "$J"
kt_test_start "odd names (${#FMT_ODD[@]} kept here: space, LF, leading '-', glob characters, invalid UTF-8 …): each deleted as it is, keep.txt not"
if (( ! ${#FMT_ODD[@]} )); then kt_test_pass "SKIP: ENV this file system keeps none of the odd names"
elif [[ $RC == 0 && ${#EP[@]} == 0 && $REPLY == 1 && -f $J/keep.txt ]]; then kt_test_pass "${#FMT_ODD[@]} names"
else kt_test_fail "rc $RC EP [${EP[*]-}] left $REPLY"; fi

fx d:in f:in/a
if mkl "$J/lk" "$O/x"; then
    fmt_manifest "$J" M0
    IT=("$J/lk")
    KD=(l)
    del IT "$J" KD
    ok "a link to a folder outside the panel's folder and the jail (${LK[$J/lk]}): only the link goes (S2), rc 0" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && after lk' "rc $RC $FMT_DIFF"
    fmt_same_tree "$O" OB "… its target's tree is byte for byte as it was (manifest before and after)"
else kt_test_start "a link to a folder outside"; kt_test_pass "$NOLINK"; fi
fx f:t.txt=target
if mkl "$J/lf" "$O/f" && mkl "$J/lt" "$J/t.txt"; then
    fmt_manifest "$J" M0
    IT=("$J/lf" "$J/lt")
    del IT "$J"
    ok "links to files (outside, inside): the links go, the files stay" '[[ $RC == 0 && ${#EP[@]} == 0 && -f $J/t.txt && $(< "$J/t.txt") == target ]] && after lf lt && fmt_tree_diff "$O" OB' "rc $RC $FMT_DIFF"
else kt_test_start "a link to a file"; kt_test_pass "SKIP: ENV no file link here (native refused, no own kind; a junction takes folders only)"; fi
fx d:soon
if mkl "$J/dang" "$J/soon"; then
    rmdir -- "$J/soon"
    fmt_manifest "$J" M0
    IT=("$J/dang")
    del IT "$J"
    ok "a dangling link: deleted, rc 0" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && gone "$J/dang"' "rc $RC"
else kt_test_start "a dangling link"; kt_test_pass "$NOLINK"; fi

fx d:rof f:rof/a=1 f:rof/b=2 d:rof/s f:rof/s/c=3 f:top=4
chmod 444 "$J/rof/a" "$J/rof/b" "$J/rof/s/c" "$J/top"
IT=("$J/rof" "$J/top")
del IT "$J"
ok "read-only files, inside a folder and alone: deleted (rm -f), rc 0" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && gone "$J/rof" "$J/top"' "rc $RC still: $(ls -la "$J" 2>&1)"

# (does rm leave a file in a folder without w? root does not, nor NTFS: Git-bash
# ignores the mode, Cygwin keeps new files out but lets them be deleted)
mkdir -p -- "$TMP/rop" && : > "$TMP/rop/x"
chmod 555 "$TMP/rop"
rm -f -- "$TMP/rop/x" 2>/dev/null
ROK=0
if [[ -e $TMP/rop/x ]]; then ROK=1; fi
chmod 755 "$TMP/rop"; rm -rf -- "$TMP/rop"
fx d:locked f:locked/in f:free
chmod 555 "$J/locked"
IT=("$J/locked" "$J/free")
del IT "$J"
kt_test_start "a folder without w with a file in it: still there, so in the error list (rc 0), with rm's message for display and kfm's reason; the other item deleted"
if (( ! ROK )); then kt_test_pass "SKIP: ENV rm deletes a file in a folder without w here (root, NTFS)"
elif [[ $RC == 0 && "${EP[*]-}" == "$J/locked" && ${EM[0]-} == 'not deleted' && ${ET[0]-} == *[Pp]ermission* && -f $J/locked/in ]] && gone "$J/free"; then kt_test_pass "ET [${ET[0]}]"
else kt_test_fail "rc $RC EP [${EP[*]-}] EM [${EM[*]-}] ET [${ET[*]-}]"; fi
if [[ -d $J/locked ]]; then chmod 755 "$J/locked"; fi
kt_test_start "… Retry (the hook: fv.fm._delRetry) once it can be removed: deleted, the list empty"
if (( ! ROK )); then kt_test_pass "SKIP: ENV as above"
else
    fv.fm._eretry; r=$?
    if [[ $r == 0 && ${#__FV_FM_EP[@]} == 0 ]] && gone "$J/locked"; then kt_test_pass ok; else kt_test_fail "rc $r EP [${__FV_FM_EP[*]-}]"; fi
fi

kt_test_section "023: the re-check (S1 S2 S7 S8), nothing refused is run"
fx d:sub f:sub/a f:x.txt
IT=("$J/sub/.." "$J/sub/." "$J/sub/" "$J/x.txt/" "sub" "$J/none")
del IT "$J"
ok "'..', '.', a trailing '/' (twice), a relative path, an item gone: each refused into the list with its reason, none run (no rm batch), the tree as it was" \
    '[[ $RC == 0 && ${#EP[@]} == 6 && ${EM[0]} == "refused: . or .." && ${EM[1]} == "refused: . or .." && ${EM[2]} == "refused: a path that ends in /" && ${EM[3]} == "refused: a path that ends in /" && ${EM[4]} == "refused: a path that cannot be checked" && ${EM[5]} == "it is no longer there" && "${EE[*]-}" == "Deleted 6" ]] && after' \
    "rc $RC EM [${EM[*]-}] EE [${EE[*]-}] $FMT_DIFF"
rmb
ok "… no job at all (no batch run)" '[[ ${__FV_FM_JR[st]} == idle ]] && fmt_tree_diff "$J" M0'
unset KFM_JAIL
IT=("$J/sub/..")
del IT "$J/sub"
export KFM_JAIL=$JAILV
ok "'..' without a jail: still refused (rc 0, the list), the fixture's parent there" '[[ $RC == 0 && ${EM[0]-} == "refused: . or .." ]] && fmt_tree_diff "$J" M0 && [[ -d $TMP/canary ]]'

fx d:in f:in/a
IT=("$O/x" "$O/f")
del IT ''
ok "items outside the jail (no folder reference): refused 'outside the jail', nothing run, the outside tree as it was (S8)" \
    '[[ $RC == 0 && ${#EP[@]} == 2 && ${EM[0]} == "refused: it is outside the jail (KFM_JAIL)" && ${EM[1]} == "${EM[0]}" ]] && fmt_tree_diff "$O" OB' "EM [${EM[*]-}] $FMT_DIFF"
IT=("$J")
del IT ''
ok "the jail itself: refused, it stays" '[[ $RC == 0 && ${EM[0]-} == "refused: it is the jail (KFM_JAIL)" && -d $J/in ]]'
KFM_JAIL=relative/path
IT=("$J/in")
del IT "$J"
export KFM_JAIL=$JAILV
ok "a KFM_JAIL that is not an absolute folder: everything refused" '[[ $RC == 0 && ${EM[0]-} == "refused: KFM_JAIL is not an absolute path of a folder" && -f $J/in/a ]]'
IT=("$O/x")
del IT "$J"
ok "an item whose folder is not the reference: refused (its folder is not the one asked in), the outside tree as it was" \
    '[[ $RC == 0 && ${EM[0]-} == "refused: its folder is no longer the one it was asked in" ]] && fmt_tree_diff "$O" OB'

# the folder renamed and a new one of the same path made, the old one held open
fx d:p f:p/a=old f:p/b=old
exec {HF}<"$J/p"
FDOK=0
if [[ /dev/fd/$HF -ef $J/p ]]; then
    FDOK=1
    mv -- "$J/p" "$J/p-old"
    fmt_tree "$J" d:p f:p/a=new >/dev/null
    fmt_manifest "$J" M0
    IT=("$J/p/a")
    del IT "/dev/fd/$HF"
    ok "the folder renamed and replaced (the old one held: /dev/fd/N): the new folder's item refused, nothing deleted in either" \
        '[[ $RC == 0 && ${EM[0]-} == "refused: its folder is no longer the one it was asked in" ]] && after' "$FMT_DIFF"
    IT=("$J/p-old/a")
    del IT "/dev/fd/$HF"
    ok "… the old folder under its new name is the held one: its item deleted" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && gone "$J/p-old/a" && [[ -f $J/p-old/b && $(< "$J/p/a") == new ]]'
else kt_test_start "the folder renamed and replaced"; kt_test_pass "SKIP: ENV /dev/fd/N is not the folder just opened here"; fi
exec {HF}<&-

fx d:sw f:sw/a f:file.txt
if mkl "$TMP/lkprobe" "$O/x"; then
    rm -f -- "$TMP/lkprobe"
    IT=("$J/sw" "$J/file.txt")
    KD=(d f)
    rm -rf -- "$J/sw"
    mkl "$J/sw" "$O/x"
    rm -f -- "$J/file.txt"; mkdir -- "$J/file.txt"
    fmt_manifest "$J" M0
    del IT "$J" KD
    ok "an item swapped for a link (a folder at the question), a file swapped for a folder: both refused (it changed after the question); the link, its target and the folder stay" \
        '[[ $RC == 0 && ${#EP[@]} == 2 && ${EM[0]} == "refused: it changed after the question" && ${EM[1]} == "${EM[0]}" ]] && after && fmt_tree_diff "$O" OB' "EM [${EM[*]-}] $FMT_DIFF"
    rm -f -- "$J/sw"; if [[ -e $J/sw ]]; then rmdir -- "$J/sw" 2>/dev/null || :; fi
else kt_test_start "an item swapped for a link"; kt_test_pass "$NOLINK"; fi

fx d:dd f:dd/a f:ff
unset KFM_JAIL
__FV_FM_WMAX=0
IT=("$J/dd" "$J/ff")
del IT "$J"
__FV_FM_WMAX=256
export KFM_JAIL=$JAILV
ok "S7: a walk up from the items' folder that does not finish (WMAX 0) keeps every real folder (refused), a file still goes" \
    '[[ $RC == 0 && "${EP[*]-}" == "$J/dd" && ${EM[0]} == "refused: a folder that holds this panel, or a root" ]] && after ff' "EP [${EP[*]-}] EM [${EM[*]-}] $FMT_DIFF"
fx d:dd f:dd/a
unset KFM_JAIL
IT=("$J/dd")
del IT "$J"
export KFM_JAIL=$JAILV
ok "… with the walk whole (no jail): the folder deleted" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && gone "$J/dd"'
# a seam on fv.fm._walk: WKADD joins the ancestors it lists (as a bind mount
# or a folder hard link could make a folder its own ancestor); WKFAKE
# non-empty: a walk that reached the root and listed nothing
WKADD='' WKFAKE=''
eval "t_wk_$(declare -f fv.fm._walk)"
fv.fm._walk() {
    local t_r=0
    t_wk_fv.fm._walk "$@" || t_r=$?
    if [[ -n $WKFAKE ]]; then if [[ -n ${3-} ]]; then local -n t_wb=$3; t_wb=(); fi; return 1; fi
    if [[ -n $WKADD && -n ${3-} ]]; then local -n t_wa=$3; t_wa+=("$WKADD"); fi
    return "$t_r"
}
fx d:dd f:dd/a d:ee
unset KFM_JAIL
WKADD=$J/dd
IT=("$J/dd" "$J/ee")
del IT "$J"
WKADD='' WKFAKE=''
export KFM_JAIL=$JAILV
ok "S7: a folder the walk lists among the items' folder's ancestors (a seam) is refused, another deleted" \
    '[[ $RC == 0 && "${EP[*]-}" == "$J/dd" && ${EM[0]} == "refused: a folder that holds this panel, or a root" ]] && after ee' "EP [${EP[*]-}] EM [${EM[*]-}] $FMT_DIFF"

fx d:a f:a/1 f:b
kt_test_start "the re-check forks nothing: fv.fm._delChk over 3 items with PATH='' (a command_not_found_handle counting)"
(
    __fvmd_it=("$J/a" "$J/b" "$J/a/..") __fvmd_kd=(d f '') __fvmd_ok=(0 1 2) __fvmd_ref=$J
    declare -A __fvmd_rf=()
    command_not_found_handle() { printf '%s\n' "$1" >> "$R/cnf"; return 127; }
    PATH=''
    fv.fm._delChk
    printf '%s' "${__fvmd_ok[*]}" > "$R/chk"
) 2>"$R/chk.err"
if [[ $(< "$R/chk") == '0 1' && ! -e $R/cnf && ! -s $R/chk.err ]]; then kt_test_pass ok; else kt_test_fail "ok [$(< "$R/chk")] cnf [$(cat "$R/cnf" 2>/dev/null)] err [$(< "$R/chk.err")]"; fi
fv.fm.errNew

kt_test_section "023: the rm flag probe and the mount question"
fx d:mnt1 f:mnt1/x d:mnt2 f:mnt2/x f:plain
PATH="$FB:$PATH"
for m in gnu bsd bb uu noisy lazy sad; do
    fbmode "$m"
    __FV_FM_JRX='' __FV_FM_JRP=''
    fv.fm._delRx; r=$?
    rxleft; lf=$REPLY
    case $m in gnu|uu) w=--one-file-system wp=--preserve-root=all ;; bsd) w=-x wp=- ;; *) w=- wp=- ;; esac
    ok "probe of a $m rm: JRX '$w', JRP '$wp' (rc 0), its folder gone from TMPDIR, the fixture as it was" \
        '[[ $r == 0 && $__FV_FM_JRX == "$w" && $__FV_FM_JRP == "$wp" && -z $lf ]] && fmt_tree_diff "$J" M0' "JRX [$__FV_FM_JRX] JRP [$__FV_FM_JRP] rc $r left [$lf] $FMT_DIFF"
done
# (L3: a probe that cannot run is remembered: unproven, never run again this session)
printf fail > "$FB/mkmode"
: > "$FB/mk.log"
__FV_FM_JRX='' __FV_FM_JRP=''
r1=0; fv.fm._delRx || r1=$?
n1=$(wc -c < "$FB/mk.log")
r2=0; fv.fm._delRx || r2=$?
n2=$(wc -c < "$FB/mk.log")
ok "a probe whose folder cannot be made (mkdir fails): JRX '?' (unproven), JRP '-', rc 1; called again: rc 1 at once, no mkdir" \
    '[[ $r1 == 1 && $r2 == 1 && $__FV_FM_JRX == "?" && $__FV_FM_JRP == - && $n1 -ge 1 && $n2 == "$n1" ]]' "rc $r1 $r2 JRX [$__FV_FM_JRX] JRP [$__FV_FM_JRP] mkdir $n1 $n2"
printf pass > "$FB/mkmode"
fx f:one
IT=("$J/one")
del IT "$J"
rmb
ok "… the delete then runs without a flag: rm -rf -- ./one" '[[ $RC == 0 && ${RMB[0]-} == "rm|-rf|--|./one|" ]] && gone "$J/one"' "RMB [${RMB[*]-}]"
# (C02: the probe's folder made as a link (a junction) by a hostile mkdir: not used, nothing under its target touched)
printf link > "$FB/mkmode"
"$REALRM" -rf -- "$FB/mkc"; mkdir -p -- "$FB/mkc"; printf keep > "$FB/mkc/keep"
__FV_FM_JRX='' __FV_FM_JRP=''
fbmode gnu
r=0; fv.fm._delRx || r=$?
rxleft; lf=$REPLY
n=0; RL=(); mapfile -d '' -t RL < "$FB/rm.log"; for w in ${RL[@]+"${RL[@]}"}; do if [[ $w == @@ ]]; then n=$(( n + 1 )); fi; done
kt_test_start "the probe's folder turns out a link (mkdir made a junction / symlink): not used — JRX '?', no rm run, its target's file kept"
if [[ -z $lf ]]; then kt_test_pass "SKIP: ENV the fake mkdir could make no link here"
elif [[ $r == 1 && $__FV_FM_JRX == '?' && $n == 0 && -f $FB/mkc/keep ]]; then kt_test_pass ok
else kt_test_fail "rc $r JRX [$__FV_FM_JRX] rm calls $n left [$lf] keep [$(ls "$FB/mkc" 2>&1)]"; fi
for e in $lf; do "$REALRM" -f -- "$TMPDIR/$e"; if [[ -e $TMPDIR/$e ]]; then rmdir -- "$TMPDIR/$e" 2>/dev/null || :; fi; done
printf pass > "$FB/mkmode"
# (C01: the probe's folder renamed and another made at its path while the probe runs: that other one is not removed)
fbmode gnu
printf swap > "$FB/mkmode"
__FV_FM_JRX='' __FV_FM_JRP=''
fv.fm._delRx || :
rxleft; lf=$REPLY
kt_test_start "the probe's folder swapped for another while it runs: kfm's cleanup removes only the folder it holds — the other one, with a file of someone else's, stays"
k=''; fmt__gl; for e in "$TMPDIR"/.kfm-rx-*/keep; do if [[ -f $e ]]; then k=$e; fi; done; fmt__gl_off
if [[ -f $FB/.swapped && -n $k ]]; then kt_test_pass "${k#"$TMPDIR/"}"
else kt_test_fail "swapped $([[ -f $FB/.swapped ]] && echo y || echo n) left [$lf]"; fi
for e in $lf; do "$REALRM" -rf -- "${TMPDIR:?}/$e"; done
printf pass > "$FB/mkmode"
# (L4: the probe's tools are never shell functions, and get none of the shell's other fds)
fbmode gnu
exec {TF}<"$J"
(
    rm() { printf rm >> "$R/fn.log"; command rm "$@"; }
    mkdir() { printf mkdir >> "$R/fn.log"; command mkdir "$@"; }
    __FV_FM_JRX='' __FV_FM_JRP=''
    fv.fm._delRx
    printf '%s' "$__FV_FM_JRX" > "$R/l4.jrx"
)
exec {TF}<&-
fl=''; while IFS= read -r l; do fl+=" $l"; done < "$FB/fds.log"
ok "the probe's tools: run by env (shell functions rm, mkdir not called), none of the shell's fds (this test's fd $TF) given to rm" \
    '[[ ! -e $R/fn.log && $(< "$R/l4.jrx") == --one-file-system && -s $FB/fds.log && " $fl " != *" $TF "* ]]' "fn [$(cat "$R/fn.log" 2>/dev/null)] JRX [$(< "$R/l4.jrx")] fds $fl"
"$REALRM" -f -- "$R/fn.log"

fx d:mnt1 f:mnt1/x d:mnt2 f:mnt2/x f:plain
fbmode bb
__FV_FM_JRX='' __FV_FM_JRP=''
MNT='*mnt*' ANS=(0 1)
IT=("$J/mnt1" "$J/mnt2" "$J/plain")
del IT "$J"
rmb
ok "busybox rm (no flag): a question per item holding a mount point; Yes on mnt1 deletes it, No on mnt2 skips it (not listed, not counted: 'Deleted 2'), plain deleted; no flag in the batch" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && ${#ASKS[@]} == 2 && ${ASKS[0]} == "Folder mnt1 holds a mount point (another file system): what is on it may be deleted too. Delete it?" && ${ASKS[1]} == "Folder mnt2 holds a mount point (another file system): what is on it may be deleted too. Delete it?" && "${EE[*]-}" == "Deleted 2" && $RMN == 1 && ${RMB[0]} == "rm|-rf|--|./mnt1|./plain|" ]] && after mnt1 plain' \
    "rc $RC asks [${ASKS[*]-}] EE [${EE[*]-}] RMB [${RMB[*]-}] $FMT_DIFF"
fx d:mnt1 f:mnt1/x f:plain
ANS=(2)
IT=("$J/mnt1" "$J/plain" "$J/plain/")
del IT "$J"
ok "… Esc on the question: rc 1, nothing deleted, the job closed; the refused item listed all the same (errEnd 'Deleted 3')" \
    '[[ $RC == 1 && "${EP[*]-}" == "$J/plain/" && ${EM[0]-} == "refused: a path that ends in /" && ${#ASKS[@]} == 1 && "${EE[*]-}" == "Deleted 3" && ${__FV_FM_JR[st]} == idle ]] && after' "rc $RC EP [${EP[*]-}] EE [${EE[*]-}]"
fx d:mnt1 f:mnt1/x f:plain
KD=(d f)
ANS=(0)
ASKDO='"$REALRM" -rf -- "$J/mnt1"; printf x > "$J/mnt1"'
IT=("$J/mnt1" "$J/plain")
del IT "$J" KD
ok "… the folder swapped for a file while its question is open: Yes, but the second re-check refuses it (it changed after the question), the file stays; plain deleted" \
    '[[ $RC == 0 && "${EP[*]-}" == "$J/mnt1" && ${EM[0]-} == "refused: it changed after the question" && -f $J/mnt1 ]] && gone "$J/plain"' "EP [${EP[*]-}] EM [${EM[*]-}]"
fx d:mnt1 f:mnt1/x d:stubborn-mnt f:stubborn-mnt/x
: > "$FB/.stub-on"
ANS=(0 0)
IT=("$J/mnt1" "$J/stubborn-mnt")
del IT "$J"
ok "… Yes to both, one cannot be removed: listed 'holds a mount point' with rm's message; the hook keeps it, its Yes dropped once the delete returned (no fd left)" \
    '[[ $RC == 0 && "${EP[*]-}" == "$J/stubborn-mnt" && ${EM[0]-} == "holds a mount point" && ${ET[0]-} == "Operation not permitted" && ${#ASKS[@]} == 2 && "${__FV_FM_EH[*]}" == "fv.fm._delRetry $J $J/stubborn-mnt  " && ${#__FV_FM_DYF[@]} == 0 ]] && gone "$J/mnt1"' \
    "EP [${EP[*]-}] EM [${EM[*]-}] ET [${ET[*]-}] EH [${__FV_FM_EH[*]}] DYF [${__FV_FM_DYF[*]-}]"
ANS=(2)
fv.fm._eretry; r=$?
ok "… a Retry that ends at Esc on the question (nothing run): the item listed again 'not deleted (cancelled)', its hook again" \
    '[[ $r == 0 && "${__FV_FM_EP[*]-}" == "$J/stubborn-mnt" && ${__FV_FM_EM[0]-} == "not deleted (cancelled)" && ${__FV_FM_EH[0]-} == fv.fm._delRetry && ${__FV_FM_EH[2]-} == "$J/stubborn-mnt" ]] && there "$J/stubborn-mnt"' \
    "rc $r EP [${__FV_FM_EP[*]-}] EM [${__FV_FM_EM[*]-}] EH [${__FV_FM_EH[*]-}]"
"$REALRM" -f -- "$FB/.stub-on" "$R/ask.log"
ANS=(0)
fv.fm._eretry; r=$?
fv.fm._delYdrop
A2=(); if [[ -f $R/ask.log ]]; then mapfile -d '' -t A2 < "$R/ask.log"; fi
ok "… Retry after the delete returned: asked again (the Yes is not held any more), Yes: deleted, the list empty" '[[ $r == 0 && ${#A2[@]} == 1 && ${#__FV_FM_EP[@]} == 0 ]] && gone "$J/stubborn-mnt"' "rc $r asks ${#A2[@]} EP [${__FV_FM_EP[*]-}]"
fx d:mnt1 f:mnt1/x d:stubborn-mnt f:stubborn-mnt/x
: > "$FB/.stub-on"
ANS=(0 0)
EERETRY='"$REALRM" -f -- "$FB/.stub-on"; ANS=()'
IT=("$J/mnt1" "$J/stubborn-mnt")
del IT "$J"
ok "… Retry in the error box (the delete still running: its Yes held): the same answer, no question again; deleted, the list empty; the Yes fds closed at the end" \
    '[[ $RC == 0 && ${#ASKS[@]} == 2 && ${#EP[@]} == 0 && ${#__FV_FM_DYF[@]} == 0 ]] && gone "$J/mnt1" "$J/stubborn-mnt"' "rc $RC asks ${#ASKS[@]} EP [${EP[*]-}] EM [${EM[*]-}]"
fx d:stubborn-mnt f:stubborn-mnt/x
"$REALRM" -f -- "$R/replaced"
: > "$FB/.stub-on"
ANS=(0)
EERETRY='"$REALRM" -f -- "$FB/.stub-on"; "$REALRM" -rf -- "$J/stubborn-mnt"; "$REALMKDIR" -- "$J/stubborn-mnt"; printf other > "$J/stubborn-mnt/y" && : > "$R/replaced"; ANS=(1)'
IT=("$J/stubborn-mnt")
del IT "$J"
EERETRY=''
kt_test_start "… the folder replaced by another of the same name before the Retry: its Yes does not hold (not that folder): asked again, No keeps the new one"
if [[ $RC == 0 && ${#ASKS[@]} == 2 && ${#EP[@]} == 0 && $(cat "$J/stubborn-mnt/y" 2>/dev/null) == other ]]; then kt_test_pass ok
elif [[ ! -e $R/replaced ]]; then kt_test_pass "SKIP: ENV a folder held open cannot be replaced here"
else kt_test_fail "rc $RC asks ${#ASKS[@]} EP [${EP[*]-}] EM [${EM[*]-}] y [$(cat "$J/stubborn-mnt/y" 2>&1)]"; fi
"$REALRM" -f -- "$FB/.stub-on"
fbmode gnu
__FV_FM_JRX='' __FV_FM_JRP=''
: > "$FB/.mnt-on"
fx d:mnt1 f:mnt1/x f:plain
ANS=(0)
IT=("$J/mnt1" "$J/plain")
del IT "$J"
"$REALRM" -f -- "$FB/.mnt-on"
rmb
ok "GNU rm (--one-file-system, --preserve-root=all): the question all the same (an rm may take the flag and ignore it); Yes; the item rm stopped at (a mount point inside) stays: 'holds a mount point', rm's message for display" \
    '[[ $RC == 0 && ${#ASKS[@]} == 1 && "${EP[*]-}" == "$J/mnt1" && ${EM[0]} == "holds a mount point" && ${ET[0]} == *"different device"* && ${RMB[0]} == "rm|-rf|--one-file-system|--preserve-root=all|--|./mnt1|./plain|" ]] && gone "$J/plain"' \
    "asks [${ASKS[*]-}] EP [${EP[*]-}] EM [${EM[*]-}] ET [${ET[*]-}] RMB [${RMB[*]-}]"
fbmode uu
__FV_FM_JRX='' __FV_FM_JRP=''
# (probed first, as F8 does: the flag known before the question)
fv.fm._delRx || :
: > "$FB/.mnt-on"
fx d:mnt1 f:mnt1/x f:plain
ANS=(1)
IT=("$J/mnt1" "$J/plain")
del IT "$J"
"$REALRM" -f -- "$FB/.mnt-on"
ok "uutils-like rm (takes --one-file-system, ignores it): still the question; No keeps mnt1 whole (not listed: 'Deleted 1'), plain deleted" \
    '[[ $RC == 0 && $__FV_FM_JRX == --one-file-system && ${#ASKS[@]} == 1 && ${#EP[@]} == 0 && "${EE[*]-}" == "Deleted 1" ]] && after plain' "JRX [$__FV_FM_JRX] asks ${#ASKS[@]} EP [${EP[*]-}] EE [${EE[*]-}] $FMT_DIFF"
fbmode bsd
__FV_FM_JRX='' __FV_FM_JRP=''
fx d:mnt1 f:mnt1/x
ANS=(0)
IT=("$J/mnt1")
del IT "$J"
rmb
ok "BSD rm: -x in the batch (no --preserve-root=all), the question all the same" '[[ $RC == 0 && ${#ASKS[@]} == 1 && ${RMB[0]-} == "rm|-rf|-x|--|./mnt1|" ]] && gone "$J/mnt1"' "RMB [${RMB[*]-}]"
fx f:one
fbmode gnu
__FV_FM_JRX=--one-file-system
IT=("$J/one")
del IT "$J"
RL=()
mapfile -d '' -t RL < "$FB/rm.log"
n=0; for w in "${RL[@]}"; do if [[ $w == @@ ]]; then n=$(( n + 1 )); fi; done
ok "the flag known (JRX): no probe again, one rm call (the batch)" '[[ $RC == 0 && $n == 1 && ${RL[1]-} == -rf && ${RL[2]-} == --one-file-system ]] && gone "$J/one"' "calls $n [${RL[*]-}]"
# (an item that is itself a mount point: JX 2)
MNT='' MNT2='*mp*'
fbmode gnu
: > "$FB/.stub-on"
fx d:stubborn-mp f:stubborn-mp/x
ANS=(0)
IT=("$J/stubborn-mp")
del IT "$J"
"$REALRM" -f -- "$FB/.stub-on"
ok "an item that is itself a mount point (JX 2): 'Folder … is a mount point' asked; Yes, rm cannot: listed 'is a mount point'" \
    '[[ $RC == 0 && ${ASKS[0]-} == "Folder stubborn-mp is a mount point (another file system): what is on it may be deleted too. Delete it?" && "${EP[*]-}" == "$J/stubborn-mp" && ${EM[0]-} == "is a mount point" ]]' "asks [${ASKS[*]-}] EP [${EP[*]-}] EM [${EM[*]-}]"
MNT2=''
kt_test_start "the scan's records (fv.fm._jrec, -printf): TOP's device first; an item on another device than TOP is JX 2, an entry on another than its item JX 1"
(
    __FV_FM_JPF=1 __FV_FM_JR[sj]=-1 __FV_FM_JR[sd]='' __FV_FM_JR[td]='' __FV_FM_JR[ents]=2
    __FV_FM_JI=(0 1) __FV_FM_JIP=(/x/a /x/b) __FV_FM_JX=(0 0) __FV_FM_JE=(1 1) __FV_FM_JZ=(0 0)
    for l in 'T 5' '0 7 d' '1 7 f3' '0 5 d' '1 9 d' '1 5 f2'; do fv.fm._jrec "$l"; done
    printf '%s|%s|%s' "${__FV_FM_JX[*]}" "${__FV_FM_JE[*]}" "${__FV_FM_JR[td]}" > "$R/jrec"
)
if [[ $(< "$R/jrec") == '2 1|2 3|5' ]]; then kt_test_pass ok; else kt_test_fail "JX|JE|td [$(< "$R/jrec")]"; fi
MNT=''
fbmode gnu
__FV_FM_JRX=''
fx d:a f:a/x d:stubborn1 f:stubborn1/x f:b
: > "$FB/.stub-on"
IT=("$J/a" "$J/stubborn1" "$J/b")
del IT "$J"
ok "Retry, headless: an item rm cannot remove is listed (rc 0, 'not deleted', rm's message), the rest deleted, errEnd 'Deleted 3'" \
    '[[ $RC == 0 && "${EP[*]-}" == "$J/stubborn1" && ${EM[0]} == "not deleted" && ${ET[0]} == "Operation not permitted" && "${EE[*]-}" == "Deleted 3" ]] && gone "$J/a" "$J/b"' "EP [${EP[*]-}] EM [${EM[*]-}] ET [${ET[*]-}] EE [${EE[*]-}]"
fv.fm._eretry; r=$?
ok "… a Retry while it still cannot: listed again, its hook again" '[[ $r == 0 && "${__FV_FM_EP[*]-}" == "$J/stubborn1" && ${__FV_FM_EH[0]-} == fv.fm._delRetry ]] && there "$J/stubborn1"'
rm -f -- "$FB/.stub-on"
fv.fm._eretry; r=$?
ok "… a Retry once it can: deleted, the list empty" '[[ $r == 0 && ${#__FV_FM_EP[@]} == 0 ]] && gone "$J/stubborn1"'
fx f:stubborn2=data
KD=(f)
: > "$FB/.stub-on"
IT=("$J/stubborn2")
del IT "$J" KD
"$REALRM" -f -- "$FB/.stub-on" "$J/stubborn2"
mkdir -p -- "$J/stubborn2/in"; printf keep > "$J/stubborn2/in/x"
fv.fm._eretry; r=$?
ok "a Retry keeps the kinds: a file rm could not remove, a full folder by the Retry: refused (it changed after the question), its file kept" \
    '[[ $RC == 0 && $r == 0 && "${__FV_FM_EP[*]-}" == "$J/stubborn2" && ${__FV_FM_EM[0]-} == "refused: it changed after the question" && $(< "$J/stubborn2/in/x") == keep ]]' "rc $RC $r EP [${__FV_FM_EP[*]-}] EM [${__FV_FM_EM[*]-}]"
fv.fm.errNew
PATH=${PATH#"$FB:"}
rxreset

kt_test_section "023: Retry never weaker, the folder pinned, links, roots, fds"
# (H1: a refusal is never retried)
fx d:sw f:sw/inner=v
IT=("$J/sw") KD=(l)
del IT "$J" KD
ok "an item refused at the re-check (KINDS l, a real folder now): listed; the hook marks it refused (x and the reason)" \
    '[[ $RC == 0 && "${EP[*]-}" == "$J/sw" && ${EM[0]} == "refused: it changed after the question" && "${__FV_FM_EH[*]}" == "fv.fm._delRetry $J $J/sw x refused: it changed after the question" ]] && after' "EP [${EP[*]-}] EH [${__FV_FM_EH[*]}]"
fv.fm._eretry; r=$?
ok "… Retry (fv.fm._eretry): not run, listed again with its reason, the hook again; the folder and its file there" \
    '[[ $r == 0 && "${__FV_FM_EP[*]-}" == "$J/sw" && ${__FV_FM_EM[0]-} == "refused: it changed after the question" && ${__FV_FM_EH[2]-} == "$J/sw" && ${__FV_FM_EH[3]-} == x ]] && after' "rc $r EP [${__FV_FM_EP[*]-}] EM [${__FV_FM_EM[*]-}] EH [${__FV_FM_EH[*]}]"
fv.fm.errNew
fx f:x
IT=("$J/ghost")
del IT "$J"
printf back > "$J/ghost"
fv.fm._eretry; r=$?
ok "… an item gone at the re-check, back by the Retry: listed again as it was ('it is no longer there'), never run — it stays" \
    '[[ $RC == 0 && $r == 0 && "${__FV_FM_EP[*]-}" == "$J/ghost" && ${__FV_FM_EM[0]-} == "it is no longer there" && $(< "$J/ghost") == back ]]' "rc $RC $r EP [${__FV_FM_EP[*]-}] EM [${__FV_FM_EM[*]-}]"
fv.fm.errNew
fx d:sw f:sw/inner=v
L=("$J/sw")
r1=0; fv.fm._delRetry "$J" L || r1=$?
r2=0; fv.fm._delRetry "$J" "$J/sw" d L || r2=$?
ok "… the hook asked about a path it does not know: listed ('not one this delete asked about'), not run; a triple cut short: rc 1" \
    '[[ $r1 == 0 && "${__FV_FM_EP[*]-}" == "$J/sw" && ${__FV_FM_EM[0]-} == "refused: not one this delete asked about" && $r2 == 1 ]] && after' "rc $r1 $r2 EP [${__FV_FM_EP[*]-}] EM [${__FV_FM_EM[*]-}]"
fv.fm.errNew

# (M1: the folder's path swapped while the job runs — renamed, a link to a folder outside made at its path)
OUT2=$TMP/out2
mko2() { "$REALRM" -rf -- "$OUT2"; mkdir -p -- "$OUT2"; printf PRECIOUS > "$OUT2/b"; }
unp() { "$REALRM" -f -- "$J/p" 2>/dev/null; if [[ -L $J/p ]]; then rmdir -- "$J/p" 2>/dev/null || :; fi; }
mko2
fx d:p f:p/a=1 f:p/b=2
printf '%s\n%s\n' "$J/p" "$OUT2" > "$FB/swapdir"
fbmode swapdir
__FV_FM_JMN=1
IT=("$J/p/a" "$J/p/b") KD=(f f)
PATH="$FB:$PATH" del IT "$J/p" KD
__FV_FM_JMN=200
kt_test_start "the folder's path swapped between batches (renamed, a link to a folder outside at its path): the next batch not run, nothing outside deleted; b listed 'not deleted: its folder is no longer the one it was asked in'"
if [[ $(cat "$OUT2/b" 2>&1) != PRECIOUS ]]; then kt_test_fail "the file outside was deleted: [$(ls -la "$OUT2" 2>&1)]"
elif [[ ! -f $FB/.linked ]]; then kt_test_pass "SKIP: ENV no link could be made at the folder's path [$(cat "$FB/swap.err" 2>/dev/null)]"
elif [[ -f $J/p-old/b && ! -e $J/p-old/a && "${EP[*]-}" == "$J/p/b" && ${EM[0]-} == "not deleted: its folder is no longer the one it was asked in" ]]; then kt_test_pass ok
else kt_test_fail "rc $RC EP [${EP[*]-}] EM [${EM[*]-}] old [$(ls "$J/p-old" 2>&1)]"; fi
unp
mko2
fx d:p f:p/a=1 f:p/b=2
fbmode swapdir
PATH="$FB:$PATH" del IT "$J/p" KD
kt_test_start "… swapped in the middle of a batch (after its first operand): nothing outside deleted, a and b gone from the folder (whatever its name), nothing listed"
if [[ $(cat "$OUT2/b" 2>&1) != PRECIOUS ]]; then kt_test_fail "the file outside was deleted: [$(ls -la "$OUT2" 2>&1)]"
elif [[ ${#EP[@]} == 0 ]] && gone "$J/p-old/a" "$J/p-old/b" && { [[ -L $J/p ]] || gone "$J/p/a" "$J/p/b"; }; then
    if [[ -f $FB/.linked ]]; then kt_test_pass "swapped (the batch's folder held by its working folder)"; else kt_test_pass "not swapped: $(cat "$FB/swap.err" 2>/dev/null)"; fi
else kt_test_fail "rc $RC EP [${EP[*]-}] EM [${EM[*]-}] p [$(ls "$J/p" 2>&1)] old [$(ls "$J/p-old" 2>&1)]"; fi
unp
"$REALRM" -rf -- "$OUT2"
fbmode gnu

# (links whose targets are the jail, an ancestor; one rm cannot remove)
# mkls LINK TARGET — a link: native, else a junction on the Windows runtimes,
# else the system's ln -s (never a copy). rc 1: none
mkls() {
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then return 0; fi
    if (( WIN )); then
        MSYS2_ARG_CONV_EXCL='*' "$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe" /c "mklink /J $(cygpath -w "$1") $(cygpath -w "$2")" >/dev/null 2>&1 </dev/null
    else ln -s -- "$2" "$1" 2>/dev/null; fi
    [[ -L $1 ]]
}
rml() { "$REALRM" -f -- "$1" 2>/dev/null; if [[ -L $1 ]]; then rmdir -- "$1" 2>/dev/null || :; fi; }
fx d:in f:in/a
if mkls "$J/lj" "$J"; then
    fmt_manifest "$J" M0
    IT=("$J/lj") KD=(l)
    del IT "$J" KD
    ok "a link in the jail to the jail itself: only the link goes, the jail and its files stay" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && gone "$J/lj" && [[ -f $J/in/a ]]' "rc $RC EP [${EP[*]-}] EM [${EM[*]-}]"
    rml "$J/lj"
else kt_test_start "a link in the jail to the jail"; kt_test_pass "$NOLINK"; fi
fx d:in f:in/a
if mkls "$J/in/la" "$J"; then
    unset KFM_JAIL
    IT=("$J/in/la") KD=(l)
    del IT "$J/in" KD
    export KFM_JAIL=$JAILV
    ok "no jail, a link to an ancestor of its folder: only the link goes (S7 keeps real folders, not links)" '[[ $RC == 0 && ${#EP[@]} == 0 && -f $J/in/a ]] && gone "$J/in/la"' "rc $RC EP [${EP[*]-}] EM [${EM[*]-}]"
    rml "$J/in/la"
else kt_test_start "a link to an ancestor"; kt_test_pass "$NOLINK"; fi
fx d:soon
if mkls "$J/stubborn-dl" "$J/soon"; then
    rmdir -- "$J/soon"
    : > "$FB/.stub-on"
    IT=("$J/stubborn-dl") KD=(l)
    PATH="$FB:$PATH" del IT "$J" KD
    "$REALRM" -f -- "$FB/.stub-on"
    ok "a dangling link rm cannot remove: listed 'not deleted' (it is there: -L)" '[[ $RC == 0 && "${EP[*]-}" == "$J/stubborn-dl" && ${EM[0]-} == "not deleted" ]]' "rc $RC EP [${EP[*]-}] EM [${EM[*]-}]"
    rml "$J/stubborn-dl"
else kt_test_start "a dangling link rm cannot remove"; kt_test_pass "$NOLINK"; fi

# (roots: a share's root reaches only fv.fm._root — the walk a seam that lists nothing; the re-check alone, nothing run)
kt_test_start "S7: a share's root (//localhost/C\$) refused as a root, the walk finding no ancestor (a seam); fv.fm._delChk only"
if (( ! WIN )) || ! [[ -d //localhost/C\$ ]]; then kt_test_pass "SKIP: ENV no share root here (the Windows runtimes' //HOST/SHARE)"
else
    (
        unset KFM_JAIL
        WKFAKE=1 __FV_FM_DRV=()
        __fvmd_it=('//localhost/C$') __fvmd_kd=('') __fvmd_ok=(0) __fvmd_ref=''
        declare -A __fvmd_rf=()
        PATH=''
        fv.fm._delChk
        printf '%s|%s' "${__fvmd_ok[*]-}" "${__fvmd_rf[k//localhost/C$]-}" > "$R/m09"
    ) 2>"$R/m09.err"
    if [[ $(< "$R/m09") == '|refused: a folder that holds this panel, or a root' ]]; then kt_test_pass ok; else kt_test_fail "[$(< "$R/m09")] err [$(< "$R/m09.err")]"; fi
fi

# (fds: none left behind)
# nfd — REPLY = the fds this shell has open (/proc/PID/fd), '' where it cannot tell
nfd() { local f; REPLY=''; if [[ -d /proc/$BASHPID/fd ]]; then REPLY=0; for f in /proc/"$BASHPID"/fd/*; do REPLY=$(( REPLY + 1 )); done; fi; }
nfd; n1=$REPLY
__FV_FM_FDP=$TMP/nofd
fv.fm._hold "$J"; h=$REPLY
__FV_FM_FDP=/dev/fd
nfd; n2=$REPLY
kt_test_start "fv.fm._hold where FDP/FD is not the folder it opened (a seam): '' and that fd closed"
if [[ -z $n1 ]]; then kt_test_pass "SKIP: ENV no /proc/PID/fd here"
elif [[ -z $h && $n1 == "$n2" ]]; then kt_test_pass ok
else kt_test_fail "REPLY [$h] fds $n1 -> $n2"; fi
fx d:mnt1 f:mnt1/x f:plain
MNT='*mnt*' ANS=(0)
nfd; n1=$REPLY
IT=("$J/mnt1" "$J/plain")
del IT "$J"
nfd; n2=$REPLY
MNT=''
kt_test_start "a delete with a held folder and a Yes held: both fds closed when it returns"
if [[ -z $n1 ]]; then kt_test_pass "SKIP: ENV no /proc/PID/fd here"
elif [[ $RC == 0 && ${#ASKS[@]} == 1 && $n1 == "$n2" ]] && gone "$J/mnt1" "$J/plain"; then kt_test_pass ok
else kt_test_fail "rc $RC asks ${#ASKS[@]} fds $n1 -> $n2"; fi
fv.fm.errNew

kt_test_section "023: cancel, bad calls"
fx f:c1 f:c2 f:c3 f:c4 f:c5 d:keep
fv.fm._load 0 "$J" || exit 1
fmt_slow_tools "$TMP/slow" 0.4 rm || exit 1
IT=("$J/c1" "$J/c2" "$J/c3" "$J/c4" "$J/c5")
TICK='if [[ ${__FV_FM_JR[q]} == 0 ]] && grep -q "^done rm 1 .*/c1 " "$TMP/slow/slow.log"; then fv.fm._jcancel; fi'
PATH="$TMP/slow:$PATH" del IT "$J"
TICK=''
mapfile -t SL < "$TMP/slow/slow.log"
ok "cancel after the first item (a slow rm, one item at a time): rc 3, c1 gone, c2-c5 there and listed 'not deleted (cancelled)', the job closed, errEnd 'Deleted 5'" \
    '[[ $RC == 3 && "${EP[*]-}" == "$J/c2 $J/c3 $J/c4 $J/c5" && ${EM[0]} == "not deleted (cancelled)" && ${__FV_FM_JR[st]} == idle && "${EE[*]-}" == "Deleted 5" ]] && gone "$J/c1" && there "$J/c2" "$J/c3" "$J/c4" "$J/c5"' \
    "rc $RC EP [${EP[*]-}] slow [${SL[*]}]"
ok "… the panel's model read again: c1 gone from it, the rest there" '[[ " ${__FMFV_0_dn[*]} " != *" c1 "* && " ${__FMFV_0_dn[*]} " == *" c2 "* && " ${__FMFV_0_dn[*]} " == *" c5 "* ]]' "[${__FMFV_0_dn[*]}]"
: > "$TMP/slow/slow.log"
TICK='if [[ ${__FV_FM_JR[q]} == 0 ]] && grep -q "^done rm 1 .*/c2 " "$TMP/slow/slow.log"; then fv.fm._jcancel; fi'
r=0
PATH="$TMP/slow:$PATH" fv.fm._eretry || r=$?
TICK=''
ok "… Retry, cancelled after its first item: c2 gone and not listed (the hook's list the whole truth: rc 0 when cancelled while deleting), c3-c5 listed again" \
    '[[ $r == 0 && "${__FV_FM_EP[*]-}" == "$J/c3 $J/c4 $J/c5" && ${__FV_FM_EM[0]} == "not deleted (cancelled)" ]] && gone "$J/c2" && there "$J/c3" "$J/c4" "$J/c5"' "rc $r EP [${__FV_FM_EP[*]-}]"
__FV_FM_D[0]=''
fx f:s1 f:s2
IT=("$J/s1" "$J/s2" "$J/s1/..")
TICK='if [[ ${__FV_FM_JR[q]} == 1 ]]; then fv.fm._jcancel; fi'
del IT "$J"
TICK=''
ok "cancel during the scan: rc 1, nothing deleted, the job closed; the refused item listed all the same (errEnd 'Deleted 3')" \
    '[[ $RC == 1 && "${EP[*]-}" == "$J/s1/.." && ${EM[0]-} == "refused: . or .." && "${EE[*]-}" == "Deleted 3" && ${__FV_FM_JR[st]} == idle ]] && after' "rc $RC EP [${EP[*]-}] EE [${EE[*]-}]"
IT=("$J/s1")
del 'bad name' "$J"; r1=$RC
del IT "$J" 'x y'; r2=$RC
del __fvm_x "$J"; r3=$RC
fv.fm.jobNew Busy
del IT "$J"; r4=$RC
fv.fm.jobEnd
ok "a bad call: ITEMS / KINDS not a name, a __fvm… name, a job open: rc 2, nothing run" '[[ "$r1 $r2 $r3 $r4" == "2 2 2 2" ]] && after' "$r1 $r2 $r3 $r4"
fv.fm.errNew

kt_test_section "023: F8 in kfm (fm_run, the keys, their end)"
ASTUB=0
# the state after F8 (fv.fm._delete wrapped): the dump (fm_navlib's), the
# panels' names, the error list; the fds open before and after it (fd.txt)
# and the Retry hook it left (eh.txt)
eval "t_dl_$(declare -f fv.fm._delete)"
fv.fm._delete() {
    local t_n1
    nfd; t_n1=$REPLY
    t_dl_fv.fm._delete "$@"
    nfd; printf '%s %s' "$t_n1" "$REPLY" > "$R/fd.txt"
    printf '%s' "${__FV_FM_EH[*]-}" > "$R/eh.txt"
    dump "$R/d.1"
    printf '%s\0' "${__FMFV_0_dn[@]}" > "$R/n0.bin"
    printf '%s\0' "${__FMFV_1_dn[@]}" > "$R/n1.bin"
    : > "$R/ep.bin"; : > "$R/em.bin"
    if (( ${#__FV_FM_EP[@]} )); then printf '%s\0' "${__FV_FM_EP[@]}" > "$R/ep.bin"; printf '%s\0' "${__FV_FM_EM[@]}" > "$R/em.bin"; fi
}
# AFTER: eval'd when F8's questions are answered (an item swapped meanwhile)
AFTER=''
eval "t_cf_$(declare -f fv.fm._confirm)"
fv.fm._confirm() { local r=0; t_cf_fv.fm._confirm "$@" || r=$?; if [[ -n $AFTER ]]; then eval "$AFTER"; fi; return "$r"; }
# the progress box's rows (fv.fm._jset: K TEXT)
eval "t_jset_$(declare -f fv.fm._jset)"
fv.fm._jset() { printf '%s\0' "$1$2" >> "$R/jset.log"; t_jset_fv.fm._jset "$@"; }
# the error box: its summary and rows into edlg.log; EDLG eval'd at its
# first call, which then answers Retry (1)
EDLG=''
eval "t_ed_$(declare -f fv.fm._edlg)"
fv.fm._edlg() {
    printf '%s\0' "$1 $2 ${#__FV_FM_EP[@]}" ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"} >> "$R/edlg.log"
    if [[ -n $EDLG ]]; then eval "$EDLG"; EDLG=''; return 1; fi
    t_ed_fv.fm._edlg "$@"
}
# kui KEY… — kfm on DIRS with the keys and no F10 (their end ends it: rc
# 255); DUMP, N0, N1, XP / XM (the error list), ASK2 (the questions), JS
# (the box's rows), ED (the error box's calls)
DIRS=("$J" "$J") KARGS=()
kui() {
    rm -f -- "$R"/d.1 "$R"/n0.bin "$R"/n1.bin "$R"/ep.bin "$R"/em.bin "$R"/ask.log "$R"/jset.log "$R"/edlg.log "$R"/fd.txt "$R"/eh.txt "$R"/post.done "$FVW_TMP"/snap.*
    fm_keys "$FVW_TMP/k.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys "$FVW_TMP/k.keys" ${KARGS[@]+"${KARGS[@]}"} "${DIRS[@]}"
    DUMP=() N0=() N1=() XP=() XM=() ASK2=() JS=() ED=()
    getd "$R/d.1"
    local v f
    for v in N0:n0 N1:n1 XP:ep XM:em ASK2:ask JS:jset ED:edlg; do
        f=$R/${v#*:}.bin
        if [[ ${v#*:} == ask || ${v#*:} == jset || ${v#*:} == edlg ]]; then f=$R/${v#*:}.log; fi
        if [[ -f $f ]]; then mapfile -d '' -t "${v%%:*}" < "$f"; fi
    done
}
inl() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [[ $x == "$2" ]]; then return 0; fi; done; return 1; }

fx f:a.txt f:b.txt f:c.txt d:full f:full/in d:empty
# rows: .. empty/ full/ a.txt b.txt c.txt
SNAP=$FVW_TMP/snap
kui down down down f8 raw:y
SNAP=''
ok "F8 on a.txt, Y: deleted, the rest as it was; the focus on its neighbour b.txt; both panels read again" \
    '[[ ${DUMP[18]-} == b.txt && " ${N0[*]-} " != *" a.txt "* && " ${N1[*]-} " != *" a.txt "* && ${#XP[@]} == 0 && "${ASK2[0]-}" == "Delete a.txt?" ]] && after a.txt' "dump [${DUMP[*]-}] n0 [${N0[*]-}] n1 [${N1[*]-}] XP [${XP[*]-}] ask [${ASK2[*]-}] $FMT_DIFF"
boxtext 1
ok "… the question's box shows the note: it cannot be undone, a cancel keeps the rest (and, find seeing mount points or a proven flag, nothing on them)" \
    '[[ $REPLY == *Deletea.txt?* && $REPLY == *cannotbeundone* && $REPLY == *therest* ]] && { [[ $REPLY != *kfmcannottell* ]] || (( ! __FV_FM_JPF )); }' "[$REPLY]"
FDN=$(< "$R/fd.txt")
ok "… F8's fds closed when it returns (the folder it held: the count as before)" '[[ $FDN == " " || ${FDN% *} == "${FDN#* }" ]]' "[$FDN]"
ok "… the box's rows: 'Deleting…', then 'N of N'" 'inl JS "0Deleting…" && inl JS "11 of 1"' "rows [${JS[*]-}]"
fx f:a.txt f:b.txt f:c.txt d:full f:full/in d:empty
kui down down down ins ins f8 raw:y
ok "a.txt and b.txt marked, the focus moved on to c.txt: the marked ones deleted, c.txt not; the focus stays on c.txt" \
    '[[ ${DUMP[18]-} == c.txt && "${ASK2[0]-}" == "Delete 2 files?" ]] && after a.txt b.txt' "dump [${DUMP[*]-}] ask [${ASK2[*]-}] $FMT_DIFF"
fx f:a.txt d:full f:full/in d:empty
kui down down f8 raw:y raw:y
ok "a non-empty folder: Yes, Yes: deleted with its contents, the focus on its neighbour a.txt" '[[ ${DUMP[18]-} == a.txt && ${#ASK2[@]} == 2 ]] && after full' "dump [${DUMP[*]-}] ask [${ASK2[*]-}] $FMT_DIFF"
fx f:a.txt d:full f:full/in d:empty
kui down down f8 raw:y enter
ok "… Yes, then No (Enter) on 'is not empty': nothing deleted" 'after'
kui f8 raw:y
ok "F8 on '..': no question, nothing deleted" '[[ ${#ASK2[@]} == 0 ]] && after'
fx f:a.txt f:b.txt d:sw f:sw/in
if mkl "$TMP/lkprobe" "$O/x"; then
    rm -f -- "$TMP/lkprobe"
    AFTER='rm -rf -- "$J/sw"; mkl "$J/sw" "$O/x" >/dev/null'
    # rows: .. sw/ a.txt b.txt
    kui down ins ins f8 raw:y raw:y
    AFTER=''
    ok "sw (a folder) and a.txt marked, sw swapped for a link to a folder outside after the question: sw refused into the list, a.txt deleted, the link and its target stay" \
        '[[ "${XP[*]-}" == "$J/sw" && ${XM[0]-} == "refused: it changed after the question" && -L $J/sw ]] && gone "$J/a.txt" && fmt_tree_diff "$O" OB' "XP [${XP[*]-}] XM [${XM[*]-}] ask [${ASK2[*]-}]"
    rm -f -- "$J/sw"; if [[ -e $J/sw ]]; then rmdir -- "$J/sw" 2>/dev/null || :; fi
else kt_test_start "an item swapped for a link after the question"; kt_test_pass "$NOLINK"; fi
fmt_tree "$J" d:pf f:pf/a=old f:pf/b=old >/dev/null
DIRS=("$J/pf" "$J")
AFTER='mv -- "$J/pf" "$J/pf-old"; fmt_tree "$J" d:pf f:pf/a=new >/dev/null'
kui down f8 raw:y
AFTER=''
DIRS=("$J" "$J")
kt_test_start "the panel's folder renamed and another made at its path after the question: its a refused (the held folder), nothing deleted in either"
if [[ "${XP[*]-}" == "$J/pf/a" && ${XM[0]-} == "refused: its folder is no longer the one it was asked in" && $(< "$J/pf/a") == new && -f $J/pf-old/a ]]; then kt_test_pass ok
elif (( ! FDOK )); then kt_test_pass "SKIP: ENV /dev/fd/N is not the folder just opened here (the path check only: the new folder's a is deleted)"
else kt_test_fail "XP [${XP[*]-}] XM [${XM[*]-}] new [$(cat "$J/pf/a" 2>&1)] old [$(ls "$J/pf-old" 2>&1)]"; fi
rm -rf -- "$J/pf" "$J/pf-old"
fx f:a.txt f:stubborn1 f:c.txt
PATH="$FB:$PATH"
__FV_FM_JRX=''
fbmode gnu
: > "$FB/.stub-on"
EDLG='rm -f -- "$FB/.stub-on"'
kui down down down f8 raw:y
EDLG=''
PATH=${PATH#"$FB:"}
ok "Retry through the error box: 'Deleted 1 of 1; stubborn1' first, then (the fake rm now removes it) the retry deleted it and the box was not needed again" \
    '[[ ${ED[0]-} == "Deleted 1 1" && ${ED[1]-} == "$J/stubborn1" && ${#ED[@]} == 2 && ${#XP[@]} == 0 ]] && after stubborn1' "ED [${ED[*]-}] XP [${XP[*]-}] $FMT_DIFF"
rm -f -- "$FB/.stub-on"
rxreset

fx f:a.txt f:stubborn1
PATH="$FB:$PATH"
fbmode gnu
: > "$FB/.stub-on"
# rows: .. a.txt stubborn1; Enter closes the error box
kui down down f8 raw:y enter
PATH=${PATH#"$FB:"}
"$REALRM" -f -- "$FB/.stub-on"
FDN=$(cat "$R/fd.txt" 2>/dev/null)
EHT=$(cat "$R/eh.txt" 2>/dev/null)
ok "F8 on an item rm cannot remove, the error box closed: once F8 returns no Retry hook names its held folder (FDP/FD), its fd closed" \
    '[[ -f $R/eh.txt && $EHT != *"$__FV_FM_FDP/"* && ( $FDN == " " || ${FDN% *} == "${FDN#* }" ) ]] && [[ -e $J/stubborn1 ]]' "EH [$EHT] fds [$FDN] ED [${ED[*]-}] ls [$(ls "$J")]"
rxreset
# (critic M2: the panel's kind is what the question saw — a file there turned into a full folder before F8)
fx f:a.txt f:out
POST='if [[ ! -e $R/post.done ]]; then : > "$R/post.done"; "$REALRM" -f -- "$J/out"; mkdir -p -- "$J/out/deep"; printf precious > "$J/out/deep/data"; fi'
# rows: .. a.txt out (both files to the panel)
kui down down f8 raw:y
POST=''
ok "a file in the panel that is a non-empty folder by F8 (no 'not empty' question asked): refused (it changed after the question), its contents kept" \
    '[[ ${#ASK2[@]} == 1 && "${ASK2[0]-}" == "Delete out?" && "${XP[*]-}" == "$J/out" && ${XM[0]-} == "refused: it changed after the question" && $(cat "$J/out/deep/data" 2>&1) == precious ]]' \
    "ask [${ASK2[*]-}] XP [${XP[*]-}] XM [${XM[*]-}]"
fx f:a.txt d:empty
AFTER='printf new > "$J/empty/new"'
# rows: .. empty/ a.txt
kui down f8 raw:y
AFTER=''
ok "an empty folder (no 'not empty' question) filled after the question: refused (it changed after the question), the new file kept" \
    '[[ ${#ASK2[@]} == 1 && "${XP[*]-}" == "$J/empty" && ${XM[0]-} == "refused: it changed after the question" && -f $J/empty/new ]]' "ask [${ASK2[*]-}] XP [${XP[*]-}] XM [${XM[*]-}]"
# (H2: find without -printf and no proven flag: the question says kfm cannot tell; L7: a narrow desktop shows it whole)
# scrtext N W H — REPLY = snapshot N's whole screen (W x H), blanks and frames removed, rows joined
scrtext() {
    local -a sv=("${FM_ROW[@]}")
    local sg=$FM_GRID y t=''
    fm_screen "$FVW_TMP/snap.$1" "$2" "$3"
    for (( y = 0; y < $3; y++ )); do t+=${FM_ROW[y]-}; done
    FM_ROW=("${sv[@]}") FM_GRID=$sg
    REPLY=${t//[ ║│]/}
}
fx f:a.txt
JPF0=$__FV_FM_JPF
__FV_FM_JPF=0 __FV_FM_JRX=-
SNAP=$FVW_TMP/snap KARGS=(--fv-size 40x24)
kui down f8 enter
SNAP='' KARGS=()
__FV_FM_JPF=$JPF0
rxreset
scrtext 1 40 24
ok "find that cannot see mount points (JPF 0), no proven rm flag (JRX -): the question says kfm cannot tell; on a 40x24 desktop the whole note shown (the box grows); No: kept" \
    '[[ $REPLY == *Deletea.txt?* && $REPLY == *cannotbeundone* && $REPLY == *"kfmcannottellherewhetherafolderholdsamountpoint(anotherfilesystem):whatisonitwouldbedeletedtoo."* ]] && after' "[$REPLY]"

fmt_assert_untouched "$TMP/canary"
fmt_same_tree "$O" OB "the folder outside the jail is as it was at the start"
rxleft
ok "no probe folder left in TMPDIR" '[[ -z $REPLY ]]' "[$REPLY]"
kt_test_log "023_Delete.sh completed"
