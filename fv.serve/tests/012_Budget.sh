#!/usr/bin/env bash
# 012_Budget.sh - the loop's counts (P5_DESIGN.md §9.1, stage 5a-2; the
# per-command counts of exec are 5b-1's): a headless
# session in this shell (fv.serve.main) with fv.views' counting shims
# (kklass dispatches: kk._exec, kk._call, …):
#   * kklass dispatches per idle wake: 0 (50 wakes of the scripted terminal
#     with nothing to read; the hook is in __FV_VW_IMPL, P5-3);
#   * per idle wake one driver read and one poll of stdin (no extra wake);
#   * kklass dispatches per command: 0 for hello / sync (250 commands
#     against none, the same session around them); per exec (5b-1: ended
#     by Esc, by close, nested and unwound by quit) at most 1 (measured 0),
#     fork-free (PATH='');
#   * wakes per second of real idle (timed reads; a laptop or a CI runner's
#     timer: generous bounds, the counts logged): about 1 / 0.05 s while
#     active, 1 / 0.25 s when quiet; no key input (the wait on stdin): a
#     blocking read, a few wakes per line, not a spin;
#   * fork-free per wake: the real idle runs under PATH='' (an external
#     command would fail on stderr, which fails the file); the static scan
#     of 001 covers the forking constructs;
#   * one frame per drained batch (5a-3): 25 drawing commands between two
#     syncs, the frames counted (fv.video.updateScreen).
# Times (CPU per quiet 10 s, latencies) are the CI bench's (5c-3).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
HFD='' HPID='' KFD='' KPID=''
# held — stdin held open (a sleeping process substitution), fd HFD
held() { exec {HFD}< <(exec sleep 6); HPID=$!; }
unheld() { exec {HFD}<&-; kill "$HPID" 2>/dev/null; HFD='' HPID=''; }
t_quit() { __FVS_QUIT=quit; }
t_con() { FVW_CALLS=0 NPOLL=0 FVA_N=0; fvw_count_on; }
t_coff() { C=$FVW_CALLS P=$NPOLL N=$FVA_N; fvw_count_off; }
# the poll counted (NPOLL): fv.serve._poll wrapped
NPOLL=0
src=$(declare -f fv.serve._poll)
eval "__t_poll${src#fv.serve._poll}"
fv.serve._poll() { NPOLL=$(( NPOLL + 1 )); __t_poll "$@"; }

kt_test_section "012: per idle wake (scripted terminal)"
held
specs=('run t_con')
for i in $(seq 1 50); do specs+=(nothing); done
specs+=('run t_coff' 'run t_quit' nothing)
fva_events "${specs[@]}"
fvsv_main "&$HFD"
fva_noevents
unheld
kt_test_log "# calls idle.wake.50 $C"
kt_test_start "kklass dispatches over 50 idle wakes: 0 (the hook and TProgram's GetEvent / Idle elided)"
if (( C == 0 )); then kt_test_pass "$C"; else kt_test_fail "$C dispatches"; fi
kt_test_start "one poll of stdin per driver read over the 50 wakes (no extra wake)"
if (( P == N && N == 50 )); then kt_test_pass "$P polls, $N reads"; else kt_test_fail "$P polls, $N reads"; fi
kt_test_start "the session around them: hello, bye quit"
if [[ $FVSV_OUT == 'hello⇥fvserve⇥1⇥80⇥24|bye⇥quit' ]]; then kt_test_pass ok; else kt_test_fail "$FVSV_OUT"; fi

kt_test_section "012: per command"
printf 'quit\n' > "$TMP/c0.cmds"
{ for i in $(seq 1 200); do printf 'sync\t%d\n' "$i"; done; for i in $(seq 1 50); do printf 'hello\n'; done; printf 'quit\n'; } > "$TMP/c250.cmds"
fvw_count_on
FVW_CALLS=0
fvsv_main "$TMP/c0.cmds"
c0=$FVW_CALLS
FVW_CALLS=0
fvsv_main "$TMP/c250.cmds"
c250=$FVW_CALLS
fvw_count_off
kt_test_log "# calls session.0 $c0"
kt_test_log "# calls session.250 $c250"
kt_test_start "kklass dispatches of 200 sync + 50 hello: 0 (the same session without them: $c0)"
if (( c250 == c0 && ${#FVSV_EV[@]} == 252 )); then kt_test_pass "$c250 = $c0"; else kt_test_fail "$c250 vs $c0, ${#FVSV_EV[@]} lines"; fi

kt_test_section "012: per exec (5b-1)"
# 10 dialogs built (the base), then each run by exec and ended by Esc, by
# close, or left running (quit unwinds the 10, nested); measured 0
# dispatches per exec (execView, Execute, EndModal through the elision
# table), the bound 1 per exec; PATH='' over the sessions (fork-free)
{ for i in $(seq 1 10); do printf 'dialog\tm%d\t\t\t20\t6\tM\n' "$i"; done; } > "$TMP/x0.cmds"
{ cat "$TMP/x0.cmds"; printf 'quit\n'; } > "$TMP/xb.cmds"
{ cat "$TMP/x0.cmds"; for i in $(seq 1 10); do printf 'exec\tm%d\npress\tkbEsc\n' "$i"; done; printf 'quit\n'; } > "$TMP/xe.cmds"
{ cat "$TMP/x0.cmds"; for i in $(seq 1 10); do printf 'exec\tm%d\nclose\tm%d\n' "$i" "$i"; done; printf 'quit\n'; } > "$TMP/xc.cmds"
{ cat "$TMP/x0.cmds"; for i in $(seq 1 10); do printf 'exec\tm%d\n' "$i"; done; printf 'quit\n'; } > "$TMP/xn.cmds"
fvw_count_on
for f in xb xe xc xn; do
    FVW_CALLS=0
    PATH='' fvsv_main "$TMP/$f.cmds"
    printf -v "C_$f" '%s' "$FVW_CALLS"
    printf -v "N_$f" '%s' "${#FVSV_EV[@]}"
done
fvw_count_off
kt_test_log "# calls exec.base $C_xb exec.esc.10 $C_xe exec.close.10 $C_xc exec.nested.10 $C_xn"
kt_test_start "kklass dispatches of 10 exec (ended by Esc / by close / nested, unwound by quit): at most 1 per exec over the base ($C_xb)"
if (( C_xe - C_xb <= 10 && C_xc - C_xb <= 10 && C_xn - C_xb <= 10 && N_xe == 12 && N_xc == 22 && N_xn == 12 )); then
    kt_test_pass "$C_xe / $C_xc / $C_xn vs $C_xb"
else
    kt_test_fail "$C_xe / $C_xc / $C_xn vs $C_xb; lines $N_xe / $N_xc / $N_xn"
fi

kt_test_section "012: one frame per drained batch (5a-3)"
# 5 texts and 20 sets into a shown dialog between two syncs: each command
# draws, the drain holds the terminal update (as over one event), so the
# batch costs one frame (its sync's) — 27 frames for this file without the
# hold (measured, 5a-3). The poll reads 16 lines before its budget check,
# so a slow runner may split the batch in two slices: at most 6 frames.
{
    printf 'dialog\td\t\t\t30\t9\tD\nshow\td\nsync\ta\n'
    for i in 1 2 3 4 5; do printf 'text\tt%d\td\t1\t%d\t20\t1\tline %d\n' "$i" "$i" "$i"; done
    for i in $(seq 1 20); do printf 'set\tt%d\tv%d\n' "$(( i % 5 + 1 ))" "$i"; done
    printf 'sync\tb\nquit\n'
} > "$TMP/batch.cmds"
FR=0
fvw_wrap FR fv.video.updateScreen
fvsv_main "$TMP/batch.cmds"
fvw_unwrap fv.video.updateScreen
kt_test_log "# frames batch.25 $FR"
kt_test_start "a batch of 25 drawing commands: at most 6 frames (27 without the hold)"
if (( FR <= 6 )) && [[ $FVSV_OUT == 'hello⇥fvserve⇥1⇥80⇥24|sync⇥a|sync⇥b|bye⇥quit' ]]; then kt_test_pass "$FR frames"; else kt_test_fail "$FR frames, out [$FVSV_OUT]"; fi

kt_test_section "012: wakes of a real idle (timed reads; smoke bounds)"
# wakes LABEL IDLE LO HI — 1 s of idle with the key input open (a sleeping
# process substitution as --fv-keys), stdin's quit after it; PATH='' over
# the session; NPOLL wakes in LO..HI
wakes() {
    local l=$1 id=$2 lo=$3 hi=$4
    exec {KFD}< <(exec sleep 6)
    KPID=$!
    exec {HFD}< <(sleep 1; printf 'quit\n'; exec sleep 5)
    HPID=$!
    NPOLL=0
    PATH='' fvsv_main "&$HFD" --fv-keys "&$KFD" --fv-idle "$id"
    unheld
    exec {KFD}<&-
    kill "$KPID" 2>/dev/null
    kt_test_log "# wakes $l $NPOLL per 1 s"
    kt_test_start "1 s idle at $id: $lo..$hi wakes, bye quit, PATH='' (fork-free)"
    if (( NPOLL >= lo && NPOLL <= hi )) && [[ $FVSV_OUT == 'hello⇥fvserve⇥1⇥80⇥24|bye⇥quit' ]]; then
        kt_test_pass "$NPOLL wakes"
    else
        kt_test_fail "$NPOLL wakes, out [$FVSV_OUT]"
    fi
}
wakes active 0.05,0.05 6 30
wakes quiet 0.25,0.25 2 8

kt_test_start "no key input (the wait on stdin): two lines 0.5 s apart take a few wakes, not a spin"
exec {HFD}< <(printf 'sync\ta\n'; sleep 0.5; printf 'sync\tb\nquit\n')
HPID=$!
NPOLL=0
fvsv_main "&$HFD"
unheld
kt_test_log "# wakes stdin.blocking $NPOLL"
if (( NPOLL <= 12 )) && [[ $FVSV_OUT == 'hello⇥fvserve⇥1⇥80⇥24|sync⇥a|sync⇥b|bye⇥quit' ]]; then kt_test_pass "$NPOLL polls"; else kt_test_fail "$NPOLL polls, out [$FVSV_OUT]"; fi

kt_test_log "012_Budget.sh completed"
