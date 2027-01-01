#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tjob.sh}../../kbool.sh" || return
kk.unit tjob || return $__kk_unit_rc

# tjob: a list of external tools run one after the other in the background of this shell:
# polled, never waited for in a way that holds it up, with a cancel that kills the tool and
# all it started, a private staging folder that never stays behind, and a watchdog process
# that does both when this shell is gone. Plain functions, no class, no screen. The calls
# and their contracts: "The API" below; README.md.
#
# The comments below say `kfm` for the shell that runs the job: the file manager kfm
# (kcl/fv.fm) is the program these jobs were made for. The names on the disk
# (`.MARK-job-…`, `.MARK-mf-…`) and the messages (`MARK: …`) have the MARK that who runs the
# job gives to tjob.new; the entry in the tools' environment (`__TJOB`) is the unit's own.
# The § and FM-… of the comments: kcl/docs/dev/fm/PLAN.md.
#
# Answers in RESULT and by the status (kcl/README.md 1.1): 0 the value; 1 there is none,
# RESULT ''; 2 a malformed call, RESULT '' and nothing changed. Nothing is ever printed.
# Every call keeps REPLY, and one that has nothing to answer keeps RESULT too, whatever its
# status; the private functions (`tjob._…`) answer each other in REPLY. Locals `__tj_*`
# (tjob._split's `__tjj_*`): an array a caller gives by name has a name that begins with none
# of `__tj`, `__TJ_`, `TJOB_`, `__kk` and is not RESULT, REPLY or IFS (else rc 2:
# tjob._arr). Globals `__TJ_*` (private) and `TJOB_*` (read by who runs a job, written here
# only). set -eu clean.

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The runner's own reads are in the C locale.
tjob._settings() {
    kk.localeDefault
    return 0
}
kk.settings tjob._settings LC_CTYPE || return

# (tpath: the physical path of a held folder; kproc: the tools and their tree, by pid)
kk.uses tpath kproc || return

# ---- state ----------------------------------------------------------------------
# The runner's functions alone write what this paragraph names. Who runs a job reads
# TJOB_STATUS, TJOB_LINES, TJOB_LINES_BATCH, TJOB_SPLIT, TJOB_ENTRIES, TJOB_BYTES and TJOB_MOUNTS here; the
# rest, and any change, by a call ("The API" below). __TJ_JOB the job (keys there; JOB in the comments);
# per batch b: __TJ_O[b] its first word in __TJ_A (every batch's words), __TJ_N[b] its
# word count, __TJ_W[b] its weight (entries), __TJ_Q[b] its kind (tjob._add), __TJ_LF[b] who
# gets its lines (tjob.add -l; '' none), TJOB_STATUS[b] its status, __TJ_ST[b] / __TJ_EN[b] the polls it started and ended in; TJOB_LINES[] the kept
# lines, TJOB_LINES_BATCH[] their batches; per scanned item k: TJOB_ENTRIES[k] / TJOB_BYTES[k] / TJOB_MOUNTS[k] its
# entries, bytes, another device inside; __TJ_I / __TJ_IP the scanned items' indexes
# and paths; TJOB_SPLIT the splitter's starts; __TJ_K the counter of the names the runner makes
# (`.MARK-job-…`, `.MARK-mf-…`, `m-K`). Knobs: __TJ_SB
# stdbuf ('' detect once, 0 no, 1 yes, 2 its library __TJ_SBL alone: tjob._sbon), __TJ_PF `find -printf` ('' probe once,
# 0, 1), __TJ_FG find is GNU's ('' probe once, 0, 1), __TJ_MN / __TJ_MB the splitter's limits (200 items, 65536 bytes), __TJ_LMAX the
# lines kept (1000), __TJ_PS non-empty: a cancel reads the tree with ps (the tests' seams).
# __TJ_OF[b] the file batch b's stdout goes
# to (tjob.add -o; '' the pipe), __TJ_LV[b] 1 when it is read while the batch runs (tjob.live);
# __TJ_WP / __TJ_WE a last job's watchdog still at work after tjob.end
# (its pid, the time by which it ends: the next one waits for it); __TJ_WK 1 once its USR1 came (tjob._wait).
# Per batch __TJ_CD[b] / __TJ_CH[b] the folder it runs in
# and the fd that folder must be (tjob.add -c, tjob._cd; '' none), __TJ_CK[b] 1:
# tjob.add -k, __TJ_FI[b] the fds of its -f (tjob._fds), __TJ_HO[b] / __TJ_HC[b] / __TJ_HF[b] the function of its -P / -p / -q; __TJ_FDP the folder of the
# fd paths (/dev/fd; a seam), __TJ_FD whether they name a folder here (tjob._fd), __TJ_HP[FD] the
# physical path kept with a held fd where they do not (tjob.hold); __TJ_SES how a tool loses the
# terminal (tjob.new -t; empty: not asked yet, tjob._session; else the word of tjob.get session and the
# words of the prefix, or '' alone: no way here), __TJ_PL the program perl runs as one of them; per scan
# batch __TJ_SI[b] / __TJ_SN[b] its first item (into __TJ_I) and their count, __TJ_ZC[b] the
# item starts it printed (tjob.scan, tjob._rec)
declare -g __TJ_FDP=/dev/fd
declare -gA __TJ_JOB=([st]=idle)
declare -gA __TJ_HP
__TJ_HP+=()
declare -ga __TJ_CK
__TJ_CK+=()
declare -ga TJOB_STATUS=() TJOB_LINES=() TJOB_LINES_BATCH=() TJOB_ENTRIES=() TJOB_BYTES=() TJOB_MOUNTS=() TJOB_SPLIT=()
declare -ga __TJ_A __TJ_O __TJ_N __TJ_W __TJ_Q __TJ_ST __TJ_EN \
    __TJ_I __TJ_IP __TJ_OF __TJ_CD __TJ_CH __TJ_SI __TJ_SN __TJ_ZC __TJ_LV __TJ_LF __TJ_HO __TJ_HC __TJ_HF __TJ_FI
declare -g __TJ_K=0 __TJ_SB='' __TJ_SBL='' __TJ_PF='' __TJ_FG='' __TJ_MN=200 __TJ_MB=65536 __TJ_LMAX=1000 __TJ_PS='' __TJ_FD='' __TJ_WP='' __TJ_WE=0
__TJ_A+=() __TJ_O+=() __TJ_N+=() __TJ_W+=() __TJ_Q+=() __TJ_ST+=() __TJ_EN+=()
declare -g __TJ_WK=0
# 1: bash before 5.2 (on Linux: tjob._hears), whose timed read can lose its timeout: tjob.guard tells the watchdog
declare -g __TJ_NG=$(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 502 )); if [[ $OSTYPE != linux* ]]; then __TJ_NG=0; fi
__TJ_I+=() __TJ_IP+=()
__TJ_OF+=()
__TJ_CD+=() __TJ_CH+=() __TJ_SI+=() __TJ_SN+=() __TJ_ZC+=() __TJ_LV+=() __TJ_LF+=()
__TJ_HO+=() __TJ_HC+=() __TJ_HF+=() __TJ_FI+=()
declare -ga __TJ_SES=()
# (perl's own setsid: a session of its own, then the tool, never through a shell; one that cannot start is said
# with its name, with the status a shell gives it. A batch runs in any folder, also a foreign one: relative
# entries leave @INC first, before anything is loaded — `no warnings` loads a module too —, and the
# caller's -w says nothing into the batch's lines)
declare -g __TJ_PL='BEGIN { @INC = grep { m{^/} } @INC } no warnings; use POSIX (); POSIX::setsid(); exec { $ARGV[0] } @ARGV; my $e = $! + 0; print STDERR "$ARGV[0]: $!\n"; exit($e == POSIX::ENOENT() ? 127 : 126)'

# ---- the job runner (stage 15, PLAN §6.2 S4 S5 S9-S12, §6.3, Q3) -----------------------
# A job is a list of batches, each ONE tool run (an argv: TOOL ARGS…, TOOL
# found on PATH — `type -P` first: not found, 127 and nothing run; never a
# word with `=` or a leading `-`), run one after the other from this
# process, each as
#   exec {fd}< <(kproc.closeFds; exec env __TJOB=TAG LC_ALL=C MSYS=winsymlinks:nativestrict
#       CYGWIN=winsymlinks:nativestrict [PREFIX] [stdbuf -oL] TOOL ARGS… 2>&1 </dev/null)
# — S9 stdin /dev/null and none of kfm's other fds (the terminal, the
# reader's pipes, the watchdog's), S10 the C locale, S11 links as links;
# `stdbuf -oL` for a tool's batch where there is one to use (tjob._sbon: not on macOS)
# (§6.3's table: it moves GNU cp's `-v` line before the data; detected once,
# __TJ_SB). PREFIX, in a job of tjob.new -t: the tool in a session of its
# own, without a controlling terminal (`setsid`, else perl: tjob._session;
# not for a scan's batches). The pid is the tool's (the substitution execs env,
# env the prefix or stdbuf, each the next one: none of them forks). Its output (stdout and stderr) is read by tjob.poll
# in the C locale with the rules for bash < 5.3
# (`-d '' -n 4096` slices, the lines cut in bash: an LF is a plain byte
# stored before any timeout check, a lone UTF-8 lead byte at a slice's end a
# byte like any other). In a job with a staging folder the stdout of a
# scan's finds and of a cp -v goes to a file of the job's own instead, read
# while it grows (__TJ_LV, tjob.live, tjob._tail: bash reads a pipe a byte
# a system call, a file in blocks); stderr stays in the pipe, whose end is
# still the tool's end. At the end of its pipe the tool is waited for BY PID
# (S12, tjob._wait) once it is gone — one that closed its output and runs
# on is looked at again by the next polls (headless: the wait blocks) — and
# the next batch starts in the same poll (chained, critic M9). Who polls:
# tjob.run itself, or a function of the job's owner (tjob.onWait; kfm's, with
# its box). Progress is display only (critic H1): no
# decision reads it.
# Forks: in a poll only a chained batch's start (the substitution, `env`
# looked up by bash, the tool by env); outside the polls the first batch's
# start, the watchdog per job, `mkdir` / `chmod` / `rm -rf` of the staging
# folder, the trial run of tjob.new -t once a session, the `find -printf` probe once a session, `ps` per round of a
# cancel's tree freeze where there is no /proc/PID/stat.
#
# The API (stages 17-20 call these; one job at a time; each returns, none
# exits; a job is open from tjob.new to tjob.end):
# (kfm calls tjob.new, tjob.stage, tjob.run and tjob.end by its own jobNew, jobStage,
# jobRun and jobEnd, which add its box and its jail)
#   tjob.new [-s] [-t] [-m MARK]  a job, the options in any order. rc 1: a job is open; 2: another word,
#                -t twice, or a MARK that is not 1 to 32
#                ASCII letters, digits, `_` and `-`, the first no `-`. MARK (`kcl`) is in the names
#                on the disk and in the messages. -s: the job stops after the first tool's batch that
#                fails (tjob.run's rc 2); without: a failing batch is recorded
#                and the next one runs (§5.5 "an entry gone: that item's
#                error, the job goes on"; §6.8 lists them at the end: stage 16).
#                -t: the tools have no terminal: each batch of tjob.add and tjob.batches (-i too; not a
#                scan's, not tjob.tool) runs in a session of its own, so /dev/tty cannot be opened;
#                tjob.get session says how: setsid, perl, '' no way here (the tool runs as without -t)
#   tjob.onWait [FUNC]     who drives a run's polls: once its first batch runs, and
#                only if the job still does then, FUNC is called and returns when it is
#                over; it polls by tjob.poll and may cancel by tjob.cancel. A
#                job that still runs then, or without FUNC, is polled by tjob.run
#   tjob.onRemove [FUNC]   `FUNC PATH` is called for a staging folder of which
#                the runner's own ways to remove it have left something
#                (tjob._rm), by the watchdog too: only before that is started
#   tjob.stage T           the staging folder T/.MARK-job-PID-K (S4: on T's
#                file system; `mkdir` without -p, so never one that was
#                there), the watchdog started. rc 0, RESULT = its path (JOB[stage]);
#                rc 1, tjob.get why: busy (one made, or no open job), notdir, mkdir; 2: T is no
#                absolute path (`/…`, or `X:/…` on the Windows runtimes): all that holds and removes
#                the folder has its path, and after a `cd` a relative one would be another's
#   tjob.stage -p [T]      the same, a private one: made with mode 700 (where the file system has modes).
#                Without T: in $TMPDIR when that is an absolute path of a folder that can be written,
#                else /tmp. rc 2 also an empty T, a word after it
#   tjob.scan [-d HOW] ITEMS [TOP]  the pre-scan (§6.3 step 1): scan batches of
#                `find -P` over the paths in the array ITEMS (by name), run at
#                once like any batch (the box shows `Scanning…`; cancel works);
#                HOW the stat that reads a device where find has no -printf.
#                RESULT = the first scan batch's status that is not 0, or 0
#   tjob.split ITEMS [N [B]]  the splitter: TJOB_SPLIT = the batches' first
#                indexes into ITEMS, then its length; RESULT = how many batches
#   tjob.batches [-s] PRE POST ITEMS  the batches over ITEMS; RESULT = the first one's number
#   tjob.add [-w W] [-c DIR FD] [-k] [-o FILE] [-f FD [-f FD]] [-i] [-l FUNC] [-P FUNC] [-p FUNC] [-q FUNC] [--]
#                TOOL ARGS…
#                one batch (the options: there), RESULT = its number; of an open job that does not
#                run, or by its own work function
#   tjob.run               the batches not run yet (each below); RESULT = how many tools have failed
#   tjob.end               the job closed: the staging folder removed
#                (tjob._rm), the watchdog stopped. rc 0; 1 the folder is
#                still there (tjob.get why: kept, refused; stuck: left to the
#                watchdog). The results stay until the next tjob.new
#   tjob.get KEY           RESULT = state, stage, mfd, lost, ents, dirs, sm, lines, fail, why or session
#   tjob.state ARR         what one drawing of the job needs, into an array
#   tjob.silent            RESULT = how long the batch has been silent
#   tjob.count             RESULT = the number of batches
#   tjob.toolOf B          RESULT = the name of batch B's tool, REPLY = info (tjob.add -i) or ''
#   tjob.isOpen, tjob.isReady, tjob.isRunning, tjob.isCancelled  is there a job; may a run be added and started; does
#                it run; was it cancelled
#   tjob.progress N [M]        a work function's `N of M`; tjob.progressBase the inner batches' zero
#   tjob.work FN, tjob.workAdd FN  work in this process, a part a poll ("verify and errors")
#   tjob.keep [0|1]        a cancel leaves the staging folder to tjob.end, or not
#   tjob.moved DIR         T has another path by now
#   tjob.sink, tjob.folder       a file, the folder for the job's own output (RESULT)
# Without an open job each of them does nothing: rc 0 of tjob.cancel, tjob.poll, tjob.progress,
# tjob.progressBase and tjob.end (a clean-up may call them at any time), else the rc each one names
# Results: TJOB_STATUS[b] the status of batch b (never 0 for one that a cancel found running: 137 then;
# wait's: 128+N killed by signal N,
# 126 could not start, 127 no TOOL on PATH, 254 lost by bash: tjob._wait; '' a tool a cancel could not
# kill; JOB[stuck] the pids of the tree a cancel left alive, the tool's first
# when it is one of them); TJOB_LINES[] the tool lines that are not progress lines
# (tjob._line: its messages, control characters `?`, at most __TJ_LMAX,
# JOB[lost] the rest), TJOB_LINES_BATCH[] their batches; JOB[fail] the tools' failed
# batches. JOB (keys): st idle | new | run | done | stop | cancel; ow, or the
# functions of tjob.onWait and tjob.onRemove; stop (-s); b the next batch; q the running batch's __TJ_Q (0 a tool's, 1 a
# scan's, 2 an inner one, 3 a work batch, 4 an inner one with a FUNC for its lines) and lf its __TJ_LF; n the progress
# lines; dirs the folders the scan saw (sm 1); tw / dw the weight of all batches / of those done; ents, sj, sd the
# scan's; polls, more (a poll
# stopped on its budget), act (the last output, start or end of a batch, us);
# buf, sfd and sbuf (the live output file's fd
# and its line not ended yet), cur (the last progress line); pid, fd,
# tool the running batch; wk a work batch's function while it runs, iw 1 while a poll
# is in it (it may add batches), wn / wm
# its progress (tjob.progress); m0 the weight done before a manifest (tjob.progressBase); mfd
# the manifests' folder (tjob.folder); stuck; wpid, wfd, own the watchdog
# and kfm's pid, usr the caller's trap for USR1 (tjob._usr);
# mark the job's tag, `__TJOB=mark` in its tools' environment (see
# tjob._sweep); nm the MARK of its names and messages (tjob.new -m); why the word of the last
# tjob.stage or tjob.end that failed ('' it did not);
# stage, T; keep 1 a cancel leaves the staging folder (tjob.keep); session the word of the way the tools
# lose the terminal ('' the job has none, or no tjob.new -t).

# tjob._arr NAME A — rc 0: NAME, given by a caller, is the name of an array of the kind A
# (`a` indexed; `A` associative, and not readonly: ARR of tjob.state is written) and none of
# the unit's own names nor of its locals (they would hide it, or it them). An array without
# an element tells its kind too, but not on bash 5.1: any variable that is there passes for an
# empty list there, and one asked to be associative is tried with a key, which an indexed
# one takes for the number 0
tjob._arr() {
    local -
    set +u
    if ! kk._is_ident "${1-}" || [[ $1 == __tj* || $1 == __TJ_* || $1 == TJOB_* || $1 == __kk* || $1 == RESULT || $1 == REPLY || $1 == IFS ]]; then return 1; fi
    local -n __tj_ar=$1
    local __tj_at=${__tj_ar@a}${__tj_ar[*]@a} __tj_ax=''
    # (cut, not matched: a nocasematch of the caller's takes `a` for `A`)
    if [ "${__tj_at%%"$2"*}" != "$__tj_at" ]; then [[ $2 != A || $__tj_at != *r* ]]; return; fi
    if (( BASH_VERSINFO[0] > 5 || BASH_VERSINFO[1] > 1 || ${#__tj_ar[@]} )) || [[ -n $__tj_at ]] || ! declare -p "$1" >/dev/null 2>&1; then return 1; fi
    if [ "$2" = a ]; then return 0; fi
    # (by printf -v: to a readonly one, empty, it is only a status, where an assignment ends the caller's function too)
    printf -v '__tj_ar[__tj_ax]' %s 1 2>/dev/null || return 1
    __tj_at=${!__tj_ar[*]}
    unset '__tj_ar[__tj_ax]'
    [[ $__tj_at == __tj_ax ]]
}
# tjob._list NAME — rc 0: such an indexed array without a hole (0 … n-1), ITEMS of a call
tjob._list() {
    tjob._arr "${1-}" a || return 1
    local -n __tj_ar=$1
    local -a __tj_ax=()
    __tj_ax=(${__tj_ar[@]+"${!__tj_ar[@]}"})
    if (( ${#__tj_ax[@]} )) && (( __tj_ax[${#__tj_ax[@]} - 1] != ${#__tj_ax[@]} - 1 )); then return 1; fi
}
# tjob._num V — rc 0: V is a number, digits only and no more than an int64 holds in any case (18)
tjob._num() { [[ -n ${1-} && $1 != *[!0123456789]* && ${#1} -le 18 ]]; }
# tjob._abs P — rc 0: P is an absolute path, `/…`, or `X:/…` on the Windows runtimes
tjob._abs() {
    [[ ${1-} == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ${1-} == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ) ]]
}
# tjob._word W — rc 0: W can be the TOOL of a batch: no word that env takes for its own (an
# option, NAME=VALUE), not empty
tjob._word() { [[ -n ${1-} && $1 != -* && $1 != *=* ]]; }

# tjob._find NAME — REPLY = the program NAME for the prefix of tjob.new -t: on the Windows runtimes the one
# beside bash, else in /usr/bin (the runtime's own: a native perl.exe first on PATH has no setsid), elsewhere the
# first on PATH. A path that env would take for an assignment or that a batch's `cd` would change is passed
# over. rc 1: none. No fork (a seam: a test gives other programs)
tjob._find() {
    local __tj_p __tj_d
    REPLY=''
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __tj_p=''
        if [[ ${BASH-} == */* ]]; then __tj_p=${BASH%/*}; fi
        for __tj_d in "$__tj_p" /usr/bin; do
            if [[ -n $__tj_d && ( -f $__tj_d/$1 || -f $__tj_d/$1.exe ) ]] && tjob._abs "$__tj_d/$1" && tjob._word "$__tj_d/$1"; then REPLY=$__tj_d/$1; break; fi
        done
    else
        __tj_p=${PATH-}:
        while [[ -z $REPLY && -n $__tj_p ]]; do
            __tj_d=${__tj_p%%:*} __tj_p=${__tj_p#*:}
            if [[ -f $__tj_d/$1 && -x $__tj_d/$1 ]] && tjob._abs "$__tj_d/$1" && tjob._word "$__tj_d/$1"; then REPLY=$__tj_d/$1; fi
        done
    fi
    [[ -n $REPLY ]]
}
# tjob._session — __TJ_SES filled, once a session: the first of `setsid` and perl that works here, asked by
# running it (`PREFIX true`, status 0 and not a word: a perl without POSIX, or a PERL5OPT that names a module
# that is not there, would end every batch with 2, and what it says would be among every batch's lines);
# neither: (''). The trial is a $( ): its process leads no process group,
# as a batch's leads none, so setsid does not fork. One fork a program tried, never in a poll. (kcl/tremote starts its ssh
# by __TJ_SES too, and asks by tjob._abs and tjob._word)
tjob._session() {
    local __tj_n __tj_o REPLY=''
    local -a __tj_c=()
    if (( ${#__TJ_SES[@]} )); then return 0; fi
    for __tj_n in setsid perl; do
        tjob._find "$__tj_n" || continue
        __tj_c=("$REPLY")
        if [ "$__tj_n" = perl ]; then __tj_c+=(-e "$__TJ_PL"); fi
        if __tj_o=$(exec env LC_ALL=C "${__tj_c[@]}" true </dev/null 2>&1) && [[ -z $__tj_o ]]; then __TJ_SES=("$__tj_n" "${__tj_c[@]}"); return 0; fi
    done
    __TJ_SES=('')
}

# tjob.new [-s] [-t] [-m MARK] — see above. RESULT kept; '' when it fails
tjob.new() {
    local __tj_s=0 __tj_t=0 __tj_m=kcl
    while (( $# )); do
        if [ "$1" = -s ]; then __tj_s=1; shift
        elif [ "$1" = -t ] && (( ! __tj_t )); then __tj_t=1; shift
        elif [ "$1" = -m ] && (( $# > 1 )); then __tj_m=$2; shift 2
        else RESULT=''; return 2; fi
    done
    if [[ -z $__tj_m || ${#__tj_m} -gt 32 || $__tj_m == -* || $__tj_m == *[![:ascii:]]* \
        || $__tj_m == *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-]* ]]; then RESULT=''; return 2; fi
    if tjob.isOpen; then RESULT=''; return 1; fi
    __TJ_JOB=([st]=new [ow]='' [or]='' [stop]=$__tj_s [b]=0 [q]=0 [n]=0 [tw]=0 [dw]=0 [ents]='' [sj]=-1 [sd]='' [polls]=0
        [sfd]='' [sbuf]='' [more]=0 [act]=0 [fail]=0 [lost]=0 [buf]='' [cur]='' [pid]='' [fd]='' [tool]='' [stuck]=''
        [wpid]='' [wfd]='' [own]='' [stage]='' [T]='' [session]='' [m0]=0 [wk]='' [wn]=0 [wm]=0 [mfd]='' [keep]=0 [usr]='' [iw]='' [lf]='' [td]='' [sm]=0 [sb]='' [dirs]=0 [nm]=$__tj_m [why]=''
        [mark]=$BASHPID-${EPOCHREALTIME//[!0123456789]/}-${SRANDOM:-$RANDOM}$RANDOM$RANDOM)
    __TJ_A=() __TJ_O=() __TJ_N=() __TJ_W=() __TJ_Q=() TJOB_STATUS=() __TJ_ST=() __TJ_EN=()
    TJOB_LINES=() TJOB_LINES_BATCH=() TJOB_ENTRIES=() TJOB_BYTES=() TJOB_MOUNTS=() __TJ_I=() __TJ_IP=() __TJ_OF=()
    __TJ_CD=() __TJ_CH=() __TJ_CK=() __TJ_LV=() __TJ_LF=() __TJ_HO=() __TJ_HC=() __TJ_HF=() __TJ_FI=()
    if (( __tj_t )); then tjob._session; __TJ_JOB[session]=${__TJ_SES[0]}; fi
}

# tjob.onWait [FUNC], tjob.onRemove [FUNC] — see above; '' or nothing: none (as
# in a new job). REPLY and RESULT kept. rc 2, nothing changed: no function FUNC, no
# job, one that runs; tjob.onRemove: the watchdog is there and would not know
tjob.onWait() {
    if [[ -n ${1-} ]] && ! declare -F -- "$1" >/dev/null || ! tjob.isOpen || tjob.isRunning; then return 2; fi
    __TJ_JOB[ow]=${1-}
}
tjob.onRemove() {
    if [[ -n ${1-} ]] && ! declare -F -- "$1" >/dev/null || ! tjob.isOpen || tjob.isRunning || [[ -n ${__TJ_JOB[wfd]} ]]; then return 2; fi
    __TJ_JOB[or]=${1-}
}

# tjob.get KEY — RESULT = what the job knows, for who runs it: stage the
# staging folder ('' none, or removed), mfd its own folder in that (tjob.folder;
# '' none made), state its st (idle, new, run, done, stop, cancel), lines the progress
# lines so far, lost the lines TJOB_LINES had no room for, the last scan's ents
# (entries), dirs (folders) and sm (the way it was read: tjob.scan), fail how many tools have
# failed, why the word of the last tjob.stage (busy, notdir, mkdir) or tjob.end (kept, refused, stuck)
# that failed, '' when it did not, session how the job's tools lose the terminal (setsid, perl, ''
# they do not: tjob.new -t).
# With no open job the last one's. rc 2: another KEY. No fork
tjob.get() {
    RESULT=''
    if [[ -z ${1-} || $1 == *' '* || ' state stage mfd lost ents dirs sm lines fail why session ' != *" $1 "* ]]; then return 2; fi
    if [ "$1" = state ]; then RESULT=${__TJ_JOB[st]:-idle}; elif [ "$1" = lines ]; then RESULT=${__TJ_JOB[n]-}; else RESULT=${__TJ_JOB[$1]-}; fi
}
# tjob.state ARR — what a drawing of the job shows, into the associative array ARR
# (by name; emptied first). kind: what the running batch is (after the last one:
# what that was): tool, scan (a pre-scan's), inner (-i), work (a work function), own
# (-i with a function for its lines). n of of: how far the job is: a tool's the progress lines,
# at least the weight of the batches done, at most the job's weight; a scan's the
# items reached; an inner one's the weight done, both since tjob.progressBase; a
# work batch's what tjob.progress said. b the running batch's number, cur the last
# progress line, lines how many there were, ents the entries of the last scan so far.
# REPLY and RESULT kept. rc 2, nothing changed: ARR no associative array that can be written. No fork
tjob.state() {
    tjob._arr "${1-}" A || return 2
    local -n __tj_js=$1
    local __tj_n=${__TJ_JOB[n]-0} __tj_m=${__TJ_JOB[tw]-0} __tj_k=tool
    if [ "${__TJ_JOB[q]-}" = 1 ]; then __tj_k=scan __tj_n=$(( __TJ_JOB[sj] + 1 )) __tj_m=${#__TJ_I[@]}
    elif [ "${__TJ_JOB[q]-}" = 2 ]; then __tj_k=inner __tj_n=$(( __TJ_JOB[dw] - __TJ_JOB[m0] )) __tj_m=$(( __tj_m - __TJ_JOB[m0] ))
    elif [ "${__TJ_JOB[q]-}" = 3 ]; then
        __tj_k=work __tj_n=${__TJ_JOB[wn]:-0} __tj_m=${__TJ_JOB[wm]:-0}
        if (( __tj_n > __tj_m )); then __tj_m=$__tj_n; fi
    elif [ "${__TJ_JOB[q]-}" = 4 ]; then __tj_k=own
    else
        if (( __tj_n < ${__TJ_JOB[dw]:-0} )); then __tj_n=${__TJ_JOB[dw]}; fi
        if (( __tj_n > __tj_m )); then __tj_n=$__tj_m; fi
    fi
    __tj_js=()
    __tj_js[kind]=$__tj_k __tj_js[n]=$__tj_n __tj_js[of]=$__tj_m __tj_js[b]=${__TJ_JOB[b]-0} __tj_js[cur]=${__TJ_JOB[cur]-}
    __tj_js[lines]=${__TJ_JOB[n]-0} __tj_js[ents]=${__TJ_JOB[ents]-}
}
# tjob.silent — RESULT = the microseconds since the running batch's last output, start or
# end (below 0: the clock was set back). rc 1: the last poll stopped on its
# budget (there may be more at once), or no job is open. No fork
tjob.silent() {
    RESULT=''
    if ! tjob.isOpen || (( ${__TJ_JOB[more]:-0} )); then return 1; fi
    RESULT=$(( ${EPOCHREALTIME//[!0123456789]/} - ${__TJ_JOB[act]:-0} ))
}
# tjob.guard [SECONDS] — a read with a timeout of SECONDS (as read -t takes it) comes next; without a word: it is
# over. bash before 5.2 times a read by an alarm, and one that comes while bash takes note of a child's end is
# lost: the read then waits for ever. So there (Linux) the watchdog is told, and ends a read that is 1 to 2 s
# over its time by USR1 (tjob._dog); elsewhere, and without a watchdog, nothing. RESULT and REPLY kept, no fork.
# rc 2: no such number
tjob.guard() {
    if (( $# )) && [[ $1 != *[0123456789]* || $1 == *[!0123456789.]* || $1 == *.*.* || ${#1} -gt 9 ]]; then return 2; fi
    if (( ! __TJ_NG )) || [[ -z ${__TJ_JOB[wfd]-} ]]; then return 0; fi
    local RESULT='' REPLY=''
    if (( $# )); then tjob._wd "r 0${1%%.*}"; else tjob._wd r; fi
}
# tjob.count — RESULT = the job's number of batches (with no open job the last one's). Which
# number a batch has, tjob.add tells
tjob.count() { RESULT=${#__TJ_O[@]}; }
# tjob.toolOf B — RESULT = the name, without its folder, of the tool of batch B: what is run (of a scan's batch
# `find`); `env` is passed over with its options `-i`, `-`, `-u NAME`, `--` and its NAME=VALUE words, but is
# the answer itself before any other option (`-S`) or with no tool after it. REPLY = info for a batch added with
# -i (with -l too), else '' — the one call that answers in REPLY too. Also after tjob.end, until the next
# tjob.new. rc 1: a work batch, which runs no tool; 2: B is no number of a batch. RESULT and REPLY '' then. No fork
tjob.toolOf() {
    local __tj_b __tj_i __tj_n __tj_j __tj_o __tj_w
    RESULT='' REPLY=''
    if ! tjob._num "${1-}" || (( 10#$1 >= ${#__TJ_O[@]} )); then return 2; fi
    __tj_b=$(( 10#$1 ))
    if (( __TJ_Q[__tj_b] == 3 )); then return 1; fi
    if (( __TJ_Q[__tj_b] == 2 || __TJ_Q[__tj_b] == 4 )); then REPLY=info; fi
    __tj_i=${__TJ_O[__tj_b]}
    __tj_n=$(( __tj_i + __TJ_N[__tj_b] ))
    __tj_w=${__TJ_A[__tj_i]##*/}
    while [ "$__tj_w" = env ]; do
        __tj_o=1
        for (( __tj_j = __tj_i + 1; __tj_j < __tj_n; __tj_j++ )); do
            __tj_w=${__TJ_A[__tj_j]}
            if (( __tj_o )) && [[ $__tj_w == -* ]]; then
                if [ "$__tj_w" = -u ]; then __tj_j=$(( __tj_j + 1 ))
                elif [ "$__tj_w" = -- ]; then __tj_o=0
                elif ! { [ "$__tj_w" = -i ] || [ "$__tj_w" = - ] || [ "${__tj_w:0:2}" = -u ]; }; then __tj_j=$__tj_n; break
                fi
            elif [[ $__tj_w == *=* ]]; then __tj_o=0
            else break; fi
        done
        if (( __tj_j >= __tj_n )); then __tj_w=env; break; fi
        __tj_i=$__tj_j __tj_w=${__TJ_A[__tj_j]##*/}
    done
    RESULT=$__tj_w
}
# tjob.isOpen — rc 0: there is a job, from tjob.new to tjob.end (new,
# running, done, stopped or cancelled). REPLY and RESULT kept, as by the next three
tjob.isOpen() { ! [ "${__TJ_JOB[st]:-idle}" = idle ]; }
# tjob.isRunning — rc 0: a batch of the job runs (one test: asked at every idle tick)
tjob.isRunning() { [ "${__TJ_JOB[st]-}" = run ]; }
# tjob.isCancelled — rc 0: the job was cancelled (it runs no batch any more)
tjob.isCancelled() { [ "${__TJ_JOB[st]-}" = cancel ]; }
# tjob.isReady — rc 0: a job is open, does not run, and no batch of it waits
tjob.isReady() { tjob._open && (( __TJ_JOB[b] >= ${#__TJ_O[@]} )); }
# tjob._open — rc 0: a job is open and not running (st new, done, stop)
tjob._open() { [[ ${__TJ_JOB[st]:-idle} == new || ${__TJ_JOB[st]} == done || ${__TJ_JOB[st]} == stop ]]; }

# tjob.add [-w W] [-c DIR FD] [-k] [-o FILE] [-f FD [-f FD]] [-i] [-l FUNC] [-P FUNC] [-p FUNC]
# [-q FUNC] [--] TOOL ARGS… — one batch appended, RESULT = its number, to a job that is new,
# done or stopped, or, by a work function (tjob.work), to the one that runs it:
# the batches run after that function is done. The options, in any order:
#   -w W       its weight in `n of N`, a number of at most 18 digits (default 1)
#   -c DIR FD  it runs in the folder DIR, which must then be the folder the fd
#              FD holds (tjob._cd: else not run, status 125), its operands
#              relative to it (stage 17)
#   -k         they are the tool's as they are, none held nor taken out (a
#              copy's: tjob._cd)
#   -o FILE    its stdout goes to FILE, a plain file that is there, by its absolute path
#              (tjob.sink), not into the job's lines; its stderr does
#   -f FD      the open fd FD of this shell is the tool's fd 3, that of a second -f its fd 4, whatever they are
#              here; no other batch gets them, nor the watchdog. They are taken when the batch starts: one
#              closed by then, the tool is not run, status 125
#   -i         an inner batch, one of the job's own questions (a find, a
#              stat): a status that is not 0 is no failure of the job (RESULT of
#              tjob.run, -s), and no stdbuf; the box says `Verifying…`
#   -l FUNC    `FUNC LINE` is called with each of its lines (a poll does it: no
#              fork, no event); rc 1: not one of FUNC's lines, kept in TJOB_LINES as a
#              message. With -i the box says `Counting…`
#   -P FUNC, -p FUNC, -q FUNC  `FUNC B ARGV [FD]` is called in the batch's own process
#              before its tool: B the batch's number, ARGV the name of the array with
#              the tool's words (it may take operands out; the name begins with
#              `__tj_a`: no local of FUNC's), FD the fd of -c, for -q. The order
#              there: the watchdog told; -P (every fd of kfm's still open, but stdin /dev/null); the fds
#              closed but the one of -c; stderr to the job's lines, stdin /dev/null;
#              -p (an fd opened by it reaches the tool); the folder of -c entered,
#              its operands held; -q (with -c only); -o's file opened; the fds of -f at 3 and 4; the tool.
#              A status that is not 0, no word left, or a FUNC that does not return (`exit`,
#              whatever its status, `set -e`, `${x?}`): the tool is not run, status
#              125 (tjob._hook). What FUNC prints is among the batch's lines. It must not
#              `exec` a program nor set an EXIT trap: its status would pass for the tool's
# rc 2, nothing added: a W that is no number, no DIR,
# FD or FILE, an FD that is no number, not open or not on a folder (where that can be told), a FILE that is no
# absolute path (the tool may run in another folder), an FD of -f that is no number or not open, a third -f, no function FUNC, -q without -c, no TOOL, a TOOL with `=` or
# a leading `-` (env would take it for its own), no open job, one that was
# cancelled, one that runs (but for its work function)
tjob.add() {
    local __tj_w=1 __tj_cd='' __tj_ch='' __tj_ck='' __tj_of='' __tj_lf='' __tj_q=0 __tj_b __tj_ho='' __tj_hc='' __tj_hf='' __tj_fi=''
    RESULT=''
    while :; do
        if [ "${1-}" = -w ]; then
            if ! tjob._num "${2-}"; then return 2; fi
            __tj_w=$(( 10#$2 )); shift 2
        elif [ "${1-}" = -c ]; then __tj_cd=${2-} __tj_ch=${3-}; shift 3 || return 2
            if [[ -z $__tj_cd ]] || ! tjob._dirfd "$__tj_ch"; then return 2; fi
        elif [ "${1-}" = -k ]; then __tj_ck=1; shift
        elif [ "${1-}" = -i ]; then __tj_q=2; shift
        elif [ "${1-}" = -o ]; then
            if ! tjob._abs "${2-}"; then return 2; fi
            __tj_of=$2; shift 2
        elif [ "${1-}" = -f ]; then
            if ! tjob._isFd "${2-}" || [[ $__tj_fi == *' '* ]]; then return 2; fi
            __tj_fi+=${__tj_fi:+ }$2; shift 2
        elif [ "${1-}" = -l ]; then
            if [[ -z ${2-} ]] || ! declare -F -- "$2" >/dev/null; then return 2; fi
            __tj_lf=$2; shift 2
        elif [ "${1-}" = -P ] || [ "${1-}" = -p ] || [ "${1-}" = -q ]; then
            if [[ -z ${2-} ]] || ! declare -F -- "$2" >/dev/null; then return 2; fi
            if [ "$1" = -P ]; then __tj_ho=$2; elif [ "$1" = -p ]; then __tj_hc=$2; else __tj_hf=$2; fi
            shift 2
        else break; fi
    done
    if [[ -n $__tj_hf && -z $__tj_cd ]]; then return 2; fi
    if [ "${1-}" = -- ]; then shift; fi
    if ! tjob._word "${1-}" || ! tjob._may || (( __TJ_JOB[tw] > 9223372036854775807 - __tj_w )); then return 2; fi
    if [[ -n $__tj_lf ]] && (( __tj_q )); then __tj_q=4; fi
    tjob._add "$__tj_q" "$__tj_w" "$@"
    __tj_b=$(( ${#__TJ_O[@]} - 1 ))
    if [[ -n $__tj_cd ]]; then __TJ_CD[__tj_b]=$__tj_cd __TJ_CH[__tj_b]=$__tj_ch __TJ_CK[__tj_b]=$__tj_ck; fi
    if [[ -n $__tj_of ]]; then __TJ_OF[__tj_b]=$__tj_of; fi
    if [[ -n $__tj_fi ]]; then __TJ_FI[__tj_b]=$__tj_fi; fi
    if [[ -n $__tj_lf ]]; then __TJ_LF[__tj_b]=$__tj_lf; fi
    if [[ -n $__tj_ho ]]; then __TJ_HO[__tj_b]=$__tj_ho; fi
    if [[ -n $__tj_hc ]]; then __TJ_HC[__tj_b]=$__tj_hc; fi
    if [[ -n $__tj_hf ]]; then __TJ_HF[__tj_b]=$__tj_hf; fi
    RESULT=$__tj_b
}
# tjob._isFd FD — rc 0: FD is the number of an open fd of this shell. A fork only where no path tells: in this
# process a `{ … <&$1; } 2>/dev/null` puts the old stderr at the first free number, maybe this very one
tjob._isFd() { local IFS=''; tjob._num "${1-}" && [[ $1 != 0?* ]] && { [[ -e $__TJ_FDP/$1 || -L $__TJ_FDP/$1 ]] || ( exec 2>/dev/null; true <&$1 ); }; }
# tjob._dirfd FD — rc 0: FD is an fd of this shell on a folder. Where a path of an fd tells nothing
# (tjob._fd: macOS) only one of tjob.hold's is: no batch could tell its folder by another. One without a
# path (a folder that was moved since, on the Windows runtimes) is taken for one: tjob._cd, in the
# batch, asks whether it is the right one
tjob._dirfd() {
    if ! tjob._num "${1-}" || [[ $1 == 0?* ]] || ! { true <&$1; } 2>/dev/null; then return 1; fi
    if [[ -n ${__TJ_HP[$1]+x} ]]; then return 0; fi
    tjob._fd
    if (( ! __TJ_FD )) || [[ -e $__TJ_FDP/$1 && ! -d $__TJ_FDP/$1 ]]; then return 1; fi
}
# tjob._may — rc 0: a batch may be added now: a job is open and does not run,
# or this is its work function (JOB[iw], which only tjob.poll sets, round the call)
tjob._may() { tjob._open || { [ "${__TJ_JOB[st]-}" = run ] && [[ -n ${__TJ_JOB[iw]-} ]]; }; }
# tjob.workAdd FN — a work batch appended (tjob.work's contract for FN):
# FN runs in the polls once the batches before it are done. When, and RESULT: as
# tjob.add. rc 2: it may not, no function FN
tjob.workAdd() {
    RESULT=''
    if [[ -z ${1-} ]] || ! declare -F -- "$1" >/dev/null || ! tjob._may; then return 2; fi
    tjob._add 3 0 "$1"
    RESULT=$(( ${#__TJ_O[@]} - 1 ))
}
# tjob._add Q W TOOL ARGS… — the batch appended as it is, for the runner's own
# functions: Q its kind (__TJ_Q: 0 a tool's, 1 a scan's, whose lines are find's
# records (tjob._rec), 2 an inner one, 3 a work batch, 4 an inner one with a
# FUNC for its lines), W its weight
tjob._add() {
    __TJ_Q+=("$1") __TJ_W+=("$2") __TJ_JOB[tw]=$(( __TJ_JOB[tw] + $2 ))
    shift 2
    __TJ_O+=("${#__TJ_A[@]}") __TJ_N+=("$#")
    __TJ_A+=("$@")
}

# tjob.split ITEMS [N [B]] — TJOB_SPLIT = the first index of each batch of the
# array ITEMS (by name; indexed 0 … n-1), then n: at most N items (__TJ_MN, 200)
# and B bytes of arguments (__TJ_MB, 65536; an item counts its bytes + 1, in the
# C locale) per batch. An item is never split; one over B is a batch alone. RESULT = the
# number of batches. rc 2, TJOB_SPLIT kept: no such array, a hole in it, an N or B that is no number
tjob.split() {
    RESULT=''
    if ! tjob._list "${1-}" || { [[ -n ${2-} ]] && ! tjob._num "$2"; } || { [[ -n ${3-} ]] && ! tjob._num "$3"; }; then return 2; fi
    tjob._split "$1" "${2:+$(( 10#${2:-0} ))}" "${3:+$(( 10#${3:-0} ))}"
    RESULT=$(( ${#TJOB_SPLIT[@]} - 1 ))
}
# tjob._split — tjob.split, nothing asked. (Its locals are __tjj_*: an array of the unit's
# own, of any __tj_ name, is reached)
tjob._split() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __tjj_si=$1
    local __tjj_n=${2:-$__TJ_MN} __tjj_m=${3:-$__TJ_MB} __tjj_k __tjj_c=0 __tjj_s=0 __tjj_l
    TJOB_SPLIT=()
    for (( __tjj_k = 0; __tjj_k < ${#__tjj_si[@]}; __tjj_k++ )); do
        __tjj_l=$(( ${#__tjj_si[__tjj_k]} + 1 ))
        if (( ! __tjj_k || __tjj_c >= __tjj_n || __tjj_s + __tjj_l > __tjj_m )); then TJOB_SPLIT+=("$__tjj_k") __tjj_c=0 __tjj_s=0; fi
        __tjj_c=$(( __tjj_c + 1 )) __tjj_s=$(( __tjj_s + __tjj_l ))
    done
    TJOB_SPLIT+=("${#__tjj_si[@]}")
}

# tjob.batches [-s] PRE POST ITEMS — the batches over the array ITEMS
# (tjob.split's, the default limits): each tjob.add of the words of
# the array PRE, its items, the words of the array POST (arrays by name).
# Weight: its item count; -s (tjob.scan ran over these ITEMS): its items'
# entries. RESULT = the first one's number (no item: none is made, and it is the next one's;
# TJOB_SPLIT has how many). rc 2, nothing added: tjob.add's, one of the three no array, a hole in ITEMS
tjob.batches() {
    local __tj_s=0 __tj_j __tj_k __tj_w
    RESULT=''
    if [ "${1-}" = -s ]; then __tj_s=1; shift; fi
    if (( $# != 3 )) || ! tjob._arr "$1" a || ! tjob._arr "$2" a || ! tjob._list "$3" || ! tjob._may; then return 2; fi
    local -n __tj_bp=$1 __tj_bq=$2 __tj_bi=$3
    local -a __tj_a=() __tj_o=()
    __tj_a=(${__tj_bp[@]+"${__tj_bp[@]}"})
    if (( ${#__tj_a[@]} )) && ! tjob._word "${__tj_a[0]}"; then return 2; fi
    __tj_o=("${TJOB_SPLIT[@]}")
    tjob._split "$3"
    # (without a word in PRE the first item of each batch is its tool)
    for (( __tj_j = 0; ! ${#__tj_a[@]} && __tj_j + 1 < ${#TJOB_SPLIT[@]}; __tj_j++ )); do
        if ! tjob._word "${__tj_bi[TJOB_SPLIT[__tj_j]]}"; then TJOB_SPLIT=(${__tj_o[@]+"${__tj_o[@]}"}); return 2; fi
    done
    RESULT=${#__TJ_O[@]}
    for (( __tj_j = 0; __tj_j + 1 < ${#TJOB_SPLIT[@]}; __tj_j++ )); do
        __tj_a=(${__tj_bp[@]+"${__tj_bp[@]}"}) __tj_w=0
        for (( __tj_k = TJOB_SPLIT[__tj_j]; __tj_k < TJOB_SPLIT[__tj_j + 1]; __tj_k++ )); do
            __tj_a+=("${__tj_bi[__tj_k]}") __tj_w=$(( __tj_w + 1 ))
            if (( __tj_s )); then __tj_w=$(( __tj_w - 1 + ${TJOB_ENTRIES[__tj_k]:-0} )); fi
        done
        __tj_a+=(${__tj_bq[@]+"${__tj_bq[@]}"})
        tjob._add 0 "$__tj_w" "${__tj_a[@]}"
    done
}

# tjob.scan [-d HOW] ITEMS [TOP] — the pre-scan (§6.3 step 1, critic L5, M2) of the
# paths of the array ITEMS (by name; indexed 0 … n-1; each absolute, `/…` or
# `X:/…` on the Windows runtimes: never a find option or operator): the
# items there (-e or a link: __TJ_I their indexes, __TJ_IP their paths; each one
# entry already), scanned at once (tjob.run: the box, cancel) by the
# first of (JOB[sm]):
#   1 `find -P PATHS… -printf '%d %D %y%s\n'` (where -printf works, __TJ_PF: one
#     probe `find` a session; not macOS' find): an LF-ended record per entry,
#     no name in it; the items split (tjob.split: B bytes, no count
#     limit) into batches;
#   2 `find -P PATH -exec stat FMT {} +` (HOW, a caller's own probe: 1 GNU's
#     `stat -c %d`, 2 BSD's `stat -f %d`), one batch an item: a line per entry,
#     its device, the item's own first;
#   0 `find -P PATHS… -print` (no device seen): HOW 0, '' or none given.
# Per item k: TJOB_ENTRIES[k] its entries (itself too; 0: it was not there); TJOB_BYTES[k] the
# bytes of its regular files (1 only, else ''); TJOB_MOUNTS[k] (1, 2; else '') 1 when
# an entry under it lies on another device than the item (a mount point
# inside: §6.7's warning), 2 when the item itself lies on another device
# than TOP (an absolute folder, the items' own: one more batch first, `find
# -P TOP -maxdepth 0 -printf 'T %D\n'` or `stat FMT -- TOP` with `T %d`; the
# item is a mount point), 0 neither, '' not known: never seen (gone
# meanwhile, its batch failed; one not there at all is 0), its batch's item starts not one each
# (critic L4: an item gone between the -e check and find's visit shifts the
# records of the rest of its batch: none of them is trusted), or TOP's
# device not read (critic L3: then a TJOB_MOUNTS 0 is '' too). tjob.get ents the total.
# Display only, and loose where it cannot be exact: with -print a name with
# an LF counts as more entries, and an item whose own name holds one is not
# seen to start (its entries count for the item before). In a job with a
# staging folder the records go through a live output file (tjob.live;
# a find whose status is not 0 then: all of it again through the pipe; a find
# with -printf that is not GNU's, FreeBSD's, can end with 0 although a write
# failed: always the pipe). rc 0, RESULT the
# first scan batch's status that is not 0 (find's, by pid) or 0; 1
# cancelled; 2 no such array, a hole in it, an item that is not an absolute path, another HOW (nothing run or
# changed); 3 no open job, or batches not run yet
tjob.scan() {
    local __tj_how='' __tj_v REPLY=0
    RESULT=''
    if [ "${1-}" = -d ]; then
        if (( $# < 3 )) || [[ -n $2 && $2 != [012] ]]; then return 2; fi
        __tj_how=$2; shift 2
    fi
    if ! tjob.isReady; then return 3; fi
    tjob._list "${1-}" || return 2
    local -n __tj_ar=$1
    for __tj_v in ${__tj_ar[@]+"${__tj_ar[@]}"}; do tjob._abs "$__tj_v" || return 2; done
    tjob._scan "$1" "${2-}" || { RESULT=''; return 1; }
    RESULT=$REPLY
}
# tjob._scan ITEMS TOP — tjob.scan, asked already (HOW its __tj_how: dynamic scope); its answer
# in REPLY. rc 1 cancelled
tjob._scan() {
    local -n __tj_ci=$1
    local __tj_k __tj_j __tj_n __tj_o __tj_r=0 __tj_b=${__TJ_JOB[b]-0} __tj_m=0 __tj_t=0
    local -a __tj_a=(-print) __tj_c=() __tj_s=()
    if tjob.findPrints; then __tj_m=1 __tj_a=(-printf '%d %D %y%s\n')
    elif [ "$__tj_how" = 1 ]; then __tj_m=2 __tj_s=(stat -c)
    elif [ "$__tj_how" = 2 ]; then __tj_m=2 __tj_s=(stat -f); fi
    TJOB_ENTRIES=() TJOB_BYTES=() TJOB_MOUNTS=() __TJ_I=() __TJ_IP=() __TJ_SI=() __TJ_SN=() __TJ_ZC=()
    __TJ_JOB[sj]=-1 __TJ_JOB[sd]='' __TJ_JOB[td]='' __TJ_JOB[sb]='' __TJ_JOB[sm]=$__tj_m __TJ_JOB[dirs]=0 REPLY=0
    for (( __tj_k = 0; __tj_k < ${#__tj_ci[@]}; __tj_k++ )); do
        TJOB_ENTRIES[__tj_k]=0 TJOB_BYTES[__tj_k]='' TJOB_MOUNTS[__tj_k]=''
        if (( __tj_m == 1 )); then TJOB_BYTES[__tj_k]=0; fi
        # (an item not there: nothing on any device, TJOB_MOUNTS 0 where devices are read)
        if [[ -e ${__tj_ci[__tj_k]} || -L ${__tj_ci[__tj_k]} ]]; then TJOB_ENTRIES[__tj_k]=1 __TJ_I+=("$__tj_k") __TJ_IP+=("${__tj_ci[__tj_k]}")
        elif (( __tj_m )); then TJOB_MOUNTS[__tj_k]=0; fi
    done
    __TJ_JOB[ents]=${#__TJ_I[@]}
    if (( ! ${#__TJ_I[@]} )); then return 0; fi
    if (( __tj_m )) && tjob._abs "$2"; then
        __tj_t=1
        if (( __tj_m == 1 )); then tjob._add 1 0 find -P "$2" -maxdepth 0 -printf 'T %D\n'
        else tjob._add 1 0 "${__tj_s[@]}" 'T %d' -- "$2"; fi
    fi
    if (( __tj_m == 2 )); then
        for (( __tj_k = 0; __tj_k < ${#__TJ_IP[@]}; __tj_k++ )); do
            __TJ_SI[${#__TJ_O[@]}]=$__tj_k __TJ_SN[${#__TJ_O[@]}]=1
            tjob._add 1 0 find -P "${__TJ_IP[__tj_k]}" -exec "${__tj_s[@]}" %d '{}' +
        done
    else
        tjob._split __TJ_IP "${#__TJ_IP[@]}"
        for (( __tj_j = 0; __tj_j + 1 < ${#TJOB_SPLIT[@]}; __tj_j++ )); do
            __tj_c=(find -P)
            for (( __tj_k = TJOB_SPLIT[__tj_j]; __tj_k < TJOB_SPLIT[__tj_j + 1]; __tj_k++ )); do __tj_c+=("${__TJ_IP[__tj_k]}"); done
            __TJ_SI[${#__TJ_O[@]}]=${TJOB_SPLIT[__tj_j]} __TJ_SN[${#__TJ_O[@]}]=$(( TJOB_SPLIT[__tj_j + 1] - TJOB_SPLIT[__tj_j] ))
            tjob._add 1 0 "${__tj_c[@]}" "${__tj_a[@]}"
            # (-print's records decide nothing: TJOB_MOUNTS stays '')
            if [[ -z ${__tj_pipe-} && -n ${__TJ_JOB[stage]} ]] && { (( ! __tj_m )) || tjob._fg; }; then tjob.live "$(( ${#__TJ_O[@]} - 1 ))"; fi
        done
    fi
    __tj_n=${#TJOB_LINES[@]} __tj_o=${__TJ_JOB[lost]}
    tjob.run || __tj_r=$?
    # (records that went through a file and a status that is not 0: a full disk may have cut them, and an entry
    # on another device would be missed: all of it once more, through the pipe)
    for (( __tj_k = __tj_b; __tj_r != 1 && __tj_k < ${#__TJ_O[@]}; __tj_k++ )); do
        if [[ -n ${__TJ_LV[__tj_k]-} ]] && ! [ "${TJOB_STATUS[__tj_k]-}" = 0 ]; then
            for (( __tj_j = ${#TJOB_LINES[@]} - 1; __tj_j >= __tj_n; __tj_j-- )); do unset "TJOB_LINES[$__tj_j]" "TJOB_LINES_BATCH[$__tj_j]"; done
            __TJ_JOB[lost]=$__tj_o
            local __tj_pipe=1
            tjob._scan "$@"
            return
        fi
    done
    for (( __tj_k = __tj_b; __tj_k < ${#__TJ_O[@]}; __tj_k++ )); do
        if [[ -n ${TJOB_STATUS[__tj_k]-} && ${TJOB_STATUS[__tj_k]} != 0 ]]; then REPLY=${TJOB_STATUS[__tj_k]}; break; fi
    done
    # (what cannot be trusted: a batch whose item starts are not one each; every TJOB_MOUNTS 0 without TOP's device)
    if (( __tj_m )); then
        for __tj_k in "${!__TJ_SI[@]}"; do
            if [ "${__TJ_ZC[__tj_k]:-0}" = "${__TJ_SN[__tj_k]}" ]; then continue; fi
            for (( __tj_j = __TJ_SI[__tj_k]; __tj_j < __TJ_SI[__tj_k] + __TJ_SN[__tj_k]; __tj_j++ )); do TJOB_MOUNTS[${__TJ_I[__tj_j]}]=''; done
        done
        if (( __tj_t )) && [[ -z ${__TJ_JOB[td]} ]]; then
            for __tj_k in "${!TJOB_MOUNTS[@]}"; do if [ "${TJOB_MOUNTS[__tj_k]}" = 0 ]; then TJOB_MOUNTS[__tj_k]=''; fi; done
        fi
    fi
    return "$(( __tj_r == 1 ))"
}

# tjob._rec LINE — one record of a scan batch (tjob.scan's; JOB[b] the
# running batch): `T DEV` is TOP's device (JOB[td]); in a batch of items
# (__TJ_SI[b] its first index into __TJ_I, __TJ_SN[b] how many) a depth-0 record (1),
# the batch's first line (2) or the next item's own path (0) is that item's
# start (JOB[sj] into __TJ_I, from __TJ_SI[b] - 1 at the batch's first line; JOB[sd]
# its device; __TJ_ZC[b] counts them; its entry counted already: TJOB_MOUNTS 0, or 2 on
# another device than TOP), any other an entry of the item started last (TJOB_ENTRIES,
# JOB[ents]; TJOB_BYTES; TJOB_MOUNTS 1 on another device than its item). A start past the
# batch's items is ignored. rc 1: not a record (find's or stat's message:
# tjob._line keeps it)
tjob._rec() {
    local __tj_k __tj_b=${__TJ_JOB[b]} __tj_y='' __tj_v='' __tj_z=0 __tj_re='^([0123456789]+) ([0123456789]+) (.)([0123456789]*)$'
    if (( __TJ_JOB[sm] )) && [[ $1 == 'T '* && ${1:2} != *[!0123456789]* && -n ${1:2} ]]; then __TJ_JOB[td]=${1:2}; return 0; fi
    if [[ -z ${__TJ_SI[__tj_b]-} ]]; then return 1; fi
    if ! [ "${__TJ_JOB[sb]}" = "$__tj_b" ]; then __TJ_JOB[sb]=$__tj_b __TJ_JOB[sj]=$(( __TJ_SI[__tj_b] - 1 )); fi
    __tj_k=${__TJ_JOB[sj]}
    case ${__TJ_JOB[sm]} in
        1)
            [[ $1 =~ $__tj_re ]] || return 1
            __tj_y=${BASH_REMATCH[2]} __tj_v=${BASH_REMATCH[3]}${BASH_REMATCH[4]}
            if [ "${BASH_REMATCH[1]}" = 0 ]; then __tj_z=1; fi ;;
        2)
            [[ -n $1 && $1 != *[!0123456789]* ]] || return 1
            __tj_y=$1
            if [ "${__TJ_ZC[__tj_b]:-0}" = 0 ]; then __tj_z=1; fi ;;
        *)
            if [[ $1 == 'find: '* ]]; then return 1; fi
            if [ "$1" = "${__TJ_IP[__tj_k + 1]-}" ]; then __tj_z=1; fi ;;
    esac
    if (( __tj_z )); then
        __tj_k=$(( __tj_k + 1 )) __TJ_ZC[__tj_b]=$(( ${__TJ_ZC[__tj_b]:-0} + 1 ))
        if [[ -n $__tj_y ]]; then __TJ_JOB[sd]=$__tj_y; fi
    fi
    __TJ_JOB[sj]=$__tj_k
    if (( __tj_k < __TJ_SI[__tj_b] || __tj_k >= __TJ_SI[__tj_b] + __TJ_SN[__tj_b] )); then return 0; fi
    __tj_k=${__TJ_I[__tj_k]}
    if (( ! __tj_z )); then TJOB_ENTRIES[__tj_k]=$(( TJOB_ENTRIES[__tj_k] + 1 )) __TJ_JOB[ents]=$(( __TJ_JOB[ents] + 1 )); fi
    if [[ $__tj_v == d* ]]; then __TJ_JOB[dirs]=$(( __TJ_JOB[dirs] + 1 )); fi
    if [[ $__tj_v == f?* ]]; then TJOB_BYTES[__tj_k]=$(( TJOB_BYTES[__tj_k] + 10#${__tj_v:1} )); fi
    if [[ -z $__tj_y ]]; then return 0; fi
    if (( __tj_z )); then
        TJOB_MOUNTS[__tj_k]=0
        if [[ -n ${__TJ_JOB[td]} && $__tj_y != "${__TJ_JOB[td]}" ]]; then TJOB_MOUNTS[__tj_k]=2; fi
    elif [[ $__tj_y != "${__TJ_JOB[sd]}" ]] && ! [ "${TJOB_MOUNTS[__tj_k]}" = 2 ]; then TJOB_MOUNTS[__tj_k]=1; fi
}

# tjob.findPrints — rc 0: find takes -printf (__TJ_PF: one probe `find` a session). REPLY and RESULT kept
tjob.findPrints() {
    if [[ -z $__TJ_PF ]]; then
        if command find / -maxdepth 0 -printf '' </dev/null >/dev/null 2>&1; then __TJ_PF=1; else __TJ_PF=0; fi
    fi
    (( __TJ_PF ))
}

# tjob._fg — rc 0: find is GNU's (__TJ_FG: one `find --version` a session)
tjob._fg() {
    if [[ -z $__TJ_FG ]]; then
        if [[ $(command find --version 2>/dev/null </dev/null) == *GNU* ]]; then __TJ_FG=1; else __TJ_FG=0; fi
    fi
    (( __TJ_FG ))
}

# tjob._join DIR NAME — REPLY = NAME in the folder DIR: DIR's trailing slashes cut, `/`, NAME
tjob._join() { REPLY=${1%"${1##*[!/]}"}/$2; }

# tjob.stage T, tjob.stage -p [T] — see above. The private one is made under umask 077 AND with -m 700:
# -m alone ends with 1 on Git-bash and MSYS2 after it has made the folder, and the umask alone leaves 770
# under Cygwin's inherited ACLs
tjob.stage() {
    local __tj_t=${1-} __tj_v=0 __tj_p __tj_i REPLY=''
    RESULT=''
    if [ "${1-}" = -p ]; then
        if (( $# > 2 )); then return 2; fi
        __tj_v=1 __tj_t=${2-}
        if (( $# == 1 )); then
            __tj_t=${TMPDIR-}
            if ! tjob._abs "$__tj_t" || ! [[ -d $__tj_t && -w $__tj_t && -x $__tj_t ]]; then __tj_t=/tmp; fi
        fi
    fi
    if [[ -n ${__TJ_JOB[stage]-} ]] || ! tjob._open; then __TJ_JOB[why]=busy; return 1; fi
    tjob._abs "$__tj_t" || return 2
    if ! [[ -d $__tj_t ]]; then __TJ_JOB[why]=notdir; return 1; fi
    for (( __tj_i = 0; __tj_i < 16; __tj_i++ )); do
        __TJ_K=$(( __TJ_K + 1 ))
        tjob._join "$__tj_t" ".${__TJ_JOB[nm]}-job-$BASHPID-$__TJ_K"
        __tj_p=$REPLY
        if [[ -e $__tj_p || -L $__tj_p ]]; then continue; fi
        if { if (( __tj_v )); then ( umask 077; exec mkdir -m 700 -- "$__tj_p" ); else mkdir -- "$__tj_p"; fi; } </dev/null 2>/dev/null \
            && [[ -d $__tj_p && ! -L $__tj_p ]]; then
            __TJ_JOB[stage]=$__tj_p __TJ_JOB[T]=$__tj_t __TJ_JOB[why]=''
            tjob._wdon
            tjob._wd "s $__tj_p"
            RESULT=$__tj_p
            return 0
        fi
        if ! [[ -e $__tj_p || -L $__tj_p ]]; then break; fi
    done
    __TJ_JOB[why]=mkdir
    return 1
}

# tjob.keep [0|1] — 1 (or nothing): from now on a cancel leaves the staging folder
# where it is, for the job's owner to look into; tjob.end removes it. 0: a cancel
# removes it, as in a new job. REPLY and RESULT kept. rc 2, nothing changed: another word, no job
tjob.keep() {
    if ! [[ ${1-1} == [01] ]] || ! tjob.isOpen; then return 2; fi
    __TJ_JOB[keep]=${1-1}
}

# tjob.moved DIR — the job's target folder (tjob.stage's) has the path DIR by
# now: the caller has found out that it is that folder. The staging folder is
# followed only where DIR has it: a folder of its name, no link, and in it, once
# that was made, the job's own (tjob.folder), a folder and no link too. Else its
# path stays what it was and lies no longer in the target folder, so that
# tjob.isStage lets nothing be removed, neither there nor here (tjob.end:
# refused). REPLY and RESULT kept. rc 0 followed, or there is none; 1 not followed; 2, nothing changed: DIR
# no absolute path (tjob.stage's T), or no open job with a target folder. Followed, the watchdog is told the new path, or a kfm that ends
# between this and tjob.end would leave the staging folder there. It takes the
# folder that path is in for the target folder (tjob._dog), so tjob.isStage's test
# of that is always met there (with the first path too): what was found out here stands for it — DIR is the target folder, and a
# folder of the staging folder's own name (this process's pid, a counter) with the job's own in it lies
# in it. Moved once more, there is nothing at that path, and nothing is removed.
# Not followed: it is told nothing and keeps the old path
tjob.moved() {
    local __tj_d=${1-} __tj_s=${__TJ_JOB[stage]-} __tj_m=${__TJ_JOB[mfd]-} __tj_p
    if ! tjob._abs "$__tj_d" || ! tjob.isOpen || [[ -z ${__TJ_JOB[T]-} ]]; then return 2; fi
    __TJ_JOB[T]=$__tj_d
    if [[ -z $__tj_s ]]; then return 0; fi
    __tj_p=${__tj_d%"${__tj_d##*[!/]}"}/${__tj_s##*/}
    if [[ -L $__tj_p || ! -d $__tj_p ]]; then return 1; fi
    if [[ -n $__tj_m ]]; then
        __tj_m=$__tj_p/${__tj_m##*/}
        if [[ -L $__tj_m || ! -d $__tj_m ]]; then return 1; fi
    fi
    __TJ_JOB[stage]=$__tj_p __TJ_JOB[mfd]=$__tj_m
    tjob._wd "s $__tj_p"
}

# tjob._parent P — REPLY = the folder P, an absolute path, lies in: P less its last component; `/` for the
# root, and `X:/` for a drive's (`X:` alone is that drive's working folder, not its root)
tjob._parent() {
    REPLY=${1%/*}
    if [[ -z $REPLY || $REPLY == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]: ]]; then REPLY+=/; fi
}

# tjob.isStage P — rc 0 when P may be removed (S5): it is JOB[stage] (set
# only after tjob.stage's own mkdir made it; its path follows the target
# folder's by tjob.moved), named .MARK-job-PID-K with this job's own MARK (numbers after it: a
# MARK `x-job` is another than `x`), a folder and not a link, and its folder (P less its last component) is JOB[T] (-ef). REPLY and RESULT kept
tjob.isStage() {
    set -- "${1-}"
    local __tj_n=${1##*/} REPLY=''
    tjob._parent "$1"
    if [[ -z ${__TJ_JOB[nm]-} || $__tj_n != ".${__TJ_JOB[nm]}-job-"[0123456789]* || ${__tj_n#".${__TJ_JOB[nm]}-job-"} == *[!0123456789-]* ]]; then return 1; fi
    [[ $1 == "${__TJ_JOB[stage]-}" && -d $1 && ! -L $1 && $REPLY -ef ${__TJ_JOB[T]-} ]]
}

# tjob._rm — the staging folder removed (S5): `rm -rf --` of the path
# tjob.isStage allows, nothing else (no trailing `/`: a link inside is
# removed as a link, S2); one a copy left a folder in that its owner cannot
# write or enter (cp -p) gets `chmod -R u+rwx` (asked of tjob.isStage again) and,
# where there is a chflags (macOS, the BSDs: their cp -p copies a file's
# immutable flag), that flag taken off, and a second rm; what is left then
# is shown to the job's owner (tjob.onRemove), if tjob.isStage still allows it. rc 0: gone (or none),
# JOB[stage] '', the watchdog told; 1 still there (REPLY kept); 2 refused
# (REPLY refused)
tjob._rm() {
    local __tj_p=${__TJ_JOB[stage]-}
    REPLY=''
    if [[ -z $__tj_p ]]; then return 0; fi
    if ! tjob.isStage "$__tj_p"; then REPLY=refused; return 2; fi
    rm -rf -- "$__tj_p" 2>/dev/null || :
    if [[ -e $__tj_p || -L $__tj_p ]] && tjob.isStage "$__tj_p"; then
        if type -P chflags >/dev/null; then chflags -R -- nouchg,nouappnd,noschg,nosappnd "$__tj_p" 2>/dev/null || :; fi
        chmod -R -- u+rwx "$__tj_p" 2>/dev/null || :
        rm -rf -- "$__tj_p" 2>/dev/null || :
        if [[ -n ${__TJ_JOB[or]-} ]] && tjob.isStage "$__tj_p"; then "${__TJ_JOB[or]}" "$__tj_p" || :; fi
    fi
    if [[ -e $__tj_p || -L $__tj_p ]]; then REPLY=kept; return 1; fi
    __TJ_JOB[stage]=''
    tjob._wd 's '
}

# tjob._wd MSG — MSG to the watchdog (NUL-ended): `p PID` the running tool
# (0 none), `s PATH` the staging folder ('' none). `w PID` a wait begins, `n` it is over (tjob._wait). `z PID STIME` a process of
# the tree a cancel could not kill (tjob.cancel; STIME its start time). Only while it runs (it
# ignores every signal it can and ends only at the end of its pipe: a write
# to it gone would end kfm by SIGPIPE). On the Windows runtimes kill -0 alone
# (bash has reaped a child that ended: no trap handler calls this): a
# /proc/PID/stat read there takes 20 ms, and a batch has three messages
tjob._wd() {
    local __tj_f=${__TJ_JOB[wfd]} IFS=' '
    if [[ -z $__tj_f || $__tj_f == *[!0123456789]* ]]; then return 0; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then kill -0 "${__TJ_JOB[wpid]}" 2>/dev/null || return 0
    else kproc.alive "${__TJ_JOB[wpid]}" || return 0; fi
    printf '%s\0' "$1" >&$__tj_f 2>/dev/null || :
}

# tjob._tell — in the process substitution of a batch, the first thing it
# does: the caller's ERR, DEBUG and RETURN traps off (there under `set -E` / `set -T`), then `p` with its own pid (the tool's to be) to the watchdog. kfm's own
# message comes after the fork, on a loaded machine almost a second after,
# and a kfm killed in between would leave the tool running. Until this one
# is sent the substitution holds the watchdog's pipe open itself, so the
# watchdog cannot see kfm's end before it. A watchdog gone: SIGPIPE ignored
# for this write only (the tool must not start with it ignored)
tjob._tell() {
    trap - ERR DEBUG RETURN
    local __tj_f=${__TJ_JOB[wfd]} IFS=' '
    if [[ -z $__tj_f || $__tj_f == *[!0123456789]* ]]; then return 0; fi
    trap '' PIPE
    printf 'p %s\0' "$BASHPID" >&$__tj_f 2>/dev/null || :
    trap - PIPE
}

# tjob._wdon — the job's watchdog, once per job (tjob.stage or tjob.run):
# tjob._dog in a process substitution (JOB[own] = this shell's pid, for
# it); wfd its pipe's write end, which only kfm holds (every tool closes it:
# kproc.closeFds). One that does not start: the job runs without it. A
# last job's watchdog still at work (__TJ_WP: its kills after a stuck cancel)
# is waited for first, up to __TJ_WE (a fork-free spin): no tool of this job
# starts while one may still signal a pid (`>|`: under a noclobber of the
# caller's bash refuses `> >(…)` on macOS, and the watchdog, its pipe closed, would remove the staging folder)
tjob._wdon() {
    local __tj_w=''
    if [[ -n ${__TJ_JOB[wfd]} ]]; then return 0; fi
    if [[ -n $__TJ_WP ]]; then
        while kproc.alive "$__TJ_WP" && (( ${EPOCHREALTIME//[!0123456789]/} < __TJ_WE )); do :; done
        if ! kproc.alive "$__TJ_WP"; then tjob._wait "$__TJ_WP" || :; fi
        __TJ_WP='' __TJ_WE=0
    fi
    __TJ_JOB[own]=$BASHPID
    tjob._usr
    trap '__TJ_WK=1' USR1
    { exec {__tj_w}>| >(tjob._dog); } 2>/dev/null || __tj_w=''
    if [[ -n $__tj_w ]]; then __TJ_JOB[wfd]=$__tj_w __TJ_JOB[wpid]=$!; else trap - USR1; eval "${__TJ_JOB[usr]}"; fi
}

# tjob._usr — JOB[usr] = the command that sets the caller's trap for USR1 again
# ('' it has none), which the job's own takes the place of (tjob._wait) until the
# watchdog is stopped. One fork, $( ), at the start of a job's first run or its staging folder,
# never in a poll. In a subshell `trap -p` shows the parent's traps, which are not
# active there, until the first trap command: a signal without a trap is set to
# what it is, then asked again
tjob._usr() {
    local __tj_s
    __TJ_JOB[usr]=$(trap -p USR1)
    if [[ -z ${__TJ_JOB[usr]} || $BASHPID == "$$" ]]; then return 0; fi
    for __tj_s in SYS XFSZ VTALRM PROF URG; do if [[ -z $(trap -p "$__tj_s" 2>&1) ]]; then trap - "$__tj_s"; break; fi; done
    __TJ_JOB[usr]=$(trap -p USR1)
}

# tjob._wdoff — the watchdog's pipe closed (it then does what it was last
# told: nothing, after a job that ended), up to 3 s for it to end (a
# fork-free spin), then waited for by pid; one still running then (a tool a
# cancel could not kill, its staging folder) is left to its work: __TJ_WP its
# pid, __TJ_WE the time its kills end by (6 s each: the tool, JOB[stuck]'s). The
# caller's own trap for USR1 is set again (tjob._usr)
tjob._wdoff() {
    local __tj_w=${__TJ_JOB[wfd]} __tj_p=${__TJ_JOB[wpid]} __tj_e __tj_d IFS=' '
    if [[ -z $__tj_w ]]; then return 0; fi
    exec {__tj_w}>&-
    __TJ_JOB[wfd]='' __TJ_JOB[wpid]=''
    __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 3000000 ))
    while kproc.alive "$__tj_p" && (( ${EPOCHREALTIME//[!0123456789]/} < __tj_e )); do :; done
    if ! kproc.alive "$__tj_p"; then tjob._wait "$__tj_p" || :; fi
    if kproc.alive "$__tj_p"; then
        __TJ_WP=$__tj_p __TJ_WE=$(( ${EPOCHREALTIME//[!0123456789]/} + 6000000 ))
        for __tj_d in ${__TJ_JOB[stuck]-}; do __TJ_WE=$(( __TJ_WE + 6000000 )); done
    fi
    trap - USR1
    eval "${__TJ_JOB[usr]-}"
    __TJ_JOB[usr]=''
}

# tjob._dog — the watchdog process (the pattern of the TUI's own reader watchdog,
# S9 "killed on every exit path"): stdin the pipe only kfm writes; INT TERM
# HUP QUIT TSTP WINCH PIPE ignored (a signal to kfm's group must not end it
# first; one before this first line does: README's known limit), only fd
# 0 kept (stdout, stderr /dev/null). It reads the messages (blocking, the C
# locale; a tool's start time noted, kproc.startTime); never `read -t N` of the
# pipe: on MSYS2 and Git-bash (seen on CI, stage 19) one can block for ever, past its
# time and the pipe's end, and the process stayed after kfm. At the
# end of its pipe — kfm done, gone, or killed outright — kills the running
# tool's tree (tjob._kill: the same start time where it is known, else
# its parent kfm or 1) and each process a cancel left alive in it (`z PID
# STIME`, the same check)
# and removes the staging folder (tjob._rm), the last it was told of.
# `r SECONDS` (tjob.guard; bash before 5.2): a timed read of the shell began; no `r` (it is over) and no `w` within
# SECONDS + 2 s (whole ones: 1 to 2 s over its time): the read has lost its timeout, and USR1 (trapped) ends it as that
# would, up to 5 times, 0.5 s apart. The other messages leave that time as it is: a tool's own `p` (tjob._tell) can come
# while the shell reads. A shell at anything else never gets one: a write or a `wait` of its own would be cut short
tjob._dog() {
    set +efuvx +o pipefail; trap - ERR DEBUG RETURN
    trap '' INT TERM HUP QUIT TSTP WINCH PIPE
    exec 1>/dev/null 2>/dev/null
    kproc.closeFds
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tj_l __tj_p=0 __tj_t='' __tj_r __tj_w __tj_s __tj_e __tj_g __tj_d=0 __tj_m=0 __tj_n=0 RESULT=''
    local -a __tj_z=()
    while :; do
        # (a read is on: looked at every 0.2 s until there is a message, or the end; __tj_d its time, 0 none, at most
        # __tj_m us from now: further off, the clock was set back; __tj_n the USR1 sent)
        while (( __tj_d )) && ! read -t 0 -u 0; do
            { type -P sleep >/dev/null && sleep 0.2; } 2>/dev/null || { __tj_d=0; break; }
            __tj_r=${EPOCHREALTIME//[!0123456789]/}
            if (( __tj_d - __tj_r > __tj_m )); then __tj_d=$(( __tj_r + __tj_m )); fi
            if (( __tj_r < __tj_d )); then continue; fi
            if read -t 0 -u 0; then break; fi
            if tjob._hears "${__TJ_JOB[own]}"; then kill -USR1 "${__TJ_JOB[own]}" 2>/dev/null || :; fi
            __tj_n=$(( __tj_n + 1 )) __tj_m=500000
            __tj_d=$(( __tj_n < 5 ? __tj_r + __tj_m : 0 ))
        done
        IFS= read -r -d '' __tj_l || break
        if [[ $__tj_l == 'w '* ]]; then
            __tj_d=0
            # (looked at by `read -t 0`, its end is input too: 0.1 s at once — a wait is mostly over by then —, then every 0.2 s)
            __tj_w=${__tj_l#w } __tj_s='' __tj_r=$(( ${EPOCHREALTIME//[!0123456789]/} + 100000 ))
            if [ "$__tj_w" = "$__tj_p" ]; then __tj_s=$__tj_t; fi
            __tj_e=$(( __tj_r + 5000000 )) __tj_g=0
            while ! read -t 0 -u 0; do
                if (( ${EPOCHREALTIME//[!0123456789]/} < __tj_r )); then continue; fi
                { type -P sleep >/dev/null && sleep 0.2; } 2>/dev/null || __tj_r=$(( ${EPOCHREALTIME//[!0123456789]/} + 200000 ))
                # (gone a round ago too: one that ended just now is being waited for)
                if read -t 0 -u 0; then break; fi
                if ! tjob._gone "$__tj_w" "$__tj_s"; then __tj_g=0; continue; fi
                __tj_g=$(( __tj_g + 1 ))
                if (( __tj_g > 1 )); then kill -USR1 "${__TJ_JOB[own]}" 2>/dev/null || :; fi
            done
            continue
        fi
        if [[ $__tj_l == 'p '* ]]; then __tj_p=${__tj_l#p }; kproc.startTime "$__tj_p" || :; __tj_t=$RESULT
        elif [[ $__tj_l == 's '* ]]; then __TJ_JOB[stage]=${__tj_l#s }; tjob._parent "${__tj_l#s }"; __TJ_JOB[T]=$REPLY
        elif [[ $__tj_l == 'z '* ]]; then __tj_z+=("${__tj_l#z }")
        elif [[ $__tj_l == 'r '* ]]; then __tj_n=0 __tj_m=$(( (10#${__tj_l#r } + 2) * 1000000 )); __tj_d=$(( ${EPOCHREALTIME//[!0123456789]/} + __tj_m ))
        elif [[ $__tj_l == r ]]; then __tj_d=0; fi
    done
    if [[ -n $__tj_p && $__tj_p != 0 ]]; then tjob._kill "$__tj_p" "${__TJ_JOB[own]}" "$__tj_t" || :; fi
    for __tj_l in ${__tj_z[@]+"${__tj_z[@]}"}; do tjob._kill "${__tj_l%% *}" "${__TJ_JOB[own]}" "${__tj_l#* }" || :; done
    tjob._rm || :
    exit 0
}

# tjob._hears PID — rc 0: PID catches USR1 (Linux' /proc; the signal's number there is 10): not a process that
# has the shell's pid by now
tjob._hears() {
    local __tj_l
    while IFS= read -r __tj_l; do
        if [[ $__tj_l == SigCgt:* ]]; then __tj_l=${__tj_l: -3}; [[ $__tj_l != *[!0123456789abcdef]* ]] && (( 16#$__tj_l & 0x200 )); return; fi
    done 2>/dev/null < "/proc/$1/status"
    return 1
}

# tjob._gone PID STIME — in the watchdog, during a wait for PID: rc 0 when
# PID has ended. Only a wait whose PID was gone two looks in a row (0.2 s) is
# ended by USR1, never one whose PID runs or ends just now: bash (5.2's
# waitchld) throws away the status it has just reaped when a trapped signal
# came in the same moment, so a USR1 near a tool's end is itself a way to
# lose its status. Gone: no such process, a zombie, or another process by now
# (its start time is not STIME). With no start time to tell by (macOS,
# FreeBSD; the Windows runtimes, where each exec of the pid gives it a new
# one; or gone too soon) one that kill -0 finds may run, or be a zombie that
# bash has not reaped: rc 0 once 5 s are over (the caller's __tj_e), then
# again after 5 s. USR1 then only makes tjob._wait wait again: it does so
# as long as there is a process PID. So a status that was lost and whose pid
# another process has by now holds the wait until that process ends
tjob._gone() {
    local RESULT=''
    kproc.alive "$1" || return 0
    kproc.startTime "$1" || :
    if [[ -n $2 && -n $RESULT && $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then ! [ "$RESULT" = "$2" ]; return; fi
    if (( ${EPOCHREALTIME//[!0123456789]/} < __tj_e )); then return 1; fi
    if (( __tj_g )); then __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 )); fi
}

# tjob._kill PID OWNER [STIME] — the tool PID, its descendants and every
# process with the job's mark (the tree) killed. PID joins it while it runs
# and is the tool's: with STIME given and its start time known
# (kproc.startTime: /proc), that start time is STIME — and only that decides (a
# reused pid, a child of kfm or 1 now, is spared); else its parent unknown,
# OWNER or 1 (L1). On the Windows runtimes, where
# an exec changes the start time, a PID that has another one now is watched
# for the job's mark, 3 s at most. PID gets SIGSTOP and
# the tree is frozen (tjob._frz, at most 1 s: a process forked while the
# tree was read is in it, and a parent killed first cannot orphan its
# children out of it; the marked ones join it, tjob._sweep); then SIGTERM,
# SIGCONT and up to 0.5 s for all to go; then rounds 0.1 s apart for up to
# 1.5 s more (3.5 s on the Windows runtimes: a loaded one forks and reads
# /proc slowly), each one the tree stopped, frozen again (what a tool that
# ignores SIGTERM forked meanwhile joins it: M1; at most 0.5 s, so the rounds
# go on past a process that never shows stopped) and sent SIGKILL (a signal
# that meets a Cygwin exec under way can be lost; on the Windows runtimes a
# SIGSTOP that meets one leaves the new image stopped for good, deaf to
# every signal: from the second round on, those still alive also get the
# runtime's own `kill -f -KILL` — TerminateProcess, a fork, only then; their
# status reads 0). Once all of it is gone,
# 3 sweeps 0.1 s apart (within the same deadline) for a marked process seen
# late: one found is frozen and killed with its tree, and the sweeps start
# over. Fork-free spins. At a cancel and in the
# watchdog only, never in a poll. rc 1: a process of the tree still runs
# (REPLY their pids, the tree's order: the tool first)
tjob._kill() {
    # (the tree is read by the globs /proc/[0-9]*: not under the caller's `set -f`, which `local -` gives back)
    local -
    set +f
    local __tj_d __tj_e __tj_w __tj_a __tj_g=0 __tj_k=0 __tj_v RESULT='' IFS=' '
    local -a __tj_t=() __tj_z=()
    local -A __tj_s=() __tj_x=()
    if kproc.alive "$1"; then
        # (a start time given and known: it alone decides — a pid reused, even
        # by kfm's next tool or an orphan of 1, is spared; else the parent)
        kproc.parent "$1" || :
        __tj_v=$RESULT
        kproc.startTime "$1" || :
        if { [[ -n ${3-} && -n $RESULT ]] && [ "$RESULT" = "$3" ]; } \
            || { [[ -z ${3-} || -z $RESULT ]] && [[ -z $__tj_v || $__tj_v == "$2" || $__tj_v == 1 ]]; }; then
            __tj_t=("$1") __tj_s=(["$1"]=1)
            kill -STOP "$1" 2>/dev/null || :
        fi
    fi
    if (( ! ${#__tj_t[@]} )) && ! tjob._sweep; then
        # (the Windows runtimes: each exec changes the start time, and a tool
        # killed on its way through `env` has no mark yet: PID is there, not to be
        # told from another process. Looked at until it has the mark or is gone)
        if [[ $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then return 0; fi
        __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 3000000 ))
        # (gone: two looks in a row, 50 ms apart, and no marked one left: under load a
        # process in its exec is missed now and then, FM-N35)
        while (( __tj_g < 2 )); do
            if kproc.alive "$1"; then
                __tj_g=0
                if tjob._sweep; then break; fi
            else
                __tj_g=$(( __tj_g + 1 )) __tj_w=$(( ${EPOCHREALTIME//[!0123456789]/} + 50000 ))
                while (( ${EPOCHREALTIME//[!0123456789]/} < __tj_w )); do :; done
            fi
            if (( ${EPOCHREALTIME//[!0123456789]/} >= __tj_e )); then return 0; fi
        done
        if (( ! ${#__tj_t[@]} )) && ! tjob._sweep; then return 0; fi
        __tj_g=0
    fi
    tjob._frz "$(( ${EPOCHREALTIME//[!0123456789]/} + 1000000 ))"
    kill -TERM "${__tj_t[@]}" 2>/dev/null || :
    kill -CONT "${__tj_t[@]}" 2>/dev/null || :
    __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 500000 ))
    __tj_w=$(( __tj_e + 1500000 ))
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __tj_w=$(( __tj_w + 2000000 )); fi
    while :; do
        __tj_a=0
        for __tj_d in "${__tj_t[@]}"; do if kproc.alive "$__tj_d"; then __tj_a=1; break; fi; done
        if (( ! __tj_a )); then
            if (( __tj_g >= 3 || ${EPOCHREALTIME//[!0123456789]/} >= __tj_w )); then return 0; fi
            __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 100000 ))
            while (( ${EPOCHREALTIME//[!0123456789]/} < __tj_e )); do :; done
            if tjob._sweep; then
                __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 500000 ))
                tjob._frz "$(( __tj_e < __tj_w ? __tj_e : __tj_w ))"
                kill -KILL "${__tj_t[@]}" 2>/dev/null || :
                __tj_g=0
            else __tj_g=$(( __tj_g + 1 )); fi
            continue
        fi
        if (( ${EPOCHREALTIME//[!0123456789]/} >= __tj_w )); then 
            REPLY=''
            for __tj_d in "${__tj_t[@]}"; do if kproc.alive "$__tj_d"; then REPLY+="${REPLY:+ }$__tj_d"; fi; done
            return 1
        fi
        if (( ${EPOCHREALTIME//[!0123456789]/} >= __tj_e )); then
            kill -STOP "${__tj_t[@]}" 2>/dev/null || :
            __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 500000 ))
            tjob._frz "$(( __tj_e < __tj_w ? __tj_e : __tj_w ))"
            kill -KILL "${__tj_t[@]}" 2>/dev/null || :
            if (( __tj_k++ )) && [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
                __tj_z=()
                for __tj_d in "${__tj_t[@]}"; do if kproc.alive "$__tj_d"; then __tj_z+=("$__tj_d"); fi; done
                if (( ${#__tj_z[@]} )); then env kill -f -KILL "${__tj_z[@]}" >/dev/null 2>&1 || :; fi
            fi
            __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 100000 ))
        fi
    done
}

# tjob._sweep — a sweep for tjob._kill (its arrays: dynamic scope): every
# process not in the tree whose environment holds the job's mark — the
# exact entry `__TJOB=JOB[mark]`, which tjob._start gives each tool and
# all it starts inherit; a mark of kfm's pid, the time and 3 random numbers
# no other process has — joins it, stopped at once (kproc.findEnv -s STOP): an
# orphan (its parent killed before it was seen: 1's child now) or a child that
# showed late (a loaded Windows runtime). Only where /proc/PID/environ is
# readable (Linux, the Windows runtimes; the tree alone elsewhere, and for a
# tool that clears its environment). Fork-free, but for native programs on the
# Windows runtimes: they are read by a child of findEnv's, for that read can
# end the process that reads (FM-N23); the one it ended at is passed over from
# then on (__tj_x). rc 0: one joined
tjob._sweep() {
    local __tj_d
    local -a __tj_c=() __tj_z=()
    if [[ -z ${__TJ_JOB[mark]-} || ! -r /proc/$BASHPID/environ ]]; then return 1; fi
    for __tj_d in /proc/[0123456789]*; do
        __tj_d=${__tj_d#/proc/}
        if [[ -n ${__tj_s[$__tj_d]-} || $__tj_d == "$BASHPID" ]]; then continue; fi
        __tj_c+=("$__tj_d")
    done
    kproc.findEnv -s STOP "__TJOB=${__TJ_JOB[mark]}" __tj_z __tj_x ${__tj_c[@]+"${__tj_c[@]}"} || return 1
    for __tj_d in "${__tj_z[@]}"; do __tj_s[$__tj_d]=1 __tj_t+=("$__tj_d"); done
}

# tjob._frz DEADLINE — tjob._kill's tree (its arrays: dynamic scope)
# frozen: rounds 30 ms apart, each one reading every process's parent
# (/proc through kproc.parent; without /proc/PID/stat — macOS, FreeBSD —
# one `ps -A -o pid= -o ppid=`, __TJ_PS non-empty forces it; ps failing: the
# tree as it is) and stopping (SIGSTOP) the children of the tree's
# processes not in it yet, until two rounds in a row find none and every one
# is stopped (`T` in its stat, where there is one: Cygwin and MSYS2 hold a
# signal back while a fork is under way, and the child shows a little
# after) and then a sweep for the job's mark (tjob._sweep) finds none, or
# DEADLINE (us)
tjob._frz() {
    local __tj_q=0 __tj_n __tj_e __tj_d __tj_v __tj_y=0 RESULT='' __tj_re='([0123456789]+)[[:space:]]+([0123456789]+)'
    local -A __tj_c=()
    local -a __tj_z=()
    if [[ -z $__TJ_PS && -r /proc/$BASHPID/stat ]]; then __tj_y=1; fi
    while (( __tj_q < 2 && ${EPOCHREALTIME//[!0123456789]/} < $1 )); do
        __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 30000 ))
        while (( ${EPOCHREALTIME//[!0123456789]/} < __tj_e )); do :; done
        __tj_c=() __tj_z=() __tj_n=0
        if (( __tj_y )); then
            for __tj_d in /proc/[0123456789]*; do kproc.parent "${__tj_d#/proc/}" || :; __tj_z+=("${__tj_d#/proc/} $RESULT"); done
        else mapfile -t __tj_z < <(exec ps -A -o pid= -o ppid= 2>/dev/null); fi
        for __tj_v in ${__tj_z[@]+"${__tj_z[@]}"}; do
            if [[ $__tj_v =~ $__tj_re ]]; then __tj_c[${BASH_REMATCH[2]}]+=" ${BASH_REMATCH[1]}"; fi
        done
        for (( __tj_e = 0; __tj_e < ${#__tj_t[@]}; __tj_e++ )); do
            for __tj_d in ${__tj_c[${__tj_t[__tj_e]}]-}; do
                if [[ -z ${__tj_s[$__tj_d]-} ]]; then __tj_s[$__tj_d]=1 __tj_n=1 __tj_t+=("$__tj_d"); kill -STOP "$__tj_d" 2>/dev/null || :; fi
            done
            __tj_v=''
            if (( __tj_y )); then { IFS= read -r -d '' __tj_v < "/proc/${__tj_t[__tj_e]}/stat"; } 2>/dev/null || :; fi
            __tj_v=${__tj_v##*) }
            if [[ -n $__tj_v && $__tj_v != [TtZX]* ]]; then __tj_n=1; fi
        done
        if (( __tj_n )); then __tj_q=0; else __tj_q=$(( __tj_q + 1 )); fi
        if (( __tj_q == 2 )) && tjob._sweep; then __tj_q=0; fi
    done
}

# tjob._wait PID — `wait PID` (S12: never a bare `wait`, which waits for
# every child — the TUI's reader and watchdog, the job's — and does not
# return while the TUI is on); a wait cut short by a trapped signal (rc > 128
# while PID lives, stage 0-4) is repeated. rc PID's status (127: no child of
# this shell; 254: lost). bash (5.1 to 5.3, measured) can lose the status of a
# process substitution that ends in the moment bash notes it (after the fork,
# between two of its lists): it has reaped the pid and kept nothing, nobody
# can tell the status any more, and `wait PID` blocks for ever while any
# other child lives. So the watchdog is told `w PID` first: once PID is gone
# and the wait still not over (0.5 s, then every 0.2 s until told `n`:
# tjob._gone) it sends USR1 (trapped: __TJ_WK), which ends such a wait. The pid
# is waited for once more then: bash may hold its status after all; only a
# wait that USR1 ends again says it is lost
tjob._wait() {
    local __tj_r=0
    tjob._wd "w $1"
    __TJ_WK=0
    wait "$1" || __tj_r=$?
    while (( __tj_r > 128 )) && kill -0 "$1" 2>/dev/null; do __tj_r=0 __TJ_WK=0; wait "$1" || __tj_r=$?; done
    if (( __tj_r > 128 && __TJ_WK )); then
        __tj_r=0 __TJ_WK=0
        wait "$1" || __tj_r=$?
        if (( __tj_r > 128 && __TJ_WK )); then __tj_r=254; fi
    fi
    tjob._wd n
    return "$__tj_r"
}

# tjob._start — batch JOB[b] started (the form at the top): its words from
# __TJ_A by index (not a ${a[@]:o:n} slice: FM-P10), __TJ_ST[b] = this poll, JOB fd /
# pid / tool / q, the watchdog told. The tool looked up first (`type -P`, a
# builtin): one not found is the message `TOOL: command not found` and rc 127
# with nothing forked (env and stdbuf word theirs each their own way, stdbuf
# without the name or with status 2). rc 126: no pipe (nothing started).
# A batch with an output file (__TJ_OF[b]: tjob.add -o): its stdout goes
# there (`>|`: a noclobber of the caller's does not refuse kfm's own empty
# file), its stderr still to the pipe; a __TJ_OF that is no longer a plain file
# (a link: S4) is the message `TOOL: no output file` and rc 126; one that
# cannot be opened (no write right) is status 126 (the tool not run). In a job
# of tjob.new -t the words of __TJ_SES go before the tool's, but for a scan's batch. A live
# one (__TJ_LV[b], tjob.live) is opened for reading first (JOB[sfd]:
# tjob._tail); one that cannot be opened, or is no plain file any more, is
# not used: the output comes through the pipe. A batch
# of tjob.add -c first goes to its folder (tjob._cd; refused: status 125,
# the tool not run), the fd it checks against kept open for it, and so those of -f (tjob._fds). Its functions
# (tjob.add -P, -p, -q) are called in the order told there, by tjob._hook. A work
# batch (__TJ_Q 3, stage 16: tjob.work): JOB[wk] its function, nothing forked
tjob._start() {
    local __tj_b=${__TJ_JOB[b]} __tj_k __tj_o __tj_f='' __tj_x __tj_cd=${__TJ_CD[${__TJ_JOB[b]}]-} __tj_ch=${__TJ_CH[${__TJ_JOB[b]}]-} __tj_t=''
    local __tj_ho=${__TJ_HO[${__TJ_JOB[b]}]-} __tj_hc=${__TJ_HC[${__TJ_JOB[b]}]-} __tj_hf=${__TJ_HF[${__TJ_JOB[b]}]-} __tj_fi=${__TJ_FI[${__TJ_JOB[b]}]-} __tj_fo=''
    local -a __tj_a=() __tj_s=() __tj_pf=()
    __tj_o=${__TJ_O[__tj_b]} __tj_x=${__TJ_OF[__tj_b]-}
    if [[ -n ${__TJ_JOB[session]} ]] && (( __TJ_Q[__tj_b] != 1 )); then __tj_pf=("${__TJ_SES[@]:1}"); fi
    for (( __tj_k = __tj_o; __tj_k < __tj_o + __TJ_N[__tj_b]; __tj_k++ )); do __tj_a+=("${__TJ_A[__tj_k]}"); done
    if [ "$__TJ_SB" = 1 ] && (( ! __TJ_Q[__tj_b] )); then __tj_s=(stdbuf -oL)
    elif [ "$__TJ_SB" = 2 ] && (( ! __TJ_Q[__tj_b] )); then __tj_s=(env "LD_PRELOAD=${LD_PRELOAD:+$LD_PRELOAD:}$__TJ_SBL" _STDBUF_O=L); fi
    __TJ_JOB[tool]=${__tj_a[0]##*/} __TJ_JOB[q]=${__TJ_Q[__tj_b]} __TJ_JOB[lf]=${__TJ_LF[__tj_b]-} __TJ_JOB[buf]='' __TJ_ST[__tj_b]=${__TJ_JOB[polls]}
    if [ "${__TJ_Q[__tj_b]}" = 3 ]; then __TJ_JOB[wk]=${__tj_a[0]}; return 0; fi
    if ! type -P -- "${__tj_a[0]}" >/dev/null 2>&1; then tjob._line "${__tj_a[0]}: command not found"; return 127; fi
    if [[ -n $__tj_x && -n ${__TJ_LV[__tj_b]-} ]]; then
        if [[ -f $__tj_x && ! -L $__tj_x ]] && { exec {__tj_t}<"$__tj_x"; } 2>/dev/null; then __TJ_JOB[sfd]=$__tj_t __TJ_JOB[sbuf]=''
        else __tj_x='' __tj_t=''; fi
    fi
    if [[ -n $__tj_x ]] && { [[ -L $__tj_x ]] || ! [[ -f $__tj_x ]]; }; then tjob._line "${__TJ_JOB[tool]}: no output file"; tjob._tend; return 126; fi
    # (asked here: in the process below bash's own fds can have their numbers; the job's own must not pass for them)
    if [[ -n $__tj_fi && " $__tj_fi " != *" ${__TJ_JOB[wfd]:-x} "* && " $__tj_fi " != *" ${__tj_t:-x} "* ]] && tjob._isFd "${__tj_fi% *}" && tjob._isFd "${__tj_fi#* }"; then __tj_fo=1; fi
    { exec {__tj_f}< <(tjob._tell; if [[ -n $__tj_ho ]]; then tjob._hook "$__tj_ho" "$__tj_b" __tj_a </dev/null 2>&1; fi; kproc.closeFds "$__tj_ch" "${__tj_fi% *}" "${__tj_fi#* }"; exec 2>&1 </dev/null; if [[ -n $__tj_hc ]]; then tjob._hook "$__tj_hc" "$__tj_b" __tj_a; fi; if [[ -n $__tj_cd ]]; then tjob._cd "$__tj_cd" "$__tj_ch" __tj_a || exit 125; fi; if [[ -n $__tj_hf ]]; then tjob._hook "$__tj_hf" "$__tj_b" __tj_a "$__tj_ch"; fi; if [[ -n $__tj_x ]]; then exec >|"$__tj_x" || [[ -n $__tj_t ]] || exit 126; fi; if [[ -n $__tj_fi ]]; then tjob._fds "$__tj_fi" || exit 125; fi; exec env "__TJOB=${__TJ_JOB[mark]}" LC_ALL=C MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ${__tj_pf[@]+"${__tj_pf[@]}"} ${__tj_s[@]+"${__tj_s[@]}"} "${__tj_a[@]}"); } 2>/dev/null || __tj_f=''
    if [[ -z $__tj_f ]]; then tjob._tend; return 126; fi
    __TJ_JOB[fd]=$__tj_f __TJ_JOB[pid]=$! __TJ_JOB[rp]='' __TJ_JOB[act]=${EPOCHREALTIME//[!0123456789]/}
    tjob._wd "p $!"
}

# tjob._fds FDS — in a batch's process (tjob._start), last of all: the fd A of FDS, `A` or `A B`, is its 3, B its 4, and
# A and B themselves are closed. By way of copies, whose numbers are 10 or more: A can be 4, and B 3; and of fd 0:
# bash gives a copy the close-on-exec flag of the fd it is made from (a coproc's have it), but never to 0. rc 1: one of
# them is not open any more: tjob._start's __tj_fo is '' (a line says so)
tjob._fds() {
    # (IFS: a number behind `<&` is split by it)
    local __tj_x='' __tj_y='' __tj_z IFS=''
    if [[ -z $__tj_fo ]] || ! { exec {__tj_x}<&${1% *} {__tj_y}<&${1#* }; } 2>/dev/null; then printf '%s\n' "${__TJ_JOB[nm]}: a file of -f is no longer open: nothing run"; return 1; fi
    for __tj_z in "${1% *}" "${1#* }"; do if (( __tj_z > 2 )); then exec {__tj_z}<&-; fi; done
    exec 0<&$__tj_x; exec 3<&0
    if [[ $1 == *' '* ]]; then exec 0<&$__tj_y; exec 4<&0; fi
    exec 0</dev/null {__tj_x}<&- {__tj_y}<&-
}

# tjob._hook FUNC ARGS… — in a batch's process (tjob._start), before its tool: a function of
# tjob.add's -P, -p or -q called. It goes on only when FUNC has returned 0 and left a word in the
# tool's argv (__tj_a: dynamic scope); else the process ends with 125 — also when it is FUNC that ends it, by
# `exit 0`, `set -e` or `${x?}`: the EXIT trap has the last say, and is taken off before anything else
# runs. The process is a subshell: the caller's EXIT trap is not in force in it, nor comes back when
# this one goes; its ERR, DEBUG and RETURN traps would be under `set -E` / `set -T`, so
# tjob._tell takes them off (a clean-up in an ERR trap must not run here, in the middle of the job). FUNC is called in no `||` or `if`, so that a `set -e` counts in it
tjob._hook() {
    trap 'exit 125' EXIT
    "$@"
    if (( $? || ! ${#__tj_a[@]} )); then exit 125; fi
    trap - EXIT
}

# tjob._cd DIR FD ARGV — in a batch's process (tjob._start, a batch of
# tjob.add -c), before its tool: cd -P to DIR, which must be the folder the fd
# FD holds (`-ef` __TJ_FDP/FD: a folder renamed and replaced since, even by a
# link to elsewhere, is refused). The tool's `./NAME` operands are then
# resolved from that working folder: on Linux, macOS and the BSDs that is
# the folder itself, whatever becomes of its path. The Windows runtimes
# resolve a relative path through the working folder's path, so there each
# `./NAME` operand after `--` (in the array ARGV, by name) that is a real
# folder or a regular file is held open (`exec {h}<`) — Windows refuses to
# rename a folder while something inside it is open, so its path stays that
# folder until the tool has removed the last held operand —, and in a batch
# of more than one operand each one that could not be held is taken out of
# ARGV (a line `MARK: cannot hold './NAME' open: not run`: rm, which goes in
# order, would reach it with nothing held; kfm's delete runs such an
# operand in a batch of its own: critic H1). In a batch of tjob.add -k (a
# copy's: cp, mv, ln …, stage 18) every operand is kept as it is and the
# job's staging folder in DIR held instead. That folder named by an operand
# (`./.MARK-job-…/…`) and missing here, on any runtime, nothing is run:
# where the check above knows a path only (__TJ_FD 0), this is not the job's
# folder —; then the check is made again
# (tjob._cdgap between the two: a seam). What is left (a known limit, on
# the Windows runtimes): the time between that last check and the unlink of
# a batch's one operand that cannot be held, and of a batch's last held one.
# rc 1: refused (one line on stdout, the batch's message; the tool not run)
tjob._cd() {
    local -n __tj_ca=$3
    local __tj_o=0 __tj_h __tj_p __tj_n=0 __tj_k __tj_s=${__TJ_JOB[stage]##*/}
    local -a __tj_c=()
    if { cd -P -- "$1" && tjob.isHere "$2"; } 2>/dev/null; then
        tjob._cdgap
        if [[ -n $__tj_s && ! -d ./$__tj_s ]]; then
            for __tj_p in "${__tj_ca[@]}"; do if [[ $__tj_p == "./$__tj_s/"* ]]; then printf '%s\n' "${__TJ_JOB[nm]}: the staging folder is not there: nothing run"; return 1; fi; done
        fi
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
            for __tj_p in "${__tj_ca[@]}"; do if (( __tj_o )); then __tj_n=$(( __tj_n + 1 )); fi; if [ "$__tj_p" = -- ]; then __tj_o=1; fi; done
            __tj_o=0
            if [[ -n $__tj_s && -d ./$__tj_s ]]; then { exec {__tj_h}<"./$__tj_s"; } 2>/dev/null || :; fi
            for __tj_p in "${__tj_ca[@]}"; do
                if [[ -n ${__TJ_CK[${__TJ_JOB[b]:-0}]-} ]]; then __tj_c+=("$__tj_p"); continue; fi
                __tj_k=0
                if (( __tj_o )) && [[ $__tj_p == ./* ]]; then
                    if [[ ! -L $__tj_p ]] && [[ -d $__tj_p || -f $__tj_p ]] && { exec {__tj_h}<"$__tj_p"; } 2>/dev/null; then __tj_k=1; fi
                    if (( ! __tj_k && __tj_n > 1 )); then printf '%s\n' "${__TJ_JOB[nm]}: cannot hold '$__tj_p' open: not run"; continue; fi
                fi
                if [ "$__tj_p" = -- ]; then __tj_o=1; fi
                __tj_c+=("$__tj_p")
            done
            if [ "${__tj_c[${#__tj_c[@]} - 1]}" = -- ]; then return 1; fi
            __tj_ca=("${__tj_c[@]}")
        fi
        if tjob.isHere "$2"; then return 0; fi
    fi
    printf '%s\n' "${__TJ_JOB[nm]}: the folder is no longer the one it was asked in: nothing run"
    return 1
}

# tjob.isHere FD — in tjob._cd, after its cd: rc 0 when the working
# folder is the folder fd FD holds: `.` -ef __TJ_FDP/FD, or where tjob.hold kept
# __TJ_HP[FD], `cd -P .` (the working folder's path resolved again: on the Windows
# runtimes the path string, elsewhere the folder itself) gives __TJ_HP[FD]. REPLY and RESULT kept. rc 2:
# an FD that is no number
tjob.isHere() {
    tjob._num "${1-}" || return 2
    if [[ -n ${__TJ_HP[$1]+x} ]]; then { builtin cd -P . ; } 2>/dev/null && [ "$PWD" = "${__TJ_HP[$1]}" ]; return; fi
    [[ . -ef $__TJ_FDP/$1 ]]
}

# tjob._cdgap — nothing: called by tjob._cd between its first check and
# the holds (a seam: a test moves the folder there)
tjob._cdgap() { :; }

# tjob._go — the next batch (JOB[b]) started; none left: st done. One that
# cannot start: its status (tjob._start's 126 / 127, tjob._done), the next
tjob._go() {
    local __tj_r
    while (( __TJ_JOB[b] < ${#__TJ_O[@]} )); do
        __tj_r=0
        tjob._start || __tj_r=$?
        if (( ! __tj_r )); then return 0; fi
        if ! tjob.isRunning; then tjob._cutAt "$__tj_r"; return 0; fi
        tjob._done "$__tj_r" || return 0
    done
    __TJ_JOB[st]=done
}

# tjob._cutAt R — a function of tjob.add -l has cancelled the job (or ended it) as it got a line of a batch
# whose tool had ended, with status R, or could not start: R is noted (137 for a 0: a cancelled batch never has
# status 0, its output was not read to the end), nothing else is done
tjob._cutAt() { if tjob.isCancelled; then TJOB_STATUS[__TJ_JOB[b]]=$(( $1 ? $1 : 137 )) __TJ_JOB[b]=$(( __TJ_JOB[b] + 1 )); fi; }

# tjob._done R — batch JOB[b] ended with status R: TJOB_STATUS, __TJ_EN = this poll,
# its weight done, b the next; a tool's batch with a status other than 0
# counts in JOB[fail] and with -s stops the job (st stop, rc 1)
tjob._done() {
    local __tj_b=${__TJ_JOB[b]}
    TJOB_STATUS[__tj_b]=$1 __TJ_EN[__tj_b]=${__TJ_JOB[polls]} __TJ_JOB[b]=$(( __tj_b + 1 ))
    __TJ_JOB[act]=${EPOCHREALTIME//[!0123456789]/}
    __TJ_JOB[dw]=$(( __TJ_JOB[dw] + __TJ_W[__tj_b] ))
    if [ "$1" = 0 ] || (( __TJ_Q[__tj_b] )); then return 0; fi
    __TJ_JOB[fail]=$(( __TJ_JOB[fail] + 1 ))
    if (( __TJ_JOB[stop] )); then __TJ_JOB[st]=stop; return 1; fi
}

# tjob._next — the running batch's pipe at its end and its tool gone: the
# tool waited for by pid (tjob._wait), the rest of its live output file run,
# tjob._done, then the next batch, IN THIS POLL (tjob._go: chained)
tjob._next() {
    local __tj_r=0
    tjob._wait "${__TJ_JOB[pid]}" || __tj_r=$?
    tjob._wd 'p 0'
    __TJ_JOB[pid]=''
    if [[ -n ${__TJ_JOB[sfd]} ]]; then tjob._tail 1 0; tjob._tend; fi
    if ! tjob.isRunning; then tjob._cutAt "$__tj_r"; return 0; fi
    tjob._done "$__tj_r" || return 0
    tjob._go
}

# tjob._reap — the tool's pipe is at its end and its pid still answers:
# without a /proc/PID/stat (macOS, FreeBSD) that may be a zombie bash has not
# reaped (seen on macOS CI, stage 19: the SIGCHLD missed, the box up for
# ever). After 0.5 s, then every 0.5 s, a subshell that ends at once: bash's
# wait for it takes every child that has ended. JOB[rp] the time of the next one
tjob._reap() {
    local __tj_t=${EPOCHREALTIME//[!0123456789]/}
    if [[ -r /proc/${__TJ_JOB[pid]}/stat ]]; then return 0; fi
    if [[ -n ${__TJ_JOB[rp]-} ]]; then
        if (( __tj_t < __TJ_JOB[rp] )); then return 0; fi
        ( : ) || :
    fi
    __TJ_JOB[rp]=$(( __tj_t + 500000 ))
}

# tjob._line LINE — one line of the running batch (the C locale; a CR at
# its end dropped; an empty one ignored): a scan's record (tjob._rec); a
# tool's progress line — ` -> ` in it and not `TOOL: ` first (GNU `'SRC' ->
# 'DST'`, BSD `SRC -> DST`, mv's `renamed …`) — counts (JOB[n]) and is the
# current one (JOB[cur]); a batch's with a function for them (JOB[lf]: tjob.add -l) goes
# to it, and is done when that says 0 (once it has cancelled the job it gets no more, the rest is dropped); any other (a message; every line of an
# inner batch, q 2) is kept in TJOB_LINES, control
# characters `?`, its batch in TJOB_LINES_BATCH (at most __TJ_LMAX; JOB[lost] counts the rest)
tjob._line() {
    local __tj_l=${1%$'\r'} __tj_b=${__TJ_JOB[b]}
    if [[ -z $__tj_l ]]; then return 0; fi
    if [ "${__TJ_JOB[q]}" = 1 ]; then tjob._rec "$__tj_l" && return 0
    elif [[ -n ${__TJ_JOB[lf]-} ]]; then
        tjob.isRunning || return 0
        "${__TJ_JOB[lf]}" "$__tj_l" && return 0
    elif [ "${__TJ_JOB[q]}" = 0 ] && [[ $__tj_l == *' -> '* && $__tj_l != "${__TJ_JOB[tool]}: "* ]]; then
        __TJ_JOB[n]=$(( __TJ_JOB[n] + 1 )) __TJ_JOB[cur]=$__tj_l
        return 0
    fi
    if (( ${#TJOB_LINES[@]} < __TJ_LMAX )); then
        TJOB_LINES+=("${__tj_l//[[:cntrl:]]/?}") TJOB_LINES_BATCH+=("$__tj_b")
    else __TJ_JOB[lost]=$(( __TJ_JOB[lost] + 1 )); fi
}

# tjob._lines TEXT — the lines of TEXT (LF between them; an empty one is
# dropped, as tjob._line does), in the C locale, each as tjob._line would
# take it, the common ones here in one loop: a tool's progress lines counted,
# the last one kept (JOB[cur]); a scan's records by tjob._recs. The rest goes
# to tjob._line
tjob._lines() {
    local - __tj_l __tj_c='' __tj_n=0 __tj_o="${__TJ_JOB[tool]}: " IFS=$'\n'
    local -a __tj_a=()
    set -f
    __tj_a=($1)
    if [ "${__TJ_JOB[q]}" = 0 ] && [[ -z ${__TJ_JOB[lf]-} ]]; then
        for __tj_l in ${__tj_a[@]+"${__tj_a[@]}"}; do
            if [[ $__tj_l == *' -> '* && $__tj_l != "$__tj_o"* ]]; then __tj_n=$(( __tj_n + 1 )) __tj_c=$__tj_l
            else tjob._line "$__tj_l"; fi
        done
        if (( __tj_n )); then __TJ_JOB[n]=$(( __TJ_JOB[n] + __tj_n )) __TJ_JOB[cur]=${__tj_c%$'\r'}; fi
    elif [ "${__TJ_JOB[q]}" = 1 ] && [ "${__TJ_JOB[sm]}" = 1 ]; then tjob._recs
    else
        for __tj_l in ${__tj_a[@]+"${__tj_a[@]}"}; do tjob._line "$__tj_l"; done
    fi
}

# tjob._recs — tjob._lines' lines (its array __tj_a: dynamic scope) of a
# scan with -printf. A plain record — `D DEV yS` with D not 0, DEV the device
# of the item started last (JOB[sd]) and that item one of the batch's — only
# counts (TJOB_ENTRIES, JOB[ents], TJOB_BYTES, JOB[dirs]: summed here, stored at the next other
# line and at the end); every other line (an item's start, another device, a
# message) goes to tjob._line and tjob._rec, which decide
tjob._recs() {
    local __tj_l __tj_d __tj_v __tj_p='' __tj_k=-1 __tj_n=0 __tj_z=0 __tj_f=0 __tj_b=${__TJ_JOB[b]}
    for __tj_l in ${__tj_a[@]+"${__tj_a[@]}"} ''; do
        __tj_l=${__tj_l%$'\r'}
        if [[ -n $__tj_p && $__tj_l == [123456789]*"$__tj_p"?* ]]; then
            __tj_d=${__tj_l%%"$__tj_p"*} __tj_v=${__tj_l#*"$__tj_p"}
            if [[ $__tj_d${__tj_v:1} != *[!0123456789]* ]]; then
                __tj_n=$(( __tj_n + 1 ))
                if [[ $__tj_v == d* ]]; then __tj_f=$(( __tj_f + 1 ))
                elif [[ $__tj_v == f?* ]]; then __tj_z=$(( __tj_z + 10#${__tj_v:1} )); fi
                continue
            fi
        fi
        if (( __tj_n )); then
            TJOB_ENTRIES[__tj_k]=$(( TJOB_ENTRIES[__tj_k] + __tj_n )) TJOB_BYTES[__tj_k]=$(( TJOB_BYTES[__tj_k] + __tj_z ))
            __TJ_JOB[ents]=$(( __TJ_JOB[ents] + __tj_n )) __TJ_JOB[dirs]=$(( __TJ_JOB[dirs] + __tj_f ))
            __tj_n=0 __tj_z=0 __tj_f=0
        fi
        if [[ -n $__tj_l ]]; then tjob._line "$__tj_l"; fi
        # (the item the next plain records belong to: only one of this batch's)
        __tj_p='' __tj_k=${__TJ_JOB[sj]}
        if [[ -n ${__TJ_SI[__tj_b]-} && -n ${__TJ_JOB[sd]} ]] && [ "${__TJ_JOB[sb]}" = "$__tj_b" ] \
            && (( __tj_k >= __TJ_SI[__tj_b] && __tj_k < __TJ_SI[__tj_b] + __TJ_SN[__tj_b] )); then
            __tj_p=" ${__TJ_JOB[sd]} " __tj_k=${__TJ_I[__tj_k]}
        fi
    done
}

# tjob._late T US — rc 0: US microseconds have gone since T, or T is still
# to come (the clock was set back: what waits for a time must not wait for
# that one)
tjob._late() {
    local __tj_d=$(( ${EPOCHREALTIME//[!0123456789]/} - $1 ))
    (( __tj_d >= $2 || __tj_d < 0 ))
}

# tjob._tail BLIND T0 — the running batch's live output file (__TJ_LV[b], open
# at JOB[sfd]): the lines written since the last time run (tjob._lines), 256
# at a time, what follows the last LF kept for the next (JOB[sbuf]; past 16 KiB
# run as it is: tjob.poll's cut). A file is read in blocks, a pipe a byte
# a system call. mapfile gives the end of the file as an element although no
# LF ends it yet, and reads on: what the tool writes at that moment is the
# next element, so a line can come in two pieces anywhere in the array. The
# elements are therefore joined and cut again at the LFs. rc 1: BLIND 0 and the poll that began at T0 has had its 30
# ms (JOB[more] 1), there may be more
tjob._tail() {
    local __tj_n __tj_t __tj_l IFS=''
    local -a __tj_a=()
    while :; do
        __tj_a=()
        mapfile -n 256 -u "${__TJ_JOB[sfd]}" __tj_a 2>/dev/null || :
        __tj_n=${#__tj_a[@]}
        if (( ! __tj_n )); then return 0; fi
        __TJ_JOB[act]=${EPOCHREALTIME//[!0123456789]/}
        __tj_t=${__TJ_JOB[sbuf]}"${__tj_a[*]}" __TJ_JOB[sbuf]=''
        if [[ $__tj_t != *$'\n' ]]; then
            __tj_l=''
            if [[ $__tj_t == *$'\n'* ]]; then __tj_l=${__tj_t%$'\n'*} __TJ_JOB[sbuf]=${__tj_t:${#__tj_l}+1}
            else __TJ_JOB[sbuf]=$__tj_t; fi
            if (( ${#__TJ_JOB[sbuf]} > 16384 )); then __TJ_JOB[sbuf]=''; else __tj_t=$__tj_l; fi
        fi
        if [[ -n $__tj_t ]]; then tjob._lines "$__tj_t"; fi
        if (( __tj_n < 256 )) || ! tjob.isRunning; then return 0; fi
        if (( ! $1 )) && tjob._late "$2" 30000; then __TJ_JOB[more]=1; return 1; fi
    done
}

# tjob._tend — that file closed, a last line without LF run; its room given
# back (a copy may need it)
tjob._tend() {
    local __tj_f=${__TJ_JOB[sfd]} __tj_l=${__TJ_JOB[sbuf]} __tj_x=${__TJ_OF[${__TJ_JOB[b]}]-}
    if [[ -z $__tj_f ]]; then return 0; fi
    __TJ_JOB[sfd]='' __TJ_JOB[sbuf]=''
    exec {__tj_f}<&-
    if [[ -n $__tj_l ]]; then tjob._line "$__tj_l"; fi
    if [[ -f $__tj_x && ! -L $__tj_x ]]; then { : > "$__tj_x"; } 2>/dev/null || :; fi
}

# tjob.live B — batch B's stdout (a scan's records, cp's -v lines) through
# a live output file of the job's (tjob.sink), read while it grows
# (tjob._tail). No staging folder (a delete's job), or no file made: the
# pipe, as any batch's. REPLY and RESULT kept. rc 2, nothing changed: B is not the number of a batch that waits
tjob.live() {
    local RESULT=''
    if ! tjob._num "${1-}" || ! tjob._may; then return 2; fi
    set -- "$(( 10#$1 ))"
    if (( $1 >= ${#__TJ_O[@]} || $1 < __TJ_JOB[b] )) || { tjob.isRunning && (( $1 == __TJ_JOB[b] )); }; then return 2; fi
    if tjob.sink; then __TJ_OF[$1]=$RESULT __TJ_LV[$1]=1; fi
}

# tjob.poll [BLIND] — a poll of the running batch, in the C locale (BLIND 0 or 1; none: 0): the
# whole lines in JOB[buf] run (tjob._lines), then a read (`-d '' -n 4096`,
# see the top) into buf; BLIND 0 (the UI): only while `read -t 0` finds
# something (the end of the pipe counts), 0.01 s each, for at most ~30 ms
# (the budget: JOB[more] 1, the next event read does not wait); BLIND 1
# (headless, the end of the keys): reads of 0.25 s. A read that times out
# ends the poll (its lines run first) — in a UI poll only one that got
# nothing: the Windows runtimes read a pipe a byte a syscall, ~150 bytes in
# 0.01 s, so a slice there mostly times out with bytes. The end of the pipe: the last line
# without LF run, the pipe closed (JOB[fd] ''); while the tool still runs
# (kproc.alive; kproc.isChild, not known: it is) a UI poll ends there and the
# next ones look again (L2); once it is gone (headless: at once) tjob._next (wait by
# pid, the next batch started) and the reading goes on in THIS poll. A line
# past 16 KiB with no LF is run as it is (cut). A work batch (__TJ_Q 3): its
# function called (each call a bounded part) until it is done (rc 1: the
# batch done, the next started) or the poll's budget is spent (30 ms; 0.1 s
# BLIND). JOB[polls] counts the polls. REPLY and RESULT kept, whatever the job's functions do to them.
# rc 2, nothing done: another BLIND. With no open job nothing, rc 0
tjob.poll() {
    if ! [[ ${1-0} == [01] ]]; then return 2; fi
    tjob.isOpen || return 0
    set -- "${1-0}"
    local RESULT='' REPLY=''
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tj_l __tj_r __tj_e=0 __tj_t=0.01 __tj_0=${EPOCHREALTIME//[!0123456789]/} __tj_s=0
    if (( $1 )); then __tj_t=0.25; fi
    __TJ_JOB[polls]=$(( __TJ_JOB[polls] + 1 )) __TJ_JOB[more]=0
    while [ "${__TJ_JOB[st]}" = run ]; do
        if [[ -n ${__TJ_JOB[wk]} ]]; then
            __tj_r=0 __TJ_JOB[iw]=1
            "${__TJ_JOB[wk]}" || __tj_r=$?
            __TJ_JOB[iw]=''
            # (cancelled by the function itself: no batch after it, and the job stays cancelled)
            if ! tjob.isRunning; then return 0; fi
            if (( ! __tj_r )); then
                if tjob._late "$__tj_0" "$(( $1 ? 100000 : 30000 ))"; then
                    if (( ! $1 )); then __TJ_JOB[more]=1; fi
                    return 0
                fi
                continue
            fi
            __TJ_JOB[wk]=''
            tjob._done "$(( __tj_r == 1 ? 0 : __tj_r ))" || return 0
            tjob._go
            continue
        fi
        # (after each line run: a function of tjob.add -l may have cancelled the job, or ended it)
        if [[ -n ${__TJ_JOB[sfd]} ]]; then tjob._tail "$1" "$__tj_0" || return 0; tjob.isRunning || return 0; fi
        if [[ ${__TJ_JOB[buf]} == *$'\n'* ]]; then
            __tj_l=${__TJ_JOB[buf]%$'\n'*}
            __TJ_JOB[buf]=${__TJ_JOB[buf]:${#__tj_l}+1}
            tjob._lines "$__tj_l"
            tjob.isRunning || return 0
        fi
        if (( __tj_e == 2 )); then return 0; fi
        if (( __tj_e == 1 || ${#__TJ_JOB[buf]} > 16384 )); then tjob._line "${__TJ_JOB[buf]}"; tjob.isRunning || return 0; __TJ_JOB[buf]=''; fi
        if (( __tj_e == 1 )); then
            __tj_e=0 __tj_l=${__TJ_JOB[fd]} __TJ_JOB[fd]=''
            exec {__tj_l}<&-
        fi
        if [[ -z ${__TJ_JOB[fd]} ]]; then
            if (( ! $1 )) && kproc.alive "${__TJ_JOB[pid]}" && { kproc.isChild "${__TJ_JOB[pid]}" || (( $? == 3 )); }; then
                tjob._reap
                if kproc.alive "${__TJ_JOB[pid]}"; then return 0; fi
            fi
            if (( ! $1 )) && [[ -n ${__TJ_JOB[sfd]} ]]; then tjob._tail 0 "$__tj_0" || return 0; tjob.isRunning || return 0; fi
            tjob._next
            continue
        fi
        if (( ! $1 )); then
            # (one slice at least: a shell held up before it would take nothing, FM-N34)
            if (( __tj_s )) && tjob._late "$__tj_0" 30000; then __TJ_JOB[more]=1; return 0; fi
            __tj_s=1
            read -t 0 -u "${__TJ_JOB[fd]}" 2>/dev/null || return 0
        fi
        __tj_l='' __tj_r=0
        if (( __TJ_NG )); then tjob.guard "$__tj_t"; fi
        if [[ ${LC_ALL[@]@a} == *r* ]]; then
            IFS= read -r -t "$__tj_t" -d '' -n 4096 -u "${__TJ_JOB[fd]}" __tj_l 2>/dev/null || __tj_r=$?
        else
            LC_ALL=C IFS= read -r -t "$__tj_t" -d '' -n 4096 -u "${__TJ_JOB[fd]}" __tj_l 2>/dev/null || __tj_r=$?
        fi
        if (( __TJ_NG )); then tjob.guard; fi
        if [[ -n $__tj_l ]]; then __TJ_JOB[buf]+=$__tj_l __TJ_JOB[act]=${EPOCHREALTIME//[!0123456789]/}; fi
        if (( __tj_r > 128 )) && { (( $1 )) || [[ -z $__tj_l ]]; }; then __tj_e=2; elif (( __tj_r && __tj_r <= 128 )); then __tj_e=1; fi
    done
}

# tjob.run — the batches not run yet (from JOB[b]) of a job that is new,
# done or stopped: the first started; if the job runs then, the function of
# tjob.onWait is called, once, whatever it returns; then, as without one, the job is
# polled here (tjob.poll 1) while it runs. rc 0 every batch ran (RESULT = how many of the job's tools failed,
# JOB[fail]: their statuses in TJOB_STATUS, the messages in TJOB_LINES); 1 cancelled (tjob.cancel:
# the tool killed, the staging folder removed; also returned again for a cancelled
# job); 2 stopped by a failing batch (-s; how many failed: tjob.get fail); 3 no open job or one running
tjob.run() {
    local __tj_r=0
    tjob._run || __tj_r=$?
    RESULT=''
    if (( __tj_r )); then return "$__tj_r"; fi
    RESULT=${__TJ_JOB[fail]}
}
# tjob._sbon — __TJ_SB detected, once a session: how a tool is made to write its lines at once. 0: it is
# not (macOS, no stdbuf). 1: `stdbuf -oL`. 2: that of uutils (the coreutils of Ubuntu since 25.10): each
# call of it leaves a folder `.tmpXXXXXX` in $TMPDIR, for ever. So it is called here once, with a
# folder of our own that goes at once, and a batch gets its library __TJ_SBL by the same two
# variables that it sets. The library is one of the system's (Ubuntu), or, where uutils was built without,
# in that folder: then it stays open in this process, and __TJ_SBL is /proc/PID/fd/N.
# The version is asked on Linux only
tjob._sbon() {
    local __tj_v='' __tj_d=${TMPDIR-} __tj_p='' __tj_f
    __TJ_SB=0
    if [[ $OSTYPE == darwin* ]] || ! type -P stdbuf >/dev/null; then return 0; fi
    if [[ $OSTYPE == linux* ]]; then __tj_v=$(exec stdbuf --version </dev/null 2>/dev/null) || :; fi
    if [[ $__tj_v != *uutils* ]]; then __TJ_SB=1; return 0; fi
    if ! tjob._abs "$__tj_d" || ! [[ -d $__tj_d && -w $__tj_d && -x $__tj_d ]]; then __tj_d=/tmp; fi
    __tj_d=$__tj_d/.tjob-sb-$BASHPID-$RANDOM$RANDOM
    ( umask 077; exec mkdir -m 700 -- "$__tj_d" ) </dev/null 2>/dev/null || return 0
    __tj_v=$(exec env "TMPDIR=$__tj_d" stdbuf -oL env </dev/null 2>/dev/null) || :
    __tj_v=$'\n'$__tj_v$'\n'
    if [[ $__tj_v == *$'\n'LD_PRELOAD=* ]]; then
        __tj_p=${__tj_v##*$'\n'LD_PRELOAD=}; __tj_p=${__tj_p%%$'\n'*}; __tj_p=${__tj_p##*:}
    fi
    if ! [[ $__tj_p == /* && -f $__tj_p ]]; then :
    elif [[ $__tj_p != "$__tj_d"/* ]]; then __TJ_SB=2 __TJ_SBL=$__tj_p
    elif { exec {__tj_f}<"$__tj_p"; } 2>/dev/null; then
        if [[ -r /proc/$BASHPID/fd/$__tj_f ]]; then __TJ_SB=2 __TJ_SBL=/proc/$BASHPID/fd/$__tj_f
        else exec {__tj_f}<&-; fi
    fi
    rm -rf -- "$__tj_d" >/dev/null 2>&1 || :
}
# tjob._run — tjob.run without its answer: neither the batches nor the caller's functions change
# REPLY or RESULT of who runs the job
tjob._run() {
    local RESULT='' REPLY=''
    if [ "${__TJ_JOB[st]:-idle}" = cancel ]; then return 1; fi
    tjob._open || return 3
    if (( __TJ_JOB[b] >= ${#__TJ_O[@]} )); then return 0; fi
    # (2: the library may be gone with the process that had it open)
    if [[ -z $__TJ_SB ]] || { [ "$__TJ_SB" = 2 ] && ! [[ -r $__TJ_SBL ]]; }; then tjob._sbon; fi
    tjob._wdon
    __TJ_JOB[st]=run __TJ_JOB[more]=1
    tjob._go
    if tjob.isRunning && [[ -n ${__TJ_JOB[ow]} ]]; then "${__TJ_JOB[ow]}" || :; tjob.guard; fi
    while tjob.isRunning; do tjob.poll 1; done
    case ${__TJ_JOB[st]} in done) return 0 ;; cancel) return 1 ;; *) return 2 ;; esac
}

# tjob.cancel — the running job cancelled (S5, S9): the tool's tree
# killed (tjob._kill), its pipe closed, the tool waited for by pid (its
# status in TJOB_STATUS: 143, 137; never 0, also where the tool ended by itself in that moment, caught TERM
# and ended well, or was ended by the Windows runtimes' `kill -f`: 137), the staging folder removed (tjob._rm); st
# cancel. A tool still running after the kill (a D-state one): not waited
# for (L2), TJOB_STATUS '', its pid in JOB[stuck]; any other process of the tree
# still alive (tjob._kill's REPLY) joins JOB[stuck] and is told to the
# watchdog (`z PID STIME`); with any, the staging folder and those left to
# the watchdog (tjob.end says `stuck`). A work batch: nothing to kill.
# After tjob.keep 1 (a copy's finish, stage 18) the staging folder is kept
# for tjob.end: what is still in it says what was not placed. REPLY and RESULT kept; rc 0, and with
# no open job nothing is done
tjob.cancel() {
    tjob.isOpen || return 0
    local __tj_p=${__TJ_JOB[pid]} __tj_f=${__TJ_JOB[fd]} __tj_r='' __tj_k='' __tj_s='' __tj_d RESULT='' REPLY='' IFS=' '
    __TJ_JOB[wk]=''
    if [[ -n $__tj_p ]]; then
        if [[ -n ${__TJ_JOB[sfd]} ]]; then __tj_d=${__TJ_JOB[sfd]} __TJ_JOB[sfd]='' __TJ_JOB[sbuf]=''; exec {__tj_d}<&-; fi
        REPLY=''
        tjob._kill "$__tj_p" "$BASHPID" || __tj_k=$REPLY
        if [[ -n $__tj_f ]]; then exec {__tj_f}<&-; fi
        if kproc.alive "$__tj_p" && { kproc.isChild "$__tj_p" || (( $? == 3 )); }; then __tj_s=$__tj_p
        else
            __tj_r=0
            tjob._wait "$__tj_p" || __tj_r=$?
            if [ "$__tj_r" = 0 ]; then __tj_r=137; fi
            tjob._wd 'p 0'
        fi
        # (the rest of the tree still alive: stuck too, each told to the watchdog)
        for __tj_d in $__tj_k; do
            if [ "$__tj_d" = "$__tj_p" ] || ! kproc.alive "$__tj_d"; then continue; fi
            __tj_s+="${__tj_s:+ }$__tj_d"
            kproc.startTime "$__tj_d" || :
            tjob._wd "z $__tj_d $RESULT"
        done
        __TJ_JOB[stuck]=$__tj_s
        __TJ_JOB[pid]='' __TJ_JOB[fd]=''
        tjob._done "$__tj_r" || :
    fi
    __TJ_JOB[st]=cancel
    if [[ -z ${__TJ_JOB[stuck]} ]] && ! [ "${__TJ_JOB[keep]-}" = 1 ]; then tjob._rm || :; fi
}

# tjob.end — see above (a job still running is cancelled first; a
# failed removal tells the watchdog to leave the folder). RESULT kept, '' when it fails
tjob.end() {
    tjob.isOpen || return 0
    tjob._end && return 0
    RESULT=''
    return 1
}
tjob._end() {
    local __tj_r=0 __tj_y='' RESULT='' REPLY=''
    if [ "${__TJ_JOB[st]}" = run ]; then tjob.cancel; fi
    if [[ -n ${__TJ_JOB[stuck]} ]]; then __tj_r=1 __tj_y=stuck
    elif ! tjob._rm; then __tj_r=1 __tj_y=$REPLY; tjob._wd 's '; fi
    tjob._wdoff
    __TJ_JOB[st]=idle __TJ_JOB[stage]='' __TJ_JOB[why]=$__tj_y
    return "$__tj_r"
}

# ---- the job's own folder and files; work in this process ---------------------------------

# tjob.folder — RESULT = the job's folder for its manifests' files, in the
# staging folder (tjob.isStage asked): `.MARK-mf-PID-K` (K the staging counter
# __TJ_K; a name that is there is passed over: a staged item may have any name),
# made by `mkdir` without -p once per job (JOB[mfd]; a fork, never in a poll
# but where it was removed meanwhile), a folder and not a link. rc 1: no
# staging folder, or none made in 16 tries
tjob.folder() {
    local __tj_s=${__TJ_JOB[stage]-} __tj_p=${__TJ_JOB[mfd]-} __tj_i
    RESULT=''
    if [[ -z $__tj_s ]] || ! tjob.isStage "$__tj_s"; then return 1; fi
    if [[ $__tj_p == "$__tj_s/.${__TJ_JOB[nm]}-mf-"* && -d $__tj_p && ! -L $__tj_p ]]; then RESULT=$__tj_p; return 0; fi
    __TJ_JOB[mfd]=''
    for (( __tj_i = 0; __tj_i < 16; __tj_i++ )); do
        __TJ_K=$(( __TJ_K + 1 ))
        __tj_p=$__tj_s/.${__TJ_JOB[nm]}-mf-$BASHPID-$__TJ_K
        if [[ -e $__tj_p || -L $__tj_p ]]; then continue; fi
        if mkdir -- "$__tj_p" </dev/null 2>/dev/null && [[ -d $__tj_p && ! -L $__tj_p ]]; then
            __TJ_JOB[mfd]=$__tj_p RESULT=$__tj_p
            return 0
        fi
        if ! [[ -e $__tj_p || -L $__tj_p ]]; then break; fi
    done
    return 1
}

# tjob.sink — RESULT = a new empty file for a batch's stdout in the job's
# manifest folder (tjob.folder): `m-K`, K the staging counter __TJ_K. A name that
# is there is passed over, tested with -e / -L first (noclobber would open a
# FIFO or a device of that name), then made exclusively (noclobber: O_EXCL)
# without a fork. rc 1: no such folder, or no file made in 16 tries
tjob.sink() {
    local -
    local __tj_s __tj_i __tj_p
    tjob.folder || return 1
    __tj_s=$RESULT RESULT=''
    set -C
    for (( __tj_i = 0; __tj_i < 16; __tj_i++ )); do
        __TJ_K=$(( __TJ_K + 1 ))
        __tj_p=$__tj_s/m-$__TJ_K
        if [[ -e $__tj_p || -L $__tj_p ]]; then continue; fi
        if { : > "$__tj_p"; } 2>/dev/null && [[ -f $__tj_p && ! -L $__tj_p ]]; then RESULT=$__tj_p; return 0; fi
    done
    return 1
}

# tjob.progress N [M] — the progress a work batch shows, `N of M`: N a number, or
# `+Q`, Q more than now; M left out, as it is. REPLY and RESULT kept. rc 2, nothing changed: an N
# or M that is no number. With no open job (tjob.work's loop) nothing, rc 0
tjob.progress() {
    if (( ! $# )) || ! tjob._num "${1#+}" || { (( $# > 1 )) && ! tjob._num "$2"; }; then return 2; fi
    tjob.isOpen || return 0
    if [[ $1 == +* ]]; then __TJ_JOB[wn]=$(( ${__TJ_JOB[wn]:-0} + 10#${1#+} )); else __TJ_JOB[wn]=$(( 10#$1 )); fi
    if (( $# > 1 )); then __TJ_JOB[wm]=$(( 10#$2 )); fi
}

# tjob.progressBase — what the inner batches added next show, `n of N`, counts from
# the weight done now, not from the job's first batch. REPLY and RESULT kept. With no open job
# nothing, rc 0
tjob.progressBase() {
    tjob.isOpen || return 0
    __TJ_JOB[m0]=${__TJ_JOB[dw]} __TJ_JOB[wn]=0 __TJ_JOB[wm]=0
}

# tjob.work FN — FN run to its end: a function that does a bounded part of
# a work each call (its state: locals of its caller's, by dynamic
# scope: no frame between, the UI's either, may have such a name, so none that begins
# with `__tj_`) and returns 0
# while there is more, 1 when it is done; it shows its progress by
# tjob.progress. With an open job and no batch waiting: a work batch of the job (__TJ_Q
# 3, tjob.poll runs it in its polls — 30 ms a UI poll, 0.1 s a headless
# one —, the box `Verifying…`, `wn of wm`; cancel works), and FN may add batches,
# which run after it (tjob.add, tjob.workAdd); else here, in a
# loop. REPLY and RESULT kept, whatever FN does to them. rc 0 done; 1 cancelled (the job:
# tjob.cancel); 2 no function FN
tjob.work() {
    if [[ -z ${1-} ]] || ! declare -F -- "$1" >/dev/null; then return 2; fi
    local RESULT='' REPLY=''
    if tjob.isReady; then
        tjob.progress 0 0
        tjob._add 3 0 "$1"
        tjob.run || return 1
        return 0
    fi
    while "$1"; do :; done
    return 0
}

# ---- held folders -------------------------------------------------------------------------

# tjob.hold PATH — RESULT = an fd open on PATH (read-only) that is PATH;
# rc 1: none could be opened, or it is not PATH here (the fd closed); 2: no PATH.
# Where __TJ_FDP/FD names what the fd holds (__TJ_FD 1: Linux, the Windows runtimes,
# FreeBSD with fdescfs) `-ef` __TJ_FDP/FD tells, now and later (tjob.held).
# Where it does not (__TJ_FD 0: macOS' /dev/fd for a folder, FreeBSD without
# fdescfs) a folder's physical path at this moment is kept instead (__TJ_HP[FD],
# tpath.getPhysicalPath), and tjob.held compares a later path's with it: a path
# swapped for a link to elsewhere — or with a link on it — is refused; a
# folder replaced by another real one at the same physical path is not (a
# known limit there). No fork
tjob.hold() {
    local __tj_f=''
    RESULT=''
    if (( ! $# )); then return 2; fi
    { exec {__tj_f}<"$1"; } 2>/dev/null || return 1
    unset "__TJ_HP[$__tj_f]"
    if [[ $__TJ_FDP/$__tj_f -ef $1 ]]; then RESULT=$__tj_f; return 0; fi
    tjob._fd
    if (( ! __TJ_FD )) && [[ -d $1 ]] && tpath.getPhysicalPath "$1" >/dev/null; then __TJ_HP[$__tj_f]=$RESULT RESULT=$__tj_f; return 0; fi
    RESULT=''
    exec {__tj_f}<&-
    return 1
}

# tjob.held PATH FD — rc 0 when PATH is the folder fd FD holds
# (tjob.hold's): `-ef` __TJ_FDP/FD, or where __TJ_HP[FD] is kept, PATH a folder whose
# physical path is __TJ_HP[FD]. REPLY and RESULT kept. rc 2: an FD that is no number
tjob.held() {
    local __tj_k=1 RESULT=''
    tjob._num "${2-}" || return 2
    if [[ -z ${__TJ_HP[$2]+x} ]]; then [[ $1 -ef $__TJ_FDP/$2 ]]; return; fi
    if [[ -d $1 ]] && tpath.getPhysicalPath "$1" >/dev/null && [ "$RESULT" = "${__TJ_HP[$2]}" ]; then __tj_k=0; fi
    return "$__tj_k"
}

# tjob.heldAt FD — RESULT = the path that a folder is compared with (`-ef`) to
# tell whether it is the one the fd FD holds (tjob.hold's): __TJ_HP[FD], where that is
# kept, else __TJ_FDP/FD. For who cannot give tjob.held a path: `.` in a batch's process. rc 2: an
# FD that is no number
tjob.heldAt() {
    RESULT=''
    tjob._num "${1-}" || return 2
    RESULT=${__TJ_HP[$1]-$__TJ_FDP/$1}
}

# tjob.heldRef FD — RESULT = __TJ_FDP/FD: the word that stands for the held fd FD where a path
# goes (a REF of tjob.heldPath, of the engines); rc 2: an FD that is no number. tjob.heldNum REF — RESULT = that FD;
# rc 1: REF is no such word
tjob.heldRef() {
    RESULT=''
    tjob._num "${1-}" || return 2
    RESULT=$__TJ_FDP/$1
}
tjob.heldNum() {
    RESULT=''
    if [[ ${1-} != "$__TJ_FDP"/* ]] || ! tjob._num "${1##*/}"; then return 1; fi
    RESULT=${1##*/}
}

# tjob.heldTells — rc 0: __TJ_FDP/FD names what the fd FD holds here, a folder too
# (__TJ_FD: tjob._fd). REPLY and RESULT kept
tjob.heldTells() { tjob._fd; (( __TJ_FD )); }

# tjob.heldPath PATH REF — rc 0 as tjob.held for a REF of the form __TJ_FDP/FD, else
# when PATH is REF (`-ef`). REPLY and RESULT kept
tjob.heldPath() {
    local RESULT=''
    if tjob.heldNum "${2-}"; then tjob.held "$1" "$RESULT"; return; fi
    [[ ${1-} -ef ${2-} ]]
}

# tjob._fd — __TJ_FD: whether __TJ_FDP/N is what fd N holds, a folder too (an fd
# on `/`, `-ef`), probed once a session; 0 not (tjob.hold then keeps
# physical paths)
tjob._fd() {
    local __tj_f=''
    if [[ -n $__TJ_FD ]]; then return 0; fi
    __TJ_FD=0
    { exec {__tj_f}</; } 2>/dev/null || return 0
    if [[ $__TJ_FDP/$__tj_f -ef / ]]; then __TJ_FD=1; fi
    exec {__tj_f}<&-
}

# tjob.tool OUT TOOL ARGS… — TOOL run once, as a batch's tool runs (env:
# never a shell function of that name; LC_ALL=C, MSYS / CYGWIN as there;
# stdin /dev/null; the shell's other fds closed, kproc.closeFds), its
# stdout and stderr into OUT. rc its status; 2, and nothing run: no OUT, a TOOL that tjob.add refuses. REPLY
# and RESULT kept. The probes' only fork (one a call)
tjob.tool() {
    if [[ -z ${1-} ]] || ! tjob._word "${2-}"; then return 2; fi
    local __tj_o=$1
    shift
    ( kproc.closeFds; exec env LC_ALL=C MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict "$@" </dev/null >"$__tj_o" 2>&1 )
}
