#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tremote.get.sh}../../kbool.sh" || return
kk.unit tremote.get || return $__kk_unit_rc
kk.uses ktool || return

# A part of tremote, loaded by tremote.sh: `kk.uses tremote`, never this unit alone. In it: files from there into an empty folder here.
#
# All of it is one tool (__TRM_GET, a bash of its own) in one batch of the caller's job; this shell writes two files for it (_getJob) and
# reads its verdict (_getRead). What it does, in turns as all else on the connection:
#
#   the list      `find` and `stat` there, of all that is wanted and all below it: kind, size, time, file number, name. It is looked at
#                 (__TRM_AWK, J 1): names that lead out, names that were not asked for, a name twice, no folder above it: the
#                 server lies, and nothing is fetched
#   the portions  400 names or 256 MB each, a file of 32 MB or more alone. For each: `tar` there into `tar` here, or `cat` for one file, into
#                 a new folder of its own; then its part of the list once more. Only then what was wanted of it is moved into the folder x
#                 of the staging folder (bring). So after a break the portions before it are known to be whole, and come
#   the verdict   x is listed by the same text that lists there; the three lists are compared (__TRM_AWK, J 2). What is not as it was listed
#                 is removed from x and told; the rest is moved into the caller's folder
#
# A question is `sh -c TEXT sh NUMBER FUNC ARGS`, a line for the sh there: a shell of its own, that does not read its script from the
# connection (F30). FUNC writes into a pipe; kfm_turns cuts that into pieces (F23), each first a file of a private folder there. A piece is an
# answer like any other, `KFM NUMBER.I 7 LENGTH`, its last bytes LF and `NUMBER.I`; the last one has the status 0, or why there
# is nothing, and the command's own words. The tool puts a piece into a file of 4 MB, made before the first one (so a full disk does not
# take its place), and **only when its number, its length and its end mark are right** it goes on into tar or the file. Then it says `more N`, N
# the size of the next one in 64 KB, or `stop`: nobody here takes the rest, a full disk; the connection stays.
#
# Who ends what. The piece is made by a child while the shell there waits in `read` for the client's line (F24): at the end of the
# connection, an Esc or a break, it ends its process group, `tar` or `find` too, and its private folder goes by a trap. Here an Esc ends the
# job: the tool and its tar with it, the staging folder by tjob. The object is busy then, so the next question says away.
#
# What fails. GNU tar puts zeros for what it cannot read, as many as the file is long, and ends with 2; that of the BSDs ends there, and names nobody;
# busybox's too. So the status of FUNC comes with the last piece (9: it was not 0), and the words, 60000 bytes of them. Words that name an entry are believed;
# when one names nobody that is known, when they are cut off or there are none, no file of the portion is taken for whole (ill), but 200 of them in one Get are
# fetched again, each by `cat` (twice). The same for a find (a folder that it cannot list) and for the tar here (a file that it cannot close).
# What grows or never ends: no more is taken than was listed (pull MOST), then `stop`. And a file of notes that lost its end on a full disk: those of
# __TRM_AWK end with a line `/`, without it nothing is brought (here).
#
# A hostile tar: GNU tar gets the list of all names, written out, and brings no other; it makes no link that leads out before the end, and
# none of what it is told leads out of x. That of the BSDs has no such list (its names are patterns); it refuses `..` and the way through a link, and
# what the list does not have is removed. Both mind the links of their own tar, not those that are on the disk already; so each portion, a file by
# `cat` too, comes into an empty folder, where no link of an earlier one stands in its way, and a name that is taken in x is never followed
# nor replaced. (On a disk that does not tell `A` from `a` an honest list has a link A to somewhere, and a file a.)
#
# In the files a name is a line: `\` LF CR in it are `\\` `\n` `\r` (_enc; printf's %b undoes it).

# ---- the other end ----------------------------------------------------------
# Behind __TRM_SH, in a shell of its own.
#   kfm_give NUMBER FUNC ARGS   see above. STATUS 1 2 4 as kfm_cd, 3 no stat or find, 5 no tar, 8 no room for a private folder or a piece,
#                               9 FUNC has failed, or its status is not known; a word `?`: it does not say at what; `+`: a file that may not be read, named
#   kfm_tree PATH [NAME...]     groups `B N`, N rows `RAW-MODE PERMISSIONS SIZE SECONDS FILE-NUMBER` (`- - - - -`: gone), N names, `=./NAME`, `!./NAME` one
#                               that may not be read; `#` and `?` the same in hex, where LF, CR or `\` is in it. Then `E STATUS`, that of find
#   here PATH   that list of a folder here;   rows PATH NAME...   only these rows
# (`dd` with obs: writes of any size become blocks, or a piece would be 64 of somebody's short lines. No `a=1 b=$a` in one line: the sh of FreeBSD sets
# them only when all are expanded; and it takes a `-f` right behind the text of `-c` for an option of its own. And no piece goes out by `cat` or `head` alone: those of the uutils, on Linux, put no copy into the pipe but the
# file's own pages, and who reads them late reads what has been written there since. What goes through a `dd` is a copy)
IFS= read -r -d '' __TRM_SH_GET <<'REMOTE' || :
unset TAR_OPTIONS TAR_READER_OPTIONS TAR_WRITER_OPTIONS; COPYFILE_DISABLE=1; export COPYFILE_DISABLE
if [ "$kfm_a" = -c ]; then kfm_i="%f %a %s %Y %i"; else kfm_i="%Xp %Mp%03Lp %z %m %i"; fi
kfm_t='unset s x c; a=$1; f=$2; shift 2; echo "B $#"
if s=$(stat "$a" "$f" -- "$@"); then printf "%s\n" "$s"; else for x do stat "$a" "$f" -- "$x" || echo "- - - - -"; done; fi
n="
"
r=$(printf "\015")
for x do
    c="="; [ -L "$x" ] || { [ -r "$x" ] && { [ ! -d "$x" ] || [ -x "$x" ]; }; } || c="!"
    case $x in *"$n"*|*"$r"*|*\\*) if [ $c = "=" ]; then c="#"; else c="?"; fi; x=$(printf %s "$x" | od -An -v -tx1 | tr -d " \n") ;; esac
    printf "%s\n" "$c$x"
done'
kfm_tree() {
    kfm_cd "$1" || return 0
    shift
    if [ -z "$kfm_a" ] || ! command -v find >/dev/null; then kfm_out 3 ""; return; fi
    if [ $# = 0 ]; then
        if [ ! -r . ]; then kfm_out 2 ""; return; fi
        find . ! -name . -exec sh -c "$kfm_t" sh "$kfm_a" "$kfm_i" {} +
    else
        for f do shift; set -- "$@" "./$f"; done
        find "$@" -exec sh -c "$kfm_t" sh "$kfm_a" "$kfm_i" {} +
    fi
    e=$?
    if [ $e != 0 ]; then if [ $e -gt 128 ] || ! grep "^find: " "$d/e" >/dev/null; then echo "?" >&2; fi; fi
    echo "E $e"
}
kfm_rows() { cd "$1" || return; shift; sh -c "$kfm_t" sh "$kfm_a" "$kfm_i" "$@"; echo E 0; }
kfm_tar() {
    kfm_cd "$1" || return 0
    shift
    if ! command -v tar >/dev/null; then kfm_out 5 ""; return; fi
    for f do shift; set -- "$@" "./$f"; done
    case $(tar --version 2>&1) in
        *GNU*) tar -cf - --format=gnu --no-unquote -- "$@" ;;
        # (its own way down ends at the first folder that may not be read: all behind that would be missing)
        *bsdtar*|*libarchive*) find "$@" -exec sh -c 'for x do if [ -L "$x" ] || [ -d "$x" ] || { [ -f "$x" ] && [ -r "$x" ]; }; then printf "%s\0" "$x"; fi; done' sh {} + |
            tar -cf - --format=gnutar -n --null -T - ;;
        *) tar -cf - -- "$@" ;;
    esac
}
kfm_cat() { kfm_cd "$1" || return 0; if [ -f "./$2" ]; then cat "./$2"; fi; }
kfm_piece() {
    s=; if dd bs=65536 count="$k" >"$d/p"; then s=$(wc -c <"$d/p"); fi
    case $s in *[0-9]*) s=$(($s)) ;; *) kfm_out 8 "$d"; return 1 ;; esac
    if [ "$s" = 0 ]; then
        s=$(cat "$d/s"); case $s in [0-9]) ;; *) s=9 ;; esac
        kfm_out "$s" "$(sed -e "s/^[^ ]*tar: .*: Cannot open: Permission denied\$/+/" -e "s/^tar: can.t open .*: Permission denied\$/+/" "$d/e" | head -c 60000)"; return 1
    fi
    { printf "KFM %s 7 %s\n" "$kfm_n" "$((s+1+${#kfm_n}))"; dd bs=65536 <"$d/p"; printf "\n%s" "$kfm_n"; } >&4
}
kfm_turns() {
    exec 5<&0; i=0 k=8
    while :; do
        i=$((i+1)); kfm_n=$kfm_q.$i
        kfm_piece <&5 & c=$!
        read -r l <&3 || l=
        case $l in
            more|"more "*) ;;
            stop) exit ;;
            *) trap "" TERM; { [ "$PPID" -gt 1 ] && kill -TERM "-$PPID"; } || kill "$c"; exit ;;
        esac
        wait "$c" || exit
        k=${l#more}; k=${k# }
        case $k in ""|0*|*[!0123456789]*|???*) k=8 ;; esac
    done
}
kfm_give() {
    kfm_q=$1 kfm_n=$1.1 i=0; shift
    while i=$((i+1)); d=${TMPDIR:-/tmp}/kfm-$$-$i; ! ( umask 77; mkdir "$d" ); do
        if [ $i -ge 9 ]; then kfm_out 8 "${TMPDIR:-/tmp}"; read -r l; exit; fi
    done
    trap 'trap "" HUP INT TERM PIPE; rm -rf "$d"' EXIT; trap 'exit 1' HUP INT TERM PIPE
    exec 3<&0
    (
        o=; kfm_out() { o=1; echo "$1" >"$d/s"; }
        "$@"; c=$?
        if [ -z "$o" ]; then
            if [ $c -gt 128 ]; then echo "?" >&2; fi
            if [ $c != 0 ]; then c=9; fi
            echo $c >"$d/s"
        fi
    ) </dev/null 2>"$d/e" 3<&- 4>&- | dd ibs=65536 obs=65536 3<&- 4>&- | kfm_turns
}
case $1 in here) kfm_tree "$2" ;; rows) shift; kfm_rows "$@" ;; *) kfm_give "$@" ;; esac
REMOTE

# ---- this end ---------------------------------------------------------------
# The lists read, and looked at. Files: F 0 the names asked for; 1 the list; 2 the list once more; 3 what is here; 4 rows of what is missing here but
# found under its name; 5 the words of what has failed here; 6 `N NAME`: this entry's portion N came, and its list after it; 7 the words of the first list's
# find; 8 the words of the tars that have failed (ill); 9 a file m.N; 10 the files that were fetched again. T their folder, WIN, MAX, TAR (1: there
# is one here), PN PB PO PS: __TRM_PART.
#   J 1  out: `BAD`, `MANY` or `OK BYTES`. Files: g a line a portion, `c SIZE PERMISSIONS SECONDS` (a file by cat) or `t BYTES ENTRIES MOST`; q.N the
#        entries of portion N, m.N all of it; no the entries that are not asked for: name, LF, why; top all entries
#   J 2  out: lines `+NAME` whole, `?NAME` a folder with a fault, `-NAME` not whole, for the last two the reason in a line more; rm what goes from x;
#   J 3  out: what is missing here
#   J 4  out: the files of the portion m.N, `SIZE PERMISSIONS SECONDS NAME`, when it is not known which of them are whole
# (each of these files, and the output of J 2 to 4, has a line `/` at its end)
# (file numbers are compared as texts: they may have 20 digits. In a `/regex/` no `\` between `[ ]`: that of busybox takes it for one of the characters)
IFS= read -r -d '' __TRM_AWK <<'AWK' || :
function bad() { if (!stop) { stop = 1; print "BAD" }; exit }
function unfit(p) { return WIN && index(p, "\\\\") }
function differ(a, b, d) { a -= b; return a > d || a < -d }
function one(r, l,    c, p, q, j, t, d, n, f, k) {
    c = substr(l, 1, 1); p = substr(l, 4); q = "/" p "/"
    if ((c != "=" && c != "!") || substr(l, 2, 2) != "./" || q ~ /\/\// || q ~ /\/\.\// || q ~ /\/\.\.\//) bad()
    j = index(p, "/"); t = j ? substr(p, 1, j - 1) : p
    if (((F, p) in K) || ((F, p) in G)) bad()
    if (F < 3) {
        if (asked && !(t in A)) bad()
        if (j) {
            d = p; sub("/[^/]*$", "", d)
            if ((F, d) in G) { G[F, p] = 1; return }
            if (!((F, d) in K) || K[F, d] != "d") bad()
        }
    }
    if (r == "- - - - -") { G[F, p] = 1; if (F == 1 && j) { V[++nv] = p; Q[p] = t }; return }
    n = split(r, f, " ")
    if (n != 5 || length(f[1]) != 4 || f[1] !~ /^[0-9a-fA-F]+$/ || f[2] !~ /^[0-7]+$/ || length(f[2]) > 5 || f[3] !~ /^[0-9]+$/ || length(f[3]) > 18 \
        || f[4] !~ /^-?[0-9]+$/ || length(f[4]) > 18 || f[5] !~ /^[0-9]+$/ || length(f[5]) > 20) bad()
    k = tolower(substr(f[1], 1, 1)); k = k == "4" ? "d" : k == "8" ? "f" : k == "a" ? "l" : "o"
    K[F, p] = k; S[F, p] = f[3] + 0; M[F, p] = f[4]; I[F, p] = f[5] ""
    if (F == 1) {
        if (no >= MAX) { stop = 1; print "MANY"; exit }
        O[++no] = p; Q[p] = t; P[p] = f[2]
        if (c == "!") U[p] = 1
        if (k == "f") by[t] += f[3]
        cn[t]++
        # (in a tar: its head, its name and where it leads, each a block and more when they are long, and what fills up the last one)
        hd[t] += 3100 + length(p) + (k == "l" ? f[3] : 0)
    } else if (F == 2) { if (!((1, p) in K) && !((1, p) in G)) { N[++nn] = p; Q[p] = t } }
    else if (F == 3) { H[++nh] = p; W[f[5]] = p; if (c == "!" && k == "d") shut[p] = 1 }
}
# The words of a find or tar. about(): X = the entries that are named in w, TAIL what it says of them; none: the folder that it would be in; rc 0:
# nothing that is known
function known(p) { return ((1, p) in K) || ((1, p) in G) || (p in A) }
function about(w,    i, n, c, p, q) {
    split("", X); TAIL = w
    if (!(i = index(w, "./"))) return 0
    w = substr(w, i + 2) ":"; q = ""; n = 0
    for (i = 1; i <= length(w); i++) {
        c = substr(w, i, 1)
        if (c != ":" && c != "'") continue
        p = substr(w, 1, i - 1)
        if (q == "") q = p
        if (known(p)) { X[p] = 1; n++; TAIL = substr(w, i + 1) }
    }
    while (!n && q ~ /\//) { sub("/[^/]*$", "", q); if (known(q)) { X[q] = 1; n = 1 } }
    sub(/:$/, "", TAIL); sub(/^[ :]+/, "", TAIL)
    return n
}
function unsure(g, w) { if (!(g in all)) all[g] = w }
BEGIN { T = ENVIRON["T"] }
F == 0 { A[$0] = 1; asked = 1; AO[++na] = $0; next }
F == 5 { if (nw < 2000) word[++nw] = $0; if (tolower($0) ~ /no space left on device|not enough space|disk full|quota/) full = 1; next }
F == 6 { g = $1; state[substr($0, length(g) + 2)] = g; next }
F == 7 {
    if (!rc[1]) next
    lw = 1
    if (!about($0)) vague = 1
    else for (p in X) if (((1, p) in K) && K[1, p] == "d" && !U[p] && !(p in blind)) blind[p] = TAIL
    next
}
F == 8 {
    g = $1; w = substr($0, length(g) + 2); here = sub(/^-/, "", g); ill[g] = 1
    if (w ~ /^[^ ]+: (Exiting with failure status due to previous errors|[Ee]rror exit delayed from previous errors\.?)$/) next
    said[g] = 1
    # (of the one here only what it could not write: what it has not made at all is missing, and a disk may know no permissions)
    if (w == "+" || (here && w != "?" && w !~ /an(no|')t (write|close)|rote only|rite (error|failed)/)) next
    if (w == ">") unsure(g, "more came than was listed")
    else if (!about(w)) unsure(g, w == "?" ? "" : w)
    else for (p in X) if (((1, p) in K) && K[1, p] == "f" && !(p in hurt)) hurt[p] = TAIL
    next
}
F == 9 { if (K[1, $0] == "f") part[++np] = $0; next }
F == 10 { again[$0] = 1; next }
phase == 0 {
    if (NF != 2 || $2 !~ /^[0-9]+$/ || length($2) > 7) bad()
    if ($1 == "E") { ends[F]++; if ($2 + 0) rc[F] = 1 }
    else if ($1 == "B") { c = $2 + 0; i = 0; if (c) phase = 1 }
    else bad()
    next
}
phase == 1 { row[++i] = $0; if (i == c) { phase = 2; i = 0 }; next }
{ one(row[++i], $0); if (i == c) phase = 0 }

# ---- J 1
function close1() {
    if (!names) return
    if (names == 1 && kind == "f") printf "c %.0f %s %s\n", S[1, last], P[last], M[1, last] > (T "/g")
    else printf "t %.0f %d %.0f\n", bytes, files, bytes + heads + PS > (T "/g")
    print "/" > (T "/q." g); print "/" > (T "/m." g)
    close(T "/q." g); close(T "/m." g)
    names = bytes = files = heads = own = 0
}
function why(t) {
    if (K[1, t] == "o") return "neither a file, a folder nor a link"
    if (U[t]) return "no right to read it"
    if (unfit(t)) return "this system can have no backslash in a name"
    if (!TAR && K[1, t] != "f") return "TAR"
    return ""
}
function portions(    i, p, t, w, k, tot, big) {
    for (i = 1; i <= no; i++) {
        p = O[i]; k = K[1, p]
        if (Q[p] == p) {
            t = p; print t > (T "/top")
            w = why(t)
            if (w != "") { print t "\n" w > (T "/no"); continue }
            big = k == "f" && (S[1, t] >= PO || !TAR)
            if (own || big || names >= PN || bytes + by[t] > PB) close1()
            if (!names) g++
            names++; bytes += by[t]; files += cn[t]; heads += hd[t]; tot += by[t]; own = big; kind = k; last = t
            print t > (T "/q." g)
        } else if (Q[p] != t) bad()
        if (w == "" && k != "o" && !(k == "f" && U[p]) && !unfit(p)) print p > (T "/m." g)
    }
    close1()
    for (i = 1; i <= na; i++) if (!((1, AO[i]) in K) && !(AO[i] in seen)) {
        seen[AO[i]] = 1
        print AO[i] "\n" (((1, AO[i]) in G) ? "it is not there any more" : "it is not there") > (T "/no")
    }
    print "/" > (T "/g"); print "/" > (T "/top"); print "/" > (T "/no")
    if (!stop) printf "OK %.0f\n", tot
}

# ---- J 2
function shown(p) { gsub("[\001-\037\177]", "?", p); return p }
function cause(p,    i, j, x) {
    if (full) return "the disk is full here"
    for (i = 1; i <= nw; i++) if (j = index(word[i], "./" p ": ")) {
        x = shown(substr(word[i], j + length(p) + 4))
        if (x !~ /Not found in archive/) return substr(x, 1, 200)
    }
    return ""
}
function fault(p, c, x,    t) {
    if (p in B) return
    B[p] = c; t = Q[p]
    if (++cnt[t, c] <= 3) ex[t, c] = ex[t, c] ", " (p == t ? "the folder itself" : shown(substr(p, length(t) + 2)))
    if (x != "" && why1[t] == "") why1[t] = x
    fl[t] = 1
}
function gone(p) { if (((3, p) in K) && !(p in R)) { R[p] = 1; print p > (T "/rm") } }
function say(t, c, s1, s2) {
    if (!((t, c) in cnt)) return ""
    if (K[1, t] != "d") return "; " s1
    return "; " cnt[t, c] " " s2 ": " substr(ex[t, c], 3) (cnt[t, c] > 3 ? ", ..." : "")
}
function verdict(    i, p, q, t, k, h, x, a, b) {
    for (i = 1; i <= no; i++) {
        p = O[i]; t = Q[p]; k = K[1, p]
        if (state[t] == "") continue
        a = 1 SUBSEP p; b = 2 SUBSEP p; h = 3 SUBSEP p
        if (!(h in K) && ((4, p) in K) && (I[4, p] in W)) {
            # (one file of two names here: both wanted, so neither is known to be right; else only its spelling is another)
            q = W[I[4, p]]
            if ((1, q) in K) {
                fault(p, "alias"); delete B[q]; fault(q, "alias")
                gone(q)
                continue
            }
            h = 3 SUBSEP q; spelt[q] = 1
        }
        if (k == "o") fault(p, "other")
        else if (U[p]) fault(p, "denied")
        else if (unfit(p)) fault(p, "name")
        else if (!(b in K)) fault(p, "gone")
        else if (K[b] != k || I[b] != I[a] || (k != "d" && (S[b] != S[a] || M[b] != M[a]))) fault(p, "changed")
        else if (p in blind) fault(p, "blind", blind[p])
        else if (k == "f" && (p in hurt) && !(p in again)) fault(p, "hurt", substr(shown(hurt[p]), 1, 200))
        else if (!(h in K)) fault(p, "missing", cause(p))
        else if (K[h] != k) fault(p, "kind", cause(p))
        else if (k == "f" && S[h] != S[a]) fault(p, "size", cause(p))
        # (a disk may count in steps of two seconds, or not go back as far)
        else if (k == "f" && M[a] + 0 > 315532800 && M[a] + 0 < 2147483647 && differ(M[h], M[a], 2)) fault(p, "time")
        else if (k == "f" && (state[t] in all) && !(p in again)) fault(p, "doubt", substr(shown(all[state[t]]), 1, 200))
        else if ((p in shut) && k == "d") fault(p, "shut")
        if ((p in B) && (k != "d" || K[3, p] != "d")) gone(p)
    }
    for (i = 1; i <= nv; i++) if (state[Q[V[i]]] != "") fault(V[i], "gone")
    for (i = 1; i <= nn; i++) if (state[Q[N[i]]] != "") fault(N[i], "new")
    for (i = 1; i <= nh; i++) if (!((1, H[i]) in K) && !(H[i] in spelt)) gone(H[i])
    for (i = 1; i <= no; i++) {
        t = O[i]
        if (Q[t] != t || state[t] == "") continue
        x = say(t, "denied", "", "that may not be read") say(t, "gone", "it vanished while it was read", "vanished while they were read") \
            say(t, "changed", "it was changed while it was read", "changed while they were read") say(t, "missing", "it has not come", "missing") \
            say(t, "size", "only a part of it came, or another file", "not of the size they have there") say(t, "kind", "something else came", "came as something else") \
            say(t, "time", "a file of another time came", "came with another time") say(t, "alias", "another entry has its name here", "whose names are one here") \
            say(t, "name", "", "with a backslash in the name, which this system cannot have") say(t, "other", "", "that are neither files, folders nor links") \
            say(t, "new", "", "new there since then") say(t, "blind", "", "that could not be listed") say(t, "shut", "", "that may not be read here") \
            say(t, "hurt", "it has not come whole", "that have not come whole") say(t, "doubt", "it may not have come whole", "that may not have come whole")
        if (K[1, t] == "d" && vague) x = x "; it may not have been listed whole"
        if (x == "") { print "+" t; continue }
        x = substr(x, 3) (why1[t] != "" ? " (" why1[t] ")" : "")
        print (K[1, t] == "d" && K[3, t] == "d" && B[t] != "alias" ? "?" : "-") t; print x
    }
    print "/" > (T "/rm"); print "/"
}
END {
    if (!stop && (phase || !ends[1] || ((J == 2 || J == 3) && ends[3] != 1))) bad()
    if (stop) exit
    if (rc[1] && !lw) vague = 1
    for (g in ill) if (!(g in said)) unsure(g, "")
    if (J == 1) portions()
    else if (J == 2) verdict()
    else {
        if (J == 3) { for (i = 1; i <= no; i++) if (state[Q[O[i]]] != "" && !((3, O[i]) in K)) print O[i] }
        else for (g in all) for (i = 1; i <= np; i++) printf "%.0f %s %s %s\n", S[1, part[i]], P[part[i]], M[1, part[i]], part[i]
        print "/"
    }
}
AWK

# __TRM_PART: how many names and bytes a portion may have, from what size on a file is one of its own, and how much more than listed a tar may be
declare -ga __TRM_PART=(400 268435456 33554432 67108864)
# The tool: a bash of its own, fd 3 to the ssh, 4 from it. FILE DIR NUMBER PATH WIN MAX KIND TAR PN PB PO PS: FILE.t the text for the
# other end, FILE.n the names, FILE the folder it makes; PATH quoted; KIND gnu, bsd or '', TAR then why there is none. Its
# stdout: `OK ` or `OK away` (the connection is lost), `N NAME` for each entry when no names were given, `W I WHY`; or one line, why there is
# nothing: `STATUS S`, `LOST`, `BAD`, `MANY`, `FULL`, `HERE` (its notes are not whole); and `END`
IFS= read -r -d '' __TRM_GET <<'TOOL' || :
exec 5>&2 2>/dev/null </dev/null
trap '' PIPE
set -o pipefail
unset TAR_OPTIONS TAR_READER_OPTIONS
export T=$1 LC_ALL=C COPYFILE_DISABLE=1 TZ=UTC0
D=$2 N=$3 P=$4 WIN=$5 MAX=$6 KIND=$7 TAR=$8 PN=$9 PB=${10} PO=${11} PS=${12:-67108864} LEFT=200 LOST='' X=$T/x A=0 DONE=0 ALL=0 L=0 F=$T/p nl=$'\n' CR="'\"\$(printf \"\\015\")\"'"
now() { REPLY=${EPOCHREALTIME//[!0123456789]/}; }
over() { printf '%s\nEND\n' "$1"; exit "${2:-1}"; }
# (a file of this folder that is not whole: no verdict can rest on it)
here() { over "HERE${LOST:+ away}"; }
raw() { printf -v REPLY %b "$1"; }
enc() { REPLY=${1//\\/\\\\}; REPLY=${REPLY//$'\n'/\\n}; REPLY=${REPLY//$'\r'/\\r}; }
# show TEXT: the line of the job's box
show() { printf 'server -> %s\n' "$1" >&5; }
bytes() {
    now
    if (( REPLY - L < 300000 && REPLY >= L )); then return; fi
    L=$REPLY
    if (( ALL < 10485760 )); then show "$(( ($1 > ALL ? ALL : $1) / 1024 )) of $(( (ALL + 1023) / 1024 )) KB"
    else show "$(( ($1 > ALL ? ALL : $1) / 1048576 )) of $(( (ALL + 1048575) / 1048576 )) MB"; fi
}
ask() {
    local f=$1 q="'\\''" x t
    shift
    A=$(( A + 1 )) t="$S $N.$A $f $P"
    for x; do x=${x//\'/"$q"}; t+=" '${x//$'\r'/"$CR"}'"; done
    printf '%s\n' "$t" >&3
}
# pull MOST [BYTES]: the answer to the last question to stdout. BYTES: how many there are, for the progress. rc 1 the connection is lost, 2 stdout
# takes no more, 3 it has more than MOST bytes. Its end: T/e, STATUS and words
pull() {
    local i=0 k=8 l m n r=0 s t u
    got=0
    local -a p
    now; u=$REPLY
    while :; do
        i=$(( i + 1 )) m=$nl$N.$A.$i l=''
        IFS= read -r -n 100 l <&4 || return 1
        if ! [[ $l =~ ^KFM\ ([0123456789.]+)\ ([0123456789]{1,3})\ ([0123456789]{1,7})$ && ${BASH_REMATCH[1]} == "$N.$A.$i" ]]; then return 1; fi
        s=$(( 10#${BASH_REMATCH[2]} )) n=$(( 10#${BASH_REMATCH[3]} - ${#m} ))
        if (( n < 0 || n > 4194304 || s == 7 && n == 0 )); then return 1; fi
        head -c "$(( n + ${#m} ))" <&4 1<>"$F" || return 1
        t=$(exec dd bs=1 skip="$n" count="${#m}" < "$F")
        if [[ $t != "$m" ]]; then return 1; fi
        if (( s != 7 )); then
            echo more >&3
            if ! { echo "$s" && if (( n )); then head -c "$(( n > 60001 ? 60001 : n ))" "$F"; fi; } > "$T/e"; then r=$(( r ? r : 2 )); fi
            return "$r"
        fi
        if (( r )); then echo stop >&3; return "$r"; fi
        now
        if (( REPLY - u < 500000 && k < 64 )); then k=$(( k * 2 )); elif (( REPLY - u > 1500000 && k > 1 )); then k=$(( k / 2 )); fi
        u=$REPLY got=$(( got + n ))
        # (the next one is made there while this one is written here)
        echo "more $k" >&3
        if (( got > $1 )); then r=3; continue; fi
        head -c "$n" "$F" 2>> "$T/words" | dd bs=65536 2> "$T/dd"
        p=("${PIPESTATUS[@]}")
        if (( p[0] || p[1] )); then cat "$T/dd" >> "$T/words"; r=2; continue; fi
        if [[ -n ${2-} ]]; then bytes "$(( DONE + (got > $2 ? $2 : got) ))"; fi
    done
}
# words FILE [PREFIX]: those that came with the last answer, behind FILE, a line each, their names as all others are. (Those of GNU have a byte that is no
# ASCII as `\303`, that of a tar a `:` as `\:`.) What is cut off: a line `?`
words() {
    local l n=0 x=''
    local -a w=()
    mapfile -t w < "$T/e" || here
    for l in "${w[@]:1}"; do n=$(( n + ${#l} + 1 )); raw "${l//\\:/:}"; enc "$REPLY"; x+=${2-}$REPLY$nl; done
    if (( n >= 60000 )); then x+="${2-}?$nl"; fi
    printf %s "$x" >> "$1" || here
}
# list FILE [NAME...]: their list, behind FILE. rc 1 lost, 2 no room here, 3 too long, 4 a STATUS. Not more than some 500 bytes an entry, and
# no more than MAX of them, all lists of the portions together too
list() {
    local f=$1 s r
    shift
    while :; do
        r=0
        ask kfm_tree "${@:1:400}"
        pull "$(( LMAX - LNOW ))" >> "$f" || r=$?
        if (( r )); then return "$r"; fi
        LNOW=$(( LNOW + got ))
        IFS= read -r s < "$T/e" || return 2
        if [[ $s != 0 ]]; then STATUS=$s; return 4; fi
        if [[ $f == "$T/l1" ]]; then words "$T/lw"; fi
        if (( $# <= 400 )); then break; fi
        shift 400
    done
    spell "$f"
}
# spell FILE: names in hex as all others are
spell() {
    local i j x y
    local -a l=()
    if ! grep -q '^[#?]' "$1"; then return 0; fi
    mapfile -t l < "$1"
    for i in "${!l[@]}"; do
        x=${l[i]}
        if [[ $x != [#?]* ]]; then continue; fi
        if [[ $x == '?'* ]]; then y='!'; else y='='; fi
        x=${x:1}
        if (( ${#x} % 2 || ${#x} > 16384 )) || [[ $x == *[!0123456789abcdef]* ]]; then l[i]=BAD; continue; fi
        for (( j = 0; j < ${#x}; j += 2 )); do y+="\\x${x:j:2}"; done
        raw "$y"; enc "$REPLY"; l[i]=$REPLY
    done
    printf '%s\n' "${l[@]}" > "$1" || return 2
}
# names FILE [OPEN]: R = the names in it, as they are. A file of __TRM_AWK's ends with a line `/`: else it could not be written to its end
names() {
    local i
    mapfile -t R < "$1"
    if [[ -z ${2-} ]]; then
        if (( ! ${#R[@]} )) || [[ ${R[-1]} != / ]]; then here; fi
        unset 'R[-1]'
    fi
    for i in "${!R[@]}"; do if [[ ${R[i]} == *\\* ]]; then raw "${R[i]}"; R[i]=$REPLY; fi; done
}
# nul FILE: its names to T/take, `./` in front, a NUL behind each
nul() {
    if grep -q '\\' "$1"; then names "$1"; printf './%s\0' "${R[@]}" > "$T/take" || here
    else
        if [[ $(tail -n 1 "$1") != / ]]; then here; fi
        sed -e '/^\/$/d' -e 's/^/.\//' "$1" | tr '\n' '\0' > "$T/take" || here
    fi
}
# thru NAME [FOLDER]: rc 0, the way to it in FOLDER, x, leads through a link
thru() { local p=$1; while [[ $p == */* ]]; do p=${p%/*}; if [[ -L ${2:-$X}/$p ]]; then return 0; fi; done; return 1; }
# bring FROM TO: the entries Z of FROM into TO, both folders on one disk; a name that is there, be it a link, is neither followed nor replaced. Z = those
# that stay
bring() {
    local i j x w=$PWD
    local -a ro=() l=() stay=()
    cd "$1" || return
    # (each look costs a tenth of a ms and more on Windows, for 5000 names some seconds: GNU mv minds the names there by itself, and moves any folder)
    if (( WIN )); then l=("${Z[@]/#/./}")
    else
        for x in "${Z[@]}"; do
            if ! [[ -e ./$x || -L ./$x ]]; then continue; fi
            if [[ -e $2/$x || -L $2/$x ]]; then stay+=("$x"); continue; fi
            l+=("./$x")
            # (a folder that nobody may write to cannot be moved to another one)
            if [[ -d ./$x && ! -L ./$x && ! -w ./$x ]]; then ro+=("./$x"); fi
        done
    fi
    if (( ${#ro[@]} )); then printf '%s\0' "${ro[@]}" | xargs -0 chmod u+w --; fi
    # (Windows moves nothing that a program has open: a scanner looks at each new file for a moment)
    for (( j = 0; j < 5 && ${#l[@]}; j++ )); do
        if (( j )); then sleep 0.5; fi
        for (( i = 0; i < ${#l[@]}; i += 400 )); do mv -n -- "${l[@]:i:400}" "$2/"; done
        Z=()
        for x in "${l[@]}"; do
            if ! [[ -e $x || -L $x ]]; then continue; fi
            if (( ! WIN )) || [[ -e $2/$x || -L $2/$x ]]; then stay+=("${x#./}"); else Z+=("$x"); fi
        done
        l=("${Z[@]}")
    done
    Z=("${stay[@]}" "${l[@]#./}") l=()
    for x in "${ro[@]}"; do if [[ ! -e $x ]]; then l+=("$2/$x"); fi; done
    if (( ${#l[@]} )); then printf '%s\0' "${l[@]}" | xargs -0 chmod u-w --; fi
    cd "$w" || :
}
# none WHY: nothing of this portion, and its room is free again
none() { local x; for x in "${Z[@]}"; do why["n$x"]=$1; done; rm -rf -- "$Y"; }
# told STATUS: rc 0, a reason for all of this portion
told() {
    case $1 in 5) none 'there is no tar at the other end' ;; 8) none 'the other end has no room for a temporary folder' ;; *) return 1 ;; esac
}
# file NAME SIZE PERMISSIONS SECONDS: that file by `cat` into the folder Y. rc as pull; s its STATUS
file() {
    local o=$Y/$1 m p r=0
    s=0 got=-1
    if ! { : > "$o"; }; then printf '%s\n' "./$1: it cannot be made here" >> "$T/words"; return 0; fi
    ask kfm_cat "$1"
    pull "$2" "$2" > "$o" || r=$?
    printf -v m '%(%Y%m%d%H%M.%S)T' "$4"
    touch -t "$m" -- "$o"
    printf -v p '%o' "$(( 8#$3 & 0777 & ~$(umask) ))"
    chmod "$p" -- "$o"
    if (( r == 0 )); then IFS= read -r s < "$T/e" || r=2; fi
    return "$r"
}
# ill: what the two tars of this portion have said, in T/b, for the verdict: `NUMBER WORDS`, those of the one here `-NUMBER WORDS`. They
# are believed when they name who is concerned; when not, no file of the portion is known to be whole: R = those to be fetched again
ill() {
    local l x=''
    local -a w=()
    R=()
    : > "$T/b" || here
    if (( r == 3 )); then x="$g >$nl"
    elif [[ $s != [0124] ]]; then
        words "$T/b" "$g "
        if [[ ! -s $T/b ]]; then x="$g ?$nl"; fi
    fi
    if [[ $own != 0 ]]; then
        mapfile -t w < "$T/tw"
        for l in "${w[@]}"; do enc "$l"; x+="-$g $REPLY$nl"; done
        # (its last words, or not all of them could be written)
        case ${w[-1]-} in *'xiting with failure status due to previous errors'|*'is not recoverable: exiting now'|*'rror exit delayed from previous errors'*) ;; *) x+="-$g ?$nl" ;; esac
    fi
    printf %s "$x" >> "$T/b" || here
    cat "$T/b" >> "$T/bad" || here
    if (( r == 3 )) || [[ $s != [0124] ]]; then
        look 4 F=0 "$T.n" F=1 "$T/l1" F=8 "$T/b" F=9 "$T/m.$g" > "$T/two" || here
        mapfile -t R < "$T/two"
        if (( ! ${#R[@]} )) || [[ ${R[-1]} != / ]]; then here; fi
        unset 'R[-1]'
    fi
}
# twice: those fetched once more, each alone. rc 1: the connection is lost
twice() {
    local l x e n p m c
    if (( ${#R[@]} > LEFT || $1 > PB )); then return 0; fi
    LEFT=$(( LEFT - ${#R[@]} ))
    for l in "${R[@]}"; do
        n=${l%% *} l=${l#* }; p=${l%% *} l=${l#* }; m=${l%% *} e=${l#* }
        raw "$e"; x=$REPLY
        if thru "$x" "$Y"; then continue; fi
        if [[ $x == */* ]]; then mkdir -p -- "$Y/${x%/*}"; fi
        rm -rf -- "${Y:?}/$x"
        c=0; file "$x" "$n" "$p" "$m" || c=$?
        if (( c == 1 )); then return 1; fi
        if (( c == 0 && got == n )) && [[ $s == 0 ]]; then printf '%s\n' "$e" >> "$T/again" || here
        elif (( c == 0 )) && [[ $s == 9 ]]; then words "$T/bad" "$g "
        elif (( c == 3 )); then printf '%s\n' "$g ./$e: it was changed while it was read" >> "$T/bad" || here; fi
    done
}
look() { local j=$1; shift; awk -v J="$j" -v WIN="$WIN" -v MAX="$MAX" -v TAR="${KIND:+1}" -v PN="$PN" -v PB="$PB" -v PO="$PO" -v PS="$PS" "$K" "$@"; }

IFS= read -r -N 999999 S < "$T.t"; K=${S#*"$nl"AWK"$nl"} S=${S%%"$nl"AWK"$nl"*}
mkdir "$T" "$X" || over HERE
for x in words lw done l2 al bad again; do : > "$T/$x" || over FULL; done
head -c 4194400 /dev/zero > "$F" || over FULL

# the list
show 'reading the list'
names "$T.n" open; Z=()
declare -A seen=() why=()
for x in "${R[@]}"; do if [[ -z ${seen["n$x"]-} ]]; then seen["n$x"]=1; Z+=("$x"); fi; done
r=0 LMAX=$(( (MAX + 1) * 512 + 65536 )) LNOW=0
list "$T/l1" "${Z[@]}" || r=$?
case $r in 1) over LOST ;; 2) over FULL 0 ;; 3) over MANY 0 ;; 4) over "STATUS $STATUS" 0 ;; esac
v=$(look 1 F=0 "$T.n" F=1 "$T/l1")
case $v in 'OK '*) ALL=${v#OK } ;; MANY) over MANY 0 ;; '') here ;; *) over BAD ;; esac

# the portions
g=0 Y='' LNOW=0
names "$T/g"; G=("${R[@]}")
case $KIND in
    gnu) tar=("$TAR" -x -f - -C '' --quoting-style=literal --no-same-owner --no-same-permissions --delay-directory-restore --warning=no-timestamp --warning=no-unknown-keyword
            --no-recursion --no-wildcards --null --no-unquote --verbatim-files-from -T "$T/take") ;;
    *) tar=("$TAR" -x -f - -C '' --no-same-owner --no-same-permissions) ;;
esac
if (( WIN )); then export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native; fi
for l in "${G[@]}"; do
    g=$(( g + 1 )) r=0 s=0 own=0 Y=$T/x.$g
    mkdir "$Y" || break
    read -r t n p m <<< "$l"
    names "$T/q.$g"; Z=("${R[@]}")
    if [[ $t == c ]]; then file "${Z[0]}" "$n" "$p" "$m" || r=$?
    else
        if [[ $KIND == gnu ]]; then nul "$T/m.$g"; fi
        tar[5]=$Y
        ask kfm_tar "${Z[@]}"
        # (a tar that has read its end goes, and there may be zeros behind it)
        { pull "$m" "$n"; echo "$?" > "$T/r"; } | { { "${tar[@]}" 3>&- 4<&- 5>&- >/dev/null; echo "$?" > "$T/own"; } 2> "$T/tw"; cat > /dev/null; }
        IFS= read -r r < "$T/r" || r=1
        IFS= read -r own < "$T/own" || own=1
        cat "$T/tw" >> "$T/words"
        if (( r == 0 )); then IFS= read -r s < "$T/e" || r=2; fi
    fi
    if (( r == 1 )); then LOST=1; break; fi
    if (( r == 2 )); then
        if grep -qiE 'no space left on device|not enough space|disk full|quota' "$T/words"; then none 'the disk is full here'; else none 'it cannot be written here'; fi
        continue
    fi
    if [[ $t == c ]] && (( r == 3 )); then none 'it was changed while it was read'; continue; fi
    if told "$s"; then continue; fi
    # (1 2 4: the folder itself has gone; its list will say so)
    if [[ $r$s$own != 0[0124]0 ]]; then
        ill
        if [[ $t == t ]] && ! twice "$n"; then LOST=1; break; fi
    fi
    DONE=$(( DONE + n )) r=0
    list "$T/part" "${Z[@]}" || r=$?
    if (( r == 1 )); then LOST=1; break; fi
    if (( r == 2 )); then break; fi
    if (( r == 3 )); then none 'it was changed while it was read'; : > "$T/part"; continue; fi
    if (( r == 4 )) && told "$STATUS"; then continue; fi
    # (the folder itself has gone, or may not be read any more: an empty list)
    if (( r == 0 )); then cat "$T/part" >> "$T/l2" || here; fi
    : > "$T/part"
    bring "$Y" "$X"
    # (what stays because its name is taken: `alias` in the verdict)
    for x in "${Z[@]}"; do if ! [[ -e $X/$x || -L $X/$x ]]; then why["n$x"]='it cannot be brought into the folder'; fi; done
    Y=''
    sed -e '/^\/$/d' -e "s/^/$g /" "$T/q.$g" >> "$T/done"
done
# (room for what is written now)
if [[ -n $Y ]]; then rm -rf -- "$Y"; fi
rm -f -- "$F"

# the verdict
exec 3>&- 4<&-
show comparing
eval "$S here \"\$X\"" > "$T/l3" && spell "$T/l3" || here
in=(F=0 "$T.n" F=1 "$T/l1" F=7 "$T/lw" F=2 "$T/l2" F=3 "$T/l3" F=4 "$T/al" F=5 "$T/words" F=6 "$T/done" F=8 "$T/bad" F=10 "$T/again")
look 3 "${in[@]}" > "$T/miss"
names "$T/miss"
if (( ${#R[@]} )); then
    Z=()
    for x in "${R[@]}"; do if ! thru "$x" && [[ -e $X/$x || -L $X/$x ]]; then Z+=("./$x"); fi; done
    for (( i = 0; i < ${#Z[@]}; i += 400 )); do eval "$S rows \"\$X\" \"\${Z[@]:i:400}\"" >> "$T/al"; done
    spell "$T/al" || here
fi
look 2 "${in[@]}" > "$T/v" || here
mapfile -t V < "$T/v"
if (( ! ${#V[@]} )) || [[ ${V[-1]} != / ]]; then here; fi
unset 'V[-1]'
cd "$X" || here
names "$T/rm"
if (( ${#R[@]} )); then
    find . -type d ! -perm -200 -print0 > "$T/ro"
    if [[ -s $T/ro ]]; then xargs -0 chmod u+w -- < "$T/ro"; fi
    nul "$T/rm"; xargs -0 rm -rf -- < "$T/take"
    if [[ -s $T/ro ]]; then xargs -0 chmod u-w -- < "$T/ro"; fi
    names "$T/rm"
    for x in "${R[@]}"; do if [[ -e ./$x || -L ./$x ]]; then why["n${x%%/*}"]='a part of it is not right, and cannot be removed here'; fi; done
fi
Z=()
for (( i = 0; i < ${#V[@]}; i++ )); do
    l=${V[i]} x=${V[i]:1}
    if [[ $x == *\\* ]]; then raw "$x"; x=$REPLY; fi
    if [[ $l != +* ]]; then i=$(( i + 1 )); fi
    if [[ -n ${why["n$x"]-} ]]; then continue; fi
    case $l in '?'*) why["n$x"]="?${V[i]}" ;; -*) why["n$x"]=${V[i]}; continue ;; esac
    Z+=("$x")
done
mapfile -t NO < "$T/no"
if (( ! ${#NO[@]} )) || [[ ${NO[-1]} != / ]]; then here; fi
unset 'NO[-1]'
if [[ -s $T.n ]]; then names "$T.n" open; else names "$T/top"; fi
bring "$X" "$D"
for x in "${Z[@]}"; do why["n$x"]='it cannot be brought into the folder'; done

# what is told
echo "OK ${LOST:+away}"
for (( i = 0; i + 1 < ${#NO[@]}; i += 2 )); do raw "${NO[i]}"; x=${NO[i + 1]}; if [[ $x == TAR ]]; then x=$TAR; fi; why["n$REPLY"]=$x; done
mapfile -t V < "$T/done"
for x in "${V[@]}"; do raw "${x#* }"; seen["d$REPLY"]=1; done
for i in "${!R[@]}"; do
    x=${R[i]}
    if [[ ! -s $T.n ]]; then enc "$x"; printf 'N %s\n' "$REPLY"; fi
    w=${why["n$x"]-}
    if [[ -z $w && -z ${seen["d$x"]-} ]]; then
        if [[ -n $LOST ]]; then w='the connection was lost before it had come'; else w='the disk is full here'; fi
    fi
    if [[ -n $w ]]; then printf 'W %s %s\n' "$i" "${w//[[:cntrl:]]/?}"; fi
done
echo END
TOOL

# ---- the members ------------------------------------------------------------
# _enc TEXT — REPLY = a name as a line of the tool's files
tremote._enc() { REPLY=${1//\\/\\\\}; REPLY=${REPLY//$'\n'/\\n}; REPLY=${REPLY//$'\r'/\\r}; }
# _tar — the caller's __trm_k and __trm_t: the tar for here, `gnu` or `bsd` and its path; '' and why there is none
tremote._tar() {
    __trm_k=gnu
    if ktool.gnu tar; then __trm_t=$RESULT; return 0; fi
    ktool.lastError
    __trm_k='' __trm_t=$RESULT
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then return 0; fi
    local __trm_x __trm_v
    for __trm_x in bsdtar tar; do
        __trm_x=$(type -P "$__trm_x") || continue
        __trm_v=$(exec "$__trm_x" --version </dev/null 2>/dev/null) || continue
        if [[ $__trm_v == bsdtar* ]]; then __trm_k=bsd __trm_t=$__trm_x; return 0; fi
    done
}
# _getArgs PATH NAMES DIR — rc 2: a malformed call
tremote._getArgs() {
    tremote._path "$1" && tremote._names "$2" || return 2
    tjob._abs "$3" && [[ -d $3 ]] || return 2
}
tremote._getJob() {
    if (( $# != 4 )) || ! tremote._out "$4" || ! tremote._getArgs "$1" "$2" "$3"; then return 2; fi
    tremote._getAsk "$@"
}
tremote._getAsk() {
    local __trm_f __trm_k __trm_t __trm_x __trm_w1=0 __trm_b=bash RESULT
    local -a __trm_l=()
    tremote._may ready || return
    if ! tjob.folder; then tremote._no '' 'no job with a staging folder is open'; return; fi
    __TRM_N=$(( __TRM_N + 1 ))
    __trm_f=$RESULT/get-$__TRM_N
    local -n __trm_v=$2
    for __trm_x in ${__trm_v[@]+"${__trm_v[@]}"}; do tremote._enc "$__trm_x"; __trm_l+=("$REPLY"); done
    tremote._quote "$__TRM_SH$__TRM_SH_GET"
    if ! { printf 'sh -c %s sh\nAWK\n%s' "$REPLY" "$__TRM_AWK" >| "$__trm_f.t" && : >| "$__trm_f.n" \
        && { (( ! ${#__trm_l[@]} )) || printf '%s\n' "${__trm_l[@]}" >| "$__trm_f.n"; }; } 2>/dev/null; then tremote._no '' "${__trm_f%/*} cannot be written"; return; fi
    tremote._tar
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __trm_w1=1; fi
    tremote._quote "$1"
    __trm_D[_num]=$(( __trm_D[_num] + 1 ))
    if tjob._abs "${BASH-}" && tjob._word "$BASH"; then __trm_b=$BASH; fi
    local -n __trm_o=$4
    __trm_o=(-f "${__trm_D[_in]}" -f "${__trm_D[_out]}" -- "$__trm_b" -p -c "$__TRM_GET" tremote "$__trm_f" "$3" "${__trm_D[_num]}" "$REPLY" "$__trm_w1" "$__TRM_MAX" "$__trm_k" "$__trm_t" "${__TRM_PART[@]}")
    __trm_D[_st]=busy __trm_D[_ask]=get
    __trm_r=${#__trm_o[@]}
}
tremote._getRead() {
    local IFS=$' \t\n' __trm_f='' __trm_h __trm_i __trm_x __trm_n=0 __trm_t="${__trm_D[_path]:-the home folder} on ${__trm_D[_host]}"
    local -a __trm_l=() __trm_g=()
    if (( $# < 2 || $# > 3 )) || [[ -z $1 ]] || ! tremote._out "$2"; then return 2; fi
    if (( $# == 3 )) && { ! tremote._out "$3" || [[ $3 == "$2" ]]; }; then return 2; fi
    if [[ -n ${__trm_D[_st]} && ${__trm_D[_own]} != "$BASHPID" ]]; then tremote._may ready; return; fi
    if [[ ${__trm_D[_st]} == busy && ${__trm_D[_ask]} == get && -f $1 ]]; then { IFS= read -r -N 67200000 __trm_f < "$1"; } 2>/dev/null || :; fi
    if [[ $__trm_f != *$'\nEND\n' ]]; then tremote._lost; return; fi
    __trm_h=${__trm_f%%$'\n'*}
    case $__trm_h in
        'OK '|'STATUS '*|MANY|FULL|HERE) __trm_D[_st]=ready ;;
        LOST) tremote._lost; return ;;
        *) tremote._end ;;
    esac
    case $__trm_h in
        OK*) ;;
        STATUS*) __trm_x="${__trm_h#* }"
            if [[ $__trm_x == 8 ]]; then tremote._no '' "${__trm_D[_host]} has no room for a temporary folder"; else tremote._status "$__trm_x"; fi
            return ;;
        MANY) tremote._no '' "more than $__TRM_MAX entries: $__trm_t"; return ;;
        FULL) tremote._no '' 'the disk is full here'; return ;;
        BAD) tremote._no away "the list of $__trm_t makes no sense"; return ;;
        *) __trm_x=''; if [[ $__trm_h == *away ]]; then __trm_x=away; fi
            tremote._no "$__trm_x" 'what came could not be looked at: is there no room left on the disk here?'; return ;;
    esac
    # (no here-string: one of some 64 KB can hang on the Windows runtimes)
    set -f
    IFS=$'\n' __trm_l=(${__trm_f%$'\nEND\n'})
    IFS=$' \t\n'
    set +f
    local -n __trm_o=$2
    __trm_o=()
    for __trm_x in "${__trm_l[@]:1}"; do
        if [[ $__trm_x == 'N '* ]]; then printf -v __trm_i %b "${__trm_x#N }"; __trm_g+=("$__trm_i")
        elif [[ $__trm_x =~ ^W\ ([0123456789]+)\  ]]; then __trm_o[${BASH_REMATCH[1]}]="${__trm_x#W * }"; fi
    done
    if (( $# == 3 )); then local -n __trm_o3=$3; __trm_o3=(${__trm_g[@]+"${__trm_g[@]}"}); fi
    __trm_r=${#__trm_o[@]} __trm_w=''
    if [[ $__trm_h == 'OK away' ]]; then tremote._end; __trm_w=away; fi
}
tremote._get() {
    local __trm_m=120 __trm_t __trm_c='' __trm_q='' __trm_f=${__trm_D[_dir]}/a __trm_z=0 __trm_p
    local -a __trm_W=()
    local -A __trm_S=()
    if (( $# < 4 || $# > 5 )) || ! tremote._getArgs "$1" "$2" "$3" || ! tremote._out "$4"; then return 2; fi
    if (( $# == 5 )) && { ! tremote._out "$5" || [[ $5 == "$4" ]]; }; then return 2; fi
    tremote._alone && tremote._may ready || return
    kk.isInt "${__trm_D[Limit]}" __trm_m && (( __trm_m > 0 && __trm_m < 1000000000 )) || __trm_m=120
    { : >| "$__trm_f"; } 2>/dev/null || :
    __trm_p=${3%/}; __trm_p=${__trm_p%/*}
    tremote._now; __trm_t=$REPLY
    if tjob.new -m tremote && tjob.onWait tremote._getTick; then
        if ! tjob.stage -p "${__trm_p:-/}"; then tremote._no '' "no temporary folder can be made in ${__trm_p:-/}"; __trm_z=1
        else
            tremote._getAsk "$1" "$2" "$3" __trm_W && tjob.add -o "$__trm_f" "${__trm_W[@]}" && tjob.run || __trm_z=$?
            if [[ ${__trm_D[_st]} == busy ]]; then __trm_z=0; fi
        fi
    fi
    tjob.end || :
    if (( __trm_z )); then return "$__trm_z"; fi
    if [[ -n $__trm_q ]]; then tremote._end; tremote._no away "${__trm_D[_host]} has not answered for $__trm_m s"; return; fi
    tremote._getRead "$__trm_f" "${@:4}"
}
# (the time runs from one sign of life to the next; at the end, when only this computer works, not at all)
tremote._getTick() {
    while tjob.isRunning; do
        tjob.poll 1
        tjob.state __trm_S
        tremote._now
        if [[ "${__trm_S[lines]-} ${__trm_S[cur]-}" != "$__trm_c" || $__trm_c == *' -> comparing' ]]; then __trm_c="${__trm_S[lines]-} ${__trm_S[cur]-}" __trm_t=$REPLY; fi
        if tjob.isRunning && (( REPLY - __trm_t >= __trm_m * 1000000 || REPLY < __trm_t )); then __trm_q=1; tjob.cancel; fi
    done
}
