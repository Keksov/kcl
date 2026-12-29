#!/usr/bin/env bash
# 022_Verify.sh - verify and errors (stage 16; PLAN §6.6, §6.8, S3, S4,
# FM-D4), with the unit loaded in this shell (mutants.sh reaches every
# assertion). What a copy lacks (the manifests, their compare) is kcl/ttreecmp's
# and tested there (kcl/ttreecmp/tests 010-012), a batch's output file kcl/tjob's
# (kcl/tjob/tests/021_Sink.sh); here is what kfm makes of it. Every fixture is
# under the test's temp folder, KFM_JAIL is the
# fixture folder (fmt_jail) all along, the canary tree outside it checked
# last.
#   * the error list: tool messages attached by name (bounded; the index
#     grown with TJOB_LINES, rebuilt for a new one), one row a path (texts joined),
#     the hook, headless errEnd (no view, no output), a retry round (the
#     failed items each once, the same answers, the engine's own errEnd
#     returning at once), a hook that fails and lists nothing (the list
#     kept);
#   * TFmErrors in kfm (fm_run, the scripted terminal, an F12 hook): the
#     summary, the rows sanitized (names and messages), 64 wide and centred,
#     on a small screen inside the desktop, Retry failed then Close (the
#     counts of the whole operation), Esc / Ctrl+C / Enter close, no hook no
#     Retry, a long list with a scroll bar; the manifest's `Verifying…` rows.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
# (screens below kfm's minimum are used here: the error box on a 6- and 8-row screen. 0x0 = no cover, stage 22)
__FV_FM_MINW=0 __FV_FM_MINH=0
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd" "$TMP/run"
cd "$TMP/cwd" || exit 1
R=$TMP/run

# ---- helpers ----------------------------------------------------------------------
ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [${3-}]"; fi; }
# t_clean — the scratch files gone, the job closed
t_clean() { rm -f -- "$R"/*; fv.fm.jobEnd >/dev/null 2>&1 || :; }
# t_stages — REPLY = the .kfm-job-* entries in T
t_stages() { local e; REPLY=''; fmt__gl; for e in "$T"/.kfm-job-*; do REPLY+="${e##*/} "; done; fmt__gl_off; }
# inarr ARRAY VALUE — rc 0: VALUE is an element
inarr() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [ "$x" = "$2" ]; then return 0; fi; done; return 1; }
# inpat ARRAY PATTERN — rc 0: an element matches PATTERN
inpat() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [[ $x == $2 ]]; then return 0; fi; done; return 1; }
q=\'

# ---- fixtures ----
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
T=$KFM_JAIL
SRC=$T/src
fmt_tree "$SRC" f:d/a=abc size:d/big=70000 d:d/sub f:d/sub/b=12345 d:d/empty f:'d/- lead'=x 'f:d/sp ace=yy' f:top=top >/dev/null
IS=("$SRC/d" "$SRC/top" "$SRC/missing")

kt_test_section "022: the error list"
fv.fm.errNew
TJOB_LINES=("cp: cannot open '/x/b.txt2' for reading: Gone" "cp: cannot open '/x/b.txt' for reading: Permission denied" "cp: /x/n?l: Is a directory" "mv: cannot move '/x/q' to '/t/q': Busy")
fv.fm.errAdd /x/b.txt 'kfm says'
fv.fm.errAdd /x/b.tx
fv.fm.errAdd $'/x/n\nl' nl
fv.fm.errAdd /x/q
fv.fm.errAdd /x/none 'no line'
ok "errAdd: the tool message of the line that names the path (not a longer name's; the LF matched as TJOB_LINES keeps it, ?), kfm's text kept beside it" \
    '[[ "${__FV_FM_ET[*]}" == "Permission denied  Is a directory Busy " && "${__FV_FM_EM[*]}" == "kfm says  nl  no line" && ${__FV_FM_EP[2]} == $'"'"'/x/n\nl'"'"' ]]' "ET [${__FV_FM_ET[*]}] EM [${__FV_FM_EM[*]}]"
fv.fm.errRetry nosuchfunction a; rc=$?
fv.fm.errRetry; rc2=$?
ok "errRetry of something that is not a function: rc 2, no hook" '[[ $rc == 2 && $rc2 == 2 && ${#__FV_FM_EH[@]} == 0 ]]'
nv=${#__FV_VW_LIVE[@]}
fv.fm.errEnd Copied 10 2>"$R/ee"; rc=$?
ok "errEnd without a live application: rc 0, no dialog (no view made, nothing on stderr), the list kept" '[[ $rc == 0 && ${#__FV_FM_EP[@]} == 5 && ${#__FV_VW_LIVE[@]} == "$nv" && ! -s $R/ee ]]' "rc $rc views ${#__FV_VW_LIVE[@]}/$nv stderr [$(< "$R/ee")]"
fv.fm.errNew
ok "errNew: the list and the hook emptied" '[[ ${#__FV_FM_EP[@]}${#__FV_FM_EM[@]}${#__FV_FM_ET[@]}${#__FV_FM_EH[@]} == 0000 ]]'
# (M4: one row a path; the index grows with TJOB_LINES, a new TJOB_LINES starts it over)
TJOB_LINES=("cp: cannot stat '/x/a': Gone")
fv.fm.errAdd /x/a one
fv.fm.errAdd /x/c
fv.fm.errAdd /x/a two
fv.fm.errAdd /x/a one
TJOB_LINES+=("rm: cannot remove '/x/c': Busy")
fv.fm.errAdd /x/c three
fv.fm.errAdd /x/a
TJOB_LINES=("other: line")
fv.fm.errAdd /x/c
ok "errAdd of a path listed already: its row (EM joined by '; ', the same text once; ET the first message found — a TJOB_LINES line added since —, kept by a later call with none)" \
    '[[ "${__FV_FM_EP[*]}" == "/x/a /x/c" && ${__FV_FM_EM[0]} == "one; two" && ${__FV_FM_EM[1]} == three && "${__FV_FM_ET[*]}" == "Gone Busy" ]]' "EP [${__FV_FM_EP[*]}] EM [${__FV_FM_EM[*]}] ET [${__FV_FM_ET[*]}]"
fv.fm.errNew
TJOB_LINES=("mv: cannot move '/x/a' to '/t/a': Full")
fv.fm.errAdd /x/a
fv.fm.errAdd /t/a
ok "… a new job's TJOB_LINES (its lines not the ones indexed): indexed again" '[[ "${__FV_FM_ET[*]}" == "Full Full" ]]' "ET [${__FV_FM_ET[*]}]"
fv.fm.errNew
fv.fm.jobEnd >/dev/null 2>&1 || :
TJOB_LINES=("cp: cannot stat '/x/q': E")
fv.fm.errAdd /x/q
a="$__FV_FM_EXN ${#__FV_FM_EX[@]}"
fv.fm.jobNew Verify; b="$__FV_FM_EXN ${#__FV_FM_EX[@]}"; fv.fm.jobEnd
ok "jobNew empties errAdd's TJOB_LINES index" '[[ $a != "0 0" && $b == "0 0" ]]' "[$a] [$b]"
fv.fm.errNew
# fe A1 A2 LIST — the fake engine: its call into R/fe.N (N, A1, A2, EIN, the
# items), the items with `bad` in them failed again, its hook again, its errEnd
FE_N=0
fe() {
    local -n fe_it=$3
    local p
    FE_N=$(( FE_N + 1 ))
    printf '%s\0' "$FE_N" "$1" "$2" "$__FV_FM_EIN" "${fe_it[@]}" > "$R/fe.$FE_N"
    fv.fm.errNew
    fv.fm.errRetry fe "$1" "$2"
    for p in "${fe_it[@]}"; do if [[ $p == *bad* ]]; then fv.fm.errAdd "$p" "still bad"; fi; done
    fv.fm.errEnd Copied "${#fe_it[@]}"
    printf '%s' "$?" > "$R/fe.$FE_N.rc"
}
t_clean
fv.fm.errNew
fv.fm.errRetry fe 'answer one' 'over write'
fv.fm.errAdd "$T/ok1" x
fv.fm.errAdd "$T/bad 2" y
fv.fm._eretry; rc=$?
FR=(); mapfile -d '' -t FR < "$R/fe.1" 2>/dev/null
ok "_eretry: the hook called once with its answers and the failed items (in order), EIN 1 meanwhile and 0 after; its own errEnd returned at once (0); the new list its own" \
    '[[ $rc == 0 && $FE_N == 1 && "${FR[*]}" == "1 answer one over write 1 $T/ok1 $T/bad 2" && $(< "$R/fe.1.rc") == 0 && $__FV_FM_EIN == 0 && "${__FV_FM_EP[*]}" == "$T/bad 2" && "${__FV_FM_EH[*]}" == "fe answer one over write" ]]' "rc $rc N $FE_N [${FR[*]-}] EP [${__FV_FM_EP[*]}]"
fv.fm.errNew
fv.fm._eretry; rc=$?
ok "_eretry with no hook: rc 1, nothing called" '[[ $rc == 1 && $FE_N == 1 ]]'
FE_N=0
fv.fm.errNew
fv.fm.errRetry fe a b
fv.fm.errAdd "$T/ok1" x
fv.fm.errAdd "$T/bad 2" y
fv.fm.errAdd "$T/ok1" z
fv.fm._eretry; rc=$?
FR=(); mapfile -d '' -t FR < "$R/fe.1" 2>/dev/null
ok "_eretry of a path added twice: the hook gets it once" '[[ $rc == 0 && "${FR[*]}" == "1 a b 1 $T/ok1 $T/bad 2" ]]' "rc $rc [${FR[*]-}]"
# (L5: a hook that fails and lists nothing: the list as it was)
fz() { FE_N=$(( FE_N + 1 )); return 1; }
FE_N=0
fv.fm.errNew
fv.fm.errRetry fz q
TJOB_LINES=("cp: cannot open '/x/a' for reading: Denied")
fv.fm.errAdd /x/a m
fv.fm.errAdd /x/b
fv.fm._eretry; rc=$?
fv.fm.errAdd /x/a n
ok "_eretry with a hook that fails (rc 1) and lists nothing: the list, its messages and the hook as they were (a path's row found again)" \
    '[[ $rc == 0 && $FE_N == 1 && "${__FV_FM_EP[*]}" == "/x/a /x/b" && "${__FV_FM_EM[*]}" == "m; n " && ${__FV_FM_ET[0]} == Denied && "${__FV_FM_EH[*]}" == "fz q" ]]' "rc $rc N $FE_N EP [${__FV_FM_EP[*]}] EM [${__FV_FM_EM[*]}] EH [${__FV_FM_EH[*]}]"
fv.fm.errNew
# (a hook that lists some and fails: the rest come back; one that returns 0:
# its list is the truth)
fh() { FE_N=$(( FE_N + 1 )); fv.fm.errNew; fv.fm.errAdd /x/b again; return 1; }
FE_N=0
fv.fm.errRetry fh
fv.fm.errAdd /x/a m; fv.fm.errAdd /x/b n; fv.fm.errAdd /x/c
fv.fm._eretry; rc=$?
ok "_eretry with a hook that lists one and fails: its row, then every path it did not list (their texts kept), its hook kept" \
    '[[ $rc == 0 && $FE_N == 1 && "${__FV_FM_EP[*]}" == "/x/b /x/a /x/c" && "${__FV_FM_EM[*]}" == "again m " && "${__FV_FM_EH[*]}" == fh ]]' "rc $rc EP [${__FV_FM_EP[*]}] EM [${__FV_FM_EM[*]}] EH [${__FV_FM_EH[*]}]"
fg() { FE_N=$(( FE_N + 1 )); return 0; }
fv.fm.errNew; fv.fm.errRetry fg; fv.fm.errAdd /x/a m; fv.fm._eretry
ok "… a hook that returns 0 and lists nothing (it ran every item): the list empty" '[[ ${#__FV_FM_EP[@]} == 0 && $FE_N == 2 ]]' "EP [${__FV_FM_EP[*]}]"
fv.fm.errNew

kt_test_section "022: TFmErrors in kfm (fm_run, the scripted terminal)"
# terr — the F12 hook: ROUND1 eval'd (errNew, the hook, errAdd…), then errEnd VERB TOTAL
ROUND1=''
terr() { FE_N=0; eval "$ROUND1"; fv.fm.errEnd Copied "${ETOT:-120}"; printf '%s' "$?|$FE_N" > "$R/terr"; }
HK[kbF12]=terr
# esnap — the dialog as it waits: its summary, its rows, its buttons, the
# list's focus, the frames so far — appended to R/esnap.N; its width,
# column, height and row in R/ew.N
ES=0
esnap() {
    local d=${FV_DESKTOP}__fvfmerr
    ES=$(( ES + 1 ))
    local -n sd=${d}__fvsum_data ld=${d}__fvlist_data
    printf '%s\0' "${sd[Text]-}" "${ld[Focused]-}" "${__FV_VW_LIVE[${d}__fvretry]:+retry}" "${__FV_VW_LIVE[${d}__fvlistbar]:+bar}" "${__FMFV_err[@]}" > "$R/esnap.$ES"
    local -n dd=${d}_data
    printf '%s %s %s %s' "${dd[SizeX]-}" "${dd[OriginX]-}" "${dd[SizeY]-}" "${dd[OriginY]-}" > "$R/ew.$ES"
    cp -- "$FVW_TMP/fm.out" "$R/frames.$ES" 2>/dev/null
}
# etui EVENT… — fm_run on T with F12 first (ESIZE: --fv-size ESIZE); TE the hook's result
etui() {
    ES=0
    rm -f -- "$R"/esnap.* "$R"/ew.* "$R"/frames.* "$R"/fe.* "$R/terr"
    fva_events 'key kbF12' "$@"
    fm_run HOME=/nonexistent -- ${ESIZE:+--fv-size "$ESIZE"} "$T" "$T"
    fva_noevents
    __FV_VW_EOF=0
    TE=''; [[ -f $R/terr ]] && TE=$(< "$R/terr")
}
# getsnap N — SN = esnap N's fields
getsnap() { SN=(); mapfile -d '' -t SN < "$R/esnap.$1" 2>/dev/null || :; }
# boxrow N TEXT — rc 0: a row of frames N's screen holds TEXT
boxrow() { local y; fm_screen "$R/frames.$1" 80 24; for (( y = 0; y < 24; y++ )); do if [[ ${FM_ROW[y]} == *"$2"* ]]; then return 0; fi; done; return 1; }
ROUND1='fv.fm.errNew; fv.fm.errRetry fe A1 A2
TJOB_LINES=("cp: cannot open '"'"'$T/b.txt'"'"' for reading: Permission denied")
fv.fm.errAdd "$T/b.txt" "not copied"
fv.fm.errAdd "$T/bad"$'"'"'\e[31mred'"'"' "1 missing in the copy"
fv.fm.errAdd "$T/ok3"'
etui 'run esnap' 'key kbAltR r' 'run esnap' 'key kbEnter'
getsnap 1; S1=("${SN[@]}")
getsnap 2; S2=("${SN[@]}")
ok "the dialog: 'Copied 117 of 120; 3 failed', rows 'name — message' (the tool's message first, else kfm's), the list focused (row 0), [Retry failed] there; 64 wide, 3 + 8 high, centred" \
    '[[ ${S1[0]-} == "Copied 117 of 120; 3 failed" && ${S1[1]-} == 0 && ${S1[2]-} == retry && -z ${S1[3]-} && ${S1[4]-} == "b.txt — Permission denied" && ${S1[5]-} == "bad?[31mred — 1 missing in the copy" && ${S1[6]-} == "ok3 — failed" ]] && [[ $(< "$R/ew.1") == "64 8 11 5" ]]' "snap1 [${S1[*]-}] rc $FM_RC err [$FM_ERR] width/column/height/row [$(< "$R/ew.1")]"
ok "… drawn: the title, the summary and a row on the screen; the ESC of a name never reaches it (?)" \
    'boxrow 1 "Copied 117 of 120; 3 failed" && boxrow 1 "b.txt — Permission denied" && boxrow 1 "bad?[31mred" && boxrow 1 "Retry failed" && boxrow 1 "Close" && [[ $FM_FRAMES != *$'"'"'\e[31mred'"'"'* ]]'
FR=(); mapfile -d '' -t FR < "$R/fe.1" 2>/dev/null
ok "Alt+R: the hook once, with its answers and the 3 failed items; the dialog again with the whole operation's counts (Copied 119 of 120; 1 failed); Enter closes it (Close the default): errEnd rc 0" \
    '[[ "${FR[*]-}" == "1 A1 A2 1 $T/b.txt $T/bad"$'"'"'\e[31mred'"'"'" $T/ok3" && ${S2[0]-} == "Copied 119 of 120; 1 failed" && ${S2[4]-} == "bad?[31mred — still bad" && ${#S2[@]} == 5 && $TE == "0|1" && ! -e $R/esnap.3 ]]' \
    "fe [${FR[*]-}] snap2 [${S2[*]-}] TE [$TE]"
# (L8: a desktop smaller than the dialog: it fits, at 0 0)
ESIZE=40x8
etui 'run esnap' 'key kbEnter'
ESIZE=''
getsnap 1
ok "a 40x8 screen (a desktop 40x6): the dialog 40 wide, 6 high, at column 0 row 0; Enter closes it" '[[ $(< "$R/ew.1") == "40 0 6 0" && ${SN[0]-} == "Copied 117 of 120; 3 failed" && $TE == "0|0" ]]' "[$(< "$R/ew.1")] snap [${SN[*]-}] TE [$TE] rc $FM_RC err [$FM_ERR]"
for k in kbEsc kbCtrlC kbEnter; do
    etui "key $k" 'run esnap'
    ok "$k closes it: no retry, errEnd rc 0, the dialog gone before the next event" '[[ $TE == "0|0" && ! -e $R/fe.1 ]] && getsnap 1 && [[ -z ${SN[0]-} ]]' "TE [$TE] snap [${SN[*]-}]"
done
# (a message longer than the 64 of the box: wider, 100 at most and never the
# screen's last four columns)
ROUND1='fv.fm.errNew; fv.fm.errAdd "$T/words.txt" "refused: the target folder is outside the jail (KFM_JAIL)"'
etui 'run esnap' 'key kbEnter'
getsnap 1
ok "a long message: the box as wide as it needs (74 of 80), the row whole" \
    '[[ $(< "$R/ew.1") == "74 3 "* && ${SN[4]-} == "words.txt — refused: the target folder is outside the jail (KFM_JAIL)" ]] && boxrow 1 "outside the jail (KFM_JAIL)"' "[$(< "$R/ew.1")] snap [${SN[*]-}]"
printf -v x '%0150d' 0
ROUND1="fv.fm.errNew; fv.fm.errAdd \"\$T/f1\" $x"
w=''
for ESIZE in 80x24 200x50; do etui 'run esnap' 'key kbEnter'; w+="$(< "$R/ew.1"),"; done
ESIZE=''
ok "… longer than the screen: 76 of 80 columns; 100 of 200" '[[ $w == "76 2 "*",100 50 "*"," ]]' "[$w]"
ROUND1='fv.fm.errNew
fv.fm.errAdd "$T/f1" $'"'"'cut\e[1m'"'"'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'
etui 'run esnap' 'key kbAltR r' 'run esnap' 'key kbEnter'
getsnap 1
ok "no hook: no [Retry failed] (Alt+R does nothing), Enter closes" '[[ ${SN[0]-} == "Copied 119 of 120; 1 failed" && -z ${SN[2]-} && $TE == "0|0" && ! -e $R/fe.1 ]] && ! boxrow 1 Retry' "snap [${SN[*]-}] TE [$TE]"
ok "… kfm's text through the sanitizer too: its ESC a ?, cut to the row" '[[ ${SN[4]-} == "f1 — cut?[1mxxx"* && ${SN[4]} != *$'"'"'\e'"'"'* ]] && (( ${#SN[4]} < 75 ))' "row [${SN[4]-}] ${#SN[4]}"
ROUND1='fv.fm.errNew; fv.fm.errRetry fe A1 A2; for (( i = 0; i < 25; i++ )); do fv.fm.errAdd "$T/item$i" "reason $i"; done'
ETOT=25
etui 'run esnap' 'key kbDown' 'key kbDown' 'run esnap' 'key kbEnter'
ETOT=''
getsnap 1; S1=("${SN[@]}")
getsnap 2
ok "25 errors: 'Copied 0 of 25; 25 failed', 25 rows, a scroll bar, Down moves the list's focus (the list has it)" \
    '[[ ${S1[0]-} == "Copied 0 of 25; 25 failed" && ${S1[3]-} == bar && ${#S1[@]} == 29 && ${S1[28]-} == "item24 — reason 24" && ${SN[1]-} == 2 && $TE == "0|0" ]]' "snap1 [${S1[*]:0:5}] focus [${SN[1]-}] TE [$TE]"
# the manifest's rows in the progress box
eval "t_js_$(declare -f fv.fm._jset)"
fv.fm._jset() { printf '%s\0' "$1$2" >> "$R/jset.log"; t_js_fv.fm._jset "$@"; }
tman() { fv.fm.jobNew Verify; fv.fm.jobStage "$T"; ttreecmp.read IS MA; printf '%s' "$?|${MA_x[*]}" > "$R/tman"; fv.fm.jobEnd; }
HK[kbF12]=tman
rm -f -- "$R/jset.log" "$R/tman"
fva_events 'key kbF12'
fm_run HOME=/nonexistent -- "$T" "$T"
fva_noevents
__FV_VW_EOF=0
JS=(); mapfile -d '' -t JS < "$R/jset.log" 2>/dev/null
y=''; [[ -f $R/tman ]] && y=$(< "$R/tman")
ok "a manifest in the box: rc 0, its rows 'Verifying…' and 'n of N' (the items, then the files where stat runs)" '[[ $y == "0|  gone" ]] && inarr JS "0Verifying…" && inpat JS "1* of *"' "[$y] rows [${JS[*]-}]"
eval "$(declare -f t_js_fv.fm._jset | sed '1s/t_js_//')"
HK[kbF12]=''

kt_test_section "022: the end"
t_stages
ok "no staging folder left in T; nothing outside the jail touched" '[[ -z $REPLY ]] && fmt_tree_diff "$TMP/canary" FMT_OUTSIDE_BEFORE' "[$REPLY] $FMT_DIFF"
t_clean

kt_test_log "022_Verify.sh completed"
