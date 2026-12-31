#!/usr/bin/env bash
# 020_Get.sh - the member Get: entries unpacked into a folder of kfm's, with their
# reasons; what is left out and told. Without a screen, on zips and a 7z. Tars: 021_GetTar.sh; what is
# damaged, changed or cancelled: 022_GetFault.sh; F3: 023_View.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
arcs "$TMP/a" <<'ARCS'
zinit; ze docs/ os=3 mode=40755; ze docs/a d=1; ze docs/img/x d=abc; ze docs/b os=3 mode=100644 d=12; ze f.txt d=hello; ze only/deep/f d=77; ze run.sh os=3 mode=100755 d=22; zend > a.zip
zinit; ze a fl=1 d=1234567890123; ze d/s fl=1 d=1234567890123; ze d/t d=1; ze ../up d=1; ze /etc/x d=1; ze only/s fl=1 d=1234567890123; ze ok d=1; ze z/../../q d=1; ze z/k d=1; zend > out.zip
zinit; for i in {1..7}; do ze "d/e$i" fl=1 d=1234567890123; done; ze d/ok d=1; zend > many.zip
ARCS
A=$TMP/a

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "020: a zip"
opn "$A/a.zip"; rd "$P"; P0=$P
g "$P0" f.txt; is "a file" "$R" "0 / f.txt=hello / "
g "$P0" docs run.sh; is "a folder with all below it, and a file" "$R" "0 / docs/ docs/a=1 docs/b=12 docs/img/ docs/img/x=abc run.sh=22 / "
g "$P0" only; is "folders without an entry of their own" "$R" "0 / only/ only/deep/ only/deep/f=77 / "
g "$P0"; is "all" "$R" "0 / docs/ docs/a=1 docs/b=12 docs/img/ docs/img/x=abc f.txt=hello only/ only/deep/ only/deep/f=77 run.sh=22 / "
g "$P0" f.txt f.txt; is "one twice: once" "$R" "0 / f.txt=hello / "
rd "${P0}docs"
g "${P0}docs" b; is "below the top: under its own name, without the folder" "$R" "0 / b=12 / "
g "${P0}docs" img a; is "... several" "$R" "0 / a=1 img/ img/x=abc / "
g "${P0}docs"; is "... all of the place" "$R" "0 / a=1 b=12 img/ img/x=abc / "
g "$P0" docs; is "a place that is not the one shown" "$R" "$CR / / "
r=''; for n in none '' img/x ..; do g "${P0}docs" a "$n"; r+="$R|"; done
is "a name that is no row: nothing at all" "$r" "$CR / / |$CR / / |$CR / / |$CR / / |"
g "$A/out.zip//"; is "a place of another archive" "$R" "1 this is no place in the archive / / "
rd "$P0"; tjob.new; g "$P0" f.txt; tjob.end; is "another job is open" "$R" "1 another job is open / /  A JOB"

kt_test_section "020: what is left out"
opn "$A/out.zip"; rd "$P"
g "$P" a; is "an encrypted file" "$R" "0 / / 0:encrypted|"
g "$P" ok a; is "... beside another one" "$R" "0 / ok=1 / 1:encrypted|"
g "$P" d; is "... in a folder" "$R" "0 / d/ d/t=1 / 0:without 1 entry: s (encrypted)|"
g "$P" only; is "a folder with nothing else in it" "$R" "0 / / 0:nothing of it can be unpacked: without 1 entry: s (encrypted)|"
g "$P" z; is "an unsafe name below a folder" "$R" "0 / z/ z/k=1 / 0:without 1 entry: ../../q (an unsafe name)|"
g "$P"; is "all: also what no panel shows is told, behind the rows" "$R" \
    "0 / d/ d/t=1 ok=1 z/ z/k=1 / 0:encrypted|1:without 1 entry: s (encrypted)|3:nothing of it can be unpacked: without 1 entry: s (encrypted)|4:without 1 entry: ../../q (an unsafe name)|5:without 2 entries: ../up (an unsafe name), /etc/x (an unsafe name)|"
is "... nothing was written elsewhere" "$(find "$TMP" -name up -o -name q -o -name etc)" ''
opn "$A/many.zip"; rd "$P"; g "$P" d; is "seven: five names" "$R" \
    "0 / d/ d/ok=1 / 0:without 7 entries: e1 (encrypted), e2 (encrypted), e3 (encrypted), e4 (encrypted), e5 (encrypted), ...|"

kt_test_section "020: 7z"
obj; if tarchive.can 7z extract; then
    mkdir -p "$TMP/s/d/e"; echo a > "$TMP/s/a"; echo f > "$TMP/s/d/f"; echo ff > "$TMP/s/d/e/x y"
    ( cd "$TMP/s" && "${__TAR_7Z[path]}" a ../a/own.7z a d ) >/dev/null 2>&1 < /dev/null
    opn "$A/own.7z"; rd "$P"; g "$P"; r=$R; rd "${P}d"; g "${P}d" e; is "all; a folder below the top" "$r|$R" "0 / a=a d/ d/e/ d/e/x y=ff d/f=f / |0 / e/ e/x y=ff / "
else skip "a 7z" "$RESULT"; fi
c Close; left "$O"; is "nothing is left" "$R" ''
fi
kt_test_log "020_Get.sh completed"
