# kcl/tformat — numbers for people

A kklass **static** class with three members: a number with thousands commas and
a size in bytes in a short and in a full form. A kcl unit of its own (no FPC
class); [kfm](../fv.fm/README.md) shows its totals and its statistics with it.

```bash
source /path/to/kbool/kbool.sh
kk.uses tformat

tformat.thousands 1234567       # RESULT=1,234,567
tformat.fileSize 1234567        # RESULT=1.1 MB
tformat.fileSizeFull 1234567    # RESULT=1,234,567 bytes (1.1 MB)
s="$(tformat.fileSize 2048)"    # 2.0 KB — $( ) works, but forks
```

| Member | Result | Notes |
|---|---|---|
| `thousands N` | `1,234,567` | N: an optional `-` and ASCII digits, of any length (the digits are text here) |
| `fileSize BYTES` | `1 byte`, `12 bytes`, `1.2 KB` … `EB` | 1024 a step; one decimal, cut and not rounded: 1048575 is `1023.9 KB` |
| `fileSizeFull BYTES` | `1,234,567 bytes (1.1 MB)` | under 1024 as `fileSize` |

BYTES is ASCII digits, 0 … 9223372036854775807. Leading zeros are dropped
(`007` is `7`, never octal).

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract): values
come back in `RESULT`, a direct call prints nothing; a malformed call (not one
argument, not a number, a size above 2^63 - 1) is rc 2 and `RESULT=''` and
prints nothing; `set -eu` clean; no fork. The decimal point is `.` and the
group separator `,` in every locale. A script that may run in a subshell and
wants the value in `RESULT` only redirects the call
(`tformat.thousands "$n" >/dev/null`).

## Tests

`bash kcl/tformat/tests/tests.sh`
