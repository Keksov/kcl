# kcl/ttreecmp — is a copy of a tree whole?

Reads what is in a list of files and folders and in their copy, compares the two, and says per item
whether the copy is complete, and if not, why; for the complete items it lists the files and folders of the source, which
may be deleted then. It copies and deletes nothing itself. Every doubt answers "not complete". Plain
functions, no class, no screen. A kcl unit of its own (no FPC class) on [tjob](../tjob/README.md), whose
job runs `find` and `stat`; [kfm](../fv.fm/README.md) moves across file systems with it.

> **The contract is being made.** The code was moved out of kfm as it was. It still answers in `REPLY`
> and not in `RESULT`. All of this may change; do not build on it yet.

```bash
source /path/to/kbool/kbool.sh
kk.uses ttreecmp

SRC=(/data/tree) COPY=(/backup/tree)
tjob.new
tjob.stage /backup                      # a private folder for the lists' files
ttreecmp.read SRC A && ttreecmp.read COPY B && ttreecmp.compare A B - || echo 'not compared'
for k in "${!TTREECMP_VERDICT[@]}"; do  # (empty when it was not compared)
    ttreecmp.why "$k"
    echo "${SRC[k]}: ${REPLY:-the copy is whole}"
done
tjob.end
```

What it does not see: contents that differ in files of one size, times, rights and owners.

## Calls

`ttreecmp.read` wants an open job with a staging folder and no batch waiting; `ttreecmp.compare` runs in the open
job (a cancel works) or, without one, at once.

| Call | What | Status |
|---|---|---|
| `ttreecmp.read ITEMS M` | the manifest of the absolute paths in the array ITEMS, run at once as batches of the open job of [tjob](../tjob/README.md) (a cancel works): `M_r` the items, `M_x` per item (`''`, `gone`, `unreadable`, `error`), per entry `M_i` (its item), `M_p` (its path relative to the item, `''` the item itself), `M_k` (find's `%y` letter: `f` `d` `l` `p` `s` `b` `c` …; `-` gone meanwhile), `M_z` (a file's size, `?` not known); `REPLY` the entries | 1 cancelled, 2 a bad M or ITEMS (not a name, not absolute, ending in `/`, twice, one inside another; nothing run), 3 no open job, batches waiting, no staging folder; M is emptied first, so after any status but 0 it is empty |
| `ttreecmp.compare [-a MAX] A B P` | item k of manifest A (the source) against item k of B (its copy), P what this job placed (`P_i` an item number, `P_p` a path relative to it in normal form, `.` the whole item; `-` in P's place: all of B), MAX the pairs of B's items checked for being one file (20000; below 0: no check, nothing `alike`): `TTREECMP_VERDICT[k]` `''` complete, else its reasons; `TTREECMP_EXTRA[k]` the copy's entries the source lacks (information only); `TTREECMP_DIFF_ITEM` / `TTREECMP_DIFF_PATH` / `TTREECMP_DIFF_KIND` each entry that differs (its item, its relative path, `m` missing in the copy, `k` another kind, `s` another size, `u` a size not known, `x` only in the copy); `TTREECMP_FILES` the complete items' non-folder entries, `TTREECMP_FOLDERS` their folders bottom-up; `REPLY` the complete items | 1 cancelled (in a job), 2 no P, a bad name or MAX, not the same item count, or a bad P: `P_i` and `P_p` of other lengths or sparse, an item number out of range or not plain, a path empty, with a `/` at an end, `//`, or a `.` or `..` part |
| `ttreecmp.why K` | `REPLY` = `TTREECMP_VERDICT[K]` in words (`2 missing in the copy; 1 of another size in the copy`) | 1 K is not a number |
| `ttreecmp.findPrints` | does a `find` here write NUL-ended names by `-printf` (asked once a session, in an open job with a staging folder) | 0 yes, 1 no, or it cannot be asked |

A name given (ITEMS, M, A, B, P) must not begin with `__tc`.

Results, read-only for the caller, of the last compare: `TTREECMP_VERDICT`, `TTREECMP_EXTRA`, `TTREECMP_FILES`,
`TTREECMP_FOLDERS`, `TTREECMP_DIFF_ITEM`, `TTREECMP_DIFF_PATH`, `TTREECMP_DIFF_KIND`; all empty when it did not
end with status 0. Every other variable is private.

How the lists are read, what decides, and what each reason means:
[kfm's README](../fv.fm/README.md#verify-and-errors), until this one has it.

## Tests

`bash kcl/ttreecmp/tests/tests.sh`; the large test of the compare is still in kfm's suite
(`kcl/fv.fm/fileops/tests/022_Verify.sh`).
