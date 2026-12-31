#!/usr/bin/env bash
# 075_PluginCopyMore.sh - F5 out of a plugin's panel, the harder part: the answers to a
# conflict, a Retry, a cancel in each step, a target that cannot be written, has gone or has moved,
# kfm's folder swapped for another one, kfm killed. The rest: 073_PluginCopy.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
MARKS='run fv.fm._markAll 0 1' D='run fv.fm._focus 0 zq_dir'
F5=("$V" "$ENTER" "$W")

kt_test_section "075: conflicts"
# (what the plugin gives is of now; one of the target's is older, one is newer)
OLD="run echo o > $D2/zq_notes; echo o > $D2/zq_run.sh; touch -t 200001010000 $D2/zq_notes; touch -t 203001010000 $D2/zq_run.sh"
N0='zq_dir=copy of zq_dir'
go "${PO[@]}" "$OLD" "$MARKS" "${F5[@]}" 'key kbChar l' "$W" 'run mk a'
rd m "$TMP/mk.a"
k 'Overwrite older' '[[ -z $E && $m == "1/1:zq_run.sh " ]] && tree "$N0 zq_notes=copy of zq_notes zq_other=other zq_run.sh=o zq_sub/"'
go "${PO[@]}" "$OLD" "$MARKS" "${F5[@]}" "$ESC" "$W" 'run mk a'
rd m "$TMP/mk.a"
k 'Esc in the question: nothing placed, no box, the marks stay' '[[ -z $E && $m == "3/3:zq_dir zq_notes zq_run.sh " ]] && tree "zq_notes=o zq_other=other zq_run.sh=o zq_sub/"'
go "${PO[@]}" "$OLD" "$MARKS" "${F5[@]}" 'key kbChar a' "$W" 'snap 1' 'key kbChar o' "$W" 'snap 2' 'key kbChar s' "$W" 'run mk a'
load 1; a=$TXT; load 2; rd m "$TMP/mk.a"
k 'Ask for each: one overwritten, one skipped' '[[ -z $E && $a == *zq_notes* && $TXT == *zq_run.sh* && $m == "1/1:zq_run.sh " ]] && tree "$N0 zq_notes=copy of zq_notes zq_other=other zq_run.sh=o zq_sub/"'

kt_test_section "075: Retry"
go "${PO[@]}" "run mkdir $D2/zq_notes" 'key kbIns' "$V" "$ENTER" "$W" 'snap 1' "run rmdir $D2/zq_notes; echo o > $D2/zq_notes" 'key kbAltR r' "$W" 'snap 2' 'key kbChar o' "$W" 'run mk a'
load 1; a=$TXT; load 2; rd m "$TMP/mk.a"
k 'from what was unpacked, not from the plugin again; and it asks' \
    '[[ $E == "Copied 1 zq_notes="*" retry;" && $a == *"Copied 0 of 1; 1 failed"* && $TXT == *"1 file exists in"* && $CALLS == *"|Get1 x zq_notes|"* && $CALLS != *Get*Get* && $m == "0/0:" ]] &&
        tree "zq_notes=copy of zq_notes zq_other=other zq_sub/"'
a=${E%%;*}
if [[ $a == *source* || $a == *kept* || $a == *moved* || $a == *Move* ]]; then a=bad; fi
k '... no word of a source or of a move' '[[ $a != bad ]]'
go "${PO[@]}" "run mkdir $D2/zq_notes" "$(gd "__tw[2]='bad crc'; for n in zq_dir zq_notes; do printf new > \"\$3/\$n\"; done; return 0")" "$MARKS" "${F5[@]}" "run rmdir $D2/zq_notes" 'key kbAltR r' "$W" "$ESC" 'run mk a'
rd m "$TMP/mk.a"
k '... what the plugin did not give is listed again, not tried' '[[ $E == "Copied 3 "*"zq_run.sh=bad crc| retry;Copied "*" zq_run.sh=bad crc|"*";" && $m == "1/1:zq_run.sh " ]] && tree "zq_dir=new zq_notes=new zq_other=other zq_sub/"'

kt_test_section "075: a cancel"
JB="if $JOB; then :; fi"
go "${PO[@]}" "run rm -f $FLAG; $HOLD" "$(gd ": > \"\$3/zq_notes\"; tst_job || { r=\$?; if [[ \$REPLY == '' ]]; then return 2; fi; kk._return \"\$REPLY\"; return 1; }")" "$V" "$ENTER" 'tick 30' "$ESC" "$W"
k "Esc in the plugin's job: nothing is left, no box of an error" '[[ -z $E ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" 'key kbF6' 'snap 1' "$ESC"
k 'F6 is still refused' '[[ $CALLS == *"Can1 moveout x|"* && $CALLS != *Get* && -n $Q ]] && tree "zq_other=other zq_sub/"'

kt_test_section "075: the target"
cat > "$TMP/ro" <<'RO'
chmod 555 "$D2"
if [[ -w $D2 ]]; then fv.fm._unNew() { return 1; }; fi
RO
go "${PO[@]}" 'run source $TMP/ro' "${F5[@]}" 'snap 1' "$ESC" "run chmod 755 $D2"
load 1; k 'it cannot be written: the box of an error, the plugin is not asked for the file' '[[ $E == "Copied 1 zq_notes=not copied: the target folder cannot be written|;" && $TXT == *"/a.zip/docs"* && $CALLS != *Get* ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" "$(gd "mv $D2 $FX/moved 2>/dev/null; return 0")" "${F5[@]}" "$ESC" "$W"
if [[ ! -d $FX/moved ]]; then kt_test_start 'it is moved meanwhile'; kt_test_pass 'SKIP: ENV a folder that is open cannot be moved here'
elif ! tjob.heldTells; then
    # (macOS: a hold is by the path, so kfm cannot tell its folder where it is now: it stays, and a box says where)
    a=$LEFT LEFT='' nl=$'\n' u="msg The copy's temporary folder could not be removed: "
    if [[ $Q == "$u"*/.kfm-un-*'|' ]]; then ONS=0; fi
    k 'it is moved meanwhile: told, nothing is written where it was; its own folder stays, and a box says so' \
        '[[ $E == "Copied 1 zq_notes=the target folder is no longer there|;" && $a == "$FX/moved/.kfm-un-"* && $a != *"$nl"* && $Q == "$u"*"/${a##*/}|" && ! -e $D2 && -f $FX/moved/zq_other && ! -e $FX/moved/zq_notes ]]'
else k 'it is moved meanwhile: told, nothing is written where it was, nothing left where it is' '[[ $E == "Copied 1 zq_notes=the target folder is no longer there|;" && -z $Q && ! -e $D2 && -f $FX/moved/zq_other && ! -e $FX/moved/zq_notes ]]'; fi

kt_test_section "075: another folder in the place of kfm's"
go "${PO[@]}" "$(gd "mv \"\${3%/new}\" $FX/away; mkdir \"\${3%/new}\"; echo mine > \"\${3%/new}/mine\"; printf %s \"\${3%/new}\" > $TMP/name; return 0")" "${F5[@]}" "$ESC" "$W" "$ESC" "$W"
rd u "$TMP/name"
kt_test_start 'it is not removed, and told'
if [[ $FM_RC == 0 && -n $u ]] && cont "$u/mine" mine && [[ $Q == *"The copy's temporary folder could not be removed: "* ]]; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] [$FM_ERR] u [$u] [$(ls -A "$u")] asked [$Q] E [$E]"; fi

kt_test_section "075: kfm killed"
{ go "${PO[@]}" "$(gd ": > \"\$3/half\"; ls -A $D2 > $TMP/seen; kill -9 \$BASHPID")" "${F5[@]}"; } 2>/dev/null   # (bash tells of the kill)
for (( i = 0; i < 100; i++ )); do LEFT=$(find "$FX" -name '.kfm-*'); if [[ -z $LEFT ]]; then break; fi; sleep 0.1; done
rd a "$TMP/seen"
kt_test_start 'its folder is gone soon'
if [[ $FM_RC != 0 && $a == *.kfm-un-* && -z $LEFT ]] && tree 'zq_other=other zq_sub/'; then kt_test_pass ok; else kt_test_fail "rc [$FM_RC] seen [$a] left [$LEFT] tree [$TREE]"; fi

kt_test_log "075_PluginCopyMore.sh completed"
