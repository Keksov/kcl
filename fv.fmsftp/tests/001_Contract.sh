#!/usr/bin/env bash
# 001_Contract.sh - fv.fmsftp as a unit, and its rows in kfm's registry: what loads it and when, its members and names;
# what it can, and that it says so of everything else.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
UNIT=${FMSFTP_FILE:-$FMS_KCL/fv.fmsftp/fv.fmsftp.sh}

kt_test_section "001: the unit and the registry"
is "the unit parses" "$(bash -n "$UNIT" 2>&1)" ''
is "the rows of the registry" "${__FV_FM_PLC[sftp]}|${__FV_FM_PLE[sftp]-none}|${__FV_FM_PLN[sftp]}" 'TFmSftp|none|~C~onnect to a server...'
fv.fm._cnWho; is "Ctrl+F asks it" "$REPLY" sftp
is "kfm's unit loads neither it nor tremote" "${__KK_UNITS[fv.fmsftp]-no} ${__KK_UNITS[tremote]-no} $(declare -F tremote._init TFmSftp.new)" "no no "
# (the unit by its name, also for a mutant's run)
if [[ -z ${FMSFTP_FILE-} ]]; then is "... by the name of the unit" "${__FV_FM_PLU[sftp]}" fv.fmsftp; fi
fn0=$(compgen -A function | LC_ALL=C sort)
s=0; fv.fm._plLoad sftp || s=$?
is "kfm loads it" "$s ${__KK_UNITS[tremote]+there}" "0 there"
own=''
for m in Open Has Read Enter Up Title Source Can Count Get Connect Close Test Remove MakeDir Rename Put Pack Lists Pick Job Why Ask AskSecret; do own+="$m:${TFmSftp_class_method_owner[$m]#TFm} "; done
is "the members that are its own" "$own" \
    'Open:Sftp Has:Sftp Read:Sftp Enter:Sftp Up:Sftp Title:Sftp Source:Plugin Can:Sftp Count:Sftp Get:Sftp Connect:Sftp Close:Sftp Test:Plugin Remove:Plugin MakeDir:Plugin Rename:Plugin Put:Plugin Pack:Plugin Lists:Plugin Pick:Plugin Job:Plugin Why:Plugin Ask:Plugin AskSecret:Plugin '
is "it derives from kfm's class" "$(kk.derivesFrom TFmSftp TFmPlugin && echo yes)" yes
out=$(LC_ALL=C comm -13 <(echo "$fn0") <(compgen -A function | LC_ALL=C sort) | grep -vE '^(fv\.fmsftp\._|TFmSftp|tremote|TRemote|tpath|T?Path|kproc|ktool|kt_|kk|__kk)' | tr '\n' ' ')
is "no function of another name" "$out" ''
out=$(compgen -v __FV_FS_ | tr '\n' ' ')
is "its global names" "$out" '__FV_FS_ARRAYS __FV_FS_ASC __FV_FS_CTL __FV_FS_LAST '

kt_test_section "001: what it can"
obj
out=''
for a in view copyout count; do c Can "$a" x; out+="$R "; done
is "looking, copying from there, counting" "$out" '0 0 0 '
out=''
for a in edit new mkdir delete rename moveout copyin movein test other; do c Can "$a" x; if [[ $R != '1 files at a server can only be looked at and copied from it yet' ]]; then out+="$a:$R "; fi; done
is "nothing else, with the reason" "$out" ''
c Can pack ''; is "it makes no file of Alt+F5" "${R%% *}" 1
c Source; is "it stands on no file" "$R" 0
fv.fm._plDo "$O.delete"
is "an object that was never opened leaves nothing" "$(compgen -v | grep fmplug)" ''
kt_test_log "001_Contract.sh completed"
