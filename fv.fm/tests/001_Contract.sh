#!/usr/bin/env bash
# 001_Contract.sh - fv.fm follows the kcl contract (kcl README §1) at stage 2
# (kcl/docs/dev/fm/PLAN.md §11): the source parses; the API (fv.fm.main),
# the classes (TFmApp : TApplication, TFmWindow : TWindow, TFilePanel :
# TListViewer with Dir and Num, TFmBar : TView, TFmPrompt : TView, TCmdLine :
# TInputLine with its own GetPalette, FM-O3; TFmRecent : TDialog,
# TFmProgress : TDialog, TFmErrors : TDialog — stage 16; TFmConflict :
# TDialog — stage 19; TFmSettings : TDialog, the settings box — stage
# 25b), TFmPlugin (no view: no parent; stage P1b), fv.app,
# fv.dialogs, fv.histlist and tdirectory loaded by name; the elision
# (each override's body in fv.views' __FV_VW_IMPL, owned by its class; a
# lost registration back with the next start); the unit loads under set -eu
# (twice; by name; kk.unit --forget, the parts too, + a re-source); the main path (a headless
# start with Tab, Ctrl+C and F10 from a key file, the real fv.drivers) under
# set -eu; a failing call returns under set -e; nothing on stdout, also
# inside $( ); no stray globals or functions after the main path (and the
# globals of a run put back: APP / CMD / W / P empty); GLOBSORT: fv.fm.main
# assigns the global (empty), a readonly one is left alone, no `local
# GLOBSORT` anywhere in the unit (§5.3); fork-free: PATH='' over the main
# path and the static scan (no forking construct but the one `sort -z` line
# of fv.fm._sortz — the model's sort above SZT entries, §5.3 —, and the one
# `mkdir` line of fv.fm._mkd — F7, stage 14 —, and the lines of the job runner,
# kcl/tjob/tjob.sh, which the scan reads too:
# the batch's process substitution in tjob._start — the one fork
# a poll can make, a chained batch's start; the first batch's start is
# tjob.run's —, the watchdog's in tjob._wdon (once a job, tjob.stage or
# tjob.run) and beside it the `$(trap -p USR1)` of tjob._usr (the caller's trap,
# set again when the watchdog is stopped), the `ps` of tjob._frz (a cancel's tree freeze without /proc);
# the trial run of tjob._session (tjob.new -t, once a session) and the subshell of tjob.stage -p
# (umask 077 and mkdir), and the three of tjob._sbon (once a session, on a Linux with the
# stdbuf of uutils; elsewhere on Linux its --version only), and the look of tjob._isFd at an fd that
# a caller gives to tjob.add -f, where no path tells whether it is open —,
# the runner's plain commands, which this scan does not see: tjob.stage's
# `mkdir`, tjob._rm's `rm -rf` / `chmod -R` (tjob.end, a cancel, the
# watchdog), tjob.scan's `find` probe (once a session), tjob._kill's `env
# kill -f` (the Windows runtimes only, from a cancel's second KILL round, at
# a cancel or in the watchdog only); 021 pins the polls at run time (PATH
# without tools); stage 16 adds no forking construct: the manifest's `find`
# and `stat` run as the runner's batches (their stdout into a file of the
# job's, made by noclobber, no fork, in the job's manifest folder: the plain
# `mkdir` of tjob.folder, once a job), its parse and the compare as work
# batches in the polls (no fork), plus ttreecmp._probe's `find` / `stat`
# probes (once a session, before the run, output to a file of the job's);
# stage 17 adds one: the subshell of tjob.tool, which runs fv.fm._delRx's
# probe tools (mkdir, rm: once a session, before the batches; env, the fds
# closed); the delete's `rm -rf` runs as the runner's batches (a batch's
# folder check, tjob._cd, inside the batch's own process substitution),
# the re-check fv.fm._delChk forks nothing (023 pins it with PATH='')
# —, no stty, no trap — but the two lines of
# the watchdog process tjob._dog, a child —: FM-D14
# is fv.video's FV_VIDEO_CTRLC=key, set for the initVideo of kfm's start and
# only there); the refusals' words (rc 255, one stderr line, no view made),
# also inside a running kfm; a failed panel build leaves no view behind;
# --fv-times: the marks `frame` and `exit` of a session (`loaded`: bin/kfm's,
# 003), the first event read's own body put back;
# stage 21's one is the `mkdir` of fv.fm._cfgSave (the settings' folder, when
# missing: once);
# the scans read kfm's six files, fv.fm.sh and its parts fv.fm.*.sh, as one text; a part that lies there
# and is not loaded, or is loaded from elsewhere, is red in the first check;
# the job runner is a unit of its own, kcl/tjob: kfm names none of its private
# functions and variables and writes none of the public ones, tjob.sh names nothing of
# fv.*, and no function or variable of the runner is kfm's any more; the same of the
# manifest and the compare, kcl/ttreecmp, which the static scans read too;
# fv.fm._abs (the logical absolute path; the Windows runtimes' drive and UNC
# paths with OSTYPE set as theirs, on every runtime).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
UNIT=$FM_UNIT
PARTS=("${FM_PARTS[@]}")
# all of them as one text, for the scans; `at N`: REPLY = FILE:LINE of its line N
ALL=$TMP/unit.all
cat -- "${PARTS[@]}" > "$ALL"
ATF=() ATN=()
for f in "${PARTS[@]}"; do mapfile -t l < "$f"; ATF+=("${f##*/}") ATN+=("${#l[@]}"); done
at() {
    local i k=$1
    for (( i = 0; i < ${#ATN[@]}; i++ )); do
        if (( k <= ATN[i] )); then break; fi
        k=$(( k - ATN[i] ))
    done
    REPLY=${ATF[i]-?}:$k
}
TJOB=$FM_TJOB
TREECMP=$FM_TTREECMP
KBOOL=$FM_KBOOL
fm_mk "$TMP/fix" a.txt b/ c
fm_keys "$TMP/main.keys" tab ctrlc tab f10

kt_test_section "001: the kcl contract"

kt_test_start "the unit source parses"
err=''
for f in "${PARTS[@]}"; do err+="$(bash -n "$f" 2>&1)"; done
for f in "${UNIT%/*}"/fv.fm.*.sh; do [[ " ${PARTS[*]} " == *"/${f##*/} "* && ${__KK_UNITS[$(basename "$f" .sh)]-} -ef $f ]] || err+=" ${f##*/}: not loaded from this folder"; done
if [[ -z $err ]] && (( ${#PARTS[@]} == 6 )); then kt_test_pass "bash -n clean, ${#PARTS[@]} files"; else kt_test_fail "${#PARTS[@]} files, bash -n: $err"; fi

kt_test_start "the API and the classes; fv.app and tdirectory loaded"
miss=''
for f in fv.fm.main TFmApp.new TFmWindow.new TFilePanel.new TFmBar.new TFmPrompt.new TCmdLine.new TFmRecent.new TFmProgress.new TFmErrors.new TFmConflict.new TFmSettings.new TFmPlugin.new TApplication.new TInputLine.new TListViewer.new TStatusLine.new tdirectory.getEntriesInfo; do
    declare -F "$f" >/dev/null || miss+=" $f"
done
s="${TFmApp_parent_class-} ${TFmWindow_parent_class-} ${TFilePanel_parent_class-} ${TFmBar_parent_class-} ${TFmPrompt_parent_class-} ${TCmdLine_parent_class-} ${TFmRecent_parent_class-} ${TFmProgress_parent_class-} ${TFmErrors_parent_class-} ${TFmConflict_parent_class-} ${TFmSettings_parent_class-}"
[[ $s == 'TApplication TWindow TListViewer TView TView TInputLine TDialog TDialog TDialog TDialog TDialog' ]] || miss+=" parents[$s]"
if [[ -z $miss ]]; then kt_test_pass ok; else kt_test_fail "missing / wrong:$miss"; fi

kt_test_start "the elision: each override's body registered in fv.views' __FV_VW_IMPL, each override owned by its class, the panel's broadcast row TListViewer's"
miss=''
declare -A impl=([TFmApp.InitStatusLine]=fv.fm._initStatus [TFmApp.InitDesktop]=fv.fm._initDesktop
    [TFmApp.HandleEvent]=fv.fm._appEvent [TFmPrompt.Draw]=fv.fm._clDraw [TFmWindow.GetPalette]=fv.fm._wPal
    [TFmWindow.GetTitle]=fv.fm._wTitle [TFilePanel.GetPalette]=fv.fm._pPal [TFilePanel.HandleEvent]=fv.fm._pEvent
    [TFmBar.Draw]=fv.fm._barDraw [TFmBar.GetPalette]=fv.fm._pPal
    [TCmdLine.GetPalette]=fv.fm._clPal [TCmdLine.HandleEvent]=fv.fm._clEvent [TFmRecent.HandleEvent]=fv.fm._rbEvent
    [TFmApp.Idle]=fv.fm._appIdle [TFmApp.GetEvent]=fv.fm._appGetEvent [TFmProgress.HandleEvent]=fv.fm._jEvent
    [TFmErrors.HandleEvent]=fv.fm._eEvent [TFmConflict.HandleEvent]=fv.fm._cfEvent [TFmSettings.Valid]=fv.fm._sbValid)
for k in "${!impl[@]}"; do
    [[ ${__FV_VW_IMPL[$k]-} == "${impl[$k]}" ]] || miss+=" IMPL[$k]=${__FV_VW_IMPL[$k]-unset}"
    o="${k%%.*}_class_method_owner[${k#*.}]"
    [[ ${!o-} == "${k%%.*}" ]] || miss+=" $o=${!o-unset}"
done
# (Ctrl+C a key needs no event source of kfm's own: TFmApp's GetEvent, stage 15,
# is TProgram's but while a job's dialog runs, its D40 polls)
[[ ${TFmApp_class_method_owner[GetEvent]-} == TFmApp ]] || miss+=" GetEvent owner=${TFmApp_class_method_owner[GetEvent]-unset}"
# (TFilePanel's HandleEvent takes TListViewer's broadcast row: the rest skip the panel)
[[ ${__FV_VW_BCAST[fv.fm._pEvent]-unset} == "${__FV_VW_BCAST[fv.views._lvEvent]}" ]] || miss+=" BCAST[fv.fm._pEvent]=${__FV_VW_BCAST[fv.fm._pEvent]-unset}"
if [[ -z $miss ]]; then kt_test_pass ok; else kt_test_fail "wrong:$miss"; fi

fm_keys "$TMP/f10.keys" f10
lost=''
for k in "${!impl[@]}"; do
    # (each entry alone; TCmdLine.GetPalette also as another body's)
    for how in unset other; do
        if [[ $how == other && $k != TCmdLine.GetPalette ]]; then continue; fi
        if [[ $how == unset ]]; then unset "__FV_VW_IMPL[$k]"; else __FV_VW_IMPL[$k]=fv.fm._pPal; fi
        fv.fm.main --fv-headless --fv-keys "$TMP/f10.keys" "$TMP/fix" 2>"$TMP/lost.err"; r=$?
        [[ $r == 0 && ! -s $TMP/lost.err && ${__FV_VW_IMPL[$k]-} == "${impl[$k]}" ]] || lost+=" $k/$how:rc $r [${__FV_VW_IMPL[$k]-unset}] err [$(<"$TMP/lost.err")]"
        __FV_VW_IMPL[$k]=${impl[$k]}
    done
done
kt_test_start "a lost registration (each of the ${#impl[@]} entries, TCmdLine.GetPalette too; and one of another body) comes back with the next start (fv.dlg's rule)"
if [[ -z $lost ]]; then kt_test_pass ok; else kt_test_fail "$lost"; fi

expect_clean() {
    local out rc err
    kt_test_start "$1"
    out="$(bash -c "set -eu
$2
printf OK" 2>"$TMP/setu.err")"; rc=$?
    err="$(<"$TMP/setu.err")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass "clean under set -eu"; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
# the main path: a headless start, Tab, Ctrl+C, Tab, F10 (the real
# fv.drivers, keys from a file); a refusal in if / ||; the end of the keys
MAIN="
fv.fm.main --fv-headless --fv-keys '$TMP/main.keys' '$TMP/fix' '$TMP/fix/b'
[[ \$__FV_FM_NCC == 1 ]]
rc=0; fv.fm.main --fv-headless --fv-keys /dev/null '$TMP/fix' || rc=\$?
[[ \$rc == 255 ]]
if fv.fm.main --bogus 2>/dev/null; then exit 9; fi
fv.fm.main --fv-headless '$TMP/none' 2>/dev/null || :
unset rc"

expect_clean "the unit loads under set -eu" "source '$UNIT'"
expect_clean "loading it twice under set -eu is a no-op" "source '$UNIT'; source '$UNIT'"
expect_clean "kk.uses fv.fm by name under set -eu (fv.app, tdirectory with it)" \
    "source '$KBOOL'; kk.uses fv.fm; declare -F fv.fm.main >/dev/null; declare -F TApplication.new >/dev/null; declare -F tdirectory.getEntriesInfo >/dev/null"
expect_clean "the main path under set -eu" "source '$UNIT'
$MAIN"
expect_clean "a re-source and kk.unit --forget + re-source; the main path still works" "
source '$UNIT'
source '$UNIT'
for u in fv.fm fv.fm.panel fv.fm.ops fv.fm.copy fv.fm.plug fv.fm.box; do kk.unit --forget \$u; done
source '$UNIT'
$MAIN"

kt_test_start "a failing call returns to the caller under set -e"
out="$(bash -c "set -e
source '$UNIT'
if fv.fm.main --nosuch 2>/dev/null; then echo got; else echo none\$?; fi
fv.fm.main --fv-headless '$TMP/none' 2>/dev/null || echo rc\$?
echo end" 2>&1)"
if [[ $out == $'none255\nrc255\nend' ]]; then kt_test_pass ok; else kt_test_fail "out='$out'"; fi

kt_test_start "nothing on stdout, also inside \$( ) (refusals go to stderr)"
out="$(bash -c "
source '$UNIT'
x=\$( $MAIN )
y=\$( fv.fm.main --bogus 2>/dev/null; : )
printf '[%s][%s]' \"\$x\" \"\$y\"" 2>/dev/null)"
if [[ $out == '[][]' ]]; then kt_test_pass ok; else kt_test_fail "out='$out'"; fi

kt_test_start "loading and using the unit leaves only its names behind (__FV_FM_*, __FMFV_*, fv.fm.*, the classes), GLOBSORT empty; a run's views and globals gone"
out="$(bash -c "
export LC_ALL=C.UTF-8
source '$KBOOL'
kk.uses fv.app fv.msgbox tdirectory tformat tjob ttreecmp trecentlist
compgen -v | LC_ALL=C sort > '$TMP/v0'
compgen -A function | LC_ALL=C sort > '$TMP/f0'
source '$UNIT'
$MAIN
compgen -v | LC_ALL=C sort > '$TMP/v1'
compgen -A function | LC_ALL=C sort > '$TMP/f1'
printf '%s|%s|%s|%s|%s|%s|%s|' \"\${GLOBSORT-unset}\" \"\$__FV_FM_APP\" \"\$__FV_FM_CMD\" \"\${#__FV_FM_W[@]}\" \"\${#__FV_FM_P[@]}\" \"\${#__FV_FM_H[@]}\" \"\${#__FV_FM_S[@]}\"
for v in \"\${!__FV_VW_LIVE[@]}\"; do [[ \$v == *__fvfm* ]] && printf '%s ' \"\$v\"; done
" 2>&1)"
newv="$(comm -13 "$TMP/v0" "$TMP/v1" | grep -vE '^(__FV_FM_[A-Z]+|__FMFV_(drv|err|keys|rb)|__FMFV_[01]_(name|kind|size|mtime|mode|dir|ord|dn|mk|marks|fsz|fdt|fnm|dsz|ld|kc)|T(FmApp|FmWindow|FilePanel|FmBar|FmPrompt|CmdLine|FmRecent|FmProgress|FmErrors|FmConflict|FmSettings|FmPlugin)_[A-Za-z_]+|GLOBSORT|BASH_REMATCH|RESULT|REPLY|KK_UNIT_DIR|__FV_(VW|VS|VI|DR|KB|KL|MS|UN|UC|HL|DG|AP|MN)_[A-Za-z0-9_]+|FV_[A-Z0-9_]+|__KK_SITE_[A-Z0-9]+|__TD_[A-Z_]+|__kk_ft|__kk_[a-z_]+)$' | tr '\n' ' ')"
newf="$(comm -13 "$TMP/f0" "$TMP/f1" | grep -vE '^(fv\.fm\..*|T(FmApp|FmWindow|FilePanel|FmBar|FmPrompt|CmdLine|FmRecent|FmProgress|FmErrors|FmConflict|FmSettings|FmPlugin)\..*|__kk[cm]\.T(FmApp|FmWindow|FilePanel|FmBar|FmPrompt|CmdLine|FmRecent|FmProgress|FmErrors|FmConflict|FmSettings|FmPlugin).*)$' | tr '\n' ' ')"
if [[ $out == '|||0|0|0|0|' && -z $newv && -z $newf ]]; then kt_test_pass ok; else kt_test_fail "stray vars: [$newv] functions: [$newf] output: [$out]"; fi

kt_test_section "001: GLOBSORT (§5.3)"
kt_test_start "fv.fm.main assigns the global GLOBSORT='' (an imported value never switched on); a readonly one is left alone (no error)"
out="$(env GLOBSORT=-name bash -c "
source '$UNIT'
f() { fv.fm.main --fv-headless --fv-keys '$TMP/f10.keys' '$TMP/fix'; }
f
printf '[%s:%s]' \"\${GLOBSORT-unset}\" \"\${GLOBSORT@a}\"
" 2>&1)"
out2="$(bash -c "
readonly GLOBSORT=name
source '$UNIT'
fv.fm.main --fv-headless --fv-keys '$TMP/f10.keys' '$TMP/fix'
printf '[%s:%s:%s]' \"\$?\" \"\$GLOBSORT\" \"\${GLOBSORT@a}\"
" 2>&1)"
if [[ $out == '[:x]' || $out == '[:]' ]] && [[ $out2 == '[0:name:r]' ]]; then kt_test_pass "$out $out2"; else kt_test_fail "[$out] [$out2]"; fi

kt_test_start "no 'local GLOBSORT' (nor 'declare GLOBSORT') in the unit: its restore on return would switch an imported value on"
bad=''
n=0
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    t=${l#"${l%%[![:space:]]*}"}
    [[ $t == '#'* ]] && continue
    if [[ $t =~ (local|declare|typeset)[[:space:]][^#]*GLOBSORT ]]; then at "$n"; bad+=" $REPLY:[$l]"; fi
done < "$ALL"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_section "001: fork-free"
kt_test_start "PATH='': the main path, no external command"
out="$(bash -c "
source '$UNIT'
PATH=''
$MAIN
printf done" 2>&1)"
if [[ $out == done ]]; then kt_test_pass ok; else kt_test_fail "out='$out'"; fi

kt_test_start "the static scan: no forking construct (but the one line of fv.fm._sortz, §5.3, the one of fv.fm._mkd: F7's mkdir, and the job runner's: one in tjob._start, one in tjob._wdon, one in tjob._frz, the empty subshell of tjob._reap, tjob._fg's find --version, the trial run of tjob._session, the look of tjob._isFd at an fd given to tjob.add -f, the private mkdir of tjob.stage -p, the three of tjob._sbon, which looks once a session what stdbuf is; the one subshell of tjob.tool, the rm probe's tool runner, stage 17, and the one of fv.fm._cfgSave, the settings folder's mkdir, stage 21, and fv.fm._srcSet's readlink of a plugin's file that is a link, P2b; the texts of the count's df, sh and awk, from SZL's line to SZ's, and LGS, the sh text for Windows' own programs, are no bash of kfm's; for these names, FM-N31, fv.fm._lgCmd's look for cygpath and the one subshell of fv.fm._vwDir, F3's folder, and the two of fv.fm._unNew, F5 out of a plugin: its folder's mkdir and that one's watchdog, fv.fm._unDog, with its traps), no stty and no trap on a code line of kfm's files, tjob.sh and ttreecmp.sh (but two in the watchdog process tjob._dog, and the USR1 of a job: set and, without a watchdog, off again in tjob._wdon, off in tjob._wdoff; PIPE for one write in tjob._tell; EXIT round a function of tjob.add's in tjob._hook); FV_VIDEO_CTRLC=key set once, in fv.fm._main (FM-D14)"
bad='' ln=0 cc='' nz=0 nm=0 tx=0 nt=0 lx=0 nl=0
declare -A jt=([fv.fm._unDog]=0 [tjob._usr]=0 [tjob._dog]=0 [tjob._wdon]=0 [tjob._wdoff]=0 [tjob._tell]=0 [tjob._hook]=0) jf=([tjob._usr]=0 [tjob._start]=0 [tjob._wdon]=0 [tjob._frz]=0 [tjob.tool]=0 [tjob._reap]=0 [fv.fm._cfgSave]=0 [tjob._fg]=0 [tjob._session]=0 [tjob._sbon]=0 [tjob._isFd]=0 [tjob.stage]=0 [fv.fm._lgCmd]=0 [fv.fm._vwDir]=0 [fv.fm._srcSet]=0 [fv.fm._unNew]=0)
for F in "${PARTS[@]}" "$TJOB" "$TREECMP"; do
n=0 fn=''
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 )) ln=$(( ln + 1 ))
    if [[ $l == "__FV_FM_LGS='" ]]; then lx=1; elif (( lx )) && [[ $l == "'" ]]; then lx=0; continue; fi
    if (( lx )); then nl=$(( nl + 1 )); continue; fi
    if [[ $l =~ ^([A-Za-z_][A-Za-z0-9_.]*)\(\)\ \{ ]]; then fn=${BASH_REMATCH[1]}; fi
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ $l == 'declare -g __FV_FM_SZL='* ]]; then tx=1; elif [[ $l == 'declare -ga __FV_FM_SZ='* ]]; then tx=0; fi
    if (( tx )); then nt=$(( nt + 1 )); continue; fi
    if fvw_forks "$l"; then
        if [ "$fn" = fv.fm._sortz ]; then nz=$(( nz + 1 )); elif [ "$fn" = fv.fm._mkd ]; then nm=$(( nm + 1 )); elif [[ -n ${jf[$fn]+x} ]]; then jf[$fn]=$(( jf[$fn] + 1 )); else bad+=" ${F##*/}:$n(${fn:-file}):[$l]"; fi
    fi
    if [[ $l =~ (^|[^A-Za-z0-9_.])(stty|trap)([^A-Za-z0-9_]|$) ]] && [[ -n ${jt[$fn]+x} && $l != *stty* ]]; then jt[$fn]=$(( jt[$fn] + 1 ))
    elif [[ $l =~ (^|[^A-Za-z0-9_.])(stty|trap)([^A-Za-z0-9_]|$) ]]; then bad+=" ${F##*/}:$n(${fn:-file}):[$l]"; fi
    if [[ $l == *FV_VIDEO_CTRLC* ]]; then cc+="$fn:${l#"${l%%[![:space:]]*}"}|"; fi
done < "$F"
done
want="fv.fm._main:[[ \${FV_VIDEO_CTRLC[@]@a} == *r* ]] || local FV_VIDEO_CTRLC=key|"
jw="${jf[fv.fm._cfgSave]} ${jf[tjob._start]} ${jf[tjob._wdon]} ${jf[tjob._frz]} ${jf[tjob.tool]} ${jf[tjob._reap]} ${jf[tjob._fg]} ${jf[tjob._session]} ${jf[tjob.stage]} ${jf[fv.fm._lgCmd]} ${jf[fv.fm._vwDir]} ${jf[fv.fm._srcSet]} ${jf[fv.fm._unNew]} trap ${jt[tjob._dog]} ${jt[tjob._wdon]} ${jt[tjob._wdoff]} ${jt[tjob._tell]} ${jt[tjob._hook]} ${jt[fv.fm._unDog]}"
if [[ -z $bad && $cc == "$want" && $nz == 1 && $nm == 1 && $jw == '1 1 1 1 1 1 1 1 1 1 1 1 2 trap 2 2 1 3 2 2' && ${jf[tjob._usr]}${jt[tjob._usr]}${jf[tjob._sbon]}${jf[tjob._isFd]} == 3331 ]] && (( ln > 200 && nt > 5 && nt < 12 && lx == 0 && nl > 100 && nl < 300 )); then kt_test_pass "$ln lines clean"; else kt_test_fail "${bad:-only $ln lines} ctrlc [$cc] sortz forks $nz mkdir forks $nm job [$jw] _usr [${jf[tjob._usr]} ${jt[tjob._usr]}] _sbon [${jf[tjob._sbon]}] _isFd [${jf[tjob._isFd]}] LGS $nl lines, open $lx"; fi

# (the second one takes the place of the first without a word: a notice was lost that way)
bad=$(for F in "$ALL" "$TJOB" "$TREECMP"; do grep -oE '^[A-Za-z_][A-Za-z0-9_.]*\(\)' "$F" | LC_ALL=C sort | uniq -d; done)
kt_test_start "no function is defined twice in kfm's files, tjob.sh or ttreecmp.sh"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

# (bash 5.3 of Git-bash and MSYS2 drops a CR from the words of a compound assignment
# that is an argument of local / declare: a file's name would become another's)
bad=$(grep -nE '^[^#]*(local|declare)( -[A-Za-z]+)* [^;]*=\([^)]*[$]' "${PARTS[@]}" "$TJOB" "$TREECMP" | grep -vE 'local -n [^;]*; ' | head -n 3)
kt_test_start "no 'local -a x=(\$...)': the array declared first, then assigned (a CR in a name)"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

# (tpath.getRuntimePath and tpath.getPhysicalPath print their value in a subshell: in a batch's
# process that would be a line among the tool's messages)
bad='' k=0
re='tpath\.get(Runtime|Physical)Path(.*)' rq='^ "[^"]*" >/dev/null([ ;]|$)'
for F in "${PARTS[@]}" "$TJOB" "$TREECMP"; do
n=0
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    r=$l
    while [[ $r =~ $re ]]; do
        r=${BASH_REMATCH[2]} k=$(( k + 1 ))
        [[ $r =~ $rq ]] || bad+=" ${F##*/}:$n:[$l]"
    done
done < "$F"
done
kt_test_start "every call of tpath.getRuntimePath and tpath.getPhysicalPath in kfm's files, tjob.sh and ttreecmp.sh has its >/dev/null"
if [[ -z $bad ]] && (( k > 5 )); then kt_test_pass "$k calls"; else kt_test_fail "$k calls, without it:$bad"; fi

bad=''
for f in fv.fm._canon fv.fm._mnt fv.fm._walk fv.fm._phys fv.fm._root; do if declare -F "$f" >/dev/null; then bad+=" $f"; fi; done
for f in __FV_FM_MTAB __FV_FM_MOK __FV_FM_CYP __FV_FM_MP __FV_FM_MS __FV_FM_DRV __FV_FM_WMAX; do if declare -p "$f" >/dev/null 2>&1; then bad+=" $f"; fi; done
kt_test_start "the physical paths are tpath's: none of kfm's own functions and variables for them is left"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "defined:$bad"; fi

# (the job runner is kcl/tjob: who runs a job asks it by a call, tjob.sh "The API"; the
# private names not in a comment either: what they name can change with tjob alone)
bad='' n=0 k=0
re='(__TJ_[A-Za-z0-9_]*|__tj_[A-Za-z0-9_]*|tjob\._[A-Za-z0-9_]*)' rw='(TJOB_[A-Z_]+(\[[^]]*\])?[+]?=|(^|[^A-Za-z0-9_.])(unset|read|mapfile|declare|local|printf -v)[ ]([^;|&]*[^A-Za-z0-9_$\{#!])?TJOB_[A-Z_]+)' rc='(^|[^A-Za-z0-9_.])tjob\.[a-z]'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    if [[ $l =~ $re ]]; then at "$n"; bad+=" $REPLY:[${BASH_REMATCH[1]}]"; fi
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ $l =~ $rw ]]; then at "$n"; bad+=" $REPLY:[${BASH_REMATCH[0]}]"; fi
    if [[ $l =~ $rc ]]; then k=$(( k + 1 )); fi
done < "$ALL"
kt_test_start "kfm's files name no private function or variable of the job runner (tjob._…, __TJ_…), and only reads TJOB_…"
if [[ -z $bad ]] && (( n > 9000 && k > 100 )); then kt_test_pass "$n lines, $k with a call of tjob's"; else kt_test_fail "$n lines, $k with a call of tjob's:$bad"; fi
# (the runner answers in RESULT, which kfm keeps alive over its own functions: each one that asks has a RESULT
# of its own by then; _appRead saves it by hand, _jdlg runs only as tjob.onWait's function, under the runner's)
bad='' n=0 k=0 fn='' own=0
re='(^|[^A-Za-z0-9_.])tjob\.(new|stage|add|workAdd|batches|split|scan|run|end|get|count|silent|sink|folder|hold|heldAt|heldRef|heldNum)([^A-Za-z0-9_]|$)'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ $l =~ ^([A-Za-z_][A-Za-z0-9_.]*)\(\) ]]; then fn=${BASH_REMATCH[1]} own=0; fi
    if [[ $l =~ (^|[^A-Za-z0-9_])local[[:space:]]([^\;]*[[:space:]])?RESULT([^A-Za-z0-9_]|$) ]]; then own=1; fi
    if [[ $l =~ $re ]]; then
        k=$(( k + 1 ))
        if (( ! own )) && [[ $fn != fv.fm._appRead && $fn != fv.fm._jdlg ]]; then at "$n"; bad+=" $REPLY:$fn:tjob.${BASH_REMATCH[2]}"; fi
        if [[ ${BASH_REMATCH[2]} == count && $fn != fv.fm._jshow && $fn != fv.fm._jwho && $fn != fv.fm._jwhy ]]; then at "$n"; bad+=" $REPLY:tjob.count (a batch's number is tjob.add's answer)"; fi
    fi
done < "$ALL"
kt_test_start "… each of kfm's functions that asks the runner for a value has a RESULT of its own: its caller's is kept; no batch's number is guessed by tjob.count (the box and Why of a plugin's job count the batches)"
if [[ -z $bad ]] && (( k > 60 )); then kt_test_pass "$k calls"; else kt_test_fail "$k calls:$bad"; fi
bad='' n=0 k=0
re='(^|[^A-Za-z0-9_])(fv\.[a-z]+[A-Za-z0-9_.]*|FV_[A-Z]+[A-Z_]*|__FV_[A-Za-z0-9_]*|__FMFV_[A-Za-z0-9_]*|__fv[A-Za-z0-9_]*|TF[mv][A-Za-z]+|TFilePanel[A-Za-z.]*)'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    k=$(( k + 1 ))
    if [[ $l =~ $re ]]; then bad+=" $n:[${BASH_REMATCH[2]}]"; fi
done < "$TJOB"
kt_test_start "… and tjob.sh names nothing of kfm's, nor of any fv.* unit"
if [[ -z $bad ]] && (( k > 500 )); then kt_test_pass "$k lines"; else kt_test_fail "$n lines, $k of code:$bad"; fi
bad='' n=0
# (what was kfm's before kcl/tjob: its functions, its variables)
for f in _jnew _jonwait _jonremove _jstage _jrun _jend jobScan jobSplit jobBatches jobAdd _jget _jstate _jsilent _jcount _jbusy _jrunning _jcut _jready \
    _jopen _jmay _jadd _jwork _jworkAdd _jprog _jbase _jkeep _jmoved _jsafe _jrm _jwd _jtell _jwdon _jusr _jwdoff _jdog _jgone _jkill _jfrz _jwait _jsweep \
    _jstart _jcd _jcdok _jcdgap _jgo _jdone _jnext _jreap _jrec _jrecs _jline _jlines _jtail _jtend _jlive _jlate _jread _jcancel _jmfd _jsink _jpf _jfg _jtool \
    _hold _held _heldAt _heldRef _heldNum _heldFd _heldp _jfd; do n=$(( n + 1 )); if declare -F "fv.fm.$f" >/dev/null; then bad+=" fv.fm.$f"; fi; done
for f in JR JA JO JN JQ JW JST JEN JOF JLV JLF JCD JCH JCK JHO JHC JHF JI JIP JSI JSN JZC HP JFD JK JWP JWE JWK VAC \
    JRC JL JLB JSP JE JZ JX JMN JMB JLMAX JPF JFG JSB JPS FDP; do n=$(( n + 1 )); if declare -p "__FV_FM_$f" >/dev/null 2>&1; then bad+=" __FV_FM_$f"; fi; done
kt_test_start "… and none of the runner's functions and variables is kfm's any more, no copy of one either"
if [[ -z $bad ]]; then kt_test_pass "$n names"; else kt_test_fail "defined:$bad"; fi

# (the manifest and the compare are kcl/ttreecmp: the same rules)
bad='' n=0 k=0 c=0
re='(__TC_[A-Za-z0-9_]*|__tcw?_[A-Za-z0-9_]*|ttreecmp\._[A-Za-z0-9_]*)' rw='(TTREECMP_[A-Z_]+(\[[^]]*\])?[+]?=|(^|[^A-Za-z0-9_.])(unset|read|mapfile|declare|local|printf -v)[ ]([^;|&]*[^A-Za-z0-9_$\{#!])?TTREECMP_[A-Z_]+)'
rc='(^|[^A-Za-z0-9_.])ttreecmp\.(read|compare|why|findPrints)([^A-Za-z0-9_]|$)' r2='ttreecmp\.'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    if [[ $l =~ $re ]]; then at "$n"; bad+=" $REPLY:[${BASH_REMATCH[1]}]"; fi
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ $l =~ $rw ]]; then at "$n"; bad+=" $REPLY:[${BASH_REMATCH[0]}]"; fi
    if [[ $l =~ $rc ]]; then k=$(( k + 1 )); fi
    if [[ $l =~ $r2 ]]; then c=$(( c + 1 )); fi
done < "$ALL"
# (it answers in RESULT too: the same rule as for tjob's calls; findPrints keeps it)
own=0 fn='' n=0 rk=0 rb=''
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ $l =~ ^([A-Za-z_][A-Za-z0-9_.]*)\(\) ]]; then fn=${BASH_REMATCH[1]} own=0; fi
    if [[ $l =~ (^|[^A-Za-z0-9_])local[[:space:]]([^\;]*[[:space:]])?RESULT([^A-Za-z0-9_]|$) ]]; then own=1; fi
    if [[ $l =~ (^|[^A-Za-z0-9_.])ttreecmp\.(read|compare|why)([^A-Za-z0-9_]|$) ]]; then
        rk=$(( rk + 1 ))
        if (( ! own )); then at "$n"; rb+=" $REPLY:$fn:ttreecmp.${BASH_REMATCH[2]}"; fi
    fi
done < "$ALL"
kt_test_start "… and each of kfm's functions that asks the tree compare for a value has a RESULT of its own too"
if [[ -z $rb ]] && (( rk >= 9 )); then kt_test_pass "$rk lines"; else kt_test_fail "$rk lines:$rb"; fi
kt_test_start "kfm's files name no private function or variable of the tree compare (ttreecmp._…, __TC_…), calls only its public ones, and only reads TTREECMP_…"
if [[ -z $bad ]] && (( n > 9000 && k >= 10 && k == c )); then kt_test_pass "$n lines, $k with a call of ttreecmp's"; else kt_test_fail "$n lines, $k of $c with a public call of ttreecmp's:$bad"; fi
bad='' n=0 k=0
re='(^|[^A-Za-z0-9_])(fv\.[a-z]+[A-Za-z0-9_.]*|FV_[A-Z]+[A-Z_]*|__FV_[A-Za-z0-9_]*|__FMFV_[A-Za-z0-9_]*|__fv[A-Za-z0-9_]*|TF[mv][A-Za-z]+|TFilePanel[A-Za-z.]*|__TJ_[A-Za-z0-9_]*|__tj[A-Za-z0-9_]*|tjob\._[A-Za-z0-9_]*)'
rw='(TJOB_[A-Z_]+(\[[^]]*\])?[+]?=|(^|[^A-Za-z0-9_.])(unset|read|mapfile|declare|local|printf -v)[ ]([^;|&]*[^A-Za-z0-9_$\{#!])?TJOB_[A-Z_]+)'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    k=$(( k + 1 ))
    # (the one line that refuses the names of others)
    if [[ $l == '    for __tc_e in __tc __TC_ TTREECMP_ __tj __TJ_ TJOB_ __kk; do' ]]; then continue; fi
    if [[ $l =~ $re ]]; then bad+=" $n:[${BASH_REMATCH[2]}]"; elif [[ $l =~ $rw ]]; then bad+=" $n:[${BASH_REMATCH[0]}]"; fi
done < "$TREECMP"
kt_test_start "… and ttreecmp.sh names nothing of kfm's, nor of any fv.* unit, nothing private of tjob's, and only reads TJOB_…"
if [[ -z $bad ]] && (( k > 300 )); then kt_test_pass "$k lines"; else kt_test_fail "$n lines, $k of code:$bad"; fi
bad='' n=0
# (what was kfm's before kcl/ttreecmp)
for f in jobManifest mfCompare mfWhy _jpv _mfw _mcw _alias _jprobe; do n=$(( n + 1 )); if declare -F "fv.fm.$f" >/dev/null; then bad+=" fv.fm.$f"; fi; done
for f in VR VE VF VD VI VP VC JPV JSF; do n=$(( n + 1 )); if declare -p "__FV_FM_$f" >/dev/null 2>&1; then bad+=" __FV_FM_$f"; fi; done
kt_test_start "… and none of the compare's functions and variables is kfm's any more, no copy of one either"
if [[ -z $bad ]] && declare -F ttreecmp.read ttreecmp.compare >/dev/null; then kt_test_pass "$n names"; else kt_test_fail "defined:$bad"; fi

bad=''
for f in fv.fm._commas fv.fm._short fv.fm._bytes fv.fm._toolPath; do if declare -F "$f" >/dev/null; then bad+=" $f"; fi; done
kt_test_start "sizes in words are tformat's and the tools on PATH tpath's: none of kfm's own functions for them is left"
if [[ -z $bad ]] && declare -F tformat.fileSize tpath.toolPath >/dev/null; then kt_test_pass ok; else kt_test_fail "defined:$bad"; fi

bad=''
for f in fv.fm.jobFolds fv.fm._mvCase fv.fm._cfEnt; do if declare -F "$f" >/dev/null; then bad+=" $f"; fi; done
kt_test_start "names and their case are tdirectory's: none of kfm's own functions for them is left"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "defined:$bad"; fi

bad=''
for f in fv.fm._jsw fv.fm._jsm fv.fm._jswr fv.fm._jst fv.video._fdclose fv.video._alive fv.video._runs fv.video._ppid fv.video._mine; do if declare -F "$f" >/dev/null; then bad+=" $f"; fi; done
kt_test_start "processes by pid are kkore's kproc: none of kfm's own functions for them, nor fv.video's, is left"
if [[ -z $bad ]] && declare -F kproc.alive >/dev/null; then kt_test_pass ok; else kt_test_fail "defined:$bad"; fi

kt_test_start "the start's initVideo sees FV_VIDEO_CTRLC=key; the caller's FV_VIDEO_CTRLC is its own after (also a readonly one: left alone)"
out="$(bash -c "
source '$UNIT'
fv.video.initVideo() { printf '[%s]' \"\${FV_VIDEO_CTRLC-unset}\"; return 1; }
FV_VIDEO_CTRLC=mine
fv.fm.main '$TMP/fix' 2>/dev/null
printf '%s:%s' \"\$?\" \"\$FV_VIDEO_CTRLC\"
" 2>&1)"
out2="$(bash -c "
readonly FV_VIDEO_CTRLC=intr
source '$UNIT'
fv.video.initVideo() { printf '[%s]' \"\${FV_VIDEO_CTRLC-unset}\"; return 1; }
fv.fm.main '$TMP/fix' 2>/dev/null
printf '%s' \"\$?\"
" 2>&1)"
if [[ $out == '[key]255:mine' && $out2 == '[intr]255' ]]; then kt_test_pass "$out $out2"; else kt_test_fail "[$out] [$out2]"; fi

kt_test_section "001: the refusals' words"
# refused WANT ARG... : rc 255, exactly one stderr line `kfm: WANT`, no view made
refused() {
    local want=$1 e rc v live=''
    shift
    fv.fm.main "$@" 2>"$TMP/ref.err"; rc=$?
    mapfile -t e < "$TMP/ref.err"
    for v in "${!__FV_VW_LIVE[@]}"; do [[ $v == *__fvfm* ]] && live+="$v "; done
    kt_test_start "refused: ${*:1:6}"
    if (( rc == 255 )) && [[ ${#e[@]} == 1 && ${e[0]} == "kfm: $want" && -z $live && -z $FV_APP ]]; then kt_test_pass "${e[0]:0:100}"
    else kt_test_fail "rc $rc err [${e[*]}] live [$live] app [$FV_APP]"; fi
}
refused "unknown option '--bogus' (see kfm --help)" --bogus
refused "unknown option '-x' (see kfm --help)" "$TMP/fix" -x
refused "--fv-keys needs a value" --fv-headless --fv-keys
refused "--fv-keys, --fv-size, --fv-out and --fv-times are for --fv-headless" --fv-keys "$TMP/f10.keys" "$TMP/fix"
refused "--fv-keys, --fv-size, --fv-out and --fv-times are for --fv-headless" --fv-times "$TMP/t.times" "$TMP/fix"
refused "--fv-size must be WxH, 1..1000 each (got '80')" --fv-headless --fv-size 80 "$TMP/fix"
refused "--fv-size must be WxH, 1..1000 each (got '0x24')" --fv-headless --fv-size=0x24 "$TMP/fix"
refused "--fv-size must be WxH, 1..1000 each (got '80x1001')" --fv-headless --fv-size 80x1001 "$TMP/fix"
refused "too many folders (at most two: DIR1 DIR2; got 3)" --fv-headless "$TMP/fix" "$TMP/fix" "$TMP/fix"
refused "not a folder: '$TMP/none'" --fv-headless "$TMP/none"
refused "not a folder: '$TMP/fix/a.txt'" --fv-headless "$TMP/fix" "$TMP/fix/a.txt"
refused "not a folder: ''" --fv-headless ''
refused "cannot read the key file '$TMP/none.keys'" --fv-headless --fv-keys "$TMP/none.keys" "$TMP/fix"
refused "cannot write the frame file '$TMP/none/out'" --fv-headless --fv-out "$TMP/none/out" "$TMP/fix"
FV_TTY=$TMP/none/tty refused "no terminal ($TMP/none/tty)" "$TMP/fix"

kt_test_start "refused inside a running fv application (a kfm session's first event calls fv.fm.main): 255 and one line; the outer session goes on (F10: 0)"
out="$(bash -c "
source '$UNIT'
eval \"fm_ae_\$(declare -f fv.fm._appEvent)\"
fv.fm._appEvent() {
    if [[ -z \${fm_n-} ]]; then fm_n=1; fv.fm.main --fv-headless --fv-keys '$TMP/f10.keys' '$TMP/fix' 2>'$TMP/nest.err'; fm_r=\$?; fi
    fm_ae_fv.fm._appEvent \"\$@\"
}
fv.fm.main --fv-headless --fv-keys '$TMP/f10.keys' '$TMP/fix'
printf '%s %s' \"\$?\" \"\$fm_r\"
" 2>&1)"
mapfile -t e < "$TMP/nest.err"
if [[ $out == '0 255' && ${#e[@]} == 1 && ${e[0]} == "kfm: cannot start inside a running fv application ('__fvfmapp'): one application at a time" ]]; then kt_test_pass ok
else kt_test_fail "out [$out] err [${e[*]}]"; fi

# a panel build that fails at each step: 255 "cannot build the panels", no
# view of kfm's left alive (the ones outside the tree freed by _panels)
for st in 'newReserved:fmp1' 'insert:fmp0' 'insert:fmw1'; do
    out="$(bash -c "
source '$UNIT'
eval \"fm_nr_\$(declare -f fv.views._newReserved)\"
eval \"fm_in_\$(declare -f fv.views.insert)\"
fv.views._newReserved() { if [[ '$st' == newReserved:* && \$2 == '${st#*:}' ]]; then return 1; fi; fm_nr_fv.views._newReserved \"\$@\"; }
fv.views.insert() { if [[ '$st' == insert:* && \$2 == *__fv'${st#*:}' ]]; then return 1; fi; fm_in_fv.views.insert \"\$@\"; }
fv.fm.main --fv-headless --fv-keys '$TMP/f10.keys' '$TMP/fix' 2>'$TMP/pf.err'
printf '%s|' \"\$?\"
for v in \"\${!__FV_VW_LIVE[@]}\"; do printf '%s ' \"\$v\"; done
" 2>&1)"
    kt_test_start "a panel build failing at $st: 255, one line, no view left"
    if [[ $out == '255|' && $(<"$TMP/pf.err") == 'kfm: cannot build the panels' ]]; then kt_test_pass ok; else kt_test_fail "out [$out] err [$(<"$TMP/pf.err")]"; fi
done

kt_test_start "'--' ends the options: a folder named like an option is a folder"
mkdir -p "$TMP/opt/--bogus"
( cd "$TMP/opt" && fv.fm.main --fv-headless --fv-keys "$TMP/f10.keys" -- --bogus ) 2>"$TMP/dd.err"; r=$?
if [[ $r == 0 && ! -s $TMP/dd.err ]]; then kt_test_pass ok; else kt_test_fail "rc $r err [$(<"$TMP/dd.err")]"; fi

# (in this shell, no bin/kfm: no `loaded`)
fv.fm.main --fv-headless --fv-keys "$TMP/main.keys" --fv-times "$TMP/t.times" "$TMP/fix" 2>"$TMP/t.err"; r=$?
fv.fm.main --fv-headless --fv-keys "$TMP/main.keys" "$TMP/fix" 2>>"$TMP/t.err"; r+=$?
fv.fm.main --fv-headless --fv-keys "$TMP/main.keys" --fv-times "$TMP/none/t" "$TMP/fix" 2>>"$TMP/t.err"; r+=$?
t=$(<"$TMP/t.times")
kt_test_start "--fv-times: a session with three keys more than its first writes frame and exit once each; without it, or with a FILE that cannot be written, the same session and nothing on stderr; TFmApp.GetEvent's body put back"
if [[ $r == 000 && ! -s $TMP/t.err && $t =~ ^frame\ [0-9]+[.,][0-9]{6}$'\n'exit\ [0-9]+[.,][0-9]{6}$ && ${__FV_VW_IMPL[TFmApp.GetEvent]} == fv.fm._appGetEvent && -z $__FV_FM_TF ]]; then kt_test_pass ok
else kt_test_fail "rc $r [$t] err [$(<"$TMP/t.err")] body [${__FV_VW_IMPL[TFmApp.GetEvent]}] TF [$__FV_FM_TF]"; fi

kt_test_section "001: fv.fm._abs (the logical absolute path, no fork)"
# abs PATH WANT [OSTYPE] — fv.fm._abs PATH under that OSTYPE (linux-gnu by
# default: the Windows rules are OSTYPE's, so every runtime checks both)
abs() {
    local want=$2 OSTYPE=${3:-linux-gnu}
    fv.fm._abs "$1"
    kt_test_start "_abs '$1' ($OSTYPE, PWD $PWD) -> '$want'"
    if [[ $REPLY == "$want" ]]; then kt_test_pass ok; else kt_test_fail "got [$REPLY]"; fi
}
cd "$TMP/fix" || exit 1
P=$PWD
abs . "$P"
abs '' "$P"
abs b "$P/b"
abs ./b/ "$P/b"
abs b/../c "$P/c"
abs 'b//./x' "$P/b/x"
abs / /
abs // /
abs /.. /
abs /a/../../b /b
abs '/x y/*/z' '/x y/*/z'
abs 'C:/x' "$P/C:/x"
abs '//h/s' /h/s
abs 'C:/x/../y' 'C:/y' cygwin
abs 'C:\x' 'C:/x' cygwin
abs 'c:\a\.\b\..\..\..' 'c:/' msys
abs 'C:' 'C:/' msys
abs 'D:/' 'D:/' cygwin
abs '//host/share/x/..' '//host/share' cygwin
abs '\\host\share' '//host/share' msys
abs '//' / cygwin
abs '///x' /x cygwin
abs 'C:x' "$P/C:x" cygwin
cd "$TMP" || exit 1

kt_test_log "001_Contract.sh completed"
