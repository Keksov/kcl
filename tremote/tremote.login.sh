#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tremote.login.sh}../../kbool.sh" || return
kk.unit tremote.login || return $__kk_unit_rc

# A part of tremote, loaded by tremote.sh: `kk.uses tremote`, never this unit alone. In it: what ssh asks for
# at a login, the host key, a pass phrase, a password, a code; what the user answers; the secret that is kept.
#
# ssh has no terminal here: it starts SSH_ASKPASS with the question and takes its output for the answer. That program is
# bash itself, and BASH_ENV a file of the private folder, ask-N (__TRM_ASKER): bash reads it before it looks for a
# script of the question's name, `$0` is the question there, and the file ends that bash. No script of ours would
# do with Windows' ssh.exe, which starts programs and .cmd only; and a .cmd has the question, a server's own words,
# read by cmd.exe as a command line (`%NAME%` in it came out replaced).
#
# Files beside ask-N, all of one Start; when ask-N has gone nothing is answered any more:
#   .q      the question: the name of its FIFO ('' a host key's), LF, ssh's words
#   .ask    it is whole, and the user's
#   .s-PID  the FIFO of that question, made by the process PID that waits there for the answer, and for no other
#   .yes    the host keys that the user has taken: HOST, LF, FINGERPRINT, LF each
#   .no     nobody is there to be asked
#   .giver  a child of this shell (_giver) has the secret that is kept: a question for a secret is .is, and not .ask. It
#           renames that, to .gave or to .ask: one of the two, once, whoever looks or removes the files meanwhile
# A secret is in this shell, in a child of it for the moment of the handing over, in a pipe's buffer, in that bash
# and in ssh: in no file, no argument, no environment variable. A child that stays (the watchdog) drops it first (_shut).
#
# A host key's question is refused at once and ssh ends, whoever has to think; after a yes a new ssh is started, and
# only the same question, with that very fingerprint, is answered: by the fingerprint, which ssh compares once more.

# __TRM_SEC the secrets: `OBJECT on` KeepSecret was called; `OBJECT q` and `OBJECT s` the question and the secret that led to
# a login; `OBJECT tq` and `OBJECT ts` those of the login that is under way
declare -gA __TRM_SEC
__TRM_SEC+=()

IFS= read -r -d '' __TRM_ASKER <<'ASKER' || :
{ set +xv; } 2>/dev/null
# (the question is `$0`, but for a bash before 5.2, which still has its own name there: then the second of its two words)
__trm_q=$0
if [[ $0 == "$BASH" || ${0##*/} == bash || ${0##*/} == bash.exe ]]; then
    __trm_q='' __trm_w=()
    if [[ -r /proc/$$/cmdline ]]; then mapfile -d '' -t __trm_w < "/proc/$$/cmdline"; fi
    if [[ ${#__trm_w[@]} == 2 && ${__trm_w[1]} != -* ]]; then __trm_q=${__trm_w[1]}; fi
fi
# (every bash below ssh comes by here, one that the user's own ProxyCommand runs too: ours is called `/./bash`. What a native
# program has started has lost that: there it has to be no script, but for an old ssh, which puts nothing in front of
# a server's words, so that they could be a file's name)
if [[ -z ${BASH_EXECUTION_STRING+x} && ( $BASH == */./bash || $PPID -lt 2 && -n $__trm_q && ( -n ${__TRM_OLD-} || ! -e $__trm_q ) ) ]]; then
    exec 2>/dev/null </dev/null
    unset -v BASH_ENV
    LC_ALL=C a=$__TRM_ASK q=$__trm_q s='' v='' n=ask i=0
    cd / || :
    # (`none`: only to be shown, a key to be touched)
    case ${SSH_ASKPASS_PROMPT-} in none) exit 0 ;; confirm) exit 1 ;; esac
    if [[ -e $a.no || ! -e $a || -z $q ]]; then exit 1; fi
    # (`fingerprint is SHA256:... .`; since 10.1 `fingerprint is: SHA256:...`)
    if [[ $q == "The authenticity of host '"*'key fingerprint is'* ]]; then
        if [[ -e $a.yes ]]; then
            while IFS= read -r h && IFS= read -r f; do
                if [[ -n $h && -n $f && $q == "The authenticity of host '$h ("*'key fingerprint is'?(:)" $f"[.$'\n']* ]]; then printf '%s\n' "$f"; exit 0; fi
            done < "$a.yes"
        fi
        printf '\n%s' "$q" > "$a.q" && : > "$a.ask"
        exit 1
    fi
    # (a yes or no that is asked in any other words: never anybody's secret)
    if [[ $q == *'(yes/no'* || $q == "Please type 'yes'"* ]]; then exit 1; fi
    s=$a.s-$$
    ( umask 077; exec mkfifo -- "$s" ) && exec 9<>"$s" || exit 1
    if [[ -e $a.giver ]]; then n=is; fi
    printf '%s\n%s' "s-$$" "$q" > "$a.q" && : > "$a.$n" || exit 1
    # (both ends are open here: nobody's opening waits. Its parent is not known under a native program. A read that
    # is timed can lose the LF: the end is a byte of its own. An hour at most)
    while (( ++i < 18000 )) && [[ -e $a && -p $s ]] && { (( PPID < 2 )) || kill -0 "$PPID"; }; do
        # (who should have looked at it has gone)
        if [[ $n == is && $i == 25 ]]; then mv -f -- "$a.is" "$a.ask"; fi
        x=''
        IFS= read -r -t 0.2 x <&9
        v+=$x
        if [[ $v == *$'\004' ]]; then printf '%s\n' "${v%?}"; exit 0; fi
    done
    exit 1
fi
unset -v __trm_q __trm_w
# (BASH_ENV stays: a script may start the ssh that asks)
if [[ -n ${__TRM_ENV-} && -f $__TRM_ENV ]]; then . "$__TRM_ENV"; fi
ASKER

# ---- at the start of an ssh -------------------------------------------------
# _login BATCH — the files of a new Start, N the number of the next name; rc 1: they cannot be written
tremote._login() {
    local __trm_a=${__trm_D[_dir]}/ask-$(( __TRM_N + 1 )) __trm_i __trm_o __trm_p
    __trm_D[_at]=$__trm_a __trm_D[_more]='' __trm_D[_had]=''
    {
        printf %s "$__TRM_ASKER" >| "$__trm_a" || return 1
        if [[ -n $1 ]]; then : >| "$__trm_a.no" || return 1; fi
        if [[ -n ${__trm_D[_yes]} ]]; then printf %s "${__trm_D[_yes]}" >| "$__trm_a.yes" || return 1; fi
    } 2>/dev/null
    # (an old ssh does not say which server asks: no answer without the user's eyes)
    if [[ -z $1 && -n ${__TRM_SEC[$__inst__ q]+x} ]] && (( ! __TRM_SSH[old] )); then
        { : >| "$__trm_a.giver"; } 2>/dev/null || return 1
        tremote._spawn tremote._giver "$__trm_a"
        if [[ -z $__trm_p ]]; then tremote._rmf "$__trm_a.giver"; else tremote._go; exec {__trm_i}>&- {__trm_o}<&-; fi
    fi
}
tremote._rmf() { rm -f -- "$@" 2>/dev/null || :; }
# _loginOver — no question is answered from now on. A login that has not come through (_welcome): the secret that it was given
# is forgotten, whatever the cause was: a wrong one that is sent again and again locks an account
tremote._loginOver() {
    local __trm_a=${__trm_D[_at]}
    if [[ -n $__trm_a ]]; then
        tremote._rmf "$__trm_a" "$__trm_a".{giver,is,ask,q,yes,no}
        # (looked at when .is has gone: nothing can become .gave now)
        if [[ -e $__trm_a.gave ]]; then tremote._rmf "$__trm_a.gave"; unset -v "__TRM_SEC[$__inst__ q]" "__TRM_SEC[$__inst__ s]"; fi
        unset -v "__TRM_SEC[$__inst__ tq]" "__TRM_SEC[$__inst__ ts]"
    fi
    __trm_D[_at]='' __trm_D[_q]='' __trm_D[_qt]='' __trm_D[_fifo]='' __trm_D[_more]='' __trm_D[_had]=''
}
# _asked ASK — the files ASK* have gone, but for FIFOs, so who waits at one of those goes too, a fifth of a second later. One that hangs in the opening of its FIFO (seen
# once on Git-bash, at full CPU) does not look; and below a native ssh.exe it is in no process group of ssh's: after a second it is ended. Only on the
# Cygwin family, and only when it is ours for certain: a bash without a parent there, no younger than the FIFO that it has made in our private
# folder, with its PID in the name; who is given that number later is younger
tremote._asked() {
    local RESULT='' __trm_f __trm_p __trm_x='' __trm_i
    if shopt -q failglob; then __trm_x=1; shopt -u failglob; fi
    set -- "$1"*.s-*
    if [[ -n $__trm_x ]]; then shopt -s failglob; fi
    for __trm_f; do
        __trm_p=${__trm_f##*-}
        if [[ ! -p $__trm_f || ! -r /proc/$__trm_p/exename ]] || tremote._gone "$__trm_p" 1000000; then continue; fi
        for (( __trm_i = 0; __trm_i < 5; __trm_i++ )); do
            __trm_x=''
            { IFS= read -r -d '' __trm_x < "/proc/$__trm_p/exename"; } 2>/dev/null || :
            __trm_x=${__trm_x%$'\n'}
            if [[ ! -d /proc/$__trm_p || /proc/$__trm_p -nt $__trm_f ]] || [[ $__trm_x != */bash && $__trm_x != */bash.exe ]]; then break; fi
            if ! kproc.parent "$__trm_p" || [[ $RESULT != 1 ]]; then break; fi
            # (a signal of the runtime's is for a process that still answers; its own `kill -f` has Windows end it)
            if (( ! __trm_i )); then kill -KILL "$__trm_p" 2>/dev/null || :
            elif __trm_x=$(type -P kill); then "$__trm_x" -f -KILL "$__trm_p" >/dev/null 2>&1 </dev/null || :; fi
            if tremote._gone "$__trm_p" 300000; then break; fi
        done
    done
}
# _askEnv — in the child that becomes ssh: who is asked. A jump host's ssh, which has none of our options, has it too (F27)
tremote._askEnv() {
    local __trm_b=${BASH-} __trm_a=${__trm_D[_at]}
    if ! tjob._abs "$__trm_b" || [[ ${__trm_b##*/} != bash && ${__trm_b##*/} != bash.exe ]]; then __trm_b=$(type -P bash) || __trm_b=''; fi
    # (in posix mode bash reads no BASH_ENV; and nobody's -x)
    export -n SHELLOPTS BASHOPTS
    unset -v POSIXLY_CORRECT SSH_ASKPASS_PROMPT
    if [[ ${__TRM_SSH[log]} == INFO ]]; then
        __trm_b=$(cygpath -m -- "$__trm_b") && __trm_a=$(cygpath -m -- "$__trm_a") || __trm_b=''
        if [[ -n $__trm_b && $__trm_b != *.exe ]]; then __trm_b+=.exe; fi
    elif [[ -n $__trm_b ]]; then __trm_b=${__trm_b%/*}/./bash; fi
    if [[ -z $__trm_b ]]; then export SSH_ASKPASS_REQUIRE=never; unset -v SSH_ASKPASS DISPLAY; return 0; fi
    # (the value of BASH_ENV is expanded, what comes out is not)
    export __TRM_ENV=${BASH_ENV-} BASH_ENV='$__TRM_ASK' __TRM_ASK=$__trm_a SSH_ASKPASS=$__trm_b SSH_ASKPASS_REQUIRE=force
    # (before 8.4 that word is not known: no terminal, and a DISPLAY, do the same)
    if (( __TRM_SSH[old] )); then export __TRM_OLD=1 DISPLAY=${DISPLAY:-:0}; fi
}

# ---- a question -------------------------------------------------------------
# _hello WORDS — the words that wait for the first answer: the question of a new ssh, or, when one has gone on after the user's
# answer, none
tremote._hello() {
    if [[ -z ${__trm_D[_more]} ]]; then tremote._ask "$1" wait "$__TRM_SH" kfm_hello; return; fi
    __trm_D[_more]=''
    if ! { : >| "${__trm_D[_dir]}/q"; } 2>/dev/null; then tremote._no '' "${__trm_D[_dir]}/q cannot be written"; return; fi
    tremote._words "$1" wait
}
# _question — what ssh has asked: rc 3, the kind and the words; rc 1: there is no answer to it
tremote._question() {
    local __trm_a=${__trm_D[_at]} __trm_h __trm_t='' __trm_s __trm_k __trm_f __trm_y
    { IFS= read -r -N 20000 __trm_t < "$__trm_a.q"; } 2>/dev/null || :
    __trm_s=${__trm_t%%$'\n'*} __trm_t=${__trm_t#*$'\n'}
    tremote._rmf "$__trm_a".{ask,q}
    if [[ -n $__trm_s ]]; then
        # (the one that the kept secret was given to, once more: that was a wrong one, or another host's)
        if [[ -e $__trm_a.gave && $__trm_t == "${__TRM_SEC[$__inst__ q]-}" ]]; then
            unset -v "__TRM_SEC[$__inst__ q]" "__TRM_SEC[$__inst__ s]"
            __trm_D[_had]+=$'\004'$__trm_t$'\004'
        fi
        __trm_D[_had]+=$'\004'$__trm_t$'\004'
        __trm_D[_st]=asks __trm_D[_q]=secret __trm_D[_qt]=$__trm_t __trm_D[_fifo]=$__trm_a.$__trm_s
        __trm_t=${__trm_t:0:4000} __trm_r=secret __trm_w=''
        while [[ $__trm_t == *$'\n'* ]]; do __trm_s=${__trm_t%%$'\n'*} __trm_t=${__trm_t#*$'\n'}; __trm_w+=${__trm_s//[[:cntrl:]]/?}$'\n'; done
        __trm_w+=${__trm_t//[[:cntrl:]]/?}
        return 3
    fi
    tremote._end
    if ! [[ $__trm_t =~ ^"The authenticity of host '"(.*)\ \([^\(]*\)"' can't be established" ]]; then tremote._no away "${__trm_D[_host]}: ssh has asked what is not understood here"; return; fi
    __trm_h=${BASH_REMATCH[1]}
    if [[ $__trm_h == *$'\n'* ]] || ! [[ $__trm_t =~ $'\n'([A-Za-z0-9-]+)' key fingerprint is:'?' '([A-Z0-9]+:[A-Za-z0-9+/=:]+)\.?($'\n'|$) ]]; then
        tremote._no away "${__trm_D[_host]}: ssh has asked what is not understood here"; return
    fi
    __trm_k=${BASH_REMATCH[1]} __trm_f=${BASH_REMATCH[2]} __trm_y=$'\n'${__trm_D[_yes]}
    if [[ $__trm_y == *$'\n'"$__trm_h"$'\n'* ]]; then
        __trm_D[_yes]=''
        tremote._no away "$__trm_h has shown another key than the one that was taken a moment ago: $__trm_f"; return
    fi
    __trm_D[_st]=asks __trm_D[_own]=$BASHPID __trm_D[_q]=hostkey __trm_D[_qt]=$__trm_h$'\n'$__trm_f$'\n'
    __trm_r=hostkey __trm_w=$__trm_h$'\n'$__trm_k$'\n'$__trm_f
    return 3
}
# _answer VALUE — to that question. (A hostkey: a new ssh. A secret: the one that waits goes on)
tremote._answer() {
    local __trm_h=${__trm_D[_host]} __trm_v=${1-}
    local __trm_e=''
    if (( $# != 1 )); then return 2; fi
    if [[ -n ${__trm_D[_st]} && ${__trm_D[_own]} != "$BASHPID" ]]; then tremote._may ready; return; fi
    if [[ ${__trm_D[_st]} != asks ]]; then tremote._no '' "$__trm_h has not asked anything"; return; fi
    if [[ ${__trm_D[_q]} == hostkey ]]; then
        if [[ $1 != yes ]]; then tremote._refused; return; fi
        __trm_D[_yes]+=${__trm_D[_qt]}
        tremote._start
        return
    fi
    # (ssh itself cuts an answer there, without a word)
    if [[ $1 == *[$'\r\n']* ]] || (( ${#1} > 1000 )); then tremote._no '' 'an answer is one line of 1000 bytes at most'; return; fi
    if ! kproc.alive "${__trm_D[_pid]}" || ! tremote._hand "${__trm_D[_fifo]}"; then tremote._lost; return; fi
    # (a code is good once: never kept)
    __trm_h=${__trm_D[_qt],,}
    if [[ -n ${__TRM_SEC[$__inst__ on]-} && ( $__trm_h == 'enter passphrase for key '* || $__trm_h != *code* && $__trm_h != *otp* && $__trm_h != *token* ) ]]; then __TRM_SEC[$__inst__ tq]=${__trm_D[_qt]} __TRM_SEC[$__inst__ ts]=$1; fi
    __trm_D[_st]=new __trm_D[_more]=1 __trm_D[_q]='' __trm_D[_qt]='' __trm_D[_fifo]=''
}
# _refused — rc 1: the user has said no
tremote._refused() {
    local __trm_x=${__trm_D[_qt]%%$'\n'*} __trm_k=${__trm_D[_q]}
    tremote._end
    if [[ $__trm_k == hostkey ]]; then tremote._no '' "the key of $__trm_x was not taken"
    else tremote._no '' "${__trm_D[_host]} has got no answer"; fi
}
# _hand FIFO — __trm_v handed to who waits there; rc 1: nobody took it. By a child, for to open a FIFO can last for ever
tremote._hand() {
    local __trm_i='' __trm_o='' __trm_p='' __trm_x=''
    tremote._spawn tremote._give "$1"
    if [[ -z $__trm_p ]]; then return 1; fi
    tremote._go
    exec {__trm_i}>&-
    if tremote._gone "$__trm_p" 5000000; then { IFS= read -r -N 1 __trm_x <&$__trm_o; } 2>/dev/null || :
    elif tremote._mine "$__trm_p"; then kill -KILL "$__trm_p" 2>/dev/null || :; fi
    exec {__trm_o}<&-
    [[ $__trm_x == 1 ]]
}
# (never a file where the FIFO was: nobody but this shell removes one)
tremote._give() {
    trap - ERR DEBUG RETURN
    trap '' PIPE
    { if [[ -p $1 ]]; then printf '%s\004\n' "$__trm_v" >| "$1" && printf 1; fi; } 2>/dev/null
}

# ---- the secret that is kept ------------------------------------------------
# _giver ASK — a child, for one login: the same question, word for word, gets the secret, once; any other is the user's
tremote._giver() {
    trap - ERR DEBUG RETURN
    # (a Ctrl+C is for the caller; and as long as .giver is there a question waits for what is done here)
    trap '' INT TERM HUP QUIT TSTP PIPE
    local __trm_v=${__TRM_SEC[$__inst__ s]} __trm_q=${__TRM_SEC[$__inst__ q]} __trm_t __trm_s __trm_g='' __trm_n
    exec 2>/dev/null
    tremote._shut
    cd / || :
    # (an hour at most)
    for (( __trm_n = 0; __trm_n < 72000; __trm_n++ )); do
        if [[ ! -e $1.giver ]]; then break; fi
        if [[ -e $1.is ]]; then
            __trm_t=''
            { IFS= read -r -N 20000 __trm_t < "$1.q"; } || :
            __trm_s=${__trm_t%%$'\n'*}
            if [[ -z $__trm_g && -n $__trm_s && ${__trm_t#*$'\n'} == "$__trm_q" ]] && mv -f -- "$1.is" "$1.gave"; then
                tremote._hand "$1.$__trm_s" || :
                __trm_g=1 __trm_v=''
            else mv -f -- "$1.is" "$1.ask"; fi
        fi
        sleep 0.05 || break
    done
    mv -f -- "$1.is" "$1.ask"
    exit 0
}
# _welcome — the login is through: what led to it is kept, if it is to be, and if its question came once: ssh's words do not say
# which port they are about, so a jump host and the host behind it may ask alike
tremote._welcome() {
    local __trm_a=${__trm_D[_at]} __trm_k=$'\004'${__TRM_SEC[$__inst__ tq]-}$'\004'
    if [[ -e $__trm_a.giver || -e $__trm_a.gave ]]; then tremote._rmf "$__trm_a".{giver,gave}; fi
    if [[ -n ${__TRM_SEC[$__inst__ ts]+x} ]]; then
        if [[ -n ${__TRM_SEC[$__inst__ on]-} && ${__trm_D[_had]/"$__trm_k"/} != *"$__trm_k"* ]]; then
            __TRM_SEC[$__inst__ q]=${__TRM_SEC[$__inst__ tq]} __TRM_SEC[$__inst__ s]=${__TRM_SEC[$__inst__ ts]}
        fi
        unset -v "__TRM_SEC[$__inst__ tq]" "__TRM_SEC[$__inst__ ts]"
    fi
    __trm_D[_yes]='' __trm_D[_had]=''
}
tremote._keepSecret() { __TRM_SEC[$__inst__ on]=1; }
tremote._forgetSecret() {
    local __trm_x
    for __trm_x in q s tq ts; do unset -v "__TRM_SEC[$__inst__ $__trm_x]"; done
    # (a child may have it still)
    if [[ -n ${__trm_D[_at]} && -e ${__trm_D[_at]}.giver && ${__trm_D[_own]} == "$BASHPID" ]]; then tremote._rmf "${__trm_D[_at]}.giver"; fi
}

# ---- a login that failed ----------------------------------------------------
# _whyNot — the caller's __trm_x = the reason out of ssh's words __trm_e, as far as they are about a key. rc 1: they are not
tremote._whyNot() {
    local __trm_k=$__trm_h
    if [[ $__trm_e == *'IDENTIFICATION HAS CHANGED'* || $__trm_e =~ 'host key for '.*' has changed' ]]; then
        if [[ $__trm_e =~ [Hh]'ost key for '([^$'\n']*)' has changed' ]]; then __trm_k=${BASH_REMATCH[1]}; fi
        __trm_x="the key of ${__trm_k//[[:cntrl:]]/?} has changed: another server, or somebody in between"
        if [[ $__trm_e =~ .*'Offending '[A-Za-z0-9-]+' key in '([^$'\n\r']*:[0-9]+) ]]; then __trm_x+="; the one that is known is in ${BASH_REMATCH[1]//[[:cntrl:]]/?}"; fi
    elif [[ $__trm_e == *'REVOKED HOST KEY'* ]]; then __trm_x="the key of $__trm_k is marked as revoked"
    elif [[ $__trm_e =~ 'host key is known for '([^$'\n']*)' and you' ]]; then __trm_x="the key of ${BASH_REMATCH[1]//[[:cntrl:]]/?} is not known here"
    elif [[ $__trm_e == *'Host key verification failed'* ]]; then __trm_x="the key of $__trm_k, or of a host on the way to it, is not known here"
    else return 1; fi
}

# ---- Connect ----------------------------------------------------------------
# _connect [ASK] — the member, as _call, but ASK runs outside of _do: in the caller's locale, with its settings but for -x
tremote._connect() {
    local - __trm_s=0 __trm_f=${1-} __trm_r='' __trm_w
    set +x
    unset -v __trm_w
    if (( $# > 1 )) || { (( $# )) && ! declare -F -- "$1" >/dev/null; }; then kk._return ''; return 2; fi
    tremote._do _open "$__trm_f" || __trm_s=$?
    while (( __trm_s == 3 )); do
        RESULT=''
        if "${__trm_f:-false}" "$__trm_r" "$__trm_w"; then
            __trm_r=$RESULT RESULT='' __trm_s=0
            unset -v __trm_w
            tremote._do _reply "$__trm_r" || __trm_s=$?
        else __trm_s=0; tremote._do _refused || __trm_s=$?; fi
    done
    kk._return "$__trm_r"
    if [[ -n ${__trm_w+x} ]]; then REPLY=$__trm_w; fi
    return "$__trm_s"
}
# (without ASK: what a BatchMode of ssh does, and a jump host's question is refused)
tremote._open() {
    local __trm_b=''
    if [[ ${__trm_D[_st]} == ready && ${__trm_D[_own]} == "$BASHPID" ]] && kproc.alive "${__trm_D[_pid]}"; then return 0; fi
    if [[ -z $1 ]]; then __trm_b=1; fi
    tremote._alone && tremote._start && tremote._wait
}
# (__trm_r is the answer until here)
tremote._reply() { __trm_r=''; if ! tremote._answer "$1"; then tremote._end; return 1; fi; tremote._alone && tremote._wait; }
tremote._wait() {
    local -a __trm_W=()
    tremote._may new && tremote._hello __trm_W || return 1
    __trm_r=''
    tremote._run && tremote._waitRead "${__trm_D[_dir]}/a"
}
