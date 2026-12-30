# kcl/ttreecmp — is a copy of a tree whole?

`ttreecmp` reads what is in a list of files and folders and in their copy, compares the two, and says per item whether
the copy is **complete**, and if not, why. For the complete items it lists the files and folders of the source: what a
script that moves the tree may delete then. It copies and deletes nothing itself.

* **Every doubt answers "not complete"**: a folder that cannot be read, a `find` that failed, a size that is not known,
  two copies that are one file.
* **Any name is safe**: with a newline, a leading `-`, `*`, bytes that are no UTF-8. No name is taken from a line of a
  tool's output.
* The tools (`find`, `stat`) run as a job of [tjob](../tjob/README.md), the compare in that job's polls: progress is
  shown and a cancel works, with 50,000 files too.

Plain functions: no class, no screen, nothing printed. A kcl unit of its own (no FPC class). Needs bash 5.1 or later and
runs on Linux, macOS, FreeBSD and the Windows runtimes (Git-bash, MSYS2, Cygwin).

**What it does not see**: other contents in a file of the same size, times, rights and owners, where a link leads, the
number of a device. It compares what is there, of what kind, and how big. Compare contents yourself (`cmp`, a checksum)
where the copy cannot be trusted to have written what it read.

## A copy that is checked

The folder SRC is copied into a private folder in DIR, compared there, and moved into DIR only when the copy is whole.
Else the script says what differs.

<!-- example: tests/020_Readme.sh runs this script as it is here, with /path/to/kbool replaced -->
```bash
#!/usr/bin/env bash
# copycheck.sh SRC DIR - the folder SRC copied into the folder DIR, if its copy is whole
source /path/to/kbool/kbool.sh
kk.uses ttreecmp

if (( $# != 2 )) || [[ $1 != /* || $2 != /* || ! -d $1 || ! -d $2 ]]; then
    echo "usage: copycheck.sh SRC DIR (two folders, absolute paths)" >&2
    exit 2
fi
src=("${1%/}") dir=${2%/}
name=${src[0]##*/}
if [[ -e $dir/$name || -L $dir/$name ]]; then echo "$dir/$name is there" >&2; exit 1; fi

declare -A words=([m]='missing in the copy' [k]='another kind' [s]='another size'
    [u]='a size that is not known' [x]='only in the copy')
r=1
tjob.new || exit 1
if tjob.stage "$dir"; then                      # a private folder in DIR
    stage=$RESULT copy=("$RESULT/$name")
    pre=(cp -R -P -p --) post=("$stage/")
    tjob.batches pre post src                   # cp -R -P -p -- SRC STAGE/
    # (cp's status does not decide: what is there does)
    if tjob.run && ttreecmp.read src A && ttreecmp.read copy B && ttreecmp.compare A B -; then
        if (( RESULT == 1 )); then              # one item, and it is complete
            echo "whole: ${#TTREECMP_FILES[@]} files, ${#TTREECMP_FOLDERS[@]} folders"
            mv -- "${copy[0]}" "$dir/" && r=0
        else
            ttreecmp.why 0
            echo "not whole: $RESULT"
            for k in "${!TTREECMP_DIFF_ITEM[@]}"; do
                printf '  %q: %s\n' "${TTREECMP_DIFF_PATH[k]}" "${words[${TTREECMP_DIFF_KIND[k]}]}"
            done
        fi
    fi
fi
if (( ${#TJOB_LINES[@]} )); then printf '%s\n' "${TJOB_LINES[@]}" >&2; fi
tjob.end || r=1                                 # the private folder removed
exit "$r"
```

A script that moves goes on from there: `rm -f --` of the paths in `TTREECMP_FILES`, then `rmdir --` of those in
`TTREECMP_FOLDERS`, never `rm -r`: `rmdir` fails on what came into the source meanwhile. Between the compare and the
deleting somebody can change the source; the unit knows nothing of that.

## Calls

Every call returns, none exits, none prints anything. A value is in `RESULT`, with status 0; at any other status
`RESULT` is `''`. Status 2 is a malformed call. **`REPLY` is kept by every call.** (`—`: `RESULT` is kept too.)

| Call | What | `RESULT` | Else |
|---|---|---|---|
| `ttreecmp.read ITEMS M` | the manifest of the absolute paths in the array ITEMS, into the six arrays of M (below); wants an open job with a staging folder and nothing waiting, and runs at once | how many entries | 1 cancelled; 2 a name that cannot be, ITEMS no list, a path that is not absolute, ends in `/`, is there twice or lies in another (as they are written), one of M's arrays that cannot be written as it is (readonly, associative, `declare -i -l -u`): nothing was run; 3 no open job, one cancelled before, batches waiting, no staging folder, or a batch that could not be made. M is empty each time (but for an array of it that is readonly, and where its name is refused) |
| `ttreecmp.compare [-a MAX] A B P` | item k of the manifest A (the source) against item k of B (its copy); P what was placed (below), `-` all of B; the answers are in the arrays `TTREECMP_…`. In the open job, when it has nothing waiting, else at once | how many items are complete | 1 cancelled, or the job took no more work; 2 no P, a name, a MAX, a manifest or a P that is not one (below), a readonly `IFS`. The arrays are empty each time |
| `ttreecmp.why K` | item K's verdict in words: `2 missing in the copy; 1 of another size in the copy` | the words, `''` for a complete item | 2 K is no item of the last compare (one that failed has none), a readonly `IFS` |
| `ttreecmp.findPrints` | does a `find` here write NUL-ended names by `-printf` (asked once a session) | — | 1 no, or it cannot be asked now: it takes an open job with a staging folder |

**Names given** (ITEMS, M, A, B, P) are names of variables that do not begin with `__tc`, `__TC_`, `TTREECMP_`, `__tj`,
`__TJ_`, `TJOB_` or `__kk` and are not `RESULT`, `REPLY` or `IFS`. M stands for six names, `M_r` and so on: `__TC` is
refused for that. ITEMS may be an array of M itself (`ttreecmp.read A_r A` reads a manifest again). ITEMS is indexed
from 0 without a hole; it may be empty.

## A manifest

What is there, as six indexed arrays. `ttreecmp.read` makes one; you may as well fill them yourself, from the listing of
an archive for one, and compare that with the unpacked tree.

| Array | Per | What |
|---|---|---|
| `M_r[k]` | item | its path, what the paths of its entries are put behind; not `''`; a relative one is taken from the current folder |
| `M_x[k]` | item | what is wrong with the whole of it: `''` nothing, `gone`, `unreadable`, `error` |
| `M_i[j]` | entry | its item's number k |
| `M_p[j]` | entry | its path relative to the item, in normal form: no `/` at either end, no `//`, no part `.` or `..`; `''` is the item itself |
| `M_k[j]` | entry | its kind, one character, `find`'s `%y` letter: `f` a file, `d` a folder, `l` a link, `p` `s` `b` `c`, `D` (Solaris' door); `-` gone between the walk and the look at it, `o` something else |
| `M_z[j]` | entry | a file's size in bytes, a plain number without leading zeros; anything else is not known (`?`). `''` for what is no file |

Each item that is there has an entry of its own (`M_p` `''`); an item without one counts as `gone`. A folder stands
before what is in it, as `find` lists them: `TTREECMP_FOLDERS` is their reverse.

`ttreecmp.compare` checks all of it, and P, before it compares: the arrays are there, indexed, without a hole and as
long as their fellows; A and B have the same number of items; item numbers are plain and in range; paths and kinds as
above; no word in `M_x` but those; no entry twice; in one manifest no item twice and none in another one, as they are
written. One thing that is not so is status 2 and no answer. Nothing of A, B
and P is changed.

**P** is what the script put there itself, as two arrays: `P_i[n]` an item's number, `P_p[n]` a path relative to that
item, in the same normal form; `.` is the whole item. A folder placed covers all that is in it. What of the source has
a copy that P does not cover — a file that had been there before under the same name, of the same size — is not this
script's copy, and its source must stay: `kept=N`. Nothing counts as placed by itself: with empty arrays no file is
complete. `-` says that all of B is the script's own.

`-a MAX`: how many pairs of copies are looked at to see whether two are one file (20000). Past that the copies in
question are `alike`, not complete. Below 0 nobody looks, for a caller that has done so itself; that a copy is its own
source is always looked at.

## Results

Read-only for the caller, written by `ttreecmp.compare`; every other variable of the unit is private.

| Variable | What |
|---|---|
| `TTREECMP_VERDICT[k]` | `''`: item k is complete; else its reasons, words with a blank between them |
| `TTREECMP_EXTRA[k]` | how many entries only its copy has: information, no reason |
| `TTREECMP_FILES` | the complete items' entries that are no folders, their paths in the source |
| `TTREECMP_FOLDERS` | the complete items' folders in the source, each after everything in it |
| `TTREECMP_DIFF_ITEM`, `TTREECMP_DIFF_PATH`, `TTREECMP_DIFF_KIND` | an entry that differs: its item's number, its path relative to it, and `m` missing in the copy, `k` another kind, `s` another size, `u` a size that is not known, `x` only in the copy |

The reasons:

| Word | What |
|---|---|
| `gone` | the item is not there |
| `unreadable` | a folder in it cannot be read and entered |
| `error` | it could not be read whole: its `find` failed or was cut, or listed a path twice |
| `copy-unreadable`, `copy-error` | the same of its copy |
| `copy-gone` | its copy is flagged as gone and yet has entries. (A copy that is simply not there is `missing=N`) |
| `alias` | its copy is the source itself (or a hard link to it) or a folder the source lies in, or one file with another item's copy: a file system that takes `README` and `Readme` for one name made one of two |
| `alike` | more pairs of copies than MAX |
| `missing=N` | N entries are not in the copy |
| `kind=N` | N entries are of another kind there, or of one nobody knows (`-` `?` `U` `o`), which is equal to nothing |
| `size=N` | N files have another size there, or one that is not known |
| `kept=N` | N entries that are no folders have a copy, or would have it, where P places nothing |

An item with any reason is not complete, and none of its entries is in `TTREECMP_FILES` or `TTREECMP_FOLDERS`.

## How it is read

Each batch is `find -P ITEM… FILE -printf '%y%s %p\0'`, its output in a file of the job's own (`tjob.sink`): NUL-ended
records, so that a name may hold anything. FILE is that file itself, the last path given: a record that is not there at
the end means the output was cut, and the batch counts as failed; so it does with a record that belongs to no item or has
no plain size.

Where `find` cannot do that (macOS; FreeBSD's ends the format at `\0`) it is `-print0`: the kinds come from bash's own
tests, the sizes from `stat` batches (GNU's `-c %s`, BSD's `-f %z`), whose output is digits only. Which way works is
tried once a session on a file of four bytes. Without a `stat` that works every size is `?`, and no item with a file in
it is complete.

A failed `find` batch makes each of its items `error` that has no other reason, and one it did not list too if that is
there; a batch holds many items, so one folder
that cannot be read costs its neighbours their verdict. When bash has lost the status of a batch (254, see tjob) all is
read once more.

A link is never followed. A copy that is a link is the source itself only with the same name in the same folder (or
one that differs in the case of ASCII letters, when both lead to the same); two
copies that are links count as one when they stand in one folder and lead to the same (or both to nothing).

**The cost.** The reading of the records and the compare are cut into parts, 64 to 256 entries each, one or more a poll
of the job, and start no program: 10,000 entries are some 240 parts of the compare. (What comes before the first part,
the look whether the arrays have holes and their copies, is not cut.) On a laptop with Git-bash 50,000 entries took
about 9 s to read and 6 s to compare; Linux is several times faster.

## Limits

* **A copy that is the source of another item** is not noticed (item 0 copied over item 1's source): B's item k is
  looked at against A's item k and B's other items.
* Items are told apart by their paths as written. One folder in two spellings (`/x/s` and `/x/./s`, through a link, in
  another letter case), given as two items or as an item and a folder over it, is not refused. That two copies are one
  file is noticed only when both were read whole.
* A function that waits for a job (`tjob.onWait`) may compare something else, but only while the job runs
  (`tjob.isRunning`): after its last batch the job is free, and the compare would wait for itself.
* An entry inside a copy that is another entry's file (a hard link) is not noticed. (Two names the file system takes for
  one are: the copy has one of them, the other is missing.)
* A tree that changes while it is read or compared: the answer is of what was seen.
* It says what is so at one moment. A script that deletes the source deletes by paths: whoever may write in the source
  can put a link in a folder's place meanwhile. ([kfm](../fv.fm/README.md#verify-and-errors) deletes in held folders.)
* The names in a manifest are as the C locale has them. That matters on Cygwin and MSYS2 only, for a name with bytes that
  are no UTF-8: a script in a UTF-8 locale sees other bytes there. Take the paths for P from the manifest; one that does
  not match is not placed, so its item is not complete.
* One job a shell, and all of [tjob's limits](../tjob/README.md#limits).

## Tests

`bash kcl/ttreecmp/tests/tests.sh`. `FM_TTREECMP_FILE=FILE` loads a copy of `ttreecmp.sh` in its place (for mutants:
`kcl/fv.fm/tests/mutants.sh -u kcl/ttreecmp/ttreecmp.sh -t kcl/ttreecmp/tests LIST`). `014_Random.sh` compares the
compare with a second, plain one on random trees; `020_Readme.sh` runs the script above.
[kfm](../fv.fm/README.md), a two-panel file manager, moves across file systems with this unit.
