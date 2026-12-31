#!/usr/bin/env bash
# AddMore - addJob: global headers of pax, which would hold for new entries too;
# links; each compression, and unpacked again.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init AddMore "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "adding to a tar"; then
cd "$TMP" || exit 1
umask 022
added

kt_test_section "026: global headers of pax hold for what comes behind"
TYPE=g px comment=0123456789abcdef0123456789abcdef01234567 > p.g
ok "the comment of git archive" "g z" "g z" 1 '' f
TYPE=g px comment=a comment=b > p.g2; ok "two in one, behind an entry" "z g2 d" "z g2 d" 1 d f
for k in mtime=5 path=evil linkpath=evil uid=7 size=3 GNU.sparse.name=evil commentx=1 Comment=1; do
    { TYPE=g px comment=a "$k"; } > p.gx; { cat p.z p.gx; if [[ $k == size=* ]]; then f3 a; fi; tend; } > t.tar; call list t.tar A; add 1 '' f
    is "$k: refused" "$R" "2 tar: a global header in it would hold for new entries too: $k"
done
TYPE=g px mtime=5 > p.gx; ok "one of an entry only" "x z" "x z" 1 '' f
{ cat p.gx p.z; tend; } > t.tar; call list t.tar A; sel z; rm -f "$O"; goes deleteJob t.tar A S "$L" "$O"; is "deleteJob takes them all" "$R" 0

kt_test_section "026: links"
mkdir 3 3/d; echo 1 > 3/d/one; if ln 3/d/one 3/d/two 2>/dev/null; then
    ok "hard links among what is new" "z e" "z e" 3 e d
    x=''; for i in "${!B_name[@]}"; do if [[ ${B_flag[i]} == h ]]; then x+="${B_link[i]} ${B_size[i]}"; fi; done
    # (the first is the one that the folder gives first)
    kt_test_start "... lead to the first of them, in the new folder"
    if [[ $x == e/d/@(one|two)" 2" ]]; then kt_test_pass "$x"; else kt_test_fail "[$x]"; fi
fi
if links "links"; then
    export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native
    ln -s d/one 3/ln; mkdir 5; echo 5 > 5/f; ln -s ../../5/f 3/d/out
    ok "links are packed as links" "z e" "z e" 3 e d ln
    x=''; for i in "${!B_name[@]}"; do if [[ ${B_kind[i]} == l ]]; then x+="${B_name[i]} ${B_link[i]} "; fi; done
    is "... and lead where they did" "$x" "e/ln d/one e/d/out ../../5/f "
    mkdir 4; ln -s ../3/d 4/d; ok "a link for a folder" "z d din" "z" 4 '' d
    { cat p.z; hd d 2 0 e; f3 d/x; tend; } > t.tar; call list t.tar A; STAY=(z); add 1 '' d; is "a folder for a link" "$R" "0 0 0 6"
fi

kt_test_section "026: each compression"
for k in "tar" "tar.gz gzip" "tar.bz2 bzip2" "tar.xz xz" "tar.zst zstd"; do
    p=${k#* } k=${k% *} f=$TMP/out/c.$k
    old z big d din
    if [[ $p == tar ]]; then cp t.tar c.tar
    elif ! type -P "$p" >/dev/null; then skip "$k" "no $p here"; continue
    else "$p" -c < t.tar > "c.$k"; fi
    N=(d f); man M "$TMP/1/d" "$TMP/1/f"
    goes addJob "c.$k" A "$TMP/1" N '' M "$L" "$f"; r="$R $ASKED $(<told.err)"; whole "$f" A '' M ''
    is "$k: the command, testJob, verify" "$r $R" "0 2  0 0 ${#B_name[@]}"
    if [[ $p == tar ]]; then cp "$f" one.tar; else "$p" -dc < "$f" | cmp - one.tar; is "... the same tar in it" "$?" 0; fi
    room; unpack "$f"; x=$R
    for i in d/in d/s/new/a f; do cmp "1/$i" "$IN/$i" || x+=" $i"; done
    is "... unpacked" "$x" "0 whole whole whole whole"
done
fi
kt_test_log "026_AddMore.sh completed"
