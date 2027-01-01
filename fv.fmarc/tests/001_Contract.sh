#!/usr/bin/env bash
# 001_Contract.sh - fv.fmarc as a unit, and its row in kfm's registry: the class and
# its members, what loads it and when, the endings of the table held against
# tarchive.kindOf.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
UNIT=${FMARC_FILE:-$FMA_KCL/fv.fmarc/fv.fmarc.sh}

kt_test_section "001: the unit and the registry"
is "the unit parses" "$(bash -n "$UNIT" 2>&1)" ''
is "the row of the registry" "${__FV_FM_PLC[arc]} ${__FV_FM_PLA} $(( ${#__FV_FM_PLE[arc]} > 0 ))" "TFmArchive arc 1"
is "kfm's unit loads neither it nor tarchive" "${__KK_UNITS[fv.fmarc]-no} ${__KK_UNITS[tarchive]-no} $(declare -F tarchive.kindOf TFmArchive.new)" "no no "
# (the unit by its name, also for a mutant's run)
if [[ -z ${FMARC_FILE-} ]]; then is "... by the name of the unit" "${__FV_FM_PLU[arc]}" fv.fmarc; fi
fn0=$(compgen -A function | LC_ALL=C sort) vr0=$(compgen -v | LC_ALL=C sort)
s=0; fv.fm._plLoad arc || s=$?
is "kfm loads it" "$s ${__KK_UNITS[tarchive]+there}" "0 there"
own=''
for m in Open Has Read Enter Up Title Source Can Count Close Lists Pick Job Why; do own+="$m:${TFmArchive_class_method_owner[$m]#TFm} "; done
is "the members that are its own" "$own" \
    'Open:Archive Has:Archive Read:Archive Enter:Archive Up:Archive Title:Archive Source:Archive Can:Archive Count:Archive Close:Archive Lists:Plugin Pick:Plugin Job:Plugin Why:Plugin '
is "it derives from kfm's class" "$(kk.derivesFrom TFmArchive TFmPlugin && echo yes)" yes
out=$(LC_ALL=C comm -13 <(echo "$fn0") <(compgen -A function | LC_ALL=C sort) | grep -vE '^(fv\.fmarc\._|TFmArchive|tarchive|T(Archive|Tar|SevenZip|Unzip)|ktool|kt_|kk|__kk)' | tr '\n' ' ')
is "no function of another name" "$out" ''
out=$(compgen -v __FV_FA_ | tr '\n' ' ')
is "its global names" "$out" '__FV_FA_CTL __FV_FA_D19 __FV_FA_DOC __FV_FA_STAT __FV_FA_WIN '

kt_test_section "001: the endings"
# (what kindOf knows a name by, out of its own text; and each one asked)
mapfile -t ends < <(declare -f tarchive._kind | grep -oE '\*\.[a-z0-9.]+' | tr -d '*' | LC_ALL=C sort -u)
out=$(printf '%s\n' ${__FV_FM_PLE[arc]} | LC_ALL=C sort -u)
is "those of the table are those of tarchive" "$out" "$(printf '%s\n' "${ends[@]}")"
ENDS=${__FV_FM_PLE[arc]}
arcs "$TMP/e" <<'ARCS'
f() { printf "$2"; zeros 300; } > "x$1"
for e in $ENDS; do
    case $e in
        .zip) f $e 'PK\003\004' ;; .7z) f $e '7z\274\257\047\034' ;; .rar) f $e 'Rar!\032\007\001' ;;
        *gz) f $e '\037\213\010' ;; *xz) f $e '\3757zXZ\000' ;; *zst) f $e '\050\265\057\375' ;; *bz*) f $e 'BZh91AY&SY' ;;
        *) th x 0 > "x$e" ;;
    esac
done
ARCS
out='' in1='' in0=''
for e in ${__FV_FM_PLE[arc]}; do
    REPLY=''
    tarchive.kindOf "$TMP/e/x$e"
    if [[ $REPLY != name ]]; then out+="$e:$REPLY "; fi
    for n in "x$e" "X${e^^}" "$e"; do
        REPLY=''; fv.fm._plOf "$n" 1; if [[ $REPLY != arc ]]; then in1+="$n "; fi
    done
done
is "each is one by its name for kindOf" "$out" ''
is "Enter: each, in capitals, and a name that is nothing else" "$in1" ''
for n in x.docx x.jar x.gz x.zip.txt zip xzip x.tarx x.zip. 'x.zip ' $'x.zip\n' x.tar.lz x.Zıp ''; do
    REPLY=''; if fv.fm._plOf "$n" 1; then in0+="$n "; fi
done
is "... no other name" "$in0" ''
REPLY=''; fv.fm._plOf x.docx 0; r=$REPLY
__FV_FM_PLA=''; s=0; fv.fm._plOf x.docx 0 || s=$?; __FV_FM_PLA=arc
is "Ctrl+PgDn: any name; none when no plugin looks at contents" "$r $s" "arc 1"
# (the caller's own locale: Turkish letters, say; and one that cannot be changed)
r=$( readonly LC_ALL; REPLY=''; fv.fm._plOf A.TGZ 1; echo "$REPLY" 2>&1 )
is "a readonly LC_ALL" "$r" arc
kt_test_log "001_Contract.sh completed"
