#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.copy.sh}../../kbool.sh" || return
kk.unit fv.fm.copy || return $__kk_unit_rc

# A part of fv.fm, loaded by fv.fm.sh: `kk.uses fv.fm`, never this unit alone
# (that gives its functions without the rest of kfm). In it:
# copy, names longer than the runtime's, conflicts, move and rename

# ---- copy (stage 18, PLAN §6.2 S1-S6 S8, §6.3, §6.5 row 1, §6.6, §6.8, Q16-b) ------------------
# F5 (cmFmCopy): fv.fm._copy — fv.fm._targets (the marks, else the focused
# entry; `..` never; what S7 keeps may be copied), one box (fv.fm._cpDlg:
# `Copy NAME to:` / `Copy 3 files and 2 folders to:`, the other panel's
# folder in the line, a history of its own), the text read by fv.fm._cpTo,
# then the engine. What T has already: stage 19, "conflicts" below.
#
#   fv.fm.copyItems ITEMS T [NAME [REF [POLICY]]]   the entries of ITEMS (an
#                array by name of absolute paths, no `/` at an end; the same path
#                twice is one) copied into the folder T (absolute), one item
#                also as NAME. REF: /dev/fd/FD, the fd that holds T (a Retry's).
#                POLICY, for a name T has: '' ask (no application: listed),
#                all overwrite, skip, older (overwrite where the source is
#                newer), each ask one by one
#
# 1. T is held open for the whole copy (tjob.hold; every batch first goes
#    to T and runs there only when that is the held folder: tjob.add -c), then
#    checked: a folder, still the held one, in the jail (fv.fm._jailD).
#    Refused: every item listed with the reason, nothing run (rc 1).
# 2. The items (fv.fm._cpChk; again after the scan): a path of an entry,
#    there, in the jail (once per folder, FM-N2), a real folder not T nor one
#    of its physical ancestors (S6; T walked once), not onto itself. T/NAME
#    there (-e or -L): stage 19's (fv.fm._cfKind; fv.fm._cfAll asks). Two items
#    that would be one name in T: the second is refused; T's own file system
#    is asked about every one (fv.fm._cpFold: one that keeps case still takes
#    a short name for the long one's). A folder item that holds two such names
#    is refused whole where T folds names (fv.fm._cpNames, macOS too), before
#    a cp that is not GNU's (fv.fm._cpNames).
# 3. jobStage T (S), tjob.scan (display), batches `cp -R -P -p -v -- ITEMS… S/`
#    (`… ITEM S/NAME`). On the Windows runtimes -v is dropped above CVM (50)
#    scanned entries: they read a pipe line by line, measured with 300 small
#    files at 10 to 110 lines a second, 3 to 50 s of -v around 0.3 to 3 s of
#    cp. The box then shows the batch's items (BTX) and moves by batch.
# 4. What came out (FM-N3: the tool's words decide nothing). A batch of
#    status 0 without a message: its items are complete. Every other's are compared
#    with their staged copies (fv.fm._cpVerify: ttreecmp.read, ttreecmp.compare): a
#    file item not whole is not placed; a folder item without some of its
#    entries is placed without them and listed (`copied without 2 entries:
#    …`), an inner copy of another size or kind removed from S first
#    (fv.fm._cpFix: no truncated file is ever placed); an item whose copy
#    could not be read whole is not placed. A full disk: the compare's files
#    need room too, so a small file kept in S from the start is emptied first.
# 5. Q16-b (b), fv.fm._cpFix: a source link whose copy is missing is made
#    with `ln -s -n -- TARGET STAGED` (nativestrict makes none whose target is
#    not there yet: cp may have come to the link before its target), again
#    while a round makes any; one left is listed with its target and why.
#    Targets are read with find's %l, NUL-ended (ttreecmp.findPrints). The folders 4. and
#    5. changed get their source's time back (touch -r).
# 6. The finish (fv.fm._cpFinish): T still the held folder; a T/NAME that
#    appeared stays, its item too; `mv -n -- S/NAME… T/` (stage 19: and into
#    the folders merged, `mv -f` for what is replaced). A staged folder its
#    owner cannot write (0555: Linux and the BSDs refuse to rename it into
#    another folder) gets u+w before and loses it after, cancelled or not.
#    On the Windows runtimes what is not placed is tried a few times more.
#    What the folders hold then decides (T still the held one: else nothing
#    counts as placed): in S and T/NAME there: `appeared in
#    the target during the copy`; in S: cancelled, or not moved; gone from S
#    and in T: placed.
# 7. Cancelled before the finish: S removed, T as it was; in the finish: the
#    items placed by then are complete, the rest not there. Listed `not
#    copied (cancelled)`; the list is not shown when the cancel was the answer
#    to a question about what is in T and nothing else is in it.
# 8. Placed whole: unmarked in the panel it came from (fv.fm._copy). A status
#    that is not 0 with nothing missing (a time or an owner not kept), a
#    staging folder that could not be removed, a T that moved: a box (CPN).
#    Both panels read again, fv.fm.errEnd (but 7.). Retry (fv.fm._cpRetry): the same T
#    (its fd), the same NAME, every check again (a folder placed incomplete is
#    a merge now), every question too: of the answers only `skip` is kept; what
#    a check refused is listed again, not run. No Retry where T could not be held.
#
# Out of a plugin's panel (F5 there): "out of a plugin" in fv.fm.plug.sh. Its items go by
# fv.fm.moveItems, and __fvmc_un, set by its caller alone, makes that speak of a copy.
#
# rc 0 it ran (the list has every failure); 1 nothing copied (T refused, no
# staging folder, cancelled before cp; all listed); 2 a bad call (an item
# inside another too), nothing run;
# 3 cancelled while copying or in the finish.
#
# Its state for the functions below, by dynamic scope: __fvmc_t T, _fd its
# fd ('' none), _s S, _q S as the batches name it (./NAME, they run in T), _n
# NAME; per item _it its path, _nm its name in T, _b its cp batch, _bad why
# it is not placed, _xn / _xt how many entries it lacks and their text, _xu 1
# a folder in it could not be read, _pl 1 placed; _ok the items that go on;
# _rf the reasons of those a Retry only lists; _v the items to compare; _lk /
# _lr links to make and _rk / _rr copies to remove (item, relative path).
# Stage 19: _d T with one `/`, _po POLICY, _sn how many items were skipped;
# per item _mg conflict or merge, _sk 1 something in it was skipped; by path in
# T _an the answers, _id what the file is; _yk _yr _yp _yt the finish's plan
fv.fm.copyItems() {
    local __fvmc_mv=0 __fvmc_w=copy
    fv.fm._cpItems "$@"
}

# fv.fm._cpItems — fv.fm.copyItems and, with _mv 1 (stage 20), fv.fm.moveItems
fv.fm._cpItems() {
    local __fvmc_cx=0
    local -a __fvml_k=() __fvm_lo=()
    local __fvmc_t=${2-} __fvmc_n=${3-} __fvmc_fd='' __fvmc_s='' __fvmc_q='' __fvmc_po=${5-} __fvmc_d='' __fvmc_sn=0 __fvmc_no=0
    local __fvm_own=0 __fvm_r=0 __fvm_k __fvm_p __fvm_n __fvm_w='' RESULT=''
    local -a __fvmc_it=() __fvmc_nm=() __fvmc_ok=() __fvm_hk=() __fvmc_mg=() __fvmc_rt=()
    local __fvm_hf=fv.fm._cpRetry __fvm_v=Copied
    if (( __fvmc_mv )); then __fvm_hf=fv.fm._mvRetry; if [[ -z ${__fvmc_un-} ]]; then __fvm_v=Moved; fi; fi
    local -A __fvmc_rf=() __fvm_sn=()
    if ! fv.fm._mname "${1-}" || tjob.isOpen || ! [[ $__fvmc_po =~ ^(all|skip|older|each)?$ ]]; then return 2; fi
    fv.fm._join "$__fvmc_t" x
    __fvmc_d=${REPLY%x}
    local -n __fvm_ia=$1
    for __fvm_p in ${__fvm_ia[@]+"${__fvm_ia[@]}"}; do
        if [[ -n ${__fvm_sn[k$__fvm_p]+x} ]]; then continue; fi
        __fvm_sn[k$__fvm_p]=1 __fvmc_it+=("$__fvm_p") __fvmc_nm+=("${__fvmc_n:-${__fvm_p##*/}}")
    done
    if (( ! ${#__fvmc_it[@]} )); then return 2; fi
    for __fvm_p in "${__fvmc_it[@]}"; do
        while [[ $__fvm_p == */* ]]; do __fvm_p=${__fvm_p%/*}; if [[ -n ${__fvm_sn[k$__fvm_p]+x} ]]; then return 2; fi; done
    done
    if [[ -n $__fvmc_n ]] && { (( ${#__fvmc_it[@]} > 1 )) || [[ $__fvmc_n == */* ]] || [ "$__fvmc_n" = . ] || [ "$__fvmc_n" = .. ]; }; then return 2; fi
    fv.fm.errNew
    __FV_FM_CPN=() __fvmc_ok=("${!__fvmc_it[@]}")
    if [[ -n ${4-} ]]; then
        tjob.heldNum "$4" || return 2
        __fvmc_fd=$RESULT
    elif [[ -d $__fvmc_t ]] && tjob.hold "$__fvmc_t"; then __fvmc_fd=$RESULT __fvm_own=1; fi
    fv.fm._cpTw
    __fvm_w=$REPLY
    if [[ -n $__fvm_w ]]; then
        for __fvm_p in "${__fvmc_it[@]}"; do fv.fm.errAdd "$__fvm_p" "$__fvm_w"; done
        __fvm_r=1
    else
        # (names longer than the runtime's: after the others, fv.fm._lgCp)
        for __fvm_k in "${__fvmc_ok[@]}"; do if fv.fm._lgIs "${__fvmc_it[__fvm_k]}"; then __fvml_k+=("$__fvm_k"); else __fvm_lo+=("$__fvm_k"); fi; done
        __fvmc_ok=(${__fvm_lo[@]+"${__fvm_lo[@]}"})
        if (( ${#__fvmc_ok[@]} )); then fv.fm._cpChk; fi
        if (( ${#__fvmc_ok[@]} )); then fv.fm._cpRun || __fvm_r=$?; fi
        if (( ${#__fvml_k[@]} )); then
            if (( __fvmc_cx || __fvm_r == 3 )); then fv.fm._cpTxt '' 'not copied (cancelled)'; for __fvm_k in "${__fvml_k[@]}"; do fv.fm.errAdd "${__fvmc_it[__fvm_k]}" "$REPLY"; done
            else
                __fvmc_s=''
                fv.fm._lgCp || __fvm_r=$?
            fi
        fi
    fi
    # (what a plugin did not give; a Retry has these rows from the hook)
    __fvm_n=$(( ${#__fvmc_it[@]} - __fvmc_sn ))
    if [[ -n ${__fvmc_un-} ]] && (( ! __FV_FM_EIN )); then
        fv.fm._unRows
        __fvm_n=$(( __fvm_n + ${#__fvmc_ua[@]} ))
        for __fvm_p in ${__fvmc_ua[@]+"${__fvmc_ua[@]}"}; do __fvmc_rf[k$__fvm_p]=${__fvmc_uw[k$__fvm_p]}; done
    fi
    # (the hook: per row '' to run again, or `x` and its reason)
    for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
        __fvm_w=${__fvmc_rf[k$__fvm_p]-}
        __fvm_hk+=("$__fvm_p" "${__fvm_w:+x}" "$__fvm_w")
    done
    # (a Retry asks again: what is there by then nobody was asked about; only `skip`, which replaces nothing, goes on)
    if ! [ "$__fvmc_po" = skip ]; then __fvmc_po=''; fi
    if [[ -n $__fvmc_fd ]]; then tjob.heldRef "$__fvmc_fd"; fv.fm.errRetry "$__fvm_hf" "$__fvmc_t" "$RESULT" "$__fvmc_n" "$__fvmc_po" ${__fvm_hk[@]+"${__fvm_hk[@]}"} || :; fi
    if [[ -n ${__fvmc_un-} ]]; then fv.fm._unMarks
    else for __fvm_k in 0 1; do if [[ -n ${__FV_FM_D[__fvm_k]-} ]]; then fv.fm._reread "$__fvm_k"; fi; done; fi
    # (Alt+F9 gathers: what it has to know is handed back)
    if [[ -n ${__fvmc_ug-} ]]; then
        __fvmc_us=$(( __fvmc_us + __fvmc_sn ))
        if (( __fvmc_cx || __fvmc_no || __fvm_r == 3 )); then __fvmc_ux=1; fi
    else
        if [[ -n ${__fvmu_mv-} ]] && (( __fvmc_cx || __fvmc_no || __fvm_r == 3 )); then __fvmu_x=cancelled; fi
        fv.fm._cpNotes
    fi
    # (Cancel or Esc in a question and nothing else to tell: no box, as in MC; the list is kept)
    if (( ! __fvmc_no )); then fv.fm.errEnd "$__fvm_v" "$__fvm_n"; fi
    if (( __fvm_own )); then
        exec {__fvmc_fd}<&-
        if [ "${__FV_FM_EH[0]-}" = "$__fvm_hf" ]; then __FV_FM_EH=(); fi
    fi
    return "$__fvm_r"
}

# fv.fm._cpNotes — the notes of the finish (CPN) in one box, when there are any
fv.fm._cpNotes() {
    local __fvm_w=''
    if (( ! ${#__FV_FM_CPN[@]} )) || ! fv.fm._ui; then return 0; fi
    if (( ${#__FV_FM_CPN[@]} > 1 )); then __fvm_w=" (and $(( ${#__FV_FM_CPN[@]} - 1 )) more)"; fi
    fv.fm._msg '%s%s' "${__FV_FM_CPN[0]}" "$__fvm_w"
}

# fv.fm._cpTw — REPLY = why nothing may be copied into T, held by _fd ('' it may)
fv.fm._cpTw() {
    if ! [[ $__fvmc_t == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $__fvmc_t == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ) ]]; then REPLY='refused: the target is not an absolute path'
    elif ! [[ -d $__fvmc_t ]]; then REPLY='the target folder is no longer there'
    elif ! fv.fm._jailD "$__fvmc_t"; then
        case $REPLY in
            outside) REPLY='refused: the target folder is outside the jail (KFM_JAIL)' ;;
            jail) REPLY='refused: KFM_JAIL is not an absolute path of a folder' ;;
            *) REPLY='refused: the target folder cannot be checked' ;;
        esac
    elif [[ -n $__fvmc_fd ]] && ! tjob.held "$__fvmc_t" "$__fvmc_fd"; then REPLY='refused: the target folder is no longer the one it was asked for'
    else REPLY=''; fi
}

# fv.fm._cpRetry T REF NAME POLICY (PATH KIND WHY)… LIST — the Retry hook: the
# paths of LIST whose KIND is '' copied again by fv.fm.copyItems with the same T,
# REF and NAME, and POLICY (`skip` or '': no `all` and no `older` ever comes
# here), every check again (a folder placed incomplete is a merge now); those
# of KIND `x` (refused) and any it does not know listed again with WHY, not run. rc 0 (its list is the whole truth); 1 a bad call (nothing run)
# (fv.fm._mvRetry: a move's)
fv.fm._cpRetry() {
    local __fvm_k __fvm_p __fvm_n=$# __fvm_en=fv.fm.copyItems __fvm_hf=fv.fm._cpRetry
    if (( ${__fvmc_mv:-0} )); then __fvm_en=fv.fm.moveItems __fvm_hf=fv.fm._mvRetry; fi
    if (( __fvm_n < 5 || (__fvm_n - 5) % 3 )); then return 1; fi
    local -n __fvm_rl=${!__fvm_n}
    local -a __fvm_h=() fmcp_i=() __fvm_x=()
    __fvm_h=("${@:5:__fvm_n - 5}")
    local -A __fvm_ki=()
    for (( __fvm_k = 0; __fvm_k + 2 < ${#__fvm_h[@]}; __fvm_k += 3 )); do __fvm_ki[k${__fvm_h[__fvm_k]}]=$__fvm_k; done
    for __fvm_p in ${__fvm_rl[@]+"${__fvm_rl[@]}"}; do
        __fvm_k=${__fvm_ki[k$__fvm_p]-}
        if [[ -z $__fvm_k ]]; then __fvm_x+=("$__fvm_p" "refused: not one this ${__fvmc_w:-copy} asked about")
        elif [[ -n ${__fvm_h[__fvm_k + 1]} ]]; then __fvm_x+=("$__fvm_p" "${__fvm_h[__fvm_k + 2]}")
        else fmcp_i+=("$__fvm_p"); fi
    done
    if (( ${#fmcp_i[@]} )); then
        __fvm_k=0
        "$__fvm_en" fmcp_i "$1" "$3" "$2" "$4" || __fvm_k=$?
        if (( __fvm_k == 2 )); then return 1; fi
    fi
    if ! [ "${__FV_FM_EH[0]-}" = "$__fvm_hf" ]; then fv.fm.errRetry "$__fvm_hf" "$1" "$2" "$3" "$4" || :; fi
    for (( __fvm_k = 0; __fvm_k + 1 < ${#__fvm_x[@]}; __fvm_k += 2 )); do
        fv.fm.errAdd "${__fvm_x[__fvm_k]}" "${__fvm_x[__fvm_k + 1]}"
        __FV_FM_EH+=("${__fvm_x[__fvm_k]}" x "${__fvm_x[__fvm_k + 1]}")
    done
    return 0
}

# fv.fm._cpChk — 2. above over __fvmc_ok: the items that pass stay in it, each
# other is listed (fv.fm._delWhy's text), its reason in __fvmc_rf unless a
# Retry may run it (gone, exists, twice, names, away, file, folder: the file
# system may have changed). _mg: conflict or merge, for fv.fm._cfAll. Two items of one name in T are looked for once S is there. Once per call:
# T's physical ancestors; once per folder: the jail's walk, -ef T. No fork
# but fv.fm._cpFold's first. A move's too: S7 and the source folder
# (fv.fm._mvChk), and a new name that is another spelling of the old one
# (tdirectory.sameEntry: _rt r)
fv.fm._cpChk() {
    local __fvm_k __fvm_p __fvm_n __fvm_f __fvm_w __fvm_e __fvm_j='' __fvm_cr=0 __fvm_wr=0 __fvm_r __fvm_d __fvm_sm
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_ds=0 RESULT
    local -a __fvm_o=() __fvm_an=() __fvm_dr=()
    local -A __fvm_fs=() __fvm_jd=() __fvm_sn=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if [[ -n ${KFM_JAIL+x} ]] && fv.fm._jailOk; then __fvm_j=$REPLY; fi
    # (not 0, the root not reached: a folder is refused; what was walked still tells `itself`)
    tpath.physicalAncestors "$__fvmc_t" __fvm_an || __fvm_cr=$?
    # (a move's: the drives, for fv.fm._mvChk)
    if (( __fvmc_mv )); then tpath.driveRoots __fvm_dr || __fvm_ds=$?; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvm_n=${__fvmc_nm[__fvm_k]} __fvm_w='' __fvmc_mg[__fvm_k]=''
        __fvm_e=${__fvm_p##*/}
        if ! [[ $__fvm_p == /* ]] && ! { (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]:/* ]]; }; then __fvm_w=path
        elif [[ $__fvm_p == */ ]]; then __fvm_w=slash
        elif [ "$__fvm_e" = . ] || [ "$__fvm_e" = .. ]; then __fvm_w=dots
        elif ! [[ -e $__fvm_p || -L $__fvm_p ]]; then __fvm_w=gone
        elif [[ ${__fvm_n,,} == .kfm-mf-"$BASHPID"-* ]]; then __fvm_w=own
        else
            if [[ -n ${KFM_JAIL+x} ]]; then fv.fm._jailc "$__fvm_p"; __fvm_w=$REPLY; fi
            if [[ -z $__fvm_w && -d $__fvm_p && ! -L $__fvm_p ]]; then
                if (( __fvm_cr != 0 )); then __fvm_w=deep; fi
                for __fvm_f in ${__fvm_an[@]+"${__fvm_an[@]}"}; do if [[ $__fvm_p -ef $__fvm_f ]]; then __fvm_w=itself; break; fi; done
            fi
            if [[ -z $__fvm_w ]] && (( __fvmc_mv )); then fv.fm._mvChk "$__fvm_p"; __fvm_w=$REPLY; fi
            if [[ -z $__fvm_w ]]; then
                __fvm_f=${__fvm_p%/*}/
                if [[ -z ${__fvm_fs[k$__fvm_f]+x} ]]; then
                    __fvm_fs[k$__fvm_f]=0
                    if [[ $__fvm_f -ef $__fvmc_t ]]; then __fvm_fs[k$__fvm_f]=1; fi
                fi
                __fvm_f=${__fvm_fs[k$__fvm_f]}
                fv.fm._join "$__fvmc_t" "$__fvm_n"
                __fvm_d=$REPLY __fvmc_rt[__fvm_k]=''
                # (only 0 is another spelling of the item itself; 2 and 3, not known: refused)
                __fvm_sm=1
                if (( __fvm_f && __fvmc_mv )) && ! [ "$__fvm_n" = "$__fvm_e" ]; then
                    __fvm_sm=0
                    tdirectory.sameEntry "$__fvm_p" "$__fvm_d" || __fvm_sm=$?
                fi
                if (( __fvm_sm == 0 )); then __fvmc_rt[__fvm_k]=r
                elif (( __fvm_sm > 1 )) || { (( __fvm_f )) && { [ "$__fvm_n" = "$__fvm_e" ] || [[ $__fvm_d -ef $__fvm_p ]]; }; }; then __fvm_w=same
                elif [[ -n $__fvmc_s && $__fvm_d -ef $__fvmc_s ]]; then __fvm_w=own
                else
                    # (stage 19: there already — a folder to merge, or a question where one can be asked)
                    fv.fm._cfKind "$__fvm_p" "$__fvm_d"
                    case $REPLY in
                        new) ;;
                        merge)
                            if [[ -n $__fvmc_fd ]]; then __fvmc_mg[__fvm_k]=merge; else __fvm_w=exists; fi
                            # (T/m/m into T: its own folder is what it would be merged into)
                            if (( __fvmc_mv )); then
                                __fvm_r=0
                                tpath.isInside "${__fvm_p%/*}/" "$__fvm_d" || __fvm_r=$?
                                if (( __fvm_r != 1 )); then __fvm_w=holds; fi
                            fi ;;
                        conflict)
                            __fvmc_mg[__fvm_k]=conflict
                            if [[ -z $__fvmc_fd ]] || { [[ -z $__fvmc_po || $__fvmc_po == each ]] && ! fv.fm._ui; }; then __fvm_w=exists; fi ;;
                        *) __fvm_w=$REPLY ;;
                    esac
                fi
            fi
            if [[ -z $__fvm_w && -n $__fvmc_s ]]; then
                if [[ -n ${__fvm_sn[k$__fvm_n]+x} ]]; then __fvm_w=twice; fi
                __fvm_sn[k$__fvm_n]=1
                if [[ -z $__fvm_w ]]; then
                    __fvm_r=0
                    fv.fm._cpFold "$__fvm_n" || __fvm_r=$?
                    if (( __fvm_r == 1 )); then __fvm_w=twice
                    elif (( __fvm_r )); then
                        __fvm_w=names
                        if ! fv.fm._cpHere; then __fvm_w=away; fi
                    fi
                fi
            fi
        fi
        if [[ -z $__fvm_w ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        fv.fm._delWhy "$__fvm_w" "$__fvm_p"
        fv.fm.errAdd "$__fvm_p" "$REPLY"
        if [[ " gone exists twice names away file folder rosrc nohold " != *" $__fvm_w "* ]]; then __fvmc_rf[k$__fvm_p]=$REPLY; fi
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cpFold NAME — an item's name asked of T's file system: an empty file
# of each is made in one folder of the job (__fvmc_pf), exclusively
# (noclobber). rc 1: one is there already — NAME is one with a name given
# before (case, a Unicode form, `a.` and `a`, a short name `LONGFI~1.TXT`);
# 2: not known (no folder, no such name there)
fv.fm._cpFold() {
    local -
    set -C
    if [[ -z $__fvmc_pf ]]; then fv.fm._cpProbe || return 2; __fvmc_pf=$REPLY; fi
    if { : > "$__fvmc_pf/$1"; } 2>/dev/null; then return 0; fi
    if [[ -e $__fvmc_pf/$1 ]]; then return 1; fi
    return 2
}

# fv.fm._cpProbe — REPLY = a new empty folder in the job's own folder in S
# (tjob.folder), to try names in. rc 1: none
fv.fm._cpProbe() {
    local RESULT=''
    tjob.folder || return 1
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    REPLY=$RESULT/n-$__FV_FM_NK
    mkdir -- "$REPLY" </dev/null 2>/dev/null
}

# fv.fm._cpGnu — rc 0: cp is GNU coreutils' (its --version; asked once a
# session, CPG): it creates every file of a folder it made exclusively, so
# two names that are one there are an error of the second
fv.fm._cpGnu() {
    local RESULT=''
    local -a __fvm_l=()
    if [[ -z $__FV_FM_CPG ]]; then
        tjob.sink || return 1
        tjob.tool "$RESULT" cp --version || :
        { mapfile -t -n 1 __fvm_l < "$RESULT"; } 2>/dev/null || :
        __FV_FM_CPG=0
        if [[ ${__fvm_l[0]-} == *'GNU coreutils'* ]]; then __FV_FM_CPG=1; fi
    fi
    [ "$__FV_FM_CPG" = 1 ]
}

# fv.fm._cpNames — 2.: before any cp but GNU's, where T folds names: every
# name in the folder items read (`find -print0`, a batch an item) and an
# item that holds two names of one folder that are one in T refused (a BSD
# or busybox cp writes the second over the first, status 0 — through the
# first when it is a link, so outside T). Names not read whole or not to be
# checked: refused too. rc 1 cancelled
fv.fm._cpNames() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k __fvmw_cf=1 __fvmw_ph=0 __fvmw_j=0 __fvmw_i=0
    local __fvmw_p=0 __fvmw_d='' __fvm_w='not copied: the names in it could not all be checked'
    local -a __fvm_o=() __fvmw_it=() __fvmw_sk=() __fvmw_bn=() __fvmw_e=() __fvmw_y=() __fvmw_q=() __fvmw_l=()
    local -A __fvmw_se=() __fvmw_mb=() __fvmw_mt=() __fvmw_su=()
    # (does T fold case? The staging folder's name is the one tried. Only rc 1
    # says no: not known, 2 and 3, is taken for yes)
    local RESULT='' __fvm_r=0 __fvm_s
    local -a __fvm_sg=()
    tjob.get stage
    __fvm_s=$RESULT
    __fvm_sg=("${__fvm_s##*/}")
    tdirectory.foldsCase "${__fvm_s%/*}/" __fvm_sg || __fvm_r=$?
    if (( __fvm_r == 1 )); then __fvmw_cf=0; fi
    if (( ! __fvmw_cf )) && ! [[ $OSTYPE == darwin* ]]; then return 0; fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} != [rs] && -d ${__fvmc_it[__fvm_k]} && ! -L ${__fvmc_it[__fvm_k]} ]]; then __fvmw_it+=("$__fvm_k"); __fvmw_y[__fvm_k]=$__fvm_w; fi
    done
    if (( ! ${#__fvmw_it[@]} )) || fv.fm._cpGnu; then return 0; fi
    # (each item's file and its batch's number; where one could not be made the rest keeps its reason)
    for __fvm_k in "${__fvmw_it[@]}"; do
        tjob.sink || break
        __fvm_s=$RESULT
        tjob.add -i -w 0 -o "$__fvm_s" -- find -P "${__fvmc_it[__fvm_k]}" -print0 || break
        __fvmw_sk+=("$__fvm_s") __fvmw_bn+=("$RESULT")
    done
    if (( ${#__fvmw_sk[@]} )); then
        fv.fm.jobRun || return 1
        tjob.work fv.fm._cpNw || return 1
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        if [[ -z ${__fvmw_y[__fvm_k]-} ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        if [ "${__fvmw_y[__fvm_k]}" = "$__fvm_w" ] && ! fv.fm._cpHere; then fv.fm._delWhy away; __fvmw_y[__fvm_k]=$REPLY; fi
        fv.fm._cpErr "$__fvm_k" "${__fvmw_y[__fvm_k]}"
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cpNw — fv.fm._cpNames' work (tjob.work's contract), 256 names a
# call: per item (__fvmw_j) 0 its names loaded; 1 those equal but for ASCII
# case in one folder (where T folds case: _cf), the folders to ask about
# (_su: a name that is not ASCII, has a `~`, ends in a dot or a blank), each
# folder's names (_mb, _mt those with a `~`: their numbers); 2 these made in a
# new folder there (_l from _p on, in _d), the ones with a `~` last (a long
# name takes its short one first). An item's reason (_y) is taken off when
# nothing is left to ask
fv.fm._cpNw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -
    local __fvm_k=${__fvmw_it[__fvmw_j]-} __fvm_q __fvm_p __fvm_d __fvm_n='' __fvm_x='' __fvm_w=0 IFS=' '
    if (( __fvmw_j >= ${#__fvmw_sk[@]} )); then return 1; fi
    case $__fvmw_ph in
        0)
            __fvmw_e=() __fvmw_se=() __fvmw_mb=() __fvmw_mt=() __fvmw_su=() __fvmw_l=() __fvmw_i=1 __fvmw_ph=1
            if [ "${TJOB_STATUS[__fvmw_bn[__fvmw_j]]-}" = 0 ]; then { mapfile -t -d '' __fvmw_e < "${__fvmw_sk[__fvmw_j]}"; } 2>/dev/null || :; fi
            if ! [ "${__fvmw_e[0]-}" = "${__fvmc_it[__fvm_k]}" ]; then __fvmw_j=$(( __fvmw_j + 1 )) __fvmw_ph=0; fi
            return 0 ;;
        1)
            for (( __fvm_q = 0; __fvmw_i < ${#__fvmw_e[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_p=${__fvmw_e[__fvmw_i]}
                __fvm_d=${__fvm_p%/*} __fvm_n=${__fvm_p##*/}
                if (( __fvmw_cf )); then
                    __fvm_x=${__fvmw_se[k$__fvm_d/${__fvm_n,,}]-}
                    if [[ -n $__fvm_x ]]; then break; fi
                    __fvmw_se[k$__fvm_d/${__fvm_n,,}]=$__fvm_n
                fi
                if [[ $__fvm_n == *'~'* ]]; then __fvmw_mt[k$__fvm_d]+=" $__fvmw_i"; else __fvmw_mb[k$__fvm_d]+=" $__fvmw_i"; fi
                if [[ $__fvm_n == *[![:ascii:]]* || $__fvm_n == *'~'* || $__fvm_n == *. || $__fvm_n == *' ' ]]; then __fvmw_su[k$__fvm_d]=1; fi
            done
            if [[ -z $__fvm_x ]]; then
                if (( __fvmw_i >= ${#__fvmw_e[@]} )); then __fvmw_ph=2 __fvmw_i=0 __fvmw_q=(${__fvmw_su[@]+"${!__fvmw_su[@]}"}); fi
                return 0
            fi ;;
        *)
            if (( ! ${#__fvmw_l[@]} )); then
                if (( __fvmw_i >= ${#__fvmw_q[@]} )); then __fvmw_y[__fvm_k]='' __fvmw_j=$(( __fvmw_j + 1 )) __fvmw_ph=0; return 0; fi
                __fvm_q=${__fvmw_q[__fvmw_i]} __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_p=0
                __fvmw_l=(${__fvmw_mb[$__fvm_q]-} ${__fvmw_mt[$__fvm_q]-})
                if fv.fm._cpProbe; then __fvmw_d=$REPLY; return 0; fi
            else
                set -C
                for (( __fvm_q = 0; __fvmw_p < ${#__fvmw_l[@]} && __fvm_q < 256; __fvmw_p++, __fvm_q++ )); do
                    __fvm_n=${__fvmw_e[__fvmw_l[__fvmw_p]]##*/}
                    if { : > "$__fvmw_d/$__fvm_n"; } 2>/dev/null; then continue; fi
                    # (not made and not there: not to be checked, the item's reason as it is)
                    __fvm_w=1
                    if [[ -e $__fvmw_d/$__fvm_n ]]; then
                        for __fvm_p in "${__fvmw_l[@]:0:__fvmw_p}"; do __fvm_x=${__fvmw_e[__fvm_p]##*/}; if [[ $__fvmw_d/$__fvm_x -ef $__fvmw_d/$__fvm_n ]]; then break; fi; done
                    fi
                    break
                done
                if (( ! __fvm_w )); then
                    if (( __fvmw_p >= ${#__fvmw_l[@]} )); then __fvmw_l=(); fi
                    return 0
                fi
            fi ;;
    esac
    if [[ -n $__fvm_x ]]; then
        fv.fm._nm "$__fvm_x" 40
        __fvm_x=$REPLY
        fv.fm._nm "$__fvm_n" 40
        __fvmw_y[__fvm_k]="holds two names the target cannot keep apart: $__fvm_x and $REPLY"
    fi
    __fvmw_j=$(( __fvmw_j + 1 )) __fvmw_ph=0
    return 0
}

# fv.fm._cpAdd W TOOL ARGS… — a batch of the copy: run in T, only while that
# is the held folder (tjob.add -c), its operands as they are (-k); without an
# fd as it is. REPLY = its number. rc 1, REPLY '': refused, nothing will run
fv.fm._cpAdd() {
    local RESULT=''
    if [[ -n $__fvmc_fd ]]; then tjob.add -w "$1" -c "$__fvmc_t" "$__fvmc_fd" -k -- "${@:2}" || :
    else tjob.add -w "$1" -- "${@:2}" || :; fi
    REPLY=$RESULT
    [[ -n $REPLY ]]
}

# fv.fm._cpMode MODE ARR — chmod MODE of the paths of the array ARR (by name)
fv.fm._cpMode() {
    local -n __fvm_ma=$2
    local __fvm_j RESULT=''
    if (( ! ${#__fvm_ma[@]} )); then return 0; fi
    tjob.split "$2"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        if ! tjob.tool /dev/null chmod -- "$1" "${__fvm_ma[@]:TJOB_SPLIT[__fvm_j]:TJOB_SPLIT[__fvm_j + 1] - TJOB_SPLIT[__fvm_j]}" && [[ -n ${__fvmu_mv-} ]]; then __fvmu_x='the rights of a folder could not be set'; fi
    done
}

# fv.fm._cpSay PATH… — REPLY = the tool's message (its last `: ` part) that
# names the first PATH any does (fv.fm._eidx), __fvm_i (the caller's) the
# line's number in TJOB_LINES. rc 1, '': none
fv.fm._cpSay() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p
    fv.fm._eidx
    REPLY=''
    for __fvm_p; do
        __fvm_p=${__FV_FM_EX[k${__fvm_p//[[:cntrl:]]/?}]-}
        if [[ -n $__fvm_p ]]; then __fvm_i=$__fvm_p REPLY=${TJOB_LINES[__fvm_p]##*': '}; return 0; fi
    done
    return 1
}

# fv.fm._cpTxt K TEXT — REPLY = the copy's TEXT as a move says it (_mv 1; K the
# item, '' none): an item that is copied, not renamed, keeps its source. Out of a plugin: the TEXT
fv.fm._cpTxt() {
    REPLY=$2
    if (( ! ${__fvmc_mv:-0} )) || [[ -n ${__fvmc_un-} ]]; then return 0; fi
    if [[ $2 == 'not copied'* || $2 == 'perhaps not copied'* ]]; then REPLY=${2/copied/moved}
    elif [[ $2 == 'copied without'* || $2 == 'copied in part'* ]]; then
        if [[ -z $1 || ${__fvmc_rt[${1:-0}]-} == [rs] ]]; then REPLY=${2/copied/moved}; else REPLY=$2';'' source kept'; fi
    elif [[ $2 == *'copied into itself' ]]; then REPLY=${2%copied into itself}'moved into itself'
    elif [ "$2" = 'refused: a copy onto itself' ]; then REPLY='refused: a move onto itself'; fi
    if [[ $REPLY == *' during the copy' ]]; then REPLY=${REPLY%copy}move; fi
}

# fv.fm._cpErr K TEXT [1] — item K listed with TEXT (fv.fm._cpTxt); with 1 the tool's
# message about it (its source or its staged copy) is what the box shows
fv.fm._cpErr() {
    local __fvm_i __fvm_e
    fv.fm._cpTxt "$1" "$2"
    fv.fm.errAdd "${__fvmc_it[$1]}" "$REPLY"
    __fvm_e=${__FV_FM_EPX[k${__fvmc_it[$1]}]}
    REPLY=''
    if [[ -n ${3-} ]]; then fv.fm._cpSay "${__fvmc_it[$1]}" "$__fvmc_q/${__fvmc_nm[$1]}" "$__fvmc_s/${__fvmc_nm[$1]}" || :; fi
    __FV_FM_ET[__fvm_e]=$REPLY
}

# fv.fm._cpMiss K REL [WHY] — item K goes without its entry REL: counted, noted
# (_ms), the first five named with WHY, else the tool's message about it
fv.fm._cpMiss() {
    local __fvm_w=${3-} __fvm_c __fvm_i
    __fvmc_xn[$1]=$(( ${__fvmc_xn[$1]:-0} + 1 )) __fvmc_ms[k${__fvmc_nm[$1]}/$2]=1
    if (( __fvmc_xn[$1] > 5 )); then return 0; fi
    if [[ -z $__fvm_w ]]; then fv.fm._cpSay "${__fvmc_it[$1]}/$2" "$__fvmc_q/${__fvmc_nm[$1]}/$2" "$__fvmc_s/${__fvmc_nm[$1]}/$2" || :; __fvm_w=$REPLY; fi
    fv.fm._nmid "$2" 60
    __fvm_c=${__fvmc_xt[$1]-}
    if [[ -n $__fvm_w ]]; then REPLY+=" ($__fvm_w)"; fi
    __fvmc_xt[$1]=$__fvm_c${__fvm_c:+, }$REPLY
}

# fv.fm._cpRun — 3. to 8.: the job. rc as fv.fm.copyItems' (0, 1, 3)
fv.fm._cpRun() {
    local __fvm_k __fvm_j __fvm_y __fvm_w __fvm_rs='' __fvm_cx=0 __fvm_mv='' __fvm_n __fvmc_pf='' __fvmc_fin=0 __fvm_sr=0 __fvm_tx RESULT=''
    local -A __fvm_ml=() __fvmc_tl=()
    local -
    local -a __fvmc_src=() __fvmc_b=() __fvmc_bad=() __fvmc_xn=() __fvmc_xt=() __fvmc_xu=() __fvmc_pl=() __fvmc_v=()
    local -A __fvmc_an=() __fvmc_id=() __fvmc_ms=()
    local -a __fvmc_ek=() __fvmc_er=()
    local -a __fvmc_sk=() __fvmc_yk=() __fvmc_yr=() __fvmc_yp=() __fvmc_yt=()
    local -a __fvmc_lk=() __fvmc_lr=() __fvmc_rk=() __fvmc_rr=() __fvm_je=() __fvm_cp=(cp -R -P -p) __fvm_a=()
    # (a move's: fv.fm._mvRoute, fv.fm._mvBase, fv.fm._mvDel)
    local -a __fvmc_jx=() __fvmc_kp=() __fvmc_mk=() __fvm_ci=()
    local -a fmmv_a=() fmmv_am_r=() fmmv_am_x=() fmmv_am_i=() fmmv_am_p=() fmmv_am_k=() fmmv_am_z=()
    local -A __fvmc_sd=() __fvmc_pd=()
    local -a __fvmc_si=() __fvmc_dk=() __fvmc_dp=() __fvmc_ch=()
    local -A __fvmc_in=()
    set +C
    # (the scan's devices where find gives none: a process or two an item, so for a few only)
    if (( __fvmc_mv )) && [[ -z ${__fvmc_un-} ]]; then if (( ${#__fvmc_ok[@]} <= 64 )); then __fvm_sr=''; fi; fv.fm._delRx __fvm_sr || :; fi
    fv.fm.jobNew "${__fvmc_w^}" || return 2
    if ! fv.fm.jobStage "$__fvmc_t"; then
        for __fvm_k in "${__fvmc_ok[@]}"; do fv.fm._cpErr "$__fvm_k" 'not copied: the target folder cannot be written'; done
        fv.fm.jobEnd || :
        return 1
    fi
    __fvmc_s=$REPLY __fvmc_q=$REPLY
    if [[ -n $__fvmc_fd ]]; then __fvmc_q=./${__fvmc_s##*/}; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do __fvmc_src+=("${__fvmc_it[__fvm_k]}"); done
    tjob.scan -d "$__fvm_sr" __fvmc_src || __fvm_cx=1
    if (( ! __fvm_cx )); then
        for __fvm_j in "${!__fvmc_ok[@]}"; do __fvm_je[__fvmc_ok[__fvm_j]]=${TJOB_ENTRIES[__fvm_j]:-1} __fvmc_jx[__fvmc_ok[__fvm_j]]=${TJOB_MOUNTS[__fvm_j]-}; done
        fv.fm._cpChk
        { { (( ! __fvmc_mv )) || fv.fm._mvRoute; } && fv.fm._cpNames && fv.fm._cfAll && { (( ! __fvmc_mv )) || [[ -n ${__fvmc_un-} ]] || fv.fm._mvBase; }; } || __fvm_cx=1
    fi
    if (( __fvm_cx )); then
        __fvmc_cx=1
        # (something refused is listed already: the box is shown)
        if (( ${#__FV_FM_EP[@]} )); then __fvmc_no=0; fi
        for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do fv.fm._cpErr "$__fvm_k" 'not copied (cancelled)'; done
        fv.fm._cpEnd
        return 1
    fi
    # (room for a compare's files, should cp fill the disk: 32 KiB and 512 bytes an entry, at most 4 MiB)
    tjob.get ents
    __fvm_n=${RESULT:-0}
    if tjob.sink; then
        __fvm_rs=$RESULT __fvm_y=$(( __fvm_n / 8 + 8 ))
        if (( __fvm_y > 1024 )); then __fvm_y=1024; fi
        printf -v __fvm_w '%*s' 4096 ''
        { for (( __fvm_j = 0; __fvm_j < __fvm_y; __fvm_j++ )); do printf '%s' "$__fvm_w" || break; done; } > "$__fvm_rs" 2>/dev/null || :
    fi
    if ! [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || (( __fvm_n <= __FV_FM_CVM )); then __fvm_cp+=(-v); fi
    __fvmc_src=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} != [rs] ]]; then __fvm_ci+=("$__fvm_k") __fvmc_src+=("${__fvmc_it[__fvm_k]}"); fi
    done
    tjob.split __fvmc_src
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        __fvm_a=() __fvm_w=0
        for (( __fvm_y = TJOB_SPLIT[__fvm_j]; __fvm_y < TJOB_SPLIT[__fvm_j + 1]; __fvm_y++ )); do
            __fvm_k=${__fvm_ci[__fvm_y]}
            __fvm_a+=("${__fvmc_it[__fvm_k]}") __fvm_w=$(( __fvm_w + __fvm_je[__fvm_k] ))
        done
        fv.fm._nm "${__fvm_a[0]##*/}" 44
        __fvm_tx=$REPLY
        if (( ${#__fvm_a[@]} > 1 )); then __fvm_tx+=" and $(( ${#__fvm_a[@]} - 1 )) more"; fi
        # (S/. where no fd holds T: a cp of one folder would make an `S/` that is not there)
        if [[ -n $__fvmc_n ]]; then __fvm_a+=("$__fvmc_q/$__fvmc_n"); elif [[ -n $__fvmc_fd ]]; then __fvm_a+=("$__fvmc_q/"); else __fvm_a+=("$__fvmc_q/."); fi
        # (what is noted of the batch, by its number; the items of one that was refused have none in _b: not copied)
        fv.fm._cpAdd "$__fvm_w" "${__fvm_cp[@]}" -- "${__fvm_a[@]}" || continue
        __fvm_n=$REPLY __FV_FM_BTX[REPLY]=$__fvm_tx
        for (( __fvm_y = TJOB_SPLIT[__fvm_j]; __fvm_y < TJOB_SPLIT[__fvm_j + 1]; __fvm_y++ )); do __fvmc_b[__fvm_ci[__fvm_y]]=$__fvm_n; done
        if [ "${__fvm_cp[${#__fvm_cp[@]} - 1]}" = -v ]; then tjob.live "$__fvm_n" || :; fi
    done
    __fvm_w=0
    fv.fm.jobRun || __fvm_w=$?
    if (( __fvm_w == 1 )); then __fvm_cx=1; fi
    if ! fv.fm._cpHere; then __fvm_mv='not copied: the target folder moved during the copy'; fi
    if (( ! __fvm_cx )) && [[ -z $__fvm_mv ]]; then
        # (a batch of status 0 that said something too: BSD's `X is a socket (not copied).`)
        for __fvm_j in ${TJOB_LINES_BATCH[@]+"${TJOB_LINES_BATCH[@]}"}; do __fvm_ml[k$__fvm_j]=1; done
        tjob.get lost
        for __fvm_k in ${__fvm_ci[@]+"${__fvm_ci[@]}"}; do
            if [[ -z ${__fvmc_b[__fvm_k]-} ]] || ! [ "${TJOB_STATUS[__fvmc_b[__fvm_k]]-}" = 0 ] || [[ -n ${__fvm_ml[k${__fvmc_b[__fvm_k]}]-} ]] || (( RESULT )); then __fvmc_v+=("$__fvm_k"); fi
        done
        # (S replaced by another's: tjob.folder refuses it, so nothing is compared, removed or made there)
        if (( ${#__fvmc_v[@]} )); then
            if [[ -n $__fvm_rs && -f $__fvm_rs ]]; then { : > "$__fvm_rs"; } 2>/dev/null || :; fi
            { fv.fm._cpVerify && fv.fm._cpFix; } || __fvm_cx=1
        fi
        # (the finish of a merge needs that room too)
        if [[ -n $__fvm_rs && -f $__fvm_rs && ! -L $__fvm_rs ]]; then { : > "$__fvm_rs"; } 2>/dev/null || :; fi
        if (( ! __fvm_cx )); then fv.fm._cpFinish || __fvm_cx=1; fi
        if (( __fvmc_mv )) && [[ -z ${__fvmc_un-} ]]; then fv.fm._mvDel "$__fvm_cx" || __fvm_cx=1; fi
        if ! fv.fm._cpHere; then
            __fvm_mv='not copied: the target folder moved during the copy'
            if (( __fvmc_fin )); then __fvm_mv='perhaps not copied: the target folder moved in the last step; check it'; fi
        fi
    fi
    # (T moved: where it is now, if its fd tells — S is removed there)
    if [[ -n $__fvm_mv ]]; then
        if fv.fm._cpFind; then
            tjob.moved "$REPLY" || :
            fv.fm._nm "$REPLY" 100
            __FV_FM_CPN+=("The target folder moved during the $__fvmc_w. It is now $REPLY")
        else __FV_FM_CPN+=("The target folder moved during the $__fvmc_w"); fi
    fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [ "${__fvmc_pl[__fvm_k]-}" = 1 ]; then
            if [[ -z ${__fvmc_xn[__fvm_k]-}${__fvmc_xu[__fvm_k]-} ]]; then
                if [[ -n ${__fvmc_un-} ]]; then __fvm_w=${__fvmc_uw[k${__fvmc_it[__fvm_k]}]-}; else __fvm_w=${__fvmc_kp[__fvm_k]-}; fi
                if [[ -n $__fvm_w ]]; then
                    fv.fm._cpErr "$__fvm_k" "$__fvm_w"
                    # (placed as it is: nothing for a Retry)
                    if [[ -n ${__fvmc_un-} ]]; then __fvmc_rf[k${__fvmc_it[__fvm_k]}]=$__fvm_w; fi
                elif [[ -z ${__fvmc_sk[__fvm_k]-} ]]; then fv.fm._cpUnmark "$__fvm_k"; fi
                continue
            fi
            __fvm_y=${__fvmc_xn[__fvm_k]:-0} __fvm_w=''
            if (( __fvm_y )); then
                __fvm_w="copied without $__fvm_y entries: ${__fvmc_xt[__fvm_k]}"
                if (( __fvm_y == 1 )); then __fvm_w=${__fvm_w/entries/entry}; elif (( __fvm_y > 5 )); then __fvm_w+=", $__FV_FM_ELL"; fi
            fi
            if [[ -n ${__fvmc_xu[__fvm_k]-} ]]; then __fvm_w+="${__fvm_w:+; }copied without what a folder in it holds that cannot be read"; fi
            if [[ -n ${__fvmc_un-} && -n ${__fvmc_uw[k${__fvmc_it[__fvm_k]}]-} ]]; then __fvm_w+="; ${__fvmc_uw[k${__fvmc_it[__fvm_k]}]}"; fi
            fv.fm._cpErr "$__fvm_k" "$__fvm_w"
        # (between the two renames of fv.fm._mvRen: the name it has now)
        elif [[ ${__fvmc_rt[__fvm_k]-} == r && ${__fvmc_pl[__fvm_k]-} == 2 ]]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]}"
        elif [[ -n $__fvm_mv ]]; then fv.fm._cpErr "$__fvm_k" "$__fvm_mv"
        elif [ "${__fvmc_pl[__fvm_k]-}" = 2 ]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]}"
        elif (( __fvm_cx )); then fv.fm._cpErr "$__fvm_k" 'not copied (cancelled)'
        elif [[ ${__fvmc_bad[__fvm_k]-} == 'link to '* ]]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]}"
        else fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]:-could not be moved into place}" 1; fi
    done
    if (( ! __fvm_cx )); then fv.fm._cpNote; fi
    fv.fm._cpEnd
    return "$(( __fvm_cx * 3 ))"
}

# fv.fm._cpEnd — the job of a copy or a move closed (fv.fm.jobEnd): S is removed where T is now
# (fv.fm._cpFind), if its path is no longer it; one that stays is a note, by the path it has now
fv.fm._cpEnd() {
    local __fvm_s RESULT=''
    if ! fv.fm._cpHere && fv.fm._cpFind; then tjob.moved "$REPLY" || :; fi
    # (the end of the job forgets it)
    tjob.get stage
    __fvm_s=${RESULT:-$__fvmc_s}
    if ! fv.fm.jobEnd; then
        fv.fm._nm "$__fvm_s" 100
        __FV_FM_CPN+=("The $__fvmc_w's staging folder could not be removed: $REPLY")
    fi
    return 0
}

# fv.fm._cpHere — rc 0: T's path is still the held folder, and S (while the
# job has one) is in it: where no fd tells folders apart (tjob.heldTells), another one
# put at T's path has none. REPLY and RESULT kept
fv.fm._cpHere() {
    local RESULT=''
    if [[ -n $__fvmc_fd ]] && ! tjob.held "$__fvmc_t" "$__fvmc_fd"; then return 1; fi
    tjob.get stage
    [[ -z $RESULT || -d $__fvmc_s ]]
}

# fv.fm._cpFind — REPLY = where the held T is now, its path no longer it: the
# physical path of its fd (Linux), else (the Windows runtimes keep the path
# it was opened by; no tjob.heldTells: no path) the folder beside it that holds this
# job's S (with its own folder in it, once made), and is the held one where an fd tells.
# rc 1: not found (T moved to another folder), or outside the jail: S stays
fv.fm._cpFind() {
    local -
    local __fvm_f __fvm_s='' __fvm_r='' __fvm_d=${__fvmc_t%/*}/ __fvm_h=/dev/null/none __fvm_m=${__fvmc_s##*/} __fvm_n=0 RESULT=''
    # (without an fd: a path that no folder has, so nothing is the held one)
    if [[ -n $__fvmc_fd ]]; then tjob.heldRef "$__fvmc_fd"; __fvm_h=$RESULT; fi
    if tjob.heldTells; then __fvm_n=1; fi
    set +f
    if (( __fvm_n )) && tpath.getPhysicalPath "$__fvm_h" >/dev/null && [[ $RESULT != /dev/* && $RESULT -ef $__fvm_h ]]; then __fvm_r=$RESULT __fvm_d=''; fi
    # (of a job that has ended it is in another folder)
    tjob.get mfd
    if [[ $RESULT == "$__fvmc_s"/* ]]; then __fvm_m+=/${RESULT##*/}; fi
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    for __fvm_f in ${__fvm_d:+"$__fvm_d"*}; do
        if [[ ! -L $__fvm_f && -d $__fvm_f/$__fvm_m && ! -L $__fvm_f/$__fvm_m ]] && { (( ! __fvm_n )) || [[ $__fvm_f -ef $__fvm_h ]]; }; then __fvm_r=$__fvm_f; break; fi
    done
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
    REPLY=$__fvm_r
    [[ -n $REPLY ]] && { [[ -z ${KFM_JAIL+x} ]] || fv.fm._jailD "$REPLY"; } || return 1
    REPLY=$__fvm_r
}

# fv.fm._cpUnmark K — item K, placed whole, no longer marked in the panel
# fv.fm._copy ran for (its __fvmc_pn; a Retry's too), when it is that
# panel's entry
fv.fm._cpUnmark() {
    local __fvm_n=${__fvmc_it[$1]##*/}
    # (F6 out of a plugin: the entry goes from there, if it came into place by renames alone and nothing of it is left behind)
    if [[ -n ${__fvmu_mv-} ]]; then
        if [[ ${__fvmc_rt[$1]-} == s && -z ${__fvmc_kp[$1]-}${__fvmc_sk[$1]-}${__fvmc_uw[k${__fvmc_it[$1]}]-} ]] && ! fv.fm._cfIs "${__fvmc_it[$1]}" 0; then __fvmu_ok[k$__fvm_n]=1
        else
            REPLY='copied; it stays in the archive: kfm cannot tell here whether all of it is in its place'
            __fvmc_rf[k${__fvmc_it[$1]}]=$REPLY
            fv.fm.errAdd "${__fvmc_it[$1]}" "$REPLY"
            return 0
        fi
    fi
    if [[ -z ${__fvmc_pn-} ]]; then return 0; fi
    # (out of a plugin its rows are the names; drawn by fv.fm._unMarks)
    if [[ -z ${__fvmc_un-} ]]; then
        fv.fm._join "${__FV_FM_D[__fvmc_pn]}" "$__fvm_n"
        if ! [ "$REPLY" = "${__fvmc_it[$1]}" ]; then return 0; fi
        fv.fm._lgCut "$__fvm_n"
        __fvm_n=$REPLY
    fi
    local -n __fvm_mk=__FMFV_${__fvmc_pn}_marks
    if [[ -n ${__fvm_mk[$__fvm_n]-} ]]; then __fvm_mk["$__fvm_n"]=''; fi
}

# fv.fm._cpNote — cp batches that failed (S10: a status is never hidden)
# though nothing they copied is missing: into CPN the message about an item
# placed whole, else, for a batch none of whose items is listed, its first
# line or its status. The lines about links made since (_tl) are no problem
# any more: a batch that said nothing else is not told; nor is one whose
# status bash lost (254) and that said nothing
fv.fm._cpNote() {
    local __fvm_b __fvm_k __fvm_j __fvm_i
    local -A __fvm_t=() __fvm_l=() __fvm_r=()
    for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do
        __fvm_b=k${TJOB_LINES_BATCH[__fvm_j]}
        if [[ -n ${__fvmc_tl[k$__fvm_j]+x} ]]; then __fvm_r[$__fvm_b]=1
        elif [[ -z ${__fvm_l[$__fvm_b]+x} ]]; then __fvm_l[$__fvm_b]=${TJOB_LINES[__fvm_j]}; fi
    done
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ -z ${__fvmc_b[__fvm_k]-} ]]; then continue; fi
        __fvm_b=k${__fvmc_b[__fvm_k]}
        if [ "${TJOB_STATUS[${__fvm_b#k}]-}" = 0 ] || { [ "${TJOB_STATUS[${__fvm_b#k}]-}" = 254 ] && [[ -z ${__fvm_l[$__fvm_b]-} ]]; }; then continue; fi
        if [[ -z ${__fvm_t[$__fvm_b]+x} ]]; then __fvm_t[$__fvm_b]=''; fi
        if [[ -n ${__FV_FM_EPX[k${__fvmc_it[__fvm_k]}]+x} ]]; then __fvm_t[$__fvm_b]=1; continue; fi
        fv.fm._cpSay "${__fvmc_it[__fvm_k]}" "$__fvmc_q/${__fvmc_nm[__fvm_k]}" "$__fvmc_s/${__fvmc_nm[__fvm_k]}" || continue
        if [[ -n ${__fvmc_tl[k$__fvm_i]+x} ]]; then continue; fi
        __fvm_t[$__fvm_b]=1 __fvm_j=$REPLY
        fv.fm._nm "${__fvmc_nm[__fvm_k]}" 40
        __FV_FM_CPN+=("Copied, but cp reported a problem with $REPLY: $__fvm_j")
    done
    for __fvm_b in ${__fvm_t[@]+"${!__fvm_t[@]}"}; do
        if [[ -n ${__fvm_t[$__fvm_b]} || ( -n ${__fvm_r[$__fvm_b]-} && -z ${__fvm_l[$__fvm_b]-} ) ]]; then continue; fi
        fv.fm._unTx "${__fvm_l[$__fvm_b]-status ${TJOB_STATUS[${__fvm_b#k}]-}}"
        fv.fm._nm "$REPLY" 150
        __FV_FM_CPN+=("Copied, but cp reported a problem: $REPLY")
    done
}

# fv.fm._cpVerify — 4.: the items of __fvmc_v (their cp batch failed) against
# their staged copies. Into _bad: not placed; _xn / _xt / _xu: placed without
# something; _lk / _lr, _rk / _rr: fv.fm._cpFix's work. An item whose only
# fault is that a find run it shared failed (`error`) is compared again
# without the others while that leaves fewer. The staged names are distinct
# (_cpFold, _cpNames), so the compare's look for two copies that are one file
# is left out (-a 0; `alike` means nothing here): `alias` is a copy that is
# its source. rc 1 cancelled
fv.fm._cpVerify() {
    local __fvm_k __fvm_j __fvm_i __fvm_r __fvm_w __fvm_p RESULT=''
    local -a __fvm_ix=() __fvm_ag=() __fvm_ky=() __fvm_sk=()
    __fvm_ix=("${__fvmc_v[@]}")
    local -a fmcp_a=() fmcp_b=() fmcp_p_i=() fmcp_p_p=() fmcp_am_r=() fmcp_am_x=() fmcp_am_i=() fmcp_am_p=() fmcp_am_k=() fmcp_am_z=() \
        fmcp_bm_r=() fmcp_bm_x=() fmcp_bm_i=() fmcp_bm_p=() fmcp_bm_k=() fmcp_bm_z=()
    while (( ${#__fvm_ix[@]} )); do
        fmcp_a=() fmcp_b=() fmcp_p_i=() fmcp_p_p=() __fvm_ky=() __fvm_ag=() __fvm_sk=()
        for __fvm_k in "${__fvm_ix[@]}"; do
            __fvm_p=$__fvmc_s/${__fvmc_nm[__fvm_k]}
            if [[ -e $__fvm_p || -L $__fvm_p ]]; then
                fmcp_p_i+=("${#__fvm_ky[@]}") fmcp_p_p+=(.)
                __fvm_ky+=("$__fvm_k") fmcp_a+=("${__fvmc_it[__fvm_k]}") fmcp_b+=("$__fvm_p")
            elif [[ -L ${__fvmc_it[__fvm_k]} ]]; then __fvmc_lk+=("$__fvm_k") __fvmc_lr+=('')
            else __fvmc_bad[__fvm_k]='not copied'; fi
        done
        if (( ! ${#__fvm_ky[@]} )); then return 0; fi
        __fvm_r=0
        ttreecmp.read fmcp_a fmcp_am || __fvm_r=$?
        if (( ! __fvm_r )); then ttreecmp.read fmcp_b fmcp_bm || __fvm_r=$?; fi
        if (( ! __fvm_r )); then ttreecmp.compare -a 0 fmcp_am fmcp_bm fmcp_p || __fvm_r=$?; fi
        if (( __fvm_r == 1 )); then return 1; fi
        for __fvm_j in "${!__fvm_ky[@]}"; do
            __fvm_k=${__fvm_ky[__fvm_j]} __fvm_w=" ${TTREECMP_VERDICT[__fvm_j]-} "
            if (( __fvm_r )); then __fvmc_bad[__fvm_k]='not copied: its copy could not be checked'; continue; fi
            if [[ $__fvm_w == *' copy-unreadable '* || $__fvm_w == *' alias '* || $__fvm_w == *' gone '* ]]; then
                ttreecmp.why "$__fvm_j" || :
                __fvmc_bad[__fvm_k]="not copied: $RESULT" __fvm_sk[__fvm_j]=1
            elif [[ $__fvm_w == *' error '* || $__fvm_w == *' copy-error '* ]]; then __fvm_ag+=("$__fvm_k") __fvm_sk[__fvm_j]=1
            elif [[ $__fvm_w == *' unreadable '* ]]; then __fvmc_xu[__fvm_k]=1; fi
        done
        if (( __fvm_r )); then return 0; fi
        for __fvm_i in "${!TTREECMP_DIFF_ITEM[@]}"; do
            __fvm_j=${TTREECMP_DIFF_ITEM[__fvm_i]} __fvm_p=${TTREECMP_DIFF_PATH[__fvm_i]}
            __fvm_k=${__fvm_ky[__fvm_j]}
            if [[ -n ${__fvm_sk[__fvm_j]-} ]]; then continue; fi
            if [[ -z $__fvm_p ]]; then __fvmc_bad[__fvm_k]='not copied whole'; continue; fi
            case ${TTREECMP_DIFF_KIND[__fvm_i]} in
                u) __fvmc_bad[__fvm_k]='not copied: the size of its copy cannot be read' ;;
                m) if [[ -L ${__fvmc_it[__fvm_k]}/$__fvm_p ]]; then __fvmc_lk+=("$__fvm_k") __fvmc_lr+=("$__fvm_p"); else fv.fm._cpMiss "$__fvm_k" "$__fvm_p"; fi ;;
                *) __fvmc_rk+=("$__fvm_k") __fvmc_rr+=("$__fvm_p"); fv.fm._cpMiss "$__fvm_k" "$__fvm_p" ;;
            esac
        done
        if (( ${#__fvm_ag[@]} == ${#__fvm_ky[@]} )); then
            for __fvm_k in "${__fvm_ag[@]}"; do __fvmc_bad[__fvm_k]='not copied: its copy could not be checked'; done
            return 0
        fi
        __fvm_ix=(${__fvm_ag[@]+"${__fvm_ag[@]}"})
    done
}

# fv.fm._cpFix — the staged copies made right (4., 5.): the entries of _rk /
# _rr removed (one still there: its item is not placed), the links of _lk /
# _lr made, the folders changed given their source's time; one its owner
# cannot write is written with u+w, taken off again. rc 1 cancelled
fv.fm._cpFix() {
    local __fvm_k __fvm_j __fvm_p __fvm_r __fvm_c __fvm_y __fvm_f __fvm_i
    local __fvm_v=0 RESULT=''
    local -a __fvm_rp=() __fvm_ll=() __fvm_lb=() __fvm_un=() __fvm_a=() __fvm_m=() __fvm_g=() __fvm_ps=() __fvm_pd=() __fvm_t=() __fvm_o=() __fvm_sk=() __fvm_bn=() __fvm_ix=()
    local -A __fvm_se=() __fvm_ms=()
    for __fvm_j in "${!__fvmc_rk[@]}"; do
        __fvm_k=${__fvmc_rk[__fvm_j]} __fvm_r=${__fvmc_rr[__fvm_j]}
        if [[ -n ${__fvmc_bad[__fvm_k]-} ]]; then continue; fi
        __fvm_a+=("$__fvmc_q/${__fvmc_nm[__fvm_k]}/$__fvm_r")
        fv.fm._cpPar "$__fvm_k" "$__fvm_r"
    done
    for __fvm_j in "${!__fvmc_lk[@]}"; do
        __fvm_k=${__fvmc_lk[__fvm_j]} __fvm_r=${__fvmc_lr[__fvm_j]}
        if [[ -n ${__fvmc_bad[__fvm_k]-} ]]; then continue; fi
        if [[ -n $__fvm_r ]] && ! fv.fm._cpPar "$__fvm_k" "$__fvm_r"; then fv.fm._cpMiss "$__fvm_k" "$__fvm_r"; continue; fi
        __fvm_m+=("$__fvm_j") __fvm_g+=("${__fvmc_it[__fvm_k]}${__fvm_r:+/$__fvm_r}") __fvm_rp+=("${__fvmc_nm[__fvm_k]}${__fvm_r:+/$__fvm_r}")
    done
    if (( ${#__fvm_a[@]} + ${#__fvm_m[@]} == 0 )); then return 0; fi
    fv.fm._cpMode u+w __fvm_un
    if (( ${#__fvm_a[@]} )); then
        fv.fm._cpRm || return 1
        for __fvm_j in "${!__fvmc_rk[@]}"; do
            __fvm_k=${__fvmc_rk[__fvm_j]} __fvm_p=$__fvmc_s/${__fvmc_nm[__fvmc_rk[__fvm_j]]}/${__fvmc_rr[__fvm_j]}
            if fv.fm._cfIs "$__fvm_p"; then __fvmc_bad[__fvm_k]='not copied: a part of its copy that is not whole could not be removed'; fi
        done
    fi
    # (the links' targets: a file of NUL-ended ones per find batch, taken only when they are as many as the links)
    if (( ${#__fvm_g[@]} )) && ttreecmp.findPrints; then
        tjob.split __fvm_g
        __fvm_ix=("${TJOB_SPLIT[@]}")
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_ix[@]}; __fvm_j++ )); do
            tjob.sink || break
            __fvm_f=$RESULT
            tjob.add -i -w 0 -o "$__fvm_f" -- find -P "${__fvm_g[@]:__fvm_ix[__fvm_j]:__fvm_ix[__fvm_j + 1] - __fvm_ix[__fvm_j]}" -maxdepth 0 -printf '%l\0' || break
            __fvm_sk+=("$__fvm_f") __fvm_bn+=("$RESULT")
        done
        fv.fm.jobRun || return 1
        for __fvm_j in "${!__fvm_sk[@]}"; do
            __fvm_a=()
            { mapfile -t -d '' __fvm_a < "${__fvm_sk[__fvm_j]}"; } 2>/dev/null || :
            if ! [ "${TJOB_STATUS[__fvm_bn[__fvm_j]]-}" = 0 ] || (( ${#__fvm_a[@]} != __fvm_ix[__fvm_j + 1] - __fvm_ix[__fvm_j] )); then continue; fi
            __fvm_i=${__fvm_ix[__fvm_j]}
            for __fvm_y in "${!__fvm_a[@]}"; do __fvm_t[__fvm_i + __fvm_y]=${__fvm_a[__fvm_y]}; done
        done
    fi
    # (made one by one, each a batch: made is status 0 and a link there — a name T folds into another's
    # link is not —; -n: never into the folder such a link names; again while a round made any: a link to a link.
    # A status bash lost (254) does not tell whose the link there is: what that round made is removed and the
    # round done again, twice at most)
    __fvm_ix=(${__fvm_m[@]+"${!__fvm_m[@]}"})
    while (( ${#__fvm_ix[@]} )); do
        __fvm_o=() __fvm_lb=() __fvm_a=() __fvm_c=0
        for __fvm_y in "${__fvm_ix[@]}"; do
            __fvm_p=${__fvm_rp[__fvm_y]}
            if [[ -n ${__fvm_t[__fvm_y]-} ]] && ! [[ -e $__fvmc_s/$__fvm_p || -L $__fvmc_s/$__fvm_p ]]; then
                if fv.fm._cpAdd 0 ln -s -n -- "${__fvm_t[__fvm_y]}" "$__fvmc_q/$__fvm_p"; then __fvm_lb[__fvm_y]=$REPLY __fvm_ll[__fvm_y]=$REPLY; fi
            fi
        done
        fv.fm.jobRun || return 1
        for __fvm_y in ${__fvm_lb[@]+"${!__fvm_lb[@]}"}; do
            if [ "${TJOB_STATUS[${__fvm_lb[__fvm_y]}]-}" = 254 ]; then __fvm_c=1; fi
            if [[ -L $__fvmc_s/${__fvm_rp[__fvm_y]} ]]; then __fvm_a+=("$__fvmc_q/${__fvm_rp[__fvm_y]}"); fi
        done
        if (( __fvm_c && __fvm_v < 2 )); then
            __fvm_v=$(( __fvm_v + 1 ))
            fv.fm._cpRm || return 1
            continue
        fi
        for __fvm_y in "${__fvm_ix[@]}"; do
            __fvm_p=${__fvm_rp[__fvm_y]}
            if [[ -z ${__fvm_lb[__fvm_y]-} || ! -L $__fvmc_s/$__fvm_p ]] || ! [ "${TJOB_STATUS[${__fvm_lb[__fvm_y]}]-}" = 0 ]; then __fvm_o+=("$__fvm_y")
            elif fv.fm._cpSay "$__fvmc_q/$__fvm_p" "$__fvmc_s/$__fvm_p"; then __fvmc_tl[k$__fvm_i]=1; fi
        done
        if (( ${#__fvm_o[@]} == ${#__fvm_ix[@]} )); then break; fi
        __fvm_ix=(${__fvm_o[@]+"${__fvm_o[@]}"})
    done
    # (why one is not made: what its last ln said; cp's words only where no ln was run)
    if (( ${#__fvm_ix[@]} )); then
        for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do __fvm_ms[k${TJOB_LINES_BATCH[__fvm_j]}]=${TJOB_LINES[__fvm_j]##*': '}; done
    fi
    for __fvm_y in ${__fvm_ix[@]+"${__fvm_ix[@]}"}; do
        __fvm_j=${__fvm_m[__fvm_y]}
        __fvm_k=${__fvmc_lk[__fvm_j]} __fvm_r=${__fvmc_lr[__fvm_j]} __fvm_p=${__fvm_rp[__fvm_y]}
        __fvm_f='its copy could not be made'
        if [[ -n ${__fvm_ll[__fvm_y]-} ]]; then
            __fvm_f=${__fvm_ms[k${__fvm_ll[__fvm_y]}]:-$__fvm_f}
            if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ $__fvm_f == 'No such file'* ]]; then __fvm_f='Windows makes no link to what is not there'; fi
        elif fv.fm._cpSay "$__fvmc_q/$__fvm_p" "$__fvmc_s/$__fvm_p" "${__fvm_g[__fvm_y]}"; then __fvm_f=$REPLY; fi
        fv.fm._nm "${__fvm_t[__fvm_y]:-?}" 40
        if [[ -n $__fvm_r ]]; then fv.fm._cpMiss "$__fvm_k" "$__fvm_r" "link to $REPLY: $__fvm_f"
        else __fvmc_bad[__fvm_k]="link to $REPLY not made: $__fvm_f"; fi
    done
    # (-c, and only a folder still there: never one made)
    for __fvm_j in "${!__fvm_pd[@]}"; do
        __fvm_p=${__fvm_pd[__fvm_j]}
        if [[ -d $__fvmc_s/$__fvm_p && ! -L $__fvmc_s/$__fvm_p ]]; then fv.fm._cpAdd 0 touch -c -r "${__fvm_ps[__fvm_j]}" -- "$__fvmc_q/$__fvm_p" || :; fi
    done
    fv.fm.jobRun || return 1
    fv.fm._cpMode u-w __fvm_un
}

# fv.fm._cpRm — in fv.fm._cpFix: the staged paths of its __fvm_a removed. rc 1
# cancelled
fv.fm._cpRm() {
    local __fvm_j RESULT=''
    if (( ! ${#__fvm_a[@]} )); then return 0; fi
    tjob.split __fvm_a
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        # (one refused: what it would have removed is still there, and the caller looks)
        fv.fm._cpAdd 0 rm -rf -- "${__fvm_a[@]:TJOB_SPLIT[__fvm_j]:TJOB_SPLIT[__fvm_j + 1] - TJOB_SPLIT[__fvm_j]}" || :
    done
    fv.fm.jobRun || return 1
}

# fv.fm._cpPar K REL — in fv.fm._cpFix: the staged folder of item K's entry
# REL noted once (its source for touch -r, u+w where its owner cannot write
# it). rc 1: no such folder in S
fv.fm._cpPar() {
    local __fvm_d=${__fvmc_nm[$1]} __fvm_e=${__fvmc_it[$1]}
    if [[ $2 == */* ]]; then __fvm_d+=/${2%/*} __fvm_e+=/${2%/*}; fi
    if [[ -L $__fvmc_s/$__fvm_d || ! -d $__fvmc_s/$__fvm_d ]]; then return 1; fi
    if [[ -n ${__fvm_se[k$__fvm_d]+x} ]]; then return 0; fi
    __fvm_se[k$__fvm_d]=1 __fvm_ps+=("$__fvm_e") __fvm_pd+=("$__fvm_d")
    if ! [[ -w $__fvmc_s/$__fvm_d ]]; then __fvm_un+=("$__fvmc_s/$__fvm_d"); fi
}

# fv.fm._cpFinish — 6.: the staged items not in _bad put into T (stage 19,
# "conflicts" below: the plan, then its batches); _pl 1 placed, 2 not, _bad
# why. From here (_fin 1) a cancel leaves S to fv.fm.jobEnd (tjob.keep). Between the
# look at T/NAME and the rename mv's -n is what keeps an entry made in T
# (BSD's mv takes a link to nothing for none: a known limit). rc 1 cancelled
fv.fm._cpFinish() {
    local __fvm_k __fvm_j __fvm_p __fvm_r=0 __fvm_t=0 __fvm_w=0 __fvmw_i=0 __fvmw_g=0 __fvmw_ph=0 __fvmw_nc=0
    local -a __fvm_a=() __fvm_rw=() __fvm_m=() __fvm_ms=() __fvm_mm=() __fvm_dn=() __fvm_cu=() __fvm_md=() __fvmw_dl=()
    local -a __fvmw_pe=() __fvmw_nx=() __fvmw_go=() __fvmw_gl=() __fvmw_bf=() __fvmw_bd=() __fvmw_rp=() __fvmw_rd=() __fvmw_bb=()
    local -A __fvmw_gr=() __fvmw_ch=() __fvmw_rl=()
    if ! tjob.isStage "$__fvmc_s"; then return 0; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_w=1; fi
    tjob.keep 1
    __fvmc_fin=1
    fv.fm._jbsay "Placing$__FV_FM_DOTS"
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ ${__fvmc_rt[__fvm_k]-} == r ]]; then fv.fm._mvRen "$__fvm_k" || return 1; fi; done
    fv.fm._cfWalk f || return 1
    fv.fm._cpMode u+w __fvm_m
    __fvmw_pe=(${__fvmc_yp[@]+"${!__fvmc_yp[@]}"})
    while (( ${#__fvmw_pe[@]} )); do
        __fvmw_ph=0 __fvmw_i=0 __fvmw_nc=0 __fvmw_go=() __fvmw_gl=() __fvmw_bf=() __fvmw_bd=() __fvmw_gr=() __fvmw_bb=()
        tjob.work fv.fm._cfB || __fvm_r=1
        if ! fv.fm._cpHere; then __fvmw_pe=(); break; fi
        for __fvm_j in ${__fvmw_bf[@]+"${!__fvmw_bf[@]}"}; do
            __fvm_a=()
            { mapfile -t -d '' __fvm_a < "${__fvmw_bf[__fvm_j]}"; } 2>/dev/null || :
            for __fvm_p in ${__fvm_a[@]+"${__fvm_a[@]}"}; do
                __fvm_k=changed
                if [[ $__fvm_p == */ ]]; then __fvm_k=lost __fvm_p=${__fvm_p%/}; fi
                __fvmw_ch[k${__fvmw_bd[__fvm_j]:+${__fvmw_bd[__fvm_j]}/}$__fvm_p]=$__fvm_k
            done
        done
        # (an `mv -f` that failed: what it has replaced all the same is read)
        __fvmw_i=0 __fvmw_rp=() __fvmw_rd=()
        tjob.work fv.fm._cfR || { __fvm_r=1; while fv.fm._cfR; do :; done; }
        if (( ${#__fvmw_rp[@]} )); then fv.fm._cfStat __fvmw_rp __fvmw_rd || { __fvm_r=1; fv.fm._cfStat __fvmw_rp __fvmw_rd || :; }; fi
        __fvmw_i=0 __fvmw_nx=() __fvmw_rl=()
        tjob.work fv.fm._cfV || { __fvm_r=1; while fv.fm._cfV; do :; done; }
        __fvmw_pe=(${__fvmw_nx[@]+"${__fvmw_nx[@]}"}) __fvm_t=$(( __fvm_t + 1 ))
        # (Windows renames no folder while a program has a file in it open: a scanner looks at each new one
        # for a moment; what is not placed yet is tried again, 4 times, half a second apart. Elsewhere again
        # only when the file to be replaced is gone)
        if (( __fvm_r || __fvm_t > 4 || ! (__fvm_w || __fvmw_nc) )); then break; fi
        if (( __fvm_w && ${#__fvmw_pe[@]} )); then
            fv.fm._cpAdd 0 sleep 0.5 || :
            fv.fm.jobRun || { __fvm_r=1; break; }
        fi
    done
    for __fvm_j in ${__fvmw_pe[@]+"${__fvmw_pe[@]}"}; do if (( __fvm_r )); then fv.fm._cfEnd "$__fvm_j" cancelled; else fv.fm._cfEnd "$__fvm_j" stuck; fi; done
    # (one item with a new name, renamed: is it what is there under that name?)
    if (( __fvmc_mv )) && [[ -n $__fvmc_n ]] && fv.fm._cpHere; then
        for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ ${__fvmc_rt[__fvm_k]-} == s && ${__fvmc_pl[__fvm_k]-} == 1 ]]; then fv.fm._mvNew "$__fvm_k" "${__fvmc_it[__fvm_k]##*/}" || :; fi; done
    fi
    __fvm_m=() __fvmw_rl=()
    for __fvm_j in ${__fvm_rw[@]+"${__fvm_rw[@]}"}; do
        __fvm_p=${__fvmc_yp[__fvm_j]}
        fv.fm._cfSrc "${__fvmc_yk[__fvm_j]}" "$__fvm_p" "${__fvmc_yr[__fvm_j]}"
        # (a move's own folder, not moved: its mode back, T there or not)
        if [[ ${__fvmc_rt[${__fvmc_yk[__fvm_j]}]-} == s && -d $REPLY && ! -L $REPLY ]]; then __fvm_ms+=("$REPLY"); continue; fi
        if ! fv.fm._cfIs "$REPLY"; then
            if [[ $__fvm_p == */* ]] && ! fv.fm._cfReal "${__fvm_p%/*}"; then continue; fi
            REPLY=$__fvmc_d$__fvm_p
        fi
        if [[ -d $REPLY && ! -L $REPLY ]]; then __fvm_m+=("$REPLY"); fi
    done
    fv.fm._cpMode u-w __fvm_ms
    if ! fv.fm._cpHere; then return "$__fvm_r"; fi
    fv.fm._cpMode u-w __fvm_m
    # (a move's source folders emptied by the merge)
    if (( ${#__fvm_md[@]} )); then
        for (( __fvm_j = ${#__fvm_md[@]} - 1; __fvm_j >= 0; __fvm_j-- )); do __fvmw_dl+=("${__fvm_md[__fvm_j]}"); done
        fv.fm._mvRmd || __fvm_r=1
    fi
    for __fvm_k in ${__fvm_mm[@]+"${__fvm_mm[@]}"}; do
        if [[ -z ${__fvm_cu[__fvm_k]-} ]]; then
            __fvmc_pl[__fvm_k]=1
            if [[ ${__fvmc_rt[__fvm_k]-} == s && -z ${__fvmc_sk[__fvm_k]-} ]] && fv.fm._cfIs "${__fvmc_it[__fvm_k]}"; then __fvmc_kp[__fvm_k]='moved, but its folder is still there: something came into it, or it could not be removed'; fi
        elif [[ -n ${__fvm_dn[__fvm_k]-} ]]; then __fvmc_pl[__fvm_k]=2 __fvmc_bad[__fvm_k]='copied in part (cancelled)'; fi
    done
    return "$__fvm_r"
}

# fv.fm._copy [mv|ren] — F5 in the active panel (see above). Nothing to copy (`..`):
# nothing. mv: F6; ren: Shift+F6, the focused entry only ("move" below): the
# panel's folder is held before the box (_sh), as F8's
fv.fm._copy() {
    if [[ -z ${1-} ]]; then fv.fm._cpKey copy; return; fi
    local __fvmc_so=1
    local -A __fvmc_sh=()
    fv.fm._cpKey "$1"
    fv.fm._mvDrop
}

# fv.fm._cpKey copy|mv|ren — fv.fm._copy's body
fv.fm._cpKey() {
    local __fvm_an __fvm_e __fvm_x __fvmc_pn __fvmc_to='' __fvmc_as='' __fvm_v=move RESULT=''
    local -a __fvm_tg=() fmcp_it=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    if [ "$1" = ren ] && [[ -n ${__FV_FM_PL[__fvm_an]-} ]]; then fv.fm._plRename "$__fvm_an"; return 0; fi
    __fvmc_pn=$__fvm_an
    if [ "$1" = copy ]; then __fvm_v=copy; fv.fm._targets "$__fvm_an" __fvm_tg all || return 0
    else
        # (in a plugin's panel no entry is one that kfm keeps)
        if [ "$1" = mv ]; then fv.fm._targets "$__fvm_an" __fvm_tg ${__FV_FM_PL[__fvm_an]:+all} || :
        else
            __fvm_v=rename
            local -n __fvm_or=__FMFV_${__fvm_an}_ord
            fv.fm._pull "$__fvm_an"
            __fvm_e=${__fvm_or[${__FV_FM_FOC[__fvm_an]:-0}]-} REPLY=0
            if [[ -n $__fvm_e ]] && ! fv.fm._isUp "$__fvm_an" "$__fvm_e"; then if fv.fm._keep "$__fvm_an" "$__fvm_e"; then REPLY=1; else __fvm_tg=("$__fvm_e"); fi; fi
        fi
        if (( ! ${#__fvm_tg[@]} )); then
            if (( ${REPLY:-0} )); then fv.fm._msg '%s' "Cannot $__fvm_v: a folder that holds this panel, or a root"; fi
            return 0
        fi
        # (one target a plugin stands on: one box, no question, no hold)
        if (( ${#__fvm_tg[@]} == 1 )) && fv.fm._srcStop "$__fvm_an" "${__fvm_tg[@]}" "$__fvm_v"; then return 0; fi
        if [[ -z ${__FV_FM_PL[__fvm_an]-} ]] && tjob.hold "${__FV_FM_D[__fvm_an]}"; then __fvmc_sh[k${__FV_FM_D[__fvm_an]}]=$RESULT; fi
    fi
    if [[ -n ${__FV_FM_PL[__fvm_an]-} ]]; then
        # (a plugin's entries are names, not paths)
        local -n __fvm_yn=__FMFV_${__fvm_an}_name
        for __fvm_e in "${__fvm_tg[@]}"; do fmcp_it+=("${__fvm_yn[__fvm_e]}"); done
    else
        fv.fm._lgNames "$__fvm_an" __fvm_tg
        for __fvm_e in ${__fvm_tg[@]+"${__fvm_tg[@]}"}; do if fv.fm._lgPath "$__fvm_an" "$__fvm_e"; then fmcp_it+=("$REPLY"); fi; done
    fi
    if (( ! ${#fmcp_it[@]} )); then return 0; fi
    # (`Verb NAME to:` in one row: the name is cut, never the end)
    local __fvm_sw __fvm_sh __fvm_tw
    fv.fm._scr
    __fvm_tw=$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 5 ))
    __fvm_x=$__fvm_v
    if [ "$1" = ren ]; then __fvm_x=Rename; fi
    fv.fm._many "$__fvm_an" __fvm_tg "$(( __fvm_tw - ${#__fvm_x} - 6 ))"
    if (( ${#__fvm_tg[@]} > 1 && ${#__fvm_x} + ${#REPLY} + 6 > __fvm_tw )); then REPLY="${#__fvm_tg[@]} items"; fi
    if [ "$1" = ren ]; then
        fv.fm._cpDlg "Rename $REPLY to:" "${fmcp_it[0]##*/}" Rename || return 0
        __fvm_x=$REPLY
        if ! fv.fm._rnTo "$__fvm_an" "$__fvm_x" "${fmcp_it[0]}"; then
            if [[ -n $REPLY ]]; then fv.fm._msg 'Cannot rename to %s: %s' "$__fvm_x" "$REPLY"; fi
            return 0
        fi
    else
        local __fvm_lb="${__fvm_v^} $REPLY to:" __fvm_o=$(( 1 - __fvm_an )) __fvm_nt='' __fvm_pi=''
        local __fvm_to=${__FV_FM_D[__fvm_o]-}
        # (into a plugin: the panel's title stands for its place when kfm can do that, else no target and why. After the
        # label: fv.fm._can answers in REPLY)
        if [[ -n ${__FV_FM_PL[__fvm_o]-} ]]; then
            if fv.fm._can "$__fvm_o" "${__fvm_v}in"; then __fvm_pi=1 REPLY='copy it to a folder first'; fi
            if [[ -n $__fvm_pi && -z ${__FV_FM_PL[__fvm_an]-} ]]; then __fvm_to=${__FV_FM_PT[__fvm_o]}
            else __fvm_pi='' __fvm_to='' __fvm_nt=${REPLY:+"Not into ${__FV_FM_PL[__fvm_o]}: $REPLY"}; fi
        fi
        fv.fm._cpDlg "$__fvm_lb" "$__fvm_to" "${__fvm_v^}" "$__fvm_nt" || return 0
        __fvm_x=$REPLY
        if [[ -n $__fvm_pi ]] && [ "$__fvm_x" = "$__fvm_to" ]; then
            if [ "$1" = mv ]; then fv.fm._plMove "$__fvm_o" "$__fvm_an"; else fv.fm._plPut "$__fvm_o" "$__fvm_an"; fi
            return 0
        fi
        if ! fv.fm._cpTo "$__fvm_an" "$__fvm_x" "${#fmcp_it[@]}"; then
            fv.fm._msg "Cannot $__fvm_v to %s: %s" "$__fvm_x" "$REPLY"
            return 0
        fi
    fi
    fv.fm._did "$__fvm_an"
    # (F5 / F6 into the folder the other panel shows: done there too)
    __fvm_x=$(( 1 - __fvm_an ))
    if ! [ "$1" = ren ] && [[ $__fvmc_to -ef ${__FV_FM_D[__fvm_x]-} ]]; then fv.fm._did "$__fvm_x"; fi
    if [[ -n ${__FV_FM_PL[__fvm_an]-} ]]; then fv.fm._unOut "$__fvm_an" fmcp_it "$__fvmc_to" "$__fvmc_as" "${__fvm_v#copy}"; return 0; fi
    if [ "$1" = copy ]; then fv.fm.copyItems fmcp_it "$__fvmc_to" "$__fvmc_as" || :; return 0; fi
    fv.fm.moveItems fmcp_it "$__fvmc_to" "$__fvmc_as" || :
    # (renamed: the focus on the new name)
    if [[ -n $__fvmc_as && $__fvmc_to -ef ${__FV_FM_D[__fvm_an]} ]]; then
        # (rc 1, the old name is not listed any more: only then)
        local __fvm_r=0
        tdirectory.hasEntry "${fmcp_it[0]}" || __fvm_r=$?
        if (( __fvm_r == 1 )); then fv.fm._lgCut "$__fvmc_as"; fv.fm._focus "$__fvm_an" "$REPLY" || :; fi
    fi
}

# fv.fm._rnTo N TEXT PATH — Shift+F6's line read: the new name of PATH, an
# entry of panel N (_to its folder, _as the name). rc 1, REPLY why not ('' the
# name it has). A folder is not merged into another by a rename: F6 does that
fv.fm._rnTo() {
    REPLY=''
    if [ "$2" = "${3##*/}" ]; then return 1; fi
    if [[ $2 == */* ]] || { [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ $2 == *\\* ]]; }; then REPLY='a name has no / in it (F6 moves to another folder)'; return 1; fi
    if [ "$2" = . ] || [ "$2" = .. ]; then REPLY='it is a folder itself'; return 1; fi
    __fvmc_to=${__FV_FM_D[$1]} __fvmc_as=$2
    fv.fm._join "$__fvmc_to" "$2"
    local RESULT
    # (only sameEntry's 0, the folder is PATH under this spelling, lets it through)
    if [[ -d $REPLY && ! -L $REPLY ]] && ! tdirectory.sameEntry "$3" "$REPLY"; then REPLY='a folder of that name is there'; return 1; fi
}

# fv.fm._cpTo N TEXT COUNT — the target line read, for COUNT items of panel
# N: __fvmc_to the folder, __fvmc_as the new name ('' none). TEXT absolute
# (/…; C:/…, C:\…, \\host\… on the Windows runtimes) or relative to panel N's
# folder, `..` textually (fv.fm._abs: as kfm's cd). An existing folder, a link
# to one too: into it. Else, one item and no `/`, `.` or `..` at the end:
# that name in its folder, which must exist (a name taken is the engine's to
# list). A plugin's place (`NAME:...`, the text as it came) is never a file
# name: `./NAME:...` is one. rc 1, REPLY why not
fv.fm._cpTo() {
    local __fvm_p=$2 __fvm_d __fvm_c __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_a=0
    __fvmc_to='' __fvmc_as=''
    if fv.fm._plName "$2"; then REPLY="a plugin's place is not typed here: show it in the other panel; ./ before it makes it a file name"; return 1; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_p=${__fvm_p//\\//}
        if [[ $__fvm_p == ["$__fvm_l"]: || $__fvm_p == ["$__fvm_l"]:/* ]]; then __fvm_a=1
        elif [[ $__fvm_p == ["$__fvm_l"]:* ]]; then REPLY="a drive's path needs a / after its colon"; return 1; fi
    fi
    if (( ! __fvm_a )) && ! [[ $__fvm_p == /* ]]; then fv.fm._base "$1"; fv.fm._join "$REPLY" "$__fvm_p"; __fvm_p=$REPLY; fi
    __fvm_c=${__fvm_p##*/}
    fv.fm._abs "$__fvm_p"
    __fvm_p=$REPLY
    if [[ -d $__fvm_p ]]; then __fvmc_to=$__fvm_p; return 0; fi
    __fvm_d=${__fvm_p%/*}
    if [[ -z $__fvm_d ]]; then __fvm_d=/; elif [[ $__fvm_d == ["$__fvm_l"]: ]]; then __fvm_d+=/; fi
    if (( $3 == 1 )) && [[ -n $__fvm_c && -d $__fvm_d ]] && ! [ "$__fvm_c" = . ] && ! [ "$__fvm_c" = .. ]; then
        __fvmc_to=$__fvm_d __fvmc_as=${__fvm_p##*/}
        return 0
    fi
    REPLY='no such folder (F7 makes one)'
    if [[ -e $__fvm_p || -L $__fvm_p ]]; then REPLY='it is not a folder'; fi
    return 1
}

# fv.fm._cpDlg LABEL DIR [TITLE [NOTE [CHECK]]] — F5's box (TITLE Copy; F6's; Shift+F6's
# Rename and Alt+F5's Pack: no history) (64 wide at most, 9 high; fv.fm._msg's
# frame): LABEL over an input line that holds DIR, all selected, with a
# history (list HLC: Down on the line; OK records it), [OK] (the default) and
# [Cancel]. rc 0, REPLY = the text; 1: Cancel, Esc, Ctrl+C, nothing in the
# line, no box. The line shows no control character and has an end: left as
# it came it is DIR itself (then without a history: it would keep the path
# shown, not the real one). NOTE: a row under the line, cut with `…` to less
# than the row (a full one would be wrapped, and the rest not seen). CHECK: a row more, the
# text of a check box, on when the caller's __fvmc_own is 1, which is its state on OK. A plain
# name, not a reserved one: as fvfmhist
fv.fm._cpDlg() {
    local __fvm_w __fvm_x __fvm_y __fvm_d=fvfmcopy __fvm_i __fvm_s __fvm_r __fvm_t='' __fvm_c='' __fvm_b=5 __fvm_sw __fvm_sh
    fv.fm._scr
    if [[ -n ${5-} ]]; then __fvm_b=6; fi
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw )) __fvm_y=$(( (__fvm_sh - 4 - __fvm_b) / 2 ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    REPLY=''
    TDialog.new "$__fvm_d" "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 4 + __fvm_b ))" "${3:-Copy}" || return 1
    [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]] || return 1
    fv.views._newReserved "$__fvm_d" label TStaticText 3 2 "$(( __fvm_w - 2 ))" 3 "$1" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" input TInputLine 3 3 "$(( __fvm_w - 6 ))" 4 1024 || :
    __fvm_i=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_i" || :
    fv.dialogs.setText "$__fvm_i" "$2" || :
    fv.dialogs.getText "$__fvm_i" || :
    __fvm_s=$RESULT
    if [ "$__fvm_s" = "$2" ] && ! [ "${3-}" = Rename ] && ! [ "${3-}" = Pack ]; then
        fv.views._newReserved "$__fvm_d" hist THistory "$(( __fvm_w - 6 ))" 3 "$(( __fvm_w - 3 ))" 4 "$__fvm_i" "$__FV_FM_HLC" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    fi
    if [[ -n ${4-} ]]; then
        fv.fm._nm "$4" "$(( __fvm_w - 6 ))"
        fv.views._newReserved "$__fvm_d" note TStaticText 3 4 "$(( __fvm_w - 2 ))" 5 "$REPLY" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
        REPLY=''
    fi
    if [[ -n ${5-} ]]; then
        fv.views._newReserved "$__fvm_d" check TCheckBoxes 2 5 "$(( __fvm_w - 2 ))" 6 "$5" || :
        __fvm_c=$RESULT
        printf -v "${__fvm_c}_data[Value]" '%s' "$__fvmc_own"
        fv.views.insert "$__fvm_d" "$__fvm_c" || :
    fi
    __fvm_x=$(( (__fvm_w - 22) / 2 ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" "$__fvm_b" "$(( __fvm_x + 10 ))" "$(( __fvm_b + 2 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton "$(( __fvm_x + 12 ))" "$__fvm_b" "$(( __fvm_x + 22 ))" "$(( __fvm_b + 2 ))" Cancel cmCancel "$FV_BF_NORMAL" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_r=${RESULT-}
    if [ "$__fvm_r" = cmOK ] && fv.dialogs.getText "$__fvm_i"; then __fvm_t=$RESULT; fi
    if [[ -n $__fvm_c && -n ${__FV_VW_LIVE[$__fvm_c]-} ]]; then
        local -n __fvm_cd=${__fvm_c}_data
        __fvmc_own=$(( ${__fvm_cd[Value]:-0} & 1 ))
    fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    if [[ -n $__fvm_t ]] && [ "$__fvm_t" = "$__fvm_s" ]; then __fvm_t=$2; fi
    REPLY=$__fvm_t
    [[ -n $__fvm_t ]]
}

# ---- names longer than the runtime's (Windows; FM-N31) -------------------------------------------
# Windows allows names of 255 characters, the Windows runtimes 255 bytes in UTF-8:
# they list what is longer under a cut name and open nothing by it. Windows' own
# programs can, by the whole name (tdirectory.entriesFull), so F5, F6, Shift+F6, F8 and F3
# work on such an entry through them:
#
# * fv.fm._lgNames puts the whole names beside the targets before any question, so
#   the question shows them. Of rows that look alike (the same when cut) each has its own; one
#   whose name is not known for certain is left out, with a box. From there on an item's path
#   ends in the whole name: more than 255 bytes, which no other path has (fv.fm._lgIs).
# * fv.fm.delItems and fv.fm._cpItems do the other items first, as ever, then these: a
#   job of their own (fv.fm._lgDel, fv.fm._lgCp), a batch an item, the sh text LGS with
#   cmd's del, rd, copy and move and with robocopy. Each batch looks at the entry
#   before and after: its status is what is there then, not what cmd says (del's status is
#   0 when it deleted nothing, move writes over a file without a word).
# * Refused: a name the target has already (no question yet), a link, and for a copy or a move
#   a hidden or system file, which copy and move do not see. A folder is copied whole
#   or not at all, into the job's staging folder first; links in it are not copied, which is
#   told. A move to another drive is a copy, compared, then a delete.
# * F3 shows a copy with a short name; F4 says why not.

# fv.fm._lgIs PATH — rc 0: PATH ends in such a whole name. No fork
fv.fm._lgIs() {
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || return 1
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_n=${1##*/}
    (( ${#__fvm_n} > 255 ))
}

# fv.fm._lgCut NAME — REPLY = what the runtime leaves of NAME: 255 bytes, but a
# character that lacks more than one of its bytes goes whole
fv.fm._lgCut() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i=256
    REPLY=$1
    if (( ${#1} < 256 )); then return 0; fi
    while [[ ${1:__fvm_i:1} == [$'\x80'-$'\xbf'] ]]; do __fvm_i=$(( __fvm_i - 1 )); done
    if (( __fvm_i == 256 )); then __fvm_i=255; fi
    REPLY=${1:0:__fvm_i}
}

# fv.fm._lgTwin N E — rc 0: panel N has another row that looks like E's
fv.fm._lgTwin() {
    local -n __fvm_tn=__FMFV_${1}_name
    local __fvm_e=$2
    # (the listing is in byte order: they are neighbours)
    { (( __fvm_e )) && [ "${__fvm_tn[__fvm_e - 1]-}" = "${__fvm_tn[__fvm_e]}" ]; } || [ "${__fvm_tn[__fvm_e + 1]-}" = "${__fvm_tn[__fvm_e]}" ]
}

# fv.fm._lgNames N ARR — the caller's __fvml_fn[E] = the whole name of each entry E of ARR
# (indexes, by name) that needs one, __fvml_du[E] = 1 for one with a twin. A twin whose
# name is not known goes out of ARR (a box says so); any other keeps its cut name, by which
# the engines say that it is too long
fv.fm._lgNames() {
    local -n __fvm_ga=$2
    local __fvm_x=0
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || return 0
    fv.fm._lgLook "$1"
    if (( __fvm_x )); then fv.fm._msg '%s' "Two names here are the same for kfm, and which one is meant is not certain: read the folder again (Ctrl+R), or rename one in the Explorer"; fi
}
fv.fm._lgLook() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind
    local __fvm_e __fvm_f __fvm_k RESULT REPLY fmlf_dir=${__FV_FM_D[$1]}
    local -a __fvm_y=() __fvm_o=() __fvm_m=() fmlf_name=() fmlf_kind=() fmlf_full=()
    __fvm_f=$'\xc3\xa4'
    if (( ${#__fvm_f} == 1 )); then
        # (LC_ALL readonly and not C: no name's bytes can be counted here)
        for __fvm_e in ${__fvm_ga[@]+"${__fvm_ga[@]}"}; do if fv.fm._lgTwin "$1" "$__fvm_e"; then __fvm_x=1; else __fvm_o+=("$__fvm_e"); fi; done
        __fvm_ga=(${__fvm_o[@]+"${__fvm_o[@]}"})
        return 0
    fi
    for __fvm_e in ${__fvm_ga[@]+"${__fvm_ga[@]}"}; do
        if (( ${#__fvm_nm[__fvm_e]} < 253 )); then continue; fi
        if fv.fm._lgTwin "$1" "$__fvm_e"; then __fvml_du[__fvm_e]=1; else fv.fm._join "$fmlf_dir" "${__fvm_nm[__fvm_e]}"; if [[ -e $REPLY || -L $REPLY ]]; then continue; fi; fi
        __fvm_y[__fvm_e]=1
    done
    if (( ! ${#__fvm_y[@]} )); then return 0; fi
    for __fvm_e in "${!__fvm_nm[@]}"; do
        if (( ${#__fvm_nm[__fvm_e]} < 253 )); then continue; fi
        __fvm_m[__fvm_e]=${#fmlf_name[@]} fmlf_name+=("${__fvm_nm[__fvm_e]}") fmlf_kind+=("${__fvm_kd[__fvm_e]-}")
    done
    tdirectory.entriesFull fmlf >/dev/null 2>&1 || :
    for __fvm_e in "${__fvm_ga[@]}"; do
        if [[ -n ${__fvm_y[__fvm_e]-} ]]; then
            __fvm_f=${fmlf_full[${__fvm_m[__fvm_e]}]-}
            if (( ${#__fvm_f} > 255 )); then __fvml_fn[__fvm_e]=$__fvm_f
            elif [[ -z $__fvm_f && -n ${__fvml_du[__fvm_e]-} ]]; then __fvm_x=1; continue; fi
        fi
        __fvm_o+=("$__fvm_e")
    done
    __fvm_ga=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._lgPath N E — fv.fm._epath with the whole name, where __fvml_fn has one
fv.fm._lgPath() {
    if [[ -n ${__fvml_fn[$2]-} ]]; then fv.fm._join "${__FV_FM_D[$1]}" "${__fvml_fn[$2]}"; else fv.fm._epath "$1" "$2"; fi
}

# The sh text, run in C.UTF-8 (the locale the names are given to Windows in): OP BIN SYS32
# ARGS… — del KIND DIR NAME (KIND the question's: f, d with all in it, e an empty folder);
# cp|mv DIR NAME T TNAME STAGE K; src with mv's words (its source, once 30 said so); get DIR NAME
# T TNAME; at DIR NAME (0 there, 10 not); rd PATH (a staging folder). The
# names go to cmd in variables that it puts in after it has read its line (/v:on: a
# %, & or ! in one means nothing), as \\?\… (no limit for the path's length). Status: 0 done
# and seen to be; 10 gone, 11 T has the name, 12 a link, 13 hidden or system, 14 not
# done, 15 the source changed after its copy (kept), 16 the copy not whole (nothing in T), 17 into
# itself, 18 done but for the links in it (a move: source kept), 19 no tools, 20 another kind by now,
# 21 a . or a blank ends the name (robocopy and `if exist` take it for the name without), 22 a
# folder not deleted, or only in part, 23 the same of a source whose copy is there, 30 a move to
# another drive: the copy is in its place, now `src`. That is a batch of its own, so a cancel can be
# told truly; it compares once more, as somebody may have written to the source meanwhile
__FV_FM_LGS='
op=$1 b=$2 w=$3
shift 3
unset DIRCMD COPYCMD
nl="
"
export KA KB MSYS2_ARG_CONV_EXCL="*" MSYS2_ENV_CONV_EXCL="*"
[ -x "$w/cmd.exe" ] || exit 19
run() { "$w/cmd.exe" /d /v:on /c "$@" </dev/null >/dev/null 2>&1; }
win() {
    p=$("$b/cygpath" -w -- "$1") || exit 19
    case $p in
        "\\\\?\\"*) ;;
        "\\\\"*) p="\\\\?\\UNC\\${p#??}" ;;
        *) p="\\\\?\\$p" ;;
    esac
    p=${p%"\\"}
}
# A network path, \\?\UNC\…: `del` and `dir` of cmd take none ("syntax is incorrect", whatever the
# name), everything else here does. \\server\share without the \\?\ is no way round: a path of more
# than 260 characters then needs a setting of the system, and a folder `X.` is read as `X`, its neighbour.
# So Windows PowerShell does these by calls of the system: ps PATH CODE, PATH is $p (0.2 s; an error: 3)
net() { case $1 in "\\\\?\\UNC\\"*) return 0 ;; esac; return 1; }
ps() { KA=$1 "$w/WindowsPowerShell/v1.0/powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "trap { exit 3 }; \$p = \$env:KA; $2" </dev/null 2>/dev/null; }
# No cmdlet in CODE: started from PowerShell 7 it may not find them
# (the folders and links in $p, not through links, as UTF-8. Status 40 there is a link, 41 none; anything
# else, 0 and 1 too, is a failure)
walk="\$r = 41; \$t = [Text.StringBuilder]::new(); \$q = [Collections.Stack]::new(); \$q.Push(\$p)
    while (\$q.Count) {
        foreach (\$e in [IO.DirectoryInfo]::new(\$q.Pop()).GetFileSystemInfos()) {
            if (\$e.Attributes -band 1024) { \$r = 40; [void]\$t.Append(\$e.FullName).Append([char]47) }
            elseif (\$e.Attributes -band 16) { [void]\$t.Append(\$e.FullName).Append([char]10); \$q.Push(\$e.FullName) }
        }
    }
    \$t = [Text.Encoding]::UTF8.GetBytes(\$t.ToString()); [Console]::OpenStandardOutput().Write(\$t, 0, \$t.Length); exit \$r"
# (gone: and the folder it was in can be reached; a lost connection is no delete)
gone() { ! has "$1" && has "${1%"\\"*}\\"; }
has() { KA="\"$1\""; run "if exist !KA! (exit 7) else exit 8"; [ $? = 7 ]; }
# k d a folder, f a file, l a link; h 1 hidden or system. (PATH\* and not PATH\, which a
# network path has for a file too)
kind() {
    KA="\"$1\"" KB="\"$1\\*\"" k= h=
    run "if not exist !KA! (exit 3) else if exist !KB! (exit 4) else exit 5"
    case $? in 4) k=d ;; 5) k=f ;; *) return ;; esac
    y=$("$w/attrib.exe" /d "$1" 2>/dev/null </dev/null)
    case ${y%%"\\\\"*} in *[HS]*) h=1 ;; esac
    if "$w/fsutil.exe" reparsepoint query "$1" </dev/null >/dev/null 2>&1; then k=l; fi
}
# (the line before the last of `dir`: "1 File(s) 5 bytes" in the system'"'"'s language;
# `for %I` takes the ? of \\?\ for a wildcard)
size() {
    if net "$1"; then z=$(ps "$1" "[Console]::Write([IO.FileInfo]::new(\$p).Length)"); return; fi
    KA="\"$1\""
    z=$("$w/cmd.exe" /d /v:on /c "dir /a /-c !KA!" 2>/dev/null </dev/null) || { z=; return; }
    z=${z%"$nl"*}
    z=${z##*"$nl"}
    z=${z%"${z##*[0123456789]}"}
    z=${z##*[!0123456789]}
}
same() { size "$1"; y=$z; size "$2"; [ -n "$z" ] && [ "$y" = "$z" ]; }
# robo FROM TO WORDS…
robo() {
    case $1 in "\\\\?\\UNC\\"*) x="\\\\${1#????????}" ;; *) x=${1#????} ;; esac
    case $2 in "\\\\?\\UNC\\"*) y="\\\\${2#????????}" ;; *) y=${2#????} ;; esac
    case $x in ?:) x=$x\\ ;; esac
    case $y in ?:) y=$y\\ ;; esac
    shift 2
    "$w/robocopy.exe" "$x" "$y" "$@" /XJ /COPY:DAT /DCOPY:DAT /R:0 /W:0 /NP /NFL /NDL /NJH /NJS </dev/null >/dev/null 2>&1
}
# odd PATH: a name in it ends in a . or a blank
odd() { case $1\\ in *[.\ ]\\*) return 0 ;; esac; return 1; }
# (its folders by name: robocopy /L does not tell a new empty one; what it tells of one file)
dirs() {
    if net "$1"; then
        y=$(ps "$1" "$walk")
        r=$?
        case $r in 40 | 41) printf %s "$y" | "$b/cksum" ;; esac
        return $r
    fi
    KA="\"$1\""
    "$w/cmd.exe" /d /v:on /c "dir /s /b /a:d !KA!" 2>/dev/null </dev/null | "$b/cksum"
}
snap() { "$w/robocopy.exe" "${x:-.}" "$y" "$1" /L /TS /BYTES /NC /NDL /NJH /NJS 2>/dev/null </dev/null | "$b/cksum"; }
fid() { "$w/fsutil.exe" file queryfileid "$1" 2>/dev/null </dev/null; }
# (a scanner may hold what is new for a moment: tried again)
put() {
    n=0
    while :; do
        KA="\"$1\"" KB="\"$2\""
        run "if exist !KB! (exit 9) else move /-y !KA! !KB!"
        if [ $? = 9 ]; then return 11; fi
        if has "$2" && ! has "$1"; then return 0; fi
        n=$((n + 1))
        if [ $n -gt 4 ]; then return 14; fi
        "$b/sleep" 0.5
    done
}
# (a read-only file on a network path loses that mark first and gets it back if it stays)
zap() {
    n=0
    while :; do
        KA="\"$1\""
        case $2 in
            d) run "rd /s /q !KA!" ;;
            e) run "rd !KA!" ;;
            *)
                if net "$1"; then
                    ps "$1" "try { [IO.File]::Delete(\$p) } catch {
                        \$a = [IO.File]::GetAttributes(\$p)
                        if (\$a -band 1) {
                            [IO.File]::SetAttributes(\$p, \$a -band -2)
                            try { [IO.File]::Delete(\$p) } catch { [IO.File]::SetAttributes(\$p, \$a) }
                        }
                    }" >/dev/null
                else run "del /f /q /a !KA!"; fi ;;
        esac
        if gone "$1"; then return 0; fi
        n=$((n + 1))
        if [ $n -gt 2 ]; then return 14; fi
        "$b/sleep" 0.5
    done
}
if [ "$op" = rd ]; then win "$1"; zap "$p" d; exit; fi
if [ "$op" = del ]; then q=$1; shift; fi
win "$1"
d=$p s=$p\\$2
# (in a folder `X.` beside `X` `if exist` and `move` go into X: what they say or do is not about X.)
case $d\\ in *.\\*) exit 21 ;; esac
if [ "$op" = at ]; then
    if has "$s"; then exit 0; fi
    if gone "$s"; then exit 10; fi
    exit 14
fi
case $2 in *[.\ ]) exit 21 ;; esac
kind "$s"
case $k in "") exit 10 ;; l) exit 12 ;; esac
if [ "$op" = del ]; then
    case $q$k in
        ff|ed) zap "$s" "$q"; exit ;;
        dd) zap "$s" d || exit 22; exit 0 ;;
    esac
    exit 20
fi
if [ -n "$h" ]; then exit 13; fi
win "$3"
case $p\\ in *.\\*) exit 21 ;; esac
t=$p\\$4
if [ "$op" = get ]; then
    if [ "$k" != f ]; then exit 20; fi
    KA="\"$s\"" KB="\"$t\""
    run "copy /b !KA! !KB!" || exit 14
    same "$s" "$t" || exit 16
    exit 0
fi
if [ "$op" = src ]; then
    # (6 the stage, c7 what mv noted there: the flag for robocopy, the check sums)
    m=$("$b/cat" -- "$5/c$6") || exit 15
    g=${m%%"$nl"*} m=${m#*"$nl"}
    n=${m%%"$nl"*} m=${m#*"$nl"}
    if [ "$k" = d ]; then
        [ -n "$n" ] && [ "$(dirs "$s")" = "$n" ] && robo "$s" "$t" /E /L $g || exit 15
    else
        o=$p
        if [ "$2" != "$4" ]; then
            # (robocopy compares files of one name: a second name for the copy, in the stage)
            win "$5"
            o=$p\\h$6
            KA="\"$o\"" KB="\"$o\\$2\"" KC="\"$t\""
            export KC
            run "mkdir !KA! && mklink /h !KB! !KC!" || o=
        fi
        if [ -n "$o" ]; then robo "$d" "$o" "$2" /L $g || exit 15
        else
            # (no such names on that drive: size and time as they were)
            same "$s" "$t" || exit 15
            robo "$d" "$p\\n$6" "$2" /L
            [ "$(snap "$2")$nl." = "$m" ] || exit 15
        fi
    fi
    zap "$s" "$k" || exit 23
    exit 0
fi
if [ "$k" = d ]; then
    x=$("$b/cygpath" -w -l -- "$3")
    win "$x"
    case $p\\ in "$s\\"*) exit 17 ;; esac
fi
# (root PATH: its drive, or its server and share. Only within one of them a rename is sure: between two
# `move` copies, straight to the name in T, though both may be on one volume)
root() {
    case $1 in
        "\\\\?\\UNC\\"*) r=${1#????????}; y=${r#*\\}; r=${r%"$y"}${y%%\\*} ;;
        *) r=${1#????}; r=${r%%:*} ;;
    esac
}
root "$s"; u=$r
root "$t"; v=$r
c=0
if has "$t"; then
    # (its own name in other letters: a rename all the same)
    if [ "$op" = mv ] && [ "$u" = "$v" ] && [ "$1/." -ef "$3/." ] && shopt -s nocasematch 2>/dev/null; then
        case $2 in "$4") if [ -n "$(fid "$s")" ] && [ "$(fid "$s")" = "$(fid "$t")" ]; then c=1; fi ;; esac
        shopt -u nocasematch
    fi
    if [ $c = 0 ]; then exit 11; fi
    KA="\"$s\"" KB="\"$t\""
    run "move !KA! !KB!" || exit 14
    exit 0
fi
if [ "$op" = mv ] && [ "$("$b/stat" -c %d -- "$1/.")" = "$("$b/stat" -c %d -- "$3/.")" ] && [ "$u" = "$v" ]; then put "$s" "$t"; exit; fi
win "$5"
o=$p\\$6 l=0 g= n= m=
if odd "$s" || odd "$o"; then exit 21; fi
if [ "$k" = f ]; then
    robo "$d" "$o" "$2"
    if [ $? -ge 8 ]; then exit 14; fi
    has "$o\\$2" || exit 14
    # (exact; a drive that keeps times to 2 seconds: so)
    robo "$d" "$o" "$2" /L || { g=/FFT; robo "$d" "$o" "$2" /L $g || exit 16; }
    if [ "$op" = mv ] && [ "$2" != "$4" ]; then
        robo "$d" "$p\\n$6" "$2" /L
        m=$(snap "$2")
    fi
    o=$o\\$2
else
    n=$(dirs "$s")
    r=$?
    if net "$s"; then
        case $r in 40) l=1 ;; 41) ;; *) exit 14 ;; esac
    else
        KA="\"$s\""
        if run "dir /s /b /a:l !KA!"; then l=1; fi
    fi
    robo "$s" "$o" /E
    if [ $? -ge 8 ]; then exit 14; fi
    robo "$s" "$o" /E /L || { g=/FFT; robo "$s" "$o" /E /L $g || exit 16; }
fi
if [ "$op$l" = mv0 ]; then printf "%s\n%s\n%s\n." "$g" "$n" "$m" >"$5/c$6" || exit 14; fi
put "$o" "$t" || exit
if [ $l = 1 ]; then exit 18; fi
if [ "$op" = cp ]; then exit 0; fi
exit 30
'

# fv.fm._lgCmd ARR OP ARG… — ARR (by name) = the words that run LGS. rc 1: no cygpath on PATH
fv.fm._lgCmd() {
    local -n __fvm_lc=$1
    local __fvm_b __fvm_s=${SYSTEMROOT:-${WINDIR:-C:/Windows}}
    __fvm_b=$(type -P cygpath) || return 1
    __fvm_b=${__fvm_b%/*}
    __fvm_lc=(env LC_ALL=C.UTF-8 "$__fvm_b/sh" -c "$__FV_FM_LGS" kfm "$2" "$__fvm_b" "${__fvm_s//\\//}/System32" "${@:3}")
}

# fv.fm._lgWhy STATUS WORD — REPLY = the list's text for a status of LGS; WORD deleted, copied or moved
fv.fm._lgWhy() {
    case $1 in
        10) fv.fm._delWhy gone ;;
        11) fv.fm._delWhy exists ;;
        12) REPLY='a link, and its name is too long' ;;
        13) REPLY='a hidden or system file, and its name is too long' ;;
        14) REPLY="not $2: Windows could not do it (open in a program, no right to it, or no room?)" ;;
        15) REPLY='copied;'' source kept: it changed after that' ;;
        16) REPLY="not $2: the copy was not whole" ;;
        17) fv.fm._delWhy itself ;;
        18) REPLY='copied without the links in it'; if [ "$2" = moved ]; then REPLY+=';'' source kept'; fi ;;
        20) fv.fm._delWhy kind ;;
        21) REPLY='its name is too long, and it or a folder in its path (or in that of the target) ends in a dot or a space' ;;
        22) REPLY='not deleted, or only in part: something in it is open in a program, or there is no right to it' ;;
        23) REPLY='copied; the source is not deleted, or only in part (open in a program, no right to it?)' ;;
        *) REPLY=$__FV_FM_LONGNM ;;
    esac
}

# fv.fm._lgAt PATH — rc 0: PATH is there, by its whole name; 1 it is not; 2 that cannot be told
# (a fork: only after a cancel)
fv.fm._lgAt() {
    local -a __fvml_c=()
    fv.fm._lgCmd __fvml_c at "${1%/*}/" "${1##*/}" || return 2
    tjob.tool /dev/null "${__fvml_c[@]}"
    case $? in 0) ;; 10) return 1 ;; *) return 2 ;; esac
}

# fv.fm._lgLeft K WORD — item K's batch was cancelled while it ran: REPLY = what to tell, by what is
# there now, '' when it was done all the same
fv.fm._lgLeft() {
    local __fvm_a=0
    REPLY="not $2 (cancelled)"
    if [ "$2" = deleted ]; then
        fv.fm._lgAt "${__fvml_p[$1]}" || __fvm_a=$?
        if (( __fvm_a == 1 )); then REPLY=''
        elif [ "${__fvmd_kd[$1]:-f}" = d ]; then REPLY='deleting was cancelled: a part of it may be gone'; fi
    elif fv.fm._lgAt "${__fvmc_t%/}/${__fvmc_nm[$1]}"; then
        # (T did not have the name, and only what is whole gets it)
        REPLY=''
        if [ "$2" = moved ]; then fv.fm._lgAt "${__fvml_p[$1]}" || __fvm_a=$?; else __fvm_a=1; fi
        if (( __fvm_a != 1 )); then REPLY='copied;'' source kept (cancelled)'; fi
    fi
}

# fv.fm._lgRun WORD — the job's batches run, one an item of __fvml_k (its number in __fvml_b,
# its path in __fvml_p); then those of the sources whose copy is on another drive (30). What was
# not done is listed. __fvml_ok[K] = 1 for each done. rc 1 cancelled
fv.fm._lgRun() {
    local __fvm_k __fvm_s __fvm_a __fvm_cx=0 RESULT=''
    local -a __fvm_q=()
    fv.fm.jobRun || { if (( $? == 1 )); then __fvm_cx=1; fi; }
    for __fvm_k in "${__fvml_k[@]}"; do
        if [[ -z ${__fvml_b[__fvm_k]-} ]]; then continue; fi
        __fvm_s=${TJOB_STATUS[${__fvml_b[__fvm_k]}]-}
        if [ "$__fvm_s" = 0 ]; then __fvml_ok[__fvm_k]=1; continue; fi
        if [ "$__fvm_s" = 30 ] && (( ! __fvm_cx )); then __fvm_q+=("$__fvm_k"); continue; fi
        if [ "$__fvm_s" = 30 ]; then REPLY='copied;'' source kept (cancelled)'
        elif (( __fvm_cx )) && ! [[ $__fvm_s == [12][0123456789] ]]; then
            if [[ -z $__fvm_s ]]; then REPLY="not $1 (cancelled)"; else fv.fm._lgLeft "$__fvm_k" "$1"; fi
            if [[ -z $REPLY ]]; then __fvml_ok[__fvm_k]=1; continue; fi
        else fv.fm._lgWhy "$__fvm_s" "$1"; fi
        fv.fm.errAdd "${__fvml_p[__fvm_k]}" "$REPLY"
    done
    if (( ! ${#__fvm_q[@]} )); then return "$__fvm_cx"; fi
    for __fvm_k in "${__fvm_q[@]}"; do
        __fvm_s=${__fvml_p[__fvm_k]}
        __fvml_b[__fvm_k]=''
        # (no command, or a refused one: nothing of the source is deleted)
        if ! fv.fm._lgCmd __fvml_c src "${__fvm_s%/*}/" "${__fvm_s##*/}" "$__fvmc_t" "${__fvmc_nm[__fvm_k]}" "$__fvmc_s" "l$__fvm_k" || ! tjob.add "${__fvml_c[@]}"; then
            fv.fm.errAdd "$__fvm_s" 'copied;'' source kept'
            continue
        fi
        __fvml_b[__fvm_k]=$RESULT
        fv.fm._nm "${__fvm_s##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
    done
    fv.fm.jobRun || { if (( $? == 1 )); then __fvm_cx=1; fi; }
    for __fvm_k in "${__fvm_q[@]}"; do
        if [[ -z ${__fvml_b[__fvm_k]} ]]; then continue; fi
        __fvm_s=${TJOB_STATUS[${__fvml_b[__fvm_k]}]-}
        if [ "$__fvm_s" = 0 ]; then __fvml_ok[__fvm_k]=1; continue; fi
        if (( __fvm_cx )) && ! [[ $__fvm_s == [12][0123456789] ]]; then
            REPLY='copied;'' source kept (cancelled)'
            if [[ -n $__fvm_s ]]; then
                __fvm_a=0
                fv.fm._lgAt "${__fvml_p[__fvm_k]}" || __fvm_a=$?
                if (( __fvm_a == 1 )); then __fvml_ok[__fvm_k]=1; continue; fi
                REPLY='copied; deleting the source was cancelled: a part of it may be gone'
            fi
        else fv.fm._lgWhy "$__fvm_s" "$1"; fi
        fv.fm.errAdd "${__fvml_p[__fvm_k]}" "$REPLY"
    done
    return "$__fvm_cx"
}

# fv.fm._lgDel — fv.fm.delItems' items __fvml_k (checked by fv.fm._delChk). rc 1 cancelled
fv.fm._lgDel() {
    local __fvm_k __fvm_p __fvm_r=0 RESULT=''
    local -a __fvml_b=() __fvml_p=() __fvml_ok=() __fvml_c=()
    fv.fm.jobNew Delete || return 0
    for __fvm_k in "${__fvml_k[@]}"; do
        __fvm_p=${__fvmd_it[__fvm_k]} __fvml_p[__fvm_k]=${__fvmd_it[__fvm_k]}
        if [[ -n $__fvmd_ref ]] && ! tjob.heldPath "${__fvm_p%/*}/" "$__fvmd_ref"; then
            fv.fm._delWhy moved
            __fvmd_rf[k$__fvm_p]=$REPLY
            fv.fm.errAdd "$__fvm_p" "$REPLY"
            continue
        fi
        if ! fv.fm._lgCmd __fvml_c del "${__fvmd_kd[__fvm_k]:-f}" "${__fvm_p%/*}/" "${__fvm_p##*/}" || ! tjob.add "${__fvml_c[@]}"; then fv.fm.errAdd "$__fvm_p" "$__FV_FM_LONGNM"; continue; fi
        __fvml_b[__fvm_k]=$RESULT
        fv.fm._nm "${__fvm_p##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
    done
    fv.fm._lgRun deleted || __fvm_r=1
    fv.fm.jobEnd || :
    return "$__fvm_r"
}

# fv.fm._lgCp — fv.fm._cpItems' items __fvml_k, into T. rc 0; 1 no staging folder; 3 cancelled
fv.fm._lgCp() {
    local __fvm_k __fvm_p __fvm_n __fvm_w __fvm_d __fvm_r=0 __fvm_j='' __fvm_o=cp __fvm_v=copied RESULT=''
    local -A __fvm_jd=()
    local -a __fvml_b=() __fvml_p=() __fvml_ok=() __fvml_c=()
    if (( __fvmc_mv )); then __fvm_o=mv __fvm_v=moved; fi
    if [[ -n ${KFM_JAIL+x} ]] && fv.fm._jailOk; then __fvm_j=$REPLY; fi
    fv.fm.jobNew "${__fvmc_w^}" || return 0
    if ! fv.fm.jobStage "$__fvmc_t"; then
        for __fvm_k in "${__fvml_k[@]}"; do fv.fm.errAdd "${__fvmc_it[__fvm_k]}" "not $__fvm_v: the target folder cannot be written"; done
        fv.fm.jobEnd || :
        return 1
    fi
    __fvmc_s=$REPLY
    for __fvm_k in "${__fvml_k[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvm_n=${__fvmc_nm[__fvm_k]} __fvm_w='' __fvml_p[__fvm_k]=${__fvmc_it[__fvm_k]}
        __fvm_d=${__fvm_p%/*}/
        if ! [[ $__fvm_p == /* || $__fvm_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ]]; then __fvm_w=path
        elif [[ -n ${KFM_JAIL+x} ]]; then fv.fm._jailc "$__fvm_p"; __fvm_w=$REPLY; fi
        if [[ -z $__fvm_w && $__fvm_d -ef $__fvmc_t ]] && [ "$__fvm_n" = "${__fvm_p##*/}" ]; then __fvm_w=same; fi
        if [[ -z $__fvm_w ]] && ! fv.fm._cpHere; then __fvm_w=away; fi
        if [[ -z $__fvm_w ]] && (( __fvmc_mv )); then
            fv.fm._mvDir "${__fvm_p%/*}"
            if [[ -n ${__fvmc_sh[k$REPLY]-} ]] && ! tjob.held "$REPLY" "${__fvmc_sh[k$REPLY]}"; then __fvm_w=moved; fi
        fi
        if [[ -n $__fvm_w ]]; then fv.fm._delWhy "$__fvm_w"
        elif [[ -n $__fvmc_n && ( $__fvm_n == *[\"\*:\<\>\?\|\\[:cntrl:]]* || $__fvm_n == *[.\ ] ) ]]; then __fvm_w=name REPLY='refused: Windows allows no such name'
        elif ! fv.fm._lgCmd __fvml_c "$__fvm_o" "$__fvm_d" "${__fvm_p##*/}" "$__fvmc_t" "$__fvm_n" "$__fvmc_s" "l$__fvm_k" || ! tjob.add "${__fvml_c[@]}"; then __fvm_w=tool REPLY=$__FV_FM_LONGNM; fi
        if [[ -n $__fvm_w ]]; then
            __fvmc_rf[k$__fvm_p]=$REPLY
            fv.fm.errAdd "$__fvm_p" "$REPLY"
            continue
        fi
        __fvml_b[__fvm_k]=$RESULT
        fv.fm._nm "${__fvm_p##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
    done
    fv.fm._lgRun "$__fvm_v" || __fvm_r=3
    for __fvm_k in ${__fvml_ok[@]+"${!__fvml_ok[@]}"}; do fv.fm._cpUnmark "$__fvm_k"; done
    fv.fm._cpEnd
    __fvmc_s=''
    return "$__fvm_r"
}

# fv.fm._vwDir — REPLY = a new folder of kfm's own for what F3 shows, which nobody else may
# read (the caller removes it); rc 1: none can be made
fv.fm._vwDir() {
    local __fvm_t=${TMPDIR-} RESULT=''
    if ! [[ $__fvm_t == /* && -d $__fvm_t ]]; then __fvm_t=/tmp; fi
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    REPLY=${__fvm_t%/}/.kfm-vw-$BASHPID-$__FV_FM_NK
    # (mkdir -m fails on Git-bash's mounts without ACLs)
    ( umask 077; tjob.tool /dev/null mkdir -- "$REPLY" )
}

# fv.fm._plView N NAME KIND — F3 on the row NAME of panel N, a plugin's: REPLY = the path of the
# plugin's copy of the file in a new folder (fv.fm._vwDir; the caller removes it). rc 1: none, a box says why; no
# box after an Esc. A link is not followed: the box says where it leads, when the plugin knows
fv.fm._plView() {
    local __fvm_d='' __fvm_s=0 __fvm_w='' RESULT=''
    local -a fmvw_nm=() fmvw_why=()
    fmvw_nm=("$2")
    if [ "$3" = l ]; then
        fv.fm._plCall "${__FV_FM_PO[$1]}" Enter "${__FV_FM_PD[$1]-}" "$2" view || __fvm_s=$?
        if (( __fvm_s == 1 )); then __fvm_w=$RESULT; fi
        __fvm_w=${__fvm_w:-it is a link}
    elif ! fv.fm._vwDir; then __fvm_w='no temporary folder can be made'
    else
        __fvm_d=$REPLY
        fv.fm._plCall "${__FV_FM_PO[$1]}" Get "${__FV_FM_PD[$1]-}" fmvw_nm "$__fvm_d" fmvw_why || __fvm_s=$?
        if (( __fvm_s == 1 )); then __fvm_w=${RESULT:-no reason given}
        elif (( ! __fvm_s )); then
            __fvm_w=${fmvw_why[0]-}
            if [[ -z $__fvm_w ]]; then
                REPLY=$__fvm_d/$2
                if [[ -f $REPLY && ! -L $REPLY ]]; then return 0; fi
                __fvm_w='the plugin gave no file'
            fi
        fi
        tjob.tool /dev/null rm -rf -- "$__fvm_d" || :
    fi
    if [[ -n $__fvm_w ]] && (( __fvm_s != 2 )); then
        fv.fm._nm "$2" 300
        __fvm_d=${__fvm_w:0:1000}
        fv.fm._msg 'Cannot view %s: %s' "$REPLY" "${__fvm_d//[[:cntrl:]]/?}"
    fi
    return 1
}

# fv.fm._lgView DIR NAME — a copy of the file for F3: REPLY = its path, `long-name` and
# the file's extension in a new folder of kfm's own (the caller removes that). rc 1: none, a box says why
fv.fm._lgView() {
    local __fvm_t __fvm_x=${2##*.} __fvm_s='' __fvm_b RESULT=''
    local -a __fvml_c=()
    if [[ $2 != *.* || -z $__fvm_x || $__fvm_x == *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789]* ]] || (( ${#__fvm_x} > 10 )); then __fvm_x=''; else __fvm_x=.$__fvm_x; fi
    if fv.fm._vwDir; then
        __fvm_t=$REPLY
        if fv.fm._lgCmd __fvml_c get "$1" "$2" "$__fvm_t" "long-name$__fvm_x" && fv.fm.jobNew View; then
            fv.fm._jblate 300000
            tjob.add "${__fvml_c[@]}" || :
            __fvm_b=$RESULT
            if [[ -n $__fvm_b ]]; then fv.fm._nm "$2" 44; __FV_FM_BTX[__fvm_b]=$REPLY; fi
            fv.fm.jobRun || { if (( $? == 1 )); then __fvm_s=cancel; fi; }
            if [[ -z $__fvm_s && -n $__fvm_b ]]; then __fvm_s=${TJOB_STATUS[__fvm_b]-}; fi
            fv.fm.jobEnd || :
        fi
        REPLY=$__fvm_t/long-name$__fvm_x
        if [ "$__fvm_s" = 0 ] && [[ -f $REPLY ]]; then return 0; fi
        tjob.tool /dev/null rm -rf -- "$__fvm_t" || :
    else __fvm_s=14; fi
    if ! [ "$__fvm_s" = cancel ]; then
        fv.fm._lgWhy "$__fvm_s" copied
        __fvm_x=$REPLY
        fv.fm._nm "$2" 300
        fv.fm._msg 'Cannot view %s: %s' "$REPLY" "$__fvm_x"
    fi
    return 1
}

# ---- conflicts (stage 19, PLAN §6.4, §6.5, FM-D4 D5 D13 D15) -------------------------------------
# What a copy does with a name its target has; written so that the move
# (stage 20) can ask and place by the same functions. An entry is named by
# its item K and its path below the item REL ('' the item itself), or by its
# path below the target folder T: P = NAME[/REL].
#
# 1. fv.fm._cfAll, after the scan and before any cp: fv.fm._cfWalk q goes
#    through the conflicting items and, for a merge, the source folder's
#    entries (ttreecmp.read) and asks T's file system about each T/P
#    (fv.fm._cfKind: no kind follows a link). An entry whose folder is not
#    merged is not looked at. Its name in T is told by a listing of its folder there
#    (fv.fm._cfName): one that is there under another name only (a short
#    name, `prog` for `prog.exe`) is refused, as is the second of two entries
#    that are one in T: so no copy is ever put over one of this job.
#    fv.fm._cfStat reads what every conflicting file in T IS (__fvmc_id: device,
#    inode, size, times, mode) before the question; a merged folder on another
#    device is refused (a rename would become a copy there, cut short by a
#    cancel). fv.fm._cfAsk asks (TFmConflict), or takes POLICY.
#    The answers, __fvmc_an[k P]: m a folder to merge, o overwrite, s skip,
#    `!WHY` refused. A P without one has not been asked about.
# 2. The finish (fv.fm._cpFinish): fv.fm._cfWalk f goes the same way through what
#    is in S by then and what T holds by then, and makes the plan (__fvmc_yk /
#    _yr / _yp / _yt: item, REL, P, how): n new, `mv -n`; f to be replaced,
#    `mv -f`: only for the answer o. fv.fm._cfB makes one batch a folder of T
#    and kind (BMN entries, BMB bytes), run by fv.fm._jcdin in that very folder.
#    There, right before mv, every file to be replaced is read again and
#    must be the one of 1.: else it is left out (its name into the batch's file
#    BLF: `changed in the target during the copy`). A date
#    in the future, one put back, another file with an old date: all told.
#    A file with several names in T (hard links) that are all replaced loses
#    a link with each: its ctime is left out.
# 3. fv.fm._cfV: what S and T hold tells what was placed (gone from S, there in
#    T, and after an mv that failed not the file of 1.: fv.fm._cfR). An entry
#    not placed stays in S and is listed.
#
# fv.fm._cfKind SRC DST — REPLY = what putting SRC at DST means: new (DST is
# free), same (the same file, by any link: refused, SRC would be lost), merge
# (two real folders), conflict (neither is one), file (SRC a folder, DST
# none), folder (the other way round)
fv.fm._cfKind() {
    if ! [[ -e $2 || -L $2 ]]; then REPLY=new
    elif [[ $1 -ef $2 ]]; then REPLY=same
    elif [[ -d $1 && ! -L $1 ]]; then
        REPLY=file
        if [[ -d $2 && ! -L $2 ]]; then REPLY=merge; fi
    elif [[ -d $2 && ! -L $2 ]]; then REPLY=folder
    else REPLY=conflict; fi
}

# fv.fm._cfAs PATH — rc 0: PATH is there, but it may be PATH.exe that answers
# for it: the Windows runtimes take `prog` for `prog.exe` where there is no
# `prog`, their mv and cp also where the two are names of one file
fv.fm._cfAs() {
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ -e $1.exe || -L $1.exe ]] && [[ $1 -ef $1.exe || ( -L $1 && ! -e $1 ) ]]
}

# fv.fm._cfIs PATH [DOUBT] — rc 0: an entry of that very name is there, 1: not.
# In doubt (fv.fm._cfAs) the folder's real names tell (tdirectory.hasEntry);
# where that cannot tell either (rc 2, 3), the rc is DOUBT (0): each caller
# passes the one that keeps the user's file
fv.fm._cfIs() {
    if ! [[ -e $1 || -L $1 ]]; then return 1; fi
    if ! fv.fm._cfAs "$1"; then return 0; fi
    local RESULT __fvm_r=0
    tdirectory.hasEntry "$1" || __fvm_r=$?
    if (( __fvm_r > 1 )); then __fvm_r=${2:-0}; fi
    return "$__fvm_r"
}

# fv.fm._ui — rc 0: an application is live (a question can be asked)
fv.fm._ui() { [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} && -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; }

# fv.fm._cfSrc K P REL — REPLY = where the finish takes T/P from: the staged
# copy, or for an item that is renamed (stage 20: _rt s) the source's entry REL
fv.fm._cfSrc() { if [[ ${__fvmc_rt[$1]-} == s ]]; then REPLY=${__fvmc_it[$1]}${3:+/$3}; else REPLY=$__fvmc_s/$2; fi; }

# fv.fm._cfNo K REL WHY — the entry is not placed: listed, an item by itself
fv.fm._cfNo() { if [[ -n $2 ]]; then fv.fm._cpMiss "$1" "$2" "$3"; else __fvmc_pl[$1]=2 __fvmc_bad[$1]=$3; fi; }

# fv.fm._cfWalk q|f — 1.'s and 2.'s walk over __fvmc_ok (f: what is in S and
# not in _bad). q: into the caller's __fvmw_ck _cr _cp the conflicts, _mf
# the folders to merge, refusals into _an. f: the plan, the refusals listed,
# into the caller's __fvm_m the folders of S that need u+w, _rw the plan's
# numbers of those that lose it again, _mm the items merged. rc 1 cancelled
fv.fm._cfWalk() {
    local __fvmw_md=$1 __fvmw_i=0 __fvmw_g=0 __fvmw_gd='' __fvm_k __fvm_j __fvm_n __fvm_r=0 RESULT=''
    local -a fmcf_i=() fmcf_m_r=() fmcf_m_x=() fmcf_m_i=() fmcf_m_p=() fmcf_m_k=() fmcf_m_z=()
    local -a __fvmw_ei=() __fvmw_ep=() __fvmw_gl=() __fvmw_mk=() __fvm_ky=()
    local -A __fvmw_hs=() __fvmw_in=() __fvmw_ls=() __fvmw_lo=() __fvmw_ld=() __fvmw_nx=() __fvmw_nn=() __fvmw_cl=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        __fvm_n=${__fvmc_nm[__fvm_k]}
        if [ "$__fvmw_md" = q ]; then
            if [ "${__fvmc_mg[__fvm_k]-}" = merge ]; then fmcf_i+=("${__fvmc_it[__fvm_k]}") __fvm_ky+=("$__fvm_k")
            elif [[ -n ${__fvmc_mg[__fvm_k]-} ]]; then __fvmw_ei+=("$__fvm_k") __fvmw_ep+=(''); fi
        elif [[ -n ${__fvmc_bad[__fvm_k]-} || ${__fvmc_rt[__fvm_k]-} == r ]]; then continue
        else
            fv.fm._cfSrc "$__fvm_k" "$__fvm_n" ''
            if ! fv.fm._cfIs "$REPLY" 1; then __fvmc_bad[__fvm_k]='not copied'
            elif [ "${__fvmc_an[k$__fvm_n]-}" = m ] && [[ -d $REPLY && ! -L $REPLY && -d $__fvmc_d$__fvm_n && ! -L $__fvmc_d$__fvm_n ]]; then
                fmcf_i+=("$REPLY") __fvm_ky+=("$__fvm_k")
            else __fvmw_ei+=("$__fvm_k") __fvmw_ep+=(''); fi
        fi
    done
    if (( ${#fmcf_i[@]} )); then
        ttreecmp.read fmcf_i fmcf_m || __fvm_r=$?
        if (( __fvm_r == 1 )); then return 1; fi
        for __fvm_j in "${!__fvm_ky[@]}"; do
            __fvm_k=${__fvm_ky[__fvm_j]}
            if (( __fvm_r )) || { [ "$__fvmw_md" = f ] && [[ ${fmcf_m_x[__fvm_j]-} == error || ${fmcf_m_x[__fvm_j]-} == gone ]]; }; then
                fv.fm._delWhy walk
                if [ "$__fvmw_md" = q ]; then __fvmc_an[k${__fvmc_nm[__fvm_k]}]=!$REPLY; else fv.fm._cfNo "$__fvm_k" '' "$REPLY"; fi
                __fvm_ky[__fvm_j]=''
            elif [ "$__fvmw_md" = f ]; then __fvm_mm+=("$__fvm_k") __fvmw_mk[__fvm_k]=1; fi
        done
        for __fvm_j in ${fmcf_m_i[@]+"${!fmcf_m_i[@]}"}; do __fvmw_ei+=("${__fvm_ky[fmcf_m_i[__fvm_j]]}"); done
        __fvmw_ep+=(${fmcf_m_p[@]+"${fmcf_m_p[@]}"})
    fi
    tjob.work fv.fm._cfW || return 1
    if [ "$__fvmw_md" = q ]; then __fvmc_ek=(${__fvmw_ei[@]+"${__fvmw_ei[@]}"}) __fvmc_er=(${__fvmw_ep[@]+"${__fvmw_ep[@]}"}); return 0; fi
    __fvmw_i=0
    if (( ${#__fvmw_mk[@]} )); then tjob.work fv.fm._cfGone; fi
}

# fv.fm._cfGone — after the finish's walk, 256 a call: what the question's walk
# met in a merged folder (_ek, _er: replaced or new, below a new folder too) and
# S holds no more (_hs) though cp said nothing of it (_ms): its copy went (a
# virus scanner). Listed, once for a folder. One that is gone from
# the source too was not there to be copied: told only where T's was to be replaced
fv.fm._cfGone() {
    local __fvm_q=0 __fvm_k __fvm_r __fvm_p __fvm_a
    tjob.progress "$__fvmw_i" "${#__fvmc_ek[@]}"
    for (( ; __fvmw_i < ${#__fvmc_ek[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_k=${__fvmc_ek[__fvmw_i]} __fvm_r=${__fvmc_er[__fvmw_i]}
        if [[ -z $__fvm_k || -z $__fvm_r || -z ${__fvmw_mk[__fvm_k]-} ]]; then continue; fi
        __fvm_p=${__fvmc_nm[__fvm_k]}/$__fvm_r
        __fvm_a=${__fvmc_an[k$__fvm_p]-}
        if [[ $__fvm_a == s || -n ${__fvmw_hs[k$__fvm_p]-} || -n ${__fvmc_ms[k$__fvm_p]-} ]]; then continue; fi
        if [[ -n ${__fvmc_ms[k${__fvm_p%/*}]-} ]]; then __fvmc_ms[k$__fvm_p]=1; continue; fi
        # (a file system that spells a name its own way)
        fv.fm._cfSrc "$__fvm_k" "$__fvm_p" "$__fvm_r"
        if fv.fm._cfIs "$REPLY" 1; then continue; fi
        fv.fm._delWhy lost
        if [[ $__fvm_a == '!'* ]]; then REPLY=${__fvm_a:1}
        elif ! fv.fm._cfIs "${__fvmc_it[__fvm_k]}/$__fvm_r"; then
            if ! [ "$__fvm_a" = o ]; then continue; fi
            fv.fm._delWhy gone
        fi
        fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"
    done
    (( __fvmw_i < ${#__fvmc_ek[@]} ))
}

# fv.fm._cfW — fv.fm._cfWalk's work (tjob.work's contract), 256 entries or
# 1024 names of a listing a call. The entries come in find's order: a folder
# before what is in it (_in: the folders entered)
fv.fm._cfW() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_k __fvm_r __fvm_p __fvm_d __fvm_s __fvm_w __fvm_a __fvm_n
    tjob.progress "$__fvmw_i" "${#__fvmw_ei[@]}"
    if (( ${#__fvmw_gl[@]} )); then
        for (( ; __fvmw_g < ${#__fvmw_gl[@]} && __fvm_q < 1024; __fvmw_g++, __fvm_q++ )); do
            __fvm_n=${__fvmw_gl[__fvmw_g]##*/}
            __fvmw_ls[k$__fvmw_gd$__fvm_n]=1 __fvmw_lo[k$__fvmw_gd${__fvm_n,,}]=$__fvm_n
            if [[ $__fvm_n == *[![:ascii:]]* ]]; then __fvmw_nx[k$__fvmw_gd]+=$__fvm_n/ __fvmw_nn[k$__fvmw_gd]=$(( ${__fvmw_nn[k$__fvmw_gd]:-0} + 1 )); fi
        done
        if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_gl=() __fvmw_g=0; fi
        return 0
    fi
    for (( ; __fvmw_i < ${#__fvmw_ei[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_k=${__fvmw_ei[__fvmw_i]} __fvm_r=${__fvmw_ep[__fvmw_i]} __fvm_d='' __fvm_w=''
        if [[ -z $__fvm_k ]]; then continue; fi
        __fvm_p=${__fvmc_nm[__fvm_k]}${__fvm_r:+/$__fvm_r}
        if [ "$__fvmw_md" = f ]; then __fvmw_hs[k$__fvm_p]=1; fi
        if [[ -n $__fvm_r ]]; then
            __fvm_d=${__fvm_p%/*}
            if [[ -z ${__fvmw_in[k$__fvm_d]-} ]]; then continue; fi
        fi
        if [ "$__fvmw_md" = q ]; then __fvm_s=${__fvmc_it[__fvm_k]}${__fvm_r:+/$__fvm_r}; else fv.fm._cfSrc "$__fvm_k" "$__fvm_p" "$__fvm_r"; __fvm_s=$REPLY; fi
        fv.fm._cfKind "$__fvm_s" "$__fvmc_d$__fvm_p"
        __fvm_w=$REPLY __fvm_a=${__fvmc_an[k$__fvm_p]-}
        if [[ $__fvm_a == '!'* && $__fvm_w != new ]]; then
            if [ "$__fvmw_md" = f ]; then fv.fm._cfNo "$__fvm_k" "$__fvm_r" "${__fvm_a:1}"; fi
            continue
        fi
        if [ "$__fvm_w" = merge ] || [ "$__fvm_w" = conflict ]; then
            # (the names in that folder of T first, then this entry again)
            if [[ -z ${__fvmw_ld[k$__fvm_d]-} ]]; then fv.fm._cfLs "$__fvm_d"; return 0; fi
            fv.fm._cfName "$__fvm_d" "$__fvm_p" || __fvm_w=$REPLY
        fi
        if [ "$__fvmw_md" = q ]; then
            case $__fvm_w in
                new) ;;
                merge) __fvmw_in[k$__fvm_p]=1 __fvmw_mf+=("$__fvm_p") ;;
                conflict) __fvmw_ck+=("$__fvm_k") __fvmw_cr+=("$__fvm_r") __fvmw_cp+=("$__fvm_p") ;;
                *) fv.fm._delWhy "$__fvm_w"; __fvmc_an[k$__fvm_p]=!$REPLY ;;
            esac
            continue
        fi
        case $__fvm_w$__fvm_a in
            new*)
                if [[ -n $__fvm_d && ! -w $__fvmc_d$__fvm_d ]]; then fv.fm._delWhy nowrite; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                if [[ -d $__fvm_s && ! -L $__fvm_s && ! -w $__fvm_s ]]; then __fvm_rw+=("${#__fvmc_yp[@]}") __fvm_m+=("$__fvm_s"); fi
                __fvm_a=n ;;
            mergem)
                if ! [[ -r $__fvm_s && -x $__fvm_s ]]; then fv.fm._delWhy walk; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                # (a move's own source folder: its mode is not touched to move out of it; a plugin gave a copy)
                if [[ -n ${__fvmc_un-} && ${__fvmc_rt[__fvm_k]-} == s ]]; then
                    if ! [[ -w $__fvm_s ]]; then __fvm_m+=("$__fvm_s"); fi
                    # (one that cannot be removed then still holds something: fv.fm._cpUnmark)
                    if [[ -n ${__fvmu_mv-} ]]; then __fvm_md+=("$__fvm_s"); fi
                elif [[ ${__fvmc_rt[__fvm_k]-} == s ]]; then
                    if ! [[ -w $__fvm_s ]]; then fv.fm._delWhy rosrc; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                    __fvm_md+=("$__fvm_s")
                elif ! [[ -w $__fvm_s ]]; then __fvm_m+=("$__fvm_s"); fi
                __fvmw_in[k$__fvm_p]=1
                continue ;;
            conflicto) __fvm_a=f ;;
            conflicts)
                __fvmc_sk[__fvm_k]=1
                if [[ -n ${__fvmc_ug-} ]]; then __fvmc_us=1; fi
                continue ;;
            *)
                # (not asked about, or it was something else then)
                if [[ -z $__fvm_a ]]; then __fvm_w=late; elif ! [ "$__fvm_w" = twice ]; then __fvm_w=changed; fi
                fv.fm._delWhy "$__fvm_w"
                fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"
                continue ;;
        esac
        __fvmc_yk+=("$__fvm_k") __fvmc_yr+=("$__fvm_r") __fvmc_yp+=("$__fvm_p") __fvmc_yt+=("$__fvm_a")
    done
    (( __fvmw_i < ${#__fvmw_ei[@]} ))
}

# fv.fm._cfLs D — the names in the folder D of T ('' T) into _gl, for
# fv.fm._cfW to take (_ls the names, _lo by their lower case, _nx the ones
# not ASCII, _nn their number); _ld 1, or 2 one that cannot be listed. A glob, no fork
fv.fm._cfLs() {
    local -
    local __fvm_s=''
    __fvmw_gd=${1:+$1/} __fvmw_g=0 __fvmw_gl=() __fvmw_ld[k$1]=1
    if [[ ! -r $__fvmc_d$1 || -n ${GLOBIGNORE-} ]]; then __fvmw_ld[k$1]=2; return 0; fi
    set +f
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    __fvmw_gl=("$__fvmc_d$__fvmw_gd"*)
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
}

# fv.fm._cfName D P — T/P, there, in the folder D of T: the entry of the
# listing it is — its own name, the one of the same letters, for a name that is
# not ASCII the only one that is the same file — taken for P (_cl). rc 1,
# REPLY: noread D not listed; other there under another name; many: more than
# 2048 names there that are not ASCII, not looked through; twice taken by an
# entry before
fv.fm._cfName() {
    local -
    local __fvm_n=${2##*/} __fvm_e='' __fvm_d=${1:+$1/} __fvm_x __fvm_c=0 IFS=/
    REPLY=noread
    if [ "${__fvmw_ld[k$1]}" = 2 ]; then return 1; fi
    REPLY=other
    if [[ -n ${__fvmw_ls[k$2]-} ]]; then __fvm_e=$__fvm_n
    else
        __fvm_e=${__fvmw_lo[k$__fvm_d${__fvm_n,,}]-}
        if [[ -n $__fvm_e ]] && ! [[ $__fvmc_d$2 -ef $__fvmc_d$__fvm_d$__fvm_e ]]; then __fvm_e=''; fi
        if [[ -z $__fvm_e && ! -L $__fvmc_d$2 && $__fvm_n == *[![:ascii:]]* ]]; then
            if (( ${__fvmw_nn[k$__fvm_d]:-0} > 2048 )); then REPLY=many; return 1; fi
            set -f
            for __fvm_x in ${__fvmw_nx[k$__fvm_d]-}; do
                __fvm_q=$(( __fvm_q + 1 ))
                if [[ $__fvmc_d$2 -ef $__fvmc_d$__fvm_d$__fvm_x ]]; then __fvm_e=$__fvm_x __fvm_c=$(( __fvm_c + 1 )); fi
            done
            if (( __fvm_c != 1 )); then return 1; fi
        fi
    fi
    if [[ -z $__fvm_e ]]; then return 1; fi
    REPLY=twice
    if [[ -n ${__fvmw_cl[k$__fvm_d$__fvm_e]-} ]]; then return 1; fi
    __fvmw_cl[k$__fvm_d$__fvm_e]=1
}

# fv.fm._cfCmd PATH… — the caller's __fvm_cc = the tool that writes a line a
# PATH, never following a link: `DEVICE INODE SIZE MTIME MODE|CTIME` (times as
# exact as it can). rc 1: none here (fv.fm._cfPr: JIF)
fv.fm._cfCmd() {
    case $__FV_FM_JIF in
        1) __fvm_cc=(find -P "$@" -maxdepth 0 -printf '%D %i %s %T@ %m%y|%C@\n') ;;
        2) __fvm_cc=(stat -c '%d %i %s %Y %f %y|%Z %z' -- "$@") ;;
        3) __fvm_cc=(stat -f '%d %i %z %Fm %p|%Fc' -- "$@") ;;
        *) return 1 ;;
    esac
}

# fv.fm._cfPr — JIF probed, once a session, as ttreecmp does its tools: the first
# whose very call writes, of a file of the job's own (4 bytes), that one line
# and status 0 (a find may take -printf, but not all of this format). A find that
# gives whole seconds (FreeBSD's: a write in the same second, the same size, is
# not seen then) comes last, after both stats. rc 1:
# no file made, nothing probed
fv.fm._cfPr() {
    local __fvm_f __fvm_j __fvm_v __fvm_w __fvm_l=0 RESULT=''
    local -a __fvm_o=() __fvm_cc=()
    for __fvm_j in 0 1 2 3; do tjob.sink || return 1; __fvm_o+=("$RESULT"); done
    __fvm_f=${__fvm_o[0]}
    { printf 'kfmx' 1<> "$__fvm_f"; } 2>/dev/null || :
    for __fvm_j in 1 2 3 1; do
        __FV_FM_JIF=$__fvm_j __fvm_v='' __fvm_w=''
        fv.fm._cfCmd "$__fvm_f" || :
        if "${__fvm_cc[@]}" </dev/null 1<> "${__fvm_o[__fvm_j]}" 2>/dev/null \
            && { IFS= read -r __fvm_v && ! IFS= read -r -d '' __fvm_w; } < "${__fvm_o[__fvm_j]}" \
            && [[ -z $__fvm_w && $__fvm_v =~ $__FV_FM_JIE ]] && [ "${BASH_REMATCH[1]}" = 4 ] \
            && { (( __fvm_j != 1 || __fvm_l )) || [[ $__fvm_v == *.*'|'*.* ]]; }; then return 0; fi
        if (( __fvm_j == 3 )); then __fvm_l=1; fi
    done
    __FV_FM_JIF=0
}

# fv.fm._cfStat ARR OUT — fv.fm._cfCmd's line of each path of the array ARR
# into the array OUT, by ARR's indexes (none: not known), in batches of the
# job; in the finish of a cancelled one, which runs no batch any more, right
# here. A batch that lacks a line (a path gone meanwhile) is read once more
# without the paths that are gone. rc 1 cancelled
fv.fm._cfStat() {
    local -n __fvms_a=$1 __fvms_o=$2
    local __fvm_j __fvm_n __fvm_d=0 __fvm_f __fvmw_i RESULT=''
    local -a __fvms_p=() __fvms_x=() __fvms_np=() __fvms_nx=() __fvmw_sk=() __fvmw_sx=() __fvm_cc=()
    __fvms_p=(${__fvms_a[@]+"${__fvms_a[@]}"}) __fvms_x=(${__fvms_a[@]+"${!__fvms_a[@]}"})
    __fvms_o=()
    if [[ -z $__FV_FM_JIF ]]; then fv.fm._cfPr || return 0; fi
    if tjob.isCancelled && (( ${__fvmc_fin:-0} )); then __fvm_d=1; fi
    for __fvm_n in 1 2; do
        if (( ! ${#__fvms_p[@]} )); then break; fi
        tjob.split __fvms_p
        __fvmw_sx=("${TJOB_SPLIT[@]}") __fvmw_sk=() __fvmw_i=0 __fvms_np=() __fvms_nx=()
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_sx[@]}; __fvm_j++ )); do
            fv.fm._cfCmd "${__fvms_p[@]:__fvmw_sx[__fvm_j]:__fvmw_sx[__fvm_j + 1] - __fvmw_sx[__fvm_j]}" && tjob.sink || break
            __fvm_f=$RESULT
            __fvmw_sk+=("$__fvm_f")
            # (a batch that was refused leaves its file empty: not known)
            if (( __fvm_d )); then env LC_ALL=C "${__fvm_cc[@]}" </dev/null > "$__fvm_f" 2>/dev/null || :
            else tjob.add -i -w 0 -o "$__fvm_f" -- "${__fvm_cc[@]}" || :; fi
        done
        if (( ! __fvm_d )); then fv.fm.jobRun || return 1; fi
        tjob.work fv.fm._cfSt || return 1
        __fvms_p=(${__fvms_np[@]+"${__fvms_np[@]}"}) __fvms_x=(${__fvms_nx[@]+"${__fvms_nx[@]}"})
    done
}

# fv.fm._cfSt — fv.fm._cfStat's work (tjob.work's contract), a batch a
# call: its lines into OUT, or its paths still there into _np / _nx
fv.fm._cfSt() {
    local __fvm_i __fvm_a
    local -a __fvm_l=()
    tjob.progress "$__fvmw_i" "${#__fvmw_sk[@]}"
    if (( __fvmw_i >= ${#__fvmw_sk[@]} )); then return 1; fi
    __fvm_a=${__fvmw_sx[__fvmw_i]}
    { mapfile -t __fvm_l < "${__fvmw_sk[__fvmw_i]}"; } 2>/dev/null || :
    __fvmw_i=$(( __fvmw_i + 1 ))
    if (( ${#__fvm_l[@]} == __fvmw_sx[__fvmw_i] - __fvm_a )); then
        for __fvm_i in "${!__fvm_l[@]}"; do if [[ ${__fvm_l[__fvm_i]} =~ $__FV_FM_JIE ]]; then __fvms_o[__fvms_x[__fvm_a + __fvm_i]]=${__fvm_l[__fvm_i]}; fi; done
        return 0
    fi
    for (( ; __fvm_a < __fvmw_sx[__fvmw_i]; __fvm_a++ )); do
        if [[ -e ${__fvms_p[__fvm_a]} || -L ${__fvms_p[__fvm_a]} ]]; then __fvms_np+=("${__fvms_p[__fvm_a]}") __fvms_nx+=("${__fvms_x[__fvm_a]}"); fi
    done
}

# fv.fm._cfAll — 1. over __fvmc_ok: the items skipped (counted in _sn) and
# those refused (listed) taken out of it. rc 1: cancelled, by [Cancel] too
fv.fm._cfAll() {
    local __fvm_k __fvm_a __fvmw_i=0
    local -a __fvmw_ck=() __fvmw_cr=() __fvmw_cp=() __fvmw_mf=() __fvmw_id=() __fvmw_q=() __fvmw_ro=() __fvmw_nt=() __fvm_x=() __fvm_o=()
    local -A __fvmw_hl=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ -n ${__fvmc_mg[__fvm_k]-} ]]; then __fvm_o+=("$__fvm_k"); fi; done
    if (( ! ${#__fvm_o[@]} )); then return 0; fi
    fv.fm._cfWalk q || return 1
    if (( ${#__fvmw_mf[@]} + ${#__fvmw_cp[@]} )); then
        __fvm_x=("." ${__fvmw_mf[@]+"${__fvmw_mf[@]}"} ${__fvmw_cp[@]+"${__fvmw_cp[@]}"})
        __fvm_x=("${__fvm_x[@]/#/"$__fvmc_d"}")
        fv.fm._cfStat __fvm_x __fvmw_id || return 1
        tjob.work fv.fm._cfQ || return 1
        if (( ${#__fvmw_q[@]} )); then fv.fm._cfAsk || return 1; fi
    fi
    __fvm_o=()
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_a=${__fvmc_an[k${__fvmc_nm[__fvm_k]}]-}
        if [ "$__fvm_a" = s ]; then __fvmc_sn=$(( __fvmc_sn + 1 ))
        elif [[ $__fvm_a == '!'* ]]; then fv.fm._cpErr "$__fvm_k" "${__fvm_a:1}"
        else __fvm_o+=("$__fvm_k"); fi
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cfQ — fv.fm._cfAll's work after fv.fm._cfStat, 256 a call: the
# folders to merge (T's device: the answer m), then the conflicts: what is in
# T noted (_id), and into _q those to ask about, _ro a file there that cannot
# be written, _nt the source strictly newer (no link on either side)
fv.fm._cfQ() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_j __fvm_p __fvm_d __fvm_l __fvm_s __fvm_w
    for (( ; __fvmw_i < ${#__fvmw_mf[@]} + ${#__fvmw_cp[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_l=${__fvmw_id[__fvmw_i + 1]-} __fvm_d='' __fvm_j=$(( __fvmw_i - ${#__fvmw_mf[@]} )) __fvm_w=''
        if (( __fvm_j < 0 )); then __fvm_p=${__fvmw_mf[__fvmw_i]}; else __fvm_p=${__fvmw_cp[__fvm_j]}; fi
        if [[ $__fvm_p == */* ]]; then __fvm_d=${__fvm_p%/*}; fi
        # (gone since the walk: nothing in the way, placed as a new one)
        if [[ -z $__fvm_l && ! -e $__fvmc_d$__fvm_p && ! -L $__fvmc_d$__fvm_p ]]; then continue; fi
        # (a plugin's file in the target: never replaced, and never asked about)
        if (( __fvm_j >= 0 )) && fv.fm._srcHit "$__fvmc_d$__fvm_p"; then
            __fvm_w=$REPLY
            if [[ $__fvm_w == isopen ]]; then __fvm_w=topen; elif [[ $__fvm_w == leads ]]; then __fvm_w=tleads; fi
            fv.fm._delWhy "$__fvm_w"; __fvmc_an[k$__fvm_p]=!$REPLY; continue
        fi
        if [[ -z $__fvm_l || -z ${__fvmw_id[0]-} ]]; then __fvm_w=unknown
        elif [[ -n $__fvm_d ]] && ! [ "${__fvmc_an[k$__fvm_d]-}" = m ]; then __fvm_w=device
        elif (( __fvm_j < 0 )) && ! [ "${__fvm_l%% *}" = "${__fvmw_id[0]%% *}" ]; then __fvm_w=device
        elif (( __fvm_j >= 0 )) && [[ -n $__fvm_d && ! -w $__fvmc_d$__fvm_d ]]; then __fvm_w=nowrite; fi
        if [[ -n $__fvm_w ]]; then fv.fm._delWhy "$__fvm_w"; __fvmc_an[k$__fvm_p]=!$REPLY; continue; fi
        if (( __fvm_j < 0 )); then __fvmc_an[k$__fvm_p]=m; continue; fi
        __fvm_s=${__fvmc_it[__fvmw_ck[__fvm_j]]}${__fvmw_cr[__fvm_j]:+/${__fvmw_cr[__fvm_j]}}
        __fvmw_q+=("$__fvm_j") __fvmc_id[k$__fvm_p]=$__fvm_l
        __fvm_l=${__fvm_l#* } __fvm_l=${__fvm_l%% *}
        __fvmw_hl[$__fvm_l]=$(( ${__fvmw_hl[$__fvm_l]:-0} + 1 ))
        if [[ -L $__fvm_s || -L $__fvmc_d$__fvm_p ]]; then
            if [[ ! -L $__fvmc_d$__fvm_p && ! -w $__fvmc_d$__fvm_p ]]; then __fvmw_ro[__fvm_j]=1; fi
            continue
        fi
        if [[ ! -w $__fvmc_d$__fvm_p ]]; then __fvmw_ro[__fvm_j]=1; fi
        if [[ $__fvm_s -nt $__fvmc_d$__fvm_p ]]; then __fvmw_nt[__fvm_j]=1; fi
    done
    (( __fvmw_i < ${#__fvmw_mf[@]} + ${#__fvmw_cp[@]} ))
}

# fv.fm._cfAsk — the questions over the conflicts _q: the answers o and s
# into _an, the policy into _po (`each` is ''; a Retry asks no more after
# `skip` only: fv.fm.copyItems). Without an application POLICY '' and each list them as they are.
# rc 1: [Cancel] or Esc (_no 1), or cancelled
fv.fm._cfAsk() {
    local __fvm_y=$__fvmc_po __fvm_n=${#__fvmw_q[@]} __fvm_j __fvm_k __fvm_p __fvm_a __fvm_i=0 __fvm_t __fvm_w __fvm_c='' __fvm_all=0 RESULT=''
    local -a __fvm_ro=() __fvm_x=() __fvm_st=()
    local -A __fvm_in=()
    __fvmc_po=''
    for __fvm_j in "${__fvmw_q[@]}"; do
        __fvm_p=${__fvmw_cp[__fvm_j]} __fvm_a=${__fvmc_id[k${__fvmw_cp[__fvm_j]}]}
        __fvm_t=${__fvm_a#* }
        if (( ${__fvmw_hl[${__fvm_t%% *}]} > 1 )); then __fvmc_id[k$__fvm_p]=${__fvm_a%%'|'*}'|'; fi
        if [[ -n ${__fvmw_cr[__fvm_j]} ]]; then __fvm_i=$(( __fvm_i + 1 )) __fvm_in[${__fvmw_ck[__fvm_j]}]=1; fi
    done
    if [[ $__fvm_y != all && $__fvm_y != skip && $__fvm_y != older ]] && ! fv.fm._ui; then
        fv.fm._delWhy exists
        for __fvm_j in "${__fvmw_q[@]}"; do __fvmc_an[k${__fvmw_cp[__fvm_j]}]=!$REPLY; done
        return 0
    fi
    if [[ -z $__fvm_y ]]; then
        __fvm_w=exist
        if (( __fvm_n == 1 )); then __fvm_w=exists; fi
        # (`of N`: where the scan told the folders apart, find's -printf)
        __fvm_t="$__fvm_n files"
        tjob.get sm
        if [ "$RESULT" = 1 ]; then
            tjob.get ents
            __fvm_a=${RESULT:-0}
            tjob.get dirs
            __fvm_a=$(( __fvm_a - ${RESULT:-0} ))
            if (( __fvm_a < __fvm_n )); then __fvm_a=$__fvm_n; fi
            if (( __fvm_a > 1 )); then __fvm_t="$__fvm_n of $__fvm_a files"; fi
        fi
        if [[ $__fvm_t == '1 files' ]]; then __fvm_t='1 file'; fi
        if (( __fvm_i )); then
            if (( ${#__fvm_in[@]} == 1 )); then for __fvm_k in "${!__fvm_in[@]}"; do fv.fm._nm "${__fvmc_nm[__fvm_k]}" 40; done; __fvm_c=" ($__fvm_i inside folder $REPLY)"
            else __fvm_c=" ($__fvm_i inside ${#__fvm_in[@]} folders)"; fi
        fi
        fv.fm._nmid "$__fvmc_t" 100
        fv.fm._cfDlg "$__fvm_t $__fvm_w in $REPLY$__fvm_c:" 2 '~O~verwrite all' '~S~kip all' 'Overwrite o~l~der' '~A~sk for each' '~C~ancel'
        case $REPLY in 1) __fvm_y=all ;; 2) __fvm_y=skip ;; 3) __fvm_y=older ;; 4) __fvm_y=each ;; *) __fvmc_no=1; return 1 ;; esac
    fi
    if ! [ "$__fvm_y" = each ]; then __fvmc_po=$__fvm_y
    else
        for __fvm_j in "${__fvmw_q[@]}"; do __fvm_x+=("${__fvmc_it[__fvmw_ck[__fvm_j]]}${__fvmw_cr[__fvm_j]:+/${__fvmw_cr[__fvm_j]}}"); done
        fv.fm._cfStat __fvm_x __fvm_st || return 1
    fi
    for __fvm_i in "${!__fvmw_q[@]}"; do
        __fvm_j=${__fvmw_q[__fvm_i]}
        __fvm_p=${__fvmw_cp[__fvm_j]} __fvm_a=s
        case $__fvm_y in
            all) __fvm_a=o ;;
            older) if [[ -n ${__fvmw_nt[__fvm_j]-} ]]; then __fvm_a=o; fi ;;
            each)
                fv.fm._nmid "$__fvm_p" 150
                __fvm_c=" ($(( __fvm_i + 1 )) of $__fvm_n)" __fvm_t="$REPLY exists in the target$__fvm_c."
                fv.fm._cfSay "${__fvm_st[__fvm_i]-}" "${__fvm_x[__fvm_i]}"; __fvm_t+=$'\n'"To $__fvmc_w: $REPLY"
                fv.fm._cfSay "${__fvmc_id[k$__fvm_p]}" "$__fvmc_d$__fvm_p"; __fvm_t+=$'\n'"Target: $REPLY"
                fv.fm._cfDlg "$__fvm_t" 2 '~O~verwrite' '~S~kip' 'O~v~erwrite all' 'S~k~ip all' '~C~ancel'
                case $REPLY in 1) __fvm_a=o ;; 2) ;; 3) __fvm_a=o __fvm_y=all ;; 4) __fvm_y=skip ;; *) __fvmc_no=1; return 1 ;; esac ;;
        esac
        __fvmc_an[k$__fvm_p]=$__fvm_a
        if [[ $__fvm_a == o && -n ${__fvmw_ro[__fvm_j]-} ]]; then __fvm_ro+=("$__fvm_p"); fi
    done
    # (Q15)
    for __fvm_p in ${__fvm_ro[@]+"${__fvm_ro[@]}"}; do
        if (( __fvm_all )); then break; fi
        if ! fv.fm._ui; then fv.fm._delWhy readonly; __fvmc_an[k$__fvm_p]=!$REPLY; continue; fi
        fv.fm._nmid "$__fvm_p" 150
        __fvm_c=''
        fv.fm._cfDlg "$REPLY is read-only. Overwrite?" 3 '~Y~es' '~A~ll' '~S~kip'
        case $REPLY in 1) ;; 2) __fvm_all=1 ;; 3) __fvmc_an[k$__fvm_p]=s ;; *) __fvmc_no=1; return 1 ;; esac
    done
}

# fv.fm._cfSay LINE PATH — REPLY = size and date in words, of a line of
# fv.fm._cfStat's about PATH
fv.fm._cfSay() {
    local __fvm_z=${1#* * } __fvm_t
    REPLY='?'
    if [[ -z $1 ]]; then return 0; fi
    __fvm_t=${__fvm_z#* } __fvm_z=${__fvm_z%% *}
    __fvm_t=${__fvm_t%%[. ]*}
    printf -v REPLY '%(%Y-%m-%d %H:%M:%S)T' "$__fvm_t"
    if [[ -L $2 ]]; then REPLY="a link, $REPLY"; else REPLY="$__fvm_z bytes, $REPLY"; fi
}

# fv.fm._cfDlg TEXT DEF BUTTON… — TFmConflict over the middle of the desktop
# (64 wide at most; fv.fm._ask's frame, as high as TEXT and the rows of
# buttons need): REPLY = the number of the BUTTON pressed (1 the first), ''
# for Esc, Ctrl+C, the end of the keys or no box. The DEF-th has the focus
# and is the default. On a desktop too low for that: the buttons without
# their shadows, the empty rows gone, and TEXT cut to the rows left
# (fv.fm._cfCut)
fv.fm._cfDlg() {
    local __fvm_sw __fvm_sh
    fv.fm._jbox0
    fv.fm._scr
    local __fvm_t=$1 __fvm_f=$2 __fvm_w=$__fvm_sw __fvm_h=$__fvm_sh __fvm_x __fvm_y __fvm_d __fvm_k __fvm_n __fvm_b __fvm_r __fvm_l=3 __fvm_o=2 __fvm_ti
    local -a __fvm_bx=() __fvm_by=() __fvm_bw=()
    shift 2
    if (( __fvm_w > 64 )); then __fvm_w=64; fi
    fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    __fvm_r=$REPLY
    # (_b 2: a button and its shadow, two apart; 1: none. Its text without the two `~`, and 4 or 2)
    for __fvm_b in 2 1; do
        __fvm_x=$__fvm_l __fvm_y=0
        for (( __fvm_k = 1; __fvm_k <= $#; __fvm_k++ )); do
            __fvm_n=${!__fvm_k}
            __fvm_n=$(( ${#__fvm_n} + 2 * __fvm_b - 2 ))
            if (( __fvm_x > __fvm_l && __fvm_x + __fvm_n > __fvm_w - __fvm_b )); then __fvm_x=$__fvm_l __fvm_y=$(( __fvm_y + __fvm_b )); fi
            __fvm_bx[__fvm_k]=$__fvm_x __fvm_by[__fvm_k]=$__fvm_y __fvm_bw[__fvm_k]=$__fvm_n
            __fvm_x=$(( __fvm_x + __fvm_n + 2 * __fvm_b - 2 ))
        done
        if (( __fvm_b == 2 && __fvm_r + __fvm_y + 6 <= __fvm_h )); then __fvm_h=$(( __fvm_r + __fvm_y + 6 )); break; fi
        __fvm_l=2 __fvm_o=1
    done
    if (( __fvm_b == 1 )); then
        __fvm_n=$(( __fvm_h - __fvm_y - 3 ))
        if (( __fvm_n < 1 )); then __fvm_n=1; fi
        if (( __fvm_r > __fvm_n )); then fv.fm._cfCut "$__fvm_t" "$__fvm_n" "$(( __fvm_w - 5 ))"; __fvm_t=$REPLY __fvm_r=$__fvm_n; fi
        __fvm_h=$(( __fvm_r + __fvm_y + 3 ))
    fi
    __fvm_ti=${__FV_FM_JB[title]-} REPLY=''
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_n=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_n < 0 )); then __fvm_n=0; fi
    fv.views._newReserved "$FV_DESKTOP" fmconf TFmConflict "$__fvm_x" "$__fvm_n" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_n + __fvm_h ))" "$__fvm_ti" || return 0
    __fvm_d=$RESULT __fvm_h=$(( __fvm_h - __fvm_y - __fvm_b - 1 ))
    fv.views._newReserved "$__fvm_d" text TStaticText 3 "$__fvm_o" "$(( __fvm_w - 2 ))" "$__fvm_h" "$__fvm_t" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    for (( __fvm_k = 1; __fvm_k <= $#; __fvm_k++ )); do
        __fvm_n=$FV_BF_NORMAL __fvm_x=${__fvm_bx[__fvm_k]} __fvm_y=$(( __fvm_h + __fvm_by[__fvm_k] ))
        if (( __fvm_k == __fvm_f )); then __fvm_n=$FV_BF_DEFAULT; fi
        fv.views._newReserved "$__fvm_d" "b$__fvm_k" TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_bw[__fvm_k] ))" "$(( __fvm_y + __fvm_b ))" "${!__fvm_k}" "cmFmConf$__fvm_k" "$__fvm_n" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    done
    for (( __fvm_k = 0; __fvm_k < __fvm_f; __fvm_k++ )); do fv.views.selectNext "$__fvm_d" 0 || :; done
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_t=${RESULT-}
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    REPLY=''
    if [[ $__fvm_t == cmFmConf* ]]; then REPLY=${__fvm_t#cmFmConf}; fi
}

# fv.fm._cfCut TEXT ROWS W — REPLY = a question's TEXT in at most ROWS rows
# of W cells: first without its count (fv.fm._cfAsk's __fvm_c, ` (1 of 5)`),
# then the lines below the first cut to a row each (one that finds none
# dropped), last the first cut in its middle (fv.fm._nmid: the file's name stays)
fv.fm._cfCut() {
    local __fvm_f=${1%%$'\n'*} __fvm_t=$1 __fvm_s='' __fvm_m=$2 __fvm_n __fvm_u=${__fvm_c-}
    if [[ -n $__fvm_u && $__fvm_f == *"$__fvm_u"* ]]; then __fvm_f=${__fvm_f%"$__fvm_u"*}${__fvm_f##*"$__fvm_u"}; fi
    while [[ $__fvm_t == *$'\n'* ]] && (( __fvm_m > 1 )); do
        __fvm_t=${__fvm_t#*$'\n'}
        fv.fm._nm "${__fvm_t%%$'\n'*}" "$(( $3 - 1 ))"
        __fvm_s+=$'\n'$REPLY __fvm_m=$(( __fvm_m - 1 ))
    done
    # (words that wrap may need a row more than their cells: shorter until it fits)
    for (( __fvm_n = __fvm_m * $3 - 1; ; __fvm_n -= 3 )); do
        if (( __fvm_n < $3 )); then __fvm_n=$(( $3 - 1 )); fi
        fv.fm._nmid "$__fvm_f" "$__fvm_n"
        __fvm_t=$REPLY
        fv.fm._rows "$__fvm_t" "$3"
        if (( REPLY <= __fvm_m || __fvm_n < $3 )); then break; fi
    done
    REPLY=$__fvm_t$__fvm_s
}

# TFmConflict.HandleEvent — a button's command (cmFmConf1 …) ends it, Ctrl+C
# as Esc does; else TDialog's
fv.fm._cfEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_KEY" = kbCtrlC ]; then
        fv.views._virt "$1" EndModal cmCancel || :
        fv.views.clearEvent "$1"
    elif [ "$FV_EV_WHAT" = evCommand ] && [[ $FV_EV_COMMAND == cmFmConf* ]]; then
        fv.views._virt "$1" EndModal "$FV_EV_COMMAND" || :
        fv.views.clearEvent "$1"
    else fv.dialogs._dlgEvent "$@"; fi
}

# fv.fm._cfB — the batches over the plan's numbers __fvmw_pe (tjob.work's
# contract: they run after it): grouped by kind and folder of T, 256 a call,
# then a batch a call: `mv -n|-f -- ../…S/P… ./`, in that folder of T
# (BTF) — without an fd that holds T, where nothing but new items comes, in
# paths. _bb the batch of a plan's number to be replaced (of any, of an item that is renamed: stage 20's
# batches, fv.fm._mvAdd, a group a source folder too). BLF: the file for fv.fm._jcdin's look at what an `mv -f` replaces
fv.fm._cfB() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -
    local __fvm_q=0 __fvm_i __fvm_p __fvm_g __fvm_u __fvm_z=0 __fvm_b __fvm_f='' __fvm_d __fvm_s='' __fvm_n=./ __fvm_mv=0 RESULT='' IFS=' '
    local -a __fvm_a=() __fvm_ix=()
    set -f
    if (( ! __fvmw_ph )); then
        for (( ; __fvmw_i < ${#__fvmw_pe[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
            __fvm_i=${__fvmw_pe[__fvmw_i]} __fvm_g=''
            if [[ ${__fvmc_yp[__fvm_i]} == */* ]]; then __fvm_g=${__fvmc_yp[__fvm_i]%/*}; fi
            __fvm_g=${__fvmc_yt[__fvm_i]}$__fvm_g
            if [[ ${__fvmc_rt[${__fvmc_yk[__fvm_i]}]-} == s ]]; then fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" '' "${__fvmc_yr[__fvm_i]}"; __fvm_g+=//${REPLY%/*}; fi
            if [[ -z ${__fvmw_gr[$__fvm_g]+x} ]]; then __fvmw_go+=("$__fvm_g"); fi
            __fvmw_gr[$__fvm_g]+=" $__fvm_i"
        done
        if (( __fvmw_i >= ${#__fvmw_pe[@]} )); then __fvmw_ph=1 __fvmw_i=0; fi
        return 0
    fi
    if (( __fvmw_i >= ${#__fvmw_go[@]} )); then return 1; fi
    __fvm_g=${__fvmw_go[__fvmw_i]}
    if (( ! ${#__fvmw_gl[@]} )); then __fvmw_gl=(${__fvmw_gr[$__fvm_g]}) __fvmw_g=0; fi
    __fvm_d=${__fvm_g:1}
    if [[ $__fvm_d == *//* ]]; then __fvm_mv=1 __fvm_s=${__fvm_d#*//} __fvm_d=${__fvm_d%%//*}; fi
    fv.fm._cfUp "$__fvm_d"
    __fvm_u=$REPLY
    for (( ; __fvmw_g < ${#__fvmw_gl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_g++ )); do
        __fvm_p=$__fvm_u/${__fvmc_yp[__fvmw_gl[__fvmw_g]]}
        if (( __fvm_mv )); then
            __fvm_i=${__fvmw_gl[__fvmw_g]}
            fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" '' "${__fvmc_yr[__fvm_i]}"
            __fvm_p=./${REPLY##*/} __fvm_u=./${__fvmc_yp[__fvm_i]##*/}
            # (a new name: the item alone, the one of this group)
            if ! [ "$__fvm_p" = "$__fvm_u" ]; then __fvm_n=$__fvm_u; fi
        fi
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} && __fvm_z > __FV_FM_BMB )); then break; fi
        __fvm_a+=("$__fvm_p") __fvm_ix+=("${__fvmw_gl[__fvmw_g]}")
    done
    if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_gl=(); fi
    if [[ $__fvm_g == f* ]]; then
        tjob.sink || return 0
        __fvm_f=${__fvmc_s##*/}${RESULT#"$__fvmc_s"}
        __fvmw_bf+=("$RESULT") __fvmw_bd+=("$__fvm_d")
    fi
    # (what is noted of a batch, by the number it has got; one refused ends this work, and its numbers have none)
    if (( __fvm_mv )); then
        fv.fm._mvAdd "${__fvm_g:0:1}" "$__fvm_d" "$__fvm_f" "$__fvm_s" "$__fvm_n" "${__fvm_a[@]}" || return 1
        __fvm_b=$REPLY
    elif [[ -z $__fvmc_fd ]]; then
        tjob.add -w 0 -- mv -n -- "${__fvm_a[@]}" "$__fvmc_d" || return 1
        __fvm_b=$RESULT
    else
        tjob.add -w 0 -c "$__fvmc_t" "$__fvmc_fd" -k -q fv.fm._jcdin -- mv "-${__fvm_g:0:1}" -- "${__fvm_a[@]}" ./ || return 1
        __fvm_b=$RESULT
        __FV_FM_BTF[__fvm_b]=${__fvm_g:1} __FV_FM_BLF[__fvm_b]=$__fvm_f
    fi
    if (( __fvm_mv )) || [[ $__fvm_g == f* ]]; then for __fvm_i in "${__fvm_ix[@]}"; do __fvmw_bb[__fvm_i]=$__fvm_b; done; fi
}

# fv.fm._cfUp D — REPLY = S as a batch in the folder D of T names it
fv.fm._cfUp() {
    local __fvm_d=$1
    REPLY=$__fvmc_q
    if [[ -z $__fvm_d ]]; then return 0; fi
    REPLY=../${__fvmc_s##*/}
    while [[ $__fvm_d == */* ]]; do __fvm_d=${__fvm_d%/*} REPLY=../$REPLY; done
}

# fv.fm._jcdin B ARGV FD — the -q of batch B (tjob.add; fv.fm._cfB's and
# fv.fm._mvAdd's) with a folder of T (BTF[B], '' T itself), in the batch's process,
# which is in T, held by FD: into that folder, which must be T/BTF[B] physically: from where the shell is
# then every step up must be the folder of that name, no link, and the last
# one T. mv's operands then: of an `mv -n` those that are there by now left
# out; of an `mv -f` (BLF[B]) only those kept that fv.fm._cfCmd's line, read
# now, says are the file of the question (__fvmc_id, the copy's own local: the process
# has it from the function that runs the job); the names of the others into BLF,
# `NAME/` for one whose copy went from S (told here only where another answers for it).
# On the Windows runtimes the folder's path is what the shell holds: the time from here to
# mv's rename is a known limit. rc 1: refused, or nothing left. A move's batch (BSP, fv.fm._jmsrd): its operands `./NAME` are
# taken from there, and the last word may be the new name
fv.fm._jcdin() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_ia=$2
    local __fvm_u=. __fvm_c __fvm_x __fvm_l __fvm_n __fvm_s __fvm_ok=1
    local __fvm_r=${__FV_FM_BTF[$1]-} __fvm_f=${__FV_FM_BLF[$1]-} __fvm_h
    local __fvm_o=0 __fvm_to=${__fvm_ia[${#__fvm_ia[@]} - 1]}
    local -a __fvm_op=() __fvm_ck=() __fvm_ls=() __fvm_cc=() __fvm_dr=()
    local RESULT=''
    tjob.get stage
    __fvm_s=${RESULT##*/}
    tjob.heldAt "$3"
    __fvm_h=$RESULT
    # (a batch nothing is written of: refused)
    if [[ -z ${__FV_FM_BTF[$1]+x} ]]; then __fvm_ok=0; fi
    if [[ -n $__fvm_r$__FV_FM_BSP ]] && [[ ! -d ./$__fvm_s || -L ./$__fvm_s ]]; then __fvm_ok=0; fi
    if (( __fvm_ok )) && [[ -n $__fvm_r ]] && { ! { cd -P -- "./$__fvm_r"; } 2>/dev/null || ! fv.fm._jup "$__fvm_r"; }; then __fvm_ok=0; fi
    if (( ! __fvm_ok )) || ! [[ $__fvm_u -ef $__fvm_h ]]; then
        printf '%s\n' 'kfm: a folder in the target is no longer the one it was: nothing run'
        return 1
    fi
    while ! [ "${__fvm_ia[__fvm_o++]}" = -- ]; do :; done
    for __fvm_x in "${__fvm_ia[@]:__fvm_o:${#__fvm_ia[@]} - __fvm_o - 1}"; do
        __fvm_c=./${__fvm_x##*/}
        if [[ -n $__FV_FM_BSP ]]; then __fvm_x=$__FV_FM_BSP${__fvm_x#./}; fi
        if ! [ "$__fvm_to" = ./ ]; then __fvm_c=$__fvm_to; fi
        # (gone from S, but `prog.exe` answers there: mv would take that one)
        if fv.fm._cfAs "$__fvm_x"; then __fvm_dr+=("${__fvm_c#./}/")
        elif [[ -z $__fvm_f ]]; then if ! [[ -e $__fvm_c || -L $__fvm_c ]]; then __fvm_op+=("$__fvm_x"); fi
        elif [[ -d $__fvm_c && ! -L $__fvm_c ]]; then __fvm_dr+=("${__fvm_c#./}")
        elif [[ -e $__fvm_c || -L $__fvm_c ]]; then __fvm_ck+=("$__fvm_c") __fvm_op+=("$__fvm_x"); fi
    done
    if [[ -n $__fvm_f ]]; then
        for __fvm_n in 1 2; do
            if (( ! ${#__fvm_ck[@]} )) || ! fv.fm._cfCmd "${__fvm_ck[@]}"; then break; fi
            { env LC_ALL=C "${__fvm_cc[@]}" > "$__fvm_u/$__fvm_f"; } 2>/dev/null || :
            { mapfile -t __fvm_ls < "$__fvm_u/$__fvm_f"; } 2>/dev/null || :
            if (( ${#__fvm_ls[@]} == ${#__fvm_ck[@]} )); then break; fi
            # (one went meanwhile: once more without it; the next pass places it as a new one)
            __fvm_ls=()
            for __fvm_x in "${!__fvm_ck[@]}"; do
                if ! [[ -e ${__fvm_ck[__fvm_x]} || -L ${__fvm_ck[__fvm_x]} ]]; then unset "__fvm_ck[$__fvm_x]" "__fvm_op[$__fvm_x]"; fi
            done
            __fvm_ck=(${__fvm_ck[@]+"${__fvm_ck[@]}"}) __fvm_op=(${__fvm_op[@]+"${__fvm_op[@]}"})
        done
        for __fvm_x in ${__fvm_ck[@]+"${!__fvm_ck[@]}"}; do
            __fvm_c=${__fvm_ck[__fvm_x]#./} __fvm_l=${__fvm_ls[__fvm_x]-}
            __fvm_h=${__fvmc_id[k${__fvm_r:+$__fvm_r/}$__fvm_c]-}
            if [[ -n $__fvm_l ]] && { [ "$__fvm_l" = "$__fvm_h" ] || [ "${__fvm_l%%'|'*}|" = "$__fvm_h" ]; }; then continue; fi
            __fvm_dr+=("$__fvm_c")
            unset "__fvm_op[$__fvm_x]"
        done
        { printf '%s\0' ${__fvm_dr[@]+"${__fvm_dr[@]}"} > "$__fvm_u/$__fvm_f"; } 2>/dev/null || return 1
    fi
    if (( ! ${#__fvm_op[@]} )); then return 1; fi
    __fvm_ia=("${__fvm_ia[@]:0:__fvm_o}" "${__fvm_op[@]}" "$__fvm_to")
}

# fv.fm._jup REL — in a batch's process, just gone into the folder REL (`cd
# -P`): every step up from there must be the folder of that name, no link
# (the caller's _u from `.` up: the folder REL is below)
fv.fm._jup() {
    local __fvm_x=$1 __fvm_c
    while [[ -n $__fvm_x ]]; do
        __fvm_c=${__fvm_x##*/}
        if [[ -L $__fvm_u/../$__fvm_c ]] || ! [[ $__fvm_u/../$__fvm_c -ef $__fvm_u ]]; then return 1; fi
        __fvm_u=$__fvm_u/..
        if [[ $__fvm_x == */* ]]; then __fvm_x=${__fvm_x%/*}; else __fvm_x=''; fi
    done
}

# fv.fm._cfR — before fv.fm._cfV, 256 a call: into _rp the paths of T, by
# the plan's numbers, that are gone from S after an `mv -f` whose status is
# not 0: a staged copy may go by itself (a virus scanner), mv says so with its
# status; that is 0 when it moved every one
fv.fm._cfR() {
    local __fvm_q=0 __fvm_i __fvm_p __fvm_b
    for (( ; __fvmw_i < ${#__fvmw_pe[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_i=${__fvmw_pe[__fvmw_i]}
        __fvm_p=${__fvmc_yp[__fvm_i]} __fvm_b=${__fvmw_bb[__fvm_i]-}
        if [[ -n $__fvm_b ]] && [ "${TJOB_STATUS[__fvm_b]-}" = 0 ]; then continue; fi
        fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" "$__fvm_p" "${__fvmc_yr[__fvm_i]}"
        # (stage 20: an mv that may turn into a copy, cut short, leaves the source too)
        if [ "${__fvmc_yt[__fvm_i]}" = f ] && { [[ ${__fvmc_rt[${__fvmc_yk[__fvm_i]}]-} == s && $__FV_FM_MVN != 1 ]] || ! fv.fm._cfIs "$REPLY"; }; then __fvmw_rp[__fvm_i]=$__fvmc_d$__fvm_p; fi
    done
    (( __fvmw_i < ${#__fvmw_pe[@]} ))
}

# fv.fm._cfV — what became of the plan's numbers __fvmw_pe, 128 a call:
# those done or refused told (fv.fm._cfEnd), the rest into _nx: to be tried
# again. After an mv that failed (_rp) the file in T tells (_rd): the very one
# of before the job: not replaced, another inode: replaced; not read, or
# that inode with another size or time (a FAT to Cygwin: a path has one
# number, whatever is there): not known. One whose file in T is gone by now is
# new (_nc 1)
fv.fm._cfV() {
    local __fvm_q=0 __fvm_i __fvm_p __fvm_d __fvm_s __fvm_h __fvm_w __fvm_l
    for (( ; __fvmw_i < ${#__fvmw_pe[@]} && __fvm_q < 128; __fvmw_i++, __fvm_q++ )); do
        __fvm_i=${__fvmw_pe[__fvmw_i]} __fvm_s=0 __fvm_h=0 __fvm_d=''
        __fvm_p=${__fvmc_yp[__fvm_i]}
        if [[ $__fvm_p == */* ]]; then __fvm_d=${__fvm_p%/*}; fi
        fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" "$__fvm_p" "${__fvmc_yr[__fvm_i]}"
        if fv.fm._cfIs "$REPLY"; then __fvm_s=1; fi
        if fv.fm._cfIs "$__fvmc_d$__fvm_p" 1; then __fvm_h=1; fi
        if ! fv.fm._cfReal "$__fvm_d"; then fv.fm._cfEnd "$__fvm_i" gonedir
        elif (( __fvm_s && __fvm_h )) && fv.fm._mvBoth "$__fvm_i" "$__fvm_p"; then
            # (a file's source is deleted only after its last byte was copied)
            __fvm_w=bothf
            fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" "$__fvm_p" "${__fvmc_yr[__fvm_i]}"
            if [[ -d $REPLY && ! -L $REPLY ]]; then __fvm_w=both; fi
            fv.fm._cfEnd "$__fvm_i" "$__fvm_w"
        elif [ "${__fvmw_ch[k$__fvm_p]-}" = lost ]; then fv.fm._cfEnd "$__fvm_i" lost
        elif (( __fvm_h )) && [[ -n ${__fvmw_ch[k$__fvm_p]-} ]]; then fv.fm._cfEnd "$__fvm_i" changed
        elif (( ! __fvm_s && __fvm_h )); then
            __fvm_w=placed
            if [[ -n ${__fvmw_rp[__fvm_i]-} ]]; then
                __fvm_l=${__fvmw_rd[__fvm_i]-}
                if [[ -n $__fvm_l ]] && [[ ${__fvmc_id[k$__fvm_p]} == "$__fvm_l" || ${__fvmc_id[k$__fvm_p]} == "${__fvm_l%%'|'*}|" ]]; then __fvm_w=lost
                elif [[ -z $__fvm_l || ${__fvmc_id[k$__fvm_p]} == "${__fvm_l%"${__fvm_l#* * }"}"* ]]; then __fvm_w=unsure; fi
            fi
            fv.fm._cfEnd "$__fvm_i" "$__fvm_w"
        elif (( ! __fvm_s )); then fv.fm._cfEnd "$__fvm_i" lost
        elif (( __fvm_h )) && [ "${__fvmc_yt[__fvm_i]}" = n ]; then fv.fm._cfEnd "$__fvm_i" late
        elif [ "${__fvmc_yt[__fvm_i]}" = n ] && [[ -e $__fvmc_d$__fvm_p || -L $__fvmc_d$__fvm_p ]]; then fv.fm._cfEnd "$__fvm_i" other
        else
            if (( ! __fvm_h )) && [ "${__fvmc_yt[__fvm_i]}" = f ]; then __fvmc_yt[__fvm_i]=n __fvmw_ch[k$__fvm_p]='' __fvmw_nc=1; fi
            __fvmw_nx+=("$__fvm_i")
        fi
    done
    (( __fvmw_i < ${#__fvmw_pe[@]} ))
}

# fv.fm._cfReal D — rc 0: the folder D of T is one, no link on the way (asked
# once a D while fv.fm._cfV runs: _rl)
fv.fm._cfReal() {
    local __fvm_x=$1 __fvm_r=1
    if [[ -z ${__fvmw_rl[k$1]-} ]]; then
        while [[ -n $__fvm_x ]]; do
            if [[ -L $__fvmc_d$__fvm_x || ! -d $__fvmc_d$__fvm_x ]]; then __fvm_r=0; break; fi
            if [[ $__fvm_x == */* ]]; then __fvm_x=${__fvm_x%/*}; else __fvm_x=''; fi
        done
        __fvmw_rl[k$1]=$__fvm_r
    fi
    [ "${__fvmw_rl[k$1]}" = 1 ]
}

# fv.fm._cfEnd I WORD — the plan's number I: placed (an item: _pl 1; else
# _dn), cancelled (_cu), or not placed: listed
fv.fm._cfEnd() {
    local __fvm_k=${__fvmc_yk[$1]} __fvm_r=${__fvmc_yr[$1]} __fvm_p=${__fvmc_yp[$1]} __fvm_i
    if [ "$2" = placed ]; then
        if [[ -n $__fvm_r ]]; then __fvm_dn[__fvm_k]=1; else __fvmc_pl[__fvm_k]=1; fi
        return 0
    elif [[ $2 == lost && ${__fvmc_rt[__fvm_k]-} == s ]]; then fv.fm._cfEnd "$1" went; return
    elif [ "$2" = cancelled ]; then __fvm_cu[__fvm_k]=1; return 0
    elif [ "$2" = stuck ]; then
        REPLY='could not be moved into place'
        if [ "${__fvmc_yt[$1]}" = f ]; then REPLY='could not be replaced'; fi
        if [[ ${__fvmc_rt[__fvm_k]-} == s ]]; then fv.fm._mvSay "$1"; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; return 0; fi
        # (an item's row shows mv's message by itself: fv.fm._cpErr)
        if [[ -z $__fvm_r ]]; then __fvmc_bad[__fvm_k]=$REPLY; return 0; fi
        __fvm_i=$REPLY
        fv.fm._cfUp "${__fvm_p%/*}"
        fv.fm._cpSay "$REPLY/$__fvm_p" || REPLY=$__fvm_i
        fv.fm._cpMiss "$__fvm_k" "$__fvm_r" "$REPLY"
        return 0
    fi
    fv.fm._delWhy "$2"
    fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"
}

# ---- move and rename (stage 20, PLAN §6.2 S7, §6.4, §6.5) ---------------------------------------
# F6 (cmFmRenMov): the marks, else the focused entry, F5's box with `Move`;
# Shift+F6 (cmFmRename): the focused entry only, a new name in the same folder.
# Both fv.fm._copy's.
#
#   fv.fm.moveItems ITEMS T [NAME [REF [POLICY]]]   as fv.fm.copyItems, words and
#                rc too; the copy's code (fv.fm._cpItems, _mv 1) but for:
#
# 1. The source folders are held open like T (_sh[k DIR] the fd; by the
#    outermost call, so that a Retry has the same ones). Refused besides what a
#    copy refuses: S7's (a root), an item whose folder is not writable, not to
#    be held or no longer the held one, a merge into the folder that holds the
#    item (fv.fm._mvChk, fv.fm._cpChk).
# 2. fv.fm._mvRoute, after the scan, and nothing else says how an item goes: _rt s,
#    a rename; r, another spelling of the same entry's name (`readme`, README);
#    c, copied, compared, its source deleted. s needs one device by the
#    identity lines and a file of kfm's own that a rename took from the
#    source folder into the staging folder (one inode after it: not so for
#    two bind mounts, two btrfs subvolumes); what is not known is c, a folder
#    on an overlay too, and an item whose new name is a link now where mv cannot
#    replace that link itself (MVL).
# 3. s: no copy. The finish takes the entries from the source folder itself
#    (fv.fm._cfSrc) into T, `mv -n` / `mv -f` as for a copy, in batches of
#    one source folder and one folder of T (fv.fm._mvAdd): the batch's process
#    goes into the source folder first (fv.fm._jmsrc: from the held one, every
#    step up compared), then into T's (tjob.add -c). On Linux the operands are
#    below the fd of that folder, else below its physical path. A merge walks
#    down; the folders it emptied go by `rmdir`, the deepest first. Where mv
#    has no --no-copy and turns into a copy all the same, one cut short is told:
#    fv.fm._mvBoth. One item with a new name: mv -T or -h where it is known
#    (fv.fm._mvFl), a link that came there meanwhile is in the way like anything new
#    (fv.fm._jcdin), and
#    what has the new name afterwards must be the item (fv.fm._mvNew).
# 4. r: two renames, through `.kfm-ren-PID-K` in the same folder (fv.fm._mvRen):
#    one rename does nothing or fails on some hosts.
# 5. c: before cp a manifest of the sources and an identity line of every
#    entry (fv.fm._mvBase); after the finish (fv.fm._mvDel) the placed copies are
#    compared with that manifest and the folders' lines read again, all of them
#    (fv.fm._mvFold). Kept whole and listed (`copied; source
#    kept: WHY`): an item with anything skipped, missing, refused or cancelled,
#    a cp that reported a problem, a mount point in it (an entry of another
#    device), a folder in it that is not writable or not what it was, a
#    compare that is not clean. Of the others only what the
#    manifest holds is deleted: `rm -f -- ./NAME…`, a batch a folder, run in that
#    very folder, where every file's identity is read again right before rm and
#    its copy is looked for; then `rmdir`, the deepest first. Never `rm -r`. What
#    came or changed after the look at the folders stays, and so do its folders.
#
# By dynamic scope, besides the copy's: _mv, _w the verb, _so 1 the holder of
# _sh is there, _rt, _jx the scan's TJOB_MOUNTS, _kp why the source is kept, _mk the c
# items with a manifest (fmmv_am), _sd[k PATH] the identity lines, _dp the folders
# among them (_dk their items), _pd those the items are in, _si an item's device and inode.
fv.fm.moveItems() {
    local __fvmc_mv=1 __fvmc_w=move __fvm_r=0
    if [[ -n ${__fvmc_un-} ]]; then __fvmc_w=copy; fi
    if [[ -n ${__fvmc_so-} ]]; then
        if fv.fm._mname "${1-}"; then fv.fm._mvDrop "$1"; fi
        fv.fm._cpItems "$@"
        return
    fi
    local __fvmc_so=1
    local -A __fvmc_sh=()
    fv.fm._cpItems "$@" || __fvm_r=$?
    fv.fm._mvDrop
    return "$__fvm_r"
}

# fv.fm._mvRetry ARG… — fv.fm._cpRetry for a move
fv.fm._mvRetry() { local __fvmc_mv=1 __fvmc_w=move; if [[ -n ${__fvmc_un-} ]]; then __fvmc_w=copy; fi; fv.fm._cpRetry "$@"; }

# fv.fm._mvDrop [ARR] — the source folders let go; with ARR those that no path of it is in
fv.fm._mvDrop() {
    local __fvm_f __fvm_d
    local -A __fvm_ne=()
    if (( $# )); then
        local -n __fvm_da=$1
        for __fvm_d in ${__fvm_da[@]+"${__fvm_da[@]}"}; do fv.fm._mvDir "${__fvm_d%/*}"; __fvm_ne[k$REPLY]=1; done
    fi
    for __fvm_d in ${__fvmc_sh[@]+"${!__fvmc_sh[@]}"}; do
        if [[ -n ${__fvm_ne[$__fvm_d]-} ]]; then continue; fi
        __fvm_f=${__fvmc_sh[$__fvm_d]}
        exec {__fvm_f}<&-
        unset '__fvmc_sh[$__fvm_d]'
    done
}

# fv.fm._mvDir DIR — REPLY = DIR (a path less its last component) as a folder:
# `/` for '', a drive's root with its `/`
fv.fm._mvDir() {
    REPLY=${1:-/}
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ $REPLY == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]: ]]; then REPLY+=/; fi
}

# fv.fm._mvRoot DIR — the caller's __fvm_rt = the held source folder DIR is or is
# below, __fvm_rl = the path from there. None: a folder that is not there, so
# that a batch which asked is refused
fv.fm._mvRoot() {
    local __fvm_x=$1
    __fvm_rt=/dev/null __fvm_rl=''
    while :; do
        fv.fm._mvDir "$__fvm_x"
        if [[ -n ${__fvmc_sh[k$REPLY]-} ]]; then __fvm_rt=$REPLY; return 0; fi
        if [[ $__fvm_x != */* ]]; then __fvm_rl=''; return 0; fi
        __fvm_rl=${__fvm_x##*/}${__fvm_rl:+/$__fvm_rl} __fvm_x=${__fvm_x%/*}
    done
}

# fv.fm._mvChk P — for fv.fm._cpChk: REPLY = the word that refuses to move P, ''
# none; its folder held (at most 64 folders a call). The caller's __fvm_dr: the
# drives' roots, looked for once a call, __fvm_ds the status of that (not 0, or
# none: every folder is kept)
fv.fm._mvChk() {
    local __fvm_f __fvm_d __fvm_r=0 RESULT=''
    if [[ -z $__fvmc_fd ]]; then REPLY=nofd; return 0; fi
    tpath.isRoot "$1" || __fvm_r=$?
    if (( __fvm_r != 1 )); then REPLY=keep; return 0; fi
    if [[ -d $1 && ! -L $1 ]]; then
        if ! [ "${__fvm_ds-}" = 0 ]; then REPLY=keep; return 0; fi
        for __fvm_f in ${__fvm_dr[@]+"${__fvm_dr[@]}"} /; do if [[ $1 -ef $__fvm_f ]]; then REPLY=keep; return 0; fi; done
    fi
    # (the file a plugin stands on: asked before fv.fm._cpChk tells another spelling of the name)
    if fv.fm._srcHit "$1"; then return 0; fi
    fv.fm._mvDir "${1%/*}"
    __fvm_d=$REPLY
    if [[ -z ${__fvmc_sh[k$__fvm_d]-} ]]; then
        RESULT=''
        if (( ${#__fvmc_sh[@]} < 64 )); then tjob.hold "$__fvm_d" || :; fi
        if [[ -z $RESULT ]]; then REPLY=nohold; return 0; fi
        __fvmc_sh[k$__fvm_d]=$RESULT
    fi
    REPLY=''
    if ! tjob.held "$__fvm_d" "${__fvmc_sh[k$__fvm_d]}"; then REPLY=moved
    elif ! [[ -w $__fvm_d && -x $__fvm_d ]]; then REPLY=rosrc; fi
}

# fv.fm._mvFl — by the very calls, once a session: MVN, whether mv takes
# --no-copy (no copy where a rename is refused); for an item with a new name also
# MVT and MVL: by -T (GNU, busybox) or -h (the BSDs) the target is a name, not a
# folder to go into. MVL 1: a link to a folder is replaced itself (busybox' -T
# refuses one, -h goes into a real folder: fv.fm._mvNew)
fv.fm._mvFl() {
    local __fvm_f __fvm_p RESULT=''
    if [[ -z $__FV_FM_MVN ]]; then
        tjob.sink || return 0
        __fvm_p=$RESULT __FV_FM_MVN=0
        if tjob.tool /dev/null mv -n --no-copy -- "$__fvm_p" "$__fvm_p-x" && [[ -f $__fvm_p-x && ! -e $__fvm_p ]]; then __FV_FM_MVN=1; fi
    fi
    if [[ -n $__FV_FM_MVT || -z $__fvmc_n ]]; then return 0; fi
    __FV_FM_MVT=none __FV_FM_MVL=0
    for __fvm_f in -T -h; do
        tjob.sink || { __FV_FM_MVT=''; return 0; }
        __fvm_p=$RESULT
        if ! { tjob.tool /dev/null mv -n "$__fvm_f" -- "$__fvm_p" "$__fvm_p-x" && [[ -f $__fvm_p-x && ! -e $__fvm_p ]]; }; then continue; fi
        if [ "$__FV_FM_MVT" = none ]; then __FV_FM_MVT=$__fvm_f; fi
        tjob.tool /dev/null mkdir -- "$__fvm_p-d" && tjob.tool /dev/null ln -s -- "${__fvm_p##*/}-d" "$__fvm_p-l" || continue
        if [[ -L $__fvm_p-l && -d $__fvm_p-l ]] && tjob.tool /dev/null mv -f "$__fvm_f" -- "$__fvm_p-x" "$__fvm_p-l" \
            && [[ -f $__fvm_p-l && ! -L $__fvm_p-l && ! -e $__fvm_p-d/${__fvm_p##*/}-x ]]; then __FV_FM_MVT=$__fvm_f __FV_FM_MVL=1; return 0; fi
    done
}

# fv.fm._mvProbe DIR — rc 0: a file made in DIR (`.kfm-mv-PID-K`, exclusively)
# was renamed into the staging folder: the inode it had. rc 1 not, or not
# known. None of it stays
fv.fm._mvProbe() {
    local -
    local __fvm_f __fvm_p __fvm_r=1 RESULT=''
    local -a __fvmw_x=() __fvmw_o=() __fvmw_q=()
    tjob.folder || return 1
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    __fvm_p=$RESULT/p-$__FV_FM_NK __fvm_f=${1%/}/.kfm-mv-$BASHPID-$__FV_FM_NK
    set -C
    if [[ -e $__fvm_f || -L $__fvm_f ]] || ! { : > "$__fvm_f"; } 2>/dev/null; then return 1; fi
    __fvmw_x=("$__fvm_f")
    if fv.fm._cfStat __fvmw_x __fvmw_o && tjob.tool /dev/null mv -n -- "$__fvm_f" "$__fvm_p"; then
        __fvmw_x=("$__fvm_p")
        fv.fm._cfStat __fvmw_x __fvmw_q || :
        __fvm_p=${__fvmw_o[0]-} __fvm_p=${__fvm_p%"${__fvm_p#* * }"}
        if [[ -n $__fvm_p && ${__fvmw_q[0]-} == "$__fvm_p"* ]]; then __fvm_r=0; fi
    fi
    if [[ -f $__fvm_f && ! -L $__fvm_f && ! -s $__fvm_f ]]; then tjob.tool /dev/null rm -f -- "$__fvm_f" || :; fi
    return "$__fvm_r"
}

# fv.fm._mvRoute — 2. above over __fvmc_ok: _rt, and _kp, why the source of
# one that is copied will be kept. rc 1 cancelled
fv.fm._mvRoute() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k __fvm_p __fvm_d __fvm_t __fvm_w __fvm_u __fvm_n=${#__fvmc_it[@]} __fvm_ov=0 __fvm_fo=0 RESULT=''
    local -a __fvmw_x=() __fvmw_o=() __fvm_m=()
    __fvmw_x=("$__fvmc_d.")
    local -A __fvm_dx=() __fvm_pr=()
    if (( ! ${#__fvmc_ok[@]} )); then return 0; fi
    fv.fm._mvFl
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]}
        if [[ -d $__fvm_p && ! -L $__fvm_p ]]; then __fvm_fo=1; fi
        __fvmw_x[__fvm_k + 1]=$__fvm_p
        fv.fm._mvDir "${__fvm_p%/*}"
        if [[ -z ${__fvm_dx[k$REPLY]-} ]]; then __fvm_n=$(( __fvm_n + 1 )) __fvm_dx[k$REPLY]=$__fvm_n __fvmw_x[__fvm_n]=${REPLY%/}/.; fi
    done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    # (an overlay renames no folder of its lower layer: EXDEV, one device or not. The mount table: a bind mount of the same device too)
    if (( __fvm_fo )) && [[ $OSTYPE == linux* && -z ${__fvmc_un-} ]]; then
        if tjob.sink; then
            tjob.tool "$RESULT" stat -f -c %t -- "$__fvmc_d." || :
            { mapfile -t -n 1 __fvm_m < "$RESULT"; } 2>/dev/null || :
            if [[ ${__fvm_m[0]-} == 794c7630 ]]; then __fvm_ov=1; fi
        fi
        __fvm_m=()
        { mapfile -t __fvm_m < "$__FV_FM_MNI"; } 2>/dev/null || :
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvm_w='' __fvm_u=0 __fvmc_kp[__fvm_k]='' __fvm_n=${__fvmw_o[__fvm_k + 1]-}
        __fvmc_si[__fvm_k]=${__fvm_n%"${__fvm_n#* * }"}
        if [[ ${__fvmc_rt[__fvm_k]-} == r ]]; then continue; fi
        __fvmc_rt[__fvm_k]=c
        fv.fm._mvDir "${__fvm_p%/*}"
        __fvm_d=$REPLY __fvm_n=${__fvmw_o[${__fvm_dx[k$REPLY]}]-} __fvm_t=${__fvmw_o[0]-}
        if [[ -z $__fvm_n || -z ${__fvmw_o[__fvm_k + 1]-} ]]; then :
        elif ! [ "${__fvmw_o[__fvm_k + 1]%% *}" = "${__fvm_n%% *}" ]; then __fvm_w='it is a mount point'
        elif [ "${__fvm_n%% *}" = "${__fvm_t%% *}" ]; then
            if [[ -z ${__fvm_pr[k$__fvm_d]-} ]]; then
                __fvm_pr[k$__fvm_d]=c
                if [[ $OSTYPE == cygwin* || $OSTYPE == msys* || $__fvm_d -ef $__fvmc_t ]]; then __fvm_pr[k$__fvm_d]=s
                elif fv.fm._mvProbe "$__fvm_d"; then __fvm_pr[k$__fvm_d]=s __fvmc_in[k$__fvm_d]=1
                elif tjob.isCancelled; then return 1; fi
            fi
            __fvmc_rt[__fvm_k]=${__fvm_pr[k$__fvm_d]}
            # (a new name that is a link now: `mv FILE LINK` may go through it, the copy's `mv S/LINK ./` does not)
            __fvm_n=$__fvmc_d${__fvmc_nm[__fvm_k]}
            if [[ -L $__fvm_n && $__FV_FM_MVL != 1 ]] && ! [ "${__fvmc_nm[__fvm_k]}" = "${__fvm_p##*/}" ]; then __fvmc_rt[__fvm_k]=c; fi
            # (entries of its own name in it, one in the other: fv.fm._mvNew)
            __fvm_n=''
            if [[ -n $__fvmc_n && ! -L $__fvm_p ]]; then
                while [[ ${#__fvm_n} -lt 4096 && ( -e $__fvm_p$__fvm_n/${__fvm_p##*/} || -L $__fvm_p$__fvm_n/${__fvm_p##*/} ) ]]; do __fvm_n+=/${__fvm_p##*/}; done
            fi
            __fvmc_ch[__fvm_k]=$__fvm_n
        fi
        # (out of a plugin: the folder was made here and just now, so none of that)
        if [[ -d $__fvm_p && ! -L $__fvm_p && -z ${__fvmc_un-} ]]; then
            # (not known here (_u; busybox: the scan gives no devices, the mount table tells): a copy's fv.fm._mvBase looks)
            if [[ -z $__fvm_w ]]; then
                if fv.fm._mvMnt "$__fvm_p" || [[ ${__fvmc_jx[__fvm_k]:-0} != 0 ]]; then __fvm_w='it holds a mount point'
                elif [[ -z ${__fvmc_jx[__fvm_k]-} ]] && (( ! ${#__fvm_m[@]} )); then __fvm_u=1; fi
            fi
            if (( __fvm_ov )) || { [[ ${__fvmc_mg[__fvm_k]-} == merge ]] && { (( __fvm_u )) || [[ -n $__fvm_w ]]; }; }; then __fvmc_rt[__fvm_k]=c; fi
        fi
        # (a folder that is renamed takes what is mounted in it along)
        if [ "${__fvmc_rt[__fvm_k]}" = c ]; then __fvmc_kp[__fvm_k]=$__fvm_w; fi
    done
}

# fv.fm._mvMnt DIR — in fv.fm._mvRoute: rc 0: the mount table (_m, Linux) has
# a mount point at DIR or below it
fv.fm._mvMnt() {
    local __fvm_l __fvm_x RESULT
    if (( ! ${#__fvm_m[@]} )); then return 1; fi
    tpath.getPhysicalPath "$1" >/dev/null || return 0
    for __fvm_l in "${__fvm_m[@]}"; do
        __fvm_x=${__fvm_l#* * * * } __fvm_x=${__fvm_x%% *}
        if [[ $__fvm_x == *\\* ]]; then printf -v __fvm_x '%b' "${__fvm_x//\\/\\0}"; fi
        if [[ $__fvm_x/ == "$RESULT"/* ]]; then return 0; fi
    done
    return 1
}

# fv.fm._mvAdd n|f D FILE SRC DEST ./NAME… — a batch of the finish: the
# entries NAME of the source folder SRC into the folder D of T by `mv -n|-f`; DEST `./`, or
# `./NEW` with one NAME. FILE as fv.fm._cfB's BLF. REPLY = its number; rc 1, REPLY '': refused
fv.fm._mvAdd() {
    local __fvm_rt __fvm_rl RESULT=''
    local -a __fvm_a=()
    __fvm_a=(mv "-$1")
    if [ "$__FV_FM_MVN" = 1 ]; then __fvm_a+=(--no-copy); fi
    if [[ $__FV_FM_MVT == -* ]] && ! [ "$5" = ./ ]; then __fvm_a+=("$__FV_FM_MVT"); fi
    fv.fm._mvRoot "$4"
    REPLY=''
    tjob.add -w 0 -c "$__fvmc_t" "$__fvmc_fd" -k -P fv.fm._jmsrc -p fv.fm._jmsrd -q fv.fm._jcdin -- "${__fvm_a[@]}" -- "${@:6}" "$5" || return 1
    REPLY=$RESULT
    __FV_FM_BTF[REPLY]=$2 __FV_FM_BLF[REPLY]=$3 __FV_FM_BSH[REPLY]=$__fvm_rt __FV_FM_BSF[REPLY]=$__fvm_rl
}

# fv.fm._jmsrc B — the -P of a move's batch B (tjob.add), in its process, all fds
# still open: into its source folder (BSH, BSF), from the folder its fd holds (__fvmc_sh,
# the move's own local: the process has it from the function that runs the job), no link
# on the way (fv.fm._jup). rc 1 refused, a batch without a source folder too
fv.fm._jmsrc() {
    local __fvm_u=. __fvm_h RESULT=''
    local __fvm_l=${__FV_FM_BSF[$1]-} __fvm_d=${__FV_FM_BSH[$1]-}
    __fvm_h=${__fvmc_sh[k$__fvm_d]-}
    if [[ -n $__fvm_h ]] && { cd -P -- "$__fvm_d" && tjob.isHere "$__fvm_h" && { [[ -z $__fvm_l ]] || cd -P -- "./$__fvm_l"; }; } 2>/dev/null \
        && fv.fm._jup "$__fvm_l" && tjob.heldAt "$__fvm_h" && [[ $__fvm_u -ef $RESULT ]]; then return 0; fi
    printf '%s\n' 'kfm: the source folder is no longer the one it was: nothing run'
    return 1
}

# fv.fm._jmsrd B ARGV — the -p of a move's batch B (tjob.add), after its
# fv.fm._jmsrc and the fds' end. mv: BSP = the source
# folder as its operands are to name it once the process is in T: an fd of it
# (Linux: that folder whatever becomes of its path), else its physical path.
# rmdir: an operand that is or goes through a link left out. rm: each file must still
# be the one of _sd (fv.fm._cfCmd's line, read here): else left out; on
# the Windows runtimes, where `./NAME` goes by the folder's path, its files are held
# open first (as the runner's, tjob.add -c), those that cannot be go first; and its placed copy
# (_tp, BTF) must still be there. rc 1: nothing left
fv.fm._jmsrd() {
    local __fvm_h='' __fvm_o=0 __fvm_x __fvm_c __fvm_n RESULT=''
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_ia=$2
    local -a __fvm_op=() __fvm_hd=() __fvm_ls=() __fvm_cc=()
    if [ "${__fvm_ia[0]}" = mv ]; then
        __FV_FM_BSP=${PWD%/}/
        if [[ $OSTYPE == linux* ]] && { exec {__fvm_h}<.; } 2>/dev/null && tjob.heldRef "$__fvm_h" && [[ $RESULT/. -ef . ]]; then __FV_FM_BSP=$RESULT/; fi
        return 0
    fi
    while ! [ "${__fvm_ia[__fvm_o++]}" = -- ]; do :; done
    for __fvm_x in "${__fvm_ia[@]:__fvm_o}"; do
        if [ "${__fvm_ia[0]}" = rmdir ]; then
            __fvm_c=$__fvm_x
            while [[ $__fvm_c == ./* ]] && ! [[ -L $__fvm_c ]]; do __fvm_c=${__fvm_c%/*}; done
            if [ "$__fvm_c" = . ] && [[ -d $__fvm_x ]]; then __fvm_op+=("$__fvm_x"); fi
        elif [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ -f $__fvm_x && ! -L $__fvm_x ]] && { exec {__fvm_h}<"$__fvm_x"; } 2>/dev/null; then __fvm_hd+=("$__fvm_x")
        else __fvm_op+=("$__fvm_x"); fi
    done
    if [ "${__fvm_ia[0]}" = rm ]; then
        __fvm_op+=(${__fvm_hd[@]+"${__fvm_hd[@]}"})
        # (held: the path still leads here)
        __fvm_c=$PWD
        if ! { cd -P .; } 2>/dev/null || ! [ "$PWD" = "$__fvm_c" ]; then return 1; fi
        for __fvm_n in 1 2; do
            if (( ! ${#__fvm_op[@]} )) || ! fv.fm._cfCmd "${__fvm_op[@]}"; then return 1; fi
            __fvm_ls=()
            { env LC_ALL=C "${__fvm_cc[@]}" > "${__FV_FM_BLF[$1]}" && mapfile -t __fvm_ls < "${__FV_FM_BLF[$1]}"; } 2>/dev/null || :
            if (( ${#__fvm_ls[@]} == ${#__fvm_op[@]} )); then break; fi
            # (one went meanwhile: once more without it)
            if (( __fvm_n == 2 )); then return 1; fi
            for __fvm_x in "${!__fvm_op[@]}"; do if ! [[ -e ${__fvm_op[__fvm_x]} || -L ${__fvm_op[__fvm_x]} ]]; then unset "__fvm_op[$__fvm_x]"; fi; done
            __fvm_op=(${__fvm_op[@]+"${__fvm_op[@]}"})
        done
        __fvm_c=${__FV_FM_BSH[$1]%/}/${__FV_FM_BSF[$1]:+${__FV_FM_BSF[$1]}/}
        for __fvm_x in "${!__fvm_ls[@]}"; do
            __fvm_h=${__fvm_op[__fvm_x]#./}
            __fvm_n=${__fvmc_sd[k$__fvm_c$__fvm_h]-} __fvm_h=${__fvmw_tp[k$__fvm_c$__fvm_h]-${__FV_FM_BTF[$1]:+${__FV_FM_BTF[$1]}/$__fvm_h}}
            # (fv.fm._plGone: in an archive)
            __fvm_h=${__fvmw_ar:-$__fvm_h}
            if [[ -n $__fvm_n && -n $__fvm_h ]] && fv.fm._cfIs "$__fvm_h" 1 && { [ "$__fvm_n" = "${__fvm_ls[__fvm_x]}" ] || [ "$__fvm_n" = "${__fvm_ls[__fvm_x]%%'|'*}|" ]; } && fv.fm._cfIs "${__fvm_op[__fvm_x]}" 1; then continue; fi
            unset "__fvm_op[$__fvm_x]"
        done
    fi
    if (( ! ${#__fvm_op[@]} )); then return 1; fi
    __fvm_ia=("${__fvm_ia[@]:0:__fvm_o}" "${__fvm_op[@]}")
}

# fv.fm._mvNew K FROM — item K was just renamed from FROM to its new name in T:
# rc 0 the entry there is it: device and inode of before. Not known, or not seen to
# outlast a rename here (_in: fv.fm._mvProbe; they may be the path's: the Windows
# runtimes, some network mounts): no NEW/FROM is there, below which FROM's own FROM/FROM…
# (_ch) would be. Else a folder that came there took it in, or it is another's: listed so
fv.fm._mvNew() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_n=${__fvmc_nm[$1]} __fvm_s=${__fvmc_si[$1]-} __fvm_c='' __fvm_v=0
    local -a __fvmw_x=() __fvmw_o=()
    __fvmw_x=("$__fvmc_d$__fvm_n" "$__fvmc_d$__fvm_n/$2")
    fv.fm._cfStat __fvmw_x __fvmw_o || :
    if [[ -n $__fvm_s && ${__fvmw_o[0]-} == "$__fvm_s"* ]]; then return 0; fi
    fv.fm._mvDir "${__fvmc_it[$1]%/*}"
    if [[ -n $__fvm_s && -n ${__fvmc_in[k$REPLY]-} ]]; then __fvm_v=1; fi
    if [ "$2" = "${__fvmc_it[$1]##*/}" ]; then __fvm_c=${__fvmc_ch[$1]-}; fi
    if [[ -e ${__fvmw_x[1]}$__fvm_c || -L ${__fvmw_x[1]}$__fvm_c ]] && ! [[ $__fvm_v == 1 && -n ${__fvmw_o[1]-} && ${__fvmw_o[1]} != "$__fvm_s"* ]]; then
        fv.fm._nmid "$__fvm_n/$2" 100
        __fvmc_bad[$1]="a folder of the new name came meanwhile, it went into that: it is $REPLY in the target now"
    elif [[ $__fvm_v == 0 || -z ${__fvmw_o[0]-} ]]; then return 0
    elif [[ -n ${__fvmc_un-} ]]; then __fvmc_bad[$1]='copied, but what has the new name now is another file: look for it'
    else __fvmc_bad[$1]='renamed, but what has the new name now is another file: look for it'; fi
    __fvmc_pl[$1]=2
    return 1
}

# fv.fm._mvRen K — 4.: item K's new spelling, by a name of kfm's between. Cut or
# refused between the two: put back (never where that name is taken by then), or
# listed with the name it has. rc 1 cancelled
fv.fm._mvRen() {
    local __fvm_o=${__fvmc_it[$1]##*/} __fvm_n=${__fvmc_nm[$1]} __fvm_t __fvm_x __fvm_r=0
    local -a __fvm_a=()
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    __fvm_t=.kfm-ren-$BASHPID-$__FV_FM_NK
    __fvmc_bad[$1]='could not be renamed'
    if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]]; then return 0; fi
    fv.fm._mvAdd n '' '' "${__fvmc_it[$1]%/*}" "./$__fvm_t" "./$__fvm_o" || :
    fv.fm.jobRun || __fvm_r=1
    if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]]; then
        if (( ! __fvm_r )); then
            fv.fm._mvAdd n '' '' "${__fvmc_it[$1]%/*}" "./$__fvm_n" "./$__fvm_t" || :
            fv.fm.jobRun || __fvm_r=1
        fi
        if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]] && fv.fm._cpHere && ! [[ -e $__fvmc_d$__fvm_o || -L $__fvmc_d$__fvm_o ]]; then
            __fvm_a=(mv -n)
            if [[ $__FV_FM_MVT == -* ]]; then __fvm_a+=("$__FV_FM_MVT"); fi
            tjob.tool /dev/null "${__fvm_a[@]}" -- "$__fvmc_d$__fvm_t" "$__fvmc_d$__fvm_o" || :
        fi
    fi
    __fvm_x=''
    if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]]; then __fvm_x="its name is $__fvm_t now"
    elif [[ -e $__fvmc_d$__fvm_o/$__fvm_t || -L $__fvmc_d$__fvm_o/$__fvm_t ]]; then __fvm_x="a folder of the old name came meanwhile, it is $__fvm_t in that now"
    elif ! fv.fm._cpHere; then __fvm_x="its folder moved meanwhile; look there for it, by its old name, the new one or $__fvm_t"
    else
        # (only rc 1 says that the old name is gone)
        local RESULT __fvm_h=0
        tdirectory.hasEntry "$__fvmc_d$__fvm_o" || __fvm_h=$?
        if (( __fvm_h == 1 )); then
            if [[ -e $__fvmc_d$__fvm_n || -L $__fvmc_d$__fvm_n ]]; then
                if fv.fm._mvNew "$1" "$__fvm_t"; then __fvmc_pl[$1]=1 __fvmc_bad[$1]=''; fi
                return "$__fvm_r"
            fi
            __fvm_x="it is not there any more; its name may be $__fvm_t"
        fi
    fi
    if [[ -n $__fvm_x ]]; then __fvmc_pl[$1]=2 __fvmc_bad[$1]="could not be renamed: $__fvm_x"; fi
    return "$__fvm_r"
}

# fv.fm._mvBoth I P — for fv.fm._cfV: rc 0: plan number I is in its source folder
# and in T, and that may be an mv that copied, cut short (no --no-copy here):
# its batch failed, and what T has came during it, or is not the file asked about
fv.fm._mvBoth() {
    local __fvm_b=${__fvmw_bb[$1]-} __fvm_l
    if [[ ${__fvmc_rt[${__fvmc_yk[$1]}]-} != s || $__FV_FM_MVN == 1 || -z $__fvm_b ]] || [[ ${TJOB_STATUS[__fvm_b]-0} == 0 || ${TJOB_STATUS[__fvm_b]} == 125 ]]; then return 1; fi
    if [ "${__fvmc_yt[$1]}" = n ]; then return 0; fi
    __fvm_l=${__fvmw_rd[$1]-}
    ! [[ -n $__fvm_l && ( ${__fvmc_id[k$2]} == "$__fvm_l" || ${__fvmc_id[k$2]} == "${__fvm_l%%'|'*}|" ) ]]
}

# fv.fm._mvSay I — REPLY and what the batch of plan number I said about it
fv.fm._mvSay() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_w=$REPLY __fvm_b=${__fvmw_bb[$1]-x} __fvm_n __fvm_j
    fv.fm._cfSrc "${__fvmc_yk[$1]}" '' "${__fvmc_yr[$1]}"
    __fvm_n=${REPLY##*/} REPLY=$__fvm_w
    __fvm_n=${__fvm_n//[[:cntrl:]]/?}
    for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do
        if [ "${TJOB_LINES_BATCH[__fvm_j]}" = "$__fvm_b" ] && [[ ${TJOB_LINES[__fvm_j]} == 'kfm: '* || ${TJOB_LINES[__fvm_j]} == */"$__fvm_n"[\'\ :]* ]]; then REPLY+=": ${TJOB_LINES[__fvm_j]##*': '}"; return 0; fi
    done
}

# fv.fm._mvBase — 5.: before cp, the c items' manifest (fmmv_am) and the identity
# line of every entry (_sd), of the folders for fv.fm._mvFold too (_dp, _dk their
# item; _pd[k DIR] the source folder DIR's own). An entry of another device
# than its item: a mount point is in it. A file with more names here than one:
# its ctime left out (each name removed changes it). rc 1 cancelled
fv.fm._mvBase() {
    local __fvm_k __fvm_r=0 __fvmw_i=0 __fvmw_ph=0 RESULT=''
    local -a __fvmw_x=() __fvmw_o=() __fvmw_dv=()
    local -A __fvmw_in=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} == c && -z ${__fvmc_kp[__fvm_k]-} ]]; then __fvmc_mk+=("$__fvm_k") fmmv_a+=("${__fvmc_it[__fvm_k]}"); fi
    done
    if (( ! ${#fmmv_a[@]} )); then return 0; fi
    ttreecmp.read fmmv_a fmmv_am || __fvm_r=$?
    if (( __fvm_r == 1 )); then return 1; fi
    if (( __fvm_r )); then
        for __fvm_k in "${__fvmc_mk[@]}"; do __fvmc_kp[__fvm_k]='what it holds could not be listed'; done
        __fvmc_mk=()
        return 0
    fi
    for __fvm_k in "${__fvmc_mk[@]}"; do fv.fm._mvDir "${__fvmc_it[__fvm_k]%/*}"; __fvmc_pd[k$REPLY]=''; done
    tjob.work fv.fm._mvBw || return 1
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvm_k=${__fvm_k:1}; __fvmw_x+=("${__fvm_k%/}/."); done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    __fvm_r=${#fmmv_am_i[@]}
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvmc_pd[$__fvm_k]=${__fvmw_o[__fvm_r]-} __fvm_r=$(( __fvm_r + 1 )); done
    __fvmw_i=0 __fvmw_ph=1
    tjob.work fv.fm._mvBw
}

# fv.fm._mvFold — 5.: before the first rm, no file touched yet: the folders of
# the c items still to go (_ix) read again, all of them. One that is not what
# it was before cp (another in its place, something added to it, taken out of
# it): the item stays whole (_kp). Of the folder the items are in only a move of itself tells
# (its ctime without its mtime): others work in it. rc 1 cancelled
fv.fm._mvFold() {
    local __fvm_k __fvmw_i=0 __fvm_n=${#__fvmc_dp[@]}
    local -a __fvmw_x=() __fvmw_o=()
    __fvmw_x=(${__fvmc_dp[@]+"${__fvmc_dp[@]}"})
    local -A __fvmw_bd=()
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvm_k=${__fvm_k:1}; __fvmw_x+=("${__fvm_k%/}/."); done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    for __fvm_k in "${!__fvmc_pd[@]}"; do fv.fm._mvSame "${__fvmc_pd[$__fvm_k]}" "${__fvmw_o[__fvm_n]-}" || __fvmw_bd[$__fvm_k]=1; __fvm_n=$(( __fvm_n + 1 )); done
    tjob.work fv.fm._mvFw || return 1
    for __fvm_k in "${__fvm_ix[@]}"; do
        __fvm_n=${__fvmc_mk[__fvm_k]}
        fv.fm._mvDir "${__fvmc_it[__fvm_n]%/*}"
        if [[ -n ${__fvmw_bd[i$__fvm_n]-}${__fvmw_bd[k$REPLY]-} ]]; then __fvmc_kp[__fvm_n]='it changed during the move' fmmv_am_x[__fvm_k]=error; fi
    done
}

# fv.fm._mvSame OLD NEW — two lines of a source folder: rc 1 another folder, or
# this one was moved (away and back)
fv.fm._mvSame() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    if [ "$1" = "$2" ]; then return 0; fi
    if [[ -z $1 || -z $2 ]] || ! [ "${1%"${1#* * }"}" = "${2%"${2#* * }"}" ]; then return 1; fi
    ! [ "${1%%'|'*}" = "${2%%'|'*}" ]
}

# fv.fm._mvFw — fv.fm._mvFold's work (tjob.work's contract), 256 a call
fv.fm._mvFw() {
    local __fvm_q=0
    for (( ; __fvmw_i < ${#__fvmc_dp[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        if ! [ "${__fvmc_sd[k${__fvmc_dp[__fvmw_i]}]-}" = "${__fvmw_o[__fvmw_i]-}" ]; then __fvmw_bd[i${__fvmc_dk[__fvmw_i]}]=1; fi
    done
    (( __fvmw_i < ${#__fvmc_dp[@]} ))
}

# fv.fm._mvBw — fv.fm._mvBase's work (tjob.work's contract), 256 a call
fv.fm._mvBw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_p __fvm_l __fvm_n __fvm_k
    tjob.progress "$__fvmw_i" "${#fmmv_am_i[@]}"
    for (( ; __fvmw_i < ${#fmmv_am_i[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        if (( __fvmw_ph )); then
            __fvm_p=${__fvmw_x[__fvmw_i]-} __fvm_l=${__fvmw_o[__fvmw_i]-}
            __fvm_n=${fmmv_am_i[__fvmw_i]}
            __fvm_k=${__fvmc_mk[__fvm_n]}
            if [[ -z $__fvm_l ]]; then
                __fvmc_kp[__fvm_k]='kfm cannot tell its files from others here'
                if [ "${fmmv_am_k[__fvmw_i]}" = d ]; then __fvmc_kp[__fvm_k]='kfm cannot tell whether it holds a mount point'; fi
                continue
            fi
            if [[ -z ${__fvmw_dv[__fvm_n]-} ]]; then __fvmw_dv[__fvm_n]=${__fvm_l%% *}; fi
            if ! [ "${__fvmw_dv[__fvm_n]}" = "${__fvm_l%% *}" ]; then __fvmc_kp[__fvm_k]='it holds a mount point'; fi
            if [ "${fmmv_am_k[__fvmw_i]}" = d ]; then __fvmc_sd[k$__fvm_p]=$__fvm_l __fvmc_dp+=("$__fvm_p") __fvmc_dk+=("$__fvm_k"); continue; fi
            __fvm_n=${__fvm_l%"${__fvm_l#* * }"}
            if [[ -n ${__fvmw_in[$__fvm_n]-} ]]; then
                __fvm_l=${__fvm_l%%'|'*}'|'
                __fvmc_sd[${__fvmw_in[$__fvm_n]}]=$__fvm_l
            else __fvmw_in[$__fvm_n]=k$__fvm_p; fi
            __fvmc_sd[k$__fvm_p]=$__fvm_l
            continue
        fi
        __fvm_n=${fmmv_am_i[__fvmw_i]}
        __fvm_p=${fmmv_am_r[__fvm_n]}${fmmv_am_p[__fvmw_i]:+/${fmmv_am_p[__fvmw_i]}}
        __fvmw_x[__fvmw_i]=$__fvm_p
        if [ "${fmmv_am_k[__fvmw_i]}" = d ] && ! [[ -w $__fvm_p && -x $__fvm_p ]]; then __fvmc_kp[__fvmc_mk[__fvm_n]]='a folder in it is not writable'; fi
    done
    (( __fvmw_i < ${#fmmv_am_i[@]} ))
}

# fv.fm._mvDel CANCELLED — 5.: after the finish: the sources of the c items
# deleted, or why not into _kp. rc 1 cancelled
fv.fm._mvDel() {
    local __fvm_k __fvm_j __fvm_r=0 __fvm_w __fvm_g='' __fvmw_i=0 __fvmw_ph=0 __fvmw_g=0 RESULT=''
    local -a __fvm_ix=() fmmv_b=() fmmv_p_i=() fmmv_p_p=() __fvmw_go=() __fvmw_gl=() __fvmw_dl=() \
        fmmv_bm_r=() fmmv_bm_x=() fmmv_bm_i=() fmmv_bm_p=() fmmv_bm_k=() fmmv_bm_z=()
    local -A __fvmw_gr=() __fvmw_tp=()
    if (( $1 )); then __fvm_g=cancelled; elif ! fv.fm._cpHere; then __fvm_g='the target folder moved during the move'; fi
    for __fvm_j in ${__fvmc_mk[@]+"${!__fvmc_mk[@]}"}; do
        __fvm_k=${__fvmc_mk[__fvm_j]}
        __fvm_w=${__fvmc_kp[__fvm_k]-}
        if ! [ "${__fvmc_pl[__fvm_k]-}" = 1 ]; then __fvm_w='it was not placed'
        elif [[ -n ${__fvmc_xn[__fvm_k]-}${__fvmc_xu[__fvm_k]-} ]]; then __fvm_w='not everything in it was copied'
        elif [[ -n ${__fvmc_sk[__fvm_k]-} ]]; then __fvm_w='something in it was skipped'
        elif [[ -n $__fvm_g ]]; then __fvm_w=$__fvm_g
        elif [[ -z $__fvm_w ]] && ! fv.fm._mvCpOk "${__fvmc_b[__fvm_k]-}"; then __fvm_w='cp reported a problem with it, or with one copied along'; fi
        __fvmw_tp[k${__fvmc_it[__fvm_k]}]=$__fvmc_d${__fvmc_nm[__fvm_k]}
        fmmv_b+=("$__fvmc_d${__fvmc_nm[__fvm_k]}") fmmv_p_i+=("$__fvm_j") fmmv_p_p+=(.)
        if [[ -n $__fvm_w ]]; then __fvmc_kp[__fvm_k]=$__fvm_w fmmv_am_x[__fvm_j]=error
        else __fvm_ix+=("$__fvm_j") __fvmc_kp[__fvm_k]='its copy could not be checked'; fi
    done
    if (( ${#__fvm_ix[@]} )); then
        fv.fm._jbsay "Deleting the source$__FV_FM_DOTS"
        ttreecmp.read fmmv_b fmmv_bm || __fvm_r=$?
        if (( ! __fvm_r )); then fv.fm._mvFold || __fvm_r=1; fi
        if (( ! __fvm_r )); then ttreecmp.compare -a -1 fmmv_am fmmv_bm fmmv_p || __fvm_r=$?; fi
        if (( ! __fvm_r )); then
            for __fvm_j in "${__fvm_ix[@]}"; do if [[ -n ${TTREECMP_VERDICT[__fvm_j]-} && ${__fvmc_kp[__fvmc_mk[__fvm_j]]} == 'its copy'* ]]; then ttreecmp.why "$__fvm_j" || :; __fvmc_kp[__fvmc_mk[__fvm_j]]=$RESULT; fi; done
            __fvmw_dl=(${TTREECMP_FOLDERS[@]+"${TTREECMP_FOLDERS[@]}"})
            { tjob.work fv.fm._mvDw && fv.fm._mvRmd; } || __fvm_r=1
            # (what the source folder holds now decides)
            for __fvm_j in "${__fvm_ix[@]}"; do
                if [[ -n ${TTREECMP_VERDICT[__fvm_j]-} ]]; then continue; fi
                __fvm_k=${__fvmc_mk[__fvm_j]} __fvm_w=''
                if fv.fm._cfIs "${__fvmc_it[__fvm_k]}"; then
                    __fvm_w='it changed during the move, or could not be deleted'
                    if [[ -d ${__fvmc_it[__fvm_k]} && ! -L ${__fvmc_it[__fvm_k]} ]]; then __fvm_w='copied; a part of the source is left: it changed or came during the move, or could not be deleted'; fi
                    if (( __fvm_r )); then __fvm_w='copied whole; the source may be deleted in part (cancelled)'; fi
                fi
                __fvmc_kp[__fvm_k]=$__fvm_w
            done
        fi
        if (( __fvm_r == 1 )); then
            for __fvm_j in "${__fvm_ix[@]}"; do if [ "${__fvmc_kp[__fvmc_mk[__fvm_j]]}" = 'its copy could not be checked' ]; then __fvmc_kp[__fvmc_mk[__fvm_j]]=cancelled; fi; done
        fi
    fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} == c && -n ${__fvmc_kp[__fvm_k]-} && ${__fvmc_kp[__fvm_k]} != copied* ]]; then __fvmc_kp[__fvm_k]='copied;'" source kept: ${__fvmc_kp[__fvm_k]}"; fi
    done
    (( __fvm_r != 1 ))
}

# fv.fm._mvCpOk B — rc 0: cp's batch B found no fault but links made since
# (_tl), or bash lost its status and it said nothing (the compare saw both whole). B '', a
# batch that was refused: rc 1
fv.fm._mvCpOk() {
    if [[ -z $1 ]]; then return 1; fi
    local __fvm_j __fvm_n=0 __fvm_s=${TJOB_STATUS[$1]-} RESULT=''
    if [ "$__fvm_s" = 0 ]; then return 0; fi
    tjob.get lost
    if (( RESULT )) || [[ $__fvm_s != 1 && $__fvm_s != 254 ]]; then return 1; fi
    for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do
        if ! [ "${TJOB_LINES_BATCH[__fvm_j]}" = "$1" ]; then continue; fi
        if [[ -z ${__fvmc_tl[k$__fvm_j]+x} ]]; then return 1; fi
        __fvm_n=1
    done
    (( __fvm_n )) || [ "$__fvm_s" = 254 ]
}

# fv.fm._mvDw — fv.fm._mvDel's work (tjob.work's contract): the verified
# files (TTREECMP_FILES) by folder, 256 a call, then a batch of `rm` a call
fv.fm._mvDw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_g __fvm_p __fvm_o __fvm_z=0 __fvm_rt __fvm_rl __fvm_b __fvm_f RESULT='' IFS=' '
    local -a __fvm_a=()
    if (( ! __fvmw_ph )); then
        for (( ; __fvmw_i < ${#TTREECMP_FILES[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
            __fvm_g=k${TTREECMP_FILES[__fvmw_i]%/*}
            if [[ -z ${__fvmw_gr[$__fvm_g]+x} ]]; then __fvmw_go+=("$__fvm_g"); fi
            __fvmw_gr[$__fvm_g]+=" $__fvmw_i"
        done
        if (( __fvmw_i >= ${#TTREECMP_FILES[@]} )); then __fvmw_ph=1 __fvmw_i=0; fi
        return 0
    fi
    if (( __fvmw_i >= ${#__fvmw_go[@]} )); then return 1; fi
    __fvm_g=${__fvmw_go[__fvmw_i]}
    __fvm_o=${__fvm_g:1}
    if (( ! ${#__fvmw_gl[@]} )); then __fvmw_gl=(${__fvmw_gr[$__fvm_g]}) __fvmw_g=0; fi
    for (( ; __fvmw_g < ${#__fvmw_gl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_g++ )); do
        __fvm_p=./${TTREECMP_FILES[__fvmw_gl[__fvmw_g]]##*/}
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} && __fvm_z > __FV_FM_BMB )); then break; fi
        __fvm_a+=("$__fvm_p")
    done
    if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_gl=(); fi
    # (no file for the identities: nothing more is deleted)
    tjob.sink || return 1
    __fvm_f=$RESULT
    # (where the copies of what is in this folder are)
    __fvm_p=${__fvm_g:1} __fvm_g=''
    while [[ -z ${__fvmw_tp[k$__fvm_p]-} && $__fvm_p == */* ]]; do __fvm_g=/${__fvm_p##*/}$__fvm_g __fvm_p=${__fvm_p%/*}; done
    __fvm_p=${__fvmw_tp[k$__fvm_p]-}
    fv.fm._mvRoot "$__fvm_o"
    tjob.add -w 0 -P fv.fm._jmsrc -p fv.fm._jmsrd -- rm -f -- "${__fvm_a[@]}" || return 1
    __fvm_b=$RESULT
    __FV_FM_BTF[__fvm_b]=${__fvm_p:+$__fvm_p$__fvm_g} __FV_FM_BLF[__fvm_b]=$__fvm_f __FV_FM_BSH[__fvm_b]=$__fvm_rt __FV_FM_BSF[__fvm_b]=$__fvm_rl
}

# fv.fm._mvRmd — the source folders of the caller's __fvmw_dl (the deepest first)
# removed where they are empty: `rmdir -- ./REL…` in the held source folder.
# rc 1 cancelled
fv.fm._mvRmd() {
    local __fvmw_i=0
    tjob.work fv.fm._mvRw
}

# fv.fm._mvRw — fv.fm._mvRmd's work (tjob.work's contract): a batch a call
fv.fm._mvRw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_rt __fvm_rl __fvm_s='' __fvm_z=0 __fvm_p __fvm_b RESULT=''
    local -a __fvm_a=()
    for (( ; __fvmw_i < ${#__fvmw_dl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_i++ )); do
        __fvm_p=${__fvmw_dl[__fvmw_i]}
        fv.fm._mvRoot "${__fvm_p%/*}"
        __fvm_p=./${__fvm_rl:+$__fvm_rl/}${__fvm_p##*/}
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} )) && { (( __fvm_z > __FV_FM_BMB )) || ! [ "$__fvm_rt" = "$__fvm_s" ]; }; then break; fi
        __fvm_s=$__fvm_rt __fvm_a+=("$__fvm_p")
    done
    if (( ! ${#__fvm_a[@]} )); then return 1; fi
    tjob.add -w 0 -P fv.fm._jmsrc -p fv.fm._jmsrd -- rmdir -- "${__fvm_a[@]}" || return 1
    __fvm_b=$RESULT
    __FV_FM_BSH[__fvm_b]=$__fvm_s __FV_FM_BSF[__fvm_b]=''
    (( __fvmw_i < ${#__fvmw_dl[@]} ))
}
