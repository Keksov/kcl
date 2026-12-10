#!/usr/bin/env bash
# ReadLocale — static check of kcl's unit files for `read` calls that bash's
# UTF-8 `read` bugs can hit (the read audit, kcl docs/dev/archive/read-audit, R3;
# README §1.6 "reads of arbitrary text run in the C locale"):
#   bug 1  bash 5.1 / 5.2: a lone UTF-8 lead byte and the delimiter after it
#          are taken as one character, so the line runs on into the next
#          (a `read` whose delimiter is LF or another printable byte); the
#          last line too: rc 1 and the LF kept in the value when IFS holds
#          no LF (here-strings; kbool docs/dev/read-audit-core §1.3);
#   bug 2  every bash: a timed read that times out inside a multibyte
#          character loses the bytes after its first.
#
# A `read` passes when one of these holds:
#   P  an `LC_ALL=C` prefix on the read itself;
#   L  its function sets `local ... LC_ALL=C` on an earlier line (also
#      behind the readonly guard `if [[ ${LC_ALL[@]@a} != *r* ]];
#      then local LC_ALL=C; fi`, RA-1: a readonly LC_ALL cannot be pinned;
#      and in the L-2 guard's `elif [[ ... ]]; then local LC_ALL=C`,
#      whose other branch runs the function again with LC_ALL=C);
#   N  it is untimed (no `-t`, no array-expanded options) and reads with
#      `-d ''` or `-N` (neither is hit by bug 1, R0);
#   Z  a `read -t 0` probe (it reads nothing);
#   R  it is the first line of an `if [[ ${LC_ALL[@]@a} == *r* ]]; then`
#      branch (RA-1: only a readonly LC_ALL takes it, and the C locale
#      cannot be had there; the other branch is checked as any read);
#   A  its function is on the ALLOW list below, with the reason.
# mapfile / readarray are never hit (R0) and are not checked.
#
# Scanned: kcl/<unit>/*.sh (not tests/, examples/, docs/, bench/, bench.sh,
# experimental/). Comment lines and kklass `property X read Y` lines are
# skipped. An ALLOW entry that no longer matches a flagged read fails too,
# so the list stays honest. The read pattern is checked against sample lines
# it must and must not match.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "ReadLocale" "$SCRIPT_DIR" "$@"

ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# "FILE FUNCTION" -> the reason the reads there are safe without the C
# locale (from the audit's R1 table, docs/dev/archive/read-audit/R1_TABLE.md)
declare -A ALLOW=(
    ['fv.dlg/fv.dlg.sh fv.dlg._bufOn']="fvdlg's own one-line temp file (an ASCII mode word)"
    ['fv.dlg/fv.dlg.sh fv.dlg._fit']="IFS word split of one dialog line from a here-string: bug 1 is about the delimiter, not IFS splits, and the here-string's own LF is not hit (R0)"
    ['fv.dlg/fv.dlg.sh fv.dlg._parse']="the widget kind string of fvdlg's own table (ASCII words)"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._cons']="/proc/self/ctty, a device path"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._getc']="every route comes through fv.keyboard._parse from getKeyEvent, pollKeyEvent or decode, each with local LC_ALL=C (or, for a caller locale bash cannot restore, LC_ALL=C set by fv.keyboard._lc before the entry point runs again: L-2)"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._paste']="reached only from _csi <- _parse, under the entry points' local LC_ALL=C"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._pspl']="reached only from _paste, under the entry points' local LC_ALL=C"
    ['fv.video/fv.video.sh fv.video._alive']="/proc/PID/stat (numbers)"
    ['fv.video/fv.video.sh fv.video._ppid']="/proc/PID/ppid and /proc/PID/stat (numbers)"
    ['fv.video/fv.video.sh fv.video._rwait']="a delay: the bytes read are dropped, only rc and emptiness are used"
    ['fv.video/fv.video.sh fv.video._rkill']="/proc/PID/winpid (a number)"
    ['fv.video/fv.video.sh fv.video._wdstop']="/proc/PID/winpid (a number)"
    ['math/math.sh math._fe']="the awk engine's answers, numbers or ERR (awk runs under LC_ALL=C)"
    ['math/math.sh math._fe_spawn']="the awk engine's answer to its start probe (a number)"
    ['math/math.sh math._fe_sweep']="find's paths of math's own .math_fe_*.awk temp files (ASCII names)"
    ['tdictionary/tdictionary.sh TObjectDictionary.Create']="IFS split of the caller's short option list (ASCII words)"
    ['tfile/tfile.sh tfile.fileAttributesToInteger']="IFS split of an attribute list (ASCII names)"
    ['thttpserver/thttpmessage.sh ths._readLine']="its only caller, THttpRequest.ReadFrom, pins local LC_ALL=C"
    ['thttpserver/thttpserver.sh TNetcatTransport._newFifo']="mkfifo's one-line error message"
    ['thttpserver/thttpserver.sh TNetcatTransport._state']="nc's stderr file, nc run under LC_ALL=C (ASCII messages)"
    ['thttpserver/thttpserver.sh TSocatTransport._state']="socat's stderr file, socat run under LC_ALL=C (ASCII messages)"
    ['thttpserver/thttpserver.sh ths._line']="its only caller, TNetcatTransport.Accept, pins local LC_ALL=C"
    ['thttpserver/thttpserver.sh ths._stopPid']="a delay read: the value is never used"
    ['thttpserver/thttpserver.sh ths._v6short']="IFS=: split of an IPv6 address (hex digits)"
    ['tpipe/tpipe.sh tpipe._nap']="a delay read: nothing is ever written"
    ['tpipe/tpipe.sh tpipe._ptAlive']="/proc/PID/stat (numbers after the comm field)"
    ['tpipe/tpipe.sh tpipe._ptDesc']="/proc files of the process table (numbers; comm sits mid-line, never before the LF)"
    ['tpipe/tpipe.sh tpipe._ptFrozen']="ps output: PID and state columns"
    ['tpipe/tpipe.sh tpipe._ptParent']="/proc/PID/stat (numbers after the comm field)"
    ['tpipe/tpipe.sh tpipe._ptScan']="/proc files of the process table (numbers; comm sits mid-line, never before the LF)"
    ['tpipe/tpipe.sh tpipe._stClaim']="tpipe's own status lines (__TPST PID RC)"
    ['tpipe/tpipe.sh tpipe._stOpen']="the builtin names printed by enable (ASCII)"
    ['tpipe/tpipe.sh TPipe.each']="the plain loop runs on bash 5.3 (no bug 1, no timeout) or where tpipe._rdc refuses the prefix (not UTF-8, a readonly or rejected LC_ALL)"
    ['tpipe/tpipe.sh TPipe.toList']="as TPipe.each"
    ['tpipe/tpipe.sh TPipe.first']="as TPipe.each"
    ['tpipe/tpipe.sh TPipe.count']="as TPipe.each"
    ['tsed/tsed.sh TSed.buildArgv']="the script's first line, only tested against '#n', which cannot end in a lead byte"
    ['tutil/tutil.sh tutil._settings']="/proc/version (ASCII)"
)

# the start of a `read` command: line start or a command separator / keyword,
# then optional NAME=VALUE prefixes (IFS=, LC_ALL=C)
RD_PAT='(^|[;&|({!]|[[:space:]](then|do|else|elif|if|while|until))[[:space:]]*(([A-Z_]+=[^[:space:]]*)[[:space:]]+)*read[[:space:]]'

# rd_kind LINE — R: "C" (prefix), "Z" (probe), "N" (untimed -d ''/-N), "" (none)
rd_kind() {
    local l=$1
    R=''
    if [[ $l =~ (^|[[:space:]])LC_ALL=C[[:space:]]+([A-Z_]+=[^[:space:]]*[[:space:]]+)*read[[:space:]] ]]; then R=C; return; fi
    if [[ $l =~ read[[:space:]]+(-[a-z]+[[:space:]]+)*-t[[:space:]]+0([[:space:]]|$) ]] && [[ ! $l =~ -t[[:space:]]+[^0[:space:]] ]]; then R=Z; return; fi
    if [[ $l != *' -t '* && $l != *'-t "'* && $l != *'[@]}"'* && $l != *':+-t'* ]]; then
        if [[ $l == *"-d ''"* || $l =~ [[:space:]]-N[[:space:]] ]]; then R=N; fi
    fi
}

# the scan: FLAG = "file fn" -> the first flagged line; SEEN = the sites
declare -A FLAG=()
NSITE=0
# a line that pins the C locale for the rest of its function (rule L)
PIN_RE='(^|[[:space:]])local[[:space:]]([^#]*[[:space:]])?LC_ALL=C([[:space:];]|$)'
# the head of a readonly-only branch (rule R)
RO_IF='^[[:space:]]*if[[:space:]]+\[\[[[:space:]]+\$\{LC_ALL\[@\]@a\}[[:space:]]+==[[:space:]]+\*r\*[[:space:]]+\]\];[[:space:]]+then[[:space:]]*$'
scan() {
    local f rel line n fn pinned rog
    while IFS= read -r -d '' f; do
        rel=${f#"$ROOT"/}
        n=0 fn='' pinned=0 rog=-9
        while IFS= read -r line || [[ -n $line ]]; do
            n=$(( n + 1 ))
            if [[ $line =~ ^([A-Za-z_][A-Za-z0-9_.:-]*)\(\)[[:space:]]*\{ ]]; then
                fn=${BASH_REMATCH[1]} pinned=0
            fi
            [[ $line =~ ^[[:space:]]*# ]] && continue
            [[ $line =~ ^[[:space:]]*property[[:space:]] ]] && continue
            if [[ $line =~ $PIN_RE ]]; then
                pinned=1
            fi
            if [[ $line =~ $RO_IF ]]; then rog=$n; fi
            [[ $line =~ $RD_PAT ]] || continue
            NSITE=$(( NSITE + 1 ))
            rd_kind "$line"
            [[ -n $R ]] && continue
            (( pinned )) && continue
            (( rog == n - 1 )) && continue
            [[ -n ${FLAG["$rel $fn"]+x} ]] || FLAG["$rel $fn"]="$rel:$n: ${line#"${line%%[![:space:]]*}"}"
        done < "$f"
    done < <(find "$ROOT" -mindepth 2 -maxdepth 2 -name '*.sh' ! -name bench.sh ! -path "$ROOT/tests/*" -print0 | LC_ALL=C sort -z)
}

kt_test_start "the read pattern matches its samples and skips prose"
bad=''
for s in 'IFS= read -r x' '    while IFS= read -r -d "$d" -u 3 l || :; do' 'if ! IFS= read -r -N 1 c; then' \
         '{ read -r a < f; } 2>/dev/null' 'x=1; read -r y' 'LC_ALL=C IFS= read -r -u 0 l'; do
    [[ $s =~ $RD_PAT ]] || bad+=" [must match: $s]"
done
for s in '        property count read GetCount' 'kk.debug "gawk would read stdin"' 'mapfile -t a < f' 'x_read -r'; do
    if [[ $s =~ $RD_PAT && $s != *'property'* ]]; then bad+=" [must not match: $s]"; fi
done
rd_kind 'LC_ALL=C IFS= read -r -t 1 -u 0 l'; [[ $R == C ]] || bad+=" [prefix not seen]"
rd_kind 'read -t 0 -u 3 || break'; [[ $R == Z ]] || bad+=" [probe not seen]"
rd_kind "IFS= read -r -d '' -n 9 -t 2 -u 3 v"; [[ -z $R ]] || bad+=" [a timed -d '' taken as safe]"
rd_kind "IFS= read -r -d '' v < f"; [[ $R == N ]] || bad+=" [an untimed -d '' not seen]"
rd_kind 'IFS= read -r "${to[@]}" -u 0 l'; [[ -z $R ]] || bad+=" [array options taken as untimed]"
s='            if [[ ${LC_ALL[@]@a} == *r* ]]; then'; [[ $s =~ $RO_IF ]] || bad+=" [the readonly branch head not seen]"
for s in '    local LC_ALL=C' '    local IFS= x LC_ALL=C' '    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi' \
         '    elif [[ ${LC_ALL-} == C || ${__X_LOK[${#__X_PB}/${LC_ALL-}]-} == 1 ]]; then local LC_ALL=C' \
         '    elif [[ ${LC_ALL-} == C || ${__X_LOK[${#P}/${LANG:-${LC_CTYPE[@]@A}${LC_TIME[@]@A}}/${LC_CTYPE-}]-} == 1 ]]; then local LC_ALL=C' \
         '    elif [ "${LC_ALL-}" = C ] || [[ ${__X_LOK[k]-} == 1 ]]; then local LC_ALL=C'; do
    [[ $s =~ $PIN_RE ]] || bad+=" [a pin not seen: $s]"
done
for s in '    local LC_ALL=C.UTF-8' '    local LC_ALL=$1' '    LC_ALL=C' '    local LC_ALL=Cx'; do
    if [[ $s =~ $PIN_RE ]]; then bad+=" [taken as a pin: $s]"; fi
done
for s in '    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi' '    if [[ ${LC_ALL[@]@a} == *r* ]]; then x; fi'; do
    if [[ $s =~ $RO_IF ]]; then bad+=" [taken as a readonly branch head: $s]"; fi
done
if [[ -z $bad ]]; then kt_test_pass "samples ok"; else kt_test_fail "${bad# }"; fi

scan

kt_test_start "every read in a unit file is in the C locale, untimed -d ''/-N, a probe, or on ALLOW with a reason"
out=''
for k in "${!FLAG[@]}"; do
    [[ -n ${ALLOW[$k]+x} ]] || out+="[$k] ${FLAG[$k]}"$'\n'
done
if [[ -z $out ]]; then
    kt_test_pass "$NSITE read sites, ${#FLAG[@]} functions on ALLOW"
else
    kt_test_fail "not in the C locale and not on ALLOW (fix it, or add 'FILE FUNCTION' with the reason):"$'\n'"$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_start "every ALLOW entry still matches a flagged read (no stale entries)"
out=''
for k in "${!ALLOW[@]}"; do
    [[ -n ${FLAG[$k]+x} ]] || out+="$k"$'\n'
done
if [[ -z $out ]]; then
    kt_test_pass "${#ALLOW[@]} entries, all in use"
else
    kt_test_fail "stale ALLOW entries (the read moved, was fixed or the function renamed):"$'\n'"$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_log "016_ReadLocale.sh completed"
