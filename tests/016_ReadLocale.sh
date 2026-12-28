#!/usr/bin/env bash
# ReadLocale — static check of kcl's unit files for `read` calls that bash's
# UTF-8 `read` bugs can hit (the read audit, kcl docs/dev/archive/read-audit, R3;
# README §1.6 "reads of arbitrary text run in the C locale"), and for LC_ALL
# assignments a readonly LC_ALL breaks (rule G, ported from kkore's
# tests/030_ReadLocale.sh; kcl docs/dev/archive/ro-lcall/PLAN.md):
#   bug 1  bash 5.1 / 5.2: a lone UTF-8 lead byte and the delimiter after it
#          are taken as one character, so the line runs on into the next
#          (a `read` whose delimiter is LF or another printable byte); the
#          last line too: rc 1 and the LF kept in the value when IFS holds
#          no LF (here-strings; kbool docs/dev/archive/read-audit-core §1.3);
#   bug 2  every bash: a timed read that times out inside a multibyte
#          character loses the bytes after its first.
#
# A `read` passes when one of these holds:
#   P  an `LC_ALL=C` prefix on the read itself (rule G then wants it in the
#      non-readonly branch of a guard);
#   L  its function sets `local ... LC_ALL=C` on an earlier line WITHOUT a
#      guard (rule G flags that local), or behind a readonly guard (`[[
#      ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C`, `if [[ ${LC_ALL[@]@a} !=
#      *r* ]]; then local LC_ALL=C`, the `elif` / `else` of an `if [[
#      ${LC_ALL[@]@a} == *r* ]]` head) when the function is on the PINOK
#      list with the reason why a readonly LC_ALL is fine there (a guarded
#      local pins nothing under a readonly C.UTF-8: RA-1);
#   N  it is untimed (no `-t`, also inside combined flags like `-rt`, no
#      array-expanded options) and reads with `-d ''` or `-N` (neither is
#      hit by bug 1, R0);
#   Z  a `read -t 0` probe (it reads nothing);
#   R  it is the first line of an `if [[ ${LC_ALL[@]@a} == *r* ]]; then`
#      branch (RA-1: only a readonly LC_ALL takes it, and the C locale
#      cannot be had there; the other branch is checked as any read);
#   A  its function is on the ALLOW list below, with the reason.
# mapfile / readarray are never hit (R0) and are not checked.
#
# Rule G (LC_ALL assignments). Under a readonly LC_ALL a plain `LC_ALL=x`
# aborts up to the nearest eval or the top level, `local LC_ALL[=x]` fails
# with a message, and a prefix `LC_ALL=x cmd` prints a message the command's
# own `2>/dev/null` does not catch — and under `set -e` (in a substitution:
# with inherit_errexit) the failed prefix assignment ENDS the shell, inside a
# `{ ...; } 2>/dev/null` group or not (the group only makes the death
# silent). So every LC_ALL assignment — local / declare / typeset / export /
# readonly with a value, `declare` / `typeset LC_ALL` without one (a local in
# a function), a plain one, `+=`, a prefix (after a separator, a backtick or
# a keyword: if, while, ..., coproc, time [-p]), `unset LC_ALL`,
# `printf -v LC_ALL`, an arithmetic one (`(( LC_ALL = 1 ))`, `let`), a read
# into it — is flagged unless it is the only one in the NON-readonly branch
# of an exact guard (an `eval` string that assigns it, a default `${LC_ALL:=x}` /
# `${LC_ALL=x}` and a nameref `local|declare -n r=LC_ALL` are flagged
# wherever they are):
#   [[ ${LC_ALL[@]@a} == *r* ]] || ASSIGNMENT          (the rest of the line)
#   if [[ ${LC_ALL[@]@a} != *r* ]]; then ASSIGNMENT     (up to ; else / ; elif / ; fi)
#   if [[ ${LC_ALL[@]@a} == *r* ]]; then ...; else ASSIGNMENT
#   the line right after `if|elif [[ ${LC_ALL[@]@a} != *r* ]]; then`, or
#   after a bare `else` / an `elif ...; then` (or on such a line) of an
#   `if [[ ${LC_ALL[@]@a} == *r* ]]; then` head at the same indentation
# — or its function is on GALLOW with the reason. Also flagged: the guard
# written `${LC_ALL@a}` (it exits a set -u shell when LC_ALL is unset;
# `${LC_ALL[@]@a}` does not, and sees an unset readonly too). Not flagged:
# `export LC_ALL` without a value (a readonly's export attribute: the
# readonly branch's `$(export LC_ALL; exec TOOL)`), `declare -p ... LC_ALL`,
# `env LC_ALL=C cmd` (no shell assignment), a case pattern `LC_ALL=*)`.
#
# Scanned: kcl/<unit>/*.sh (not tests/, examples/, docs/, bench/, bench.sh,
# experimental/). Comment lines, kklass `property X read Y` lines and
# here-document bodies are skipped; the text of a double-quoted string is
# blanked first (a message saying "(read it ...)" is prose) unless it holds
# `$(` or a `read -OPTION`. A `}` at the start of a line ends the function.
# An ALLOW / GALLOW / PINOK entry that no longer matches a flagged (or,
# PINOK, a guarded-pinned) line fails too, so the lists stay honest. The
# patterns and the scanner are checked against sample lines and functions.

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
    ['fv.video/fv.video.sh fv.video._runs']="/proc/PID/exename (only compared with <defunct>)"
    ['fv.video/fv.video.sh fv.video._hgone']="/proc/PID/exename (only compared with <defunct>)"
    ['fv.video/fv.video.sh fv.video._tholder']="/proc/PID/ctty (a device's name, ASCII) and /proc/PID/sid (a number)"
    ['fv.video/fv.video.sh fv.video._ppid']="/proc/PID/ppid and /proc/PID/stat (numbers)"
    ['fv.video/fv.video.sh fv.video._rwait']="a delay: the bytes read are dropped, only rc and emptiness are used"
    ['fv.video/fv.video.sh fv.video._rkill']="/proc/PID/winpid (a number)"
    ['fv.video/fv.video.sh fv.video._wdstop']="/proc/PID/winpid (a number)"
    ['math/math.sh math._fe']="the awk engine's answers, numbers or ERR (awk runs under LC_ALL=C)"
    ['math/math.sh math._fe_spawn']="the awk engine's answer to its start probe (a number)"
    ['math/math.sh math._fe_sweep']="find's paths of math's own .math_fe_*.awk temp files (ASCII names)"
    ['tdictionary/tdictionary.sh TObjectDictionary.Create']="IFS split of the caller's short option list (ASCII words)"
    ['tfile/tfile.sh tfile.fileAttributesToInteger']="IFS split of an attribute list (ASCII names)"
    ['thttpserver/thttpmessage.sh ths._cbody']="the read is the text of a child started as env LC_ALL=C bash -c (C; a readonly multibyte LC_ALL only)"
    ['thttpserver/thttpmessage.sh ths._readLine']="its only caller, THttpRequest.ReadFrom, pins local LC_ALL=C (a readonly LC_ALL: ReadFrom's PINOK reason)"
    ['thttpserver/thttpserver.sh TNetcatTransport._newFifo']="mkfifo's one-line error message"
    ['thttpserver/thttpserver.sh TNetcatTransport._state']="nc's stderr file, nc run under LC_ALL=C (ASCII messages)"
    ['thttpserver/thttpserver.sh TSocatTransport._state']="socat's stderr file, socat run under LC_ALL=C (ASCII messages)"
    ['thttpserver/thttpserver.sh ths._line']="its only caller, TNetcatTransport.Accept, pins local LC_ALL=C (a readonly LC_ALL: Accept's PINOK reason)"
    ['thttpserver/thttpserver.sh ths._stopPid']="a delay read: the value is never used"
    ['thttpserver/thttpserver.sh ths._v6short']="IFS=: split of an IPv6 address (hex digits)"
    ['tpipe/tpipe.sh tpipe._nap']="a delay read: nothing is ever written"
    ['tpipe/tpipe.sh tpipe._ptAlive']="/proc/PID/stat (numbers after the comm field)"
    ['tpipe/tpipe.sh tpipe._ptDesc']="/proc files of the process table (numbers; comm sits mid-line, never before the LF)"
    ['tpipe/tpipe.sh tpipe._ptFrozen']="ps output: PID and state columns"
    ['tpipe/tpipe.sh tpipe._ptOrphans']="/proc/PID/exename (no newline in it): a program's path, only its folder is compared with this bash's own"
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

# rule G: "FILE FUNCTION" -> why its LC_ALL assignment needs no guard (RA-1:
# the guard is there, in a form the exact check does not take)
LC_ELSE="the else branch of its caller's readonly test: called only from"
declare -A GALLOW=(
    ['fv.histlist/fv.histlist.sh fv.histlist._bytes']="its head returns under a readonly LC_ALL (if [[ \${LC_ALL[@]@a} == *r* ]]; then ...; return 0; fi) before the hand swap"
    ['fv.histlist/fv.histlist.sh fv.histlist._b1']="called only from fv.histlist._bytes after its readonly return"
    ['fv.histlist/fv.histlist.sh fv.histlist._lcu8']="called only from fv.histlist._bytes after its readonly return"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._lc']="$LC_ELSE getKeyEvent, pollKeyEvent, decode, layoutBase and _inC, whose if [[ \${LC_ALL[@]@a} == *r* ]] branch takes a readonly LC_ALL"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._lc1']="called only from fv.keyboard._lc (never under a readonly LC_ALL)"
    ['fv.keyboard/fv.keyboard.sh fv.keyboard._lcu8']="called only from fv.keyboard._lc (never under a readonly LC_ALL)"
    ['fv.mouse/fv.mouse.sh fv.mouse._lc']="$LC_ELSE fv.mouse.decode, whose if [[ \${LC_ALL[@]@a} == *r* ]] branch takes a readonly LC_ALL"
    ['fv.mouse/fv.mouse.sh fv.mouse._lc1']="called only from fv.mouse._lc (never under a readonly LC_ALL)"
    ['fv.mouse/fv.mouse.sh fv.mouse._lcu8']="called only from fv.mouse._lc (never under a readonly LC_ALL)"
    ['fv.video/fv.video.sh fv.video._locok']="its head returns under a readonly LC_ALL before the local"
    ['fv.video/fv.video.sh fv.video._lcx']="its head returns under a readonly LC_ALL before the locals"
    ['fv.video/fv.video.sh fv.video._lcok']="its head returns under a readonly LC_ALL before the local"
    ['fv.video/fv.video.sh fv.video._findloc']="its if [[ \${LC_ALL[@]@a} == *r* ]] block returns before the local"
    ['fv.video/fv.video.sh fv.video._g']="the local is in the elif of if [[ ... || \${LC_ALL[@]@a} == *r* ]], whose first branch takes a readonly LC_ALL"
    ['fv.video/fv.video.sh fv.video._gx']="called only from fv.video._g's else (never under a readonly LC_ALL)"
    ['fv.video/fv.video.sh fv.video._g1']="called only from fv.video._gx and from the elif of fv.video._gu's if [[ \${LC_ALL[@]@a} == *r* ]] (never under a readonly LC_ALL)"
    ['fv.video/fv.video.sh fv.video._gu']="the hand swap is inside the elif of its if [[ \${LC_ALL[@]@a} == *r* ]] head (a nested if)"
    ['fv.video/fv.video.sh fv.video._walk1']="the local is behind if (( __fvv_bm )) && [[ \${LC_ALL[@]@a} != *r* ]]"
    ['tfile/tfile.sh tfile._linesFast']="case \${LC_ALL[@]@a} in *r*) return 1 ;; esac before the local"
    ['tpipe/tpipe.sh tpipe._rdc']="the probe subshell runs after case \${LC_ALL[@]@a} in *r*) return 1 ;; esac"
    ['tpipe/tpipe.sh TPipe.each']="the prefixed loop runs only when tpipe._rdc says so, and it returns 1 under a readonly LC_ALL"
    ['tpipe/tpipe.sh TPipe.toList']="as TPipe.each (tpipe._rdc)"
    ['tpipe/tpipe.sh TPipe.first']="as TPipe.each (tpipe._rdc)"
    ['tpipe/tpipe.sh TPipe.count']="as TPipe.each (tpipe._rdc)"
)

# rule L: "FILE FUNCTION" -> why its guarded `local LC_ALL=C` is fine for the
# reads after it (a readonly LC_ALL skips the local)
declare -A PINOK=(
    ['fv.fm/fv.fm.sh fv.fm._jsw']="/proc/PID/exename: a program's path, only its folder is compared with this bash's own"
    ['fv.serve/fv.serve.sh fv.serve._readb']="RA-1: a readonly LC_ALL reads in its own locale (C: bytes; UTF-8: the bash limits, fv.serve README 'A readonly LC_ALL')"
    ['fv.video/fv.video.sh fv.video._drain1']="the bytes read are dropped (only rc and time count)"
    ['fv.video/fv.video.sh fv.video._watchdog']="one byte is read only to see that input came (its value is dropped)"
    ['thttpserver/thttpmessage.sh THttpRequest.ReadFrom']="a readonly LC_ALL parses in its own locale (thttpserver README 'A readonly LC_ALL': C the same; UTF-8: line caps in characters; the body is read by a C child, ths._cbody, and only without a usable $BASH in the caller's locale)"
    ['thttpserver/thttpserver.sh TNetcatTransport.Accept']="as ReadFrom: the request line's cap counts characters under a readonly UTF-8 LC_ALL, its bytes are the same"
    ['thttpserver/thttpserver.sh TNetcatTransport._closeSlot']="the drained bytes are dropped (only rc counts)"
)

q="'"
# a NAME=VALUE prefix's VALUE: unquoted text, '...', "..." ($'..' = $ + '..')
VAL="([^[:space:]${q}\"]|${q}[^${q}]*${q}|\"[^\"]*\")*"
# the start of a `read` command: line start or a command separator / keyword,
# then optional NAME=VALUE prefixes (IFS=, LC_ALL=C)
RD_PAT='(^|[;&|({!]|[[:space:]](then|do|else|elif|if|while|until))[[:space:]]*(([A-Z_]+=[^[:space:]]*)[[:space:]]+)*read[[:space:]]'
# the tokens blank() steps over: an escaped character, a single-quoted
# string, a double-quoted string (escapes honoured); the leftmost one wins
TOK_PAT='\\.|'"${q}[^${q}]*${q}"'|"([^"\\]|\\.)*"'

# rule G: the VALUE of an LC_ALL= word (as VAL, and a command separator or
# parenthesis ends it)
LCV="([^[:space:]${q}\";&|()<>]|${q}[^${q}]*${q}|\"[^\"]*\")*"
SEPC='(^|[;&|({!)`[:space:]])'
# rule G: `local LC_ALL` with or without a value (a readonly's local fails)
LCL_PAT="${SEPC}local([[:space:]]+[^;&|()]*)?[[:space:]]LC_ALL([+]?=|[[:space:];)]|\$)"
# rule G: declare / typeset / export / readonly of LC_ALL with a value, and
# declare / typeset without one (in a function a local: it fails the same;
# lc_count skips -p / -f / -F, which assign nothing)
LCD_PAT="${SEPC}(declare|typeset|export|readonly)([[:space:]]+[^;&|()]*)?[[:space:]]LC_ALL([+]?=|[[:space:];)]|\$)"
# rule G: an arithmetic assignment, `(( LC_ALL = 1 ))`, `(( LC_ALL++ ))`,
# `let LC_ALL=1`
LCR_PAT="\\(\\(([^)]*[^[:alnum:]_{])?LC_ALL[[:space:]]*(\\+\\+|--|<<=|>>=|[-+*/%&|^]?=([^=]|\$))"
LCT_PAT="${SEPC}let[[:space:]]([^;&|()]*[^[:alnum:]_])?LC_ALL[[:space:]]*([-+*/%&|^]?=|\\+\\+|--)"
# rule G: a read INTO LC_ALL (`read -r LC_ALL`; the read check sees only a
# read without the C locale, an untimed `-d ''` one passes it)
LCV_PAT="${SEPC}read[[:space:]]([^;&|()<>]*[[:space:]])?LC_ALL([[:space:];)<>]|\$)"
# rule G (on the raw line, like eval: no guard form admits them): a default
# assignment `${LC_ALL:=x}` / `${LC_ALL=x}`, and a nameref to LC_ALL
# (`local -n r=LC_ALL`, `declare -n`), whose every assignment is one to LC_ALL
LCF_PAT='\$\{LC_ALL:?='
LCN_PAT="${SEPC}(local|declare|typeset)[[:space:]]+([^;&|()]*[[:space:]])?-[[:alpha:]]*n[[:alpha:]]*[[:space:]]+([^;&|()]*[[:space:]])?[A-Za-z_][A-Za-z0-9_]*=[\"${q}]?LC_ALL([\"${q}[:space:];)]|\$)"
# rule G: unset LC_ALL; printf -v LC_ALL
LCU_PAT="${SEPC}unset([[:space:]]+[^;&|()]*)?[[:space:]]LC_ALL([[:space:];)]|\$)"
LCP_PAT="${SEPC}printf[[:space:]]+(-[[:alpha:]]+[[:space:]]+)*-v[[:space:]]*LC_ALL([[:space:];)]|\$)"
# rule G: an LC_ALL= / += word at the start of a command (after a separator
# or keyword and other NAME=VALUE words) — a plain assignment or a prefix,
# told apart by what follows its value; group 1 empty = the line start
LCA_PAT="(^|[;&|({!)\`])[[:space:]]*((then|do|else|elif|if|while|until|coproc|time([[:space:]]+-p)?)[[:space:]]+)?(([A-Z_]+=${VAL})[[:space:]]+)*LC_ALL([+]?)="
# rule G: an eval whose (raw) text assigns LC_ALL
LCE_PAT="${SEPC}eval[[:space:]].*LC_ALL[+]?="
# rule G: the exact guard forms
GD='\[\[[[:space:]]+\$\{LC_ALL\[@\]@a\}[[:space:]]+'
GA_RE='^[[:space:]]*'"$GD"'==[[:space:]]+\*r\*[[:space:]]+\]\][[:space:]]*\|\|[[:space:]]+(.*)$'
GB_RE='^[[:space:]]*(if|elif)[[:space:]]+'"$GD"'!=[[:space:]]+\*r\*[[:space:]]+\]\];[[:space:]]*then[[:space:]]+(.*[^[:space:]].*)$'
GC_RE='^([[:space:]]*)(if|elif)[[:space:]]+'"$GD"'==[[:space:]]+\*r\*[[:space:]]+\]\];[[:space:]]*then([[:space:]]+(.*))?$'
GHEAD_RE='^[[:space:]]*(if|elif)[[:space:]]+'"$GD"'!=[[:space:]]+\*r\*[[:space:]]+\]\];[[:space:]]*then[[:space:]]*$'
ELSE_RE='^([[:space:]]*)else([[:space:]]+(.*))?$'
# an `elif COND; then [BRANCH]` line (the last `; then` on it)
ELIF_RE='^([[:space:]]*)elif[[:space:]].*;[[:space:]]*then([[:space:]]+(.*))?$'
FI_RE='(^|[;[:space:]])fi([[:space:];]|$)'

# rd_kind LINE — R: "C" (prefix), "Z" (probe), "N" (untimed -d ''/-N), "" (none)
rd_kind() {
    local l=$1
    R=''
    if [[ $l =~ (^|[[:space:]])LC_ALL=C[[:space:]]+([A-Z_]+=[^[:space:]]*[[:space:]]+)*read[[:space:]] ]]; then R=C; return; fi
    if [[ $l =~ read[[:space:]]+(-[a-z]+[[:space:]]+)*-t[[:space:]]+0([[:space:]]|$) ]] && [[ ! $l =~ -t[[:space:]]+[^0[:space:]] ]]; then R=Z; return; fi
    if [[ ! $l =~ [[:space:]]-[a-zA-Z]*t && $l != *'[@]}"'* && $l != *':+-t'* ]]; then
        if [[ $l == *"-d ''"* || $l =~ [[:space:]]-N[[:space:]] ]]; then R=N; fi
    fi
}

# lc_count SEG — GC: the LC_ALL assignments in SEG (a blanked code text), GK:
# the kind of the first ("local", "declare", "unset", "printf -v", "plain",
# "append", "prefix")
lc_count() {
    local r m v h
    GK='' GC=0
    r=$1
    while [[ $r =~ $LCL_PAT ]]; do GC=$(( GC + 1 )); GK=${GK:-local}; r=${r#*"${BASH_REMATCH[0]}"}; done
    r=$1
    while [[ $r =~ $LCD_PAT ]]; do
        m=${BASH_REMATCH[0]} h=${BASH_REMATCH[2]} v=${BASH_REMATCH[3]}
        r=${r#*"$m"}
        # no value: only declare / typeset, and not -p / -f / -F
        if [[ ${BASH_REMATCH[4]} != *= ]]; then
            [[ $h == declare || $h == typeset ]] || continue
            [[ $v =~ (^|[[:space:]])-[[:alpha:]]*[pfF] ]] && continue
        fi
        GC=$(( GC + 1 )); GK=${GK:-$h}
    done
    r=$1
    while [[ $r =~ $LCR_PAT ]]; do GC=$(( GC + 1 )); GK=${GK:-arith}; r=${r#*"${BASH_REMATCH[0]}"}; done
    r=$1
    while [[ $r =~ $LCT_PAT ]]; do GC=$(( GC + 1 )); GK=${GK:-arith}; r=${r#*"${BASH_REMATCH[0]}"}; done
    r=$1
    while [[ $r =~ $LCV_PAT ]]; do GC=$(( GC + 1 )); GK=${GK:-read}; r=${r#*"${BASH_REMATCH[0]}"}; done
    r=$1
    while [[ $r =~ $LCU_PAT ]]; do GC=$(( GC + 1 )); GK=${GK:-unset}; r=${r#*"${BASH_REMATCH[0]}"}; done
    r=$1
    while [[ $r =~ $LCP_PAT ]]; do GC=$(( GC + 1 )); GK=${GK:-'printf -v'}; r=${r#*"${BASH_REMATCH[0]}"}; done
    r=$1
    while [[ $r =~ $LCA_PAT ]]; do
        m=${BASH_REMATCH[0]} h=${BASH_REMATCH[1]} v=${BASH_REMATCH[${#BASH_REMATCH[@]}-1]}
        r=${r#*"$m"}
        [[ $r =~ ^${LCV} ]] && r=${r:${#BASH_REMATCH[0]}}
        # a case pattern `LC_ALL=*)` at the line start is no assignment
        [[ -z $h && $r == ')'* ]] && continue
        GC=$(( GC + 1 ))
        [[ -z $GK ]] || continue
        if [[ -n $v ]]; then GK=append; continue; fi
        # more NAME=VALUE words, then the end of the command: a plain assignment
        while [[ $r =~ ^[[:space:]]+[A-Za-z_][A-Za-z0-9_]*=${LCV} ]]; do r=${r:${#BASH_REMATCH[0]}}; done
        if [[ $r =~ ^[[:space:]]*($|[;&|\)\}\`]) ]]; then GK=plain; else GK=prefix; fi
    done
}

# cut_branch SEG — BR: SEG up to its first `; else` / `; elif` / `; fi`, REST:
# the rest from there
cut_branch() {
    local s=$1 t c
    BR=$s REST=''
    for t in '; fi' '; else' '; elif'; do
        c=${s%%"$t"*}
        if (( ${#c} < ${#BR} )); then BR=$c REST=${s:${#c}}; fi
    done
}

# lc_line LINE RAW NEXT ROIND — G: what rule G flags on LINE (blanked; RAW
# the line as written): "@a", "eval", a kind of lc_count, or "" (nothing, or
# the one assignment of the non-readonly branch of an exact guard). NEXT=1:
# the line right after a guard head (all of it guarded); ROIND: the
# indentation of an open `== *r*` head ('-' none): an `else` / `elif ...;
# then` line at that indentation is its non-readonly branch. GN: the
# assignments seen.
lc_line() {
    local l=$1 raw=$2 seg='' rest=$1 c
    G='' GN=0
    if [[ $l == *'${LC_ALL@a}'* ]]; then G='@a'; GN=1; return 0; fi
    if [[ $raw =~ $LCE_PAT ]]; then G=eval; GN=1; return 0; fi
    if [[ $raw =~ $LCF_PAT ]]; then G=default; GN=1; return 0; fi
    if [[ $raw =~ $LCN_PAT ]]; then G=nameref; GN=1; return 0; fi
    [[ $l == *LC_ALL* ]] || return 0
    if (( $3 )); then
        seg=$l rest=''
    elif [[ $l =~ $GA_RE ]]; then
        seg=${BASH_REMATCH[1]} rest=''
    elif [[ $l =~ $GB_RE ]]; then
        cut_branch "${BASH_REMATCH[2]}"; seg=$BR rest=$REST
    elif [[ $l =~ $GC_RE ]]; then
        cut_branch "${BASH_REMATCH[4]}"; rest=$BR
        if [[ $REST == '; else'* ]]; then
            cut_branch "${REST#; else}"; seg=$BR rest+=$REST
        else
            rest+=$REST
        fi
    elif [[ $4 != - && $l =~ $ELSE_RE && ${BASH_REMATCH[1]} == "$4" ]]; then
        cut_branch "${BASH_REMATCH[3]}"; seg=$BR rest=$REST
    elif [[ $4 != - && $l =~ $ELIF_RE && ${BASH_REMATCH[1]} == "$4" ]]; then
        cut_branch "${BASH_REMATCH[3]}"; seg=$BR rest=$REST
    fi
    lc_count "$seg"; c=$GC
    if (( c > 1 )); then G="$GK (more than one in a guarded branch)"; fi
    lc_count "$rest"
    if (( GC )); then G=$GK; fi
    GN=$(( c + GC ))
}

# blank LINE — B: LINE with the text of every double-quoted string that holds
# neither `$(` nor a `read -OPTION` replaced by "" (prose in messages is not
# code); escaped characters and single-quoted strings are stepped over, so a
# quote inside them pairs with nothing
blank() {
    local l=$1 out='' m
    while [[ $l =~ $TOK_PAT ]]; do
        m=${BASH_REMATCH[0]}
        out+=${l%%"$m"*}
        if [[ $m != '"'* || $m == *'$('* || $m =~ (^|[^[:alnum:]_])read[[:space:]]+-[a-zA-Z] ]]; then
            out+=$m
        else
            out+='""'
        fi
        l=${l#*"$m"}
    done
    B=$out$l
}

# a line that pins the C locale for the rest of its function (rule L)
PIN_RE='(^|[[:space:]])local[[:space:]]([^#]*[[:space:]])?LC_ALL=C([[:space:];]|$)'
# the head of a readonly-only branch (rule R)
RO_IF='^[[:space:]]*if[[:space:]]+\[\[[[:space:]]+\$\{LC_ALL\[@\]@a\}[[:space:]]+==[[:space:]]+\*r\*[[:space:]]+\]\];[[:space:]]+then[[:space:]]*$'
# a here-document operator (not <<<) and its word (from the raw line)
HD_RE='(^|[^<])<<(-?)[[:space:]]*\\?['"${q}"'"]?([A-Za-z_][A-Za-z0-9_]*)'

# scan_lines REL — scans the array L (the lines of REL). FLAG / GFLAG:
# "REL fn" -> the first flagged line (main check / rule G); PINUSE: the PINOK
# functions whose guarded pin passed a read; NSITE / NGSITE count the read
# sites and the lines with LC_ALL assignments.
declare -A FLAG=() GFLAG=() PINUSE=()
NSITE=0 NGSITE=0
scan_lines() {
    local rel=$1 line raw n=0 fn='' pinned=0 rog=-9 gh=-9 roi=- pok gl hd='' hdt=0 t
    for line in "${L[@]}"; do
        n=$(( n + 1 ))
        if [[ -n $hd ]]; then
            t=$line
            (( hdt )) && t=${t#"${t%%[!$'\t']*}"}
            [[ $t == "$hd" ]] && hd=''
            continue
        fi
        if [[ $line =~ ^([A-Za-z_][A-Za-z0-9_.:-]*)\(\)[[:space:]]*\{ ]]; then
            fn=${BASH_REMATCH[1]} pinned=0 roi=-
        elif [[ $line == '}'* ]]; then
            fn='' pinned=0 roi=-     # the function ended: what follows is top level
            continue
        fi
        [[ $line =~ ^[[:space:]]*# ]] && continue
        [[ $line =~ ^[[:space:]]*property[[:space:]] ]] && continue
        raw=$line
        blank "$line"; line=$B
        # the guard context of this line: right after a head, an `else` /
        # `elif` of an `== *r*` head, or the guard on the line itself
        gl=0
        (( gh == n - 1 )) && gl=1
        [[ $line == *'${LC_ALL[@]@a}'* ]] && gl=1
        if [[ $roi != - ]]; then
            if [[ $line =~ $ELSE_RE && ${BASH_REMATCH[1]} == "$roi" ]]; then gl=1
            elif [[ $line =~ $ELIF_RE && ${BASH_REMATCH[1]} == "$roi" ]]; then gl=1; fi
        fi
        if [[ $line =~ $PIN_RE ]]; then
            if (( gl )); then (( pinned == 1 )) || pinned=2; else pinned=1; fi
        fi
        [[ $line =~ $RO_IF ]] && rog=$n
        if [[ $raw == *LC_ALL* ]]; then
            lc_line "$line" "$raw" "$(( gh == n - 1 ))" "$roi"
            (( GN )) && NGSITE=$(( NGSITE + 1 ))
            if [[ -n $G ]]; then
                [[ -n ${GFLAG["$rel $fn"]+x} ]] || GFLAG["$rel $fn"]="$rel:$n: [$G] ${line#"${line%%[![:space:]]*}"}"
            fi
        fi
        # the guard heads and the `== *r*` blocks' else / elif / fi (at the
        # head's indentation)
        if [[ $line =~ $GHEAD_RE ]]; then
            gh=$n
        elif [[ $line =~ $GC_RE ]]; then
            t=${BASH_REMATCH[1]}
            [[ ${BASH_REMATCH[4]} =~ $FI_RE ]] || roi=$t
        elif [[ $roi != - && $line =~ $ELSE_RE && ${BASH_REMATCH[1]} == "$roi" ]]; then
            if [[ -z ${BASH_REMATCH[3]} ]]; then gh=$n; elif [[ ${BASH_REMATCH[3]} =~ $FI_RE ]]; then roi=-; fi
        elif [[ $roi != - && $line =~ $ELIF_RE && ${BASH_REMATCH[1]} == "$roi" ]]; then
            if [[ -z ${BASH_REMATCH[3]} ]]; then gh=$n; elif [[ ${BASH_REMATCH[3]} =~ $FI_RE ]]; then roi=-; fi
        elif [[ $roi != - && $line =~ ^([[:space:]]*)fi([[:space:];]|$) && ${BASH_REMATCH[1]} == "$roi" ]]; then
            roi=-
        fi
        # a here-document starts after this line (not inside an arithmetic ((...)))
        if [[ $line == *'<<'* && $line != *'(('* && $raw =~ $HD_RE ]]; then
            hd=${BASH_REMATCH[3]} hdt=0
            [[ -n ${BASH_REMATCH[2]} ]] && hdt=1
        fi
        [[ $line =~ $RD_PAT ]] || continue
        NSITE=$(( NSITE + 1 ))
        rd_kind "$line"
        [[ -n $R ]] && continue
        # a pin counts: an unguarded one, or a guarded one on PINOK
        pok=0
        if (( pinned == 1 )); then
            pok=1
        elif (( pinned == 2 )) && [[ -n ${PINOK["$rel $fn"]+x} ]]; then
            pok=1
        fi
        if (( pok )); then
            (( pinned == 2 )) && PINUSE["$rel $fn"]=1
            continue
        fi
        (( rog == n - 1 )) && continue
        [[ -n ${FLAG["$rel $fn"]+x} ]] || FLAG["$rel $fn"]="$rel:$n: ${line#"${line%%[![:space:]]*}"}"
    done
}

# scan — the unit files
scan() {
    local f
    while IFS= read -r -d '' f; do
        L=()
        mapfile -t L < "$f"
        scan_lines "${f#"$ROOT"/}"
    done < <(find "$ROOT" -mindepth 2 -maxdepth 2 -name '*.sh' ! -name bench.sh ! -path "$ROOT/tests/*" -print0 | LC_ALL=C sort -z)
}

# fail_list TITLE TEXT — kt_test_fail with TEXT's backslashes kept (the
# failure line goes through echo -e: `$'\n'` would end the shown line)
fail_list() {
    local t=$2
    kt_test_fail "$1"$'\n'"${t//\\/\\\\}"
}

kt_test_start "the read pattern matches its samples and skips prose"
bad=''
for s in 'IFS= read -r x' '    while IFS= read -r -d "$d" -u 3 l || :; do' 'if ! IFS= read -r -N 1 c; then' \
         '{ read -r a < f; } 2>/dev/null' 'x=1; read -r y' 'LC_ALL=C IFS= read -r -u 0 l'; do
    blank "$s"
    [[ $B =~ $RD_PAT ]] || bad+=" [must match: $s]"
done
for s in 'kk.debug "gawk would read stdin"' 'mapfile -t a < f' 'x_read -r' \
         "kk.debug \"the file can't be read\"; x=1"; do
    blank "$s"
    if [[ $B =~ $RD_PAT ]]; then bad+=" [must not match: $s]"; fi
done
rd_kind 'LC_ALL=C IFS= read -r -t 1 -u 0 l'; [[ $R == C ]] || bad+=" [prefix not seen]"
rd_kind 'read -t 0 -u 3 || break'; [[ $R == Z ]] || bad+=" [probe not seen]"
rd_kind "IFS= read -r -d '' -n 9 -t 2 -u 3 v"; [[ -z $R ]] || bad+=" [a timed -d '' taken as safe]"
rd_kind "IFS= read -r -d '' v < f"; [[ $R == N ]] || bad+=" [an untimed -d '' not seen]"
rd_kind 'IFS= read -r "${to[@]}" -u 0 l'; [[ -z $R ]] || bad+=" [array options taken as untimed]"
rd_kind "IFS= read -rt 2 -d '' v"; [[ -z $R ]] || bad+=" [a combined -rt with -d '' taken as untimed]"
s='            if [[ ${LC_ALL[@]@a} == *r* ]]; then'; [[ $s =~ $RO_IF ]] || bad+=" [the readonly branch head not seen]"
for s in '    local LC_ALL=C' '    local IFS= x LC_ALL=C' '    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi' \
         '    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C' \
         '    elif [[ ${LC_ALL-} == C || ${__X_LOK[${#__X_PB}/${LC_ALL-}]-} == 1 ]]; then local LC_ALL=C' \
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

kt_test_start "G: the LC_ALL assignment check on its sample lines"
# each sample: the kind lc_line must give ('' = not flagged, '*' = any) | the line
bad=''
GS=(
    'local|    local LC_ALL=C' "local|    local - LC_ALL=C IFS=\$'\\n' x=1" 'local|    local LC_ALL' 'export|export LC_ALL=C'
    'declare|    declare -x LC_ALL=$v' 'readonly|x=1; readonly LC_ALL=C.UTF-8' 'plain|    LC_ALL=C'
    'plain|x=1; LC_ALL=C.UTF-8; y=2' 'plain|( LC_ALL=C; f )' 'plain|lens=$(LC_ALL=C; f)' 'plain|    LC_ALL=C IFS=: ;'
    'plain|        { LC_ALL=$__fvh_ls; } 2>/dev/null'
    'append|    LC_ALL+=x' 'prefix|LC_ALL=C sort f' 'prefix|    x=$(LC_ALL=C command stat f 2>/dev/null) || return 1'
    'prefix|IFS= LC_ALL=C read -r x' 'prefix|    LC_ALL=C printf -v s %q "$v"' 'prefix|    LC_ALL=C TZ=UTC0 printf -v d %T -1'
    'prefix|        __e=$(LC_ALL=C exec "$p" --version </dev/null 2>&1 >&3 3>&-) || :'
    'prefix|    { LC_ALL=C printf -v s %q "${!n}"; } 2>/dev/null'
    'prefix|    { :; }; LC_ALL=C sort f; { :; } 2>/dev/null' 'prefix|    x=$(LC_ALL=C sort f) # { see } 2>/dev/null'
    'prefix|    if LC_ALL=C command sed -u -e "" </dev/null; then x=1; fi'
    'prefix|    "${v[@]}" | LC_ALL=C command sed -e "$s" \'
    'unset|    unset LC_ALL' 'unset|    unset -v x LC_ALL' 'printf -v|    printf -v LC_ALL %s C' 'eval|    eval "LC_ALL=C"'
    '@a|    if [[ ${LC_ALL@a} == *r* ]]; then'
    'declare|    declare LC_ALL' 'typeset|    typeset LC_ALL; :' 'declare|    declare -x LC_ALL'
    'default|    : "${LC_ALL:=C}"' 'default|    echo "${LC_ALL=C}"' 'default|    x=${LC_ALL:=C}'
    'nameref|    local -n __r=LC_ALL; __r=C' 'nameref|    declare -n __r=LC_ALL' "nameref|    typeset -gn r='LC_ALL'"
    'prefix|    x=`LC_ALL=C sort f`' 'plain|    x=`LC_ALL=C`' 'prefix|    coproc LC_ALL=C cat'
    'prefix|    time -p LC_ALL=C sort f' 'prefix|    time LC_ALL=C sort f'
    'arith|    (( LC_ALL = 1 ))' 'arith|    (( LC_ALL++ ))' 'arith|    x=$(( LC_ALL += 2 ))' 'arith|    let LC_ALL=1'
    '|    declare -p LC_ALL' '|    typeset -fp LC_ALL' '|    (( ${#LC_ALL} == 0 ))' '|    (( LC_ALL_N = 1 ))'
    '|    local -n r=LC_ALL_X' '|    : "${LC_ALL:-C}"' '|    x=`env LC_ALL=C sort f`'
    'read|    IFS= read -r LC_ALL <<< C' "read|    IFS= read -r -d '' x LC_ALL < f" '|    IFS= read -r x <<< $LC_ALL'
    'prefix|    LC_ALL=C IFS= read -r x < f; z=1'
    'local|    [[ ${LC_ALL[@]@a} != *r* ]] || local LC_ALL=C' 'local|    [[ ${LC_ALL[@]@a} == *r* ]] && local LC_ALL=C'
    'local|    [[ "$m" == "str" ]] && local LC_ALL=C' 'local|    if [[ "$m" == "str" ]]; then local LC_ALL=C; fi'
    'plain|    : "${LC_ALL[@]@a}"; LC_ALL=C' 'plain|    : ${LC_ALL[@]@a}; LC_ALL=C'
    'prefix|    if [[ ${LC_ALL[@]@a} == *r* ]]; then LC_ALL=C sort f; fi'
    'prefix|    if [[ ${LC_ALL[@]@a} != *r* ]]; then :; else LC_ALL=C sort f; fi'
    'prefix|    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi; LC_ALL=C sort f'
    '*|    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C; LC_ALL=C sort f'
    '|    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C'
    '|    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C __x="" __y=""'
    '|    if [[ ${LC_ALL[@]@a} != *r* ]]; then LC_ALL=C sort f; fi'
    '|    if [[ ${LC_ALL[@]@a} != *r* ]]; then [[ "$m" == "str" ]] && local LC_ALL=C'
    '|    if [[ ${LC_ALL[@]@a} == *r* ]]; then sort f; else LC_ALL=C sort f; fi'
    '|    { x=$(export LC_ALL; exec stat f); } 2>/dev/null || return 1'
    '|x=$(env LC_ALL=C sort f)' '|    exec env LC_ALL=C "${a[@]}" <"$f"' '|    command env LC_ALL=C sed -e "$s" | "$@" \'
    '|    declare -p IFS LC_ALL > "$1.pre" 2>/dev/null || :'
    '|    [[ ${LC_ALL-} != C && ${LC_ALL-} != POSIX ]]' '|    local MY_LC_ALL=1 LC_ALL_X=2' '|    MY_LC_ALL=1'
    '|        LC_ALL=*) echo x ;;' '|    kk.debug "LC_ALL=C is not set"' '|    export LC_ALL'
)
for s in "${GS[@]}"; do
    want=${s%%|*} body=${s#*|}
    blank "$body"
    lc_line "$B" "$body" 0 -
    if [[ $want == '*' ]]; then
        [[ -n $G ]] || bad+=" [want flagged, got '': $body]"
    else
        [[ $G == "$want" ]] || bad+=" [want '$want', got '$G': $body]"
    fi
done
lc_line '    local LC_ALL=C' '' 1 -; [[ -z $G ]] || bad+=" [the guard head's branch flagged]"
lc_line '    local LC_ALL=C; LC_ALL=C sort f' '' 1 -; [[ -n $G ]] || bad+=" [two assignments in a guarded line passed]"
lc_line '    else local LC_ALL=C; fi' '' 0 '    '; [[ -z $G ]] || bad+=" [the else of an == *r* head flagged]"
lc_line '    else local LC_ALL=C; fi' '' 0 -; [[ -n $G ]] || bad+=" [an else of no guard passed]"
lc_line '        else local LC_ALL=C; fi' '' 0 '    '; [[ -n $G ]] || bad+=" [an else at another indentation passed]"
lc_line '    elif [[ ${LC_ALL-} == C ]]; then local LC_ALL=C' '' 0 '    '; [[ -z $G ]] || bad+=" [the elif of an == *r* head flagged]"
lc_line '    elif [[ ${LC_ALL-} == C ]]; then local LC_ALL=C' '' 0 -; [[ -n $G ]] || bad+=" [an elif of no guard passed]"
for s in '    if [[ ${LC_ALL[@]@a} != *r* ]]; then' '    elif [[ ${LC_ALL[@]@a} != *r* ]]; then'; do
    [[ $s =~ $GHEAD_RE ]] || bad+=" [a guard head not seen: $s]"
done
for s in '    if [[ ${LC_ALL[@]@a} == *r* ]]; then' '    if [[ ${LC_ALL[@]@a} != *r* || -n $x ]]; then' \
         '    if [[ ${LC_ALL[@]@a} != *r* && $x ]]; then' '    if [[ ${LC_ALL@a} != *r* ]]; then'; do
    if [[ $s =~ $GHEAD_RE ]]; then bad+=" [taken as a guard head: $s]"; fi
done
if [[ -z $bad ]]; then kt_test_pass "${#GS[@]} sample lines + 7 contexts + 6 heads ok"; else kt_test_fail "${bad# }"; fi

kt_test_start "the scanner on sample functions: the main check and rule G"
# each sample: a function f<N>, its lines split on ~~; want "main G" (1 = flagged)
declare -a SMP=(
    "1 0|IFS= read -r x < \"\$f\""
    "0 1|LC_ALL=C IFS=: read -r a b < f"
    "0 1|{ LC_ALL=C IFS=: read -r a b < f; } 2>/dev/null"
    "0 0|if [[ \${LC_ALL[@]@a} == *r* ]]; then~~IFS= read -r a < f~~else~~LC_ALL=C IFS= read -r a < f~~fi"
    "0 0|if [[ \${LC_ALL[@]@a} != *r* ]]; then~~LC_ALL=C IFS= read -r a < f~~fi"
    "0 0|IFS= read -r -d '' x < f"
    "0 1|local LC_ALL=C~~IFS= read -r a < f"
    "1 0|if [[ \${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi~~IFS= read -r a < f"
    "1 0|[[ \${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C~~while IFS= read -r l; do :; done < f"
    "1 0|if [[ \${LC_ALL[@]@a} != *r* ]]; then~~local LC_ALL=C~~fi~~IFS= read -r a < f"
    "0 1|if [[ \${LC_ALL[@]@a} != *r* ]]; then~~:~~local LC_ALL=C~~fi"
    "0 1|if [[ \${LC_ALL[@]@a} != *r* || -n \$x ]]; then~~local LC_ALL=C~~fi"
    "0 0|if [[ \${LC_ALL[@]@a} == *r* ]]; then~~x=1~~else~~local LC_ALL=C~~fi"
    "0 1|if [[ \${LC_ALL[@]@a} == *r* ]]; then~~local LC_ALL=C~~fi"
    "0 1|if [[ \${LC_ALL[@]@a} == *r* ]]; then~~x=1~~fi~~else~~local LC_ALL=C"
    "0 1|if [[ \${LC_ALL[@]@a} == *r* ]]; then~~if x; then :~~    else local LC_ALL=C; fi~~fi"
    "0 0|if [[ \${LC_ALL[@]@a} == *r* ]]; then :~~elif [[ \${LC_ALL-} == C ]]; then local LC_ALL=C~~else f; return; fi"
    "0 0|if [[ \${LC_ALL[@]@a} == *r* ]]; then \"\$@\"~~elif [ \"\${LC_ALL-}\" = C ]; then~~local LC_ALL=C~~\"\$@\"~~else g; fi"
    "0 1|if [[ \${LC_ALL[@]@a} == *r* ]]; then :~~elif [[ \${LC_ALL-} == C ]]; then local LC_ALL=C~~fi~~local LC_ALL=C"
    "0 1|if x; then :~~elif [[ \${LC_ALL-} == C ]]; then local LC_ALL=C~~fi"
    "0 0|if [[ \${LC_ALL[@]@a} != *r* ]]; then~~{ x=\$(LC_ALL=C command stat f); } 2>/dev/null~~else~~{ x=\$(export LC_ALL; exec stat f); } 2>/dev/null~~fi"
    "0 1|{ :; }; LC_ALL=C sort f; { :; } 2>/dev/null"
    "0 1|unset LC_ALL"
    "0 1|eval \"LC_ALL=C\""
    "0 0|case \$1 in~~LC_ALL=*) echo x ;;~~esac"
    "0 0|cat <<'X'~~  LC_ALL=C sort file~~  IFS= read -r l~~X"
    "0 1|cat <<-X~~\tLC_ALL=C sort file~~\tX~~LC_ALL=C sort g"
    "0 0|echo \"Error: x (read it with \\\$this.F)\" >&2"
    "1 0|IFS= read -rt 2 -d '' v"
    "0 0|kk.debug \"the file can't be read\"; x=1"
    "0 1|x=\$(LC_ALL=C command stat f 2>/dev/null)"
    "0 0|if [[ \${LC_ALL[@]@a} != *r* ]]; then [[ \"\$m\" == \"str\" ]] && local LC_ALL=C~~elif [[ \"\$m\" == \"str\" ]]; then g; fi"
    "0 0|if [[ \${LC_ALL[@]@a} != *r* ]]; then~~if LC_ALL=C command sed -u -e '' </dev/null; then x=1; fi~~elif command env LC_ALL=C sed -u </dev/null; then~~x=1~~fi"
)
FLAG=() GFLAG=() bad='' i=0
for s in "${SMP[@]}"; do
    i=$(( i + 1 ))
    want=${s%%|*} body=${s#*|}
    body=${body//'\t'/$'\t'}
    L=("f$i() {")
    while [[ $body == *'~~'* ]]; do L+=("    ${body%%'~~'*}"); body=${body#*'~~'}; done
    L+=("    $body" "}")
    # (a here-document's tab-indented body: as written, no indent added)
    [[ ${L[*]} == *$'\t'* ]] && L=("${L[@]/#    $'\t'/$'\t'}")
    scan_lines "sample$i"
    got="$([[ -n ${FLAG["sample$i f$i"]+x} ]] && echo 1 || echo 0) $([[ -n ${GFLAG["sample$i f$i"]+x} ]] && echo 1 || echo 0)"
    [[ $got == "$want" ]] || bad+=" [sample $i '${s#*|}': want $want, got $got]"
done
# a `}` line ends the function: a read after it is top level (function ''),
# not pinned by the function's local LC_ALL=C nor filed under its name
FLAG=()
L=("g1() {" "    local LC_ALL=C" "    IFS= read -r a < f" "}" "IFS= read -r top < g")
scan_lines scope1
[[ -n ${FLAG["scope1 "]+x} && -z ${FLAG["scope1 g1"]+x} ]] || bad+=" [a top-level read after a pinned function: flagged=[${!FLAG[*]}]]"
FLAG=()
L=("g2() {" "    :" "}" "x=1; IFS= read -r top < g")
scan_lines scope2
[[ -n ${FLAG["scope2 "]+x} && -z ${FLAG["scope2 g2"]+x} ]] || bad+=" [a top-level read filed under the function before it: flagged=[${!FLAG[*]}]]"
# a guarded pin pins for a function on PINOK (and marks it used)
FLAG=() PINUSE=()
PINOK['pin1 g3']=sample
L=("g3() {" "    [[ \${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C" "    IFS= read -r a < f" "}")
scan_lines pin1
unset 'PINOK[pin1 g3]'
[[ -z ${FLAG["pin1 g3"]+x} && -n ${PINUSE["pin1 g3"]+x} ]] || bad+=" [a guarded pin of a PINOK function: flagged=[${!FLAG[*]}] used=[${!PINUSE[*]}]]"
if [[ -z $bad ]]; then kt_test_pass "${#SMP[@]} samples + 3 scope cases ok"; else kt_test_fail "${bad# }"; fi
FLAG=() GFLAG=() PINUSE=() NSITE=0 NGSITE=0

scan

kt_test_start "every read in a unit file is in the C locale, untimed -d ''/-N, a probe, or on ALLOW with a reason"
out=''
for k in "${!FLAG[@]}"; do
    [[ -n ${ALLOW[$k]+x} ]] || out+="[$k] ${FLAG[$k]}"$'\n'
done
if (( NSITE == 0 )); then
    kt_test_fail "no read site found: the scan root or the pattern is broken"
elif [[ -z $out ]]; then
    kt_test_pass "$NSITE read sites, ${#FLAG[@]} functions on ALLOW, ${#PINUSE[@]} on PINOK"
else
    fail_list "not in the C locale and not on ALLOW (fix it, or add 'FILE FUNCTION' with the reason):" "$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_start "G: every LC_ALL assignment is the one assignment of a guard's non-readonly branch, or on GALLOW"
out=''
for k in "${!GFLAG[@]}"; do
    [[ -n ${GALLOW[$k]+x} ]] || out+="[$k] ${GFLAG[$k]}"$'\n'
done
if [[ -z $out ]]; then
    kt_test_pass "$NGSITE lines with LC_ALL assignments, ${#GFLAG[@]} functions on GALLOW"
else
    fail_list "under a readonly LC_ALL a plain LC_ALL=x aborts, local LC_ALL=x fails with a message, a prefix prints one and ends a set -e shell even in a { ...; } 2>/dev/null group (put it in the non-readonly branch: [[ \${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C, or if [[ \${LC_ALL[@]@a} != *r* ]]; then PREFIX ...; else no prefix (an external tool: env LC_ALL=C TOOL); fi, or add 'FILE FUNCTION' to GALLOW with the reason):" "$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_start "every ALLOW, GALLOW and PINOK entry is still in use (no stale entries)"
out=''
for k in "${!ALLOW[@]}"; do
    [[ -n ${FLAG[$k]+x} ]] || out+="ALLOW $k"$'\n'
done
for k in "${!GALLOW[@]}"; do
    [[ -n ${GFLAG[$k]+x} ]] || out+="GALLOW $k"$'\n'
done
for k in "${!PINOK[@]}"; do
    [[ -n ${PINUSE[$k]+x} ]] || out+="PINOK $k"$'\n'
done
if [[ -z $out ]]; then
    kt_test_pass "${#ALLOW[@]} ALLOW + ${#GALLOW[@]} GALLOW + ${#PINOK[@]} PINOK entries, all in use"
else
    fail_list "stale entries (the line moved, was fixed or the function renamed):" "$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_log "016_ReadLocale.sh completed"
