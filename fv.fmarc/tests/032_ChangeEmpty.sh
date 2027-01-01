#!/usr/bin/env bash
# 032_ChangeEmpty.sh - Remove of all that is in an archive, and MakeDir in the empty one; what is refused for what the
# archive is: one part of several, a document, a rar, no 7-Zip; viewing and copying out are not.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
mka tar zip 7z
for K in "${KINDS[@]}"; do
    kt_test_section "032: $K"
    at_ "$A/x.$K"
    rm_ '$(echo x)' '%41x' 'a b' docs keep; r=$R; ents; r+="|$R"; md_ one; r+="|$R"; ents
    r+="|$R"; rd "$P" fresh; is "$K: all of it, then a folder; \`fresh\` says the same" "$r|$R" "0 +3|0 |0 +4|0 one|0 one"
done

kt_test_section "032: what cannot be changed"
B=$TMP/b; mkdir "$B"
arcs "$B" <<'ARCS'
zinit; ze a d=1; zend > a.docx; cp a.docx a.zip; cp a.docx v.zip; cp a.docx v.z01; cp a.docx w.zip.001
ARCS
if ! tarchive.can zip delete; then skip "zips" "$RESULT"; else
    DOC='1 it is a document or a program, not only an archive' PART='1 it is one part of several'
    can2() { opn "$B/$1"; c Can delete "$P"; r=$R; c Can mkdir "$P"; r+="|$R"; c Can view "$P"; r+="|$R"; c Can copyout "$P"; r+="|$R"; }
    can2 a.zip; is "a zip" "$r" "0|0|0|0"
    can2 a.docx; is "a document" "$r" "$DOC|$DOC|0|0"
    can2 v.zip; is "the last part of a zip" "$r" "$PART|$PART|0|0"
    can2 w.zip.001; is "a part by its number" "$r" "$PART|$PART|0|0"
    # (a link with the name of an archive to a file without one)
    if lns a.docx "$B/l.zip"; then at_ "$B/l.zip"; keep_ "$B/a.docx"; rm_ a; kept "a link to a document" "$DOC"; fi
fi
if ! tarchive.can zip list; then skip "a rar" "$RESULT"; else
opn "$B/a.zip"
t_can_rar() { local -n __fa_o=__FV_FA_O_$O; __fa_o[kind]=rar; }
t_can_rar
c Can delete "$P"; r=$R; c Can mkdir "$P"; t_re='^1 .*(rar|7-zip).*\|1 .*(rar|7-zip)'
kt_test_start "a rar: a reason"
if [[ ${r,,}\|${R,,} =~ $t_re ]]; then kt_test_pass ok; else kt_test_fail "a rar: [$r|$R]"; fi
fi
kt_test_log "032_ChangeEmpty.sh completed"
