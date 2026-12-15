# kfm stage 0 — CI probes

Stage 0 of [PLAN.md](PLAN.md) §11: the facts the laptop probes (Appendix A) could not settle,
measured on GitHub CI. Throwaway: the probe and the bench case live on a work branch; what they
find goes into the tables below, the ledger (`fm_ledger.json`, findings FM-P*) and the stages
that depend on them (1, 4, 5, 6, 10, 15–20).

| part | where | what it settles |
|---|---|---|
| 0-1 listing | `.github/ci/fmprobe.sh` (every ci.yml row) | stage 1's shape vs today's `getEntriesInfo`: time and equal output (§5.2) |
| 0-2 sort, glob order | the same | the `sort -z` threshold (§5.3); the `LC_ALL=C GLOBSORT=` pin; Q6's locale orders |
| 0-3 tools | the same | GNU / BSD / busybox differences for §6.3–6.7; the Windows link mode (S11, Q16); sibling links in one tree and a second link pass (Q16-b) |
| 0-4 shell-out | the same, inside `script(1)` | §7.2's `trap : INT` around a child, the stty round trip, Ctrl+S and Ctrl+O as keys (§8.4) |
| 0-6 stty fields | the same, from 0-4's files | which `stty -a` fields differ from before `initVideo`: in raw mode, during each child, at the end (fv.video's restore) |
| 0-5 row painter | `tools/bench` suite `fmpanel` (bench.yml) | the panel painter's cost beside F-1 (§4.3, §9.1, stage 6) |

## Running

The probe runs on every ci.yml row right after `readprobe.sh`, with the bash of that row (ubuntu
host, the docker rows through `linux.sh` as root in the kb copy of the tree, macOS `bash` =
Homebrew's, FreeBSD as root, Git-bash `$GBASH`, MSYS2 `/usr/bin/bash`, Cygwin through
`cygwin.sh`). It never fails the job: exit 0, the work bounded by `timeout -k 10 170` (a bash
watchdog where no `timeout` exists), fixtures in a `mktemp -d` under `RUNNER_TEMP` (`/tmp` in
the containers and the VM), removed at the end. A short gate keeps the run quick:

```bash
gh workflow run ci.yml --ref BRANCH -f suites=kcl/tdirectory
gh workflow run bench.yml --ref BRANCH -f only="linux macos windows" -f sides="cur=pointer" -f suites=fmpanel -f rounds=3
gh run view RUN --log | grep 'fm probe:'
```

Locally (smoke only, laptop timings mean nothing): `FMPROBE_TMP=DIR FMPROBE_SIZES="200 1500"
FMPROBE_SORT="2000 5000" FMPROBE_BIGMB=16 bash .github/ci/fmprobe.sh`; `FMPROBE_ONLY="01 04"`
picks sections.

## Reading the lines

Every line starts with `fm probe:`. `stderr:` lines are a section's first two error lines.

| line | fields |
|---|---|
| header | `bash`, `os` (`uname -s`, `/msys` or `/cygwin` from `/proc/version`), `uid` (0 = root: the 0444 rows below mean less), `stat=-c` (GNU) / `-f` (BSD), `cp=gnu\|bsd\|busybox(path)`, `script=lin\|bsd\|none`, `timeout`, `T` (the fixture dir) |
| `0-1 n=N` | N entries listed (10 % directories, some sizes, 6 odd names: space, leading `-`, newline, TAB, `été.txt`, `日本.txt`); `today` = `tdirectory.getEntriesInfo`; `fast1` = the stage-1 shape with one `stat` over all relative names (`cd` in the `$( )`, one inlined loop); `fast2k` = the same in slices of 2 000 names (`entriesStat`'s slice); `eq=yes` = all five arrays of `fast1` equal today's and `fast2k`'s equal `fast1`'s (else `NO(fields)`); `odd=6/6` = the odd names found. `SHORT` = a short `stat` answer. n=100 000 only on Linux when 10k today took under 3 s |
| `0-2 sort n=N` | random keys (`RANDOM=42`): `sparse` = `s[key·M+i]=i` + `"${s[@]}"`; `sortz` = `printf '%020d\t%d\0'` + `LC_ALL=C sort -z` + `mapfile -d ''` + strip (the whole fm path); `eq` = the same order. Sizes 10k / 30k / 100k (100 000 skipped where 30k sparse took over 2 s); on the Windows runtimes 10k / 30k / 50k / 70k (the re-run; n ≥ 50k skipped when the previous sparse took over 8 s). **The threshold** is the N where `sortz` < `sparse` |
| `0-2 glob … pinned=` | a child bash with `LC_ALL` (en_US.UTF-8, else C.UTF-8) and `GLOBSORT=-mtime` exported lists 9 names inside `local LC_ALL=C GLOBSORT=`; `ok` = `Makefile README.md Zed _x a-b a.txt ab b.txt é.txt` (bytes) |
| `0-2 glob LOCALE order (Q6)` | the same names under `local GLOBSORT=` only: that locale's collation (glibc, musl, macOS, FreeBSD, Cygwin) |
| `0-2 glob unpinned` | no pin at all: on bash ≥ 5.3 the exported `-mtime` must show (mtimes are set in another order); on 5.1 / 5.2 the locale order again |
| `0-3 tools` | `stdbuf=yes\|no\|broken`; `sort-z`; `find-print0`; `find-printf`; `mv-n=rcN,kept\|CLOBBERED,src-stays\|gone` (`mv -n A B` with B present); `rm=--one-file-system\|-x\|none` |
| `0-3 cp -RPpv` | rc of `cp -R -P -p -v -- s d/` and its first output line (paths as `W`): busybox has no `-v` if rc ≠ 0. `cp -R s/ d: d/s=… d/in=…`: `d/s=dir` = GNU (the directory itself), `d/in=dir` = BSD (the contents) |
| `0-3 mv-over-0444` | `mv` / `cp` of a new file over a 0444 one (rc, content: Q15 / S5); `fold` = `[[ -e casename ]]` after `: > CaseName` in the fixture dir; `dev:` `stat %d` of the fixture dir, `/`, the tree (and `/tmp` on Windows) |
| `0-3 cp -v N MiB` | one generated (non-sparse) file copied by `cp -R -P -p -v` into a pipe: `line@` = its `-v` line's arrival, `end@` = cp's end. `plain` = no wrapper; then `stdbuf -oL` (or `script -q /dev/null` = a pty, on macOS: SIP drops the `DYLD_` of `stdbuf` for `/bin/cp`). `before-data` = the line came before the copy (GNU), `at-end` = after the data or buffered (plain into a pipe is always buffered), `too-fast` = cp under 50 ms |
| `0-3 links` (Windows) | `env` = the step's `MSYS` / `CYGWIN`; `ln-unset` = `ln -s d u` with both unset (`dir` = a deep copy); `ln-native` = abs / rel / broken links made with `winsymlinks:nativestrict` (`none` = refused: no right to make native links); then `cp -R -P -p` of each with both unset and with nativestrict: `rcN:link\|dir\|file\|none` |
| `0-3 xlink` (Windows, re-run) | one tree `t/` = `a_dir/ z_dir/ a_link -> z_dir` (before its target by name) `z_link -> a_dir` (after it) `b_link -> missing`, made with nativestrict (`src-mode=native`; else the runtime's default, `src-mode=default`). Then one `cp -R -P -p` of `t` with `MSYS` / `CYGWIN` unset and one with nativestrict; then `2pass`: on the nativestrict copy each link removed and made again with `ln -s "$(readlink SRC)"` under nativestrict. Per link `kind:readlink:ok\|dangling` (`dir` = a deep copy, `none` = absent); `win:` = what `cmd /c dir /a:l` lists in that directory: `SYMLINKD` (a directory symlink), `SYMLINK` (a file symlink), `JUNCTION`, `none` |
| `0-6 stty` (re-run) | the `stty -a` fields that differ from the state before the first `initVideo` (`x = y` → `x=y`, BSD headings dropped), as `was[…] now[…]` or `none`: `raw` (after `initVideo`), `child.fg/bg/bgr` (read by each child, after `doneVideo`), `end` (after the last `doneVideo`); `g=same` or `DIFF i:a>b` per `stty -g` field |
| `0-4 pty` | `SKIP` without `script(1)` (Git-bash). Else, inside `script`'s pty: `raw-ixon=off` (fv.video's raw mode); `ctrlS` / `ctrlO` / `any` / `after` = the key fv.drivers read for 0x13, 0x0f, `x`, `q` (`none` = lost: the tty took it); then three shell-outs, each `doneVideo`, `trap : INT`, a child that reports SIGINT (else ends after 5 s, rc 3), `trap - INT`, `initVideo`: `fg` = a foreground command, `bg` = `&` + `wait $pid` (looped while the wait is cut by the trap: `wait1` is the first wait's rc), `bgr` = `( trap - INT; exec child ) &` + wait. `X=INT` / `X=noINT`, `X-rc`, `X-parent=alive`, `X-mode=cooked` (stty during the child = before `initVideo`); `reraw=same` (raw mode after the re-inits = after the first init); `final=same` (stty after the last `doneVideo` = before the first `initVideo`); `alt:` counts of `ESC[?1049h` / `l` in the typescript (5 / 5 expected) and `ctrlO-switch=1` (the main-screen view's switch went out) |

## Laptop smoke run (2026-12-16; runs and ends, not timings)

* Git-bash 5.3.15, small sizes: every section ran and ended (5 s); 0-1 `eq=yes odd=6/6`; glob
  pinned ok; `ln-native=none` (the laptop user may not make native links: rc 1 "Operation not
  permitted"; the CI runner is an elevated admin); 0-4 SKIP (no `script`).
* Cygwin 3.6 bash 5.2.21 (`CYGWIN=disable_pcon`), 0-4: `ctrlS=kbCtrlS ctrlO=kbCtrlO`, `fg=INT
  rc=130`, **`bg=noINT rc=3 wait1=130`**, `bgr=INT rc=130`, every parent alive, `reraw=same
  final=same`, `?1049h=5 ?1049l=5 ctrlO-switch=1`. A non-interactive bash starts a `&` child with
  SIGINT ignored, which the child cannot undo; `( trap - INT; exec CMD ) &` restores it. And a
  trapped SIGINT cuts `wait $pid` short (rc 130): the wait must loop while the pid lives. Both for
  stage 10, if CI agrees.
* `tools/bench/bench.sh --rounds 1 --n 2 cur=. -- fmpanel`: all four cases ran, the check pass
  clean; `# writes` per first paint: F-1 10, cols 14, lines 10; per Down: cols 3, lines 1.

## Results

ci.yml run 49654006452 (branch `perf-fm`, commit 0e0c132; 15 probe rows, 221 lines, no `stderr:`
line, no row cut by the bound: the longest probe took ~77 s, a Linux row with the 100k listing)
· bench.yml run 49654014639 (`fmpanel`, 11 rows, rounds 3, no `!!`). Times in seconds unless said.

Header facts: uid 0 on the docker and FreeBSD rows (the 0444 rows say nothing there); `cp` is
BSD `/bin/cp` on **both** macOS rows (gnubin is appended at the end of PATH); the macOS bsd row
has no `timeout` (the probe's watchdog ran); Fedora 44 and Git-bash have no `script(1)`.

### 0-1 listing (today / fast1 / fast2k)

| row | 1 006 | 10 006 | 100 006 | eq / odd |
|---|---|---|---|---|
| ubuntu host | 0.087 / 0.023 / 0.023 | 0.845 / 0.200 / 0.236 | 9.07 / 2.01 / 3.45 | yes / 6 |
| alpine 5.1 | 0.103 / 0.031 / 0.031 | 0.963 / 0.289 / 0.331 | 10.66 / 3.20 / 7.79 | yes / 6 |
| alpine 5.2 | 0.101 / 0.031 / 0.031 | 0.998 / 0.301 / 0.340 | 10.37 / 3.14 / 7.01 | yes / 6 |
| alpine 5.3 | 0.147 / 0.042 / 0.042 | 1.443 / 0.399 / 0.433 | 15.20 / 4.30 / 8.40 | yes / 6 |
| debian 13 | 0.126 / 0.029 / 0.029 | 1.252 / 0.283 / 0.337 | 12.78 / 3.08 / 7.52 | yes / 6 |
| ubuntu 22.04 | 0.148 / 0.036 / 0.036 | 1.449 / 0.336 / 0.398 | 14.96 / 3.68 / 8.15 | yes / 6 |
| ubuntu 24.04 | 0.110 / 0.025 / 0.025 | 1.082 / 0.251 / 0.283 | 11.03 / 2.59 / 5.24 | yes / 6 |
| fedora 44 | 0.088 / 0.021 / 0.021 | 0.878 / 0.195 / 0.221 | 9.37 / 1.95 / 3.43 | yes / 6 |
| macOS bsd | 0.138 / 0.049 / 0.044 | 1.219 / 0.449 / 0.456 | — | yes / 6 |
| macOS gnu | 0.108 / 0.040 / 0.043 | 1.121 / 0.468 / 0.551 | — | yes / 6 |
| FreeBSD clean | 0.111 / 0.038 / 0.035 | 1.108 / 0.333 / 0.363 | — | yes / 6 |
| FreeBSD gnu | 0.079 / 0.025 / 0.025 | 0.738 / 0.230 / 0.253 | — | yes / 6 |
| Git-bash | 0.346 / 0.118 / 0.119 | 3.120 / 0.968 / 1.169 | — | yes / 6 |
| MSYS2 | 0.271 / 0.112 / 0.118 | 2.516 / 0.931 / 1.064 | — | yes / 6 |
| Cygwin | 0.178 / 0.069 / 0.071 | 1.653 / 0.535 / 0.653 | — | yes / 6 |

`fast1` is 3–4.5× faster than today on Linux, 2.4–3.3× on macOS, FreeBSD and Windows; output equal
and every odd name present on all 15 rows. No E2BIG: one `stat` of 100 006 relative names worked on
all 8 Linux rows. `fast2k` costs 10–20 % more than `fast1` at 10k but **1.7–2.4× more at 100k**:
the probe sliced with `${nm[@]:o:2000}`, which walks the array from its start each time (the same
quadratic trap tdirectory's comment names for `${a[@]:off:3}`).

### 0-2 sort (sparse / sort -z) and glob order

| row | 10k | 30k | 100k | crossover |
|---|---|---|---|---|
| ubuntu host | 0.066 / 0.122 | 0.949 / 0.357 | 14.27 / 1.22 | 10k–30k |
| alpine 5.1 | 0.081 / 0.168 | 0.765 / 0.531 | 13.83 / 1.92 | 10k–30k |
| alpine 5.2 | 0.080 / 0.179 | 0.772 / 0.560 | 13.32 / 1.86 | 10k–30k |
| alpine 5.3 | 0.138 / 0.201 | 1.102 / 0.618 | 25.62 / 2.13 | 10k–30k |
| debian 13 | 0.119 / 0.145 | 1.059 / 0.444 | 28.61 / 1.51 | 10k–30k |
| ubuntu 22.04 | 0.158 / 0.203 | 1.606 / 0.619 | 20.96 / 2.08 | 10k–30k |
| ubuntu 24.04 | 0.101 / 0.120 | 0.913 / 0.365 | 26.42 / 1.26 | 10k–30k |
| fedora 44 | 0.069 / 0.140 | 1.059 / 0.436 | 31.74 / 1.43 | 10k–30k |
| macOS bsd | 0.078 / 0.234 | 0.746 / 0.726 | 13.14 / 2.43 | ≈ 30k |
| macOS gnu | 0.186 / 0.210 | 0.708 / 0.710 | 9.36 / 2.30 | ≈ 30k |
| FreeBSD clean | 0.089 / 0.172 | 0.994 / 0.517 | 16.94 / 1.74 | 10k–30k |
| FreeBSD gnu | 0.079 / 0.148 | 0.703 / 0.449 | 15.76 / 1.49 | 10k–30k |
| Git-bash | 0.204 / 0.859 | 1.595 / 2.668 | — | > 30k |
| MSYS2 | 0.202 / 0.976 | 1.896 / 3.012 | — | > 30k |
| Cygwin | 0.110 / 0.531 | 1.169 / 1.697 | — | > 30k |

`eq=yes` on every row. **Glob pin: `pinned=ok` on all 15 rows** (exported `LC_ALL=en_US.UTF-8`,
exported `GLOBSORT=-mtime`). On the bash 5.3 rows the unpinned order is reversed (GLOBSORT is live
there), on 5.1 / 5.2 it is the locale order, so the pin is not vacuous. (Probe slip: every file got
the same mtime — `i++` ran inside `$( )` — so `-mtime` fell back to the reverse name order; fixed
in the re-run, where the 5.3 rows show the real mtime order: see the re-run below.)

Locale orders for Q6 (`en_US.UTF-8` everywhere):

| libc / runtime | order |
|---|---|
| bytes (`LC_ALL=C`) | `Makefile README.md Zed _x a-b a.txt ab b.txt é.txt` |
| glibc (ubuntu, debian, fedora) | `a-b ab a.txt b.txt é.txt Makefile README.md _x Zed` (punctuation ignored first) |
| musl (alpine) | the byte order (musl collates by bytes) |
| macOS, FreeBSD | `_x a-b a.txt ab b.txt é.txt Makefile README.md Zed` |
| Git-bash, MSYS2, Cygwin | `_x a.txt ab a-b b.txt é.txt Makefile README.md Zed` (Windows word sort: `-` ignored) |

### 0-3 tools

`sort -z`, `find -print0` and `stdbuf` (present and printing) on every row; `find -printf` on
every row but macOS.

| row | cp `-v` line | `mv -n` over a file | rm flag | `cp -R s/ d` | mv / cp over 0444 | fold | devices T / / / tree | `-v` line: plain / wrapped |
|---|---|---|---|---|---|---|---|---|
| ubuntu host | GNU `'s' -> 'd3/s'` | rc 0, kept | `--one-file-system` | `d/s` | 0 / 1 | no | one | at end / before data (stdbuf) |
| alpine 5.1–5.3 | GNU | rc 0, kept | `--one-file-system` | `d/s` | 0 / 0 (root) | no | one | **before data / before data** |
| debian 13, ubuntu 22.04, fedora 44 | GNU | rc 0, kept | `--one-file-system` | `d/s` | 0 / 0 (root) | no | one | at end / before data |
| ubuntu 24.04 | GNU | **rc 1, kept** | `--one-file-system` | `d/s` | 0 / 0 (root) | no | one | at end / before data |
| macOS bsd, gnu | BSD `s -> d3/s` | rc 0, kept | `-x` | **`d/in` (contents)** | 0 / 1 | **yes** | one | at end / **at end** (pty: after the data) |
| FreeBSD clean, gnu | BSD | rc 0, kept | `-x` | **`d/in`** | 0 / 0 (root) | no | **three** | 4 ms copy: too fast (ZFS block cloning) |
| Git-bash | GNU | rc 0, kept | `--one-file-system` | `d/s` | 0 / 1 | yes | T = tree; `/` = `/tmp` (C:) differ | at end (427 ms) / before data |
| MSYS2 | GNU | rc 0, kept | `--one-file-system` | `d/s` | 0 / 1 | yes | one | at end / before data |
| Cygwin | GNU | rc 0, kept | `--one-file-system` | `d/s` | 0 / **0** (admin ACL) | yes | one | at end / before data |

`mv -n` never clobbered and never removed the source; only its rc differs (coreutils 9.4 on
ubuntu 24.04: 1 on a skip). No row runs busybox `cp` / `rm` / `mv` (the alpine rows install
coreutils): busybox stays untested.

### 0-3 links (Windows runtimes; `MSYS` and `CYGWIN` unset in all three steps)

| row | `ln -s` unset | `ln -s` nativestrict abs / rel / broken | `cp -R -P` unset abs / rel / broken | `cp -R -P` nativestrict abs / rel / broken |
|---|---|---|---|---|
| Git-bash | deep copy (dir) | link / link / link | rc 0 dir / rc 1 / rc 1 | **link / link / link** |
| MSYS2 | deep copy (dir) | link / link / **refused** | rc 0 dir / rc 1 / (no source) | link / **rc 1** / (no source) |
| Cygwin | **link** | link / link / **refused** | rc 0 link / rc 0 link / (no source) | link / **rc 1** / (no source) |

The runner may make native links (elevated). MSYS2's and Cygwin's runtime refuse a nativestrict
link whose target does not exist (a broken link cannot be made, and a relative link copied into a
directory where its target is absent fails); Git-bash's runtime makes them. Cygwin's default mode
(unset) copies links as links; the re-run's `win:` shows their kind for directory links: Windows
sees junctions (0-3 xlink below).

### 0-4 shell-out on a pty

Identical on all 13 rows that ran (ubuntu host, alpine 5.1 / 5.2 / 5.3, debian 13, ubuntu 22.04 /
24.04, macOS bsd / gnu, FreeBSD clean / gnu, MSYS2, Cygwin; SKIP: Git-bash, Fedora 44 — no
`script`), except the stty column:

| check | result |
|---|---|
| raw mode | `-ixon` |
| Ctrl+S, Ctrl+O, `x`, `q` | `kbCtrlS`, `kbCtrlO`, `kbChar`, `kbChar` (after two re-inits) |
| fg: a foreground child | got SIGINT, rc 130, parent alive |
| bg: `CMD &` + `wait $pid` | **no SIGINT** (child ended by itself, rc 3); the first `wait` returned **130** while the child ran on |
| bgr: `( trap - INT; exec CMD ) &` + looped wait | got SIGINT, rc 130; first wait 130 too |
| stty during the child / after re-init / at the end | cooked = before / raw same / same — **macOS both rows: during the child and at the end DIFF** (raw after re-init same): the re-run's 0-6 names the field, `pendin` (below) |
| alternate screen | `?1049h` 5, `?1049l` 5, the Ctrl+O switch sent |

### 0-5 row painter (bench `fmpanel`, ms, median of 3)

| row | F-1 80×24 | cols paint / +init | lines paint / +init | cols / lines down | F-1 200×50 | 200×50 cols / lines paint | 200×50 cols / lines down |
|---|---|---|---|---|---|---|---|
| ubuntu host | 16.70 | 25.15 / 28.67 | 20.49 / 24.04 | 3.95 / 3.53 | 29.57 | 45.90 / 37.53 | 4.02 / 3.53 |
| alpine 5.1 | 33.19 | 50.26 / 58.08 | 39.92 / 47.89 | 6.99 / 6.25 | 61.15 | 95.54 / 78.10 | 7.17 / 6.26 |
| alpine 5.2 | 26.09 | 39.65 / 45.74 | 31.56 / 37.73 | 6.01 / 5.36 | 46.45 | 71.48 / 58.89 | 5.96 / 5.32 |
| alpine 5.3 | 24.25 | 35.91 / 41.38 | 28.77 / 33.93 | 5.29 / 4.66 | 43.02 | 66.13 / 54.09 | 5.19 / 4.67 |
| debian 13 | 23.99 | 36.17 / 41.45 | 28.81 / 34.66 | 5.44 / 4.94 | 43.82 | 67.37 / 56.05 | 5.50 / 4.89 |
| ubuntu 22.04 | 18.04 | 25.90 / 29.34 | 21.23 / 24.74 | 4.17 / 3.85 | 32.30 | 47.09 / 39.33 | 4.24 / 3.89 |
| fedora 44 | 23.53 | 35.37 / 40.71 | 29.24 / 34.55 | 5.13 / 4.70 | 44.65 | 69.11 / 57.31 | 5.25 / 4.71 |
| macOS | 16.60 | 23.95 / 26.82 | 19.31 / 23.45 | 3.39 / 3.20 | 28.29 | 43.52 / 36.49 | 3.59 / 3.15 |
| Git-bash | 26.67 | 38.67 / 44.97 | 31.05 / 38.30 | 5.92 / 5.38 | 45.77 | 68.58 / 55.31 | 6.33 / 5.54 |
| MSYS2 | 38.12 | 57.93 / 66.82 | 46.51 / 55.72 | 8.48 / 7.49 | 65.06 | 104.16 / 84.50 | 8.48 / 7.44 |
| Cygwin | 40.36 | 60.51 / 70.65 | 48.91 / 58.98 | 8.77 / 7.97 | 69.54 | 109.10 / 89.55 | 8.96 / 8.05 |

On every row: lines / F-1 = 1.16–1.23 at 80×24 (1.24–1.29 at 200×50), cols / F-1 = 1.42–1.51
(1.53–1.57); lines is 17–20 % cheaper than cols for a paint and ~10 % for a Down. The prototype's
paints include filling the size / date caches (two `printf` per shown entry) and composing the rows.
The `lines` prototype cuts the name column by characters (`${s:0:w}`), not by cells: right for the
bench's names, not for wide ones (stage 6 cuts by cells before composing).

## Re-run (Q16-b, the macOS stty, the Windows threshold)

ci.yml run 49657398309 (branch `perf-fm`, commit 1274017; green; 15 probe rows, 242 lines, no
`stderr:` line; the Windows probes took 53–64 s with the larger sorts, inside the 170 s bound).
Sections 0-1, 0-3 tools and 0-4 repeat the first run's findings; only the new parts are listed.

### 0-2 sort on the Windows runtimes (sparse / sort -z)

| row | 10k | 30k | 50k | 70k | crossover |
|---|---|---|---|---|---|
| Git-bash | 0.202 / 0.862 | 1.565 / 2.673 | 6.743 / 4.490 | 15.79 / 6.21 | ≈ 40k |
| MSYS2 | 0.198 / 0.964 | 1.878 / 2.986 | 5.417 / 5.048 | 10.72 / 6.99 | 40k–50k |
| Cygwin | 0.207 / 0.894 | 1.538 / 2.777 | 6.723 / 5.201 | 16.33 / 7.05 | 40k–50k |

`eq=yes` everywhere. Interpolated at 40k (sparse ∝ n^2.1–2.9 between 30k and 50k, `sort -z`
linear): Git-bash 3.6 / 3.6, MSYS2 3.4 / 4.0, Cygwin 3.5 / 4.0 — **40 000 is the Windows
threshold** (sparse never slower there). The non-Windows rows moved a little: **macOS** at 30k is now
sparse 1.003 / 0.959 vs `sort -z` 0.840 / 0.841 (both rows; the first run had them equal), so its
crossover lies between 20k and 30k (interpolated at 20k: ~0.45 / ~0.53); Linux and FreeBSD stay
10k–30k on all 10 rows.

### 0-2 glob with distinct mtimes

`pinned=ok` on all 15 rows again. Unpinned, the bash 5.3 rows (ubuntu host, alpine 5.3, fedora 44,
macOS both, FreeBSD both, Git-bash, MSYS2) now list `README.md a-b b.txt Makefile _x a.txt Zed é.txt
ab` — the exported `GLOBSORT=-mtime` order, neither name nor locale order. The pin holds against a
real reorder.

### 0-3 xlink (Q16-b)

| row | source made with nativestrict | `cp -R -P` unset | `cp -R -P` nativestrict | second pass (`ln -s` from `readlink`, nativestrict) |
|---|---|---|---|---|
| Git-bash | a, z: links, Windows `SYMLINKD`; b: dangling link, `SYMLINK` | **rc 1**: a, z **deep copies** (dirs), b absent; no reparse point | rc 0: a, z links resolving, b dangling; `SYMLINKD` / `SYMLINKD` / `SYMLINK` | rc 0: the same as nativestrict |
| MSYS2 | a, z: links, `SYMLINKD`; **b refused** | rc 0: a, z **deep copies** | rc 0: a, z links resolving, `SYMLINKD` | rc 0: a, z links, `SYMLINKD` |
| Cygwin | a, z: links, `SYMLINKD`; **b refused** | rc 0: a, z links resolving in Cygwin, **Windows sees `JUNCTION`** | rc 0: a, z links resolving, `SYMLINKD` | rc 0: a, z links, `SYMLINKD` |

* readlink is `z_dir` / `a_dir` / `missing` everywhere a link exists: relative targets survive.
* The in-tree case passed on all three rows with nativestrict, `a_link` included. The probe cannot
  tell whether `cp` met `a_link` before `z_dir`: GNU `cp` may read a directory in inode order, and
  the fixture made both directories before the links. What fails (first run, 0-3 links) is a link
  whose target is absent at the destination when `cp` makes it: a relative link copied without its
  target (`rel -> d`, rc 1 on MSYS2 / Cygwin) and any dangling link (cannot even be made there).
* The second pass made correct directory links (`SYMLINKD`, relative, resolving) on all three rows,
  once the data was in place.
* With `MSYS` unset, Git-bash and MSYS2 turn links into deep copies (Git-bash rc 1 because the
  dangling one fails); Cygwin's default copies them as links, but Windows programs see junctions
  (a junction holds an absolute path).

### 0-6 stty fields (the macOS DIFF)

| rows | raw (expected) | during each child | at the end |
|---|---|---|---|
| Linux (7 rows with `script`), MSYS2, Cygwin | `was[echo icanon ixon discard=^O lnext=^V quit=^\ susp=^Z …] now[-echo -icanon -ixon discard=<undef> …]` | `none`, `g=same` | `none`, `g=same` |
| FreeBSD clean, gnu | the same (+ `dsusp`, `status` undefined) | `none`, `g=same` | `none`, `g=same` |
| **macOS bsd, gnu** | the same as FreeBSD | **`was[-pendin] now[pendin]`**, `g=DIFF 3:lflag=5cb>lflag=200005cb` | **the same, only `pendin`** |

The only field that differs after `doneVideo` is `pendin` (lflag bit 0x20000000), and only on
macOS. Every flag fv.video changes (echo, icanon, ixon, the five control characters) is restored on
every row. `pendin` is a status bit the Darwin tty sets on its own when `icanon` is switched back on
(input queued in raw mode is to be retyped at the next canonical read); `stty` restoring `-pendin`
together with `icanon` cannot keep it clear, and the next canonical read clears it. **Verdict: not an
fv.video restore bug**; a stty comparison on macOS ignores `pendin` (stage 10's pty test).

## Settled values

| question | value | evidence |
|---|---|---|
| stage 1's shape | `cd` + relative names in one `stat` (no E2BIG at 100k on Linux), one inlined loop: 3–4.5× today on Linux, 2.4–3.3× elsewhere, equal output with the odd names on 15 rows | 0-1 |
| stage 1's slices | slice by index, never by `${a[@]:off:n}`: the probe's slices cost 1.7–2.4× at 100k. With index slicing, 2 000 per slice costs ~10–20 % over one call at 10k | 0-1 `fast2k` |
| `sort -z` threshold | **20 000** on Linux, FreeBSD and macOS (Linux / FreeBSD: crossover 10k–30k on all 10 rows in both runs; macOS: equal at 30k in the first run, `sort -z` 12–16 % faster at 30k in the re-run, ~equal at 20k); **40 000** on Git-bash, MSYS2, Cygwin (sparse wins at 30k by 0.9–1.1 s, loses at 50k by 0.4–2.3 s; equal or sparse ahead at 40k) | 0-2 sort, both runs |
| the glob pin | `local LC_ALL=C GLOBSORT=` holds against exported `LC_ALL` and `GLOBSORT` on every row, also against a real `-mtime` reorder (re-run) | 0-2 glob |
| Q6 data | four collations differ (glibc, musl = bytes, BSD / macOS, Windows): a case-insensitive F9 order cannot borrow the locale and be the same everywhere | 0-2 glob |
| no-clobber finish | `mv -n` keeps the target on every row; the rc is 0 or 1 by coreutils version, so a late conflict is the staged item still there after the `mv` | 0-3 |
| delete flags | GNU `--one-file-system` (glibc, musl-with-coreutils, Windows runtimes), BSD `-x` (macOS, FreeBSD); busybox untested | 0-3 |
| trailing slash | BSD `cp -R s/ d` copies the contents: sources are always passed without a trailing slash | 0-3 |
| progress lines | GNU + glibc: block-buffered into a pipe, line before the data with `stdbuf -oL`; GNU + musl: before the data even unwrapped; BSD (macOS): after the data even on a pty; FreeBSD: unmeasured. Line format differs (GNU quotes) | 0-3 `cp -v` |
| S11 / Q16 | Git-bash: nativestrict makes every link (dangling ones as file symlinks). MSYS2, Cygwin: nativestrict refuses a dangling link and a link whose target is absent at the destination when it is made; a tree whose link targets are inside it copied correctly in one pass (`SYMLINKD`, relative). Unset: Git-bash and MSYS2 deep-copy, Cygwin makes links Windows sees as junctions | 0-3 links, 0-3 xlink |
| Q16-b second pass | after the data, `ln -s "$(readlink SRC)"` under nativestrict makes correct relative directory links (`SYMLINKD`) on all three runtimes; dangling links stay impossible on MSYS2 / Cygwin | 0-3 xlink |
| fv.video's restore | every flag it sets is restored on all 13 pty rows; macOS differs only in `pendin`, a status bit the Darwin tty sets itself when `icanon` comes back: not a bug; stty comparisons on macOS ignore `pendin` | 0-6 |
| dosShell's child | a `&` child never sees Ctrl+C; use a foreground child, or `( trap - INT; exec CMD ) &` with `wait` looped while the pid lives (a trapped INT returns the first `wait` early, rc 130) | 0-4 on 13 rows, both runs |
| Ctrl+S, Ctrl+O | arrive as keys under bash's per-read mode switch on every pty row (terminals themselves: the live check) | 0-4 |
| painter | one `writeLines` of composed rows (lines), names cut by cells before composing; cols cost 1.2–1.3× more. Neither meets `fm.paint ≤ 15 ms` (host: lines 20.5 ms, F-1 16.7 ms); `fm.down ≤ 4 ms` holds for lines on the Linux host and macOS (3.2–3.5 ms) | 0-5 |
