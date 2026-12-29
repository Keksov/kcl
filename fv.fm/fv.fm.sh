#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.sh}../../kbool.sh" || return
kk.unit fv.fm || return $__kk_unit_rc

# fv.fm — kfm, a two-panel file manager on the fv.* text UI (README.md; plan
# and owner decisions FM-D..: kcl/docs/dev/fm/PLAN.md, the § of the comments).
# The application TFmApp (§4.2) with two panels side
# by side, a one-row command line and the function-key bar (the NC / MC
# layout, no menu bar: X6), `fv.fm.main` (the face bin/kfm calls) with the
# headless options, Tab, F10 / Alt+X and Ctrl+C as a key (FM-D14).
#
#   fv.fm.main [--fv-headless [--fv-keys FILE] [--fv-size WxH] [--fv-out FILE]
#              [--fv-times FILE]] [--cwd-file FILE] [--] [DIR1 [DIR2]]
#
# Without a DIR both panels open in the last session's folders, the side
# active then ("the settings" below); nothing kept: $PWD.
#
# The layout (H rows): rows 0 … H-3 the desktop with the two panels (TWindow
# frames titled with their folder, each holding a TFilePanel), row H-2 the
# command line (the prompt `DIR$` of the active panel, a TFmPrompt, and the
# TCmdLine right of it: "the command line" below, stage 11),
# row H-1 the key bar (a TStatusLine: `1Help 2Menu 3View 4Edit 5Copy
# 6RenMov 7Mkdir 8Delete 9PullDn 10Quit`; F1-F9 post the commands cmFmHelp
# cmFmUserMenu cmFmView cmFmEdit cmFmCopy cmFmRenMov cmFmMkdir cmFmDelete
# cmMenu (cmFmView and cmFmEdit are handled since stage 12: fv.fm._open; so is
# Shift+F4, a key-only binding of cmFmNew, and cmFmMkdir and cmFmDelete since
# stage 14: fv.fm._mkdir, fv.fm._delete — which deletes since stage 17 —, and
# cmFmCopy since stage 18: fv.fm._copy, which takes cmFmRenMov and Shift+F6's
# cmFmRename too since stage 20; cmFmHelp, cmFmUserMenu and cmMenu since stage
# 21: fv.fm._mcmd, fv.fm._menu); F10 and Alt+X post cmQuit.
#
# The panels (X9): the left one shows DIR1, the right one DIR2 (default
# DIR1). A panel is a TListViewer over the panel model (stage
# 4, "the panel model" below: the listing read in slices, `..`, the sort
# modes, dirs first, the hidden filter, marks and focus kept by name). Its
# List is the model's display-ordered names (_dn) and its Marks the model's
# mirror (_mk); its rows are drawn by the row painter of stage 6 ("the panel
# painter" below: full / brief modes, the column titles and the mini status
# in two views of their own, per-row colours, names cut by cells), so a
# control character or an invalid UTF-8 byte in a name reaches the terminal
# as `?` only.
#
# Name order (§5.3, FM-D6): the glob's, in bytes. fv.fm.main sets a global
# `GLOBSORT=` once (bash 5.3 imports GLOBSORT from the environment and an
# imported value sorts only after the shell's first assignment of it — so
# never a `local GLOBSORT=`, whose restore on return would switch the
# imported value on) and fv.fm._read pins the collation with a guarded
# `local LC_ALL=C` around the lister calls (a readonly LC_ALL is left alone:
# kcl README §1.6).
#
# Ctrl+C (FM-D14, §7.3) is a key, as in Midnight Commander: fv.fm._main sets
# FV_VIDEO_CTRLC=key (a local; a readonly one is left alone), so fv.video's
# initVideo undefines the tty's intr character in its raw-mode stty (no fork
# of ours; the saved stty -g puts it back on every exit path): a typed Ctrl+C
# is the byte 0x03 = kbCtrlC, no SIGINT, ISIG on or not, and under the kitty
# protocol its report is the key too. TFmApp.HandleEvent takes it (NCC
# counts it): it empties the command line (stage 11; later stages: a
# dialog closed, a job cancelled) and never quits. A SIGINT from outside
# (`kill -INT`) still quits with the terminal restored (130), as SIGTERM and
# SIGHUP do (143 / 129): fv.video's traps, which also run the caller's own
# INT / TERM / HUP handlers and put them back — kfm sets no trap. Headless
# (--fv-headless) a 0x03 in the key file is the key; a SIGINT is the
# caller's business (its trap, else the default: 130). Not probed yet: the
# Windows console runtimes without a pty (a native console under conhost or
# Windows Terminal; a VM probe is due before stage L, with "count SIGINT as
# the key" as the fallback for those runtimes only). With a TUI already on
# when fv.fm.main is called (FV_VIDEO_ON) the option cannot apply: Ctrl+C
# then stays that TUI's interrupt.
#
# Status (fv.fm.main's rc, bin/kfm's exit): 0 quit (F10, Alt+X); 255 bad
# options, a DIR that is not a folder, no terminal, a running fv application,
# or the key input ended before a quit (one line on stderr but for the
# last); 130 / 129 / 143 SIGINT / SIGHUP / SIGTERM (fv.video's, the terminal
# restored).
#
# Navigation (stage 7, "navigation" below): TFilePanel.HandleEvent takes
# the panel's own keys before TListViewer's (§8.1: Enter, Ctrl+PgUp / PgDn,
# Ctrl+R, Ctrl+U, Alt+., Alt+F1 / F2 on the Windows runtimes, a double click;
# the WordStar maps and Ins / Space on `..` refused); a folder that cannot be
# read is a message box and the panel stays; a window title and the prompt
# follow the folder (fv.fm._push).
#
# Path checks (stage 13, "physical path checks" below): the join rule (S1)
# and the physical tests every writing operation asks first — the jail
# KFM_JAIL (S8), into itself (S6), never a delete target (S7).
#
# The job runner (stage 15, "the job runner" below): what stages 17-20 run
# their tools with — batches of argv run one after the other (C locale, stdin
# /dev/null, links as links, waited for by pid), a staging folder only the
# job's own mkdir made, the pre-scan (batches of find), the TFmProgress box
# polled from TFmApp's Idle / GetEvent (display only), cancel (Esc, Ctrl+C,
# [Cancel]: the tool's tree killed, the staging folder removed) and a
# watchdog per job for kfm's own end. F8 reaches it since stage 17.
#
# Verify and errors (stage 16, "verify and errors" below): a tree's manifest
# (jobManifest — find -printf or find + stat run as the runner's batches,
# NUL-separated, their stdout in a file of the job's staging folder),
# the compare of a source's and a copy's manifests (mfCompare: a verdict
# per item, the verified files and folders a move may remove), the error
# list (errNew / errAdd / errEnd) and its TFmErrors box ([Retry failed]
# through a hook, errRetry). F8's delete uses the error list (stage 17).
#
# Delete (stage 17, "delete" below): F8, after its questions, runs
# fv.fm.delItems over the confirmed entries' paths — each re-checked at the
# job's start (its folder still the one the question was asked in, the jail,
# never `.` / `..` / a root / a folder holding the panel, the kind the
# question saw), the pre-scan, batches of `rm -rf [--one-file-system | -x]
# -- ITEMS…` (the flag probed once a session; without one a mount point
# inside is asked about), every item still there afterwards in the error
# list (Retry: the same answers), both panels read again.
#
# The menu and the key list (stage 21, "the menu" below): F9 (cmMenu) makes a
# TMenuBar over row 0 for one run and removes it; its commands call the
# functions the keys call (fv.fm._mcmd). F1 is a list of the keys, F2 says
# there is no user menu yet.
#
# Settings (stage 21, "the settings" below): each panel's list, order, reverse,
# folders first and dot files, read once at the start and written when one
# changes; the two folders and the active side, written then and when the
# session ends (KFM_SETTINGS names the file; headless: off without it). The
# others have a box, one a group (stage 25b, the menu `Options`, "the settings
# box" below): the programs of F3 and F4.
#
# Bookmarks (stage B4, "bookmarks" below): Ctrl+D shows the menu of a TBookmarks
# (kcl/fv.bookmarks), a unit that is loaded at the first Ctrl+D only.
#
# Copy (stage 18, "copy" below): F5 asks where (an input line with a
# history, the other panel's folder in it) and runs fv.fm.copyItems: each
# item checked (the jail, never into itself), one question about what the
# target has already (stage 19, "conflicts" below: overwrite, skip, older,
# each; folders are merged), `cp -R -P -p` into the job's staging folder in the target, the items
# of a failed batch compared with their copies (nothing cut short is
# placed), links nativestrict could not make made afterwards, then `mv -n`
# into the target, `mv -f` over a file the question was about and that is still
# that file; a cancel before that leaves the target as it was. Every
# batch runs in the held target folder.
#
# Move (stage 20, "move" below): F6 and Shift+F6 (rename) run fv.fm.moveItems,
# the copy's own checks, question and finish; an item a rename can take is
# renamed, any other copied, compared, and only then its source deleted.
#
# Conventions (as the other fv units): locals `__fvm_*`, globals `__FV_FM_*`,
# the panels' arrays `__FMFV_<N>_*` (fv.views refuses List names that start
# with _fv / __fv); the views by reserved names (fv.views._newReserved:
# `__fvfmapp`, `__fvfmapp__fvfmw0`, …), so fv.fm.main in a bash of yours
# never meets a view of yours; fork-free on every path but the listing's
# `stat` (tdirectory's) and a size / mtime sort of more than SZT entries or
# of keys the sparse sort cannot take (one `sort`: fv.fm._sortz),
# and the writing keys' tools (F7's mkdir; the job runner's, listed there:
# in a poll only a chained batch's start; F8's rm flag probe, once a session:
# fv.fm._delRx) and the settings folder's mkdir when it is missing
# (fv.fm._cfgSave); set -eu clean; names
# and options compared with `[ "$a" = "$b" ]` (nocasematch). Friend uses (the
# same framework): fv.views' __FV_VW_IMPL (the elision table: TFmApp's,
# TCmdLine's, TFmProgress's and TFmErrors's bodies are registered there,
# as fv.dlg's and fv.serve's), __FV_VW_LIVE, __FV_VW_EOF, __FV_VW_AX /
# __FV_VW_AY (a double click's cell), _newReserved, _virt, _lvEvent;
# fv.app's _appEvent, _progIdle, _progGetEvent; fv.dialogs' _dlgEvent
# (TFmErrors' too: Esc / Enter / the buttons); fv.video's _gu (the
# locale scope of the entry point); fv.views' __FV_VW_TOPVIEW, fv.drivers'
# __FV_DR_PEND and __FV_DR_DD, and a key FmPr in the data of the view that runs
# (fv.fm._press).

# (kproc: the job runner's tools and their tree, by pid)
kk.uses kklass_pascal fv.app fv.msgbox fv.dialogs fv.histlist tdirectory tpath tformat kproc || return
# lazy image: in kfm's own image (`kk.image fv.fm`) the classes every start
# loads (kklass LAZY_PLAN §7.9, option (c))
kk.lazy --eager --own TFmApp TFmWindow TFilePanel TFmBar TFmPrompt TCmdLine TInputLine TApplication TDesktop TBackground TWindow TFrame TListViewer TStatusLine || return

# ---- state ----------------------------------------------------------------------
# NCC       the kbCtrlC keys TFmApp.HandleEvent took (a test's view)
# APP       the application while fv.fm.main runs ('' otherwise)
# CMD       the command line (TCmdLine); W[] / P[] the panels' windows / panels
#           (index 0 left, 1 right)
# The panel model, per panel N (0 left, 1 right; §5.1), plain data:
# __FMFV_<N>_name/_kind/_size/_mtime/_mode  the listing (tdirectory's chunk
#           API; getEntriesInfo's five arrays), in the glob's byte order, and
#           `..` appended LAST (kind d, empty details) unless the folder is a
#           root (tpath.isRoot): UP[N] = its index ('' none; fv.fm._isUp is
#           the test). _dir is entriesBegin's state
# __FMFV_<N>_ld     entry index -> 1 for a link (kind l) to a folder (`-d`,
#           once per read), 2 for a link to nothing (`-e` fails): kind stays
#           l for the painter, dirs first takes a 1 as a folder
# __FMFV_<N>_ord    the display order: indices into the five (`..` first)
# __FMFV_<N>_dn     the display names, _dn[k] = _name[_ord[k]]: the panel's
#           TListViewer List (the painter reads _ord and _name)
# __FMFV_<N>_marks  the marks, keyed by NAME (assoc; value 1, '' = unmarked):
#           the truth; holds only names shown (fv.fm._view drops the rest);
#           an unmarked name may stay with the value '': test `= 1`
# __FMFV_<N>_mk     its mirror, display index -> 1: the panel's Marks.
#           Rebuilt O(n) by fv.fm._view, else changed one row at a time
#           (fv.fm._markAt). TListViewer's own Ins / Space toggle only the
#           mirror: TFilePanel.SelectItem (fv.fm._pSel) goes through _markAt
# MCN[N] / MSZ[N]  the marked entries of panel N and their bytes (a folder
#           adds 1 to MCN, to MSZ its counted size, if it has one), kept by
#           fv.fm._markAt / _markAll (fv.fm._mdelta) and rebuilt by _view; the
#           divider line's ` 123 bytes in 3 files ` (fv.fm._tot)
# __FMFV_<N>_fsz/_fdt  size / date strings per entry index (the painter
#           fills them for the rows it draws: fv.fm._fill), emptied by every
#           read; _fnm the same for a name that is not printable ASCII:
#           "W/O/" + its W-cell cut (fv.fm._cut; O 1 when fv.fm._odd);
#           _dsz a folder's counted bytes (Space: fv.fm._dset; `+` after
#           them: a part could not be read), emptied by every read too
# SORT[N]   name | ext | size | mtime | unsorted (name); REV[N] 1 reversed;
# DF[N]     1 directories first (X2); HID[N] 1 dot names shown (X1);
# MODE[N]   full | brief (X3: full; "the panel painter");
#           (fv.fm.main starts every session with these and INC at their
#           defaults)
# H[] / S[] the panels' column-title and mini-status views (TFmBar);
# PAD 1024 blanks; AT symbol -> 1024 of it (the painter's attribute runs)
# INC[N]    1 the last read was stopped (incomplete), 2 the folder could
#           not be listed (fv.fm._load's 0); D[N] its folder;
# SO        1 while fv.fm._pEvent draws a mini status: its entry row only
# QN / QP   the quick search (§8.2, "quick search" below): the panel being
#           searched ('' none) and its prefix; FOLD[N] '' unknown, 1 the folder
#           of panel N folds case, 0 not (fv.fm._fold; emptied by a read)
# FOC[N] / TOP[N]  the focused row and the top row (fv.fm._pull / _push
#           copy them from / to the panel's view; the keys leave them stale
#           until a model call pulls); __FMFV_drv the drive dialog's rows
# LZ[N]     1 while panel N's listing is a quick one: names and kinds are
#           there, an entry whose size, time and mode were not read yet has
#           the mode `?` ("details on demand" below); LZK[N] the page whose
#           rows were all read last; LZS[N] 1 the sizes and times are there all
#           the same (fv.fm._quick), only modes are not; LNG[N] 1 those of files
#           with a name too long to open were looked up (fv.fm._long); LZP 1 the last idle
#           tick read some: the next event read does not wait; LZB the entries a tick reads
# RDT / RDN the text of a read that takes long and its panel: shown in the
#           mini status's entry row (fv.fm._rdshow)
# Knobs: LAZ the entries from which a listing is a quick one ('': 64 on the
# Windows runtimes, never elsewhere; 0 never); SLICE the entries one
# entriesStat reads ('': 64 first, then as many as take about SLT, 200 ms);
# RDW the time after which a read shows how far it is (150 ms); SZT the entry
# count above which a size / mtime sort is one external `sort` (§5.3: 4000:
# bash's arrays are linked lists, keys that come at random walk them; tests
# change it); POLL
# the function called between two slices with N (rc 0 = stop; '' none). POLL
# must not dispatch events or draw: the read is half done then (_ord, _dn,
# _mk empty, the view's Range stale until fv.fm._push). The path checks
# ("physical path checks" below): KK[N] / KR[N] the key and status of panel
# N's S7 list __FMFV_<N>_kc (fv.fm._kc; a read empties KK[N])
# IDL the reads without an event in a row (fv.fm._appRead), TQN how many
# make kfm quiet, TQ the wait of a quiet read
declare -g __FV_FM_IDL=0 __FV_FM_TQN=20 __FV_FM_TQ=0.25
declare -g __FV_FM_NCC=0 __FV_FM_APP='' __FV_FM_CMD='' __FV_FM_SLICE='' __FV_FM_SZT=4000 \
    __FV_FM_POLL=fv.fm._pollEsc __FMFV_0_dir='' __FMFV_1_dir=''
declare -ga __FMFV_0_kc __FMFV_1_kc
declare -ga __FV_FM_KK=('' '') __FV_FM_KR=('' '') __FV_FM_LZ=(0 0) __FV_FM_LZK=('' '') __FV_FM_LZS=(0 0) __FV_FM_LNG=(0 0)
declare -g __FV_FM_LAZ='' __FV_FM_LZP=0 __FV_FM_LZB=32 __FV_FM_SLT=200000 __FV_FM_RDW=150000 __FV_FM_RDT='' __FV_FM_RDN=''
__FMFV_0_kc+=() __FMFV_1_kc+=()
declare -ga __FV_FM_W __FV_FM_P __FMFV_0_name __FMFV_0_kind __FMFV_0_size __FMFV_0_mtime __FMFV_0_mode \
    __FMFV_1_name __FMFV_1_kind __FMFV_1_size __FMFV_1_mtime __FMFV_1_mode __FMFV_0_ord __FMFV_0_dn __FMFV_0_mk \
    __FMFV_0_fsz __FMFV_0_fdt __FMFV_1_ord __FMFV_1_dn __FMFV_1_mk __FMFV_1_fsz __FMFV_1_fdt __FMFV_0_ld __FMFV_1_ld \
    __FMFV_0_fnm __FMFV_1_fnm __FMFV_0_dsz __FMFV_1_dsz __FMFV_drv __FV_FM_H __FV_FM_S
declare -ga __FV_FM_FOLD=('' '') __FV_FM_SORT=(name name) __FV_FM_REV=(0 0) __FV_FM_DF=(1 1) __FV_FM_HID=(1 1) __FV_FM_INC=(0 0) \
    __FV_FM_UP=('' '') __FV_FM_D=('' '') __FV_FM_FOC=(0 0) __FV_FM_TOP=(0 0) __FV_FM_MODE=(full full) __FV_FM_MCN=(0 0) __FV_FM_MSZ=(0 0)
# The command line (stage 11, "the command line" below): PRM the prompt view;
# PR its text, PW its cells, PK what it was made of (the cache key); LW
# fv.fm._lcut's cells; CX 1 after Ctrl+X (the prefix); HLI the history list
# of fv.histlist (in-session), HI the string shown by Alt+P / Alt+N (-1 the
# line's own text, kept in HD); ST / SN a command's status and the panel whose
# mini status shows it until the next key; CWF the --cwd-file, CWD the
# folder last written to it; OLD[N] panel N's folder before its last change
# (`cd -`)
declare -g __FV_FM_PRM='' __FV_FM_PR='' __FV_FM_PW=0 __FV_FM_PK='' __FV_FM_LW=0 __FV_FM_CX='' __FV_FM_HLI=250 __FV_FM_HI=-1 \
    __FV_FM_HD='' __FV_FM_ST='' __FV_FM_SN='' __FV_FM_CWF='' __FV_FM_CWD='' __FV_FM_UPT=''
declare -ga __FV_FM_OLD=('' '')
declare -gA __FMFV_0_marks __FMFV_1_marks __FV_FM_AT
declare -g __FV_FM_PAD __FV_FM_SO='' __FV_FM_QN='' __FV_FM_QP=''
printf -v __FV_FM_PAD '%1024s' ''
__FMFV_0_fnm+=() __FMFV_1_fnm+=() __FMFV_0_dsz+=() __FMFV_1_dsz+=() __FMFV_drv+=() __FV_FM_H+=() __FV_FM_S+=() __FV_FM_AT+=()
__FV_FM_W+=() __FV_FM_P+=() __FMFV_0_name+=() __FMFV_0_kind+=() __FMFV_0_size+=() __FMFV_0_mtime+=() __FMFV_0_mode+=()
__FMFV_1_name+=() __FMFV_1_kind+=() __FMFV_1_size+=() __FMFV_1_mtime+=() __FMFV_1_mode+=() __FMFV_0_marks+=() __FMFV_1_marks+=()
__FMFV_0_ord+=() __FMFV_0_dn+=() __FMFV_0_mk+=() __FMFV_0_fsz+=() __FMFV_0_fdt+=()
__FMFV_1_ord+=() __FMFV_1_dn+=() __FMFV_1_mk+=() __FMFV_1_fsz+=() __FMFV_1_fdt+=() __FMFV_0_ld+=() __FMFV_1_ld+=()
# The job runner (stage 15, "the job runner" below). Its functions alone write what
# this paragraph names. Who runs a job reads JRC, JL, JLB, JSP, JE, JZ and JX here; the
# rest, and any change, by a call ("The API" there; tests/001_Contract.sh looks). JR the job (keys there);
# per batch b: JO[b] its first word in JA (every batch's words), JN[b] its
# word count, JW[b] its weight (entries), JQ[b] its kind (fv.fm._jadd), JLF[b] who
# gets its lines (fv.fm.jobAdd -l; '' none), JRC[b] its status, JST[b] / JEN[b] the polls it started and ended in; JL[] the kept
# lines, JLB[] their batches; per scanned item k: JE[k] / JZ[k] / JX[k] its
# entries, bytes, another device inside; JI / JIP the scanned items' indexes
# and paths; JSP the splitter's starts; JK the counter of the names the runner makes
# (`.kfm-job-…`, `.kfm-mf-…`, `m-K`). Knobs: JSB
# stdbuf ('' detect once, 0 no, 1 yes), JPF `find -printf` ('' probe once,
# 0, 1), JMN / JMB the splitter's limits (200 items, 65536 bytes), JLMAX the
# lines kept (1000), JTICK a function the headless run calls after each poll
# ('' none), JPS non-empty: a cancel reads the tree with ps (the tests' seams).
# Stage 16 ("verify and errors" below): JOF[b] the file batch b's stdout goes
# to (fv.fm.jobAdd -o; '' the pipe), JLV[b] 1 when it is read while the batch runs (fv.fm._jlive); JPV the manifest's `find -printf` ('' probe once, 1: its
# exact format works, else not; the scan's JPF says less); JSF the stat
# flavour ('' probe once, 0 none, 1 GNU -c, 2 BSD -f); VR[k] / VF / VD the
# last compare's verdicts, verified files and folders bottom-up; the error list EP / EM / ET (paths, kfm's reasons, the
# tools' messages), EH the retry hook, ERI the items a retry runs over, EIN 1
# while a retry runs, EPX the list's row of each path (`k` + the path); EX
# the JL index of errAdd (fv.fm._eidx: EXN the lines in it, EXL the last);
# VE[k] the last compare's extras (information); __FMFV_err the error
# dialog's rows; JWP / JWE a last job's watchdog still at work after jobEnd
# (its pid, the time by which it ends: the next one waits for it). Stage 17
# ("delete" below): JRX the
# rm flag that keeps rm on its file system ('' probe once a session, `-` none,
# `?` the probe could not run: unproven, probed again at the next F8, else
# `--one-file-system` or `-x`: fv.fm._delRx), JRP `--preserve-root=all` where
# that rm takes it (else `-`); per batch JCD[b] / JCH[b] the folder it runs in
# and the fd that folder must be (jobAdd -c, fv.fm._jcd; '' none); DYF the fds
# a delete holds for its Yes answers (fv.fm._delYdrop); FDP the folder of the
# fd paths (/dev/fd; a seam); DNOTE the note under F8's question (what a cancel
# does), DNOX the one added where a mount point cannot be seen (no device
# source: JPF 0, JSD not 1 or 2); JSD the stat that reads a device (''
# probe once, with JRX: fv.fm._delRx; 0 none, 1 GNU `stat -c %d`, 2 BSD
# `stat -f %d`), the scan's source where find has no -printf; per scan
# batch JSI[b] / JSN[b] its first item (into JI) and their count, JZC[b] the
# item starts it printed (fv.fm.jobScan, fv.fm._jrec)
declare -g __FV_FM_JRX='' __FV_FM_JRP='' __FV_FM_FDP=/dev/fd \
    __FV_FM_DNOTE='It cannot be undone. A cancel stops it: what is deleted by then is gone, the rest stays.' \
    __FV_FM_DNOX='kfm cannot tell here whether a folder holds a mount point (another file system): what is on it would be deleted too.'
declare -gA __FV_FM_JR=([st]=idle) __FV_FM_JB=([dlg]='') __FV_FM_EPX=() __FV_FM_EX=()
declare -gA __FV_FM_HP
__FV_FM_HP+=()
# Stage 18 ("copy" below): VI / VP / VC the last compare's entries that differ
# (fv.fm.mfCompare: item, relative path, class m k s u x); per batch BTX[b] the
# text of the box's item row while it has no progress line (fv.fm._jshow); JB the job's box:
# dlg, t0-t2, s0-s2 the dialog, its rows and their texts; title; late
# (fv.fm._jblate); say, lines (fv.fm._jbsay); pcur the progress line it shows; last, drawn the time
# of the last poll and drawing (us), epolls the polls after an event; rsz the
# resizes seen, redo 1 a dialog to be made anew; HLC the history
# list of F5's target line (fv.histlist, in-session); CVM the scanned entries
# above which cp runs without -v on the Windows runtimes (fv.fm.copyItems);
# CPN[] the last copy's notes (shown in a box: what is no item's failure); CPG
# 1 cp is GNU's ('' probe once a session: fv.fm._cpGnu); per batch JCK[b] 1:
# jobAdd -k, JHO[b] / JHC[b] / JHF[b] the function of its -P / -p / -q. Stage 19 ("conflicts" below): JIF what reads a file's identity (''
# probe once a session, fv.fm._cfPr: 0 none, 1 find, 2 stat -c, 3 stat -f), JIE
# the form of its line. What the hooks of a batch (fv.fm.jobAdd -P, -p, -q)
# have to know, by the batch's number, written after its jobAdd (a batch of a run
# starts only after the function that added it, fv.fm._jwork's, is done; else only by
# fv.fm.jobRun): BTF[b] the folder of T it is to run in, below the held one ('' that
# one; an `rm`'s: the one with the copies), BLF[b] the file for its look at the files an
# `mv -f` replaces (fv.fm._cfB), or an `rm` of stage 20 at its own (fv.fm._mvDw)
declare -ga __FV_FM_BTF __FV_FM_BLF
__FV_FM_BTF+=() __FV_FM_BLF+=()
# Stage 20 ("move" below): BSH[b] the held source folder (a key of the
# move's __fvmc_sh) and BSF[b] the folder below it that its `./NAME` operands are
# in ('' that folder: fv.fm._jmsrc). BSP, set in a batch's process only: what its
# operands are put after there (fv.fm._jmsrd; '' they stay as they are). BMN / BMB the
# most names, and bytes of them, in one batch of a finish (fv.fm._cfB) or of a
# move's deletes (fv.fm._mvDw, fv.fm._mvRw). MVN 1 mv takes --no-copy; MVT the flag (-T, -h, none) by which it takes
# its target for a name, MVL 1 one that is a link to a folder too ('' probe
# once a session: fv.fm._mvFl); MNI Linux' mount table
declare -ga __FV_FM_BSH __FV_FM_BSF
__FV_FM_BSH+=() __FV_FM_BSF+=()
declare -g __FV_FM_BSP='' __FV_FM_BMN=200 __FV_FM_BMB=65536 __FV_FM_MVN='' __FV_FM_MVT='' __FV_FM_MVL=0 __FV_FM_MNI=/proc/self/mountinfo
declare -ga __FV_FM_VI __FV_FM_VP __FV_FM_VC __FV_FM_BTX __FV_FM_CPN __FV_FM_JCK
__FV_FM_VI+=() __FV_FM_VP+=() __FV_FM_VC+=() __FV_FM_BTX+=() __FV_FM_CPN+=() __FV_FM_JCK+=()
declare -g __FV_FM_JIE='^-?[0123456789]+ [0123456789]+ ([0123456789]+) -?[0123456789]+(\.[0123456789]*)? .*\|.'
declare -g __FV_FM_HLC=251 __FV_FM_CVM=50 __FV_FM_CPG=''
declare -ga __FV_FM_JA __FV_FM_JO __FV_FM_JN __FV_FM_JW __FV_FM_JQ __FV_FM_JRC __FV_FM_JST __FV_FM_JEN __FV_FM_JL __FV_FM_JLB \
    __FV_FM_JE __FV_FM_JZ __FV_FM_JX __FV_FM_JSP __FV_FM_JI __FV_FM_JIP __FV_FM_JOF __FV_FM_VR __FV_FM_VE __FV_FM_VF __FV_FM_VD \
    __FV_FM_EP __FV_FM_EM __FV_FM_ET __FV_FM_EH __FV_FM_ERI __FMFV_err __FV_FM_JCD __FV_FM_JCH __FV_FM_DYF \
    __FV_FM_JSI __FV_FM_JSN __FV_FM_JZC __FV_FM_JLV __FV_FM_JLF __FV_FM_JHO __FV_FM_JHC __FV_FM_JHF
declare -g __FV_FM_JK=0 __FV_FM_JSB='' __FV_FM_JPF='' __FV_FM_JFG='' __FV_FM_JTF=$(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 502 ? 50000 : 5000 )) __FV_FM_JMN=200 __FV_FM_JMB=65536 __FV_FM_JLMAX=1000 __FV_FM_JTICK='' __FV_FM_JPS='' \
    __FV_FM_JPV='' __FV_FM_JIF='' __FV_FM_JSF='' __FV_FM_JSD='' __FV_FM_JFD='' __FV_FM_EIN=0 __FV_FM_EXN=0 __FV_FM_EXL='' __FV_FM_JWP='' __FV_FM_JWE=0
__FV_FM_JA+=() __FV_FM_JO+=() __FV_FM_JN+=() __FV_FM_JW+=() __FV_FM_JQ+=() __FV_FM_JRC+=() __FV_FM_JST+=() __FV_FM_JEN+=()
declare -g __FV_FM_JWK=0
# NK the counter of the names kfm's engines make for themselves (`.kfm-rx-PID-K`,
# `.kfm-mv-…`, `.kfm-ren-…`, `.kfm-vw-…`, `n-K` and `p-K` in the job's own folder)
declare -g __FV_FM_NK=0
__FV_FM_JL+=() __FV_FM_JLB+=() __FV_FM_JE+=() __FV_FM_JZ+=() __FV_FM_JX+=() __FV_FM_JSP+=() __FV_FM_JI+=() __FV_FM_JIP+=()
__FV_FM_JOF+=() __FV_FM_VR+=() __FV_FM_VF+=() __FV_FM_VD+=() __FV_FM_EP+=() __FV_FM_EM+=() __FV_FM_ET+=() __FV_FM_EH+=()
__FV_FM_ERI+=() __FV_FM_VE+=() __FMFV_err+=() __FV_FM_JCD+=() __FV_FM_JCH+=() __FV_FM_DYF+=() __FV_FM_JSI+=() __FV_FM_JSN+=() __FV_FM_JZC+=() __FV_FM_JLV+=() __FV_FM_JLF+=()
__FV_FM_JHO+=() __FV_FM_JHC+=() __FV_FM_JHF+=()

# Stage 21 ("the menu" below): VER kfm's version (bin/kfm prints its own copy
# before the load); KM what fv.fm._appGetEvent changes in the keys it reads:
# `menu` while the menu runs, `keys` while the key list does, '' else;
# __FMFV_keys the key list's rows. ("the settings" below): CFG the settings
# file of the running session ('' off), CFGRO 1 read only, CFGE 1 a failed
# write was told; UID a user id in EUID's place (a test's seam); KF[N] / KA the
# folders and the active side the file holds
declare -g __FV_FM_VER=0.1 __FV_FM_KM='' __FV_FM_CFG='' __FV_FM_CFGRO='' __FV_FM_CFGE='' __FV_FM_UID=''
declare -ga __FMFV_keys __FV_FM_KF=('' '')
declare -g __FV_FM_KA=''
__FMFV_keys+=()
# (the settings table's programs: PGV F3's, PGE F4's; CFGU the file's unknown
# lines, CFGF[KEY] a line left as it is for root, CFGP[KEY] a value pending,
# CFGW why the last write failed)
# (CFGH the file's first line, by which a file of kfm's that is cut short is told)
declare -g __FV_FM_PGV='' __FV_FM_PGE='' __FV_FM_CFGW='' __FV_FM_CFGH='# kfm settings (written by kfm): one key=value per line'
declare -ga __FV_FM_CFGU=()
declare -gA __FV_FM_CFGF=() __FV_FM_CFGP=()
# ("bookmarks" below): BK the session's list ('' until the first Ctrl+D)
declare -g __FV_FM_BK=''
# (the last mouse press, fv.fm._press: PRV the modal view it came to, PRC its cell
# and buttons, PRW the microseconds kfm has waited for input since, '' too many)
declare -g __FV_FM_PRV='' __FV_FM_PRC='' __FV_FM_PRW=''

# The screen ("the screen" below): MINW x MINH the smallest screen kfm works
# on (both 0, a test's hook: no cover, boxes at the desktop's own size); COVER
# 1 while the cover is up, CVK what it says; MOFF 1 a resize closes the open
# menu; ELL the mark of a cut, DOTS the one of work going on (fv.fm._ell).
# TF the file of --fv-times in the running session ('' none: fv.fm._tmark)
declare -g __FV_FM_MINW=40 __FV_FM_MINH=12 __FV_FM_COVER=0 __FV_FM_CVK='' __FV_FM_MOFF=0 __FV_FM_ELL='…' __FV_FM_DOTS='…' __FV_FM_TF=''

# ---- the classes ------------------------------------------------------------------
# TFmApp : TApplication — kfm's application (§4.2). InitStatusLine: the key
# bar. InitDesktop: the extent less the command line's row and the key
# bar's. HandleEvent: Tab and Ctrl+C first, then TApplication's; the prompt
# drawn again when the active panel changed. The bodies are registered in
# fv.views' __FV_VW_IMPL (fv.dlg's TDlgApp does the same): no kklass
# dispatch per event. Idle / GetEvent: TProgram's, and while a job's
# dialog runs its polls (stage 15, "the job runner" below)
class TFmApp : TApplication
    public
        nofields override proc InitStatusLine
        nofields override proc InitDesktop
        nofields override proc HandleEvent
        nofields override proc Idle
        nofields override func GetEvent
end
TFmApp.InitStatusLine() { fv.fm._initStatus "$this" || return; }
TFmApp.InitDesktop() { fv.fm._initDesktop "$this" || return; }
TFmApp.HandleEvent() { fv.fm._appEvent "$this" "$@" || return; }
TFmApp.Idle() { fv.fm._appIdle "$this" || return; }
TFmApp.GetEvent() { fv.fm._appGetEvent "$this" "$@" || return; }
build TFmApp

# TFmWindow : TWindow — a panel's window: GetPalette the blue window's 8
# entries + the app palette's 16-23 (the panel colours: fv.fm._colors);
# GetTitle the folder, a long one cut from the left with `…`
class TFmWindow : TWindow
    public
        nofields override func GetPalette
        nofields override func GetTitle
end
TFmWindow.GetPalette() { fv.fm._wPal "$this" || return; }
TFmWindow.GetTitle() { fv.fm._wTitle "$this" "$@" || return; }
build TFmWindow

# TFilePanel : TListViewer — a panel (§4.2): Dir its folder, Num its model's
# N; its List the model's display names (_dn), its Marks the model's mirror
# (_mk), its Painter fv.fm._paint (no Draw override: rule 4 kept);
# GetPalette the panel colours (fv.fm._pPal); HandleEvent TListViewer's,
# then the mini status drawn again when the focus moved; SelectItem the mark
# toggle through the model (fv.fm._pSel: Ins; Space is fv.fm._space's)
class TFilePanel : TListViewer
    public
        var Dir
        var Num
        nofields override func GetPalette
        nofields override proc HandleEvent
        nofields override proc SelectItem
end
TFilePanel.GetPalette() { fv.fm._pPal "$this" || return; }
TFilePanel.HandleEvent() { fv.fm._pEvent "$this" "$@" || return; }
TFilePanel.SelectItem() { fv.fm._pSel "$this" "$@" || return; }
build TFilePanel

# TFmBar : TView — a panel's column titles (Part h, one row) or its mini
# status (Part s, two rows: the divider line and the focused entry); Num the
# panel's N; the panel colours (fv.fm._pPal)
class TFmBar : TView
    public
        var Num
        var Part
        nofields override proc Draw
        nofields override func GetPalette
end
TFmBar.Draw() { fv.fm._barDraw "$this" || return; }
TFmBar.GetPalette() { fv.fm._pPal "$this" || return; }
build TFmBar

# TFmPrompt : TView — the command line's prompt (§7.1): `DIR$` of the
# active panel (PR, set by fv.fm._clShow, which also sizes this view to it),
# in colour 8 (TView has no palette: the app palette's entry 8)
class TFmPrompt : TView
    public
        nofields override proc Draw
end
TFmPrompt.Draw() { fv.fm._clDraw "$this" || return; }
build TFmPrompt

# TCmdLine : TInputLine — the command line (§7.1, stage 11) right of the
# prompt (its cell 0 is the blank after `$`). Never focused (the panels keep
# the focus, Q9): not selectable, so its text is drawn in its colour 5; TFmApp
# routes the keys to it (fv.fm._clRoute). GetPalette (FM-O3): all five on the
# app palette's entry 8, the prompt's (TInputLine's 19-21 are kfm's panel
# colours). HandleEvent: TInputLine's with sfSelected on for the call only
class TCmdLine : TInputLine
    public
        nofields override func GetPalette
        nofields override proc HandleEvent
end
TCmdLine.GetPalette() { fv.fm._clPal "$this" || return; }
TCmdLine.HandleEvent() { fv.fm._clEvent "$this" "$@" || return; }
build TCmdLine

# TFmHist : THistoryWindow — the command line's history list (Alt+H, stage
# 11): GetPalette a gray dialog's history window (fv.fm._hPal: kfm's panel
# colours sit on the app palette's 16-23, THistoryWindow's own 19-25);
# HandleEvent: Ctrl+C closes it as Esc does (Q14), else TWindow's
class TFmHist : THistoryWindow
    public
        nofields override func GetPalette
        nofields override proc HandleEvent
end
TFmHist.GetPalette() { fv.fm._hPal "$this" || return; }
TFmHist.HandleEvent() { fv.fm._hEvent "$this" "$@" || return; }
build TFmHist

# TFmProgress : TDialog — a job's progress dialog (stage 15, fv.fm._jdlg):
# HandleEvent: Ctrl+C ends it as Esc does (cmCancel: during a job Ctrl+C is
# cancel, §7.3), else TDialog's
class TFmProgress : TDialog
    public
        nofields override proc HandleEvent
end
TFmProgress.HandleEvent() { fv.fm._jEvent "$this" "$@" || return; }
build TFmProgress

# TFmErrors : TDialog — the end-of-job error list (stage 16, fv.fm._edlg):
# HandleEvent: Ctrl+C closes it as Esc does (Q14), else TDialog's
class TFmErrors : TDialog
    public
        nofields override proc HandleEvent
end
TFmErrors.HandleEvent() { fv.fm._eEvent "$this" "$@" || return; }
build TFmErrors

# TFmConflict : TDialog — a question of a copy (stage 19, fv.fm._cfDlg):
# HandleEvent: its buttons' commands and Ctrl+C end it, else TDialog's
class TFmConflict : TDialog
    public
        nofields override proc HandleEvent
end
TFmConflict.HandleEvent() { fv.fm._cfEvent "$this" "$@" || return; }
build TFmConflict

# TFmSettings : TDialog — the box of a group of settings (stage 25b,
# fv.fm._sbox): Valid also asks about a program's text (fv.fm._sbValid)
class TFmSettings : TDialog
    public
        nofields override func Valid
end
TFmSettings.Valid() { fv.fm._sbValid "$this" "$@" || return; }
build TFmSettings

# fv.fm._register — the bodies (IMPL: CLASS.METHOD -> body) into fv.views'
# elision table (at load, and again by fv.fm.main when any entry is not
# there or not ours)
declare -gA __FV_FM_IMPL=([TFmApp.InitStatusLine]=fv.fm._initStatus [TFmApp.InitDesktop]=fv.fm._initDesktop
    [TFmApp.HandleEvent]=fv.fm._appEvent [TFmPrompt.Draw]=fv.fm._clDraw [TCmdLine.GetPalette]=fv.fm._clPal
    [TCmdLine.HandleEvent]=fv.fm._clEvent [TFmHist.GetPalette]=fv.fm._hPal [TFmHist.HandleEvent]=fv.fm._hEvent
    [TFmWindow.GetPalette]=fv.fm._wPal [TFmWindow.GetTitle]=fv.fm._wTitle [TFilePanel.GetPalette]=fv.fm._pPal
    [TFilePanel.HandleEvent]=fv.fm._pEvent [TFilePanel.SelectItem]=fv.fm._pSel [TFmBar.Draw]=fv.fm._barDraw
    [TFmBar.GetPalette]=fv.fm._pPal [TFmApp.Idle]=fv.fm._appIdle [TFmApp.GetEvent]=fv.fm._appGetEvent
    [TFmProgress.HandleEvent]=fv.fm._jEvent [TFmErrors.HandleEvent]=fv.fm._eEvent
    [TFmConflict.HandleEvent]=fv.fm._cfEvent [TFmSettings.Valid]=fv.fm._sbValid)
fv.fm._register() {
    local __fvm_k
    for __fvm_k in "${!__FV_FM_IMPL[@]}"; do __FV_VW_IMPL[$__fvm_k]=${__FV_FM_IMPL[$__fvm_k]}; done
    # (TListViewer's broadcast row: the dispatch skips the panel for the rest)
    __FV_VW_BCAST[fv.fm._pEvent]='cmScrollBarChanged cmScrollBarClicked'
}
fv.fm._register

# ---- the bodies ---------------------------------------------------------------------
# TFmApp.InitStatusLine — the key bar on the last row (MC's labels, F1-F10,
# Alt+X a key-only binding of cmQuit); FV_STATUSLINE = it
fv.fm._initStatus() {
    local -n __fvm_d=${1}_data
    local __fvm_r=${RESULT-} __fvm_w=${__fvm_d[SizeX]:-0} __fvm_h=${__fvm_d[SizeY]:-0}
    if fv.views._newReserved "$1" fmkeys TStatusLine 0 "$(( __fvm_h - 1 ))" "$__fvm_w" "$__fvm_h" \
        '~1~Help' kbF1 cmFmHelp '~2~Menu' kbF2 cmFmUserMenu '~3~View' kbF3 cmFmView '~4~Edit' kbF4 cmFmEdit \
        '~5~Copy' kbF5 cmFmCopy '~6~RenMov' kbF6 cmFmRenMov '~7~Mkdir' kbF7 cmFmMkdir '~8~Delete' kbF8 cmFmDelete \
        '~9~PullDn' kbF9 cmMenu '~10~Quit' kbF10 cmQuit '' kbAltX cmQuit '' kbShiftF4 cmFmNew '' kbShiftF6 cmFmRename; then
        FV_STATUSLINE=$RESULT
    fi
    RESULT=$__fvm_r
}

# TFmApp.InitDesktop — rows 0 … H-3 (TProgram's leaves out the key bar's
# row; kfm the command line's too); FV_DESKTOP = it
fv.fm._initDesktop() {
    local -n __fvm_d=${1}_data
    local __fvm_r=${RESULT-} __fvm_by=$(( ${__fvm_d[SizeY]:-0} - 2 ))
    if (( __fvm_by < 0 )); then __fvm_by=0; fi
    if fv.views._newReserved "$1" desktop TDesktop 0 0 "${__fvm_d[SizeX]:-0}" "$__fvm_by"; then FV_DESKTOP=$RESULT; fi
    RESULT=$__fvm_r
}

# TFmApp.HandleEvent — first the quick search (fv.fm._qs: Ctrl+S, Alt+key,
# and every key / press while one runs), then a key or a press ends a
# command's status in the mini status (ST), then the command line's keys
# (fv.fm._clRoute, Q9). A Ctrl+X prefix (CX) lives for the next key that
# reaches fv.fm._clRoute only: a mouse event, a command (a paste, a resize)
# or a key the quick search took ends it. Tab: the other panel (the
# desktop's FocusNext; a panel's window would take Tab for its own
# controls). Ctrl+C: a key (FM-D14, Q14) that empties the command line (and
# ends a Ctrl+X) — taken here, before the panel's WordStar map makes it
# PgDn; counted in NCC (during a quick search it only ends the search:
# fv.fm._qs). Ctrl+O: the main screen until any key (fv.app.showMainScreen,
# §7.2; stage 10). Then TApplication's (the key bar's commands, cmQuit, a
# resize). After the event: the prompt follows the active panel
# (fv.fm._clShow)
fv.fm._appEvent() {
    local __fvm_w=$FV_EV_WHAT __fvm_rs=''
    if [[ $__fvm_w == evCommand && ${FV_EV_COMMAND-} == cmResizeApp ]]; then __fvm_rs=1; fi
    if [[ -n $__FV_FM_QN && ( $FV_EV_WHAT == evKeyDown || $FV_EV_WHAT == evMouseDown ) ]]; then fv.fm._qs "$1"
    elif [ "$FV_EV_WHAT" = evKeyDown ] && { [ "$FV_EV_KEY" = kbCtrlS ] || [[ $FV_EV_KEY == kbAlt* ]]; }; then fv.fm._qs "$1"; fi
    if [[ -n $__FV_FM_CX ]] && { [[ $__fvm_w == evMouse* || $__fvm_w == evCommand ]] || ! [ "$FV_EV_WHAT" = "$__fvm_w" ]; }; then __FV_FM_CX=''; fi
    if [[ -n $__FV_FM_ST && ( $FV_EV_WHAT == evKeyDown || $FV_EV_WHAT == evMouseDown ) ]]; then
        __FV_FM_ST=''
        fv.fm._qsBar "$__FV_FM_SN"
    fi
    if [ "$FV_EV_WHAT" = evKeyDown ] || { [ "$FV_EV_WHAT" = evCommand ] && [ "$FV_EV_COMMAND" = cmPasteText ]; }; then fv.fm._clRoute "$1"; fi
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        if [ "$FV_EV_KEY" = kbTab ]; then
            if [[ -n $FV_DESKTOP ]]; then fv.views.focusNext "$FV_DESKTOP" 0 || :; fi
            fv.views.clearEvent "$1"
        elif [ "$FV_EV_KEY" = kbCtrlC ]; then
            __FV_FM_NCC=$(( __FV_FM_NCC + 1 )) __FV_FM_CX='' __FV_FM_HI=-1
            if [[ -n $__FV_FM_CMD && -n ${__FV_VW_LIVE[$__FV_FM_CMD]-} ]]; then fv.fm._clSet ''; fi
            fv.views.clearEvent "$1"
        elif [ "$FV_EV_KEY" = kbCtrlO ]; then
            fv.app.showMainScreen || :
            fv.views.clearEvent "$1"
        fi
    fi
    if ! [ "$FV_EV_WHAT" = evNothing ]; then fv.app._appEvent "$1"; fi
    if [ "$FV_EV_WHAT" = evCommand ]; then
        # (stage 12: the key bar's commands the status line made of F3 / F4 / Shift+F4, stage 14: F7 / F8, stage 18: F5, stage 20: F6 / Shift+F6; or a click on it)
        case ${FV_EV_COMMAND-} in
            cmFmView) fv.fm._open view; fv.views.clearEvent "$1" ;;
            cmFmEdit) fv.fm._open edit; fv.views.clearEvent "$1" ;;
            cmFmNew) fv.fm._open new; fv.views.clearEvent "$1" ;;
            cmFmMkdir) fv.fm._mkdir; fv.views.clearEvent "$1" ;;
            cmFmDelete) fv.fm._delete; fv.views.clearEvent "$1" ;;
            cmFmCopy) fv.fm._copy; fv.views.clearEvent "$1" ;;
            cmFmRenMov) fv.fm._copy mv; fv.views.clearEvent "$1" ;;
            cmFmRename) fv.fm._copy ren; fv.views.clearEvent "$1" ;;
            cmMenu) fv.fm._menu; fv.views.clearEvent "$1" ;;
            cmFm*) fv.fm._mcmd "$1" "$FV_EV_COMMAND"; fv.views.clearEvent "$1" ;;
        esac
    fi
    if [[ -n $__fvm_rs ]]; then fv.fm._resized; fi
    fv.fm._clShow
    return 0
}

# TFmPrompt.Draw — PR in colour 8, blanks to the view's end. RESULT and
# REPLY kept
fv.fm._clDraw() {
    local -n __fvm_v=${1}_data
    local __fvm_w=${__fvm_v[SizeX]:-0} __fvm_r=${RESULT-} __fvm_y=${REPLY-}
    fv.views.fill 0 0 "$__fvm_w" 1 ' ' 8 || :
    fv.views.writeStr 0 0 "$__FV_FM_PR" 8 || :
    RESULT=$__fvm_r REPLY=$__fvm_y
}

# fv.fm._prompt N WIDTH — PR = `DIR$` for panel N's folder (D[N]): $HOME
# shown as `~`, DIR cut from the left with `…` to two thirds of WIDTH less 2
# (by cells: fv.fm._lcut); PW = its cells + 1 (the input line starts at the
# blank after `$`), at most WIDTH; PK = N|WIDTH|HOME|D[N]. REPLY kept
fv.fm._prompt() {
    local __fvm_d=${__FV_FM_D[$1]-} __fvm_m=$(( $2 * 2 / 3 )) __fvm_h=${HOME-} __fvm_y=${REPLY-}
    __FV_FM_PK="$1|$2|$__fvm_h|$__fvm_d"
    if [[ -n $__fvm_h && $__fvm_h != / ]]; then __fvm_h=${__fvm_h%/}; fi
    if [[ -n $__fvm_h && $__fvm_h != / ]] && { [ "$__fvm_d" = "$__fvm_h" ] || [[ $__fvm_d == "$__fvm_h"/* ]]; }; then
        __fvm_d="~${__fvm_d:${#__fvm_h}}"
    fi
    if (( __fvm_m < 2 )); then __fvm_m=2; fi
    fv.fm._lcut "$__fvm_d" "$(( __fvm_m - 2 ))"
    __FV_FM_PR="$REPLY\$" __FV_FM_PW=$(( __FV_FM_LW + 1 ))
    if (( __FV_FM_PW > $2 )); then __FV_FM_PW=$2; fi
    REPLY=$__fvm_y
}

# fv.fm._clShow — the command line's row after an event or a panel push:
# the --cwd-file written when the active panel's folder changed
# (fv.fm._cwdw); when the prompt's makings (PK) changed, PR / PW anew, the
# prompt view and the input line located to them, the prompt drawn. While no
# panel is the desktop's current window (a dialog runs) only after a resize,
# for the panel PK names (fv.fm._layout). RESULT and REPLY kept
fv.fm._clShow() {
    [[ -n $__FV_FM_PRM && -n ${__FV_VW_LIVE[$__FV_FM_PRM]-} && -n ${__FV_VW_LIVE[${__FV_FM_APP:-x}]-} ]] || return 0
    local __fvm_an __fvm_w __fvm_y __fvm_r=${RESULT-}
    fv.fm._act
    if [[ -z $__fvm_an && $__FV_FM_PK == [01] ]]; then __fvm_an=$__FV_FM_PK; fi
    [[ -n $__fvm_an ]] || return 0
    local -n __fvm_ad=${__FV_FM_APP}_data __fvm_pd=${__FV_FM_PRM}_data
    __fvm_w=${__fvm_ad[SizeX]:-0} __fvm_y=${__fvm_pd[OriginY]:-0}
    if [[ -n $__FV_FM_CWF ]] && ! [ "${__FV_FM_D[__fvm_an]-}" = "$__FV_FM_CWD" ]; then fv.fm._cwdw "${__FV_FM_D[__fvm_an]-}" || :; fi
    if [ "$__fvm_an|$__fvm_w|${HOME-}|${__FV_FM_D[__fvm_an]-}" = "$__FV_FM_PK" ]; then return 0; fi
    fv.fm._prompt "$__fvm_an" "$__fvm_w"
    fv.views.locate "$__FV_FM_PRM" 0 "$__fvm_y" "$__FV_FM_PW" "$(( __fvm_y + 1 ))" || :
    if [[ -n $__FV_FM_CMD && -n ${__FV_VW_LIVE[$__FV_FM_CMD]-} ]]; then
        fv.views.locate "$__FV_FM_CMD" "$__FV_FM_PW" "$__fvm_y" "$__fvm_w" "$(( __fvm_y + 1 ))" || :
    fi
    fv.views.drawView "$__FV_FM_PRM" || :
    RESULT=$__fvm_r
}

# fv.fm._act — the caller's __fvm_an = the number of the panel whose window
# is the desktop's current one ('' none: a dialog runs, no desktop)
fv.fm._act() {
    __fvm_an=''
    [[ -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]] || return 0
    local -n __fvm_ag=${FV_DESKTOP}_data
    if [[ -n ${__FV_FM_W[0]-} ]] && [ "${__fvm_ag[Current]-}" = "${__FV_FM_W[0]}" ]; then __fvm_an=0
    elif [[ -n ${__FV_FM_W[1]-} ]] && [ "${__fvm_ag[Current]-}" = "${__FV_FM_W[1]}" ]; then __fvm_an=1; fi
}

# fv.fm._cwdw DIR — DIR and a NUL into the --cwd-file (CWF; as `>|` writes:
# noclobber off for the call, `local -`, so that a caller's set -C does not
# stop it — `>|` itself reads as a pipe to 001's fork scan), CWD = DIR; rc 1
# when the write failed (the start's write: 255; later ones ignored). PLAN
# §7.5: written whenever the active panel's folder changes, so a quit by F10
# / Alt+X, the end of the keys, SIGINT, SIGTERM or SIGHUP all leave the last
# one there without a trap of kfm's
fv.fm._cwdw() {
    local -
    set +o noclobber
    __FV_FM_CWD=$1
    { printf '%s\0' "$1" > "$__FV_FM_CWF"; } 2>/dev/null
}

# ---- the panel model (stage 4, PLAN §5) ------------------------------------------------
# The state is described under "state" above. N is 0 or 1 (the callers'
# word: not checked). No kklass call and no fork per row (fv rule 2); every
# rebuild is O(entries) once per read, sort or filter, never per key.

# fv.fm._read N DIR [0] — panel N's listing read again (DIR absolute, as
# fv.fm._abs gives it; D[N] = DIR): entriesBegin (the glob), entriesStat in
# slices of SLICE entries by index, the hook POLL between two slices — its
# rc 0 stops the read (INC[N]=1): the entries stat-ed so far are kept, the
# rest dropped (a failing entriesStat, DIR gone or no stat, the same from
# that slice on) — then entriesEnd (vanished entries dropped: no kind `-`
# left). A long listing on a Windows runtime is a quick one instead: the kinds
# from entriesKinds, no entry read (fv.fm._lazy; LZ[N] 1).
# _ld set for the links to folders; `..` appended unless DIR is a
# root (UP[N]); _ord, _dn, _mk, _fsz, _fdt, _fnm, _dsz emptied before the first slice
# (the display is rebuilt by fv.fm._view). Names in byte order: the global
# GLOBSORT='' of fv.fm.main, LC_ALL=C here unless readonly. RESULT = the
# entries (`..` not counted). rc 1, nothing changed (arrays, settings,
# RESULT): DIR not a folder this user may list (`-r` and `-x`, no fork) or
# entriesBegin refused it. With 0: DIR is not listed (no entries, INC[N]=2;
# `..` as above), rc 0. (stdout to /dev/null: tdirectory answers on stdout
# too inside $( ), the kcl contract's subshell rule)
fv.fm._read() {
    local __fvm_lc=${LC_ALL-}   # (fv.fm._rdshow draws in it)
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p=__FMFV_$1 __fvm_f=0 __fvm_n=0 __fvm_i __fvm_x=0 __fvm_z=1 REPLY
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_sz=${__fvm_p}_size __fvm_tm=${__fvm_p}_mtime \
        __fvm_md=${__fvm_p}_mode __fvm_fs=${__fvm_p}_fsz __fvm_fd=${__fvm_p}_fdt __fvm_ld=${__fvm_p}_ld \
        __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn __fvm_mk=${__fvm_p}_mk __fvm_dr=${__fvm_p}_dir __fvm_fn=${__fvm_p}_fnm __fvm_ds=${__fvm_p}_dsz
    if [ "${3-}" = 0 ]; then
        __fvm_nm=() __fvm_kd=() __fvm_sz=() __fvm_tm=() __fvm_md=() __fvm_x=2
    elif ! [[ -d $2 && -r $2 && -x $2 ]] || ! tdirectory.entriesBegin "$2" "$__fvm_p" >/dev/null 2>&1; then
        return 1
    else
        __fvm_n=$RESULT
    fi
    __fvm_or=() __fvm_dn=() __fvm_mk=() __fvm_fs=() __fvm_fd=() __fvm_ld=() __fvm_fn=() __fvm_ds=()
    if [[ -n ${__FV_FM_D[$1]-} ]] && ! [ "${__FV_FM_D[$1]}" = "$2" ]; then __FV_FM_OLD[$1]=${__FV_FM_D[$1]}
    else
        # (the same folder again: its marks stay, and their totals need the
        # sizes; so does a sort by size or time)
        local -n __fvm_ma=${__fvm_p}_marks
        if [[ "${__fvm_ma[*]}" == *1* ]]; then __fvm_z=0; fi
    fi
    if [ "${__FV_FM_SORT[$1]-}" = size ] || [ "${__FV_FM_SORT[$1]-}" = mtime ]; then __fvm_z=0; fi
    __FV_FM_LZ[$1]=0 __FV_FM_LZK[$1]='' __FV_FM_LZS[$1]=0 __FV_FM_LNG[$1]=0
    __FV_FM_INC[$1]=$__fvm_x __FV_FM_UP[$1]='' __FV_FM_D[$1]=$2 __FV_FM_FOLD[$1]='' __FV_FM_KK[$1]=''
    if (( ! __fvm_x )) && fv.fm._lazy "$1" "$__fvm_n" && { (( __fvm_z )) || fv.fm._quick "$1"; }; then __fvm_f=$__fvm_n
    elif (( ! __fvm_x )); then
        __FV_FM_LZ[$1]=0 __fvm_kd=() __fvm_sz=() __fvm_tm=() __fvm_md=()
        fv.fm._slices "$1" "$__fvm_p" "$__fvm_n" || __FV_FM_INC[$1]=1
        __fvm_f=$REPLY
    fi
    if (( ! __fvm_x )); then
        # (the names not reached, dropped from the end, 16 a command: a slice
        # of the array would expand every name of it, whatever it keeps)
        for (( __fvm_i = __fvm_n - __fvm_f; __fvm_i >= 16; __fvm_i -= 16 )); do
            unset '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' \
                  '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]'
        done
        for (( ; __fvm_i > 0; __fvm_i-- )); do unset '__fvm_nm[-1]'; done
        tdirectory.entriesEnd "$__fvm_p" >/dev/null 2>&1 || :
        __fvm_n=${#__fvm_nm[@]}
        if ! [ "${__FV_FM_LZ[$1]}" = 1 ]; then fv.fm._long "$1"; fi
        if [[ "${__fvm_kd[*]}" == *l* ]]; then   # (most folders hold no link: no walk)
            for (( __fvm_i = 0; __fvm_i < __fvm_n; __fvm_i++ )); do
                if ! [ "${__fvm_kd[__fvm_i]}" = l ]; then continue; fi
                fv.fm._join "$__fvm_dr" "${__fvm_nm[__fvm_i]}"
                if [[ -d $REPLY ]]; then __fvm_ld[__fvm_i]=1; elif ! [[ -e $REPLY ]]; then __fvm_ld[__fvm_i]=2; fi
            done
        fi
    fi
    tpath.isRoot "$2" || {
        __FV_FM_UP[$1]=$__fvm_n
        __fvm_nm+=(..) __fvm_kd+=(d) __fvm_sz+=('') __fvm_tm+=('') __fvm_md+=('')
    }
    RESULT=$__fvm_n
}

# fv.fm._slices N PREFIX COUNT — entriesStat over the first COUNT entries of
# PREFIX in slices (SLICE), between two of them POLL with N, its rc 0 stops,
# and once RDW has passed the count shown (fv.fm._rdshow). REPLY = the entries
# read; rc 1 not all: stopped, or a slice that failed (DIR gone, no stat)
fv.fm._slices() {
    local __fvm_f=0 __fvm_s=${__FV_FM_SLICE-} __fvm_a=0 __fvm_b __fvm_t __fvm_u __fvm_rc=0
    if [[ -z $__fvm_s || $__fvm_s == *[!0-9]* || ${#__fvm_s} -gt 9 ]] || (( 10#$__fvm_s < 1 )); then __fvm_s=64 __fvm_a=1; fi
    __fvm_s=$(( 10#$__fvm_s )) __fvm_b=${EPOCHREALTIME//[!0123456789]/}
    __fvm_t=$__fvm_b
    while (( __fvm_f < $3 )); do
        if ! tdirectory.entriesStat "$2" "$__fvm_f" "$__fvm_s" >/dev/null 2>&1; then __fvm_rc=1; break; fi
        __fvm_f=$(( __fvm_f + __fvm_s ))
        if (( __fvm_f >= $3 )); then break; fi
        __fvm_u=${EPOCHREALTIME//[!0123456789]/}
        if (( __fvm_a )); then
            # (a clock set back, or a slice too quick to measure: eight times as many)
            __fvm_t=$(( __fvm_u - __fvm_t ))
            if (( __fvm_t <= __FV_FM_SLT / 8 )); then __fvm_s=$(( __fvm_s * 8 )); else __fvm_s=$(( __fvm_s * __FV_FM_SLT / __fvm_t )); fi
            __fvm_s=$(( __fvm_s < 16 ? 16 : __fvm_s > 20000 ? 20000 : __fvm_s ))
        fi
        if (( __fvm_u - __fvm_b >= __FV_FM_RDW )); then fv.fm._rdshow "$1" "$__fvm_f" "$3"; fi
        if [[ -n ${__FV_FM_POLL-} ]] && "$__FV_FM_POLL" "$1"; then __fvm_rc=1; break; fi
        __fvm_t=${EPOCHREALTIME//[!0123456789]/}
    done
    __FV_FM_RDT=''
    REPLY=$(( __fvm_f > $3 ? $3 : __fvm_f ))
    return "$__fvm_rc"
}

# fv.fm._rdshow N K TOTAL — `Reading K of TOTAL, Esc stops` on the screen now:
# panel N's entry row; before the panels are made (the start), the screen's
# first row, which the first paint covers. In the session's locale (the
# caller's __fvm_lc: a read runs in C). RESULT kept
fv.fm._rdshow() {
    [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} ]] || return 0
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=$__fvm_lc
    local RESULT='' REPLY='' __fvm_v=${__FV_FM_S[$1]-} __fvm_o=$__FV_FM_SO
    __FV_FM_RDT="Reading $2 of $3, Esc stops" __FV_FM_RDN=$1
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then
        __FV_FM_SO=1
        fv.views.drawView "$__fvm_v" || :
        __FV_FM_SO=$__fvm_o
        fv.views._showNow
    elif [[ -z $__fvm_v ]]; then
        fv.video.writeStr 0 0 "$__FV_FM_RDT " "${__FV_VW_APAL:0:1}" || :
        fv.video.updateScreen || :
    fi
}

# ---- details on demand (FM-D23) --------------------------------------------------------
# On the Windows runtimes the first `stat` of a file since the start of the
# system costs 2 to 7 ms (it opens the file, and the virus scanner reads it):
# up to a minute for 10 000 files, where the names and the kinds take 0.1 s. So
# a listing of LAZ entries or more is shown from those (fv.fm._lazy), and the
# size, the time and the mode are read
#   * for the rows of the page and the page after it, when kfm is idle, a few
#     at a time (fv.fm._lzTick from fv.fm._appIdle): a row shows no size and no
#     date until then, an executable file no `*`;
#   * for one entry, before it is marked (the totals) or run (its x bit);
#   * for all of them before a sort by size or time and before a group is
#     marked (fv.fm._need): the sizes and the times at once from the folder
#     itself (fv.fm._quick, LZS[N] 1; the modes are still read as above), else
#     by stat, with the count shown and Esc to give up.
# An entry that stat cannot read stays, without a size and a date; a file whose
# name is too long for the runtime (more than 255 bytes in UTF-8, cut to them in
# the listing) gets them from the folder: fv.fm._long, short listings too.

# fv.fm._long N — the sizes and times of panel N's files with a name of 253 to 255
# bytes (what is left of a longer one) that stat gave none for, all at once, from tdirectory.entriesSizes; once
# a listing (LNG[N] 1). RESULT kept
fv.fm._long() {
    if [ "${__FV_FM_LNG[$1]-}" = 1 ] || ! [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then return 0; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_sz=__FMFV_${1}_size __fvm_tm=__FMFV_${1}_mtime \
        __fvm_fs=__FMFV_${1}_fsz __fvm_fd=__FMFV_${1}_fdt __fvm_dr=__FMFV_${1}_dir
    local __fvm_e __fvm_k RESULT fmlg_dir=$__fvm_dr
    local -a __fvm_y=() fmlg_name=() fmlg_kind=() fmlg_size=() fmlg_mtime=() fmlg_mode=()
    for __fvm_e in "${!__fvm_nm[@]}"; do
        if (( ${#__fvm_nm[__fvm_e]} < 253 )); then continue; fi
        if [ "${__fvm_kd[__fvm_e]-}" = f ]; then
            # (a quick listing: the ones stat can read are asked by their row; of two
            # that look alike stat reads the short one, whichever row it is)
            __fvm_k=0
            if fv.fm._lgTwin "$1" "$__fvm_e"; then __fvm_k=1; fi
            if (( ! __fvm_k )) && [[ -n ${__fvm_sz[__fvm_e]-} ]]; then continue; fi
            fv.fm._join "$__fvm_dr" "${__fvm_nm[__fvm_e]}"
            if (( __fvm_k )) || ! [[ -e $REPLY ]]; then __fvm_y+=("$__fvm_e") fmlg_name+=("${__fvm_nm[__fvm_e]}") fmlg_kind+=(f) fmlg_size+=('') fmlg_mtime+=(''); fi
        fi
    done
    __FV_FM_LNG[$1]=1
    if (( ! ${#__fvm_y[@]} )); then return 0; fi
    tdirectory.entriesSizes fmlg >/dev/null 2>&1 || return 0
    for __fvm_k in "${!__fvm_y[@]}"; do
        __fvm_e=${__fvm_y[__fvm_k]}
        __fvm_sz[__fvm_e]=${fmlg_size[__fvm_k]} __fvm_tm[__fvm_e]=${fmlg_mtime[__fvm_k]}
        unset '__fvm_fs[__fvm_e]' '__fvm_fd[__fvm_e]'
    done
}

# fv.fm._lazy N COUNT — panel N's listing (after entriesBegin) made a quick
# one: rc 0, LZ[N] 1, every mode `?`. rc 1, nothing changed: too short (LAZ),
# or tdirectory.entriesKinds cannot tell the kinds
fv.fm._lazy() {
    local __fvm_l=${__FV_FM_LAZ-}
    if [[ -z $__fvm_l || $__fvm_l == *[!0123456789]* || ${#__fvm_l} -gt 9 ]]; then
        __fvm_l=0
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_l=64; fi
    fi
    if (( ! 10#$__fvm_l || $2 < 10#$__fvm_l )); then return 1; fi
    tdirectory.entriesKinds "__FMFV_$1" >/dev/null 2>&1 || return 1
    local -n __fvm_nm=__FMFV_${1}_name __fvm_md=__FMFV_${1}_mode
    __fvm_md=("${__fvm_nm[@]/*/?}")
    __FV_FM_LZ[$1]=1 __FV_FM_LZK[$1]=''
}

# fv.fm._quick N — the sizes and times of panel N's quick listing: the files'
# from tdirectory.entriesSizes, which opens none, those of the others (folders,
# links: no file is opened for them) and of up to 64 files it did not tell by
# one stat. rc 0, LZS[N] 1. rc 1: not to be had that way here (another system,
# too many files not told). RESULT kept
fv.fm._quick() {
    if [ "${__FV_FM_LZS[$1]-}" = 1 ]; then return 0; fi
    local -n __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_sz=__FMFV_${1}_size
    local RESULT __fvm_e __fvm_c=0
    local -a __fvm_y=()
    tdirectory.entriesSizes "__FMFV_$1" >/dev/null 2>&1 || return 1
    for __fvm_e in "${!__fvm_nm[@]}"; do
        if [[ -n ${__fvm_sz[__fvm_e]} ]] || [ "$__fvm_e" = "${__FV_FM_UP[$1]-}" ]; then continue; fi
        __fvm_y+=("$__fvm_e")
        if [ "${__fvm_kd[__fvm_e]}" = f ]; then __fvm_c=$(( __fvm_c + 1 )); fi
    done
    if (( __fvm_c > 64 )); then return 1; fi
    fv.fm._det "$1" ${__fvm_y[@]+"${__fvm_y[@]}"}
    __FV_FM_LZS[$1]=1
}

# fv.fm._det N E... — the details of panel N's entries E (indices into the
# five arrays) read, those that have them left out; one stat for all. The
# kinds stay: the display order was made from them; so do a size and a time
# that are there (fv.fm._quick): an order or the totals may be. RESULT kept
fv.fm._det() {
    if ! [ "${__FV_FM_LZ[$1]-}" = 1 ]; then return 0; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_sz=__FMFV_${1}_size __fvm_tm=__FMFV_${1}_mtime __fvm_md=__FMFV_${1}_mode \
        __fvm_fs=__FMFV_${1}_fsz __fvm_fd=__FMFV_${1}_fdt __fvm_dr=__FMFV_${1}_dir
    local __fvm_e __fvm_k __fvm_l=0 RESULT fmlz_dir=$__fvm_dr
    local -a __fvm_x=() fmlz_name=() fmlz_kind=() fmlz_size=() fmlz_mtime=() fmlz_mode=()
    for __fvm_e in "${@:2}"; do
        if [ "${__fvm_md[__fvm_e]-}" = '?' ]; then __fvm_x+=("$__fvm_e") fmlz_name+=("${__fvm_nm[__fvm_e]}"); fi
    done
    if (( ! ${#__fvm_x[@]} )); then return 0; fi
    tdirectory.entriesStat fmlz 0 "${#__fvm_x[@]}" >/dev/null 2>&1 || :
    for __fvm_k in "${!__fvm_x[@]}"; do
        __fvm_e=${__fvm_x[__fvm_k]}
        __fvm_md[__fvm_e]=${fmlz_mode[__fvm_k]-}
        if (( ${#fmlz_name[__fvm_k]} >= 253 )) && fv.fm._lgTwin "$1" "$__fvm_e"; then __fvm_l=1; fi
        if [[ -n ${__fvm_sz[__fvm_e]-} ]]; then continue; fi
        __fvm_sz[__fvm_e]=${fmlz_size[__fvm_k]-} __fvm_tm[__fvm_e]=${fmlz_mtime[__fvm_k]-}
        unset '__fvm_fs[__fvm_e]' '__fvm_fd[__fvm_e]'
        if [[ -z ${__fvm_sz[__fvm_e]} ]] && (( ${#fmlz_name[__fvm_k]} >= 253 )); then __fvm_l=1; fi
    done
    if (( __fvm_l )); then fv.fm._long "$1"; fi
}

# fv.fm._need N — all sizes and times of panel N there: read now if the listing
# is a quick one, by fv.fm._quick, else by stat with all the other details, the
# count shown. rc 1, nothing changed: stopped by Esc, or the
# folder is gone. RESULT and REPLY kept
fv.fm._need() {
    if ! [ "${__FV_FM_LZ[$1]-}" = 1 ] || [ "${__FV_FM_LZS[$1]-}" = 1 ]; then return 0; fi
    if fv.fm._quick "$1"; then
        local -n __fvm_qs=__FMFV_${1}_fsz __fvm_qd=__FMFV_${1}_fdt
        __fvm_qs=() __fvm_qd=()
        return 0
    fi
    local __fvm_lc=${LC_ALL-}
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_sz=__FMFV_${1}_size __fvm_tm=__FMFV_${1}_mtime __fvm_md=__FMFV_${1}_mode \
        __fvm_fs=__FMFV_${1}_fsz __fvm_fd=__FMFV_${1}_fdt __fvm_dr=__FMFV_${1}_dir
    local RESULT REPLY __fvm_rc=0 __fvm_v=${__FV_FM_S[$1]-} fmlz_dir=$__fvm_dr
    local -a fmlz_name=() fmlz_kind=() fmlz_size=() fmlz_mtime=() fmlz_mode=()
    fmlz_name=("${__fvm_nm[@]}")
    if [[ -n ${__FV_FM_UP[$1]-} ]]; then unset 'fmlz_name[-1]'; fi
    if fv.fm._slices "$1" fmlz "${#fmlz_name[@]}"; then
        __fvm_sz=("${fmlz_size[@]}") __fvm_tm=("${fmlz_mtime[@]}") __fvm_md=("${fmlz_mode[@]}")
        if [[ -n ${__FV_FM_UP[$1]-} ]]; then __fvm_sz+=('') __fvm_tm+=('') __fvm_md+=(''); fi
        __fvm_fs=() __fvm_fd=() __FV_FM_LZ[$1]=0 __FV_FM_LNG[$1]=0
        fv.fm._long "$1"
    else __fvm_rc=1; fi
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then
        [[ ${LC_ALL[@]@a} == *r* ]] || LC_ALL=$__fvm_lc
        fv.views.drawView "$__fvm_v" || :
    fi
    return "$__fvm_rc"
}

# fv.fm._lzTick — an idle tick's share: up to LZB entries of the first page
# (the active panel's, then the other one's, then the page below each) that
# has rows without details; the rows of the page drawn. LZB follows the time
# they take: about 0.1 s, so that a key never waits longer. LZP = 1 when it
# read some
fv.fm._lzTick() {
    local __fvm_an='' __fvm_n __fvm_g __fvm_v __fvm_h __fvm_k __fvm_e __fvm_t __fvm_a __fvm_b
    local -a __fvm_x=()
    __FV_FM_LZP=0
    fv.fm._act
    __fvm_a=${__fvm_an:-0}
    for __fvm_g in 0 1; do for __fvm_n in "$__fvm_a" "$(( ! __fvm_a ))"; do
        __fvm_v=${__FV_FM_P[__fvm_n]-}
        if ! [ "${__FV_FM_LZ[__fvm_n]-}" = 1 ] || [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then continue; fi
        local -n __fvm_d=${__fvm_v}_data __fvm_or=__FMFV_${__fvm_n}_ord __fvm_md=__FMFV_${__fvm_n}_mode
        __fvm_h=$(( ${__fvm_d[SizeY]:-1} * ${__fvm_d[NumCols]:-1} )) __fvm_k=${__fvm_d[TopItem]:-0}
        if [[ ${__FV_FM_LZK[__fvm_n]} == "$__fvm_k/$__fvm_h" ]]; then continue; fi
        __fvm_b=$(( __fvm_k + __fvm_h * (__fvm_g + 1) ))
        for (( __fvm_k += __fvm_h * __fvm_g; __fvm_k < __fvm_b && ${#__fvm_x[@]} < __FV_FM_LZB; __fvm_k++ )); do
            __fvm_e=${__fvm_or[__fvm_k]-}
            if [[ -n $__fvm_e ]] && [ "${__fvm_md[__fvm_e]-}" = '?' ]; then __fvm_x+=("$__fvm_e"); fi
        done
        if (( ! ${#__fvm_x[@]} )); then
            if (( __fvm_g )); then __FV_FM_LZK[__fvm_n]=${__fvm_d[TopItem]:-0}/$__fvm_h; fi
            continue
        fi
        __fvm_t=${EPOCHREALTIME//[!0123456789]/}
        fv.fm._det "$__fvm_n" "${__fvm_x[@]}"
        __fvm_t=$(( ${EPOCHREALTIME//[!0123456789]/} - __fvm_t ))
        if (( __fvm_t > 0 )); then __FV_FM_LZB=$(( ${#__fvm_x[@]} * 100000 / __fvm_t )); fi
        __FV_FM_LZB=$(( __FV_FM_LZB < 8 ? 8 : __FV_FM_LZB > 200 ? 200 : __FV_FM_LZB )) __FV_FM_LZP=1
        if (( ! __fvm_g )); then
            fv.views.drawView "$__fvm_v" || :
            fv.fm._qsBar "$__fvm_n"
        fi
        return 0
    done; done
}

# fv.fm._isUp N I — rc 0 when entry I of panel N (an index into the five
# arrays, as _ord holds) is the `..` row: what every command that must
# refuse `..` (stages 13-20: copy, move, delete, mark) asks
fv.fm._isUp() {
    [[ -n ${__FV_FM_UP[$1]-} ]] && [ "$2" = "${__FV_FM_UP[$1]}" ]
}

# fv.fm._pollEsc N — POLL's default: rc 0 (stop) when the next key of the
# running fv application is Esc or Ctrl+C (a key: FM-D14)
# (fv.keyboard.pollKeyEvent: a `read -t 0` probe, no fork; the key is
# taken). Any other key stays queued for the application — and hides an
# Esc typed after it until the read ends. No application: rc 1. RESULT kept
fv.fm._pollEsc() {
    [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} ]] || return 1
    local __fvm_r=${RESULT-} __fvm_rc=1
    if fv.keyboard.pollKeyEvent 2>/dev/null && { [ "$FV_KEY" = kbEsc ] || [ "$FV_KEY" = kbCtrlC ]; }; then
        fv.keyboard.getKeyEvent 0 2>/dev/null || :
        __fvm_rc=0
    fi
    RESULT=$__fvm_r
    return "$__fvm_rc"
}

# fv.fm._view N [NAME] — panel N's display rebuilt from its listing and
# settings (§5.3): the entries (dot names left out unless HID[N]) in
# SORT[N]'s order — name, unsorted: the read's (the glob's bytes: GLOBSORT
# is pinned, so the two are one order here); ext: fv.fm._ext; size, mtime:
# fv.fm._byKey — ties in name order; read backwards for REV[N]; then for
# DF[N] the directories (kind d, or a link to one: _ld) before the rest, a
# stable partition; `..` first, always. _ord, _dn and the mirror _mk
# rebuilt; _marks keeps the marked names shown, nothing else. The focus
# follows its name (NAME, else the focused row's before): FOC[N] = that
# name's row, else the old row clamped; TOP[N] keeps its distance above the
# focus. RESULT = the rows.
# Whole arrays where the listing is shown as it was read (each copy of an
# array counts: a folder of 100 000 entries, and no key is looked at here), a
# loop only for what is there: dot names to leave out, a folder to put first,
# a mark, the focused name. Else the rows below `..` are __fvm_c (entry
# indices) and __fvm_d (their names, so that no name is looked up at a random
# index, which walks bash's array): fv.fm._byKey fills both, reversed and
# folders first already; __fvm_d empty: __fvm_c is in the mode's plain order.
# In the C locale (unless readonly) and with IFS '': names are joined and
# searched as bytes
fv.fm._view() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p=__FMFV_$1 __fvm_i __fvm_k __fvm_up=${__FV_FM_UP[$1]-} __fvm_s=${__FV_FM_SORT[$1]-} IFS=''
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn \
        __fvm_mk=${__fvm_p}_mk __fvm_ma=${__fvm_p}_marks __fvm_ld=${__fvm_p}_ld
    local -a __fvm_c=() __fvm_d=() __fvm_e=() __fvm_r=() __fvm_q=()
    local -A __fvm_m2=()
    local __fvm_n=${__fvm_up:-${#__fvm_nm[@]}} __fvm_f=${__FV_FM_FOC[$1]-} __fvm_t=${__FV_FM_TOP[$1]-} __fvm_fn __fvm_nf=-1 __fvm_rv=0 __fvm_df=0 __fvm_hd=0 __fvm_so=0
    if [[ -z $__fvm_f || $__fvm_f == *[!0-9]* || ${#__fvm_f} -gt 9 ]]; then __fvm_f=0; fi
    if [[ -z $__fvm_t || $__fvm_t == *[!0-9]* || ${#__fvm_t} -gt 9 ]]; then __fvm_t=$__fvm_f; fi
    __fvm_f=$(( 10#$__fvm_f )) __fvm_t=$(( 10#$__fvm_t ))
    __fvm_fn=${2-${__fvm_dn[__fvm_f]-}}
    if [ "${__FV_FM_REV[$1]-}" = 1 ]; then __fvm_rv=1; fi
    if [ "$__fvm_s" = ext ] || [ "$__fvm_s" = size ] || [ "$__fvm_s" = mtime ]; then __fvm_so=1; fi
    # (so 1: another order than the read's; rv 1: read backwards; df 1: folders
    # first, and there is one below `..`; hd 1: a dot name to leave out)
    if ! [ "${__FV_FM_DF[$1]-}" = 0 ]; then
        __fvm_k="${__fvm_kd[*]}"
        if [[ -n $__fvm_up ]]; then __fvm_k=${__fvm_k%d}; fi
        if [[ $__fvm_k == *d* || "${__fvm_ld[*]}" == *1* ]]; then __fvm_df=1; fi
    fi
    if [ "${__FV_FM_HID[$1]-}" = 0 ]; then
        IFS=/
        __fvm_k="/${__fvm_nm[*]}"
        IFS=''
        if [[ -n $__fvm_up ]]; then __fvm_k=${__fvm_k%/*}; fi
        if [[ $__fvm_k == */.* ]]; then __fvm_hd=1; fi
    fi
    __fvm_or=() __fvm_dn=() __fvm_mk=()
    if (( ! (__fvm_so || __fvm_rv || __fvm_df || __fvm_hd) )); then
        if [[ -n $__fvm_up ]]; then   # (`..`, the listing's last entry, is the first row)
            __fvm_or=("$__fvm_up" "${!__fvm_nm[@]}") __fvm_dn=("${__fvm_nm[__fvm_up]}" "${__fvm_nm[@]}")
            unset '__fvm_or[-1]' '__fvm_dn[-1]'
        else __fvm_or=("${!__fvm_nm[@]}") __fvm_dn=("${__fvm_nm[@]}"); fi
    else
        __fvm_c=("${!__fvm_nm[@]}")
        if [[ -n $__fvm_up ]]; then unset '__fvm_c[-1]'; fi
        if (( __fvm_hd )); then
            for __fvm_i in "${__fvm_c[@]}"; do
                if [[ ${__fvm_nm[__fvm_i]} != .* ]]; then __fvm_r+=("$__fvm_i"); fi
            done
            __fvm_c=("${__fvm_r[@]}") __fvm_r=()
        fi
        if [ "$__fvm_s" = ext ]; then fv.fm._ext
        elif (( __fvm_so )); then fv.fm._byKey "${__fvm_p}_$__fvm_s"; fi
        if (( ! ${#__fvm_d[@]} && __fvm_rv )); then
            __fvm_k=${#__fvm_c[@]}
            for __fvm_i in "${__fvm_c[@]}"; do __fvm_r[--__fvm_k]=$__fvm_i; done
            __fvm_c=("${__fvm_r[@]}") __fvm_r=()
        fi
        if (( ! ${#__fvm_d[@]} && __fvm_df )); then
            for __fvm_i in "${__fvm_c[@]}"; do
                if [ "${__fvm_kd[__fvm_i]-}" = d ] || [ "${__fvm_ld[__fvm_i]-}" = 1 ]; then __fvm_e+=("$__fvm_i") __fvm_d+=("${__fvm_nm[__fvm_i]}")
                else __fvm_r+=("$__fvm_i") __fvm_q+=("${__fvm_nm[__fvm_i]}"); fi
            done
            __fvm_c=("${__fvm_e[@]}" "${__fvm_r[@]}") __fvm_d+=("${__fvm_q[@]}")
        elif (( ! ${#__fvm_d[@]} )); then
            for __fvm_i in "${__fvm_c[@]}"; do __fvm_d+=("${__fvm_nm[__fvm_i]}"); done
        fi
        if [[ -n $__fvm_up ]]; then __fvm_or=("$__fvm_up" "${__fvm_c[@]}") __fvm_dn=("${__fvm_nm[__fvm_up]}" "${__fvm_d[@]}")
        else __fvm_or=("${__fvm_c[@]}") __fvm_dn=("${__fvm_d[@]}"); fi
    fi
    __FV_FM_MCN[$1]=0 __FV_FM_MSZ[$1]=0
    if [[ "${__fvm_ma[*]}" == *1* ]]; then   # (a marked name; an unmarked one may be kept: '')
        for __fvm_k in "${!__fvm_dn[@]}"; do
            if [ "${__fvm_ma["${__fvm_dn[__fvm_k]}"]-}" = 1 ] && ! [ "${__fvm_or[__fvm_k]}" = "$__fvm_up" ]; then
                __fvm_mk[__fvm_k]=1 __fvm_m2["${__fvm_dn[__fvm_k]}"]=1
                fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" 1
            fi
        done
    fi
    __fvm_ma=()
    for __fvm_i in "${!__fvm_m2[@]}"; do __fvm_ma["$__fvm_i"]=1; done
    # the focused name's row, looked for only when the name is there (no name holds a `/`)
    IFS=/
    if [[ -n $__fvm_fn && "/${__fvm_dn[*]}/" == *"/$__fvm_fn/"* ]]; then
        for __fvm_k in "${!__fvm_dn[@]}"; do
            if [ "${__fvm_dn[__fvm_k]}" = "$__fvm_fn" ]; then __fvm_nf=$__fvm_k; break; fi
        done
    fi
    if (( __fvm_nf < 0 )); then __fvm_nf=$__fvm_f; fi
    if (( __fvm_nf >= ${#__fvm_or[@]} )); then __fvm_nf=$(( ${#__fvm_or[@]} - 1 )); fi
    if (( __fvm_nf < 0 )); then __fvm_nf=0; fi
    __fvm_t=$(( __fvm_nf - (__fvm_f > __fvm_t ? __fvm_f - __fvm_t : 0) ))
    __FV_FM_FOC[$1]=$__fvm_nf __FV_FM_TOP[$1]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
    RESULT=${#__fvm_or[@]}
}

# fv.fm._byKey ARRAY — the caller's (fv.fm._view's) __fvm_c, entry indices in
# name order, sorted by ARRAY[i] (_size or _mtime), ties in name order; with
# __fvm_rv the whole order backwards, with __fvm_df the folders before the
# rest; __fvm_d = the names in that order. Up to SZT entries, every key a
# plain integer (no leading zero) of so few digits that |KEY * M + i| < 10^18,
# M the power of ten above the entry count: the sparse index sort (§5.3),
# s[2^60 + KEY * M + i] = i, read back in key order (reversed: 2^60 - …;
# folders first: every other entry 2^61 higher). One simple command an entry,
# so the keys are checked FIRST, as one string: a bad subscript would unwind
# the caller (critic M2). Anything else: fv.fm._sortz
fv.fm._byKey() {
    local -n __fvm_kv=$1
    local -a __fvm_s=() __fvm_w=()
    local __fvm_i __fvm_v __fvm_j __fvm_m=10 __fvm_z=${__FV_FM_SZT-} __fvm_g=1 __fvm_o=1 IFS=/
    if (( ! ${#__fvm_c[@]} )); then return 0; fi
    if [[ -z $__fvm_z || $__fvm_z == *[!0-9]* || ${#__fvm_z} -gt 9 ]]; then __fvm_z=4000; fi
    if (( ${#__fvm_c[@]} == __fvm_n )); then __fvm_s=("${__fvm_kv[@]:0:__fvm_n}")
    else for __fvm_i in "${__fvm_c[@]}"; do __fvm_s+=("${__fvm_kv[__fvm_i]-}"); done; fi
    __fvm_v=/${__fvm_s[*]}/
    if [[ $__fvm_v == *-* ]]; then __fvm_s=("${__fvm_s[@]#-}") __fvm_v=/${__fvm_s[*]}/; fi   # (times before 1970)
    # g 1: every key an integer; fv.fm._sortz takes a record's flag from it
    if (( ${#__fvm_s[@]} != ${#__fvm_c[@]} )) || [[ $__fvm_v == *[!0-9/]* || $__fvm_v == *//* ]]; then __fvm_g=0; fi
    while (( __fvm_m <= ${#__fvm_nm[@]} )); do __fvm_m=$(( __fvm_m * 10 )); done
    printf -v __fvm_j '%*s' "$(( 20 - ${#__fvm_m} ))" ''
    __fvm_j=${__fvm_j// /[0-9]}   # (a key of 20 - LENGTH(M) digits is too long)
    if (( ! __fvm_g || ${#__fvm_c[@]} > 10#$__fvm_z )) || [[ $__fvm_v == */0[0-9]* || $__fvm_v == *$__fvm_j* ]]; then fv.fm._sortz; return 0; fi
    __fvm_s=()
    if (( __fvm_rv )); then __fvm_o=-1; fi
    if (( __fvm_df )); then
        for __fvm_i in "${__fvm_c[@]}"; do
            __fvm_v=$(( (1 << 60) + __fvm_o * (__fvm_kv[__fvm_i] * __fvm_m + __fvm_i) ))
            if ! [ "${__fvm_kd[__fvm_i]-}" = d ] && ! [ "${__fvm_ld[__fvm_i]-}" = 1 ]; then __fvm_v=$(( __fvm_v + (1 << 61) )); fi
            __fvm_s[__fvm_v]=$__fvm_i __fvm_w[__fvm_v]=${__fvm_nm[__fvm_i]}
        done
    else
        for __fvm_i in "${__fvm_c[@]}"; do
            __fvm_v=$(( (1 << 60) + __fvm_o * (__fvm_kv[__fvm_i] * __fvm_m + __fvm_i) )) __fvm_s[__fvm_v]=$__fvm_i __fvm_w[__fvm_v]=${__fvm_nm[__fvm_i]}
        done
    fi
    __fvm_c=("${__fvm_s[@]}") __fvm_d=("${__fvm_w[@]}")
}

# fv.fm._sortz — fv.fm._byKey's work with one construct: `env LC_ALL=C SORT`
# of the lines i<TAB>D<TAB>F<TAB>KEY<TAB>NAME (D 0 for a folder that goes
# first, else 1; F 0 for an integer key of any length — sort -n reads it as
# digits, no overflow — 1 for any other key, after the numbers) by D, F, KEY,
# i, all numeric, all but D backwards for a reversed order: ties keep name
# order, as the sparse sort's. D and F are left out when they would be one
# value for all (no folder to put first, integer keys only). The name goes
# along, so that none is looked up afterwards — not when a name holds a
# control character (a newline ends a line, a TAB a field, a CR may be lost in
# `$( )` on the Windows runtimes): then by index. Its cost: three forks (the
# substitution, the pipe's two sides) and env's exec of SORT; `$( )`, not
# mapfile from a pipe, which reads byte by byte. SORT is tpath.findTool's
# `sort`, the first on PATH outside a folder named System32 or SysWOW64
# (Windows' sort.exe has none of these options; a PATH walk per call, no fork;
# only absolute entries of PATH are searched). No SORT,
# a sort that fails or answers short: __fvm_c as it was, __fvm_d empty (name
# order; the caller reverses it and puts the folders first). A SORT that ends
# its lines with CR LF (a Windows build in text mode): no name that goes along
# holds a CR, so the one at a line's end is SORT's, and goes. A SORT whose -n
# compares floating-point numbers (busybox's) may put sizes above 2^53, which
# it cannot tell apart, in the wrong order. The model's one fork construct
# (001's static scan knows this function)
fv.fm._sortz() {
    local -
    set -f   # (the answer is split unquoted)
    local __fvm_i __fvm_v __fvm_u __fvm_k __fvm_l='' __fvm_tb=$'\t' __fvm_x='' __fvm_h=1 __fvm_rk='' RESULT IFS=/
    local -a __fvm_s=() __fvm_o=() __fvm_a=()
    tpath.findTool sort >/dev/null || return 0
    __fvm_x=$RESULT
    if [[ "${__fvm_nm[*]}" == *[[:cntrl:]]* ]]; then __fvm_h=0; fi
    if (( __fvm_rv )); then __fvm_rk=r; fi
    if (( __fvm_g && __fvm_h && ! __fvm_df )); then
        __fvm_a=(-k"2,2n$__fvm_rk" -k"1,1n$__fvm_rk")
        for __fvm_i in "${__fvm_c[@]}"; do __fvm_s+=("$__fvm_i$__fvm_tb${__fvm_kv[__fvm_i]}$__fvm_tb${__fvm_nm[__fvm_i]}"); done
    else
        for __fvm_i in "${__fvm_c[@]}"; do
            __fvm_v=${__fvm_kv[__fvm_i]-} __fvm_u=0 __fvm_k=1
            if (( ! __fvm_g )); then
                __fvm_l=${__fvm_v#-}
                if [[ -z $__fvm_l || $__fvm_l == *[!0-9]* ]]; then __fvm_v=0 __fvm_u=1; fi
            fi
            if (( __fvm_df )) && { [ "${__fvm_kd[__fvm_i]-}" = d ] || [ "${__fvm_ld[__fvm_i]-}" = 1 ]; }; then __fvm_k=0; fi
            __fvm_l=''
            if (( __fvm_h )); then __fvm_l=${__fvm_nm[__fvm_i]}; fi
            __fvm_s+=("$__fvm_i$__fvm_tb$__fvm_k$__fvm_tb$__fvm_u$__fvm_tb$__fvm_v$__fvm_tb$__fvm_l")
        done
        __fvm_a=("-k2,2n" -k"3,3n$__fvm_rk" -k"4,4n$__fvm_rk" -k"1,1n$__fvm_rk")
    fi
    IFS=$'\n'
    __fvm_v=$(printf '%s\n' "${__fvm_s[@]}" | env LC_ALL=C "$__fvm_x" -t "$__fvm_tb" "${__fvm_a[@]}" 2>/dev/null) || :
    __fvm_o=($__fvm_v)
    __fvm_l=$'\r'   # (a variable: Git-bash drops a $'\r' written inside `a=( )`)
    if [[ $__fvm_v == *"$__fvm_l"* ]]; then __fvm_o=("${__fvm_o[@]%"$__fvm_l"}"); fi
    if (( ${#__fvm_o[@]} != ${#__fvm_c[@]} )); then return 0; fi
    __fvm_c=("${__fvm_o[@]%%"$__fvm_tb"*}")
    if (( __fvm_h )); then __fvm_d=("${__fvm_o[@]##*"$__fvm_tb"}")
    else for __fvm_i in "${__fvm_c[@]}"; do __fvm_d+=("${__fvm_nm[__fvm_i]}"); done; fi
}

# fv.fm._ext — the caller's __fvm_c by extension (§5.3): the part after the
# last `.` that is not the name's first character ('' for none: first);
# one bucket per extension in name order, the extensions in bytes
# (fv.fm._ssort), the buckets concatenated. O(1) per entry: a bucket is its
# size (b[.EXT]) and its members g[K/EXT] (K its K-th entry; hashed, no
# string grown per entry)
fv.fm._ext() {
    local __fvm_i __fvm_e __fvm_x __fvm_o
    local -a __fvm_l=() __fvm_r=()
    local -A __fvm_b=() __fvm_g=()
    for __fvm_i in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        __fvm_x=${__fvm_nm[__fvm_i]:1} __fvm_e=''
        if [[ $__fvm_x == *.* ]]; then __fvm_e=${__fvm_x##*.}; fi
        __fvm_o=${__fvm_b[".$__fvm_e"]-}
        if [[ -z $__fvm_o ]]; then __fvm_o=0 __fvm_l+=("$__fvm_e"); fi
        __fvm_g["$__fvm_o/$__fvm_e"]=$__fvm_i __fvm_b[".$__fvm_e"]=$(( __fvm_o + 1 ))
    done
    fv.fm._ssort __fvm_l
    for __fvm_e in ${__fvm_l[@]+"${__fvm_l[@]}"}; do
        __fvm_x=${__fvm_b[".$__fvm_e"]}
        for (( __fvm_o = 0; __fvm_o < __fvm_x; __fvm_o++ )); do __fvm_r+=("${__fvm_g["$__fvm_o/$__fvm_e"]}"); done
    done
    __fvm_c=(${__fvm_r[@]+"${__fvm_r[@]}"})
}

# fv.fm._ssort ARRAY — ARRAY's strings in byte order: a bottom-up merge
# sort on the test builtin's `\<` (strcmp in every locale outside posix
# mode, which is turned off here: kcl README §1.6), no fork
fv.fm._ssort() {
    local -
    set +o posix
    local -n __fvm_a=$1
    local -a __fvm_t=()
    local __fvm_n=${#__fvm_a[@]} __fvm_w=1 __fvm_lo __fvm_md __fvm_hi __fvm_i __fvm_j
    while (( __fvm_w < __fvm_n )); do
        __fvm_t=()
        for (( __fvm_lo = 0; __fvm_lo < __fvm_n; __fvm_lo += 2 * __fvm_w )); do
            __fvm_i=$__fvm_lo __fvm_md=$(( __fvm_lo + __fvm_w )) __fvm_hi=$(( __fvm_lo + 2 * __fvm_w ))
            if (( __fvm_md > __fvm_n )); then __fvm_md=$__fvm_n; fi
            if (( __fvm_hi > __fvm_n )); then __fvm_hi=$__fvm_n; fi
            __fvm_j=$__fvm_md
            while (( __fvm_i < __fvm_md || __fvm_j < __fvm_hi )); do
                if (( __fvm_j >= __fvm_hi )) || { (( __fvm_i < __fvm_md )) && ! [ "${__fvm_a[__fvm_j]}" \< "${__fvm_a[__fvm_i]}" ]; }; then
                    __fvm_t+=("${__fvm_a[__fvm_i]}") __fvm_i=$(( __fvm_i + 1 ))
                else
                    __fvm_t+=("${__fvm_a[__fvm_j]}") __fvm_j=$(( __fvm_j + 1 ))
                fi
            done
        done
        __fvm_a=("${__fvm_t[@]}") __fvm_w=$(( __fvm_w * 2 ))
    done
}

# fv.fm._find N NAME — RESULT = NAME's row in panel N (display index; exact
# bytes: `[ = ]`, which nocasematch cannot widen), rc 1 and -1 when it is
# not shown. O(rows)
fv.fm._find() {
    local -n __fvm_dn=__FMFV_${1}_dn
    local __fvm_k
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_dn[@]}; __fvm_k++ )); do
        if [ "${__fvm_dn[__fvm_k]}" = "$2" ]; then RESULT=$__fvm_k; return 0; fi
    done
    RESULT=-1
    return 1
}

# fv.fm._markAt N K [1|0|t] — row K of panel N marked (1, the default),
# unmarked (0) or toggled (t), in the truth (_marks, by name) and in the
# mirror (_mk[K]); O(1) (in a quick listing one stat, once an entry). rc 1,
# nothing changed: `..`, K not a row
fv.fm._markAt() {
    local __fvm_p=__FMFV_$1 __fvm_s=${3:-1} __fvm_k=$2
    local -n __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn __fvm_mk=${__fvm_p}_mk __fvm_ma=${__fvm_p}_marks
    if [[ -z $__fvm_k || $__fvm_k == *[!0-9]* || ${#__fvm_k} -gt 9 ]] || (( 10#$__fvm_k >= ${#__fvm_or[@]} )); then return 1; fi
    __fvm_k=$(( 10#$__fvm_k ))
    if fv.fm._isUp "$1" "${__fvm_or[__fvm_k]}"; then return 1; fi
    if ! [ "${__FV_FM_LZS[$1]-}" = 1 ]; then fv.fm._det "$1" "${__fvm_or[__fvm_k]}"; fi
    if [ "$__fvm_s" = t ]; then
        if [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then __fvm_s=0; else __fvm_s=1; fi
    fi
    if [ "$__fvm_s" = 1 ]; then
        if ! [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" 1; fi
        __fvm_mk[__fvm_k]=1 __fvm_ma["${__fvm_dn[__fvm_k]}"]=1
        # (rows that look alike, FM-N31: the name stands for all of them, so it is kept only when all
        # are marked: else a listing read again would mark one that was not)
        if (( ${#__fvm_dn[__fvm_k]} > 62 )) && fv.fm._lgTwin "$1" "${__fvm_or[__fvm_k]}"; then
            for __fvm_s in "${!__fvm_dn[@]}"; do
                if [ "${__fvm_dn[__fvm_s]}" = "${__fvm_dn[__fvm_k]}" ] && ! [ "${__fvm_mk[__fvm_s]-}" = 1 ]; then __fvm_ma["${__fvm_dn[__fvm_k]}"]=''; break; fi
            done
        fi
    else
        if [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" -1; fi
        unset '__fvm_mk[__fvm_k]'
        __fvm_ma["${__fvm_dn[__fvm_k]}"]=''
    fi
}

# fv.fm._mdelta N I SIGN — panel N's running totals (MCN, MSZ) after entry I
# (an index into the five arrays) was marked (SIGN 1) or unmarked (-1): the
# count by one; the bytes by its size, a folder's by its counted one (_dsz),
# but not for a size that is not plain digits (a size of 16 digits or more counts as
# 10^15, so a sum of any number of entries stays far below 2^63). No
# nameref: it is called from loops that hold their own
fv.fm._mdelta() {
    local __fvm_mr="__FMFV_${1}_kind[$2]" __fvm_ms="__FMFV_${1}_ld[$2]" __fvm_mz="__FMFV_${1}_size[$2]"
    __FV_FM_MCN[$1]=$(( ${__FV_FM_MCN[$1]:-0} + $3 ))
    if [ "${!__fvm_mr-}" = d ] || [ "${!__fvm_ms-}" = 1 ]; then __fvm_mz="__FMFV_${1}_dsz[$2]"; fi
    __fvm_mz=${!__fvm_mz-} __fvm_mz=${__fvm_mz%+}
    if [[ -z $__fvm_mz || $__fvm_mz == *[!0123456789]* ]]; then return 0; fi
    if (( ${#__fvm_mz} > 15 )); then __fvm_mz=1000000000000000; fi
    __FV_FM_MSZ[$1]=$(( ${__FV_FM_MSZ[$1]:-0} + $3 * 10#$__fvm_mz ))
}

# fv.fm._mark N STATE NAME... — by name: each NAME's row marked (1),
# unmarked (0) or toggled (t) through fv.fm._markAt; rc 1 when a NAME is
# not shown or is `..` (the others are done). O(rows) per NAME
fv.fm._mark() {
    local __fvm_n=$1 __fvm_s=$2 __fvm_rc=0 __fvm_x
    shift 2
    for __fvm_x; do
        if ! fv.fm._find "$__fvm_n" "$__fvm_x" || ! fv.fm._markAt "$__fvm_n" "$RESULT" "$__fvm_s"; then __fvm_rc=1; fi
    done
    return "$__fvm_rc"
}

# fv.fm._markAll N 1|0 — every row of panel N but `..` marked (1; nothing
# when the read of their sizes is stopped), or no mark left (0)
fv.fm._markAll() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_dn=__FMFV_${1}_dn __fvm_mk=__FMFV_${1}_mk __fvm_ma=__FMFV_${1}_marks
    local __fvm_k
    if [ "$2" = 1 ]; then fv.fm._need "$1" || return 0; fi
    __fvm_mk=() __fvm_ma=()
    __FV_FM_MCN[$1]=0 __FV_FM_MSZ[$1]=0
    if ! [ "$2" = 1 ]; then return 0; fi
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_or[@]}; __fvm_k++ )); do
        if [ "${__fvm_or[__fvm_k]}" = "${__FV_FM_UP[$1]-}" ]; then continue; fi
        __fvm_mk[__fvm_k]=1 __fvm_ma["${__fvm_dn[__fvm_k]}"]=1
        fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" 1
    done
}

# fv.fm._focus N NAME — the focus on NAME's row (FOC[N]; the view follows:
# fv.fm._push); rc 1, nothing changed, when NAME is not shown
fv.fm._focus() {
    fv.fm._find "$1" "$2" || return 1
    __FV_FM_FOC[$1]=$RESULT
    fv.fm._push "$1"
}

# fv.fm._load N DIR [0 [NAME]] — panel N on DIR, fresh: fv.fm._read (0: DIR
# not listed, `..` only), then no marks, the focus on row 0 (on NAME's row
# when NAME is given and shown, the page centred on it: fv.fm._center),
# fv.fm._view, fv.fm._push. RESULT = the entries. rc 1, the panel as it was:
# DIR cannot be listed (fv.fm._read's rc 1)
fv.fm._load() {
    local -n __fvm_ma=__FMFV_${1}_marks
    local __fvm_c
    fv.fm._read "$1" "$2" "${3-}" || return 1
    __fvm_c=$RESULT __fvm_ma=() __FV_FM_FOC[$1]=0 __FV_FM_TOP[$1]=0
    fv.fm._view "$1" "${4-}"
    if [[ -n ${4-} ]]; then fv.fm._center "$1"; fi
    fv.fm._push "$1"
    RESULT=$__fvm_c
}

# fv.fm._center N — TOP[N] so that the focused row (FOC[N]) shows in the
# middle of the page, the page full when the list allows (brief mode: its
# column first); nothing without a live view. fv.fm._push then keeps it
fv.fm._center() {
    local __fvm_v=${__FV_FM_P[$1]-} __fvm_f=${__FV_FM_FOC[$1]:-0} __fvm_h __fvm_t
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data
    __fvm_h=${__fvm_d[SizeY]:-1}
    if (( __fvm_h < 1 )); then __fvm_h=1; fi
    if [ "${__FV_FM_MODE[$1]-}" = brief ]; then __fvm_t=$(( __fvm_f - __fvm_f % __fvm_h ))
    else __fvm_t=$(( __fvm_f - __fvm_h / 2 )); fi   # (fv.fm._push clamps the page to the list's end)
    __FV_FM_TOP[$1]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
}

# fv.fm._refresh N — panel N's folder read again (§6.9): the focus stays on
# its name (gone: the same row, clamped), the top row keeps its distance
# above it, the marks stay on the names still shown, the settings as they
# are. RESULT = the entries. rc 1, the panel as it was: the folder cannot be
# listed now
fv.fm._refresh() {
    local -n __fvm_dn=__FMFV_${1}_dn
    local __fvm_c __fvm_f
    fv.fm._pull "$1"
    __fvm_f=${__FV_FM_FOC[$1]-}
    if [[ -z $__fvm_f || $__fvm_f == *[!0-9]* || ${#__fvm_f} -gt 9 ]]; then __fvm_f=0; fi
    __fvm_f=${__fvm_dn[10#$__fvm_f]-}
    fv.fm._read "$1" "${__FV_FM_D[$1]}" || return 1
    __fvm_c=$RESULT
    fv.fm._view "$1" "$__fvm_f"
    fv.fm._push "$1"
    RESULT=$__fvm_c
}

# fv.fm._set N KEY VALUE — one setting of panel N: sort (name ext size
# mtime unsorted), rev / df / hid (0 1), mode (full brief); then the display
# rebuilt, the focus kept by name. Nothing changed: rc 2 for another KEY or
# VALUE, rc 0 when the read a sort by size or time needs is stopped
fv.fm._set() {
    local __fvm_k __fvm_v __fvm_ok=0
    if [ "$2" = sort ]; then
        __fvm_k=SORT
        for __fvm_v in name ext size mtime unsorted; do if [ "$3" = "$__fvm_v" ]; then __fvm_ok=1; fi; done
    elif [ "$2" = mode ]; then
        __fvm_k=MODE
        if [ "$3" = full ] || [ "$3" = brief ]; then __fvm_ok=1; fi
    else
        if [ "$2" = rev ]; then __fvm_k=REV; elif [ "$2" = df ]; then __fvm_k=DF; elif [ "$2" = hid ]; then __fvm_k=HID; fi
        if [[ -n ${__fvm_k-} ]] && { [ "$3" = 0 ] || [ "$3" = 1 ]; }; then __fvm_ok=1; fi
    fi
    if (( ! __fvm_ok )); then return 2; fi
    if [ "$3" = size ] || [ "$3" = mtime ]; then fv.fm._need "$1" || return 0; fi
    fv.fm._pull "$1"
    __fvm_v="__FV_FM_${__fvm_k}[$1]" __fvm_v=${!__fvm_v-}
    printf -v "__FV_FM_${__fvm_k}[$1]" '%s' "$3"
    fv.fm._view "$1"
    fv.fm._push "$1"
    if ! [ "$__fvm_v" = "$3" ]; then fv.fm._cfgSave || :; fi
}

# fv.fm._pull N / fv.fm._push N — FOC[N] / TOP[N] from / to panel N's view
# (P[N], when it is live). _push also names the model's lists (List _dn,
# Marks _mk), sets NumCols by MODE[N] (full 1, brief 2), moves the top row
# so that the focused row shows (TListViewer.FocusItem's rule), sets the
# range (fv.views.listSetRange: clamped, drawn) and draws the column titles
# and the mini status (fv.fm._bars). The window's title and the panel's Dir
# follow D[N] (a changed title: the frame and the command line's prompt drawn
# again). RESULT kept
fv.fm._pull() {
    local __fvm_v=${__FV_FM_P[$1]-}
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data
    __FV_FM_FOC[$1]=${__fvm_d[Focused]:-0} __FV_FM_TOP[$1]=${__fvm_d[TopItem]:-0}
}
fv.fm._push() {
    local __fvm_v=${__FV_FM_P[$1]-} __fvm_r=${RESULT-} __fvm_c=1 __fvm_h __fvm_f=$(( ${__FV_FM_FOC[$1]:-0} )) __fvm_t=$(( ${__FV_FM_TOP[$1]:-0} ))
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data __fvm_or=__FMFV_${1}_ord
    if [ "${__FV_FM_MODE[$1]-}" = brief ]; then __fvm_c=2; fi
    __fvm_h=${__fvm_d[SizeY]:-1}
    if (( __fvm_h < 1 )); then __fvm_h=1; fi
    if (( __fvm_f < __fvm_t )); then __fvm_t=$(( __fvm_c == 1 ? __fvm_f : __fvm_f - __fvm_f % __fvm_h ))
    elif (( __fvm_f >= __fvm_t + __fvm_h * __fvm_c )); then
        __fvm_t=$(( __fvm_c == 1 ? __fvm_f - __fvm_h + 1 : __fvm_f - __fvm_f % __fvm_h - __fvm_h * (__fvm_c - 1) ))
    fi
    if (( __fvm_t > ${#__fvm_or[@]} - __fvm_h * __fvm_c )); then   # a list that fits has no top row scrolled off
        if (( __fvm_c == 1 )); then __fvm_t=$(( ${#__fvm_or[@]} - __fvm_h )); elif (( ${#__fvm_or[@]} <= __fvm_h * __fvm_c )); then __fvm_t=0; fi
    fi
    __fvm_d[List]=__FMFV_${1}_dn __fvm_d[Marks]=__FMFV_${1}_mk __fvm_d[NumCols]=$__fvm_c
    __fvm_d[Focused]=$__fvm_f __fvm_d[TopItem]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
    fv.views.listSetRange "$__fvm_v" "${#__fvm_or[@]}" || :
    fv.fm._bars "$1"
    __fvm_h=${__FV_FM_W[$1]-}
    if [[ -n $__fvm_h && -n ${__FV_VW_LIVE[$__fvm_h]-} ]]; then
        local -n __fvm_w=${__fvm_h}_data
        if ! [ "${__fvm_w[Title]-}" = "${__FV_FM_D[$1]-}" ]; then
            __fvm_w[Title]=${__FV_FM_D[$1]-} __fvm_d[Dir]=${__FV_FM_D[$1]-}
            if [[ -n ${__fvm_w[Frame]-} && -n ${__FV_VW_LIVE[${__fvm_w[Frame]}]-} ]]; then fv.views.drawView "${__fvm_w[Frame]}" || :; fi
            fv.fm._clShow
        fi
    fi
    RESULT=$__fvm_r
}

# ---- the panel painter (stage 6, PLAN §4.3, §5.4, X3-X5, X8) ---------------------------
# The layout (fv.fm._panels): a panel's window holds the column titles (a
# TFmBar, its first inside row), the item rows (the TFilePanel: its SizeY is
# the page, TopItem / Focused / Range are TListViewer's, the cursor its own)
# and the mini status (a TFmBar: a divider line, then the focused entry).
# Columns (fv.fm._geo): full (X3, MC's "full") `T NAME│   SIZE│MODIFY TIME`,
# size 7 cells, date 16, the name the rest; under 9 name cells the date
# column goes, then the size column. Brief: names in 2 columns (NumCols 2,
# TListViewer's column geometry). T, MC's type mark: `/` folder (and `..`),
# `~` link to a folder, `!` link to nothing, `@` other link, `*` executable
# file (an x bit), `|` other (tdirectory's kind o: FIFO, socket, device),
# blank file. Size: `UP--DIR` for `..`, `<DIR>` for a folder (until Space
# has counted it) or a link to one, bytes up to 9 999 999, then K M G T P with one decimal (X5); date
# `YYYY-MM-DD HH:MM` by printf %(…)T (X4: local time, TZ's). Both cached per
# entry (_fsz / _fdt, filled for the rows drawn). Names: printable ASCII cut
# by characters, any other name by cells (fv.fm._cut, fv.fm._cl: the format
# characters fv.fm._fmt lists, fv.video's control characters and invalid
# sequences, a combining or zero-width start each `?`; a wide character the
# cut halves a blank), cached per entry and width (_fnm). Colours: the panel
# palette (fv.fm._pPal; app entries 16-23 set by fv.fm._colors, MC's blue
# look, X8): 1 file (and a link), 2 folder, 3 executable, 4 link, 5 marked
# (and the titles), 6 the focused row of the active panel, 7 the same
# marked, 8 a link to nothing; the other panel shows no focus bar (MC);
# dividers in 1, inside the focused row its colour

# fv.fm._geo N W — the caller's __fvm_nc (columns), __fvm_cw (a column's
# cells + its divider), __fvm_sw / __fvm_dw (size / date cells, 0 = none)
# for panel N's mode and the width W
fv.fm._geo() {
    __fvm_nc=1 __fvm_cw=$(( $2 + 1 )) __fvm_sw=7 __fvm_dw=16
    if [ "${__FV_FM_MODE[$1]-}" = brief ]; then __fvm_nc=2 __fvm_cw=$(( $2 / 2 + 1 )) __fvm_sw=0 __fvm_dw=0
    elif (( $2 - 25 < 9 )); then
        __fvm_dw=0
        if (( $2 - 8 < 9 )); then __fvm_sw=0; fi
    fi
}

# fv.fm._paint V Y1 Y2 — TFilePanel's Painter (fv.views' contract: the
# item rows Y1 <= y < Y2 of V, view-local): per row each column's type mark
# and name (fv.fm._ent), size and date (fv.fm._fill), the dividers, and one
# attribute run per piece; then ONE writeLines (refused — a row whose cells
# and attributes disagree —: row by row, a refused one as `?` and blanks).
# The rows come from fv.fm._paintf (full mode, a page in passes) or
# fv.fm._paintr (brief mode, or one or two rows: a loop costs less there),
# both the same rows. REPLY kept
fv.fm._paint() {
    local -n __fvm_v=${1}_data
    local __fvm_n=${__fvm_v[Num]:-0} __fvm_rp=${REPLY-}
    local -n __fvm_or=__FMFV_${__fvm_n}_ord __fvm_mk=__FMFV_${__fvm_n}_mk __fvm_nm=__FMFV_${__fvm_n}_name __fvm_kd=__FMFV_${__fvm_n}_kind \
        __fvm_md=__FMFV_${__fvm_n}_mode __fvm_ld=__FMFV_${__fvm_n}_ld __fvm_fs=__FMFV_${__fvm_n}_fsz __fvm_fd=__FMFV_${__fvm_n}_fdt
    local __fvm_w=${__fvm_v[SizeX]:-0} __fvm_h=${__fvm_v[SizeY]:-0} __fvm_t=${__fvm_v[TopItem]:-0} __fvm_f=${__fvm_v[Focused]:-0}
    local __fvm_r=${__fvm_v[Range]:-0} __fvm_up=${__FV_FM_UP[$__fvm_n]-} __fvm_d=${FV_DRAW_PAL:0:1} __fvm_act=0 __fvm_nc __fvm_cw __fvm_sw __fvm_dw
    local __fvm_y __fvm_j __fvm_x __fvm_k __fvm_i __fvm_e __fvm_c __fvm_s __fvm_q __fvm_z __fvm_rt __fvm_ra __fvm_dv __fvm_a __fvm_o=0
    local -a __fmr_t=() __fmr_a=()
    if (( (${__fvm_v[State]:-0} & (FV_SF_SELECTED | FV_SF_ACTIVE)) == (FV_SF_SELECTED | FV_SF_ACTIVE) )); then __fvm_act=1; fi
    __fvm_d=${__fvm_d:-$__FV_VW_ERRSYM}
    if [[ -z ${__FV_FM_AT[$__fvm_d]+x} ]]; then __FV_FM_AT[$__fvm_d]=${__FV_FM_PAD// /"$__fvm_d"}; fi
    fv.fm._geo "$__fvm_n" "$__fvm_w"
    if (( __fvm_nc == 1 && $3 - $2 > 2 && __fvm_w > 0 && __fvm_t >= 0 )) && fv.fm._paintf "$2" "$3"; then __fvm_o=$2
    else fv.fm._paintr "$2" "$3"; fi
    if ! fv.views.writeLines 0 "$__fvm_o" __fmr_t __fmr_a; then
        for (( __fvm_y = $2; __fvm_y < $3; __fvm_y++ )); do
            fv.views.writeLine 0 "$__fvm_y" 1 "${__fmr_t[__fvm_y-__fvm_o]}" "${__fmr_a[__fvm_y-__fvm_o]}" \
                || fv.views.writeLine 0 "$__fvm_y" 1 "?${__FV_FM_PAD:0:__fvm_w-1}" "${__FV_FM_AT[$__fvm_d]:0:__fvm_w}" || :
        done
    fi
    REPLY=$__fvm_rp
}

# fv.fm._paintf Y1 Y2 — fv.fm._paint's rows (its locals) in full mode, TopItem
# >= 0, a width of at least one cell, in passes: the names cut
# (fv.fm._cutn), the sizes and dates (fv.fm._fills), then one printf for all
# rows and one attribute string per colour. Into __fmr_t / __fmr_a from
# index 0 (row Y1). rc 1 with both empty: not one line a row (a newline in a
# name, which fv.fm._cut leaves for writeLine's `?` in ASCII mode)
fv.fm._paintf() {
    local - IFS=$'\n' __fvm_l __fvm_m
    local -a __fmr_e=() __fmr_s=() __fmr_v=()
    set -f
    __fvm_k=$(( __fvm_w - (__fvm_sw ? __fvm_sw + 1 : 0) - (__fvm_dw ? __fvm_dw + 1 : 0) )) __fvm_l=$(( __fvm_k - 1 ))
    __fvm_i=$(( $1 + __fvm_t )) __fvm_m=$(( $2 + __fvm_t < __fvm_r ? $2 + __fvm_t : __fvm_r )) __fvm_q=''
    if (( __fvm_i < __fvm_m )); then __fmr_e=("${__fvm_or[@]:__fvm_i:__fvm_m-__fvm_i}"); fi
    for __fvm_e in "${__fmr_e[@]}"; do
        if [[ ${__fvm_nm[__fvm_e]-} == $__FV_VS_PNA ]]; then __fvm_q=1; fi
        if (( __fvm_sw )) && [[ -z ${__fvm_fs[__fvm_e]+x} ]]; then __fmr_v+=("$__fvm_e"); fi
    done
    if [[ -n $__fvm_q ]]; then fv.fm._cutn "${__fmr_e[@]}" || :; fi
    if (( ${#__fmr_v[@]} )); then fv.fm._fills "${__fmr_v[@]}"; fi
    __fmr_v=()
    for (( __fvm_y = 0; __fvm_y < $2 - $1; __fvm_y++, __fvm_i++ )); do
        __fvm_e=${__fmr_e[__fvm_y]-} __fvm_c=1 __fvm_q='' __fvm_z=''
        if [[ -z $__fvm_e ]]; then __fvm_s=${__FV_FM_PAD:0:__fvm_k}
        else
            __fvm_x=${__fvm_nm[__fvm_e]-}
            # (a file without an x bit, its name printable ASCII: fv.fm._ent's answer here)
            if [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_x != $__FV_VS_PNA && ${__fvm_md[__fvm_e]-} != *[1357]* && $__fvm_e != "$__fvm_up" ]]; then
                __fvm_x=" ${__fvm_x:0:__fvm_l}" __fvm_s=$__fvm_x${__FV_FM_PAD:0:__fvm_k-${#__fvm_x}}
            else fv.fm._ent; fi
            if (( __fvm_sw )); then __fvm_q=${__fvm_fs[__fvm_e]} __fvm_z=${__fvm_fd[__fvm_e]-}; fi
            if (( __fvm_i == __fvm_f && __fvm_act )); then
                if [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=7; else __fvm_c=6; fi
            elif [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=5; fi
        fi
        if [[ -z ${__fmr_s[__fvm_c]-} ]]; then
            __fvm_a=${FV_DRAW_PAL:__fvm_c-1:1} __fvm_a=${__fvm_a:-$__FV_VW_ERRSYM} __fvm_dv=$__fvm_d
            if [[ -z ${__FV_FM_AT[$__fvm_a]+x} ]]; then __FV_FM_AT[$__fvm_a]=${__FV_FM_PAD// /"$__fvm_a"}; fi
            if (( __fvm_c == 6 || __fvm_c == 7 )); then __fvm_dv=$__fvm_a; fi
            __fvm_ra=${__FV_FM_AT[$__fvm_a]:0:__fvm_k}
            if (( __fvm_sw )); then __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_sw}; fi
            if (( __fvm_dw )); then __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_dw}; fi
            __fmr_s[__fvm_c]=$__fvm_ra
        fi
        __fmr_a[__fvm_y]=${__fmr_s[__fvm_c]}
        if (( __fvm_dw )); then __fmr_v+=("$__fvm_s" "$__fvm_q" "$__fvm_z")
        elif (( __fvm_sw )); then __fmr_v+=("$__fvm_s" "$__fvm_q")
        else __fmr_t[__fvm_y]=$__fvm_s; fi
    done
    if (( __fvm_dw )); then printf -v __fvm_x '%s│%7s│%-16s\n' "${__fmr_v[@]}"; __fmr_t=($__fvm_x)
    elif (( __fvm_sw )); then printf -v __fvm_x '%s│%7s\n' "${__fmr_v[@]}"; __fmr_t=($__fvm_x); fi
    if (( ${#__fmr_t[@]} != $2 - $1 )); then __fmr_t=() __fmr_a=(); return 1; fi
}

# fv.fm._cutn ENTRY... — fv.fm._paint's entries (its locals; the name column
# __fvm_l cells, the caller's) whose names are not printable ASCII and not
# yet cut to __fvm_l cells: cut into _fnm in one pass when fv.video._cellsof
# takes them all (no odd character, fv.fm._fmt's among them), else one at a
# time (rc 1: refused alone), until three on end are refused (a folder of
# emoji names); what is not cut here is left to fv.fm._ent's fv.fm._cut
fv.fm._cutn() {
    if (( FV_VIDEO_ASCII )); then return 0; fi
    local -n __fvm_cn=__FMFV_${__fvm_n}_fnm
    local __fvm_e __fvm_x __fvm_i
    local -a __fmr_i=() __fmr_c=() __fmr_n=()
    for __fvm_e; do
        __fvm_x=${__fvm_nm[__fvm_e]-}
        if [[ $__fvm_x == $__FV_VS_PNA && ${__fvm_cn[__fvm_e]-} != "$__fvm_l/"* ]]; then __fmr_i+=("$__fvm_e") __fmr_n+=("$__fvm_x"); fi
    done
    if (( ! ${#__fmr_i[@]} )); then return 0; fi
    if ! fv.video._cellsof __fmr_n __fmr_c; then
        if (( ${#__fmr_i[@]} == 1 )); then return 1; fi
        __fvm_x=0
        for __fvm_e in "${__fmr_i[@]}"; do
            if fv.fm._cutn "$__fvm_e"; then __fvm_x=0; else __fvm_x=$(( __fvm_x + 1 )); fi
            if (( __fvm_x == 3 )); then break; fi
        done
        return 0
    fi
    for __fvm_i in "${!__fmr_i[@]}"; do
        __fvm_x=${__fmr_c[__fvm_i]}
        # (\x01 is a wide one's second cell: a character the cut halves goes, the pad's blank stands there)
        if [[ ${__fvm_x:__fvm_l:1} == $'\x01' ]]; then __fvm_x=${__fvm_x:0:__fvm_l-1}; else __fvm_x=${__fvm_x:0:__fvm_l}; fi
        __fvm_x+=${__FV_FM_PAD:0:__fvm_l-${#__fvm_x}}
        __fvm_cn[__fmr_i[__fvm_i]]=$__fvm_l/0/${__fvm_x//$'\x01'/}
    done
}

# fv.fm._fills ENTRY... — fv.fm._fill for fv.fm._paint's entries (its
# locals): the plain ones (a file, a size of at most 7 digits, an mtime of 1
# to 11 digits after 1970) in one pass, one printf for their dates
fv.fm._fills() {
    local -n __fvm_zs=__FMFV_${__fvm_n}_size __fvm_zt=__FMFV_${__fvm_n}_mtime
    local - __fvm_e __fvm_x __fvm_b IFS=$'\n'
    local -a __fmr_i=() __fmr_c=()
    set -f
    for __fvm_e; do
        __fvm_x=${__fvm_zs[__fvm_e]-} __fvm_b=${__fvm_zt[__fvm_e]-}
        if [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_e != "$__fvm_up" && ${__fvm_ld[__fvm_e]-} != 1 \
            && $__fvm_x == [0123456789]* && $__fvm_x != *[!0123456789]* && ${#__fvm_x} -le 7 && $__fvm_x != 0?* \
            && $__fvm_b == [123456789]* && $__fvm_b != *[!0123456789]* && ${#__fvm_b} -le 11 ]]; then
            __fvm_fs[__fvm_e]=$__fvm_x __fmr_i+=("$__fvm_e") __fmr_c+=("$__fvm_b")
        else fv.fm._fill "$__fvm_n" "$__fvm_e"; fi
    done
    if (( ! ${#__fmr_i[@]} )); then return 0; fi
    printf -v __fvm_x '%(%Y-%m-%d %H:%M)T\n' "${__fmr_c[@]}"
    __fmr_c=($__fvm_x) __fvm_x=0
    for __fvm_e in "${__fmr_i[@]}"; do __fvm_fd[__fvm_e]=${__fmr_c[__fvm_x]:0:16} __fvm_x=$(( __fvm_x + 1 )); done
}

# fv.fm._paintr Y1 Y2 — fv.fm._paint's rows (its locals), one after the
# other, any mode; into __fmr_t / __fmr_a at their row numbers. Brief mode
# with a page to draw: the names of each column cut in one pass first
# (fv.fm._cutn)
fv.fm._paintr() {
    if (( __fvm_nc > 1 && $2 - $1 > 2 )); then
        local __fvm_l
        for (( __fvm_j = 0; __fvm_j < __fvm_nc; __fvm_j++ )); do
            # (the column's name cells, as the loop below counts them)
            __fvm_i=$(( __fvm_j * __fvm_h + $1 + __fvm_t )) __fvm_x=$(( __fvm_j * __fvm_cw ))
            __fvm_l=$(( __fvm_x + __fvm_cw - 1 > __fvm_w ? __fvm_w - __fvm_x - 1 : __fvm_cw - 2 ))
            if (( __fvm_i >= 0 && __fvm_i < __fvm_r && __fvm_l > 0 )); then fv.fm._cutn "${__fvm_or[@]:__fvm_i:$2-$1}" || :; fi
        done
    fi
    for (( __fvm_y = $1; __fvm_y < $2; __fvm_y++ )); do
        __fvm_rt='' __fvm_ra=''
        for (( __fvm_j = 0; __fvm_j < __fvm_nc; __fvm_j++ )); do
            __fvm_x=$(( __fvm_j * __fvm_cw ))
            if (( __fvm_x >= __fvm_w )); then break; fi
            __fvm_k=$(( __fvm_cw - 1 ))
            if (( __fvm_x + __fvm_k > __fvm_w )); then __fvm_k=$(( __fvm_w - __fvm_x )); fi
            __fvm_k=$(( __fvm_k - (__fvm_sw ? __fvm_sw + 1 : 0) - (__fvm_dw ? __fvm_dw + 1 : 0) ))
            __fvm_i=$(( __fvm_j * __fvm_h + __fvm_y + __fvm_t )) __fvm_c=1 __fvm_dv=$__fvm_d __fvm_q='' __fvm_z=''
            if (( __fvm_i >= 0 && __fvm_i < __fvm_r )) && [[ -n ${__fvm_or[__fvm_i]-} ]]; then
                __fvm_e=${__fvm_or[__fvm_i]}
                fv.fm._ent
                if (( __fvm_sw )); then
                    if [[ -z ${__fvm_fs[__fvm_e]+x} ]]; then fv.fm._fill "$__fvm_n" "$__fvm_e"; fi
                    __fvm_q=${__fvm_fs[__fvm_e]} __fvm_z=${__fvm_fd[__fvm_e]-}
                fi
                if (( __fvm_i == __fvm_f && __fvm_act )); then
                    if [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=7; else __fvm_c=6; fi
                elif [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=5; fi
            else
                __fvm_s=${__FV_FM_PAD:0:__fvm_k}
            fi
            __fvm_a=${FV_DRAW_PAL:__fvm_c-1:1}
            __fvm_a=${__fvm_a:-$__FV_VW_ERRSYM}
            if [[ -z ${__FV_FM_AT[$__fvm_a]+x} ]]; then __FV_FM_AT[$__fvm_a]=${__FV_FM_PAD// /"$__fvm_a"}; fi
            if (( __fvm_c == 6 || __fvm_c == 7 )); then __fvm_dv=$__fvm_a; fi
            __fvm_rt+=$__fvm_s __fvm_ra+=${__FV_FM_AT[$__fvm_a]:0:__fvm_k}
            if (( __fvm_sw )); then __fvm_rt+="│${__FV_FM_PAD:0:__fvm_sw-${#__fvm_q}}$__fvm_q" __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_sw}; fi
            if (( __fvm_dw )); then __fvm_rt+="│$__fvm_z${__FV_FM_PAD:0:__fvm_dw-${#__fvm_z}}" __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_dw}; fi
            if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_rt+='│' __fvm_ra+=$__fvm_d; fi
        done
        __fmr_t[__fvm_y]=$__fvm_rt __fmr_a[__fvm_y]=$__fvm_ra
    done
}

# fv.fm._ent — fv.fm._paint's entry __fvm_e in __fvm_k cells (its locals):
# __fvm_s = the type mark + the name cut and padded, __fvm_c = its kind's
# colour (2 folder, 3 executable, 4 link, 8 link to nothing, else 1)
fv.fm._ent() {
    local __fvm_m=${__fvm_kd[__fvm_e]-} __fvm_o=' ' __fvm_l=$(( __fvm_k - 1 )) __fvm_x=${__fvm_nm[__fvm_e]-} __fvm_b=${__fvm_md[__fvm_e]-}
    if [ "$__fvm_e" = "$__fvm_up" ] || [ "$__fvm_m" = d ]; then __fvm_o=/ __fvm_c=2
    elif [ "$__fvm_m" = l ]; then
        __fvm_o=@ __fvm_c=4
        if [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then __fvm_o='~'; elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then __fvm_o='!' __fvm_c=8; fi
    elif [ "$__fvm_m" = o ]; then __fvm_o='|'
    elif [ "$__fvm_m" = f ] && [[ -n $__fvm_b && $__fvm_b != *[!01234567]* && ${#__fvm_b} -le 6 ]] && (( 8#$__fvm_b & 8#111 )); then __fvm_o='*' __fvm_c=3
    fi
    if (( __fvm_l < 0 )); then __fvm_s=''; return 0; fi
    if [[ $__fvm_x != $__FV_VS_PNA ]]; then
        __fvm_x=${__fvm_x:0:__fvm_l}
        __fvm_s=$__fvm_o$__fvm_x${__FV_FM_PAD:0:__fvm_l-${#__fvm_x}}
        return 0
    fi
    local -n __fvm_cn=__FMFV_${__fvm_n}_fnm
    if [[ ${__fvm_cn[__fvm_e]-} != "$__fvm_l/"* ]]; then fv.fm._cut "$__fvm_x" "$__fvm_l"; __fvm_cn[__fvm_e]=$__fvm_l/$REPLY; fi
    __fvm_s=$__fvm_o${__fvm_cn[__fvm_e]#*/*/}
}

# fv.fm._fmt NAME — REPLY = NAME with each format character `?`: U+200B-200F
# (zero-width, marks), U+2028-202E (separators, embeddings, overrides),
# U+2066-2069 (isolates), U+FEFF, U+F000-F0FF (Cygwin's stand-ins for bytes
# a name cannot hold): a terminal draws none of them as a cell. Bytes, in C
# (a readonly LC_ALL that is not C: as it reads them, maybe none mapped)
fv.fm._fmt() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fmc_x=$1
    if [[ $__fmc_x == *[$'\xe2\xef']* ]]; then
        __fmc_x=${__fmc_x//$'\xe2\x80'[$'\x8b'-$'\x8f'$'\xa8'-$'\xae']/?}
        __fmc_x=${__fmc_x//$'\xe2\x81'[$'\xa6'-$'\xa9']/?}
        __fmc_x=${__fmc_x//$'\xef'[$'\x80'-$'\x83'][$'\x80'-$'\xbf']/?}
        __fmc_x=${__fmc_x//$'\xef\xbb\xbf'/?}
    fi
    REPLY=$__fmc_x
}

# fv.fm._cl NAME — the caller's __fmc_l / __fmc_c (locals): NAME's clusters
# and their cells, safe to draw: fv.fm._fmt's characters, fv.video's control
# characters and invalid sequences, and a first cluster that a blank before
# it would take in (a combining or zero-width start) each `?`; the caller's
# __fmc_o 1 when any of these was there, else 0. rc 1: clusters refused NAME
fv.fm._cl() {
    local __fmc_s IFS=''
    local -a __fmc_y=() __fmc_z=()
    fv.fm._fmt "$1"
    __fmc_s=$REPLY __fmc_l=() __fmc_c=() __fmc_o=0
    if ! [ "$__fmc_s" = "$1" ]; then __fmc_o=1; fi
    fv.video.clusters "$__fmc_s" __fmc_l __fmc_c || return 1
    if ! [ "${__fmc_l[*]}" = "$__fmc_s" ]; then __fmc_o=1; fi
    if (( ${#__fmc_l[@]} )) && [[ ${__fmc_l[0]} == $__FV_VS_PNA ]] && fv.video.clusters " ${__fmc_l[0]}" __fmc_y __fmc_z \
        && (( ${#__fmc_y[@]} == 1 )); then
        __fmc_l[0]='?' __fmc_c[0]=1 __fmc_o=1
    fi
    return 0
}

# fv.fm._cut NAME W — REPLY = O/ + NAME in exactly W cells (W >= 0; O 1 when
# fv.fm._odd): fv.fm._cl's clusters while they fit, then blanks (a wide one
# the cut would halve leaves a blank). The locals are __fmc_*: clusters
# refuses array names starting with __fv
fv.fm._cut() {
    local __fmc_k=0 __fmc_n=0 __fmc_t='' __fmc_o=0 __fmc_w=$(( $2 < 0 ? 0 : $2 ))
    local -a __fmc_l=() __fmc_c=()
    if fv.fm._cl "$1"; then
        for (( ; __fmc_k < ${#__fmc_l[@]}; __fmc_k++ )); do
            if (( __fmc_n + __fmc_c[__fmc_k] > __fmc_w )); then break; fi
            __fmc_t+=${__fmc_l[__fmc_k]} __fmc_n=$(( __fmc_n + __fmc_c[__fmc_k] ))
        done
    fi
    REPLY=$__fmc_o/$__fmc_t${__FV_FM_PAD:0:__fmc_w-__fmc_n}
}

# fv.fm._odd NAME — rc 0 when fv.fm._cl changes NAME (a control or format
# character, an invalid UTF-8 sequence, a combining or zero-width start):
# the mini status then shows it %q-escaped (PLAN §5.4)
fv.fm._odd() {
    [[ $1 == $__FV_VS_PNA ]] || return 1
    local __fmc_o=0
    local -a __fmc_l=() __fmc_c=()
    fv.fm._cl "$1" || return 1
    (( __fmc_o ))
}

# fv.fm._fill N E — panel N's size and date strings of entry E into _fsz[E]
# / _fdt[E] (the formats above; '' for a size or an mtime that is not a
# plain integer, a size of 19 digits or more; the date cut to 16)
fv.fm._fill() {
    local -n __fvm_zf=__FMFV_${1}_fsz __fvm_zd=__FMFV_${1}_fdt __fvm_zk=__FMFV_${1}_kind __fvm_zs=__FMFV_${1}_size \
        __fvm_zt=__FMFV_${1}_mtime __fvm_zl=__FMFV_${1}_ld
    local __fvm_v=${__fvm_zs[$2]-} __fvm_m=${__fvm_zt[$2]-} __fvm_u=0 __fvm_b=1024 __fvm_x=KMGTPE __fvm_g='' __fvm_w=1
    if [ "${__fvm_zk[$2]-}" = d ] || [ "${__fvm_zl[$2]-}" = 1 ]; then
        # (a folder: its counted size, `>` before one that could not all be read: a cell less for the number)
        __fvm_v="__FMFV_${1}_dsz[$2]" __fvm_v=${!__fvm_v-} __fvm_g='<DIR>'
        if [[ $__fvm_v == *+ ]]; then __fvm_v=${__fvm_v%+} __fvm_w=10; fi
    fi
    if fv.fm._isUp "$1" "$2"; then __fvm_x=UP--DIR
    elif [[ -z $__fvm_v || $__fvm_v == *[!0123456789]* || ${#__fvm_v} -gt 18 ]]; then __fvm_x=$__fvm_g
    else
        __fvm_v=$(( 10#$__fvm_v )) __fvm_g=''
        if (( __fvm_w > 1 )); then __fvm_g='>'; fi
        if (( __fvm_v < 10000000 / __fvm_w )); then __fvm_x=$__fvm_g$__fvm_v
        else
            while (( __fvm_v / __fvm_b >= 10000 / __fvm_w )); do __fvm_b=$(( __fvm_b * 1024 )) __fvm_u=$(( __fvm_u + 1 )); done
            __fvm_x=$__fvm_g$(( __fvm_v / __fvm_b )).$(( __fvm_v % __fvm_b * 10 / __fvm_b ))${__fvm_x:__fvm_u:1}
        fi
    fi
    __fvm_zf[$2]=$__fvm_x __fvm_x=''
    if [[ -n ${__fvm_m#-} && ${__fvm_m#-} != *[!0123456789]* && ${#__fvm_m} -le 15 ]]; then
        __fvm_v=$(( 10#${__fvm_m#-} ))
        if [[ $__fvm_m == -* ]]; then __fvm_v=$(( -__fvm_v )); fi
        # (-1 / -2 are printf's "now" / "the shell's start": -59, the same minute)
        if (( __fvm_v == -1 || __fvm_v == -2 )); then __fvm_v=-59; fi
        printf -v __fvm_x '%(%Y-%m-%d %H:%M)T' "$__fvm_v"
    fi
    __fvm_zd[$2]=${__fvm_x:0:16}
}

# fv.fm._ctr TEXT W — REPLY = TEXT (ASCII) centred in W cells, cut to W
fv.fm._ctr() {
    if (( $2 < 1 )); then REPLY=''; return 0; fi
    local __fvm_t=${1:0:$2} __fvm_l
    __fvm_l=$(( ($2 - ${#__fvm_t}) / 2 ))
    REPLY=${__FV_FM_PAD:0:__fvm_l}$__fvm_t${__FV_FM_PAD:0:$2-__fvm_l-${#__fvm_t}}
}

# fv.fm._line N — REPLY = N cells of `─`
fv.fm._line() { printf -v REPLY '%*s' "$1" ''; REPLY=${REPLY// /─}; }

# TFmBar.Draw — Part h: the column titles (`Name`, `Size`, `Modify time`
# centred, colour 9; the dividers 1), one writeLine. Part s: the divider line
# (`┴` under the dividers; at its start, colour 9, ` incomplete ` for INC[N]
# 1, ` cannot read ` for 2, when the first name column has room) and the
# focused entry: its name (%q-escaped when fv.fm._odd; the cut _fnm holds
# when it fits), MC's brief size (UP--DIR, SUB-DIR for a folder without a
# counted size or a link to one, SYMLINK for another link, else the size
# column's) and the date; one
# writeLines of the two rows, the entry row alone while SO is 1. REPLY kept
fv.fm._barDraw() {
    if ! [ "${FV_DRAW_VIEW-}" = "$1" ]; then return 0; fi
    local -n __fvm_b=${1}_data
    local __fvm_n=${__fvm_b[Num]:-0} __fvm_w=${__fvm_b[SizeX]:-0} __fvm_rp=${REPLY-} __fvm_c=${FV_DRAW_PAL:0:1} __fvm_hc=${FV_DRAW_PAL:8:1}
    local __fvm_h=${__fvm_b[Part]-} __fvm_nc __fvm_cw __fvm_sw __fvm_dw __fvm_j __fvm_x __fvm_k __fvm_t='' __fvm_a='' __fvm_v __fvm_e __fvm_s __fvm_q __fvm_tt='' __fvm_dv=''
    local -a __fmr_t=() __fmr_a=()
    __fvm_c=${__fvm_c:-$__FV_VW_ERRSYM} __fvm_hc=${__fvm_hc:-$__FV_VW_ERRSYM}
    for __fvm_v in "$__fvm_c" "$__fvm_hc"; do
        if [[ -z ${__FV_FM_AT[$__fvm_v]+x} ]]; then __FV_FM_AT[$__fvm_v]=${__FV_FM_PAD// /"$__fvm_v"}; fi
    done
    fv.fm._geo "$__fvm_n" "$__fvm_w"
    if [ "$__fvm_h" = s ] && ! [ "$__FV_FM_SO" = 1 ] && [ "${__FV_FM_INC[$__fvm_n]-}" = 0 ] && fv.fm._tot "$__fvm_n" "$__fvm_w"; then __fvm_tt=$REPLY; fi
    for (( __fvm_j = 0; __fvm_j < __fvm_nc; __fvm_j++ )); do
        if [ "$__FV_FM_SO" = 1 ] && [ "$__fvm_h" = s ]; then break; fi
        __fvm_x=$(( __fvm_j * __fvm_cw ))
        if (( __fvm_x >= __fvm_w )); then break; fi
        __fvm_k=$(( __fvm_cw - 1 ))
        if (( __fvm_x + __fvm_k > __fvm_w )); then __fvm_k=$(( __fvm_w - __fvm_x )); fi
        __fvm_k=$(( __fvm_k - (__fvm_sw ? __fvm_sw + 1 : 0) - (__fvm_dw ? __fvm_dw + 1 : 0) ))
        if [ "$__fvm_h" = h ]; then
            fv.fm._ctr Name "$__fvm_k"; __fvm_t+=$REPLY __fvm_a+=${__FV_FM_AT[$__fvm_hc]:0:__fvm_k}
            if (( __fvm_sw )); then fv.fm._ctr Size "$__fvm_sw"; __fvm_t+="│$REPLY" __fvm_a+=$__fvm_c${__FV_FM_AT[$__fvm_hc]:0:__fvm_sw}; fi
            if (( __fvm_dw )); then fv.fm._ctr 'Modify time' "$__fvm_dw"; __fvm_t+="│$REPLY" __fvm_a+=$__fvm_c${__FV_FM_AT[$__fvm_hc]:0:__fvm_dw}; fi
            if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_t+='│' __fvm_a+=$__fvm_c; fi
            continue
        fi
        if [[ -n $__fvm_tt ]]; then   # (the totals: the line is built below, over the dividers' cells)
            if (( __fvm_sw )); then __fvm_dv+=" $(( __fvm_x + __fvm_k ))"; fi
            if (( __fvm_dw )); then __fvm_dv+=" $(( __fvm_x + __fvm_k + (__fvm_sw ? __fvm_sw + 1 : 0) ))"; fi
            if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_dv+=" $(( __fvm_x + __fvm_cw - 1 ))"; fi
            continue
        fi
        __fvm_v=''
        if (( ! __fvm_j )); then
            if [ "${__FV_FM_INC[$__fvm_n]-}" = 1 ]; then __fvm_v=' incomplete '; elif [ "${__FV_FM_INC[$__fvm_n]-}" = 2 ]; then __fvm_v=' cannot read '; fi
        fi
        if [[ -n $__fvm_v ]] && (( ${#__fvm_v} <= __fvm_k )); then
            # (a `─` before the label when there is room)
            __fvm_x=$(( __fvm_k > ${#__fvm_v} ))
            fv.fm._line "$(( __fvm_k - ${#__fvm_v} - __fvm_x ))"
            if (( __fvm_x )); then __fvm_t+='─'; fi
            __fvm_t+=$__fvm_v$REPLY __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_x}${__FV_FM_AT[$__fvm_hc]:0:${#__fvm_v}}${__FV_FM_AT[$__fvm_c]:0:__fvm_k-${#__fvm_v}-__fvm_x}
        else
            fv.fm._line "$__fvm_k"; __fvm_t+=$REPLY __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_k}
        fi
        if (( __fvm_sw )); then fv.fm._line "$__fvm_sw"; __fvm_t+="┴$REPLY" __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_sw+1}; fi
        if (( __fvm_dw )); then fv.fm._line "$__fvm_dw"; __fvm_t+="┴$REPLY" __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_dw+1}; fi
        if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_t+='┴' __fvm_a+=$__fvm_c; fi
    done
    if [[ -n $__fvm_tt ]]; then   # (a cell at a time: the label in the titles' colour from cell 1, `┴` on the dividers, `─` else)
        __fvm_dv+=' '
        for (( __fvm_j = 0; __fvm_j < __fvm_w; __fvm_j++ )); do
            if (( __fvm_j >= 1 && __fvm_j <= ${#__fvm_tt} )); then __fvm_t+=${__fvm_tt:__fvm_j-1:1} __fvm_a+=$__fvm_hc
            elif [[ $__fvm_dv == *" $__fvm_j "* ]]; then __fvm_t+=┴ __fvm_a+=$__fvm_c
            else __fvm_t+=─ __fvm_a+=$__fvm_c; fi
        done
    fi
    if [ "$__fvm_h" = h ]; then fv.views.writeLine 0 0 1 "$__fvm_t" "$__fvm_a" || :; REPLY=$__fvm_rp; return 0; fi
    __fmr_t[0]=$__fvm_t __fmr_a[0]=$__fvm_a __fmr_t[1]=${__FV_FM_PAD:0:__fvm_w} __fmr_a[1]=${__FV_FM_AT[$__fvm_c]:0:__fvm_w}
    __fvm_v=${__FV_FM_P[$__fvm_n]-}
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then
        local -n __fvm_pd=${__fvm_v}_data __fvm_or=__FMFV_${__fvm_n}_ord __fvm_nm=__FMFV_${__fvm_n}_name __fvm_kd=__FMFV_${__fvm_n}_kind \
            __fvm_ld=__FMFV_${__fvm_n}_ld __fvm_fs=__FMFV_${__fvm_n}_fsz __fvm_fd=__FMFV_${__fvm_n}_fdt __fvm_cn=__FMFV_${__fvm_n}_fnm
        __fvm_e=${__fvm_or[${__fvm_pd[Focused]:-0}]-}
    fi
    if [[ -n ${__fvm_e-} ]]; then
        # (the name's cells: the full mode's name column, or the whole row)
        __fvm_t=${__fvm_nm[__fvm_e]-} __fvm_q=$(( __fvm_w - 25 < 1 ? __fvm_w : __fvm_w - 26 ))
        if [[ $__fvm_t != $__FV_VS_PNA ]]; then REPLY=${__fvm_t:0:__fvm_q}; REPLY+=${__FV_FM_PAD:0:__fvm_q-${#REPLY}}   # (padded by the cut's length: a negative one counts from the end)
        elif [[ ${__fvm_cn[__fvm_e]-} == "$__fvm_q/0/"* ]]; then REPLY=${__fvm_cn[__fvm_e]#*/*/}
        else
            fv.fm._cut "$__fvm_t" "$__fvm_q"
            if [[ $REPLY == 1/* ]]; then printf -v __fvm_t '%q' "$__fvm_t"; fv.fm._cut "$__fvm_t" "$__fvm_q"; fi
            REPLY=${REPLY#*/}
        fi
        __fmr_t[1]=$REPLY
        if (( __fvm_w - 25 >= 1 )); then
            if [[ -z ${__fvm_fs[__fvm_e]+x} ]]; then fv.fm._fill "$__fvm_n" "$__fvm_e"; fi
            __fvm_s=${__fvm_fs[__fvm_e]} __fvm_t=${__fvm_fd[__fvm_e]-}
            if fv.fm._isUp "$__fvm_n" "$__fvm_e"; then :
            elif [ "$__fvm_s" = '<DIR>' ]; then __fvm_s=SUB-DIR
            elif [ "${__fvm_kd[__fvm_e]-}" = d ]; then :   # (its counted size)
            elif [ "${__fvm_kd[__fvm_e]-}" = l ]; then __fvm_s=SYMLINK; fi
            __fmr_t[1]+="  ${__FV_FM_PAD:0:7-${#__fvm_s}}$__fvm_s $__fvm_t${__FV_FM_PAD:0:16-${#__fvm_t}}"
        fi
    fi
    if [[ -n $__FV_FM_ST ]] && [ "$__FV_FM_SN" = "$__fvm_n" ]; then fv.fm._cut "$__FV_FM_ST" "$__fvm_w"; __fmr_t[1]=${REPLY#*/}; fi   # (a command's status, stage 11)
    if [ "$__FV_FM_QN" = "$__fvm_n" ]; then fv.fm._cut "Search: $__FV_FM_QP" "$__fvm_w"; __fmr_t[1]=${REPLY#*/}; fi   # (the quick search's prefix, in place of the entry)
    if [[ -n $__FV_FM_RDT ]] && [ "$__FV_FM_RDN" = "$__fvm_n" ]; then fv.fm._cut "$__FV_FM_RDT" "$__fvm_w"; __fmr_t[1]=${REPLY#*/}; fi   # (a read that takes long)
    if [ "$__FV_FM_SO" = 1 ]; then fv.views.writeLine 0 1 1 "${__fmr_t[1]}" "${__fmr_a[1]}" || :
    else fv.views.writeLines 0 0 __fmr_t __fmr_a || :; fi
    REPLY=$__fvm_rp
}

# fv.fm._bars N — panel N's column titles and mini status drawn (live ones)
fv.fm._bars() {
    local __fvm_v
    for __fvm_v in "${__FV_FM_H[$1]-}" "${__FV_FM_S[$1]-}"; do
        if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then fv.views.drawView "$__fvm_v" || :; fi
    done
}

# ---- physical path checks (stage 13, PLAN §5.4, §5.5, §6.2 S1 S6 S7 S8) -------------------
# What every writing operation (mkdir, delete, copy, move: stages 14-20) asks
# before it touches a path. Paths come from the panel arrays only (S1:
# fv.fm._join, fv.fm._epath). The checks are PHYSICAL — a panel enters a
# link to a folder logically (§5.5), so its folder's path may run through
# links. What a path really names and what lies above it is tpath's: isInside
# and physicalAncestors walk X, X/.., X/../.. (never by dirname: a link in the
# middle fools it), getRuntimePath gives the form in which the Windows
# runtimes take `..` physically, driveRoots and isRoot the roots, all by stats,
# no fork (why so, and the limits: tpath.sh, "Physical paths"). Here are the
# questions and their words.
#
# FAIL CLOSED: tpath answers "not known" (rc 3: `path`, `notdir`, `deep`) apart
# from "no" (rc 1). Each check goes on only on the one answer that allows it: the
# jail on isInside's 0, "into itself" and S7 on 1, a list of ancestors on
# physicalAncestors' 0, a delete or a move on isRoot's 1. tpath answers in
# RESULT, these functions in REPLY: they keep the caller's RESULT (`local
# RESULT`). getRuntimePath and getPhysicalPath print their value in a subshell
# (a batch's process: among the tool's messages): always `>/dev/null`. An empty
# path is a malformed call to tpath: it is `dots` for a source, `notdir` for a
# folder here. Where inode numbers are made up (FAT, exFAT, some SMB shares) two
# spellings of one folder are two for `-ef`: the jail then refuses (fails
# closed), into itself, the same file and S7 miss (fail open). The answer: the rc,
# and REPLY = a reason word ('' with rc 0) for a dialog (a caller that keeps
# its REPLY says `local REPLY`):
#   outside   not physically inside the jail (S8)
#   jail      KFM_JAIL set but not an absolute path (`/…`; C:/…, C:\… on the
#             Windows runtimes) of a folder, or one that cannot be
#             placed: every path refused (fail closed). KFM_JAIL unset: no
#             jail, every path allowed
#   jailroot  the jail itself as a source (S8)
#   dots      a source whose last component is empty, `.` or `..`
#   notdir    a folder to walk (a target, a source's folder) is no folder
#   deep      the step limit of a walk reached without an answer
#   path      a path tpath.getRuntimePath cannot place (refused)
#   itself    a folder into itself or below itself (S6)
#   same      the source already in the target folder: the item onto
#             itself (stage 19's policy)
#   keep      never a delete target (S7)

# fv.fm._join DIR NAME — REPLY = NAME in the folder DIR (S1, §5.4): DIR's
# trailing `/`s dropped, then `/` and NAME: `/` + NAME is `/NAME`, never
# `//NAME` (a UNC path on the Windows runtimes); C:/ + NAME is C:/NAME. NAME
# is one name as listed (not empty, no `/`: no trailing `/` in REPLY), taken
# as it is: never split, never a pattern (a leading `-`: callers put `--`
# before a path, S1)
fv.fm._join() { REPLY=${1%"${1##*[!/]}"}/$2; }

# fv.fm._epath N E — REPLY = the path of entry E of panel N (an index into
# the five arrays, as _ord holds): fv.fm._join of D[N] and _name[E], from
# the panel arrays only, never from display text (_dn, _fnm). rc 1, REPLY
# '': E is no entry's index, or the panel has no folder
fv.fm._epath() {
    local -n __fvm_nm=__FMFV_${1}_name
    REPLY=''
    if [[ -z $2 || $2 == *[!0123456789]* || ${#2} -gt 9 || -z ${__FV_FM_D[$1]-} ]]; then return 1; fi
    if [[ -z ${__fvm_nm[10#$2]+x} ]]; then return 1; fi
    fv.fm._join "${__FV_FM_D[$1]}" "${__fvm_nm[10#$2]}"
}

# fv.fm._jailOk — rc 0, REPLY = the jail (tpath.getRuntimePath's form), when
# KFM_JAIL is an absolute path of a folder (/…; C:/…, C:\…, \\host\share\…
# on the Windows runtimes) that can be placed; else REPLY jail, rc 1
fv.fm._jailOk() {
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_j=$KFM_JAIL RESULT
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_j=${__fvm_j//\\//}
        if [[ $__fvm_j == ["$__fvm_l"]:/* ]]; then __fvm_j=/$__fvm_j; fi
    fi
    if [[ $__fvm_j == /* ]] && tpath.getRuntimePath "$KFM_JAIL" >/dev/null && [[ -d $RESULT ]]; then REPLY=$RESULT; return 0; fi
    REPLY=jail
    return 1
}

# fv.fm._jail PATH — S8 for a source (an entry copied, moved, renamed or
# deleted): rc 0 when KFM_JAIL is unset, or PATH lies physically inside the
# jail. Its last component is never followed (a link `out` in the jail
# pointing out is an entry inside: a copy copies the link, a delete removes
# it): PATH's folder — tpath.getRuntimePath's PATH less its last component, textually
# (`/` for a top-level name, `.` for a bare one) — is walked to the jail.
# rc 1, REPLY jail, path, dots, jailroot (PATH, not a link, is the jail),
# outside, notdir (PATH's folder is gone), deep. A selection shares its
# folder: fv.fm._jailD of the folder once, then the dots test per name, gives
# the same answers
fv.fm._jail() {
    local __fvm_d __fvm_j __fvm_p='' RESULT
    REPLY=''
    if [[ -z ${KFM_JAIL+x} ]]; then return 0; fi
    fv.fm._jailOk || return 1
    __fvm_j=$REPLY
    if [[ -n $1 ]]; then
        tpath.getRuntimePath "$1" >/dev/null || { REPLY=path; return 1; }
        __fvm_p=$RESULT
    fi
    __fvm_d=${__fvm_p##*/} REPLY=''
    if [[ -z $__fvm_d ]] || [ "$__fvm_d" = . ] || [ "$__fvm_d" = .. ]; then REPLY=dots; return 1; fi
    if ! [[ -L $__fvm_p ]] && [[ $__fvm_p -ef $__fvm_j ]]; then REPLY=jailroot; return 1; fi
    __fvm_d=.
    if [[ $__fvm_p == */* ]]; then __fvm_d=${__fvm_p%/*}/; fi
    fv.fm._jailD "$__fvm_d"
}

# fv.fm._jailD DIR — S8 for a folder written into (a target folder, a
# selection's folder): followed, it is where items land. rc 0 when KFM_JAIL
# is unset, or DIR is the jail or lies physically inside it (tpath.isInside:
# its 0 only; not known is refused). rc 1, REPLY jail, path, outside, notdir, deep
fv.fm._jailD() {
    local __fvm_r=0 __fvm_j RESULT
    REPLY=''
    if [[ -z ${KFM_JAIL+x} ]]; then return 0; fi
    fv.fm._jailOk || return 1
    __fvm_j=$REPLY REPLY=''
    tpath.isInside "$1" "$__fvm_j" || __fvm_r=$?
    case $__fvm_r in 0) return 0 ;; 1) REPLY=outside ;; 3) REPLY=${RESULT:-notdir} ;; *) REPLY=notdir ;; esac
    return 1
}

# fv.fm._into SRC DIR — S6 for a copy or move of the entry SRC into the
# folder DIR (the jail is fv.fm._jail's; both by tpath.getRuntimePath): rc 1,
# REPLY itself, when SRC is a real folder (a link is copied as a link, never
# followed) and DIR is SRC or lies physically inside it (tpath.isInside:
# only its 1 goes on); rc 2, REPLY same, when SRC's folder (as fv.fm._jail takes it)
# is DIR: the item onto itself. rc 1 also with REPLY path (either cannot be
# placed: refused), dots, notdir (DIR is no folder), deep. rc 0, REPLY ''
fv.fm._into() {
    local __fvm_s='' __fvm_t='' __fvm_d __fvm_r=0 RESULT
    if [[ -n $1 ]]; then
        tpath.getRuntimePath "$1" >/dev/null || { REPLY=path; return 1; }
        __fvm_s=$RESULT
    fi
    if [[ -n $2 ]]; then
        tpath.getRuntimePath "$2" >/dev/null || { REPLY=path; return 1; }
        __fvm_t=$RESULT
    fi
    __fvm_d=${__fvm_s##*/} REPLY=''
    if [[ -z $__fvm_d ]] || [ "$__fvm_d" = . ] || [ "$__fvm_d" = .. ]; then REPLY=dots; return 1; fi
    if ! [[ -d $__fvm_t ]]; then REPLY=notdir; return 1; fi
    if [[ -d $__fvm_s && ! -L $__fvm_s ]]; then
        tpath.isInside "$__fvm_t" "$__fvm_s" || __fvm_r=$?
        case $__fvm_r in 0) REPLY=itself ;; 1) ;; 3) REPLY=${RESULT:-notdir} ;; *) REPLY=notdir ;; esac
        if [[ -n $REPLY ]]; then return 1; fi
    fi
    __fvm_d=.
    if [[ $__fvm_s == */* ]]; then __fvm_d=${__fvm_s%/*}/; fi
    if [[ $__fvm_d -ef $__fvm_t ]]; then REPLY=same; return 2; fi
    return 0
}

# fv.fm._kc N — panel N's S7 list __FMFV_<N>_kc: its folder D[N] and the
# folder's physical ancestors (tpath.physicalAncestors, walked once), the
# drive roots (tpath.driveRoots) and `/`; kept while KK[N] (k + D[N]) holds (a
# read empties it). rc 1 (KR[N]): the walk did not reach a root (D[N] gone or
# unplaceable, the step limit): every folder entry is kept
fv.fm._kc() {
    local __fvm_k="k${__FV_FM_D[$1]-}" __fvm_r=0 RESULT
    local -a __fvm_dr=()
    local -n __fvm_kc=__FMFV_${1}_kc
    if [ "${__FV_FM_KK[$1]-}" = "$__fvm_k" ]; then return "${__FV_FM_KR[$1]:-1}"; fi
    __fvm_kc=()
    __FV_FM_KK[$1]=$__fvm_k __FV_FM_KR[$1]=1
    tpath.physicalAncestors "${__FV_FM_D[$1]-}" "__FMFV_${1}_kc" || __fvm_r=$?
    tpath.driveRoots __fvm_dr || __fvm_r=$?
    __fvm_kc+=(${__fvm_dr[@]+"${__fvm_dr[@]}"} /)
    if (( __fvm_r == 0 )); then __FV_FM_KR[$1]=0; fi
    return "${__FV_FM_KR[$1]}"
}

# fv.fm._keep N E — S7: rc 0, REPLY keep, when entry E of panel N may never
# be a delete target: no such entry, `..` (fv.fm._isUp), a name `.` or `..`,
# a root by its spelling (tpath.isRoot; a UNC share: //host + share), a path
# that cannot be placed, or a real folder (a link is removed as a link:
# S2) that is -ef one of fv.fm._kc's list — the panel's folder or one of its
# ancestors, a drive's root (/proc/cygdrive/a … z on the Windows runtimes),
# `/` (the runtime's own folder there) — or whose panel walk did not finish.
# Per entry: about 2 stats per list item (the walk and the drive scan are
# the panel's, once). rc 1, REPLY '': S7 has nothing against it
fv.fm._keep() {
    local __fvm_p __fvm_a __fvm_r=0 RESULT
    fv.fm._epath "$1" "$2" || { REPLY=keep; return 0; }
    __fvm_p=$REPLY REPLY=keep
    if fv.fm._isUp "$1" "$2" || [ "${__fvm_p##*/}" = . ] || [ "${__fvm_p##*/}" = .. ]; then return 0; fi
    tpath.isRoot "$__fvm_p" || __fvm_r=$?
    if (( __fvm_r != 1 )); then return 0; fi
    tpath.getRuntimePath "$__fvm_p" >/dev/null || return 0
    __fvm_p=$RESULT
    if [[ -L $__fvm_p || ! -d $__fvm_p ]]; then REPLY=''; return 1; fi
    fv.fm._kc "$1" || { REPLY=keep; return 0; }
    local -n __fvm_kc=__FMFV_${1}_kc
    REPLY=keep
    for __fvm_a in "${__fvm_kc[@]}"; do if [[ $__fvm_p -ef $__fvm_a ]]; then return 0; fi; done
    REPLY=''
    return 1
}

# ---- navigation (stage 7, PLAN §5.5, §8.1, §8.3) ----------------------------------------
# A folder is entered through one door, fv.fm._go: the path by fv.fm._abs and
# the join rule (never from display text), fv.fm._load, and a folder that
# cannot be read is a message box (fv.fm._cannot) with the panel as it was.
# A link to a folder is entered logically (`cd -L`: its name stays in the
# path, `..` returns to the parent in the path). Every model call pulls the
# view first (fv.fm._pull) and pushes after (fv.fm._push): the keys move the
# view's Focused / TopItem, the model's FOC / TOP follow at the next call.
#
#   Enter         a folder (kind d, or a link to one: _ld 1): in; `..`: up,
#                 the focus on the folder we came from; an executable file:
#                 `./NAME` run (stage 11); a link to nothing: a message box
#   Ctrl+PgDn     in, as Enter, but `..` and files do nothing (MC)
#   Ctrl+PgUp     up, as Enter on `..` (nothing in a root); Backspace too
#                 while the command line is empty (stage 11, §8.1)
#   Ctrl+R        the panel read again; a folder gone (or unreadable): the
#                 nearest parent that can be read, the focus on the folder
#   Ctrl+U        the panels swapped (folders, settings, marks, focus; the
#                 active side stays)
#   Alt+.         dot names shown / hidden (HID)
#   Alt+F1 / F2   the drive dialog for the left / right panel (Windows
#                 runtimes only; MC has no drive menu on POSIX: the key is
#                 left alone there)
#   double click  Enter on the row under the mouse (a click below the last
#                 row only focuses)
#   Ins           on `..`: nothing is marked (Ins moves down, as MC); on any
#                 other row TListViewer's, for stage 9
#   Space         with an empty command line: marks, the focus stays, a
#                 folder's size counted; Ctrl+L the statistics ("counting"
#                 below)
#   Ctrl+D        the bookmarks ("bookmarks" below)
#   Ctrl+E X A F G V   taken and dropped: TListViewer maps them to
#                 cursor keys and marks (Ctrl+X: TFmApp takes it first);
#                 Ctrl+C is TFmApp's, Ctrl+H is Backspace. Ctrl+S is the
#                 quick search (stage 8, "quick search" below), taken by
#                 TFmApp.HandleEvent before it gets here

# fv.fm._msg FORMAT PARAM... — an error message box (one OK button, FV's
# message box) 64 cells wide, the whole desktop where it is narrower: a path
# fits in it. FORMAT through printf with the PARAMs (a name is a PARAM, never
# in FORMAT); returns when it is closed. A text of more rows than the box has
# makes it higher; more than the desktop has, the PARAMs are cut in their
# middle, so that what follows them (the reason) stays. `-i W` first: an
# information box, W cells wide
fv.fm._msg() {
    local __fvm_f __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y __fvm_h=9 __fvm_t __fvm_n __fvm_i __fvm_k=$FV_MF_ERROR __fvm_m=64
    local -a __fvm_p=()
    if [ "$1" = -i ]; then __fvm_k=$FV_MF_INFORMATION __fvm_m=$2; shift 2; fi
    __fvm_f=$1
    shift
    __fvm_p=("$@")
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > __fvm_m ? __fvm_m : __fvm_sw ))
    for (( __fvm_n = 100; ; __fvm_n -= 8 )); do
        printf -v __fvm_t "$__fvm_f" ${__fvm_p[@]+"${__fvm_p[@]}"}
        fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
        if (( REPLY + 5 <= __fvm_h || REPLY + 5 <= __fvm_sh || __fvm_n < 12 )); then break; fi
        for __fvm_i in "${!__fvm_p[@]}"; do fv.fm._nmid "${__fvm_p[__fvm_i]}" "$__fvm_n"; __fvm_p[__fvm_i]=$REPLY; done
    done
    if (( REPLY + 5 > __fvm_h )); then __fvm_h=$(( REPLY + 5 > __fvm_sh && __fvm_sh >= 9 ? __fvm_sh : REPLY + 5 )); fi
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.msgbox.messageBoxRect "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_f" "$(( __fvm_k | FV_MF_OKBUTTON ))" -- ${__fvm_p[@]+"${__fvm_p[@]}"} || :
}

# fv.fm._cannot DIR — a message box: Cannot read folder DIR: why (does not
# exist, is not a folder, permission denied, cannot be listed, a name that the
# Windows runtimes cut)
fv.fm._cannot() {
    local __fvm_w='permission denied'
    if fv.fm._tooLong "$1"; then __fvm_w=$__FV_FM_LONGNM
    elif ! [[ -e $1 ]]; then __fvm_w='does not exist'
    elif ! [[ -d $1 ]]; then __fvm_w='is not a folder'
    elif [[ -r $1 && -x $1 ]]; then __fvm_w='cannot be listed'; fi
    fv.fm._msg 'Cannot read folder %s: %s' "$1" "$__fvm_w"
}

# fv.fm._tooLong PATH — rc 0: PATH is an entry its folder lists, but its name is
# one the Windows runtimes have cut (to 253 to 255 bytes), so nothing can be opened by
# it. No fork
__FV_FM_LONGNM='its name is too long'
fv.fm._tooLong() {
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || return 1
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_c=${1##*/} __fvm_g __fvm_f='' __fvm_r=1
    if (( ${#__fvm_c} < 253 || ${#__fvm_c} > 255 )) || [[ -e $1 || -L $1 ]]; then return 1; fi
    if shopt -q failglob; then __fvm_f=1; shopt -u failglob; fi
    for __fvm_g in "${1%?}"*; do if [ "$__fvm_g" = "$1" ]; then __fvm_r=0; break; fi; done
    if [[ -n $__fvm_f ]]; then shopt -s failglob; fi
    return "$__fvm_r"
}

# fv.fm._go N DIR [NAME] — panel N on DIR (fv.fm._abs's form), the focus on
# NAME's row when it is shown (the folder we came from). rc 1: DIR cannot be
# read, the message box shown, the panel as it was
fv.fm._go() {
    fv.fm._load "$1" "$2" '' "${3-}" && return 0
    fv.fm._cannot "$2"
    return 1
}

# fv.fm._enter N IN — the focused row of panel N: a folder or a link to one
# is entered (the path joined as §5.4 says: `/` + NAME at the root); `..` goes
# up when IN is 1 (Enter), else nothing (Ctrl+PgDn); a link to nothing: a
# message box; with IN 1 an executable file (an x bit): `./NAME` run as a
# command (fv.fm._exec, stage 11); another file: nothing
fv.fm._enter() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_ld=__FMFV_${1}_ld __fvm_md=__FMFV_${1}_mode
    local __fvm_e __fvm_x __fvm_d
    fv.fm._pull "$1"
    __fvm_e=${__fvm_or[${__FV_FM_FOC[$1]:-0}]-}
    if [[ -z $__fvm_e ]]; then return 0; fi   # (a root whose entries are all hidden: no row, and kd[] would read entry 0)
    if [ "$2" = 1 ] && [ "${__fvm_kd[__fvm_e]-}" = f ]; then fv.fm._det "$1" "$__fvm_e"; fi
    __fvm_x=${__fvm_md[__fvm_e]-}
    if fv.fm._isUp "$1" "$__fvm_e"; then
        if [ "$2" = 1 ]; then fv.fm._up "$1"; fi
    elif [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then
        fv.fm._epath "$1" "$__fvm_e" || return 0
        fv.fm._abs "$REPLY"
        fv.fm._go "$1" "$REPLY" || :
    elif [ "${__fvm_ld[__fvm_e]-}" = 2 ] && [ "$2" = 1 ]; then
        fv.fm._msg 'Cannot open %s: the link points to nothing' "${__fvm_nm[__fvm_e]}"
    elif [ "$2" = 1 ] && [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_x != *[!01234567]* && ${#__fvm_x} -le 6 ]] && (( 8#${__fvm_x:-0} & 8#111 )); then
        # (an executable, stage 11: `./NAME` run as a command, into the history)
        printf -v __fvm_d './%q' "${__fvm_nm[__fvm_e]}"
        fv.histlist.historyAdd "$__FV_FM_HLI" "$__fvm_d" || :
        fv.fm._exec "$1" "$__fvm_d"
    fi
    return 0
}

# fv.fm._up N — panel N one folder up (in the path: a link's parent is the
# folder that holds the link), the focus on the folder we came from; nothing
# in a root
fv.fm._up() {
    local __fvm_d=${__FV_FM_D[$1]} __fvm_n
    if tpath.isRoot "$__fvm_d"; then return 0; fi
    __fvm_n=${__fvm_d##*/}
    __fvm_d=${__fvm_d%/*}
    fv.fm._abs "${__fvm_d:-/}"
    fv.fm._go "$1" "$REPLY" "$__fvm_n" || :
}

# fv.fm._reread N — Ctrl+R: fv.fm._refresh; the folder cannot be read now
# (gone, or no permission): the nearest parent that can be, the focus on the
# folder we came from; none (not even the root): the message box, the panel
# as it was
fv.fm._reread() {
    local __fvm_d=${__FV_FM_D[$1]} __fvm_n
    if fv.fm._refresh "$1"; then return 0; fi
    until tpath.isRoot "$__fvm_d"; do
        __fvm_n=${__fvm_d##*/}
        __fvm_d=${__fvm_d%/*}
        fv.fm._abs "${__fvm_d:-/}"
        __fvm_d=$REPLY
        if fv.fm._load "$1" "$__fvm_d" '' "$__fvm_n"; then return 0; fi
    done
    fv.fm._cannot "$__fvm_d"
}

# fv.fm._xchg A B — the arrays named A and B (both indexed, sparse or not, or
# both associative) exchanged
fv.fm._xchg() {
    # (the attribute of an empty array under the caller's set -u: `local -` puts it back)
    local -
    set +u
    local -n __fvm_a=$1 __fvm_b=$2
    local __fvm_k
    if [[ ${__fvm_a@a} == *A* ]]; then local -A __fvm_t=(); else local -a __fvm_t=(); fi
    for __fvm_k in "${!__fvm_a[@]}"; do __fvm_t["$__fvm_k"]=${__fvm_a["$__fvm_k"]}; done
    __fvm_a=()
    for __fvm_k in "${!__fvm_b[@]}"; do __fvm_a["$__fvm_k"]=${__fvm_b["$__fvm_k"]}; done
    __fvm_b=()
    for __fvm_k in "${!__fvm_t[@]}"; do __fvm_b["$__fvm_k"]=${__fvm_t["$__fvm_k"]}; done
}

# fv.fm._swap — Ctrl+U: panel 0 and panel 1 exchange their listing, display,
# marks, caches and settings (sort, reverse, dirs first, dot names, mode,
# incomplete, folder, focus, top row), no read; both pushed, so the titles and
# the prompt follow. The views and the active side stay
fv.fm._swap() {
    local __fvm_s __fvm_a __fvm_b __fvm_t __fvm_c=''
    fv.fm._pull 0
    fv.fm._pull 1
    for __fvm_s in SORT REV DF HID MODE; do
        __fvm_a="__FV_FM_$__fvm_s[0]" __fvm_b="__FV_FM_$__fvm_s[1]"
        if ! [ "${!__fvm_a-}" = "${!__fvm_b-}" ]; then __fvm_c=1; fi
    done
    for __fvm_s in name kind size mtime mode ld ord dn mk fsz fdt fnm dsz marks; do fv.fm._xchg "__FMFV_0_$__fvm_s" "__FMFV_1_$__fvm_s"; done
    # (_dir: the folder the names are stat-ed in, on demand)
    __fvm_t=$__FMFV_0_dir __FMFV_0_dir=$__FMFV_1_dir __FMFV_1_dir=$__fvm_t
    for __fvm_s in SORT REV DF HID INC UP D FOC TOP MODE FOLD MCN MSZ OLD LZ LZK LZS LNG; do
        __fvm_a="__FV_FM_$__fvm_s[0]" __fvm_b="__FV_FM_$__fvm_s[1]" __fvm_t=${!__fvm_a-}
        printf -v "$__fvm_a" '%s' "${!__fvm_b-}"
        printf -v "$__fvm_b" '%s' "$__fvm_t"
    done
    fv.fm._push 0
    fv.fm._push 1
    if [[ -n $__fvm_c ]]; then fv.fm._cfgSave || :; fi
}

# fv.fm._drive N — the drive dialog of the Windows runtimes (fv.fm._pAct calls it
# only on those): a TDialog "Left drive" / "Right drive" with a TListBox of
# tdirectory.getLogicalDrives (C: D: …) and OK / Cancel; Enter or OK loads
# the focused drive's root (C:/) into panel N through fv.fm._go (a drive that
# cannot be read, no media: the message box). The active panel stays
fv.fm._drive() {
    local __fvm_d __fvm_l __fvm_h __fvm_x __fvm_y __fvm_s __fvm_sw __fvm_sh IFS=' '
    tdirectory.getLogicalDrives >/dev/null 2>&1 || return 0
    __FMFV_drv=($RESULT)
    if (( ! ${#__FMFV_drv[@]} )); then return 0; fi
    __fvm_h=$(( (${#__FMFV_drv[@]} > 10 ? 10 : ${#__FMFV_drv[@]}) + 6 ))
    fv.fm._scr
    if (( __fvm_h > __fvm_sh && __fvm_sh >= 6 )); then __fvm_h=$__fvm_sh; fi
    __fvm_x=$(( (__fvm_sw - 30) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    __fvm_s='Right drive'
    if [ "$1" = 0 ]; then __fvm_s='Left drive'; fi
    fv.views._newReserved "$FV_DESKTOP" fmdrive TDialog "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 30 ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_s" || return 0
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" list TListBox 2 2 28 "$(( __fvm_h - 4 ))" 1 '' || :
    __fvm_l=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_l" || :
    fv.dialogs.newList "$__fvm_l" __FMFV_drv || :
    fv.views._newReserved "$__fvm_d" ok TButton 4 "$(( __fvm_h - 3 ))" 14 "$(( __fvm_h - 1 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton 16 "$(( __fvm_h - 3 ))" 26 "$(( __fvm_h - 1 ))" 'Cancel' cmCancel 0 || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_s=${RESULT-}
    local -n __fvm_ld=${__fvm_l}_data
    __fvm_x=${__fvm_ld[Focused]:-0}
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    if [ "$__fvm_s" = cmOK ]; then
        fv.fm._abs "${__FMFV_drv[__fvm_x]-}"
        fv.fm._go "$1" "$REPLY" || :
    fi
    return 0
}

# fv.fm._pAct V — the panel's own keys (§8.1) and its double click, before
# TListViewer's (the table above). The event is cleared when taken. rc 0
# taken, the panel and the bars drawn; 2 taken, the focus may have moved
# (fv.fm._pEvent draws the mini status); 1 not the panel's
fv.fm._pAct() {
    local -n __fvm_d=${1}_data
    local __fvm_n=${__fvm_d[Num]:-0} __fvm_f=${__fvm_d[Focused]:-0} __fvm_a='' __fvm_m __fvm_x __fvm_y __fvm_h __fvm_c __fvm_hit=0
    local -n __fvm_or=__FMFV_${__fvm_n}_ord
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        case $FV_EV_KEY in
            kbEnter) __fvm_a=enter ;;
            kbCtrlPgDn) __fvm_a=into ;;
            kbCtrlPgUp) __fvm_a=up ;;
            kbCtrlR) __fvm_a=reread ;;
            kbCtrlU) __fvm_a=swap ;;
            kbCtrlL) __fvm_a=stat ;;
            kbBack) __fvm_a=up ;;
            kbAltPeriod) __fvm_a=dot ;;
            kbAltF1) __fvm_a=drive0 ;;
            kbAltF2) __fvm_a=drive1 ;;
            kbCtrlD) __fvm_a=book ;;
            kbCtrl[EXAFGV]) __fvm_a=drop ;;
            kbChar) case $FV_EV_CHAR in '+') __fvm_a=sel1 ;; -) __fvm_a=sel0 ;; '*') __fvm_a=inv ;; ' ') __fvm_a=space ;; esac ;;   # (with the quick search on TFmApp.HandleEvent has taken the key: fv.fm._qs)
        esac
        if [[ $__fvm_a == drive? && $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then __fvm_a=''; fi
    elif [ "$FV_EV_WHAT" = evMouseDown ]; then
        if (( ${FV_EV_MOUSE_BUTTONS:-0} & 2 )); then __fvm_a=rclick
        elif [ "${FV_EV_MOUSE_DOUBLE:-0}" = 1 ]; then __fvm_a=dbl; fi
    fi
    if [[ -z $__fvm_a ]]; then return 1; fi
    if [ "$__fvm_a" = dbl ] || [ "$__fvm_a" = rclick ]; then
        # (FV's mouse-down on the item under the mouse, TListViewer's SelectItem
        # without its mark toggle; a click past the last row only focuses. A right
        # click: the panel made current as a left click does, the row under it
        # marked and the focus on the row below it, as Ins does)
        __fvm_h=${__fvm_d[SizeY]:-1} __fvm_c=${__fvm_d[NumCols]:-1} __fvm_x=$(( FV_EV_MOUSE_X - __FV_VW_AX[$1] )) __fvm_y=$(( FV_EV_MOUSE_Y - __FV_VW_AY[$1] ))
        if (( __fvm_h < 1 )); then __fvm_h=1; fi
        if (( __fvm_c < 1 )); then __fvm_c=1; fi
        __fvm_f=$(( __fvm_y + __fvm_h * (__fvm_x / (${__fvm_d[SizeX]:-0} / __fvm_c + 1)) + ${__fvm_d[TopItem]:-0} ))
        if (( __fvm_f < ${__fvm_d[Range]:-0} )); then __fvm_hit=1; fi   # (the click is inside the panel: positional events go to the view under the mouse)
        if [ "$__fvm_a" = rclick ]; then
            fv.views._viewEvent "$1"
            if (( __fvm_hit )) && [[ -n ${__FV_VW_LIVE[$1]-} ]]; then
                __fvm_m=$__fvm_f __fvm_c=${__fvm_d[Focused]:-0} __fvm_x=$(( __fvm_f + 1 )) __fvm_y=0
                if (( __fvm_x >= ${__fvm_d[Range]:-0} )); then __fvm_x=$__fvm_f; fi
                if fv.fm._markAt "$__fvm_n" "$__fvm_m" t; then __fvm_y=1; fi
                if (( __fvm_y && __fvm_c != __fvm_m && __fvm_x != __fvm_m )); then fv.views._lvRows "$1" "$__fvm_m" "$__fvm_m"; fi
                fv.views.listFocusItem "$1" "$__fvm_x" || :
            fi
            fv.views.clearEvent "$1"
            return 2
        fi
        __fvm_m=${__fvm_d[Marks]-} __fvm_d[Marks]=''
        fv.views._lvEvent "$1"
        __fvm_d[Marks]=$__fvm_m
        if (( ! __fvm_hit )); then return 2; fi
        __fvm_a=enter
    else
        fv.views.clearEvent "$1"
    fi
    case $__fvm_a in
        enter) fv.fm._enter "$__fvm_n" 1 ;;
        into) fv.fm._enter "$__fvm_n" 0 ;;
        up) fv.fm._up "$__fvm_n" ;;
        reread) fv.fm._reread "$__fvm_n" ;;
        swap) fv.fm._swap ;;
        dot) fv.fm._set "$__fvm_n" hid "$(( ${__FV_FM_HID[$__fvm_n]:-1} == 1 ? 0 : 1 ))" ;;
        drive?) fv.fm._drive "${__fvm_a#drive}" || : ;;
        sel?) fv.fm._sel "$__fvm_n" "${__fvm_a#sel}" ;;
        inv) fv.fm._sel "$__fvm_n" i ;;
        stat) fv.fm._stats "$__fvm_n" ;;
        book) fv.fm._books "$__fvm_n" ;;
        space) fv.fm._space "$__fvm_n" "$1" "$__fvm_f"; return 2 ;;
        *) return 2 ;;
    esac
    return 0
}

# ---- selection (stage 9, PLAN §8.1, §8.3; MC's Insert, right click, `+` `-` `*`) ----------
# The marks' truth is _marks (by name), its mirror _mk (by row); every change
# goes through fv.fm._markAt / _markAll, which keep both and the totals
# (MCN, MSZ). Ins (mark, focus down) is TListViewer's own key (its Space
# never reaches it: fv.fm._pAct takes it, "counting" below), whose SelectItem is fv.fm._pSel; a right click marks the row under it and moves
# the focus below it (fv.fm._pAct); `..` is never marked (Ins on it just moves
# down). `+` / `-` ask for a mask (an input box, default `*`), `*` inverts the
# files: fv.fm._sel. They act only while the quick search is off (with it on
# the characters are the search's, fv.fm._qs) and, from stage 11, while the
# command line is empty. The divider line shows the totals (fv.fm._tot)

# fv.fm._pSel V ITEM — TFilePanel's SelectItem: with a Marks list (the panel's;
# the double click clears it for its own call) row ITEM toggled in the model;
# the row's paint is left to FocusItem when TListViewer's key handler asked
# (its __fvw_lvsk = V:ITEM: rule 4, the old and the new focus row only), else
# drawn here; then the inherited part (the cmListItemSelected broadcast)
fv.fm._pSel() {
    local -n __fvm_d=${1}_data
    local __fvm_i=${2-} __fvm_m=${__fvm_d[Marks]-}
    if [[ -n $__fvm_m && -n $__fvm_i && $__fvm_i != *[!0123456789]* && ${#__fvm_i} -le 9 ]]; then
        __fvm_i=$(( 10#$__fvm_i ))
        if fv.fm._markAt "${__fvm_d[Num]:-0}" "$__fvm_i" t; then
            if [ "${__fvw_lvsk-}" = "$1:$__fvm_i" ]; then __fvw_lvsk=1; else fv.views._lvRows "$1" "$__fvm_i" "$__fvm_i"; fi
        fi
    fi
    __fvm_d[Marks]=''
    fv.views._lvSelectItem "$1" "$__fvm_i"
    __fvm_d[Marks]=$__fvm_m
}

# fv.fm._sel N MODE — `+` (MODE 1), `-` (0) or `*` (i) on panel N. 1 / 0 ask
# for a mask (Select group / Unselect group; Cancel, Esc, an empty mask: nothing
# done). A mask is a shell glob matched against the shown names by `case NAME in
# $MASK)`: the value is a pattern and nothing else (no expansion, no command
# substitution; `\*` is a star), with the caller's extglob switched off for the
# loop (`[[ == ]]` would match extended patterns whatever the option says) and
# nocasematch on only when the folder folds case (FOLD[N], fv.fm._fold); both
# put back. Files only, unless the mask ends in `/`: then folders (and links to
# folders) only, the `/` dropped (`/` alone: every folder). `..` is never marked
# (fv.fm._markAt refuses it). `*` toggles every shown file, not a folder (MC's
# default `reverse_files_only`). The panel and the bars drawn at the end
fv.fm._sel() {
    local __fvm_n=$1 __fvm_m=$2 __fvm_k __fvm_e __fvm_r=0 __fvm_s='' __fvm_t fmsel_mask='*'
    local -n __fvm_or=__FMFV_${1}_ord __fvm_dn=__FMFV_${1}_dn __fvm_kd=__FMFV_${1}_kind __fvm_ld=__FMFV_${1}_ld __fvm_mk=__FMFV_${1}_mk
    if ! [ "$__fvm_m" = i ]; then
        if [ "$__fvm_m" = 1 ]; then __fvm_t='Select group'; else __fvm_t='Unselect group'; fi
        fv.fm._input "$__fvm_t" 'Mask:' fmsel_mask || return 0
        if ! [ "$RESULT" = cmOK ]; then return 0; fi
        if [[ $fmsel_mask == */ ]]; then __fvm_r=1 fmsel_mask=${fmsel_mask%/} fmsel_mask=${fmsel_mask:-*}; fi
    fi
    if ! [ "$__fvm_m" = 0 ]; then fv.fm._need "$__fvm_n" || return 0; fi   # (stopped by Esc: nothing marked)
    fv.fm._pull "$__fvm_n"
    fv.fm._fold "$__fvm_n"
    if shopt -q extglob; then __fvm_s+=e; fi
    if shopt -q nocasematch; then __fvm_s+=c; fi
    shopt -u extglob
    if [ "${__FV_FM_FOLD[$__fvm_n]-}" = 1 ]; then shopt -s nocasematch; else shopt -u nocasematch; fi
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_or[@]}; __fvm_k++ )); do
        __fvm_e=${__fvm_or[__fvm_k]}
        __fvm_t=0
        if [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then __fvm_t=1; fi
        if [ "$__fvm_m" = i ]; then
            if (( ! __fvm_t )); then fv.fm._markAt "$__fvm_n" "$__fvm_k" t || :; fi
        elif (( __fvm_t == __fvm_r )); then
            case ${__fvm_dn[__fvm_k]} in
                $fmsel_mask) if [ "$__fvm_m" = 1 ] || [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then fv.fm._markAt "$__fvm_n" "$__fvm_k" "$__fvm_m" || :; fi ;;
            esac
        fi
    done
    if [[ $__fvm_s == *e* ]]; then shopt -s extglob; fi
    if [[ $__fvm_s == *c* ]]; then shopt -s nocasematch; else shopt -u nocasematch; fi
    fv.fm._push "$__fvm_n"
}

# ---- counting: Space and Ctrl+L (Total Commander's keys, FM-D21) ------------------------
# Space, with an empty command line: the focused row marked or unmarked, the
# focus stays on it; a folder that gets the mark is counted, and the size of
# what is in it shown in place of `<DIR>` and added to the totals (`>` before
# it: a part could not be read). A mark taken off leaves the size where it
# stands; every read of the folder drops it. A link to a folder is only
# marked. Ins, a right click, `+` and `*` mark without counting. Ctrl+L
# (Statistics in the menu): the marked rows, else the focused one, on `..`
# the panel's folder: files, folders, bytes, the space they take and the
# free space, in a box.
# The count is a job of its own kind of batch (JQ 4) that runs tdirectory's
# statisticsCommand; its lines go to statisticsRead, which adds them up in
# __FMFV_c_*. One more batch asks for the disk: `sh` runs SZS, whose awk (SZF)
# reads df's answer. SZL the time without a box (_jquiet). The result: SZ[]
# files, folders, others, bytes, bytes on disk ('' not known: find took more
# than SZW seconds, TDIRECTORY_STATS_WAIT, or missed a long name), 1 when a part could not be
# read, the batches that answered; SZD[] the disk's KB and the free ones; SZN the
# entries met so far (the box's row, fv.fm._jshow)
declare -g __FV_FM_SZL=500000 __FV_FM_SZW=2 __FV_FM_SZF='
NR > 1 && match($0, / [0-9]+ +-?[0-9]+ +-?[0-9]+ +([0-9]+%|-) /) {
    split(substr($0, RSTART, RLENGTH), v, " ")
    if (v[3] !~ /^-/) printf "F %s %s\n", v[1], v[3]
    exit
}
' __FV_FM_SZS='df -P -k "$1" 2>/dev/null | awk "$2"'
declare -ga __FV_FM_SZ=() __FV_FM_SZD=()
declare -g __FV_FM_SZN=0

# fv.fm._czl LINE — a line of a count's batch: tdirectory.statisticsRead's, or
# `F KB FREE`, the disk. rc 1: another line (a message: fv.fm._jline keeps it)
fv.fm._czl() {
    local RESULT=''
    if [[ $1 =~ ^F\ ([0123456789]+)\ ([0123456789]+)$ ]]; then __FV_FM_SZD=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"); return 0; fi
    tdirectory.statisticsRead __FMFV_c "$1" || return 1
    __FV_FM_SZN=$__FMFV_c_seen
}

# fv.fm._count TITLE DISK PATHS — the paths of the array PATHS (absolute, by
# name) counted into SZ / SZD (DISK a path on the disk to ask about, '' none)
# as a job of its own, TITLE its box's. rc 1 cancelled; 2 not counted: a
# message box has said why
fv.fm._count() {
    local -n __fvm_ci=$3
    local __fvm_d=$2 __fvm_j __fvm_k __fvm_r=0 __fvm_n=0 __fvm_w='no answer from find and awk' TDIRECTORY_STATS_WAIT=$__FV_FM_SZW
    local -a __fvm_a=()
    __FV_FM_SZ=(0 0 0 0 0 0 0) __FV_FM_SZD=()
    tdirectory.statisticsBegin __FMFV_c
    if (( ! ${#__fvm_ci[@]} )) || ! fv.fm.jobNew "$1"; then return 2; fi
    __FV_FM_SZN=0
    fv.fm._jblate "$__FV_FM_SZL"
    fv.fm.jobSplit "$3" "${#__fvm_ci[@]}"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#__FV_FM_JSP[@]}; __fvm_j++ )); do
        __fvm_a=()
        for (( __fvm_k = __FV_FM_JSP[__fvm_j]; __fvm_k < __FV_FM_JSP[__fvm_j + 1]; __fvm_k++ )); do __fvm_a+=("${__fvm_ci[__fvm_k]}"); done
        tdirectory.statisticsCommand __FMFV_cw "${__fvm_a[@]}" || :
        fv.fm.jobAdd -i -l fv.fm._czl -w 0 -- "${__FMFV_cw[@]}" || :
        __fvm_n=$(( __fvm_n + 1 ))
    done
    if [[ -n $__fvm_d ]]; then fv.fm.jobAdd -i -l fv.fm._czl -w 0 -- sh -c "$__FV_FM_SZS" kfm "$__fvm_d" "$__FV_FM_SZF" || :; fi
    fv.fm.jobRun || __fvm_r=$?
    if (( ${#__FV_FM_JL[@]} )); then __fvm_w=${__FV_FM_JL[0]}; fi
    fv.fm.jobEnd || :
    __FV_FM_SZ=("$__FMFV_c_files" "$__FMFV_c_dirs" "$__FMFV_c_others" "$__FMFV_c_size" "$__FMFV_c_disk" "$__FMFV_c_partial" "$__FMFV_c_answers")
    if (( __fvm_r == 1 )); then return 1; fi
    if (( __fvm_r || __FV_FM_SZ[6] != __fvm_n )); then fv.fm._msg 'Cannot count: %s' "$__fvm_w"; return 2; fi
    return 0
}

# fv.fm._dset N K BYTES — the counted size of the folder on row K of panel N
# (BYTES with a `+` after it: a part could not be read): its column, and the
# totals when the row is marked
fv.fm._dset() {
    local -n __fvm_dz=__FMFV_${1}_dsz __fvm_fz=__FMFV_${1}_fsz __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk
    local __fvm_e=${__fvm_or[$2]-} __fvm_m=0
    if [[ -z $__fvm_e ]]; then return 0; fi
    if [ "${__fvm_mk[$2]-}" = 1 ]; then __fvm_m=1; fv.fm._mdelta "$1" "$__fvm_e" -1; fi
    __fvm_dz[__fvm_e]=$3
    unset '__fvm_fz[__fvm_e]'
    if (( __fvm_m )); then fv.fm._mdelta "$1" "$__fvm_e" 1; fi
}

# fv.fm._space N VIEW K — Space on row K of panel N, VIEW its panel: the mark
# is drawn before the count begins, the size after it (a cancelled count: a
# mark without a size). The mini status after it is fv.fm._pEvent's
fv.fm._space() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk __fvm_kd=__FMFV_${1}_kind
    local __fvm_e=${__fvm_or[$3]-} __fvm_s=${__FV_FM_S[$1]-}
    local -a fmsp_it=()
    if ! fv.fm._markAt "$1" "$3" t; then return 0; fi
    fv.views._lvRows "$2" "$3" "$3"
    if ! [ "${__fvm_mk[$3]-}" = 1 ] || ! [ "${__fvm_kd[__fvm_e]-}" = d ] || ! fv.fm._epath "$1" "$__fvm_e"; then return 0; fi
    fmsp_it=("$REPLY")
    if [[ -n $__fvm_s && -n ${__FV_VW_LIVE[$__fvm_s]-} ]]; then fv.views.drawView "$__fvm_s" || :; fi
    fv.views._showNow
    fv.fm._count 'Folder size' '' fmsp_it || return 0
    __fvm_s=${__FV_FM_SZ[3]}
    if (( __FV_FM_SZ[5] )); then __fvm_s+=+; fi
    fv.fm._dset "$1" "$3" "$__fvm_s"
    if [[ -n ${__FV_VW_LIVE[$2]-} ]]; then fv.views._lvRows "$2" "$3" "$3"; fi
}

# fv.fm._stats N — Ctrl+L in panel N: the box
fv.fm._stats() {
    local __fvm_w __fvm_t __fvm_u=0
    local -a __fvm_tg=() fmst_it=()
    if fv.fm._targets "$1" __fvm_tg all; then
        fv.fm._many "$1" __fvm_tg 44
        __fvm_w=$REPLY
        for __fvm_t in "${__fvm_tg[@]}"; do if fv.fm._epath "$1" "$__fvm_t"; then fmst_it+=("$REPLY"); fi; done
    else
        # (`..`: the panel's folder, itself not one of the folders in it)
        fmst_it=("${__FV_FM_D[$1]}") __fvm_u=1
        fv.fm._lcut "${__FV_FM_D[$1]}" 44
        fv.fm._nm "$REPLY" 44
        __fvm_w=$REPLY
    fi
    fv.fm._count Statistics "${__FV_FM_D[$1]}" fmst_it || return 0
    if (( __fvm_u && __FV_FM_SZ[1] )); then __FV_FM_SZ[1]=$(( __FV_FM_SZ[1] - 1 )); fi
    __fvm_t=$__fvm_w$'\n'
    # (tformat answers in RESULT, which is the caller's here: put back below.
    # Redirected: in a subshell a member prints its value)
    local __fvm_rs=${RESULT-}
    tformat.thousands "${__FV_FM_SZ[0]}" >/dev/null || :; __fvm_t+=$'\n'"Files:   $RESULT"
    tformat.thousands "${__FV_FM_SZ[1]}" >/dev/null || :; __fvm_t+=$'\n'"Folders: $RESULT"
    if (( __FV_FM_SZ[2] )); then tformat.thousands "${__FV_FM_SZ[2]}" >/dev/null || :; __fvm_t+=$'\n'"Others:  $RESULT"; fi
    tformat.fileSizeFull "${__FV_FM_SZ[3]}" >/dev/null || :; __fvm_t+=$'\n'"Size:    $RESULT"
    if [[ -n ${__FV_FM_SZ[4]} ]]; then tformat.fileSizeFull "${__FV_FM_SZ[4]}" >/dev/null || :; __fvm_t+=$'\n'"On disk: $RESULT"; fi
    if (( ${#__FV_FM_SZD[@]} == 2 )); then
        tformat.fileSize "$(( __FV_FM_SZD[1] * 1024 ))" >/dev/null || :; __fvm_t+=$'\n'"Free:    $RESULT"
        tformat.fileSize "$(( __FV_FM_SZD[0] * 1024 ))" >/dev/null || :; __fvm_t+=" of $RESULT"
    fi
    RESULT=$__fvm_rs
    if (( __FV_FM_SZ[5] )); then __fvm_t+=$'\n\nA part could not be read: it is not counted.'; fi
    fv.fm._msg -i 54 '%s' "$__fvm_t"
}

# fv.fm._tot N W — REPLY = panel N's totals for the divider line, MC's ` 123,456
# bytes in 3 files ` (the sum with thousands commas; `byte` / `file` for 1),
# or ` 3 files ` when that is wider than W - 2 cells; '' (rc 1) when nothing is
# marked or even that does not fit
fv.fm._tot() {
    local __fvm_c=${__FV_FM_MCN[$1]:-0} __fvm_u=${__FV_FM_MSZ[$1]:-0} __fvm_b=bytes __fvm_f=files RESULT
    REPLY=''
    if (( __fvm_c <= 0 )); then return 1; fi
    if (( __fvm_c == 1 )); then __fvm_f=file; fi
    if (( __fvm_u == 1 )); then __fvm_b=byte; fi
    tformat.thousands "$__fvm_u" >/dev/null || :
    REPLY=" $RESULT $__fvm_b in $__fvm_c $__fvm_f "
    if (( ${#REPLY} <= $2 - 2 )); then return 0; fi
    REPLY=" $__fvm_c $__fvm_f "
    if (( ${#REPLY} <= $2 - 2 )); then return 0; fi
    REPLY=''
    return 1
}

# TFilePanel.HandleEvent — the panel's own keys first (fv.fm._pAct: the
# navigation above), else TListViewer's; then, when the marks changed, the
# mini status drawn whole (the divider line's totals and the entry row: one
# write), else when the focus moved its entry row (SO). Rule 4 keeps the item
# rows to the ones that changed; the status is one more write
fv.fm._pEvent() {
    local -n __fvm_d=${1}_data
    local __fvm_f=${__fvm_d[Focused]:-0} __fvm_a=0 __fvm_n=${__fvm_d[Num]:-0} __fvm_t
    __fvm_t=${__FV_FM_MCN[$__fvm_n]:-0}/${__FV_FM_MSZ[$__fvm_n]:-0}
    fv.fm._pAct "$1" || __fvm_a=$?
    if (( __fvm_a == 1 )); then fv.views._lvEvent "$@"; fi
    if (( __fvm_a == 0 )) || [[ -z ${__FV_VW_LIVE[$1]-} ]]; then return 0; fi
    if ! [ "${__FV_FM_MCN[$__fvm_n]:-0}/${__FV_FM_MSZ[$__fvm_n]:-0}" = "$__fvm_t" ]; then
        __fvm_t=${__FV_FM_S[$__fvm_n]-}
        if [[ -n $__fvm_t && -n ${__FV_VW_LIVE[$__fvm_t]-} ]]; then fv.views.drawView "$__fvm_t" || :; fi
    elif ! [ "${__fvm_d[Focused]:-0}" = "$__fvm_f" ]; then
        fv.fm._qsBar "$__fvm_n"
    fi
    return 0
}

# ---- quick search (stage 8, PLAN §8.2) -----------------------------------------------------
# Ctrl+S, or Alt+<a typable character> (Alt+X quits and Alt+. toggles the dot
# names, Alt+P / N / H are the command line's history: none starts it)
# starts it in the active panel (QN = its number, QP = the prefix, ''):
# the mini status's entry row shows `Search: PREFIX` in place of the focused
# entry (fv.fm._barDraw), and the keys go here first — TFmApp.HandleEvent
# calls fv.fm._qs before anything else, so the F-keys, Tab and the other
# panel's keys see a search that already ended. While it runs, a typable
# character (kbChar: printable ASCII, a space, UTF-8; or an Alt key's) extends
# the prefix — nothing else gets it: stage 11's command line must not take
# typed characters while QN is set. The focus goes to the FIRST row in display
# order whose name starts with the prefix (not `..`), bytes compared, folded
# to lower case when the folder folds case (fv.fm._fold); a prefix no row
# matches is not taken (the focus and the prefix stay: MC beeps). Backspace
# shortens it (the first match for the shorter prefix; an empty prefix leaves
# the focus), Ctrl+S goes to the next match after the focus (wrapping), Esc
# ends it (focus stays), Ctrl+C too (counted in NCC; the command line keeps
# its text). Any other key, and a mouse click, ends it and then
# does what it does (Enter enters, Down moves, F5 acts, Tab switches). Moves
# go through the list's FocusItem: rule 4 (the old and the new row, the
# page only when the match is off it), then the status row

# fv.fm._fold N — FOLD[N] decided once per read: tdirectory.foldsCase with the
# panel's names (the first one with a letter that has another case decides).
# Only its rc 0 is 1; not known, and an incomplete read: 0
fv.fm._fold() {
    if [[ -n ${__FV_FM_FOLD[$1]-} ]]; then return 0; fi
    local RESULT
    __FV_FM_FOLD[$1]=0
    if ! [ "${__FV_FM_INC[$1]-}" = 0 ]; then return 0; fi
    if tdirectory.foldsCase "${__FV_FM_D[$1]-}" "__FMFV_${1}_name"; then __FV_FM_FOLD[$1]=1; fi
}

# fv.fm._qsFind N PREFIX FROM WRAP — RESULT = the first display row of panel
# N at or after FROM (WRAP 1: then from the top up to FROM) whose name starts
# with PREFIX (`[ = ]` on the cut name: no pattern, no nocasematch; lower
# case on both sides when FOLD[N]); -1 and rc 1 for none. `..` never matches
fv.fm._qsFind() {
    local -n __fvm_dn=__FMFV_${1}_dn __fvm_or=__FMFV_${1}_ord
    local __fvm_p=$2 __fvm_l=${#2} __fvm_m=${#__fvm_dn[@]} __fvm_k __fvm_i __fvm_s __fvm_e=$(( $3 < 0 ? 0 : $3 ))
    if [ "${__FV_FM_FOLD[$1]-}" = 1 ]; then __fvm_p=${__fvm_p,,}; fi
    for (( __fvm_i = 0; __fvm_i < (${4:-0} ? __fvm_m : __fvm_m - __fvm_e); __fvm_i++ )); do
        __fvm_k=$(( (__fvm_e + __fvm_i) % __fvm_m )) __fvm_s=${__fvm_dn[__fvm_k]:0:__fvm_l}
        if [ "${__FV_FM_FOLD[$1]-}" = 1 ]; then __fvm_s=${__fvm_s,,}; fi
        if [ "$__fvm_s" = "$__fvm_p" ] && ! fv.fm._isUp "$1" "${__fvm_or[__fvm_k]}"; then RESULT=$__fvm_k; return 0; fi
    done
    RESULT=-1
    return 1
}

# fv.fm._qsBar N — panel N's mini status entry row drawn (SO: that row only)
fv.fm._qsBar() {
    local __fvm_v=${__FV_FM_S[$1]-}
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then __FV_FM_SO=1; fv.views.drawView "$__fvm_v" || :; __FV_FM_SO=''; fi
}

# fv.fm._qs APP — TFmApp.HandleEvent's quick search step (the table above):
# a key or a mouse press, with QN set or Ctrl+S / an Alt key; a taken key is
# cleared, an ending one is left to the application
fv.fm._qs() {
    local __fvm_k=${FV_EV_KEY-} __fvm_c=${FV_EV_CHAR-} __fvm_n=${__FV_FM_QN-} __fvm_p=${__FV_FM_QP-} __fvm_u='' __fvm_a='' __fvm_t=0 __fvm_r=-1 __fvm_s=0 __fvm_v __fvm_o
    if [[ -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        local -n __fvm_g=${FV_DESKTOP}_data
        if [[ -n ${__FV_FM_W[0]-} && ${__fvm_g[Current]-} == "${__FV_FM_W[0]}" ]]; then __fvm_u=0
        elif [[ -n ${__FV_FM_W[1]-} && ${__fvm_g[Current]-} == "${__FV_FM_W[1]}" ]]; then __fvm_u=1; fi
    fi
    if [[ $__fvm_c == ? ]]; then
        if [ "$__fvm_k" = kbChar ]; then __fvm_t=1
        elif [[ $__fvm_k == kbAlt* ]] && ! [ "$__fvm_k" = kbAltX ] && ! [ "$__fvm_k" = kbAltPeriod ] && [[ $__fvm_k != kbAlt[PNH] ]]; then __fvm_t=2; fi
    fi
    if [ "$FV_EV_WHAT" = evMouseDown ] || { [[ -n $__fvm_n ]] && ! [ "$__fvm_u" = "$__fvm_n" ]; }; then __fvm_a=end
    elif [[ -n $__fvm_n ]]; then
        if [ "$__fvm_k" = kbCtrlS ]; then __fvm_a=next
        elif [ "$__fvm_k" = kbBack ]; then __fvm_a=back
        elif [ "$__fvm_k" = kbEsc ]; then __fvm_a=esc
        elif [ "$__fvm_k" = kbCtrlC ]; then __fvm_a=esc __FV_FM_NCC=$(( __FV_FM_NCC + 1 ))
        elif (( __fvm_t )); then __fvm_a=add
        else __fvm_a=end; fi
    elif [[ -n $__fvm_u ]]; then
        if [ "$__fvm_k" = kbCtrlS ]; then __fvm_a=start
        elif (( __fvm_t == 2 )); then __fvm_a=add; fi
    fi
    if [[ -z $__fvm_a ]]; then return 0; fi
    if [ "$__fvm_a" = end ] || [ "$__fvm_a" = esc ]; then
        __FV_FM_QN='' __FV_FM_QP=''
        if [[ -n $__fvm_n ]]; then fv.fm._qsBar "$__fvm_n"; fi
        if [ "$__fvm_a" = esc ]; then fv.views.clearEvent "$1"; fi
        return 0
    fi
    fv.views.clearEvent "$1"
    if [[ -z $__fvm_n ]]; then __fvm_n=$__fvm_u __FV_FM_QN=$__fvm_u __FV_FM_QP='' __fvm_p='' __fvm_s=1; fv.fm._fold "$__fvm_n"; fi
    __fvm_v=${__FV_FM_P[$__fvm_n]-}
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data
    __fvm_o=${__fvm_d[Focused]:-0}
    case $__fvm_a in
        add) if fv.fm._qsFind "$__fvm_n" "$__fvm_p$__fvm_c" 0; then __fvm_r=$RESULT __FV_FM_QP=$__fvm_p$__fvm_c; fi ;;
        back) __FV_FM_QP=${__fvm_p%?}
            if [[ -n $__FV_FM_QP ]] && fv.fm._qsFind "$__fvm_n" "$__FV_FM_QP" 0; then __fvm_r=$RESULT; fi ;;
        next) if [[ -n $__fvm_p ]] && fv.fm._qsFind "$__fvm_n" "$__fvm_p" "$(( __fvm_o + 1 ))" 1; then __fvm_r=$RESULT; fi ;;
    esac
    if (( __fvm_r >= 0 && __fvm_r != __fvm_o )); then fv.views.listFocusItem "$__fvm_v" "$__fvm_r" || :; fi
    if (( __fvm_s )) || ! [ "$__FV_FM_QP" = "$__fvm_p" ]; then fv.fm._qsBar "$__fvm_n"; fi
}

# ---- the command line (stage 11, PLAN §7.1-§7.3, §7.5, Q2, Q9, Q14) ---------------------
# TCmdLine (a TInputLine) right of the prompt; the panels keep the focus and
# TFmApp routes the keys (fv.fm._clRoute, after the quick search), E = the
# line holds text:
#   a typed character  the line's, Space too (PLAN §8, Q9: Ins and a right
#                 click mark); but `+` `-` `*` while not E: the panel's (the
#                 masks, stage 9); a typed byte that is not UTF-8 (kbUnknown
#                 of a non-ESC sequence): refused with a message box
#   Left Right Home End Backspace Del Ctrl+Left Ctrl+Right Ctrl+Y   the
#                 line's while E, else the panel's (Backspace: `..`, §8.1)
#   Up Down PgUp PgDn Ins, the F keys, Tab ...   always the panel's / the app's
#   Shift+Ins, a bracketed paste   the line's (fv.fm._clPaste: a TAB a blank;
#                 a line break or a byte that is not UTF-8: refused whole)
#   Enter         E: run (fv.fm._run; blanks only: emptied, then the panel's
#                 Enter); else the panel's (a folder in, an executable run)
#   Ctrl+X p / t  the focused name / the marked names (none: the focused one)
#                 inserted, each `printf %q` + a blank (MC; refused whole
#                 when they do not fit in MaxLen); Ctrl+X Ctrl+P / Ctrl+T the
#                 other panel's; Ctrl+X + any other key: nothing
#   Alt+Enter     the focused name (as Ctrl+X p)
#   Alt+P / Alt+N the history back / forth (the line's own text comes back
#                 after the newest); Alt+H the history list (TFmHist)
#   Ctrl+C        the line emptied (TFmApp.HandleEvent, counted in NCC)
# The history is fv.histlist's list HLI (in-session): each command run, each
# `cd` and each executable run by Enter. The terminal cursor stays at the
# line's edit position while a panel has the focus (MC): fv.fm.main names
# the line fv.views' cursor view (fv.views.cursorView) and fv.fm._clCur keeps
# its CursorX.

# TCmdLine.GetPalette (func) — FM-O3: the app palette's entry 8 for all five
fv.fm._clPal() { RESULT='8 8 8 8 8'; }

# TCmdLine.HandleEvent — fv.dialogs' TInputLine body with sfSelected on
# for the call only (set for good, an sfActive change would SelectAll it),
# then the cursor's place (fv.fm._clCur)
fv.fm._clEvent() {
    local -n __fvm_cd=${1}_data
    __fvm_cd[State]=$(( ${__fvm_cd[State]:-0} | FV_SF_SELECTED ))
    fv.dialogs._ilEvent "$1"
    if [[ -n ${__FV_VW_LIVE[$1]-} ]]; then
        __fvm_cd[State]=$(( ${__fvm_cd[State]:-0} & ~FV_SF_SELECTED ))
        fv.fm._clCur "$1"
    fi
}
# fv.fm._clCur V — V's CursorX as TInputLine sets it for a focused line (1 +
# the cells from FirstPos to CurPos; -1 when CurPos lies before FirstPos:
# hidden), CursorY 0: TInputLine places it only while focused, and the
# panels keep the focus
fv.fm._clCur() {
    local -n __fvm_cd=${1}_data __fvm_cw=${1}_cw
    local __fvm_i=${__fvm_cd[FirstPos]:-0} __fvm_p=${__fvm_cd[CurPos]:-0} __fvm_x=1
    if (( __fvm_p < __fvm_i )); then __fvm_x=-1; fi
    for (( ; __fvm_i < __fvm_p; __fvm_i++ )); do __fvm_x=$(( __fvm_x + ${__fvm_cw[__fvm_i]:-1} )); done
    __fvm_cd[CursorX]=$__fvm_x __fvm_cd[CursorY]=0
}

# fv.fm._clSet TEXT — the line's text := TEXT (fv.dialogs.setText), then End
# (the cursor after it, nothing selected); fv.fm._clIns TEXT — TEXT inserted
# at the cursor as a paste (cmPasteText). Both through TCmdLine.HandleEvent,
# the caller's event put back
fv.fm._clSet() {
    local FV_EV_WHAT=evKeyDown FV_EV_KEY=kbEnd FV_EV_CHAR=''
    fv.dialogs.setText "$__FV_FM_CMD" "$1" || return 0
    fv.views._virt "$__FV_FM_CMD" HandleEvent || :
}
fv.fm._clIns() {
    local FV_EV_WHAT=evCommand FV_EV_COMMAND=cmPasteText FV_EV_INFO=$1
    fv.views._virt "$__FV_FM_CMD" HandleEvent || :
}
# fv.fm._clPaste TEXT — a paste into the line (a bracketed paste, Shift+Ins):
# each TAB a blank; a CR or an LF (a second command the run would start
# unseen) or a byte that is not UTF-8 / a character the line shows as `?`
# (fv.video's clusters do not join back to the text): the paste refused
# whole, a message box; the other control characters dropped (TInputLine's
# paste rule); the rest inserted at the cursor (fv.fm._clIns). The locals
# are __fmc_*: clusters refuses array names starting with __fv
fv.fm._clPaste() {
    local __fmc_s=$1 IFS=''
    local -a __fmc_l=() __fmc_c=()
    __fmc_s=${__fmc_s//$'\t'/' '}
    if [[ $__fmc_s == *[$'\r\n']* ]]; then
        fv.fm._msg '%s' 'Not pasted: the text holds a line break (the command line takes one line)'
        return 0
    fi
    __fmc_s=${__fmc_s//[$'\001'-$'\037\177']/}
    if [[ -z $__fmc_s ]]; then return 0; fi
    if [[ $__fmc_s == $__FV_VS_PNA ]]; then
        fv.video.clusters "$__fmc_s" __fmc_l __fmc_c || return 0
        if ! [ "${__fmc_l[*]}" = "$__fmc_s" ]; then
            fv.fm._msg '%s' 'Not pasted: the text holds a byte that is not UTF-8 or a character the command line cannot show'
            return 0
        fi
    fi
    fv.fm._clIns "$__fmc_s"
}

# fv.fm._clRoute APP — the command line's keys (the table above); a key
# taken is cleared. Only while a panel is the desktop's current window. The
# keys that move the focus go from here straight to that panel (the window's
# current view): the menu bar, the status line and the windows on the way
# take none of them (a menu or a box that is open takes its keys itself). One
# the panel leaves (Left and Right in full mode) goes the usual way after it
fv.fm._clRoute() {
    local __fvm_an __fvm_k=${FV_EV_KEY-} __fvm_c=${FV_EV_CHAR-} __fvm_a='' __fvm_e=0
    [[ -n $__FV_FM_CMD && -n ${__FV_VW_LIVE[$__FV_FM_CMD]-} ]] || return 0
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    local -n __fvm_cl=${__FV_FM_CMD}_cl
    if (( ${#__fvm_cl[@]} )); then __fvm_e=1; fi
    if [ "$FV_EV_WHAT" = evCommand ]; then __fvm_a=paste
    elif [[ -n $__FV_FM_CX ]] && ! [ "$__fvm_k" = kbCtrlC ]; then
        __FV_FM_CX='' __fvm_a=drop
        if [ "$__fvm_k" = kbChar ] && { [ "$__fvm_c" = p ] || [ "$__fvm_c" = P ]; }; then __fvm_a=p
        elif [ "$__fvm_k" = kbChar ] && { [ "$__fvm_c" = t ] || [ "$__fvm_c" = T ]; }; then __fvm_a=t
        elif [ "$__fvm_k" = kbCtrlP ]; then __fvm_a=P
        elif [ "$__fvm_k" = kbCtrlT ]; then __fvm_a=T; fi
    else
        case $__fvm_k in
            kbCtrlX) __fvm_a=cx ;;
            kbAltEnter) __fvm_a=p ;;
            kbAltP) __fvm_a=old ;;
            kbAltN) __fvm_a=new ;;
            kbAltH) __fvm_a=list ;;
            kbShiftIns) __fvm_a=clip ;;
            kbChar) if (( __fvm_e )) || ! [[ $__fvm_c == [-+*' '] ]]; then __fvm_a=key; fi ;;
            # (a byte that is not UTF-8: fv.keyboard's kbUnknown with the raw bytes; an unknown ESC sequence is a key)
            kbUnknown) if [[ -n ${FV_KEY_SEQ-} && ${FV_KEY_SEQ:0:1} != $'\e' ]]; then __fvm_a=bad; fi ;;
            kbEnter)
                if (( __fvm_e )); then
                    fv.dialogs.getText "$__FV_FM_CMD"
                    if [[ $RESULT == *[![:blank:]]* ]]; then __fvm_a=run; else fv.fm._clSet ''; fi
                fi ;;
            *) if (( __fvm_e )) && [[ ' kbLeft kbRight kbHome kbEnd kbBack kbDel kbCtrlLeft kbCtrlRight kbCtrlY ' == *" $__fvm_k "* ]]; then __fvm_a=key; fi ;;
        esac
    fi
    case $__fvm_a in
        '')
            if [[ ' kbDown kbUp kbPgDn kbPgUp kbHome kbEnd kbLeft kbRight ' == *" $__fvm_k "* ]]; then
                __fvm_a=${__FV_FM_P[__fvm_an]-}
                if [[ -n $__fvm_a && -n ${__FV_VW_LIVE[$__fvm_a]-} ]]; then fv.views._virt "$__fvm_a" HandleEvent || :; fi
            fi
            return 0 ;;
        key) fv.views._virt "$__FV_FM_CMD" HandleEvent || : ;;
        paste) fv.fm._clPaste "${FV_EV_INFO-}" ;;
        clip) fv.fm._clPaste "${FV_CLIPBOARD-}" ;;
        bad) fv.fm._msg '%s' 'Not typed: a byte that is not UTF-8 (the command line takes UTF-8 text only)' ;;
        cx) __FV_FM_CX=1 ;;
        [pt]) fv.fm._names "$__fvm_an" "$__fvm_a" ;;
        [PT]) fv.fm._names "$(( 1 - __fvm_an ))" "${__fvm_a,}" ;;
        old) fv.fm._hist 1 ;;
        new) fv.fm._hist -1 ;;
        list) fv.fm._hlist ;;
        run) fv.fm._run "$__fvm_an" ;;
    esac
    fv.views.clearEvent "$1"
}

# fv.fm._names N p|t — panel N's focused name (p), or its marked names in
# display order (t; none marked: the focused one), each `printf %q` and a
# blank, inserted at the cursor (no fork: printf -v). Text whose clusters
# do not fit in the room MaxLen leaves: refused whole (a message box), never
# a cut name
fv.fm._names() {
    local -n __fvm_dn=__FMFV_${1}_dn __fvm_mk=__FMFV_${1}_mk __fvm_cd=${__FV_FM_CMD}_data __fvm_cl=${__FV_FM_CMD}_cl
    local __fvm_k __fvm_q __fvm_s='' __fvm_f __fvm_n
    local -a __fvm_r=() __fmc_l=() __fmc_c=()
    fv.fm._pull "$1"
    __fvm_f=${__FV_FM_FOC[$1]:-0}
    if [ "$2" = t ]; then for __fvm_k in "${!__fvm_mk[@]}"; do __fvm_r+=("${__fvm_dn[__fvm_k]}"); done; fi
    if (( ! ${#__fvm_r[@]} )) && [[ -n ${__fvm_dn[__fvm_f]+x} ]]; then __fvm_r=("${__fvm_dn[__fvm_f]}"); fi
    for __fvm_k in ${__fvm_r[@]+"${__fvm_r[@]}"}; do printf -v __fvm_q '%q ' "$__fvm_k"; __fvm_s+=$__fvm_q; done
    if [[ -z $__fvm_s ]]; then return 0; fi
    __fvm_n=${#__fvm_s}
    if [[ $__fvm_s == $__FV_VS_PNA ]] && fv.video.clusters "$__fvm_s" __fmc_l __fmc_c; then __fvm_n=${#__fmc_l[@]}; fi
    if (( __fvm_n > ${__fvm_cd[MaxLen]:-0} - ${#__fvm_cl[@]} )); then
        fv.fm._msg 'Not inserted: the names take %s characters, the command line has room for %s' "$__fvm_n" "$(( ${__fvm_cd[MaxLen]:-0} - ${#__fvm_cl[@]} ))"
        return 0
    fi
    fv.fm._clIns "$__fvm_s"
}

# fv.fm._hist STEP — Alt+P (1: older) / Alt+N (-1: newer): the history's
# string HI + STEP on the line; past the newest the line's own text (HD,
# kept when Alt+P first left it); past either end: nothing
fv.fm._hist() {
    local __fvm_i=$(( __FV_FM_HI + $1 ))
    fv.histlist.historyCount "$__FV_FM_HLI" || return 0
    if (( __fvm_i < -1 || __fvm_i >= RESULT )); then return 0; fi
    if (( __FV_FM_HI < 0 )); then fv.dialogs.getText "$__FV_FM_CMD"; __FV_FM_HD=$RESULT; fi
    __FV_FM_HI=$__fvm_i
    if (( __fvm_i < 0 )); then fv.fm._clSet "$__FV_FM_HD"
    elif fv.histlist.historyStr "$__FV_FM_HLI" "$__fvm_i"; then fv.fm._clSet "$RESULT"; fi
}

# fv.fm._hlist — Alt+H: the history in a TFmHist (fv.dialogs'
# THistoryWindow in dialog colours; the newest first and focused) on the
# desktop's bottom left, at most 64 x 16; Enter or a double click: that
# string on the line; Esc or Ctrl+C: nothing. No history: nothing
fv.fm._hlist() {
    local __fvm_w __fvm_h __fvm_y __fvm_v __fvm_s __fvm_t='' __fvm_sw __fvm_sh
    fv.histlist.historyCount "$__FV_FM_HLI" || return 0
    if (( ! RESULT )); then return 0; fi
    __fvm_h=$(( RESULT + 2 ))
    fv.fm._scr
    __fvm_w=$__fvm_sw __fvm_y=$__fvm_sh
    if (( __fvm_h > 16 )); then __fvm_h=16; fi
    if (( __fvm_h > __fvm_y )); then __fvm_h=$__fvm_y; fi
    if (( __fvm_w > 64 )); then __fvm_w=64; fi
    # (a plain name: under the desktop's reserved __fv… name the viewer's
    # List would be one too, and fv.views._lvName refuses those)
    __fvm_v=fvfmhist
    TFmHist.new "$__fvm_v" 0 "$(( __fvm_y - __fvm_h ))" "$__fvm_w" "$__fvm_y" "$__FV_FM_HLI" || return 0
    [[ -n ${__FV_VW_LIVE[$__fvm_v]-} ]] || return 0
    printf -v "${__fvm_v}_data[GrowMode]" 0   # (a box keeps its size in a resize; TWindow's would scale)
    if [[ -n ${__FV_VW_LIVE[${__fvm_v}__fvviewer]-} ]]; then fv.views.listFocusItem "${__fvm_v}__fvviewer" 0 || :; fi
    fv.views.execView "$FV_DESKTOP" "$__fvm_v" || :
    __fvm_s=${RESULT-}
    if [ "$__fvm_s" = cmOK ]; then fv.views._virt "$__fvm_v" GetSelection || :; __fvm_t=$RESULT; fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then "$__fvm_v.delete" || :; fi
    if [ "$__fvm_s" = cmOK ]; then __FV_FM_HI=-1; fv.fm._clSet "$__fvm_t"; fi
}
# TFmHist.GetPalette (func) — FV's gray dialog's history window: CHistoryWindow
# 19 19 21 24 25 19 20 through CGrayDialog (dialog entry K = the app
# palette's 31 + K); the viewer's focus bar is its entry 7 (app 51)
fv.fm._hPal() { RESULT='50 50 52 55 56 50 51'; }
# TFmHist.HandleEvent — Ctrl+C (Q14: never a quit) ends it as Esc does
# (EndModal cmCancel), else TWindow's
fv.fm._hEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_KEY" = kbCtrlC ]; then
        fv.views._virt "$1" EndModal cmCancel || :
        fv.views.clearEvent "$1"
        return 0
    fi
    fv.views._windowEvent "$@"
}

# fv.fm._run N — Enter with text: the text into the history, the line
# emptied; a lone `cd` (fv.fm._cdw) moves panel N (fv.fm._go: a folder that
# cannot be read is the message box), anything else runs (fv.fm._exec)
fv.fm._run() {
    local __fvm_t
    fv.dialogs.getText "$__FV_FM_CMD"
    __fvm_t=$RESULT __FV_FM_HI=-1
    fv.histlist.historyAdd "$__FV_FM_HLI" "$__fvm_t" || :
    fv.fm._clSet ''
    if fv.fm._cdw "$1" "$__fvm_t"; then
        if [[ -n $REPLY ]]; then fv.fm._go "$1" "$REPLY" || :; fi
        return 0
    fi
    fv.fm._exec "$1" "$__fvm_t"
}

# fv.fm._exec N CMD — CMD run in panel N's folder by fv.app.dosShell (§7.2:
# the terminal handed over, `bash -c CMD` in the foreground, Ctrl+C its
# own; fv.fm._shell); panel N's mini status shows `Exit status RC` (`Not
# run`: the folder is gone — the message box, nothing run — or dosShell
# refused) until the next key or press (ST, SN); both panels read again
# (fv.fm._reread: the focus and the marks kept by name, a folder gone: its
# nearest parent). The terminal not back (dosShell's 1): nothing more, the
# loops end
fv.fm._exec() {
    local __fvm_r=0
    if [[ -d ${__FV_FM_D[$1]} ]]; then
        # (the user's own PATH for the command: fv.fm.main's tpath.toolPath)
        if [[ -n $__FV_FM_UPT ]]; then PATH=$__FV_FM_UPT fv.fm._shell "$1" "$2" || __fvm_r=$?
        else fv.fm._shell "$1" "$2" || __fvm_r=$?; fi
    else fv.fm._cannot "${__FV_FM_D[$1]}"; __fvm_r=2; fi
    if (( __fvm_r == 1 )); then return 0; fi
    __FV_FM_ST='Not run' __FV_FM_SN=$1
    if (( ! __fvm_r )); then __FV_FM_ST="Exit status $FV_APP_SHELL_RC"; fi
    # (stage 12, a third word Q: `0` shows no status for status 0, `a` none at all)
    if [[ ${3-} == a || ( ${3-} == 0 && $FV_APP_SHELL_RC == 0 ) ]] && (( ! __fvm_r )); then __FV_FM_ST=''; fi
    fv.fm._reread 0
    fv.fm._reread 1
}
# fv.fm._shell N CMD — fv.app.dosShell -C D[N] -- CMD with the child's
# environment as kfm's caller gave it: KBOOL_HOME (kbool.sh's export) and an
# LC_CTYPE=C.UTF-8 that kk.localeDefault exported (LC_ALL and LANG empty)
# not exported for the call; PWD = OLD[N] for the call, so the child's
# OLDPWD is the panel's previous folder (cd sets it from PWD), unset when
# there is none. rc dosShell's
fv.fm._shell() {
    local __fvm_r=0 __fvm_h=0 __fvm_l=0 PWD=${__FV_FM_OLD[$1]-}
    local -x OLDPWD
    if [[ -z $PWD ]]; then unset PWD OLDPWD; fi
    if [[ ${KBOOL_HOME[@]@a} == *x* ]]; then __fvm_h=1; export -n KBOOL_HOME; fi
    if [[ ${LC_CTYPE[@]@a} == *x* && ${LC_CTYPE-} == C.UTF-8 && -z ${LC_ALL-}${LANG-} ]]; then __fvm_l=1; export -n LC_CTYPE; fi
    fv.app.dosShell -C "${__FV_FM_D[$1]}" -- "$2" || __fvm_r=$?
    fv.fm._ell   # (initVideo ran again: it decides the ASCII mode)
    if (( __fvm_h )); then export KBOOL_HOME; fi
    if (( __fvm_l )); then export LC_CTYPE; fi
    return "$__fvm_r"
}

# ---- F3 / F4 / Shift+F4 (stage 12, PLAN §7.4) ------------------------------------------
# fv.fm._tool TEXT — the caller's __fvm_tw = the words of TEXT (a $PAGER /
# $EDITOR value: split at blanks, no quote removal and no expansion, never
# eval'd; TEXT that is itself an executable file is one word, a path with
# blanks in it). rc 0 when the first word is a command that can run: a path
# (a `/` in it) an executable file, else found by `type -P` (no fork)
fv.fm._tool() {
    local IFS=$' \t\n'
    __fvm_tw=()
    if [[ -f $1 && -x $1 ]]; then __fvm_tw=("$1"); else read -r -d '' -a __fvm_tw <<< "$1" || :; fi
    if (( ! ${#__fvm_tw[@]} )); then return 1; fi
    if [[ ${__fvm_tw[0]} == */* ]]; then [[ -f ${__fvm_tw[0]} && -x ${__fvm_tw[0]} ]]
    else type -P -- "${__fvm_tw[0]}" >/dev/null; fi
}

# fv.fm._pgSplit TEXT — the caller's __fvm_tw = TEXT split at blanks, `"`
# switching quoting anywhere in a word and dropped (`""` alone: an empty word),
# everything else as it is: nothing is expanded or eval'd. rc 2: a `"` is not
# closed
fv.fm._pgSplit() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_r=$1 __fvm_c __fvm_w='' __fvm_q=0 __fvm_s=0
    __fvm_tw=()
    while [[ -n $__fvm_r ]]; do
        if (( __fvm_q )); then __fvm_c=${__fvm_r%%'"'*}
        else __fvm_c=${__fvm_r%%[$' \t\n"']*}; fi
        if [[ -n $__fvm_c ]]; then
            __fvm_w+=$__fvm_c __fvm_s=1 __fvm_r=${__fvm_r:${#__fvm_c}}
            continue
        fi
        __fvm_c=${__fvm_r:0:1} __fvm_r=${__fvm_r:1}
        if [ "$__fvm_c" = '"' ]; then __fvm_q=$(( ! __fvm_q )) __fvm_s=1
        elif (( __fvm_s )); then __fvm_tw+=("$__fvm_w"); __fvm_w='' __fvm_s=0; fi
    done
    if (( __fvm_q )); then return 2; fi
    if (( __fvm_s )); then __fvm_tw+=("$__fvm_w"); fi
}

# fv.fm._pgm TEXT — the caller's __fvm_tw = the words of a program set in kfm
# (programs.*, PLAN §8.7). TEXT that is itself an executable file is one word,
# else fv.fm._pgSplit's. The first word is a command on PATH or an absolute
# path to an executable file: `/…`, on the Windows runtimes also `X:/…`,
# `X:\…` and `\\…`, and there its `\` become `/` (also in what is run). A
# relative path: not found, kfm and the panel may be in different folders.
# rc 0 it can run, 1 not found, 2 a `"` is not closed
fv.fm._pgm() {
    local __fvm_w __fvm_p __fvm_win='' __fvm_b='\'
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_win=1; fi
    __fvm_w=$1
    if [[ -n $__fvm_win ]]; then __fvm_w=${__fvm_w//"$__fvm_b"/'/'}; fi
    if [[ -f $__fvm_w && -x $__fvm_w ]]; then __fvm_tw=("$1")
    else fv.fm._pgSplit "$1" || return; fi
    if (( ! ${#__fvm_tw[@]} )); then return 1; fi
    __fvm_w=${__fvm_tw[0]} __fvm_p=${__fvm_tw[0]}
    if [[ -n $__fvm_win ]]; then __fvm_w=${__fvm_w//"$__fvm_b"/'/'}; fi
    if [[ $__fvm_w != */* ]]; then
        [[ -n $__fvm_w ]] && type -P -- "$__fvm_w" >/dev/null || return 1
        return 0
    fi
    if [[ $__fvm_p != /* ]] && ! [[ -n $__fvm_win && ( $__fvm_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:[/\\]* || $__fvm_p == "$__fvm_b$__fvm_b"* ) ]]; then return 1; fi
    [[ -f $__fvm_w && -x $__fvm_w ]] || return 1
    __fvm_tw[0]=$__fvm_w
}

# fv.fm._pgBad view|edit TEXT RC — the box for a program set in kfm that
# cannot run (RC: fv.fm._pgm's): the text, and the menu item where it is set
fv.fm._pgBad() {
    local __fvm_f='Cannot %s: %s was not found' REPLY
    if (( $3 == 2 )); then __fvm_f='Cannot %s: a " is not closed in %s'; fi
    fv.fm._nm "$2" 200
    fv.fm._msg "$__fvm_f (F9, Options, Viewer and editor)" "$1" "$REPLY"
}

# fv.fm._open MODE — F3 (view), F4 (edit) or Shift+F4 (new) in the active
# panel; the command is in the panel's folder (fv.fm._exec: dosShell, both
# panels read again, the focus and the marks kept; no status shown when the
# program ended with 0). The file name is ONE word `printf %q`-quoted into the
# `bash -c` text (never split again, never a glob), as `./NAME` when it
# starts with `-` or `+` (an option, vi's `+cmd`). view: `${PAGER:-less}`;
# nothing found: kbool's `bin/fvdlg --textbox NAME 0 0` (a separate process,
# fv.dlg is not loaded here: $KBOOL_HOME/bin, else PATH); a folder (or a link
# to one): entered (MC: F3 on a folder is a chdir); `..`, a device / pipe /
# socket: nothing; a link to nothing: a message box. edit:
# `${VISUAL:-${EDITOR:-vi}}`, a folder: nothing, none found: a message box.
# new: an input box for the name (empty, Cancel, `.`, `..` or a folder
# name with a trailing `/`: nothing), then the editor on it (it makes the file).
# A program set in kfm (PGV, PGE: not blanks only) goes before all of these,
# split by fv.fm._pgm; one that cannot run: a box, and never another program
# (edit and new: at once; view: for a file only, before any copy of it)
fv.fm._open() {
    local __fvm_an __fvm_e __fvm_a __fvm_c __fvm_t __fvm_ok=0 fmnew_name='' __fvm_vw='' __fvm_pg __fvm_pr=0
    local -a __fvm_tw=() __fvml_fn=() __fvml_du=() __fvm_tg=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    local -n __fvm_or=__FMFV_${__fvm_an}_ord __fvm_nm=__FMFV_${__fvm_an}_name __fvm_kd=__FMFV_${__fvm_an}_kind __fvm_ld=__FMFV_${__fvm_an}_ld
    if [ "$1" = view ]; then __fvm_pg=$__FV_FM_PGV __fvm_t=${PAGER:-less}; else __fvm_pg=$__FV_FM_PGE __fvm_t=${VISUAL:-${EDITOR:-vi}}; fi
    if [[ $__fvm_pg == *[!$' \t\n']* ]]; then
        fv.fm._pgm "$__fvm_pg" || __fvm_pr=$?
        if (( ! __fvm_pr )); then __fvm_ok=1
        elif ! [ "$1" = view ]; then fv.fm._pgBad edit "$__fvm_pg" "$__fvm_pr"; return 0; fi
    elif fv.fm._tool "$__fvm_t"; then __fvm_ok=1
    elif ! [ "$1" = view ]; then
        fv.fm._msg 'Cannot edit: %s was not found (set $VISUAL or $EDITOR)' "${__fvm_tw[0]:-$__fvm_t}"
        return 0
    fi
    if [ "$1" = new ]; then
        fv.fm._input 'New file' '~F~ile name' fmnew_name || return 0
        __fvm_a=$fmnew_name
        if ! [ "$RESULT" = cmOK ] || [[ -z $__fvm_a || $__fvm_a == */ || ${__fvm_a##*/} == . || ${__fvm_a##*/} == .. ]]; then return 0; fi
    else
        fv.fm._pull "$__fvm_an"
        __fvm_e=${__fvm_or[${__FV_FM_FOC[$__fvm_an]:-0}]-}
        if [[ -z $__fvm_e ]] || fv.fm._isUp "$__fvm_an" "$__fvm_e"; then return 0; fi
        if [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then
            if [ "$1" = view ]; then fv.fm._enter "$__fvm_an" 0; fi
            return 0
        elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then
            fv.fm._msg 'Cannot open %s: the link points to nothing' "${__fvm_nm[__fvm_e]}"
            return 0
        elif ! [ "${__fvm_kd[__fvm_e]-}" = f ] && ! [ "${__fvm_kd[__fvm_e]-}" = l ]; then return 0; fi
        if (( __fvm_pr )); then fv.fm._pgBad view "$__fvm_pg" "$__fvm_pr"; return 0; fi
        __fvm_a=${__fvm_nm[__fvm_e]} __fvm_tg=("$__fvm_e")
        # (a name longer than the runtime's: a copy is shown, "names longer than the runtime's" below)
        fv.fm._lgNames "$__fvm_an" __fvm_tg
        if (( ! ${#__fvm_tg[@]} )); then return 0; fi
        if [[ -n ${__fvml_fn[__fvm_e]-} ]]; then
            if ! [ "$1" = view ]; then
                fv.fm._nm "${__fvml_fn[__fvm_e]}" 300
                fv.fm._msg 'Cannot edit %s: %s' "$REPLY" "$__FV_FM_LONGNM. Shift+F6 gives it a shorter one"
                return 0
            fi
            fv.fm._lgView "${__FV_FM_D[__fvm_an]}" "${__fvml_fn[__fvm_e]}" || return 0
            __fvm_a=$REPLY __fvm_vw=${REPLY%/*}
        fi
    fi
    if [[ $__fvm_a == [-+]* ]]; then __fvm_a=./$__fvm_a; fi
    if (( __fvm_ok )); then
        printf -v __fvm_c '%q ' "${__fvm_tw[@]}" "$__fvm_a"
        fv.fm._exec "$__fvm_an" "$__fvm_c" 0
        if [[ -n $__fvm_vw ]]; then fv.fm._jtool /dev/null rm -rf -- "$__fvm_vw" || :; fi
        return 0
    fi
    if [[ -f ${KBOOL_HOME-}/bin/fvdlg ]]; then __fvm_tw=("${BASH:-bash}" "$KBOOL_HOME/bin/fvdlg")
    elif type -P -- fvdlg > /dev/null; then __fvm_tw=(fvdlg)
    else fv.fm._msg '%s' 'Cannot view: no pager ($PAGER, less) and no fvdlg found'; __fvm_tw=(); fi
    if (( ${#__fvm_tw[@]} )); then
        printf -v __fvm_c '%q ' "${__fvm_tw[@]}" --textbox "$__fvm_a" 0 0
        fv.fm._exec "$__fvm_an" "$__fvm_c" a
    fi
    if [[ -n $__fvm_vw ]]; then fv.fm._jtool /dev/null rm -rf -- "$__fvm_vw" || :; fi
}

# ---- F7 mkdir and F8 delete's questions (stage 14, PLAN §6.1, §6.2, §6.9, X10) ------------
# F7 (cmFmMkdir): an input box `Create a new folder`, EMPTY at the start (MC's
# is too: Enter on it does nothing; a default name would make Enter Enter
# a folder nobody asked for). Empty, Cancel, Esc: nothing. The name is a name
# in the active panel's folder (fv.fm._join; a `\` is a `/` on the Windows
# runtimes), or an absolute path (`/…`; C:/…, C:\…, //host/… there) as it is;
# no `~` expansion (S1: a path is text). fv.fm._mkd makes it — see there —
# and the panels are read again (§6.9: the focus and the marks kept), the
# active one focusing the new folder: the first component of the name when it
# lies in this panel's folder (`a` for `a/b/c`), else the panel stays as it
# was. A folder that exists is an error box (MC's: Cannot create directory …
# File exists), not a focus change. F8 (cmFmDelete): fv.fm._targets, then
# fv.fm._confirm, then (stage 17) the engine fv.fm.delItems ("delete"
# below): fv.fm._delete

# fv.fm._nm TEXT W — REPLY = TEXT safe to show in a box: fv.fm._cut's
# clusters (a control character, an invalid sequence, a format character each
# `?`), cut to W cells with `…` at the end of a cut one, trailing blanks
# dropped. RESULT is fv.video.strWidth's
fv.fm._nm() {
    local __fvm_t
    fv.fm._cut "$1" 1000
    __fvm_t=${REPLY#*/} __fvm_t=${__fvm_t%"${__fvm_t##*[! ]}"}
    fv.video.strWidth "$__fvm_t" || RESULT=${#__fvm_t}
    local __fvm_n=$RESULT
    if (( __fvm_n > $2 )); then
        fv.fm._cut "$1" "$(( $2 - 1 ))"
        __fvm_t=${REPLY#*/} __fvm_t=${__fvm_t%"${__fvm_t##*[! ]}"}$__FV_FM_ELL
    fi
    REPLY=$__fvm_t RESULT=$__fvm_n   # (the whole name's cells: the cut's own calls set RESULT)
}

# fv.fm._nmid PATH W — fv.fm._nm's text of a path: one too wide is cut in the
# middle (`a/b…/name`), its last component whole; that one, at its end, only
# when it does not fit alone
fv.fm._nmid() {
    local __fvm_b __fvm_w
    fv.fm._nm "$1" "$2"
    if [[ $1 != */* ]] || (( RESULT <= $2 )); then return 0; fi
    fv.fm._nm "${1##*/}" "$2"
    __fvm_b=$REPLY __fvm_w=$(( $2 - RESULT - 2 ))
    if (( __fvm_w < 0 )); then return 0; fi
    fv.fm._cut "${1%/*}" "$__fvm_w"
    REPLY=${REPLY#*/} REPLY=${REPLY%"${REPLY##*[! ]}"}$__FV_FM_ELL/$__fvm_b
}

# fv.fm._mkd N NAME — F7's work, no dialog: NAME made in panel N's folder
# (`mkdir -p --`, so `a/b/c` makes the chain). rc 0, REPLY = the path made
# (fv.fm._abs's form). rc 1, REPLY = why not, a sentence for a message box,
# nothing made: a name with a `.` or `..` component; the path exists (a
# folder: "it already exists"; anything else there: "a file of that name
# already exists"); the deepest folder of the path that exists is not inside
# the jail (S8: fv.fm._jailD on it, the last component never made through a
# link out; KFM_JAIL unset: allowed); or mkdir failed — its message, in the C
# locale (S10: `env LC_ALL=C` for the child, whatever LC_ALL is here), last
# `: ` part only, sanitized (fv.fm._nm). The one fork of F7: stdin /dev/null
# (S9), stderr captured
fv.fm._mkd() {
    local __fvm_n=$2 __fvm_p __fvm_x __fvm_y __fvm_e __fvm_r=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_n=${__fvm_n//\\//}; fi
    if [[ -z $__fvm_n ]]; then REPLY='the name is empty'; return 1; fi
    __fvm_p=/$__fvm_n/
    if [[ $__fvm_p == */./* || $__fvm_p == */../* ]]; then REPLY='a name with "." or ".." in it is refused'; return 1; fi
    if [[ $__fvm_n == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ( $__fvm_n == [A-Za-z]: || $__fvm_n == [A-Za-z]:/* ) ) ]]; then __fvm_p=$__fvm_n
    else fv.fm._join "${__FV_FM_D[$1]-}" "$__fvm_n"; __fvm_p=$REPLY; fi
    fv.fm._abs "$__fvm_p"
    __fvm_p=$REPLY
    if [[ -d $__fvm_p ]]; then REPLY='it already exists'; return 1; fi
    if [[ -e $__fvm_p || -L $__fvm_p ]]; then REPLY='a file of that name already exists'; return 1; fi
    # (the deepest folder that exists: where mkdir -p starts writing)
    __fvm_x=$__fvm_p
    while ! [[ -d $__fvm_x ]]; do
        __fvm_y=${__fvm_x%/*}
        if [ "$__fvm_y" = "$__fvm_x" ]; then __fvm_x=''; break; fi
        __fvm_x=${__fvm_y:-/}
        if [[ $__fvm_x == [A-Za-z]: ]]; then __fvm_x+=/; fi
    done
    if [[ -z $__fvm_x ]]; then REPLY='no folder to make it in'; return 1; fi
    if ! fv.fm._jailD "$__fvm_x"; then
        case $REPLY in
            outside) REPLY='it is outside the jail (KFM_JAIL)' ;;
            jail) REPLY='KFM_JAIL is not an absolute path of a folder' ;;
            *) REPLY="the jail check refused it ($REPLY)" ;;
        esac
        return 1
    fi
    __fvm_e=$(exec env LC_ALL=C mkdir -p -- "$__fvm_p" 2>&1 </dev/null) || __fvm_r=$?
    if (( __fvm_r )) || ! [[ -d $__fvm_p ]]; then
        __fvm_e=${__fvm_e%%$'\n'*} __fvm_e=${__fvm_e##*: }
        fv.fm._nm "${__fvm_e:-mkdir failed, status $__fvm_r}" 50
        return 1
    fi
    REPLY=$__fvm_p
}

# fv.fm._mkdir — F7 in the active panel (see above)
fv.fm._mkdir() {
    local __fvm_an __fvm_p __fvm_d __fvm_w __fvm_f='' fmmk_name=''
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    fv.fm._input 'Create a new folder' '~F~older name' fmmk_name || return 0
    if ! [ "$RESULT" = cmOK ] || [[ -z $fmmk_name ]]; then return 0; fi
    if ! fv.fm._mkd "$__fvm_an" "$fmmk_name"; then
        __fvm_w=$REPLY
        fv.fm._nm "$fmmk_name" 40
        fv.fm._msg 'Cannot create folder %s: %s' "$REPLY" "$__fvm_w"
        return 0
    fi
    __fvm_p=$REPLY __fvm_d=${__FV_FM_D[$__fvm_an]%/}/
    if [[ $__fvm_p == "$__fvm_d"?* ]]; then __fvm_f=${__fvm_p#"$__fvm_d"} __fvm_f=${__fvm_f%%/*}; fi
    fv.fm._reread 0
    fv.fm._reread 1
    if [[ -n $__fvm_f ]]; then fv.fm._focus "$__fvm_an" "$__fvm_f" || :; fi
}

# fv.fm._targets N ARR — F8's targets (stage 17's too): ARR, an indexed array
# of the caller's (by name), = the entries of panel N to delete, as indexes
# into the five arrays (what _ord holds), in display order: the marked rows,
# or the focused row when none is marked, without the entries S7 keeps
# (fv.fm._keep: `..` — never a target, not counted —, the panel's own folder
# and its parents, a root). REPLY = how many S7 left out (`..` not counted).
# rc 1: ARR is empty. The jail (S8) is the engine's: fv.fm._jail per target.
# A third word `all` (F5, stage 18): what S7 keeps is taken too (a copy
# leaves its source as it is)
fv.fm._targets() {
    local -n __fvm_tl=$2 __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk
    local __fvm_k __fvm_e __fvm_x=0
    local -a __fvm_c=()
    fv.fm._pull "$1"
    __fvm_tl=()
    for __fvm_k in "${!__fvm_mk[@]}"; do
        if [ "${__fvm_mk[__fvm_k]}" = 1 ] && [[ -n ${__fvm_or[__fvm_k]-} ]]; then __fvm_c+=("${__fvm_or[__fvm_k]}"); fi
    done
    if (( ! ${#__fvm_c[@]} )) && [[ -n ${__fvm_or[${__FV_FM_FOC[$1]:-0}]-} ]]; then __fvm_c=("${__fvm_or[${__FV_FM_FOC[$1]:-0}]}"); fi
    for __fvm_e in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        if fv.fm._isUp "$1" "$__fvm_e"; then continue; fi
        if ! [ "${3-}" = all ] && fv.fm._keep "$1" "$__fvm_e"; then __fvm_x=$(( __fvm_x + 1 )); else __fvm_tl+=("$__fvm_e"); fi
    done
    REPLY=$__fvm_x
    (( ${#__fvm_tl[@]} ))
}

# fv.fm._full N E — rc 0 when entry E of panel N is a real folder (kind d: a
# link to one is removed as a link, S2) that holds anything, a dot name too,
# or cannot be listed (not empty as far as anyone knows); rc 1 otherwise.
# The folder's own glob, no fork; dotglob / nullglob / failglob set for the
# glob and put back as they were (`local -` keeps set options only, not shopt)
fv.fm._full() {
    local -n __fvm_kd=__FMFV_${1}_kind
    local __fvm_f __fvm_s='' __fvm_r=1
    if ! [ "${__fvm_kd[$2]-}" = d ]; then return 1; fi
    fv.fm._epath "$1" "$2" || return 0
    if [[ -L $REPLY ]]; then return 1; fi
    if [[ -n ${GLOBIGNORE-} ]] || ! [[ -d $REPLY && -r $REPLY && -x $REPLY ]]; then return 0; fi   # (GLOBIGNORE would hide names: not known to be empty)
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    for __fvm_f in "$REPLY"/*; do __fvm_r=0; break; done
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
    return "$__fvm_r"
}

# fv.fm._ask TITLE TEXT [NOTE] — a Yes / No box for a question that destroys, over
# the middle of the desktop (64 wide, the whole desktop where it is
# narrower: fv.fm._msg's frame; 9 high, higher when the text wraps to more
# than 4 rows: fv.fm._rows, at most the desktop), TEXT shown as it is (a
# caller passes names through fv.fm._nm), NOTE (stage 17: what a cancel
# does) on the lines after it. No is the default and has the focus: Enter is No (a
# permanent delete, Q10, is not one key away; MC's own default is not
# checked). Y and N answer; Esc, and the end of the keys, are
# a third answer. On a desktop too low for NOTE its short form. rc 0 Yes, 1
# No, 2 Esc or no box
fv.fm._ask() {
    local __fvm_w __fvm_x __fvm_y __fvm_h=9 __fvm_d __fvm_r=2 __fvm_t __fvm_sw __fvm_sh
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw ))
    __fvm_t=$2
    if [[ -n ${3-} ]]; then __fvm_t+=$'\n'$3; fi
    fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    if (( REPLY + 5 > __fvm_sh )) && [[ -n ${3-} ]]; then
        __fvm_t=$2$'\n''No undo. A cancel keeps the rest.'
        if [[ $3 == *"$__FV_FM_DNOX"* ]]; then __fvm_t+=$'\n''A mounted disk inside goes too.'; fi
        fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    fi
    if (( REPLY > 4 )); then __fvm_h=$(( REPLY + 5 )); fi
    if (( __fvm_h > __fvm_sh && __fvm_sh >= 9 )); then __fvm_h=$__fvm_sh; fi
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.views._newReserved "$FV_DESKTOP" fmask TDialog "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$1" || return 2
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" text TStaticText 3 2 "$(( __fvm_w - 2 ))" "$(( __fvm_h - 3 ))" "$__fvm_t" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    __fvm_x=$(( (__fvm_w - 22) / 2 ))
    fv.views._newReserved "$__fvm_d" yes TButton "$__fvm_x" "$(( __fvm_h - 3 ))" "$(( __fvm_x + 10 ))" "$(( __fvm_h - 1 ))" '~Y~es' cmYes 0 || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" no TButton "$(( __fvm_x + 12 ))" "$(( __fvm_h - 3 ))" "$(( __fvm_x + 22 ))" "$(( __fvm_h - 1 ))" '~N~o' cmNo "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    case ${RESULT-} in cmYes) __fvm_r=0 ;; cmNo) __fvm_r=1 ;; esac
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    return "$__fvm_r"
}

# fv.fm._rows TEXT W — REPLY = the rows TEXT takes word-wrapped at W cells
# (TStaticText's wrap, estimated: by cells, a break at the last
# blank — which starts the next row — else inside the word; LF ends a row).
# No fork
fv.fm._rows() {
    local __fvm_s=$1 __fvm_p __fvm_q __fvm_c __fvm_n=0 __fvm_w=$2 __fvm_l __fvm_r=${RESULT-}
    local -a __fvm_a=()
    if (( __fvm_w < 2 )); then __fvm_w=2; fi  # (at 1 a long word would never end)
    while :; do
        __fvm_p=${__fvm_s%%$'\n'*} __fvm_c=0
        # (the row's words, blanks apart: no read, so no locale in it)
        __fvm_a=() __fvm_q=$__fvm_p
        while :; do
            __fvm_q=${__fvm_q#"${__fvm_q%%[! ]*}"}
            [[ -n $__fvm_q ]] || break
            __fvm_a+=("${__fvm_q%% *}")
            __fvm_q=${__fvm_q:${#__fvm_a[${#__fvm_a[@]} - 1]}}
        done
        __fvm_n=$(( __fvm_n + 1 ))
        for __fvm_p in ${__fvm_a[@]+"${__fvm_a[@]}"}; do
            __fvm_l=${#__fvm_p}
            if [[ $__fvm_p == $__FV_VS_PNA ]] && fv.video.strWidth "$__fvm_p"; then __fvm_l=$RESULT; fi
            if (( __fvm_c && __fvm_c + 1 + __fvm_l >= __fvm_w )); then __fvm_n=$(( __fvm_n + 1 )) __fvm_c=0; fi
            if (( __fvm_c )); then __fvm_c=$(( __fvm_c + 1 )); fi
            __fvm_c=$(( __fvm_c + __fvm_l ))
            while (( __fvm_c >= __fvm_w )); do __fvm_n=$(( __fvm_n + 1 )) __fvm_c=$(( __fvm_c - __fvm_w + 1 )); done
        done
        [[ $__fvm_s == *$'\n'* ]] || break
        __fvm_s=${__fvm_s#*$'\n'}
    done
    REPLY=$__fvm_n RESULT=$__fvm_r
}

# fv.fm._many N ARR [W] — REPLY = the entries ARR (an array by name of indexes, as
# fv.fm._targets gives them; at least one) of panel N in words: one, its name
# (fv.fm._nm, W cells, at most 48); several, `3 files and 2 folders` (a real folder is a
# folder; a link, a file or anything else is a file)
fv.fm._many() {
    local -n __fvm_yl=$2 __fvm_yn=__FMFV_${1}_name __fvm_yk=__FMFV_${1}_kind
    local __fvm_e __fvm_f=0 __fvm_d=0 __fvm_t='' __fvm_m=${3:-48}
    if (( __fvm_m > 48 )); then __fvm_m=48; elif (( __fvm_m < 4 )); then __fvm_m=4; fi
    if (( ${#__fvm_yl[@]} == 1 )); then fv.fm._nm "${__fvm_yn[${__fvm_yl[0]}]}" "$__fvm_m"; return 0; fi
    for __fvm_e in "${__fvm_yl[@]}"; do
        if [ "${__fvm_yk[__fvm_e]-}" = d ]; then __fvm_d=$(( __fvm_d + 1 )); else __fvm_f=$(( __fvm_f + 1 )); fi
    done
    if (( __fvm_f )); then __fvm_t="$__fvm_f file"; if (( __fvm_f > 1 )); then __fvm_t+=s; fi; fi
    if (( __fvm_d )); then
        if (( __fvm_f )); then __fvm_t+=' and '; fi
        __fvm_t+="$__fvm_d folder"; if (( __fvm_d > 1 )); then __fvm_t+=s; fi
    fi
    REPLY=$__fvm_t
}

# fv.fm._confirm N ARR [NOTE [KINDS]] — F8's questions over ARR (fv.fm._targets' list of
# panel N; fv.fm._delete asks them before the engine). 1. one target:
# `Delete NAME?` (the name through fv.fm._nm); several: counts, `Delete 3
# files and 2 folders?` (a real folder is a folder; a link, a file or
# anything else is a file: a link to a folder is removed as a link) — a Yes
# / No box (fv.fm._ask, No the default), NOTE under it (default DNOTE: it
# cannot be undone, and what a cancel does, §6.7: what is deleted by then is
# gone, the rest stays). 2. (X10, MC) for each target that is a non-empty real
# folder (fv.fm._full: a link is never one) another box, `Folder NAME is not
# empty. Delete it with everything in it?`: Yes keeps it in the list, No
# takes it out of ARR (that folder is skipped, the others go on), Esc ends
# the whole question. rc 0: ARR is what to delete (at least one entry), REPLY
# = the folders skipped; rc 1: nothing to delete — No or Esc on the first
# box, Esc on a second, or every target skipped. Nothing is deleted here and
# ARR holds indexes only (as fv.fm._targets). KINDS (an array by name) gets,
# aligned with ARR, what the question saw of each (fv.fm.delItems' KINDS): d a
# folder the X10 question was asked about, e a folder it was not (empty), l
# a link, f anything else — the panel's kind, never re-read here
fv.fm._confirm() {
    local -n __fvm_cl=$2 __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind
    local __fvm_e __fvm_a __fvm_s=0
    local -a __fvm_k=()
    local -a __fvm_q=()
    REPLY=0
    if (( ! ${#__fvm_cl[@]} )); then return 1; fi
    # (the question's end stays: the name is cut to the box's first row)
    local __fvm_sw __fvm_sh __fvm_tw
    fv.fm._scr
    __fvm_tw=$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 5 ))
    fv.fm._many "$1" "$2" "$(( __fvm_tw - 9 ))"
    # (a name longer than the runtime's, __fvml_fn: whole, however many rows it takes)
    if (( ${#__fvm_cl[@]} == 1 )) && [[ -n ${__fvml_fn[${__fvm_cl[0]}]-} ]]; then fv.fm._nm "${__fvml_fn[${__fvm_cl[0]}]}" 600; fi
    fv.fm._ask Delete "Delete $REPLY?" "${3-$__FV_FM_DNOTE}" || return 1
    for __fvm_e in "${__fvm_cl[@]}"; do
        if [[ -n ${__fvml_fn[__fvm_e]-}${__fvml_du[__fvm_e]-} ]] && { [ "${__fvm_kd[__fvm_e]-}" = d ] || { [[ -n ${__fvml_du[__fvm_e]-} ]] && (( ${#__fvm_cl[@]} > 1 )); }; }; then
            # (a folder of such a name: not looked into, so always asked about; one of several files
            # with a row that looks like another: which one is it?)
            fv.fm._nm "${__fvml_fn[__fvm_e]:-${__fvm_nm[__fvm_e]}}" 600
            __fvm_a=0
            if [ "${__fvm_kd[__fvm_e]-}" = d ]; then fv.fm._ask Delete "Delete the folder $REPLY with everything in it?" || __fvm_a=$?
            else fv.fm._ask Delete "Delete $REPLY?" || __fvm_a=$?; fi
            if (( __fvm_a == 2 )); then REPLY=0; return 1; fi
            if (( __fvm_a )); then __fvm_s=$(( __fvm_s + 1 )); continue; fi
            if [ "${__fvm_kd[__fvm_e]-}" = d ]; then __fvm_q+=(d); else __fvm_q+=(f); fi
        elif fv.fm._full "$1" "$__fvm_e"; then
            fv.fm._nm "${__fvm_nm[__fvm_e]}" "$(( __fvm_tw > 48 ? 40 : __fvm_tw - 8 ))"
            __fvm_a=0
            fv.fm._ask Delete "Folder $REPLY is not empty. Delete it with everything in it?" || __fvm_a=$?
            if (( __fvm_a == 2 )); then REPLY=0; return 1; fi
            if (( __fvm_a )); then __fvm_s=$(( __fvm_s + 1 )); continue; fi
            __fvm_q+=(d)
        elif [ "${__fvm_kd[__fvm_e]-}" = d ]; then __fvm_q+=(e)
        elif [ "${__fvm_kd[__fvm_e]-}" = l ]; then __fvm_q+=(l)
        else __fvm_q+=(f); fi
        __fvm_k+=("$__fvm_e")
    done
    __fvm_cl=(${__fvm_k[@]+"${__fvm_k[@]}"})
    REPLY=$__fvm_s
    if [[ -n ${4-} ]]; then local -n __fvm_ko=$4; __fvm_ko=(${__fvm_q[@]+"${__fvm_q[@]}"}); fi
    (( ${#__fvm_cl[@]} ))
}

# fv.fm._delete — F8 in the active panel (stage 17): fv.fm._targets, then
# fv.fm._confirm, then the engine, fv.fm.delItems (the job, the error list,
# both panels read again), over the confirmed entries as paths (fv.fm._epath:
# the panel's folder joined with each name, never a trailing `/`), each
# with the kind the question saw — the panel's, and for a folder whether
# the X10 question was asked (fv.fm._confirm's KINDS) —: an entry that is
# something else by then is refused (critic M2: a stale panel never skips
# the X10 question). Before the question the panel's folder is held open
# (fv.fm._hold, no fork) and its FDP/FD is the engine's reference (-ef: a
# folder renamed or replaced by another of the same path while the box waits
# is not the reference; the batches run in it); where that cannot be (no
# read right) the reference is the path, a weaker check; where /dev/fd/FD
# does not name the folder (JFD 0: macOS) fv.fm._hold keeps its physical path
# with the fd (fv.fm._held). The fd is closed when the engine
# returns (its Retry runs inside, before that), and a Retry hook naming it
# is dropped (critic L5). A flag probe that ended `?` (unproven) runs again
# (critic L5, round 2). Where kfm cannot read devices (find without -printf,
# JPF 0, and no stat that reads one, JSD not 1 or 2) the first question says
# so (DNOX), whatever the flag (BSD -x does not stop at an operand that is
# itself a mount point). No target (`..`): nothing, silently; targets that S7 keeps and
# none other: a message box saying so
fv.fm._delete() {
    local __fvm_an __fvm_d __fvm_e __fvm_f='' __fvm_ref __fvm_n=$__FV_FM_DNOTE
    local -a __fvm_tg=() fmdl_kk=() fmdl_it=() fmdl_kd=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    if ! fv.fm._targets "$__fvm_an" __fvm_tg; then
        if (( REPLY )); then fv.fm._msg '%s' 'Cannot delete: a folder that holds this panel, or a root'; fi
        return 0
    fi
    fv.fm._lgNames "$__fvm_an" __fvm_tg
    if (( ! ${#__fvm_tg[@]} )); then return 0; fi
    __fvm_d=${__FV_FM_D[$__fvm_an]} __fvm_ref=${__FV_FM_D[$__fvm_an]}
    fv.fm._hold "$__fvm_d"
    __fvm_f=$REPLY
    if [[ -n $__fvm_f ]]; then fv.fm._heldRef "$__fvm_f"; __fvm_ref=$REPLY; fi
    # (a probe that ended `?` — unproven — is run again at each F8: critic L5)
    if [ "$__FV_FM_JRX" = "?" ]; then __FV_FM_JRX='' __FV_FM_JRP=''; fi
    fv.fm._delRx || :
    # (no device source — find without -printf, no stat that reads one —: the scan cannot tell a mount point, whatever the flag)
    if ! fv.fm._jpf && ! [[ $__FV_FM_JSD == [12] ]]; then __fvm_n+=$'\n'$__FV_FM_DNOX; fi
    if fv.fm._confirm "$__fvm_an" __fvm_tg "$__fvm_n" fmdl_kk; then
        for __fvm_e in "${!__fvm_tg[@]}"; do
            fv.fm._lgPath "$__fvm_an" "${__fvm_tg[__fvm_e]}" || continue
            fmdl_it+=("$REPLY") fmdl_kd+=("${fmdl_kk[__fvm_e]-}")
        done
        fv.fm.delItems fmdl_it "$__fvm_ref" fmdl_kd || :
    fi
    if [[ -n $__fvm_f ]]; then
        exec {__fvm_f}<&-
        if [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ] && [ "${__FV_FM_EH[1]-}" = "$__fvm_ref" ]; then __FV_FM_EH=(); fi
    fi
    return 0
}

# ---- the job runner (stage 15, PLAN §6.2 S4 S5 S9-S12, §6.3, Q3) -----------------------
# A job is a list of batches, each ONE tool run (an argv: TOOL ARGS…, TOOL
# found on PATH — `type -P` first: not found, 127 and nothing run; never a
# word with `=` or a leading `-`), run one after the other from this
# process, each as
#   exec {fd}< <(kproc.closeFds; exec env __KFM_JOB=MARK LC_ALL=C MSYS=winsymlinks:nativestrict
#       CYGWIN=winsymlinks:nativestrict [stdbuf -oL] TOOL ARGS… 2>&1 </dev/null)
# — S9 stdin /dev/null and none of kfm's other fds (the terminal, the
# reader's pipes, the watchdog's), S10 the C locale, S11 links as links;
# `stdbuf -oL` for a tool's batch where `type -P` finds it and not on macOS
# (§6.3's table: it moves GNU cp's `-v` line before the data; detected once,
# JSB). The pid is the tool's (the substitution execs env, env stdbuf,
# stdbuf the tool). Its output (stdout and stderr) is read by fv.fm._jread
# in the C locale with the bash < 5.3 rules of fv.dlg's gauge and fv.serve
# (`-d '' -n 4096` slices, the lines cut in bash: an LF is a plain byte
# stored before any timeout check, a lone UTF-8 lead byte at a slice's end a
# byte like any other). In a job with a staging folder the stdout of a
# scan's finds and of a cp -v goes to a file of the job's own instead, read
# while it grows (JLV, fv.fm._jlive, fv.fm._jtail: bash reads a pipe a byte
# a system call, a file in blocks); stderr stays in the pipe, whose end is
# still the tool's end. At the end of its pipe the tool is waited for BY PID
# (S12, fv.fm._jwait) once it is gone — one that closed its output and runs
# on is looked at again by the next polls (headless: the wait blocks) — and
# the next batch starts in the same poll (chained, critic M9). Who polls:
# fv.fm._jrun itself, or a function of the job's owner (fv.fm._jonwait; kfm's, with
# its box: "kfm's jobs" below). Progress is display only (critic H1): no
# decision reads it.
# Forks: in a poll only a chained batch's start (the substitution, `env`
# looked up by bash, the tool by env); outside the polls the first batch's
# start, the watchdog per job, `mkdir` / `chmod` / `rm -rf` of the staging
# folder, the `find -printf` probe once a session, `ps` per round of a
# cancel's tree freeze where there is no /proc/PID/stat.
#
# The API (stages 17-20 call these; one job at a time; each returns, none
# exits; a job is open from fv.fm._jnew to fv.fm._jend):
# (_jnew, _jstage, _jrun and _jend are the runner's own; kfm calls them by
# fv.fm.jobNew, jobStage, jobRun and jobEnd, which add its box and its jail: "kfm's
# jobs" below)
#   fv.fm._jnew [-s]          a job. rc 1: a job is open. -s: the job stops after the first tool's batch that
#                fails (_jrun's rc 2); without: a failing batch is recorded
#                and the next one runs (§5.5 "an entry gone: that item's
#                error, the job goes on"; §6.8 lists them at the end: stage 16)
#   fv.fm._jonwait [FUNC]     who drives a run's polls: once its first batch runs, and
#                only if the job still does then, FUNC is called and returns when it is
#                over; it polls by fv.fm._jread and may cancel by fv.fm._jcancel. A
#                job that still runs then, or without FUNC, is polled by _jrun
#   fv.fm._jonremove [FUNC]   `FUNC PATH` is called for a staging folder of which
#                the runner's own ways to remove it have left something
#                (fv.fm._jrm), by the watchdog too: only before that is started
#   fv.fm._jstage T           the staging folder T/.kfm-job-PID-K (S4: on T's
#                file system; `mkdir` without -p, so never one that was
#                there), the watchdog started. rc 0, REPLY = its path (JR[stage]);
#                rc 1, REPLY: busy (one made, or no open job), notdir, mkdir
#   fv.fm.jobScan [-d HOW] ITEMS [TOP]  the pre-scan (§6.3 step 1): scan batches of
#                `find -P` over the paths in the array ITEMS (by name), run at
#                once like any batch (the box shows `Scanning…`; cancel works);
#                HOW the stat that reads a device where find has no -printf
#   fv.fm.jobSplit ITEMS [N [B]]  the splitter: JSP = the batches' first
#                indexes into ITEMS, then its length
#   fv.fm.jobBatches [-s] PRE POST ITEMS  the batches over ITEMS
#   fv.fm.jobAdd [-w W] [-c DIR FD] [-k] [-o FILE] [-i] [-l FUNC] [-P FUNC] [-p FUNC] [-q FUNC] [--] TOOL ARGS…
#                one batch (the options: there); of an open job that does not
#                run, or by its own work function
#   fv.fm._jrun               the batches not run yet (each below)
#   fv.fm._jend               the job closed: the staging folder removed
#                (fv.fm._jrm), the watchdog stopped. rc 0; 1 the folder is
#                still there (REPLY kept / refused / stuck: left to the
#                watchdog). The results stay until the next _jnew
#   fv.fm._jget KEY           REPLY = state, stage, mfd, lost, ents, dirs, sm or lines
#   fv.fm._jstate ARR         what one drawing of the job needs, into an array
#   fv.fm._jsilent            REPLY = how long the batch has been silent
#   fv.fm._jcount             REPLY = the number of batches: the next one's
#   fv.fm._jbusy, _jready, _jrunning, _jcut  is there a job; may a run be added and started; does
#                it run; was it cancelled
#   fv.fm._jprog N [M]        a work function's `N of M`; fv.fm._jbase the inner batches' zero
#   fv.fm._jwork FN, _jworkAdd FN  work in this process, a part a poll ("verify and errors")
#   fv.fm._jkeep [0|1]        a cancel leaves the staging folder to _jend, or not
#   fv.fm._jmoved DIR         T has another path by now
#   fv.fm._jsink, _jmfd       a file, the folder for the job's own output
# Results: JRC[b] the status of batch b (wait's: 128+N killed by signal N,
# 126 could not start, 127 no TOOL on PATH, 254 lost by bash: fv.fm._jwait; '' a tool a cancel could not
# kill; JR[stuck] the pids of the tree a cancel left alive, the tool's first
# when it is one of them); JL[] the tool lines that are not progress lines
# (fv.fm._jline: its messages, control characters `?`, at most JLMAX,
# JR[lost] the rest), JLB[] their batches; JR[fail] the tools' failed
# batches. JR (keys): st idle | new | run | done | stop | cancel; ow, or the
# functions of fv.fm._jonwait and _jonremove; stop (-s); b the next batch; q the running batch's JQ (0 a tool's, 1 a
# scan's, 2 an inner one, 3 a work batch, 4 an inner one with a FUNC for its lines) and lf its JLF; n the progress
# lines; dirs the folders the scan saw (sm 1); tw / dw the weight of all batches / of those done; ents, sj, sd the
# scan's; polls, more (a poll
# stopped on its budget), act (the last output, start or end of a batch, us);
# buf, sfd and sbuf (the live output file's fd
# and its line not ended yet), cur (the last progress line); pid, fd,
# tool the running batch; wk a work batch's function while it runs, iw 1 while a poll
# is in it (it may add batches), wn / wm
# its progress (fv.fm._jprog); m0 the weight done before a manifest (fv.fm._jbase); mfd
# the manifests' folder (fv.fm._jmfd); stuck; wpid, wfd, own the watchdog
# and kfm's pid, usr the caller's trap for USR1 (fv.fm._jusr);
# mark the job's tag, `__KFM_JOB=mark` in its tools' environment (see
# fv.fm._jsweep);
# stage, T; keep 1 a cancel leaves the staging folder (fv.fm._jkeep).
#
# How the stages call it: delete (17, fv.fm.delItems): jobNew Delete;
# jobScan items (rc 1: cancelled; the JX mount check); jobSplit + jobAdd -w
# (rm -rf [--one-file-system | -x] -- items…); jobRun; the `-e` check per
# item; jobEnd. Copy (18, fv.fm.copyItems): jobNew Copy; jobStage T (REPLY =
# S); jobScan; jobSplit + jobAdd -w -c T FD -k (cp -R -P -p [-v] -- /SRC… ./S/);
# jobRun (rc 1: cancelled, staging gone: done); jobManifest and mfCompare
# over the items of failed batches; the finish as more batches of the same
# job (fv.fm._jkeep: a cancel leaves S to jobEnd; mv -n -- ./S/NAME… ./;
# jobRun); jobEnd; its conflicts (19): fv.fm._cfAll after the scan, and
# the finish's batches in T's folders (BTF, BLF). Move (20) runs its tools the same way.

# fv.fm._jnew [-s] — see above
fv.fm._jnew() {
    local __fvm_s=0
    if [ "${1-}" = -s ]; then __fvm_s=1; fi
    if ! [ "${__FV_FM_JR[st]:-idle}" = idle ]; then return 1; fi
    __FV_FM_JR=([st]=new [ow]='' [or]='' [stop]=$__fvm_s [b]=0 [q]=0 [n]=0 [tw]=0 [dw]=0 [ents]='' [sj]=-1 [sd]='' [polls]=0
        [sfd]='' [sbuf]='' [more]=0 [act]=0 [fail]=0 [lost]=0 [buf]='' [cur]='' [pid]='' [fd]='' [tool]='' [stuck]=''
        [wpid]='' [wfd]='' [own]='' [stage]='' [T]='' [m0]=0 [wk]='' [wn]=0 [wm]=0 [mfd]='' [keep]=0 [usr]='' [iw]='' [lf]='' [td]='' [sm]=0 [sb]='' [dirs]=0
        [mark]=$BASHPID-${EPOCHREALTIME//[!0123456789]/}-${SRANDOM:-$RANDOM}$RANDOM$RANDOM)
    __FV_FM_JA=() __FV_FM_JO=() __FV_FM_JN=() __FV_FM_JW=() __FV_FM_JQ=() __FV_FM_JRC=() __FV_FM_JST=() __FV_FM_JEN=()
    __FV_FM_JL=() __FV_FM_JLB=() __FV_FM_JE=() __FV_FM_JZ=() __FV_FM_JX=() __FV_FM_JI=() __FV_FM_JIP=() __FV_FM_JOF=()
    __FV_FM_JCD=() __FV_FM_JCH=() __FV_FM_JCK=() __FV_FM_JLV=() __FV_FM_JLF=() __FV_FM_JHO=() __FV_FM_JHC=() __FV_FM_JHF=()
}

# fv.fm._jonwait [FUNC], fv.fm._jonremove [FUNC] — see above; '' or nothing: none (as
# in a new job). REPLY and RESULT kept. rc 2, nothing changed: no function FUNC, no
# job, one that runs; _jonremove: the watchdog is there and would not know
fv.fm._jonwait() {
    if [[ -n ${1-} ]] && ! declare -F -- "$1" >/dev/null || ! fv.fm._jbusy || fv.fm._jrunning; then return 2; fi
    __FV_FM_JR[ow]=${1-}
}
fv.fm._jonremove() {
    if [[ -n ${1-} ]] && ! declare -F -- "$1" >/dev/null || ! fv.fm._jbusy || fv.fm._jrunning || [[ -n ${__FV_FM_JR[wfd]} ]]; then return 2; fi
    __FV_FM_JR[or]=${1-}
}

# fv.fm._jget KEY — REPLY = what the job knows, for who runs it: stage the
# staging folder ('' none, or removed), mfd its own folder in that (fv.fm._jmfd;
# '' none made), state its st (idle, new, run, done, stop, cancel), lines the progress
# lines so far, lost the lines JL had no room for, the last scan's ents
# (entries), dirs (folders) and sm (the way it was read: fv.fm.jobScan).
# With no open job the last one's. rc 2, REPLY '': another KEY. RESULT kept. No fork
fv.fm._jget() {
    REPLY=''
    if [[ -z ${1-} || $1 == *' '* || ' state stage mfd lost ents dirs sm lines ' != *" $1 "* ]]; then return 2; fi
    if [ "$1" = state ]; then REPLY=${__FV_FM_JR[st]:-idle}; elif [ "$1" = lines ]; then REPLY=${__FV_FM_JR[n]-}; else REPLY=${__FV_FM_JR[$1]-}; fi
}
# fv.fm._jstate ARR — what a drawing of the job shows, into the associative array ARR
# (by name, not `__fvm_js`; emptied first). kind: what the running batch is (after the last one:
# what that was): tool, scan (a pre-scan's), inner (-i), work (a work function), own
# (-i with a function for its lines). n of of: how far the job is: a tool's the progress lines,
# at least the weight of the batches done, at most the job's weight; a scan's the
# items reached; an inner one's the weight done, both since fv.fm._jbase; a
# work batch's what fv.fm._jprog said. b the running batch's number, cur the last
# progress line, lines how many there were, ents the entries of the last scan so far.
# REPLY and RESULT kept. No fork
fv.fm._jstate() {
    local -n __fvm_js=$1
    local __fvm_n=${__FV_FM_JR[n]-0} __fvm_m=${__FV_FM_JR[tw]-0} __fvm_k=tool
    if [ "${__FV_FM_JR[q]-}" = 1 ]; then __fvm_k=scan __fvm_n=$(( __FV_FM_JR[sj] + 1 )) __fvm_m=${#__FV_FM_JI[@]}
    elif [ "${__FV_FM_JR[q]-}" = 2 ]; then __fvm_k=inner __fvm_n=$(( __FV_FM_JR[dw] - __FV_FM_JR[m0] )) __fvm_m=$(( __fvm_m - __FV_FM_JR[m0] ))
    elif [ "${__FV_FM_JR[q]-}" = 3 ]; then
        __fvm_k=work __fvm_n=${__FV_FM_JR[wn]:-0} __fvm_m=${__FV_FM_JR[wm]:-0}
        if (( __fvm_n > __fvm_m )); then __fvm_m=$__fvm_n; fi
    elif [ "${__FV_FM_JR[q]-}" = 4 ]; then __fvm_k=own
    else
        if (( __fvm_n < ${__FV_FM_JR[dw]:-0} )); then __fvm_n=${__FV_FM_JR[dw]}; fi
        if (( __fvm_n > __fvm_m )); then __fvm_n=$__fvm_m; fi
    fi
    __fvm_js=()
    __fvm_js[kind]=$__fvm_k __fvm_js[n]=$__fvm_n __fvm_js[of]=$__fvm_m __fvm_js[b]=${__FV_FM_JR[b]-0} __fvm_js[cur]=${__FV_FM_JR[cur]-}
    __fvm_js[lines]=${__FV_FM_JR[n]-0} __fvm_js[ents]=${__FV_FM_JR[ents]-}
}
# fv.fm._jsilent — REPLY = the microseconds since the running batch's last output, start or
# end (below 0: the clock was set back); '' when the last poll stopped on its
# budget (there may be more at once). No fork
fv.fm._jsilent() {
    REPLY=''
    if (( ! ${__FV_FM_JR[more]:-0} )); then REPLY=$(( ${EPOCHREALTIME//[!0123456789]/} - ${__FV_FM_JR[act]:-0} )); fi
}
# fv.fm._jcount — REPLY = the job's number of batches: the one added next has
# that number (JRC, JLB, and kfm's own arrays by batch)
fv.fm._jcount() { REPLY=${#__FV_FM_JO[@]}; }
# fv.fm._jbusy — rc 0: there is a job, from fv.fm._jnew to fv.fm._jend (new,
# running, done, stopped or cancelled). REPLY kept, as by the next four
fv.fm._jbusy() { ! [ "${__FV_FM_JR[st]:-idle}" = idle ]; }
# fv.fm._jrunning — rc 0: a batch of the job runs (one test: asked at every idle tick)
fv.fm._jrunning() { [ "${__FV_FM_JR[st]-}" = run ]; }
# fv.fm._jcut — rc 0: the job was cancelled (it runs no batch any more)
fv.fm._jcut() { [ "${__FV_FM_JR[st]-}" = cancel ]; }
# fv.fm._jready — rc 0: a job is open, does not run, and no batch of it waits
fv.fm._jready() { fv.fm._jopen && (( __FV_FM_JR[b] >= ${#__FV_FM_JO[@]} )); }
# fv.fm._jopen — rc 0: a job is open and not running (st new, done, stop)
fv.fm._jopen() { [[ ${__FV_FM_JR[st]:-idle} == new || ${__FV_FM_JR[st]} == done || ${__FV_FM_JR[st]} == stop ]]; }

# fv.fm.jobAdd [-w W] [-c DIR FD] [-k] [-o FILE] [-i] [-l FUNC] [-P FUNC] [-p FUNC]
# [-q FUNC] [--] TOOL ARGS… — one batch appended (its number: fv.fm._jcount before the call) to a job that is new,
# done or stopped, or, by a work function (fv.fm._jwork), to the one that runs it:
# the batches run after that function is done. The options, in any order:
#   -w W       its weight in `n of N`, a number (default 1)
#   -c DIR FD  it runs in the folder DIR, which must then be the folder the fd
#              FD holds (fv.fm._jcd: else not run, status 125), its operands
#              relative to it (stage 17)
#   -k         they are the tool's as they are, none held nor taken out (a
#              copy's: fv.fm._jcd)
#   -o FILE    its stdout goes to FILE, a plain file that is there
#              (fv.fm._jsink), not into the job's lines; its stderr does
#   -i         an inner batch, one of the job's own questions (a find, a
#              stat): a status that is not 0 is no failure of the job (REPLY of
#              fv.fm._jrun, -s), and no stdbuf; the box says `Verifying…`
#   -l FUNC    `FUNC LINE` is called with each of its lines (a poll does it: no
#              fork, no event); rc 1: not one of FUNC's lines, kept in JL as a
#              message. With -i the box says `Counting…`
#   -P FUNC, -p FUNC, -q FUNC  `FUNC B ARGV [FD]` is called in the batch's own process
#              before its tool: B the batch's number, ARGV the name of the array with
#              the tool's words (it may take operands out; the name begins with
#              `__fvm_a`: no local of FUNC's), FD the fd of -c, for -q. The order
#              there: the watchdog told; -P (every fd of kfm's still open, but stdin /dev/null); the fds
#              closed but the one of -c; stderr to the job's lines, stdin /dev/null;
#              -p (an fd opened by it reaches the tool); the folder of -c entered,
#              its operands held; -q (with -c only); -o's file opened; the tool.
#              A status that is not 0, or no word left: the tool is not run, status
#              125. What FUNC prints is among the batch's lines. FUNC returns, it never exits
# REPLY and RESULT kept. rc 2, nothing added: a W that is no number, no DIR,
# FD or FILE, an FD that is no number, no function FUNC, -q without -c, no TOOL, a TOOL with `=` or
# a leading `-` (env would take it for its own), no open job, one that was
# cancelled, one that runs (but for its work function)
fv.fm.jobAdd() {
    local __fvm_w=1 __fvm_cd='' __fvm_ch='' __fvm_ck='' __fvm_of='' __fvm_lf='' __fvm_q=0 __fvm_b __fvm_ho='' __fvm_hc='' __fvm_hf=''
    while :; do
        if [ "${1-}" = -w ]; then
            if [[ -z ${2-} || $2 == *[!0123456789]* ]]; then return 2; fi
            __fvm_w=$(( 10#$2 )); shift 2
        elif [ "${1-}" = -c ]; then __fvm_cd=${2-} __fvm_ch=${3-}; shift 3 || return 2
            if [[ -z $__fvm_cd || -z $__fvm_ch || $__fvm_ch == *[!0123456789]* ]]; then return 2; fi
        elif [ "${1-}" = -k ]; then __fvm_ck=1; shift
        elif [ "${1-}" = -i ]; then __fvm_q=2; shift
        elif [ "${1-}" = -o ]; then
            if [[ -z ${2-} ]]; then return 2; fi
            __fvm_of=$2; shift 2
        elif [ "${1-}" = -l ]; then
            if [[ -z ${2-} ]] || ! declare -F -- "$2" >/dev/null; then return 2; fi
            __fvm_lf=$2; shift 2
        elif [ "${1-}" = -P ] || [ "${1-}" = -p ] || [ "${1-}" = -q ]; then
            if [[ -z ${2-} ]] || ! declare -F -- "$2" >/dev/null; then return 2; fi
            if [ "$1" = -P ]; then __fvm_ho=$2; elif [ "$1" = -p ]; then __fvm_hc=$2; else __fvm_hf=$2; fi
            shift 2
        else break; fi
    done
    if [[ -n $__fvm_hf && -z $__fvm_cd ]]; then return 2; fi
    if [ "${1-}" = -- ]; then shift; fi
    if [[ -z ${1-} || $1 == -* || $1 == *=* ]] || ! fv.fm._jmay; then return 2; fi
    if [[ -n $__fvm_lf ]] && (( __fvm_q )); then __fvm_q=4; fi
    fv.fm._jadd "$__fvm_q" "$__fvm_w" "$@"
    __fvm_b=$(( ${#__FV_FM_JO[@]} - 1 ))
    if [[ -n $__fvm_cd ]]; then __FV_FM_JCD[__fvm_b]=$__fvm_cd __FV_FM_JCH[__fvm_b]=$__fvm_ch __FV_FM_JCK[__fvm_b]=$__fvm_ck; fi
    if [[ -n $__fvm_of ]]; then __FV_FM_JOF[__fvm_b]=$__fvm_of; fi
    if [[ -n $__fvm_lf ]]; then __FV_FM_JLF[__fvm_b]=$__fvm_lf; fi
    if [[ -n $__fvm_ho ]]; then __FV_FM_JHO[__fvm_b]=$__fvm_ho; fi
    if [[ -n $__fvm_hc ]]; then __FV_FM_JHC[__fvm_b]=$__fvm_hc; fi
    if [[ -n $__fvm_hf ]]; then __FV_FM_JHF[__fvm_b]=$__fvm_hf; fi
}
# fv.fm._jmay — rc 0: a batch may be added now: a job is open and does not run,
# or this is its work function (JR[iw], which only fv.fm._jread sets, round the call)
fv.fm._jmay() { fv.fm._jopen || { [ "${__FV_FM_JR[st]-}" = run ] && [[ -n ${__FV_FM_JR[iw]-} ]]; }; }
# fv.fm._jworkAdd FN — a work batch appended (fv.fm._jwork's contract for FN):
# FN runs in the polls once the batches before it are done. When, REPLY: as
# fv.fm.jobAdd. rc 2: it may not, no function FN
fv.fm._jworkAdd() {
    if [[ -z ${1-} ]] || ! declare -F -- "$1" >/dev/null || ! fv.fm._jmay; then return 2; fi
    fv.fm._jadd 3 0 "$1"
}
# fv.fm._jadd Q W TOOL ARGS… — the batch appended as it is, for the runner's own
# functions: Q its kind (JQ: 0 a tool's, 1 a scan's, whose lines are find's
# records (fv.fm._jrec), 2 an inner one, 3 a work batch, 4 an inner one with a
# FUNC for its lines), W its weight
fv.fm._jadd() {
    __FV_FM_JQ+=("$1") __FV_FM_JW+=("$2") __FV_FM_JR[tw]=$(( __FV_FM_JR[tw] + $2 ))
    shift 2
    __FV_FM_JO+=("${#__FV_FM_JA[@]}") __FV_FM_JN+=("$#")
    __FV_FM_JA+=("$@")
}

# fv.fm.jobSplit ITEMS [N [B]] — JSP = the first index of each batch of the
# array ITEMS (by name; indexed 0 … n-1), then n: at most N items (JMN, 200)
# and B bytes of arguments (JMB, 65536; an item counts its bytes + 1, in the
# C locale) per batch. An item is never split; one over B is a batch alone.
# (Its locals are __fvmj_*: a caller's array of any __fvm_ name is reached)
fv.fm.jobSplit() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvmj_si=$1
    local __fvmj_n=${2:-$__FV_FM_JMN} __fvmj_m=${3:-$__FV_FM_JMB} __fvmj_k __fvmj_c=0 __fvmj_s=0 __fvmj_l
    __FV_FM_JSP=()
    for (( __fvmj_k = 0; __fvmj_k < ${#__fvmj_si[@]}; __fvmj_k++ )); do
        __fvmj_l=$(( ${#__fvmj_si[__fvmj_k]} + 1 ))
        if (( ! __fvmj_k || __fvmj_c >= __fvmj_n || __fvmj_s + __fvmj_l > __fvmj_m )); then __FV_FM_JSP+=("$__fvmj_k") __fvmj_c=0 __fvmj_s=0; fi
        __fvmj_c=$(( __fvmj_c + 1 )) __fvmj_s=$(( __fvmj_s + __fvmj_l ))
    done
    __FV_FM_JSP+=("${#__fvmj_si[@]}")
}

# fv.fm.jobBatches [-s] PRE POST ITEMS — the batches over the array ITEMS
# (fv.fm.jobSplit's, the default limits): each fv.fm.jobAdd of the words of
# the array PRE, its items, the words of the array POST (arrays by name).
# Weight: its item count; -s (fv.fm.jobScan ran over these ITEMS): its items'
# entries. rc fv.fm.jobAdd's (2)
fv.fm.jobBatches() {
    local __fvm_s=0 __fvm_j __fvm_k __fvm_w
    if [ "${1-}" = -s ]; then __fvm_s=1; shift; fi
    local -n __fvm_bp=$1 __fvm_bq=$2 __fvm_bi=$3
    local -a __fvm_a=()
    fv.fm.jobSplit "$3"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#__FV_FM_JSP[@]}; __fvm_j++ )); do
        __fvm_a=(${__fvm_bp[@]+"${__fvm_bp[@]}"}) __fvm_w=0
        for (( __fvm_k = __FV_FM_JSP[__fvm_j]; __fvm_k < __FV_FM_JSP[__fvm_j + 1]; __fvm_k++ )); do
            __fvm_a+=("${__fvm_bi[__fvm_k]}") __fvm_w=$(( __fvm_w + 1 ))
            if (( __fvm_s )); then __fvm_w=$(( __fvm_w - 1 + ${__FV_FM_JE[__fvm_k]:-0} )); fi
        done
        __fvm_a+=(${__fvm_bq[@]+"${__fvm_bq[@]}"})
        fv.fm.jobAdd -w "$__fvm_w" -- "${__fvm_a[@]}" || return
    done
}

# fv.fm.jobScan [-d HOW] ITEMS [TOP] — the pre-scan (§6.3 step 1, critic L5, M2) of the
# paths of the array ITEMS (by name; indexed 0 … n-1; each absolute, `/…` or
# `X:/…` on the Windows runtimes: never a find option or operator): the
# items there (-e or a link: JI their indexes, JIP their paths; each one
# entry already), scanned at once (fv.fm._jrun: the box, cancel) by the
# first of (JR[sm]):
#   1 `find -P PATHS… -printf '%d %D %y%s\n'` (where -printf works, JPF: one
#     probe `find` a session; not macOS' find): an LF-ended record per entry,
#     no name in it; the items split (fv.fm.jobSplit: B bytes, no count
#     limit) into batches;
#   2 `find -P PATH -exec stat FMT {} +` (HOW, a caller's own probe: 1 GNU's
#     `stat -c %d`, 2 BSD's `stat -f %d`), one batch an item: a line per entry,
#     its device, the item's own first;
#   0 `find -P PATHS… -print` (no device seen): HOW 0, '' or none given.
# Per item k: JE[k] its entries (itself too; 0: it was not there); JZ[k] the
# bytes of its regular files (1 only, else ''); JX[k] (1, 2; else '') 1 when
# an entry under it lies on another device than the item (a mount point
# inside: §6.7's warning), 2 when the item itself lies on another device
# than TOP (an absolute folder, the items' own: one more batch first, `find
# -P TOP -maxdepth 0 -printf 'T %D\n'` or `stat FMT -- TOP` with `T %d`; the
# item is a mount point), 0 neither, '' not known: never seen (gone
# meanwhile, its batch failed; one not there at all is 0), its batch's item starts not one each
# (critic L4: an item gone between the -e check and find's visit shifts the
# records of the rest of its batch: none of them is trusted), or TOP's
# device not read (critic L3: then a JX 0 is '' too). fv.fm._jget ents the total.
# Display only, and loose where it cannot be exact: with -print a name with
# an LF counts as more entries, and an item whose own name holds one is not
# seen to start (its entries count for the item before). In a job with a
# staging folder the records go through a live output file (fv.fm._jlive;
# a find whose status is not 0 then: all of it again through the pipe; a find
# with -printf that is not GNU's, FreeBSD's, can end with 0 although a write
# failed: always the pipe). rc 0, REPLY the
# first scan batch's status that is not 0 (find's, by pid) or 0; 1
# cancelled; 2 an item that is not an absolute path, another HOW (nothing run); 3 no
# open job, or batches not run yet
fv.fm.jobScan() {
    local __fvm_how=''
    if [ "${1-}" = -d ]; then
        if (( $# < 3 )) || [[ -n $2 && $2 != [012] ]]; then return 2; fi
        __fvm_how=$2; shift 2
    fi
    local -n __fvm_ci=$1
    local __fvm_k __fvm_j __fvm_n __fvm_o __fvm_r=0 __fvm_b=${__FV_FM_JR[b]-0} __fvm_m=0 __fvm_t=0
    local -a __fvm_a=(-print) __fvm_c=() __fvm_s=()
    if ! fv.fm._jready; then return 3; fi
    if fv.fm._jpf; then __fvm_m=1 __fvm_a=(-printf '%d %D %y%s\n')
    elif [ "$__fvm_how" = 1 ]; then __fvm_m=2 __fvm_s=(stat -c)
    elif [ "$__fvm_how" = 2 ]; then __fvm_m=2 __fvm_s=(stat -f); fi
    __FV_FM_JE=() __FV_FM_JZ=() __FV_FM_JX=() __FV_FM_JI=() __FV_FM_JIP=() __FV_FM_JSI=() __FV_FM_JSN=() __FV_FM_JZC=()
    __FV_FM_JR[sj]=-1 __FV_FM_JR[sd]='' __FV_FM_JR[td]='' __FV_FM_JR[sb]='' __FV_FM_JR[sm]=$__fvm_m __FV_FM_JR[dirs]=0 REPLY=0
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_ci[@]}; __fvm_k++ )); do
        if ! [[ ${__fvm_ci[__fvm_k]} == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ${__fvm_ci[__fvm_k]} == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ) ]]; then return 2; fi
        __FV_FM_JE[__fvm_k]=0 __FV_FM_JZ[__fvm_k]='' __FV_FM_JX[__fvm_k]=''
        if (( __fvm_m == 1 )); then __FV_FM_JZ[__fvm_k]=0; fi
        # (an item not there: nothing on any device, JX 0 where devices are read)
        if [[ -e ${__fvm_ci[__fvm_k]} || -L ${__fvm_ci[__fvm_k]} ]]; then __FV_FM_JE[__fvm_k]=1 __FV_FM_JI+=("$__fvm_k") __FV_FM_JIP+=("${__fvm_ci[__fvm_k]}")
        elif (( __fvm_m )); then __FV_FM_JX[__fvm_k]=0; fi
    done
    __FV_FM_JR[ents]=${#__FV_FM_JI[@]}
    if (( ! ${#__FV_FM_JI[@]} )); then return 0; fi
    if (( __fvm_m )) && [[ ${2-} == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ${2-} == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ) ]]; then
        __fvm_t=1
        if (( __fvm_m == 1 )); then fv.fm._jadd 1 0 find -P "$2" -maxdepth 0 -printf 'T %D\n'
        else fv.fm._jadd 1 0 "${__fvm_s[@]}" 'T %d' -- "$2"; fi
    fi
    if (( __fvm_m == 2 )); then
        for (( __fvm_k = 0; __fvm_k < ${#__FV_FM_JIP[@]}; __fvm_k++ )); do
            __FV_FM_JSI[${#__FV_FM_JO[@]}]=$__fvm_k __FV_FM_JSN[${#__FV_FM_JO[@]}]=1
            fv.fm._jadd 1 0 find -P "${__FV_FM_JIP[__fvm_k]}" -exec "${__fvm_s[@]}" %d '{}' +
        done
    else
        fv.fm.jobSplit __FV_FM_JIP "${#__FV_FM_JIP[@]}"
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__FV_FM_JSP[@]}; __fvm_j++ )); do
            __fvm_c=(find -P)
            for (( __fvm_k = __FV_FM_JSP[__fvm_j]; __fvm_k < __FV_FM_JSP[__fvm_j + 1]; __fvm_k++ )); do __fvm_c+=("${__FV_FM_JIP[__fvm_k]}"); done
            __FV_FM_JSI[${#__FV_FM_JO[@]}]=${__FV_FM_JSP[__fvm_j]} __FV_FM_JSN[${#__FV_FM_JO[@]}]=$(( __FV_FM_JSP[__fvm_j + 1] - __FV_FM_JSP[__fvm_j] ))
            fv.fm._jadd 1 0 "${__fvm_c[@]}" "${__fvm_a[@]}"
            # (-print's records decide nothing: JX stays '')
            if [[ -z ${__fvm_pipe-} && -n ${__FV_FM_JR[stage]} ]] && { (( ! __fvm_m )) || fv.fm._jfg; }; then fv.fm._jlive "$(( ${#__FV_FM_JO[@]} - 1 ))"; fi
        done
    fi
    __fvm_n=${#__FV_FM_JL[@]} __fvm_o=${__FV_FM_JR[lost]}
    fv.fm._jrun || __fvm_r=$?
    # (records that went through a file and a status that is not 0: a full disk may have cut them, and an entry
    # on another device would be missed: all of it once more, through the pipe)
    for (( __fvm_k = __fvm_b; __fvm_r != 1 && __fvm_k < ${#__FV_FM_JO[@]}; __fvm_k++ )); do
        if [[ -n ${__FV_FM_JLV[__fvm_k]-} ]] && ! [ "${__FV_FM_JRC[__fvm_k]-}" = 0 ]; then
            for (( __fvm_j = ${#__FV_FM_JL[@]} - 1; __fvm_j >= __fvm_n; __fvm_j-- )); do unset "__FV_FM_JL[$__fvm_j]" "__FV_FM_JLB[$__fvm_j]"; done
            __FV_FM_JR[lost]=$__fvm_o
            local __fvm_pipe=1
            fv.fm.jobScan -d "$__fvm_how" "$@"
            return
        fi
    done
    for (( __fvm_k = __fvm_b; __fvm_k < ${#__FV_FM_JO[@]}; __fvm_k++ )); do
        if [[ -n ${__FV_FM_JRC[__fvm_k]-} && ${__FV_FM_JRC[__fvm_k]} != 0 ]]; then REPLY=${__FV_FM_JRC[__fvm_k]}; break; fi
    done
    # (what cannot be trusted: a batch whose item starts are not one each; every JX 0 without TOP's device)
    if (( __fvm_m )); then
        for __fvm_k in "${!__FV_FM_JSI[@]}"; do
            if [ "${__FV_FM_JZC[__fvm_k]:-0}" = "${__FV_FM_JSN[__fvm_k]}" ]; then continue; fi
            for (( __fvm_j = __FV_FM_JSI[__fvm_k]; __fvm_j < __FV_FM_JSI[__fvm_k] + __FV_FM_JSN[__fvm_k]; __fvm_j++ )); do __FV_FM_JX[${__FV_FM_JI[__fvm_j]}]=''; done
        done
        if (( __fvm_t )) && [[ -z ${__FV_FM_JR[td]} ]]; then
            for __fvm_k in "${!__FV_FM_JX[@]}"; do if [ "${__FV_FM_JX[__fvm_k]}" = 0 ]; then __FV_FM_JX[__fvm_k]=''; fi; done
        fi
    fi
    return "$(( __fvm_r == 1 ))"
}

# fv.fm._jrec LINE — one record of a scan batch (fv.fm.jobScan's; JR[b] the
# running batch): `T DEV` is TOP's device (JR[td]); in a batch of items
# (JSI[b] its first index into JI, JSN[b] how many) a depth-0 record (1),
# the batch's first line (2) or the next item's own path (0) is that item's
# start (JR[sj] into JI, from JSI[b] - 1 at the batch's first line; JR[sd]
# its device; JZC[b] counts them; its entry counted already: JX 0, or 2 on
# another device than TOP), any other an entry of the item started last (JE,
# JR[ents]; JZ; JX 1 on another device than its item). A start past the
# batch's items is ignored. rc 1: not a record (find's or stat's message:
# fv.fm._jline keeps it)
fv.fm._jrec() {
    local __fvm_k __fvm_b=${__FV_FM_JR[b]} __fvm_y='' __fvm_v='' __fvm_z=0 __fvm_re='^([0123456789]+) ([0123456789]+) (.)([0123456789]*)$'
    if (( __FV_FM_JR[sm] )) && [[ $1 == 'T '* && ${1:2} != *[!0123456789]* && -n ${1:2} ]]; then __FV_FM_JR[td]=${1:2}; return 0; fi
    if [[ -z ${__FV_FM_JSI[__fvm_b]-} ]]; then return 1; fi
    if ! [ "${__FV_FM_JR[sb]}" = "$__fvm_b" ]; then __FV_FM_JR[sb]=$__fvm_b __FV_FM_JR[sj]=$(( __FV_FM_JSI[__fvm_b] - 1 )); fi
    __fvm_k=${__FV_FM_JR[sj]}
    case ${__FV_FM_JR[sm]} in
        1)
            [[ $1 =~ $__fvm_re ]] || return 1
            __fvm_y=${BASH_REMATCH[2]} __fvm_v=${BASH_REMATCH[3]}${BASH_REMATCH[4]}
            if [ "${BASH_REMATCH[1]}" = 0 ]; then __fvm_z=1; fi ;;
        2)
            [[ -n $1 && $1 != *[!0123456789]* ]] || return 1
            __fvm_y=$1
            if [ "${__FV_FM_JZC[__fvm_b]:-0}" = 0 ]; then __fvm_z=1; fi ;;
        *)
            if [[ $1 == 'find: '* ]]; then return 1; fi
            if [ "$1" = "${__FV_FM_JIP[__fvm_k + 1]-}" ]; then __fvm_z=1; fi ;;
    esac
    if (( __fvm_z )); then
        __fvm_k=$(( __fvm_k + 1 )) __FV_FM_JZC[__fvm_b]=$(( ${__FV_FM_JZC[__fvm_b]:-0} + 1 ))
        if [[ -n $__fvm_y ]]; then __FV_FM_JR[sd]=$__fvm_y; fi
    fi
    __FV_FM_JR[sj]=$__fvm_k
    if (( __fvm_k < __FV_FM_JSI[__fvm_b] || __fvm_k >= __FV_FM_JSI[__fvm_b] + __FV_FM_JSN[__fvm_b] )); then return 0; fi
    __fvm_k=${__FV_FM_JI[__fvm_k]}
    if (( ! __fvm_z )); then __FV_FM_JE[__fvm_k]=$(( __FV_FM_JE[__fvm_k] + 1 )) __FV_FM_JR[ents]=$(( __FV_FM_JR[ents] + 1 )); fi
    if [[ $__fvm_v == d* ]]; then __FV_FM_JR[dirs]=$(( __FV_FM_JR[dirs] + 1 )); fi
    if [[ $__fvm_v == f?* ]]; then __FV_FM_JZ[__fvm_k]=$(( __FV_FM_JZ[__fvm_k] + 10#${__fvm_v:1} )); fi
    if [[ -z $__fvm_y ]]; then return 0; fi
    if (( __fvm_z )); then
        __FV_FM_JX[__fvm_k]=0
        if [[ -n ${__FV_FM_JR[td]} && $__fvm_y != "${__FV_FM_JR[td]}" ]]; then __FV_FM_JX[__fvm_k]=2; fi
    elif [[ $__fvm_y != "${__FV_FM_JR[sd]}" ]] && ! [ "${__FV_FM_JX[__fvm_k]}" = 2 ]; then __FV_FM_JX[__fvm_k]=1; fi
}

# fv.fm._jpf — rc 0: find takes -printf (JPF: one probe `find` a session)
fv.fm._jpf() {
    if [[ -z $__FV_FM_JPF ]]; then
        if find / -maxdepth 0 -printf '' </dev/null >/dev/null 2>&1; then __FV_FM_JPF=1; else __FV_FM_JPF=0; fi
    fi
    (( __FV_FM_JPF ))
}

# fv.fm._jfg — rc 0: find is GNU's (JFG: one `find --version` a session)
fv.fm._jfg() {
    if [[ -z $__FV_FM_JFG ]]; then
        if [[ $(find --version 2>/dev/null </dev/null) == *GNU* ]]; then __FV_FM_JFG=1; else __FV_FM_JFG=0; fi
    fi
    (( __FV_FM_JFG ))
}

# fv.fm._jstage T — see above
fv.fm._jstage() {
    local __fvm_t=${1-} __fvm_p __fvm_i
    REPLY=busy
    if [[ -n ${__FV_FM_JR[stage]-} ]]; then return 1; fi
    fv.fm._jopen || return 1
    if ! [[ -d $__fvm_t ]]; then REPLY=notdir; return 1; fi
    for (( __fvm_i = 0; __fvm_i < 16; __fvm_i++ )); do
        __FV_FM_JK=$(( __FV_FM_JK + 1 ))
        fv.fm._join "$__fvm_t" ".kfm-job-$BASHPID-$__FV_FM_JK"
        __fvm_p=$REPLY
        if [[ -e $__fvm_p || -L $__fvm_p ]]; then continue; fi
        if mkdir -- "$__fvm_p" </dev/null 2>/dev/null && [[ -d $__fvm_p && ! -L $__fvm_p ]]; then
            __FV_FM_JR[stage]=$__fvm_p __FV_FM_JR[T]=$__fvm_t
            fv.fm._jwdon
            fv.fm._jwd "s $__fvm_p"
            REPLY=$__fvm_p
            return 0
        fi
        if ! [[ -e $__fvm_p || -L $__fvm_p ]]; then break; fi
    done
    REPLY=mkdir
    return 1
}

# fv.fm._jkeep [0|1] — 1 (or nothing): from now on a cancel leaves the staging folder
# where it is, for the job's owner to look into; fv.fm._jend removes it. 0: a cancel
# removes it, as in a new job. REPLY kept. rc 2, nothing changed: another word, no job
fv.fm._jkeep() {
    if ! [[ ${1-1} == [01] ]] || ! fv.fm._jbusy; then return 2; fi
    __FV_FM_JR[keep]=${1-1}
}

# fv.fm._jmoved DIR — the job's target folder (fv.fm._jstage's) has the path DIR by
# now: the caller has found out that it is that folder. The staging folder is
# followed only where DIR has it: a folder of its name, no link, and in it, once
# that was made, the job's own (fv.fm._jmfd), a folder and no link too. Else its
# path stays what it was and lies no longer in the target folder, so that
# fv.fm._jsafe lets nothing be removed, neither there nor here (fv.fm._jend:
# refused). REPLY kept. rc 0 followed, or there is none; 1 not followed; 2 no DIR, or a
# job without a target folder. Followed, the watchdog is told the new path, or a kfm that ends
# between this and fv.fm._jend would leave the staging folder there. It takes the
# folder that path is in for the target folder (fv.fm._jdog), so fv.fm._jsafe's test
# of that is always met there (with the first path too): what was found out here stands for it — DIR is the target folder, and a
# folder of the staging folder's own name (this process's pid, a counter) with the job's own in it lies
# in it. Moved once more, there is nothing at that path, and nothing is removed.
# Not followed: it is told nothing and keeps the old path
fv.fm._jmoved() {
    local __fvm_d=${1-} __fvm_s=${__FV_FM_JR[stage]-} __fvm_m=${__FV_FM_JR[mfd]-} __fvm_p
    if [[ -z $__fvm_d || -z ${__FV_FM_JR[T]-} ]]; then return 2; fi
    __FV_FM_JR[T]=$__fvm_d
    if [[ -z $__fvm_s ]]; then return 0; fi
    __fvm_p=${__fvm_d%"${__fvm_d##*[!/]}"}/${__fvm_s##*/}
    if [[ -L $__fvm_p || ! -d $__fvm_p ]]; then return 1; fi
    if [[ -n $__fvm_m ]]; then
        __fvm_m=$__fvm_p/${__fvm_m##*/}
        if [[ -L $__fvm_m || ! -d $__fvm_m ]]; then return 1; fi
    fi
    __FV_FM_JR[stage]=$__fvm_p __FV_FM_JR[mfd]=$__fvm_m
    fv.fm._jwd "s $__fvm_p"
}

# fv.fm._jsafe P — rc 0 when P may be removed (S5): it is JR[stage] (set
# only after fv.fm._jstage's own mkdir made it; its path follows the target
# folder's by fv.fm._jmoved), named .kfm-job-*, a folder
# and not a link, and its folder (P less its last component) is JR[T] (-ef)
fv.fm._jsafe() {
    local __fvm_d=${1%/*}
    [[ -n $1 && $1 == "${__FV_FM_JR[stage]-}" && ${1##*/} == .kfm-job-* && -d $1 && ! -L $1 && ${__fvm_d:-/} -ef ${__FV_FM_JR[T]-} ]]
}

# fv.fm._jrm — the staging folder removed (S5): `rm -rf --` of the path
# fv.fm._jsafe allows, nothing else (no trailing `/`: a link inside is
# removed as a link, S2); one a copy left a folder in that its owner cannot
# write or enter (cp -p) gets `chmod -R u+rwx` (asked of _jsafe again) and,
# where there is a chflags (macOS, the BSDs: their cp -p copies a file's
# immutable flag), that flag taken off, and a second rm; what is left then
# is shown to the job's owner (fv.fm._jonremove), if _jsafe still allows it. rc 0: gone (or none),
# JR[stage] '', the watchdog told; 1 still there (REPLY kept); 2 refused
# (REPLY refused)
fv.fm._jrm() {
    local __fvm_p=${__FV_FM_JR[stage]-}
    REPLY=''
    if [[ -z $__fvm_p ]]; then return 0; fi
    if ! fv.fm._jsafe "$__fvm_p"; then REPLY=refused; return 2; fi
    rm -rf -- "$__fvm_p" 2>/dev/null || :
    if [[ -e $__fvm_p || -L $__fvm_p ]] && fv.fm._jsafe "$__fvm_p"; then
        if type -P chflags >/dev/null; then chflags -R -- nouchg,nouappnd,noschg,nosappnd "$__fvm_p" 2>/dev/null || :; fi
        chmod -R -- u+rwx "$__fvm_p" 2>/dev/null || :
        rm -rf -- "$__fvm_p" 2>/dev/null || :
        if [[ -n ${__FV_FM_JR[or]-} ]] && fv.fm._jsafe "$__fvm_p"; then "${__FV_FM_JR[or]}" "$__fvm_p" || :; fi
    fi
    if [[ -e $__fvm_p || -L $__fvm_p ]]; then REPLY=kept; return 1; fi
    __FV_FM_JR[stage]=''
    fv.fm._jwd 's '
}

# fv.fm._jwd MSG — MSG to the watchdog (NUL-ended): `p PID` the running tool
# (0 none), `s PATH` the staging folder ('' none). `w PID` a wait begins, `n` it is over (fv.fm._jwait). `z PID STIME` a process of
# the tree a cancel could not kill (fv.fm._jcancel; STIME its start time). Only while it runs (it
# ignores every signal it can and ends only at the end of its pipe: a write
# to it gone would end kfm by SIGPIPE). On the Windows runtimes kill -0 alone
# (bash has reaped a child that ended: no trap handler calls this): a
# /proc/PID/stat read there takes 20 ms, and a batch has three messages
fv.fm._jwd() {
    local __fvm_f=${__FV_FM_JR[wfd]}
    if [[ -z $__fvm_f || $__fvm_f == *[!0123456789]* ]]; then return 0; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then kill -0 "${__FV_FM_JR[wpid]}" 2>/dev/null || return 0
    else kproc.alive "${__FV_FM_JR[wpid]}" || return 0; fi
    printf '%s\0' "$1" >&$__fvm_f 2>/dev/null || :
}

# fv.fm._jtell — in the process substitution of a batch, the first thing it
# does: `p` with its own pid (the tool's to be) to the watchdog. kfm's own
# message comes after the fork, on a loaded machine almost a second after,
# and a kfm killed in between would leave the tool running. Until this one
# is sent the substitution holds the watchdog's pipe open itself, so the
# watchdog cannot see kfm's end before it. A watchdog gone: SIGPIPE ignored
# for this write only (the tool must not start with it ignored)
fv.fm._jtell() {
    local __fvm_f=${__FV_FM_JR[wfd]}
    if [[ -z $__fvm_f || $__fvm_f == *[!0123456789]* ]]; then return 0; fi
    trap '' PIPE
    printf 'p %s\0' "$BASHPID" >&$__fvm_f 2>/dev/null || :
    trap - PIPE
}

# fv.fm._jwdon — the job's watchdog, once per job (_jstage or _jrun):
# fv.fm._jdog in a process substitution (JR[own] = this shell's pid, for
# it); wfd its pipe's write end, which only kfm holds (every tool closes it:
# kproc.closeFds). One that does not start: the job runs without it. A
# last job's watchdog still at work (JWP: its kills after a stuck cancel)
# is waited for first, up to JWE (a fork-free spin): no tool of this job
# starts while one may still signal a pid
fv.fm._jwdon() {
    local __fvm_w=''
    if [[ -n ${__FV_FM_JR[wfd]} ]]; then return 0; fi
    if [[ -n $__FV_FM_JWP ]]; then
        while kproc.alive "$__FV_FM_JWP" && (( ${EPOCHREALTIME//[!0123456789]/} < __FV_FM_JWE )); do :; done
        if ! kproc.alive "$__FV_FM_JWP"; then fv.fm._jwait "$__FV_FM_JWP" || :; fi
        __FV_FM_JWP='' __FV_FM_JWE=0
    fi
    __FV_FM_JR[own]=$BASHPID
    fv.fm._jusr
    trap '__FV_FM_JWK=1' USR1
    { exec {__fvm_w}> >(fv.fm._jdog); } 2>/dev/null || __fvm_w=''
    if [[ -n $__fvm_w ]]; then __FV_FM_JR[wfd]=$__fvm_w __FV_FM_JR[wpid]=$!; else trap - USR1; eval "${__FV_FM_JR[usr]}"; fi
}

# fv.fm._jusr — JR[usr] = the command that sets the caller's trap for USR1 again
# ('' it has none), which the job's own takes the place of (fv.fm._jwait) until the
# watchdog is stopped. One fork, $( ), at the start of a job's first run or its staging folder,
# never in a poll. In a subshell `trap -p` shows the parent's traps, which are not
# active there, until the first trap command: a signal without a trap is set to
# what it is, then asked again
fv.fm._jusr() {
    local __fvm_s
    __FV_FM_JR[usr]=$(trap -p USR1)
    if [[ -z ${__FV_FM_JR[usr]} || $BASHPID == "$$" ]]; then return 0; fi
    for __fvm_s in SYS XFSZ VTALRM PROF URG; do if [[ -z $(trap -p "$__fvm_s" 2>&1) ]]; then trap - "$__fvm_s"; break; fi; done
    __FV_FM_JR[usr]=$(trap -p USR1)
}

# fv.fm._jwdoff — the watchdog's pipe closed (it then does what it was last
# told: nothing, after a job that ended), up to 3 s for it to end (a
# fork-free spin), then waited for by pid; one still running then (a tool a
# cancel could not kill, its staging folder) is left to its work: JWP its
# pid, JWE the time its kills end by (6 s each: the tool, JR[stuck]'s). The
# caller's own trap for USR1 is set again (fv.fm._jusr)
fv.fm._jwdoff() {
    local __fvm_w=${__FV_FM_JR[wfd]} __fvm_p=${__FV_FM_JR[wpid]} __fvm_e __fvm_d IFS=' '
    if [[ -z $__fvm_w ]]; then return 0; fi
    exec {__fvm_w}>&-
    __FV_FM_JR[wfd]='' __FV_FM_JR[wpid]=''
    __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 3000000 ))
    while kproc.alive "$__fvm_p" && (( ${EPOCHREALTIME//[!0123456789]/} < __fvm_e )); do :; done
    if ! kproc.alive "$__fvm_p"; then fv.fm._jwait "$__fvm_p" || :; fi
    if kproc.alive "$__fvm_p"; then
        __FV_FM_JWP=$__fvm_p __FV_FM_JWE=$(( ${EPOCHREALTIME//[!0123456789]/} + 6000000 ))
        for __fvm_d in ${__FV_FM_JR[stuck]-}; do __FV_FM_JWE=$(( __FV_FM_JWE + 6000000 )); done
    fi
    trap - USR1
    eval "${__FV_FM_JR[usr]-}"
    __FV_FM_JR[usr]=''
}

# fv.fm._jdog — the watchdog process (fv.video's reader watchdog's pattern,
# S9 "killed on every exit path"): stdin the pipe only kfm writes; INT TERM
# HUP QUIT TSTP WINCH PIPE ignored (a signal to kfm's group must not end it
# first; one before this first line does: README's known limit), only fd
# 0 kept (stdout, stderr /dev/null). It reads the messages (blocking, the C
# locale; a tool's start time noted, kproc.startTime); never `read -t N` of the
# pipe: on MSYS2 and Git-bash (seen on CI, stage 19) one can block for ever, past its
# time and the pipe's end, and the process stayed after kfm. At the
# end of its pipe — kfm done, gone, or killed outright — kills the running
# tool's tree (fv.fm._jkill: the same start time where it is known, else
# its parent kfm or 1) and each process a cancel left alive in it (`z PID
# STIME`, the same check)
# and removes the staging folder (fv.fm._jrm), the last it was told of
fv.fm._jdog() {
    set +efuvx +o pipefail; trap - ERR DEBUG RETURN
    trap '' INT TERM HUP QUIT TSTP WINCH PIPE
    exec 1>/dev/null 2>/dev/null
    kproc.closeFds
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_l __fvm_p=0 __fvm_t='' __fvm_r __fvm_w __fvm_s __fvm_e __fvm_g RESULT=''
    local -a __fvm_z=()
    while IFS= read -r -d '' __fvm_l; do
        if [[ $__fvm_l == 'w '* ]]; then
            # (looked at by `read -t 0`, its end is input too: 0.1 s at once — a wait is mostly over by then —, then every 0.2 s)
            __fvm_w=${__fvm_l#w } __fvm_s='' __fvm_r=$(( ${EPOCHREALTIME//[!0123456789]/} + 100000 ))
            if [ "$__fvm_w" = "$__fvm_p" ]; then __fvm_s=$__fvm_t; fi
            __fvm_e=$(( __fvm_r + 5000000 )) __fvm_g=0
            while ! read -t 0 -u 0; do
                if (( ${EPOCHREALTIME//[!0123456789]/} < __fvm_r )); then continue; fi
                { type -P sleep >/dev/null && sleep 0.2; } 2>/dev/null || __fvm_r=$(( ${EPOCHREALTIME//[!0123456789]/} + 200000 ))
                # (gone a round ago too: one that ended just now is being waited for)
                if read -t 0 -u 0; then break; fi
                if ! fv.fm._jgone "$__fvm_w" "$__fvm_s"; then __fvm_g=0; continue; fi
                __fvm_g=$(( __fvm_g + 1 ))
                if (( __fvm_g > 1 )); then kill -USR1 "${__FV_FM_JR[own]}" 2>/dev/null || :; fi
            done
            continue
        fi
        if [[ $__fvm_l == 'p '* ]]; then __fvm_p=${__fvm_l#p }; kproc.startTime "$__fvm_p" || :; __fvm_t=$RESULT
        elif [[ $__fvm_l == 's '* ]]; then __FV_FM_JR[stage]=${__fvm_l#s } __FV_FM_JR[T]=${__fvm_l#s }; __FV_FM_JR[T]=${__FV_FM_JR[T]%/*}; __FV_FM_JR[T]=${__FV_FM_JR[T]:-/}
        elif [[ $__fvm_l == 'z '* ]]; then __fvm_z+=("${__fvm_l#z }"); fi
    done
    if [[ -n $__fvm_p && $__fvm_p != 0 ]]; then fv.fm._jkill "$__fvm_p" "${__FV_FM_JR[own]}" "$__fvm_t" || :; fi
    for __fvm_l in ${__fvm_z[@]+"${__fvm_z[@]}"}; do fv.fm._jkill "${__fvm_l%% *}" "${__FV_FM_JR[own]}" "${__fvm_l#* }" || :; done
    fv.fm._jrm || :
    exit 0
}

# fv.fm._jgone PID STIME — in the watchdog, during a wait for PID: rc 0 when
# PID has ended. Only a wait whose PID was gone two looks in a row (0.2 s) is
# ended by USR1, never one whose PID runs or ends just now: bash (5.2's
# waitchld) throws away the status it has just reaped when a trapped signal
# came in the same moment, so a USR1 near a tool's end is itself a way to
# lose its status. Gone: no such process, a zombie, or another process by now
# (its start time is not STIME). With no start time to tell by (macOS,
# FreeBSD; the Windows runtimes, where each exec of the pid gives it a new
# one; or gone too soon) one that kill -0 finds may run, or be a zombie that
# bash has not reaped: rc 0 once 5 s are over (the caller's __fvm_e), then
# again after 5 s. USR1 then only makes fv.fm._jwait wait again: it does so
# as long as there is a process PID. So a status that was lost and whose pid
# another process has by now holds the wait until that process ends
fv.fm._jgone() {
    local RESULT=''
    kproc.alive "$1" || return 0
    kproc.startTime "$1" || :
    if [[ -n $2 && -n $RESULT && $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then ! [ "$RESULT" = "$2" ]; return; fi
    if (( ${EPOCHREALTIME//[!0123456789]/} < __fvm_e )); then return 1; fi
    if (( __fvm_g )); then __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 )); fi
}

# fv.fm._jkill PID OWNER [STIME] — the tool PID, its descendants and every
# process with the job's mark (the tree) killed. PID joins it while it runs
# and is the tool's: with STIME given and its start time known
# (kproc.startTime: /proc), that start time is STIME — and only that decides (a
# reused pid, a child of kfm or 1 now, is spared); else its parent unknown,
# OWNER or 1 (L1; fv.video._wdstop's check). On the Windows runtimes, where
# an exec changes the start time, a PID that has another one now is watched
# for the job's mark, 3 s at most. PID gets SIGSTOP and
# the tree is frozen (fv.fm._jfrz, at most 1 s: a process forked while the
# tree was read is in it, and a parent killed first cannot orphan its
# children out of it; the marked ones join it, fv.fm._jsweep); then SIGTERM,
# SIGCONT and up to 0.5 s for all to go; then rounds 0.1 s apart for up to
# 1.5 s more (3.5 s on the Windows runtimes: a loaded one forks and reads
# /proc slowly), each one the tree stopped, frozen again (what a tool that
# ignores SIGTERM forked meanwhile joins it: M1; at most 0.5 s, so the rounds
# go on past a process that never shows stopped) and sent SIGKILL (a signal
# that meets a Cygwin exec under way can be lost; on the Windows runtimes a
# SIGSTOP that meets one leaves the new image stopped for good, deaf to
# every signal: from the second round on, those still alive also get the
# runtime's own `kill -f -KILL` — TerminateProcess, a fork, only then; their
# status reads 0). Once all of it is gone,
# 3 sweeps 0.1 s apart (within the same deadline) for a marked process seen
# late: one found is frozen and killed with its tree, and the sweeps start
# over. Fork-free spins (fv.video._wdstop's way). At a cancel and in the
# watchdog only, never in a poll. rc 1: a process of the tree still runs
# (REPLY their pids, the tree's order: the tool first)
fv.fm._jkill() {
    local __fvm_d __fvm_e __fvm_w __fvm_a __fvm_g=0 __fvm_k=0 __fvm_v RESULT='' IFS=' '
    local -a __fvm_t=() __fvm_z=()
    local -A __fvm_s=() __fvm_x=()
    if kproc.alive "$1"; then
        # (a start time given and known: it alone decides — a pid reused, even
        # by kfm's next tool or an orphan of 1, is spared; else the parent)
        kproc.parent "$1" || :
        __fvm_v=$RESULT
        kproc.startTime "$1" || :
        if { [[ -n ${3-} && -n $RESULT ]] && [ "$RESULT" = "$3" ]; } \
            || { [[ -z ${3-} || -z $RESULT ]] && [[ -z $__fvm_v || $__fvm_v == "$2" || $__fvm_v == 1 ]]; }; then
            __fvm_t=("$1") __fvm_s=(["$1"]=1)
            kill -STOP "$1" 2>/dev/null || :
        fi
    fi
    if (( ! ${#__fvm_t[@]} )) && ! fv.fm._jsweep; then
        # (the Windows runtimes: each exec changes the start time, and a tool
        # killed on its way through `env` has no mark yet: PID is there, not to be
        # told from another process. Looked at until it has the mark or is gone)
        if [[ $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then return 0; fi
        __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 3000000 ))
        # (gone: two looks in a row, 50 ms apart, and no marked one left: under load a
        # process in its exec is missed now and then, FM-N35)
        while (( __fvm_g < 2 )); do
            if kproc.alive "$1"; then
                __fvm_g=0
                if fv.fm._jsweep; then break; fi
            else
                __fvm_g=$(( __fvm_g + 1 )) __fvm_w=$(( ${EPOCHREALTIME//[!0123456789]/} + 50000 ))
                while (( ${EPOCHREALTIME//[!0123456789]/} < __fvm_w )); do :; done
            fi
            if (( ${EPOCHREALTIME//[!0123456789]/} >= __fvm_e )); then return 0; fi
        done
        if (( ! ${#__fvm_t[@]} )) && ! fv.fm._jsweep; then return 0; fi
        __fvm_g=0
    fi
    fv.fm._jfrz "$(( ${EPOCHREALTIME//[!0123456789]/} + 1000000 ))"
    kill -TERM "${__fvm_t[@]}" 2>/dev/null || :
    kill -CONT "${__fvm_t[@]}" 2>/dev/null || :
    __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 500000 ))
    __fvm_w=$(( __fvm_e + 1500000 ))
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_w=$(( __fvm_w + 2000000 )); fi
    while :; do
        __fvm_a=0
        for __fvm_d in "${__fvm_t[@]}"; do if kproc.alive "$__fvm_d"; then __fvm_a=1; break; fi; done
        if (( ! __fvm_a )); then
            if (( __fvm_g >= 3 || ${EPOCHREALTIME//[!0123456789]/} >= __fvm_w )); then return 0; fi
            __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 100000 ))
            while (( ${EPOCHREALTIME//[!0123456789]/} < __fvm_e )); do :; done
            if fv.fm._jsweep; then
                __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 500000 ))
                fv.fm._jfrz "$(( __fvm_e < __fvm_w ? __fvm_e : __fvm_w ))"
                kill -KILL "${__fvm_t[@]}" 2>/dev/null || :
                __fvm_g=0
            else __fvm_g=$(( __fvm_g + 1 )); fi
            continue
        fi
        if (( ${EPOCHREALTIME//[!0123456789]/} >= __fvm_w )); then 
            REPLY=''
            for __fvm_d in "${__fvm_t[@]}"; do if kproc.alive "$__fvm_d"; then REPLY+="${REPLY:+ }$__fvm_d"; fi; done
            return 1
        fi
        if (( ${EPOCHREALTIME//[!0123456789]/} >= __fvm_e )); then
            kill -STOP "${__fvm_t[@]}" 2>/dev/null || :
            __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 500000 ))
            fv.fm._jfrz "$(( __fvm_e < __fvm_w ? __fvm_e : __fvm_w ))"
            kill -KILL "${__fvm_t[@]}" 2>/dev/null || :
            if (( __fvm_k++ )) && [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
                __fvm_z=()
                for __fvm_d in "${__fvm_t[@]}"; do if kproc.alive "$__fvm_d"; then __fvm_z+=("$__fvm_d"); fi; done
                if (( ${#__fvm_z[@]} )); then env kill -f -KILL "${__fvm_z[@]}" >/dev/null 2>&1 || :; fi
            fi
            __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 100000 ))
        fi
    done
}

# fv.fm._jsweep — a sweep for fv.fm._jkill (its arrays: dynamic scope): every
# process not in the tree whose environment holds the job's mark — the
# exact entry `__KFM_JOB=JR[mark]`, which fv.fm._jstart gives each tool and
# all it starts inherit; a mark of kfm's pid, the time and 3 random numbers
# no other process has — joins it, stopped at once (kproc.findEnv -s STOP): an
# orphan (its parent killed before it was seen: 1's child now) or a child that
# showed late (a loaded Windows runtime). Only where /proc/PID/environ is
# readable (Linux, the Windows runtimes; the tree alone elsewhere, and for a
# tool that clears its environment). Fork-free, but for native programs on the
# Windows runtimes: they are read by a child of findEnv's, for that read can
# end the process that reads (FM-N23); the one it ended at is passed over from
# then on (__fvm_x). rc 0: one joined
fv.fm._jsweep() {
    local __fvm_d
    local -a __fvm_c=() __fvm_z=()
    if [[ -z ${__FV_FM_JR[mark]-} || ! -r /proc/$BASHPID/environ ]]; then return 1; fi
    for __fvm_d in /proc/[0123456789]*; do
        __fvm_d=${__fvm_d#/proc/}
        if [[ -n ${__fvm_s[$__fvm_d]-} || $__fvm_d == "$BASHPID" ]]; then continue; fi
        __fvm_c+=("$__fvm_d")
    done
    kproc.findEnv -s STOP "__KFM_JOB=${__FV_FM_JR[mark]}" __fvm_z __fvm_x ${__fvm_c[@]+"${__fvm_c[@]}"} || return 1
    for __fvm_d in "${__fvm_z[@]}"; do __fvm_s[$__fvm_d]=1 __fvm_t+=("$__fvm_d"); done
}

# fv.fm._jfrz DEADLINE — fv.fm._jkill's tree (its arrays: dynamic scope)
# frozen: rounds 30 ms apart, each one reading every process's parent
# (/proc through kproc.parent; without /proc/PID/stat — macOS, FreeBSD —
# one `ps -A -o pid= -o ppid=`, JPS non-empty forces it; ps failing: the
# tree as it is) and stopping (SIGSTOP) the children of the tree's
# processes not in it yet, until two rounds in a row find none and every one
# is stopped (`T` in its stat, where there is one: Cygwin and MSYS2 hold a
# signal back while a fork is under way, and the child shows a little
# after) and then a sweep for the job's mark (fv.fm._jsweep) finds none, or
# DEADLINE (us)
fv.fm._jfrz() {
    local __fvm_q=0 __fvm_n __fvm_e __fvm_d __fvm_v __fvm_y=0 RESULT='' __fvm_re='([0123456789]+)[[:space:]]+([0123456789]+)'
    local -A __fvm_c=()
    local -a __fvm_z=()
    if [[ -z $__FV_FM_JPS && -r /proc/$BASHPID/stat ]]; then __fvm_y=1; fi
    while (( __fvm_q < 2 && ${EPOCHREALTIME//[!0123456789]/} < $1 )); do
        __fvm_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 30000 ))
        while (( ${EPOCHREALTIME//[!0123456789]/} < __fvm_e )); do :; done
        __fvm_c=() __fvm_z=() __fvm_n=0
        if (( __fvm_y )); then
            for __fvm_d in /proc/[0123456789]*; do kproc.parent "${__fvm_d#/proc/}" || :; __fvm_z+=("${__fvm_d#/proc/} $RESULT"); done
        else mapfile -t __fvm_z < <(exec ps -A -o pid= -o ppid= 2>/dev/null); fi
        for __fvm_v in ${__fvm_z[@]+"${__fvm_z[@]}"}; do
            if [[ $__fvm_v =~ $__fvm_re ]]; then __fvm_c[${BASH_REMATCH[2]}]+=" ${BASH_REMATCH[1]}"; fi
        done
        for (( __fvm_e = 0; __fvm_e < ${#__fvm_t[@]}; __fvm_e++ )); do
            for __fvm_d in ${__fvm_c[${__fvm_t[__fvm_e]}]-}; do
                if [[ -z ${__fvm_s[$__fvm_d]-} ]]; then __fvm_s[$__fvm_d]=1 __fvm_n=1 __fvm_t+=("$__fvm_d"); kill -STOP "$__fvm_d" 2>/dev/null || :; fi
            done
            __fvm_v=''
            if (( __fvm_y )); then { IFS= read -r -d '' __fvm_v < "/proc/${__fvm_t[__fvm_e]}/stat"; } 2>/dev/null || :; fi
            __fvm_v=${__fvm_v##*) }
            if [[ -n $__fvm_v && $__fvm_v != [TtZX]* ]]; then __fvm_n=1; fi
        done
        if (( __fvm_n )); then __fvm_q=0; else __fvm_q=$(( __fvm_q + 1 )); fi
        if (( __fvm_q == 2 )) && fv.fm._jsweep; then __fvm_q=0; fi
    done
}

# fv.fm._jwait PID — `wait PID` (S12: never a bare `wait`, which waits for
# every child — fv.video's reader and watchdog, the job's — and does not
# return while the TUI is on); a wait cut short by a trapped signal (rc > 128
# while PID lives, stage 0-4) is repeated. rc PID's status (127: no child of
# this shell; 254: lost). bash (5.1 to 5.3, measured) can lose the status of a
# process substitution that ends in the moment bash notes it (after the fork,
# between two of its lists): it has reaped the pid and kept nothing, nobody
# can tell the status any more, and `wait PID` blocks for ever while any
# other child lives. So the watchdog is told `w PID` first: once PID is gone
# and the wait still not over (0.5 s, then every 0.2 s until told `n`:
# fv.fm._jgone) it sends USR1 (trapped: JWK), which ends such a wait. The pid
# is waited for once more then: bash may hold its status after all; only a
# wait that USR1 ends again says it is lost
fv.fm._jwait() {
    local __fvm_r=0
    fv.fm._jwd "w $1"
    __FV_FM_JWK=0
    wait "$1" || __fvm_r=$?
    while (( __fvm_r > 128 )) && kill -0 "$1" 2>/dev/null; do __fvm_r=0 __FV_FM_JWK=0; wait "$1" || __fvm_r=$?; done
    if (( __fvm_r > 128 && __FV_FM_JWK )); then
        __fvm_r=0 __FV_FM_JWK=0
        wait "$1" || __fvm_r=$?
        if (( __fvm_r > 128 && __FV_FM_JWK )); then __fvm_r=254; fi
    fi
    fv.fm._jwd n
    return "$__fvm_r"
}

# fv.fm._jstart — batch JR[b] started (the form at the top): its words from
# JA by index (not a ${a[@]:o:n} slice: FM-P10), JST[b] = this poll, JR fd /
# pid / tool / q, the watchdog told. The tool looked up first (`type -P`, a
# builtin): one not found is the message `TOOL: command not found` and rc 127
# with nothing forked (env and stdbuf word theirs each their own way, stdbuf
# without the name or with status 2). rc 126: no pipe (nothing started).
# A batch with an output file (JOF[b]: jobAdd -o): its stdout goes
# there (`>|`: a noclobber of the caller's does not refuse kfm's own empty
# file), its stderr still to the pipe; a JOF that is no longer a plain file
# (a link: S4) is the message `TOOL: no output file` and rc 126; one that
# cannot be opened (no write right) is status 126 (the tool not run). A live
# one (JLV[b], fv.fm._jlive) is opened for reading first (JR[sfd]:
# fv.fm._jtail); one that cannot be opened, or is no plain file any more, is
# not used: the output comes through the pipe. A batch
# of jobAdd -c first goes to its folder (fv.fm._jcd; refused: status 125,
# the tool not run), the fd it checks against kept open for it. Its functions
# (jobAdd -P, -p, -q) are called in the order told there. A work
# batch (JQ 3, stage 16: fv.fm._jwork): JR[wk] its function, nothing forked
fv.fm._jstart() {
    local __fvm_b=${__FV_FM_JR[b]} __fvm_k __fvm_o __fvm_f='' __fvm_x __fvm_cd=${__FV_FM_JCD[${__FV_FM_JR[b]}]-} __fvm_ch=${__FV_FM_JCH[${__FV_FM_JR[b]}]-} __fvm_t=''
    local __fvm_ho=${__FV_FM_JHO[${__FV_FM_JR[b]}]-} __fvm_hc=${__FV_FM_JHC[${__FV_FM_JR[b]}]-} __fvm_hf=${__FV_FM_JHF[${__FV_FM_JR[b]}]-}
    local -a __fvm_a=() __fvm_s=()
    __fvm_o=${__FV_FM_JO[__fvm_b]} __fvm_x=${__FV_FM_JOF[__fvm_b]-}
    for (( __fvm_k = __fvm_o; __fvm_k < __fvm_o + __FV_FM_JN[__fvm_b]; __fvm_k++ )); do __fvm_a+=("${__FV_FM_JA[__fvm_k]}"); done
    if [ "$__FV_FM_JSB" = 1 ] && (( ! __FV_FM_JQ[__fvm_b] )); then __fvm_s=(stdbuf -oL); fi
    __FV_FM_JR[tool]=${__fvm_a[0]##*/} __FV_FM_JR[q]=${__FV_FM_JQ[__fvm_b]} __FV_FM_JR[lf]=${__FV_FM_JLF[__fvm_b]-} __FV_FM_JR[buf]='' __FV_FM_JST[__fvm_b]=${__FV_FM_JR[polls]}
    if [ "${__FV_FM_JQ[__fvm_b]}" = 3 ]; then __FV_FM_JR[wk]=${__fvm_a[0]}; return 0; fi
    if ! type -P -- "${__fvm_a[0]}" >/dev/null 2>&1; then fv.fm._jline "${__fvm_a[0]}: command not found"; return 127; fi
    if [[ -n $__fvm_x && -n ${__FV_FM_JLV[__fvm_b]-} ]]; then
        if [[ -f $__fvm_x && ! -L $__fvm_x ]] && { exec {__fvm_t}<"$__fvm_x"; } 2>/dev/null; then __FV_FM_JR[sfd]=$__fvm_t __FV_FM_JR[sbuf]=''
        else __fvm_x='' __fvm_t=''; fi
    fi
    if [[ -n $__fvm_x ]] && { [[ -L $__fvm_x ]] || ! [[ -f $__fvm_x ]]; }; then fv.fm._jline "${__FV_FM_JR[tool]}: no output file"; fv.fm._jtend; return 126; fi
    { exec {__fvm_f}< <(fv.fm._jtell; if [[ -n $__fvm_ho ]]; then { "$__fvm_ho" "$__fvm_b" __fvm_a && (( ${#__fvm_a[@]} )); } </dev/null 2>&1 || exit 125; fi; kproc.closeFds "$__fvm_ch"; exec 2>&1 </dev/null; if [[ -n $__fvm_hc ]]; then { "$__fvm_hc" "$__fvm_b" __fvm_a && (( ${#__fvm_a[@]} )); } || exit 125; fi; if [[ -n $__fvm_cd ]]; then fv.fm._jcd "$__fvm_cd" "$__fvm_ch" __fvm_a || exit 125; fi; if [[ -n $__fvm_hf ]]; then { "$__fvm_hf" "$__fvm_b" __fvm_a "$__fvm_ch" && (( ${#__fvm_a[@]} )); } || exit 125; fi; if [[ -n $__fvm_x ]]; then exec >|"$__fvm_x" || [[ -n $__fvm_t ]] || exit 126; fi; exec env "__KFM_JOB=${__FV_FM_JR[mark]}" LC_ALL=C MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ${__fvm_s[@]+"${__fvm_s[@]}"} "${__fvm_a[@]}"); } 2>/dev/null || __fvm_f=''
    if [[ -z $__fvm_f ]]; then fv.fm._jtend; return 126; fi
    __FV_FM_JR[fd]=$__fvm_f __FV_FM_JR[pid]=$! __FV_FM_JR[rp]='' __FV_FM_JR[act]=${EPOCHREALTIME//[!0123456789]/}
    fv.fm._jwd "p $!"
}

# fv.fm._jcd DIR FD ARGV — in a batch's process (fv.fm._jstart, a batch of
# jobAdd -c), before its tool: cd -P to DIR, which must be the folder the fd
# FD holds (`-ef` FDP/FD: a folder renamed and replaced since, even by a
# link to elsewhere, is refused). The tool's `./NAME` operands are then
# resolved from that working folder: on Linux, macOS and the BSDs that is
# the folder itself, whatever becomes of its path. The Windows runtimes
# resolve a relative path through the working folder's path, so there each
# `./NAME` operand after `--` (in the array ARGV, by name) that is a real
# folder or a regular file is held open (`exec {h}<`) — Windows refuses to
# rename a folder while something inside it is open, so its path stays that
# folder until the tool has removed the last held operand —, and in a batch
# of more than one operand each one that could not be held is taken out of
# ARGV (a line `kfm: cannot hold './NAME' open: not run`: rm, which goes in
# order, would reach it with nothing held; fv.fm.delItems runs such an
# operand in a batch of its own: critic H1). In a batch of jobAdd -k (a
# copy's: cp, mv, ln …, stage 18) every operand is kept as it is and the
# job's staging folder in DIR held instead. That folder named by an operand
# (`./.kfm-job-…/…`) and missing here, on any runtime, nothing is run:
# where the check above knows a path only (JFD 0), this is not the job's
# folder —; then the check is made again
# (fv.fm._jcdgap between the two: a seam). What is left (a known limit, on
# the Windows runtimes): the time between that last check and the unlink of
# a batch's one operand that cannot be held, and of a batch's last held one.
# rc 1: refused (one line on stdout, the batch's message; the tool not run)
fv.fm._jcd() {
    local -n __fvm_ca=$3
    local __fvm_o=0 __fvm_h __fvm_p __fvm_n=0 __fvm_k __fvm_s=${__FV_FM_JR[stage]##*/}
    local -a __fvm_c=()
    if { cd -P -- "$1" && fv.fm._jcdok "$2"; } 2>/dev/null; then
        fv.fm._jcdgap
        if [[ -n $__fvm_s && ! -d ./$__fvm_s ]]; then
            for __fvm_p in "${__fvm_ca[@]}"; do if [[ $__fvm_p == "./$__fvm_s/"* ]]; then printf '%s\n' 'kfm: the staging folder is not there: nothing run'; return 1; fi; done
        fi
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
            for __fvm_p in "${__fvm_ca[@]}"; do if (( __fvm_o )); then __fvm_n=$(( __fvm_n + 1 )); fi; if [ "$__fvm_p" = -- ]; then __fvm_o=1; fi; done
            __fvm_o=0
            if [[ -n $__fvm_s && -d ./$__fvm_s ]]; then { exec {__fvm_h}<"./$__fvm_s"; } 2>/dev/null || :; fi
            for __fvm_p in "${__fvm_ca[@]}"; do
                if [[ -n ${__FV_FM_JCK[${__FV_FM_JR[b]:-0}]-} ]]; then __fvm_c+=("$__fvm_p"); continue; fi
                __fvm_k=0
                if (( __fvm_o )) && [[ $__fvm_p == ./* ]]; then
                    if [[ ! -L $__fvm_p ]] && [[ -d $__fvm_p || -f $__fvm_p ]] && { exec {__fvm_h}<"$__fvm_p"; } 2>/dev/null; then __fvm_k=1; fi
                    if (( ! __fvm_k && __fvm_n > 1 )); then printf '%s\n' "kfm: cannot hold '$__fvm_p' open: not run"; continue; fi
                fi
                if [ "$__fvm_p" = -- ]; then __fvm_o=1; fi
                __fvm_c+=("$__fvm_p")
            done
            if [ "${__fvm_c[${#__fvm_c[@]} - 1]}" = -- ]; then return 1; fi
            __fvm_ca=("${__fvm_c[@]}")
        fi
        if fv.fm._jcdok "$2"; then return 0; fi
    fi
    printf '%s\n' 'kfm: the folder is no longer the one it was asked in: nothing run'
    return 1
}

# fv.fm._jcdok FD — in fv.fm._jcd, after its cd: rc 0 when the working
# folder is the folder fd FD holds: `.` -ef FDP/FD, or where fv.fm._hold kept
# HP[FD], `cd -P .` (the working folder's path resolved again: on the Windows
# runtimes the path string, elsewhere the folder itself) gives HP[FD]
fv.fm._jcdok() {
    if [[ -n ${__FV_FM_HP[$1]+x} ]]; then { builtin cd -P . ; } 2>/dev/null && [ "$PWD" = "${__FV_FM_HP[$1]}" ]; return; fi
    [[ . -ef $__FV_FM_FDP/$1 ]]
}

# fv.fm._jcdgap — nothing: called by fv.fm._jcd between its first check and
# the holds (a seam: a test moves the folder there)
fv.fm._jcdgap() { :; }

# fv.fm._jgo — the next batch (JR[b]) started; none left: st done. One that
# cannot start: its status (fv.fm._jstart's 126 / 127, fv.fm._jdone), the next
fv.fm._jgo() {
    while (( __FV_FM_JR[b] < ${#__FV_FM_JO[@]} )); do
        fv.fm._jstart && return 0
        fv.fm._jdone "$?" || return 0
    done
    __FV_FM_JR[st]=done
}

# fv.fm._jdone R — batch JR[b] ended with status R: JRC, JEN = this poll,
# its weight done, b the next; a tool's batch with a status other than 0
# counts in JR[fail] and with -s stops the job (st stop, rc 1)
fv.fm._jdone() {
    local __fvm_b=${__FV_FM_JR[b]}
    __FV_FM_JRC[__fvm_b]=$1 __FV_FM_JEN[__fvm_b]=${__FV_FM_JR[polls]} __FV_FM_JR[b]=$(( __fvm_b + 1 ))
    __FV_FM_JR[act]=${EPOCHREALTIME//[!0123456789]/}
    __FV_FM_JR[dw]=$(( __FV_FM_JR[dw] + __FV_FM_JW[__fvm_b] ))
    if [ "$1" = 0 ] || (( __FV_FM_JQ[__fvm_b] )); then return 0; fi
    __FV_FM_JR[fail]=$(( __FV_FM_JR[fail] + 1 ))
    if (( __FV_FM_JR[stop] )); then __FV_FM_JR[st]=stop; return 1; fi
}

# fv.fm._jnext — the running batch's pipe at its end and its tool gone: the
# tool waited for by pid (fv.fm._jwait), the rest of its live output file run,
# fv.fm._jdone, then the next batch, IN THIS POLL (fv.fm._jgo: chained)
fv.fm._jnext() {
    local __fvm_r=0
    fv.fm._jwait "${__FV_FM_JR[pid]}" || __fvm_r=$?
    fv.fm._jwd 'p 0'
    __FV_FM_JR[pid]=''
    if [[ -n ${__FV_FM_JR[sfd]} ]]; then fv.fm._jtail 1 0; fv.fm._jtend; fi
    fv.fm._jdone "$__fvm_r" || return 0
    fv.fm._jgo
}

# fv.fm._jreap — the tool's pipe is at its end and its pid still answers:
# without a /proc/PID/stat (macOS, FreeBSD) that may be a zombie bash has not
# reaped (seen on macOS CI, stage 19: the SIGCHLD missed, the box up for
# ever). After 0.5 s, then every 0.5 s, a subshell that ends at once: bash's
# wait for it takes every child that has ended. JR[rp] the time of the next one
fv.fm._jreap() {
    local __fvm_t=${EPOCHREALTIME//[!0123456789]/}
    if [[ -r /proc/${__FV_FM_JR[pid]}/stat ]]; then return 0; fi
    if [[ -n ${__FV_FM_JR[rp]-} ]]; then
        if (( __fvm_t < __FV_FM_JR[rp] )); then return 0; fi
        ( : ) || :
    fi
    __FV_FM_JR[rp]=$(( __fvm_t + 500000 ))
}

# fv.fm._jline LINE — one line of the running batch (the C locale; a CR at
# its end dropped; an empty one ignored): a scan's record (fv.fm._jrec); a
# tool's progress line — ` -> ` in it and not `TOOL: ` first (GNU `'SRC' ->
# 'DST'`, BSD `SRC -> DST`, mv's `renamed …`) — counts (JR[n]) and is the
# current one (JR[cur]); a batch's with a function for them (JR[lf]: jobAdd -l) goes
# to it, and is done when that says 0; any other (a message; every line of an
# inner batch, q 2) is kept in JL, control
# characters `?`, its batch in JLB (at most JLMAX; JR[lost] counts the rest)
fv.fm._jline() {
    local __fvm_l=${1%$'\r'}
    if [[ -z $__fvm_l ]]; then return 0; fi
    if [ "${__FV_FM_JR[q]}" = 1 ]; then fv.fm._jrec "$__fvm_l" && return 0
    elif [[ -n ${__FV_FM_JR[lf]-} ]]; then "${__FV_FM_JR[lf]}" "$__fvm_l" && return 0
    elif [ "${__FV_FM_JR[q]}" = 0 ] && [[ $__fvm_l == *' -> '* && $__fvm_l != "${__FV_FM_JR[tool]}: "* ]]; then
        __FV_FM_JR[n]=$(( __FV_FM_JR[n] + 1 )) __FV_FM_JR[cur]=$__fvm_l
        return 0
    fi
    if (( ${#__FV_FM_JL[@]} < __FV_FM_JLMAX )); then
        __FV_FM_JL+=("${__fvm_l//[[:cntrl:]]/?}") __FV_FM_JLB+=("${__FV_FM_JR[b]}")
    else __FV_FM_JR[lost]=$(( __FV_FM_JR[lost] + 1 )); fi
}

# fv.fm._jlines TEXT — the lines of TEXT (LF between them; an empty one is
# dropped, as fv.fm._jline does), in the C locale, each as fv.fm._jline would
# take it, the common ones here in one loop: a tool's progress lines counted,
# the last one kept (JR[cur]); a scan's records by fv.fm._jrecs. The rest goes
# to fv.fm._jline
fv.fm._jlines() {
    local - __fvm_l __fvm_c='' __fvm_n=0 __fvm_o="${__FV_FM_JR[tool]}: " IFS=$'\n'
    local -a __fvm_a=()
    set -f
    __fvm_a=($1)
    if [ "${__FV_FM_JR[q]}" = 0 ] && [[ -z ${__FV_FM_JR[lf]-} ]]; then
        for __fvm_l in ${__fvm_a[@]+"${__fvm_a[@]}"}; do
            if [[ $__fvm_l == *' -> '* && $__fvm_l != "$__fvm_o"* ]]; then __fvm_n=$(( __fvm_n + 1 )) __fvm_c=$__fvm_l
            else fv.fm._jline "$__fvm_l"; fi
        done
        if (( __fvm_n )); then __FV_FM_JR[n]=$(( __FV_FM_JR[n] + __fvm_n )) __FV_FM_JR[cur]=${__fvm_c%$'\r'}; fi
    elif [ "${__FV_FM_JR[q]}" = 1 ] && [ "${__FV_FM_JR[sm]}" = 1 ]; then fv.fm._jrecs
    else
        for __fvm_l in ${__fvm_a[@]+"${__fvm_a[@]}"}; do fv.fm._jline "$__fvm_l"; done
    fi
}

# fv.fm._jrecs — fv.fm._jlines' lines (its array __fvm_a: dynamic scope) of a
# scan with -printf. A plain record — `D DEV yS` with D not 0, DEV the device
# of the item started last (JR[sd]) and that item one of the batch's — only
# counts (JE, JR[ents], JZ, JR[dirs]: summed here, stored at the next other
# line and at the end); every other line (an item's start, another device, a
# message) goes to fv.fm._jline and fv.fm._jrec, which decide
fv.fm._jrecs() {
    local __fvm_l __fvm_d __fvm_v __fvm_p='' __fvm_k=-1 __fvm_n=0 __fvm_z=0 __fvm_f=0 __fvm_b=${__FV_FM_JR[b]}
    for __fvm_l in ${__fvm_a[@]+"${__fvm_a[@]}"} ''; do
        __fvm_l=${__fvm_l%$'\r'}
        if [[ -n $__fvm_p && $__fvm_l == [123456789]*"$__fvm_p"?* ]]; then
            __fvm_d=${__fvm_l%%"$__fvm_p"*} __fvm_v=${__fvm_l#*"$__fvm_p"}
            if [[ $__fvm_d${__fvm_v:1} != *[!0123456789]* ]]; then
                __fvm_n=$(( __fvm_n + 1 ))
                if [[ $__fvm_v == d* ]]; then __fvm_f=$(( __fvm_f + 1 ))
                elif [[ $__fvm_v == f?* ]]; then __fvm_z=$(( __fvm_z + 10#${__fvm_v:1} )); fi
                continue
            fi
        fi
        if (( __fvm_n )); then
            __FV_FM_JE[__fvm_k]=$(( __FV_FM_JE[__fvm_k] + __fvm_n )) __FV_FM_JZ[__fvm_k]=$(( __FV_FM_JZ[__fvm_k] + __fvm_z ))
            __FV_FM_JR[ents]=$(( __FV_FM_JR[ents] + __fvm_n )) __FV_FM_JR[dirs]=$(( __FV_FM_JR[dirs] + __fvm_f ))
            __fvm_n=0 __fvm_z=0 __fvm_f=0
        fi
        if [[ -n $__fvm_l ]]; then fv.fm._jline "$__fvm_l"; fi
        # (the item the next plain records belong to: only one of this batch's)
        __fvm_p='' __fvm_k=${__FV_FM_JR[sj]}
        if [[ -n ${__FV_FM_JSI[__fvm_b]-} && -n ${__FV_FM_JR[sd]} ]] && [ "${__FV_FM_JR[sb]}" = "$__fvm_b" ] \
            && (( __fvm_k >= __FV_FM_JSI[__fvm_b] && __fvm_k < __FV_FM_JSI[__fvm_b] + __FV_FM_JSN[__fvm_b] )); then
            __fvm_p=" ${__FV_FM_JR[sd]} " __fvm_k=${__FV_FM_JI[__fvm_k]}
        fi
    done
}

# fv.fm._jlate T US — rc 0: US microseconds have gone since T, or T is still
# to come (the clock was set back: what waits for a time must not wait for
# that one)
fv.fm._jlate() {
    local __fvm_d=$(( ${EPOCHREALTIME//[!0123456789]/} - $1 ))
    (( __fvm_d >= $2 || __fvm_d < 0 ))
}

# fv.fm._jtail BLIND T0 — the running batch's live output file (JLV[b], open
# at JR[sfd]): the lines written since the last time run (fv.fm._jlines), 256
# at a time, what follows the last LF kept for the next (JR[sbuf]; past 16 KiB
# run as it is: fv.fm._jread's cut). A file is read in blocks, a pipe a byte
# a system call. mapfile gives the end of the file as an element although no
# LF ends it yet, and reads on: what the tool writes at that moment is the
# next element, so a line can come in two pieces anywhere in the array. The
# elements are therefore joined and cut again at the LFs. rc 1: BLIND 0 and the poll that began at T0 has had its 30
# ms (JR[more] 1), there may be more
fv.fm._jtail() {
    local __fvm_n __fvm_t __fvm_l IFS=''
    local -a __fvm_a=()
    while :; do
        __fvm_a=()
        mapfile -n 256 -u "${__FV_FM_JR[sfd]}" __fvm_a 2>/dev/null || :
        __fvm_n=${#__fvm_a[@]}
        if (( ! __fvm_n )); then return 0; fi
        __FV_FM_JR[act]=${EPOCHREALTIME//[!0123456789]/}
        __fvm_t=${__FV_FM_JR[sbuf]}"${__fvm_a[*]}" __FV_FM_JR[sbuf]=''
        if [[ $__fvm_t != *$'\n' ]]; then
            __fvm_l=''
            if [[ $__fvm_t == *$'\n'* ]]; then __fvm_l=${__fvm_t%$'\n'*} __FV_FM_JR[sbuf]=${__fvm_t:${#__fvm_l}+1}
            else __FV_FM_JR[sbuf]=$__fvm_t; fi
            if (( ${#__FV_FM_JR[sbuf]} > 16384 )); then __FV_FM_JR[sbuf]=''; else __fvm_t=$__fvm_l; fi
        fi
        if [[ -n $__fvm_t ]]; then fv.fm._jlines "$__fvm_t"; fi
        if (( __fvm_n < 256 )); then return 0; fi
        if (( ! $1 )) && fv.fm._jlate "$2" 30000; then __FV_FM_JR[more]=1; return 1; fi
    done
}

# fv.fm._jtend — that file closed, a last line without LF run; its room given
# back (a copy may need it)
fv.fm._jtend() {
    local __fvm_f=${__FV_FM_JR[sfd]} __fvm_l=${__FV_FM_JR[sbuf]} __fvm_x=${__FV_FM_JOF[${__FV_FM_JR[b]}]-}
    if [[ -z $__fvm_f ]]; then return 0; fi
    __FV_FM_JR[sfd]='' __FV_FM_JR[sbuf]=''
    exec {__fvm_f}<&-
    if [[ -n $__fvm_l ]]; then fv.fm._jline "$__fvm_l"; fi
    if [[ -f $__fvm_x && ! -L $__fvm_x ]]; then { : > "$__fvm_x"; } 2>/dev/null || :; fi
}

# fv.fm._jlive B — batch B's stdout (a scan's records, cp's -v lines) through
# a live output file of the job's (fv.fm._jsink), read while it grows
# (fv.fm._jtail). No staging folder (a delete's job), or no file made: the
# pipe, as any batch's
fv.fm._jlive() {
    if fv.fm._jsink; then __FV_FM_JOF[$1]=$REPLY __FV_FM_JLV[$1]=1; fi
}

# fv.fm._jread BLIND — a poll of the running batch, in the C locale: the
# whole lines in JR[buf] run (fv.fm._jlines), then a read (`-d '' -n 4096`,
# see the top) into buf; BLIND 0 (the UI): only while `read -t 0` finds
# something (the end of the pipe counts), 0.01 s each, for at most ~30 ms
# (the budget: JR[more] 1, the next event read does not wait); BLIND 1
# (headless, the end of the keys): reads of 0.25 s. A read that times out
# ends the poll (its lines run first) — in a UI poll only one that got
# nothing: the Windows runtimes read a pipe a byte a syscall, ~150 bytes in
# 0.01 s, so a slice there mostly times out with bytes. The end of the pipe: the last line
# without LF run, the pipe closed (JR[fd] ''); while the tool still runs
# (kproc.alive; kproc.isChild, not known: it is) a UI poll ends there and the
# next ones look again (L2); once it is gone (headless: at once) fv.fm._jnext (wait by
# pid, the next batch started) and the reading goes on in THIS poll. A line
# past 16 KiB with no LF is run as it is (cut). A work batch (JQ 3): its
# function called (each call a bounded part) until it is done (rc 1: the
# batch done, the next started) or the poll's budget is spent (30 ms; 0.1 s
# BLIND). JR[polls] counts the polls
fv.fm._jread() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_l __fvm_r __fvm_e=0 __fvm_t=0.01 __fvm_0=${EPOCHREALTIME//[!0123456789]/} __fvm_s=0
    if (( $1 )); then __fvm_t=0.25; fi
    __FV_FM_JR[polls]=$(( __FV_FM_JR[polls] + 1 )) __FV_FM_JR[more]=0
    while [ "${__FV_FM_JR[st]}" = run ]; do
        if [[ -n ${__FV_FM_JR[wk]} ]]; then
            __fvm_r=0 __FV_FM_JR[iw]=1
            "${__FV_FM_JR[wk]}" || __fvm_r=$?
            __FV_FM_JR[iw]=''
            if (( ! __fvm_r )); then
                if fv.fm._jlate "$__fvm_0" "$(( $1 ? 100000 : 30000 ))"; then
                    if (( ! $1 )); then __FV_FM_JR[more]=1; fi
                    return 0
                fi
                continue
            fi
            __FV_FM_JR[wk]=''
            fv.fm._jdone "$(( __fvm_r == 1 ? 0 : __fvm_r ))" || return 0
            fv.fm._jgo
            continue
        fi
        if [[ -n ${__FV_FM_JR[sfd]} ]]; then fv.fm._jtail "$1" "$__fvm_0" || return 0; fi
        if [[ ${__FV_FM_JR[buf]} == *$'\n'* ]]; then
            __fvm_l=${__FV_FM_JR[buf]%$'\n'*}
            __FV_FM_JR[buf]=${__FV_FM_JR[buf]:${#__fvm_l}+1}
            fv.fm._jlines "$__fvm_l"
        fi
        if (( __fvm_e == 2 )); then return 0; fi
        if (( __fvm_e == 1 || ${#__FV_FM_JR[buf]} > 16384 )); then fv.fm._jline "${__FV_FM_JR[buf]}"; __FV_FM_JR[buf]=''; fi
        if (( __fvm_e == 1 )); then
            __fvm_e=0 __fvm_l=${__FV_FM_JR[fd]} __FV_FM_JR[fd]=''
            exec {__fvm_l}<&-
        fi
        if [[ -z ${__FV_FM_JR[fd]} ]]; then
            if (( ! $1 )) && kproc.alive "${__FV_FM_JR[pid]}" && { kproc.isChild "${__FV_FM_JR[pid]}" || (( $? == 3 )); }; then
                fv.fm._jreap
                if kproc.alive "${__FV_FM_JR[pid]}"; then return 0; fi
            fi
            if (( ! $1 )) && [[ -n ${__FV_FM_JR[sfd]} ]]; then fv.fm._jtail 0 "$__fvm_0" || return 0; fi
            fv.fm._jnext
            continue
        fi
        if (( ! $1 )); then
            # (one slice at least: a shell held up before it would take nothing, FM-N34)
            if (( __fvm_s )) && fv.fm._jlate "$__fvm_0" 30000; then __FV_FM_JR[more]=1; return 0; fi
            __fvm_s=1
            read -t 0 -u "${__FV_FM_JR[fd]}" 2>/dev/null || return 0
        fi
        __fvm_l='' __fvm_r=0
        if [[ ${LC_ALL[@]@a} == *r* ]]; then
            IFS= read -r -t "$__fvm_t" -d '' -n 4096 -u "${__FV_FM_JR[fd]}" __fvm_l 2>/dev/null || __fvm_r=$?
        else
            LC_ALL=C IFS= read -r -t "$__fvm_t" -d '' -n 4096 -u "${__FV_FM_JR[fd]}" __fvm_l 2>/dev/null || __fvm_r=$?
        fi
        if [[ -n $__fvm_l ]]; then __FV_FM_JR[buf]+=$__fvm_l __FV_FM_JR[act]=${EPOCHREALTIME//[!0123456789]/}; fi
        if (( __fvm_r > 128 )) && { (( $1 )) || [[ -z $__fvm_l ]]; }; then __fvm_e=2; elif (( __fvm_r && __fvm_r <= 128 )); then __fvm_e=1; fi
    done
}

# fv.fm._jrun — the batches not run yet (from JR[b]) of a job that is new,
# done or stopped: the first started; if the job runs then, the function of
# fv.fm._jonwait is called, once, whatever it returns; then, as without one, the job is
# polled here (fv.fm._jread 1) while it runs. rc 0 every batch ran (REPLY = the failed ones,
# JR[fail]: their statuses in JRC, the messages in JL); 1 cancelled (fv.fm._jcancel:
# the tool killed, the staging folder removed; also returned again for a cancelled
# job); 2 stopped by a failing batch (-s); 3 no open job or one running
fv.fm._jrun() {
    if [ "${__FV_FM_JR[st]:-idle}" = cancel ]; then return 1; fi
    fv.fm._jopen || return 3
    REPLY=${__FV_FM_JR[fail]}
    if (( __FV_FM_JR[b] >= ${#__FV_FM_JO[@]} )); then return 0; fi
    if [[ -z $__FV_FM_JSB ]]; then if [[ $OSTYPE != darwin* ]] && type -P stdbuf >/dev/null; then __FV_FM_JSB=1; else __FV_FM_JSB=0; fi; fi
    fv.fm._jwdon
    __FV_FM_JR[st]=run __FV_FM_JR[more]=1
    fv.fm._jgo
    if fv.fm._jrunning && [[ -n ${__FV_FM_JR[ow]} ]]; then "${__FV_FM_JR[ow]}" || :; fi
    while fv.fm._jrunning; do fv.fm._jread 1; done
    REPLY=${__FV_FM_JR[fail]}
    case ${__FV_FM_JR[st]} in done) return 0 ;; cancel) return 1 ;; *) return 2 ;; esac
}

# fv.fm._jcancel — the running job cancelled (S5, S9): the tool's tree
# killed (fv.fm._jkill), its pipe closed, the tool waited for by pid (its
# status in JRC: 143, 137), the staging folder removed (fv.fm._jrm); st
# cancel. A tool still running after the kill (a D-state one): not waited
# for (L2), JRC '', its pid in JR[stuck]; any other process of the tree
# still alive (fv.fm._jkill's REPLY) joins JR[stuck] and is told to the
# watchdog (`z PID STIME`); with any, the staging folder and those left to
# the watchdog (fv.fm._jend says `stuck`). A work batch: nothing to kill.
# After fv.fm._jkeep 1 (a copy's finish, stage 18) the staging folder is kept
# for fv.fm._jend: what is still in it says what was not placed
fv.fm._jcancel() {
    local __fvm_p=${__FV_FM_JR[pid]} __fvm_f=${__FV_FM_JR[fd]} __fvm_r='' __fvm_k='' __fvm_s='' __fvm_d RESULT='' IFS=' '
    __FV_FM_JR[wk]=''
    if [[ -n $__fvm_p ]]; then
        if [[ -n ${__FV_FM_JR[sfd]} ]]; then __fvm_d=${__FV_FM_JR[sfd]} __FV_FM_JR[sfd]='' __FV_FM_JR[sbuf]=''; exec {__fvm_d}<&-; fi
        REPLY=''
        fv.fm._jkill "$__fvm_p" "$BASHPID" || __fvm_k=$REPLY
        if [[ -n $__fvm_f ]]; then exec {__fvm_f}<&-; fi
        if kproc.alive "$__fvm_p" && { kproc.isChild "$__fvm_p" || (( $? == 3 )); }; then __fvm_s=$__fvm_p
        else
            __fvm_r=0
            fv.fm._jwait "$__fvm_p" || __fvm_r=$?
            fv.fm._jwd 'p 0'
        fi
        # (the rest of the tree still alive: stuck too, each told to the watchdog)
        for __fvm_d in $__fvm_k; do
            if [ "$__fvm_d" = "$__fvm_p" ] || ! kproc.alive "$__fvm_d"; then continue; fi
            __fvm_s+="${__fvm_s:+ }$__fvm_d"
            kproc.startTime "$__fvm_d" || :
            fv.fm._jwd "z $__fvm_d $RESULT"
        done
        __FV_FM_JR[stuck]=$__fvm_s
        __FV_FM_JR[pid]='' __FV_FM_JR[fd]=''
        fv.fm._jdone "$__fvm_r" || :
    fi
    __FV_FM_JR[st]=cancel
    if [[ -z ${__FV_FM_JR[stuck]} ]] && ! [ "${__FV_FM_JR[keep]-}" = 1 ]; then fv.fm._jrm || :; fi
}

# fv.fm._jend — see above (a job still running is cancelled first; a
# failed removal tells the watchdog to leave the folder)
fv.fm._jend() {
    local __fvm_r=0 __fvm_y=''
    if [ "${__FV_FM_JR[st]:-idle}" = idle ]; then return 0; fi
    if [ "${__FV_FM_JR[st]}" = run ]; then fv.fm._jcancel; fi
    if [[ -n ${__FV_FM_JR[stuck]} ]]; then __fvm_r=1 __fvm_y=stuck
    elif ! fv.fm._jrm; then __fvm_r=1 __fvm_y=$REPLY; fv.fm._jwd 's '; fi
    fv.fm._jwdoff
    __FV_FM_JR[st]=idle __FV_FM_JR[stage]=''
    REPLY=$__fvm_y
    return "$__fvm_r"
}

# ---- kfm's jobs: the runner with a box, a jail and long names ------------------------------
# What kfm adds to the job runner above, by its calls alone: the names its engines
# use (fv.fm.jobNew, jobStage, jobRun, jobEnd), the box that shows a job
# (TFmProgress) and the polls. With an application live those come from TFmApp.Idle
# and, after an event when one is due (a held key, D40), from TFmApp.GetEvent,
# behind the modal TFmProgress (fv.fm._jdlg: one box a job, executed again by each
# jobRun, drawn at most 10 times a second); without one (headless: the tests' path)
# from fv.fm._jonw itself.

# fv.fm.jobNew [-s] TITLE — a job of kfm's (fv.fm._jnew: rc 1 one is open, nothing
# changed), TITLE its box's title. Emptied with it: the box, what kfm notes of a batch by its number, the
# index of the job's messages (fv.fm._eidx)
fv.fm.jobNew() {
    if [ "${1-}" = -s ]; then shift; fv.fm._jnew -s; else fv.fm._jnew; fi || return 1
    fv.fm._jonwait fv.fm._jonw
    fv.fm._jonremove fv.fm._jonrm
    __FV_FM_JB=([title]=${1-} [dlg]='' [late]=0 [say]='' [lines]=0 [pcur]='' [last]=0 [drawn]=0 [epolls]=0)
    __FV_FM_BTX=() __FV_FM_BTF=() __FV_FM_BLF=() __FV_FM_BSH=() __FV_FM_BSF=() __FV_FM_EX=() __FV_FM_EXN=0 __FV_FM_EXL=''
}

# fv.fm.jobStage T — the staging folder in T (fv.fm._jstage), where the jail allows it:
# rc 1, REPLY: busy, notdir, then fv.fm._jailD's word (S8 for T, once per job: FM-N2), mkdir
fv.fm.jobStage() {
    fv.fm._jget stage
    if [[ -n $REPLY ]] || ! fv.fm._jbusy || fv.fm._jrunning || fv.fm._jcut; then REPLY=busy; return 1; fi
    if ! [[ -d ${1-} ]]; then REPLY=notdir; return 1; fi
    REPLY=busy
    fv.fm._jailD "$1" || return 1
    fv.fm._jstage "$1"
}

# fv.fm.jobRun — the batches not run yet (fv.fm._jrun: rc, REPLY); fv.fm._jonw drives
# the polls
fv.fm.jobRun() { fv.fm._jrun; }

# fv.fm.jobEnd — the job closed (fv.fm._jend: rc, REPLY): a job that runs cancelled
# first, then its box deleted, then the staging folder
fv.fm.jobEnd() {
    fv.fm._jbusy || return 0
    if fv.fm._jrunning; then fv.fm._jcancel; fi
    fv.fm._jbox0
    fv.fm._jend
}

# fv.fm._jbsay TEXT — the item row of the job's box, for a tool's batch without a text of
# its own (BTX): TEXT, until a progress line comes that is newer than this
# call. REPLY and RESULT kept
fv.fm._jbsay() {
    local REPLY
    fv.fm._jget lines
    __FV_FM_JB[say]=$1 __FV_FM_JB[pcur]='' __FV_FM_JB[lines]=$REPLY
}
# fv.fm._jblate US — the job's box comes only when it runs for longer than US (fv.fm._jquiet)
fv.fm._jblate() { __FV_FM_JB[late]=$1; }

# fv.fm._jonw — the polls of a run (fv.fm._jonwait): with an application live behind
# TFmProgress (fv.fm._jdlg), a job with JB[late] first without it (fv.fm._jquiet);
# else here (fv.fm._jread 1, JTICK after each poll)
fv.fm._jonw() {
    __FV_FM_JB[last]=0
    if [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} && -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        if (( ${__FV_FM_JB[late]:-0} )); then fv.fm._jquiet "${__FV_FM_JB[late]}"; fi
        if fv.fm._jrunning; then fv.fm._jdlg; fi
        return 0
    fi
    while fv.fm._jrunning; do
        fv.fm._jread 1
        if [[ -n $__FV_FM_JTICK ]]; then "$__FV_FM_JTICK" || :; fi
    done
}

# fv.fm._jonrm PATH — what is left of a staging folder (fv.fm._jonremove; here and in the
# watchdog): names in it that are longer than the runtime's, by Windows' rd
fv.fm._jonrm() {
    local -a __fvml_c=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && fv.fm._lgCmd __fvml_c rd "$1"; then fv.fm._jtool /dev/null "${__fvml_c[@]}" || :; fi
}

# fv.fm._jquiet US — the running job polled without its box for at most US
# (JB[late]; a count, "counting" below: a short one must not flash a box).
# The waits are reads of a key: the first event ends them — it goes back to
# fv.drivers' slot, for the panel when the job ends in time; the box would
# swallow it (Space, Down, Space typed fast), so with a key waiting it comes
# only after 4 times US — and an Esc or Ctrl+C brings the box at once (which cancels on it)
fv.fm._jquiet() {
    local __fvm_0=${EPOCHREALTIME//[!0123456789]/} __fvm_k=0 __fvm_z
    printf -v __fvm_z '0.%06d' "$(( __FV_FM_JTF < 20000 ? 20000 : __FV_FM_JTF ))"
    while fv.fm._jrunning && ! fv.fm._jlate "$__fvm_0" "$(( $1 * (__fvm_k ? 4 : 1) ))"; do
        fv.fm._jread 0
        if (( __fvm_k )) || ! fv.fm._jrunning; then continue; fi
        fv.app._progGetEvent "$FV_APP" "$__fvm_z" || return 0
        # (put back, it does not come to fv.fm._press again: here)
        if [ "$FV_EV_WHAT" = evMouseDown ]; then fv.fm._press; fi
        if [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then continue; fi
        fv.drivers.putEvent
        if [ "$FV_EV_WHAT" = evKeyDown ] && [[ $FV_EV_KEY == kbEsc || $FV_EV_KEY == kbCtrlC ]]; then return 0; fi
        __fvm_k=1
    done
}

# fv.fm._jdlg — the TUI run: TFmProgress over the middle of the desktop (64
# wide, 9 high: fv.fm._msg's frame; the title, the current item, `n of N`,
# the bar, [Cancel] — not the default button: Enter does nothing, L5),
# inserted on the desktop (it shows while a run goes on without keys) and
# executed: the polls come from TFmApp.Idle / GetEvent, the job's end closes
# it (cmOK). Closed with the job running: by Esc, Ctrl+C, [Cancel] (a click,
# Alt+C) — the job cancelled (fv.fm._jcancel); by the end of the key input
# (headless) — the job runs on to its end without keys (fv.fm._jread 1,
# each change shown: fv.dlg's gauge's rule), as it does when the dialog
# cannot be made. One dialog a job: it stays on the desktop (not modal, no
# event is read) when the batches are done, the job's next fv.fm.jobRun
# executes it again, with the rows of the new phase; fv.fm._jbox0 deletes it.
# One that does not fit the screen any more, or is narrower than a new one
# (fv.fm._jfit: a resize), is replaced by a new one: before it is executed,
# and in the middle of a run (fv.fm._jtick ends it with JB[redo] 1). Wider
# than the screen it would be under the cover, where Esc does not reach it
fv.fm._jdlg() {
    local __fvm_w __fvm_x __fvm_y __fvm_d __fvm_i __fvm_sw __fvm_sh
    while :; do
        __fvm_d='' __FV_FM_JB[redo]=''
        if ! fv.fm._jfit; then fv.fm._jbox0; fi
        if [[ -n ${__FV_FM_JB[dlg]} && -n ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then
            __fvm_d=${__FV_FM_JB[dlg]}
            fv.fm._jshow
            fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
        elif fv.views._newReserved "$FV_DESKTOP" fmjob TFmProgress "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 9 ))" "${__FV_FM_JB[title]-}"; then
            __fvm_d=$RESULT
            for __fvm_i in 0 1 2; do
                fv.views._newReserved "$__fvm_d" "t$__fvm_i" TStaticText 2 "$(( __fvm_i + 2 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_i + 3 ))" '' || :
                fv.views.insert "$__fvm_d" "$RESULT" || :
                __FV_FM_JB[t$__fvm_i]=$RESULT __FV_FM_JB[s$__fvm_i]=''
            done
            __fvm_x=$(( (__fvm_w - 12) / 2 ))
            fv.views._newReserved "$__fvm_d" cancel TButton "$__fvm_x" 6 "$(( __fvm_x + 12 ))" 8 '~C~ancel' cmCancel "$FV_BF_NORMAL" || :
            fv.views.insert "$__fvm_d" "$RESULT" || :
            __FV_FM_JB[dlg]=$__fvm_d __FV_FM_JB[pcur]=''
            fv.fm._jshow
            fv.views.insert "$FV_DESKTOP" "$__fvm_d" || :
            fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
        fi
        if [[ -z $__fvm_d || -z ${__FV_FM_JB[redo]} ]] || (( __FV_VW_EOF )) || ! fv.fm._jrunning; then break; fi
    done
    if fv.fm._jrunning && { [[ -z $__fvm_d ]] || (( __FV_VW_EOF )); }; then
        while fv.fm._jrunning; do fv.fm._jread 1; fv.fm._jshow; fv.views._showNow; done
    elif fv.fm._jrunning; then fv.fm._jcancel; fi
    fv.fm._jget state
    if ! [ "$REPLY" = done ]; then fv.fm._jbox0; fi
}

# fv.fm._jfit — the caller's __fvm_w / __fvm_x / __fvm_y = the width and place
# of a new dialog of the job's on this screen; rc 1: there is one, not that
# wide or partly off the screen
fv.fm._jfit() {
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw )) __fvm_y=$(( (__fvm_sh - 9) / 2 ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    if [[ -z ${__FV_FM_JB[dlg]-} || -z ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then return 0; fi
    local -n __fvm_dd=${__FV_FM_JB[dlg]}_data
    local __fvm_bx=${__fvm_dd[OriginX]:-0} __fvm_by=${__fvm_dd[OriginY]:-0}
    (( ${__fvm_dd[SizeX]:-0} == __fvm_w && __fvm_bx >= 0 && __fvm_by >= 0 && __fvm_bx + __fvm_w <= __fvm_sw && (__fvm_by + 9 <= __fvm_sh || ! __fvm_by) ))
}

# fv.fm._jbox0 — the job's dialog deleted, when there is one: before a
# question of the job's own (it stands alone on the panels), at a cancel, a
# stop and the job's end; the next fv.fm._jdlg makes a new one
fv.fm._jbox0() {
    local __fvm_d=${__FV_FM_JB[dlg]-} __fvm_r=${RESULT-}
    if [[ -z $__fvm_d ]]; then return 0; fi
    __FV_FM_JB[dlg]=''
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    RESULT=$__fvm_r
}

# fv.fm._jshow — the dialog's rows from the job (fv.fm._jstate), each drawn only when its
# text changed (fv.fm._jset). A scan's batch: `Scanning…`, `E entries` (the
# count so far), the bar by the items reached. A tool's: the current item —
# fv.fm._jsrc of the last progress line cut from the left to the row
# (fv.fm._lcut: the name's end shows), `…` when it gives none — before any
# progress line, or any since fv.fm._jbsay, BTX[b], the running batch's own text (stage 18: a cp without
# -v), else JB[say], when set (stage 17: `Deleting…`, rm has no -v);
# `n of N`; a manifest's (stage 16), a work batch's: `Verifying…`, `n of N`; a
# count's: `Counting…`, `E entries`, no bar; the
# bar (fv.dlg's TDlgGauge's look; ASCII mode # and :)
fv.fm._jshow() {
    local __fvm_d=${__FV_FM_JB[dlg]-} __fvm_n __fvm_m __fvm_w __fvm_t __fvm_f __fvm_p=0
    local __fvm_a='█' __fvm_e='░'
    local -A __fvm_st=()
    if [[ -z $__fvm_d || -z ${__FV_VW_LIVE[$__fvm_d]-} ]]; then return 0; fi
    local -n __fvm_dd=${__fvm_d}_data
    __fvm_w=$(( ${__fvm_dd[SizeX]:-4} - 4 ))
    fv.fm._jstate __fvm_st
    __fvm_n=${__fvm_st[n]} __fvm_m=${__fvm_st[of]}
    if [ "${__fvm_st[kind]}" = scan ]; then
        fv.fm._jset 0 "Scanning$__FV_FM_DOTS"
        fv.fm._jset 1 "${__fvm_st[ents]} entries"
    elif [ "${__fvm_st[kind]}" = inner ] || [ "${__fvm_st[kind]}" = work ]; then
        fv.fm._jset 0 "Verifying$__FV_FM_DOTS"
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
    elif [ "${__fvm_st[kind]}" = own ]; then
        # (a count: nobody knows the end, so no bar)
        fv.fm._jset 0 "Counting$__FV_FM_DOTS"
        fv.fm._jset 1 "$__FV_FM_SZN entries"
        return 0
    else
        # (a progress line from before fv.fm._jbsay shows nothing)
        if (( __fvm_st[lines] == ${__FV_FM_JB[lines]:-0} )); then __fvm_st[cur]=''; fi
        __fvm_t=${__FV_FM_BTX[__fvm_st[b]]-${__FV_FM_JB[say]-}}
        if [[ -z ${__fvm_st[cur]} && -n $__fvm_t ]]; then fv.fm._jset 0 "$__fvm_t"
        elif ! [ "${__fvm_st[cur]}" = "${__FV_FM_JB[pcur]-}" ]; then
            __FV_FM_JB[pcur]=${__fvm_st[cur]} __fvm_t=$__FV_FM_ELL
            if fv.fm._jsrc "${__fvm_st[cur]}"; then fv.fm._lcut "$REPLY" "$__fvm_w"; __fvm_t=$REPLY; fi
            fv.fm._jset 0 "$__fvm_t"
        fi
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
    fi
    if (( FV_VIDEO_ASCII )); then __fvm_a='#' __fvm_e=':'; fi
    __fvm_w=$(( __fvm_w - 5 ))
    if (( __fvm_w < 0 )); then __fvm_w=0; fi
    if (( __fvm_m > 0 )); then __fvm_p=$(( 100 * __fvm_n / __fvm_m )); fi
    __fvm_f=$(( __fvm_w * __fvm_p / 100 ))
    printf -v __fvm_t '%*s' "$__fvm_f" ''
    printf -v __fvm_m '%*s' "$(( __fvm_w - __fvm_f ))" ''
    printf -v __fvm_f ' %3d%%' "$__fvm_p"
    fv.fm._jset 2 "${__fvm_t// /$__fvm_a}${__fvm_m// /$__fvm_e}$__fvm_f"
}

# fv.fm._jset K TEXT — the dialog's row K (its TStaticText JB[tK]) shows
# TEXT; drawn only when TEXT is not what it shows (JB[sK])
fv.fm._jset() {
    local __fvm_v=${__FV_FM_JB[t$1]-}
    if [ "${__FV_FM_JB[s$1]-}" = "$2" ] || [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    __FV_FM_JB[s$1]=$2
    printf -v "${__fvm_v}_data[Text]" '%s' "$2"
    fv.views.drawView "$__fvm_v" || :
}

# fv.fm._jsrc LINE — REPLY = the item a progress line names, for the dialog
# only (§6.3: nothing decides by it), crude and bounded (M3): in the C
# locale, of LINE's last 256 bytes the text after the last ` -> ` there
# (the destination, or its end), its quotes (`$'`, `'`, `"`) dropped, its
# last component; there \NNN (octal) is the byte, another \X `?`. rc 1: no
# ` -> ` in LINE, or nothing left (`…`)
fv.fm._jsrc() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_s=$1 __fvm_c
    [[ $__fvm_s == *' -> '* ]] || return 1
    if (( ${#__fvm_s} > 256 )); then __fvm_s=${__fvm_s:${#__fvm_s}-256}; fi
    __fvm_s=${__fvm_s##* -> } __fvm_s=${__fvm_s//\$\'/} __fvm_s=${__fvm_s//[\'\"]/}
    __fvm_s=${__fvm_s%/} __fvm_s=${__fvm_s##*/}
    while [[ $__fvm_s =~ \\([01234567]{3}) ]]; do
        printf -v __fvm_c "\\${BASH_REMATCH[1]}"
        __fvm_s=${__fvm_s/"${BASH_REMATCH[0]}"/"$__fvm_c"}
    done
    REPLY=${__fvm_s//\\?/?}
    [[ -n $REPLY ]]
}

# TFmApp.Idle — TProgram's when something may have changed (the first idle
# tick after an event or a resize, a changed command set, a running job: the
# status line's Update walks the view chain and kfm has no help context),
# then a running job's poll (fv.fm._jtick) while its dialog runs, or with no
# job the details a quick listing still lacks (fv.fm._lzTick)
fv.fm._appIdle() {
    if (( ! __FV_FM_IDL || FV_COMMANDSETCHANGED )) || fv.fm._jrunning; then fv.app._progIdle "$1" || :; fi
    if fv.fm._jrunning; then
        if [[ -n ${__FV_FM_JB[dlg]-} ]]; then fv.fm._jtick; fi
    elif [[ ${__FV_FM_LZ[*]} == *1* ]] && (( ! __FV_FM_COVER )); then fv.fm._lzTick
    else __FV_FM_LZP=0; fi
    return 0
}
# TFmApp.GetEvent [TIMEOUT] (func) — TProgram's (in the menu and the key list
# a key may be changed: fv.fm._kmap); while a job's dialog runs
# (fv.dlg's gauge's way, D40: the application's GetEvent, no swap of the
# event source): when the last poll stopped on its budget (fv.fm._jsilent '') the
# read does not wait; else it waits a quarter of the time the job has been
# silent (its last output, start or end of a batch), JTF at least
# (5 ms; on bash 5.1 always the usual wait: its `read -t` can miss an alarm
# that comes before it blocks, and then waits for a key),
# from 0.2 s on the usual FV_IDLE_TIMEOUT: a batch that ends soon does not
# leave the job idle, a long one is not polled all the time; after an event a poll when the last is 0.1 s old or
# more (a held key keeps the job moving; JB[epolls] counts them), the
# event's FV_EV_*, RESULT and REPLY kept.
# Quiet (no job running): after TQN reads in a row without an event a read
# with no TIMEOUT of the caller's waits TQ instead of fv.drivers' 0.05 s; an
# event or a resize brings the short wait back. A key and a signal end a read
# at once; a resize only sets a flag, so it is seen up to TQ later. A set
# FV_IDLE_TIMEOUT stays the wait
# A Ctrl+C read while a box is open is an Esc (§7.3, Q14), so every box closes on
# it as on Esc; not counted in NCC (the handlers of kfm's own boxes take a Ctrl+C
# too: one that did not come through here). A mouse press goes through
# fv.fm._press, but not one a view has put back (it has been there)
fv.fm._appGetEvent() {
    local __fvm_n=${#__FV_DR_PEND[@]} __fvm_t=''
    if [[ -n $__FV_FM_PRW ]]; then __fvm_t=${EPOCHREALTIME//[!0123456789]/}; fi
    if (( __FV_FM_COVER )); then fv.fm._covGet "$@"; else fv.fm._appRead "$@"; fi || return
    if [[ -n $__fvm_t ]]; then
        __fvm_t=$(( ${EPOCHREALTIME//[!0123456789]/} - __fvm_t ))
        __FV_FM_PRW=$(( __FV_FM_PRW + (__fvm_t > 0 ? __fvm_t : 0) ))
        if (( __FV_FM_PRW > __FV_DR_DD )); then __FV_FM_PRW=''; fi
    fi
    if [ "$FV_EV_WHAT" = evMouseDown ] && (( ! __fvm_n )); then fv.fm._press; fi
    if [ "$FV_EV_KEY" = kbCtrlC ] && [ "$FV_EV_WHAT" = evKeyDown ] && fv.fm._modal; then FV_EV_KEY=kbEsc FV_EV_CHAR='' FV_EV_BASE=''; fi
    return 0
}
# fv.fm._press — a mouse press just read: the second and third press of a double
# or triple click whose first one came to another window (a box or a menu it has
# closed or opened) is dropped, or a double click on a box's Ok would run the
# program under it. The second press is one fv.drivers calls double or triple,
# or one on the same cell for which kfm has waited no longer than the double
# click's time: presses that came while kfm was busy (a long folder) are read
# late, and fv.drivers counts that time. The window is the modal view that runs
# now, else the application; its data get a mark (FmPr), as the next box may have
# the name of the last one
fv.fm._press() {
    local __fvm_v=${__FV_VW_TOPVIEW:-$__FV_FM_APP} __fvm_c="$FV_EV_MOUSE_X $FV_EV_MOUSE_Y $FV_EV_MOUSE_BUTTONS"
    [[ -n $__fvm_v ]] || return 0
    local -n __fvm_d=${__fvm_v}_data
    if { (( FV_EV_MOUSE_DOUBLE || FV_EV_MOUSE_TRIPLE )) || { [[ -n $__FV_FM_PRW ]] && [ "$__fvm_c" = "$__FV_FM_PRC" ]; }; } \
        && [[ -n $__FV_FM_PRV ]] && ! { [ "$__fvm_v" = "$__FV_FM_PRV" ] && [[ -n ${__fvm_d[FmPr]-} ]]; }; then
        fv.drivers.clearEvent
        RESULT=evNothing
    else __FV_FM_PRV=$__fvm_v __FV_FM_PRC=$__fvm_c __fvm_d[FmPr]=1; fi
    __FV_FM_PRW=0
}
# fv.fm._modal — rc 0 while a box is open (a modal view on the desktop)
fv.fm._modal() {
    local -n __fvm_dl=${FV_DESKTOP}_views
    local __fvm_v
    for __fvm_v in ${__fvm_dl[@]+"${__fvm_dl[@]}"}; do
        local -n __fvm_vd=${__fvm_v}_data
        if (( ${__fvm_vd[State]:-0} & FV_SF_MODAL )); then return 0; fi
    done
    return 1
}
fv.fm._appRead() {
    if ! fv.fm._jrunning || [[ -z ${__FV_FM_JB[dlg]-} ]]; then
        local __fvm_rz=${__FV_VW_RESIZES:-0}
        if (( $# == 1 && __FV_FM_LZP )); then set -- "$1" 0
        elif (( $# == 1 && __FV_FM_IDL >= __FV_FM_TQN && ! FV_VIDEO_RESIZED )) && ! fv.fm._jrunning \
            && [[ -z ${FV_IDLE_TIMEOUT-} ]]; then set -- "$1" "$__FV_FM_TQ"; fi
        fv.app._progGetEvent "$@" || return
        # (a resize handled by the read leaves evNothing: known by the count)
        if [ "${FV_EV_WHAT:-evNothing}" = evNothing ] && (( ${__FV_VW_RESIZES:-0} == __fvm_rz )); then
            __FV_FM_IDL=$(( __FV_FM_IDL + 1 ))
        else __FV_FM_IDL=0; fi
        if [[ -z $__FV_FM_KM ]]; then return 0; fi
        if [[ $__FV_FM_KM == menu ]] && (( __FV_FM_MOFF )); then
            # (a resize came: the menu closes, nothing chosen; fv.fm._kmap's command)
            __FV_FM_MOFF=0
            fv.drivers.clearEvent
            FV_EV_WHAT=evCommand FV_EV_COMMAND=cmFmMenuOff RESULT=evCommand
        elif [ "$FV_EV_WHAT" = evKeyDown ]; then fv.fm._kmap; fi
        return 0
    fi
    local __fvm_r=0 __fvm_y __fvm_z=${REPLY-}
    fv.fm._jsilent
    __fvm_y=$REPLY REPLY=$__fvm_z
    if [[ -z $__fvm_y ]]; then fv.app._progGetEvent "$1" 0 || __fvm_r=$?
    else
        __fvm_y=$(( __fvm_y / 4 ))
        if (( $# > 1 || __fvm_y >= 50000 || __fvm_y < 0 || __FV_FM_JTF >= 50000 )); then fv.app._progGetEvent "$@" || __fvm_r=$?
        else
            printf -v __fvm_z '0.%06d' "$(( __fvm_y < __FV_FM_JTF ? __FV_FM_JTF : __fvm_y ))"
            fv.app._progGetEvent "$1" "$__fvm_z" || __fvm_r=$?
        fi
    fi
    if (( __fvm_r )); then return "$__fvm_r"; fi
    if [ "${FV_EV_WHAT:-evNothing}" = evNothing ] || ! fv.fm._jrunning; then return 0; fi
    if ! fv.fm._jlate "${__FV_FM_JB[last]}" 100000; then return 0; fi
    __fvm_y=${RESULT-} __fvm_z=${REPLY-} __FV_FM_JB[epolls]=$(( __FV_FM_JB[epolls] + 1 ))
    fv.fm._jtick
    RESULT=$__fvm_y REPLY=$__fvm_z
    return 0
}
# fv.fm._jtick — a poll from the UI: fv.fm._jread 0, the dialog's rows
# (fv.fm._jshow: at most 10 times a second, JB[drawn], and once the job no
# longer runs), the time noted (JB[last]); the job no longer running ends
# the dialog (cmOK), and so does a resize it does not fit (JB[redo] 1:
# fv.fm._jdlg makes a new one)
fv.fm._jtick() {
    local __fvm_w __fvm_x __fvm_y __fvm_sw __fvm_sh
    fv.fm._jread 0
    __FV_FM_JB[last]=${EPOCHREALTIME//[!0123456789]/}
    if ! fv.fm._jrunning || fv.fm._jlate "${__FV_FM_JB[drawn]}" 100000; then
        fv.fm._jshow
        __FV_FM_JB[drawn]=${__FV_FM_JB[last]}
    fi
    if ! fv.fm._jrunning && [[ -n ${__FV_FM_JB[dlg]} && -n ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then
        fv.views.endModal "${__FV_FM_JB[dlg]}" cmOK || :
    elif ! [ "${__FV_FM_JB[rsz]-}" = "${__FV_VW_RESIZES:-0}" ]; then
        __FV_FM_JB[rsz]=${__FV_VW_RESIZES:-0}
        if ! fv.fm._jfit; then __FV_FM_JB[redo]=1; fv.views.endModal "${__FV_FM_JB[dlg]}" cmOK || :; fi
    fi
}
# TFmProgress.HandleEvent — Ctrl+C ends the dialog with cmCancel, as Esc
# (during a job Ctrl+C is cancel: §7.3, FM-D14); Enter does nothing (a key
# typed ahead of the box must not cancel the job: L5); else TDialog's
fv.fm._jEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && { [ "$FV_EV_KEY" = kbCtrlC ] || [ "$FV_EV_KEY" = kbEnter ]; }; then
        if [ "$FV_EV_KEY" = kbCtrlC ]; then fv.views._virt "$1" EndModal cmCancel || :; fi
        fv.views.clearEvent "$1"
        return 0
    fi
    fv.dialogs._dlgEvent "$@"
}

# ---- verify and errors (stage 16, PLAN §6.6, §6.8, S3, S4, FM-D4) -------------------------
# What move's verify (stage 20) and the end of every engine (17-20) build on;
# no key reaches it yet.
#
# The manifest (§6.6, S3): per entry under a list of absolute items, its
# item, its path relative to the item ('' the item itself), its kind (find's
# %y letter as it is: f d l p s b c D …; '-' gone between the walk and its
# test) and, for a regular file, its size. Built as batches of the job, so
# the box shows it (`Verifying…`) and cancel works: the manifest batches
# (JQ 2: find, stat) and work batches (JQ 3, fv.fm._jwork: kfm's own parse
# of their output, run in bounded parts in the job's polls). NUL-safe by
# construction: no name is ever taken from an LF-split stream (the runner's
# reader splits on LF, and a name may hold an LF: FM-N3). Each batch's stdout
# goes to a file of the job's own (S4: in one folder of the staging folder,
# `.kfm-mf-PID-K`, fv.fm._jmfd — the name stages 18-20 leave alone; the
# files made there exclusively and fork-free, fv.fm._jsink; jobAdd -o), its stderr
# to the pipe as messages (JL); a find batch's file is read back with
# `mapfile -d '' -n` a part a call (untimed, from a plain file: none of bash
# < 5.3's timed-read traps), one NUL-ended record per entry:
#   find -P ITEMS… FILE -printf '%y%s %p\0'  where this very format works
#            (JPV, fv.fm._jprobe): the kind letter, the size, a blank, the
#            path
#   find -P ITEMS… FILE -print0  elsewhere (macOS, FreeBSD, busybox): the
#            path only; the kinds from bash's own tests (-L -d -f -p -S -b
#            -c -e, no fork; o another kind), the regular files' sizes from
#            `stat` batches into files of their own (GNU `-c %s`, BSD `-f
#            %z`: JSF, probed the same way; no stat: every
#            size `?`) — digits only, one LF-ended line per path given, so
#            nothing there can be a name; a batch whose status is not 0 or
#            whose line count is not its path count gives its files the size
#            `?` (never equal: their items are not complete)
# FILE (the batch's own output file) is find's last path: its record must be
# the file's last; one that is not there means the output was cut — its last
# record (maybe without its NUL) is dropped and the batch counts as failed.
# A record belongs to the item whose path it is or begins (`ITEM/…`); items
# that lie inside one another, or twice, are refused, so that is never
# ambiguous, and the records come in the items' order. What makes an item
# not complete comes from the file system only: a folder in it that bash
# cannot read and enter (-r -x) marks it `unreadable`; an item with no
# record is `gone`; every other item of a find batch that failed (its status
# not 0, or its output cut) is `error` (conservative: the source is kept).
# No tool message is parsed for a decision.
#
# The compare (§6.6, S3): a source manifest A, the manifest B of its copy and
# P, what this job PLACED there: item k of A against item k of B by relative
# path (kind; size for a file). VR[k] '' complete, else its reasons — A's
# flag (gone, unreadable, error), B's as copy-unreadable / copy-error, alias
# (B's item is A's, or another of B's: the same file — `-ef`; a link: the
# same folder and name, or for two of B's any name and their targets alike;
# no locale: B's items grouped by what one file has once — kind, size, a
# folder's entries and bytes — and `-ef` within each group), alike (a group
# too big to check: MAX), missing=N (entries not in the
# copy), kind=N, size=N, kept=N (non-folder entries of A whose copy this job
# did not place: their path is not in P, nor a folder above them, nor the
# item — a merge's skip, a late conflict's target, a file kept: H1). P is
# positive and fail-safe: what it does not name is not placed, so with empty arrays
# nothing verifies; that all of B is the job's own has to be said (`-`).
# VE[k] the entries only in the copy (information: they do not threaten the
# source). VI / VP / VC (stage 18) name each entry that differs: its item, its
# relative path, its class — m missing in the copy, k of another kind, s of
# another size, u a size not known, x only in the copy. VF = the non-folder entries of the complete items' sources: what
# stage 20 deletes, and nothing else; VD = their folders bottom-up (the
# reverse of find's preorder: each after everything inside it) for `rmdir`,
# which fails on anything left. An item with any reason keeps its whole
# source: none of its entries is listed (S3). Run as a work batch of the open
# job (the box, cancel: VR VF VD emptied), else here.
#
# The error list (§6.8, FM-D4): the items that are not complete, one row per
# path, each with kfm's reason (from the file system) and, best effort and
# for display only, the message of a tool line in JL that names it (FM-N3: a
# name can fake such a line; it decides nothing; JL indexed once per job,
# fv.fm._eidx). The end-of-job dialog TFmErrors: "Copied 117 of 120; 3
# failed", a list of "name — message" (fv.fm._nm: the sanitizer of names on
# screen), [Retry failed] (only with a hook) and [Close], the default. Retry
# runs the engine's registered hook again over the failed items, with the
# words (the answers) it was registered with; the counts stay those of the
# whole operation.
#
# The API (each returns, none exits):
#   fv.fm.jobManifest ITEMS M  the manifest of the absolute paths in the
#                array ITEMS (by name) into the arrays M_r (the items), M_x
#                (per item: '', gone, unreadable, error), M_i M_p M_k M_z
#                (per entry: item, relative path, kind, size); M emptied
#                first (a refusal, a cancel: M stays empty). An open job,
#                no batch waiting, a staging folder (S4); run at once. rc 0
#                (REPLY the entries); 1 cancelled (the staging folder gone);
#                2 a bad ITEMS or M name (an identifier, not __fvm…) or a bad
#                item (not absolute, ending in `/`, twice, one inside
#                another; nothing run); 3 no open job, batches waiting, no
#                staging folder, or no file could be made in it
#   fv.fm.mfCompare [-a MAX] A B P  the compare (above): VR VE VF VD; REPLY the
#                complete items. P the arrays P_i P_p: per entry the item
#                index and the relative path (`.` the whole item; normal
#                form: no empty, `.` or `..` part, no `/` at an end) the job
#                placed (empty arrays: nothing); `-` in P's place: all that is
#                in B. MAX how many pairs of B's items may be checked for being one
#                file (20000; below 0: no look at all). rc 1 cancelled (VR VF VD
#                empty); 2 no P, a bad name or MAX, A and
#                B without the same number of items, or a bad P (P_i and
#                P_p of other lengths or sparse, an item number out of
#                range, a path not in normal form)
#   fv.fm.mfWhy K              REPLY = VR[K] in words ("2 missing in the
#                copy; 1 of another size in the copy")
#   fv.fm.errNew               the error list emptied, no hook
#   fv.fm.errRetry FN ARG…     the hook: Retry calls `FN ARG… LIST` (LIST the
#                name of the array of the failed items' paths). FN's status
#                0: it ran every item and listed (errAdd) each that failed
#                again; not 0 (cancelled, stopped): the paths it did not
#                list come back. rc 2: FN is not a function
#   fv.fm.errAdd PATH [TEXT]   an item not complete: PATH (as the engine ran
#                it: what Retry gets back), TEXT kfm's reason; PATH listed
#                already: TEXT joined to its row's (`; `)
#   fv.fm.errEnd VERB TOTAL    the dialog while the list is not empty: Close,
#                Esc, Ctrl+C: done; Retry: the hook over the failed items (its
#                own errEnd returns at once: this one shows what it left;
#                a hook that fails keeps every path it did not list).
#                Without a live application: no dialog, the list
#                kept. rc 0
# How the stages call it (README "Verify and errors"): move (20) after the
# finish: jobManifest SRC A; jobManifest PLACED B; P from the finish (per
# item: `.` when its staged copy was moved into place whole, else the paths
# a merge placed); mfCompare A B P; `rm -f --` batches of VF (each checked
# right before it: no folder on its paths become a link — README's TOCTOU
# note), `rmdir --` of VD;
# per item with VR: mfWhy, errAdd. Every engine: errNew and errRetry FN
# ANSWERS… before its job, errAdd per failed item, jobEnd, errEnd.

# fv.fm._jmfd — REPLY = the job's folder for its manifests' files, in the
# staging folder (fv.fm._jsafe asked): `.kfm-mf-PID-K` (K the staging counter
# JK; a name that is there is passed over: a staged item may have any name),
# made by `mkdir` without -p once per job (JR[mfd]; a fork, never in a poll
# but where it was removed meanwhile), a folder and not a link. rc 1: no
# staging folder, or none made in 16 tries
fv.fm._jmfd() {
    local __fvm_s=${__FV_FM_JR[stage]-} __fvm_p=${__FV_FM_JR[mfd]-} __fvm_i
    REPLY=''
    if [[ -z $__fvm_s ]] || ! fv.fm._jsafe "$__fvm_s"; then return 1; fi
    if [[ $__fvm_p == "$__fvm_s"/.kfm-mf-* && -d $__fvm_p && ! -L $__fvm_p ]]; then REPLY=$__fvm_p; return 0; fi
    __FV_FM_JR[mfd]=''
    for (( __fvm_i = 0; __fvm_i < 16; __fvm_i++ )); do
        __FV_FM_JK=$(( __FV_FM_JK + 1 ))
        __fvm_p=$__fvm_s/.kfm-mf-$BASHPID-$__FV_FM_JK
        if [[ -e $__fvm_p || -L $__fvm_p ]]; then continue; fi
        if mkdir -- "$__fvm_p" </dev/null 2>/dev/null && [[ -d $__fvm_p && ! -L $__fvm_p ]]; then
            __FV_FM_JR[mfd]=$__fvm_p REPLY=$__fvm_p
            return 0
        fi
        if ! [[ -e $__fvm_p || -L $__fvm_p ]]; then break; fi
    done
    return 1
}

# fv.fm._jsink — REPLY = a new empty file for a batch's stdout in the job's
# manifest folder (fv.fm._jmfd): `m-K`, K the staging counter JK. A name that
# is there is passed over, tested with -e / -L first (noclobber would open a
# FIFO or a device of that name), then made exclusively (noclobber: O_EXCL)
# without a fork. rc 1: no such folder, or no file made in 16 tries
fv.fm._jsink() {
    local -
    local __fvm_s __fvm_i
    fv.fm._jmfd || return 1
    __fvm_s=$REPLY REPLY=''
    set -C
    for (( __fvm_i = 0; __fvm_i < 16; __fvm_i++ )); do
        __FV_FM_JK=$(( __FV_FM_JK + 1 ))
        REPLY=$__fvm_s/m-$__FV_FM_JK
        if [[ -e $REPLY || -L $REPLY ]]; then continue; fi
        if { : > "$REPLY"; } 2>/dev/null && [[ -f $REPLY && ! -L $REPLY ]]; then return 0; fi
    done
    REPLY=''
    return 1
}

# fv.fm._jprobe — the manifest's tools, probed once a session (JPV, then JSF
# where JPV is not 1; '' until then), before the run, never in a poll: each by
# the very call a batch makes, on a file of the job's own (fv.fm._jsink: F,
# 4 bytes written; each probe's output to a new file of its own, all made
# first), its output parsed (`1<>`: a new empty file opened as it is, no
# truncation, so a caller's noclobber does not refuse it; no `>|`, which
# 001's scan reads as a pipe). JPV 1: `find -P F -printf '%y%s %p\0'` wrote
# exactly F's record (`f4 F`, NUL); else 0 (a find that takes -printf but
# not this format: FreeBSD's, which ends the format at `\0` — its records
# have no NUL). Where JPV is not 1, JSF 1: `stat -c %s -- F`
# wrote exactly `4`, one line; else 2: `stat -f %z -- F` did; else 0 (no
# stat: every size `?`). A status not 0 or any other output: not that one
# (fail-safe). rc 1: no file made (fv.fm._jsink; nothing probed)
fv.fm._jprobe() {
    local __fvm_f __fvm_v __fvm_w __fvm_j
    local -a __fvm_a=() __fvm_o=()
    # (F, then the outputs: find's, stat -c's, stat -f's)
    for __fvm_j in 0 1 2 3; do fv.fm._jsink || return 1; __fvm_o+=("$REPLY"); done
    __fvm_f=${__fvm_o[0]}
    { printf 'kfmx' 1<> "$__fvm_f"; } 2>/dev/null || :
    if [[ -z $__FV_FM_JPV ]]; then
        __FV_FM_JPV=0 __fvm_v='' __fvm_w=''
        if find -P "$__fvm_f" -printf '%y%s %p\0' </dev/null 1<> "${__fvm_o[1]}" 2>/dev/null \
            && { IFS= read -r -d '' __fvm_v && ! IFS= read -r -d '' __fvm_w; } < "${__fvm_o[1]}" \
            && [[ $__fvm_v == "f4 $__fvm_f" && -z $__fvm_w ]]; then __FV_FM_JPV=1; fi
    fi
    if ! [ "$__FV_FM_JPV" = 1 ] && [[ -z $__FV_FM_JSF ]]; then
        __FV_FM_JSF=0
        for __fvm_j in 1 2; do
            __fvm_a=(-c %s) __fvm_v='' __fvm_w=''
            if (( __fvm_j == 2 )); then __fvm_a=(-f %z); fi
            if stat "${__fvm_a[@]}" -- "$__fvm_f" </dev/null 1<> "${__fvm_o[__fvm_j + 1]}" 2>/dev/null \
                && { IFS= read -r __fvm_v && ! IFS= read -r -d '' __fvm_w; } < "${__fvm_o[__fvm_j + 1]}" \
                && [[ $__fvm_v == 4 && -z $__fvm_w ]]; then __FV_FM_JSF=$__fvm_j; break; fi
        done
    fi
    return 0
}

# fv.fm._mname M — rc 0: M can name a manifest or a list (an identifier; not
# __fvm…, which this unit's namerefs and work state would meet as their own)
fv.fm._mname() {
    [[ $1 =~ ^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_][ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]*$ ]] && ! [ "${1:0:5}" = __fvm ]
}

# fv.fm._jprog N [M] — the progress a work batch shows, `N of M`: N a number, or
# `+Q`, Q more than now; M left out, as it is. REPLY and RESULT kept
fv.fm._jprog() {
    if [[ $1 == +* ]]; then __FV_FM_JR[wn]=$(( ${__FV_FM_JR[wn]:-0} + ${1#+} )); else __FV_FM_JR[wn]=$1; fi
    if (( $# > 1 )); then __FV_FM_JR[wm]=$2; fi
}

# fv.fm._jbase — what the inner batches added next show, `n of N`, counts from
# the weight done now, not from the job's first batch. REPLY kept
fv.fm._jbase() { __FV_FM_JR[m0]=${__FV_FM_JR[dw]} __FV_FM_JR[wn]=0 __FV_FM_JR[wm]=0; }

# fv.fm._jwork FN — FN run to its end: a function that does a bounded part of
# a work each call (its state: its caller's __fvmw_* locals, by dynamic
# scope — no frame between, the UI's either, has such a name) and returns 0
# while there is more, 1 when it is done; it shows its progress by
# fv.fm._jprog. With an open job and no batch waiting: a work batch of the job (JQ
# 3, fv.fm._jread runs it in its polls — 30 ms a UI poll, 0.1 s a headless
# one —, the box `Verifying…`, `wn of wm`; cancel works), and FN may add batches,
# which run after it (fv.fm.jobAdd, fv.fm._jworkAdd); else here, in a
# loop. rc 0 done; 1 cancelled (the job: fv.fm._jcancel)
fv.fm._jwork() {
    if fv.fm._jready; then
        fv.fm._jprog 0 0
        fv.fm._jadd 3 0 "$1"
        fv.fm._jrun || return 1
        return 0
    fi
    while "$1"; do :; done
    return 0
}

# fv.fm._jpv — rc 0: a find of this session writes NUL-ended names by -printf (JPV 1:
# fv.fm._jprobe, which has to run first where JPV is '': an open job with a staging folder)
fv.fm._jpv() {
    if [[ -z $__FV_FM_JPV ]]; then fv.fm._jprobe || return 1; fi
    [ "$__FV_FM_JPV" = 1 ]
}

# fv.fm.jobManifest ITEMS M — see above. The work after find (the records,
# the kinds, the sizes, the folders' -r -x, the failed batches) is
# fv.fm._mfw's, in work batches; its state is the __fvmw_* locals here (the
# result copied into M's arrays at the end, from this frame). (An assoc's
# value is copied out before any arithmetic: a key is a path, and `(( a[$k]
# ))` would expand it again)
fv.fm.jobManifest() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_m=${2-} __fvm_k __fvm_j __fvm_p
    local -a __fvm_x=() __fvm_a=(-print0)
    local __fvmw_ph=1 __fvmw_j=0 __fvmw_i=0 __fvmw_c=-1 __fvmw_ld=0 __fvmw_b0=0 __fvmw_sb=0 __fvmw_fd='' __fvmw_hd='' __fvmw_hv=0 __fvm_r=0
    local -a __fvmw_r=() __fvmw_x=() __fvmw_ei=() __fvmw_ep=() __fvmw_ek=() __fvmw_ez=() __fvmw_pp=() __fvmw_pi=() \
        __fvmw_fb=() __fvmw_sk=() __fvmw_tr=() __fvmw_rs=() __fvmw_fp=() __fvmw_fj=() __fvmw_bs=() __fvmw_ss=()
    local -A __fvmw_pos=()
    # (M emptied first: a refusal or a cancel never leaves an older manifest)
    if ! fv.fm._mname "$__fvm_m"; then return 2; fi
    local -n __fvm_mr=${__fvm_m}_r __fvm_mx=${__fvm_m}_x __fvm_mi=${__fvm_m}_i __fvm_mp=${__fvm_m}_p __fvm_mk=${__fvm_m}_k __fvm_mz=${__fvm_m}_z
    __fvm_mr=() __fvm_mx=() __fvm_mi=() __fvm_mp=() __fvm_mk=() __fvm_mz=() REPLY=0
    if ! fv.fm._jready; then return 3; fi
    fv.fm._jget stage
    __fvm_p=$REPLY REPLY=0
    if [[ -z $__fvm_p ]]; then return 3; fi
    if ! fv.fm._mname "${1-}"; then return 2; fi
    local -n __fvm_ci=$1
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_ci[@]}; __fvm_k++ )); do
        __fvm_p=${__fvm_ci[__fvm_k]-}
        if ! [[ $__fvm_p == /?* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $__fvm_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/?* ) ]] \
            || [[ $__fvm_p == */ || -n ${__fvmw_pos[$__fvm_p]+x} ]]; then return 2; fi
        __fvmw_pos[$__fvm_p]=$__fvm_k
    done
    for __fvm_p in ${__fvm_ci[@]+"${__fvm_ci[@]}"}; do
        while [[ $__fvm_p == */* ]]; do
            __fvm_p=${__fvm_p%/*}
            if [[ -n $__fvm_p && -n ${__fvmw_pos[$__fvm_p]+x} ]]; then return 2; fi
        done
    done
    __fvmw_r=(${__fvm_ci[@]+"${__fvm_ci[@]}"})
    for (( __fvm_k = 0; __fvm_k < ${#__fvmw_r[@]}; __fvm_k++ )); do
        __fvmw_x[__fvm_k]=gone
        if [[ -e ${__fvmw_r[__fvm_k]} || -L ${__fvmw_r[__fvm_k]} ]]; then __fvmw_pp+=("${__fvmw_r[__fvm_k]}") __fvmw_pi+=("$__fvm_k"); fi
    done
    if (( ${#__fvmw_pp[@]} )); then
        # (the tools probed once a session: here, never in a poll)
        if [[ -z $__FV_FM_JPV ]] || { ! [ "$__FV_FM_JPV" = 1 ] && [[ -z $__FV_FM_JSF ]]; }; then fv.fm._jprobe || return 3; fi
        if [ "$__FV_FM_JPV" = 1 ]; then __fvm_a=(-printf '%y%s %p\0'); fi
        # (the find batches: one file each, all made before the first is
        # added; the file is each one's last path)
        fv.fm.jobSplit __fvmw_pp "${#__fvmw_pp[@]}"
        __fvmw_fb=("${__FV_FM_JSP[@]}")
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_fb[@]}; __fvm_j++ )); do fv.fm._jsink || return 3; __fvmw_sk+=("$REPLY"); done
        fv.fm._jbase
        fv.fm._jcount
        __fvmw_b0=$REPLY
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_fb[@]}; __fvm_j++ )); do
            __fvm_x=(find -P)
            for (( __fvm_k = __fvmw_fb[__fvm_j]; __fvm_k < __fvmw_fb[__fvm_j + 1]; __fvm_k++ )); do __fvm_x+=("${__fvmw_pp[__fvm_k]}"); done
            fv.fm.jobAdd -i -w "$(( __fvmw_fb[__fvm_j + 1] - __fvmw_fb[__fvm_j] ))" -o "${__fvmw_sk[__fvm_j]}" -- "${__fvm_x[@]}" "${__fvmw_sk[__fvm_j]}" "${__fvm_a[@]}" || { REPLY=0; return 3; }
        done
        fv.fm._jworkAdd fv.fm._mfw || { REPLY=0; return 3; }
        # (the file a cancel left open closed here; a -s job never stops on a
        # manifest's batch, only on a tool's)
        fv.fm.jobRun || __fvm_r=$?
        if [[ -n $__fvmw_fd ]]; then exec {__fvmw_fd}<&-; fi
        if (( __fvm_r )); then return 1; fi
        # (the work not done to its end — a batch of its own refused —: nothing is known)
        if (( __fvmw_ph != 5 )); then REPLY=0; return 3; fi
        # (a find whose status bash lost, fv.fm._jwait's 254: all of it once more, not an `error` of its items)
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_fb[@]}; __fvm_j++ )); do
            if [ "${__FV_FM_JRC[__fvmw_b0 + __fvm_j]-}" = 254 ] && [[ -z ${__fvm_again-} ]]; then local __fvm_again=1; fv.fm.jobManifest "$1" "$2"; return; fi
        done
    fi
    __fvm_mr=(${__fvmw_r[@]+"${__fvmw_r[@]}"}) __fvm_mx=(${__fvmw_x[@]+"${__fvmw_x[@]}"})
    __fvm_mi=(${__fvmw_ei[@]+"${__fvmw_ei[@]}"}) __fvm_mp=(${__fvmw_ep[@]+"${__fvmw_ep[@]}"})
    __fvm_mk=(${__fvmw_ek[@]+"${__fvmw_ek[@]}"}) __fvm_mz=(${__fvmw_ez[@]+"${__fvmw_ez[@]}"})
    REPLY=${#__fvmw_ei[@]}
}

# fv.fm._mfw — jobManifest's work (fv.fm._jwork's contract; its state the
# __fvmw_* locals of fv.fm.jobManifest), 64 records or 128 entries a call (some
# 20 ms on a Windows runtime: a UI poll's budget), in
# phases (__fvmw_ph): 1 the find batches' files, read a part a call (`mapfile
# -n` from the file kept open between calls; jobManifest closes one a cancel
# left open; the progress the items reached; an item's first record is its
# own path; anything else is skipped); 2 (-print0)
# the kinds by bash's tests, then the stat batches added with a work batch
# after them (rc 1 here: this one is done); 3 (-print0) their files, a batch
# a call; 4 the folders' -r -x, then the failed or cut find batches; done
fv.fm._mfw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_v __fvm_k __fvm_z __fvm_p __fvm_t __fvm_e __fvm_q=0 __fvm_j __fvm_b __fvm_n=0
    local -a __fvm_x=() __fvm_rs=()
    case $__fvmw_ph in
        1)
            if (( __fvmw_j + 1 >= ${#__fvmw_fb[@]} )); then
                __fvmw_ph=4 __fvmw_i=0
                fv.fm._jprog 0 "${#__fvmw_ei[@]}"
                if ! [ "$__FV_FM_JPV" = 1 ]; then __fvmw_ph=2; fi
                return 0
            fi
            if (( ! __fvmw_ld )); then
                __fvmw_hv=0 __fvmw_hd=''
                fv.fm._jprog +0 "${#__fvmw_pp[@]}"
                if ! { exec {__fvmw_fd}<"${__fvmw_sk[__fvmw_j]}"; } 2>/dev/null; then
                    __fvmw_fd='' __fvmw_tr[__fvmw_j]=1 __fvmw_j=$(( __fvmw_j + 1 ))
                    return 0
                fi
                __fvmw_ld=1
            fi
            # (64 records from the open file, the last one held back: at the
            # file's end it must be the end mark — else the output was cut,
            # and that record is dropped)
            __fvmw_rs=()
            if (( __fvmw_hv )); then __fvmw_rs=("$__fvmw_hd"); fi
            mapfile -d '' -n 64 -O "$__fvmw_hv" -u "$__fvmw_fd" -t __fvmw_rs 2>/dev/null || :
            __fvm_q=$(( ${#__fvmw_rs[@]} - __fvmw_hv )) __fvmw_hv=0
            if (( ${#__fvmw_rs[@]} )); then __fvmw_hd=${__fvmw_rs[${#__fvmw_rs[@]} - 1]} __fvmw_hv=1; unset '__fvmw_rs[-1]'; fi
            if (( __fvm_q < 64 )); then
                __fvm_v=$__fvmw_hd
                if [ "$__FV_FM_JPV" = 1 ]; then __fvm_v=${__fvm_v#*' '}; fi
                if (( ! __fvmw_hv )) || ! [ "$__fvm_v" = "${__fvmw_sk[__fvmw_j]}" ]; then __fvmw_tr[__fvmw_j]=1; fi
                exec {__fvmw_fd}<&-
                __fvmw_fd='' __fvmw_ld=0 __fvmw_hv=0 __fvmw_j=$(( __fvmw_j + 1 ))
            fi
            for __fvm_v in ${__fvmw_rs[@]+"${__fvmw_rs[@]}"}; do
                __fvm_k='' __fvm_z='' __fvm_p=$__fvm_v
                if [ "$__FV_FM_JPV" = 1 ]; then
                    if [[ $__fvm_v != *' '* ]]; then continue; fi
                    __fvm_z=${__fvm_v%%' '*} __fvm_p=${__fvm_v#*' '}
                    __fvm_k=${__fvm_z:0:1} __fvm_z=${__fvm_z:1}
                    if [[ -z $__fvm_k || $__fvm_z == *[!0123456789]* ]]; then continue; fi
                    if ! [ "$__fvm_k" = f ]; then __fvm_z=''; fi
                fi
                if [[ -z $__fvm_p ]]; then continue; fi
                __fvm_t=${__fvmw_pos[$__fvm_p]--1}
                if (( __fvm_t > __fvmw_c )); then __fvmw_c=$__fvm_t __fvm_e='' __fvmw_x[__fvm_t]='' __fvm_n=$(( __fvm_n + 1 ))
                elif (( __fvmw_c >= 0 )) && [[ $__fvm_p == "${__fvmw_r[__fvmw_c]}"/?* ]]; then __fvm_e=${__fvm_p:${#__fvmw_r[__fvmw_c]}+1}
                else continue; fi
                __fvmw_ei+=("$__fvmw_c") __fvmw_ep+=("$__fvm_e") __fvmw_ek+=("$__fvm_k") __fvmw_ez+=("$__fvm_z")
            done
            __fvmw_rs=()
            fv.fm._jprog "+$__fvm_n"
            return 0 ;;
        2)
            # (up to 8 file tests an entry: the clock read every 8 entries, 10 ms at most)
            __fvm_t=${EPOCHREALTIME//[!0123456789]/}
            for (( ; __fvmw_i < ${#__fvmw_ei[@]} && __fvm_q < 128; __fvmw_i++, __fvm_q++ )); do
                if (( __fvm_q && ! (__fvm_q & 7) && ${EPOCHREALTIME//[!0123456789]/} - __fvm_t > 10000 )); then break; fi
                __fvm_p=${__fvmw_r[__fvmw_ei[__fvmw_i]]}${__fvmw_ep[__fvmw_i]:+/${__fvmw_ep[__fvmw_i]}}
                if [[ -L $__fvm_p ]]; then __fvm_k=l; elif [[ -d $__fvm_p ]]; then __fvm_k=d
                elif [[ -f $__fvm_p ]]; then __fvm_k=f __fvmw_fp+=("$__fvm_p") __fvmw_fj+=("$__fvmw_i")
                elif [[ -p $__fvm_p ]]; then __fvm_k=p; elif [[ -S $__fvm_p ]]; then __fvm_k=s
                elif [[ -b $__fvm_p ]]; then __fvm_k=b; elif [[ -c $__fvm_p ]]; then __fvm_k=c
                elif [[ -e $__fvm_p ]]; then __fvm_k=o; else __fvm_k=-; fi
                __fvmw_ek[__fvmw_i]=$__fvm_k
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_ei[@]} )); then return 0; fi
            __fvmw_i=0 __fvmw_j=0 __fvmw_ph=4
            fv.fm._jprog 0
            if (( ! ${#__fvmw_fp[@]} )); then return 0; fi
            __fvmw_ph=3
            fv.fm._jprog 0 "${#__fvmw_fp[@]}"
            if (( ! __FV_FM_JSF )); then return 0; fi
            # (the stat batches, each with its file, then this work again)
            fv.fm.jobSplit __fvmw_fp "${#__fvmw_fp[@]}"
            __fvm_x=("${__FV_FM_JSP[@]}")
            for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_x[@]}; __fvm_j++ )); do
                if ! fv.fm._jsink; then __fvmw_ss=(); return 0; fi
                __fvmw_ss+=("$REPLY")
            done
            fv.fm._jcount
            __fvmw_bs=("${__fvm_x[@]}") __fvmw_sb=$REPLY
            __fvm_x=(stat -c %s --)
            if [ "$__FV_FM_JSF" = 2 ]; then __fvm_x=(stat -f %z --); fi
            for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_bs[@]}; __fvm_j++ )); do
                __fvm_rs=("${__fvm_x[@]}")
                for (( __fvm_k = __fvmw_bs[__fvm_j]; __fvm_k < __fvmw_bs[__fvm_j + 1]; __fvm_k++ )); do __fvm_rs+=("${__fvmw_fp[__fvm_k]}"); done
                fv.fm.jobAdd -i -w "$(( __fvmw_bs[__fvm_j + 1] - __fvmw_bs[__fvm_j] ))" -o "${__fvmw_ss[__fvm_j]}" -- "${__fvm_rs[@]}" || return 3
            done
            fv.fm._jworkAdd fv.fm._mfw || return 3
            return 1 ;;
        3)
            if (( __fvmw_j + 1 < ${#__fvmw_bs[@]} )); then
                __fvm_b=$(( __fvmw_sb + __fvmw_j )) __fvm_e=0
                mapfile -t __fvm_rs < "${__fvmw_ss[__fvmw_j]}" 2>/dev/null || :
                if [ "${__FV_FM_JRC[__fvm_b]-}" = 0 ] && (( ${#__fvm_rs[@]} == __fvmw_bs[__fvmw_j + 1] - __fvmw_bs[__fvmw_j] )); then __fvm_e=1; fi
                for (( __fvm_k = __fvmw_bs[__fvmw_j]; __fvm_k < __fvmw_bs[__fvmw_j + 1]; __fvm_k++ )); do
                    __fvm_v=${__fvm_rs[__fvm_k - __fvmw_bs[__fvmw_j]]-} __fvm_v=${__fvm_v%$'\r'}
                    if (( ! __fvm_e )) || [[ -z $__fvm_v || $__fvm_v == *[!0123456789]* ]]; then __fvm_v='?'; fi
                    __fvmw_ez[__fvmw_fj[__fvm_k]]=$__fvm_v
                done
                fv.fm._jprog "${__fvmw_bs[__fvmw_j + 1]}"
                __fvmw_j=$(( __fvmw_j + 1 ))
                return 0
            fi
            # (no stat batch ran — no stat, no file for its output: every size ?)
            if (( ${#__fvmw_bs[@]} < 2 )); then
                for (( __fvm_k = 0; __fvm_k < ${#__fvmw_fj[@]}; __fvm_k++ )); do __fvmw_ez[__fvmw_fj[__fvm_k]]='?'; done
            fi
            __fvmw_ph=4 __fvmw_i=0
            fv.fm._jprog 0 "${#__fvmw_ei[@]}"
            return 0 ;;
        4)
            for (( ; __fvmw_i < ${#__fvmw_ei[@]} && __fvm_q < 128; __fvmw_i++, __fvm_q++ )); do
                if ! [ "${__fvmw_ek[__fvmw_i]}" = d ]; then continue; fi
                __fvm_p=${__fvmw_r[__fvmw_ei[__fvmw_i]]}${__fvmw_ep[__fvmw_i]:+/${__fvmw_ep[__fvmw_i]}}
                if ! [[ -r $__fvm_p && -x $__fvm_p ]]; then __fvmw_x[__fvmw_ei[__fvmw_i]]=unreadable; fi
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_ei[@]} )); then return 0; fi
            # (a find batch that failed or was cut: each of its items with no reason yet `error`)
            for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_fb[@]}; __fvm_j++ )); do
                if [ "${__FV_FM_JRC[__fvmw_b0 + __fvm_j]-}" = 0 ] && [[ -z ${__fvmw_tr[__fvm_j]-} ]]; then continue; fi
                for (( __fvm_k = __fvmw_fb[__fvm_j]; __fvm_k < __fvmw_fb[__fvm_j + 1]; __fvm_k++ )); do
                    if [[ -z ${__fvmw_x[__fvmw_pi[__fvm_k]]} ]]; then __fvmw_x[__fvmw_pi[__fvm_k]]=error; fi
                done
            done
            __fvmw_ph=5
            return 1 ;;
    esac
    return 1
}

# fv.fm._alias P Q [F] — rc 0: P and Q are the same file: `-ef` where
# neither is a link (both there). Where one is (a link's target is never
# taken for it): the same folder (`-ef`) and the same name — F 1: any name,
# and then their targets alike (both there and `-ef`, or neither there):
# two links in one folder whose names a file system folds into one
fv.fm._alias() {
    local __fvm_a=${1%/*} __fvm_b=${2%/*}
    if [[ -L $1 || -L $2 ]]; then
        if [ "${3-}" = 1 ]; then
            [[ -e $1 && -e $2 && $1 -ef $2 ]] || [[ ! -e $1 && ! -e $2 ]] || return 1
        elif ! [ "${1##*/}" = "${2##*/}" ]; then return 1; fi
        [[ ${__fvm_a:-/} -ef ${__fvm_b:-/} ]]
    else [[ -e $1 && -e $2 && $1 -ef $2 ]]; fi
}

# fv.fm.mfCompare [-a MAX] A B P — see above. A, B and P are checked (P: as many
# P_i as P_p, neither sparse; else rc 2) and copied into the __fvmw_* locals
# here (fv.fm._mcw's state, P's paths checked there: one bad, rc 2); then
# the work: B's entries in one assoc keyed `K/REL` (never empty, never `@`
# or `*`), P's paths in another (`.` stored as ''); per item k its counts:
# B's entries, those A has too, A's missing from B, of another kind, of
# another size, not placed. A size that is not plain digits (`?`) never
# matches; nor does the kind `-`. The aliases need no locale: B's items are
# grouped by what one file has once — its kind, a file's size, a folder's
# entry count and bytes (two names of one folder walked alike) — and
# compared pairwise (`-ef`, fv.fm._alias 1) within each group: at most MAX
# checks (20000) in all; a group past what is left is not checked, its items
# `alike` (fail-safe). MAX below 0: nobody looks, no item is `alike`
fv.fm.mfCompare() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k __fvm_n
    local -a __fvmw_ar=() __fvmw_ax=() __fvmw_ai=() __fvmw_ap=() __fvmw_ak=() __fvmw_az=() __fvmw_br=() __fvmw_bx=() \
        __fvmw_bi=() __fvmw_bp=() __fvmw_bk=() __fvmw_bz=() __fvmw_pi=() __fvmw_pp=() __fvmw_bt=() __fvmw_bu=() \
        __fvmw_nb=() __fvmw_nm=() __fvmw_ms=() __fvmw_kd=() __fvmw_sz=() __fvmw_kp=() __fvmw_al=() __fvmw_gl=() __fvmw_gm=()
    local -A __fvmw_h=() __fvmw_cv=() __fvmw_gk=()
    local __fvmw_ph=1 __fvmw_i=0 __fvmw_n=0 __fvmw_bad=0 __fvmw_gx=0 __fvmw_gy=1 __fvmw_va=20000
    __FV_FM_VR=() __FV_FM_VE=() __FV_FM_VF=() __FV_FM_VD=() __FV_FM_VI=() __FV_FM_VP=() __FV_FM_VC=() REPLY=0
    if [ "${1-}" = -a ]; then
        if ! [[ ${2-} =~ ^-?(0|[123456789][0123456789]{0,17})$ ]]; then return 2; fi
        __fvmw_va=$2; shift 2
    fi
    if (( $# != 3 )) || ! fv.fm._mname "$1" || ! fv.fm._mname "$2" || { ! [ "$3" = - ] && ! fv.fm._mname "$3"; }; then return 2; fi
    local -n __fvm_ar=${1}_r __fvm_ax=${1}_x __fvm_ai=${1}_i __fvm_ap=${1}_p __fvm_ak=${1}_k __fvm_az=${1}_z \
        __fvm_br=${2}_r __fvm_bx=${2}_x __fvm_bi=${2}_i __fvm_bp=${2}_p __fvm_bk=${2}_k __fvm_bz=${2}_z
    if (( ${#__fvm_ar[@]} != ${#__fvm_br[@]} || ${#__fvm_ax[@]} != ${#__fvm_ar[@]} || ${#__fvm_bx[@]} != ${#__fvm_br[@]} )); then return 2; fi
    __fvmw_ar=(${__fvm_ar[@]+"${__fvm_ar[@]}"}) __fvmw_ax=(${__fvm_ax[@]+"${__fvm_ax[@]}"}) __fvmw_ai=(${__fvm_ai[@]+"${__fvm_ai[@]}"})
    __fvmw_ap=(${__fvm_ap[@]+"${__fvm_ap[@]}"}) __fvmw_ak=(${__fvm_ak[@]+"${__fvm_ak[@]}"}) __fvmw_az=(${__fvm_az[@]+"${__fvm_az[@]}"})
    __fvmw_br=(${__fvm_br[@]+"${__fvm_br[@]}"}) __fvmw_bx=(${__fvm_bx[@]+"${__fvm_bx[@]}"}) __fvmw_bi=(${__fvm_bi[@]+"${__fvm_bi[@]}"})
    __fvmw_bp=(${__fvm_bp[@]+"${__fvm_bp[@]}"}) __fvmw_bk=(${__fvm_bk[@]+"${__fvm_bk[@]}"}) __fvmw_bz=(${__fvm_bz[@]+"${__fvm_bz[@]}"})
    if [ "$3" = - ]; then
        # (all of B: every item placed whole)
        for (( __fvm_k = 0; __fvm_k < ${#__fvmw_br[@]}; __fvm_k++ )); do __fvmw_pi+=("$__fvm_k") __fvmw_pp+=(.); done
    else
        local -n __fvm_pi=${3}_i __fvm_pp=${3}_p
        # (as many item numbers as paths, neither array sparse: one a P never
        # half read)
        __fvm_n=${#__fvm_pi[@]}
        if (( __fvm_n != ${#__fvm_pp[@]} )); then return 2; fi
        if (( __fvm_n )); then
            local -a __fvm_x=() __fvm_y=()
            __fvm_x=("${!__fvm_pi[@]}") __fvm_y=("${!__fvm_pp[@]}")
            if (( __fvm_x[__fvm_n - 1] != __fvm_n - 1 || __fvm_y[__fvm_n - 1] != __fvm_n - 1 )); then return 2; fi
        fi
        __fvmw_pi=(${__fvm_pi[@]+"${__fvm_pi[@]}"}) __fvmw_pp=(${__fvm_pp[@]+"${__fvm_pp[@]}"})
    fi
    for (( __fvm_k = 0; __fvm_k < ${#__fvmw_ar[@]}; __fvm_k++ )); do
        __fvmw_nb[__fvm_k]=0 __fvmw_nm[__fvm_k]=0 __fvmw_ms[__fvm_k]=0 __fvmw_kd[__fvm_k]=0 __fvmw_sz[__fvm_k]=0 __fvmw_kp[__fvm_k]=0
        __fvmw_al[__fvm_k]=0 __fvmw_bu[__fvm_k]=0
    done
    if ! fv.fm._jwork fv.fm._mcw; then __FV_FM_VR=() __FV_FM_VE=() __FV_FM_VF=() __FV_FM_VD=() __FV_FM_VI=() __FV_FM_VP=() __FV_FM_VC=() REPLY=0; return 1; fi
    if (( __fvmw_bad )); then __FV_FM_VR=() __FV_FM_VE=() __FV_FM_VF=() __FV_FM_VD=() __FV_FM_VI=() __FV_FM_VP=() __FV_FM_VC=() REPLY=0; return 2; fi
    REPLY=$__fvmw_n
}

# fv.fm._mcw — mfCompare's work (fv.fm._jwork's contract; its state the
# __fvmw_* locals of fv.fm.mfCompare), 256 entries (64 alias checks) a call,
# in phases: 1 B's entries into their assoc (an item's own record: its kind
# and size, BT; a folder's entries and bytes, NB BU) and P's paths into
# theirs (each checked: an item number in range, `.` or a relative path in
# normal form — no `.` `..` or empty part, no `/` at an end; one that is not:
# BAD, done); 2 per item: is B's item A's (fv.fm._alias), its group (GK);
# the groups of two or more into GL, as MAX allows (the rest `alike`, AL
# 2); 3 the checks within each group (GX GY the pair); 4 A's entries against
# B's (a non-folder entry is placed when P holds its path, a folder above
# it, or the item: `K/` — kept=N else), those that differ into VI VP VC; 9
# (only when the copy has more) B's entries A lacks into them; 5 the verdicts (VR, VE, REPLY's
# count); 6 VF in find's order; 7 VD in its reverse; done
fv.fm._mcw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_i __fvm_v __fvm_w __fvm_e __fvm_k __fvm_j IFS=' '
    local -a __fvm_m=()
    case $__fvmw_ph in
        1)
            if (( __fvmw_i == 0 )); then fv.fm._jprog 0 "$(( ${#__fvmw_bi[@]} + ${#__fvmw_pi[@]} + ${#__fvmw_ar[@]} + 3 * ${#__fvmw_ai[@]} ))"; fi
            for (( ; __fvmw_i < ${#__fvmw_bi[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_i=${__fvmw_bi[__fvmw_i]} __fvm_v=${__fvmw_bz[__fvmw_i]}
                __fvmw_h[$__fvm_i/${__fvmw_bp[__fvmw_i]}]="${__fvmw_bk[__fvmw_i]} $__fvm_v"
                __fvmw_nb[__fvm_i]=$(( __fvmw_nb[__fvm_i] + 1 ))
                if [[ -z ${__fvmw_bp[__fvmw_i]} ]]; then __fvmw_bt[__fvm_i]="${__fvmw_bk[__fvmw_i]} $__fvm_v"
                elif [[ -n $__fvm_v && $__fvm_v != *[!0123456789]* ]]; then __fvmw_bu[__fvm_i]=$(( __fvmw_bu[__fvm_i] + 10#$__fvm_v )); fi
            done
            for (( ; __fvmw_i >= ${#__fvmw_bi[@]} && __fvmw_i < ${#__fvmw_bi[@]} + ${#__fvmw_pi[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_k=$(( __fvmw_i - ${#__fvmw_bi[@]} ))
                __fvm_i=${__fvmw_pi[__fvm_k]} __fvm_e=${__fvmw_pp[__fvm_k]}
                if ! [[ $__fvm_i =~ ^(0|[123456789][0123456789]*)$ ]] || (( ${#__fvm_i} > 9 || __fvm_i >= ${#__fvmw_ar[@]} )); then __fvmw_bad=1; return 1; fi
                if [ "$__fvm_e" = . ]; then __fvm_e=''
                elif [[ -z $__fvm_e || $__fvm_e == /* || $__fvm_e == */ || $__fvm_e == *//* || /$__fvm_e/ == */./* || /$__fvm_e/ == */../* ]]; then __fvmw_bad=1; return 1; fi
                __fvmw_cv[$__fvm_i/$__fvm_e]=1
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_bi[@]} + ${#__fvmw_pi[@]} )); then return 0; fi
            __fvmw_ph=2 __fvmw_i=0
            return 0 ;;
        2)
            # (B's item A's; its group: a file's size, a folder's entries and
            # bytes, else its kind; a copy gone has none)
            for (( ; __fvmw_i < ${#__fvmw_ar[@]} && __fvm_q < 64; __fvmw_i++, __fvm_q++ )); do
                if fv.fm._alias "${__fvmw_br[__fvmw_i]}" "${__fvmw_ar[__fvmw_i]}"; then __fvmw_al[__fvmw_i]=1; fi
                __fvm_v=${__fvmw_bt[__fvmw_i]-}
                if [[ -z $__fvm_v ]]; then continue; fi
                case ${__fvm_v%% *} in
                    f) __fvm_v="f ${__fvm_v#* }" ;;
                    d) __fvm_v="d ${__fvmw_nb[__fvmw_i]} ${__fvmw_bu[__fvmw_i]}" ;;
                    *) __fvm_v=${__fvm_v%% *} ;;
                esac
                __fvmw_gk[k$__fvm_v]+=" $__fvmw_i"
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_ar[@]} )); then return 0; fi
            __fvm_w=$__fvmw_va
            for __fvm_v in ${__fvmw_gk[@]+"${__fvmw_gk[@]}"}; do
                __fvm_m=($__fvm_v)
                __fvm_k=${#__fvm_m[@]}
                # (MAX below 0: not looked at, fv.fm._mvDel)
                if (( __fvm_k < 2 || __fvm_w < 0 )); then continue; fi
                if (( __fvm_k * (__fvm_k - 1) / 2 > __fvm_w )); then
                    for __fvm_j in "${__fvm_m[@]}"; do if (( ! __fvmw_al[__fvm_j] )); then __fvmw_al[__fvm_j]=2; fi; done
                    continue
                fi
                __fvm_w=$(( __fvm_w - __fvm_k * (__fvm_k - 1) / 2 ))
                __fvmw_gl+=("$__fvm_v")
            done
            __fvmw_ph=3 __fvmw_i=0 __fvmw_gx=0 __fvmw_gy=1
            return 0 ;;
        3)
            # (each pair of a group once: GX < GY its members' places)
            while (( __fvmw_i < ${#__fvmw_gl[@]} && __fvm_q < 64 )); do
                __fvm_m=(${__fvmw_gl[__fvmw_i]})
                while (( __fvm_q < 64 )); do
                    if (( __fvmw_gy >= ${#__fvm_m[@]} )); then
                        __fvmw_gx=$(( __fvmw_gx + 1 ))
                        __fvmw_gy=$(( __fvmw_gx + 1 ))
                        if (( __fvmw_gy >= ${#__fvm_m[@]} )); then break; fi
                    fi
                    __fvm_i=${__fvm_m[__fvmw_gx]} __fvm_j=${__fvm_m[__fvmw_gy]}
                    if fv.fm._alias "${__fvmw_br[__fvm_i]}" "${__fvmw_br[__fvm_j]}" 1; then __fvmw_al[__fvm_i]=1 __fvmw_al[__fvm_j]=1; fi
                    __fvmw_gy=$(( __fvmw_gy + 1 )) __fvm_q=$(( __fvm_q + 1 ))
                done
                if (( __fvmw_gx + 1 >= ${#__fvm_m[@]} )); then __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_gx=0 __fvmw_gy=1; fi
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_gl[@]} )); then return 0; fi
            __fvmw_ph=4 __fvmw_i=0
            return 0 ;;
        4)
            for (( ; __fvmw_i < ${#__fvmw_ai[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_i=${__fvmw_ai[__fvmw_i]} __fvm_e=${__fvmw_ap[__fvmw_i]} __fvm_k=${__fvmw_ak[__fvmw_i]}
                __fvm_v=$__fvm_i/$__fvm_e
                if [[ -z ${__fvmw_h[$__fvm_v]+x} ]]; then __fvmw_ms[__fvm_i]=$(( __fvmw_ms[__fvm_i] + 1 )) __FV_FM_VI+=("$__fvm_i") __FV_FM_VP+=("$__fvm_e") __FV_FM_VC+=(m); continue; fi
                __fvmw_nm[__fvm_i]=$(( __fvmw_nm[__fvm_i] + 1 )) __fvm_w=${__fvmw_h[$__fvm_v]}
                __fvmw_h[$__fvm_v]=''
                if ! [ "${__fvm_w%% *}" = "$__fvm_k" ] || [ "$__fvm_k" = - ]; then
                    __fvmw_kd[__fvm_i]=$(( __fvmw_kd[__fvm_i] + 1 )) __FV_FM_VI+=("$__fvm_i") __FV_FM_VP+=("$__fvm_e") __FV_FM_VC+=(k)
                elif [ "$__fvm_k" = f ] && { [[ -z ${__fvmw_az[__fvmw_i]} || ${__fvmw_az[__fvmw_i]} == *[!0123456789]* ]] || ! [ "${__fvm_w#* }" = "${__fvmw_az[__fvmw_i]}" ]; }; then
                    __fvmw_sz[__fvm_i]=$(( __fvmw_sz[__fvm_i] + 1 )) __FV_FM_VI+=("$__fvm_i") __FV_FM_VP+=("$__fvm_e")
                    if [[ ${__fvmw_az[__fvmw_i]} == '?' || ${__fvm_w#* } == '?' ]]; then __FV_FM_VC+=(u); else __FV_FM_VC+=(s); fi
                fi
                if [ "$__fvm_k" = d ]; then continue; fi
                while :; do
                    if [[ -n ${__fvmw_cv[$__fvm_i/$__fvm_e]+x} ]]; then break; fi
                    if [[ -z $__fvm_e ]]; then __fvmw_kp[__fvm_i]=$(( __fvmw_kp[__fvm_i] + 1 )); break; fi
                    if [[ $__fvm_e == */* ]]; then __fvm_e=${__fvm_e%/*}; else __fvm_e=''; fi
                done
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_ai[@]} )); then return 0; fi
            __fvmw_ph=5 __fvmw_i=0
            for __fvm_i in "${!__fvmw_nb[@]}"; do if (( __fvmw_nb[__fvm_i] > __fvmw_nm[__fvm_i] )); then __fvmw_ph=9; fi; done
            return 0 ;;
        9)
            # (the copy's entries the source lacks: those phase 4 did not meet)
            for (( ; __fvmw_i < ${#__fvmw_bi[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_v=${__fvmw_bi[__fvmw_i]}/${__fvmw_bp[__fvmw_i]}
                if [[ -n ${__fvmw_h[$__fvm_v]} ]]; then __FV_FM_VI+=("${__fvmw_bi[__fvmw_i]}") __FV_FM_VP+=("${__fvmw_bp[__fvmw_i]}") __FV_FM_VC+=(x); fi
            done
            if (( __fvmw_i < ${#__fvmw_bi[@]} )); then return 0; fi
            __fvmw_ph=5 __fvmw_i=0
            return 0 ;;
        5)
            for (( __fvm_k = 0; __fvm_k < ${#__fvmw_ar[@]}; __fvm_k++ )); do
                __fvm_v=${__fvmw_ax[__fvm_k]}
                if [[ -n ${__fvmw_bx[__fvm_k]} ]] && ! [ "${__fvmw_bx[__fvm_k]}" = gone ]; then __fvm_v+=" copy-${__fvmw_bx[__fvm_k]}"; fi
                if (( __fvmw_al[__fvm_k] == 1 )); then __fvm_v+=' alias'; elif (( __fvmw_al[__fvm_k] )); then __fvm_v+=' alike'; fi
                if (( __fvmw_ms[__fvm_k] )); then __fvm_v+=" missing=${__fvmw_ms[__fvm_k]}"; fi
                if (( __fvmw_kd[__fvm_k] )); then __fvm_v+=" kind=${__fvmw_kd[__fvm_k]}"; fi
                if (( __fvmw_sz[__fvm_k] )); then __fvm_v+=" size=${__fvmw_sz[__fvm_k]}"; fi
                if (( __fvmw_kp[__fvm_k] )); then __fvm_v+=" kept=${__fvmw_kp[__fvm_k]}"; fi
                __FV_FM_VE[__fvm_k]=$(( __fvmw_nb[__fvm_k] - __fvmw_nm[__fvm_k] ))
                __FV_FM_VR[__fvm_k]=${__fvm_v# }
                if [[ -z ${__FV_FM_VR[__fvm_k]} ]]; then __fvmw_n=$(( __fvmw_n + 1 )); fi
            done
            __fvmw_ph=6 __fvmw_i=0
            return 0 ;;
        6)
            # (the complete items' entries: the files in find's order, the folders in its reverse)
            for (( ; __fvmw_i < ${#__fvmw_ai[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_i=${__fvmw_ai[__fvmw_i]}
                if [[ -n ${__FV_FM_VR[__fvm_i]} ]] || [ "${__fvmw_ak[__fvmw_i]}" = d ]; then continue; fi
                __FV_FM_VF+=("${__fvmw_ar[__fvm_i]}${__fvmw_ap[__fvmw_i]:+/${__fvmw_ap[__fvmw_i]}}")
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i < ${#__fvmw_ai[@]} )); then return 0; fi
            __fvmw_ph=7 __fvmw_i=$(( ${#__fvmw_ai[@]} - 1 ))
            return 0 ;;
        7)
            for (( ; __fvmw_i >= 0 && __fvm_q < 256; __fvmw_i--, __fvm_q++ )); do
                __fvm_i=${__fvmw_ai[__fvmw_i]}
                if [[ -n ${__FV_FM_VR[__fvm_i]} ]] || ! [ "${__fvmw_ak[__fvmw_i]}" = d ]; then continue; fi
                __FV_FM_VD+=("${__fvmw_ar[__fvm_i]}${__fvmw_ap[__fvmw_i]:+/${__fvmw_ap[__fvmw_i]}}")
            done
            fv.fm._jprog "+$__fvm_q"
            if (( __fvmw_i >= 0 )); then return 0; fi
            __fvmw_ph=8
            return 1 ;;
    esac
    return 1
}

# fv.fm.mfWhy K — REPLY = the last compare's VR[K] in words, '; ' between
# them ('' complete). rc 1: K is not an item number
fv.fm.mfWhy() {
    local __fvm_w __fvm_n __fvm_s='' IFS=' '
    REPLY=''
    if [[ -z ${1-} || $1 == *[!0123456789]* ]]; then return 1; fi
    for __fvm_w in ${__FV_FM_VR[10#$1]-}; do
        __fvm_n=${__fvm_w#*=}
        case ${__fvm_w%%=*} in
            gone) __fvm_s+='; it is no longer there' ;;
            unreadable) __fvm_s+='; a folder in it cannot be read' ;;
            error) __fvm_s+='; it could not be read whole' ;;
            copy-*) __fvm_s+='; its copy could not be read whole' ;;
            alias) __fvm_s+='; its copy is the same file as another' ;;
            alike) __fvm_s+='; too many copies alike to check' ;;
            missing) __fvm_s+="; $__fvm_n missing in the copy" ;;
            kind) __fvm_s+="; $__fvm_n of another kind in the copy" ;;
            size) __fvm_s+="; $__fvm_n of another size in the copy" ;;
            kept) __fvm_s+="; $__fvm_n in the copy not put there by this job" ;;
        esac
    done
    REPLY=${__fvm_s#; }
}

# fv.fm.errNew — see above (EIN is left alone: a retry's engine calls it)
fv.fm.errNew() { __FV_FM_EP=() __FV_FM_EM=() __FV_FM_ET=() __FV_FM_EH=() __FV_FM_EPX=(); }

# fv.fm.errRetry FN ARG… — see above
fv.fm.errRetry() {
    if [[ -z ${1-} ]] || ! declare -F -- "$1" >/dev/null; then return 2; fi
    __FV_FM_EH=("$@")
}

# fv.fm._eidx — JL indexed for fv.fm.errAdd (EX: `k` + a path a line names →
# the first such line): per line its candidates — the text after each quote
# (' "), and after its first `: ` (BSD's `TOOL: PATH: …`) —, each cut at a
# quote or a `: ` (or the line's end), and its folders too (cut at each `/`).
# Grown as JL grows (EXN the lines in it, EXL the last one's text: a JL that
# is not the one indexed — a new job's — starts it over)
fv.fm._eidx() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i __fvm_l __fvm_c __fvm_p __fvm_k __fvm_b
    local -a __fvm_cs=()
    if (( __FV_FM_EXN > ${#__FV_FM_JL[@]} )) || { (( __FV_FM_EXN )) && ! [ "${__FV_FM_JL[__FV_FM_EXN - 1]}" = "$__FV_FM_EXL" ]; }; then
        __FV_FM_EX=() __FV_FM_EXN=0
    fi
    for (( __fvm_i = __FV_FM_EXN; __fvm_i < ${#__FV_FM_JL[@]}; __fvm_i++ )); do
        __fvm_l=${__FV_FM_JL[__fvm_i]} __fvm_cs=()
        if [[ $__fvm_l == *': '* ]]; then __fvm_cs+=("${__fvm_l#*': '}"); fi
        __fvm_c=$__fvm_l
        while [[ $__fvm_c == *[\'\"]* ]]; do __fvm_c=${__fvm_c#*[\'\"]}; __fvm_cs+=("$__fvm_c"); done
        for __fvm_c in ${__fvm_cs[@]+"${__fvm_cs[@]}"}; do
            __fvm_k=''
            while :; do
                __fvm_p=${__fvm_c%%[/\'\"]*} __fvm_b=${__fvm_c:${#__fvm_p}:1}
                if [[ $__fvm_p == *': '* ]]; then __fvm_p=${__fvm_p%%': '*} __fvm_b=:; fi
                __fvm_k+=$__fvm_p
                if [[ -n $__fvm_k && -z ${__FV_FM_EX[k$__fvm_k]+x} ]]; then __FV_FM_EX[k$__fvm_k]=$__fvm_i; fi
                if ! [ "$__fvm_b" = / ]; then break; fi
                __fvm_k+=/ __fvm_c=${__fvm_c:${#__fvm_p}+1}
            done
        done
    done
    __FV_FM_EXN=${#__FV_FM_JL[@]} __FV_FM_EXL=''
    if (( __FV_FM_EXN )); then __FV_FM_EXL=${__FV_FM_JL[__FV_FM_EXN - 1]}; fi
}

# fv.fm.errAdd PATH [TEXT] — see above. The tool's message: the part after
# the last `: ` of the first JL line that names PATH (its control characters
# `?`, as _jline keeps them: fv.fm._eidx); '' none. ET keeps it, EM the TEXT;
# EPX the row of each path (one row a path: each new TEXT joined by `; `, the
# first message kept)
fv.fm.errAdd() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_s=${1-} __fvm_t='' __fvm_i
    __fvm_s=${__fvm_s//[[:cntrl:]]/?}
    if [[ -n $__fvm_s ]]; then
        fv.fm._eidx
        __fvm_i=${__FV_FM_EX[k$__fvm_s]-}
        if [[ -n $__fvm_i ]]; then __fvm_t=${__FV_FM_JL[__fvm_i]} __fvm_t=${__fvm_t##*': '}; fi
    fi
    __fvm_i=${__FV_FM_EPX[k${1-}]-}
    if [[ -n $__fvm_i ]]; then
        if [[ -n ${2-} && "; ${__FV_FM_EM[__fvm_i]}; " != *"; $2; "* ]]; then __FV_FM_EM[__fvm_i]+=${__FV_FM_EM[__fvm_i]:+; }$2; fi
        if [[ -z ${__FV_FM_ET[__fvm_i]} ]]; then __FV_FM_ET[__fvm_i]=$__fvm_t; fi
        return 0
    fi
    __FV_FM_EPX[k${1-}]=${#__FV_FM_EP[@]}
    __FV_FM_EP+=("${1-}") __FV_FM_EM+=("${2-}") __FV_FM_ET+=("$__fvm_t")
}

# fv.fm.errEnd VERB TOTAL — see above
fv.fm.errEnd() {
    local __fvm_r
    if (( __FV_FM_EIN )); then return 0; fi
    while (( ${#__FV_FM_EP[@]} )); do
        if [[ -z ${FV_APP-} || -z ${__FV_VW_LIVE[$FV_APP]-} || -z ${FV_DESKTOP-} || -z ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then return 0; fi
        __fvm_r=0
        fv.fm._edlg "${1-}" "${2:-0}" || __fvm_r=$?
        if (( __fvm_r != 1 )); then return 0; fi
        fv.fm._eretry || return 0
    done
}

# fv.fm._eretry — one Retry: the failed items' paths into ERI (one each: the
# list has a row a path), the hook taken, the list emptied (errNew), then
# `FN ARG… __FV_FM_ERI` with EIN 1 (the engine's own errEnd returns at once).
# The hook's status says whether it ran every item (0: its list is the
# whole truth — what it listed failed again, the rest went through) or not
# (not 0: cancelled, stopped, refused): then every path it did not list
# again comes back with its row's texts, after its own rows, and its hook
# too when it set none (L5). rc 1: no hook (nothing run)
fv.fm._eretry() {
    local -a __fvm_h=() __fvm_m=() __fvm_t=()
    __fvm_h=(${__FV_FM_EH[@]+"${__FV_FM_EH[@]}"})
    local __fvm_r=0 __fvm_k
    if (( ! ${#__fvm_h[@]} )); then return 1; fi
    __FV_FM_ERI=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"})
    __fvm_m=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"}) __fvm_t=(${__FV_FM_ET[@]+"${__FV_FM_ET[@]}"})
    fv.fm.errNew
    __FV_FM_EIN=1
    "${__fvm_h[@]}" __FV_FM_ERI || __fvm_r=$?
    __FV_FM_EIN=0
    if (( __fvm_r )); then
        for (( __fvm_k = 0; __fvm_k < ${#__FV_FM_ERI[@]}; __fvm_k++ )); do
            if [[ -n ${__FV_FM_EPX[k${__FV_FM_ERI[__fvm_k]}]-} ]]; then continue; fi
            __FV_FM_EPX[k${__FV_FM_ERI[__fvm_k]}]=${#__FV_FM_EP[@]}
            __FV_FM_EP+=("${__FV_FM_ERI[__fvm_k]}") __FV_FM_EM+=("${__fvm_m[__fvm_k]-}") __FV_FM_ET+=("${__fvm_t[__fvm_k]-}")
        done
        if (( ! ${#__FV_FM_EH[@]} )); then __FV_FM_EH=("${__fvm_h[@]}"); fi
    fi
    return 0
}

# fv.fm._edlg VERB TOTAL — TFmErrors over the middle of the desktop (64 wide,
# up to 100 where a row needs it and the screen has it, fv.fm._msg's frame;
# L + 8 high, L the list's rows: the errors, at most 10 and what the desktop leaves; never past the desktop): `VERB D of
# TOTAL; F failed` (F the list's length, D = TOTAL - F, at least 0), a TListBox of `name — message`
# (__FMFV_err: the path's last component, then ET, else EM, else `failed`;
# each through fv.fm._nm, the sanitizer of names on screen, the name in 3/5
# of the row at most; ` - ` in ASCII mode) with a scroll bar when they do not
# fit, then [Retry failed] (cmYes; only with a hook) and [Close] (cmOK, the
# default). The list has the focus (arrows scroll it; Enter is Close). rc 0
# Close, 1 Retry, 2 Esc, Ctrl+C, the end of the keys, or no dialog
fv.fm._edlg() {
    local __fvm_sw __fvm_sh
    fv.fm._scr
    local __fvm_w=$__fvm_sw __fvm_n=${#__FV_FM_EP[@]} __fvm_l __fvm_h __fvm_x __fvm_y __fvm_d __fvm_b='' __fvm_r=2
    local __fvm_k __fvm_s __fvm_c __fvm_lw __fvm_nw __fvm_bar=0 __fvm_m=—
    # (a row's length: name, ` — `, message; the bar and the frame are 5)
    __fvm_x=$(( __fvm_w > 104 ? 100 : __fvm_w - 4 )) __fvm_c=64
    for (( __fvm_k = 0; __fvm_k < __fvm_n && __fvm_c < __fvm_x; __fvm_k++ )); do
        __fvm_s=${__FV_FM_EP[__fvm_k]##*/} __fvm_d=${__FV_FM_ET[__fvm_k]-}
        if [[ -z $__fvm_d ]]; then __fvm_d=${__FV_FM_EM[__fvm_k]-}; fi
        if (( ${#__fvm_s} + ${#__fvm_d} + 8 > __fvm_c )); then __fvm_c=$(( ${#__fvm_s} + ${#__fvm_d} + 8 )); fi
    done
    if (( __fvm_c > __fvm_x )); then __fvm_c=$__fvm_x; fi
    if (( __fvm_c < 64 )); then __fvm_c=64; fi
    if (( __fvm_w > __fvm_c )); then __fvm_w=$__fvm_c; fi
    __fvm_l=$(( __fvm_sh - 8 ))
    if (( __fvm_l > 10 )); then __fvm_l=10; fi
    if (( __fvm_l > __fvm_n )); then __fvm_l=$__fvm_n; fi
    if (( __fvm_l < 1 )); then __fvm_l=1; fi
    if (( __fvm_n > __fvm_l )); then __fvm_bar=1; fi
    if (( FV_VIDEO_ASCII )); then __fvm_m=-; fi
    __fvm_h=$(( __fvm_l + 8 )) __fvm_lw=$(( __fvm_w - 4 - __fvm_bar ))
    # (a desktop lower than that: the dialog its height, the rows past it cut)
    if (( __fvm_h > __fvm_sh && __fvm_sh > 0 )); then __fvm_h=$__fvm_sh; fi
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    if (( __fvm_x < 0 )); then __fvm_x=0; fi
    __fvm_nw=$(( __fvm_lw * 3 / 5 ))
    if (( __fvm_nw < 2 )); then __fvm_nw=2; fi
    __FMFV_err=()
    for (( __fvm_k = 0; __fvm_k < __fvm_n; __fvm_k++ )); do
        __fvm_s=${__FV_FM_EP[__fvm_k]##*/}
        fv.fm._nm "${__fvm_s:-${__FV_FM_EP[__fvm_k]}}" "$__fvm_nw"
        __fvm_s=$REPLY __fvm_c=$RESULT
        if (( __fvm_c > __fvm_nw )); then __fvm_c=$__fvm_nw; fi
        __fvm_c=$(( __fvm_lw - __fvm_c - 3 ))
        if (( __fvm_c < 2 )); then __fvm_c=2; fi
        __fvm_d=${__FV_FM_ET[__fvm_k]-}
        fv.fm._nm "${__fvm_d:-${__FV_FM_EM[__fvm_k]:-failed}}" "$__fvm_c"
        __FMFV_err+=("$__fvm_s $__fvm_m $REPLY")
    done
    __fvm_c=$(( ${2:-0} - __fvm_n ))
    if (( __fvm_c < 0 )); then __fvm_c=0; fi
    printf -v __fvm_s '%s %d of %d; %d failed' "$1" "$__fvm_c" "${2:-0}" "$__fvm_n"
    fv.views._newReserved "$FV_DESKTOP" fmerr TFmErrors "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" Errors || return 2
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" sum TStaticText 2 2 "$(( __fvm_w - 2 ))" 3 "$__fvm_s" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    if (( __fvm_bar )); then
        fv.views._newReserved "$__fvm_d" listbar TScrollBar "$(( __fvm_w - 3 ))" 4 "$(( __fvm_w - 2 ))" "$(( 4 + __fvm_l ))" || :
        __fvm_b=$RESULT
        fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fi
    fv.views._newReserved "$__fvm_d" list TListBox 2 4 "$(( __fvm_w - 2 - __fvm_bar ))" "$(( 4 + __fvm_l ))" 1 "$__fvm_b" || :
    __fvm_b=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fv.dialogs.newList "$__fvm_b" __FMFV_err || :
    __fvm_x=$(( (__fvm_w - 10) / 2 )) __fvm_y=$(( __fvm_l + 5 ))
    if (( ${#__FV_FM_EH[@]} )); then
        __fvm_x=$(( (__fvm_w - 28) / 2 ))
        fv.views._newReserved "$__fvm_d" retry TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 16 ))" "$(( __fvm_y + 2 ))" '~R~etry failed' cmYes "$FV_BF_NORMAL" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
        __fvm_x=$(( __fvm_x + 18 ))
    fi
    fv.views._newReserved "$__fvm_d" close TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 10 ))" "$(( __fvm_y + 2 ))" '~C~lose' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    case ${RESULT-} in cmOK) __fvm_r=0 ;; cmYes) __fvm_r=1 ;; esac
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    return "$__fvm_r"
}

# TFmErrors.HandleEvent — Ctrl+C closes it as Esc does (EndModal cmCancel:
# §7.3, Q14), else TDialog's (Enter is the default button, Close)
fv.fm._eEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_KEY" = kbCtrlC ]; then
        fv.views._virt "$1" EndModal cmCancel || :
        fv.views.clearEvent "$1"
        return 0
    fi
    fv.dialogs._dlgEvent "$@"
}

# ---- delete (stage 17, PLAN §6.2 S1 S2 S7 S8, §6.7, §6.8, §6.9, §5.5) -------------------------
# F8's engine (fv.fm._delete calls it after the questions), on the job runner
# (stage 15) and the error list (stage 16):
#
#   fv.fm.delItems ITEMS [REF [KINDS [YES]]]
#
# ITEMS (an array by name; not __fvm…: fv.fm._mname) the absolute paths to
# delete, each an entry of a folder: the panel's folder joined with a name
# (fv.fm._join, S1), never a trailing `/` (S2). REF the folder they must lie
# in: a path, or FDP/FD (/dev/fd/FD) of one the caller holds open
# (fv.fm._delete: the folder as it was when the question was asked); '' no
# such check (and no pinning: 4.). KINDS (an array by name, ITEMS' indexes):
# each item's kind as the question saw it (the panel's) — d a real folder
# (non-empty, or not readable: the X10 question was asked), e a real folder
# that was empty (no X10 question: it must still be empty), l a link, f
# anything else; '' not checked. YES (an array by name, ITEMS' indexes): ''
# or FDP/FD, a folder held open whose mount question (3.) was answered Yes —
# it holds only while the item is still that very folder (`-ef`).
#
# 1. The re-check (fv.fm._delChk), per item: a path of an entry (absolute,
#    no trailing `/`, its name not `.` or `..`); still there (-e or -L; gone:
#    "it is no longer there", §5.5); its folder (the path less its last
#    component, textually) -ef REF — a folder renamed and replaced, or a link
#    on the path retargeted, is not; inside the jail (S8: fv.fm._jail's
#    answers, the folder walked once per folder, FM-N2); not a root
#    (tpath.isRoot) and, a real folder, not REF's folder nor one of its
#    physical ancestors (S7, fv.fm._kc's list); the kind KINDS says (an item
#    swapped for a link, a link or a file for a folder, an empty folder
#    filled, after the question). Refused: never run, errAdd with the reason,
#    and never retried (the Retry hook lists it again, 6.). Run before the
#    scan and again right before the batches (a swap while the scan or a
#    question ran).
# 2. The pre-scan (jobScan with the items' folder as TOP: the counts; JX 1
#    another device under an item, 2 the item itself on another device than
#    its folder — a mount point —, '' not known: a scan whose TOP batch
#    failed, a batch whose item records do not match its items, no device
#    source), the box `Scanning…`. Cancelled: rc 1, every item not refused
#    listed `not deleted (cancelled)` (critic L2: the box counts none
#    deleted). The devices: find's -printf %D, else (macOS, FreeBSD,
#    busybox) per item `find -P PATH -exec stat -c|-f %d {} +` — the stat
#    fv.fm._delRx proved (JSD) —, else none.
# 3. The mount question (§6.7, critic H2): each item JX marks asks
#    (fv.fm._ask, No the default) `Folder D holds a mount point (another file
#    system): what is on it may be deleted too. Delete it?` (`is a mount
#    point` for JX 2), whatever the flag below: an rm that takes the flag
#    may ignore it (uutils), and BSD's -x does not stop at an operand that is
#    itself a mount point. JX '' asks `kfm cannot tell whether folder D is or
#    holds a mount point …` for an item that is a real folder (not an `e`
#    one: rmdir below), whatever the flag; fv.fm._delete puts the same note
#    under the first question when there is no device source. No skips it
#    (not listed, not counted), Yes deletes it, Esc ends the delete (rc 1,
#    the rest listed `not deleted (cancelled)`). Then the flags, probed
#    once a session (fv.fm._delRx; one that ended `?` again at the next F8):
#    `--one-file-system` (GNU) or `-x` (BSD), which keep rm on the item's
#    file system, and GNU's `--preserve-root=all`, which refuses an item that
#    is itself a mount point: a second belt. Not detected (a known limit): a
#    bind mount of the same file system (the same device).
# 4. The batches: `rm -rf [FLAG] [--preserve-root=all] -- NAMES…`, and
#    `rmdir -- NAMES…` for the `e` items (empty at the question: one filled
#    since stays, critic L1), through jobSplit and jobAdd -w (the scan's
#    entries) and jobRun: the box `Deleting…`, `n of N` (entries, a batch at
#    a time: no -v, whose output the Windows runtimes would read a byte a
#    syscall). With REF each batch runs in the held folder (jobAdd -c:
#    fv.fm._jcd — cd -P to the folder's path, `-ef` the held fd, else the
#    batch is not run) over `./NAME` operands (critic M1: the folder's path
#    swapped between batches deletes nothing elsewhere); the Windows
#    runtimes resolve `./NAME` through the working folder's path, so there
#    the batch holds its operands open, which makes Windows refuse to rename
#    the folder, and an operand that cannot be held (a link, no read right)
#    runs in a batch of its own (critic H1), checked right before it. What
#    is left there (a known limit): the time between that check and the
#    unlink of such an operand, or of a batch's last held one. No staging
#    folder: nothing is written. Cancel (Esc, Ctrl+C, [Cancel]: stage 15)
#    kills the running rm: what it deleted is gone, the rest stays (DNOTE).
# 5. The file system decides (§6.7): while the folder's path is still the
#    held folder, each item still there after the job (-e or -L) is
#    errAdd-ed — `not deleted (cancelled)` after a cancel, else `is a mount
#    point` / `holds a mount point` where JX marked it, else `not deleted` —,
#    rm's message attached for display only (FM-N3: errAdd's JL index,
#    `./NAME` too). Once the path is not the held folder no status says an
#    item went (critic H1): each is `not checked: its folder moved during the
#    delete`, or `not deleted: its folder is no longer the one it was asked
#    in` where its batch was refused (125). jobEnd always.
# 6. Both panels read again (§6.9; fv.fm._reread, as F7 and the command line
#    do: the focus on the same name, else on the row it was on — the next
#    name —, the marks on the names still there), then errEnd `Deleted D of
#    T` (T: the items less those a No skipped) — after a cancelled scan or an
#    Esc too, for the refusals — with the Retry hook `fv.fm._delRetry REF
#    (PATH KIND YES)…`: per failed item its kind (KINDS') and its Yes, or for
#    a refused one `x` and the reason (listed again, not retried). A retry is
#    the delete again, every check again; a Yes still holds while its fd is
#    open: the outermost delItems (EIN 0) closes the fds of its Yes answers
#    (DYF) at its end and drops them from the hook (a later retry asks).
#
# rc 0 it ran (the list holds every failure); 1 nothing deleted — the scan
# cancelled, Esc on a mount question (the refusals listed); 2 a bad call,
# nothing run (ITEMS, KINDS or YES not a name, a job open); 3 cancelled while
# deleting (the list holds every item still there). Without a live
# application (tests) the same, but no box and no question (fv.fm._ask: Esc)
# and errEnd keeping the list. Forks: the runner's (the scan's finds, the
# batches' rm), fv.fm._delRx's once a session (fv.fm._jtool)

# fv.fm.delItems ITEMS [REF [KINDS [YES]]] — see above. Its __fvmd_* locals
# are fv.fm._delChk's input and output (dynamic scope)
fv.fm.delItems() {
    local __fvmd_ref=${2-} __fvm_r=0 __fvm_k __fvm_j __fvm_i __fvm_w __fvm_p __fvm_t __fvm_q __fvm_g='' __fvm_cx=0 __fvm_s=0
    local __fvm_hf='' __fvm_own=0 __fvm_out=0 __fvm_d='' __fvm_top='' __fvm_y __fvm_fs=1 __fvm_n
    local -a __fvmd_it=() __fvmd_kd=() __fvmd_ok=() __fvm_sc=() __fvm_jx=() __fvm_je=() __fvm_yr=() __fvm_pre=() __fvm_a=() __fvm_o=()
    local -a __fvm_bi=() __fvm_hk=() __fvm_gr=() __fvm_sk=() __fvm_ss=()
    local -A __fvmd_rf=() __fvm_ix=()
    local __fvm_wr=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if ! fv.fm._mname "${1-}" || { [[ -n ${3-} ]] && ! fv.fm._mname "$3"; } || { [[ -n ${4-} ]] && ! fv.fm._mname "$4"; }; then return 2; fi
    if fv.fm._jbusy; then return 2; fi
    local -n __fvm_ia=$1
    if [[ -n ${3-} ]]; then local -n __fvm_ka=$3; else local -a __fvm_ka=(); fi
    if [[ -n ${4-} ]]; then local -n __fvm_ya=$4; else local -a __fvm_ya=(); fi
    for __fvm_k in "${!__fvm_ia[@]}"; do __fvmd_it+=("${__fvm_ia[__fvm_k]}") __fvmd_kd+=("${__fvm_ka[__fvm_k]-}") __fvm_yr+=("${__fvm_ya[__fvm_k]-}"); done
    # (a retry runs inside the outermost call's errEnd: that call owns DYF)
    if (( ! __FV_FM_EIN )); then __fvm_out=1; fi
    __fvm_t=${#__fvmd_it[@]}
    fv.fm.errNew
    # (REF held: an fd of the caller's, else one of ours, -ef REF or none)
    if [[ -n $__fvmd_ref ]]; then
        if fv.fm._heldNum "$__fvmd_ref"; then __fvm_hf=$REPLY
        else fv.fm._hold "$__fvmd_ref"; __fvm_hf=$REPLY; if [[ -n $__fvm_hf ]]; then __fvm_own=1; fi; fi
    fi
    __fvmd_ok=(${__fvmd_it[@]+"${!__fvmd_it[@]}"})
    fv.fm._delChk
    # (names longer than the runtime's: after the others, fv.fm._lgDel)
    local -a __fvml_k=()
    for __fvm_k in ${__fvmd_ok[@]+"${__fvmd_ok[@]}"}; do if fv.fm._lgIs "${__fvmd_it[__fvm_k]}"; then __fvml_k+=("$__fvm_k"); else __fvm_o+=("$__fvm_k"); fi; done
    __fvmd_ok=(${__fvm_o[@]+"${__fvm_o[@]}"}) __fvm_o=()
    if (( ${#__fvmd_ok[@]} )); then
        # (the flags and the device reader, probed once a session: before the job, never in a poll)
        fv.fm._delRx || :
        fv.fm.jobNew Delete || return 2
        fv.fm._jbsay "Deleting$__FV_FM_DOTS"
        for __fvm_k in "${__fvmd_ok[@]}"; do __fvm_sc+=("${__fvmd_it[__fvm_k]}"); done
        # (the items' folder — one with REF: they all are its entries — for the batches and TOP)
        if [[ -n $__fvmd_ref ]]; then
            __fvm_d=${__fvmd_it[__fvmd_ok[0]]%/*}
            if [[ -z $__fvm_d ]]; then __fvm_d=/; elif [[ $__fvm_d == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]: ]]; then __fvm_d+=/; fi
            __fvm_top=${__fvm_d%/}/.
        fi
        __fvm_q=0
        fv.fm.jobScan -d "$__FV_FM_JSD" __fvm_sc "$__fvm_top" || __fvm_q=$?
        if (( __fvm_q )); then fv.fm.jobEnd || :; __fvm_r=1; fi
        # (the scan's answers by item, ITEMS' index: the list shrinks below)
        for (( __fvm_j = 0; __fvm_r == 0 && __fvm_j < ${#__fvmd_ok[@]}; __fvm_j++ )); do
            __fvm_k=${__fvmd_ok[__fvm_j]}
            __fvm_jx[__fvm_k]=${__FV_FM_JX[__fvm_j]-} __fvm_je[__fvm_k]=${__FV_FM_JE[__fvm_j]:-1}
        done
        # (the mount question, flag or not: a Yes held by its fd while the item is that folder;
        # JX '' — not known — asks for a real folder rm -rf would go into, not for an `e` one: rmdir)
        for (( __fvm_j = 0; __fvm_r == 0 && __fvm_j < ${#__fvmd_ok[@]}; __fvm_j++ )); do
            __fvm_k=${__fvmd_ok[__fvm_j]} __fvm_p=${__fvmd_it[__fvmd_ok[__fvm_j]]}
            if [ "${__fvm_jx[__fvm_k]}" = 0 ]; then __fvm_o+=("$__fvm_k"); continue; fi
            if [[ -z ${__fvm_jx[__fvm_k]} ]] && { [ "${__fvmd_kd[__fvm_k]}" = e ] || [[ -L $__fvm_p || ! -d $__fvm_p ]]; }; then __fvm_o+=("$__fvm_k"); continue; fi
            if [[ -n ${__fvm_yr[__fvm_k]} ]] && fv.fm._heldp "$__fvm_p" "${__fvm_yr[__fvm_k]}"; then __fvm_o+=("$__fvm_k"); continue; fi
            __fvm_yr[__fvm_k]=''
            fv.fm._nm "${__fvm_p##*/}" 40
            case ${__fvm_jx[__fvm_k]} in
                2) __fvm_w="Folder $REPLY is a mount point (another file system): what is on it may be deleted too. Delete it?" ;;
                1) __fvm_w="Folder $REPLY holds a mount point (another file system): what is on it may be deleted too. Delete it?" ;;
                *) __fvm_w="kfm cannot tell whether folder $REPLY is or holds a mount point (another file system): what is on it would be deleted too. Delete it?" ;;
            esac
            __fvm_q=0
            fv.fm._ask Delete "$__fvm_w" || __fvm_q=$?
            if (( __fvm_q == 2 )); then fv.fm.jobEnd || :; __fvm_r=1; break; fi
            if (( __fvm_q )); then __fvm_s=$(( __fvm_s + 1 )) __fvm_sk[__fvm_k]=1; continue; fi
            fv.fm._hold "$__fvm_p"
            if [[ -n $REPLY ]]; then __FV_FM_DYF+=("$REPLY"); fv.fm._heldRef "$REPLY"; __fvm_yr[__fvm_k]=$REPLY; fi
            __fvm_o+=("$__fvm_k")
        done
        # (nothing run — the scan cancelled, Esc —: what passed the re-check and was not skipped by No is listed, for a Retry: critic L2)
        if (( __fvm_r )); then
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]}
                if [[ -n ${__fvm_sk[__fvm_k]-} ]] || ! [[ -e $__fvm_p || -L $__fvm_p ]]; then continue; fi
                fv.fm.errAdd "$__fvm_p" 'not deleted (cancelled)'
            done
        else
            __fvmd_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
            fv.fm._delRx || :
            __fvm_g=$__FV_FM_JRX
            if [[ $__fvm_g == [-?] ]]; then __fvm_g=''; fi
            fv.fm._delChk
        fi
        if (( ! __fvm_r && ${#__fvmd_ok[@]} )); then
            __fvm_pre=(rm -rf)
            if [[ -n $__fvm_g ]]; then __fvm_pre+=("$__fvm_g"); fi
            if [[ -n $__FV_FM_JRP && $__FV_FM_JRP != - ]]; then __fvm_pre+=("$__FV_FM_JRP"); fi
            __fvm_pre+=(--)
            # (the groups: 0 rm, 1 rmdir — an `e` item, a folder empty at the question: rmdir leaves it
            # if it was filled since (critic L1) —, batched; pinned on the Windows runtimes, an operand
            # that cannot be held open runs alone, 2 rm, 3 rmdir (critic H1: a batch of operands none of
            # which is held would not stop a rename of the folder halfway))
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]} __fvm_n=0
                if [ "${__fvmd_kd[__fvm_k]}" = e ]; then __fvm_n=1; fi
                if [[ -n $__fvm_hf ]] && (( __fvm_wr )) && ! { [[ ! -L $__fvm_p && -r $__fvm_p ]] && [[ -f $__fvm_p || ( -d $__fvm_p && -x $__fvm_p ) ]]; }; then __fvm_n=$(( __fvm_n + 2 )); fi
                __fvm_gr[__fvm_k]=$__fvm_n
            done
            for __fvm_i in 0 1 2 3; do
                __fvm_sc=() __fvm_o=()
                for __fvm_k in "${__fvmd_ok[@]}"; do
                    if ! [ "${__fvm_gr[__fvm_k]}" = "$__fvm_i" ]; then continue; fi
                    __fvm_p=${__fvmd_it[__fvm_k]}
                    if [[ -n $__fvm_hf ]]; then __fvm_p=./${__fvm_p##*/}; fi
                    __fvm_sc+=("$__fvm_p") __fvm_o+=("$__fvm_k")
                done
                if (( ! ${#__fvm_o[@]} )); then continue; fi
                # (each batch's first index into _o, then its length)
                if (( __fvm_i < 2 )); then fv.fm.jobSplit __fvm_sc; __fvm_ss=("${__FV_FM_JSP[@]}")
                else __fvm_ss=("${!__fvm_o[@]}" "${#__fvm_o[@]}"); fi
                for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_ss[@]}; __fvm_j++ )); do
                    __fvm_a=("${__fvm_pre[@]}") __fvm_w=0
                    if (( __fvm_i % 2 )); then __fvm_a=(rmdir --); fi
                    fv.fm._jcount
                    for (( __fvm_y = __fvm_ss[__fvm_j]; __fvm_y < __fvm_ss[__fvm_j + 1]; __fvm_y++ )); do
                        __fvm_a+=("${__fvm_sc[__fvm_y]}") __fvm_w=$(( __fvm_w + __fvm_je[__fvm_o[__fvm_y]] )) __fvm_bi[__fvm_o[__fvm_y]]=$REPLY
                    done
                    if [[ -n $__fvm_hf ]]; then fv.fm.jobAdd -w "$__fvm_w" -c "$__fvm_d" "$__fvm_hf" -- "${__fvm_a[@]}" || :
                    else fv.fm.jobAdd -w "$__fvm_w" -- "${__fvm_a[@]}" || :; fi
                done
            done
            __fvm_q=0
            fv.fm.jobRun || __fvm_q=$?
            if (( __fvm_q == 1 )); then __fvm_cx=1; fi
            # (the file system says what is left: through the folder's path while it is the held one;
            # once it is not, no status says an item went: each is `not checked` (critic H1), or, its
            # batch refused (125), `not deleted`)
            if [[ -n $__fvm_hf ]] && ! fv.fm._held "$__fvm_d" "$__fvm_hf"; then __fvm_fs=0; fi
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]}
                if (( ! __fvm_fs )); then
                    __fvm_w='not checked: its folder moved during the delete'
                    if [ "${__FV_FM_JRC[${__fvm_bi[__fvm_k]}]-}" = 125 ]; then __fvm_w='not deleted: its folder is no longer the one it was asked in'; fi
                elif ! [[ -e $__fvm_p || -L $__fvm_p ]]; then continue
                elif (( __fvm_cx )); then __fvm_w='not deleted (cancelled)'
                elif [ "${__fvm_jx[__fvm_k]-}" = 2 ]; then __fvm_w='is a mount point'
                elif [ "${__fvm_jx[__fvm_k]-}" = 1 ]; then __fvm_w='holds a mount point'
                else __fvm_w='not deleted'; fi
                fv.fm.errAdd "$__fvm_p" "$__fvm_w"
                fv.fm._delEt "$__fvm_p"
            done
        fi
        if (( ! __fvm_r )); then fv.fm.jobEnd || :; fi
    fi
    if (( ${#__fvml_k[@]} )); then
        if (( __fvm_r || __fvm_cx )); then for __fvm_k in "${__fvml_k[@]}"; do fv.fm.errAdd "${__fvmd_it[__fvm_k]}" 'not deleted (cancelled)'; done
        else fv.fm._lgDel || __fvm_cx=1; fi
    fi
    # (the hook: per row its kind and Yes, a refusal `x` and its reason)
    for __fvm_k in "${!__fvmd_it[@]}"; do if [[ -z ${__fvm_ix[k${__fvmd_it[__fvm_k]}]+x} ]]; then __fvm_ix[k${__fvmd_it[__fvm_k]}]=$__fvm_k; fi; done
    for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
        if [[ -n ${__fvmd_rf[k$__fvm_p]+x} ]]; then __fvm_hk+=("$__fvm_p" x "${__fvmd_rf[k$__fvm_p]}"); continue; fi
        __fvm_n=${__fvm_ix[k$__fvm_p]-}
        if [[ -z $__fvm_n ]]; then continue; fi
        __fvm_hk+=("$__fvm_p" "${__fvmd_kd[__fvm_n]}" "${__fvm_yr[__fvm_n]}")
    done
    fv.fm.errRetry fv.fm._delRetry "$__fvmd_ref" ${__fvm_hk[@]+"${__fvm_hk[@]}"} || :
    for __fvm_i in 0 1; do if [[ -n ${__FV_FM_D[__fvm_i]-} ]]; then fv.fm._reread "$__fvm_i"; fi; done
    fv.fm.errEnd Deleted "$(( __fvm_t - __fvm_s ))"
    if (( __fvm_out )); then fv.fm._delYdrop; fi
    if (( __fvm_own )); then exec {__fvm_hf}<&-; fi
    if (( __fvm_cx )); then __fvm_r=3; fi
    return "$__fvm_r"
}

# fv.fm._delYdrop — the end of the outermost delete: the fds DYF holds (its
# Yes answers) closed, and the Retry hook's Yes fields emptied (FDP/FD would
# name whatever that fd is next): a later retry asks again
fv.fm._delYdrop() {
    local __fvm_f __fvm_k
    for __fvm_f in ${__FV_FM_DYF[@]+"${__FV_FM_DYF[@]}"}; do exec {__fvm_f}<&-; done
    __FV_FM_DYF=()
    if [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ]; then
        for (( __fvm_k = 2; __fvm_k + 2 < ${#__FV_FM_EH[@]}; __fvm_k += 3 )); do
            if ! [ "${__FV_FM_EH[__fvm_k + 1]}" = x ]; then __FV_FM_EH[__fvm_k + 2]=''; fi
        done
    fi
}

# fv.fm._hold PATH — REPLY = an fd open on PATH (read-only) that is PATH,
# else '' (none could be opened, or it is not PATH here: the fd closed).
# Where FDP/FD names what the fd holds (JFD 1: Linux, the Windows runtimes,
# FreeBSD with fdescfs) `-ef` FDP/FD tells, now and later (fv.fm._held).
# Where it does not (JFD 0: macOS' /dev/fd for a folder, FreeBSD without
# fdescfs) a folder's physical path at this moment is kept instead (HP[FD],
# tpath.getPhysicalPath), and fv.fm._held compares a later path's with it: a path
# swapped for a link to elsewhere — or with a link on it — is refused; a
# folder replaced by another real one at the same physical path is not (a
# known limit there). No fork
fv.fm._hold() {
    local __fvm_f='' RESULT
    REPLY=''
    { exec {__fvm_f}<"$1"; } 2>/dev/null || return 0
    unset "__FV_FM_HP[$__fvm_f]"
    if [[ $__FV_FM_FDP/$__fvm_f -ef $1 ]]; then REPLY=$__fvm_f; return 0; fi
    fv.fm._jfd
    if (( ! __FV_FM_JFD )) && [[ -d $1 ]] && tpath.getPhysicalPath "$1" >/dev/null; then __FV_FM_HP[$__fvm_f]=$RESULT REPLY=$__fvm_f; return 0; fi
    REPLY=''
    exec {__fvm_f}<&-
}

# fv.fm._held PATH FD — rc 0 when PATH is the folder fd FD holds
# (fv.fm._hold's): `-ef` FDP/FD, or where HP[FD] is kept, PATH a folder whose
# physical path is HP[FD]. REPLY kept
fv.fm._held() {
    local __fvm_k=1 RESULT
    if [[ -z ${__FV_FM_HP[$2]+x} ]]; then [[ $1 -ef $__FV_FM_FDP/$2 ]]; return; fi
    if [[ -d $1 ]] && tpath.getPhysicalPath "$1" >/dev/null && [ "$RESULT" = "${__FV_FM_HP[$2]}" ]; then __fvm_k=0; fi
    return "$__fvm_k"
}

# fv.fm._heldAt FD — REPLY = the path that a folder is compared with (`-ef`) to
# tell whether it is the one the fd FD holds (fv.fm._hold's): HP[FD], where that is
# kept, else FDP/FD. For who cannot give fv.fm._held a path: `.` in a batch's process
fv.fm._heldAt() { REPLY=${__FV_FM_HP[$1]-$__FV_FM_FDP/$1}; }

# fv.fm._heldRef FD — REPLY = FDP/FD: the word that stands for the held fd FD where a path
# goes (a REF of fv.fm._heldp, of the engines). fv.fm._heldNum REF — REPLY = that FD;
# rc 1, REPLY kept: REF is no such word
fv.fm._heldRef() { REPLY=$__FV_FM_FDP/$1; }
fv.fm._heldNum() {
    if [[ $1 == "$__FV_FM_FDP"/* && -n ${1##*/} && ${1##*/} != *[!0123456789]* ]]; then REPLY=${1##*/}; else return 1; fi
}

# fv.fm._heldFd — rc 0: FDP/FD names what the fd FD holds here, a folder too
# (JFD: fv.fm._jfd). REPLY kept
fv.fm._heldFd() { fv.fm._jfd; (( __FV_FM_JFD )); }

# fv.fm._heldp PATH REF — fv.fm._held for a REF of the form FDP/FD, else
# `-ef` REF. REPLY kept
fv.fm._heldp() {
    local REPLY
    if fv.fm._heldNum "$2"; then fv.fm._held "$1" "$REPLY"; return; fi
    [[ $1 -ef $2 ]]
}

# fv.fm._jfd — JFD: whether FDP/N is what fd N holds, a folder too (an fd
# on `/`, `-ef`), probed once a session; 0 not (fv.fm._hold then keeps
# physical paths)
fv.fm._jfd() {
    local __fvm_f=''
    if [[ -n $__FV_FM_JFD ]]; then return 0; fi
    __FV_FM_JFD=0
    { exec {__fvm_f}</; } 2>/dev/null || return 0
    if [[ $__FV_FM_FDP/$__fvm_f -ef / ]]; then __FV_FM_JFD=1; fi
    exec {__fvm_f}<&-
}

# fv.fm._delEt PATH — the row of PATH without a tool's message: the message
# that names `./NAME` (a pinned batch's operand) taken (fv.fm.errAdd's rule)
fv.fm._delEt() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i=${__FV_FM_EPX[k$1]-} __fvm_n=./${1##*/} __fvm_j
    if [[ -z $__fvm_i || -n ${__FV_FM_ET[__fvm_i]} ]]; then return 0; fi
    __fvm_n=${__fvm_n//[[:cntrl:]]/?}
    __fvm_j=${__FV_FM_EX[k$__fvm_n]-}
    if [[ -n $__fvm_j ]]; then __FV_FM_ET[__fvm_i]=${__FV_FM_JL[__fvm_j]##*': '}; fi
}

# fv.fm._delChk — the re-check (1. above) of the items __fvmd_ok lists
# (indexes into __fvmd_it; __fvmd_kd, __fvmd_ref: fv.fm.delItems' locals, by
# dynamic scope): those that pass stay in __fvmd_ok, in order; each other is
# errAdd-ed with its reason (fv.fm._delWhy) and noted in __fvmd_rf (`k` +
# its path). Once per folder (an item's path less its last component): the
# -ef REF, the jail's walk (FM-N2), the S7 list (the folder's physical
# ancestors, the drive roots, `/`: as fv.fm._kc; a walk that
# does not reach a root keeps every real folder). Per item a few stats (a
# glob for an `e` kind). No fork
fv.fm._delChk() {
    local __fvm_k __fvm_p __fvm_n __fvm_f __fvm_w __fvm_x __fvm_e __fvm_j='' __fvm_cf='' __fvm_cr=0
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_wr=0 __fvm_r __fvm_ds='' RESULT
    local -a __fvm_o=() __fvm_an=() __fvm_dr=()
    local -A __fvm_fe=() __fvm_jd=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if [[ -n ${KFM_JAIL+x} ]] && fv.fm._jailOk; then __fvm_j=$REPLY; fi
    for __fvm_k in ${__fvmd_ok[@]+"${__fvmd_ok[@]}"}; do
        __fvm_p=${__fvmd_it[__fvm_k]} __fvm_w=''
        __fvm_n=${__fvm_p##*/}
        if ! [[ $__fvm_p == /* ]] && ! { (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]:/* ]]; }; then __fvm_w=path
        elif [[ $__fvm_p == */ ]]; then __fvm_w=slash
        elif [ "$__fvm_n" = . ] || [ "$__fvm_n" = .. ]; then __fvm_w=dots
        elif ! [[ -e $__fvm_p || -L $__fvm_p ]] && ! fv.fm._lgIs "$__fvm_p"; then __fvm_w=gone
        else
            __fvm_f=${__fvm_p%/*}
            if [[ -z $__fvm_f ]]; then __fvm_f=/; elif [[ $__fvm_f == ["$__fvm_l"]: ]]; then __fvm_f+=/; fi
            # (still in the folder the question was asked in)
            if [[ -n $__fvmd_ref ]]; then
                if [[ -z ${__fvm_fe[k$__fvm_f]+x} ]]; then
                    __fvm_fe[k$__fvm_f]=0
                    if fv.fm._heldp "$__fvm_f" "$__fvmd_ref"; then __fvm_fe[k$__fvm_f]=1; fi
                fi
                if [ "${__fvm_fe[k$__fvm_f]}" = 0 ]; then __fvm_w=moved; fi
            fi
            # (S8: fv.fm._jail's answers — the last component never followed —, the walk once a folder)
            if [[ -z $__fvm_w && -n ${KFM_JAIL+x} ]]; then
                fv.fm._jailc "$__fvm_p"
                __fvm_w=$REPLY
            fi
            # (S7: a root; a real folder that holds the folder the items are in)
            if [[ -z $__fvm_w ]]; then
                __fvm_r=0
                tpath.isRoot "$__fvm_p" || __fvm_r=$?
                if (( __fvm_r != 1 )); then __fvm_w=keep; fi
            fi
            if [[ -z $__fvm_w && -d $__fvm_p && ! -L $__fvm_p ]]; then
                if [[ -z $__fvm_ds ]]; then
                    __fvm_ds=0
                    tpath.driveRoots __fvm_dr || __fvm_ds=$?
                fi
                if ! [ "$__fvm_cf" = "k$__fvm_f" ]; then
                    __fvm_cf=k$__fvm_f __fvm_an=() __fvm_cr=$__fvm_ds
                    tpath.physicalAncestors "$__fvm_f" __fvm_an || __fvm_cr=$?
                    __fvm_an+=(${__fvm_dr[@]+"${__fvm_dr[@]}"} /)
                fi
                if (( __fvm_cr != 0 )); then __fvm_w=keep
                else
                    for __fvm_e in "${__fvm_an[@]}"; do if [[ $__fvm_p -ef $__fvm_e ]]; then __fvm_w=keep; break; fi; done
                fi
            fi
            # (the kind the question saw: d a real folder, e one that was empty, l a link, f anything else)
            if [[ -z $__fvm_w && -n ${__fvmd_kd[__fvm_k]-} ]] && ! fv.fm._lgIs "$__fvm_p"; then
                if [[ -L $__fvm_p ]]; then __fvm_x=l; elif [[ -d $__fvm_p ]]; then __fvm_x=d; else __fvm_x=f; fi
                if [ "$__fvm_x" = d ] && [ "${__fvmd_kd[__fvm_k]}" = e ] && fv.fm._mt "$__fvm_p"; then __fvm_x=e; fi
                if ! [ "$__fvm_x" = "${__fvmd_kd[__fvm_k]}" ]; then __fvm_w=kind; fi
            fi
        fi
        if [[ -z $__fvm_w ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        fv.fm._delWhy "$__fvm_w" "$__fvm_p"
        fv.fm.errAdd "$__fvm_p" "$REPLY"
        __fvmd_rf[k$__fvm_p]=$REPLY
    done
    __fvmd_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._jailc PATH — fv.fm._jail's answer for many PATHs, the walk once a
# folder (FM-N2): REPLY '' inside, else its word. The caller's __fvm_j is the
# jail (fv.fm._jailOk's REPLY; '' a bad one: fv.fm._jailD says so) and its
# assoc __fvm_jd the folders walked. KFM_JAIL is set
fv.fm._jailc() {
    local __fvm_c='' __fvm_x RESULT
    if [[ -n $1 ]]; then
        tpath.getRuntimePath "$1" >/dev/null || { REPLY=path; return 0; }
        __fvm_c=$RESULT
    fi
    __fvm_x=${__fvm_c##*/}
    if [[ -z $__fvm_x ]] || [ "$__fvm_x" = . ] || [ "$__fvm_x" = .. ]; then REPLY=dots; return 0; fi
    if [[ -n $__fvm_j ]] && ! [[ -L $__fvm_c ]] && [[ $__fvm_c -ef $__fvm_j ]]; then REPLY=jailroot; return 0; fi
    __fvm_x=.
    if [[ $__fvm_c == */* ]]; then __fvm_x=${__fvm_c%/*}/; fi
    if [[ -z ${__fvm_jd[k$__fvm_x]+x} ]]; then
        if fv.fm._jailD "$__fvm_x"; then __fvm_jd[k$__fvm_x]=''; else __fvm_jd[k$__fvm_x]=${REPLY:-outside}; fi
    fi
    REPLY=${__fvm_jd[k$__fvm_x]}
}

# fv.fm._mt DIR — rc 0: DIR is a folder that can be listed and holds
# nothing (dot names count; GLOBIGNORE set: not known, rc 1). A glob, no fork
fv.fm._mt() {
    local __fvm_f __fvm_s='' __fvm_r=0
    if [[ -n ${GLOBIGNORE-} ]] || ! [[ -d $1 && -r $1 && -x $1 ]]; then return 1; fi
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    for __fvm_f in "$1"/*; do __fvm_r=1; break; done
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
    return "$__fvm_r"
}

# fv.fm._delWhy WORD [PATH] — REPLY = the error list's text for a refusal's word
# (fv.fm._delChk, fv.fm._cpChk; the path checks' words, stage 13), a move's
# own way (fv.fm._cpTxt); with the item's PATH a `gone` that is there, but under
# a name the Windows runtimes have cut, is told as that
fv.fm._delWhy() {
    case $1 in
        gone)
            REPLY='it is no longer there'
            if [[ -n ${2-} ]] && fv.fm._tooLong "$2"; then REPLY=$__FV_FM_LONGNM; fi ;;
        moved) REPLY='refused: its folder is no longer the one it was asked in' ;;
        kind) REPLY='refused: it changed after the question' ;;
        slash) REPLY='refused: a path that ends in /' ;;
        dots) REPLY='refused: . or ..' ;;
        keep) REPLY='refused: a folder that holds this panel, or a root' ;;
        outside) REPLY='refused: it is outside the jail (KFM_JAIL)' ;;
        jail) REPLY='refused: KFM_JAIL is not an absolute path of a folder' ;;
        jailroot) REPLY='refused: it is the jail (KFM_JAIL)' ;;
        notdir) REPLY='refused: its folder is gone' ;;
        itself) REPLY='refused: a folder cannot be copied into itself' ;;
        same) REPLY='refused: a copy onto itself' ;;
        exists) REPLY='already exists in the target' ;;
        file) REPLY='the target has a file (or a link) of that name, not a folder' ;;
        folder) REPLY='the target has a folder of that name' ;;
        other) REPLY='the target has it under another name' ;;
        noread) REPLY='cannot replace: the folder in the target cannot be read' ;;
        nowrite) REPLY='cannot replace: folder not writable' ;;
        device) REPLY='another file system is there in the target: copy into it by itself' ;;
        unknown) REPLY='cannot replace: what is in the target could not be checked' ;;
        many) REPLY='cannot replace: its name in the target could not be checked (too many there that are not ASCII)' ;;
        unsure) REPLY='perhaps not copied: what is in the target now could not be checked' ;;
        readonly) REPLY='it is read-only in the target' ;;
        walk) REPLY='not copied: what it holds could not be read whole' ;;
        late) REPLY='appeared in the target during the copy' ;;
        changed) REPLY='changed in the target during the copy' ;;
        gonedir) REPLY='perhaps not copied: its folder in the target moved in the last step; check it' ;;
        lost) REPLY='not copied: its copy went from the staging folder' ;;
        own) REPLY='refused: a name kfm uses itself while it copies' ;;
        twice) REPLY='not copied: another item has the same name in the target' ;;
        away) REPLY='not copied: the target folder moved during the copy' ;;
        names) REPLY="not copied: its name could not be checked against the other items' names" ;;
        deep) REPLY='refused: too deep to check' ;;
        nofd) REPLY='refused: the target folder cannot be held open' ;;
        nohold) REPLY='refused: its folder cannot be held open' ;;
        rosrc) REPLY='not copied: its folder is not writable' ;;
        holds) REPLY='refused: the folder of that name in the target holds it' ;;
        went) REPLY='it is neither in its folder nor in the target now' ;;
        both) REPLY='perhaps cut short: a part of it may be in its folder only, another in the target only; delete neither before you looked' ;;
        bothf) REPLY='perhaps cut short: its source is whole; what the target has under its name may be a part of it, or another one' ;;
        *) REPLY='refused: a path that cannot be checked' ;;
    esac
    fv.fm._cpTxt '' "$REPLY"
}

# fv.fm._delRetry REF (PATH KIND YES)… LIST — the Retry hook (errRetry;
# stage 16's contract), never weaker than the first run: the paths of LIST
# whose triple has a KIND (`''`, d, e, l, f) are deleted again by
# fv.fm.delItems with REF, their KINDS and their YES (FDP/FD: the Yes holds
# while the item is that folder); a refused one (KIND `x`, YES its reason)
# and one the hook does not know are listed again, never run (a run that
# deleted nothing lists itself what it did not run: fv.fm.delItems). The
# hook it leaves covers every row.
# rc 0 (its list is the whole truth); 1 a bad call (nothing run)
fv.fm._delRetry() {
    local __fvm_k __fvm_p __fvm_n=$#
    if (( __fvm_n < 2 || (__fvm_n - 2) % 3 )); then return 1; fi
    local -n __fvm_rl=${!__fvm_n}
    local -a __fvm_h=() fmdr_i=() fmdr_k=() fmdr_y=() __fvm_x=()
    __fvm_h=("${@:2:__fvm_n - 2}")
    local -A __fvm_ki=()
    for (( __fvm_k = 0; __fvm_k + 2 < ${#__fvm_h[@]}; __fvm_k += 3 )); do __fvm_ki[k${__fvm_h[__fvm_k]}]=$__fvm_k; done
    for __fvm_p in ${__fvm_rl[@]+"${__fvm_rl[@]}"}; do
        __fvm_k=${__fvm_ki[k$__fvm_p]-}
        if [[ -z $__fvm_k ]]; then __fvm_x+=("$__fvm_p" x 'refused: not one this delete asked about')
        elif [ "${__fvm_h[__fvm_k + 1]}" = x ]; then __fvm_x+=("$__fvm_p" x "${__fvm_h[__fvm_k + 2]}")
        else fmdr_i+=("$__fvm_p") fmdr_k+=("${__fvm_h[__fvm_k + 1]}") fmdr_y+=("${__fvm_h[__fvm_k + 2]}"); fi
    done
    if (( ${#fmdr_i[@]} )); then
        fv.fm.delItems fmdr_i "$1" fmdr_k fmdr_y || :
    fi
    if ! [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ]; then fv.fm.errRetry fv.fm._delRetry "$1" || :; fi
    for (( __fvm_k = 0; __fvm_k + 2 < ${#__fvm_x[@]}; __fvm_k += 3 )); do
        __fvm_p=${__fvm_x[__fvm_k]}
        if [ "${__fvm_x[__fvm_k + 1]}" = x ]; then fv.fm.errAdd "$__fvm_p" "${__fvm_x[__fvm_k + 2]}"; fi
        __FV_FM_EH+=("$__fvm_p" "${__fvm_x[__fvm_k + 1]}" "${__fvm_x[__fvm_k + 2]}")
    done
    return 0
}

# fv.fm._delRx [VAR] — the rm flags (JRX, JRP) and, where find has no -printf (JPF
# 0), the stat that reads a device (JSD), probed once a session, before the
# job, never in a poll: in a folder of kfm's own (`.kfm-rx-PID-K`, made by
# mkdir without -p in TMPDIR — an absolute folder — else /tmp, and held
# open, fv.fm._hold: only that very folder is removed at the end — rm -rf,
# else find -depth -delete —, whatever the probe ended with, while it holds
# the mark kfm put in it (`.kfm-id-…`: where the hold is by physical path,
# JFD 0, a folder swapped in at that path has none); one made but not held
# is removed at once by rmdir: none left behind — but one someone else moved
# away, which kfm cannot find), each tool run as a
# batch runs it (fv.fm._jtool: env, never a shell function; the fds closed;
# its output into a file of that folder). JSD: `stat -c %d -- F` (GNU), then
# `stat -f %d -- F` (BSD) on that folder: the first whose status is 0 and
# whose output is one line of digits (1, 2), else 0. JRX: S a folder with a
# file in it, `rm -rf FLAG -- S` for FLAG `--one-file-system` (GNU), then
# `-x` (BSD): the first whose status is 0, whose output is empty and after
# which S is gone; none: `-`. Then the same for `[JRX]
# --preserve-root=all` (GNU: an operand that is itself a mount point is
# refused): JRP, else `-`. rc 1, JRX `?` (unproven: the delete then runs
# without a flag; fv.fm._delete probes again at the next F8, critic L5): no
# folder could be made, or S not (JSD then stays '': not known). VAR given: that
# variable of the caller's in JSD's place ('' to be probed; a move's: fv.fm._cpRun)
fv.fm._delRx() {
    local -n __fvm_dv=${1:-__FV_FM_JSD}
    local __fvm_t=${TMPDIR-} __fvm_p='' __fvm_i __fvm_f __fvm_r __fvm_n=0 __fvm_h='' __fvm_x=0 __fvm_v __fvm_w __fvm_m=.kfm-id-$RANDOM$RANDOM$RANDOM __fvm_pf=0
    if fv.fm._jpf; then __fvm_pf=1; fi
    if [[ -z $__FV_FM_JRX ]]; then __fvm_x=1; fi
    if (( ! __fvm_x )) && { (( __fvm_pf )) || [[ -n $__fvm_dv ]]; }; then [[ $__FV_FM_JRX != '?' ]]; return; fi
    if ! [[ $__fvm_t == /* && -d $__fvm_t ]]; then __fvm_t=/tmp; fi
    for (( __fvm_i = 0; __fvm_i < 16; __fvm_i++ )); do
        if ! [[ -d $__fvm_t ]]; then break; fi
        __FV_FM_NK=$(( __FV_FM_NK + 1 ))
        fv.fm._join "$__fvm_t" ".kfm-rx-$BASHPID-$__FV_FM_NK"
        __fvm_p=$REPLY
        if [[ -e $__fvm_p || -L $__fvm_p ]]; then __fvm_p=''; continue; fi
        if fv.fm._jtool /dev/null mkdir -- "$__fvm_p" && [[ -d $__fvm_p && ! -L $__fvm_p ]]; then
            fv.fm._hold "$__fvm_p"; __fvm_h=$REPLY
            # (made but not held: removed again — rmdir: an empty folder only, never through a link)
            if [[ -z $__fvm_h ]]; then fv.fm._jtool /dev/null rmdir -- "$__fvm_p" || :; fi
            # (a mark of its own inside: where the hold is by physical path — JFD 0 — another folder put at that path has none)
            if [[ -n $__fvm_h ]]; then { : > "$__fvm_p/$__fvm_m"; } 2>/dev/null || :; fi
        fi
        if [[ -z $__fvm_h ]]; then __fvm_p=''; fi
        break
    done
    if [[ -z $__fvm_p ]]; then
        if (( __fvm_x )); then __FV_FM_JRX='?' __FV_FM_JRP=-; fi
        [[ $__FV_FM_JRX != '?' ]]
        return
    fi
    if (( ! __fvm_pf )) && [[ -z $__fvm_dv ]]; then
        __fvm_dv=0
        for __fvm_i in 1 2; do
            __fvm_f=-c __fvm_v='' __fvm_w=''
            if (( __fvm_i == 2 )); then __fvm_f=-f; fi
            if fv.fm._jtool "$__fvm_p/d$__fvm_i" stat "$__fvm_f" %d -- "$__fvm_p" \
                && { IFS= read -r __fvm_v && ! IFS= read -r -d '' __fvm_w; } < "$__fvm_p/d$__fvm_i" \
                && [[ -n $__fvm_v && $__fvm_v != *[!0123456789]* && -z $__fvm_w ]]; then __fvm_dv=$__fvm_i; break; fi
        done
    fi
    for __fvm_f in --one-file-system -x '' --preserve-root=all; do
        if (( ! __fvm_x )); then break; fi
        if [[ -z $__fvm_f ]]; then
            # (the flag known: now --preserve-root=all, after it)
            if [[ -z $__FV_FM_JRX ]] && (( __fvm_n == 2 )); then __FV_FM_JRX=-; fi
            if [[ -z $__FV_FM_JRX ]]; then break; fi
            continue
        fi
        if [[ $__fvm_f != --preserve-root=all && -n $__FV_FM_JRX ]]; then continue; fi
        if ! { fv.fm._jtool /dev/null mkdir -- "$__fvm_p/s" && : > "$__fvm_p/s/f"; } 2>/dev/null; then break; fi
        __fvm_r=0 __fvm_n=$(( __fvm_n + 1 ))
        if [ "$__fvm_f" = --preserve-root=all ] && [[ $__FV_FM_JRX != - ]]; then
            fv.fm._jtool "$__fvm_p/o$__fvm_n" rm -rf "$__FV_FM_JRX" "$__fvm_f" -- "$__fvm_p/s" || __fvm_r=$?
        else fv.fm._jtool "$__fvm_p/o$__fvm_n" rm -rf "$__fvm_f" -- "$__fvm_p/s" || __fvm_r=$?; fi
        if (( ! __fvm_r )) && ! [[ -e $__fvm_p/s || -L $__fvm_p/s || -s $__fvm_p/o$__fvm_n ]]; then
            if [ "$__fvm_f" = --preserve-root=all ]; then __FV_FM_JRP=$__fvm_f; else __FV_FM_JRX=$__fvm_f; fi
        else fv.fm._jtool /dev/null rm -rf -- "$__fvm_p/s" || :; fi
    done
    if (( __fvm_x )); then
        if [[ -z $__FV_FM_JRX ]]; then __FV_FM_JRX='?'; fi
        if [[ -z $__FV_FM_JRP ]]; then __FV_FM_JRP=-; fi
    fi
    if [[ ${__fvm_p##*/} == .kfm-rx-* && -d $__fvm_p && ! -L $__fvm_p && -f $__fvm_p/$__fvm_m && ! -L $__fvm_p/$__fvm_m ]] && fv.fm._held "$__fvm_p" "$__fvm_h"; then fv.fm._jtool /dev/null rm -rf -- "$__fvm_p" || fv.fm._jtool /dev/null find -P "$__fvm_p" -depth -delete || :; fi
    exec {__fvm_h}<&-
    [[ $__FV_FM_JRX != '?' ]]
}

# fv.fm._jtool OUT TOOL ARGS… — TOOL run once, as a batch's tool runs (env:
# never a shell function of that name; LC_ALL=C, MSYS / CYGWIN as there;
# stdin /dev/null; the shell's other fds closed, kproc.closeFds), its
# stdout and stderr into OUT. rc its status. The probes' only fork (one a call)
fv.fm._jtool() {
    local __fvm_o=$1
    shift
    ( kproc.closeFds; exec env LC_ALL=C MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict "$@" </dev/null >"$__fvm_o" 2>&1 )
}

# fv.fm._cdw N TEXT — rc 0 when TEXT (blanks around it ignored) is a lone
# `cd` (Q2: it moves the panel, a child's cd would not): REPLY = the folder
# for panel N, absolute (fv.fm._abs), or '' (`cd -` before any change:
# nothing). The words after `cd` are split and quote-removed first (as bash
# reads them: blanks between words; 'single quoted', "double quoted" with
# \" \\ \$ \` escaped, \X for X outside quotes), then bash's cd rules apply
# to the values: a first word `--` is skipped; no word: $HOME; `-` (quoted
# or not, after `--` too): OLD[N]; a `~` first and unquoted, alone or before
# an unquoted `/`: $HOME there. A relative folder (not `/`, `.`, `..`,
# `./…`, `../…`) is looked up in CDPATH as bash does (each entry, `:`
# apart: an empty one is panel N's folder, a relative one from it; the
# first that is a folder), then from panel N's folder — never from kfm's
# own $PWD. On the Windows runtimes `\` is `/`, and a drive path (C:, C:/…,
# C:\…) or a UNC path (//host…, \\host…) is absolute as it is.
# rc 1 (run as a command): anything else — an option (a value starting with
# `-` before `--`), two words, an expansion or a substitution (an unquoted
# or double-quoted $ or `), a pattern (* ? [ ] { } unquoted), an operator
# (; & | < > ( ) unquoted), a comment (`#` starting a word), `~user`, a `~`
# unquoted elsewhere (bash expands `a=~/x`), `cd ''`, a quote left open,
# $HOME unset or empty where it is needed, a drive-relative C:x
fv.fm._cdw() {
    local __fvm_s=$2 __fvm_w='' __fvm_c __fvm_q='' __fvm_i=0 __fvm_n __fvm_in=0 __fvm_o=0 __fvm_wr=0 __fvm_d __fvm_p
    local __fvm_x=$';&|<>()$`*?[]{}' __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_e='"\$`'
    local -a __fvm_a=()
    __fvm_s=${__fvm_s#"${__fvm_s%%[![:blank:]]*}"} __fvm_s=${__fvm_s%"${__fvm_s##*[![:blank:]]}"}
    if ! [ "${__fvm_s:0:2}" = cd ] || [[ -n ${__fvm_s:2:1} && ${__fvm_s:2:1} != [[:blank:]] ]]; then return 1; fi
    __fvm_s=${__fvm_s:2} __fvm_n=${#__fvm_s}
    # (the words: quote removal, a character at a time)
    while (( __fvm_i < __fvm_n )); do
        __fvm_c=${__fvm_s:__fvm_i:1} __fvm_i=$(( __fvm_i + 1 ))
        if [ "$__fvm_q" = "'" ]; then
            if [ "$__fvm_c" = "'" ]; then __fvm_q=''; else __fvm_w+=$__fvm_c; fi
        elif [ "$__fvm_q" = '"' ]; then
            if [ "$__fvm_c" = '"' ]; then __fvm_q=''
            elif [ "$__fvm_c" = '$' ] || [ "$__fvm_c" = '`' ]; then return 1
            elif [ "$__fvm_c" = '\' ] && [[ -n ${__fvm_s:__fvm_i:1} && $__fvm_e == *"${__fvm_s:__fvm_i:1}"* ]]; then
                __fvm_w+=${__fvm_s:__fvm_i:1} __fvm_i=$(( __fvm_i + 1 ))
            else __fvm_w+=$__fvm_c; fi
        elif [[ $__fvm_c == [[:blank:]] ]]; then
            if (( __fvm_in )); then __fvm_a+=("$__fvm_w"); __fvm_w='' __fvm_in=0; fi
        else
            if (( ! __fvm_in )); then
                __fvm_in=1
                if [ "$__fvm_c" = '#' ]; then return 1; fi
                if [ "$__fvm_c" = '~' ]; then
                    # (a tilde prefix: `~` alone or before `/`; ~user, ~+, ~- run as a command)
                    __fvm_p=${__fvm_s:__fvm_i:1}
                    if [[ -n $__fvm_p && $__fvm_p != / && $__fvm_p != [[:blank:]] ]]; then return 1; fi
                    [[ -n ${HOME-} ]] || return 1
                    __fvm_w=${HOME%/}
                    if [[ -z $__fvm_w && $__fvm_p != / ]]; then __fvm_w=/; fi
                    continue
                fi
            fi
            if [ "$__fvm_c" = "'" ] || [ "$__fvm_c" = '"' ]; then __fvm_q=$__fvm_c
            elif [ "$__fvm_c" = '\' ]; then
                if (( __fvm_i >= __fvm_n )); then return 1; fi
                __fvm_w+=${__fvm_s:__fvm_i:1} __fvm_i=$(( __fvm_i + 1 ))
            elif [ "$__fvm_c" = '~' ] || [[ $__fvm_x == *"$__fvm_c"* ]]; then return 1
            else __fvm_w+=$__fvm_c; fi
        fi
    done
    if [[ -n $__fvm_q ]]; then return 1; fi
    if (( __fvm_in )); then __fvm_a+=("$__fvm_w"); fi
    # (the values: bash's cd)
    if (( ${#__fvm_a[@]} )) && [ "${__fvm_a[0]}" = -- ]; then __fvm_o=1 __fvm_a=("${__fvm_a[@]:1}"); fi
    if (( ${#__fvm_a[@]} > 1 )); then return 1; fi
    if (( ! ${#__fvm_a[@]} )); then
        [[ -n ${HOME-} ]] || return 1
        __fvm_w=$HOME
    else
        __fvm_w=${__fvm_a[0]}
        if [ "$__fvm_w" = - ]; then REPLY=${__FV_FM_OLD[$1]-}; return 0; fi
        if [[ -z $__fvm_w ]] || { (( ! __fvm_o )) && [[ $__fvm_w == -* ]]; }; then return 1; fi
    fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_wr=1
        # (a lone `//`: Cygwin's list of the network's hosts, not a folder)
        if [[ $__fvm_w == [/\\][/\\] ]]; then return 1; fi
        if [[ $__fvm_w == ["$__fvm_l"]: || $__fvm_w == ["$__fvm_l"]:[/\\]* || $__fvm_w == [/\\][/\\][!/\\]* ]]; then
            fv.fm._abs "$__fvm_w"
            return 0
        fi
        if [[ $__fvm_w == ["$__fvm_l"]:* ]]; then return 1; fi
        __fvm_w=${__fvm_w//\\//}
    fi
    if [[ $__fvm_w == /* ]]; then fv.fm._abs "$__fvm_w"; return 0; fi
    __fvm_d=${__FV_FM_D[$1]%/}
    if [[ -n ${CDPATH-} ]] && ! [[ $__fvm_w == . || $__fvm_w == .. || $__fvm_w == ./* || $__fvm_w == ../* ]]; then
        __fvm_s=${CDPATH}:
        while [[ -n $__fvm_s ]]; do
            __fvm_p=${__fvm_s%%:*} __fvm_s=${__fvm_s#*:}
            # (an empty entry: from the panel's folder, as a relative one)
            if ! [[ $__fvm_p == /* ]] && ! { (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]:[/\\]* ]]; }; then __fvm_p=$__fvm_d/$__fvm_p; fi
            if [[ -d ${__fvm_p%/}/$__fvm_w ]]; then fv.fm._abs "${__fvm_p%/}/$__fvm_w"; return 0; fi
        done
    fi
    fv.fm._abs "$__fvm_d/$__fvm_w"
}

# TFmWindow.GetPalette / TFilePanel.GetPalette, TFmBar.GetPalette (funcs)
fv.fm._wPal() { RESULT='8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23'; }
fv.fm._pPal() { RESULT='9 10 11 12 13 14 15 16 8'; }

# TFmWindow.GetTitle MAXSIZE (func) — the Title through fv.fm._lcut (a
# MAXSIZE that is not digits: the Title as it is). REPLY kept
fv.fm._wTitle() {
    local -n __fvm_d=${1}_data
    local __fvm_m=${2-} __fvm_y=${REPLY-}
    RESULT=${__fvm_d[Title]-}
    if [[ -z $__fvm_m || $__fvm_m == *[!0123456789]* || ${#__fvm_m} -gt 9 ]]; then return 0; fi
    fv.fm._lcut "$RESULT" "$(( 10#$__fvm_m ))"
    RESULT=$REPLY REPLY=$__fvm_y
}

# fv.fm._lcut TEXT M — REPLY = TEXT in at most M cells (M >= 0), LW = its
# cells: TEXT as it is when it fits; wider, `…` and its last characters
# that fit in M-1 (M 1 or 0: its first M). Any other than printable ASCII
# goes by fv.fm._cl's clusters (a control or format character, an invalid
# byte each `?`); clusters refusing TEXT: TEXT as it is, LW its characters
fv.fm._lcut() {
    local __fvm_m=$2 __fmc_k __fmc_n=0 __fmc_o=0 __fmc_s='' IFS=''
    local -a __fmc_l=() __fmc_c=()
    REPLY=$1 __FV_FM_LW=${#1}
    if [[ $1 != $__FV_VS_PNA ]]; then
        if (( ${#1} > __fvm_m )); then
            if (( __fvm_m > 1 )); then REPLY=$__FV_FM_ELL${1:${#1}-__fvm_m+1}; else REPLY=${1:0:__fvm_m}; fi
            __FV_FM_LW=$__fvm_m
        fi
        return 0
    fi
    fv.fm._cl "$1" || return 0
    for __fmc_k in "${__fmc_c[@]}"; do __fmc_n=$(( __fmc_n + __fmc_k )); done
    REPLY=${__fmc_l[*]} __FV_FM_LW=$__fmc_n
    if (( __fmc_n <= __fvm_m )); then return 0; fi
    __fmc_n=0
    for (( __fmc_k = ${#__fmc_l[@]} - 1; __fmc_k >= 0; __fmc_k-- )); do
        if (( __fmc_n + __fmc_c[__fmc_k] > __fvm_m - 1 )); then break; fi
        __fmc_s=${__fmc_l[__fmc_k]}$__fmc_s __fmc_n=$(( __fmc_n + __fmc_c[__fmc_k] ))
    done
    REPLY='' __FV_FM_LW=0
    if (( __fvm_m >= 1 )); then REPLY=$__FV_FM_ELL$__fmc_s __FV_FM_LW=$(( __fmc_n + 1 )); fi
}

# fv.fm._colors — the panel colours into the app palette's entries 16-23
# (FV's cyan window, which kfm does not use) and 15 (the blue window's
# reserved one), MC's default skin but for the marks (X8, FM-D21; FG BG BOLD,
# the 256-colour indices): file and link lightgray, folder bright white, an
# executable bright green, a link to nothing bright magenta, marked bright
# red, the focused row black on cyan (marked: bright white on red, red on
# cyan could not be read), the titles, totals and labels (15) yellow. One fv.app.setAppPalettes before the first paint (FV_APP '' for
# the call: no redraw); the application's Done puts the colours back
fv.fm._colors() {
    local FV_APP=''
    fv.app.setAppPalettes '15 11 4 1' '16 7 4 0' '17 15 4 1' '18 10 4 1' '19 7 4 0' '20 9 4 1' '21 0 6 0' '22 15 1 1' '23 13 4 0' || :
}

# ---- copy (stage 18, PLAN §6.2 S1-S6 S8, §6.3, §6.5 row 1, §6.6, §6.8, Q16-b) ------------------
# F5 (cmFmCopy): fv.fm._copy — fv.fm._targets (the marks, else the focused
# entry; `..` never; what S7 keeps may be copied), one box (fv.fm._cpDlg:
# `Copy NAME to:` / `Copy 3 files and 2 folders to:`, the other panel's
# folder in the line, a history of its own), the text read by fv.fm._cpTo,
# then the engine. What T has already: stage 19, "conflicts" below.
#
#   fv.fm.copyItems ITEMS T [NAME [REF [POLICY]]]   the entries of ITEMS (an
#                array by name of absolute paths, no `/` at an end; the same path
#                twice is one) copied into the folder T (absolute), one item
#                also as NAME. REF: FDP/FD, the fd that holds T (a Retry's).
#                POLICY, for a name T has: '' ask (no application: listed),
#                all overwrite, skip, older (overwrite where the source is
#                newer), each ask one by one
#
# 1. T is held open for the whole copy (fv.fm._hold; every batch first goes
#    to T and runs there only when that is the held folder: jobAdd -c), then
#    checked: a folder, still the held one, in the jail (fv.fm._jailD).
#    Refused: every item listed with the reason, nothing run (rc 1).
# 2. The items (fv.fm._cpChk; again after the scan): a path of an entry,
#    there, in the jail (once per folder, FM-N2), a real folder not T nor one
#    of its physical ancestors (S6; T walked once), not onto itself. T/NAME
#    there (-e or -L): stage 19's (fv.fm._cfKind; fv.fm._cfAll asks). Two items
#    that would be one name in T: the second is refused; T's own file system
#    is asked about every one (fv.fm._cpFold: one that keeps case still takes
#    a short name for the long one's). A folder item that holds two such names
#    is refused whole where T folds names (fv.fm._cpNames, macOS too), before
#    a cp that is not GNU's (fv.fm._cpNames).
# 3. jobStage T (S), jobScan (display), batches `cp -R -P -p -v -- ITEMS… S/`
#    (`… ITEM S/NAME`). On the Windows runtimes -v is dropped above CVM (50)
#    scanned entries: they read a pipe line by line, measured with 300 small
#    files at 10 to 110 lines a second, 3 to 50 s of -v around 0.3 to 3 s of
#    cp. The box then shows the batch's items (BTX) and moves by batch.
# 4. What came out (FM-N3: the tool's words decide nothing). A batch of
#    status 0 without a message: its items are complete. Every other's are compared
#    with their staged copies (fv.fm._cpVerify: jobManifest, mfCompare): a
#    file item not whole is not placed; a folder item without some of its
#    entries is placed without them and listed (`copied without 2 entries:
#    …`), an inner copy of another size or kind removed from S first
#    (fv.fm._cpFix: no truncated file is ever placed); an item whose copy
#    could not be read whole is not placed. A full disk: the compare's files
#    need room too, so a small file kept in S from the start is emptied first.
# 5. Q16-b (b), fv.fm._cpFix: a source link whose copy is missing is made
#    with `ln -s -n -- TARGET STAGED` (nativestrict makes none whose target is
#    not there yet: cp may have come to the link before its target), again
#    while a round makes any; one left is listed with its target and why.
#    Targets are read with find's %l, NUL-ended (JPV 1). The folders 4. and
#    5. changed get their source's time back (touch -r).
# 6. The finish (fv.fm._cpFinish): T still the held folder; a T/NAME that
#    appeared stays, its item too; `mv -n -- S/NAME… T/` (stage 19: and into
#    the folders merged, `mv -f` for what is replaced). A staged folder its
#    owner cannot write (0555: Linux and the BSDs refuse to rename it into
#    another folder) gets u+w before and loses it after, cancelled or not.
#    On the Windows runtimes what is not placed is tried a few times more.
#    What the folders hold then decides (T still the held one: else nothing
#    counts as placed): in S and T/NAME there: `appeared in
#    the target during the copy`; in S: cancelled, or not moved; gone from S
#    and in T: placed.
# 7. Cancelled before the finish: S removed, T as it was; in the finish: the
#    items placed by then are complete, the rest not there. Listed `not
#    copied (cancelled)`; the list is not shown when the cancel was the answer
#    to a question about what is in T and nothing else is in it.
# 8. Placed whole: unmarked in the panel it came from (fv.fm._copy). A status
#    that is not 0 with nothing missing (a time or an owner not kept), a
#    staging folder that could not be removed, a T that moved: a box (CPN).
#    Both panels read again, fv.fm.errEnd (but 7.). Retry (fv.fm._cpRetry): the same T
#    (its fd), the same NAME, every check again (a folder placed incomplete is
#    a merge now), every question too: of the answers only `skip` is kept; what
#    a check refused is listed again, not run. No Retry where T could not be held.
#
# rc 0 it ran (the list has every failure); 1 nothing copied (T refused, no
# staging folder, cancelled before cp; all listed); 2 a bad call (an item
# inside another too), nothing run;
# 3 cancelled while copying or in the finish.
#
# Its state for the functions below, by dynamic scope: __fvmc_t T, _fd its
# fd ('' none), _s S, _q S as the batches name it (./NAME, they run in T), _n
# NAME; per item _it its path, _nm its name in T, _b its cp batch, _bad why
# it is not placed, _xn / _xt how many entries it lacks and their text, _xu 1
# a folder in it could not be read, _pl 1 placed; _ok the items that go on;
# _rf the reasons of those a Retry only lists; _v the items to compare; _lk /
# _lr links to make and _rk / _rr copies to remove (item, relative path).
# Stage 19: _d T with one `/`, _po POLICY, _sn how many items were skipped;
# per item _mg conflict or merge, _sk 1 something in it was skipped; by path in
# T _an the answers, _id what the file is; _yk _yr _yp _yt the finish's plan
fv.fm.copyItems() {
    local __fvmc_mv=0 __fvmc_w=copy
    fv.fm._cpItems "$@"
}

# fv.fm._cpItems — fv.fm.copyItems and, with _mv 1 (stage 20), fv.fm.moveItems
fv.fm._cpItems() {
    local __fvmc_cx=0
    local -a __fvml_k=() __fvm_lo=()
    local __fvmc_t=${2-} __fvmc_n=${3-} __fvmc_fd='' __fvmc_s='' __fvmc_q='' __fvmc_po=${5-} __fvmc_d='' __fvmc_sn=0 __fvmc_no=0
    local __fvm_own=0 __fvm_r=0 __fvm_k __fvm_p __fvm_w=''
    local -a __fvmc_it=() __fvmc_nm=() __fvmc_ok=() __fvm_hk=() __fvmc_mg=() __fvmc_rt=()
    local __fvm_hf=fv.fm._cpRetry __fvm_v=Copied
    if (( __fvmc_mv )); then __fvm_hf=fv.fm._mvRetry __fvm_v=Moved; fi
    local -A __fvmc_rf=() __fvm_sn=()
    if ! fv.fm._mname "${1-}" || fv.fm._jbusy || ! [[ $__fvmc_po =~ ^(all|skip|older|each)?$ ]]; then return 2; fi
    fv.fm._join "$__fvmc_t" x
    __fvmc_d=${REPLY%x}
    local -n __fvm_ia=$1
    for __fvm_p in ${__fvm_ia[@]+"${__fvm_ia[@]}"}; do
        if [[ -n ${__fvm_sn[k$__fvm_p]+x} ]]; then continue; fi
        __fvm_sn[k$__fvm_p]=1 __fvmc_it+=("$__fvm_p") __fvmc_nm+=("${__fvmc_n:-${__fvm_p##*/}}")
    done
    if (( ! ${#__fvmc_it[@]} )); then return 2; fi
    for __fvm_p in "${__fvmc_it[@]}"; do
        while [[ $__fvm_p == */* ]]; do __fvm_p=${__fvm_p%/*}; if [[ -n ${__fvm_sn[k$__fvm_p]+x} ]]; then return 2; fi; done
    done
    if [[ -n $__fvmc_n ]] && { (( ${#__fvmc_it[@]} > 1 )) || [[ $__fvmc_n == */* ]] || [ "$__fvmc_n" = . ] || [ "$__fvmc_n" = .. ]; }; then return 2; fi
    fv.fm.errNew
    __FV_FM_CPN=() __fvmc_ok=("${!__fvmc_it[@]}")
    if [[ -n ${4-} ]]; then
        fv.fm._heldNum "$4" || return 2
        __fvmc_fd=$REPLY
    elif [[ -d $__fvmc_t ]]; then
        fv.fm._hold "$__fvmc_t"
        __fvmc_fd=$REPLY
        if [[ -n $__fvmc_fd ]]; then __fvm_own=1; fi
    fi
    if ! [[ $__fvmc_t == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $__fvmc_t == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ) ]]; then __fvm_w='refused: the target is not an absolute path'
    elif ! [[ -d $__fvmc_t ]]; then __fvm_w='the target folder is no longer there'
    elif ! fv.fm._jailD "$__fvmc_t"; then
        case $REPLY in
            outside) __fvm_w='refused: the target folder is outside the jail (KFM_JAIL)' ;;
            jail) __fvm_w='refused: KFM_JAIL is not an absolute path of a folder' ;;
            *) __fvm_w='refused: the target folder cannot be checked' ;;
        esac
    elif [[ -n $__fvmc_fd ]] && ! fv.fm._held "$__fvmc_t" "$__fvmc_fd"; then __fvm_w='refused: the target folder is no longer the one it was asked for'; fi
    if [[ -n $__fvm_w ]]; then
        for __fvm_p in "${__fvmc_it[@]}"; do fv.fm.errAdd "$__fvm_p" "$__fvm_w"; done
        __fvm_r=1
    else
        # (names longer than the runtime's: after the others, fv.fm._lgCp)
        for __fvm_k in "${__fvmc_ok[@]}"; do if fv.fm._lgIs "${__fvmc_it[__fvm_k]}"; then __fvml_k+=("$__fvm_k"); else __fvm_lo+=("$__fvm_k"); fi; done
        __fvmc_ok=(${__fvm_lo[@]+"${__fvm_lo[@]}"})
        if (( ${#__fvmc_ok[@]} )); then fv.fm._cpChk; fi
        if (( ${#__fvmc_ok[@]} )); then fv.fm._cpRun || __fvm_r=$?; fi
        if (( ${#__fvml_k[@]} )); then
            if (( __fvmc_cx || __fvm_r == 3 )); then fv.fm._cpTxt '' 'not copied (cancelled)'; for __fvm_k in "${__fvml_k[@]}"; do fv.fm.errAdd "${__fvmc_it[__fvm_k]}" "$REPLY"; done
            else
                __fvmc_s=''
                fv.fm._lgCp || __fvm_r=$?
            fi
        fi
    fi
    # (the hook: per row '' to run again, or `x` and its reason)
    for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
        __fvm_w=${__fvmc_rf[k$__fvm_p]-}
        __fvm_hk+=("$__fvm_p" "${__fvm_w:+x}" "$__fvm_w")
    done
    # (a Retry asks again: what is there by then nobody was asked about; only `skip`, which replaces nothing, goes on)
    if ! [ "$__fvmc_po" = skip ]; then __fvmc_po=''; fi
    if [[ -n $__fvmc_fd ]]; then fv.fm._heldRef "$__fvmc_fd"; fv.fm.errRetry "$__fvm_hf" "$__fvmc_t" "$REPLY" "$__fvmc_n" "$__fvmc_po" ${__fvm_hk[@]+"${__fvm_hk[@]}"} || :; fi
    for __fvm_k in 0 1; do if [[ -n ${__FV_FM_D[__fvm_k]-} ]]; then fv.fm._reread "$__fvm_k"; fi; done
    if (( ${#__FV_FM_CPN[@]} )) && fv.fm._ui; then
        __fvm_w=''
        if (( ${#__FV_FM_CPN[@]} > 1 )); then __fvm_w=" (and $(( ${#__FV_FM_CPN[@]} - 1 )) more)"; fi
        fv.fm._msg '%s%s' "${__FV_FM_CPN[0]}" "$__fvm_w"
    fi
    # (Cancel or Esc in a question and nothing else to tell: no box, as in MC; the list is kept)
    if (( ! __fvmc_no )); then fv.fm.errEnd "$__fvm_v" "$(( ${#__fvmc_it[@]} - __fvmc_sn ))"; fi
    if (( __fvm_own )); then
        exec {__fvmc_fd}<&-
        if [ "${__FV_FM_EH[0]-}" = "$__fvm_hf" ]; then __FV_FM_EH=(); fi
    fi
    return "$__fvm_r"
}

# fv.fm._cpRetry T REF NAME POLICY (PATH KIND WHY)… LIST — the Retry hook: the
# paths of LIST whose KIND is '' copied again by fv.fm.copyItems with the same T,
# REF and NAME, and POLICY (`skip` or '': no `all` and no `older` ever comes
# here), every check again (a folder placed incomplete is a merge now); those
# of KIND `x` (refused) and any it does not know listed again with WHY, not run. rc 0 (its list is the whole truth); 1 a bad call (nothing run)
# (fv.fm._mvRetry: a move's)
fv.fm._cpRetry() {
    local __fvm_k __fvm_p __fvm_n=$# __fvm_en=fv.fm.copyItems __fvm_hf=fv.fm._cpRetry
    if (( ${__fvmc_mv:-0} )); then __fvm_en=fv.fm.moveItems __fvm_hf=fv.fm._mvRetry; fi
    if (( __fvm_n < 5 || (__fvm_n - 5) % 3 )); then return 1; fi
    local -n __fvm_rl=${!__fvm_n}
    local -a __fvm_h=() fmcp_i=() __fvm_x=()
    __fvm_h=("${@:5:__fvm_n - 5}")
    local -A __fvm_ki=()
    for (( __fvm_k = 0; __fvm_k + 2 < ${#__fvm_h[@]}; __fvm_k += 3 )); do __fvm_ki[k${__fvm_h[__fvm_k]}]=$__fvm_k; done
    for __fvm_p in ${__fvm_rl[@]+"${__fvm_rl[@]}"}; do
        __fvm_k=${__fvm_ki[k$__fvm_p]-}
        if [[ -z $__fvm_k ]]; then __fvm_x+=("$__fvm_p" "refused: not one this ${__fvmc_w:-copy} asked about")
        elif [[ -n ${__fvm_h[__fvm_k + 1]} ]]; then __fvm_x+=("$__fvm_p" "${__fvm_h[__fvm_k + 2]}")
        else fmcp_i+=("$__fvm_p"); fi
    done
    if (( ${#fmcp_i[@]} )); then
        __fvm_k=0
        "$__fvm_en" fmcp_i "$1" "$3" "$2" "$4" || __fvm_k=$?
        if (( __fvm_k == 2 )); then return 1; fi
    fi
    if ! [ "${__FV_FM_EH[0]-}" = "$__fvm_hf" ]; then fv.fm.errRetry "$__fvm_hf" "$1" "$2" "$3" "$4" || :; fi
    for (( __fvm_k = 0; __fvm_k + 1 < ${#__fvm_x[@]}; __fvm_k += 2 )); do
        fv.fm.errAdd "${__fvm_x[__fvm_k]}" "${__fvm_x[__fvm_k + 1]}"
        __FV_FM_EH+=("${__fvm_x[__fvm_k]}" x "${__fvm_x[__fvm_k + 1]}")
    done
    return 0
}

# fv.fm._cpChk — 2. above over __fvmc_ok: the items that pass stay in it, each
# other is listed (fv.fm._delWhy's text), its reason in __fvmc_rf unless a
# Retry may run it (gone, exists, twice, names, away, file, folder: the file
# system may have changed). _mg: conflict or merge, for fv.fm._cfAll. Two items of one name in T are looked for once S is there. Once per call:
# T's physical ancestors; once per folder: the jail's walk, -ef T. No fork
# but fv.fm._cpFold's first. A move's too: S7 and the source folder
# (fv.fm._mvChk), and a new name that is another spelling of the old one
# (tdirectory.sameEntry: _rt r)
fv.fm._cpChk() {
    local __fvm_k __fvm_p __fvm_n __fvm_f __fvm_w __fvm_e __fvm_j='' __fvm_cr=0 __fvm_wr=0 __fvm_r __fvm_d __fvm_sm
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_ds=0 RESULT
    local -a __fvm_o=() __fvm_an=() __fvm_dr=()
    local -A __fvm_fs=() __fvm_jd=() __fvm_sn=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if [[ -n ${KFM_JAIL+x} ]] && fv.fm._jailOk; then __fvm_j=$REPLY; fi
    # (not 0, the root not reached: a folder is refused; what was walked still tells `itself`)
    tpath.physicalAncestors "$__fvmc_t" __fvm_an || __fvm_cr=$?
    # (a move's: the drives, for fv.fm._mvChk)
    if (( __fvmc_mv )); then tpath.driveRoots __fvm_dr || __fvm_ds=$?; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvm_n=${__fvmc_nm[__fvm_k]} __fvm_w='' __fvmc_mg[__fvm_k]=''
        __fvm_e=${__fvm_p##*/}
        if ! [[ $__fvm_p == /* ]] && ! { (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]:/* ]]; }; then __fvm_w=path
        elif [[ $__fvm_p == */ ]]; then __fvm_w=slash
        elif [ "$__fvm_e" = . ] || [ "$__fvm_e" = .. ]; then __fvm_w=dots
        elif ! [[ -e $__fvm_p || -L $__fvm_p ]]; then __fvm_w=gone
        elif [[ ${__fvm_n,,} == .kfm-mf-"$BASHPID"-* ]]; then __fvm_w=own
        else
            if [[ -n ${KFM_JAIL+x} ]]; then fv.fm._jailc "$__fvm_p"; __fvm_w=$REPLY; fi
            if [[ -z $__fvm_w && -d $__fvm_p && ! -L $__fvm_p ]]; then
                if (( __fvm_cr != 0 )); then __fvm_w=deep; fi
                for __fvm_f in ${__fvm_an[@]+"${__fvm_an[@]}"}; do if [[ $__fvm_p -ef $__fvm_f ]]; then __fvm_w=itself; break; fi; done
            fi
            if [[ -z $__fvm_w ]] && (( __fvmc_mv )); then fv.fm._mvChk "$__fvm_p"; __fvm_w=$REPLY; fi
            if [[ -z $__fvm_w ]]; then
                __fvm_f=${__fvm_p%/*}/
                if [[ -z ${__fvm_fs[k$__fvm_f]+x} ]]; then
                    __fvm_fs[k$__fvm_f]=0
                    if [[ $__fvm_f -ef $__fvmc_t ]]; then __fvm_fs[k$__fvm_f]=1; fi
                fi
                __fvm_f=${__fvm_fs[k$__fvm_f]}
                fv.fm._join "$__fvmc_t" "$__fvm_n"
                __fvm_d=$REPLY __fvmc_rt[__fvm_k]=''
                # (only 0 is another spelling of the item itself; 2 and 3, not known: refused)
                __fvm_sm=1
                if (( __fvm_f && __fvmc_mv )) && ! [ "$__fvm_n" = "$__fvm_e" ]; then
                    __fvm_sm=0
                    tdirectory.sameEntry "$__fvm_p" "$__fvm_d" || __fvm_sm=$?
                fi
                if (( __fvm_sm == 0 )); then __fvmc_rt[__fvm_k]=r
                elif (( __fvm_sm > 1 )) || { (( __fvm_f )) && { [ "$__fvm_n" = "$__fvm_e" ] || [[ $__fvm_d -ef $__fvm_p ]]; }; }; then __fvm_w=same
                elif [[ -n $__fvmc_s && $__fvm_d -ef $__fvmc_s ]]; then __fvm_w=own
                else
                    # (stage 19: there already — a folder to merge, or a question where one can be asked)
                    fv.fm._cfKind "$__fvm_p" "$__fvm_d"
                    case $REPLY in
                        new) ;;
                        merge)
                            if [[ -n $__fvmc_fd ]]; then __fvmc_mg[__fvm_k]=merge; else __fvm_w=exists; fi
                            # (T/m/m into T: its own folder is what it would be merged into)
                            if (( __fvmc_mv )); then
                                __fvm_r=0
                                tpath.isInside "${__fvm_p%/*}/" "$__fvm_d" || __fvm_r=$?
                                if (( __fvm_r != 1 )); then __fvm_w=holds; fi
                            fi ;;
                        conflict)
                            __fvmc_mg[__fvm_k]=conflict
                            if [[ -z $__fvmc_fd ]] || { [[ -z $__fvmc_po || $__fvmc_po == each ]] && ! fv.fm._ui; }; then __fvm_w=exists; fi ;;
                        *) __fvm_w=$REPLY ;;
                    esac
                fi
            fi
            if [[ -z $__fvm_w && -n $__fvmc_s ]]; then
                if [[ -n ${__fvm_sn[k$__fvm_n]+x} ]]; then __fvm_w=twice; fi
                __fvm_sn[k$__fvm_n]=1
                if [[ -z $__fvm_w ]]; then
                    __fvm_r=0
                    fv.fm._cpFold "$__fvm_n" || __fvm_r=$?
                    if (( __fvm_r == 1 )); then __fvm_w=twice
                    elif (( __fvm_r )); then
                        __fvm_w=names
                        if ! fv.fm._cpHere; then __fvm_w=away; fi
                    fi
                fi
            fi
        fi
        if [[ -z $__fvm_w ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        fv.fm._delWhy "$__fvm_w" "$__fvm_p"
        fv.fm.errAdd "$__fvm_p" "$REPLY"
        if [[ " gone exists twice names away file folder rosrc nohold " != *" $__fvm_w "* ]]; then __fvmc_rf[k$__fvm_p]=$REPLY; fi
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cpFold NAME — an item's name asked of T's file system: an empty file
# of each is made in one folder of the job (__fvmc_pf), exclusively
# (noclobber). rc 1: one is there already — NAME is one with a name given
# before (case, a Unicode form, `a.` and `a`, a short name `LONGFI~1.TXT`);
# 2: not known (no folder, no such name there)
fv.fm._cpFold() {
    local -
    set -C
    if [[ -z $__fvmc_pf ]]; then fv.fm._cpProbe || return 2; __fvmc_pf=$REPLY; fi
    if { : > "$__fvmc_pf/$1"; } 2>/dev/null; then return 0; fi
    if [[ -e $__fvmc_pf/$1 ]]; then return 1; fi
    return 2
}

# fv.fm._cpProbe — REPLY = a new empty folder in the job's own folder in S
# (fv.fm._jmfd), to try names in. rc 1: none
fv.fm._cpProbe() {
    fv.fm._jmfd || return 1
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    REPLY+=/n-$__FV_FM_NK
    mkdir -- "$REPLY" </dev/null 2>/dev/null
}

# fv.fm._cpGnu — rc 0: cp is GNU coreutils' (its --version; asked once a
# session, CPG): it creates every file of a folder it made exclusively, so
# two names that are one there are an error of the second
fv.fm._cpGnu() {
    local -a __fvm_l=()
    if [[ -z $__FV_FM_CPG ]]; then
        fv.fm._jsink || return 1
        fv.fm._jtool "$REPLY" cp --version || :
        { mapfile -t -n 1 __fvm_l < "$REPLY"; } 2>/dev/null || :
        __FV_FM_CPG=0
        if [[ ${__fvm_l[0]-} == *'GNU coreutils'* ]]; then __FV_FM_CPG=1; fi
    fi
    [ "$__FV_FM_CPG" = 1 ]
}

# fv.fm._cpNames — 2.: before any cp but GNU's, where T folds names: every
# name in the folder items read (`find -print0`, a batch an item) and an
# item that holds two names of one folder that are one in T refused (a BSD
# or busybox cp writes the second over the first, status 0 — through the
# first when it is a link, so outside T). Names not read whole or not to be
# checked: refused too. rc 1 cancelled
fv.fm._cpNames() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k __fvmw_cf=1 __fvmw_ph=0 __fvmw_j=0 __fvmw_i=0 __fvmw_b0=0
    local __fvmw_p=0 __fvmw_d='' __fvm_w='not copied: the names in it could not all be checked'
    local -a __fvm_o=() __fvmw_it=() __fvmw_sk=() __fvmw_e=() __fvmw_y=() __fvmw_q=() __fvmw_l=()
    local -A __fvmw_se=() __fvmw_mb=() __fvmw_mt=() __fvmw_su=()
    # (does T fold case? The staging folder's name is the one tried. Only rc 1
    # says no: not known, 2 and 3, is taken for yes)
    local RESULT __fvm_r=0 __fvm_s
    local -a __fvm_sg=()
    fv.fm._jget stage
    __fvm_s=$REPLY
    __fvm_sg=("${__fvm_s##*/}")
    tdirectory.foldsCase "${__fvm_s%/*}/" __fvm_sg || __fvm_r=$?
    if (( __fvm_r == 1 )); then __fvmw_cf=0; fi
    if (( ! __fvmw_cf )) && ! [[ $OSTYPE == darwin* ]]; then return 0; fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} != [rs] && -d ${__fvmc_it[__fvm_k]} && ! -L ${__fvmc_it[__fvm_k]} ]]; then __fvmw_it+=("$__fvm_k"); __fvmw_y[__fvm_k]=$__fvm_w; fi
    done
    if (( ! ${#__fvmw_it[@]} )) || fv.fm._cpGnu; then return 0; fi
    fv.fm._jcount
    __fvmw_b0=$REPLY
    for __fvm_k in "${__fvmw_it[@]}"; do
        fv.fm._jsink || break
        __fvmw_sk+=("$REPLY")
        fv.fm.jobAdd -i -w 0 -o "$REPLY" -- find -P "${__fvmc_it[__fvm_k]}" -print0 || break
    done
    if (( ${#__fvmw_sk[@]} )); then
        fv.fm.jobRun || return 1
        fv.fm._jwork fv.fm._cpNw || return 1
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        if [[ -z ${__fvmw_y[__fvm_k]-} ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        if [ "${__fvmw_y[__fvm_k]}" = "$__fvm_w" ] && ! fv.fm._cpHere; then fv.fm._delWhy away; __fvmw_y[__fvm_k]=$REPLY; fi
        fv.fm._cpErr "$__fvm_k" "${__fvmw_y[__fvm_k]}"
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cpNw — fv.fm._cpNames' work (fv.fm._jwork's contract), 256 names a
# call: per item (__fvmw_j) 0 its names loaded; 1 those equal but for ASCII
# case in one folder (where T folds case: _cf), the folders to ask about
# (_su: a name that is not ASCII, has a `~`, ends in a dot or a blank), each
# folder's names (_mb, _mt those with a `~`: their numbers); 2 these made in a
# new folder there (_l from _p on, in _d), the ones with a `~` last (a long
# name takes its short one first). An item's reason (_y) is taken off when
# nothing is left to ask
fv.fm._cpNw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -
    local __fvm_k=${__fvmw_it[__fvmw_j]-} __fvm_q __fvm_p __fvm_d __fvm_n='' __fvm_x='' __fvm_w=0 IFS=' '
    if (( __fvmw_j >= ${#__fvmw_sk[@]} )); then return 1; fi
    case $__fvmw_ph in
        0)
            __fvmw_e=() __fvmw_se=() __fvmw_mb=() __fvmw_mt=() __fvmw_su=() __fvmw_l=() __fvmw_i=1 __fvmw_ph=1
            if [ "${__FV_FM_JRC[__fvmw_b0 + __fvmw_j]-}" = 0 ]; then { mapfile -t -d '' __fvmw_e < "${__fvmw_sk[__fvmw_j]}"; } 2>/dev/null || :; fi
            if ! [ "${__fvmw_e[0]-}" = "${__fvmc_it[__fvm_k]}" ]; then __fvmw_j=$(( __fvmw_j + 1 )) __fvmw_ph=0; fi
            return 0 ;;
        1)
            for (( __fvm_q = 0; __fvmw_i < ${#__fvmw_e[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
                __fvm_p=${__fvmw_e[__fvmw_i]}
                __fvm_d=${__fvm_p%/*} __fvm_n=${__fvm_p##*/}
                if (( __fvmw_cf )); then
                    __fvm_x=${__fvmw_se[k$__fvm_d/${__fvm_n,,}]-}
                    if [[ -n $__fvm_x ]]; then break; fi
                    __fvmw_se[k$__fvm_d/${__fvm_n,,}]=$__fvm_n
                fi
                if [[ $__fvm_n == *'~'* ]]; then __fvmw_mt[k$__fvm_d]+=" $__fvmw_i"; else __fvmw_mb[k$__fvm_d]+=" $__fvmw_i"; fi
                if [[ $__fvm_n == *[![:ascii:]]* || $__fvm_n == *'~'* || $__fvm_n == *. || $__fvm_n == *' ' ]]; then __fvmw_su[k$__fvm_d]=1; fi
            done
            if [[ -z $__fvm_x ]]; then
                if (( __fvmw_i >= ${#__fvmw_e[@]} )); then __fvmw_ph=2 __fvmw_i=0 __fvmw_q=(${__fvmw_su[@]+"${!__fvmw_su[@]}"}); fi
                return 0
            fi ;;
        *)
            if (( ! ${#__fvmw_l[@]} )); then
                if (( __fvmw_i >= ${#__fvmw_q[@]} )); then __fvmw_y[__fvm_k]='' __fvmw_j=$(( __fvmw_j + 1 )) __fvmw_ph=0; return 0; fi
                __fvm_q=${__fvmw_q[__fvmw_i]} __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_p=0
                __fvmw_l=(${__fvmw_mb[$__fvm_q]-} ${__fvmw_mt[$__fvm_q]-})
                if fv.fm._cpProbe; then __fvmw_d=$REPLY; return 0; fi
            else
                set -C
                for (( __fvm_q = 0; __fvmw_p < ${#__fvmw_l[@]} && __fvm_q < 256; __fvmw_p++, __fvm_q++ )); do
                    __fvm_n=${__fvmw_e[__fvmw_l[__fvmw_p]]##*/}
                    if { : > "$__fvmw_d/$__fvm_n"; } 2>/dev/null; then continue; fi
                    # (not made and not there: not to be checked, the item's reason as it is)
                    __fvm_w=1
                    if [[ -e $__fvmw_d/$__fvm_n ]]; then
                        for __fvm_p in "${__fvmw_l[@]:0:__fvmw_p}"; do __fvm_x=${__fvmw_e[__fvm_p]##*/}; if [[ $__fvmw_d/$__fvm_x -ef $__fvmw_d/$__fvm_n ]]; then break; fi; done
                    fi
                    break
                done
                if (( ! __fvm_w )); then
                    if (( __fvmw_p >= ${#__fvmw_l[@]} )); then __fvmw_l=(); fi
                    return 0
                fi
            fi ;;
    esac
    if [[ -n $__fvm_x ]]; then
        fv.fm._nm "$__fvm_x" 40
        __fvm_x=$REPLY
        fv.fm._nm "$__fvm_n" 40
        __fvmw_y[__fvm_k]="holds two names the target cannot keep apart: $__fvm_x and $REPLY"
    fi
    __fvmw_j=$(( __fvmw_j + 1 )) __fvmw_ph=0
    return 0
}

# fv.fm._cpAdd W TOOL ARGS… — a batch of the copy: run in T, only while that
# is the held folder (jobAdd -c), its operands as they are (-k); without an
# fd as it is
fv.fm._cpAdd() {
    if [[ -n $__fvmc_fd ]]; then fv.fm.jobAdd -w "$1" -c "$__fvmc_t" "$__fvmc_fd" -k -- "${@:2}" || :
    else fv.fm.jobAdd -w "$1" -- "${@:2}" || :; fi
}

# fv.fm._cpMode MODE ARR — chmod MODE of the paths of the array ARR (by name)
fv.fm._cpMode() {
    local -n __fvm_ma=$2
    local __fvm_j
    if (( ! ${#__fvm_ma[@]} )); then return 0; fi
    fv.fm.jobSplit "$2"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#__FV_FM_JSP[@]}; __fvm_j++ )); do
        fv.fm._jtool /dev/null chmod -- "$1" "${__fvm_ma[@]:__FV_FM_JSP[__fvm_j]:__FV_FM_JSP[__fvm_j + 1] - __FV_FM_JSP[__fvm_j]}" || :
    done
}

# fv.fm._cpSay PATH… — REPLY = the tool's message (its last `: ` part) that
# names the first PATH any does (fv.fm._eidx), __fvm_i (the caller's) the
# line's number in JL. rc 1, '': none
fv.fm._cpSay() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p
    fv.fm._eidx
    REPLY=''
    for __fvm_p; do
        __fvm_p=${__FV_FM_EX[k${__fvm_p//[[:cntrl:]]/?}]-}
        if [[ -n $__fvm_p ]]; then __fvm_i=$__fvm_p REPLY=${__FV_FM_JL[__fvm_p]##*': '}; return 0; fi
    done
    return 1
}

# fv.fm._cpTxt K TEXT — REPLY = the copy's TEXT as a move says it (_mv 1; K the
# item, '' none): an item that is copied, not renamed, keeps its source
fv.fm._cpTxt() {
    REPLY=$2
    if (( ! ${__fvmc_mv:-0} )); then return 0; fi
    if [[ $2 == 'not copied'* || $2 == 'perhaps not copied'* ]]; then REPLY=${2/copied/moved}
    elif [[ $2 == 'copied without'* || $2 == 'copied in part'* ]]; then
        if [[ -z $1 || ${__fvmc_rt[${1:-0}]-} == [rs] ]]; then REPLY=${2/copied/moved}; else REPLY=$2';'' source kept'; fi
    elif [[ $2 == *'copied into itself' ]]; then REPLY=${2%copied into itself}'moved into itself'
    elif [ "$2" = 'refused: a copy onto itself' ]; then REPLY='refused: a move onto itself'; fi
    if [[ $REPLY == *' during the copy' ]]; then REPLY=${REPLY%copy}move; fi
}

# fv.fm._cpErr K TEXT [1] — item K listed with TEXT (fv.fm._cpTxt); with 1 the tool's
# message about it (its source or its staged copy) is what the box shows
fv.fm._cpErr() {
    local __fvm_i __fvm_e
    fv.fm._cpTxt "$1" "$2"
    fv.fm.errAdd "${__fvmc_it[$1]}" "$REPLY"
    __fvm_e=${__FV_FM_EPX[k${__fvmc_it[$1]}]}
    REPLY=''
    if [[ -n ${3-} ]]; then fv.fm._cpSay "${__fvmc_it[$1]}" "$__fvmc_q/${__fvmc_nm[$1]}" "$__fvmc_s/${__fvmc_nm[$1]}" || :; fi
    __FV_FM_ET[__fvm_e]=$REPLY
}

# fv.fm._cpMiss K REL [WHY] — item K goes without its entry REL: counted, noted
# (_ms), the first five named with WHY, else the tool's message about it
fv.fm._cpMiss() {
    local __fvm_w=${3-} __fvm_c __fvm_i
    __fvmc_xn[$1]=$(( ${__fvmc_xn[$1]:-0} + 1 )) __fvmc_ms[k${__fvmc_nm[$1]}/$2]=1
    if (( __fvmc_xn[$1] > 5 )); then return 0; fi
    if [[ -z $__fvm_w ]]; then fv.fm._cpSay "${__fvmc_it[$1]}/$2" "$__fvmc_q/${__fvmc_nm[$1]}/$2" "$__fvmc_s/${__fvmc_nm[$1]}/$2" || :; __fvm_w=$REPLY; fi
    fv.fm._nmid "$2" 60
    __fvm_c=${__fvmc_xt[$1]-}
    if [[ -n $__fvm_w ]]; then REPLY+=" ($__fvm_w)"; fi
    __fvmc_xt[$1]=$__fvm_c${__fvm_c:+, }$REPLY
}

# fv.fm._cpRun — 3. to 8.: the job. rc as fv.fm.copyItems' (0, 1, 3)
fv.fm._cpRun() {
    local __fvm_k __fvm_j __fvm_y __fvm_w __fvm_rs='' __fvm_cx=0 __fvm_mv='' __fvm_n __fvmc_pf='' __fvmc_fin=0 __fvm_sr=0
    local -A __fvm_ml=() __fvmc_tl=()
    local -
    local -a __fvmc_src=() __fvmc_b=() __fvmc_bad=() __fvmc_xn=() __fvmc_xt=() __fvmc_xu=() __fvmc_pl=() __fvmc_v=()
    local -A __fvmc_an=() __fvmc_id=() __fvmc_ms=()
    local -a __fvmc_ek=() __fvmc_er=()
    local -a __fvmc_sk=() __fvmc_yk=() __fvmc_yr=() __fvmc_yp=() __fvmc_yt=()
    local -a __fvmc_lk=() __fvmc_lr=() __fvmc_rk=() __fvmc_rr=() __fvm_je=() __fvm_cp=(cp -R -P -p) __fvm_a=()
    # (a move's: fv.fm._mvRoute, fv.fm._mvBase, fv.fm._mvDel)
    local -a __fvmc_jx=() __fvmc_kp=() __fvmc_mk=() __fvm_ci=()
    local -a fmmv_a=() fmmv_am_r=() fmmv_am_x=() fmmv_am_i=() fmmv_am_p=() fmmv_am_k=() fmmv_am_z=()
    local -A __fvmc_sd=() __fvmc_pd=()
    local -a __fvmc_si=() __fvmc_dk=() __fvmc_dp=() __fvmc_ch=()
    local -A __fvmc_in=()
    set +C
    # (the scan's devices where find gives none: a process or two an item, so for a few only)
    if (( __fvmc_mv )); then if (( ${#__fvmc_ok[@]} <= 64 )); then __fvm_sr=''; fi; fv.fm._delRx __fvm_sr || :; fi
    fv.fm.jobNew "${__fvmc_w^}" || return 2
    if ! fv.fm.jobStage "$__fvmc_t"; then
        for __fvm_k in "${__fvmc_ok[@]}"; do fv.fm._cpErr "$__fvm_k" 'not copied: the target folder cannot be written'; done
        fv.fm.jobEnd || :
        return 1
    fi
    __fvmc_s=$REPLY __fvmc_q=$REPLY
    if [[ -n $__fvmc_fd ]]; then __fvmc_q=./${__fvmc_s##*/}; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do __fvmc_src+=("${__fvmc_it[__fvm_k]}"); done
    fv.fm.jobScan -d "$__fvm_sr" __fvmc_src || __fvm_cx=1
    if (( ! __fvm_cx )); then
        for __fvm_j in "${!__fvmc_ok[@]}"; do __fvm_je[__fvmc_ok[__fvm_j]]=${__FV_FM_JE[__fvm_j]:-1} __fvmc_jx[__fvmc_ok[__fvm_j]]=${__FV_FM_JX[__fvm_j]-}; done
        fv.fm._cpChk
        { { (( ! __fvmc_mv )) || fv.fm._mvRoute; } && fv.fm._cpNames && fv.fm._cfAll && { (( ! __fvmc_mv )) || fv.fm._mvBase; }; } || __fvm_cx=1
    fi
    if (( __fvm_cx )); then
        __fvmc_cx=1
        # (something refused is listed already: the box is shown)
        if (( ${#__FV_FM_EP[@]} )); then __fvmc_no=0; fi
        for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do fv.fm._cpErr "$__fvm_k" 'not copied (cancelled)'; done
        fv.fm._cpEnd
        return 1
    fi
    # (room for a compare's files, should cp fill the disk: 32 KiB and 512 bytes an entry, at most 4 MiB)
    fv.fm._jget ents
    __fvm_n=${REPLY:-0}
    if fv.fm._jsink; then
        __fvm_rs=$REPLY __fvm_y=$(( __fvm_n / 8 + 8 ))
        if (( __fvm_y > 1024 )); then __fvm_y=1024; fi
        printf -v __fvm_w '%*s' 4096 ''
        { for (( __fvm_j = 0; __fvm_j < __fvm_y; __fvm_j++ )); do printf '%s' "$__fvm_w" || break; done; } > "$__fvm_rs" 2>/dev/null || :
    fi
    if ! [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || (( __fvm_n <= __FV_FM_CVM )); then __fvm_cp+=(-v); fi
    __fvmc_src=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} != [rs] ]]; then __fvm_ci+=("$__fvm_k") __fvmc_src+=("${__fvmc_it[__fvm_k]}"); fi
    done
    fv.fm.jobSplit __fvmc_src
    for (( __fvm_j = 0; __fvm_j + 1 < ${#__FV_FM_JSP[@]}; __fvm_j++ )); do
        fv.fm._jcount
        __fvm_a=() __fvm_w=0 __fvm_n=$REPLY
        for (( __fvm_y = __FV_FM_JSP[__fvm_j]; __fvm_y < __FV_FM_JSP[__fvm_j + 1]; __fvm_y++ )); do
            __fvm_k=${__fvm_ci[__fvm_y]}
            __fvm_a+=("${__fvmc_it[__fvm_k]}") __fvm_w=$(( __fvm_w + __fvm_je[__fvm_k] )) __fvmc_b[__fvm_k]=$__fvm_n
        done
        fv.fm._nm "${__fvm_a[0]##*/}" 44
        __FV_FM_BTX[__fvm_n]=$REPLY
        if (( ${#__fvm_a[@]} > 1 )); then __FV_FM_BTX[__fvm_n]+=" and $(( ${#__fvm_a[@]} - 1 )) more"; fi
        # (S/. where no fd holds T: a cp of one folder would make an `S/` that is not there)
        if [[ -n $__fvmc_n ]]; then __fvm_a+=("$__fvmc_q/$__fvmc_n"); elif [[ -n $__fvmc_fd ]]; then __fvm_a+=("$__fvmc_q/"); else __fvm_a+=("$__fvmc_q/."); fi
        fv.fm._cpAdd "$__fvm_w" "${__fvm_cp[@]}" -- "${__fvm_a[@]}"
        if [ "${__fvm_cp[${#__fvm_cp[@]} - 1]}" = -v ]; then fv.fm._jlive "$__fvm_n"; fi
    done
    __fvm_w=0
    fv.fm.jobRun || __fvm_w=$?
    if (( __fvm_w == 1 )); then __fvm_cx=1; fi
    if ! fv.fm._cpHere; then __fvm_mv='not copied: the target folder moved during the copy'; fi
    if (( ! __fvm_cx )) && [[ -z $__fvm_mv ]]; then
        # (a batch of status 0 that said something too: BSD's `X is a socket (not copied).`)
        for __fvm_j in ${__FV_FM_JLB[@]+"${__FV_FM_JLB[@]}"}; do __fvm_ml[k$__fvm_j]=1; done
        fv.fm._jget lost
        for __fvm_k in ${__fvm_ci[@]+"${__fvm_ci[@]}"}; do
            if ! [ "${__FV_FM_JRC[__fvmc_b[__fvm_k]]-}" = 0 ] || [[ -n ${__fvm_ml[k${__fvmc_b[__fvm_k]}]-} ]] || (( REPLY )); then __fvmc_v+=("$__fvm_k"); fi
        done
        # (S replaced by another's: fv.fm._jmfd refuses it, so nothing is compared, removed or made there)
        if (( ${#__fvmc_v[@]} )); then
            if [[ -n $__fvm_rs && -f $__fvm_rs ]]; then { : > "$__fvm_rs"; } 2>/dev/null || :; fi
            { fv.fm._cpVerify && fv.fm._cpFix; } || __fvm_cx=1
        fi
        # (the finish of a merge needs that room too)
        if [[ -n $__fvm_rs && -f $__fvm_rs && ! -L $__fvm_rs ]]; then { : > "$__fvm_rs"; } 2>/dev/null || :; fi
        if (( ! __fvm_cx )); then fv.fm._cpFinish || __fvm_cx=1; fi
        if (( __fvmc_mv )); then fv.fm._mvDel "$__fvm_cx" || __fvm_cx=1; fi
        if ! fv.fm._cpHere; then
            __fvm_mv='not copied: the target folder moved during the copy'
            if (( __fvmc_fin )); then __fvm_mv='perhaps not copied: the target folder moved in the last step; check it'; fi
        fi
    fi
    # (T moved: where it is now, if its fd tells — S is removed there)
    if [[ -n $__fvm_mv ]]; then
        if fv.fm._cpFind; then
            fv.fm._jmoved "$REPLY" || :
            fv.fm._nm "$REPLY" 100
            __FV_FM_CPN+=("The target folder moved during the $__fvmc_w. It is now $REPLY")
        else __FV_FM_CPN+=("The target folder moved during the $__fvmc_w"); fi
    fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [ "${__fvmc_pl[__fvm_k]-}" = 1 ]; then
            if [[ -z ${__fvmc_xn[__fvm_k]-}${__fvmc_xu[__fvm_k]-} ]]; then
                if [[ -n ${__fvmc_kp[__fvm_k]-} ]]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_kp[__fvm_k]}"
                elif [[ -z ${__fvmc_sk[__fvm_k]-} ]]; then fv.fm._cpUnmark "$__fvm_k"; fi
                continue
            fi
            __fvm_y=${__fvmc_xn[__fvm_k]:-0} __fvm_w=''
            if (( __fvm_y )); then
                __fvm_w="copied without $__fvm_y entries: ${__fvmc_xt[__fvm_k]}"
                if (( __fvm_y == 1 )); then __fvm_w=${__fvm_w/entries/entry}; elif (( __fvm_y > 5 )); then __fvm_w+=", $__FV_FM_ELL"; fi
            fi
            if [[ -n ${__fvmc_xu[__fvm_k]-} ]]; then __fvm_w+="${__fvm_w:+; }copied without what a folder in it holds that cannot be read"; fi
            fv.fm._cpErr "$__fvm_k" "$__fvm_w"
        # (between the two renames of fv.fm._mvRen: the name it has now)
        elif [[ ${__fvmc_rt[__fvm_k]-} == r && ${__fvmc_pl[__fvm_k]-} == 2 ]]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]}"
        elif [[ -n $__fvm_mv ]]; then fv.fm._cpErr "$__fvm_k" "$__fvm_mv"
        elif [ "${__fvmc_pl[__fvm_k]-}" = 2 ]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]}"
        elif (( __fvm_cx )); then fv.fm._cpErr "$__fvm_k" 'not copied (cancelled)'
        elif [[ ${__fvmc_bad[__fvm_k]-} == 'link to '* ]]; then fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]}"
        else fv.fm._cpErr "$__fvm_k" "${__fvmc_bad[__fvm_k]:-could not be moved into place}" 1; fi
    done
    if (( ! __fvm_cx )); then fv.fm._cpNote; fi
    fv.fm._cpEnd
    return "$(( __fvm_cx * 3 ))"
}

# fv.fm._cpEnd — the job of a copy or a move closed (fv.fm.jobEnd): S is removed where T is now
# (fv.fm._cpFind), if its path is no longer it; one that stays is a note, by the path it has now
fv.fm._cpEnd() {
    local __fvm_s
    if ! fv.fm._cpHere && fv.fm._cpFind; then fv.fm._jmoved "$REPLY" || :; fi
    # (the end of the job forgets it)
    fv.fm._jget stage
    __fvm_s=${REPLY:-$__fvmc_s}
    if ! fv.fm.jobEnd; then
        fv.fm._nm "$__fvm_s" 100
        __FV_FM_CPN+=("The $__fvmc_w's staging folder could not be removed: $REPLY")
    fi
    return 0
}

# fv.fm._cpHere — rc 0: T's path is still the held folder, and S (while the
# job has one) is in it: where no fd tells folders apart (JFD 0), another one
# put at T's path has none. REPLY kept
fv.fm._cpHere() {
    local REPLY=''
    if [[ -n $__fvmc_fd ]] && ! fv.fm._held "$__fvmc_t" "$__fvmc_fd"; then return 1; fi
    fv.fm._jget stage
    [[ -z $REPLY || -d $__fvmc_s ]]
}

# fv.fm._cpFind — REPLY = where the held T is now, its path no longer it: the
# physical path of its fd (Linux), else (the Windows runtimes keep the path
# it was opened by; JFD 0: no path) the folder beside it that holds this
# job's S (with its own folder in it, once made), and is the held one where an fd tells.
# rc 1: not found (T moved to another folder), or outside the jail: S stays
fv.fm._cpFind() {
    local -
    local __fvm_f __fvm_s='' __fvm_r='' __fvm_d=${__fvmc_t%/*}/ __fvm_h __fvm_m=${__fvmc_s##*/} __fvm_n=0 RESULT
    fv.fm._heldRef "${__fvmc_fd:--}"
    __fvm_h=$REPLY
    if fv.fm._heldFd; then __fvm_n=1; fi
    set +f
    if (( __fvm_n )) && tpath.getPhysicalPath "$__fvm_h" >/dev/null && [[ $RESULT != /dev/* && $RESULT -ef $__fvm_h ]]; then __fvm_r=$RESULT __fvm_d=''; fi
    fv.fm._jget mfd
    if [[ -n $REPLY ]]; then __fvm_m+=/${REPLY##*/}; fi
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    for __fvm_f in ${__fvm_d:+"$__fvm_d"*}; do
        if [[ ! -L $__fvm_f && -d $__fvm_f/$__fvm_m && ! -L $__fvm_f/$__fvm_m ]] && { (( ! __fvm_n )) || [[ $__fvm_f -ef $__fvm_h ]]; }; then __fvm_r=$__fvm_f; break; fi
    done
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
    REPLY=$__fvm_r
    [[ -n $REPLY ]] && { [[ -z ${KFM_JAIL+x} ]] || fv.fm._jailD "$REPLY"; } || return 1
    REPLY=$__fvm_r
}

# fv.fm._cpUnmark K — item K, placed whole, no longer marked in the panel
# fv.fm._copy ran for (its __fvmc_pn; a Retry's too), when it is that
# panel's entry
fv.fm._cpUnmark() {
    local __fvm_n=${__fvmc_it[$1]##*/}
    if [[ -z ${__fvmc_pn-} ]]; then return 0; fi
    fv.fm._join "${__FV_FM_D[__fvmc_pn]}" "$__fvm_n"
    if ! [ "$REPLY" = "${__fvmc_it[$1]}" ]; then return 0; fi
    fv.fm._lgCut "$__fvm_n"
    __fvm_n=$REPLY
    local -n __fvm_mk=__FMFV_${__fvmc_pn}_marks
    if [[ -n ${__fvm_mk[$__fvm_n]-} ]]; then __fvm_mk["$__fvm_n"]=''; fi
}

# fv.fm._cpNote — cp batches that failed (S10: a status is never hidden)
# though nothing they copied is missing: into CPN the message about an item
# placed whole, else, for a batch none of whose items is listed, its first
# line or its status. The lines about links made since (_tl) are no problem
# any more: a batch that said nothing else is not told; nor is one whose
# status bash lost (254, fv.fm._jwait) and that said nothing
fv.fm._cpNote() {
    local __fvm_b __fvm_k __fvm_j __fvm_i
    local -A __fvm_t=() __fvm_l=() __fvm_r=()
    for __fvm_j in ${__FV_FM_JLB[@]+"${!__FV_FM_JLB[@]}"}; do
        __fvm_b=k${__FV_FM_JLB[__fvm_j]}
        if [[ -n ${__fvmc_tl[k$__fvm_j]+x} ]]; then __fvm_r[$__fvm_b]=1
        elif [[ -z ${__fvm_l[$__fvm_b]+x} ]]; then __fvm_l[$__fvm_b]=${__FV_FM_JL[__fvm_j]}; fi
    done
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ -z ${__fvmc_b[__fvm_k]-} ]]; then continue; fi
        __fvm_b=k${__fvmc_b[__fvm_k]}
        if [ "${__FV_FM_JRC[${__fvm_b#k}]-}" = 0 ] || { [ "${__FV_FM_JRC[${__fvm_b#k}]-}" = 254 ] && [[ -z ${__fvm_l[$__fvm_b]-} ]]; }; then continue; fi
        if [[ -z ${__fvm_t[$__fvm_b]+x} ]]; then __fvm_t[$__fvm_b]=''; fi
        if [[ -n ${__FV_FM_EPX[k${__fvmc_it[__fvm_k]}]+x} ]]; then __fvm_t[$__fvm_b]=1; continue; fi
        fv.fm._cpSay "${__fvmc_it[__fvm_k]}" "$__fvmc_q/${__fvmc_nm[__fvm_k]}" "$__fvmc_s/${__fvmc_nm[__fvm_k]}" || continue
        if [[ -n ${__fvmc_tl[k$__fvm_i]+x} ]]; then continue; fi
        __fvm_t[$__fvm_b]=1 __fvm_j=$REPLY
        fv.fm._nm "${__fvmc_nm[__fvm_k]}" 40
        __FV_FM_CPN+=("Copied, but cp reported a problem with $REPLY: $__fvm_j")
    done
    for __fvm_b in ${__fvm_t[@]+"${!__fvm_t[@]}"}; do
        if [[ -n ${__fvm_t[$__fvm_b]} || ( -n ${__fvm_r[$__fvm_b]-} && -z ${__fvm_l[$__fvm_b]-} ) ]]; then continue; fi
        fv.fm._nm "${__fvm_l[$__fvm_b]-status ${__FV_FM_JRC[${__fvm_b#k}]-}}" 150
        __FV_FM_CPN+=("Copied, but cp reported a problem: $REPLY")
    done
}

# fv.fm._cpVerify — 4.: the items of __fvmc_v (their cp batch failed) against
# their staged copies. Into _bad: not placed; _xn / _xt / _xu: placed without
# something; _lk / _lr, _rk / _rr: fv.fm._cpFix's work. An item whose only
# fault is that a find run it shared failed (`error`) is compared again
# without the others while that leaves fewer. The staged names are distinct
# (_cpFold, _cpNames), so the compare's look for two copies that are one file
# is left out (-a 0; `alike` means nothing here): `alias` is a copy that is
# its source. rc 1 cancelled
fv.fm._cpVerify() {
    local __fvm_k __fvm_j __fvm_i __fvm_r __fvm_w __fvm_p
    local -a __fvm_ix=() __fvm_ag=() __fvm_ky=() __fvm_sk=()
    __fvm_ix=("${__fvmc_v[@]}")
    local -a fmcp_a=() fmcp_b=() fmcp_p_i=() fmcp_p_p=() fmcp_am_r=() fmcp_am_x=() fmcp_am_i=() fmcp_am_p=() fmcp_am_k=() fmcp_am_z=() \
        fmcp_bm_r=() fmcp_bm_x=() fmcp_bm_i=() fmcp_bm_p=() fmcp_bm_k=() fmcp_bm_z=()
    while (( ${#__fvm_ix[@]} )); do
        fmcp_a=() fmcp_b=() fmcp_p_i=() fmcp_p_p=() __fvm_ky=() __fvm_ag=() __fvm_sk=()
        for __fvm_k in "${__fvm_ix[@]}"; do
            __fvm_p=$__fvmc_s/${__fvmc_nm[__fvm_k]}
            if [[ -e $__fvm_p || -L $__fvm_p ]]; then
                fmcp_p_i+=("${#__fvm_ky[@]}") fmcp_p_p+=(.)
                __fvm_ky+=("$__fvm_k") fmcp_a+=("${__fvmc_it[__fvm_k]}") fmcp_b+=("$__fvm_p")
            elif [[ -L ${__fvmc_it[__fvm_k]} ]]; then __fvmc_lk+=("$__fvm_k") __fvmc_lr+=('')
            else __fvmc_bad[__fvm_k]='not copied'; fi
        done
        if (( ! ${#__fvm_ky[@]} )); then return 0; fi
        __fvm_r=0
        fv.fm.jobManifest fmcp_a fmcp_am || __fvm_r=$?
        if (( ! __fvm_r )); then fv.fm.jobManifest fmcp_b fmcp_bm || __fvm_r=$?; fi
        if (( ! __fvm_r )); then fv.fm.mfCompare -a 0 fmcp_am fmcp_bm fmcp_p || __fvm_r=$?; fi
        if (( __fvm_r == 1 )); then return 1; fi
        for __fvm_j in "${!__fvm_ky[@]}"; do
            __fvm_k=${__fvm_ky[__fvm_j]} __fvm_w=" ${__FV_FM_VR[__fvm_j]-} "
            if (( __fvm_r )); then __fvmc_bad[__fvm_k]='not copied: its copy could not be checked'; continue; fi
            if [[ $__fvm_w == *' copy-unreadable '* || $__fvm_w == *' alias '* || $__fvm_w == *' gone '* ]]; then
                fv.fm.mfWhy "$__fvm_j" || :
                __fvmc_bad[__fvm_k]="not copied: $REPLY" __fvm_sk[__fvm_j]=1
            elif [[ $__fvm_w == *' error '* || $__fvm_w == *' copy-error '* ]]; then __fvm_ag+=("$__fvm_k") __fvm_sk[__fvm_j]=1
            elif [[ $__fvm_w == *' unreadable '* ]]; then __fvmc_xu[__fvm_k]=1; fi
        done
        if (( __fvm_r )); then return 0; fi
        for __fvm_i in "${!__FV_FM_VI[@]}"; do
            __fvm_j=${__FV_FM_VI[__fvm_i]} __fvm_p=${__FV_FM_VP[__fvm_i]}
            __fvm_k=${__fvm_ky[__fvm_j]}
            if [[ -n ${__fvm_sk[__fvm_j]-} ]]; then continue; fi
            if [[ -z $__fvm_p ]]; then __fvmc_bad[__fvm_k]='not copied whole'; continue; fi
            case ${__FV_FM_VC[__fvm_i]} in
                u) __fvmc_bad[__fvm_k]='not copied: the size of its copy cannot be read' ;;
                m) if [[ -L ${__fvmc_it[__fvm_k]}/$__fvm_p ]]; then __fvmc_lk+=("$__fvm_k") __fvmc_lr+=("$__fvm_p"); else fv.fm._cpMiss "$__fvm_k" "$__fvm_p"; fi ;;
                *) __fvmc_rk+=("$__fvm_k") __fvmc_rr+=("$__fvm_p"); fv.fm._cpMiss "$__fvm_k" "$__fvm_p" ;;
            esac
        done
        if (( ${#__fvm_ag[@]} == ${#__fvm_ky[@]} )); then
            for __fvm_k in "${__fvm_ag[@]}"; do __fvmc_bad[__fvm_k]='not copied: its copy could not be checked'; done
            return 0
        fi
        __fvm_ix=(${__fvm_ag[@]+"${__fvm_ag[@]}"})
    done
}

# fv.fm._cpFix — the staged copies made right (4., 5.): the entries of _rk /
# _rr removed (one still there: its item is not placed), the links of _lk /
# _lr made, the folders changed given their source's time; one its owner
# cannot write is written with u+w, taken off again. rc 1 cancelled
fv.fm._cpFix() {
    local __fvm_k __fvm_j __fvm_p __fvm_r __fvm_c __fvm_y __fvm_f __fvm_i
    local __fvm_v=0
    local -a __fvm_rp=() __fvm_ll=() __fvm_lb=() __fvm_un=() __fvm_a=() __fvm_m=() __fvm_g=() __fvm_ps=() __fvm_pd=() __fvm_t=() __fvm_o=() __fvm_sk=() __fvm_ix=()
    local -A __fvm_se=() __fvm_ms=()
    for __fvm_j in "${!__fvmc_rk[@]}"; do
        __fvm_k=${__fvmc_rk[__fvm_j]} __fvm_r=${__fvmc_rr[__fvm_j]}
        if [[ -n ${__fvmc_bad[__fvm_k]-} ]]; then continue; fi
        __fvm_a+=("$__fvmc_q/${__fvmc_nm[__fvm_k]}/$__fvm_r")
        fv.fm._cpPar "$__fvm_k" "$__fvm_r"
    done
    for __fvm_j in "${!__fvmc_lk[@]}"; do
        __fvm_k=${__fvmc_lk[__fvm_j]} __fvm_r=${__fvmc_lr[__fvm_j]}
        if [[ -n ${__fvmc_bad[__fvm_k]-} ]]; then continue; fi
        if [[ -n $__fvm_r ]] && ! fv.fm._cpPar "$__fvm_k" "$__fvm_r"; then fv.fm._cpMiss "$__fvm_k" "$__fvm_r"; continue; fi
        __fvm_m+=("$__fvm_j") __fvm_g+=("${__fvmc_it[__fvm_k]}${__fvm_r:+/$__fvm_r}") __fvm_rp+=("${__fvmc_nm[__fvm_k]}${__fvm_r:+/$__fvm_r}")
    done
    if (( ${#__fvm_a[@]} + ${#__fvm_m[@]} == 0 )); then return 0; fi
    fv.fm._cpMode u+w __fvm_un
    if (( ${#__fvm_a[@]} )); then
        fv.fm._cpRm || return 1
        for __fvm_j in "${!__fvmc_rk[@]}"; do
            __fvm_k=${__fvmc_rk[__fvm_j]} __fvm_p=$__fvmc_s/${__fvmc_nm[__fvmc_rk[__fvm_j]]}/${__fvmc_rr[__fvm_j]}
            if fv.fm._cfIs "$__fvm_p"; then __fvmc_bad[__fvm_k]='not copied: a part of its copy that is not whole could not be removed'; fi
        done
    fi
    # (the links' targets: a file of NUL-ended ones per find batch, taken only when they are as many as the links)
    if (( ${#__fvm_g[@]} )) && fv.fm._jpv; then
        fv.fm.jobSplit __fvm_g
        fv.fm._jcount
        __fvm_ix=("${__FV_FM_JSP[@]}") __fvm_c=$REPLY
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_ix[@]}; __fvm_j++ )); do
            fv.fm._jsink || break
            __fvm_sk+=("$REPLY")
            fv.fm.jobAdd -i -w 0 -o "$REPLY" -- find -P "${__fvm_g[@]:__fvm_ix[__fvm_j]:__fvm_ix[__fvm_j + 1] - __fvm_ix[__fvm_j]}" -maxdepth 0 -printf '%l\0' || break
        done
        fv.fm.jobRun || return 1
        for __fvm_j in "${!__fvm_sk[@]}"; do
            __fvm_a=()
            { mapfile -t -d '' __fvm_a < "${__fvm_sk[__fvm_j]}"; } 2>/dev/null || :
            if ! [ "${__FV_FM_JRC[__fvm_c + __fvm_j]-}" = 0 ] || (( ${#__fvm_a[@]} != __fvm_ix[__fvm_j + 1] - __fvm_ix[__fvm_j] )); then continue; fi
            __fvm_i=${__fvm_ix[__fvm_j]}
            for __fvm_y in "${!__fvm_a[@]}"; do __fvm_t[__fvm_i + __fvm_y]=${__fvm_a[__fvm_y]}; done
        done
    fi
    # (made one by one, each a batch: made is status 0 and a link there — a name T folds into another's
    # link is not —; -n: never into the folder such a link names; again while a round made any: a link to a link.
    # A status bash lost (254) does not tell whose the link there is: what that round made is removed and the
    # round done again, twice at most)
    __fvm_ix=(${__fvm_m[@]+"${!__fvm_m[@]}"})
    while (( ${#__fvm_ix[@]} )); do
        __fvm_o=() __fvm_lb=() __fvm_a=() __fvm_c=0
        for __fvm_y in "${__fvm_ix[@]}"; do
            __fvm_p=${__fvm_rp[__fvm_y]}
            if [[ -n ${__fvm_t[__fvm_y]-} ]] && ! [[ -e $__fvmc_s/$__fvm_p || -L $__fvmc_s/$__fvm_p ]]; then
                fv.fm._jcount
                __fvm_lb[__fvm_y]=$REPLY __fvm_ll[__fvm_y]=$REPLY
                fv.fm._cpAdd 0 ln -s -n -- "${__fvm_t[__fvm_y]}" "$__fvmc_q/$__fvm_p"
            fi
        done
        fv.fm.jobRun || return 1
        for __fvm_y in ${__fvm_lb[@]+"${!__fvm_lb[@]}"}; do
            if [ "${__FV_FM_JRC[${__fvm_lb[__fvm_y]}]-}" = 254 ]; then __fvm_c=1; fi
            if [[ -L $__fvmc_s/${__fvm_rp[__fvm_y]} ]]; then __fvm_a+=("$__fvmc_q/${__fvm_rp[__fvm_y]}"); fi
        done
        if (( __fvm_c && __fvm_v < 2 )); then
            __fvm_v=$(( __fvm_v + 1 ))
            fv.fm._cpRm || return 1
            continue
        fi
        for __fvm_y in "${__fvm_ix[@]}"; do
            __fvm_p=${__fvm_rp[__fvm_y]}
            if [[ -z ${__fvm_lb[__fvm_y]-} || ! -L $__fvmc_s/$__fvm_p ]] || ! [ "${__FV_FM_JRC[${__fvm_lb[__fvm_y]}]-}" = 0 ]; then __fvm_o+=("$__fvm_y")
            elif fv.fm._cpSay "$__fvmc_q/$__fvm_p" "$__fvmc_s/$__fvm_p"; then __fvmc_tl[k$__fvm_i]=1; fi
        done
        if (( ${#__fvm_o[@]} == ${#__fvm_ix[@]} )); then break; fi
        __fvm_ix=(${__fvm_o[@]+"${__fvm_o[@]}"})
    done
    # (why one is not made: what its last ln said; cp's words only where no ln was run)
    if (( ${#__fvm_ix[@]} )); then
        for __fvm_j in ${__FV_FM_JLB[@]+"${!__FV_FM_JLB[@]}"}; do __fvm_ms[k${__FV_FM_JLB[__fvm_j]}]=${__FV_FM_JL[__fvm_j]##*': '}; done
    fi
    for __fvm_y in ${__fvm_ix[@]+"${__fvm_ix[@]}"}; do
        __fvm_j=${__fvm_m[__fvm_y]}
        __fvm_k=${__fvmc_lk[__fvm_j]} __fvm_r=${__fvmc_lr[__fvm_j]} __fvm_p=${__fvm_rp[__fvm_y]}
        __fvm_f='its copy could not be made'
        if [[ -n ${__fvm_ll[__fvm_y]-} ]]; then
            __fvm_f=${__fvm_ms[k${__fvm_ll[__fvm_y]}]:-$__fvm_f}
            if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ $__fvm_f == 'No such file'* ]]; then __fvm_f='Windows makes no link to what is not there'; fi
        elif fv.fm._cpSay "$__fvmc_q/$__fvm_p" "$__fvmc_s/$__fvm_p" "${__fvm_g[__fvm_y]}"; then __fvm_f=$REPLY; fi
        fv.fm._nm "${__fvm_t[__fvm_y]:-?}" 40
        if [[ -n $__fvm_r ]]; then fv.fm._cpMiss "$__fvm_k" "$__fvm_r" "link to $REPLY: $__fvm_f"
        else __fvmc_bad[__fvm_k]="link to $REPLY not made: $__fvm_f"; fi
    done
    # (-c, and only a folder still there: never one made)
    for __fvm_j in "${!__fvm_pd[@]}"; do
        __fvm_p=${__fvm_pd[__fvm_j]}
        if [[ -d $__fvmc_s/$__fvm_p && ! -L $__fvmc_s/$__fvm_p ]]; then fv.fm._cpAdd 0 touch -c -r "${__fvm_ps[__fvm_j]}" -- "$__fvmc_q/$__fvm_p"; fi
    done
    fv.fm.jobRun || return 1
    fv.fm._cpMode u-w __fvm_un
}

# fv.fm._cpRm — in fv.fm._cpFix: the staged paths of its __fvm_a removed. rc 1
# cancelled
fv.fm._cpRm() {
    local __fvm_j
    if (( ! ${#__fvm_a[@]} )); then return 0; fi
    fv.fm.jobSplit __fvm_a
    for (( __fvm_j = 0; __fvm_j + 1 < ${#__FV_FM_JSP[@]}; __fvm_j++ )); do
        fv.fm._cpAdd 0 rm -rf -- "${__fvm_a[@]:__FV_FM_JSP[__fvm_j]:__FV_FM_JSP[__fvm_j + 1] - __FV_FM_JSP[__fvm_j]}"
    done
    fv.fm.jobRun || return 1
}

# fv.fm._cpPar K REL — in fv.fm._cpFix: the staged folder of item K's entry
# REL noted once (its source for touch -r, u+w where its owner cannot write
# it). rc 1: no such folder in S
fv.fm._cpPar() {
    local __fvm_d=${__fvmc_nm[$1]} __fvm_e=${__fvmc_it[$1]}
    if [[ $2 == */* ]]; then __fvm_d+=/${2%/*} __fvm_e+=/${2%/*}; fi
    if [[ -L $__fvmc_s/$__fvm_d || ! -d $__fvmc_s/$__fvm_d ]]; then return 1; fi
    if [[ -n ${__fvm_se[k$__fvm_d]+x} ]]; then return 0; fi
    __fvm_se[k$__fvm_d]=1 __fvm_ps+=("$__fvm_e") __fvm_pd+=("$__fvm_d")
    if ! [[ -w $__fvmc_s/$__fvm_d ]]; then __fvm_un+=("$__fvmc_s/$__fvm_d"); fi
}

# fv.fm._cpFinish — 6.: the staged items not in _bad put into T (stage 19,
# "conflicts" below: the plan, then its batches); _pl 1 placed, 2 not, _bad
# why. From here (_fin 1) a cancel leaves S to fv.fm.jobEnd (fv.fm._jkeep). Between the
# look at T/NAME and the rename mv's -n is what keeps an entry made in T
# (BSD's mv takes a link to nothing for none: a known limit). rc 1 cancelled
fv.fm._cpFinish() {
    local __fvm_k __fvm_j __fvm_p __fvm_r=0 __fvm_t=0 __fvm_w=0 __fvmw_i=0 __fvmw_g=0 __fvmw_ph=0 __fvmw_nc=0
    local -a __fvm_a=() __fvm_rw=() __fvm_m=() __fvm_ms=() __fvm_mm=() __fvm_dn=() __fvm_cu=() __fvm_md=() __fvmw_dl=()
    local -a __fvmw_pe=() __fvmw_nx=() __fvmw_go=() __fvmw_gl=() __fvmw_bf=() __fvmw_bd=() __fvmw_rp=() __fvmw_rd=() __fvmw_bb=()
    local -A __fvmw_gr=() __fvmw_ch=() __fvmw_rl=()
    if ! fv.fm._jsafe "$__fvmc_s"; then return 0; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_w=1; fi
    fv.fm._jkeep 1
    __fvmc_fin=1
    fv.fm._jbsay "Placing$__FV_FM_DOTS"
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ ${__fvmc_rt[__fvm_k]-} == r ]]; then fv.fm._mvRen "$__fvm_k" || return 1; fi; done
    fv.fm._cfWalk f || return 1
    fv.fm._cpMode u+w __fvm_m
    __fvmw_pe=(${__fvmc_yp[@]+"${!__fvmc_yp[@]}"})
    while (( ${#__fvmw_pe[@]} )); do
        __fvmw_ph=0 __fvmw_i=0 __fvmw_nc=0 __fvmw_go=() __fvmw_gl=() __fvmw_bf=() __fvmw_bd=() __fvmw_gr=()
        fv.fm._jwork fv.fm._cfB || __fvm_r=1
        if ! fv.fm._cpHere; then __fvmw_pe=(); break; fi
        for __fvm_j in ${__fvmw_bf[@]+"${!__fvmw_bf[@]}"}; do
            __fvm_a=()
            { mapfile -t -d '' __fvm_a < "${__fvmw_bf[__fvm_j]}"; } 2>/dev/null || :
            for __fvm_p in ${__fvm_a[@]+"${__fvm_a[@]}"}; do
                __fvm_k=changed
                if [[ $__fvm_p == */ ]]; then __fvm_k=lost __fvm_p=${__fvm_p%/}; fi
                __fvmw_ch[k${__fvmw_bd[__fvm_j]:+${__fvmw_bd[__fvm_j]}/}$__fvm_p]=$__fvm_k
            done
        done
        # (an `mv -f` that failed: what it has replaced all the same is read)
        __fvmw_i=0 __fvmw_rp=() __fvmw_rd=()
        fv.fm._jwork fv.fm._cfR || { __fvm_r=1; while fv.fm._cfR; do :; done; }
        if (( ${#__fvmw_rp[@]} )); then fv.fm._cfStat __fvmw_rp __fvmw_rd || { __fvm_r=1; fv.fm._cfStat __fvmw_rp __fvmw_rd || :; }; fi
        __fvmw_i=0 __fvmw_nx=() __fvmw_rl=()
        fv.fm._jwork fv.fm._cfV || { __fvm_r=1; while fv.fm._cfV; do :; done; }
        __fvmw_pe=(${__fvmw_nx[@]+"${__fvmw_nx[@]}"}) __fvm_t=$(( __fvm_t + 1 ))
        # (Windows renames no folder while a program has a file in it open: a scanner looks at each new one
        # for a moment; what is not placed yet is tried again, 4 times, half a second apart. Elsewhere again
        # only when the file to be replaced is gone)
        if (( __fvm_r || __fvm_t > 4 || ! (__fvm_w || __fvmw_nc) )); then break; fi
        if (( __fvm_w && ${#__fvmw_pe[@]} )); then
            fv.fm._cpAdd 0 sleep 0.5
            fv.fm.jobRun || { __fvm_r=1; break; }
        fi
    done
    for __fvm_j in ${__fvmw_pe[@]+"${__fvmw_pe[@]}"}; do if (( __fvm_r )); then fv.fm._cfEnd "$__fvm_j" cancelled; else fv.fm._cfEnd "$__fvm_j" stuck; fi; done
    # (one item with a new name, renamed: is it what is there under that name?)
    if (( __fvmc_mv )) && [[ -n $__fvmc_n ]] && fv.fm._cpHere; then
        for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ ${__fvmc_rt[__fvm_k]-} == s && ${__fvmc_pl[__fvm_k]-} == 1 ]]; then fv.fm._mvNew "$__fvm_k" "${__fvmc_it[__fvm_k]##*/}" || :; fi; done
    fi
    __fvm_m=() __fvmw_rl=()
    for __fvm_j in ${__fvm_rw[@]+"${__fvm_rw[@]}"}; do
        __fvm_p=${__fvmc_yp[__fvm_j]}
        fv.fm._cfSrc "${__fvmc_yk[__fvm_j]}" "$__fvm_p" "${__fvmc_yr[__fvm_j]}"
        # (a move's own folder, not moved: its mode back, T there or not)
        if [[ ${__fvmc_rt[${__fvmc_yk[__fvm_j]}]-} == s && -d $REPLY && ! -L $REPLY ]]; then __fvm_ms+=("$REPLY"); continue; fi
        if ! fv.fm._cfIs "$REPLY"; then
            if [[ $__fvm_p == */* ]] && ! fv.fm._cfReal "${__fvm_p%/*}"; then continue; fi
            REPLY=$__fvmc_d$__fvm_p
        fi
        if [[ -d $REPLY && ! -L $REPLY ]]; then __fvm_m+=("$REPLY"); fi
    done
    fv.fm._cpMode u-w __fvm_ms
    if ! fv.fm._cpHere; then return "$__fvm_r"; fi
    fv.fm._cpMode u-w __fvm_m
    # (a move's source folders emptied by the merge)
    if (( ${#__fvm_md[@]} )); then
        for (( __fvm_j = ${#__fvm_md[@]} - 1; __fvm_j >= 0; __fvm_j-- )); do __fvmw_dl+=("${__fvm_md[__fvm_j]}"); done
        fv.fm._mvRmd || __fvm_r=1
    fi
    for __fvm_k in ${__fvm_mm[@]+"${__fvm_mm[@]}"}; do
        if [[ -z ${__fvm_cu[__fvm_k]-} ]]; then
            __fvmc_pl[__fvm_k]=1
            if [[ ${__fvmc_rt[__fvm_k]-} == s && -z ${__fvmc_sk[__fvm_k]-} ]] && fv.fm._cfIs "${__fvmc_it[__fvm_k]}"; then __fvmc_kp[__fvm_k]='moved, but its folder is still there: something came into it, or it could not be removed'; fi
        elif [[ -n ${__fvm_dn[__fvm_k]-} ]]; then __fvmc_pl[__fvm_k]=2 __fvmc_bad[__fvm_k]='copied in part (cancelled)'; fi
    done
    return "$__fvm_r"
}

# fv.fm._copy [mv|ren] — F5 in the active panel (see above). Nothing to copy (`..`):
# nothing. mv: F6; ren: Shift+F6, the focused entry only ("move" below): the
# panel's folder is held before the box (_sh), as F8's
fv.fm._copy() {
    if [[ -z ${1-} ]]; then fv.fm._cpKey copy; return; fi
    local __fvmc_so=1
    local -A __fvmc_sh=()
    fv.fm._cpKey "$1"
    fv.fm._mvDrop
}

# fv.fm._cpKey copy|mv|ren — fv.fm._copy's body
fv.fm._cpKey() {
    local __fvm_an __fvm_e __fvm_x __fvmc_pn __fvmc_to='' __fvmc_as='' __fvm_v=move
    local -a __fvm_tg=() fmcp_it=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    __fvmc_pn=$__fvm_an
    if [ "$1" = copy ]; then __fvm_v=copy; fv.fm._targets "$__fvm_an" __fvm_tg all || return 0
    else
        if [ "$1" = mv ]; then fv.fm._targets "$__fvm_an" __fvm_tg || :
        else
            __fvm_v=rename
            local -n __fvm_or=__FMFV_${__fvm_an}_ord
            fv.fm._pull "$__fvm_an"
            __fvm_e=${__fvm_or[${__FV_FM_FOC[__fvm_an]:-0}]-} REPLY=0
            if [[ -n $__fvm_e ]] && ! fv.fm._isUp "$__fvm_an" "$__fvm_e"; then if fv.fm._keep "$__fvm_an" "$__fvm_e"; then REPLY=1; else __fvm_tg=("$__fvm_e"); fi; fi
        fi
        if (( ! ${#__fvm_tg[@]} )); then
            if (( ${REPLY:-0} )); then fv.fm._msg '%s' "Cannot $__fvm_v: a folder that holds this panel, or a root"; fi
            return 0
        fi
        fv.fm._hold "${__FV_FM_D[__fvm_an]}"
        if [[ -n $REPLY ]]; then __fvmc_sh[k${__FV_FM_D[__fvm_an]}]=$REPLY; fi
    fi
    fv.fm._lgNames "$__fvm_an" __fvm_tg
    for __fvm_e in ${__fvm_tg[@]+"${__fvm_tg[@]}"}; do if fv.fm._lgPath "$__fvm_an" "$__fvm_e"; then fmcp_it+=("$REPLY"); fi; done
    if (( ! ${#fmcp_it[@]} )); then return 0; fi
    # (`Verb NAME to:` in one row: the name is cut, never the end)
    local __fvm_sw __fvm_sh __fvm_tw
    fv.fm._scr
    __fvm_tw=$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 5 ))
    __fvm_x=$__fvm_v
    if [ "$1" = ren ]; then __fvm_x=Rename; fi
    fv.fm._many "$__fvm_an" __fvm_tg "$(( __fvm_tw - ${#__fvm_x} - 6 ))"
    if (( ${#__fvm_tg[@]} > 1 && ${#__fvm_x} + ${#REPLY} + 6 > __fvm_tw )); then REPLY="${#__fvm_tg[@]} items"; fi
    if [ "$1" = ren ]; then
        fv.fm._cpDlg "Rename $REPLY to:" "${fmcp_it[0]##*/}" Rename || return 0
        __fvm_x=$REPLY
        if ! fv.fm._rnTo "$__fvm_an" "$__fvm_x" "${fmcp_it[0]}"; then
            if [[ -n $REPLY ]]; then fv.fm._msg 'Cannot rename to %s: %s' "$__fvm_x" "$REPLY"; fi
            return 0
        fi
    else
        fv.fm._cpDlg "${__fvm_v^} $REPLY to:" "${__FV_FM_D[1 - __fvm_an]-}" "${__fvm_v^}" || return 0
        __fvm_x=$REPLY
        if ! fv.fm._cpTo "$__fvm_an" "$__fvm_x" "${#fmcp_it[@]}"; then
            fv.fm._msg "Cannot $__fvm_v to %s: %s" "$__fvm_x" "$REPLY"
            return 0
        fi
    fi
    if [ "$1" = copy ]; then fv.fm.copyItems fmcp_it "$__fvmc_to" "$__fvmc_as" || :; return 0; fi
    fv.fm.moveItems fmcp_it "$__fvmc_to" "$__fvmc_as" || :
    # (renamed: the focus on the new name)
    if [[ -n $__fvmc_as && $__fvmc_to -ef ${__FV_FM_D[__fvm_an]} ]]; then
        # (rc 1, the old name is not listed any more: only then)
        local RESULT __fvm_r=0
        tdirectory.hasEntry "${fmcp_it[0]}" || __fvm_r=$?
        if (( __fvm_r == 1 )); then fv.fm._lgCut "$__fvmc_as"; fv.fm._focus "$__fvm_an" "$REPLY" || :; fi
    fi
}

# fv.fm._rnTo N TEXT PATH — Shift+F6's line read: the new name of PATH, an
# entry of panel N (_to its folder, _as the name). rc 1, REPLY why not ('' the
# name it has). A folder is not merged into another by a rename: F6 does that
fv.fm._rnTo() {
    REPLY=''
    if [ "$2" = "${3##*/}" ]; then return 1; fi
    if [[ $2 == */* ]] || { [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ $2 == *\\* ]]; }; then REPLY='a name has no / in it (F6 moves to another folder)'; return 1; fi
    if [ "$2" = . ] || [ "$2" = .. ]; then REPLY='it is a folder itself'; return 1; fi
    __fvmc_to=${__FV_FM_D[$1]} __fvmc_as=$2
    fv.fm._join "$__fvmc_to" "$2"
    local RESULT
    # (only sameEntry's 0, the folder is PATH under this spelling, lets it through)
    if [[ -d $REPLY && ! -L $REPLY ]] && ! tdirectory.sameEntry "$3" "$REPLY"; then REPLY='a folder of that name is there'; return 1; fi
}

# fv.fm._cpTo N TEXT COUNT — the target line read, for COUNT items of panel
# N: __fvmc_to the folder, __fvmc_as the new name ('' none). TEXT absolute
# (/…; C:/…, C:\…, \\host\… on the Windows runtimes) or relative to panel N's
# folder, `..` textually (fv.fm._abs: as kfm's cd). An existing folder, a link
# to one too: into it. Else, one item and no `/`, `.` or `..` at the end:
# that name in its folder, which must exist (a name taken is the engine's to
# list). rc 1, REPLY why not
fv.fm._cpTo() {
    local __fvm_p=$2 __fvm_d __fvm_c __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_a=0
    __fvmc_to='' __fvmc_as=''
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_p=${__fvm_p//\\//}
        if [[ $__fvm_p == ["$__fvm_l"]: || $__fvm_p == ["$__fvm_l"]:/* ]]; then __fvm_a=1
        elif [[ $__fvm_p == ["$__fvm_l"]:* ]]; then REPLY="a drive's path needs a / after its colon"; return 1; fi
    fi
    if (( ! __fvm_a )) && ! [[ $__fvm_p == /* ]]; then fv.fm._join "${__FV_FM_D[$1]-}" "$__fvm_p"; __fvm_p=$REPLY; fi
    __fvm_c=${__fvm_p##*/}
    fv.fm._abs "$__fvm_p"
    __fvm_p=$REPLY
    if [[ -d $__fvm_p ]]; then __fvmc_to=$__fvm_p; return 0; fi
    __fvm_d=${__fvm_p%/*}
    if [[ -z $__fvm_d ]]; then __fvm_d=/; elif [[ $__fvm_d == ["$__fvm_l"]: ]]; then __fvm_d+=/; fi
    if (( $3 == 1 )) && [[ -n $__fvm_c && -d $__fvm_d ]] && ! [ "$__fvm_c" = . ] && ! [ "$__fvm_c" = .. ]; then
        __fvmc_to=$__fvm_d __fvmc_as=${__fvm_p##*/}
        return 0
    fi
    REPLY='no such folder (F7 makes one)'
    if [[ -e $__fvm_p || -L $__fvm_p ]]; then REPLY='it is not a folder'; fi
    return 1
}

# fv.fm._cpDlg LABEL DIR [TITLE] — F5's box (TITLE Copy; F6's; Shift+F6's
# Rename: no history) (64 wide at most, 9 high; fv.fm._msg's
# frame): LABEL over an input line that holds DIR, all selected, with a
# history (list HLC: Down on the line; OK records it), [OK] (the default) and
# [Cancel]. rc 0, REPLY = the text; 1: Cancel, Esc, Ctrl+C, nothing in the
# line, no box. The line shows no control character and has an end: left as
# it came it is DIR itself (then without a history: it would keep the path
# shown, not the real one). A plain name, not a reserved one: as fvfmhist
fv.fm._cpDlg() {
    local __fvm_w __fvm_x __fvm_y __fvm_d=fvfmcopy __fvm_i __fvm_s __fvm_r __fvm_t='' __fvm_sw __fvm_sh
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw )) __fvm_y=$(( (__fvm_sh - 9) / 2 ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    REPLY=''
    TDialog.new "$__fvm_d" "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 9 ))" "${3:-Copy}" || return 1
    [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]] || return 1
    fv.views._newReserved "$__fvm_d" label TStaticText 3 2 "$(( __fvm_w - 2 ))" 3 "$1" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" input TInputLine 3 3 "$(( __fvm_w - 6 ))" 4 1024 || :
    __fvm_i=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_i" || :
    fv.dialogs.setText "$__fvm_i" "$2" || :
    fv.dialogs.getText "$__fvm_i" || :
    __fvm_s=$RESULT
    if [ "$__fvm_s" = "$2" ] && ! [ "${3-}" = Rename ]; then
        fv.views._newReserved "$__fvm_d" hist THistory "$(( __fvm_w - 6 ))" 3 "$(( __fvm_w - 3 ))" 4 "$__fvm_i" "$__FV_FM_HLC" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    fi
    __fvm_x=$(( (__fvm_w - 22) / 2 ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" 5 "$(( __fvm_x + 10 ))" 7 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton "$(( __fvm_x + 12 ))" 5 "$(( __fvm_x + 22 ))" 7 Cancel cmCancel "$FV_BF_NORMAL" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_r=${RESULT-}
    if [ "$__fvm_r" = cmOK ] && fv.dialogs.getText "$__fvm_i"; then __fvm_t=$RESULT; fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    if [[ -n $__fvm_t ]] && [ "$__fvm_t" = "$__fvm_s" ]; then __fvm_t=$2; fi
    REPLY=$__fvm_t
    [[ -n $__fvm_t ]]
}

# ---- names longer than the runtime's (Windows; FM-N31) -------------------------------------------
# Windows allows names of 255 characters, the Windows runtimes 255 bytes in UTF-8:
# they list what is longer under a cut name and open nothing by it. Windows' own
# programs can, by the whole name (tdirectory.entriesFull), so F5, F6, Shift+F6, F8 and F3
# work on such an entry through them:
#
# * fv.fm._lgNames puts the whole names beside the targets before any question, so
#   the question shows them. Of rows that look alike (the same when cut) each has its own; one
#   whose name is not known for certain is left out, with a box. From there on an item's path
#   ends in the whole name: more than 255 bytes, which no other path has (fv.fm._lgIs).
# * fv.fm.delItems and fv.fm._cpItems do the other items first, as ever, then these: a
#   job of their own (fv.fm._lgDel, fv.fm._lgCp), a batch an item, the sh text LGS with
#   cmd's del, rd, copy and move and with robocopy. Each batch looks at the entry
#   before and after: its status is what is there then, not what cmd says (del's status is
#   0 when it deleted nothing, move writes over a file without a word).
# * Refused: a name the target has already (no question yet), a link, and for a copy or a move
#   a hidden or system file, which copy and move do not see. A folder is copied whole
#   or not at all, into the job's staging folder first; links in it are not copied, which is
#   told. A move to another drive is a copy, compared, then a delete.
# * F3 shows a copy with a short name; F4 says why not.

# fv.fm._lgIs PATH — rc 0: PATH ends in such a whole name. No fork
fv.fm._lgIs() {
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || return 1
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_n=${1##*/}
    (( ${#__fvm_n} > 255 ))
}

# fv.fm._lgCut NAME — REPLY = what the runtime leaves of NAME: 255 bytes, but a
# character that lacks more than one of its bytes goes whole
fv.fm._lgCut() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i=256
    REPLY=$1
    if (( ${#1} < 256 )); then return 0; fi
    while [[ ${1:__fvm_i:1} == [$'\x80'-$'\xbf'] ]]; do __fvm_i=$(( __fvm_i - 1 )); done
    if (( __fvm_i == 256 )); then __fvm_i=255; fi
    REPLY=${1:0:__fvm_i}
}

# fv.fm._lgTwin N E — rc 0: panel N has another row that looks like E's
fv.fm._lgTwin() {
    local -n __fvm_tn=__FMFV_${1}_name
    local __fvm_e=$2
    # (the listing is in byte order: they are neighbours)
    { (( __fvm_e )) && [ "${__fvm_tn[__fvm_e - 1]-}" = "${__fvm_tn[__fvm_e]}" ]; } || [ "${__fvm_tn[__fvm_e + 1]-}" = "${__fvm_tn[__fvm_e]}" ]
}

# fv.fm._lgNames N ARR — the caller's __fvml_fn[E] = the whole name of each entry E of ARR
# (indexes, by name) that needs one, __fvml_du[E] = 1 for one with a twin. A twin whose
# name is not known goes out of ARR (a box says so); any other keeps its cut name, by which
# the engines say that it is too long
fv.fm._lgNames() {
    local -n __fvm_ga=$2
    local __fvm_x=0
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || return 0
    fv.fm._lgLook "$1"
    if (( __fvm_x )); then fv.fm._msg '%s' "Two names here are the same for kfm, and which one is meant is not certain: read the folder again (Ctrl+R), or rename one in the Explorer"; fi
}
fv.fm._lgLook() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind
    local __fvm_e __fvm_f __fvm_k RESULT REPLY fmlf_dir=${__FV_FM_D[$1]}
    local -a __fvm_y=() __fvm_o=() __fvm_m=() fmlf_name=() fmlf_kind=() fmlf_full=()
    __fvm_f=$'\xc3\xa4'
    if (( ${#__fvm_f} == 1 )); then
        # (LC_ALL readonly and not C: no name's bytes can be counted here)
        for __fvm_e in ${__fvm_ga[@]+"${__fvm_ga[@]}"}; do if fv.fm._lgTwin "$1" "$__fvm_e"; then __fvm_x=1; else __fvm_o+=("$__fvm_e"); fi; done
        __fvm_ga=(${__fvm_o[@]+"${__fvm_o[@]}"})
        return 0
    fi
    for __fvm_e in ${__fvm_ga[@]+"${__fvm_ga[@]}"}; do
        if (( ${#__fvm_nm[__fvm_e]} < 253 )); then continue; fi
        if fv.fm._lgTwin "$1" "$__fvm_e"; then __fvml_du[__fvm_e]=1; else fv.fm._join "$fmlf_dir" "${__fvm_nm[__fvm_e]}"; if [[ -e $REPLY || -L $REPLY ]]; then continue; fi; fi
        __fvm_y[__fvm_e]=1
    done
    if (( ! ${#__fvm_y[@]} )); then return 0; fi
    for __fvm_e in "${!__fvm_nm[@]}"; do
        if (( ${#__fvm_nm[__fvm_e]} < 253 )); then continue; fi
        __fvm_m[__fvm_e]=${#fmlf_name[@]} fmlf_name+=("${__fvm_nm[__fvm_e]}") fmlf_kind+=("${__fvm_kd[__fvm_e]-}")
    done
    tdirectory.entriesFull fmlf >/dev/null 2>&1 || :
    for __fvm_e in "${__fvm_ga[@]}"; do
        if [[ -n ${__fvm_y[__fvm_e]-} ]]; then
            __fvm_f=${fmlf_full[${__fvm_m[__fvm_e]}]-}
            if (( ${#__fvm_f} > 255 )); then __fvml_fn[__fvm_e]=$__fvm_f
            elif [[ -z $__fvm_f && -n ${__fvml_du[__fvm_e]-} ]]; then __fvm_x=1; continue; fi
        fi
        __fvm_o+=("$__fvm_e")
    done
    __fvm_ga=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._lgPath N E — fv.fm._epath with the whole name, where __fvml_fn has one
fv.fm._lgPath() {
    if [[ -n ${__fvml_fn[$2]-} ]]; then fv.fm._join "${__FV_FM_D[$1]}" "${__fvml_fn[$2]}"; else fv.fm._epath "$1" "$2"; fi
}

# The sh text, run in C.UTF-8 (the locale the names are given to Windows in): OP BIN SYS32
# ARGS… — del KIND DIR NAME (KIND the question's: f, d with all in it, e an empty folder);
# cp|mv DIR NAME T TNAME STAGE K; src with mv's words (its source, once 30 said so); get DIR NAME
# T TNAME; at DIR NAME (0 there, 10 not); rd PATH (a staging folder). The
# names go to cmd in variables that it puts in after it has read its line (/v:on: a
# %, & or ! in one means nothing), as \\?\… (no limit for the path's length). Status: 0 done
# and seen to be; 10 gone, 11 T has the name, 12 a link, 13 hidden or system, 14 not
# done, 15 the source changed after its copy (kept), 16 the copy not whole (nothing in T), 17 into
# itself, 18 done but for the links in it (a move: source kept), 19 no tools, 20 another kind by now,
# 21 a . or a blank ends the name (robocopy and `if exist` take it for the name without), 22 a
# folder not deleted, or only in part, 23 the same of a source whose copy is there, 30 a move to
# another drive: the copy is in its place, now `src`. That is a batch of its own, so a cancel can be
# told truly; it compares once more, as somebody may have written to the source meanwhile
__FV_FM_LGS='
op=$1 b=$2 w=$3
shift 3
unset DIRCMD COPYCMD
nl="
"
export KA KB MSYS2_ARG_CONV_EXCL="*" MSYS2_ENV_CONV_EXCL="*"
[ -x "$w/cmd.exe" ] || exit 19
run() { "$w/cmd.exe" /d /v:on /c "$@" </dev/null >/dev/null 2>&1; }
win() {
    p=$("$b/cygpath" -w -- "$1") || exit 19
    case $p in
        "\\\\?\\"*) ;;
        "\\\\"*) p="\\\\?\\UNC\\${p#??}" ;;
        *) p="\\\\?\\$p" ;;
    esac
    p=${p%"\\"}
}
has() { KA="\"$1\""; run "if exist !KA! (exit 7) else exit 8"; [ $? = 7 ]; }
# k d a folder, f a file, l a link; h 1 hidden or system. (PATH\* and not PATH\, which a
# network path has for a file too)
kind() {
    KA="\"$1\"" KB="\"$1\\*\"" k= h=
    run "if not exist !KA! (exit 3) else if exist !KB! (exit 4) else exit 5"
    case $? in 4) k=d ;; 5) k=f ;; *) return ;; esac
    y=$("$w/attrib.exe" /d "$1" 2>/dev/null </dev/null)
    case ${y%%"\\\\"*} in *[HS]*) h=1 ;; esac
    if "$w/fsutil.exe" reparsepoint query "$1" </dev/null >/dev/null 2>&1; then k=l; fi
}
# (the line before the last of `dir`: "1 File(s) 5 bytes" in the system'"'"'s language;
# `for %I` takes the ? of \\?\ for a wildcard)
size() {
    KA="\"$1\""
    z=$("$w/cmd.exe" /d /v:on /c "dir /a /-c !KA!" 2>/dev/null </dev/null) || { z=; return; }
    z=${z%"$nl"*}
    z=${z##*"$nl"}
    z=${z%"${z##*[0123456789]}"}
    z=${z##*[!0123456789]}
}
same() { size "$1"; y=$z; size "$2"; [ -n "$z" ] && [ "$y" = "$z" ]; }
# robo FROM TO WORDS…
robo() {
    case $1 in "\\\\?\\UNC\\"*) x="\\\\${1#????????}" ;; *) x=${1#????} ;; esac
    case $2 in "\\\\?\\UNC\\"*) y="\\\\${2#????????}" ;; *) y=${2#????} ;; esac
    case $x in ?:) x=$x\\ ;; esac
    case $y in ?:) y=$y\\ ;; esac
    shift 2
    "$w/robocopy.exe" "$x" "$y" "$@" /XJ /COPY:DAT /DCOPY:DAT /R:0 /W:0 /NP /NFL /NDL /NJH /NJS </dev/null >/dev/null 2>&1
}
# odd PATH: a name in it ends in a . or a blank
odd() { case $1\\ in *[.\ ]\\*) return 0 ;; esac; return 1; }
# (its folders by name: robocopy /L does not tell a new empty one; what it tells of one file)
dirs() { KA="\"$1\""; "$w/cmd.exe" /d /v:on /c "dir /s /b /a:d !KA!" 2>/dev/null </dev/null | "$b/cksum"; }
snap() { "$w/robocopy.exe" "${x:-.}" "$y" "$1" /L /TS /BYTES /NC /NDL /NJH /NJS 2>/dev/null </dev/null | "$b/cksum"; }
fid() { "$w/fsutil.exe" file queryfileid "$1" 2>/dev/null </dev/null; }
# (a scanner may hold what is new for a moment: tried again)
put() {
    n=0
    while :; do
        KA="\"$1\"" KB="\"$2\""
        run "if exist !KB! (exit 9) else move /-y !KA! !KB!"
        if [ $? = 9 ]; then return 11; fi
        if has "$2" && ! has "$1"; then return 0; fi
        n=$((n + 1))
        if [ $n -gt 4 ]; then return 14; fi
        "$b/sleep" 0.5
    done
}
zap() {
    n=0
    while :; do
        KA="\"$1\""
        case $2 in d) run "rd /s /q !KA!" ;; e) run "rd !KA!" ;; *) run "del /f /q /a !KA!" ;; esac
        if ! has "$1"; then return 0; fi
        n=$((n + 1))
        if [ $n -gt 2 ]; then return 14; fi
        "$b/sleep" 0.5
    done
}
if [ "$op" = rd ]; then win "$1"; zap "$p" d; exit; fi
if [ "$op" = del ]; then q=$1; shift; fi
win "$1"
d=$p s=$p\\$2
if [ "$op" = at ]; then has "$s" || exit 10; exit 0; fi
case $2 in *[.\ ]) exit 21 ;; esac
kind "$s"
case $k in "") exit 10 ;; l) exit 12 ;; esac
if [ "$op" = del ]; then
    case $q$k in
        ff|ed) zap "$s" "$q"; exit ;;
        dd) zap "$s" d || exit 22; exit 0 ;;
    esac
    exit 20
fi
if [ -n "$h" ]; then exit 13; fi
win "$3"
t=$p\\$4
if [ "$op" = get ]; then
    if [ "$k" != f ]; then exit 20; fi
    KA="\"$s\"" KB="\"$t\""
    run "copy /b !KA! !KB!" || exit 14
    same "$s" "$t" || exit 16
    exit 0
fi
if [ "$op" = src ]; then
    # (6 the stage, c7 what mv noted there: the flag for robocopy, the check sums)
    m=$("$b/cat" -- "$5/c$6") || exit 15
    g=${m%%"$nl"*} m=${m#*"$nl"}
    n=${m%%"$nl"*} m=${m#*"$nl"}
    if [ "$k" = d ]; then
        [ "$(dirs "$s")" = "$n" ] && robo "$s" "$t" /E /L $g || exit 15
    else
        o=$p
        if [ "$2" != "$4" ]; then
            # (robocopy compares files of one name: a second name for the copy, in the stage)
            win "$5"
            o=$p\\h$6
            KA="\"$o\"" KB="\"$o\\$2\"" KC="\"$t\""
            export KC
            run "mkdir !KA! && mklink /h !KB! !KC!" || o=
        fi
        if [ -n "$o" ]; then robo "$d" "$o" "$2" /L $g || exit 15
        else
            # (no such names on that drive: size and time as they were)
            same "$s" "$t" || exit 15
            robo "$d" "$p\\n$6" "$2" /L
            [ "$(snap "$2")$nl." = "$m" ] || exit 15
        fi
    fi
    zap "$s" "$k" || exit 23
    exit 0
fi
if [ "$k" = d ]; then
    x=$("$b/cygpath" -w -l -- "$3")
    win "$x"
    case $p\\ in "$s\\"*) exit 17 ;; esac
fi
c=0
if has "$t"; then
    # (its own name in other letters: a rename all the same)
    if [ "$op" = mv ] && [ "$1/." -ef "$3/." ] && shopt -s nocasematch 2>/dev/null; then
        case $2 in "$4") if [ -n "$(fid "$s")" ] && [ "$(fid "$s")" = "$(fid "$t")" ]; then c=1; fi ;; esac
        shopt -u nocasematch
    fi
    if [ $c = 0 ]; then exit 11; fi
    KA="\"$s\"" KB="\"$t\""
    run "move !KA! !KB!" || exit 14
    exit 0
fi
# (a drive and a share of it have one number, but no rename goes from one to the other)
u=${s#"\\\\?\\UNC\\"} v=${t#"\\\\?\\UNC\\"}
if [ "$op" = mv ] && [ "$("$b/stat" -c %d -- "$1/.")" = "$("$b/stat" -c %d -- "$3/.")" ] && { { [ "$u" = "$s" ] && [ "$v" = "$t" ]; } || { [ "$u" != "$s" ] && [ "$v" != "$t" ]; }; }; then put "$s" "$t"; exit; fi
win "$5"
o=$p\\$6 l=0 g= n= m=
if odd "$s" || odd "$o"; then exit 21; fi
if [ "$k" = f ]; then
    robo "$d" "$o" "$2"
    if [ $? -ge 8 ]; then exit 14; fi
    has "$o\\$2" || exit 14
    # (exact; a drive that keeps times to 2 seconds: so)
    robo "$d" "$o" "$2" /L || { g=/FFT; robo "$d" "$o" "$2" /L $g || exit 16; }
    if [ "$op" = mv ] && [ "$2" != "$4" ]; then
        robo "$d" "$p\\n$6" "$2" /L
        m=$(snap "$2")
    fi
    o=$o\\$2
else
    n=$(dirs "$s")
    KA="\"$s\""
    if run "dir /s /b /a:l !KA!"; then l=1; fi
    robo "$s" "$o" /E
    if [ $? -ge 8 ]; then exit 14; fi
    robo "$s" "$o" /E /L || { g=/FFT; robo "$s" "$o" /E /L $g || exit 16; }
fi
if [ "$op$l" = mv0 ]; then printf "%s\n%s\n%s\n." "$g" "$n" "$m" >"$5/c$6" || exit 14; fi
put "$o" "$t" || exit
if [ $l = 1 ]; then exit 18; fi
if [ "$op" = cp ]; then exit 0; fi
exit 30
'

# fv.fm._lgCmd ARR OP ARG… — ARR (by name) = the words that run LGS. rc 1: no cygpath on PATH
fv.fm._lgCmd() {
    local -n __fvm_lc=$1
    local __fvm_b __fvm_s=${SYSTEMROOT:-${WINDIR:-C:/Windows}}
    __fvm_b=$(type -P cygpath) || return 1
    __fvm_b=${__fvm_b%/*}
    __fvm_lc=(env LC_ALL=C.UTF-8 "$__fvm_b/sh" -c "$__FV_FM_LGS" kfm "$2" "$__fvm_b" "${__fvm_s//\\//}/System32" "${@:3}")
}

# fv.fm._lgWhy STATUS WORD — REPLY = the list's text for a status of LGS; WORD deleted, copied or moved
fv.fm._lgWhy() {
    case $1 in
        10) fv.fm._delWhy gone ;;
        11) fv.fm._delWhy exists ;;
        12) REPLY='a link, and its name is too long' ;;
        13) REPLY='a hidden or system file, and its name is too long' ;;
        14) REPLY="not $2: Windows could not do it (open in a program, no right to it, or no room?)" ;;
        15) REPLY='copied;'' source kept: it changed after that' ;;
        16) REPLY="not $2: the copy was not whole" ;;
        17) fv.fm._delWhy itself ;;
        18) REPLY='copied without the links in it'; if [ "$2" = moved ]; then REPLY+=';'' source kept'; fi ;;
        20) fv.fm._delWhy kind ;;
        21) REPLY='its name is too long, and it ends in a dot or a space (or that of a folder it is in does)' ;;
        22) REPLY='not deleted, or only in part: something in it is open in a program, or there is no right to it' ;;
        23) REPLY='copied; the source is not deleted, or only in part (open in a program, no right to it?)' ;;
        *) REPLY=$__FV_FM_LONGNM ;;
    esac
}

# fv.fm._lgAt PATH — rc 0: PATH is there, by its whole name (a fork: only after a cancel)
fv.fm._lgAt() {
    local -a __fvml_c=()
    fv.fm._lgCmd __fvml_c at "${1%/*}/" "${1##*/}" && fv.fm._jtool /dev/null "${__fvml_c[@]}"
}

# fv.fm._lgLeft K WORD — item K's batch was cancelled while it ran: REPLY = what to tell, by what is
# there now, '' when it was done all the same
fv.fm._lgLeft() {
    REPLY="not $2 (cancelled)"
    if [ "$2" = deleted ]; then
        if ! fv.fm._lgAt "${__fvml_p[$1]}"; then REPLY=''
        elif [ "${__fvmd_kd[$1]:-f}" = d ]; then REPLY='deleting was cancelled: a part of it may be gone'; fi
    elif fv.fm._lgAt "${__fvmc_t%/}/${__fvmc_nm[$1]}"; then
        # (T did not have the name, and only what is whole gets it)
        REPLY=''
        if [ "$2" = moved ] && fv.fm._lgAt "${__fvml_p[$1]}"; then REPLY='copied;'' source kept (cancelled)'; fi
    fi
}

# fv.fm._lgRun WORD — the job's batches run, one an item of __fvml_k (its number in __fvml_b,
# its path in __fvml_p); then those of the sources whose copy is on another drive (30). What was
# not done is listed. __fvml_ok[K] = 1 for each done. rc 1 cancelled
fv.fm._lgRun() {
    local __fvm_k __fvm_s __fvm_cx=0
    local -a __fvm_q=()
    fv.fm.jobRun || { if (( $? == 1 )); then __fvm_cx=1; fi; }
    for __fvm_k in "${__fvml_k[@]}"; do
        if [[ -z ${__fvml_b[__fvm_k]-} ]]; then continue; fi
        __fvm_s=${__FV_FM_JRC[${__fvml_b[__fvm_k]}]-}
        if [ "$__fvm_s" = 0 ]; then __fvml_ok[__fvm_k]=1; continue; fi
        if [ "$__fvm_s" = 30 ] && (( ! __fvm_cx )); then __fvm_q+=("$__fvm_k"); continue; fi
        if [ "$__fvm_s" = 30 ]; then REPLY='copied;'' source kept (cancelled)'
        elif (( __fvm_cx )) && ! [[ $__fvm_s == [12][0123456789] ]]; then
            if [[ -z $__fvm_s ]]; then REPLY="not $1 (cancelled)"; else fv.fm._lgLeft "$__fvm_k" "$1"; fi
            if [[ -z $REPLY ]]; then __fvml_ok[__fvm_k]=1; continue; fi
        else fv.fm._lgWhy "$__fvm_s" "$1"; fi
        fv.fm.errAdd "${__fvml_p[__fvm_k]}" "$REPLY"
    done
    if (( ! ${#__fvm_q[@]} )); then return "$__fvm_cx"; fi
    for __fvm_k in "${__fvm_q[@]}"; do
        __fvm_s=${__fvml_p[__fvm_k]}
        fv.fm._lgCmd __fvml_c src "${__fvm_s%/*}/" "${__fvm_s##*/}" "$__fvmc_t" "${__fvmc_nm[__fvm_k]}" "$__fvmc_s" "l$__fvm_k" || :
        fv.fm._jcount
        __fvml_b[__fvm_k]=$REPLY
        fv.fm._nm "${__fvm_s##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
        fv.fm.jobAdd "${__fvml_c[@]}" || :
    done
    fv.fm.jobRun || { if (( $? == 1 )); then __fvm_cx=1; fi; }
    for __fvm_k in "${__fvm_q[@]}"; do
        __fvm_s=${__FV_FM_JRC[${__fvml_b[__fvm_k]}]-}
        if [ "$__fvm_s" = 0 ]; then __fvml_ok[__fvm_k]=1; continue; fi
        if (( __fvm_cx )) && ! [[ $__fvm_s == [12][0123456789] ]]; then
            REPLY='copied;'' source kept (cancelled)'
            if [[ -n $__fvm_s ]]; then
                if ! fv.fm._lgAt "${__fvml_p[__fvm_k]}"; then __fvml_ok[__fvm_k]=1; continue; fi
                REPLY='copied; deleting the source was cancelled: a part of it may be gone'
            fi
        else fv.fm._lgWhy "$__fvm_s" "$1"; fi
        fv.fm.errAdd "${__fvml_p[__fvm_k]}" "$REPLY"
    done
    return "$__fvm_cx"
}

# fv.fm._lgDel — fv.fm.delItems' items __fvml_k (checked by fv.fm._delChk). rc 1 cancelled
fv.fm._lgDel() {
    local __fvm_k __fvm_p __fvm_r=0
    local -a __fvml_b=() __fvml_p=() __fvml_ok=() __fvml_c=()
    fv.fm.jobNew Delete || return 0
    for __fvm_k in "${__fvml_k[@]}"; do
        __fvm_p=${__fvmd_it[__fvm_k]} __fvml_p[__fvm_k]=${__fvmd_it[__fvm_k]}
        if [[ -n $__fvmd_ref ]] && ! fv.fm._heldp "${__fvm_p%/*}/" "$__fvmd_ref"; then
            fv.fm._delWhy moved
            __fvmd_rf[k$__fvm_p]=$REPLY
            fv.fm.errAdd "$__fvm_p" "$REPLY"
            continue
        fi
        if ! fv.fm._lgCmd __fvml_c del "${__fvmd_kd[__fvm_k]:-f}" "${__fvm_p%/*}/" "${__fvm_p##*/}"; then fv.fm.errAdd "$__fvm_p" "$__FV_FM_LONGNM"; continue; fi
        fv.fm._jcount
        __fvml_b[__fvm_k]=$REPLY
        fv.fm._nm "${__fvm_p##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
        fv.fm.jobAdd "${__fvml_c[@]}" || :
    done
    fv.fm._lgRun deleted || __fvm_r=1
    fv.fm.jobEnd || :
    return "$__fvm_r"
}

# fv.fm._lgCp — fv.fm._cpItems' items __fvml_k, into T. rc 0; 1 no staging folder; 3 cancelled
fv.fm._lgCp() {
    local __fvm_k __fvm_p __fvm_n __fvm_w __fvm_d __fvm_r=0 __fvm_j='' __fvm_o=cp __fvm_v=copied
    local -A __fvm_jd=()
    local -a __fvml_b=() __fvml_p=() __fvml_ok=() __fvml_c=()
    if (( __fvmc_mv )); then __fvm_o=mv __fvm_v=moved; fi
    if [[ -n ${KFM_JAIL+x} ]] && fv.fm._jailOk; then __fvm_j=$REPLY; fi
    fv.fm.jobNew "${__fvmc_w^}" || return 0
    if ! fv.fm.jobStage "$__fvmc_t"; then
        for __fvm_k in "${__fvml_k[@]}"; do fv.fm.errAdd "${__fvmc_it[__fvm_k]}" "not $__fvm_v: the target folder cannot be written"; done
        fv.fm.jobEnd || :
        return 1
    fi
    __fvmc_s=$REPLY
    for __fvm_k in "${__fvml_k[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvm_n=${__fvmc_nm[__fvm_k]} __fvm_w='' __fvml_p[__fvm_k]=${__fvmc_it[__fvm_k]}
        __fvm_d=${__fvm_p%/*}/
        if ! [[ $__fvm_p == /* || $__fvm_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ]]; then __fvm_w=path
        elif [[ -n ${KFM_JAIL+x} ]]; then fv.fm._jailc "$__fvm_p"; __fvm_w=$REPLY; fi
        if [[ -z $__fvm_w && $__fvm_d -ef $__fvmc_t ]] && [ "$__fvm_n" = "${__fvm_p##*/}" ]; then __fvm_w=same; fi
        if [[ -z $__fvm_w ]] && ! fv.fm._cpHere; then __fvm_w=away; fi
        if [[ -z $__fvm_w ]] && (( __fvmc_mv )); then
            fv.fm._mvDir "${__fvm_p%/*}"
            if [[ -n ${__fvmc_sh[k$REPLY]-} ]] && ! fv.fm._held "$REPLY" "${__fvmc_sh[k$REPLY]}"; then __fvm_w=moved; fi
        fi
        if [[ -n $__fvm_w ]]; then fv.fm._delWhy "$__fvm_w"
        elif [[ -n $__fvmc_n && ( $__fvm_n == *[\"\*:\<\>\?\|\\[:cntrl:]]* || $__fvm_n == *[.\ ] ) ]]; then __fvm_w=name REPLY='refused: Windows allows no such name'
        elif ! fv.fm._lgCmd __fvml_c "$__fvm_o" "$__fvm_d" "${__fvm_p##*/}" "$__fvmc_t" "$__fvm_n" "$__fvmc_s" "l$__fvm_k"; then __fvm_w=tool REPLY=$__FV_FM_LONGNM; fi
        if [[ -n $__fvm_w ]]; then
            __fvmc_rf[k$__fvm_p]=$REPLY
            fv.fm.errAdd "$__fvm_p" "$REPLY"
            continue
        fi
        fv.fm._jcount
        __fvml_b[__fvm_k]=$REPLY
        fv.fm._nm "${__fvm_p##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
        fv.fm.jobAdd "${__fvml_c[@]}" || :
    done
    fv.fm._lgRun "$__fvm_v" || __fvm_r=3
    for __fvm_k in ${__fvml_ok[@]+"${!__fvml_ok[@]}"}; do fv.fm._cpUnmark "$__fvm_k"; done
    fv.fm._cpEnd
    __fvmc_s=''
    return "$__fvm_r"
}

# fv.fm._lgView DIR NAME — a copy of the file for F3: REPLY = its path, `long-name` and
# the file's extension in a new folder of kfm's own (the caller removes that). rc 1: none, a box says why
fv.fm._lgView() {
    local __fvm_t=${TMPDIR-} __fvm_x=${2##*.} __fvm_s=''
    local -a __fvml_c=()
    if ! [[ $__fvm_t == /* && -d $__fvm_t ]]; then __fvm_t=/tmp; fi
    if [[ $2 != *.* || -z $__fvm_x || $__fvm_x == *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789]* ]] || (( ${#__fvm_x} > 10 )); then __fvm_x=''; else __fvm_x=.$__fvm_x; fi
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    __fvm_t=${__fvm_t%/}/.kfm-vw-$BASHPID-$__FV_FM_NK
    # (mkdir -m fails on Git-bash's mounts without ACLs)
    if ( umask 077; fv.fm._jtool /dev/null mkdir -- "$__fvm_t" ); then
        if fv.fm._lgCmd __fvml_c get "$1" "$2" "$__fvm_t" "long-name$__fvm_x" && fv.fm.jobNew View; then
            fv.fm._nm "$2" 44
            __FV_FM_BTX[0]=$REPLY
            fv.fm._jblate 300000
            fv.fm.jobAdd "${__fvml_c[@]}" || :
            fv.fm.jobRun || { if (( $? == 1 )); then __fvm_s=cancel; fi; }
            if [[ -z $__fvm_s ]]; then __fvm_s=${__FV_FM_JRC[0]-}; fi
            fv.fm.jobEnd || :
        fi
        REPLY=$__fvm_t/long-name$__fvm_x
        if [ "$__fvm_s" = 0 ] && [[ -f $REPLY ]]; then return 0; fi
        fv.fm._jtool /dev/null rm -rf -- "$__fvm_t" || :
    else __fvm_s=14; fi
    if ! [ "$__fvm_s" = cancel ]; then
        fv.fm._lgWhy "$__fvm_s" copied
        __fvm_x=$REPLY
        fv.fm._nm "$2" 300
        fv.fm._msg 'Cannot view %s: %s' "$REPLY" "$__fvm_x"
    fi
    return 1
}

# ---- conflicts (stage 19, PLAN §6.4, §6.5, FM-D4 D5 D13 D15) -------------------------------------
# What a copy does with a name its target has; written so that the move
# (stage 20) can ask and place by the same functions. An entry is named by
# its item K and its path below the item REL ('' the item itself), or by its
# path below the target folder T: P = NAME[/REL].
#
# 1. fv.fm._cfAll, after the scan and before any cp: fv.fm._cfWalk q goes
#    through the conflicting items and, for a merge, the source folder's
#    entries (jobManifest) and asks T's file system about each T/P
#    (fv.fm._cfKind: no kind follows a link). An entry whose folder is not
#    merged is not looked at. Its name in T is told by a listing of its folder there
#    (fv.fm._cfName): one that is there under another name only (a short
#    name, `prog` for `prog.exe`) is refused, as is the second of two entries
#    that are one in T: so no copy is ever put over one of this job.
#    fv.fm._cfStat reads what every conflicting file in T IS (__fvmc_id: device,
#    inode, size, times, mode) before the question; a merged folder on another
#    device is refused (a rename would become a copy there, cut short by a
#    cancel). fv.fm._cfAsk asks (TFmConflict), or takes POLICY.
#    The answers, __fvmc_an[k P]: m a folder to merge, o overwrite, s skip,
#    `!WHY` refused. A P without one has not been asked about.
# 2. The finish (fv.fm._cpFinish): fv.fm._cfWalk f goes the same way through what
#    is in S by then and what T holds by then, and makes the plan (__fvmc_yk /
#    _yr / _yp / _yt: item, REL, P, how): n new, `mv -n`; f to be replaced,
#    `mv -f`: only for the answer o. fv.fm._cfB makes one batch a folder of T
#    and kind (BMN entries, BMB bytes), run by fv.fm._jcdin in that very folder.
#    There, right before mv, every file to be replaced is read again and
#    must be the one of 1.: else it is left out (its name into the batch's file
#    BLF: `changed in the target during the copy`). A date
#    in the future, one put back, another file with an old date: all told.
#    A file with several names in T (hard links) that are all replaced loses
#    a link with each: its ctime is left out.
# 3. fv.fm._cfV: what S and T hold tells what was placed (gone from S, there in
#    T, and after an mv that failed not the file of 1.: fv.fm._cfR). An entry
#    not placed stays in S and is listed.
#
# fv.fm._cfKind SRC DST — REPLY = what putting SRC at DST means: new (DST is
# free), same (the same file, by any link: refused, SRC would be lost), merge
# (two real folders), conflict (neither is one), file (SRC a folder, DST
# none), folder (the other way round)
fv.fm._cfKind() {
    if ! [[ -e $2 || -L $2 ]]; then REPLY=new
    elif [[ $1 -ef $2 ]]; then REPLY=same
    elif [[ -d $1 && ! -L $1 ]]; then
        REPLY=file
        if [[ -d $2 && ! -L $2 ]]; then REPLY=merge; fi
    elif [[ -d $2 && ! -L $2 ]]; then REPLY=folder
    else REPLY=conflict; fi
}

# fv.fm._cfAs PATH — rc 0: PATH is there, but it may be PATH.exe that answers
# for it: the Windows runtimes take `prog` for `prog.exe` where there is no
# `prog`, their mv and cp also where the two are names of one file
fv.fm._cfAs() {
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ -e $1.exe || -L $1.exe ]] && [[ $1 -ef $1.exe || ( -L $1 && ! -e $1 ) ]]
}

# fv.fm._cfIs PATH [DOUBT] — rc 0: an entry of that very name is there, 1: not.
# In doubt (fv.fm._cfAs) the folder's real names tell (tdirectory.hasEntry);
# where that cannot tell either (rc 2, 3), the rc is DOUBT (0): each caller
# passes the one that keeps the user's file
fv.fm._cfIs() {
    if ! [[ -e $1 || -L $1 ]]; then return 1; fi
    if ! fv.fm._cfAs "$1"; then return 0; fi
    local RESULT __fvm_r=0
    tdirectory.hasEntry "$1" || __fvm_r=$?
    if (( __fvm_r > 1 )); then __fvm_r=${2:-0}; fi
    return "$__fvm_r"
}

# fv.fm._ui — rc 0: an application is live (a question can be asked)
fv.fm._ui() { [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} && -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; }

# fv.fm._cfSrc K P REL — REPLY = where the finish takes T/P from: the staged
# copy, or for an item that is renamed (stage 20: _rt s) the source's entry REL
fv.fm._cfSrc() { if [[ ${__fvmc_rt[$1]-} == s ]]; then REPLY=${__fvmc_it[$1]}${3:+/$3}; else REPLY=$__fvmc_s/$2; fi; }

# fv.fm._cfNo K REL WHY — the entry is not placed: listed, an item by itself
fv.fm._cfNo() { if [[ -n $2 ]]; then fv.fm._cpMiss "$1" "$2" "$3"; else __fvmc_pl[$1]=2 __fvmc_bad[$1]=$3; fi; }

# fv.fm._cfWalk q|f — 1.'s and 2.'s walk over __fvmc_ok (f: what is in S and
# not in _bad). q: into the caller's __fvmw_ck _cr _cp the conflicts, _mf
# the folders to merge, refusals into _an. f: the plan, the refusals listed,
# into the caller's __fvm_m the folders of S that need u+w, _rw the plan's
# numbers of those that lose it again, _mm the items merged. rc 1 cancelled
fv.fm._cfWalk() {
    local __fvmw_md=$1 __fvmw_i=0 __fvmw_g=0 __fvmw_gd='' __fvm_k __fvm_j __fvm_n __fvm_r=0
    local -a fmcf_i=() fmcf_m_r=() fmcf_m_x=() fmcf_m_i=() fmcf_m_p=() fmcf_m_k=() fmcf_m_z=()
    local -a __fvmw_ei=() __fvmw_ep=() __fvmw_gl=() __fvmw_mk=() __fvm_ky=()
    local -A __fvmw_hs=() __fvmw_in=() __fvmw_ls=() __fvmw_lo=() __fvmw_ld=() __fvmw_nx=() __fvmw_nn=() __fvmw_cl=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        __fvm_n=${__fvmc_nm[__fvm_k]}
        if [ "$__fvmw_md" = q ]; then
            if [ "${__fvmc_mg[__fvm_k]-}" = merge ]; then fmcf_i+=("${__fvmc_it[__fvm_k]}") __fvm_ky+=("$__fvm_k")
            elif [[ -n ${__fvmc_mg[__fvm_k]-} ]]; then __fvmw_ei+=("$__fvm_k") __fvmw_ep+=(''); fi
        elif [[ -n ${__fvmc_bad[__fvm_k]-} || ${__fvmc_rt[__fvm_k]-} == r ]]; then continue
        else
            fv.fm._cfSrc "$__fvm_k" "$__fvm_n" ''
            if ! fv.fm._cfIs "$REPLY" 1; then __fvmc_bad[__fvm_k]='not copied'
            elif [ "${__fvmc_an[k$__fvm_n]-}" = m ] && [[ -d $REPLY && ! -L $REPLY && -d $__fvmc_d$__fvm_n && ! -L $__fvmc_d$__fvm_n ]]; then
                fmcf_i+=("$REPLY") __fvm_ky+=("$__fvm_k")
            else __fvmw_ei+=("$__fvm_k") __fvmw_ep+=(''); fi
        fi
    done
    if (( ${#fmcf_i[@]} )); then
        fv.fm.jobManifest fmcf_i fmcf_m || __fvm_r=$?
        if (( __fvm_r == 1 )); then return 1; fi
        for __fvm_j in "${!__fvm_ky[@]}"; do
            __fvm_k=${__fvm_ky[__fvm_j]}
            if (( __fvm_r )) || { [ "$__fvmw_md" = f ] && [[ ${fmcf_m_x[__fvm_j]-} == error || ${fmcf_m_x[__fvm_j]-} == gone ]]; }; then
                fv.fm._delWhy walk
                if [ "$__fvmw_md" = q ]; then __fvmc_an[k${__fvmc_nm[__fvm_k]}]=!$REPLY; else fv.fm._cfNo "$__fvm_k" '' "$REPLY"; fi
                __fvm_ky[__fvm_j]=''
            elif [ "$__fvmw_md" = f ]; then __fvm_mm+=("$__fvm_k") __fvmw_mk[__fvm_k]=1; fi
        done
        for __fvm_j in ${fmcf_m_i[@]+"${!fmcf_m_i[@]}"}; do __fvmw_ei+=("${__fvm_ky[fmcf_m_i[__fvm_j]]}"); done
        __fvmw_ep+=(${fmcf_m_p[@]+"${fmcf_m_p[@]}"})
    fi
    fv.fm._jwork fv.fm._cfW || return 1
    if [ "$__fvmw_md" = q ]; then __fvmc_ek=(${__fvmw_ei[@]+"${__fvmw_ei[@]}"}) __fvmc_er=(${__fvmw_ep[@]+"${__fvmw_ep[@]}"}); return 0; fi
    __fvmw_i=0
    if (( ${#__fvmw_mk[@]} )); then fv.fm._jwork fv.fm._cfGone; fi
}

# fv.fm._cfGone — after the finish's walk, 256 a call: what the question's walk
# met in a merged folder (_ek, _er: replaced or new, below a new folder too) and
# S holds no more (_hs) though cp said nothing of it (_ms): its copy went (a
# virus scanner). Listed, once for a folder. One that is gone from
# the source too was not there to be copied: told only where T's was to be replaced
fv.fm._cfGone() {
    local __fvm_q=0 __fvm_k __fvm_r __fvm_p __fvm_a
    fv.fm._jprog "$__fvmw_i" "${#__fvmc_ek[@]}"
    for (( ; __fvmw_i < ${#__fvmc_ek[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_k=${__fvmc_ek[__fvmw_i]} __fvm_r=${__fvmc_er[__fvmw_i]}
        if [[ -z $__fvm_k || -z $__fvm_r || -z ${__fvmw_mk[__fvm_k]-} ]]; then continue; fi
        __fvm_p=${__fvmc_nm[__fvm_k]}/$__fvm_r
        __fvm_a=${__fvmc_an[k$__fvm_p]-}
        if [[ $__fvm_a == s || -n ${__fvmw_hs[k$__fvm_p]-} || -n ${__fvmc_ms[k$__fvm_p]-} ]]; then continue; fi
        if [[ -n ${__fvmc_ms[k${__fvm_p%/*}]-} ]]; then __fvmc_ms[k$__fvm_p]=1; continue; fi
        # (a file system that spells a name its own way)
        fv.fm._cfSrc "$__fvm_k" "$__fvm_p" "$__fvm_r"
        if fv.fm._cfIs "$REPLY" 1; then continue; fi
        fv.fm._delWhy lost
        if [[ $__fvm_a == '!'* ]]; then REPLY=${__fvm_a:1}
        elif ! fv.fm._cfIs "${__fvmc_it[__fvm_k]}/$__fvm_r"; then
            if ! [ "$__fvm_a" = o ]; then continue; fi
            fv.fm._delWhy gone
        fi
        fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"
    done
    (( __fvmw_i < ${#__fvmc_ek[@]} ))
}

# fv.fm._cfW — fv.fm._cfWalk's work (fv.fm._jwork's contract), 256 entries or
# 1024 names of a listing a call. The entries come in find's order: a folder
# before what is in it (_in: the folders entered)
fv.fm._cfW() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_k __fvm_r __fvm_p __fvm_d __fvm_s __fvm_w __fvm_a __fvm_n
    fv.fm._jprog "$__fvmw_i" "${#__fvmw_ei[@]}"
    if (( ${#__fvmw_gl[@]} )); then
        for (( ; __fvmw_g < ${#__fvmw_gl[@]} && __fvm_q < 1024; __fvmw_g++, __fvm_q++ )); do
            __fvm_n=${__fvmw_gl[__fvmw_g]##*/}
            __fvmw_ls[k$__fvmw_gd$__fvm_n]=1 __fvmw_lo[k$__fvmw_gd${__fvm_n,,}]=$__fvm_n
            if [[ $__fvm_n == *[![:ascii:]]* ]]; then __fvmw_nx[k$__fvmw_gd]+=$__fvm_n/ __fvmw_nn[k$__fvmw_gd]=$(( ${__fvmw_nn[k$__fvmw_gd]:-0} + 1 )); fi
        done
        if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_gl=() __fvmw_g=0; fi
        return 0
    fi
    for (( ; __fvmw_i < ${#__fvmw_ei[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_k=${__fvmw_ei[__fvmw_i]} __fvm_r=${__fvmw_ep[__fvmw_i]} __fvm_d='' __fvm_w=''
        if [[ -z $__fvm_k ]]; then continue; fi
        __fvm_p=${__fvmc_nm[__fvm_k]}${__fvm_r:+/$__fvm_r}
        if [ "$__fvmw_md" = f ]; then __fvmw_hs[k$__fvm_p]=1; fi
        if [[ -n $__fvm_r ]]; then
            __fvm_d=${__fvm_p%/*}
            if [[ -z ${__fvmw_in[k$__fvm_d]-} ]]; then continue; fi
        fi
        if [ "$__fvmw_md" = q ]; then __fvm_s=${__fvmc_it[__fvm_k]}${__fvm_r:+/$__fvm_r}; else fv.fm._cfSrc "$__fvm_k" "$__fvm_p" "$__fvm_r"; __fvm_s=$REPLY; fi
        fv.fm._cfKind "$__fvm_s" "$__fvmc_d$__fvm_p"
        __fvm_w=$REPLY __fvm_a=${__fvmc_an[k$__fvm_p]-}
        if [[ $__fvm_a == '!'* && $__fvm_w != new ]]; then
            if [ "$__fvmw_md" = f ]; then fv.fm._cfNo "$__fvm_k" "$__fvm_r" "${__fvm_a:1}"; fi
            continue
        fi
        if [ "$__fvm_w" = merge ] || [ "$__fvm_w" = conflict ]; then
            # (the names in that folder of T first, then this entry again)
            if [[ -z ${__fvmw_ld[k$__fvm_d]-} ]]; then fv.fm._cfLs "$__fvm_d"; return 0; fi
            fv.fm._cfName "$__fvm_d" "$__fvm_p" || __fvm_w=$REPLY
        fi
        if [ "$__fvmw_md" = q ]; then
            case $__fvm_w in
                new) ;;
                merge) __fvmw_in[k$__fvm_p]=1 __fvmw_mf+=("$__fvm_p") ;;
                conflict) __fvmw_ck+=("$__fvm_k") __fvmw_cr+=("$__fvm_r") __fvmw_cp+=("$__fvm_p") ;;
                *) fv.fm._delWhy "$__fvm_w"; __fvmc_an[k$__fvm_p]=!$REPLY ;;
            esac
            continue
        fi
        case $__fvm_w$__fvm_a in
            new*)
                if [[ -n $__fvm_d && ! -w $__fvmc_d$__fvm_d ]]; then fv.fm._delWhy nowrite; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                if [[ -d $__fvm_s && ! -L $__fvm_s && ! -w $__fvm_s ]]; then __fvm_rw+=("${#__fvmc_yp[@]}") __fvm_m+=("$__fvm_s"); fi
                __fvm_a=n ;;
            mergem)
                if ! [[ -r $__fvm_s && -x $__fvm_s ]]; then fv.fm._delWhy walk; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                # (a move's own source folder: its mode is not touched to move out of it)
                if [[ ${__fvmc_rt[__fvm_k]-} == s ]]; then
                    if ! [[ -w $__fvm_s ]]; then fv.fm._delWhy rosrc; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                    __fvm_md+=("$__fvm_s")
                elif ! [[ -w $__fvm_s ]]; then __fvm_m+=("$__fvm_s"); fi
                __fvmw_in[k$__fvm_p]=1
                continue ;;
            conflicto) __fvm_a=f ;;
            conflicts) __fvmc_sk[__fvm_k]=1; continue ;;
            *)
                # (not asked about, or it was something else then)
                if [[ -z $__fvm_a ]]; then __fvm_w=late; elif ! [ "$__fvm_w" = twice ]; then __fvm_w=changed; fi
                fv.fm._delWhy "$__fvm_w"
                fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"
                continue ;;
        esac
        __fvmc_yk+=("$__fvm_k") __fvmc_yr+=("$__fvm_r") __fvmc_yp+=("$__fvm_p") __fvmc_yt+=("$__fvm_a")
    done
    (( __fvmw_i < ${#__fvmw_ei[@]} ))
}

# fv.fm._cfLs D — the names in the folder D of T ('' T) into _gl, for
# fv.fm._cfW to take (_ls the names, _lo by their lower case, _nx the ones
# not ASCII, _nn their number); _ld 1, or 2 one that cannot be listed. A glob, no fork
fv.fm._cfLs() {
    local -
    local __fvm_s=''
    __fvmw_gd=${1:+$1/} __fvmw_g=0 __fvmw_gl=() __fvmw_ld[k$1]=1
    if [[ ! -r $__fvmc_d$1 || -n ${GLOBIGNORE-} ]]; then __fvmw_ld[k$1]=2; return 0; fi
    set +f
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    __fvmw_gl=("$__fvmc_d$__fvmw_gd"*)
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
}

# fv.fm._cfName D P — T/P, there, in the folder D of T: the entry of the
# listing it is — its own name, the one of the same letters, for a name that is
# not ASCII the only one that is the same file — taken for P (_cl). rc 1,
# REPLY: noread D not listed; other there under another name; many: more than
# 2048 names there that are not ASCII, not looked through; twice taken by an
# entry before
fv.fm._cfName() {
    local -
    local __fvm_n=${2##*/} __fvm_e='' __fvm_d=${1:+$1/} __fvm_x __fvm_c=0 IFS=/
    REPLY=noread
    if [ "${__fvmw_ld[k$1]}" = 2 ]; then return 1; fi
    REPLY=other
    if [[ -n ${__fvmw_ls[k$2]-} ]]; then __fvm_e=$__fvm_n
    else
        __fvm_e=${__fvmw_lo[k$__fvm_d${__fvm_n,,}]-}
        if [[ -n $__fvm_e ]] && ! [[ $__fvmc_d$2 -ef $__fvmc_d$__fvm_d$__fvm_e ]]; then __fvm_e=''; fi
        if [[ -z $__fvm_e && ! -L $__fvmc_d$2 && $__fvm_n == *[![:ascii:]]* ]]; then
            if (( ${__fvmw_nn[k$__fvm_d]:-0} > 2048 )); then REPLY=many; return 1; fi
            set -f
            for __fvm_x in ${__fvmw_nx[k$__fvm_d]-}; do
                __fvm_q=$(( __fvm_q + 1 ))
                if [[ $__fvmc_d$2 -ef $__fvmc_d$__fvm_d$__fvm_x ]]; then __fvm_e=$__fvm_x __fvm_c=$(( __fvm_c + 1 )); fi
            done
            if (( __fvm_c != 1 )); then return 1; fi
        fi
    fi
    if [[ -z $__fvm_e ]]; then return 1; fi
    REPLY=twice
    if [[ -n ${__fvmw_cl[k$__fvm_d$__fvm_e]-} ]]; then return 1; fi
    __fvmw_cl[k$__fvm_d$__fvm_e]=1
}

# fv.fm._cfCmd PATH… — the caller's __fvm_cc = the tool that writes a line a
# PATH, never following a link: `DEVICE INODE SIZE MTIME MODE|CTIME` (times as
# exact as it can). rc 1: none here (fv.fm._cfPr: JIF)
fv.fm._cfCmd() {
    case $__FV_FM_JIF in
        1) __fvm_cc=(find -P "$@" -maxdepth 0 -printf '%D %i %s %T@ %m%y|%C@\n') ;;
        2) __fvm_cc=(stat -c '%d %i %s %Y %f %y|%Z %z' -- "$@") ;;
        3) __fvm_cc=(stat -f '%d %i %z %Fm %p|%Fc' -- "$@") ;;
        *) return 1 ;;
    esac
}

# fv.fm._cfPr — JIF probed, once a session, as fv.fm._jprobe does it: the first
# whose very call writes, of a file of the job's own (4 bytes), that one line
# and status 0 (a find may take -printf, but not all of this format). A find that
# gives whole seconds (FreeBSD's: a write in the same second, the same size, is
# not seen then) comes last, after both stats. rc 1:
# no file made, nothing probed
fv.fm._cfPr() {
    local __fvm_f __fvm_j __fvm_v __fvm_w __fvm_l=0
    local -a __fvm_o=() __fvm_cc=()
    for __fvm_j in 0 1 2 3; do fv.fm._jsink || return 1; __fvm_o+=("$REPLY"); done
    __fvm_f=${__fvm_o[0]}
    { printf 'kfmx' 1<> "$__fvm_f"; } 2>/dev/null || :
    for __fvm_j in 1 2 3 1; do
        __FV_FM_JIF=$__fvm_j __fvm_v='' __fvm_w=''
        fv.fm._cfCmd "$__fvm_f" || :
        if "${__fvm_cc[@]}" </dev/null 1<> "${__fvm_o[__fvm_j]}" 2>/dev/null \
            && { IFS= read -r __fvm_v && ! IFS= read -r -d '' __fvm_w; } < "${__fvm_o[__fvm_j]}" \
            && [[ -z $__fvm_w && $__fvm_v =~ $__FV_FM_JIE ]] && [ "${BASH_REMATCH[1]}" = 4 ] \
            && { (( __fvm_j != 1 || __fvm_l )) || [[ $__fvm_v == *.*'|'*.* ]]; }; then return 0; fi
        if (( __fvm_j == 3 )); then __fvm_l=1; fi
    done
    __FV_FM_JIF=0
}

# fv.fm._cfStat ARR OUT — fv.fm._cfCmd's line of each path of the array ARR
# into the array OUT, by ARR's indexes (none: not known), in batches of the
# job; in the finish of a cancelled one, which runs no batch any more, right
# here. A batch that lacks a line (a path gone meanwhile) is read once more
# without the paths that are gone. rc 1 cancelled
fv.fm._cfStat() {
    local -n __fvms_a=$1 __fvms_o=$2
    local __fvm_j __fvm_n __fvm_d=0 __fvmw_i
    local -a __fvms_p=() __fvms_x=() __fvms_np=() __fvms_nx=() __fvmw_sk=() __fvmw_sx=() __fvm_cc=()
    __fvms_p=(${__fvms_a[@]+"${__fvms_a[@]}"}) __fvms_x=(${__fvms_a[@]+"${!__fvms_a[@]}"})
    __fvms_o=()
    if [[ -z $__FV_FM_JIF ]]; then fv.fm._cfPr || return 0; fi
    if fv.fm._jcut && (( ${__fvmc_fin:-0} )); then __fvm_d=1; fi
    for __fvm_n in 1 2; do
        if (( ! ${#__fvms_p[@]} )); then break; fi
        fv.fm.jobSplit __fvms_p
        __fvmw_sx=("${__FV_FM_JSP[@]}") __fvmw_sk=() __fvmw_i=0 __fvms_np=() __fvms_nx=()
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_sx[@]}; __fvm_j++ )); do
            fv.fm._cfCmd "${__fvms_p[@]:__fvmw_sx[__fvm_j]:__fvmw_sx[__fvm_j + 1] - __fvmw_sx[__fvm_j]}" && fv.fm._jsink || break
            __fvmw_sk+=("$REPLY")
            if (( __fvm_d )); then env LC_ALL=C "${__fvm_cc[@]}" </dev/null > "$REPLY" 2>/dev/null || :
            else fv.fm.jobAdd -i -w 0 -o "$REPLY" -- "${__fvm_cc[@]}" || :; fi
        done
        if (( ! __fvm_d )); then fv.fm.jobRun || return 1; fi
        fv.fm._jwork fv.fm._cfSt || return 1
        __fvms_p=(${__fvms_np[@]+"${__fvms_np[@]}"}) __fvms_x=(${__fvms_nx[@]+"${__fvms_nx[@]}"})
    done
}

# fv.fm._cfSt — fv.fm._cfStat's work (fv.fm._jwork's contract), a batch a
# call: its lines into OUT, or its paths still there into _np / _nx
fv.fm._cfSt() {
    local __fvm_i __fvm_a
    local -a __fvm_l=()
    fv.fm._jprog "$__fvmw_i" "${#__fvmw_sk[@]}"
    if (( __fvmw_i >= ${#__fvmw_sk[@]} )); then return 1; fi
    __fvm_a=${__fvmw_sx[__fvmw_i]}
    { mapfile -t __fvm_l < "${__fvmw_sk[__fvmw_i]}"; } 2>/dev/null || :
    __fvmw_i=$(( __fvmw_i + 1 ))
    if (( ${#__fvm_l[@]} == __fvmw_sx[__fvmw_i] - __fvm_a )); then
        for __fvm_i in "${!__fvm_l[@]}"; do if [[ ${__fvm_l[__fvm_i]} =~ $__FV_FM_JIE ]]; then __fvms_o[__fvms_x[__fvm_a + __fvm_i]]=${__fvm_l[__fvm_i]}; fi; done
        return 0
    fi
    for (( ; __fvm_a < __fvmw_sx[__fvmw_i]; __fvm_a++ )); do
        if [[ -e ${__fvms_p[__fvm_a]} || -L ${__fvms_p[__fvm_a]} ]]; then __fvms_np+=("${__fvms_p[__fvm_a]}") __fvms_nx+=("${__fvms_x[__fvm_a]}"); fi
    done
}

# fv.fm._cfAll — 1. over __fvmc_ok: the items skipped (counted in _sn) and
# those refused (listed) taken out of it. rc 1: cancelled, by [Cancel] too
fv.fm._cfAll() {
    local __fvm_k __fvm_a __fvmw_i=0
    local -a __fvmw_ck=() __fvmw_cr=() __fvmw_cp=() __fvmw_mf=() __fvmw_id=() __fvmw_q=() __fvmw_ro=() __fvmw_nt=() __fvm_x=() __fvm_o=()
    local -A __fvmw_hl=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ -n ${__fvmc_mg[__fvm_k]-} ]]; then __fvm_o+=("$__fvm_k"); fi; done
    if (( ! ${#__fvm_o[@]} )); then return 0; fi
    fv.fm._cfWalk q || return 1
    if (( ${#__fvmw_mf[@]} + ${#__fvmw_cp[@]} )); then
        __fvm_x=("." ${__fvmw_mf[@]+"${__fvmw_mf[@]}"} ${__fvmw_cp[@]+"${__fvmw_cp[@]}"})
        __fvm_x=("${__fvm_x[@]/#/"$__fvmc_d"}")
        fv.fm._cfStat __fvm_x __fvmw_id || return 1
        fv.fm._jwork fv.fm._cfQ || return 1
        if (( ${#__fvmw_q[@]} )); then fv.fm._cfAsk || return 1; fi
    fi
    __fvm_o=()
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_a=${__fvmc_an[k${__fvmc_nm[__fvm_k]}]-}
        if [ "$__fvm_a" = s ]; then __fvmc_sn=$(( __fvmc_sn + 1 ))
        elif [[ $__fvm_a == '!'* ]]; then fv.fm._cpErr "$__fvm_k" "${__fvm_a:1}"
        else __fvm_o+=("$__fvm_k"); fi
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cfQ — fv.fm._cfAll's work after fv.fm._cfStat, 256 a call: the
# folders to merge (T's device: the answer m), then the conflicts: what is in
# T noted (_id), and into _q those to ask about, _ro a file there that cannot
# be written, _nt the source strictly newer (no link on either side)
fv.fm._cfQ() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_j __fvm_p __fvm_d __fvm_l __fvm_s __fvm_w
    for (( ; __fvmw_i < ${#__fvmw_mf[@]} + ${#__fvmw_cp[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_l=${__fvmw_id[__fvmw_i + 1]-} __fvm_d='' __fvm_j=$(( __fvmw_i - ${#__fvmw_mf[@]} )) __fvm_w=''
        if (( __fvm_j < 0 )); then __fvm_p=${__fvmw_mf[__fvmw_i]}; else __fvm_p=${__fvmw_cp[__fvm_j]}; fi
        if [[ $__fvm_p == */* ]]; then __fvm_d=${__fvm_p%/*}; fi
        # (gone since the walk: nothing in the way, placed as a new one)
        if [[ -z $__fvm_l && ! -e $__fvmc_d$__fvm_p && ! -L $__fvmc_d$__fvm_p ]]; then continue; fi
        if [[ -z $__fvm_l || -z ${__fvmw_id[0]-} ]]; then __fvm_w=unknown
        elif [[ -n $__fvm_d ]] && ! [ "${__fvmc_an[k$__fvm_d]-}" = m ]; then __fvm_w=device
        elif (( __fvm_j < 0 )) && ! [ "${__fvm_l%% *}" = "${__fvmw_id[0]%% *}" ]; then __fvm_w=device
        elif (( __fvm_j >= 0 )) && [[ -n $__fvm_d && ! -w $__fvmc_d$__fvm_d ]]; then __fvm_w=nowrite; fi
        if [[ -n $__fvm_w ]]; then fv.fm._delWhy "$__fvm_w"; __fvmc_an[k$__fvm_p]=!$REPLY; continue; fi
        if (( __fvm_j < 0 )); then __fvmc_an[k$__fvm_p]=m; continue; fi
        __fvm_s=${__fvmc_it[__fvmw_ck[__fvm_j]]}${__fvmw_cr[__fvm_j]:+/${__fvmw_cr[__fvm_j]}}
        __fvmw_q+=("$__fvm_j") __fvmc_id[k$__fvm_p]=$__fvm_l
        __fvm_l=${__fvm_l#* } __fvm_l=${__fvm_l%% *}
        __fvmw_hl[$__fvm_l]=$(( ${__fvmw_hl[$__fvm_l]:-0} + 1 ))
        if [[ -L $__fvm_s || -L $__fvmc_d$__fvm_p ]]; then
            if [[ ! -L $__fvmc_d$__fvm_p && ! -w $__fvmc_d$__fvm_p ]]; then __fvmw_ro[__fvm_j]=1; fi
            continue
        fi
        if [[ ! -w $__fvmc_d$__fvm_p ]]; then __fvmw_ro[__fvm_j]=1; fi
        if [[ $__fvm_s -nt $__fvmc_d$__fvm_p ]]; then __fvmw_nt[__fvm_j]=1; fi
    done
    (( __fvmw_i < ${#__fvmw_mf[@]} + ${#__fvmw_cp[@]} ))
}

# fv.fm._cfAsk — the questions over the conflicts _q: the answers o and s
# into _an, the policy into _po (`each` is ''; a Retry asks no more after
# `skip` only: fv.fm.copyItems). Without an application POLICY '' and each list them as they are.
# rc 1: [Cancel] or Esc (_no 1), or cancelled
fv.fm._cfAsk() {
    local __fvm_y=$__fvmc_po __fvm_n=${#__fvmw_q[@]} __fvm_j __fvm_k __fvm_p __fvm_a __fvm_i=0 __fvm_t __fvm_w __fvm_c='' __fvm_all=0
    local -a __fvm_ro=() __fvm_x=() __fvm_st=()
    local -A __fvm_in=()
    __fvmc_po=''
    for __fvm_j in "${__fvmw_q[@]}"; do
        __fvm_p=${__fvmw_cp[__fvm_j]} __fvm_a=${__fvmc_id[k${__fvmw_cp[__fvm_j]}]}
        __fvm_t=${__fvm_a#* }
        if (( ${__fvmw_hl[${__fvm_t%% *}]} > 1 )); then __fvmc_id[k$__fvm_p]=${__fvm_a%%'|'*}'|'; fi
        if [[ -n ${__fvmw_cr[__fvm_j]} ]]; then __fvm_i=$(( __fvm_i + 1 )) __fvm_in[${__fvmw_ck[__fvm_j]}]=1; fi
    done
    if [[ $__fvm_y != all && $__fvm_y != skip && $__fvm_y != older ]] && ! fv.fm._ui; then
        fv.fm._delWhy exists
        for __fvm_j in "${__fvmw_q[@]}"; do __fvmc_an[k${__fvmw_cp[__fvm_j]}]=!$REPLY; done
        return 0
    fi
    if [[ -z $__fvm_y ]]; then
        __fvm_w=exist
        if (( __fvm_n == 1 )); then __fvm_w=exists; fi
        # (`of N`: where the scan told the folders apart, find's -printf)
        __fvm_t="$__fvm_n files"
        fv.fm._jget sm
        if [ "$REPLY" = 1 ]; then
            fv.fm._jget ents
            __fvm_a=${REPLY:-0}
            fv.fm._jget dirs
            __fvm_a=$(( __fvm_a - ${REPLY:-0} ))
            if (( __fvm_a < __fvm_n )); then __fvm_a=$__fvm_n; fi
            if (( __fvm_a > 1 )); then __fvm_t="$__fvm_n of $__fvm_a files"; fi
        fi
        if [[ $__fvm_t == '1 files' ]]; then __fvm_t='1 file'; fi
        if (( __fvm_i )); then
            if (( ${#__fvm_in[@]} == 1 )); then for __fvm_k in "${!__fvm_in[@]}"; do fv.fm._nm "${__fvmc_nm[__fvm_k]}" 40; done; __fvm_c=" ($__fvm_i inside folder $REPLY)"
            else __fvm_c=" ($__fvm_i inside ${#__fvm_in[@]} folders)"; fi
        fi
        fv.fm._nmid "$__fvmc_t" 100
        fv.fm._cfDlg "$__fvm_t $__fvm_w in $REPLY$__fvm_c:" 2 '~O~verwrite all' '~S~kip all' 'Overwrite o~l~der' '~A~sk for each' '~C~ancel'
        case $REPLY in 1) __fvm_y=all ;; 2) __fvm_y=skip ;; 3) __fvm_y=older ;; 4) __fvm_y=each ;; *) __fvmc_no=1; return 1 ;; esac
    fi
    if ! [ "$__fvm_y" = each ]; then __fvmc_po=$__fvm_y
    else
        for __fvm_j in "${__fvmw_q[@]}"; do __fvm_x+=("${__fvmc_it[__fvmw_ck[__fvm_j]]}${__fvmw_cr[__fvm_j]:+/${__fvmw_cr[__fvm_j]}}"); done
        fv.fm._cfStat __fvm_x __fvm_st || return 1
    fi
    for __fvm_i in "${!__fvmw_q[@]}"; do
        __fvm_j=${__fvmw_q[__fvm_i]}
        __fvm_p=${__fvmw_cp[__fvm_j]} __fvm_a=s
        case $__fvm_y in
            all) __fvm_a=o ;;
            older) if [[ -n ${__fvmw_nt[__fvm_j]-} ]]; then __fvm_a=o; fi ;;
            each)
                fv.fm._nmid "$__fvm_p" 150
                __fvm_c=" ($(( __fvm_i + 1 )) of $__fvm_n)" __fvm_t="$REPLY exists in the target$__fvm_c."
                fv.fm._cfSay "${__fvm_st[__fvm_i]-}" "${__fvm_x[__fvm_i]}"; __fvm_t+=$'\n'"To $__fvmc_w: $REPLY"
                fv.fm._cfSay "${__fvmc_id[k$__fvm_p]}" "$__fvmc_d$__fvm_p"; __fvm_t+=$'\n'"Target: $REPLY"
                fv.fm._cfDlg "$__fvm_t" 2 '~O~verwrite' '~S~kip' 'O~v~erwrite all' 'S~k~ip all' '~C~ancel'
                case $REPLY in 1) __fvm_a=o ;; 2) ;; 3) __fvm_a=o __fvm_y=all ;; 4) __fvm_y=skip ;; *) __fvmc_no=1; return 1 ;; esac ;;
        esac
        __fvmc_an[k$__fvm_p]=$__fvm_a
        if [[ $__fvm_a == o && -n ${__fvmw_ro[__fvm_j]-} ]]; then __fvm_ro+=("$__fvm_p"); fi
    done
    # (Q15)
    for __fvm_p in ${__fvm_ro[@]+"${__fvm_ro[@]}"}; do
        if (( __fvm_all )); then break; fi
        if ! fv.fm._ui; then fv.fm._delWhy readonly; __fvmc_an[k$__fvm_p]=!$REPLY; continue; fi
        fv.fm._nmid "$__fvm_p" 150
        __fvm_c=''
        fv.fm._cfDlg "$REPLY is read-only. Overwrite?" 3 '~Y~es' '~A~ll' '~S~kip'
        case $REPLY in 1) ;; 2) __fvm_all=1 ;; 3) __fvmc_an[k$__fvm_p]=s ;; *) __fvmc_no=1; return 1 ;; esac
    done
}

# fv.fm._cfSay LINE PATH — REPLY = size and date in words, of a line of
# fv.fm._cfStat's about PATH
fv.fm._cfSay() {
    local __fvm_z=${1#* * } __fvm_t
    REPLY='?'
    if [[ -z $1 ]]; then return 0; fi
    __fvm_t=${__fvm_z#* } __fvm_z=${__fvm_z%% *}
    __fvm_t=${__fvm_t%%[. ]*}
    printf -v REPLY '%(%Y-%m-%d %H:%M:%S)T' "$__fvm_t"
    if [[ -L $2 ]]; then REPLY="a link, $REPLY"; else REPLY="$__fvm_z bytes, $REPLY"; fi
}

# fv.fm._cfDlg TEXT DEF BUTTON… — TFmConflict over the middle of the desktop
# (64 wide at most; fv.fm._ask's frame, as high as TEXT and the rows of
# buttons need): REPLY = the number of the BUTTON pressed (1 the first), ''
# for Esc, Ctrl+C, the end of the keys or no box. The DEF-th has the focus
# and is the default. On a desktop too low for that: the buttons without
# their shadows, the empty rows gone, and TEXT cut to the rows left
# (fv.fm._cfCut)
fv.fm._cfDlg() {
    local __fvm_sw __fvm_sh
    fv.fm._jbox0
    fv.fm._scr
    local __fvm_t=$1 __fvm_f=$2 __fvm_w=$__fvm_sw __fvm_h=$__fvm_sh __fvm_x __fvm_y __fvm_d __fvm_k __fvm_n __fvm_b __fvm_r __fvm_l=3 __fvm_o=2 __fvm_ti
    local -a __fvm_bx=() __fvm_by=() __fvm_bw=()
    shift 2
    if (( __fvm_w > 64 )); then __fvm_w=64; fi
    fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    __fvm_r=$REPLY
    # (_b 2: a button and its shadow, two apart; 1: none. Its text without the two `~`, and 4 or 2)
    for __fvm_b in 2 1; do
        __fvm_x=$__fvm_l __fvm_y=0
        for (( __fvm_k = 1; __fvm_k <= $#; __fvm_k++ )); do
            __fvm_n=${!__fvm_k}
            __fvm_n=$(( ${#__fvm_n} + 2 * __fvm_b - 2 ))
            if (( __fvm_x > __fvm_l && __fvm_x + __fvm_n > __fvm_w - __fvm_b )); then __fvm_x=$__fvm_l __fvm_y=$(( __fvm_y + __fvm_b )); fi
            __fvm_bx[__fvm_k]=$__fvm_x __fvm_by[__fvm_k]=$__fvm_y __fvm_bw[__fvm_k]=$__fvm_n
            __fvm_x=$(( __fvm_x + __fvm_n + 2 * __fvm_b - 2 ))
        done
        if (( __fvm_b == 2 && __fvm_r + __fvm_y + 6 <= __fvm_h )); then __fvm_h=$(( __fvm_r + __fvm_y + 6 )); break; fi
        __fvm_l=2 __fvm_o=1
    done
    if (( __fvm_b == 1 )); then
        __fvm_n=$(( __fvm_h - __fvm_y - 3 ))
        if (( __fvm_n < 1 )); then __fvm_n=1; fi
        if (( __fvm_r > __fvm_n )); then fv.fm._cfCut "$__fvm_t" "$__fvm_n" "$(( __fvm_w - 5 ))"; __fvm_t=$REPLY __fvm_r=$__fvm_n; fi
        __fvm_h=$(( __fvm_r + __fvm_y + 3 ))
    fi
    __fvm_ti=${__FV_FM_JB[title]-} REPLY=''
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_n=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_n < 0 )); then __fvm_n=0; fi
    fv.views._newReserved "$FV_DESKTOP" fmconf TFmConflict "$__fvm_x" "$__fvm_n" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_n + __fvm_h ))" "$__fvm_ti" || return 0
    __fvm_d=$RESULT __fvm_h=$(( __fvm_h - __fvm_y - __fvm_b - 1 ))
    fv.views._newReserved "$__fvm_d" text TStaticText 3 "$__fvm_o" "$(( __fvm_w - 2 ))" "$__fvm_h" "$__fvm_t" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    for (( __fvm_k = 1; __fvm_k <= $#; __fvm_k++ )); do
        __fvm_n=$FV_BF_NORMAL __fvm_x=${__fvm_bx[__fvm_k]} __fvm_y=$(( __fvm_h + __fvm_by[__fvm_k] ))
        if (( __fvm_k == __fvm_f )); then __fvm_n=$FV_BF_DEFAULT; fi
        fv.views._newReserved "$__fvm_d" "b$__fvm_k" TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_bw[__fvm_k] ))" "$(( __fvm_y + __fvm_b ))" "${!__fvm_k}" "cmFmConf$__fvm_k" "$__fvm_n" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    done
    for (( __fvm_k = 0; __fvm_k < __fvm_f; __fvm_k++ )); do fv.views.selectNext "$__fvm_d" 0 || :; done
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_t=${RESULT-}
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    REPLY=''
    if [[ $__fvm_t == cmFmConf* ]]; then REPLY=${__fvm_t#cmFmConf}; fi
}

# fv.fm._cfCut TEXT ROWS W — REPLY = a question's TEXT in at most ROWS rows
# of W cells: first without its count (fv.fm._cfAsk's __fvm_c, ` (1 of 5)`),
# then the lines below the first cut to a row each (one that finds none
# dropped), last the first cut in its middle (fv.fm._nmid: the file's name stays)
fv.fm._cfCut() {
    local __fvm_f=${1%%$'\n'*} __fvm_t=$1 __fvm_s='' __fvm_m=$2 __fvm_n __fvm_u=${__fvm_c-}
    if [[ -n $__fvm_u && $__fvm_f == *"$__fvm_u"* ]]; then __fvm_f=${__fvm_f%"$__fvm_u"*}${__fvm_f##*"$__fvm_u"}; fi
    while [[ $__fvm_t == *$'\n'* ]] && (( __fvm_m > 1 )); do
        __fvm_t=${__fvm_t#*$'\n'}
        fv.fm._nm "${__fvm_t%%$'\n'*}" "$(( $3 - 1 ))"
        __fvm_s+=$'\n'$REPLY __fvm_m=$(( __fvm_m - 1 ))
    done
    # (words that wrap may need a row more than their cells: shorter until it fits)
    for (( __fvm_n = __fvm_m * $3 - 1; ; __fvm_n -= 3 )); do
        if (( __fvm_n < $3 )); then __fvm_n=$(( $3 - 1 )); fi
        fv.fm._nmid "$__fvm_f" "$__fvm_n"
        __fvm_t=$REPLY
        fv.fm._rows "$__fvm_t" "$3"
        if (( REPLY <= __fvm_m || __fvm_n < $3 )); then break; fi
    done
    REPLY=$__fvm_t$__fvm_s
}

# TFmConflict.HandleEvent — a button's command (cmFmConf1 …) ends it, Ctrl+C
# as Esc does; else TDialog's
fv.fm._cfEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_KEY" = kbCtrlC ]; then
        fv.views._virt "$1" EndModal cmCancel || :
        fv.views.clearEvent "$1"
    elif [ "$FV_EV_WHAT" = evCommand ] && [[ $FV_EV_COMMAND == cmFmConf* ]]; then
        fv.views._virt "$1" EndModal "$FV_EV_COMMAND" || :
        fv.views.clearEvent "$1"
    else fv.dialogs._dlgEvent "$@"; fi
}

# fv.fm._cfB — the batches over the plan's numbers __fvmw_pe (fv.fm._jwork's
# contract: they run after it): grouped by kind and folder of T, 256 a call,
# then a batch a call: `mv -n|-f -- ../…S/P… ./`, in that folder of T
# (BTF) — without an fd that holds T, where nothing but new items comes, in
# paths. _bb the batch of a plan's number to be replaced (of any, of an item that is renamed: stage 20's
# batches, fv.fm._mvAdd, a group a source folder too). BLF: the file for fv.fm._jcdin's look at what an `mv -f` replaces
fv.fm._cfB() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -
    local __fvm_q=0 __fvm_i __fvm_p __fvm_g __fvm_u __fvm_z=0 __fvm_b __fvm_f='' __fvm_d __fvm_s='' __fvm_n=./ __fvm_mv=0 IFS=' '
    local -a __fvm_a=() __fvm_ix=()
    set -f
    if (( ! __fvmw_ph )); then
        for (( ; __fvmw_i < ${#__fvmw_pe[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
            __fvm_i=${__fvmw_pe[__fvmw_i]} __fvm_g=''
            if [[ ${__fvmc_yp[__fvm_i]} == */* ]]; then __fvm_g=${__fvmc_yp[__fvm_i]%/*}; fi
            __fvm_g=${__fvmc_yt[__fvm_i]}$__fvm_g
            if [[ ${__fvmc_rt[${__fvmc_yk[__fvm_i]}]-} == s ]]; then fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" '' "${__fvmc_yr[__fvm_i]}"; __fvm_g+=//${REPLY%/*}; fi
            if [[ -z ${__fvmw_gr[$__fvm_g]+x} ]]; then __fvmw_go+=("$__fvm_g"); fi
            __fvmw_gr[$__fvm_g]+=" $__fvm_i"
        done
        if (( __fvmw_i >= ${#__fvmw_pe[@]} )); then __fvmw_ph=1 __fvmw_i=0; fi
        return 0
    fi
    if (( __fvmw_i >= ${#__fvmw_go[@]} )); then return 1; fi
    __fvm_g=${__fvmw_go[__fvmw_i]}
    if (( ! ${#__fvmw_gl[@]} )); then __fvmw_gl=(${__fvmw_gr[$__fvm_g]}) __fvmw_g=0; fi
    __fvm_d=${__fvm_g:1}
    if [[ $__fvm_d == *//* ]]; then __fvm_mv=1 __fvm_s=${__fvm_d#*//} __fvm_d=${__fvm_d%%//*}; fi
    fv.fm._cfUp "$__fvm_d"
    __fvm_u=$REPLY
    for (( ; __fvmw_g < ${#__fvmw_gl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_g++ )); do
        __fvm_p=$__fvm_u/${__fvmc_yp[__fvmw_gl[__fvmw_g]]}
        if (( __fvm_mv )); then
            __fvm_i=${__fvmw_gl[__fvmw_g]}
            fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" '' "${__fvmc_yr[__fvm_i]}"
            __fvm_p=./${REPLY##*/} __fvm_u=./${__fvmc_yp[__fvm_i]##*/}
            # (a new name: the item alone, the one of this group)
            if ! [ "$__fvm_p" = "$__fvm_u" ]; then __fvm_n=$__fvm_u; fi
        fi
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} && __fvm_z > __FV_FM_BMB )); then break; fi
        __fvm_a+=("$__fvm_p") __fvm_ix+=("${__fvmw_gl[__fvmw_g]}")
    done
    if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_gl=(); fi
    if [[ $__fvm_g == f* ]]; then
        fv.fm._jsink || return 0
        __fvm_f=${__fvmc_s##*/}${REPLY#"$__fvmc_s"}
        __fvmw_bf+=("$REPLY") __fvmw_bd+=("$__fvm_d")
    fi
    fv.fm._jcount
    __fvm_b=$REPLY
    if (( __fvm_mv )) || [[ $__fvm_g == f* ]]; then for __fvm_i in "${__fvm_ix[@]}"; do __fvmw_bb[__fvm_i]=$__fvm_b; done; fi
    if (( __fvm_mv )); then fv.fm._mvAdd "${__fvm_g:0:1}" "$__fvm_d" "$__fvm_f" "$__fvm_s" "$__fvm_n" "${__fvm_a[@]}" || return 1; return 0; fi
    if [[ -z $__fvmc_fd ]]; then fv.fm.jobAdd -w 0 -- mv -n -- "${__fvm_a[@]}" "$__fvmc_d" || return 1; return 0; fi
    fv.fm.jobAdd -w 0 -c "$__fvmc_t" "$__fvmc_fd" -k -q fv.fm._jcdin -- mv "-${__fvm_g:0:1}" -- "${__fvm_a[@]}" ./ || return 1
    __FV_FM_BTF[__fvm_b]=${__fvm_g:1} __FV_FM_BLF[__fvm_b]=$__fvm_f
}

# fv.fm._cfUp D — REPLY = S as a batch in the folder D of T names it
fv.fm._cfUp() {
    local __fvm_d=$1
    REPLY=$__fvmc_q
    if [[ -z $__fvm_d ]]; then return 0; fi
    REPLY=../${__fvmc_s##*/}
    while [[ $__fvm_d == */* ]]; do __fvm_d=${__fvm_d%/*} REPLY=../$REPLY; done
}

# fv.fm._jcdin B ARGV FD — the -q of batch B (fv.fm.jobAdd; fv.fm._cfB's and
# fv.fm._mvAdd's) with a folder of T (BTF[B], '' T itself), in the batch's process,
# which is in T, held by FD: into that folder, which must be T/BTF[B] physically: from where the shell is
# then every step up must be the folder of that name, no link, and the last
# one T. mv's operands then: of an `mv -n` those that are there by now left
# out; of an `mv -f` (BLF[B]) only those kept that fv.fm._cfCmd's line, read
# now, says are the file of the question (__fvmc_id, the copy's own local: the process
# has it from the function that runs the job); the names of the others into BLF,
# `NAME/` for one whose copy went from S (told here only where another answers for it).
# On the Windows runtimes the folder's path is what the shell holds: the time from here to
# mv's rename is a known limit. rc 1: refused, or nothing left. A move's batch (BSP, fv.fm._jmsrd): its operands `./NAME` are
# taken from there, and the last word may be the new name
fv.fm._jcdin() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_ia=$2
    local __fvm_u=. __fvm_c __fvm_x __fvm_l __fvm_n __fvm_s __fvm_ok=1
    local __fvm_r=${__FV_FM_BTF[$1]-} __fvm_f=${__FV_FM_BLF[$1]-} __fvm_h
    local __fvm_o=0 __fvm_to=${__fvm_ia[${#__fvm_ia[@]} - 1]}
    local -a __fvm_op=() __fvm_ck=() __fvm_ls=() __fvm_cc=() __fvm_dr=()
    fv.fm._jget stage
    __fvm_s=${REPLY##*/}
    fv.fm._heldAt "$3"
    __fvm_h=$REPLY
    # (a batch nothing is written of: refused)
    if [[ -z ${__FV_FM_BTF[$1]+x} ]]; then __fvm_ok=0; fi
    if [[ -n $__fvm_r$__FV_FM_BSP ]] && [[ ! -d ./$__fvm_s || -L ./$__fvm_s ]]; then __fvm_ok=0; fi
    if (( __fvm_ok )) && [[ -n $__fvm_r ]] && { ! { cd -P -- "./$__fvm_r"; } 2>/dev/null || ! fv.fm._jup "$__fvm_r"; }; then __fvm_ok=0; fi
    if (( ! __fvm_ok )) || ! [[ $__fvm_u -ef $__fvm_h ]]; then
        printf '%s\n' 'kfm: a folder in the target is no longer the one it was: nothing run'
        return 1
    fi
    while ! [ "${__fvm_ia[__fvm_o++]}" = -- ]; do :; done
    for __fvm_x in "${__fvm_ia[@]:__fvm_o:${#__fvm_ia[@]} - __fvm_o - 1}"; do
        __fvm_c=./${__fvm_x##*/}
        if [[ -n $__FV_FM_BSP ]]; then __fvm_x=$__FV_FM_BSP${__fvm_x#./}; fi
        if ! [ "$__fvm_to" = ./ ]; then __fvm_c=$__fvm_to; fi
        # (gone from S, but `prog.exe` answers there: mv would take that one)
        if fv.fm._cfAs "$__fvm_x"; then __fvm_dr+=("${__fvm_c#./}/")
        elif [[ -z $__fvm_f ]]; then if ! [[ -e $__fvm_c || -L $__fvm_c ]]; then __fvm_op+=("$__fvm_x"); fi
        elif [[ -d $__fvm_c && ! -L $__fvm_c ]]; then __fvm_dr+=("${__fvm_c#./}")
        elif [[ -e $__fvm_c || -L $__fvm_c ]]; then __fvm_ck+=("$__fvm_c") __fvm_op+=("$__fvm_x"); fi
    done
    if [[ -n $__fvm_f ]]; then
        for __fvm_n in 1 2; do
            if (( ! ${#__fvm_ck[@]} )) || ! fv.fm._cfCmd "${__fvm_ck[@]}"; then break; fi
            { env LC_ALL=C "${__fvm_cc[@]}" > "$__fvm_u/$__fvm_f"; } 2>/dev/null || :
            { mapfile -t __fvm_ls < "$__fvm_u/$__fvm_f"; } 2>/dev/null || :
            if (( ${#__fvm_ls[@]} == ${#__fvm_ck[@]} )); then break; fi
            # (one went meanwhile: once more without it; the next pass places it as a new one)
            __fvm_ls=()
            for __fvm_x in "${!__fvm_ck[@]}"; do
                if ! [[ -e ${__fvm_ck[__fvm_x]} || -L ${__fvm_ck[__fvm_x]} ]]; then unset "__fvm_ck[$__fvm_x]" "__fvm_op[$__fvm_x]"; fi
            done
            __fvm_ck=(${__fvm_ck[@]+"${__fvm_ck[@]}"}) __fvm_op=(${__fvm_op[@]+"${__fvm_op[@]}"})
        done
        for __fvm_x in ${__fvm_ck[@]+"${!__fvm_ck[@]}"}; do
            __fvm_c=${__fvm_ck[__fvm_x]#./} __fvm_l=${__fvm_ls[__fvm_x]-}
            __fvm_h=${__fvmc_id[k${__fvm_r:+$__fvm_r/}$__fvm_c]-}
            if [[ -n $__fvm_l ]] && { [ "$__fvm_l" = "$__fvm_h" ] || [ "${__fvm_l%%'|'*}|" = "$__fvm_h" ]; }; then continue; fi
            __fvm_dr+=("$__fvm_c")
            unset "__fvm_op[$__fvm_x]"
        done
        { printf '%s\0' ${__fvm_dr[@]+"${__fvm_dr[@]}"} > "$__fvm_u/$__fvm_f"; } 2>/dev/null || return 1
    fi
    if (( ! ${#__fvm_op[@]} )); then return 1; fi
    __fvm_ia=("${__fvm_ia[@]:0:__fvm_o}" "${__fvm_op[@]}" "$__fvm_to")
}

# fv.fm._jup REL — in a batch's process, just gone into the folder REL (`cd
# -P`): every step up from there must be the folder of that name, no link
# (the caller's _u from `.` up: the folder REL is below)
fv.fm._jup() {
    local __fvm_x=$1 __fvm_c
    while [[ -n $__fvm_x ]]; do
        __fvm_c=${__fvm_x##*/}
        if [[ -L $__fvm_u/../$__fvm_c ]] || ! [[ $__fvm_u/../$__fvm_c -ef $__fvm_u ]]; then return 1; fi
        __fvm_u=$__fvm_u/..
        if [[ $__fvm_x == */* ]]; then __fvm_x=${__fvm_x%/*}; else __fvm_x=''; fi
    done
}

# fv.fm._cfR — before fv.fm._cfV, 256 a call: into _rp the paths of T, by
# the plan's numbers, that are gone from S after an `mv -f` whose status is
# not 0: a staged copy may go by itself (a virus scanner), mv says so with its
# status; that is 0 when it moved every one
fv.fm._cfR() {
    local __fvm_q=0 __fvm_i __fvm_p __fvm_b
    for (( ; __fvmw_i < ${#__fvmw_pe[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        __fvm_i=${__fvmw_pe[__fvmw_i]}
        __fvm_p=${__fvmc_yp[__fvm_i]} __fvm_b=${__fvmw_bb[__fvm_i]-}
        if [[ -n $__fvm_b ]] && [ "${__FV_FM_JRC[__fvm_b]-}" = 0 ]; then continue; fi
        fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" "$__fvm_p" "${__fvmc_yr[__fvm_i]}"
        # (stage 20: an mv that may turn into a copy, cut short, leaves the source too)
        if [ "${__fvmc_yt[__fvm_i]}" = f ] && { [[ ${__fvmc_rt[${__fvmc_yk[__fvm_i]}]-} == s && $__FV_FM_MVN != 1 ]] || ! fv.fm._cfIs "$REPLY"; }; then __fvmw_rp[__fvm_i]=$__fvmc_d$__fvm_p; fi
    done
    (( __fvmw_i < ${#__fvmw_pe[@]} ))
}

# fv.fm._cfV — what became of the plan's numbers __fvmw_pe, 128 a call:
# those done or refused told (fv.fm._cfEnd), the rest into _nx: to be tried
# again. After an mv that failed (_rp) the file in T tells (_rd): the very one
# of before the job: not replaced, another inode: replaced; not read, or
# that inode with another size or time (a FAT to Cygwin: a path has one
# number, whatever is there): not known. One whose file in T is gone by now is
# new (_nc 1)
fv.fm._cfV() {
    local __fvm_q=0 __fvm_i __fvm_p __fvm_d __fvm_s __fvm_h __fvm_w __fvm_l
    for (( ; __fvmw_i < ${#__fvmw_pe[@]} && __fvm_q < 128; __fvmw_i++, __fvm_q++ )); do
        __fvm_i=${__fvmw_pe[__fvmw_i]} __fvm_s=0 __fvm_h=0 __fvm_d=''
        __fvm_p=${__fvmc_yp[__fvm_i]}
        if [[ $__fvm_p == */* ]]; then __fvm_d=${__fvm_p%/*}; fi
        fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" "$__fvm_p" "${__fvmc_yr[__fvm_i]}"
        if fv.fm._cfIs "$REPLY"; then __fvm_s=1; fi
        if fv.fm._cfIs "$__fvmc_d$__fvm_p" 1; then __fvm_h=1; fi
        if ! fv.fm._cfReal "$__fvm_d"; then fv.fm._cfEnd "$__fvm_i" gonedir
        elif (( __fvm_s && __fvm_h )) && fv.fm._mvBoth "$__fvm_i" "$__fvm_p"; then
            # (a file's source is deleted only after its last byte was copied)
            __fvm_w=bothf
            fv.fm._cfSrc "${__fvmc_yk[__fvm_i]}" "$__fvm_p" "${__fvmc_yr[__fvm_i]}"
            if [[ -d $REPLY && ! -L $REPLY ]]; then __fvm_w=both; fi
            fv.fm._cfEnd "$__fvm_i" "$__fvm_w"
        elif [ "${__fvmw_ch[k$__fvm_p]-}" = lost ]; then fv.fm._cfEnd "$__fvm_i" lost
        elif (( __fvm_h )) && [[ -n ${__fvmw_ch[k$__fvm_p]-} ]]; then fv.fm._cfEnd "$__fvm_i" changed
        elif (( ! __fvm_s && __fvm_h )); then
            __fvm_w=placed
            if [[ -n ${__fvmw_rp[__fvm_i]-} ]]; then
                __fvm_l=${__fvmw_rd[__fvm_i]-}
                if [[ -n $__fvm_l ]] && [[ ${__fvmc_id[k$__fvm_p]} == "$__fvm_l" || ${__fvmc_id[k$__fvm_p]} == "${__fvm_l%%'|'*}|" ]]; then __fvm_w=lost
                elif [[ -z $__fvm_l || ${__fvmc_id[k$__fvm_p]} == "${__fvm_l%"${__fvm_l#* * }"}"* ]]; then __fvm_w=unsure; fi
            fi
            fv.fm._cfEnd "$__fvm_i" "$__fvm_w"
        elif (( ! __fvm_s )); then fv.fm._cfEnd "$__fvm_i" lost
        elif (( __fvm_h )) && [ "${__fvmc_yt[__fvm_i]}" = n ]; then fv.fm._cfEnd "$__fvm_i" late
        elif [ "${__fvmc_yt[__fvm_i]}" = n ] && [[ -e $__fvmc_d$__fvm_p || -L $__fvmc_d$__fvm_p ]]; then fv.fm._cfEnd "$__fvm_i" other
        else
            if (( ! __fvm_h )) && [ "${__fvmc_yt[__fvm_i]}" = f ]; then __fvmc_yt[__fvm_i]=n __fvmw_ch[k$__fvm_p]='' __fvmw_nc=1; fi
            __fvmw_nx+=("$__fvm_i")
        fi
    done
    (( __fvmw_i < ${#__fvmw_pe[@]} ))
}

# fv.fm._cfReal D — rc 0: the folder D of T is one, no link on the way (asked
# once a D while fv.fm._cfV runs: _rl)
fv.fm._cfReal() {
    local __fvm_x=$1 __fvm_r=1
    if [[ -z ${__fvmw_rl[k$1]-} ]]; then
        while [[ -n $__fvm_x ]]; do
            if [[ -L $__fvmc_d$__fvm_x || ! -d $__fvmc_d$__fvm_x ]]; then __fvm_r=0; break; fi
            if [[ $__fvm_x == */* ]]; then __fvm_x=${__fvm_x%/*}; else __fvm_x=''; fi
        done
        __fvmw_rl[k$1]=$__fvm_r
    fi
    [ "${__fvmw_rl[k$1]}" = 1 ]
}

# fv.fm._cfEnd I WORD — the plan's number I: placed (an item: _pl 1; else
# _dn), cancelled (_cu), or not placed: listed
fv.fm._cfEnd() {
    local __fvm_k=${__fvmc_yk[$1]} __fvm_r=${__fvmc_yr[$1]} __fvm_p=${__fvmc_yp[$1]} __fvm_i
    if [ "$2" = placed ]; then
        if [[ -n $__fvm_r ]]; then __fvm_dn[__fvm_k]=1; else __fvmc_pl[__fvm_k]=1; fi
        return 0
    elif [[ $2 == lost && ${__fvmc_rt[__fvm_k]-} == s ]]; then fv.fm._cfEnd "$1" went; return
    elif [ "$2" = cancelled ]; then __fvm_cu[__fvm_k]=1; return 0
    elif [ "$2" = stuck ]; then
        REPLY='could not be moved into place'
        if [ "${__fvmc_yt[$1]}" = f ]; then REPLY='could not be replaced'; fi
        if [[ ${__fvmc_rt[__fvm_k]-} == s ]]; then fv.fm._mvSay "$1"; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; return 0; fi
        # (an item's row shows mv's message by itself: fv.fm._cpErr)
        if [[ -z $__fvm_r ]]; then __fvmc_bad[__fvm_k]=$REPLY; return 0; fi
        __fvm_i=$REPLY
        fv.fm._cfUp "${__fvm_p%/*}"
        fv.fm._cpSay "$REPLY/$__fvm_p" || REPLY=$__fvm_i
        fv.fm._cpMiss "$__fvm_k" "$__fvm_r" "$REPLY"
        return 0
    fi
    fv.fm._delWhy "$2"
    fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"
}

# ---- move and rename (stage 20, PLAN §6.2 S7, §6.4, §6.5) ---------------------------------------
# F6 (cmFmRenMov): the marks, else the focused entry, F5's box with `Move`;
# Shift+F6 (cmFmRename): the focused entry only, a new name in the same folder.
# Both fv.fm._copy's.
#
#   fv.fm.moveItems ITEMS T [NAME [REF [POLICY]]]   as fv.fm.copyItems, words and
#                rc too; the copy's code (fv.fm._cpItems, _mv 1) but for:
#
# 1. The source folders are held open like T (_sh[k DIR] the fd; by the
#    outermost call, so that a Retry has the same ones). Refused besides what a
#    copy refuses: S7's (a root), an item whose folder is not writable, not to
#    be held or no longer the held one, a merge into the folder that holds the
#    item (fv.fm._mvChk, fv.fm._cpChk).
# 2. fv.fm._mvRoute, after the scan, and nothing else says how an item goes: _rt s,
#    a rename; r, another spelling of the same entry's name (`readme`, README);
#    c, copied, compared, its source deleted. s needs one device by the
#    identity lines and a file of kfm's own that a rename took from the
#    source folder into the staging folder (one inode after it: not so for
#    two bind mounts, two btrfs subvolumes); what is not known is c, a folder
#    on an overlay too, and an item whose new name is a link now where mv cannot
#    replace that link itself (MVL).
# 3. s: no copy. The finish takes the entries from the source folder itself
#    (fv.fm._cfSrc) into T, `mv -n` / `mv -f` as for a copy, in batches of
#    one source folder and one folder of T (fv.fm._mvAdd): the batch's process
#    goes into the source folder first (fv.fm._jmsrc: from the held one, every
#    step up compared), then into T's (fv.fm._jcd). On Linux the operands are
#    below the fd of that folder, else below its physical path. A merge walks
#    down; the folders it emptied go by `rmdir`, the deepest first. Where mv
#    has no --no-copy and turns into a copy all the same, one cut short is told:
#    fv.fm._mvBoth. One item with a new name: mv -T or -h where it is known
#    (fv.fm._mvFl), a link that came there meanwhile is in the way like anything new
#    (fv.fm._jcdin), and
#    what has the new name afterwards must be the item (fv.fm._mvNew).
# 4. r: two renames, through `.kfm-ren-PID-K` in the same folder (fv.fm._mvRen):
#    one rename does nothing or fails on some hosts.
# 5. c: before cp a manifest of the sources and an identity line of every
#    entry (fv.fm._mvBase); after the finish (fv.fm._mvDel) the placed copies are
#    compared with that manifest and the folders' lines read again, all of them
#    (fv.fm._mvFold). Kept whole and listed (`copied; source
#    kept: WHY`): an item with anything skipped, missing, refused or cancelled,
#    a cp that reported a problem, a mount point in it (an entry of another
#    device), a folder in it that is not writable or not what it was, a
#    compare that is not clean. Of the others only what the
#    manifest holds is deleted: `rm -f -- ./NAME…`, a batch a folder, run in that
#    very folder, where every file's identity is read again right before rm and
#    its copy is looked for; then `rmdir`, the deepest first. Never `rm -r`. What
#    came or changed after the look at the folders stays, and so do its folders.
#
# By dynamic scope, besides the copy's: _mv, _w the verb, _so 1 the holder of
# _sh is there, _rt, _jx the scan's JX, _kp why the source is kept, _mk the c
# items with a manifest (fmmv_am), _sd[k PATH] the identity lines, _dp the folders
# among them (_dk their items), _pd those the items are in, _si an item's device and inode.
fv.fm.moveItems() {
    local __fvmc_mv=1 __fvmc_w=move __fvm_r=0
    if [[ -n ${__fvmc_so-} ]]; then
        if fv.fm._mname "${1-}"; then fv.fm._mvDrop "$1"; fi
        fv.fm._cpItems "$@"
        return
    fi
    local __fvmc_so=1
    local -A __fvmc_sh=()
    fv.fm._cpItems "$@" || __fvm_r=$?
    fv.fm._mvDrop
    return "$__fvm_r"
}

# fv.fm._mvRetry ARG… — fv.fm._cpRetry for a move
fv.fm._mvRetry() { local __fvmc_mv=1 __fvmc_w=move; fv.fm._cpRetry "$@"; }

# fv.fm._mvDrop [ARR] — the source folders let go; with ARR those that no path of it is in
fv.fm._mvDrop() {
    local __fvm_f __fvm_d
    local -A __fvm_ne=()
    if (( $# )); then
        local -n __fvm_da=$1
        for __fvm_d in ${__fvm_da[@]+"${__fvm_da[@]}"}; do fv.fm._mvDir "${__fvm_d%/*}"; __fvm_ne[k$REPLY]=1; done
    fi
    for __fvm_d in ${__fvmc_sh[@]+"${!__fvmc_sh[@]}"}; do
        if [[ -n ${__fvm_ne[$__fvm_d]-} ]]; then continue; fi
        __fvm_f=${__fvmc_sh[$__fvm_d]}
        exec {__fvm_f}<&-
        unset '__fvmc_sh[$__fvm_d]'
    done
}

# fv.fm._mvDir DIR — REPLY = DIR (a path less its last component) as a folder:
# `/` for '', a drive's root with its `/`
fv.fm._mvDir() {
    REPLY=${1:-/}
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ $REPLY == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]: ]]; then REPLY+=/; fi
}

# fv.fm._mvRoot DIR — the caller's __fvm_rt = the held source folder DIR is or is
# below, __fvm_rl = the path from there. None: a folder that is not there, so
# that a batch which asked is refused
fv.fm._mvRoot() {
    local __fvm_x=$1
    __fvm_rt=/dev/null __fvm_rl=''
    while :; do
        fv.fm._mvDir "$__fvm_x"
        if [[ -n ${__fvmc_sh[k$REPLY]-} ]]; then __fvm_rt=$REPLY; return 0; fi
        if [[ $__fvm_x != */* ]]; then __fvm_rl=''; return 0; fi
        __fvm_rl=${__fvm_x##*/}${__fvm_rl:+/$__fvm_rl} __fvm_x=${__fvm_x%/*}
    done
}

# fv.fm._mvChk P — for fv.fm._cpChk: REPLY = the word that refuses to move P, ''
# none; its folder held (at most 64 folders a call). The caller's __fvm_dr: the
# drives' roots, looked for once a call, __fvm_ds the status of that (not 0, or
# none: every folder is kept)
fv.fm._mvChk() {
    local __fvm_f __fvm_d __fvm_r=0 RESULT
    if [[ -z $__fvmc_fd ]]; then REPLY=nofd; return 0; fi
    tpath.isRoot "$1" || __fvm_r=$?
    if (( __fvm_r != 1 )); then REPLY=keep; return 0; fi
    if [[ -d $1 && ! -L $1 ]]; then
        if ! [ "${__fvm_ds-}" = 0 ]; then REPLY=keep; return 0; fi
        for __fvm_f in ${__fvm_dr[@]+"${__fvm_dr[@]}"} /; do if [[ $1 -ef $__fvm_f ]]; then REPLY=keep; return 0; fi; done
    fi
    fv.fm._mvDir "${1%/*}"
    __fvm_d=$REPLY
    if [[ -z ${__fvmc_sh[k$__fvm_d]-} ]]; then
        REPLY=''
        if (( ${#__fvmc_sh[@]} < 64 )); then fv.fm._hold "$__fvm_d"; fi
        if [[ -z $REPLY ]]; then REPLY=nohold; return 0; fi
        __fvmc_sh[k$__fvm_d]=$REPLY
    fi
    REPLY=''
    if ! fv.fm._held "$__fvm_d" "${__fvmc_sh[k$__fvm_d]}"; then REPLY=moved
    elif ! [[ -w $__fvm_d && -x $__fvm_d ]]; then REPLY=rosrc; fi
}

# fv.fm._mvFl — by the very calls, once a session: MVN, whether mv takes
# --no-copy (no copy where a rename is refused); for an item with a new name also
# MVT and MVL: by -T (GNU, busybox) or -h (the BSDs) the target is a name, not a
# folder to go into. MVL 1: a link to a folder is replaced itself (busybox' -T
# refuses one, -h goes into a real folder: fv.fm._mvNew)
fv.fm._mvFl() {
    local __fvm_f __fvm_p
    if [[ -z $__FV_FM_MVN ]]; then
        fv.fm._jsink || return 0
        __FV_FM_MVN=0
        if fv.fm._jtool /dev/null mv -n --no-copy -- "$REPLY" "$REPLY-x" && [[ -f $REPLY-x && ! -e $REPLY ]]; then __FV_FM_MVN=1; fi
    fi
    if [[ -n $__FV_FM_MVT || -z $__fvmc_n ]]; then return 0; fi
    __FV_FM_MVT=none __FV_FM_MVL=0
    for __fvm_f in -T -h; do
        fv.fm._jsink || { __FV_FM_MVT=''; return 0; }
        __fvm_p=$REPLY
        if ! { fv.fm._jtool /dev/null mv -n "$__fvm_f" -- "$__fvm_p" "$__fvm_p-x" && [[ -f $__fvm_p-x && ! -e $__fvm_p ]]; }; then continue; fi
        if [ "$__FV_FM_MVT" = none ]; then __FV_FM_MVT=$__fvm_f; fi
        fv.fm._jtool /dev/null mkdir -- "$__fvm_p-d" && fv.fm._jtool /dev/null ln -s -- "${__fvm_p##*/}-d" "$__fvm_p-l" || continue
        if [[ -L $__fvm_p-l && -d $__fvm_p-l ]] && fv.fm._jtool /dev/null mv -f "$__fvm_f" -- "$__fvm_p-x" "$__fvm_p-l" \
            && [[ -f $__fvm_p-l && ! -L $__fvm_p-l && ! -e $__fvm_p-d/${__fvm_p##*/}-x ]]; then __FV_FM_MVT=$__fvm_f __FV_FM_MVL=1; return 0; fi
    done
}

# fv.fm._mvProbe DIR — rc 0: a file made in DIR (`.kfm-mv-PID-K`, exclusively)
# was renamed into the staging folder: the inode it had. rc 1 not, or not
# known. None of it stays
fv.fm._mvProbe() {
    local -
    local __fvm_f __fvm_p __fvm_r=1
    local -a __fvmw_x=() __fvmw_o=() __fvmw_q=()
    fv.fm._jmfd || return 1
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    __fvm_p=$REPLY/p-$__FV_FM_NK __fvm_f=${1%/}/.kfm-mv-$BASHPID-$__FV_FM_NK
    set -C
    if [[ -e $__fvm_f || -L $__fvm_f ]] || ! { : > "$__fvm_f"; } 2>/dev/null; then return 1; fi
    __fvmw_x=("$__fvm_f")
    if fv.fm._cfStat __fvmw_x __fvmw_o && fv.fm._jtool /dev/null mv -n -- "$__fvm_f" "$__fvm_p"; then
        __fvmw_x=("$__fvm_p")
        fv.fm._cfStat __fvmw_x __fvmw_q || :
        __fvm_p=${__fvmw_o[0]-} __fvm_p=${__fvm_p%"${__fvm_p#* * }"}
        if [[ -n $__fvm_p && ${__fvmw_q[0]-} == "$__fvm_p"* ]]; then __fvm_r=0; fi
    fi
    if [[ -f $__fvm_f && ! -L $__fvm_f && ! -s $__fvm_f ]]; then fv.fm._jtool /dev/null rm -f -- "$__fvm_f" || :; fi
    return "$__fvm_r"
}

# fv.fm._mvRoute — 2. above over __fvmc_ok: _rt, and _kp, why the source of
# one that is copied will be kept. rc 1 cancelled
fv.fm._mvRoute() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k __fvm_p __fvm_d __fvm_t __fvm_w __fvm_u __fvm_n=${#__fvmc_it[@]} __fvm_ov=0 __fvm_fo=0
    local -a __fvmw_x=() __fvmw_o=() __fvm_m=()
    __fvmw_x=("$__fvmc_d.")
    local -A __fvm_dx=() __fvm_pr=()
    if (( ! ${#__fvmc_ok[@]} )); then return 0; fi
    fv.fm._mvFl
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]}
        if [[ -d $__fvm_p && ! -L $__fvm_p ]]; then __fvm_fo=1; fi
        __fvmw_x[__fvm_k + 1]=$__fvm_p
        fv.fm._mvDir "${__fvm_p%/*}"
        if [[ -z ${__fvm_dx[k$REPLY]-} ]]; then __fvm_n=$(( __fvm_n + 1 )) __fvm_dx[k$REPLY]=$__fvm_n __fvmw_x[__fvm_n]=${REPLY%/}/.; fi
    done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    # (an overlay renames no folder of its lower layer: EXDEV, one device or not. The mount table: a bind mount of the same device too)
    if (( __fvm_fo )) && [[ $OSTYPE == linux* ]]; then
        if fv.fm._jsink; then
            fv.fm._jtool "$REPLY" stat -f -c %t -- "$__fvmc_d." || :
            { mapfile -t -n 1 __fvm_m < "$REPLY"; } 2>/dev/null || :
            if [[ ${__fvm_m[0]-} == 794c7630 ]]; then __fvm_ov=1; fi
        fi
        __fvm_m=()
        { mapfile -t __fvm_m < "$__FV_FM_MNI"; } 2>/dev/null || :
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvm_w='' __fvm_u=0 __fvmc_kp[__fvm_k]='' __fvm_n=${__fvmw_o[__fvm_k + 1]-}
        __fvmc_si[__fvm_k]=${__fvm_n%"${__fvm_n#* * }"}
        if [[ ${__fvmc_rt[__fvm_k]-} == r ]]; then continue; fi
        __fvmc_rt[__fvm_k]=c
        fv.fm._mvDir "${__fvm_p%/*}"
        __fvm_d=$REPLY __fvm_n=${__fvmw_o[${__fvm_dx[k$REPLY]}]-} __fvm_t=${__fvmw_o[0]-}
        if [[ -z $__fvm_n || -z ${__fvmw_o[__fvm_k + 1]-} ]]; then :
        elif ! [ "${__fvmw_o[__fvm_k + 1]%% *}" = "${__fvm_n%% *}" ]; then __fvm_w='it is a mount point'
        elif [ "${__fvm_n%% *}" = "${__fvm_t%% *}" ]; then
            if [[ -z ${__fvm_pr[k$__fvm_d]-} ]]; then
                __fvm_pr[k$__fvm_d]=c
                if [[ $OSTYPE == cygwin* || $OSTYPE == msys* || $__fvm_d -ef $__fvmc_t ]]; then __fvm_pr[k$__fvm_d]=s
                elif fv.fm._mvProbe "$__fvm_d"; then __fvm_pr[k$__fvm_d]=s __fvmc_in[k$__fvm_d]=1
                elif fv.fm._jcut; then return 1; fi
            fi
            __fvmc_rt[__fvm_k]=${__fvm_pr[k$__fvm_d]}
            # (a new name that is a link now: `mv FILE LINK` may go through it, the copy's `mv S/LINK ./` does not)
            __fvm_n=$__fvmc_d${__fvmc_nm[__fvm_k]}
            if [[ -L $__fvm_n && $__FV_FM_MVL != 1 ]] && ! [ "${__fvmc_nm[__fvm_k]}" = "${__fvm_p##*/}" ]; then __fvmc_rt[__fvm_k]=c; fi
            # (entries of its own name in it, one in the other: fv.fm._mvNew)
            __fvm_n=''
            if [[ -n $__fvmc_n && ! -L $__fvm_p ]]; then
                while [[ ${#__fvm_n} -lt 4096 && ( -e $__fvm_p$__fvm_n/${__fvm_p##*/} || -L $__fvm_p$__fvm_n/${__fvm_p##*/} ) ]]; do __fvm_n+=/${__fvm_p##*/}; done
            fi
            __fvmc_ch[__fvm_k]=$__fvm_n
        fi
        if [[ -d $__fvm_p && ! -L $__fvm_p ]]; then
            # (not known here (_u; busybox: the scan gives no devices, the mount table tells): a copy's fv.fm._mvBase looks)
            if [[ -z $__fvm_w ]]; then
                if fv.fm._mvMnt "$__fvm_p" || [[ ${__fvmc_jx[__fvm_k]:-0} != 0 ]]; then __fvm_w='it holds a mount point'
                elif [[ -z ${__fvmc_jx[__fvm_k]-} ]] && (( ! ${#__fvm_m[@]} )); then __fvm_u=1; fi
            fi
            if (( __fvm_ov )) || { [[ ${__fvmc_mg[__fvm_k]-} == merge ]] && { (( __fvm_u )) || [[ -n $__fvm_w ]]; }; }; then __fvmc_rt[__fvm_k]=c; fi
        fi
        # (a folder that is renamed takes what is mounted in it along)
        if [ "${__fvmc_rt[__fvm_k]}" = c ]; then __fvmc_kp[__fvm_k]=$__fvm_w; fi
    done
}

# fv.fm._mvMnt DIR — in fv.fm._mvRoute: rc 0: the mount table (_m, Linux) has
# a mount point at DIR or below it
fv.fm._mvMnt() {
    local __fvm_l __fvm_x RESULT
    if (( ! ${#__fvm_m[@]} )); then return 1; fi
    tpath.getPhysicalPath "$1" >/dev/null || return 0
    for __fvm_l in "${__fvm_m[@]}"; do
        __fvm_x=${__fvm_l#* * * * } __fvm_x=${__fvm_x%% *}
        if [[ $__fvm_x == *\\* ]]; then printf -v __fvm_x '%b' "${__fvm_x//\\/\\0}"; fi
        if [[ $__fvm_x/ == "$RESULT"/* ]]; then return 0; fi
    done
    return 1
}

# fv.fm._mvAdd n|f D FILE SRC DEST ./NAME… — a batch of the finish: the
# entries NAME of the source folder SRC into the folder D of T by `mv -n|-f`; DEST `./`, or
# `./NEW` with one NAME. FILE as fv.fm._cfB's BLF
fv.fm._mvAdd() {
    local __fvm_rt __fvm_rl __fvm_b
    local -a __fvm_a=()
    __fvm_a=(mv "-$1")
    if [ "$__FV_FM_MVN" = 1 ]; then __fvm_a+=(--no-copy); fi
    if [[ $__FV_FM_MVT == -* ]] && ! [ "$5" = ./ ]; then __fvm_a+=("$__FV_FM_MVT"); fi
    fv.fm._mvRoot "$4"
    fv.fm._jcount
    __fvm_b=$REPLY
    fv.fm.jobAdd -w 0 -c "$__fvmc_t" "$__fvmc_fd" -k -P fv.fm._jmsrc -p fv.fm._jmsrd -q fv.fm._jcdin -- "${__fvm_a[@]}" -- "${@:6}" "$5" || return 1
    __FV_FM_BTF[__fvm_b]=$2 __FV_FM_BLF[__fvm_b]=$3 __FV_FM_BSH[__fvm_b]=$__fvm_rt __FV_FM_BSF[__fvm_b]=$__fvm_rl
}

# fv.fm._jmsrc B — the -P of a move's batch B (fv.fm.jobAdd), in its process, all fds
# still open: into its source folder (BSH, BSF), from the folder its fd holds (__fvmc_sh,
# the move's own local: the process has it from the function that runs the job), no link
# on the way (fv.fm._jup). rc 1 refused, a batch without a source folder too
fv.fm._jmsrc() {
    local __fvm_u=. __fvm_h
    local __fvm_l=${__FV_FM_BSF[$1]-} __fvm_d=${__FV_FM_BSH[$1]-}
    __fvm_h=${__fvmc_sh[k$__fvm_d]-}
    if [[ -n $__fvm_h ]] && { cd -P -- "$__fvm_d" && fv.fm._jcdok "$__fvm_h" && { [[ -z $__fvm_l ]] || cd -P -- "./$__fvm_l"; }; } 2>/dev/null \
        && fv.fm._jup "$__fvm_l" && fv.fm._heldAt "$__fvm_h" && [[ $__fvm_u -ef $REPLY ]]; then return 0; fi
    printf '%s\n' 'kfm: the source folder is no longer the one it was: nothing run'
    return 1
}

# fv.fm._jmsrd B ARGV — the -p of a move's batch B (fv.fm.jobAdd), after its
# fv.fm._jmsrc and the fds' end. mv: BSP = the source
# folder as its operands are to name it once the process is in T: an fd of it
# (Linux: that folder whatever becomes of its path), else its physical path.
# rmdir: an operand that is or goes through a link left out. rm: each file must still
# be the one of _sd (fv.fm._cfCmd's line, read here): else left out; on
# the Windows runtimes, where `./NAME` goes by the folder's path, its files are held
# open first (as fv.fm._jcd's), those that cannot be go first; and its placed copy
# (_tp, BTF) must still be there. rc 1: nothing left
fv.fm._jmsrd() {
    local __fvm_h='' __fvm_o=0 __fvm_x __fvm_c __fvm_n
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_ia=$2
    local -a __fvm_op=() __fvm_hd=() __fvm_ls=() __fvm_cc=()
    if [ "${__fvm_ia[0]}" = mv ]; then
        __FV_FM_BSP=${PWD%/}/
        if [[ $OSTYPE == linux* ]] && { exec {__fvm_h}<.; } 2>/dev/null && fv.fm._heldRef "$__fvm_h" && [[ $REPLY/. -ef . ]]; then __FV_FM_BSP=$REPLY/; fi
        return 0
    fi
    while ! [ "${__fvm_ia[__fvm_o++]}" = -- ]; do :; done
    for __fvm_x in "${__fvm_ia[@]:__fvm_o}"; do
        if [ "${__fvm_ia[0]}" = rmdir ]; then
            __fvm_c=$__fvm_x
            while [[ $__fvm_c == ./* ]] && ! [[ -L $__fvm_c ]]; do __fvm_c=${__fvm_c%/*}; done
            if [ "$__fvm_c" = . ] && [[ -d $__fvm_x ]]; then __fvm_op+=("$__fvm_x"); fi
        elif [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ -f $__fvm_x && ! -L $__fvm_x ]] && { exec {__fvm_h}<"$__fvm_x"; } 2>/dev/null; then __fvm_hd+=("$__fvm_x")
        else __fvm_op+=("$__fvm_x"); fi
    done
    if [ "${__fvm_ia[0]}" = rm ]; then
        __fvm_op+=(${__fvm_hd[@]+"${__fvm_hd[@]}"})
        # (held: the path still leads here)
        __fvm_c=$PWD
        if ! { cd -P .; } 2>/dev/null || ! [ "$PWD" = "$__fvm_c" ]; then return 1; fi
        for __fvm_n in 1 2; do
            if (( ! ${#__fvm_op[@]} )) || ! fv.fm._cfCmd "${__fvm_op[@]}"; then return 1; fi
            __fvm_ls=()
            { env LC_ALL=C "${__fvm_cc[@]}" > "${__FV_FM_BLF[$1]}" && mapfile -t __fvm_ls < "${__FV_FM_BLF[$1]}"; } 2>/dev/null || :
            if (( ${#__fvm_ls[@]} == ${#__fvm_op[@]} )); then break; fi
            # (one went meanwhile: once more without it)
            if (( __fvm_n == 2 )); then return 1; fi
            for __fvm_x in "${!__fvm_op[@]}"; do if ! [[ -e ${__fvm_op[__fvm_x]} || -L ${__fvm_op[__fvm_x]} ]]; then unset "__fvm_op[$__fvm_x]"; fi; done
            __fvm_op=(${__fvm_op[@]+"${__fvm_op[@]}"})
        done
        __fvm_c=${__FV_FM_BSH[$1]%/}/${__FV_FM_BSF[$1]:+${__FV_FM_BSF[$1]}/}
        for __fvm_x in "${!__fvm_ls[@]}"; do
            __fvm_h=${__fvm_op[__fvm_x]#./}
            __fvm_n=${__fvmc_sd[k$__fvm_c$__fvm_h]-} __fvm_h=${__fvmw_tp[k$__fvm_c$__fvm_h]-${__FV_FM_BTF[$1]:+${__FV_FM_BTF[$1]}/$__fvm_h}}
            if [[ -n $__fvm_n && -n $__fvm_h ]] && fv.fm._cfIs "$__fvm_h" 1 && { [ "$__fvm_n" = "${__fvm_ls[__fvm_x]}" ] || [ "$__fvm_n" = "${__fvm_ls[__fvm_x]%%'|'*}|" ]; } && fv.fm._cfIs "${__fvm_op[__fvm_x]}" 1; then continue; fi
            unset "__fvm_op[$__fvm_x]"
        done
    fi
    if (( ! ${#__fvm_op[@]} )); then return 1; fi
    __fvm_ia=("${__fvm_ia[@]:0:__fvm_o}" "${__fvm_op[@]}")
}

# fv.fm._mvNew K FROM — item K was just renamed from FROM to its new name in T:
# rc 0 the entry there is it: device and inode of before. Not known, or not seen to
# outlast a rename here (_in: fv.fm._mvProbe; they may be the path's: the Windows
# runtimes, some network mounts): no NEW/FROM is there, below which FROM's own FROM/FROM…
# (_ch) would be. Else a folder that came there took it in, or it is another's: listed so
fv.fm._mvNew() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_n=${__fvmc_nm[$1]} __fvm_s=${__fvmc_si[$1]-} __fvm_c='' __fvm_v=0
    local -a __fvmw_x=() __fvmw_o=()
    __fvmw_x=("$__fvmc_d$__fvm_n" "$__fvmc_d$__fvm_n/$2")
    fv.fm._cfStat __fvmw_x __fvmw_o || :
    if [[ -n $__fvm_s && ${__fvmw_o[0]-} == "$__fvm_s"* ]]; then return 0; fi
    fv.fm._mvDir "${__fvmc_it[$1]%/*}"
    if [[ -n $__fvm_s && -n ${__fvmc_in[k$REPLY]-} ]]; then __fvm_v=1; fi
    if [ "$2" = "${__fvmc_it[$1]##*/}" ]; then __fvm_c=${__fvmc_ch[$1]-}; fi
    if [[ -e ${__fvmw_x[1]}$__fvm_c || -L ${__fvmw_x[1]}$__fvm_c ]] && ! [[ $__fvm_v == 1 && -n ${__fvmw_o[1]-} && ${__fvmw_o[1]} != "$__fvm_s"* ]]; then
        fv.fm._nmid "$__fvm_n/$2" 100
        __fvmc_bad[$1]="a folder of the new name came meanwhile, it went into that: it is $REPLY in the target now"
    elif [[ $__fvm_v == 0 || -z ${__fvmw_o[0]-} ]]; then return 0
    else __fvmc_bad[$1]='renamed, but what has the new name now is another file: look for it'; fi
    __fvmc_pl[$1]=2
    return 1
}

# fv.fm._mvRen K — 4.: item K's new spelling, by a name of kfm's between. Cut or
# refused between the two: put back (never where that name is taken by then), or
# listed with the name it has. rc 1 cancelled
fv.fm._mvRen() {
    local __fvm_o=${__fvmc_it[$1]##*/} __fvm_n=${__fvmc_nm[$1]} __fvm_t __fvm_x __fvm_r=0
    local -a __fvm_a=()
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    __fvm_t=.kfm-ren-$BASHPID-$__FV_FM_NK
    __fvmc_bad[$1]='could not be renamed'
    if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]]; then return 0; fi
    fv.fm._mvAdd n '' '' "${__fvmc_it[$1]%/*}" "./$__fvm_t" "./$__fvm_o" || :
    fv.fm.jobRun || __fvm_r=1
    if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]]; then
        if (( ! __fvm_r )); then
            fv.fm._mvAdd n '' '' "${__fvmc_it[$1]%/*}" "./$__fvm_n" "./$__fvm_t" || :
            fv.fm.jobRun || __fvm_r=1
        fi
        if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]] && fv.fm._cpHere && ! [[ -e $__fvmc_d$__fvm_o || -L $__fvmc_d$__fvm_o ]]; then
            __fvm_a=(mv -n)
            if [[ $__FV_FM_MVT == -* ]]; then __fvm_a+=("$__FV_FM_MVT"); fi
            fv.fm._jtool /dev/null "${__fvm_a[@]}" -- "$__fvmc_d$__fvm_t" "$__fvmc_d$__fvm_o" || :
        fi
    fi
    __fvm_x=''
    if [[ -e $__fvmc_d$__fvm_t || -L $__fvmc_d$__fvm_t ]]; then __fvm_x="its name is $__fvm_t now"
    elif [[ -e $__fvmc_d$__fvm_o/$__fvm_t || -L $__fvmc_d$__fvm_o/$__fvm_t ]]; then __fvm_x="a folder of the old name came meanwhile, it is $__fvm_t in that now"
    elif ! fv.fm._cpHere; then __fvm_x="its folder moved meanwhile; look there for it, by its old name, the new one or $__fvm_t"
    else
        # (only rc 1 says that the old name is gone)
        local RESULT __fvm_h=0
        tdirectory.hasEntry "$__fvmc_d$__fvm_o" || __fvm_h=$?
        if (( __fvm_h == 1 )); then
            if [[ -e $__fvmc_d$__fvm_n || -L $__fvmc_d$__fvm_n ]]; then
                if fv.fm._mvNew "$1" "$__fvm_t"; then __fvmc_pl[$1]=1 __fvmc_bad[$1]=''; fi
                return "$__fvm_r"
            fi
            __fvm_x="it is not there any more; its name may be $__fvm_t"
        fi
    fi
    if [[ -n $__fvm_x ]]; then __fvmc_pl[$1]=2 __fvmc_bad[$1]="could not be renamed: $__fvm_x"; fi
    return "$__fvm_r"
}

# fv.fm._mvBoth I P — for fv.fm._cfV: rc 0: plan number I is in its source folder
# and in T, and that may be an mv that copied, cut short (no --no-copy here):
# its batch failed, and what T has came during it, or is not the file asked about
fv.fm._mvBoth() {
    local __fvm_b=${__fvmw_bb[$1]-} __fvm_l
    if [[ ${__fvmc_rt[${__fvmc_yk[$1]}]-} != s || $__FV_FM_MVN == 1 || -z $__fvm_b ]] || [[ ${__FV_FM_JRC[__fvm_b]-0} == 0 || ${__FV_FM_JRC[__fvm_b]} == 125 ]]; then return 1; fi
    if [ "${__fvmc_yt[$1]}" = n ]; then return 0; fi
    __fvm_l=${__fvmw_rd[$1]-}
    ! [[ -n $__fvm_l && ( ${__fvmc_id[k$2]} == "$__fvm_l" || ${__fvmc_id[k$2]} == "${__fvm_l%%'|'*}|" ) ]]
}

# fv.fm._mvSay I — REPLY and what the batch of plan number I said about it
fv.fm._mvSay() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_w=$REPLY __fvm_b=${__fvmw_bb[$1]-x} __fvm_n __fvm_j
    fv.fm._cfSrc "${__fvmc_yk[$1]}" '' "${__fvmc_yr[$1]}"
    __fvm_n=${REPLY##*/} REPLY=$__fvm_w
    __fvm_n=${__fvm_n//[[:cntrl:]]/?}
    for __fvm_j in ${__FV_FM_JLB[@]+"${!__FV_FM_JLB[@]}"}; do
        if [ "${__FV_FM_JLB[__fvm_j]}" = "$__fvm_b" ] && [[ ${__FV_FM_JL[__fvm_j]} == 'kfm: '* || ${__FV_FM_JL[__fvm_j]} == */"$__fvm_n"[\'\ :]* ]]; then REPLY+=": ${__FV_FM_JL[__fvm_j]##*': '}"; return 0; fi
    done
}

# fv.fm._mvBase — 5.: before cp, the c items' manifest (fmmv_am) and the identity
# line of every entry (_sd), of the folders for fv.fm._mvFold too (_dp, _dk their
# item; _pd[k DIR] the source folder DIR's own). An entry of another device
# than its item: a mount point is in it. A file with more names here than one:
# its ctime left out (each name removed changes it). rc 1 cancelled
fv.fm._mvBase() {
    local __fvm_k __fvm_r=0 __fvmw_i=0 __fvmw_ph=0
    local -a __fvmw_x=() __fvmw_o=() __fvmw_dv=()
    local -A __fvmw_in=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} == c && -z ${__fvmc_kp[__fvm_k]-} ]]; then __fvmc_mk+=("$__fvm_k") fmmv_a+=("${__fvmc_it[__fvm_k]}"); fi
    done
    if (( ! ${#fmmv_a[@]} )); then return 0; fi
    fv.fm.jobManifest fmmv_a fmmv_am || __fvm_r=$?
    if (( __fvm_r == 1 )); then return 1; fi
    if (( __fvm_r )); then
        for __fvm_k in "${__fvmc_mk[@]}"; do __fvmc_kp[__fvm_k]='what it holds could not be listed'; done
        __fvmc_mk=()
        return 0
    fi
    for __fvm_k in "${__fvmc_mk[@]}"; do fv.fm._mvDir "${__fvmc_it[__fvm_k]%/*}"; __fvmc_pd[k$REPLY]=''; done
    fv.fm._jwork fv.fm._mvBw || return 1
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvm_k=${__fvm_k:1}; __fvmw_x+=("${__fvm_k%/}/."); done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    __fvm_r=${#fmmv_am_i[@]}
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvmc_pd[$__fvm_k]=${__fvmw_o[__fvm_r]-} __fvm_r=$(( __fvm_r + 1 )); done
    __fvmw_i=0 __fvmw_ph=1
    fv.fm._jwork fv.fm._mvBw
}

# fv.fm._mvFold — 5.: before the first rm, no file touched yet: the folders of
# the c items still to go (_ix) read again, all of them. One that is not what
# it was before cp (another in its place, something added to it, taken out of
# it): the item stays whole (_kp). Of the folder the items are in only a move of itself tells
# (its ctime without its mtime): others work in it. rc 1 cancelled
fv.fm._mvFold() {
    local __fvm_k __fvmw_i=0 __fvm_n=${#__fvmc_dp[@]}
    local -a __fvmw_x=() __fvmw_o=()
    __fvmw_x=(${__fvmc_dp[@]+"${__fvmc_dp[@]}"})
    local -A __fvmw_bd=()
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvm_k=${__fvm_k:1}; __fvmw_x+=("${__fvm_k%/}/."); done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    for __fvm_k in "${!__fvmc_pd[@]}"; do fv.fm._mvSame "${__fvmc_pd[$__fvm_k]}" "${__fvmw_o[__fvm_n]-}" || __fvmw_bd[$__fvm_k]=1; __fvm_n=$(( __fvm_n + 1 )); done
    fv.fm._jwork fv.fm._mvFw || return 1
    for __fvm_k in "${__fvm_ix[@]}"; do
        __fvm_n=${__fvmc_mk[__fvm_k]}
        fv.fm._mvDir "${__fvmc_it[__fvm_n]%/*}"
        if [[ -n ${__fvmw_bd[i$__fvm_n]-}${__fvmw_bd[k$REPLY]-} ]]; then __fvmc_kp[__fvm_n]='it changed during the move' fmmv_am_x[__fvm_k]=error; fi
    done
}

# fv.fm._mvSame OLD NEW — two lines of a source folder: rc 1 another folder, or
# this one was moved (away and back)
fv.fm._mvSame() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    if [ "$1" = "$2" ]; then return 0; fi
    if [[ -z $1 || -z $2 ]] || ! [ "${1%"${1#* * }"}" = "${2%"${2#* * }"}" ]; then return 1; fi
    ! [ "${1%%'|'*}" = "${2%%'|'*}" ]
}

# fv.fm._mvFw — fv.fm._mvFold's work (fv.fm._jwork's contract), 256 a call
fv.fm._mvFw() {
    local __fvm_q=0
    for (( ; __fvmw_i < ${#__fvmc_dp[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        if ! [ "${__fvmc_sd[k${__fvmc_dp[__fvmw_i]}]-}" = "${__fvmw_o[__fvmw_i]-}" ]; then __fvmw_bd[i${__fvmc_dk[__fvmw_i]}]=1; fi
    done
    (( __fvmw_i < ${#__fvmc_dp[@]} ))
}

# fv.fm._mvBw — fv.fm._mvBase's work (fv.fm._jwork's contract), 256 a call
fv.fm._mvBw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_p __fvm_l __fvm_n __fvm_k
    fv.fm._jprog "$__fvmw_i" "${#fmmv_am_i[@]}"
    for (( ; __fvmw_i < ${#fmmv_am_i[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        if (( __fvmw_ph )); then
            __fvm_p=${__fvmw_x[__fvmw_i]-} __fvm_l=${__fvmw_o[__fvmw_i]-}
            __fvm_n=${fmmv_am_i[__fvmw_i]}
            __fvm_k=${__fvmc_mk[__fvm_n]}
            if [[ -z $__fvm_l ]]; then
                __fvmc_kp[__fvm_k]='kfm cannot tell its files from others here'
                if [ "${fmmv_am_k[__fvmw_i]}" = d ]; then __fvmc_kp[__fvm_k]='kfm cannot tell whether it holds a mount point'; fi
                continue
            fi
            if [[ -z ${__fvmw_dv[__fvm_n]-} ]]; then __fvmw_dv[__fvm_n]=${__fvm_l%% *}; fi
            if ! [ "${__fvmw_dv[__fvm_n]}" = "${__fvm_l%% *}" ]; then __fvmc_kp[__fvm_k]='it holds a mount point'; fi
            if [ "${fmmv_am_k[__fvmw_i]}" = d ]; then __fvmc_sd[k$__fvm_p]=$__fvm_l __fvmc_dp+=("$__fvm_p") __fvmc_dk+=("$__fvm_k"); continue; fi
            __fvm_n=${__fvm_l%"${__fvm_l#* * }"}
            if [[ -n ${__fvmw_in[$__fvm_n]-} ]]; then
                __fvm_l=${__fvm_l%%'|'*}'|'
                __fvmc_sd[${__fvmw_in[$__fvm_n]}]=$__fvm_l
            else __fvmw_in[$__fvm_n]=k$__fvm_p; fi
            __fvmc_sd[k$__fvm_p]=$__fvm_l
            continue
        fi
        __fvm_n=${fmmv_am_i[__fvmw_i]}
        __fvm_p=${fmmv_am_r[__fvm_n]}${fmmv_am_p[__fvmw_i]:+/${fmmv_am_p[__fvmw_i]}}
        __fvmw_x[__fvmw_i]=$__fvm_p
        if [ "${fmmv_am_k[__fvmw_i]}" = d ] && ! [[ -w $__fvm_p && -x $__fvm_p ]]; then __fvmc_kp[__fvmc_mk[__fvm_n]]='a folder in it is not writable'; fi
    done
    (( __fvmw_i < ${#fmmv_am_i[@]} ))
}

# fv.fm._mvDel CANCELLED — 5.: after the finish: the sources of the c items
# deleted, or why not into _kp. rc 1 cancelled
fv.fm._mvDel() {
    local __fvm_k __fvm_j __fvm_r=0 __fvm_w __fvm_g='' __fvmw_i=0 __fvmw_ph=0 __fvmw_g=0
    local -a __fvm_ix=() fmmv_b=() fmmv_p_i=() fmmv_p_p=() __fvmw_go=() __fvmw_gl=() __fvmw_dl=() \
        fmmv_bm_r=() fmmv_bm_x=() fmmv_bm_i=() fmmv_bm_p=() fmmv_bm_k=() fmmv_bm_z=()
    local -A __fvmw_gr=() __fvmw_tp=()
    if (( $1 )); then __fvm_g=cancelled; elif ! fv.fm._cpHere; then __fvm_g='the target folder moved during the move'; fi
    for __fvm_j in ${__fvmc_mk[@]+"${!__fvmc_mk[@]}"}; do
        __fvm_k=${__fvmc_mk[__fvm_j]}
        __fvm_w=${__fvmc_kp[__fvm_k]-}
        if ! [ "${__fvmc_pl[__fvm_k]-}" = 1 ]; then __fvm_w='it was not placed'
        elif [[ -n ${__fvmc_xn[__fvm_k]-}${__fvmc_xu[__fvm_k]-} ]]; then __fvm_w='not everything in it was copied'
        elif [[ -n ${__fvmc_sk[__fvm_k]-} ]]; then __fvm_w='something in it was skipped'
        elif [[ -n $__fvm_g ]]; then __fvm_w=$__fvm_g
        elif [[ -z $__fvm_w ]] && ! fv.fm._mvCpOk "${__fvmc_b[__fvm_k]}"; then __fvm_w='cp reported a problem with it, or with one copied along'; fi
        __fvmw_tp[k${__fvmc_it[__fvm_k]}]=$__fvmc_d${__fvmc_nm[__fvm_k]}
        fmmv_b+=("$__fvmc_d${__fvmc_nm[__fvm_k]}") fmmv_p_i+=("$__fvm_j") fmmv_p_p+=(.)
        if [[ -n $__fvm_w ]]; then __fvmc_kp[__fvm_k]=$__fvm_w fmmv_am_x[__fvm_j]=error
        else __fvm_ix+=("$__fvm_j") __fvmc_kp[__fvm_k]='its copy could not be checked'; fi
    done
    if (( ${#__fvm_ix[@]} )); then
        fv.fm._jbsay "Deleting the source$__FV_FM_DOTS"
        fv.fm.jobManifest fmmv_b fmmv_bm || __fvm_r=$?
        if (( ! __fvm_r )); then fv.fm._mvFold || __fvm_r=1; fi
        if (( ! __fvm_r )); then fv.fm.mfCompare -a -1 fmmv_am fmmv_bm fmmv_p || __fvm_r=$?; fi
        if (( ! __fvm_r )); then
            for __fvm_j in "${__fvm_ix[@]}"; do if [[ -n ${__FV_FM_VR[__fvm_j]-} && ${__fvmc_kp[__fvmc_mk[__fvm_j]]} == 'its copy'* ]]; then fv.fm.mfWhy "$__fvm_j" || :; __fvmc_kp[__fvmc_mk[__fvm_j]]=$REPLY; fi; done
            __fvmw_dl=(${__FV_FM_VD[@]+"${__FV_FM_VD[@]}"})
            { fv.fm._jwork fv.fm._mvDw && fv.fm._mvRmd; } || __fvm_r=1
            # (what the source folder holds now decides)
            for __fvm_j in "${__fvm_ix[@]}"; do
                if [[ -n ${__FV_FM_VR[__fvm_j]-} ]]; then continue; fi
                __fvm_k=${__fvmc_mk[__fvm_j]} __fvm_w=''
                if fv.fm._cfIs "${__fvmc_it[__fvm_k]}"; then
                    __fvm_w='it changed during the move, or could not be deleted'
                    if [[ -d ${__fvmc_it[__fvm_k]} && ! -L ${__fvmc_it[__fvm_k]} ]]; then __fvm_w='copied; a part of the source is left: it changed or came during the move, or could not be deleted'; fi
                    if (( __fvm_r )); then __fvm_w='copied whole; the source may be deleted in part (cancelled)'; fi
                fi
                __fvmc_kp[__fvm_k]=$__fvm_w
            done
        fi
        if (( __fvm_r == 1 )); then
            for __fvm_j in "${__fvm_ix[@]}"; do if [ "${__fvmc_kp[__fvmc_mk[__fvm_j]]}" = 'its copy could not be checked' ]; then __fvmc_kp[__fvmc_mk[__fvm_j]]=cancelled; fi; done
        fi
    fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} == c && -n ${__fvmc_kp[__fvm_k]-} && ${__fvmc_kp[__fvm_k]} != copied* ]]; then __fvmc_kp[__fvm_k]='copied;'" source kept: ${__fvmc_kp[__fvm_k]}"; fi
    done
    (( __fvm_r != 1 ))
}

# fv.fm._mvCpOk B — rc 0: cp's batch B found no fault but links made since
# (_tl), or bash lost its status and it said nothing (the compare saw both whole)
fv.fm._mvCpOk() {
    local __fvm_j __fvm_n=0 __fvm_s=${__FV_FM_JRC[$1]-} REPLY=''
    if [ "$__fvm_s" = 0 ]; then return 0; fi
    fv.fm._jget lost
    if (( REPLY )) || [[ $__fvm_s != 1 && $__fvm_s != 254 ]]; then return 1; fi
    for __fvm_j in ${__FV_FM_JLB[@]+"${!__FV_FM_JLB[@]}"}; do
        if ! [ "${__FV_FM_JLB[__fvm_j]}" = "$1" ]; then continue; fi
        if [[ -z ${__fvmc_tl[k$__fvm_j]+x} ]]; then return 1; fi
        __fvm_n=1
    done
    (( __fvm_n )) || [ "$__fvm_s" = 254 ]
}

# fv.fm._mvDw — fv.fm._mvDel's work (fv.fm._jwork's contract): the verified
# files (VF) by folder, 256 a call, then a batch of `rm` a call
fv.fm._mvDw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_g __fvm_p __fvm_o __fvm_z=0 __fvm_rt __fvm_rl __fvm_b __fvm_f IFS=' '
    local -a __fvm_a=()
    if (( ! __fvmw_ph )); then
        for (( ; __fvmw_i < ${#__FV_FM_VF[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
            __fvm_g=k${__FV_FM_VF[__fvmw_i]%/*}
            if [[ -z ${__fvmw_gr[$__fvm_g]+x} ]]; then __fvmw_go+=("$__fvm_g"); fi
            __fvmw_gr[$__fvm_g]+=" $__fvmw_i"
        done
        if (( __fvmw_i >= ${#__FV_FM_VF[@]} )); then __fvmw_ph=1 __fvmw_i=0; fi
        return 0
    fi
    if (( __fvmw_i >= ${#__fvmw_go[@]} )); then return 1; fi
    __fvm_g=${__fvmw_go[__fvmw_i]}
    __fvm_o=${__fvm_g:1}
    if (( ! ${#__fvmw_gl[@]} )); then __fvmw_gl=(${__fvmw_gr[$__fvm_g]}) __fvmw_g=0; fi
    for (( ; __fvmw_g < ${#__fvmw_gl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_g++ )); do
        __fvm_p=./${__FV_FM_VF[__fvmw_gl[__fvmw_g]]##*/}
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} && __fvm_z > __FV_FM_BMB )); then break; fi
        __fvm_a+=("$__fvm_p")
    done
    if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_gl=(); fi
    # (no file for the identities: nothing more is deleted)
    fv.fm._jsink || return 1
    __fvm_f=$REPLY
    # (where the copies of what is in this folder are)
    __fvm_p=${__fvm_g:1} __fvm_g=''
    while [[ -z ${__fvmw_tp[k$__fvm_p]-} && $__fvm_p == */* ]]; do __fvm_g=/${__fvm_p##*/}$__fvm_g __fvm_p=${__fvm_p%/*}; done
    __fvm_p=${__fvmw_tp[k$__fvm_p]-}
    fv.fm._mvRoot "$__fvm_o"
    fv.fm._jcount
    __fvm_b=$REPLY
    fv.fm.jobAdd -w 0 -P fv.fm._jmsrc -p fv.fm._jmsrd -- rm -f -- "${__fvm_a[@]}" || return 1
    __FV_FM_BTF[__fvm_b]=${__fvm_p:+$__fvm_p$__fvm_g} __FV_FM_BLF[__fvm_b]=$__fvm_f __FV_FM_BSH[__fvm_b]=$__fvm_rt __FV_FM_BSF[__fvm_b]=$__fvm_rl
}

# fv.fm._mvRmd — the source folders of the caller's __fvmw_dl (the deepest first)
# removed where they are empty: `rmdir -- ./REL…` in the held source folder.
# rc 1 cancelled
fv.fm._mvRmd() {
    local __fvmw_i=0
    fv.fm._jwork fv.fm._mvRw
}

# fv.fm._mvRw — fv.fm._mvRmd's work (fv.fm._jwork's contract): a batch a call
fv.fm._mvRw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_rt __fvm_rl __fvm_s='' __fvm_z=0 __fvm_p __fvm_b
    local -a __fvm_a=()
    for (( ; __fvmw_i < ${#__fvmw_dl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_i++ )); do
        __fvm_p=${__fvmw_dl[__fvmw_i]}
        fv.fm._mvRoot "${__fvm_p%/*}"
        __fvm_p=./${__fvm_rl:+$__fvm_rl/}${__fvm_p##*/}
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} )) && { (( __fvm_z > __FV_FM_BMB )) || ! [ "$__fvm_rt" = "$__fvm_s" ]; }; then break; fi
        __fvm_s=$__fvm_rt __fvm_a+=("$__fvm_p")
    done
    if (( ! ${#__fvm_a[@]} )); then return 1; fi
    fv.fm._jcount
    __fvm_b=$REPLY
    fv.fm.jobAdd -w 0 -P fv.fm._jmsrc -p fv.fm._jmsrd -- rmdir -- "${__fvm_a[@]}" || return 1
    __FV_FM_BSH[__fvm_b]=$__fvm_s __FV_FM_BSF[__fvm_b]=''
    (( __fvmw_i < ${#__fvmw_dl[@]} ))
}

# ---- the panels ------------------------------------------------------------------------

# fv.fm._abs DIR — REPLY = DIR as an absolute path, logically (as `cd -L`
# reads it, no fork, symlinks not resolved): relative to $PWD, `.` and empty
# components dropped, `..` taking the component before it, no trailing `/`
# (`/` stays). On the Windows runtimes (OSTYPE cygwin* / msys*) a drive path
# (C:/x, C:\x; a bare C: is the drive's root, C:/) and a UNC path (//host/x,
# \\host\x: the leading `//` kept; `//` alone and `///x` are POSIX paths)
# are absolute as they are, `\` read as `/`
fv.fm._abs() {
    local __fvm_p=$1 __fvm_c __fvm_o='' __fvm_r=''
    local -a __fvm_s=()
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_wr=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]: || $__fvm_p == ["$__fvm_l"]:[/\\]* ]]; then
        __fvm_r=${__fvm_p:0:2} __fvm_p=${__fvm_p:2}
        __fvm_p=${__fvm_p//\\//}
    elif (( __fvm_wr )) && [[ $__fvm_p == [/\\][/\\][!/\\]* ]]; then
        __fvm_r=/ __fvm_p=${__fvm_p//\\//}
    elif ! [[ $__fvm_p == /* ]]; then
        __fvm_p=$PWD/$__fvm_p
    fi
    # (one component per round, cut at its `/`: no word split, no glob)
    __fvm_p+=/
    while [[ -n $__fvm_p ]]; do
        __fvm_c=${__fvm_p%%/*} __fvm_p=${__fvm_p#*/}
        if [[ -z $__fvm_c ]] || [ "$__fvm_c" = . ]; then continue; fi
        if [ "$__fvm_c" = .. ]; then
            if (( ${#__fvm_s[@]} )); then unset -v '__fvm_s[${#__fvm_s[@]}-1]'; fi
            continue
        fi
        __fvm_s+=("$__fvm_c")
    done
    for __fvm_c in ${__fvm_s[@]+"${__fvm_s[@]}"}; do __fvm_o+=/$__fvm_c; done
    REPLY=$__fvm_r${__fvm_o:-/}
}

# fv.fm._panels APP DIR0 DIR1 — the two panels on the desktop: a TFmWindow
# each (titled DIR, no number, no icons: Flags 0; FV's GrowMode) holding, on
# its inside of H rows, the column titles (a TFmBar, Part h, row 1), the
# TFilePanel (rows 2 .. H-4: the item rows, its page) and the mini status (a
# TFmBar, Part s, rows H-3 and H-2: the divider line and the focused entry;
# a window too low for the three keeps one item row, the bars over it). The
# model of DIR loaded first (fv.fm._load; a folder that cannot be listed:
# `..` only, INC 2 — a start never fails for it); Dir = DIR, Num = N, Painter
# fv.fm._paint, the rest by fv.fm._push (List, Marks, NumCols, the range)
# once the views are in place. The left one selected.
# W[] / P[] / H[] / S[] = their names
fv.fm._panels() {
    local -n __fvm_dd=${FV_DESKTOP}_data
    local __fvm_w=${__fvm_dd[SizeX]:-0} __fvm_h=${__fvm_dd[SizeY]:-0} __fvm_i __fvm_ax __fvm_bx __fvm_wn __fvm_iw __fvm_lb __fvm_k
    # (a smaller screen is under the cover: the panels are made for the minimum)
    if (( __fvm_w < __FV_FM_MINW )); then __fvm_w=$__FV_FM_MINW; fi
    if (( __fvm_h < __FV_FM_MINH - 2 )); then __fvm_h=$(( __FV_FM_MINH - 2 )); fi
    local -a __fvm_dir=() __fvm_vs=()
    __fvm_dir=("$2" "$3")
    __FV_FM_W=() __FV_FM_P=() __FV_FM_H=() __FV_FM_S=()
    for __fvm_i in 0 1; do
        __fvm_ax=$(( __fvm_i * (__fvm_w / 2) )) __fvm_bx=$(( __fvm_w / 2 + __fvm_i * (__fvm_w - __fvm_w / 2) ))
        fv.fm._load "$__fvm_i" "${__fvm_dir[__fvm_i]}" || fv.fm._load "$__fvm_i" "${__fvm_dir[__fvm_i]}" 0
        fv.views._newReserved "$1" "fmw$__fvm_i" TFmWindow "$__fvm_ax" 0 "$__fvm_bx" "$__fvm_h" "${__fvm_dir[__fvm_i]}" 0 || return
        __fvm_wn=$RESULT
        printf -v "${__fvm_wn}_data[Flags]" '%s' 0
        printf -v "${__fvm_wn}_data[GrowMode]" '%s' 0   # (a resize: fv.fm._layout)
        # (a click on the other panel's window activates it AND goes on to the row under it, MC's way)
        __fvm_k="${__fvm_wn}_data[Options]"
        printf -v "$__fvm_k" '%s' "$(( ${!__fvm_k:-0} | FV_OF_FIRSTCLICK ))"
        # (no shadow: the active panel's would darken the other's first columns)
        __fvm_k="${__fvm_wn}_data[State]"
        printf -v "$__fvm_k" '%s' "$(( ${!__fvm_k:-0} & ~FV_SF_SHADOW ))"
        __fvm_iw=$(( __fvm_bx - __fvm_ax - 1 )) __fvm_lb=$(( __fvm_h - 3 ))
        if (( __fvm_iw < 1 )); then __fvm_iw=1; fi
        if (( __fvm_lb < 3 )); then __fvm_lb=3; fi
        __fvm_vs=()
        if fv.views._newReserved "$1" "fmp$__fvm_i" TFilePanel 1 2 "$__fvm_iw" "$__fvm_lb" 1 '' ''; then __fvm_vs+=("$RESULT"); fi
        if (( ${#__fvm_vs[@]} == 1 )) && fv.views._newReserved "$1" "fmh$__fvm_i" TFmBar 1 1 "$__fvm_iw" 2; then __fvm_vs+=("$RESULT"); fi
        if (( ${#__fvm_vs[@]} == 2 )) && fv.views._newReserved "$1" "fms$__fvm_i" TFmBar 1 "$__fvm_lb" "$__fvm_iw" "$(( __fvm_lb + 2 ))"; then __fvm_vs+=("$RESULT"); fi
        # (a view not in the tree is freed here: app.delete frees the tree only)
        for (( __fvm_k = 0; __fvm_k < 3; __fvm_k++ )); do
            if (( __fvm_k < ${#__fvm_vs[@]} )) && fv.views.insert "$__fvm_wn" "${__fvm_vs[__fvm_k]}"; then continue; fi
            for (( ; __fvm_k < ${#__fvm_vs[@]}; __fvm_k++ )); do "${__fvm_vs[__fvm_k]}.delete" || :; done
            "$__fvm_wn.delete" || :
            return 1
        done
        local -n __fvm_pd=${__fvm_vs[0]}_data __fvm_hd=${__fvm_vs[1]}_data __fvm_sd=${__fvm_vs[2]}_data
        __fvm_pd[GrowMode]=$(( FV_GF_GROWHIX | FV_GF_GROWHIY ))
        __fvm_pd[Dir]=${__fvm_dir[__fvm_i]} __fvm_pd[Num]=$__fvm_i __fvm_pd[Painter]=fv.fm._paint
        __fvm_hd[GrowMode]=$FV_GF_GROWHIX __fvm_hd[Num]=$__fvm_i __fvm_hd[Part]=h
        __fvm_sd[GrowMode]=$(( FV_GF_GROWLOY | FV_GF_GROWHIX | FV_GF_GROWHIY )) __fvm_sd[Num]=$__fvm_i __fvm_sd[Part]=s
        unset -n __fvm_pd __fvm_hd __fvm_sd
        if ! fv.views.insert "$FV_DESKTOP" "$__fvm_wn"; then
            "$__fvm_wn.delete" || :
            return 1
        fi
        __FV_FM_W+=("$__fvm_wn") __FV_FM_P+=("${__fvm_vs[0]}") __FV_FM_H+=("${__fvm_vs[1]}") __FV_FM_S+=("${__fvm_vs[2]}")
        fv.fm._push "$__fvm_i"
    done
    fv.views.select "${__FV_FM_W[0]}" || :
}

# ---- the menu, the key list, F2 (stage 21) --------------------------------------------
# F9 (and a click on `9PullDn`) posts cmMenu; fv.fm._menu makes a TMenuBar from
# the present settings, runs it and removes it, so nothing is kept from one
# opening to the next. A menu item's command is the key bar's where there is
# one, else a cmFm… command that names its target value; fv.fm._mcmd calls the
# function the key calls.

# fv.fm._menu — cmMenu: nothing while no panel is the desktop's current window
# (a dialog). The bar is made over row 0 of the application (the desktop is not
# moved), its first highlight on the active panel's item (the top menu's
# Default, the one entry of the bar's model written here), run by its own
# HandleEvent (FV DoSelect: modal, the chosen command posted), then removed
fv.fm._menu() {
    local __fvm_an __fvm_b __fvm_r=${RESULT-}
    local -a __fvm_l=()
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    fv.fm._mlist
    local -n __fvm_ad=${__FV_FM_APP}_data
    fv.views._newReserved "$__FV_FM_APP" fmmenu TMenuBar 0 0 "${__fvm_ad[SizeX]:-0}" 1 "${__fvm_l[@]}" || return 0
    __fvm_b=$RESULT
    if fv.views.insert "$__FV_FM_APP" "$__fvm_b"; then
        if (( __fvm_an )); then
            local -n __fvm_ml=${__fvm_b}_mlast __fvm_md=${__fvm_b}_mdef
            __fvm_md[0]=${__fvm_ml[0]}
        fi
        __FV_FM_KM=menu __FV_FM_MOFF=0
        FV_EV_WHAT=evCommand FV_EV_COMMAND=cmMenu
        fv.views._virt "$__fvm_b" HandleEvent || :
        __FV_FM_KM=''
        fv.views.delete "$__FV_FM_APP" "$__fvm_b" || :
    fi
    "$__fvm_b.delete" || :
    RESULT=$__fvm_r
}

# fv.fm._mlist — the caller's __fvm_l = the menu's LIST (fv.menus). An F-key is
# an item's KEY (it chooses the item while the menu is open), but not F10: there
# it closes the menu (fv.fm._kmap)
fv.fm._mlist() {
    # (__fvm_av: the rows a box has between the bar and the key bar, frame
    # included. A box that does not fit loses its separators; still too high,
    # part of it goes into submenus)
    local -n __fvm_md=${__FV_FM_APP}_data
    local __fvm_av=$(( ${__fvm_md[SizeY]:-25} - 2 ))
    local -a __fvm_fl=() __fvm_cl=()
    # (a narrow screen: the two widest names shortened, so that Command fits)
    local __fvm_on="Insert ~o~ther panel's name" __fvm_im='Insert ~i~ts marked names'
    if (( ${__fvm_md[SizeX]:-80} < 50 )); then __fvm_on='Insert ~o~ther name' __fvm_im='Insert ~i~ts marked'; fi
    if (( __fvm_av >= 17 )); then __fvm_fl=(line); fi
    if (( __fvm_av >= 12 )); then __fvm_cl=(line); fi
    local -a __fvm_in=(item 'Insert ~n~ame' 'Ctrl+X p' '' cmFmNamesp ''
        item 'Insert mar~k~ed names' 'Ctrl+X t' '' cmFmNamest ''
        item "$__fvm_on" 'Ctrl+X Ctrl+P' '' cmFmOtherp ''
        item "$__fvm_im" 'Ctrl+X Ctrl+T' '' cmFmOthert '')
    if (( __fvm_av < 11 )); then __fvm_in=(sub '~I~nsert' "${__fvm_in[@]}" end); fi
    # (the bar's six names take 43 columns)
    local __fvm_cm='~C~ommand' __fvm_g
    local -a __fvm_rf=()
    if (( ${__fvm_md[SizeX]:-80} < 43 )); then __fvm_cm='~C~md'; fi
    __fvm_l=(sub '~L~eft')
    fv.fm._mpanel 0
    __fvm_l+=(end
        sub '~F~ile'
            item '~V~iew' F3 kbF3 cmFmView ''
            item '~E~dit' F4 kbF4 cmFmEdit '')
    if (( __fvm_av >= 15 )); then
        __fvm_l+=(item 'Ne~w~ file' Shift+F4 kbShiftF4 cmFmNew '')
    fi
    __fvm_l+=(item '~C~opy' F5 kbF5 cmFmCopy ''
            item '~R~ename or move' F6 kbF6 cmFmRenMov '')
    if (( __fvm_av >= 15 )); then
        __fvm_l+=(item 'Re~n~ame' Shift+F6 kbShiftF6 cmFmRename ''
            item 'New ~f~older' F7 kbF7 cmFmMkdir ''
            item '~D~elete' F8 kbF8 cmFmDelete ''
            ${__fvm_fl[@]+"${__fvm_fl[@]}"}
            item '~S~elect group' + '' cmFmSel1 ''
            item '~U~nselect group' - '' cmFmSel0 ''
            item '~I~nvert selection' '*' '' cmFmSeli ''
            item 'S~t~atistics' Ctrl+L '' cmFmStat ''
            ${__fvm_fl[@]+"${__fvm_fl[@]}"})
    else
        __fvm_l+=(item '~D~elete' F8 kbF8 cmFmDelete ''
            sub 'Ne~w~'
                item 'Ne~w~ file' Shift+F4 kbShiftF4 cmFmNew ''
                item 'New ~f~older' F7 kbF7 cmFmMkdir ''
                item 'Re~n~ame' Shift+F6 kbShiftF6 cmFmRename ''
            end
            sub '~S~elect'
                item '~S~elect group' + '' cmFmSel1 ''
                item '~U~nselect group' - '' cmFmSel0 ''
                item '~I~nvert selection' '*' '' cmFmSeli ''
                item 'S~t~atistics' Ctrl+L '' cmFmStat ''
            end)
    fi
    __fvm_l+=(item '~Q~uit' F10 '' cmQuit ''
        end
        sub "$__fvm_cm"
            item 'S~w~ap panels' Ctrl+U '' cmFmSwap ''
            item '~Q~uick search' Ctrl+S '' cmFmSearch ''
            item '~M~ain screen' Ctrl+O '' cmFmScreen ''
            item 'Command ~h~istory' Alt+H '' cmFmHist ''
            item '~B~ookmarks' Ctrl+D '' cmFmBook ''
            ${__fvm_cl[@]+"${__fvm_cl[@]}"}
            "${__fvm_in[@]}"
        end
        sub '~O~ptions')
    for __fvm_g in ${__FV_FM_CFGG[@]+"${__FV_FM_CFGG[@]}"}; do
        fv.fm._cfgRow "$__fvm_g"
        __fvm_l+=(item "${__fvm_rf[1]}" '' '' "cmFmOpt_${__fvm_rf[0]}" '')
    done
    __fvm_l+=(end
        sub '~H~elp'
            item '~K~eys' F1 kbF1 cmFmHelp ''
            item '~A~bout' '' '' cmFmAbout ''
        end
        sub '~R~ight')
    fv.fm._mpanel 1
    __fvm_l+=(end)
}

# fv.fm._mpanel N — panel N's items into the caller's __fvm_l: `* ` before what
# is on. `unsorted` sorts as name does and has Name's star. Drive: the Windows
# runtimes only (as Alt+F1 / F2)
fv.fm._mpanel() {
    local __fvm_s=${__FV_FM_SORT[$1]} __fvm_m=${__FV_FM_MODE[$1]}
    if [ "$__fvm_s" = unsorted ]; then __fvm_s=name; fi
    local __fvm_dr=0 __fvm_sm=0
    local -a __fvm_ln=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_dr=1; fi
    if (( __fvm_av >= 15 + __fvm_dr )); then __fvm_ln=(line); elif (( __fvm_av < 12 + __fvm_dr )); then __fvm_sm=1; fi
    fv.fm._mi "$__fvm_m" full '~F~ull list' "cmFmSet$1_mode_full"
    fv.fm._mi "$__fvm_m" brief '~B~rief list' "cmFmSet$1_mode_brief"
    __fvm_l+=(${__fvm_ln[@]+"${__fvm_ln[@]}"})
    if (( __fvm_sm )); then __fvm_l+=(sub '  ~O~rder'); fi
    fv.fm._mi "$__fvm_s" name '~N~ame order' "cmFmSet$1_sort_name"
    fv.fm._mi "$__fvm_s" ext 'E~x~tension order' "cmFmSet$1_sort_ext"
    fv.fm._mi "$__fvm_s" size '~S~ize order' "cmFmSet$1_sort_size"
    fv.fm._mi "$__fvm_s" mtime '~T~ime order' "cmFmSet$1_sort_mtime"
    if (( __fvm_sm )); then __fvm_l+=(end sub '  Dis~p~lay'); else __fvm_l+=(${__fvm_ln[@]+"${__fvm_ln[@]}"}); fi
    fv.fm._mi "${__FV_FM_REV[$1]}" 1 '~R~everse order' "cmFmSet$1_rev_$(( ! __FV_FM_REV[$1] ))"
    fv.fm._mi "${__FV_FM_DF[$1]}" 1 'Folders f~i~rst' "cmFmSet$1_df_$(( ! __FV_FM_DF[$1] ))"
    fv.fm._mi "${__FV_FM_HID[$1]}" 1 'Show ~d~ot files' "cmFmSet$1_hid_$(( ! __FV_FM_HID[$1] ))"
    if (( __fvm_sm )); then __fvm_l+=(end); fi
    __fvm_l+=(${__fvm_ln[@]+"${__fvm_ln[@]}"} item '  Read a~g~ain' '' '' "cmFmRead$1" '')
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_l+=(item '  Dri~v~e...' "Alt+F$(( $1 + 1 ))" '' "cmFmDrive$1" '')
    fi
}
# fv.fm._mi NOW VALUE TEXT CMD — one setting's item, starred when NOW is VALUE
fv.fm._mi() {
    local __fvm_t='  '
    if [ "$1" = "$2" ]; then __fvm_t='* '; fi
    __fvm_l+=(item "$__fvm_t$3" '' '' "$4" '')
}

# fv.fm._mcmd APP CMD — the commands of the menu that are not the key bar's,
# and F1's and F2's; nothing while no panel is the desktop's current window.
# cmFmMenuOff (fv.fm._kmap) is here for nothing: it only closed the menu
fv.fm._mcmd() {
    local __fvm_an __fvm_x
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    case $2 in
        cmFmSet[01]_*) __fvm_x=${2#cmFmSet?_}
            fv.fm._set "${2:7:1}" "${__fvm_x%_*}" "${__fvm_x#*_}" ;;
        cmFmRead[01]) fv.fm._reread "${2: -1}" ;;
        cmFmDrive[01]) fv.fm._drive "${2: -1}" || : ;;
        cmFmSel[01i]) fv.fm._sel "$__fvm_an" "${2: -1}" ;;
        cmFmStat) fv.fm._stats "$__fvm_an" ;;
        cmFmSwap) fv.fm._swap ;;
        cmFmSearch)
            # (the search's own start, as the key makes it)
            local FV_EV_WHAT=evKeyDown FV_EV_KEY=kbCtrlS FV_EV_CHAR=''
            fv.fm._qs "$1" ;;
        cmFmScreen) fv.app.showMainScreen || : ;;
        cmFmHist) fv.fm._hlist ;;
        cmFmBook) fv.fm._books "$__fvm_an" ;;
        cmFmNames[pt]) fv.fm._names "$__fvm_an" "${2: -1}" ;;
        cmFmOther[pt]) fv.fm._names "$(( 1 - __fvm_an ))" "${2: -1}" ;;
        cmFmHelp) fv.fm._keys ;;
        cmFmAbout) fv.fm._about ;;
        cmFmOpt_*) fv.fm._sbox "${2#cmFmOpt_}" ;;
        cmFmUserMenu) fv.msgbox.messageBox $'There is no user menu yet.\nF9 opens the menu.' "$(( FV_MF_INFORMATION | FV_MF_OKBUTTON ))" || : ;;
    esac
}

# fv.fm._about — Help > About
fv.fm._about() {
    fv.msgbox.messageBox 'kfm %s\nA two-panel file manager in bash\nhttps://github.com/Keksov/kbool' \
        "$(( FV_MF_INFORMATION | FV_MF_OKBUTTON ))" -- "$__FV_FM_VER" || :
}

# fv.fm._kmap — a key read while the menu or the key list runs (KM). The menu:
# F9, F10 and Ctrl+C close all of it and do nothing else (a command no menu
# level knows goes up through all of them). The key list: F1, F10 and Ctrl+C
# close it. Ctrl+C is counted in NCC
fv.fm._kmap() {
    local __fvm_c='' __fvm_k=$FV_EV_KEY __fvm_f=kbF1 __fvm_m=cmCancel
    if [ "$__FV_FM_KM" = menu ]; then __fvm_f=kbF9 __fvm_m=cmFmMenuOff; fi
    if [ "$__fvm_k" = "$__fvm_f" ] || [ "$__fvm_k" = kbF10 ] || [ "$__fvm_k" = kbCtrlC ]; then __fvm_c=$__fvm_m; fi
    [[ -n $__fvm_c ]] || return 0
    if [ "$FV_EV_KEY" = kbCtrlC ]; then __FV_FM_NCC=$(( __FV_FM_NCC + 1 )); fi
    fv.drivers.clearEvent
    FV_EV_WHAT=evCommand FV_EV_COMMAND=$__fvm_c FV_EV_INFO='' RESULT=evCommand
}

# fv.fm._klist — __FMFV_keys: the key list's rows, at most 70 cells, ASCII; a
# heading at column 0, a key indented (its names before column 26, split by
# `, `). README "Keys" says the same
fv.fm._klist() {
    __FMFV_keys=('Panels'
        '  Tab                     the other panel'
        '  Up, Down, PgUp, PgDn    move in the list'
        '  Home, End               move in the list (empty command line)'
        '  Left, Right             the other column of the brief list'
        '  Enter                   into a folder; run an executable file'
        '  Ctrl+PgDn, Ctrl+PgUp    into the folder / up one folder'
        '  Backspace               up one folder (empty command line)'
        '  Ctrl+R                  read the folder again'
        '  Ctrl+U                  swap the panels'
        '  Ctrl+D                  the bookmarks: go to one, add this folder'
        '  Alt+.                   show or hide the dot files')
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __FMFV_keys+=('  Alt+F1, Alt+F2          the drives of the left / right panel')
    fi
    __FMFV_keys+=('  Ctrl+S, Alt+letter      quick search; Ctrl+S again: the next match'
        '  Esc                     end the quick search'
        '  Mouse                   click, double click (Enter), wheel'
        ''
        'Marks'
        '  Ins                     mark and move down'
        "  Space                   mark, count a folder's size (empty line)"
        '  +, -                    select / unselect by a mask (empty line)'
        '  *                       invert the marks of the files (empty line)'
        '  Mouse                   a right click marks the row'
        '  Ctrl+L                  count the files, folders and bytes'
        ''
        'Files'
        '  F3, F4                  view / edit the file'
        '  Shift+F4                a new file'
        '  F5                      copy'
        '  F6, Shift+F6            move or rename / rename'
        '  F7                      make a folder'
        '  F8                      delete'
        '  Esc, Ctrl+C             in a progress box: cancel the job'
        ''
        'Command line'
        '  letters                 type into the line'
        '  Enter                   run the line'
        '  Left, Right, Home, End  move in the line'
        '  Ctrl+Left, Ctrl+Right   move by words'
        '  Backspace, Del          delete a character'
        '  Ctrl+Y                  delete the whole line'
        '  Ctrl+C                  empty the line'
        '  Shift+Ins               paste'
        '  Ctrl+X p, Alt+Enter     insert the name'
        '  Ctrl+X t                insert the marked names'
        "  Ctrl+X Ctrl+P           insert the other panel's name"
        "  Ctrl+X Ctrl+T           insert the other panel's marked names"
        '  Alt+P, Alt+N            the previous / next command'
        '  Alt+H                   the command history'
        ''
        'Menu and other'
        '  F1                      this list'
        '  F2                      the user menu (there is none yet)'
        '  F9                      the menu'
        '  Ctrl+O                  the main screen, until any key'
        '  F10, Alt+X              quit'
        ''
        'Good to know'
        '  A copy of a hard-linked file is a separate file.'
        '  Delete is permanent.'
        '  A move to another disk compares names, kinds and sizes, not the'
        '  contents, before the originals are deleted.'
        '  F3 and F4 run the programs set in the menu Options, else'
        '  $PAGER or less, and $VISUAL, $EDITOR or vi.'
        "  The settings and the last folders are kept in"
        '  ~/.config/kfm/settings ($XDG_CONFIG_HOME/kfm/settings, or the'
        '  file KFM_SETTINGS names), the bookmarks in a second file beside'
        '  it, with the same name and .bookmarks after it.')
}

# fv.fm._keys — F1: the key list in a dialog: a TListBox with a scroll bar and
# OK; Esc, Enter, F1, F10, Ctrl+C and OK close it
fv.fm._keys() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_h __fvm_x __fvm_d __fvm_b __fvm_r=${RESULT-}
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 76 ? 76 : __fvm_sw )) __fvm_h=$__fvm_sh
    fv.fm._klist
    fv.fm._kfit "$(( __fvm_w - 6 ))"
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    fv.views._newReserved "$FV_DESKTOP" fmhelp TDialog "$__fvm_x" 0 "$(( __fvm_x + __fvm_w ))" "$__fvm_h" 'Keys' || return 0
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" bar TScrollBar "$(( __fvm_w - 3 ))" 1 "$(( __fvm_w - 2 ))" "$(( __fvm_h - 3 ))" || :
    __fvm_b=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fv.views._newReserved "$__fvm_d" list TListBox 2 1 "$(( __fvm_w - 3 ))" "$(( __fvm_h - 3 ))" 1 "$__fvm_b" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.dialogs.newList "$RESULT" __FMFV_keys || :
    __fvm_x=$(( (__fvm_w - 10) / 2 ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" "$(( __fvm_h - 3 ))" "$(( __fvm_x + 10 ))" "$(( __fvm_h - 1 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    __FV_FM_KM=keys
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __FV_FM_KM=''
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    RESULT=$__fvm_r
}

# ---- the screen (stage 22): small sizes, resize, ASCII ---------------------------------
# kfm works from MINW x MINH (40 x 12) up. Below that, or with a box larger
# than the screen, the COVER lies over the whole application: a text, above
# every box, and no key or press reaches what is under it (fv.fm._covGet: the
# one place). Boxes are laid out for a desktop of the minimum at least, so one
# that comes up under the cover is right when the screen is large enough again.

# fv.fm._scr — the caller's __fvm_sw / __fvm_sh = the desktop's size a box is
# made for: never below the minimum's (MINW, MINH - 2)
fv.fm._scr() {
    __fvm_sw=0 __fvm_sh=0
    if [[ -n ${FV_DESKTOP-} ]]; then
        local -n __fvm_sd=${FV_DESKTOP}_data
        __fvm_sw=${__fvm_sd[SizeX]:-0} __fvm_sh=${__fvm_sd[SizeY]:-0}
    fi
    if (( __fvm_sw < __FV_FM_MINW )); then __fvm_sw=$__FV_FM_MINW; fi
    if (( __fvm_sh < __FV_FM_MINH - 2 )); then __fvm_sh=$(( __FV_FM_MINH - 2 )); fi
}

# fv.fm._input TITLE LABEL VAR — FV's input box, 60 wide, narrower where the
# screen is (msgbox's own is 60 at any size)
fv.fm._input() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 60 ? 60 : __fvm_sw ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - 8) / 2 ))
    fv.msgbox.inputBoxRect "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 8 ))" "$1" "$2" "$3" 255
}

# fv.fm._ell — ELL / DOTS by the screen's mode (fv.video.initVideo's), so that
# no character of kfm's own is beyond ASCII in ASCII mode
fv.fm._ell() {
    if (( FV_VIDEO_ASCII )); then __FV_FM_ELL='~' __FV_FM_DOTS=...; else __FV_FM_ELL='…' __FV_FM_DOTS='…'; fi
}

# fv.fm._resized — after the application took a resize: the panels laid out
# anew (not below the minimum: they stay as they were, hidden), every box
# centred, an open menu to be closed, the cover raised or dropped
fv.fm._resized() {
    [[ -n $__FV_FM_APP && -n ${__FV_VW_LIVE[$__FV_FM_APP]-} && -n ${FV_DESKTOP-} ]] || return 0
    local -n __fvm_ad=${__FV_FM_APP}_data
    local __fvm_w=${__fvm_ad[SizeX]:-0} __fvm_h=${__fvm_ad[SizeY]:-0} __fvm_r=${RESULT-}
    fv.fm._ell
    if (( __fvm_w >= __FV_FM_MINW && __fvm_h >= __FV_FM_MINH )); then fv.fm._layout "$__fvm_w" "$__fvm_h"; fi
    fv.fm._recentre
    if [[ $__FV_FM_KM == menu ]]; then __FV_FM_MOFF=1; fi
    fv.fm._cover
    RESULT=$__fvm_r
}

# fv.fm._layout W H — every view of the screen set for W x H (fv.fm._panels'
# places, not GrowMode's sums: a way there and back gives the same screen),
# the focused entries kept in sight, the command line's cursor too
fv.fm._layout() {
    local __fvm_w=$1 __fvm_dh=$(( $2 > 2 ? $2 - 2 : 0 )) __fvm_i __fvm_ax __fvm_bx __fvm_iw __fvm_lb
    fv.views.changeBounds "$FV_DESKTOP" 0 0 "$__fvm_w" "$__fvm_dh" || :
    for __fvm_i in 0 1; do
        [[ -n ${__FV_FM_W[__fvm_i]-} && -n ${__FV_VW_LIVE[${__FV_FM_W[__fvm_i]}]-} ]] || continue
        __fvm_ax=$(( __fvm_i * (__fvm_w / 2) )) __fvm_bx=$(( __fvm_w / 2 + __fvm_i * (__fvm_w - __fvm_w / 2) ))
        __fvm_iw=$(( __fvm_bx - __fvm_ax - 1 )) __fvm_lb=$(( __fvm_dh - 3 ))
        if (( __fvm_iw < 1 )); then __fvm_iw=1; fi
        if (( __fvm_lb < 3 )); then __fvm_lb=3; fi
        fv.views.changeBounds "${__FV_FM_W[__fvm_i]}" "$__fvm_ax" 0 "$__fvm_bx" "$__fvm_dh" || :
        fv.views.changeBounds "${__FV_FM_P[__fvm_i]}" 1 2 "$__fvm_iw" "$__fvm_lb" || :
        fv.views.changeBounds "${__FV_FM_H[__fvm_i]}" 1 1 "$__fvm_iw" 2 || :
        fv.views.changeBounds "${__FV_FM_S[__fvm_i]}" 1 "$__fvm_lb" "$__fvm_iw" "$(( __fvm_lb + 2 ))" || :
        fv.fm._pull "$__fvm_i"
        fv.fm._push "$__fvm_i"
    done
    if [[ -n ${FV_STATUSLINE-} && -n ${__FV_VW_LIVE[$FV_STATUSLINE]-} ]]; then
        fv.views.changeBounds "$FV_STATUSLINE" 0 "$(( $2 - 1 ))" "$__fvm_w" "$2" || :
    fi
    if [[ -n $__FV_FM_PRM && -n $__FV_FM_CMD && -n ${__FV_VW_LIVE[$__FV_FM_CMD]-} ]]; then
        fv.views.changeBounds "$__FV_FM_PRM" 0 "$__fvm_dh" "$__FV_FM_PW" "$(( __fvm_dh + 1 ))" || :
        fv.views.changeBounds "$__FV_FM_CMD" "$__FV_FM_PW" "$__fvm_dh" "$__fvm_w" "$(( __fvm_dh + 1 ))" || :
        # (made anew; the panel's number stays, for a dialog that is open)
        __FV_FM_PK=${__FV_FM_PK%%'|'*}
        fv.fm._clShow
        fv.fm._clFit
    fi
    fv.views.redraw "$__FV_FM_APP" || :
}

# fv.fm._clFit — the command line scrolled so that its cursor shows (TInputLine
# does so after a key only): from the start when all of it fits
fv.fm._clFit() {
    local -n __fvm_cd=${__FV_FM_CMD}_data __fvm_cw=${__FV_FM_CMD}_cw
    local __fvm_w=$(( ${__fvm_cd[SizeX]:-0} - 2 )) __fvm_i __fvm_n=0 __fvm_f=${__fvm_cd[FirstPos]:-0} __fvm_p=${__fvm_cd[CurPos]:-0}
    for __fvm_i in "${!__fvm_cw[@]}"; do __fvm_n=$(( __fvm_n + __fvm_cw[__fvm_i] )); done
    if (( __fvm_n < __fvm_w || __fvm_f > __fvm_p )); then __fvm_f=0; fi
    __fvm_n=0
    for (( __fvm_i = __fvm_f; __fvm_i < __fvm_p; __fvm_i++ )); do __fvm_n=$(( __fvm_n + ${__fvm_cw[__fvm_i]:-1} )); done
    while (( __fvm_n > __fvm_w && __fvm_f < __fvm_p )); do __fvm_n=$(( __fvm_n - ${__fvm_cw[__fvm_f]:-1} )) __fvm_f=$(( __fvm_f + 1 )); done
    __fvm_cd[FirstPos]=$__fvm_f
    fv.fm._clCur "$__FV_FM_CMD"
    fv.views.drawView "$__FV_FM_CMD" || :
}

# fv.fm._recentre — every box of the desktop (modal: the dialogs, message
# boxes, lists — nested ones too) to its middle, its size and contents kept
fv.fm._recentre() {
    local -n __fvm_dd=${FV_DESKTOP}_data __fvm_dl=${FV_DESKTOP}_views
    local __fvm_v __fvm_x __fvm_y
    local -a __fvm_k=()
    __fvm_k=(${__fvm_dl[@]+"${__fvm_dl[@]}"})
    for __fvm_v in ${__fvm_k[@]+"${__fvm_k[@]}"}; do
        [[ -n ${__FV_VW_LIVE[$__fvm_v]-} ]] || continue
        local -n __fvm_vd=${__fvm_v}_data
        if (( ! (${__fvm_vd[State]:-0} & FV_SF_MODAL) )); then continue; fi
        __fvm_x=$(( (${__fvm_dd[SizeX]:-0} - ${__fvm_vd[SizeX]:-0}) / 2 )) __fvm_y=$(( (${__fvm_dd[SizeY]:-0} - ${__fvm_vd[SizeY]:-0}) / 2 ))
        if (( __fvm_x < 0 )); then __fvm_x=0; fi
        if (( __fvm_y < 0 )); then __fvm_y=0; fi
        fv.views.changeBounds "$__fvm_v" "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_vd[SizeX] ))" "$(( __fvm_y + __fvm_vd[SizeY] ))" || :
    done
}

# fv.fm._cover — the cover raised, its text renewed, or dropped: up while the
# screen is smaller than the minimum or than a box that is open
fv.fm._cover() {
    [[ -n $__FV_FM_APP && -n ${__FV_VW_LIVE[$__FV_FM_APP]-} && -n ${FV_DESKTOP-} ]] || return 0
    local -n __fvm_ad=${__FV_FM_APP}_data __fvm_dl=${FV_DESKTOP}_views
    local __fvm_w=${__fvm_ad[SizeX]:-0} __fvm_h=${__fvm_ad[SizeY]:-0} __fvm_nw=$__FV_FM_MINW __fvm_nh=$__FV_FM_MINH __fvm_v __fvm_t='' __fvm_r=${RESULT-}
    local __fvm_c=__fvfmapp__fvfmcover __fvm_a='The window is too small' __fvm_b __fvm_e=''
    if (( __FV_FM_MINW || __FV_FM_MINH )); then
        for __fvm_v in ${__fvm_dl[@]+"${__fvm_dl[@]}"}; do
            local -n __fvm_vd=${__fvm_v}_data
            if (( ! (${__fvm_vd[State]:-0} & FV_SF_MODAL) )); then continue; fi
            if (( ${__fvm_vd[SizeX]:-0} > __fvm_nw )); then __fvm_nw=${__fvm_vd[SizeX]}; fi
            if (( ${__fvm_vd[SizeY]:-0} + 2 > __fvm_nh )); then __fvm_nh=$(( __fvm_vd[SizeY] + 2 )); fi
        done
    fi
    __fvm_b="${__fvm_w}x$__fvm_h, needs ${__fvm_nw}x$__fvm_nh"
    # (a box that may be closed under the cover: fv.fm._covGet)
    if ! fv.fm._jrunning && fv.fm._modal; then __fvm_e='Esc closes the box'; fi
    if (( __fvm_w < __fvm_nw || __fvm_h < __fvm_nh )) && (( __FV_FM_MINW || __FV_FM_MINH )); then
        if [[ $__FV_FM_CVK == "$__fvm_b$__fvm_e" && -n ${__FV_VW_LIVE[$__fvm_c]-} ]]; then RESULT=$__fvm_r; return 0; fi
        __FV_FM_CVK=$__fvm_b$__fvm_e __FV_FM_COVER=1
        if [[ -n ${__FV_VW_LIVE[$__fvm_c]-} ]]; then fv.views.delete "$__FV_FM_APP" "$__fvm_c" || :; "$__fvm_c.delete" || :; fi
        for (( __fvm_v = (__fvm_h - 2) / 2; __fvm_v > 0; __fvm_v-- )); do __fvm_t+=$'\n'; done
        # (^C: a centred line)
        # (TStaticText wraps a line as wide as the box: one cell less)
        __fvm_v=$(( __fvm_w > 1 ? __fvm_w - 1 : 1 ))
        __fvm_t+=$'\x03'${__fvm_a:0:__fvm_v}$'\n\x03'${__fvm_b:0:__fvm_v}
        if [[ -n $__fvm_e ]]; then __fvm_t+=$'\n\x03'${__fvm_e:0:__fvm_v}; fi
        if fv.views._newReserved "$__FV_FM_APP" fmcover TStaticText 0 0 "$__fvm_w" "$__fvm_h" "$__fvm_t"; then
            fv.views.insert "$__FV_FM_APP" "$__fvm_c" || :
        fi
    elif (( __FV_FM_COVER )); then
        __FV_FM_COVER=0 __FV_FM_CVK=''
        if [[ -n ${__FV_VW_LIVE[$__fvm_c]-} ]]; then fv.views.delete "$__FV_FM_APP" "$__fvm_c" || :; "$__fvm_c.delete" || :; fi
        fv.views.redraw "$__FV_FM_APP" || :
    fi
    fv.views.resetCursor "$__FV_FM_APP" || :
    RESULT=$__fvm_r
}

# fv.fm._covGet [TIMEOUT] — TFmApp.GetEvent while the cover is up: a box that
# went may let it drop; keys, presses and pastes read are dropped. With no job
# running, Esc and Ctrl+C (fv.fm._appGetEvent makes it an Esc) reach an open box
# — else a box larger than the window could only be left by a larger window; the
# cover says so — and with no box F10 and Ctrl+C quit, as F10 does
fv.fm._covGet() {
    # (asked before the read: its poll may end a scan or a batch, and a key it
    # brings would cancel the job at that very moment)
    local __fvm_q='' __fvm_jr=0
    if fv.fm._jrunning; then __fvm_jr=1; fi
    fv.fm._cover
    fv.fm._appRead "$@" || return
    if (( ! __FV_FM_COVER )); then return 0; fi
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        if [ "$FV_EV_KEY" = kbF10 ] || [ "$FV_EV_KEY" = kbCtrlC ]; then __fvm_q=1; fi
    elif ! [[ $FV_EV_WHAT == evMouse* || ( $FV_EV_WHAT == evCommand && $FV_EV_COMMAND == cmPasteText ) ]]; then return 0; fi
    if (( __fvm_jr )) || fv.fm._jrunning; then __fvm_q=''
    elif fv.fm._modal; then
        if [ "$FV_EV_WHAT" = evKeyDown ] && [[ $FV_EV_KEY == kbEsc || $FV_EV_KEY == kbCtrlC ]]; then return 0; fi
        __fvm_q=''
    fi
    fv.drivers.clearEvent
    RESULT=evNothing
    if [[ -n $__fvm_q ]]; then FV_EV_WHAT=evCommand FV_EV_COMMAND=cmQuit RESULT=evCommand; fi
    return 0
}

# fv.fm._kfit W — the key list's rows for a list W cells wide: a longer row
# loses the blanks between the key and what it does, then goes on in the next
# rows (words kept whole)
fv.fm._kfit() {
    local __fvm_m=$1 __fvm_s __fvm_i __fvm_k __fvm_p
    local -a __fvm_o=()
    if (( __fvm_m < 20 )); then __fvm_m=20; fi
    for __fvm_s in "${__FMFV_keys[@]}"; do
        if (( ${#__fvm_s} <= __fvm_m )); then __fvm_o+=("$__fvm_s"); continue; fi
        __fvm_i=''
        if [[ $__fvm_s == '  '* ]]; then
            __fvm_i='  '
            __fvm_k=${__fvm_s:2}
            if [[ $__fvm_k == *'  '* ]]; then
                __fvm_p=${__fvm_k#*  }
                while [[ $__fvm_p == ' '* ]]; do __fvm_p=${__fvm_p# }; done
                __fvm_s="  ${__fvm_k%%  *}: $__fvm_p"
            fi
        fi
        while (( ${#__fvm_s} > __fvm_m )); do
            __fvm_p=${__fvm_s:0:__fvm_m+1}
            __fvm_p=${__fvm_p% *}
            if [[ -z ${__fvm_p// /} ]]; then __fvm_p=${__fvm_s:0:__fvm_m}; fi
            __fvm_o+=("$__fvm_p")
            __fvm_s=${__fvm_s:${#__fvm_p}}
            while [[ $__fvm_s == ' '* ]]; do __fvm_s=${__fvm_s# }; done
            __fvm_s=$__fvm_i${__fvm_i:+  }$__fvm_s
        done
        __fvm_o+=("$__fvm_s")
    done
    __FMFV_keys=("${__fvm_o[@]}")
}

# ---- the settings (stage 21) -------------------------------------------------------------
# Kept for the user: per panel the list, order, reverse, folders first and dot
# files, the two folders and the active side; no mark or command (a command may
# hold a password). The file is data: never sourced, only known keys with known
# values count. A changed setting goes through fv.fm._set / _swap, which write
# the whole file; the folders and the side are written with it and at the
# session's end (fv.fm._cfgEnd), not on each change of folder. In a value
# (a folder's name, a program) `%`, LF and CR are %25, %0A and %0D, every
# other byte itself.
# The settings box's values (PLAN §8.7): fv.fm._cfgSet changes one and marks it
# pending, one fv.fm._cfgSave follows. They, and the lines this kfm does not
# know, are read again right before each write (another kfm's stay); a pending
# one is not, until a write has taken it. Root leaves the programs.* of a file
# that is not root's as they are: whoever writes them chooses what runs.

# The settings table, one row a setting, read at each use:
# KEY|TYPE|DEFAULT|VALUES|VARIABLE|GROUP|LABEL|SHORT. TYPE text, bool or list;
# VALUES `VALUE[=TEXT];…` (a text row: none). A row without a GROUP is a
# panel's: the file has `left.KEY` and `right.KEY`, VARIABLE is an array (panel
# 0, 1), no box. A row with one is one key and a scalar; LABEL, and SHORT for a
# narrow screen, are its box's. `folder` and `active` are not rows
declare -ga __FV_FM_CFGT=(
    'list|list|full|full;brief|__FV_FM_MODE'
    'sort|list|name|name;ext;size;mtime;unsorted|__FV_FM_SORT'
    'reverse|bool|0|0;1|__FV_FM_REV'
    'foldersfirst|bool|1|0;1|__FV_FM_DF'
    'dotfiles|bool|1|0;1|__FV_FM_HID'
    'programs.viewer|text|||__FV_FM_PGV|programs|~V~iewer (F3), empty: $PAGER or less|~V~iewer; empty: $PAGER or less'
    'programs.editor|text|||__FV_FM_PGE|programs|~E~ditor (F4), empty: $VISUAL, $EDITOR or vi|~E~ditor; empty: $VISUAL, $EDITOR, vi'
)

# The groups of settings, each with its box, in the menu's order, one row each,
# read at each use: NAME|MENU|TITLE. NAME is the GROUP of the settings' rows and
# part of the menu's command (cmFmOpt_NAME), MENU the item of `Options` with its
# hot letter, TITLE the box's
declare -ga __FV_FM_CFGG=(
    'programs|~V~iewer and editor...|Viewer and editor'
)

# fv.fm._cfgRow ROW — the caller's __fvm_rf = the row's fields (split with no
# glob and no `read`: a row's texts are ASCII)
fv.fm._cfgRow() {
    local -
    local IFS='|'
    set -f
    __fvm_rf=($1)
}

# fv.fm._cfgInit — every setting at its default; no unknown line, nothing pending
fv.fm._cfgInit() {
    local __fvm_r __fvm_v
    local -a __fvm_rf=()
    __FV_FM_CFGU=() __FV_FM_CFGF=() __FV_FM_CFGP=() __FV_FM_CFGW=''
    for __fvm_r in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_r"
        __fvm_v=${__fvm_rf[4]}
        if [[ -n ${__fvm_rf[5]-} ]]; then printf -v "$__fvm_v" '%s' "${__fvm_rf[2]}"
        else
            printf -v "${__fvm_v}[0]" '%s' "${__fvm_rf[2]}"
            printf -v "${__fvm_v}[1]" '%s' "${__fvm_rf[2]}"
        fi
    done
}

# fv.fm._cfgOk TYPE VALUES VALUE — rc 0: a value the setting takes (text: any),
# letter for letter (`[`: a caller's nocasematch does not count)
fv.fm._cfgOk() {
    local __fvm_s=$2 __fvm_v
    if [ "$1" = text ]; then return 0; fi
    while [[ -n $__fvm_s ]]; do
        __fvm_v=${__fvm_s%%;*}
        if [ "$3" = "${__fvm_v%%=*}" ]; then return 0; fi
        if [ "$__fvm_v" = "$__fvm_s" ]; then break; fi
        __fvm_s=${__fvm_s#*;}
    done
    return 1
}

# fv.fm._cfgOwn FILE — rc 0: the user's own (a test's seam)
fv.fm._cfgOwn() { [[ -O $1 ]]; }
# fv.fm._cfgForeign — rc 0: root, and the settings file is there and not root's
# (one that is not there yet: root makes it)
fv.fm._cfgForeign() {
    (( ${__FV_FM_UID:-$EUID} == 0 )) && [[ -e $__FV_FM_CFG ]] && ! fv.fm._cfgOwn "$__FV_FM_CFG"
}

# fv.fm._cfgSet KEY VALUE — a setting of a group (the box's, not a panel's)
# changed and pending; nothing written. rc 2: no such key, a value it does not
# take, or one whose line the file cannot hold (16384 bytes)
fv.fm._cfgSet() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_r REPLY
    local -a __fvm_rf=()
    for __fvm_r in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_r"
        if [[ -z ${__fvm_rf[5]-} ]] || ! [ "${__fvm_rf[0]}" = "$1" ]; then continue; fi
        fv.fm._cfgOk "${__fvm_rf[1]}" "${__fvm_rf[3]}" "$2" || return 2
        fv.fm._cfgEnc "$2"
        if (( ${#1} + 1 + ${#REPLY} > 16384 )); then return 2; fi
        printf -v "${__fvm_rf[4]}" '%s' "$2"
        __FV_FM_CFGP[$1]=1
        return 0
    done
    return 2
}

# fv.fm._cfgPath HEADLESS — CFG / CFGRO for a session. KFM_SETTINGS names the
# file, set empty it turns the settings off. Unset: off headless (no test or
# script touches the user's own file), else $XDG_CONFIG_HOME/kfm/settings (an
# absolute one), else $HOME/.config/kfm/settings; no usable HOME: off. As root
# with another user's HOME (sudo) that default file is read only, so that it
# never becomes root's
fv.fm._cfgPath() {
    local __fvm_f='' __fvm_h __fvm_b='\'
    __FV_FM_CFG='' __FV_FM_CFGRO='' __FV_FM_CFGE=''
    if [[ -n ${KFM_SETTINGS+x} ]]; then
        __fvm_f=$KFM_SETTINGS
        # (its folder is told by the last `/`)
        if [[ ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ( $__fvm_f == ?:* || $__fvm_f == "$__fvm_b"* ) ]]; then __fvm_f=${__fvm_f//"$__fvm_b"/'/'}; fi
        if [[ -n $__fvm_f && $__fvm_f != /* && $__fvm_f != ?:* ]]; then __fvm_f=$PWD/$__fvm_f; fi
    elif (( $1 )); then return 0
    else
        if [[ ${XDG_CONFIG_HOME-} == /* || ${XDG_CONFIG_HOME-} == ?:[/\\]* ]]; then __fvm_f=$XDG_CONFIG_HOME/kfm/settings
        elif [[ ( ${HOME-} == /* || ${HOME-} == ?:[/\\]* ) && -d ${HOME-} ]]; then __fvm_f=${HOME%/}/.config/kfm/settings
        fi
        if (( ${__FV_FM_UID:-$EUID} == 0 )); then
            __fvm_h=~root
            if ! [[ ${HOME-} -ef $__fvm_h ]]; then __FV_FM_CFGRO=1; fi
        fi
    fi
    __FV_FM_CFG=$__fvm_f
}

# fv.fm._cfgRead [end | again] — what the file says (only a regular file this
# user may read; its first 256 lines; mapfile, so no byte of it can join two
# lines). At the start: every valid line. `end` (the session's end): the
# panels' settings, folders (KF) and side (KA) the same way; the rest, and all
# `again` reads: the values of the groups' keys and the unknown lines, only
# from a whole file. One of kfm's (its first line, CFGH, or a part of that
# alone) without the `active=` line, the last one kfm writes, is cut: written in
# place, another kfm's write may be half done. A file with another first line is
# the user's own and counts. A pending value is never taken; a key that is not
# there keeps its value
fv.fm._cfgRead() {
    local __fvm_m=${1-}
    if [ "$__fvm_m" != again ]; then __FV_FM_KF=('' '') __FV_FM_KA=''; fi
    [[ -n $__FV_FM_CFG && -f $__FV_FM_CFG && -r $__FV_FM_CFG ]] || return 0
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_l __fvm_r __fvm_k __fvm_v __fvm_n __fvm_z=0 __fvm_o=0 REPLY
    local -a __fvm_t=() __fvm_rf=() __fvm_u=()
    # (the table by key: a panel's rows, the groups'; then what the file gives)
    local -A __fvm_pr=() __fvm_gr=() __fvm_gv=() __fvm_gl=()
    for __fvm_r in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_r"
        if [[ -z ${__fvm_rf[5]-} ]]; then __fvm_pr[${__fvm_rf[0]}]=$__fvm_r
        else __fvm_gr[${__fvm_rf[0]}]=$__fvm_r; fi
    done
    { mapfile -t -n 256 __fvm_t < "$__FV_FM_CFG"; } 2>/dev/null || return 0
    if fv.fm._cfgForeign; then __fvm_o=1; fi
    for __fvm_r in ${__fvm_t[@]+"${__fvm_t[@]}"}; do
        __fvm_l=${__fvm_r%$'\r'}
        # (no line of kfm's is longer: a path's bytes, three for one at most)
        if (( ${#__fvm_l} > 16384 )) || [[ $__fvm_l != *=* ]]; then continue; fi
        __fvm_k=${__fvm_l%%=*} __fvm_v=${__fvm_l#*=}
        # (the charset first, also before a key indexes an array: `@`, nothing.
        # A comment, kfm's header too, has no key: not kept)
        if [[ $__fvm_k != [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]* \
            || $__fvm_k == *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-]* ]]; then continue; fi
        if [ "$__fvm_k" = active ]; then
            if [ "$__fvm_v" = left ] || [ "$__fvm_v" = right ]; then
                __fvm_z=1
                if [ "$__fvm_m" != again ]; then __FV_FM_KA=$__fvm_v; fi
            fi
            continue
        fi
        if [[ -n ${__fvm_gr[$__fvm_k]+x} ]]; then
            __fvm_gl[$__fvm_k]=$__fvm_r
            fv.fm._cfgRow "${__fvm_gr[$__fvm_k]}"
            fv.fm._cfgDec "$__fvm_v"
            if fv.fm._cfgOk "${__fvm_rf[1]}" "${__fvm_rf[3]}" "$REPLY"; then __fvm_gv[$__fvm_k]=$REPLY; fi
            continue
        fi
        if [ "${__fvm_k%%.*}" = left ]; then __fvm_n=0
        elif [ "${__fvm_k%%.*}" = right ]; then __fvm_n=1
        else __fvm_u+=("$__fvm_l"); continue; fi
        if [ "${__fvm_k#*.}" = folder ]; then
            if [ "$__fvm_m" != again ]; then fv.fm._cfgDec "$__fvm_v"; __FV_FM_KF[__fvm_n]=$REPLY; fi
            continue
        fi
        __fvm_k=${__fvm_k#*.}
        if [[ -z $__fvm_k || -z ${__fvm_pr[$__fvm_k]+x} ]]; then __fvm_u+=("$__fvm_l"); continue; fi
        if [ "$__fvm_m" = again ]; then continue; fi
        fv.fm._cfgRow "${__fvm_pr[$__fvm_k]}"
        if fv.fm._cfgOk "${__fvm_rf[1]}" "${__fvm_rf[3]}" "$__fvm_v"; then printf -v "${__fvm_rf[4]}[$__fvm_n]" '%s' "$__fvm_v"; fi
    done
    if [[ -n $__fvm_m ]] && (( ! __fvm_z )); then
        __fvm_l=${__fvm_t[0]-}
        if [ "$__fvm_l" = "$__FV_FM_CFGH" ] || (( ${#__fvm_t[@]} < 2 )) && [[ $__FV_FM_CFGH == "$__fvm_l"* ]]; then return 0; fi
    fi
    __FV_FM_CFGU=() __FV_FM_CFGF=()
    for __fvm_r in ${__fvm_u[@]+"${__fvm_u[@]}"}; do __FV_FM_CFGU+=("$__fvm_r"); done
    for __fvm_k in "${!__fvm_gr[@]}"; do
        if (( __fvm_o )) && [[ $__fvm_k == programs.* ]]; then
            if [[ -n ${__fvm_gl[$__fvm_k]+x} ]]; then __FV_FM_CFGF[$__fvm_k]=${__fvm_gl[$__fvm_k]}; fi
            continue
        fi
        if [[ -z ${__fvm_gv[$__fvm_k]+x} || -n ${__FV_FM_CFGP[$__fvm_k]+x} ]]; then continue; fi
        fv.fm._cfgRow "${__fvm_gr[$__fvm_k]}"
        printf -v "${__fvm_rf[4]}" '%s' "${__fvm_gv[$__fvm_k]}"
    done
}

# fv.fm._cfgOpen — the caller's __fvm_d[N] = the kept folder of panel N, its
# side into __fvm_s (1: the right one). A folder that is gone or cannot be
# listed: its nearest parent that can; only a root left of it, or nothing kept
# (a path that is not absolute): __fvm_d[N] stays. No message
fv.fm._cfgOpen() {
    local __fvm_n __fvm_f REPLY
    if [ "$__FV_FM_KA" = right ]; then __fvm_s=1; fi
    for __fvm_n in 0 1; do
        __fvm_f=${__FV_FM_KF[__fvm_n]}
        fv.fm._isAbs "$__fvm_f" || continue
        fv.fm._abs "$__fvm_f"
        __fvm_f=$REPLY
        while ! [[ -d $__fvm_f && -r $__fvm_f && -x $__fvm_f ]]; do
            __fvm_f=${__fvm_f%/*}
            fv.fm._abs "${__fvm_f:-/}"
            __fvm_f=$REPLY
            if tpath.isRoot "$__fvm_f"; then __fvm_f=''; break; fi
        done
        if [[ -n $__fvm_f ]]; then __fvm_d[__fvm_n]=$__fvm_f; fi
    done
}

# fv.fm._cfgEnc PATH — REPLY = PATH as a line of the file holds it
fv.fm._cfgEnc() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_l=$'\n' __fvm_c=$'\r'
    REPLY=${1//'%'/'%25'}
    REPLY=${REPLY//"$__fvm_l"/'%0A'} REPLY=${REPLY//"$__fvm_c"/'%0D'}
}

# fv.fm._cfgDec TEXT — REPLY = TEXT of a line of the file as it was
fv.fm._cfgDec() {
    # (%25 last: `%250A` is a `%0A` of the name's own)
    local __fvm_l=$'\n' __fvm_c=$'\r'
    REPLY=${1//'%0A'/"$__fvm_l"}
    REPLY=${REPLY//'%0D'/"$__fvm_c"} REPLY=${REPLY//'%25'/'%'}
}

# fv.fm._side — the caller's __fvm_w = the active panel's side; none (no
# panel is current): the kept one
fv.fm._side() {
    local __fvm_an
    fv.fm._act
    __fvm_w=${__FV_FM_KA:-left}
    if [ "$__fvm_an" = 0 ]; then __fvm_w=left; elif [ "$__fvm_an" = 1 ]; then __fvm_w=right; fi
}

# fv.fm._cfgSave [quiet] — the file written from memory: the groups' keys (read
# again first), the panels' settings, folders and the active side, the unknown
# lines, `active=` last; 256 lines at most. In place (a symlink of the user's
# stays a link), its folder made (700) when missing: the one fork. rc 0
# written; 1 it failed (CFGW says why; told once a session, not with quiet; the
# settings still hold in it); 2 not written in this session: off, read only, or
# a program set here that root does not put into another's file (the rest is
# written). A write that worked ends the pending of what it took
fv.fm._cfgSave() {
    [[ -n $__FV_FM_CFG && -z $__FV_FM_CFGRO ]] || return 2
    local __fvm_f=$__FV_FM_CFG __fvm_d __fvm_w='' __fvm_n __fvm_k __fvm_v __fvm_t='' __fvm_lt='' __fvm_rt='' __fvm_o=0 __fvm_c=0 REPLY
    local -a __fvm_rf=()
    local -
    set +o noclobber
    __fvm_d=${__fvm_f%/*}
    fv.fm._cfgRead again
    if fv.fm._cfgForeign; then __fvm_o=1; fi
    for __fvm_k in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_k"
        __fvm_k=${__fvm_rf[0]} __fvm_n=${__fvm_rf[4]}
        if [[ -z ${__fvm_rf[5]-} ]]; then
            __fvm_v="${__fvm_n}[0]"
            __fvm_lt+="left.$__fvm_k=${!__fvm_v}"$'\n'
            __fvm_v="${__fvm_n}[1]"
            __fvm_rt+="right.$__fvm_k=${!__fvm_v}"$'\n'
            __fvm_c=$(( __fvm_c + 2 ))
        elif (( __fvm_o )) && [[ $__fvm_k == programs.* ]]; then
            if [[ -n ${__FV_FM_CFGF[$__fvm_k]+x} ]]; then __fvm_t+=${__FV_FM_CFGF[$__fvm_k]}$'\n' __fvm_c=$(( __fvm_c + 1 )); fi
        else
            fv.fm._cfgEnc "${!__fvm_n-}"
            __fvm_t+="$__fvm_k=$REPLY"$'\n' __fvm_c=$(( __fvm_c + 1 ))
        fi
    done
    fv.fm._cfgEnc "${__FV_FM_D[0]-}"
    __fvm_t+=$__fvm_lt"left.folder=$REPLY"$'\n'
    fv.fm._cfgEnc "${__FV_FM_D[1]-}"
    __fvm_t+=$__fvm_rt"right.folder=$REPLY"$'\n'
    # (the header, the two folders and `active=` are four more lines)
    __fvm_c=$(( 256 - 4 - __fvm_c ))
    for __fvm_v in ${__FV_FM_CFGU[@]+"${__FV_FM_CFGU[@]}"}; do
        if (( __fvm_c <= 0 )); then break; fi
        __fvm_t+=$__fvm_v$'\n' __fvm_c=$(( __fvm_c - 1 ))
    done
    fv.fm._side
    __fvm_t+="active=$__fvm_w"$'\n'
    __fvm_w=''
    if [[ -e $__fvm_f && ! -f $__fvm_f ]]; then __fvm_w='it is not a regular file'
    # (what it holds is not known: a write would drop it)
    elif [[ -e $__fvm_f && ! -r $__fvm_f ]]; then __fvm_w='it cannot be read'
    elif [[ -n $__fvm_d && ! -d $__fvm_d ]] && ! ( umask 077; exec mkdir -p -- "$__fvm_d" ) >/dev/null 2>&1; then __fvm_w='its folder cannot be made'
    elif ! { printf '%s\n%s' "$__FV_FM_CFGH" "$__fvm_t" > "$__fvm_f"; } 2>/dev/null; then __fvm_w='it cannot be written'
    fi
    __FV_FM_CFGW=$__fvm_w
    if [[ -z $__fvm_w ]]; then
        __fvm_c=0
        for __fvm_k in ${__FV_FM_CFGP[@]+"${!__FV_FM_CFGP[@]}"}; do
            if (( __fvm_o )) && [[ $__fvm_k == programs.* ]]; then __fvm_c=2
            else unset '__FV_FM_CFGP[$__fvm_k]'; fi
        done
        return "$__fvm_c"
    fi
    if [[ -n $__FV_FM_CFGE || ${1-} == quiet ]]; then return 1; fi
    __FV_FM_CFGE=1
    fv.fm._nm "$__fvm_f" 200
    fv.fm._msg 'The settings are not saved: %s: %s' "$__fvm_w" "$REPLY"
    return 1
}

# fv.fm._cfgEnd — the session's end: the file written when a value is pending or
# it does not hold these folders and this side. It is read first, so that what
# another kfm wrote meanwhile stays
fv.fm._cfgEnd() {
    [[ -n $__FV_FM_CFG && -z $__FV_FM_CFGRO ]] || return 0
    local __fvm_w __fvm_k __fvm_p='' __fvm_o=0
    fv.fm._cfgRead end
    fv.fm._side
    if fv.fm._cfgForeign; then __fvm_o=1; fi
    for __fvm_k in ${__FV_FM_CFGP[@]+"${!__FV_FM_CFGP[@]}"}; do
        if (( ! __fvm_o )) || [[ $__fvm_k != programs.* ]]; then __fvm_p=1; fi
    done
    if [[ -z $__fvm_p ]] && [ "${__FV_FM_KF[0]}" = "${__FV_FM_D[0]}" ] && [ "${__FV_FM_KF[1]}" = "${__FV_FM_D[1]}" ] && [ "$__FV_FM_KA" = "$__fvm_w" ]; then return 0; fi
    fv.fm._cfgSave quiet || :
}

# ---- bookmarks (stage B4, plan docs/dev/fm/bookmarks/PLAN.md §4) ------------------------
# fv.fm._place N — REPLY = panel N's place as text: its folder's path. This and
# fv.fm._goPlace are all that a list of places (bookmarks, a history) knows of a
# panel; a plugin's place will be `NAME:DATA`
fv.fm._place() { REPLY=${__FV_FM_D[$1]}; }

# fv.fm._goPlace N TEXT — panel N goes to a place. An absolute path only (on
# the Windows runtimes `\` counts as `/`), any other text is a message; where
# the panel is already nothing happens. rc 1: the panel stays as it was
fv.fm._goPlace() {
    local __fvm_p=$2 REPLY
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_p=${__fvm_p//\\//}; fi
    if ! fv.fm._isAbs "$__fvm_p"; then fv.fm._msg 'Cannot go to %s: this is not the full path of a folder' "$2"; return 1; fi
    fv.fm._abs "$__fvm_p"
    if [ "$REPLY" = "${__FV_FM_D[$1]}" ] && [[ -d $REPLY ]]; then return 0; fi
    fv.fm._go "$1" "$REPLY"
}

# fv.fm._isAbs PATH — rc 0: an absolute path (Windows runtimes: `C:/...` too)
fv.fm._isAbs() {
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    [[ $1 == /* || ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $1 == ["$__fvm_l"]:/* ]]
}

# fv.fm.bookmarkFile [NAME] — RESULT = the file of kfm's bookmarks, beside the
# settings: `SETTINGS.bookmarks`; of the list NAME (a plugin's own):
# `SETTINGS.bookmarks.NAME`. '' (a list for this session only) while no session
# runs, with the settings off, and when they are no regular file (/dev/null).
# rc 2: NAME is not a small letter and small letters or digits after it
fv.fm.bookmarkFile() {
    local __fvm_l=abcdefghijklmnopqrstuvwxyz
    RESULT=''
    # (`${1,,}`: under nocasematch the letters match capitals too)
    if (( $# > 1 )) || { (( $# )) && { [[ $1 != ["$__fvm_l"]?* || $1 == *[!"$__fvm_l"0123456789]* ]] || ! [ "${1,,}" = "$1" ]; }; }; then
        kk.debug "Error: fv.fm.bookmarkFile: [NAME], NAME = [a-z][a-z0-9]+"
        return 2
    fi
    if [[ -z $__FV_FM_CFG || -e $__FV_FM_CFG && ! -f $__FV_FM_CFG ]]; then return 0; fi
    RESULT=$__FV_FM_CFG.bookmarks${1+.$1}
}

# fv.fm._books N — Ctrl+D: the bookmarks' menu over panel N, which goes to the
# one that is chosen. The first call loads the unit and makes the list; it lives
# until the session ends (fv.fm._main), with a change that could not be written
fv.fm._books() {
    local __fvm_p __fvm_t __fvm_w=${__FV_FM_W[$1]} __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1   # (kklass prints a method's RESULT in a subshell)
    if [[ -z $__FV_FM_BK ]]; then
        fv.fm.bookmarkFile
        __fvm_p=$RESULT
        if ! { kk.uses fv.bookmarks && fv.views._newReserved '' fmbook TBookmarks "$__fvm_p" ${__FV_FM_CFGRO:+readonly}; } >/dev/null 2>&1; then
            fv.fm._msg 'The bookmarks cannot be opened: the unit fv.bookmarks was not loaded'
            return 0
        fi
        __FV_FM_BK=$RESULT
    fi
    fv.fm._place "$1"
    __fvm_p=$REPLY __fvm_t=${REPLY##*/}
    if tpath.isRoot "$__fvm_p"; then __fvm_t=$__fvm_p; fi
    local -n __fvm_d=${__fvm_w}_data
    "$__FV_FM_BK.Execute" "$FV_DESKTOP" "$(( __fvm_d[OriginX] + 1 ))" "$(( __fvm_d[OriginY] + 1 ))" "$__fvm_p" "$__fvm_t" || __fvm_s=$?
    if (( __fvm_s )); then return 0; fi
    fv.fm._goPlace "$1" "$RESULT" || :
}

# ---- the settings box (stage 25b, PLAN §8.7) -------------------------------------------
# fv.fm._sbItems VALUES — a list's VALUES (`VALUE[=TEXT];…`) into the caller's
# __fvm_vs and __fvm_vt
fv.fm._sbItems() {
    local __fvm_s=$1 __fvm_e
    __fvm_vs=() __fvm_vt=()
    while [[ -n $__fvm_s ]]; do
        __fvm_e=${__fvm_s%%;*}
        __fvm_vs+=("${__fvm_e%%=*}")
        __fvm_vt+=("${__fvm_e#*=}")
        if [ "$__fvm_e" = "$__fvm_s" ]; then break; fi
        __fvm_s=${__fvm_s#*;}
    done
}

# fv.fm._sbox GROUP — the box of a group: what another kfm has set is read
# first; a field a row of the table, by its type (text: a label and an input
# line; bool: a check box; list: a label and radio buttons); [OK] and [Cancel].
# The short labels where a long one does not fit; a blank line before each
# field and before the buttons where there is room (at 40 x 12: three input
# lines and no blank line; a group that does not fit is split in the table).
# Nothing changes before OK. At OK a field left as it was stays as it is (byte
# for byte, also one the line cannot show whole), the others go to
# fv.fm._cfgSet; then one write when a value changed or still waits for one,
# and what keeps it from the file is told
fv.fm._sbox() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y __fvm_h __fvm_d __fvm_i __fvm_j __fvm_t __fvm_k __fvm_v __fvm_n __fvm_m
    local __fvm_title='' __fvm_short='' __fvm_c=0 __fvm_gap __fvm_bot __fvm_save='' __fvm_r=${RESULT-} REPLY
    # (a field each: its row, key, view, what it showed at first, its rows; FY the texts answered Yes)
    local -a __fvm_rf=() __fvm_fr=() __fvm_fk=() __fvm_fv=() __fvm_fo=() __fvm_fn=() __fvm_fy=() __fvm_vs=() __fvm_vt=()
    for __fvm_t in ${__FV_FM_CFGG[@]+"${__FV_FM_CFGG[@]}"}; do
        fv.fm._cfgRow "$__fvm_t"
        if [ "${__fvm_rf[0]}" = "$1" ]; then __fvm_title=${__fvm_rf[2]}; fi
    done
    [[ -n $__fvm_title ]] || return 0
    fv.fm._cfgRead again
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw ))
    for __fvm_t in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_t"
        if ! [ "${__fvm_rf[5]-}" = "$1" ]; then continue; fi
        __fvm_k=${__fvm_rf[6]//'~'/} __fvm_n=1
        if (( ${#__fvm_k} + 1 > __fvm_w - 4 )) || { [ "${__fvm_rf[1]}" = bool ] && (( ${#__fvm_k} + 5 > __fvm_w - 4 )); }; then __fvm_short=1; fi
        if [ "${__fvm_rf[1]}" = text ]; then __fvm_n=2
        elif [ "${__fvm_rf[1]}" = list ]; then
            # (radio buttons fill columns: the fewest rows whose columns fit)
            fv.fm._sbItems "${__fvm_rf[3]}"
            __fvm_m=0
            for __fvm_k in "${__fvm_vt[@]}"; do __fvm_k=${__fvm_k//'~'/}; if (( ${#__fvm_k} > __fvm_m )); then __fvm_m=${#__fvm_k}; fi; done
            for (( __fvm_n = 1; __fvm_n < ${#__fvm_vt[@]}; __fvm_n++ )); do
                if (( (${#__fvm_vt[@]} + __fvm_n - 1) / __fvm_n * (__fvm_m + 6) <= __fvm_w - 4 )); then break; fi
            done
            __fvm_n=$(( __fvm_n + 1 ))
        fi
        __fvm_fr+=("$__fvm_t")
        __fvm_fk+=("${__fvm_rf[0]}")
        __fvm_fn+=("$__fvm_n")
        __fvm_c=$(( __fvm_c + __fvm_n ))
    done
    # (the frame and the buttons are four rows)
    __fvm_gap=$(( __fvm_c + 4 + ${#__fvm_fr[@]} <= __fvm_sh ))
    __fvm_c=$(( __fvm_c + __fvm_gap * ${#__fvm_fr[@]} + 4 ))
    __fvm_bot=$(( __fvm_c + 1 <= __fvm_sh ))
    __fvm_h=$(( __fvm_c + __fvm_bot ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.views._newReserved "$FV_DESKTOP" fmset TFmSettings "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_title" || return 0
    __fvm_d=$RESULT __fvm_y=1
    for __fvm_i in "${!__fvm_fr[@]}"; do
        fv.fm._cfgRow "${__fvm_fr[__fvm_i]}"
        __fvm_k=${__fvm_rf[6]} __fvm_v=${__fvm_rf[4]} __fvm_n=${__fvm_fn[__fvm_i]}
        if [[ -n $__fvm_short ]]; then __fvm_k=${__fvm_rf[7]}; fi
        __fvm_y=$(( __fvm_y + __fvm_gap ))
        case ${__fvm_rf[1]} in
            text) fv.views._newReserved "$__fvm_d" "f$__fvm_i" TInputLine 2 "$(( __fvm_y + 1 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_y + 2 ))" 1024 || : ;;
            bool) fv.views._newReserved "$__fvm_d" "f$__fvm_i" TCheckBoxes 2 "$__fvm_y" "$(( __fvm_w - 2 ))" "$(( __fvm_y + 1 ))" "$__fvm_k" || : ;;
            list) fv.fm._sbItems "${__fvm_rf[3]}"
                fv.views._newReserved "$__fvm_d" "f$__fvm_i" TRadioButtons 2 "$(( __fvm_y + 1 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_y + __fvm_n ))" "${__fvm_vt[@]}" || : ;;
        esac
        __fvm_t=$RESULT
        __fvm_fv[__fvm_i]=$__fvm_t
        if ! [ "${__fvm_rf[1]}" = bool ]; then
            fv.views._newReserved "$__fvm_d" "l$__fvm_i" TLabel 2 "$__fvm_y" "$(( __fvm_w - 2 ))" "$(( __fvm_y + 1 ))" "$__fvm_k" "$__fvm_t" || :
            fv.views.insert "$__fvm_d" "$RESULT" || :
        fi
        fv.views.insert "$__fvm_d" "$__fvm_t" || :
        case ${__fvm_rf[1]} in
            text) fv.dialogs.setText "$__fvm_t" "${!__fvm_v}" || :
                fv.dialogs.getText "$__fvm_t" || :
                __fvm_fo[__fvm_i]=$RESULT ;;
            bool) __fvm_j=0
                if [ "${!__fvm_v}" = 1 ]; then __fvm_j=1; fi
                __fvm_fo[__fvm_i]=$__fvm_j
                printf -v "${__fvm_t}_data[Value]" '%s' "$__fvm_j" ;;
            list) __fvm_fo[__fvm_i]=${!__fvm_v}
                for __fvm_j in "${!__fvm_vs[@]}"; do
                    if [ "${__fvm_vs[__fvm_j]}" = "${!__fvm_v}" ]; then
                        printf -v "${__fvm_t}_data[Value]" '%s' "$__fvm_j"
                        printf -v "${__fvm_t}_data[Sel]" '%s' "$__fvm_j"
                    fi
                done ;;
        esac
        __fvm_y=$(( __fvm_y + __fvm_n ))
    done
    __fvm_x=$(( (__fvm_w - 22) / 2 )) __fvm_y=$(( __fvm_y + __fvm_bot ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 10 ))" "$(( __fvm_y + 2 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton "$(( __fvm_x + 12 ))" "$__fvm_y" "$(( __fvm_x + 22 ))" "$(( __fvm_y + 2 ))" Cancel cmCancel "$FV_BF_NORMAL" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    if [ "${RESULT-}" = cmOK ]; then
        for __fvm_i in "${!__fvm_fr[@]}"; do
            fv.fm._cfgRow "${__fvm_fr[__fvm_i]}"
            __fvm_k=${__fvm_fk[__fvm_i]}
            if [ "${__fvm_rf[1]}" = text ]; then
                fv.dialogs.getText "${__fvm_fv[__fvm_i]}" || :
                __fvm_v=$RESULT
            else
                __fvm_v="${__fvm_fv[__fvm_i]}_data[Value]" __fvm_v=${!__fvm_v}
                if [ "${__fvm_rf[1]}" = bool ]; then __fvm_v=$(( __fvm_v & 1 ))
                else fv.fm._sbItems "${__fvm_rf[3]}"; __fvm_v=${__fvm_vs[__fvm_v]}; fi
            fi
            if ! [ "$__fvm_v" = "${__fvm_fo[__fvm_i]}" ]; then
                __fvm_save=1
                fv.fm._cfgSet "$__fvm_k" "$__fvm_v" || fv.fm._msg '%s is too long, it is not kept' "$__fvm_k"
            elif [[ -n ${__FV_FM_CFGP[$__fvm_k]+x} ]]; then __fvm_save=1; fi
        done
    fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    if [[ -n $__fvm_save ]]; then
        __fvm_c=0
        fv.fm._cfgSave quiet || __fvm_c=$?
        if (( __fvm_c == 1 )); then
            fv.fm._nm "$__FV_FM_CFG" 200
            fv.fm._msg 'The settings are not saved: %s: %s' "$__FV_FM_CFGW" "$REPLY"
        elif (( __fvm_c == 2 )); then fv.fm._msg -i 64 'These values hold for this session only: the settings are not written.'; fi
    fi
    RESULT=$__fvm_r
}

# TFmSettings.Valid — TDialog's, then at OK the programs' texts from the top
# (fv.fm._sbox's fields): not a line left as it was or blank, nor a text answered
# Yes in this box. An open quote: a message; not found: whether to keep it. Else
# the box stays, on that line
fv.fm._sbValid() {
    fv.dialogs._dlgValid "$@" || return
    if ! [ "${2-}" = cmOK ]; then RESULT=1; return 0; fi
    local __fvm_i __fvm_t __fvm_s __fvm_y REPLY
    local -a __fvm_tw=()
    for __fvm_i in "${!__fvm_fk[@]}"; do
        [[ ${__fvm_fk[__fvm_i]} == programs.* ]] || continue
        fv.dialogs.getText "${__fvm_fv[__fvm_i]}" || :
        __fvm_t=$RESULT
        if [ "$__fvm_t" = "${__fvm_fo[__fvm_i]}" ] || [[ $__fvm_t != *[!$' \t\n']* ]]; then continue; fi
        for __fvm_y in ${__fvm_fy[@]+"${__fvm_fy[@]}"}; do
            if [ "$__fvm_y" = "$__fvm_t" ]; then continue 2; fi
        done
        __fvm_s=0
        fv.fm._pgm "$__fvm_t" || __fvm_s=$?
        if (( ! __fvm_s )); then continue; fi
        fv.fm._nm "$__fvm_t" 100
        if (( __fvm_s == 2 )); then fv.fm._msg 'A " is not closed in %s' "$REPLY"
        elif fv.fm._ask "$__fvm_title" "$REPLY was not found. Keep it anyway?"; then __fvm_fy+=("$__fvm_t"); continue
        fi
        fv.views.select "${__fvm_fv[__fvm_i]}" || :
        return 1
    done
    RESULT=1
}

# ---- the face -----------------------------------------------------------------------------
# fv.fm._say MSG — one `kfm: MSG` line on stderr
fv.fm._say() { printf 'kfm: %s\n' "$1" >&2; }

# fv.fm._tmark NAME [TIME] — `NAME TIME` (default EPOCHREALTIME, a decimal comma
# stays) appended to the file of --fv-times; one that cannot be written is
# ignored. RESULT and the status are not touched
fv.fm._tmark() {
    { printf '%s %s\n' "$1" "${2-$EPOCHREALTIME}" >> "$__FV_FM_TF"; } 2>/dev/null || :
}
# TFmApp.GetEvent of a session with --fv-times, for its first event read only
# (fv.fm._main registers it, this puts the plain body back first): when it
# returns, the first paint of both panels is done and one key is read; `frame`
fv.fm._appGetEventT() {
    local __fvm_r=0
    __FV_VW_IMPL[TFmApp.GetEvent]=fv.fm._appGetEvent
    fv.fm._appGetEvent "$@" || __fvm_r=$?
    fv.fm._tmark frame
    return "$__fvm_r"
}

# fv.fm.main [--fv-headless [--fv-keys FILE] [--fv-size WxH] [--fv-out FILE] [--fv-times FILE]] [--cwd-file F]
#     [--] [DIR1 [DIR2]] — one kfm session (bin/kfm's face): the global
# GLOBSORT='' (§5.3: a readonly one is left alone), the panels' SORT, REV,
# DF, HID, INC and MODE at their defaults, then the session in the
# locale scope of fv.video._gu (fv.serve's way). --fv-headless as fvdlg's: no
# terminal, the size (80x24), the frames to FILE (/dev/null), the keys from
# FILE (/dev/null; their end quits with 255). --fv-times FILE (the bench): the
# marks `loaded` (bin/kfm only: its load is done), `frame` (the first event read
# returned) and `exit` appended to FILE as `NAME EPOCHREALTIME`; nothing per
# event, one test per session without it. --cwd-file F: the active
# panel's folder and a NUL into F whenever it changes (fv.fm._cwdw, as `>|`).
# F refused (255, one stderr line, nothing made) when it is empty, or exists
# and is not a regular file (a folder, a FIFO, a device; /dev/null allowed);
# it is made or emptied only once the DIRs and the terminal are fine, with
# the start folder (255 when that write fails). rc: the header's "Status"
fv.fm.main() {
    local __fvm_s=0
    [[ ${GLOBSORT[@]@a} == *r* ]] || GLOBSORT=
    __FV_FM_INC=(0 0)
    __FV_FM_D=('' '') __FV_FM_OLD=('' '') __FV_FM_UPT='' __FV_FM_LZ=(0 0) __FV_FM_LZK=('' '') __FV_FM_LZS=(0 0) __FV_FM_LNG=(0 0) __FV_FM_LZP=0 __FV_FM_RDT=''
    # (the PATH the session's own tools are looked up with: Windows' folders
    # last when their `find` came first; the commands the user runs get the
    # PATH as it was, UPT, fv.fm._exec. RESULT is put back; redirected: main
    # may run in a subshell, where the member prints)
    local __fvm_r=${RESULT-}
    tpath.toolPath >/dev/null
    if [[ $RESULT != "${PATH-}" && ${PATH@a} != *r* ]]; then
        __FV_FM_UPT=$PATH
        local -x PATH=$RESULT
    fi
    RESULT=$__fvm_r
    fv.video._gu fv.fm._main "$@" || __fvm_s=$?
    return "$__fvm_s"
}

# fv.fm._opt OPTION — rc 0 for an option with a value: the headless ones and
# --cwd-file (the caller's __fvm_t = its key in __fvm_o)
fv.fm._opt() {
    if [ "$1" = --fv-keys ]; then __fvm_t=keys
    elif [ "$1" = --fv-out ]; then __fvm_t=out
    elif [ "$1" = --fv-size ]; then __fvm_t=size
    elif [ "$1" = --fv-times ]; then __fvm_t=times
    elif [ "$1" = --cwd-file ]; then __fvm_t=cwd
    else return 1; fi
}

# fv.fm._main — fv.fm.main's body
fv.fm._main() {
    local __fvm_hl=0 __fvm_kfd='' __fvm_ofd='' __fvm_x __fvm_y __fvm_t __fvm_v __fvm_a __fvm_rc=0 __fvm_eof=0 __fvm_s=0
    local -a __fvm_d=()
    local -A __fvm_o=([size]=80x24 [out]=/dev/null [keys]=/dev/null) __fvm_set=()
    local FV_APP_HEADLESS=${FV_APP_HEADLESS-} FV_SCREEN_W=$FV_SCREEN_W FV_SCREEN_H=$FV_SCREEN_H
    local FV_VIDEO_OUT_FD=${FV_VIDEO_OUT_FD-} FV_KEY_FD=${FV_KEY_FD-}
    while (( $# )); do
        __fvm_a=$1
        shift
        if [ "$__fvm_a" = -- ]; then __fvm_d+=("$@"); break; fi
        if [ "$__fvm_a" = --fv-headless ]; then __fvm_hl=1; continue; fi
        if fv.fm._opt "${__fvm_a%%=*}"; then
            if [[ $__fvm_a == *=* ]]; then __fvm_v=${__fvm_a#*=}
            elif (( $# )); then __fvm_v=$1; shift
            else fv.fm._say "$__fvm_a needs a value"; return 255; fi
            __fvm_o[$__fvm_t]=$__fvm_v __fvm_set[$__fvm_t]=1
            continue
        fi
        if [[ $__fvm_a == -?* ]]; then fv.fm._say "unknown option '$__fvm_a' (see kfm --help)"; return 255; fi
        __fvm_d+=("$__fvm_a")
    done
    if [[ -n ${__fvm_set[cwd]-} ]]; then
        __fvm_t=${__fvm_o[cwd]}
        if [[ -z $__fvm_t ]]; then fv.fm._say "cannot write the cwd file ''"; return 255; fi
        if [[ -e $__fvm_t && ! -f $__fvm_t ]] && ! [ "$__fvm_t" = /dev/null ]; then
            fv.fm._say "the cwd file '$__fvm_t' is not a regular file"
            return 255
        fi
        unset '__fvm_set[cwd]'
    fi
    if (( ${#__fvm_set[@]} && ! __fvm_hl )); then fv.fm._say '--fv-keys, --fv-size, --fv-out and --fv-times are for --fv-headless'; return 255; fi
    __fvm_t=${__fvm_o[size]}
    __fvm_x=${__fvm_t%%x*} __fvm_y=${__fvm_t#*x}
    if [[ $__fvm_t != *x* || -z $__fvm_x || -z $__fvm_y || $__fvm_x$__fvm_y == *[!0123456789]* || ${#__fvm_x} -gt 4 || ${#__fvm_y} -gt 4 ]] \
        || (( 10#$__fvm_x < 1 || 10#$__fvm_x > 1000 || 10#$__fvm_y < 1 || 10#$__fvm_y > 1000 )); then
        fv.fm._say "--fv-size must be WxH, 1..1000 each (got '$__fvm_t')"
        return 255
    fi
    if (( ${#__fvm_d[@]} > 2 )); then fv.fm._say "too many folders (at most two: DIR1 DIR2; got ${#__fvm_d[@]})"; return 255; fi
    __fvm_t=$__fvm_hl
    if [ "${FV_APP_HEADLESS-}" = 1 ]; then __fvm_t=1; fi
    fv.fm._cfgPath "$__fvm_t"
    fv.fm._cfgInit
    fv.fm._cfgRead
    if (( ! ${#__fvm_d[@]} )); then
        __fvm_d=("$PWD" "$PWD")
        fv.fm._cfgOpen
    fi
    if (( ${#__fvm_d[@]} == 1 )); then __fvm_d+=("${__fvm_d[0]}"); fi
    for __fvm_t in 0 1; do
        if [[ -z ${__fvm_d[__fvm_t]} || ! -d ${__fvm_d[__fvm_t]} ]]; then fv.fm._say "not a folder: '${__fvm_d[__fvm_t]}'"; return 255; fi
        fv.fm._abs "${__fvm_d[__fvm_t]}"
        __fvm_d[__fvm_t]=$REPLY
    done
    if [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} ]]; then
        fv.fm._say "cannot start inside a running fv application ('$FV_APP'): one application at a time"
        return 255
    fi
    if (( __fvm_hl )); then
        if ! { exec {__fvm_kfd}<"${__fvm_o[keys]}"; } 2>/dev/null; then
            fv.fm._say "cannot read the key file '${__fvm_o[keys]}'"
            return 255
        fi
        if ! { exec {__fvm_ofd}>"${__fvm_o[out]}"; } 2>/dev/null; then
            exec {__fvm_kfd}<&-
            fv.fm._say "cannot write the frame file '${__fvm_o[out]}'"
            return 255
        fi
        FV_APP_HEADLESS=1 FV_SCREEN_W=$(( 10#$__fvm_x )) FV_SCREEN_H=$(( 10#$__fvm_y )) FV_VIDEO_OUT_FD=$__fvm_ofd FV_KEY_FD=$__fvm_kfd
    fi
    # (FM-D14: Ctrl+C a key — fv.video's option, read by the initVideo of the
    # application's constructor below; a readonly one is left alone)
    [[ ${FV_VIDEO_CTRLC[@]@a} == *r* ]] || local FV_VIDEO_CTRLC=key
    for __fvm_t in "${!__FV_FM_IMPL[@]}"; do
        if ! [ "${__FV_VW_IMPL[$__fvm_t]-}" = "${__FV_FM_IMPL[$__fvm_t]}" ]; then fv.fm._register; break; fi
    done
    __FV_FM_NCC=0 __FV_FM_CMD='' __FV_FM_PRM='' __FV_FM_PK='' __FV_FM_QN='' __FV_FM_QP='' __FV_FM_CX='' __FV_FM_HI=-1 __FV_FM_ST='' __FV_FM_SN='' __FV_FM_KM=''
    __FV_FM_COVER=0 __FV_FM_CVK='' __FV_FM_MOFF=0 __FV_FM_IDL=0 __FV_FM_BK='' __FV_FM_PRV='' __FV_FM_PRC='' __FV_FM_PRW=''
    __FV_FM_CWF=${__fvm_o[cwd]-} __FV_FM_CWD='' __FV_FM_TF=${__fvm_o[times]-}
    if [[ -n $__FV_FM_TF && -n ${__KFM_T_LOADED-} ]]; then fv.fm._tmark loaded "$__KFM_T_LOADED"; fi
    if fv.views._newReserved '' fmapp TFmApp; then
        __FV_FM_APP=$RESULT
        # (the cwd file made now: the DIRs and the terminal are fine)
        if [[ -n $__FV_FM_CWF ]] && ! fv.fm._cwdw "${__fvm_d[__fvm_s]}"; then __fvm_rc=254; fi
        fv.fm._colors
        fv.fm._ell
        local -n __fvm_ad=${__FV_FM_APP}_data
        __fvm_x=${__fvm_ad[SizeX]:-0} __fvm_y=$(( ${__fvm_ad[SizeY]:-0} - 2 ))
        if (( __fvm_y < 0 )); then __fvm_y=0; fi
        # (the prompt view and the command line on row H-2, the line from the blank after `$`: fv.fm._prompt)
        if (( ! __fvm_rc )) && fv.fm._panels "$__FV_FM_APP" "${__fvm_d[0]}" "${__fvm_d[1]}" && fv.fm._prompt "$__fvm_s" "$__fvm_x" \
            && fv.views._newReserved "$__FV_FM_APP" fmprompt TFmPrompt 0 "$__fvm_y" "$__FV_FM_PW" "$(( __fvm_y + 1 ))" && __FV_FM_PRM=$RESULT \
            && fv.views._newReserved "$__FV_FM_APP" fmcmd TCmdLine "$__FV_FM_PW" "$__fvm_y" "$__fvm_x" "$(( __fvm_y + 1 ))" 32767; then
            __FV_FM_CMD=$RESULT
            if (( __fvm_s )); then fv.views.select "${__FV_FM_W[1]}" || :; fi
            printf -v "${__FV_FM_PRM}_data[GrowMode]" '%s' "$(( FV_GF_GROWLOY | FV_GF_GROWHIY ))"
            printf -v "${__FV_FM_CMD}_data[GrowMode]" '%s' "$(( FV_GF_GROWLOY | FV_GF_GROWHIX | FV_GF_GROWHIY ))"
            __fvm_t="${__FV_FM_CMD}_data[Options]"
            printf -v "$__fvm_t" '%s' "$(( ${!__fvm_t:-0} & ~FV_OF_SELECTABLE ))"
            for __fvm_t in __FV_FM_PRM __FV_FM_CMD; do
                if ! fv.views.insert "$__FV_FM_APP" "${!__fvm_t}"; then "${!__fvm_t}.delete" || :; printf -v "$__fvm_t" '%s' ''; fi
            done
            # (the terminal cursor at the line's edit position while a panel has the focus: MC's)
            if [[ -n $__FV_FM_CMD ]]; then fv.fm._clCur "$__FV_FM_CMD"; fv.views.cursorView "$__FV_FM_CMD" || :; fi
            fv.fm._cover   # (a small screen at the start)
            if [[ -n $__FV_FM_TF ]]; then __FV_VW_IMPL[TFmApp.GetEvent]=fv.fm._appGetEventT; fi
            fv.views._virt "$__FV_FM_APP" Run || :
            fv.views.cursorView || :
            __fvm_eof=${__FV_VW_EOF:-0}
            fv.fm._cfgEnd
        elif (( ! __fvm_rc )); then
            if [[ -n $__FV_FM_PRM ]]; then "$__FV_FM_PRM.delete" || :; fi
            fv.fm._say 'cannot build the panels'
            __fvm_rc=255
        fi
        if [[ -n $__FV_FM_BK ]]; then local IFS=$' \t\n'; "$__FV_FM_BK.delete" || :; fi
        "$__FV_FM_APP.delete" || :
        if (( __fvm_rc == 254 )); then fv.fm._say "cannot write the cwd file '$__FV_FM_CWF'"; __fvm_rc=255; fi
        if (( __fvm_eof && ! __fvm_rc )); then __fvm_rc=255; fi
    else
        fv.fm._say "no terminal (${FV_TTY:-/dev/tty})"
        __fvm_rc=255
    fi
    __FV_FM_APP='' __FV_FM_CMD='' __FV_FM_PRM='' __FV_FM_PK='' __FV_FM_CWF='' __FV_FM_CFG='' __FV_FM_BK='' __FV_FM_PRV='' __FV_FM_W=() __FV_FM_P=() __FV_FM_H=() __FV_FM_S=()
    if [[ -n $__fvm_kfd ]]; then exec {__fvm_kfd}<&- {__fvm_ofd}>&-; fi
    if [[ -n $__FV_FM_TF ]]; then fv.fm._tmark exit; __FV_FM_TF=''; fi
    return "$__fvm_rc"
}
