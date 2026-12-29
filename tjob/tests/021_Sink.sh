#!/usr/bin/env bash
# Sink - tjob.sink's file (in the job's one folder of the staging folder, made exclusively: an entry
# there of the next name, a file, a folder or a FIFO, is passed over and left as it was) and the
# output file of a batch (tjob.add -o): stdout into it, stderr to TJOB_LINES, under the caller's
# noclobber too; one swapped for a link or a folder, or that cannot be opened: status 126, nothing
# written through it, the tool not run. FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"

# fo OUT ERR RC - OUT to stdout, ERR to stderr (printf %b each), exit RC
BIN=$TMP/bin
mkdir -p -- "$BIN"
{
    printf '#!%s\n' "$BASH"
    printf '%s\n' 'printf "%b" "$1"; printf "%b" "$2" >&2; exit "${3:-0}"'
} > "$BIN/fo" && chmod +x "$BIN/fo" || exit 1
export PATH="$BIN:$PATH"
# run_o FILE WORD... - a batch of fo with its output file FILE, run: B its number, rc; once more, up to
# 3 times, when bash lost its status (254)
run_o() {
    local i
    for i in 1 2 3; do
        tjob.add -o "$1" -- fo "${@:2}"; B=$RESULT
        rc=0; tj_run || rc=$?
        if [ "${TJOB_STATUS[B]-}" != 254 ]; then return 0; fi
    done
}

kt_test_section "021: a batch's output file (tjob.add -o) and tjob.sink"
t_clean
tj_new
tj_stage "$T"; S=$REPLY
# (a staged entry named as the next manifest folder: passed over)
n=$(( __TJ_K + 1 ))
: > "$S/.tj-mf-$BASHPID-$n"
tjob.sink; rc=$?; K1=$RESULT D=${__TJ_JOB[mfd]}
ok "tjob.sink: an empty plain file m-K in the job's one manifest folder, .tj-mf-PID-K in the staging folder (a staged entry of that name passed over, left a file)" \
    '[[ $rc == 0 && $D == "$S/.tj-mf-$BASHPID-$(( n + 1 ))" && -d $D && ! -L $D && $K1 == "$D/m-"* && -f $K1 && ! -s $K1 && ! -L $K1 && -f $S/.tj-mf-$BASHPID-$n ]]' "$rc [$D] [$K1]"
rm -f -- "$S/.tj-mf-$BASHPID-$n"
tjob.sink; K0=$RESULT
ok "… the next file in the same folder" '[[ ${__TJ_JOB[mfd]} == "$D" && $K0 == "$D/m-"* && $K0 != "$K1" && -f $K0 ]]' "[${__TJ_JOB[mfd]}] [$K0]"
n=$(( __TJ_K + 1 ))
if mkfifo -- "$D/m-$n" 2>/dev/null && [[ -p $D/m-$n ]]; then
    # (a reader waits on the FIFO: a tjob.sink that opened it for writing would
    # meet it there and the reader would note it; one that passes it over
    # leaves the reader blocked in its open, killed after; bounded: 5 s)
    FF=$D/m-$n
    ( exec 3< "$FF"; : > "$R/opened" ) & sp=$!
    tjob.sink; rc=$?; y=$RESULT
    e=$(( SECONDS + 5 ))
    while [[ $y != "$D/m-$(( n + 1 ))" && ! -e $R/opened ]] && t_alive "$sp" && (( SECONDS < e )); do sleep 0.05; done
    if t_alive "$sp"; then kill -KILL "$sp" 2>/dev/null; fi
    wait "$sp" 2>/dev/null
    ok "tjob.sink: an entry there with the next name (a FIFO) is passed over (never opened) and left a FIFO; the next number made" \
        '[[ $rc == 0 && $y == "$D/m-$(( n + 1 ))" && ! -e $R/opened && -p $D/m-$n ]]' "$rc [$y] opened $([[ -e $R/opened ]] && echo yes) fifo $([[ -p $D/m-$n ]] && echo yes)"
else
    : > "$D/m-$n"
    tjob.sink; rc=$?
    ok "tjob.sink: a file there with the next name is passed over and left as it was (no FIFO here)" '[[ $rc == 0 && $RESULT == "$D/m-$(( n + 1 ))" && -f $D/m-$n ]]' "$rc $RESULT"
fi
tjob.sink; K2=$RESULT
set -C
run_o "$K2" 'out1\nout2\n' 'err1\n' 0
set +C
y=$(< "$K2")
ok "a batch with -o: its stdout into the file (the caller's noclobber on), its stderr to TJOB_LINES as messages" '[[ $rc == 0 && ${TJOB_STATUS[B]} == 0 && $y == $'"'"'out1\nout2'"'"' && "${TJOB_LINES[*]}" == err1* ]]' "rc $rc TJOB_STATUS ${TJOB_STATUS[*]} [$y] TJOB_LINES [${TJOB_LINES[*]-}]"
: > "$O/target"
tjob.sink; K3=$RESULT
rm -f -- "$K3"
{ MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$O/target" "$K3" 2>/dev/null && [[ -L $K3 ]]; } || { rm -f -- "$K3"; env -u MSYS -u CYGWIN ln -s -- "$O/target" "$K3" 2>/dev/null; }
if [[ -L $K3 ]]; then
    run_o "$K3" 'leak\n' '' 0
    ok "an output file swapped for a link: refused (126, 'fo: no output file'), nothing written through it" '[[ ${TJOB_STATUS[B]} == 126 && ! -s $O/target && "${TJOB_LINES[*]}" == *"fo: no output file"* ]]' "TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}] target $(wc -c < "$O/target")"
    rm -f -- "$K3"
else
    kt_test_start "an output file swapped for a link"; kt_test_pass "SKIP: ENV no link could be made here"
fi
tjob.sink; K4=$RESULT
rm -f -- "$K4"; mkdir -- "$K4"
run_o "$K4" 'leak\n' '' 0
ok "an output file swapped for a folder: refused (126, 'fo: no output file'), the tool not run" '[[ ${TJOB_STATUS[B]} == 126 && -d $K4 && "${TJOB_LINES[*]}" == *"fo: no output file"* && "${TJOB_LINES[*]}" != *leak* ]]' "TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
tjob.sink; K5=$RESULT
chmod 444 "$K5" 2>/dev/null
if ! [[ -w $K5 ]]; then
    run_o "$K5" 'leak\n' '' 0
    ok "an output file that cannot be opened (read-only): status 126, the tool not run (nothing of it in TJOB_LINES or the file)" '[[ ${TJOB_STATUS[B]} == 126 && "${TJOB_LINES[*]}" != *leak* && ! -s $K5 ]]' "TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
else
    kt_test_start "an output file that cannot be opened"; kt_test_pass "SKIP: ENV a read-only file stays writable here (root)"
fi
chmod 644 "$K5" 2>/dev/null
tj_end
ok "tjob.sink without a staging folder: rc 1" '! tjob.sink && [[ -z $RESULT ]]'

tj_nostage
tj_untouched
