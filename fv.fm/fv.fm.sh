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
# 21: fv.fm._mcmd, fv.fm._menu; Alt+F9 and Alt+F5 are key-only bindings of cmFmUnpack and cmFmPack: fv.fm._unpack, fv.fm._pack); F10 and Alt+X post cmQuit.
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
# The job runner (stage 15; kcl/tjob, and "kfm's jobs" below): what stages 17-20 run
# their tools with — batches of argv run one after the other (C locale, stdin
# /dev/null, links as links, waited for by pid), a staging folder only the
# job's own mkdir made, the pre-scan (batches of find), the TFmProgress box
# polled from TFmApp's Idle / GetEvent (display only), cancel (Esc, Ctrl+C,
# [Cancel]: the tool's tree killed, the staging folder removed) and a
# watchdog per job for kfm's own end. F8 reaches it since stage 17.
#
# Verify and errors (stage 16; kcl/ttreecmp, and "verify and errors" below): a tree's manifest
# (ttreecmp.read — find -printf or find + stat run as the runner's batches,
# NUL-separated, their stdout in a file of the job's staging folder),
# the compare of a source's and a copy's manifests (ttreecmp.compare: a verdict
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
# and the writing keys' tools (F7's mkdir; the job runner's, listed in kcl/tjob:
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

# (tjob: the job runner; ttreecmp: is a copy whole)
kk.uses kklass_pascal fv.app fv.msgbox fv.dialogs fv.histlist tdirectory tpath tformat tjob ttreecmp trecentlist || return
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
# fv.fm._lcut's cells; CX 1 after Ctrl+X (the prefix); CH the commands of the
# session (a TRecentList without a file, '' until the first one), HI the one
# shown by Alt+P / Alt+N (-1 the line's own text, kept in HD); ST / SN a command's status and the panel whose
# mini status shows it until the next key; CWF the --cwd-file, CWD the
# folder last written to it; OLD[N] panel N's folder before its last change
# (`cd -`)
declare -g __FV_FM_PRM='' __FV_FM_PR='' __FV_FM_PW=0 __FV_FM_PK='' __FV_FM_LW=0 __FV_FM_CX='' __FV_FM_CH='' __FV_FM_HI=-1 \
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
# The job runner (stage 15) is kcl/tjob: who runs a job reads its TJOB_STATUS, TJOB_LINES,
# TJOB_LINES_BATCH, TJOB_SPLIT, TJOB_ENTRIES, TJOB_BYTES and TJOB_MOUNTS; any change, and all else,
# by its calls ("kfm's jobs" below; tests/001_Contract.sh looks). JTICK a function the headless run
# calls after each poll ('' none). Stage 16: the compare of a tree and its
# copy is kcl/ttreecmp, whose TTREECMP_VERDICT, TTREECMP_FILES, TTREECMP_FOLDERS and TTREECMP_DIFF_…
# are read here, never written; "verify and errors" below: the error list EP / EM / ET (paths, kfm's reasons, the
# tools' messages), EH the retry hook, ERI the items a retry runs over, EIN 1
# while a retry runs, EPX the list's row of each path (`k` + the path); EX
# the TJOB_LINES index of errAdd (fv.fm._eidx: EXN the lines in it, EXL the last);
# __FMFV_err the error dialog's rows. Stage 17
# ("delete" below): JRX the
# rm flag that keeps rm on its file system ('' probe once a session, `-` none,
# `?` the probe could not run: unproven, probed again at the next F8, else
# `--one-file-system` or `-x`: fv.fm._delRx), JRP `--preserve-root=all` where
# that rm takes it (else `-`); DYF the fds
# a delete holds for its Yes answers (fv.fm._delYdrop); DNOTE the note under F8's question (what a cancel
# does), DNOX the one added where a mount point cannot be seen (no device
# source: no tjob.findPrints, JSD not 1 or 2); JSD the stat that reads a device (''
# probe once, with JRX: fv.fm._delRx; 0 none, 1 GNU `stat -c %d`, 2 BSD
# `stat -f %d`), the scan's source where find has no -printf (tjob.scan -d)
declare -g __FV_FM_JRX='' __FV_FM_JRP='' \
    __FV_FM_DNOTE='It cannot be undone. A cancel stops it: what is deleted by then is gone, the rest stays.' \
    __FV_FM_DNOX='kfm cannot tell here whether a folder holds a mount point (another file system): what is on it would be deleted too.'
declare -gA __FV_FM_JB=([dlg]='') __FV_FM_EPX=() __FV_FM_EX=()
# Stage 18 ("copy" below): per batch BTX[b] the
# text of the box's item row while it has no progress line (fv.fm._jshow); JB the job's box:
# dlg, t0-t2, s0-s2 the dialog, its rows and their texts; title; late
# (fv.fm._jblate); say, lines (fv.fm._jbsay); pcur the progress line it shows; last, drawn the time
# of the last poll and drawing (us), epolls the polls after an event; rsz the
# resizes seen, redo 1 a dialog to be made anew; HLC the history
# list of F5's target line (fv.histlist, in-session); CVM the scanned entries
# above which cp runs without -v on the Windows runtimes (fv.fm.copyItems);
# CPN[] the last copy's notes (shown in a box: what is no item's failure); CPG
# 1 cp is GNU's ('' probe once a session: fv.fm._cpGnu). Stage 19 ("conflicts" below): JIF what reads a file's identity (''
# probe once a session, fv.fm._cfPr: 0 none, 1 find, 2 stat -c, 3 stat -f), JIE
# the form of its line. What the hooks of a batch (tjob.add -P, -p, -q)
# have to know, by the batch's number, written after its tjob.add (a batch of a run
# starts only after the function that added it, tjob.work's, is done; else only by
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
declare -ga __FV_FM_BTX __FV_FM_CPN
__FV_FM_BTX+=() __FV_FM_CPN+=()
declare -g __FV_FM_JIE='^-?[0123456789]+ [0123456789]+ ([0123456789]+) -?[0123456789]+(\.[0123456789]*)? .*\|.'
declare -g __FV_FM_HLC=251 __FV_FM_CVM=50 __FV_FM_CPG=''
declare -ga __FV_FM_EP __FV_FM_EM __FV_FM_ET __FV_FM_EH __FV_FM_ERI __FMFV_err __FV_FM_DYF
declare -g __FV_FM_JTF=$(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 502 ? 50000 : 5000 )) __FV_FM_JTICK='' \
    __FV_FM_JIF='' __FV_FM_JSD='' __FV_FM_EIN=0 __FV_FM_EXN=0 __FV_FM_EXL=''
# NK the counter of the names kfm's engines make for themselves (`.kfm-rx-PID-K`,
# `.kfm-mv-…`, `.kfm-ren-…`, `.kfm-vw-…`, `.kfm-un-…`, `n-K` and `p-K` in the job's own folder)
declare -g __FV_FM_NK=0
__FV_FM_EP+=() __FV_FM_EM+=() __FV_FM_ET+=() __FV_FM_EH+=()
__FV_FM_ERI+=() __FMFV_err+=() __FV_FM_DYF+=()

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
# (the rows of the places' or commands' window, fv.fm._rbox)
declare -ga __FMFV_rb
__FMFV_rb+=()
# (the settings table's programs: PGV F3's, PGE F4's; CFGU the file's unknown
# lines, CFGF[KEY] a line left as it is for root, CFGP[KEY] a value pending,
# CFGW why the last write failed)
# (CFGH the file's first line, by which a file of kfm's that is cut short is told)
declare -g __FV_FM_PGV='' __FV_FM_PGE='' __FV_FM_CFGW='' __FV_FM_CFGH='# kfm settings (written by kfm): one key=value per line'
declare -ga __FV_FM_CFGU=()
declare -gA __FV_FM_CFGF=() __FV_FM_CFGP=()
# ("bookmarks" below): BK the session's list ('' until the first Ctrl+D)
declare -g __FV_FM_BK=''
# ("places" below): per panel RCK the letter of its list (a, b), KP the letters
# the settings file holds, RCW how it came to its place (down, up, jump), RCD 1
# when something was done there, RCP / RCE / RCL the place shown just before,
# the entry that had the focus there and its label (a plugin's title, '' for a
# folder); RCO the TRecentList of a letter ('' not made
# yet, `-` it could not be made)
declare -ga __FV_FM_RCK=(a b) __FV_FM_KP=('' '') __FV_FM_RCW=(jump jump) __FV_FM_RCD=('' '') __FV_FM_RCP=('' '') __FV_FM_RCE=('' '') __FV_FM_RCL=('' '')
declare -gA __FV_FM_RCO=([a]='' [b]='')
# (what a panel shows, "a plugin's panel" below; per panel, all '' while it shows
# files: PL the plugin's name, PO its object, PD the place, PT the title, BASE
# the real folder, never '' when PL is not. D[N] is then /dev/null/NAME, a path
# that cannot exist)
declare -ga __FV_FM_PL=('' '') __FV_FM_PO=('' '') __FV_FM_PD=('' '') __FV_FM_PT=('' '') __FV_FM_BASE=('' '')
# (the files the open plugins stand on: fv.fm._srcSet)
declare -ga __FV_FM_SRP=() __FV_FM_SRK=() __FV_FM_SRO=()
# ("plugins" below) the registry, a row per plugin: PLU[NAME] the unit that brings it, PLC[NAME]
# its class, NAME `[a-z][a-z0-9]+`; PLE[NAME] the endings of the files it opens at Enter,
# small letters, blanks between them; PLA the plugin that is asked at Ctrl+PgDn whether it knows a
# file by its content. PLO[OBJECT] = NAME, the open objects: from a good Open to its Close; PLK
# counts the objects made
declare -gA __FV_FM_PLU=([arc]=fv.fmarc) __FV_FM_PLC=([arc]=TFmArchive) __FV_FM_PLO=()
declare -gA __FV_FM_PLE=([arc]='.zip .7z .rar .tar .tar.gz .tgz .tar.bz2 .tbz2 .tbz .tar.xz .txz .tar.zst .tzst')
declare -g __FV_FM_PLK=0 __FV_FM_PLA=arc
# (a plugin's job: PLL the microseconds before its box comes (tests set it);
# PLX 1 when the user has cancelled such a job in the call of fv.fm._plCall that
# runs; PLR what the call that has just ended says of it: '' no cancel, `0` the
# member returned 0, `1` it did not; JSEQ counts kfm's jobs, PLJ the number of the
# running call's: TJOB_* are its own while the two are equal)
declare -g __FV_FM_PLL=300000 __FV_FM_PLX='' __FV_FM_PLJ='' __FV_FM_PLR='' __FV_FM_JSEQ=0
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
# dialog runs its polls (stage 15, "kfm's jobs" below)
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

# TFmRecent : TDialog — the window of the places and of the commands (Alt+Down,
# Alt+H, fv.fm._rbox): HandleEvent has its keys (fv.fm._rbEvent), else
# TDialog's
class TFmRecent : TDialog
    public
        nofields override proc HandleEvent
end
TFmRecent.HandleEvent() { fv.fm._rbEvent "$this" "$@" || return; }
build TFmRecent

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

# TFmPlugin — what a plugin derives its class from (stage P1b; plan
# docs/dev/fm/plugins/PLAN.md §3.3, which gives the reasons). No view. The object
# holds what is open, not where the panel is: the place is an argument. kfm calls
# a member once per action, through fv.fm._plCall only. A member answers by
# `kk._return TEXT`, also with rc 1 (a plain `RESULT=TEXT; return 1` is lost); rc 2
# of Open, Read, Get, Test, Remove, MakeDir, Rename, Put and Pack: the user pressed Esc (after an Esc in a job's box kfm takes the
# call as a 2 whatever the member returned: "Job" below). Stdin, stdout and stderr
# are /dev/null.
# An error of bash's own (`$(( 08 ))`, a readonly variable set) ends the member with
# rc 1, not kfm. But never `exit`, `${X:?}` or a variable not set under a `set -u`
# of its own: they end the shell. IFS and `set` options are put back after a
# member; `shopt`, LC_ALL, traps and the folder it puts back itself. The same holds
# for a constructor and a destructor; what can fail belongs in Open.
#   Open DATA    prepares, changes nothing at the other end. RESULT = the place to
#                read first ('': DATA), REPLY = the base folder or ''; rc 1 and a
#                reason. Default: DATA, ''. The place is stored, in the history
#                and in bookmarks: no password in it. '' means DATA as it was
#                typed, so a plugin that takes `user:pw@host` must not give ''
#   Has PLACE    rc 0: this object serves PLACE (rc 1 for a place on another
#                file: one object stands on one file as long as it lives).
#                Default: rc 1
#   Read PLACE PREFIX [fresh]  the entries into the arrays PREFIX_name, _kind (f d
#                l o), _size, _mtime, _mode (octal), '' when unknown, and _ld (1 a
#                link to a folder, 2 to nothing); no `..`. rc 1 and a reason.
#                Default: rc 1
#   Enter PLACE NAME [view]  RESULT = the new place; rc 1: nothing to enter (the default), with a reason
#                for a box or without one. `view`: F3 on a link, never entered; the reason: where it leads
#   Up PLACE     RESULT = the place above; rc 1: the top (the default). REPLY =
#                the entry to focus there
#   Title PLACE  RESULT = the panel's title, and the label of the place in the
#                history, where it is stored: no password. Default: PLACE. Not
#                the bare path of a folder: it reads as that folder
#   Source       RESULT = the real file the plugin stands on, or '' (the
#                default). Asked once, after a good Open: the full path of a file
#                that is there, with `/` on Windows too. kfm then never
#                replaces, moves or removes it (fv.fm._srcHit)
#   Can ACTION PLACE  rc 0: it can; rc 1 and a reason (the default). ACTION: view
#                edit new mkdir delete rename count copyout moveout copyin movein test; pack: see Pack.
#                Asked on the key itself, so it has to be quick. A yes for count
#                calls Count, one for view or copyout Get, one for test Test, for delete Remove, for
#                mkdir MakeDir, for rename Rename, for copyin Put, for movein (F6) Put and then kfm deletes the sources, for
#                moveout (F6) Get with `move` and then Remove with `moved`; in this version a yes for another one is a refusal too. Alt+F9 (Get) and
#                `Test archive` ask it of an object that no panel shows, too
#   Count PLACE NAMES  NAMES an array of entries' names in PLACE, empty: all that is
#                in it. RESULT = `FILES FOLDERS OTHERS BYTES PARTIAL`, the sum of these
#                entries and all below them: numbers of at most 18 digits; a link is
#                one of OTHERS, PLACE itself is not counted; PARTIAL 1: something is
#                missing in the sum, else 0. Called at once after `Can count` (Space
#                on a folder, Ctrl+L), so quick, from what the object holds: no job.
#                rc 1 and a reason (the default)
#   Get PLACE NAMES DIR WHY [move]  the entries NAMES (an array of names in PLACE, empty: all that
#                is in it) put into DIR, an empty folder of kfm's, absolute, under their
#                own names, by a job of its own (Job). rc 0: done. What stands in DIR directly
#                may be shown or placed, so what is not whole is not left there. In the folder
#                that holds DIR a job may have its staging folder (tjob.stage): F5 has it all in the
#                target folder, for a file goes to its place by a rename. WHY, an
#                array of the caller's, emptied first: WHY[i] for NAMES[i] (NAMES empty: for the
#                order in which Read gave them, and one more behind these for what no
#                panel shows) why it is not there, or, when it is, what is missing in it; with a
#                `?` in front: a folder that may not be whole, and kfm asks before it places it.
#                Not set: whole. rc 1 and a reason: nothing at all (the default); rc 2 Esc; kfm
#                removes DIR then. The names of its arguments do not begin with `__fvmpl_`.
#                With `move`: what has no WHY goes from PLACE afterwards, so there has to be one for all that is not
#                known to have come out as it is in PLACE, and for what would go along and is not in DIR
#   Test         reads all of what Open stands on, and changes nothing there, by a job
#                of its own (Job); no Read may have been before. rc 0: whole, only when
#                all of it was read and nothing was wrong; rc 1 and the reason (the default); rc 2 Esc
#   Remove PLACE NAMES [moved]  the entries NAMES (an array, never empty) gone from PLACE, with all
#                that is below them; kfm has asked the user. By a job of its own (Job). rc 0: done, and the next
#                Read, without `fresh`, gives what is there now; rc 1 and a reason (the default:
#                it cannot), rc 2 Esc: nothing is changed, not even a part of it. What is there
#                is never for a moment neither the old state nor the new one. With `moved` NAMES are those that the last Get, one with
#                `move`, gave whole, and they are in their place now; something else is there than what that Get read: a reason
#   MakeDir PLACE NAME  a new empty folder NAME in PLACE: one name; something of that
#                name is there: a reason. The rest as with Remove
#   Rename PLACE NAME NEW  the entry NAME of PLACE gets the name NEW, one name. Something else has it: a
#                reason, never replaced; NEW may be NAME in other letters. The rest as with Remove
#   Put PLACE DIR NAMES [replace SEEN]  the entries NAMES (an array, never empty) of the real folder DIR, absolute, with
#                all that is below them, copied into PLACE. DIR stays as it is. A folder comes to one that is there; a
#                folder and something else never replace each other: a reason. Files would be replaced: rc 3,
#                nothing is done, RESULT = `3 files: a, docs/b, docs/c` for the user, five names at most, REPLY =
#                what is to be replaced, all of it, in any form. kfm asks, and calls again with the word `replace` and
#                that REPLY as SEEN. The plugin works it out anew then: only what SEEN says may be
#                replaced, anything else is rc 3 again, with the new answer. The rest as with Remove
#   Pack FILE DIR NAMES [replace SEEN]  (Alt+F5) a new file FILE, absolute, with the entries NAMES (an array, never empty) of the
#                real folder DIR, absolute, and all that is below them. Its object was made and not opened, and is deleted
#                after the call without a Close; the same holds when it is asked `Can pack ''` (rc 0: RESULT = the
#                endings of the files that it can make here, `.zip .tar.gz`, the one to offer first; such an ending is also
#                one of the plugin's row in PLE) and `Can pack FILE`, which looks at the name only. FILE is there: rc 3, nothing is
#                done, REPLY = what it is, in any form; kfm asks, and calls again with `replace` and that REPLY as SEEN. Another file by
#                then is rc 3 again. What was not there at the call and is at the end is never replaced: a
#                reason. FILE has its name only when it is whole and right; the one before it is there until then,
#                and after every rc but 0. What FILE may not be (below one of the NAMES, a folder, outside the jail) is a
#                reason; that no panel stands on it kfm has looked at. The rest as with Remove
#   Lists ARRAY  its own history lists, two elements each: the name shown (one
#                line, no two alike), the TRecentList object. Default: none.
#                Asked on the key itself (Alt+Down, Alt+H), so quick, no job, no
#                connection; rc not 0: none, without a box. The object is made in
#                Open with a name built from $this (the plugin may be in both
#                panels: a second `new` of one name replaces the first
#                silently) and deleted in Close; its file is what
#                fv.fm.recentFile names. A failed Open gets no Close: the list
#                object is made last in Open, or deleted when Open fails
#   Pick LIST VALUE   a row of such a list chosen, the window closed. rc 1 and
#                a reason: a box says it. Default: nothing. It gets no panel
#                number; it may open a modal box or a job, and what it leaves
#                open is ended; it never calls fv.fm.* (a change of the panel
#                would delete the object whose member is running) and never
#                touches the command line; the panel is not read again after it
#   Close        the panel leaves it, or kfm ends; once for each good Open
#   Job [TITLE]  not to be overridden: a job of kfm's for Open, Read, Get, Test, Remove, MakeDir, Rename, Put and Pack, with its
#                box; rc 1: one is open, or the user has cancelled a job of this
#                call. The plugin ends it with tjob.end. TITLE empty: `Reading`.
#                Its tools have no terminal (tjob.new -t)
#   Why          not to be overridden: RESULT = one line for the user from the
#                job of this call, for a member that gives up; '' when no tool
#                failed, or Job was not rc 0 in this call
# A job's tools run by `tjob.run`, which the box shows: the plugin never polls.
# The box comes only when the job, counted from its first run, takes longer than
# 0.3 s (4 times that with a key typed in the meantime, which else goes to the
# panel when the job ends in time; a mouse press of that time is dropped);
# between two runs of one job it stays on the screen. It drops Enter and every
# plain character; a click on Cancel, Alt+C, Esc and Ctrl+C cancel. It shows the
# progress line, else what `fv.fm._jbsay TEXT` said, else the tool's name (nothing
# for `sh`); with one batch the seconds since the first run, with more (or a work
# batch that says how many) `N of M` and a bar. A cancel of the user's (and the end
# of the input) makes the call's status 2: the member's RESULT is not used, its
# arrays neither; Open that returned 0 gets its Close. A cancel of the plugin's own
# (tjob.cancel in a function of `tjob.add -l`) is no such cancel: rc 1 and the
# reason count. While the box is up the member's IFS and set options are not in
# force; in a function of `tjob.add -l` IFS is a LF and `set -f` is on.
# `Why` after a failed tool: the first batch that failed and is no `-i` one, else
# the first `-i` one; the tool's first line (without `TOOL: `), else what its
# status says. So: send a listing to a sink (`tjob.add -o`), or the first line may
# be a line of the listing; a line with ` -> ` is progress and not among the
# lines; after 1000 lines of a job a later tool's line is dropped, so Why gives
# its status; a parser's own reason (tarchive.listRead) goes before Why; a message
# with a password in it is the plugin's to keep back (Title); what starts
# processes before the job (tarchive.listJob) is not reached by an Esc.
# An error of bash's own in a **subshell** of a member (a `$( )`, a function of
# `tjob.add -P -p -q`) is not held by kfm: bash ends the subshell with rc 1. In a
# batch that is status 125 and bash's message is among the batch's lines, so Why
# gives it; in a `$( )` the member sees rc 1 and an empty text.
class TFmPlugin
    public
        nofields func Open
        nofields func Has
        nofields func Enter
        nofields func Up
        nofields func Read
        nofields func Title
        nofields func Source
        nofields func Can
        nofields func Count
        nofields func Get
        nofields func Test
        nofields func Remove
        nofields func MakeDir
        nofields func Rename
        nofields func Put
        nofields func Pack
        nofields proc Lists
        nofields proc Pick
        nofields proc Close
        nofields proc Job
        nofields func Why
end
TFmPlugin.Open() { kk._return "${1-}"; REPLY=''; }
TFmPlugin.Has() { REPLY=''; kk._return ''; return 1; }
TFmPlugin.Enter() { REPLY=''; kk._return ''; return 1; }
TFmPlugin.Up() { REPLY=''; kk._return ''; return 1; }
TFmPlugin.Read() { kk._return 'the plugin cannot read a place'; return 1; }
TFmPlugin.Title() { kk._return "${1-}"; }
TFmPlugin.Source() { kk._return ''; }
TFmPlugin.Can() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.Count() { kk._return 'the plugin cannot count'; return 1; }
TFmPlugin.Get() { kk._return 'the plugin cannot copy out'; return 1; }
TFmPlugin.Test() { kk._return 'the plugin cannot test'; return 1; }
TFmPlugin.Remove() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.MakeDir() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.Rename() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.Put() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.Pack() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.Lists() { local -n __fvmpl_a=$1; __fvmpl_a=(); }
TFmPlugin.Pick() { :; }
TFmPlugin.Close() { :; }
TFmPlugin.Job() {
    [[ -z $__FV_FM_PLX ]] || return 1
    # (in posix mode `declare -F` takes no name with a dot: tjob would refuse kfm's functions)
    local -
    set +o posix
    fv.fm.jobNew -t -- "${1:-Reading}" || return 1
    __FV_FM_JB[plug]=1 __FV_FM_PLJ=$__FV_FM_JSEQ
    fv.fm._jblate "$__FV_FM_PLL"
}
TFmPlugin.Why() {
    local __fvm_w=''
    fv.fm._jwhy
    kk._return "$__fvm_w"
}
build TFmPlugin

# fv.fm._register — the bodies (IMPL: CLASS.METHOD -> body) into fv.views'
# elision table (at load, and again by fv.fm.main when any entry is not
# there or not ours)
declare -gA __FV_FM_IMPL=([TFmApp.InitStatusLine]=fv.fm._initStatus [TFmApp.InitDesktop]=fv.fm._initDesktop
    [TFmApp.HandleEvent]=fv.fm._appEvent [TFmPrompt.Draw]=fv.fm._clDraw [TCmdLine.GetPalette]=fv.fm._clPal
    [TCmdLine.HandleEvent]=fv.fm._clEvent [TFmRecent.HandleEvent]=fv.fm._rbEvent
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
        '~9~PullDn' kbF9 cmMenu '~10~Quit' kbF10 cmQuit '' kbAltX cmQuit '' kbShiftF4 cmFmNew '' kbShiftF6 cmFmRename \
        '' kbAltF9 cmFmUnpack '' kbAltF5 cmFmPack; then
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
    # (from within the key read: that is over, a repaint follows)
    if [[ $__fvm_w == evCommand && ${FV_EV_COMMAND-} == cmResizeApp ]]; then __fvm_rs=1; tjob.guard; fi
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
    # (the gate: a refused command is cleared before the `case` below)
    if [ "$FV_EV_WHAT" = evCommand ] && [[ ${FV_EV_COMMAND-} == cmMenu || ${FV_EV_COMMAND-} == cmFm* ]] && ! fv.fm._cmdGate "$FV_EV_COMMAND"; then
        fv.views.clearEvent "$1"
    fi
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
            cmFmUnpack) fv.fm._unpack; fv.views.clearEvent "$1" ;;
            cmFmPack) fv.fm._pack; fv.views.clearEvent "$1" ;;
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

# fv.fm._base N — REPLY = panel N's real folder: BASE[N] in a plugin's panel,
# else D[N]
fv.fm._base() { REPLY=${__FV_FM_BASE[$1]:-${__FV_FM_D[$1]-}}; }

# fv.fm._prompt N WIDTH — PR = `DIR$` for panel N's folder (fv.fm._base): $HOME
# shown as `~`, DIR cut from the left with `…` to two thirds of WIDTH less 2
# (by cells: fv.fm._lcut); PW = its cells + 1 (the input line starts at the
# blank after `$`), at most WIDTH; PK = N|WIDTH|HOME|that folder. REPLY kept
fv.fm._prompt() {
    local __fvm_y=${REPLY-} __fvm_d __fvm_m=$(( $2 * 2 / 3 )) __fvm_h=${HOME-}
    fv.fm._base "$1"
    __fvm_d=$REPLY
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
    local __fvm_an __fvm_w __fvm_y __fvm_d __fvm_r=${RESULT-} REPLY
    fv.fm._act
    if [[ -z $__fvm_an && $__FV_FM_PK == [01] ]]; then __fvm_an=$__FV_FM_PK; fi
    [[ -n $__fvm_an ]] || return 0
    local -n __fvm_ad=${__FV_FM_APP}_data __fvm_pd=${__FV_FM_PRM}_data
    __fvm_w=${__fvm_ad[SizeX]:-0} __fvm_y=${__fvm_pd[OriginY]:-0}
    fv.fm._base "$__fvm_an"
    __fvm_d=$REPLY
    if [[ -n $__FV_FM_CWF ]] && ! [ "$__fvm_d" = "$__FV_FM_CWD" ]; then fv.fm._cwdw "$__fvm_d" || :; fi
    if [ "$__fvm_an|$__fvm_w|${HOME-}|$__fvm_d" = "$__FV_FM_PK" ]; then return 0; fi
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
    fv.fm._base "$1"
    if [[ -n ${__FV_FM_D[$1]-} ]] && ! [ "$REPLY" = "$2" ]; then __FV_FM_OLD[$1]=$REPLY
    elif [[ -z ${__FV_FM_PL[$1]-} ]]; then
        # (the same folder again: its marks stay, and their totals need the
        # sizes; so does a sort by size or time. Out of a plugin is never that)
        local -n __fvm_ma=${__fvm_p}_marks
        if [[ "${__fvm_ma[*]}" == *1* ]]; then __fvm_z=0; fi
    fi
    if [ "${__FV_FM_SORT[$1]-}" = size ] || [ "${__FV_FM_SORT[$1]-}" = mtime ]; then __fvm_z=0; fi
    __FV_FM_LZ[$1]=0 __FV_FM_LZK[$1]='' __FV_FM_LZS[$1]=0 __FV_FM_LNG[$1]=0
    __FV_FM_INC[$1]=$__fvm_x __FV_FM_UP[$1]='' __FV_FM_D[$1]=$2 __FV_FM_FOLD[$1]='' __FV_FM_KK[$1]=''
    __FV_FM_PL[$1]='' __FV_FM_PO[$1]='' __FV_FM_PD[$1]='' __FV_FM_PT[$1]='' __FV_FM_BASE[$1]=''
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

# fv.fm._load N DIR [0 [NAME]] — panel N on DIR, fresh (a plugin's panel: the
# plugin's object is closed afterwards, fv.fm._plClose): fv.fm._read (0: DIR
# not listed, `..` only), then no marks, the focus on row 0 (on NAME's row
# when NAME is given and shown, the page centred on it: fv.fm._center),
# fv.fm._view, fv.fm._push. RESULT = the entries. rc 1, the panel as it was:
# DIR cannot be listed (fv.fm._read's rc 1)
fv.fm._load() {
    local -n __fvm_ma=__FMFV_${1}_marks
    local __fvm_c __fvm_po=${__FV_FM_PO[$1]-}   # (asked now: a good read empties it)
    fv.fm._read "$1" "$2" "${3-}" || return 1
    __fvm_c=$RESULT __fvm_ma=() __FV_FM_FOC[$1]=0 __FV_FM_TOP[$1]=0
    fv.fm._view "$1" "${4-}"
    if [[ -n ${4-} ]]; then fv.fm._center "$1"; fi
    fv.fm._push "$1"
    # (out of a plugin: its object is closed once the folder is shown)
    if [[ -n $__fvm_po ]]; then fv.fm._plClose "$__fvm_po"; fi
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
# and the mini status (fv.fm._bars). The panel's Dir follows D[N], the
# window's title too, PT[N] in a plugin's panel (one of the two changed: the
# frame and the command line's prompt drawn again). RESULT kept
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
        local __fvm_s=${__FV_FM_D[$1]-}
        if [[ -n ${__FV_FM_PL[$1]-} ]]; then __fvm_s=${__FV_FM_PT[$1]-}; fi
        if ! [ "${__fvm_w[Title]-}" = "$__fvm_s" ] || ! [ "${__fvm_d[Dir]-}" = "${__FV_FM_D[$1]-}" ]; then
            __fvm_w[Title]=$__fvm_s __fvm_d[Dir]=${__FV_FM_D[$1]-}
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
#   Ctrl+PgDn     in, as Enter, but `..` does nothing (MC); a file: a plugin's, by its content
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
# NAME's row when it is shown (the folder we came from). The place left is
# recorded ("places" below). rc 1: DIR cannot be read, the message box shown,
# the panel as it was
fv.fm._go() {
    local __fvm_o __fvm_w __fvm_l=${__FV_FM_PT[$1]-} __fvm_y='' REPLY
    # (out of a plugin the texts say nothing about the way)
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then __fvm_y=jump; fi
    fv.fm._place "$1"
    __fvm_o=$REPLY
    fv.fm._rcAt "$1"
    __fvm_w=$REPLY
    if fv.fm._load "$1" "$2" '' "${3-}"; then
        fv.fm._place "$1"
        if [[ -n $__fvm_o ]] && ! [ "$__fvm_o" = "$REPLY" ]; then fv.fm._rcLeft "$1" "$__fvm_o" "$__fvm_w" "$__fvm_l" "$__fvm_y"; fi
        return 0
    fi
    fv.fm._cannot "$2"
    return 1
}

# fv.fm._enter N IN — the focused row of panel N: a folder or a link to one
# is entered (the path joined as §5.4 says: `/` + NAME at the root); `..` goes
# up when IN is 1 (Enter), else nothing (Ctrl+PgDn); a link to nothing: with
# IN 1 a message box; a file, or a link to one, that a plugin opens (with IN 1 by the
# ending of its name, else by its content: fv.fm._plOf): the panel shows it, or
# a box says why not; with IN 1 an executable file (an x bit): `./NAME` run as a
# command (fv.fm._exec, stage 11); another file: nothing. (The plugin first: on a
# drive where every file has the x bit Enter would run ./a.zip)
# A plugin's panel: `..` as above, any other row, whatever its kind, is asked of
# the plugin (Enter, with the entry's own name): rc 0 it shows the place of
# RESULT (fv.fm._plGo); rc 1 with a RESULT: a box says it; else nothing. Nothing
# is ever run there
fv.fm._enter() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_ld=__FMFV_${1}_ld __fvm_md=__FMFV_${1}_mode
    local __fvm_e __fvm_x __fvm_d REPLY
    fv.fm._pull "$1"
    __fvm_e=${__fvm_or[${__FV_FM_FOC[$1]:-0}]-}
    if [[ -z $__fvm_e ]]; then return 0; fi   # (a root whose entries are all hidden: no row, and kd[] would read entry 0)
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then
        # (before anything that stats a name or looks at a kind)
        if fv.fm._isUp "$1" "$__fvm_e"; then
            if [ "$2" = 1 ]; then fv.fm._up "$1"; fi
            return 0
        fi
        local __fvm_s=0 RESULT REPLY
        __fvm_x=${__fvm_nm[__fvm_e]-}
        fv.fm._plCall "${__FV_FM_PO[$1]}" Enter "${__FV_FM_PD[$1]-}" "$__fvm_x" || __fvm_s=$?
        __fvm_d=$RESULT
        if (( ! __fvm_s )); then fv.fm._plGo "$1" "$__fvm_d" '' down || :
        elif (( __fvm_s == 1 )) && [[ -n $__fvm_d ]]; then fv.fm._msg 'Cannot enter %s: %s' "${__fvm_x//[[:cntrl:]]/?}" "$__fvm_d"; fi
        return 0
    fi
    if [ "$2" = 1 ] && [ "${__fvm_kd[__fvm_e]-}" = f ]; then fv.fm._det "$1" "$__fvm_e"; fi
    __fvm_x=${__fvm_md[__fvm_e]-}
    if fv.fm._isUp "$1" "$__fvm_e"; then
        if [ "$2" = 1 ]; then fv.fm._up "$1"; fi
    elif [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then
        fv.fm._epath "$1" "$__fvm_e" || return 0
        fv.fm._abs "$REPLY"
        fv.fm._go "$1" "$REPLY" || :
    elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then
        if [ "$2" = 1 ]; then fv.fm._msg 'Cannot open %s: the link points to nothing' "${__fvm_nm[__fvm_e]}"; fi
    elif [[ ${__fvm_kd[__fvm_e]-} == [fl] ]] && fv.fm._plOf "${__fvm_nm[__fvm_e]}" "$2"; then
        __fvm_d=$REPLY
        fv.fm._epath "$1" "$__fvm_e" || return 0
        # (a link to a fifo is no file either)
        if [ "${__fvm_kd[__fvm_e]}" = l ] && ! [[ -f $REPLY ]]; then return 0; fi
        fv.fm._abs "$REPLY"
        fv.fm._plOpen "$1" "$__fvm_d" "$REPLY" || :
    elif [ "$2" = 1 ] && [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_x != *[!01234567]* && ${#__fvm_x} -le 6 ]] && (( 8#${__fvm_x:-0} & 8#111 )); then
        # (an executable, stage 11: `./NAME` run as a command, into the history)
        printf -v __fvm_d './%q' "${__fvm_nm[__fvm_e]}"
        fv.fm._cmAdd "$__fvm_d"
        fv.fm._exec "$1" "${__FV_FM_D[$1]}" "$__fvm_d"
    fi
    return 0
}

# fv.fm._up N — panel N one folder up (in the path: a link's parent is the
# folder that holds the link), the focus on the folder we came from; nothing
# in a root. A plugin's panel: the plugin's Up says where: rc 0 the place of
# RESULT (fv.fm._plGo); rc 1 out to the base folder (fv.fm._leave), after a box
# when there is a RESULT; in both the focus on the entry of REPLY; rc 2: nothing
fv.fm._up() {
    local __fvm_d=${__FV_FM_D[$1]} __fvm_n
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then
        local __fvm_s=0 RESULT REPLY
        fv.fm._plCall "${__FV_FM_PO[$1]}" Up "${__FV_FM_PD[$1]-}" || __fvm_s=$?
        __fvm_d=$RESULT __fvm_n=$REPLY
        if (( ! __fvm_s )); then fv.fm._plGo "$1" "$__fvm_d" "$__fvm_n" up || :
        elif (( __fvm_s == 1 )); then
            if [[ -n $__fvm_d ]]; then fv.fm._msg 'Leaving %s: %s' "${__FV_FM_PL[$1]}" "$__fvm_d"; fi
            fv.fm._leave "$1" "$__fvm_n" || :
        fi
        return 0
    fi
    if tpath.isRoot "$__fvm_d"; then return 0; fi
    __fvm_n=${__fvm_d##*/}
    __fvm_d=${__fvm_d%/*}
    fv.fm._abs "${__fvm_d:-/}"
    fv.fm._go "$1" "$REPLY" "$__fvm_n" || :
}

# fv.fm._climb N DIR — DIR cannot be read: panel N goes to its nearest parent
# that can be, the focus on the folder we came from; none (not even the root):
# the message box, the panel as it was, rc 1
fv.fm._climb() {
    local __fvm_d=$2 __fvm_n
    until tpath.isRoot "$__fvm_d"; do
        __fvm_n=${__fvm_d##*/}
        __fvm_d=${__fvm_d%/*}
        fv.fm._abs "${__fvm_d:-/}"
        __fvm_d=$REPLY
        # (not gone there by the user: nothing recorded, the place held stays)
        if fv.fm._load "$1" "$__fvm_d" '' "$__fvm_n"; then __FV_FM_RCW[$1]=jump __FV_FM_RCD[$1]=''; return 0; fi
    done
    fv.fm._cannot "$__fvm_d"
    return 1
}

# fv.fm._leave N [ENTRY] — out of a plugin: the base folder is loaded, the focus
# on ENTRY; it cannot be read: fv.fm._climb. The plugin's place left is recorded
# with its title, by a jump ("places" below). rc 1: no folder can be read, the
# panel as it was, nothing recorded. Not a plugin's panel: nothing
fv.fm._leave() {
    local __fvm_b __fvm_o __fvm_w __fvm_l REPLY
    if [[ -z ${__FV_FM_PL[$1]-} ]]; then return 0; fi
    # (all of the place, before the load takes it)
    fv.fm._place "$1"
    __fvm_o=$REPLY __fvm_l=${__FV_FM_PT[$1]-}
    fv.fm._rcAt "$1"
    __fvm_w=$REPLY
    fv.fm._base "$1"
    __fvm_b=$REPLY
    fv.fm._load "$1" "$__fvm_b" '' "${2-}" || fv.fm._climb "$1" "$__fvm_b" || return 1
    fv.fm._rcLeft "$1" "$__fvm_o" "$__fvm_w" "$__fvm_l" jump
}

# fv.fm._reread N — Ctrl+R: fv.fm._refresh; the folder cannot be read now
# (gone, or no permission): fv.fm._climb. A plugin's panel is not read (no
# reading behind the user's back: a command, F5 to F8 and the end of a job call
# this; what the user asks for is fv.fm._again): rows, focus and marks stay, the
# mini status is drawn (it may hold a command's status)
fv.fm._reread() {
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._qsBar "$1"; return 0; fi
    if fv.fm._refresh "$1"; then return 0; fi
    fv.fm._climb "$1" "${__FV_FM_D[$1]}" || :
}

# fv.fm._again N — the user asks for panel N to be read again (Ctrl+R, the
# menu's Read again): a plugin's panel by fv.fm._plFresh, else fv.fm._reread
fv.fm._again() {
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._plFresh "$1"
    else fv.fm._reread "$1"; fi
}

# ---- plugins (stage P1b, plan docs/dev/fm/plugins/PLAN.md §3.3, §3.5) -----------------
# A panel is given to a plugin (fv.fm._plOpen) and taken back (fv.fm._load, by
# which every way to a folder goes). A failure on the way leaves the panel as it
# was and nothing open behind.

# fv.fm._plDo CMD ARG... — a plugin's code run: IFS as at the start, its `set`
# options its own, stdin, stdout and stderr /dev/null (kfm reads and draws by
# descriptors of its own), a func read by `$( )` as well as by $RESULT
# (__kk_return_silent=0, whatever the callers have set). rc, RESULT and REPLY are
# CMD's. An expansion error or a readonly variable set makes bash leave every
# function up to the nearest eval, which is here (without it: up to the top level,
# the end of kfm): rc 1, RESULT says so, the frames of the members left are taken
# off kklass's stack, and the top view is put back (the box of a job that was up
# is deleted by then, and execView had not come to restore it)
fv.fm._plDo() {
    local -
    local __fvm_ds='' __fvm_df=${#__KLIB_FRAME_STACK[@]} __fvm_tv=${__FV_VW_TOPVIEW-} IFS=$' \t\n' __kk_return_silent=0
    eval '"$@" </dev/null >/dev/null 2>&1 && __fvm_ds=0 || __fvm_ds=$?' || :
    # (also with rc 0: what the member holds bash's own error in)
    __FV_VW_TOPVIEW=$__fvm_tv
    if [[ -n $__fvm_ds ]]; then return "$__fvm_ds"; fi
    if (( ! __fvm_df )); then kk.frameReset; fi
    while (( ${#__KLIB_FRAME_STACK[@]} > __fvm_df )); do kv.framePop >/dev/null; done
    RESULT='an error in the plugin' REPLY=''
    return 1
}

# fv.fm._plCall OBJECT MEMBER ARG... — the only way kfm calls a member
# (fv.fm._plDo): RESULT and REPLY emptied before. rc the member's 0 or 2, a 3 of Put and Pack, else 1;
# its RESULT and REPLY, but a RESULT with rc not 0 (a reason, for a box) cut to
# 1000 characters. When no job was open before, what the member has left of
# one is ended, its box too. The user has cancelled a job of the call (PLX): rc 2
# whatever the member returned, and PLR says whether that was 0 (`0`, else `1`;
# '' no such cancel). PLX (the call's cancel) and PLJ (the number of its job) are
# the caller's again at its end
fv.fm._plCall() {
    local __fvm_o=$1 __fvm_m=$2 __fvm_s=0 __fvm_j=0 __fvm_r __fvm_y IFS=$' \t\n'
    shift 2
    if ! tjob.isOpen; then __fvm_j=1; fi
    # (the marks are a call's own: a call inside a member gives the outer one's back)
    local __fvm_px=$__FV_FM_PLX __fvm_pj=$__FV_FM_PLJ
    RESULT='' REPLY='' __FV_FM_PLX='' __FV_FM_PLJ=''
    fv.fm._plDo "$__fvm_o.$__fvm_m" "$@" || __fvm_s=$?
    if (( __fvm_j )); then
        __fvm_r=${RESULT-} __fvm_y=${REPLY-}
        fv.fm.jobEnd || :
        # (the member's own tjob.end leaves the box on the desktop, where it takes
        # the keys; jobEnd does nothing then)
        fv.fm._jbox0
        RESULT=$__fvm_r REPLY=$__fvm_y
    fi
    __FV_FM_PLR=''
    if [[ -n $__FV_FM_PLX ]]; then __FV_FM_PLR=$(( __fvm_s != 0 )) __fvm_s=2; fi
    __FV_FM_PLX=$__fvm_px __FV_FM_PLJ=$__fvm_pj
    if (( __fvm_s && __fvm_s != 2 )) && ! [ "$__fvm_m$__fvm_s" = Put3 ] && ! [ "$__fvm_m$__fvm_s" = Pack3 ]; then __fvm_s=1; fi
    # (a box of 20 KB takes seconds)
    if (( __fvm_s )); then __fvm_r=${RESULT-}; RESULT=${__fvm_r:0:1000}; fi
    return "$__fvm_s"
}

# fv.fm._plLoad NAME [quiet] — rc 0: the class of the plugin NAME is there, its unit
# loaded now when it was not (the loader's messages kept off the screen); rc 1: a
# message box (quiet: none). The loader is asked each time: the class alone may be what a unit
# left that failed after it
fv.fm._plLoad() {
    local __fvm_u=${__FV_FM_PLU[$1]-} __fvm_c=${__FV_FM_PLC[$1]-} IFS=$' \t\n'
    local __kk_return_silent=1
    if [[ -n $__fvm_u && -n $__fvm_c ]] && fv.fm._plDo kk.uses "$__fvm_u" && declare -F -- "$__fvm_c.new" >/dev/null; then return 0; fi
    if [[ -z ${2-} ]]; then fv.fm._msg 'Cannot load the plugin %s (%s)' "$1" "$__fvm_u"; fi
    return 1
}

# fv.fm._plOf NAME IN — rc 0, REPLY = the plugin that opens a file called NAME: with IN 1
# (Enter) by the ending, in any letters (PLE), else the one that looks at contents
# (PLA). rc 1: none
fv.fm._plOf() {
    if ! [ "$2" = 1 ]; then REPLY=$__FV_FM_PLA; [[ -n $REPLY ]]; return; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_g __fvm_x __fvm_n=${1,,} IFS=' '
    for __fvm_g in "${!__FV_FM_PLE[@]}"; do
        for __fvm_x in ${__FV_FM_PLE[$__fvm_g]}; do
            if [[ $__fvm_n == *"$__fvm_x" ]]; then REPLY=$__fvm_g; return 0; fi
        done
    done
    return 1
}

# fv.fm._plLine TEXT — rc 0: TEXT holds no control character
fv.fm._plLine() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    [[ $1 != *[[:cntrl:]]* ]]
}

# fv.fm._plOpen N NAME DATA [ENTRY] — panel N shows what the plugin NAME gives
# for DATA, the focus on ENTRY: a new object, Open, fv.fm._plShow; then the
# place left is recorded (by a jump) and the panel's old object closed. rc 0; 1 (a message
# box said why), 2 (the user's Esc): the panel as it was, the new object gone
fv.fm._plOpen() {
    local __fvm_n=$1 __fvm_g=$2 __fvm_dt=$3 __fvm_ds=${3//[[:cntrl:]]/?} __fvm_en=${4-} __fvm_o __fvm_oo __fvm_ow __fvm_oe __fvm_ol __fvm_pl __fvm_b \
        __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    # (what the panel shows, asked before anything changes it)
    __fvm_oo=${__FV_FM_PO[__fvm_n]-} __fvm_ol=${__FV_FM_PT[__fvm_n]-}
    fv.fm._place "$__fvm_n"
    __fvm_ow=$REPLY
    fv.fm._rcAt "$__fvm_n"
    __fvm_oe=$REPLY
    fv.fm._plLoad "$__fvm_g" || return 1
    fv.fm._plNew "$__fvm_g" "$__fvm_dt" || __fvm_s=$?
    if (( __fvm_s )); then
        if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot open %s:%s: %s' "$__fvm_g" "$__fvm_ds" "$REPLY"; fi
        return "$__fvm_s"
    fi
    if fv.fm._isAbs "$__fvm_b" && [[ -d $__fvm_b ]]; then fv.fm._abs "$__fvm_b"
    else fv.fm._base "$__fvm_n"; fi
    __fvm_b=$REPLY
    fv.fm._plShow "$__fvm_n" "$__fvm_o" "$__fvm_pl" "$__fvm_b" "$__fvm_en" || __fvm_s=$?
    if (( __fvm_s )); then
        fv.fm._plClose "$__fvm_o"
        if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot read %s:%s: %s' "$__fvm_g" "$__fvm_pl" "${REPLY:-no reason given}"; fi
        return "$__fvm_s"
    fi
    fv.fm._place "$__fvm_n"
    if [[ -n $__fvm_ow ]] && ! [ "$__fvm_ow" = "$REPLY" ]; then fv.fm._rcLeft "$__fvm_n" "$__fvm_ow" "$__fvm_oe" "$__fvm_ol" jump; fi
    if [[ -n $__fvm_oo ]]; then fv.fm._plClose "$__fvm_oo"; fi
    return 0
}

# fv.fm._plMake NAME — the caller's __fvm_o = a new object of the plugin NAME, loaded; not opened. rc 1, REPLY = the reason
fv.fm._plMake() {
    # (K only grows: there are two objects of a panel for a while, Ctrl+U moves
    # them, and a name used twice would take the first one's place)
    __FV_FM_PLK=$(( __FV_FM_PLK + 1 ))
    if ! fv.fm._plDo fv.views._newReserved '' "fmplug$__FV_FM_PLK" "${__FV_FM_PLC[$1]}"; then REPLY='the plugin cannot be made'; return 1; fi
    __fvm_o=$RESULT
}

# fv.fm._plNew NAME DATA — a new object of the plugin NAME (fv.fm._plLoad: loaded) opened for DATA, its Source's rows
# made; the caller's __fvm_o = the object, _pl = its place, _b = the REPLY of `Open`. Shown nowhere:
# fv.fm._plClose ends it. rc 1 and REPLY = the reason, 2 the user's Esc: the object is gone
fv.fm._plNew() {
    local __fvm_s=0 __fvm_r
    fv.fm._plMake "$1" || return 1
    fv.fm._plCall "$__fvm_o" Open "$2" || __fvm_s=$?
    if (( __fvm_s )); then
        # (never opened: no Close. But an Esc in the job of an Open that returned 0:
        # something is open then)
        if (( __fvm_s == 2 )) && [ "$__FV_FM_PLR" = 0 ]; then
            __FV_FM_PLO[$__fvm_o]=$1
            fv.fm._plClose "$__fvm_o"
            return 2
        fi
        __fvm_r=$RESULT
        fv.fm._plDo "$__fvm_o.delete" || :
        REPLY=${__fvm_r:-no reason given}
        return "$__fvm_s"
    fi
    __fvm_pl=${RESULT:-$2} __fvm_b=$REPLY
    __FV_FM_PLO[$__fvm_o]=$1
    if ! fv.fm._plLine "$__fvm_pl"; then
        fv.fm._plClose "$__fvm_o"
        REPLY='its place is not one line of text'
        return 1
    fi
    fv.fm._srcSet "$__fvm_o" || __fvm_s=$?
    if (( __fvm_s )); then fv.fm._plClose "$__fvm_o"; fi
    return "$__fvm_s"
}

# fv.fm._plRead OBJECT PLACE [fresh] — the listing of PLACE read into kfm's own arrays __FMPL_... and looked at. rc 1 and
# REPLY = the reason ('' none given), 2 the user's Esc; the caller unsets the arrays in any case
fv.fm._plRead() {
    local -
    set +u   # (a plugin may unset an array it does not fill)
    local __fvm_s=0
    unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
    declare -ga __FMPL_name=() __FMPL_kind=() __FMPL_size=() __FMPL_mtime=() __FMPL_mode=() __FMPL_ld=()
    fv.fm._plCall "$1" Read "$2" __FMPL ${3:+"$3"} || __fvm_s=$?
    if (( __fvm_s == 1 )); then REPLY=$RESULT
    elif (( ! __fvm_s )) && fv.fm._plBad __FMPL; then __fvm_s=1; fi
    return "$__fvm_s"
}

# fv.fm._plShow N OBJECT PLACE BASE [ENTRY [fresh|keep]] — panel N shows PLACE of the
# open OBJECT, BASE its real folder: Read into arrays of kfm's own, the look at
# them, Title, and only then is the panel taken over. Closes nothing. rc 1 and
# REPLY = the reason, 2 the user's Esc: the panel as it was. `fresh` (ENTRY is
# not looked at): the same place read again, Read is told so; as fv.fm._refresh
# does, the marks stay on the names still shown, the focus on its name (gone:
# the same row, clamped), the top row at the same distance above it. `keep`: the same, but
# Read is not told so (the plugin itself has changed the place)
fv.fm._plShow() {
    local -
    set +u   # (a plugin may unset an array it does not fill)
    local __fvm_n=$1 __fvm_o=$2 __fvm_pl=$3 __fvm_b=$4 __fvm_en=${5-} __fvm_g __fvm_t='' __fvm_why='' __fvm_s=0 __fvm_i IFS=$' \t\n'
    local __fvm_fr=''
    if [[ ${6-} == fresh || ${6-} == keep ]]; then __fvm_fr=$6; fi
    __fvm_g=${__FV_FM_PLO[$__fvm_o]-}
    fv.fm._plRead "$__fvm_o" "$__fvm_pl" "${__fvm_fr#keep}" || __fvm_s=$?
    if (( __fvm_s )); then __fvm_why=$REPLY
    else
        fv.fm._plCall "$__fvm_o" Title "$__fvm_pl" || __fvm_s=$?
        if (( __fvm_s )); then __fvm_why=$RESULT; else __fvm_t=${RESULT:-$__fvm_g:$__fvm_pl}; fi
    fi
    if (( __fvm_s )); then
        unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
        REPLY=$__fvm_why
        return "$__fvm_s"
    fi
    local __fvm_p=__FMFV_$__fvm_n
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_sz=${__fvm_p}_size __fvm_tm=${__fvm_p}_mtime \
        __fvm_md=${__fvm_p}_mode __fvm_ld=${__fvm_p}_ld __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn __fvm_mk=${__fvm_p}_mk \
        __fvm_fs=${__fvm_p}_fsz __fvm_fd=${__fvm_p}_fdt __fvm_fn=${__fvm_p}_fnm __fvm_ds=${__fvm_p}_dsz __fvm_ma=${__fvm_p}_marks
    if [[ -n $__fvm_fr ]]; then
        # (the focused name, before the rows go)
        fv.fm._pull "$__fvm_n"
        __fvm_en=${__fvm_dn[${__FV_FM_FOC[__fvm_n]:-0}]-}
    fi
    __fvm_nm=("${__FMPL_name[@]}") __fvm_kd=("${__FMPL_kind[@]}") __fvm_sz=("${__FMPL_size[@]}") __fvm_tm=("${__FMPL_mtime[@]}")
    __fvm_md=("${__FMPL_mode[@]}") __fvm_ld=()
    for __fvm_i in "${!__FMPL_ld[@]}"; do __fvm_ld[__fvm_i]=${__FMPL_ld[__fvm_i]}; done
    unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
    __FV_FM_UP[__fvm_n]=${#__fvm_nm[@]}
    __fvm_nm+=(..) __fvm_kd+=(d) __fvm_sz+=('') __fvm_tm+=('') __fvm_md+=('')
    __fvm_or=() __fvm_dn=() __fvm_mk=() __fvm_fs=() __fvm_fd=() __fvm_fn=() __fvm_ds=()
    fv.fm._base "$__fvm_n"
    if [[ -n ${__FV_FM_D[__fvm_n]-} ]] && ! [ "$REPLY" = "$__fvm_b" ]; then __FV_FM_OLD[__fvm_n]=$REPLY; fi
    __FV_FM_PL[__fvm_n]=$__fvm_g __FV_FM_PO[__fvm_n]=$__fvm_o __FV_FM_PD[__fvm_n]=$__fvm_pl __FV_FM_PT[__fvm_n]=$__fvm_t
    __FV_FM_BASE[__fvm_n]=$__fvm_b __FV_FM_D[__fvm_n]=/dev/null/$__fvm_g
    printf -v "${__fvm_p}_dir" '%s' "/dev/null/$__fvm_g"
    # (never a quick listing, nothing of a folder's)
    __FV_FM_LZ[__fvm_n]=0 __FV_FM_LZK[__fvm_n]='' __FV_FM_LZS[__fvm_n]=0 __FV_FM_LNG[__fvm_n]=1
    __FV_FM_INC[__fvm_n]=0 __FV_FM_FOLD[__fvm_n]=0 __FV_FM_KK[__fvm_n]=''
    if [[ -z $__fvm_fr ]]; then __fvm_ma=(); __FV_FM_FOC[__fvm_n]=0 __FV_FM_TOP[__fvm_n]=0; fi
    fv.fm._view "$__fvm_n" "$__fvm_en"
    if [[ -z $__fvm_fr && -n $__fvm_en ]]; then fv.fm._center "$__fvm_n"; fi
    fv.fm._push "$__fvm_n"
}

# fv.fm._plGo N PLACE [ENTRY [WAY]] — panel N, a plugin's, shows another PLACE of
# the object it has, the focus on ENTRY (fv.fm._plShow; the base folder stays);
# the place left is recorded, come from by WAY: down (the plugin's Enter), up
# (its Up), else jump (the texts of a plugin's places say nothing). rc 0; 1 (a
# box said why), 2 (the user's Esc, no box): the panel as it was, nothing
# recorded. Nothing is closed in either case
fv.fm._plGo() {
    local __fvm_n=$1 __fvm_pl=$2 __fvm_en=${3-} __fvm_wy=${4:-jump} __fvm_g __fvm_ow __fvm_oe __fvm_ol __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    __fvm_g=${__FV_FM_PL[__fvm_n]}
    if ! fv.fm._plLine "$__fvm_pl"; then
        fv.fm._msg 'Cannot read %s: its place is not one line of text' "$__fvm_g"
        return 1
    fi
    fv.fm._place "$__fvm_n"
    __fvm_ow=$REPLY __fvm_ol=${__FV_FM_PT[__fvm_n]-}
    fv.fm._rcAt "$__fvm_n"
    __fvm_oe=$REPLY
    fv.fm._plShow "$__fvm_n" "${__FV_FM_PO[__fvm_n]}" "$__fvm_pl" "${__FV_FM_BASE[__fvm_n]}" "$__fvm_en" || __fvm_s=$?
    if (( __fvm_s )); then
        if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot read %s:%s: %s' "$__fvm_g" "$__fvm_pl" "${REPLY:-no reason given}"; fi
        return "$__fvm_s"
    fi
    fv.fm._place "$__fvm_n"
    if ! [ "$__fvm_ow" = "$REPLY" ]; then fv.fm._rcLeft "$__fvm_n" "$__fvm_ow" "$__fvm_oe" "$__fvm_ol" "$__fvm_wy"; fi
    return 0
}

# fv.fm._plFresh N — panel N, a plugin's, reads its place again (`fresh`:
# fv.fm._plShow). It cannot: a box; the user's Esc: none; in both the rows, the
# focus and the marks stay. The place is the same: nothing is recorded
fv.fm._plFresh() {
    local __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    fv.fm._plShow "$1" "${__FV_FM_PO[$1]}" "${__FV_FM_PD[$1]-}" "${__FV_FM_BASE[$1]}" '' fresh || __fvm_s=$?
    if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot read %s:%s: %s' "${__FV_FM_PL[$1]}" "${__FV_FM_PD[$1]-}" "${REPLY:-no reason given}"; fi
    return 0
}

# fv.fm._plDone N — the plugin of panel N has changed something in its place (fv.fm._plAct): panel N is
# read again, and the other one, when it shows the same file or is a folder's (the file has another
# size now). The user has asked for nothing else, so no place is recorded
fv.fm._plDone() {
    fv.fm._plStill "$1" keep
    if [[ -z ${__FV_FM_PL[1 - $1]-} ]]; then fv.fm._reread "$(( 1 - $1 ))"
    elif fv.fm._plSame "$1"; then fv.fm._plStill "$(( 1 - $1 ))" fresh; fi
}

# fv.fm._plSame N — rc 0: the plugins of the two panels stand on one file (the rows of fv.fm._srcSet), or the
# other one serves panel N's place too
fv.fm._plSame() {
    local __fvm_a=${__FV_FM_PO[$1]} __fvm_b=${__FV_FM_PO[1 - $1]} __fvm_i __fvm_j RESULT REPLY
    for __fvm_i in "${!__FV_FM_SRO[@]}"; do
        if ! [ "${__FV_FM_SRO[__fvm_i]}${__FV_FM_SRK[__fvm_i]}" = "${__fvm_a}f" ]; then continue; fi
        for __fvm_j in "${!__FV_FM_SRO[@]}"; do
            if [ "${__FV_FM_SRO[__fvm_j]}${__FV_FM_SRK[__fvm_j]}" = "${__fvm_b}f" ] && [[ ${__FV_FM_SRP[__fvm_i]} -ef ${__FV_FM_SRP[__fvm_j]} ]]; then return 0; fi
        done
    done
    [ "${__FV_FM_PL[0]}" = "${__FV_FM_PL[1]}" ] && fv.fm._plCall "$__fvm_b" Has "${__FV_FM_PD[$1]-}"
}

# fv.fm._plStill N WAY — panel N, a plugin's, reads its place again (fv.fm._plShow's `fresh` or `keep`); the
# place is gone: the nearest one above it that is there (the plugin's Up), as fv.fm._climb does for
# folders. None: a box, the panel as it was; the user's Esc: no box
fv.fm._plStill() {
    local __fvm_o=${__FV_FM_PO[$1]} __fvm_p=${__FV_FM_PD[$1]-} __fvm_w __fvm_s=0 __fvm_e='' __fvm_i RESULT REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    fv.fm._plShow "$1" "$__fvm_o" "$__fvm_p" "${__FV_FM_BASE[$1]}" '' "$2" || __fvm_s=$?
    if (( __fvm_s != 1 )); then return 0; fi
    __fvm_w=$REPLY
    # (a plugin whose Up never ends ends here)
    for (( __fvm_i = 0; __fvm_i < 1000; __fvm_i++ )); do
        __fvm_s=0
        fv.fm._plCall "$__fvm_o" Up "$__fvm_p" || break
        __fvm_p=$RESULT __fvm_e=$REPLY
        fv.fm._plLine "$__fvm_p" || break
        fv.fm._plShow "$1" "$__fvm_o" "$__fvm_p" "${__FV_FM_BASE[$1]}" "$__fvm_e" || __fvm_s=$?
        if (( __fvm_s == 2 )); then return 0; fi
        if (( ! __fvm_s )); then __FV_FM_RCW[$1]=jump __FV_FM_RCD[$1]=''; return 0; fi
    done
    fv.fm._msg 'Cannot read %s:%s: %s' "${__FV_FM_PL[$1]}" "${__FV_FM_PD[$1]-}" "${__fvm_w:-no reason given}"
}

# fv.fm._plName TEXT — rc 0 and REPLY = NAME: TEXT begins with `NAME:` and NAME
# is a plugin of the registry. Else rc 1, REPLY as it was
fv.fm._plName() {
    local __fvm_g=${1%%:*}
    [[ $1 == *:* ]] || return 1
    # (only a name of the right shape becomes a subscript)
    fv.fm._nameOk "$__fvm_g" && [[ -n ${__FV_FM_PLC[$__fvm_g]-} ]] || return 1
    REPLY=$__fvm_g
}

# fv.fm._plBad PREFIX — rc 0: the listing in PREFIX_name ... PREFIX_ld is
# refused, REPLY = why (the first kind of fault, never a name); rc 1: it is right.
# name kind size mtime mode: as many, without holes. A name is not '', `.` or
# `..` and has no `/`; a kind is f d l o; a size is '' or up to 18 digits without
# a leading 0, a time the same with a `-` in front allowed; a mode is '' or 1 to 6
# octal digits; ld: '', 1 or 2, set for links only. No loop over the entries: the
# elements joined are tested as one text (one walk over the links, for ld); no
# `${x//...}` over such a text, which takes seconds for 20000 entries
fv.fm._plBad() {
    # (a `[[ == ]]` under the caller's nocasematch would take F for f)
    if shopt -q nocasematch; then
        local __fvm_c=0
        shopt -u nocasematch
        fv.fm._plBad "$1" || __fvm_c=$?
        shopt -s nocasematch
        return "$__fvm_c"
    fi
    local -
    set +u
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=${1}_name __fvm_kd=${1}_kind __fvm_sz=${1}_size __fvm_tm=${1}_mtime __fvm_md=${1}_mode __fvm_ld=${1}_ld
    local __fvm_n=${#__fvm_nm[@]} __fvm_k __fvm_j __fvm_i __fvm_x IFS=' '
    local __fvm_d='[0123456789]'
    __fvm_k=${!__fvm_nm[*]}
    REPLY='the lists of its entries do not fit each other'
    if (( __fvm_n )) && [[ ${__fvm_k##* } != "$(( __fvm_n - 1 ))" ]]; then return 0; fi
    [[ ${!__fvm_kd[*]} == "$__fvm_k" && ${!__fvm_sz[*]} == "$__fvm_k" && ${!__fvm_tm[*]} == "$__fvm_k" && ${!__fvm_md[*]} == "$__fvm_k" ]] || return 0
    __fvm_x=${!__fvm_ld[*]}
    if [[ -n $__fvm_x ]] && (( ${__fvm_x##* } >= __fvm_n )); then return 0; fi
    REPLY=''
    (( __fvm_n )) || return 1
    IFS=''
    if [[ ${__fvm_nm[*]} == */* ]]; then REPLY="an entry's name has a /"; return 0; fi
    IFS=/
    __fvm_j="/${__fvm_nm[*]}/"
    if [[ $__fvm_j == *//* ]]; then REPLY='an entry has no name'; return 0; fi
    if [[ $__fvm_j == */./* || $__fvm_j == */../* ]]; then REPLY='an entry is called . or ..'; return 0; fi
    # (one letter each: as long as that, and no two `/` side by side)
    __fvm_j="/${__fvm_kd[*]}/"
    if (( ${#__fvm_j} != 2 * __fvm_n + 1 )) || [[ $__fvm_j == *[!/fdlo]* || $__fvm_j == *//* ]]; then
        REPLY="an entry's kind is not f, d, l or o"
        return 0
    fi
    printf -v __fvm_x '%19s' ''
    __fvm_x=${__fvm_x// /$__fvm_d}   # (19 digits in a row)
    IFS=''
    __fvm_j=${__fvm_sz[*]}
    IFS=/
    __fvm_k="/${__fvm_sz[*]}/"
    if [[ $__fvm_j == *[!0123456789]* || $__fvm_k == */0[0123456789]* || $__fvm_k == *$__fvm_x* ]]; then
        REPLY="an entry's size is not a number"
        return 0
    fi
    IFS=''
    __fvm_j=${__fvm_tm[*]}
    IFS=/
    __fvm_k="/${__fvm_tm[*]}/"
    # (a `-` only in front, and a digit behind it)
    if [[ $__fvm_j == *[!-0123456789]* || $__fvm_k == *[!/]-* || $__fvm_k == *-/* || $__fvm_k == */0[0123456789]* \
        || $__fvm_k == */-0[0123456789]* || $__fvm_k == *$__fvm_x* ]]; then
        REPLY="an entry's time is not a number"
        return 0
    fi
    IFS=''
    __fvm_j=${__fvm_md[*]}
    IFS=/
    __fvm_k="/${__fvm_md[*]}/"
    if [[ $__fvm_j == *[!01234567]* || $__fvm_k == *[!/][!/][!/][!/][!/][!/][!/]* ]]; then
        REPLY="an entry's mode is not octal"
        return 0
    fi
    for __fvm_i in "${!__fvm_ld[@]}"; do
        __fvm_j=${__fvm_ld[__fvm_i]}
        if [[ -z $__fvm_j ]] || { [[ $__fvm_j == [12] && ${__fvm_kd[__fvm_i]} == l ]]; }; then continue; fi
        REPLY="an entry's link mark is wrong"
        return 0
    done
    return 1
}

# fv.fm._plClose OBJECT — Close of an open object, which is then forgotten and
# deleted; any other OBJECT: nothing. RESULT and REPLY kept
fv.fm._plClose() {
    [[ -n ${1-} && -n ${__FV_FM_PLO[$1]+x} ]] || return 0
    local __fvm_o=$1 __fvm_r=${RESULT-} __fvm_y=${REPLY-} IFS=$' \t\n'
    local __kk_return_silent=1
    fv.fm._srcDrop "$__fvm_o"
    fv.fm._plCall "$__fvm_o" Close || :
    unset '__FV_FM_PLO[$__fvm_o]'
    fv.fm._plDo "$__fvm_o.delete" || :
    RESULT=$__fvm_r REPLY=$__fvm_y
}

# ---- the file a plugin stands on (stage P2b, plan docs/dev/fm/plugins/PLAN.md §3.4) -----
# An open object may stand on a real file (`Source`). While it is open, kfm's
# own copy, move, rename and delete never replace, move or remove that file
# (by any of its names), a folder that holds it, or a folder or link of the
# text of its path or of a link that names it. The rows, for all open objects:
#   __FV_FM_SRP  a path to protect; '': not everything above the file is known
#   __FV_FM_SRK  f the file or a link that leads to it, d a folder above, or a
#                link to one
#   __FV_FM_SRO  the object
# Made by fv.fm._srcSet after `Open`, taken by fv.fm._srcDrop at the close;
# asked by fv.fm._srcHit (fv.fm._delChk, _mvChk, _cfQ, _srcStop)

# fv.fm._srcSet OBJECT — asks OBJECT for its Source and makes the rows of that
# file: rc 0 ('': none). rc 1, REPLY = why not, and no row; rc 2 (the user's Esc,
# or Source says 2): no row, nothing to say. The path is taken as
# given, not by fv.fm._abs (which takes `..` by the text where the system takes
# it physically after a link), and followed while it is a link: one fork for
# each link, none for a plain file
fv.fm._srcSet() {
    local __fvm_o=$1 __fvm_t __fvm_p __fvm_x __fvm_n=0 __fvm_s=0 RESULT='' IFS=$' \t\n'
    local __kk_return_silent=1
    local -a __fvm_c=()
    fv.fm._plCall "$__fvm_o" Source || __fvm_s=$?
    if (( __fvm_s == 2 )); then REPLY=''; return 2; fi
    if (( __fvm_s )); then REPLY=${RESULT:-the plugin does not name its file}; return 1; fi
    __fvm_t=$RESULT REPLY=''
    if [[ -z $__fvm_t ]]; then return 0; fi
    if ! fv.fm._isAbs "$__fvm_t"; then REPLY='it does not name its file by a full path'; return 1; fi
    if ! [[ -f $__fvm_t ]]; then REPLY='its file is not there'; return 1; fi
    __fvm_p=$__fvm_t
    __fvm_c[0]=$__fvm_p
    while [[ -L $__fvm_p ]]; do
        __fvm_n=$(( __fvm_n + 1 )) __fvm_x=''
        if (( __fvm_n <= 40 )); then
            # (-n, as tlinefile._put: a line feed at the end of a target is kept)
            __fvm_x=$(command readlink -n -- "$__fvm_p" </dev/null 2>/dev/null && printf x) || __fvm_x=''
            __fvm_x=${__fvm_x%x}
        fi
        if [[ -z $__fvm_x ]]; then REPLY='its file is not there'; return 1; fi
        if ! fv.fm._isAbs "$__fvm_x"; then __fvm_x=${__fvm_p%/*}/$__fvm_x; fi
        __fvm_p=$__fvm_x
        __fvm_c+=("$__fvm_p")
    done
    for __fvm_p in "${__fvm_c[@]}"; do
        # (not the same file: bash takes `..` by the text on a `C:/` path)
        if [[ $__fvm_p -ef $__fvm_t ]]; then fv.fm._srcFile "$__fvm_o" "$__fvm_p"
        else fv.fm._srcRow '' d "$__fvm_o"; fi
    done
    REPLY=''
}

# fv.fm._srcFile OBJECT PATH — the rows of PATH, one name of OBJECT's file: it,
# every folder of its text but the root, and the physical ancestors of its
# folder but the root (not reached: what was walked, and the row ''). No fork
fv.fm._srcFile() {
    local __fvm_f __fvm_d __fvm_r=0 RESULT=''
    local -a __fvm_a=()
    fv.fm._srcRow "$2" f "$1"
    fv.fm._mvDir "${2%/*}"
    __fvm_f=$REPLY __fvm_d=$REPLY
    # (a part that ends in `..` is a row like any other)
    while ! tpath.isRoot "$__fvm_d"; do
        __fvm_d=${__fvm_d%"${__fvm_d##*[!/]}"}
        fv.fm._srcRow "$__fvm_d" d "$1"
        fv.fm._mvDir "${__fvm_d%/*}"
        __fvm_d=$REPLY
    done
    tpath.physicalAncestors "$__fvm_f" __fvm_a || __fvm_r=$?
    # (the last one is the root: a link to it stays removable)
    if (( ! __fvm_r )); then unset '__fvm_a[${#__fvm_a[@]}-1]'; fi
    for __fvm_d in ${__fvm_a[@]+"${__fvm_a[@]}"}; do fv.fm._srcRow "$__fvm_d" d "$1"; done
    if (( __fvm_r )); then fv.fm._srcRow '' d "$1"; fi
}

# fv.fm._srcRow PATH KIND OBJECT — a row more; a folder that is no link and that
# OBJECT has a row of already (-ef) is not added, nor a second ''
fv.fm._srcRow() {
    local __fvm_i
    if [[ $2 == d && ! -L $1 ]]; then
        for __fvm_i in "${!__FV_FM_SRP[@]}"; do
            [[ ${__FV_FM_SRO[__fvm_i]} == "$3" && ${__FV_FM_SRK[__fvm_i]} == d ]] || continue
            if [[ $1 -ef ${__FV_FM_SRP[__fvm_i]} || -z $1 && -z ${__FV_FM_SRP[__fvm_i]} ]]; then return 0; fi
        done
    fi
    __FV_FM_SRP+=("$1") __FV_FM_SRK+=("$2") __FV_FM_SRO+=("$3")
}

# fv.fm._srcDrop OBJECT — its rows out, the arrays dense again
fv.fm._srcDrop() {
    local __fvm_i __fvm_n=0 __fvm_m=${#__FV_FM_SRO[@]}
    for (( __fvm_i = 0; __fvm_i < __fvm_m; __fvm_i++ )); do
        [[ ${__FV_FM_SRO[__fvm_i]} != "$1" ]] || continue
        __FV_FM_SRP[__fvm_n]=${__FV_FM_SRP[__fvm_i]} __FV_FM_SRK[__fvm_n]=${__FV_FM_SRK[__fvm_i]} __FV_FM_SRO[__fvm_n]=${__FV_FM_SRO[__fvm_i]}
        __fvm_n=$(( __fvm_n + 1 ))
    done
    for (( __fvm_i = __fvm_n; __fvm_i < __fvm_m; __fvm_i++ )); do
        unset "__FV_FM_SRP[$__fvm_i]" "__FV_FM_SRK[$__fvm_i]" "__FV_FM_SRO[$__fvm_i]"
    done
}

# fv.fm._srcHit PATH — rc 0: PATH must not be replaced, moved or removed, REPLY =
# the word (fv.fm._delWhy's): isopen, leads, hasopen, mayopen. rc 1: it may,
# REPLY kept. RESULT kept. No fork. Without rows one test of an empty array
fv.fm._srcHit() { (( ${#__FV_FM_SRP[@]} )) && fv.fm._srcFind "$1"; }

# fv.fm._srcFind PATH — fv.fm._srcHit's work. A link PATH loses only itself:
# only a row that is that very link (the folder and the name, for -ef follows
# links). Else the f rows, and for a folder the d rows and ''
fv.fm._srcFind() {
    local __fvm_i __fvm_p __fvm_a __fvm_b __fvm_m=''
    if [[ -L $1 ]]; then
        __fvm_a=${1##*/}
        for __fvm_i in "${!__FV_FM_SRP[@]}"; do
            __fvm_p=${__FV_FM_SRP[__fvm_i]} __fvm_b=${__FV_FM_SRP[__fvm_i]##*/}
            if [[ -L $__fvm_p && $1 -ef $__fvm_p && ${1%/*}/ -ef ${__fvm_p%/*}/ && ${__fvm_a,,} == "${__fvm_b,,}" ]]; then REPLY=leads; return 0; fi
        done
        return 1
    fi
    for __fvm_i in "${!__FV_FM_SRP[@]}"; do
        if [[ ${__FV_FM_SRK[__fvm_i]} == f && $1 -ef ${__FV_FM_SRP[__fvm_i]} ]]; then REPLY=isopen; return 0; fi
    done
    [[ -d $1 ]] || return 1
    for __fvm_i in "${!__FV_FM_SRP[@]}"; do
        [[ ${__FV_FM_SRK[__fvm_i]} == d ]] || continue
        if [[ -z ${__FV_FM_SRP[__fvm_i]} ]]; then __fvm_m=mayopen
        elif [[ $1 -ef ${__FV_FM_SRP[__fvm_i]} ]]; then REPLY=hasopen; return 0; fi
    done
    [[ -n $__fvm_m ]] || return 1
    REPLY=$__fvm_m
}

# fv.fm._srcStop N ENTRY VERB — F8, F6, Shift+F6 with one target, the entry of
# panel N, before any question: a plugin stands on it: rc 0, a box said why.
# Else rc 1
fv.fm._srcStop() {
    local __fvm_p __fvm_w
    fv.fm._epath "$1" "$2" || return 1
    __fvm_p=$REPLY
    fv.fm._srcHit "$__fvm_p" || return 1
    fv.fm._delWhy "$REPLY"
    __fvm_w=${REPLY#refused: }
    fv.fm._nm "${__fvm_p##*/}" 40
    fv.fm._msg 'Cannot %s %s: %s' "$3" "$REPLY" "$__fvm_w"
    return 0
}

# ---- the gate (stage P2a, plan docs/dev/fm/plugins/PLAN.md §3.4) ------------------------
# In a plugin's panel kfm's own code for view, edit, new file, new folder,
# delete, rename, count, copy, move and names on the command line never runs.
# GATE: what an event can turn into -> the action word, `skip` for what is no
# action. p: fv.fm._pAct's words, l: fv.fm._clRoute's, c: the commands (cut at
# the first `_`), a: the keys TFmApp.HandleEvent and fv.fm._qs take themselves
# (never asked; 057_Gate.sh). A new key, command or menu item needs its row: an
# event without one is refused in a plugin's panel
declare -gA __FV_FM_GATE=(
    [p:enter]=enter [p:into]=enter [p:dbl]=enter [p:up]=up
    [p:sel0]=mark [p:sel1]=mark [p:inv]=mark [p:space]=mark [p:rclick]=mark
    [p:reread]=list [p:swap]=list [p:dot]=list
    [p:drive0]=go [p:drive1]=go [p:book]=go [p:places]=go
    [p:stat]=count [p:drop]=skip
    [l:key]=line [l:paste]=line [l:clip]=line [l:cx]=line [l:old]=line [l:new]=line [l:list]=line [l:run]=line
    [l:p]=names [l:t]=names [l:P]=names [l:T]=names [l:drop]=skip [l:bad]=skip
    [c:cmFmView]=view [c:cmFmEdit]=edit [c:cmFmNew]=new [c:cmFmMkdir]=mkdir [c:cmFmDelete]=delete
    [c:cmFmCopy]=copyout [c:cmFmRenMov]=moveout [c:cmFmRename]=rename [c:cmFmUnpack]=unpack [c:cmFmPack]=pack [c:cmFmTest]=test [c:cmFmStat]=count
    [c:cmFmNamesp]=names [c:cmFmNamest]=names [c:cmFmOtherp]=names [c:cmFmOthert]=names
    [c:cmFmSel0]=mark [c:cmFmSel1]=mark [c:cmFmSeli]=mark
    [c:cmFmSet0]=list [c:cmFmSet1]=list [c:cmFmRead0]=list [c:cmFmRead1]=list [c:cmFmSwap]=list [c:cmFmSearch]=list
    [c:cmFmDrive0]=go [c:cmFmDrive1]=go [c:cmFmPlaces]=go [c:cmFmBook]=go [c:cmFmHist]=line
    [c:cmMenu]=app [c:cmFmHelp]=app [c:cmFmAbout]=app [c:cmFmOpt]=app [c:cmFmUserMenu]=app [c:cmFmScreen]=app
    [c:cmFmMenuOff]=skip [c:cmFmNext]=skip
    [c:cmFmConf1]=skip [c:cmFmConf2]=skip [c:cmFmConf3]=skip [c:cmFmConf4]=skip [c:cmFmConf5]=skip
    [c:cmQuit]=skip [c:cmResizeApp]=skip [c:cmPasteText]=skip
    [a:kbTab]=move [a:kbCtrlC]=line [a:kbCtrlO]=app [a:kbCtrlS]=list [a:kbAlt]=list
)

# fv.fm._can N WORD — rc 0: kfm's own code may do WORD in panel N. In a folder's
# panel always; in a plugin's the words that only move, mark, sort, search or go
# somewhere. Else rc 1, REPLY = why ('': the plugin says 2, so nothing is to be
# said). The plugin is asked (`Can`) about its own
# actions; its yes is a refusal too, but for a word whose member kfm calls then
# (__fvm_cm). No box. RESULT kept
fv.fm._can() {
    [[ -n ${__FV_FM_PL[$1]-} ]] || return 0
    # (lists in a text, not `case` patterns: 001's scan takes a `|` for a pipe)
    [[ ' move enter up mark list go line app skip ' != *" $2 "* ]] || return 0
    if [ "$2" = names ]; then REPLY='its names are no files'
    elif [ "$2" = unpack ]; then REPLY='F5 copies out of an archive'
    elif [ "$2" = pack ]; then REPLY='copy it to a folder first (F5)'
    elif [[ ' view edit new mkdir delete rename count copyout moveout copyin movein test ' == *" $2 "* ]]; then
        local RESULT='' __fvm_cs=0 __fvm_cm=' count view copyout moveout test delete mkdir rename copyin movein '
        fv.fm._plCall "${__FV_FM_PO[$1]}" Can "$2" "${__FV_FM_PD[$1]-}" || __fvm_cs=$?
        if (( ! __fvm_cs )) && [[ $__fvm_cm == *" $2 "* ]]; then return 0; fi
        if (( ! __fvm_cs )); then REPLY='kfm cannot do this in a plugin yet'
        elif (( __fvm_cs == 2 )); then REPLY=''
        else REPLY=${RESULT:-the plugin cannot do this}; fi
    else REPLY='kfm does not know this action'; fi
    return 1
}

# fv.fm._gate N KEY — rc 0: the event KEY (a row of GATE) may go on in panel N;
# rc 1: it may not, and a box has said why. F3 (view) on `..`, a folder or a link
# to one is `enter`. RESULT and REPLY kept
fv.fm._gate() {
    [[ -n ${__FV_FM_PL[0]-}${__FV_FM_PL[1]-} ]] || return 0
    local __fvm_gw=${__FV_FM_GATE[$2]-} __fvm_gp='do this in' RESULT='' REPLY=''
    if [ "$__fvm_gw" = view ]; then
        local -n __fvm_go=__FMFV_${1}_ord __fvm_gk=__FMFV_${1}_kind __fvm_gl=__FMFV_${1}_ld
        fv.fm._pull "$1"
        local __fvm_ge=${__fvm_go[${__FV_FM_FOC[$1]:-0}]-}
        if [[ -n $__fvm_ge ]] && { [ "${__fvm_gk[__fvm_ge]-}" = d ] || [ "${__fvm_gl[__fvm_ge]-}" = 1 ]; }; then __fvm_gw=enter; fi
    fi
    if fv.fm._can "$1" "$__fvm_gw"; then return 0; fi
    if [[ -z $REPLY ]]; then return 1; fi
    case $__fvm_gw in
        view) __fvm_gp='view in' ;;
        edit) __fvm_gp='edit in' ;;
        new) __fvm_gp='make a file in' ;;
        mkdir) __fvm_gp='make a folder in' ;;
        delete) __fvm_gp='delete in' ;;
        rename) __fvm_gp='rename in' ;;
        count) __fvm_gp='count in' ;;
        copyout) __fvm_gp='copy from' ;;
        moveout) __fvm_gp='move from' ;;
        names) __fvm_gp='insert names from' ;;
        unpack) __fvm_gp='unpack in' ;;
        pack) __fvm_gp='pack from' ;;
        test) __fvm_gp=test ;;
    esac
    fv.fm._msg 'Cannot %s %s: %s' "$__fvm_gp" "${__FV_FM_PL[$1]}" "$REPLY"
    return 1
}

# fv.fm._cmdGate CMD — fv.fm._gate for a command of TFmApp.HandleEvent: the
# panel it works on is told by its name, else it is the active one. No active one
# (a dialog is open): not asked, the functions do nothing then
fv.fm._cmdGate() {
    [[ -n ${__FV_FM_PL[0]-}${__FV_FM_PL[1]-} ]] || return 0
    local __fvm_an __fvm_gc=${1%%_*}
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    case $__fvm_gc in
        cmFmSet[01]) __fvm_an=${__fvm_gc: -1} ;;
        cmFmRead[01]) __fvm_an=${__fvm_gc: -1} ;;
        cmFmDrive[01]) __fvm_an=${__fvm_gc: -1} ;;
        cmFmOther[pt]) __fvm_an=$(( 1 - __fvm_an )) ;;
    esac
    fv.fm._gate "$__fvm_an" "c:$__fvm_gc"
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
# incomplete, folder, focus, top row, the list of its places and what "places"
# knows of it), no read; both pushed, so the titles and the prompt follow. The
# views and the active side stay. The settings are written: they say which panel
# has which list
fv.fm._swap() {
    local __fvm_s __fvm_a __fvm_b __fvm_t
    fv.fm._pull 0
    fv.fm._pull 1
    for __fvm_s in name kind size mtime mode ld ord dn mk fsz fdt fnm dsz marks; do fv.fm._xchg "__FMFV_0_$__fvm_s" "__FMFV_1_$__fvm_s"; done
    # (_dir: the folder the names are stat-ed in, on demand)
    __fvm_t=$__FMFV_0_dir __FMFV_0_dir=$__FMFV_1_dir __FMFV_1_dir=$__fvm_t
    for __fvm_s in SORT REV DF HID INC UP D FOC TOP MODE FOLD MCN MSZ OLD LZ LZK LZS LNG RCK RCW RCD RCP RCE RCL PL PO PD PT BASE; do
        __fvm_a="__FV_FM_$__fvm_s[0]" __fvm_b="__FV_FM_$__fvm_s[1]" __fvm_t=${!__fvm_a-}
        printf -v "$__fvm_a" '%s' "${!__fvm_b-}"
        printf -v "$__fvm_b" '%s' "$__fvm_t"
    done
    fv.fm._push 0
    fv.fm._push 1
    fv.fm._cfgSave || :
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
            kbAltDown) __fvm_a=places ;;
            kbCtrl[EXAFGV]) __fvm_a=drop ;;
            kbChar) case $FV_EV_CHAR in '+') __fvm_a=sel1 ;; -) __fvm_a=sel0 ;; '*') __fvm_a=inv ;; ' ') __fvm_a=space ;; esac ;;   # (with the quick search on TFmApp.HandleEvent has taken the key: fv.fm._qs)
        esac
        if [[ $__fvm_a == drive? && $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then __fvm_a=''; fi
    elif [ "$FV_EV_WHAT" = evMouseDown ]; then
        if (( ${FV_EV_MOUSE_BUTTONS:-0} & 2 )); then __fvm_a=rclick
        elif [ "${FV_EV_MOUSE_DOUBLE:-0}" = 1 ]; then __fvm_a=dbl; fi
    fi
    if [[ -z $__fvm_a ]]; then return 1; fi
    # (the gate: a press before it focuses or marks, then every action)
    if [[ $__fvm_a == dbl || $__fvm_a == rclick ]] && ! fv.fm._gate "$__fvm_n" "p:$__fvm_a"; then fv.views.clearEvent "$1"; return 2; fi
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
                if fv.fm._markAt "$__fvm_n" "$__fvm_m" t; then __fvm_y=1; fv.fm._did "$__fvm_n"; fi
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
    if ! fv.fm._gate "$__fvm_n" "p:$__fvm_a"; then fv.views.clearEvent "$1"; return 2; fi
    case $__fvm_a in
        enter) fv.fm._enter "$__fvm_n" 1 ;;
        into) fv.fm._enter "$__fvm_n" 0 ;;
        up) fv.fm._up "$__fvm_n" ;;
        reread) fv.fm._again "$__fvm_n" ;;
        swap) fv.fm._swap ;;
        dot) fv.fm._set "$__fvm_n" hid "$(( ${__FV_FM_HID[$__fvm_n]:-1} == 1 ? 0 : 1 ))" ;;
        drive?) fv.fm._drive "${__fvm_a#drive}" || : ;;
        sel?) fv.fm._sel "$__fvm_n" "${__fvm_a#sel}" ;;
        inv) fv.fm._sel "$__fvm_n" i ;;
        stat) fv.fm._stats "$__fvm_n" ;;
        book) fv.fm._books "$__fvm_n" ;;
        places) fv.fm._recents "$__fvm_n" places ;;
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
            fv.fm._did "${__fvm_d[Num]:-0}"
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
    if (( ${__FV_FM_MCN[$__fvm_n]:-0} > 0 )); then fv.fm._did "$__fvm_n"; fi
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
# The count is a job of its own kind of batch (tjob.add -i -l) that runs tdirectory's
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
# `F KB FREE`, the disk. rc 1: another line (a message: the runner keeps it)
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
    local __fvm_d=$2 __fvm_j __fvm_k __fvm_r=0 __fvm_n=0 __fvm_w='no answer from find and awk' TDIRECTORY_STATS_WAIT=$__FV_FM_SZW RESULT=''
    local -a __fvm_a=()
    __FV_FM_SZ=(0 0 0 0 0 0 0) __FV_FM_SZD=()
    tdirectory.statisticsBegin __FMFV_c
    if (( ! ${#__fvm_ci[@]} )) || ! fv.fm.jobNew "$1"; then return 2; fi
    __FV_FM_SZN=0
    fv.fm._jblate "$__FV_FM_SZL"
    tjob.split "$3" "${#__fvm_ci[@]}"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        __fvm_a=()
        for (( __fvm_k = TJOB_SPLIT[__fvm_j]; __fvm_k < TJOB_SPLIT[__fvm_j + 1]; __fvm_k++ )); do __fvm_a+=("${__fvm_ci[__fvm_k]}"); done
        tdirectory.statisticsCommand __FMFV_cw "${__fvm_a[@]}" || :
        tjob.add -i -l fv.fm._czl -w 0 -- "${__FMFV_cw[@]}" || :
        __fvm_n=$(( __fvm_n + 1 ))
    done
    if [[ -n $__fvm_d ]]; then tjob.add -i -l fv.fm._czl -w 0 -- sh -c "$__FV_FM_SZS" kfm "$__fvm_d" "$__FV_FM_SZF" || :; fi
    fv.fm.jobRun || __fvm_r=$?
    if (( ${#TJOB_LINES[@]} )); then __fvm_w=${TJOB_LINES[0]}; fi
    fv.fm.jobEnd || :
    __FV_FM_SZ=("$__FMFV_c_files" "$__FMFV_c_dirs" "$__FMFV_c_others" "$__FMFV_c_size" "$__FMFV_c_disk" "$__FMFV_c_partial" "$__FMFV_c_answers")
    if (( __fvm_r == 1 )); then return 1; fi
    if (( __fvm_r || __FV_FM_SZ[6] != __fvm_n )); then fv.fm._msg 'Cannot count: %s' "$__fvm_w"; return 2; fi
    return 0
}

# fv.fm._plCount N NAMES — the entries of the array NAMES (by name; empty: the whole
# place) of the plugin's panel N counted into SZ by its member Count; never
# fv.fm._count there. rc 1: not counted, a box has said why, or the plugin says 2
fv.fm._plCount() {
    local __fvm_s=0 __fvm_w='(0|[123456789][0123456789]{0,17})' RESULT='' REPLY=''
    __FV_FM_SZ=(0 0 0 0 '' 0 0) __FV_FM_SZD=()
    fv.fm._plCall "${__FV_FM_PO[$1]}" Count "${__FV_FM_PD[$1]-}" "$2" || __fvm_s=$?
    if (( __fvm_s == 2 )); then return 1; fi
    if (( ! __fvm_s )); then
        if [[ $RESULT =~ ^$__fvm_w\ $__fvm_w\ $__fvm_w\ $__fvm_w\ ([01])$ ]]; then
            __FV_FM_SZ=("${BASH_REMATCH[@]:1:4}" '' "${BASH_REMATCH[5]}" 1)
            return 0
        fi
        RESULT='a wrong answer'
    fi
    fv.fm._msg 'Cannot count in %s: %s' "${__FV_FM_PL[$1]}" "${RESULT:-no reason given}"
    return 1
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
# mark without a size). In a plugin's panel the plugin counts (fv.fm._plCount).
# The mini status after it is fv.fm._pEvent's
fv.fm._space() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk __fvm_kd=__FMFV_${1}_kind
    local __fvm_e=${__fvm_or[$3]-} __fvm_s=${__FV_FM_S[$1]-}
    local -a fmsp_it=()
    if ! fv.fm._markAt "$1" "$3" t; then return 0; fi
    fv.fm._did "$1"
    fv.views._lvRows "$2" "$3" "$3"
    if ! [ "${__fvm_mk[$3]-}" = 1 ] || ! [ "${__fvm_kd[__fvm_e]-}" = d ]; then return 0; fi
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then
        local -n __fvm_nm=__FMFV_${1}_name
        fmsp_it=("${__fvm_nm[__fvm_e]}")
    else
        fv.fm._epath "$1" "$__fvm_e" || return 0
        fmsp_it=("$REPLY")
    fi
    if [[ -n $__fvm_s && -n ${__FV_VW_LIVE[$__fvm_s]-} ]]; then fv.views.drawView "$__fvm_s" || :; fi
    fv.views._showNow
    # (asked after the mark is on the screen: a plugin may take its time)
    fv.fm._can "$1" count || return 0
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._plCount "$1" fmsp_it || return 0
    else fv.fm._count 'Folder size' '' fmsp_it || return 0; fi
    __fvm_s=${__FV_FM_SZ[3]}
    if (( __FV_FM_SZ[5] )); then __fvm_s+=+; fi
    fv.fm._dset "$1" "$3" "$__fvm_s"
    if [[ -n ${__FV_VW_LIVE[$2]-} ]]; then fv.views._lvRows "$2" "$3" "$3"; fi
}

# fv.fm._stats N — Ctrl+L in panel N: the box. In a plugin's panel the plugin counts
# (fv.fm._plCount); nothing is said about a disk, and at `..` the place goes by its title
fv.fm._stats() {
    local __fvm_w __fvm_t __fvm_u=0
    local -a __fvm_tg=() fmst_it=()
    if fv.fm._targets "$1" __fvm_tg all; then
        fv.fm._many "$1" __fvm_tg 44
        __fvm_w=$REPLY
        if [[ -n ${__FV_FM_PL[$1]-} ]]; then
            local -n __fvm_nm=__FMFV_${1}_name
            for __fvm_t in "${__fvm_tg[@]}"; do fmst_it+=("${__fvm_nm[__fvm_t]}"); done
        else
            for __fvm_t in "${__fvm_tg[@]}"; do if fv.fm._epath "$1" "$__fvm_t"; then fmst_it+=("$REPLY"); fi; done
        fi
    elif [[ -n ${__FV_FM_PL[$1]-} ]]; then
        fv.fm._lcut "${__FV_FM_PT[$1]}" 44
        fv.fm._nm "$REPLY" 44
        __fvm_w=$REPLY
    else
        # (`..`: the panel's folder, itself not one of the folders in it)
        fmst_it=("${__FV_FM_D[$1]}") __fvm_u=1
        fv.fm._lcut "${__FV_FM_D[$1]}" 44
        fv.fm._nm "$REPLY" 44
        __fvm_w=$REPLY
    fi
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._plCount "$1" fmst_it || return 0
    else fv.fm._count Statistics "${__FV_FM_D[$1]}" fmst_it || return 0; fi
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
#                 after the newest); Alt+H the list of commands (fv.fm._recents)
#   Ctrl+C        the line emptied (TFmApp.HandleEvent, counted in NCC)
# The history is the TRecentList CH, in memory only (never a file: a command
# may hold a password), 200 of them: each command run, each `cd` and each
# executable run by Enter. The terminal cursor stays at the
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
    # (the gate; `P` and `T` take the other panel's names. `[ = ]` tells them from
    # `p` and `t` under a caller's nocasematch too, which `case` does not: the
    # names are taken from the very panel the gate was asked for)
    local __fvm_n=$__fvm_an
    if [[ -n $__fvm_a ]]; then
        if [ "$__fvm_a" = P ] || [ "$__fvm_a" = T ]; then __fvm_n=$(( 1 - __fvm_an )); fi
        if ! fv.fm._gate "$__fvm_n" "l:$__fvm_a"; then fv.views.clearEvent "$1"; return 0; fi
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
        [ptPT]) fv.fm._names "$__fvm_n" "${__fvm_a,}" ;;
        old) fv.fm._hist 1 ;;
        new) fv.fm._hist -1 ;;
        list) fv.fm._recents "$__fvm_an" cmds ;;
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

# fv.fm._cmAdd TEXT — TEXT is the newest command of the session; the list is
# made at the first one. It cannot be made: no history
fv.fm._cmAdd() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    if [[ -z $__FV_FM_CH ]]; then
        fv.views._newReserved '' fmcmds TRecentList '' >/dev/null 2>&1 || return 0
        __FV_FM_CH=$RESULT
        "$__FV_FM_CH.Max" = 200 >/dev/null 2>&1 || :
    fi
    "$__FV_FM_CH.Add" "$1" >/dev/null 2>&1 || :
}

# fv.fm._cmRows ARRAY — ARRAY = value, label, extra of each command, the newest
# first (empty before the first one)
fv.fm._cmRows() {
    local __fvm_n=$1 RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    local -n __fvm_cr=$__fvm_n
    __fvm_cr=()
    if [[ -n $__FV_FM_CH ]]; then "$__FV_FM_CH.List" "$__fvm_n" >/dev/null 2>&1 || :; fi
}

# fv.fm._hist STEP — Alt+P (1: older) / Alt+N (-1: newer): the command HI + STEP
# on the line; past the newest the line's own text (HD, kept when Alt+P first
# left it); past either end: nothing
fv.fm._hist() {
    local __fvm_i=$(( __FV_FM_HI + $1 )) RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    [[ -n $__FV_FM_CH ]] || return 0
    "$__FV_FM_CH.Count" >/dev/null 2>&1 || return 0
    if (( __fvm_i < -1 || __fvm_i >= RESULT )); then return 0; fi
    if (( __FV_FM_HI < 0 )); then fv.dialogs.getText "$__FV_FM_CMD"; __FV_FM_HD=$RESULT; fi
    __FV_FM_HI=$__fvm_i
    if (( __fvm_i < 0 )); then fv.fm._clSet "$__FV_FM_HD"
    elif "$__FV_FM_CH.Get" "$__fvm_i" >/dev/null 2>&1; then fv.fm._clSet "$RESULT"; fi
}

# fv.fm._run N — Enter with text: the text into the history, the line
# emptied; a lone `cd` (fv.fm._cdw) moves panel N (fv.fm._go: a folder that
# cannot be read is the message box; a plugin's `NAME:DATA`: fv.fm._goPlace),
# anything else runs (fv.fm._exec)
fv.fm._run() {
    local __fvm_t __fvm_d
    fv.dialogs.getText "$__FV_FM_CMD"
    __fvm_t=$RESULT __FV_FM_HI=-1
    fv.fm._cmAdd "$__fvm_t"
    fv.fm._clSet ''
    if fv.fm._cdw "$1" "$__fvm_t"; then
        __fvm_d=$REPLY   # (fv.fm._plName answers in REPLY too)
        if [[ -z $__fvm_d ]]; then return 0; fi
        if fv.fm._plName "$__fvm_d"; then fv.fm._goPlace "$1" "$__fvm_d" || :
        else fv.fm._go "$1" "$__fvm_d" || :; fi
        return 0
    fi
    fv.fm._base "$1"
    fv.fm._exec "$1" "$REPLY" "$__fvm_t"
}

# fv.fm._exec N DIR CMD [Q] — CMD run in DIR for panel N (the caller says which
# folder: _base for a typed line, D[N] for what names an entry) by fv.app.dosShell (§7.2:
# the terminal handed over, `bash -c CMD` in the foreground, Ctrl+C its
# own; fv.fm._shell); panel N's mini status shows `Exit status RC` (`Not
# run`: the folder is gone — the message box, nothing run — or dosShell
# refused) until the next key or press (ST, SN); both panels read again
# (fv.fm._reread: the focus and the marks kept by name, a folder gone: its
# nearest parent). The terminal not back (dosShell's 1): nothing more, the
# loops end
fv.fm._exec() {
    local __fvm_r=0
    if [[ -d $2 ]]; then
        # (before the command: a window closed while it runs does not lose the place)
        fv.fm._did "$1"
        # (the user's own PATH for the command: fv.fm.main's tpath.toolPath)
        if [[ -n $__FV_FM_UPT ]]; then PATH=$__FV_FM_UPT fv.fm._shell "$1" "$2" "$3" || __fvm_r=$?
        else fv.fm._shell "$1" "$2" "$3" || __fvm_r=$?; fi
    else fv.fm._cannot "$2"; __fvm_r=2; fi
    if (( __fvm_r == 1 )); then return 0; fi
    __FV_FM_ST='Not run' __FV_FM_SN=$1
    if (( ! __fvm_r )); then __FV_FM_ST="Exit status $FV_APP_SHELL_RC"; fi
    # (stage 12, a fourth word Q: `0` shows no status for status 0, `a` none at all)
    if [[ ${4-} == a || ( ${4-} == 0 && $FV_APP_SHELL_RC == 0 ) ]] && (( ! __fvm_r )); then __FV_FM_ST=''; fi
    fv.fm._reread 0
    fv.fm._reread 1
}
# fv.fm._shell N DIR CMD — fv.app.dosShell -C DIR -- CMD with the child's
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
    fv.app.dosShell -C "$2" -- "$3" || __fvm_r=$?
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
# (edit and new: at once; view: for a file only, before any copy of it). In a
# plugin's panel view shows the plugin's copy (fv.fm._plView), in the panel's real folder
fv.fm._open() {
    local __fvm_an __fvm_e __fvm_a __fvm_c __fvm_d __fvm_t __fvm_ok=0 fmnew_name='' __fvm_vw='' __fvm_pg __fvm_pr=0
    local -a __fvm_tw=() __fvml_fn=() __fvml_du=() __fvm_tg=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    __fvm_d=${__FV_FM_D[__fvm_an]}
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
        elif [[ -n ${__FV_FM_PL[__fvm_an]-} ]] && [ "$1" = view ]; then
            if [[ ${__fvm_kd[__fvm_e]-} != [fl] ]]; then return 0; fi
            if (( __fvm_pr )) && [ "${__fvm_kd[__fvm_e]}" = f ]; then fv.fm._pgBad view "$__fvm_pg" "$__fvm_pr"; return 0; fi
            fv.fm._plView "$__fvm_an" "${__fvm_nm[__fvm_e]}" "${__fvm_kd[__fvm_e]}" || return 0
            __fvm_a=$REPLY __fvm_vw=${REPLY%/*}
            fv.fm._base "$__fvm_an"
            __fvm_d=$REPLY
        elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then
            fv.fm._msg 'Cannot open %s: the link points to nothing' "${__fvm_nm[__fvm_e]}"
            return 0
        elif ! [ "${__fvm_kd[__fvm_e]-}" = f ] && ! [ "${__fvm_kd[__fvm_e]-}" = l ]; then return 0; fi
        if [[ -z $__fvm_vw ]]; then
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
    fi
    if [[ $__fvm_a == [-+]* ]]; then __fvm_a=./$__fvm_a; fi
    if (( __fvm_ok )); then
        printf -v __fvm_c '%q ' "${__fvm_tw[@]}" "$__fvm_a"
        fv.fm._exec "$__fvm_an" "$__fvm_d" "$__fvm_c" 0
        if [[ -n $__fvm_vw ]]; then tjob.tool /dev/null rm -rf -- "$__fvm_vw" || :; fi
        return 0
    fi
    if [[ -f ${KBOOL_HOME-}/bin/fvdlg ]]; then __fvm_tw=("${BASH:-bash}" "$KBOOL_HOME/bin/fvdlg")
    elif type -P -- fvdlg > /dev/null; then __fvm_tw=(fvdlg)
    else fv.fm._msg '%s' 'Cannot view: no pager ($PAGER, less) and no fvdlg found'; __fvm_tw=(); fi
    if (( ${#__fvm_tw[@]} )); then
        printf -v __fvm_c '%q ' "${__fvm_tw[@]}" --textbox "$__fvm_a" 0 0
        fv.fm._exec "$__fvm_an" "$__fvm_d" "$__fvm_c" a
    fi
    if [[ -n $__fvm_vw ]]; then tjob.tool /dev/null rm -rf -- "$__fvm_vw" || :; fi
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
    # (printable ASCII: a character a cell, no clusters to look for; the way
    # below takes 14 ms a path on Git-bash, a list of places has 50)
    if [[ $1 != $__FV_VS_PNA ]] && (( ${#1} <= 1000 )); then
        __fvm_t=${1%"${1##*[! ]}"}
        RESULT=${#__fvm_t} REPLY=$__fvm_t
        if (( RESULT > $2 )); then
            __fvm_t=${1:0:$(( $2 > 1 ? $2 - 1 : 0 ))}
            REPLY=${__fvm_t%"${__fvm_t##*[! ]}"}$__FV_FM_ELL
        fi
        return 0
    fi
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

# fv.fm._mkdir — F7 in the active panel (see above). In a plugin's its member MakeDir makes it, and the
# box says where (the end of the panel's title)
fv.fm._mkdir() {
    local __fvm_an __fvm_p __fvm_d __fvm_w __fvm_f='' fmmk_name='' __fvm_sw __fvm_sh
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    __fvm_w='Create a new folder'
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then
        # (a frame has its title less 10 cells)
        fv.fm._scr
        fv.fm._lcut "${__FV_FM_PT[$__fvm_an]-}" "$(( (__fvm_sw > 60 ? 60 : __fvm_sw) - 29 ))"
        __fvm_w="Create a folder in $REPLY"
    fi
    fv.fm._input "$__fvm_w" '~F~older name' fmmk_name || return 0
    if ! [ "$RESULT" = cmOK ] || [[ -z $fmmk_name ]]; then return 0; fi
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then
        fv.fm._nm "$fmmk_name" 40
        if fv.fm._plAct "$__fvm_an" "Cannot create folder $REPLY" MakeDir "$fmmk_name"; then fv.fm._focus "$__fvm_an" "$fmmk_name" || :; fi
        return 0
    fi
    if ! fv.fm._mkd "$__fvm_an" "$fmmk_name"; then
        __fvm_w=$REPLY
        fv.fm._nm "$fmmk_name" 40
        fv.fm._msg 'Cannot create folder %s: %s' "$REPLY" "$__fvm_w"
        return 0
    fi
    __fvm_p=$REPLY __fvm_d=${__FV_FM_D[$__fvm_an]%/}/
    fv.fm._did "$__fvm_an"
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

# fv.fm._plAct N WHAT MEMBER ARG... — fv.fm._plAsk; done, rc 0 and the panels read again; else rc 1
fv.fm._plAct() {
    local __fvm_s=0
    fv.fm._plAsk "$@" || __fvm_s=$?
    if (( __fvm_s == 1 )); then return 1; fi
    fv.fm._did "$1"
    fv.fm._plDone "$1"
}

# fv.fm._plAsk N WHAT MEMBER ARG... — a member that changes something in the place of panel N, called with the place
# and the ARGs: done, rc 0, or rc 2 when it says so after an Esc; else rc 1: a box with WHAT and the reason, no box after an Esc.
# Put's rc 3: the user is asked, and a Yes stands for what was in the question and for nothing more: with another
# answer of the second call (what is there, or the files, have changed meanwhile) the question comes again
fv.fm._plAsk() {
    local __fvm_s __fvm_t __fvm_n RESULT='' REPLY=''
    local -a __fvm_r=()
    while :; do
        __fvm_s=0
        fv.fm._plCall "${__FV_FM_PO[$1]}" "$3" "${__FV_FM_PD[$1]-}" "${@:4}" ${__fvm_r[@]+"${__fvm_r[@]}"} || __fvm_s=$?
        if (( __fvm_s != 3 )); then break; fi
        __fvm_r=(replace "$REPLY")
        __fvm_t=$RESULT
        if [[ $__fvm_t != *?': '?* ]]; then __fvm_t='files: no names given'; fi
        fv.fm._nm "${__fvm_t#*: }" 300
        __fvm_n=$REPLY
        fv.fm._nm "${__fvm_t%%: *}" 40
        if [[ $REPLY == '1 '* ]]; then __fvm_t="$REPLY is in the archive already: $__fvm_n. Replace it?"
        else __fvm_t="$REPLY are in the archive already: $__fvm_n. Replace them?"; fi
        fv.fm._ask "${__fvmp_t:-Copy}" "$__fvm_t" || return 1
    done
    if (( __fvm_s == 1 )); then fv.fm._msg '%s: %s' "$2" "${RESULT:-no reason given}"; return 1; fi
    # (an Esc, and the member says that it has done it all the same)
    if (( __fvm_s )) && ! [ "$__FV_FM_PLR" = 0 ]; then return 1; fi
    return "$__fvm_s"
}

# fv.fm._plDelete N — F8 in panel N, a plugin's: the marked entries, else the focused one, by its member Remove after one
# question, which says how much is in them where the plugin counts
fv.fm._plDelete() {
    local __fvm_t __fvm_w='' __fvm_f __fvm_d RESULT='' REPLY=''
    local -a __fvm_tg=() fmpd_n=()
    local -n __fvm_nn=__FMFV_${1}_name __fvm_kk=__FMFV_${1}_kind
    fv.fm._targets "$1" __fvm_tg all || return 0
    for __fvm_t in "${__fvm_tg[@]}"; do fmpd_n+=("${__fvm_nn[__fvm_t]}"); done
    if (( ${#__fvm_tg[@]} > 1 )) || [ "${__fvm_kk[__fvm_tg[0]]}" = d ]; then
        if fv.fm._can "$1" count; then
            fv.fm._plCount "$1" fmpd_n || return 0
            __fvm_f=$(( __FV_FM_SZ[0] + __FV_FM_SZ[2] )) __fvm_d=$(( __FV_FM_SZ[1] ))
            # (a folder is one of those counted itself)
            if (( ${#__fvm_tg[@]} == 1 )); then __fvm_d=$(( __fvm_d - 1 )); fi
            if (( __fvm_f )); then
                tformat.fileSize "${__FV_FM_SZ[3]}" >/dev/null || :
                __fvm_w="$__fvm_f files, $RESULT"
                if (( __fvm_f == 1 )); then __fvm_w="1 file, $RESULT"; fi
            elif (( __fvm_d == 1 )); then __fvm_w='1 folder'
            elif (( __fvm_d > 1 )); then __fvm_w="$__fvm_d folders"
            else __fvm_w=empty; fi
            if [ "${__FV_FM_SZ[5]}" = 1 ] && ! [ "$__fvm_w" = empty ]; then __fvm_w="at least $__fvm_w"; fi
            __fvm_w=" ($__fvm_w)"
        else __fvm_w=' with everything in it'; fi
    fi
    fv.fm._plCall "${__FV_FM_PO[$1]}" Source || RESULT=''
    __fvm_t=${RESULT##*/}
    fv.fm._nm "${__fvm_t:-${__FV_FM_PL[$1]}}" 40
    __fvm_t=$REPLY
    if (( ${#fmpd_n[@]} == 1 )); then fv.fm._nm "${fmpd_n[0]}" 48; else REPLY="${#fmpd_n[@]} entries"; fi
    fv.fm._ask Delete "Delete $REPLY$__fvm_w from $__fvm_t?" 'No undo.' || return 0
    fv.fm._plAct "$1" "Cannot delete from $__fvm_t" Remove fmpd_n || :
}

# fv.fm._plRename N — Shift+F6 in panel N, a plugin's: the focused entry, by its member Rename
fv.fm._plRename() {
    local __fvm_e __fvm_o __fvm_x __fvm_sw __fvm_sh RESULT='' REPLY=''
    local -n __fvm_or=__FMFV_${1}_ord __fvm_nn=__FMFV_${1}_name
    fv.fm._pull "$1"
    __fvm_e=${__fvm_or[${__FV_FM_FOC[$1]:-0}]-}
    if [[ -z $__fvm_e ]] || fv.fm._isUp "$1" "$__fvm_e"; then return 0; fi
    __fvm_o=${__fvm_nn[__fvm_e]}
    fv.fm._scr
    fv.fm._nm "$__fvm_o" "$(( __fvm_sw > 64 ? 47 : __fvm_sw - 17 ))"
    fv.fm._cpDlg "Rename $REPLY to:" "$__fvm_o" Rename || return 0
    __fvm_x=$REPLY
    if [ "$__fvm_x" = "$__fvm_o" ]; then return 0; fi
    fv.fm._nm "$__fvm_x" 40
    if fv.fm._plAct "$1" "Cannot rename to $REPLY" Rename "$__fvm_o" "$__fvm_x"; then fv.fm._focus "$1" "$__fvm_x" || :; fi
}

# fv.fm._plPut N O — F5 from panel O, a folder's, into panel N, a plugin's: the caller's fmcp_it, paths of entries of O, by the
# member Put. Refused is the file that the plugin stands on (by what it is, not by its name), what holds it, and what a copy
# into a folder refuses, too: a name that is too long here, a source outside the jail. Done: their marks go
fv.fm._plPut() {
    local RESULT='' REPLY=''
    local -a fmpd_n=()
    fv.fm._plSrcs "${__FV_FM_PT[$1]}" || return 0
    fv.fm._plAct "$1" "Cannot copy to ${__FV_FM_PT[$1]}" Put "${__FV_FM_D[$2]}" fmpd_n || return 0
    fv.fm._did "$2"
    fv.fm._plTaken "$2"
}

# fv.fm._plMove N O — F6 from panel O, a folder's, into panel N, a plugin's: fv.fm._plPut, and then the sources go, as a move to
# another disk deletes them ("move" above, 5.): what they are is read before the plugin sees them (fv.fm._plBase), and only
# after the member's own 0, without an Esc, what is still that is deleted (fv.fm._plGone). What kfm could not delete, and
# what no archive gives back, is refused before anything is done. What stays is listed, without a Retry: that would
# copy it again. The caller holds the folder of O (_sh)
fv.fm._plMove() {
    local __fvmp_t=Move __fvm_t=${__FV_FM_PT[$1]} __fvm_s=0 RESULT='' REPLY=''
    local __fvmc_mv=1 __fvmc_w=move __fvmc_fd=-
    local -a fmpd_n=() __fvmc_it=() __fvmc_ok=() __fvmc_rt=() __fvmc_kp=() __fvmc_mk=() __fvmc_dk=() __fvmc_dp=()
    local -a fmmv_a=() fmmv_am_r=() fmmv_am_x=() fmmv_am_i=() fmmv_am_p=() fmmv_am_k=() fmmv_am_z=()
    local -A __fvmc_sd=() __fvmc_pd=()
    fv.fm._plSrcs "$__fvm_t" move || return 0
    fv.fm._plBase "$__fvm_t" || return 0
    fv.fm._plAsk "$1" "Cannot move to $__fvm_t" Put "${__FV_FM_D[$2]}" fmpd_n || __fvm_s=$?
    if (( __fvm_s == 1 )); then return 0; fi
    fv.fm.errNew
    fv.fm._plGone "$1" "$__fvm_s"
    fv.fm._did "$2"
    fv.fm._did "$1"
    fv.fm._plDone "$1"
    fv.fm.errEnd Moved "${#__fvmc_it[@]}"
}

# fv.fm._plBase TITLE — in fv.fm._plMove: its fmcp_it looked at, their manifest and identity lines read (fv.fm._mvBase). rc 1: an
# Esc, or a box: one of them cannot be moved, and why
fv.fm._plBase() {
    local __fvm_k __fvm_j __fvm_p='' __fvm_w='' __fvm_ds=0 __fvm_r=0 RESULT='' REPLY=''
    local -a __fvm_dr=() __fvm_m=()
    __fvmc_it=("${fmcp_it[@]}") __fvmc_ok=("${!fmcp_it[@]}")
    tpath.driveRoots __fvm_dr || __fvm_ds=$?
    if [[ $OSTYPE == linux* ]]; then { mapfile -t __fvm_m < "$__FV_FM_MNI"; } 2>/dev/null || :; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvmc_rt[__fvm_k]=c __fvmc_kp[__fvm_k]=''
        fv.fm._mvChk "$__fvm_p"
        if [[ -n $REPLY ]]; then fv.fm._delWhy "$REPLY" "$__fvm_p"; __fvm_w=${REPLY#refused: }
        elif [[ -d $__fvm_p && ! -L $__fvm_p ]] && fv.fm._mvMnt "$__fvm_p"; then __fvm_w='it holds a mount point'; fi
        if [[ -n $__fvm_w ]]; then break; fi
    done
    if [[ -z $__fvm_w ]]; then
        if ! fv.fm.jobNew Move; then return 1; fi
        fv.fm._jbsay Reading
        if ! tjob.stage -p; then __fvm_w='no temporary folder can be made'
        elif ! fv.fm._mvBase; then __fvm_r=1; fi
        if tjob.isCancelled; then __fvm_r=1; fi
        fv.fm.jobEnd || :
        if (( __fvm_r )); then return 1; fi
    fi
    if [[ -z $__fvm_w ]]; then
        for __fvm_j in "${!fmmv_am_k[@]}"; do
            if [[ ${fmmv_am_k[__fvm_j]} == [fdl] ]]; then continue; fi
            __fvm_p=${__fvmc_it[fmmv_am_i[__fvm_j]]} __fvm_w='a pipe, a socket or a device does not come out of an archive again'
            if [[ -n ${fmmv_am_p[__fvm_j]} ]]; then fv.fm._nm "${fmmv_am_p[__fvm_j]}" 60; __fvm_w="$REPLY: $__fvm_w"; fi
            break
        done
    fi
    if [[ -z $__fvm_w ]]; then
        for __fvm_k in "${__fvmc_ok[@]}"; do
            __fvm_p=${__fvmc_it[__fvm_k]} __fvm_w=${__fvmc_kp[__fvm_k]}
            fv.fm._mvDir "${__fvm_p%/*}"
            __fvm_j=${__fvmc_pd[k$REPLY]-}
            if [[ -n $__fvm_w ]]; then break
            elif [[ -n ${fmmv_am_x[__fvm_k]-} ]]; then __fvm_w='it cannot be read whole'; break
            elif [[ -z $__fvm_j ]]; then __fvm_w='kfm cannot tell its files from others here'; break; fi
            REPLY=${__fvmc_sd[k$__fvm_p]-}
            if ! [ "${REPLY%% *}" = "${__fvm_j%% *}" ]; then __fvm_w='it is a mount point'; break; fi
        done
    fi
    if [[ -z $__fvm_w ]]; then return 0; fi
    fv.fm._nm "${__fvm_p##*/}" 40
    fv.fm._msg 'Cannot move %s to %s: %s' "$REPLY" "$1" "$__fvm_w"
    return 1
}

# fv.fm._plGone N ESC — in fv.fm._plMove, what it moves is in the place of panel N now: the sources deleted, as fv.fm._mvDel does
# it; the copy that a source must have is the file the plugin stands on. ESC not 0, or anything that is not known: they
# stay. Each that is there still is listed
fv.fm._plGone() {
    local __fvm_k __fvm_j __fvm_w='' __fvm_r=0 __fvmw_i=0 __fvmw_ph=0 __fvmw_g=0 __fvmw_ar RESULT='' REPLY=''
    local -a __fvm_ix=() __fvmw_go=() __fvmw_gl=() __fvmw_dl=() fmmv_bm_r=() fmmv_bm_x=() fmmv_bm_i=() fmmv_bm_p=() fmmv_bm_k=() fmmv_bm_z=()
    local -A __fvmw_gr=() __fvmw_tp=()
    fv.fm._plCall "${__FV_FM_PO[$1]}" Source || RESULT=''
    __fvmw_ar=${RESULT:-/}
    __fvm_ix=("${!__fvmc_mk[@]}")
    if (( $2 )); then __fvm_w=cancelled
    elif ! fv.fm.jobNew Move; then __fvm_w='another job is open'
    else
        fv.fm._jbsay "Deleting the source$__FV_FM_DOTS"
        if ! tjob.stage -p; then __fvm_w='no temporary folder can be made'
        elif ! fv.fm._mvFold; then __fvm_w=cancelled
        else
            # (the manifest against itself, in places that are nowhere, for an item that is its own copy is refused: the files and
            # folders of the items that fv.fm._mvFold has passed)
            fmmv_bm_r=("${!fmmv_am_r[@]}"); fmmv_bm_r=("${fmmv_bm_r[@]/#//dev/null/}")
            fmmv_bm_x=("${fmmv_am_x[@]}") fmmv_bm_i=("${fmmv_am_i[@]}") fmmv_bm_p=("${fmmv_am_p[@]}") fmmv_bm_k=("${fmmv_am_k[@]}") fmmv_bm_z=("${fmmv_am_z[@]}")
            ttreecmp.compare -a -1 fmmv_am fmmv_bm - || __fvm_r=$?
        fi
        if [[ -n $__fvm_w ]]; then :
        elif (( __fvm_r )); then
            __fvm_w='what it holds could not be listed'
            if (( __fvm_r == 1 )); then __fvm_w=cancelled; fi
        else
            __fvmw_dl=(${TTREECMP_FOLDERS[@]+"${TTREECMP_FOLDERS[@]}"})
            { tjob.work fv.fm._mvDw && fv.fm._mvRmd && ! tjob.isCancelled; } || __fvm_r=1
        fi
        fv.fm.jobEnd || :
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_j=${__fvmc_it[__fvm_k]}
        # (what the source folder holds now decides)
        if ! fv.fm._cfIs "$__fvm_j"; then continue; fi
        REPLY=${__fvmc_kp[__fvm_k]:-$__fvm_w}
        if [[ -n $REPLY ]]; then REPLY="source kept: $REPLY"
        elif (( __fvm_r )); then REPLY='the source may be deleted in part (cancelled)'
        elif [[ -d $__fvm_j && ! -L $__fvm_j ]]; then REPLY='a part of the source is left: it changed or came during the move, or could not be deleted'
        else REPLY='source kept: it changed during the move, or could not be deleted'; fi
        fv.fm.errAdd "$__fvm_j" "it is in the archive now; $REPLY"
    done
}

# fv.fm._plSrcs [TITLE [move]] — the caller's fmcp_it, paths of entries of one folder, can be copied into the plugin's panel TITLE (refused is
# also what a panel has open), or packed: its fmpd_n = their names. rc 1: a box with a name and the reason
fv.fm._plSrcs() {
    local __fvm_p __fvm_w=''
    for __fvm_p in "${fmcp_it[@]}"; do
        if fv.fm._lgIs "$__fvm_p"; then __fvm_w=$__FV_FM_LONGNM
        elif ! fv.fm._jail "$__fvm_p" || { [[ -n ${1-} && ! -L $__fvm_p ]] && fv.fm._srcHit "$__fvm_p"; }; then fv.fm._delWhy "$REPLY"; __fvm_w=${REPLY#refused: }; fi
        if [[ -n $__fvm_w ]]; then
            fv.fm._nm "${__fvm_p##*/}" 40
            if [[ -n ${1-} ]]; then fv.fm._msg 'Cannot %s %s to %s: %s' "${2:-copy}" "$REPLY" "$1" "$__fvm_w"
            else fv.fm._msg 'Cannot pack %s: %s' "$REPLY" "$__fvm_w"; fi
            return 1
        fi
        fmpd_n+=("${__fvm_p##*/}")
    done
}

# fv.fm._plTaken N — the marks go from the entries fmpd_n of panel N
fv.fm._plTaken() {
    local __fvm_p __fvmc_pn=$1
    local -n __fvm_mk=__FMFV_${1}_marks
    for __fvm_p in "${fmpd_n[@]}"; do if [[ -n ${__fvm_mk[$__fvm_p]-} ]]; then __fvm_mk["$__fvm_p"]=''; fi; done
    fv.fm._unMarks
}

# fv.fm._delete — F8 in the active panel (stage 17; in a plugin's: fv.fm._plDelete): fv.fm._targets, then
# fv.fm._confirm, then the engine, fv.fm.delItems (the job, the error list,
# both panels read again), over the confirmed entries as paths (fv.fm._epath:
# the panel's folder joined with each name, never a trailing `/`), each
# with the kind the question saw — the panel's, and for a folder whether
# the X10 question was asked (fv.fm._confirm's KINDS) —: an entry that is
# something else by then is refused (critic M2: a stale panel never skips
# the X10 question). Before the question the panel's folder is held open
# (tjob.hold, no fork) and its /dev/fd/FD (tjob.heldRef) is the engine's reference (-ef: a
# folder renamed or replaced by another of the same path while the box waits
# is not the reference; the batches run in it); where that cannot be (no
# read right) the reference is the path, a weaker check; where /dev/fd/FD
# does not name the folder (tjob.heldTells: macOS) tjob.hold keeps its physical path
# with the fd (tjob.held). The fd is closed when the engine
# returns (its Retry runs inside, before that), and a Retry hook naming it
# is dropped (critic L5). A flag probe that ended `?` (unproven) runs again
# (critic L5, round 2). Where kfm cannot read devices (find without -printf,
# tjob.findPrints, and no stat that reads one, JSD not 1 or 2) the first question says
# so (DNOX), whatever the flag (BSD -x does not stop at an operand that is
# itself a mount point). No target (`..`): nothing, silently; targets that S7 keeps and
# none other: a message box saying so
fv.fm._delete() {
    local __fvm_an __fvm_d __fvm_e __fvm_f='' __fvm_ref __fvm_n=$__FV_FM_DNOTE RESULT=''
    local -a __fvm_tg=() fmdl_kk=() fmdl_it=() fmdl_kd=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then fv.fm._plDelete "$__fvm_an"; return 0; fi
    if ! fv.fm._targets "$__fvm_an" __fvm_tg; then
        if (( REPLY )); then fv.fm._msg '%s' 'Cannot delete: a folder that holds this panel, or a root'; fi
        return 0
    fi
    fv.fm._lgNames "$__fvm_an" __fvm_tg
    if (( ! ${#__fvm_tg[@]} )); then return 0; fi
    # (one target a plugin stands on: one box, no question, no hold)
    if (( ${#__fvm_tg[@]} == 1 )) && fv.fm._srcStop "$__fvm_an" "${__fvm_tg[@]}" delete; then return 0; fi
    __fvm_d=${__FV_FM_D[$__fvm_an]} __fvm_ref=${__FV_FM_D[$__fvm_an]}
    tjob.hold "$__fvm_d" || :
    __fvm_f=$RESULT
    if [[ -n $__fvm_f ]]; then tjob.heldRef "$__fvm_f"; __fvm_ref=$RESULT; fi
    # (a probe that ended `?` — unproven — is run again at each F8: critic L5)
    if [ "$__FV_FM_JRX" = "?" ]; then __FV_FM_JRX='' __FV_FM_JRP=''; fi
    fv.fm._delRx || :
    # (no device source — find without -printf, no stat that reads one —: the scan cannot tell a mount point, whatever the flag)
    if ! tjob.findPrints && ! [[ $__FV_FM_JSD == [12] ]]; then __fvm_n+=$'\n'$__FV_FM_DNOX; fi
    if fv.fm._confirm "$__fvm_an" __fvm_tg "$__fvm_n" fmdl_kk; then
        for __fvm_e in "${!__fvm_tg[@]}"; do
            fv.fm._lgPath "$__fvm_an" "${__fvm_tg[__fvm_e]}" || continue
            fmdl_it+=("$REPLY") fmdl_kd+=("${fmdl_kk[__fvm_e]-}")
        done
        fv.fm._did "$__fvm_an"
        fv.fm.delItems fmdl_it "$__fvm_ref" fmdl_kd || :
    fi
    if [[ -n $__fvm_f ]]; then
        exec {__fvm_f}<&-
        if [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ] && [ "${__FV_FM_EH[1]-}" = "$__fvm_ref" ]; then __FV_FM_EH=(); fi
    fi
    return 0
}

# ---- kfm's jobs: the runner with a box, a jail and long names ------------------------------
# What kfm adds to the job runner (kcl/tjob), by its calls alone: the names its engines
# use (fv.fm.jobNew, jobStage, jobRun, jobEnd: they answer in REPLY, as all of kfm's own do, and keep
# RESULT, in which the runner answers), the box that shows a job
# (TFmProgress) and the polls. With an application live those come from TFmApp.Idle
# and, after an event when one is due (a held key, D40), from TFmApp.GetEvent,
# behind the modal TFmProgress (fv.fm._jdlg: one box a job, executed again by each
# jobRun, drawn at most 10 times a second); without one (headless: the tests' path)
# from fv.fm._jonw itself.
#
# How the stages call it: delete (17, fv.fm.delItems): jobNew Delete;
# tjob.scan items (rc 1: cancelled; the TJOB_MOUNTS mount check); tjob.split + tjob.add -w
# (rm -rf [--one-file-system | -x] -- items…); jobRun; the `-e` check per
# item; jobEnd. Copy (18, fv.fm.copyItems): jobNew Copy; jobStage T (REPLY =
# S); tjob.scan; tjob.split + tjob.add -w -c T FD -k (cp -R -P -p [-v] -- /SRC… ./S/);
# jobRun (rc 1: cancelled, staging gone: done); ttreecmp.read and ttreecmp.compare
# over the items of failed batches; the finish as more batches of the same
# job (tjob.keep: a cancel leaves S to jobEnd; mv -n -- ./S/NAME… ./;
# jobRun); jobEnd; its conflicts (19): fv.fm._cfAll after the scan, and
# the finish's batches in T's folders (BTF, BLF). Move (20) runs its tools the same way.

# fv.fm.jobNew [-s] [-t] [--] TITLE — a job of kfm's (tjob.new -m kfm: the names `.kfm-job-…` on the disk, `kfm: …` in
# the messages; -s, -t as tjob.new's; rc 1 one is open, nothing changed), TITLE its box's title. The options end at
# the first other word or at `--`. Emptied with it: the box (one that a job ended without kfm has left is deleted
# first), what kfm notes of a batch by its number, the index of the job's messages (fv.fm._eidx)
fv.fm.jobNew() {
    local RESULT='' __fvm_s='' __fvm_t=''
    while :; do
        if [ "${1-}" = -s ]; then __fvm_s=-s; shift
        elif [ "${1-}" = -t ]; then __fvm_t=-t; shift
        else
            if [ "${1-}" = -- ]; then shift; fi
            break
        fi
    done
    tjob.new ${__fvm_s:+"$__fvm_s"} ${__fvm_t:+"$__fvm_t"} -m kfm || return 1
    if ! tjob.onWait fv.fm._jonw || ! tjob.onRemove fv.fm._jonrm; then tjob.end || :; return 1; fi
    __FV_FM_JSEQ=$(( __FV_FM_JSEQ + 1 ))
    fv.fm._jbox0
    __FV_FM_JB=([title]=${1-} [dlg]='' [late]=0 [say]='' [lines]=0 [pcur]='' [last]=0 [drawn]=0 [epolls]=0 [plug]='' [born]='')
    __FV_FM_BTX=() __FV_FM_BTF=() __FV_FM_BLF=() __FV_FM_BSH=() __FV_FM_BSF=() __FV_FM_EX=() __FV_FM_EXN=0 __FV_FM_EXL=''
}

# fv.fm.jobStage T — the staging folder in T (tjob.stage), where the jail allows it:
# rc 0, REPLY its path; rc 1, REPLY: busy, notdir (none there, or no absolute path), then fv.fm._jailD's word (S8 for T, once per job: FM-N2), mkdir
fv.fm.jobStage() {
    local RESULT=''
    tjob.get stage
    if [[ -n $RESULT ]] || ! tjob.isOpen || tjob.isRunning || tjob.isCancelled; then REPLY=busy; return 1; fi
    if ! [[ -d ${1-} ]]; then REPLY=notdir; return 1; fi
    REPLY=busy
    fv.fm._jailD "$1" || return 1
    if tjob.stage "$1"; then REPLY=$RESULT; return 0; fi
    # (rc 2, a T that is no absolute path, has no word)
    tjob.get why
    REPLY=${RESULT:-notdir}
    return 1
}

# fv.fm.jobRun — the batches not run yet (tjob.run: rc; REPLY how many of the job's tools failed, kept
# with rc 3); fv.fm._jonw drives the polls. (Its own local is no __fvm_ name: a work function under it
# writes into those of its caller)
fv.fm.jobRun() {
    local RESULT='' __fvmj_r=0
    tjob.run || __fvmj_r=$?
    if (( __fvmj_r != 3 )); then tjob.get fail; REPLY=$RESULT; fi
    return "$__fvmj_r"
}

# fv.fm.jobEnd — the job closed (tjob.end: rc; REPLY its word, '' with rc 0): a job that runs cancelled
# first, then its box deleted, then the staging folder
fv.fm.jobEnd() {
    local RESULT=''
    tjob.isOpen || return 0
    if tjob.isRunning; then tjob.cancel; fi
    fv.fm._jbox0
    if tjob.end; then REPLY=''; return 0; fi
    tjob.get why
    REPLY=$RESULT
    return 1
}

# fv.fm._jbsay TEXT — the item row of the job's box, for a tool's batch without a text of
# its own (BTX): TEXT, until a progress line comes that is newer than this
# call. REPLY and RESULT kept
fv.fm._jbsay() {
    local RESULT=''
    tjob.get lines
    __FV_FM_JB[say]=$1 __FV_FM_JB[pcur]='' __FV_FM_JB[lines]=$RESULT
}
# fv.fm._jblate US — the job's box comes only when it runs for longer than US (fv.fm._jquiet)
fv.fm._jblate() { __FV_FM_JB[late]=$1; }

# fv.fm._jonw — the polls of a run (tjob.onWait): with an application live behind
# TFmProgress (fv.fm._jdlg), a job with JB[late] and no box yet first without it
# (fv.fm._jquiet: with a box on the desktop, from an earlier run, an idle tick of a
# quiet one would end that box, not modal, and kfm with it); else here (tjob.poll 1,
# JTICK after each poll). JB[born]: when the job first ran. A plugin's job is run by
# its member: its IFS and set options are not the box's
fv.fm._jonw() {
    __FV_FM_JB[last]=0
    if [[ -z ${__FV_FM_JB[born]-} ]]; then __FV_FM_JB[born]=${EPOCHREALTIME//[!0123456789]/}; fi
    if [[ -n ${__FV_FM_JB[plug]-} ]]; then
        local - IFS=$' \t\n'
        set +e +u +f +C +a +o pipefail +o posix
    fi
    if [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} && -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        if [[ -z ${__FV_FM_JB[dlg]-} ]] && (( ${__FV_FM_JB[late]:-0} )); then fv.fm._jquiet "${__FV_FM_JB[late]}"; fi
        if tjob.isRunning; then fv.fm._jdlg; fi
        return 0
    fi
    while tjob.isRunning; do
        tjob.poll 1
        if [[ -n $__FV_FM_JTICK ]]; then "$__FV_FM_JTICK" || :; fi
    done
}

# fv.fm._jonrm PATH — what is left of a staging folder (tjob.onRemove; here and in the
# watchdog): names in it that are longer than the runtime's, by Windows' rd
fv.fm._jonrm() {
    local -a __fvml_c=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && fv.fm._lgCmd __fvml_c rd "$1"; then tjob.tool /dev/null "${__fvml_c[@]}" || :; fi
}

# fv.fm._late T US — rc 0: US microseconds have gone since T, or T is still
# to come (the clock was set back: what waits for a time must not wait for
# that one)
fv.fm._late() {
    local __fvm_d=$(( ${EPOCHREALTIME//[!0123456789]/} - $1 ))
    (( __fvm_d >= $2 || __fvm_d < 0 ))
}

# fv.fm._jquiet US — the running job polled without its box for at most US
# (JB[late]; a count, "counting" below: a short one must not flash a box).
# The waits are reads of a key: the first event ends them — it goes back to
# fv.drivers' slot, for the panel when the job ends in time; the box would
# swallow it (Space, Down, Space typed fast), so with a key waiting it comes
# only after 4 times US — and an Esc or Ctrl+C brings the box at once (which cancels on it).
# A plugin's job counts US from its first run (JB[born]), a key typed for all its runs
# (JB[typed]), and drops a mouse press
fv.fm._jquiet() {
    local __fvm_0=${EPOCHREALTIME//[!0123456789]/} __fvm_k=0 __fvm_z
    # (a plugin's job: the time of the job, not of a run, and a key counts for all its runs)
    if [[ -n ${__FV_FM_JB[plug]-} ]]; then __fvm_0=${__FV_FM_JB[born]:-$__fvm_0} __fvm_k=${__FV_FM_JB[typed]:-0}; fi
    printf -v __fvm_z '0.%06d' "$(( __FV_FM_JTF < 20000 ? 20000 : __FV_FM_JTF ))"
    while tjob.isRunning && ! fv.fm._late "$__fvm_0" "$(( $1 * (__fvm_k ? 4 : 1) ))"; do
        tjob.poll 0
        if (( __fvm_k )) || ! tjob.isRunning; then continue; fi
        tjob.guard "$__fvm_z"
        fv.app._progGetEvent "$FV_APP" "$__fvm_z" || { tjob.guard; return 0; }
        tjob.guard
        # (put back, it does not come to fv.fm._press again: here)
        if [ "$FV_EV_WHAT" = evMouseDown ]; then
            # (a plugin's job: dropped — put back, it pressed Cancel where the box came up)
            if [[ -n ${__FV_FM_JB[plug]-} ]]; then continue; fi
            fv.fm._press
        fi
        if [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then continue; fi
        fv.drivers.putEvent
        if [ "$FV_EV_WHAT" = evKeyDown ] && [[ $FV_EV_KEY == kbEsc || $FV_EV_KEY == kbCtrlC ]]; then return 0; fi
        __fvm_k=1 __FV_FM_JB[typed]=1
    done
}

# fv.fm._jdlg — the TUI run: TFmProgress over the middle of the desktop (64
# wide, 9 high: fv.fm._msg's frame; the title, the current item, `n of N`,
# the bar, [Cancel] — not the default button: Enter does nothing, L5),
# inserted on the desktop (it shows while a run goes on without keys) and
# executed: the polls come from TFmApp.Idle / GetEvent, the job's end closes
# it (cmOK). Closed with the job running: by Esc, Ctrl+C, [Cancel] (a click,
# Alt+C) — the job cancelled (tjob.cancel); by the end of the key input
# (headless) — the job runs on to its end without keys (tjob.poll 1,
# each change shown: fv.dlg's gauge's rule), as it does when the dialog
# cannot be made. A plugin's job (JB[plug]) is cancelled at the end of the input
# too, and every cancel here marks PLX; its title is foreign text: cut to the box. One dialog a job: it stays on the desktop (not modal, no
# event is read) when the batches are done, the job's next fv.fm.jobRun
# executes it again, with the rows of the new phase; fv.fm._jbox0 deletes it.
# One that does not fit the screen any more, or is narrower than a new one
# (fv.fm._jfit: a resize), is replaced by a new one: before it is executed,
# and in the middle of a run (fv.fm._jtick ends it with JB[redo] 1). Wider
# than the screen it would be under the cover, where Esc does not reach it
fv.fm._jdlg() {
    local __fvm_w __fvm_x __fvm_y __fvm_d __fvm_i __fvm_sw __fvm_sh __fvm_t
    while :; do
        __fvm_d='' __FV_FM_JB[redo]=''
        if ! fv.fm._jfit; then fv.fm._jbox0; fi
        if [[ -n ${__FV_FM_JB[dlg]} && -n ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then
            __fvm_d=${__FV_FM_JB[dlg]}
            fv.fm._jshow
            fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
        else
            __fvm_t=${__FV_FM_JB[title]-}
            if [[ -n ${__FV_FM_JB[plug]-} ]]; then fv.fm._nm "$__fvm_t" "$(( __fvm_w - 16 ))"; __fvm_t=$REPLY; fi
            if fv.views._newReserved "$FV_DESKTOP" fmjob TFmProgress "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 9 ))" "$__fvm_t"; then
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
        fi
        if [[ -z $__fvm_d || -z ${__FV_FM_JB[redo]} ]] || (( __FV_VW_EOF )) || ! tjob.isRunning; then break; fi
    done
    if tjob.isRunning; then
        if [[ -n ${__FV_FM_JB[plug]-} ]] && { [[ -n $__fvm_d ]] || (( __FV_VW_EOF )); }; then
            tjob.cancel
            __FV_FM_PLX=1
        elif [[ -z $__fvm_d ]] || (( __FV_VW_EOF )); then
            while tjob.isRunning; do tjob.poll 1; fv.fm._jshow; fv.views._showNow; done
        else tjob.cancel; fi
    fi
    tjob.get state
    if ! [ "$RESULT" = done ]; then fv.fm._jbox0; fi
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

# fv.fm._jshow — the dialog's rows from the job (tjob.state), each drawn only when its
# text changed (fv.fm._jset). A scan's batch: `Scanning…`, `E entries` (the
# count so far), the bar by the items reached. A tool's: the current item —
# fv.fm._jsrc of the last progress line cut from the left to the row
# (fv.fm._lcut: the name's end shows), `…` when it gives none — before any
# progress line, or any since fv.fm._jbsay, BTX[b], the running batch's own text (stage 18: a cp without
# -v), else JB[say], when set (stage 17: `Deleting…`, rm has no -v);
# `n of N`; a manifest's (stage 16), a work batch's: `Verifying…`, `n of N`; a
# count's: `Counting…`, `E entries`, no bar; the
# bar (fv.dlg's TDlgGauge's look; ASCII mode # and :).
# A plugin's job (JB[plug]): a scan as above, every other batch alike (-i and -l
# too): the first row the progress line, else what the plugin said, else the
# tool's name (fv.fm._jwho); with one batch in the job the seconds since its first
# run and no bar, with more — or a work batch that says how many — `n of N` and the bar
fv.fm._jshow() {
    local __fvm_d=${__FV_FM_JB[dlg]-} __fvm_n __fvm_m __fvm_w __fvm_t __fvm_f __fvm_p=0 RESULT='' REPLY=''
    local __fvm_a='█' __fvm_e='░'
    local -A __fvm_st=()
    if [[ -z $__fvm_d || -z ${__FV_VW_LIVE[$__fvm_d]-} ]]; then return 0; fi
    local -n __fvm_dd=${__fvm_d}_data
    __fvm_w=$(( ${__fvm_dd[SizeX]:-4} - 4 ))
    tjob.state __fvm_st
    __fvm_n=${__fvm_st[n]} __fvm_m=${__fvm_st[of]}
    if [ "${__fvm_st[kind]}" = scan ]; then
        fv.fm._jset 0 "Scanning$__FV_FM_DOTS"
        fv.fm._jset 1 "${__fvm_st[ents]} entries"
    elif [[ -n ${__FV_FM_JB[plug]-} ]]; then
        if (( __fvm_st[lines] == ${__FV_FM_JB[lines]:-0} )); then __fvm_st[cur]=''; fi
        if [[ -z ${__fvm_st[cur]} ]]; then
            fv.fm._jwho "${__fvm_st[b]}" "$__fvm_w"
            fv.fm._jset 0 "$REPLY"
            __FV_FM_JB[pcur]=''
        elif ! [ "${__fvm_st[cur]}" = "${__FV_FM_JB[pcur]-}" ]; then
            __FV_FM_JB[pcur]=${__fvm_st[cur]} __fvm_t=$__FV_FM_ELL
            if fv.fm._jsrc "${__fvm_st[cur]}"; then fv.fm._lcut "$REPLY" "$__fvm_w"; __fvm_t=$REPLY; fi
            fv.fm._jset 0 "$__fvm_t"
        fi
        tjob.count
        # (one batch: the seconds, but a work batch that says how many: `n of N`)
        if (( RESULT == 1 )) && ! { [ "${__fvm_st[kind]}" = work ] && (( __fvm_m > 0 )); }; then
            __fvm_t=${EPOCHREALTIME//[!0123456789]/}
            __fvm_t=$(( (__fvm_t - ${__FV_FM_JB[born]:-$__fvm_t}) / 1000000 ))
            fv.fm._jset 1 "$(( __fvm_t > 0 ? __fvm_t : 0 )) s"
            fv.fm._jset 2 ''
            return 0
        fi
        # (-i with -l: n counts progress lines alone, the batches done are b)
        if [ "${__fvm_st[kind]}" = own ]; then
            if (( __fvm_n < __fvm_st[b] )); then __fvm_n=${__fvm_st[b]}; fi
            if (( __fvm_n > __fvm_m )); then __fvm_n=$__fvm_m; fi
        fi
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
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
            if fv.fm._jsrc "${__fvm_st[cur]}"; then fv.fm._unTx "$REPLY"; fv.fm._lcut "$REPLY" "$__fvm_w"; __fvm_t=$REPLY; fi
            fv.fm._jset 0 "$__fvm_t"
        fi
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
    fi
    if (( FV_VIDEO_ASCII )); then __fvm_a='#' __fvm_e=':'; fi
    # (6, not 5: a static text breaks a line that reaches its width, and the percent was lost)
    __fvm_w=$(( __fvm_w - 6 ))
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

# fv.fm._jwho B W — REPLY = the first row of a plugin's box while it has no
# progress line, cut to W cells: what the plugin said (fv.fm._jbsay), else the name
# of batch B's tool (B past the last: of the last), '' for `sh` and a work batch
fv.fm._jwho() {
    local RESULT='' __fvm_b=$1 __fvm_t=${__FV_FM_JB[say]-}
    if [[ -z $__fvm_t ]]; then
        tjob.count
        if (( __fvm_b >= RESULT )); then __fvm_b=$(( RESULT - 1 )); fi
        if tjob.toolOf "$__fvm_b" && ! [ "$RESULT" = sh ]; then __fvm_t=$RESULT; fi
    fi
    fv.fm._nm "$__fvm_t" "$2"
}

# fv.fm._jwhy — the caller's __fvm_w = one line for the user about the job of this
# call (TFmPlugin.Why), '' when no tool failed or there was no job: of the first
# batch whose status is not 0 and that is no -i one, else of the first such -i one:
# status 126 or 127 its first line whole; else its first line without `TOOL: `;
# else what the status says. At most 1000 characters, control characters `?`
fv.fm._jwhy() {
    __fvm_w=''
    # (the job of this call, and no newer one since: kfm's, or a nested call's)
    [[ -n $__FV_FM_PLJ && $__FV_FM_PLJ == "$__FV_FM_JSEQ" ]] || return 0
    local RESULT='' REPLY='' __fvm_n __fvm_b __fvm_x='' __fvm_i='' __fvm_t __fvm_s __fvm_l=''
    tjob.count
    __fvm_n=$RESULT
    for (( __fvm_b = 0; __fvm_b < __fvm_n; __fvm_b++ )); do
        # (a batch that never ran has no status; '' is a tool that could not be killed)
        [[ -n ${TJOB_STATUS[__fvm_b]+x} ]] || continue
        if [ "${TJOB_STATUS[__fvm_b]}" = 0 ]; then continue; fi
        tjob.toolOf "$__fvm_b" || :
        if [ "$REPLY" = info ]; then __fvm_i=${__fvm_i:-$__fvm_b}; continue; fi
        __fvm_x=$__fvm_b
        break
    done
    __fvm_x=${__fvm_x:-$__fvm_i}
    [[ -n $__fvm_x ]] || return 0
    tjob.toolOf "$__fvm_x" || :
    __fvm_t=$RESULT
    if [[ -z $__fvm_t ]] || [ "$__fvm_t" = sh ]; then __fvm_t='the tool'; fi
    __fvm_s=${TJOB_STATUS[__fvm_x]}
    for __fvm_b in "${!TJOB_LINES[@]}"; do
        if [ "${TJOB_LINES_BATCH[__fvm_b]}" = "$__fvm_x" ]; then __fvm_l=${TJOB_LINES[__fvm_b]}; break; fi
    done
    if [ "$__fvm_s" = 126 ] || [ "$__fvm_s" = 127 ]; then __fvm_w=${__fvm_l:-"$__fvm_t cannot be run"}
    elif [[ -n $__fvm_l ]]; then __fvm_w=${__fvm_l#"$__fvm_t: "}
    elif [[ -z $__fvm_s ]]; then __fvm_w="$__fvm_t could not be stopped"
    elif (( __fvm_s == 125 )); then __fvm_w="$__fvm_t was not started"
    elif (( __fvm_s == 254 )); then __fvm_w="$__fvm_t: its status was lost"
    elif (( __fvm_s >= 129 && __fvm_s <= 192 )); then __fvm_w="$__fvm_t was killed (signal $(( __fvm_s - 128 )))"
    else __fvm_w="$__fvm_t ended with status $__fvm_s"; fi
    __fvm_w=${__fvm_w//[[:cntrl:]]/?}
    __fvm_w=${__fvm_w:0:1000}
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
    tjob.guard
    if (( ! __FV_FM_IDL || FV_COMMANDSETCHANGED )) || tjob.isRunning; then fv.app._progIdle "$1" || :; fi
    if tjob.isRunning; then
        if [[ -n ${__FV_FM_JB[dlg]-} ]]; then fv.fm._jtick; fi
    elif [[ ${__FV_FM_LZ[*]} == *1* ]] && (( ! __FV_FM_COVER )); then fv.fm._lzTick
    else __FV_FM_LZP=0; fi
    return 0
}
# TFmApp.GetEvent [TIMEOUT] (func) — TProgram's (in the menu and the key list
# a key may be changed: fv.fm._kmap); while a job's dialog runs
# (fv.dlg's gauge's way, D40: the application's GetEvent, no swap of the
# event source): when the last poll stopped on its budget (tjob.silent '') the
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
    if ! tjob.isRunning || [[ -z ${__FV_FM_JB[dlg]-} ]]; then
        local __fvm_rz=${__FV_VW_RESIZES:-0}
        if (( $# == 1 && __FV_FM_LZP )); then set -- "$1" 0
        elif (( $# == 1 && __FV_FM_IDL >= __FV_FM_TQN && ! FV_VIDEO_RESIZED )) && ! tjob.isRunning \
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
    local __fvm_r=0 __fvm_y __fvm_z=${RESULT-}
    # (no answer: the last poll stopped on its budget, there may be more at once)
    tjob.silent || :
    __fvm_y=$RESULT RESULT=$__fvm_z
    # (bash 5.1: a read whose timeout is lost as a tool ends is ended by the watchdog; over again at the idle tick)
    tjob.guard "${2:-${FV_IDLE_TIMEOUT:-1}}" || tjob.guard 1
    if [[ -z $__fvm_y ]]; then fv.app._progGetEvent "$1" 0 || __fvm_r=$?
    else
        __fvm_y=$(( __fvm_y / 4 ))
        if (( $# > 1 || __fvm_y >= 50000 || __fvm_y < 0 || __FV_FM_JTF >= 50000 )); then fv.app._progGetEvent "$@" || __fvm_r=$?
        else
            printf -v __fvm_z '0.%06d' "$(( __fvm_y < __FV_FM_JTF ? __FV_FM_JTF : __fvm_y ))"
            fv.app._progGetEvent "$1" "$__fvm_z" || __fvm_r=$?
        fi
    fi
    tjob.guard
    if (( __fvm_r )); then return "$__fvm_r"; fi
    if [ "${FV_EV_WHAT:-evNothing}" = evNothing ] || ! tjob.isRunning; then return 0; fi
    if ! fv.fm._late "${__FV_FM_JB[last]}" 100000; then return 0; fi
    __fvm_y=${RESULT-} __fvm_z=${REPLY-} __FV_FM_JB[epolls]=$(( __FV_FM_JB[epolls] + 1 ))
    fv.fm._jtick
    RESULT=$__fvm_y REPLY=$__fvm_z
    return 0
}
# fv.fm._jtick — a poll from the UI: tjob.poll 0, the dialog's rows
# (fv.fm._jshow: at most 10 times a second, JB[drawn], and once the job no
# longer runs), the time noted (JB[last]); the job no longer running ends
# the dialog (cmOK), and so does a resize it does not fit (JB[redo] 1:
# fv.fm._jdlg makes a new one)
fv.fm._jtick() {
    local __fvm_w __fvm_x __fvm_y __fvm_sw __fvm_sh
    tjob.poll 0
    __FV_FM_JB[last]=${EPOCHREALTIME//[!0123456789]/}
    if ! tjob.isRunning || fv.fm._late "${__FV_FM_JB[drawn]}" 100000; then
        fv.fm._jshow
        __FV_FM_JB[drawn]=${__FV_FM_JB[last]}
    fi
    if ! tjob.isRunning && [[ -n ${__FV_FM_JB[dlg]} && -n ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then
        fv.views.endModal "${__FV_FM_JB[dlg]}" cmOK || :
    elif ! [ "${__FV_FM_JB[rsz]-}" = "${__FV_VW_RESIZES:-0}" ]; then
        __FV_FM_JB[rsz]=${__FV_VW_RESIZES:-0}
        if ! fv.fm._jfit; then __FV_FM_JB[redo]=1; fv.views.endModal "${__FV_FM_JB[dlg]}" cmOK || :; fi
    fi
}
# TFmProgress.HandleEvent — Ctrl+C ends the dialog with cmCancel, as Esc
# (during a job Ctrl+C is cancel: §7.3, FM-D14); Enter does nothing (a key
# typed ahead of the box must not cancel the job: L5), in a plugin's job no plain
# character (typed for the panel, `c` or Space would press Cancel); else TDialog's
fv.fm._jEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && { [ "$FV_EV_KEY" = kbCtrlC ] || [ "$FV_EV_KEY" = kbEnter ] \
        || { [[ -n ${__FV_FM_JB[plug]-} ]] && [ "$FV_EV_KEY" = kbChar ]; }; }; then
        if [ "$FV_EV_KEY" = kbCtrlC ]; then fv.views._virt "$1" EndModal cmCancel || :; fi
        fv.views.clearEvent "$1"
        return 0
    fi
    fv.dialogs._dlgEvent "$@"
}

# ---- verify and errors (stage 16, PLAN §6.6, §6.8, S3, S4, FM-D4) -------------------------
# What move's verify (stage 20) and the end of every engine (17-20) build on. The
# manifests of a source and its copy and their compare are kcl/ttreecmp; here is the
# error list.
#
# The error list (§6.8, FM-D4): the items that are not complete, one row per
# path, each with kfm's reason (from the file system) and, best effort and
# for display only, the message of a tool line in TJOB_LINES that names it (FM-N3: a
# name can fake such a line; it decides nothing; TJOB_LINES indexed once per job,
# fv.fm._eidx). The end-of-job dialog TFmErrors: "Copied 117 of 120; 3
# failed", a list of "name — message" (fv.fm._nm: the sanitizer of names on
# screen), [Retry failed] (only with a hook) and [Close], the default. Retry
# runs the engine's registered hook again over the failed items, with the
# words (the answers) it was registered with; the counts stay those of the
# whole operation.
#
# The API (each returns, none exits):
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
#                kept. rc 0. With __fvmc_ug (Alt+F9): nothing, but TOTAL is left there
# How the stages call it (README "Verify and errors"): move (20) after the
# finish: ttreecmp.read SRC A; ttreecmp.read PLACED B; P from the finish (per
# item: `.` when its staged copy was moved into place whole, else the paths
# a merge placed); ttreecmp.compare A B P; `rm -f --` batches of TTREECMP_FILES (each checked
# right before it: no folder on its paths become a link — README's TOCTOU
# note), `rmdir --` of TTREECMP_FOLDERS;
# per item with TTREECMP_VERDICT: ttreecmp.why, errAdd. Every engine: errNew and errRetry FN
# ANSWERS… before its job, errAdd per failed item, jobEnd, errEnd.

# fv.fm._mname M — rc 0: M can name a manifest or a list (an identifier; not
# __fvm…, which this unit's namerefs and work state would meet as their own)
fv.fm._mname() {
    [[ $1 =~ ^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_][ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]*$ ]] && ! [ "${1:0:5}" = __fvm ]
}

# fv.fm.errNew — see above (EIN is left alone: a retry's engine calls it)
fv.fm.errNew() { __FV_FM_EP=() __FV_FM_EM=() __FV_FM_ET=() __FV_FM_EH=() __FV_FM_EPX=(); }

# fv.fm.errRetry FN ARG… — see above
fv.fm.errRetry() {
    if [[ -z ${1-} ]] || ! declare -F -- "$1" >/dev/null; then return 2; fi
    __FV_FM_EH=("$@")
}

# fv.fm._eidx — TJOB_LINES indexed for fv.fm.errAdd (EX: `k` + a path a line names →
# the first such line): per line its candidates — the text after each quote
# (' "), and after its first `: ` (BSD's `TOOL: PATH: …`) —, each cut at a
# quote or a `: ` (or the line's end), and its folders too (cut at each `/`).
# Grown as TJOB_LINES grows (EXN the lines in it, EXL the last one's text: a TJOB_LINES that
# is not the one indexed — a new job's — starts it over)
fv.fm._eidx() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i __fvm_l __fvm_c __fvm_p __fvm_k __fvm_b
    local -a __fvm_cs=()
    if (( __FV_FM_EXN > ${#TJOB_LINES[@]} )) || { (( __FV_FM_EXN )) && ! [ "${TJOB_LINES[__FV_FM_EXN - 1]}" = "$__FV_FM_EXL" ]; }; then
        __FV_FM_EX=() __FV_FM_EXN=0
    fi
    for (( __fvm_i = __FV_FM_EXN; __fvm_i < ${#TJOB_LINES[@]}; __fvm_i++ )); do
        __fvm_l=${TJOB_LINES[__fvm_i]} __fvm_cs=()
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
    __FV_FM_EXN=${#TJOB_LINES[@]} __FV_FM_EXL=''
    if (( __FV_FM_EXN )); then __FV_FM_EXL=${TJOB_LINES[__FV_FM_EXN - 1]}; fi
}

# fv.fm.errAdd PATH [TEXT] — see above. The tool's message: the part after
# the last `: ` of the first TJOB_LINES line that names PATH (its control characters
# `?`, as TJOB_LINES has them: fv.fm._eidx); '' none. ET keeps it, EM the TEXT;
# EPX the row of each path (one row a path: each new TEXT joined by `; `, the
# first message kept)
fv.fm.errAdd() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_s=${1-} __fvm_t='' __fvm_i
    __fvm_s=${__fvm_s//[[:cntrl:]]/?}
    if [[ -n $__fvm_s ]]; then
        fv.fm._eidx
        __fvm_i=${__FV_FM_EX[k$__fvm_s]-}
        if [[ -n $__fvm_i ]]; then __fvm_t=${TJOB_LINES[__fvm_i]} __fvm_t=${__fvm_t##*': '}; fi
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
    if [[ -n ${__fvmc_ug-} ]]; then __fvmc_ug=${2:-0}; return 0; fi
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
        fv.fm._unTx "${__fvm_d:-${__FV_FM_EM[__fvm_k]:-failed}}"
        fv.fm._nm "$REPLY" "$__fvm_c"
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
# in: a path, or /dev/fd/FD (tjob.heldRef) of one the caller holds open
# (fv.fm._delete: the folder as it was when the question was asked); '' no
# such check (and no pinning: 4.). KINDS (an array by name, ITEMS' indexes):
# each item's kind as the question saw it (the panel's) — d a real folder
# (non-empty, or not readable: the X10 question was asked), e a real folder
# that was empty (no X10 question: it must still be empty), l a link, f
# anything else; '' not checked. YES (an array by name, ITEMS' indexes): ''
# or tjob.heldRef's word, a folder held open whose mount question (3.) was answered Yes —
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
# 2. The pre-scan (tjob.scan with the items' folder as TOP: the counts; TJOB_MOUNTS 1
#    another device under an item, 2 the item itself on another device than
#    its folder — a mount point —, '' not known: a scan whose TOP batch
#    failed, a batch whose item records do not match its items, no device
#    source), the box `Scanning…`. Cancelled: rc 1, every item not refused
#    listed `not deleted (cancelled)` (critic L2: the box counts none
#    deleted). The devices: find's -printf %D, else (macOS, FreeBSD,
#    busybox) per item `find -P PATH -exec stat -c|-f %d {} +` — the stat
#    fv.fm._delRx proved (JSD) —, else none.
# 3. The mount question (§6.7, critic H2): each item TJOB_MOUNTS marks asks
#    (fv.fm._ask, No the default) `Folder D holds a mount point (another file
#    system): what is on it may be deleted too. Delete it?` (`is a mount
#    point` for TJOB_MOUNTS 2), whatever the flag below: an rm that takes the flag
#    may ignore it (uutils), and BSD's -x does not stop at an operand that is
#    itself a mount point. TJOB_MOUNTS '' asks `kfm cannot tell whether folder D is or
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
#    since stays, critic L1), through tjob.split and tjob.add -w (the scan's
#    entries) and jobRun: the box `Deleting…`, `n of N` (entries, a batch at
#    a time: no -v, whose output the Windows runtimes would read a byte a
#    syscall). With REF each batch runs in the held folder (tjob.add -c:
#    cd -P to the folder's path, `-ef` the held fd, else the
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
#    point` / `holds a mount point` where TJOB_MOUNTS marked it, else `not deleted` —,
#    rm's message attached for display only (FM-N3: errAdd's TJOB_LINES index,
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
# batches' rm), fv.fm._delRx's once a session (tjob.tool)

# fv.fm.delItems ITEMS [REF [KINDS [YES]]] — see above. Its __fvmd_* locals
# are fv.fm._delChk's input and output (dynamic scope)
fv.fm.delItems() {
    local __fvmd_ref=${2-} __fvm_r=0 __fvm_k __fvm_j __fvm_i __fvm_w __fvm_p __fvm_t __fvm_q __fvm_g='' __fvm_cx=0 __fvm_s=0
    local __fvm_hf='' __fvm_own=0 __fvm_out=0 __fvm_d='' __fvm_top='' __fvm_y __fvm_fs=1 __fvm_n RESULT=''
    local -a __fvmd_it=() __fvmd_kd=() __fvmd_ok=() __fvm_sc=() __fvm_jx=() __fvm_je=() __fvm_yr=() __fvm_pre=() __fvm_a=() __fvm_o=()
    local -a __fvm_bi=() __fvm_hk=() __fvm_gr=() __fvm_sk=() __fvm_ss=()
    local -A __fvmd_rf=() __fvm_ix=()
    local __fvm_wr=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if ! fv.fm._mname "${1-}" || { [[ -n ${3-} ]] && ! fv.fm._mname "$3"; } || { [[ -n ${4-} ]] && ! fv.fm._mname "$4"; }; then return 2; fi
    if tjob.isOpen; then return 2; fi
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
        if tjob.heldNum "$__fvmd_ref"; then __fvm_hf=$RESULT
        elif tjob.hold "$__fvmd_ref"; then __fvm_hf=$RESULT __fvm_own=1; fi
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
        tjob.scan -d "$__FV_FM_JSD" __fvm_sc "$__fvm_top" || __fvm_q=$?
        if (( __fvm_q )); then fv.fm.jobEnd || :; __fvm_r=1; fi
        # (the scan's answers by item, ITEMS' index: the list shrinks below)
        for (( __fvm_j = 0; __fvm_r == 0 && __fvm_j < ${#__fvmd_ok[@]}; __fvm_j++ )); do
            __fvm_k=${__fvmd_ok[__fvm_j]}
            __fvm_jx[__fvm_k]=${TJOB_MOUNTS[__fvm_j]-} __fvm_je[__fvm_k]=${TJOB_ENTRIES[__fvm_j]:-1}
        done
        # (the mount question, flag or not: a Yes held by its fd while the item is that folder;
        # TJOB_MOUNTS '' — not known — asks for a real folder rm -rf would go into, not for an `e` one: rmdir)
        for (( __fvm_j = 0; __fvm_r == 0 && __fvm_j < ${#__fvmd_ok[@]}; __fvm_j++ )); do
            __fvm_k=${__fvmd_ok[__fvm_j]} __fvm_p=${__fvmd_it[__fvmd_ok[__fvm_j]]}
            if [ "${__fvm_jx[__fvm_k]}" = 0 ]; then __fvm_o+=("$__fvm_k"); continue; fi
            if [[ -z ${__fvm_jx[__fvm_k]} ]] && { [ "${__fvmd_kd[__fvm_k]}" = e ] || [[ -L $__fvm_p || ! -d $__fvm_p ]]; }; then __fvm_o+=("$__fvm_k"); continue; fi
            if [[ -n ${__fvm_yr[__fvm_k]} ]] && tjob.heldPath "$__fvm_p" "${__fvm_yr[__fvm_k]}"; then __fvm_o+=("$__fvm_k"); continue; fi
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
            if tjob.hold "$__fvm_p"; then __FV_FM_DYF+=("$RESULT"); tjob.heldRef "$RESULT"; __fvm_yr[__fvm_k]=$RESULT; fi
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
                if (( __fvm_i < 2 )); then tjob.split __fvm_sc; __fvm_ss=("${TJOB_SPLIT[@]}")
                else __fvm_ss=("${!__fvm_o[@]}" "${#__fvm_o[@]}"); fi
                for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_ss[@]}; __fvm_j++ )); do
                    __fvm_a=("${__fvm_pre[@]}") __fvm_w=0
                    if (( __fvm_i % 2 )); then __fvm_a=(rmdir --); fi
                    for (( __fvm_y = __fvm_ss[__fvm_j]; __fvm_y < __fvm_ss[__fvm_j + 1]; __fvm_y++ )); do
                        __fvm_a+=("${__fvm_sc[__fvm_y]}") __fvm_w=$(( __fvm_w + __fvm_je[__fvm_o[__fvm_y]] ))
                    done
                    if [[ -n $__fvm_hf ]]; then tjob.add -w "$__fvm_w" -c "$__fvm_d" "$__fvm_hf" -- "${__fvm_a[@]}" || continue
                    else tjob.add -w "$__fvm_w" -- "${__fvm_a[@]}" || continue; fi
                    # (its number, for each of its items; one refused, not run, has none)
                    for (( __fvm_y = __fvm_ss[__fvm_j]; __fvm_y < __fvm_ss[__fvm_j + 1]; __fvm_y++ )); do __fvm_bi[__fvm_o[__fvm_y]]=$RESULT; done
                done
            done
            __fvm_q=0
            fv.fm.jobRun || __fvm_q=$?
            if (( __fvm_q == 1 )); then __fvm_cx=1; fi
            # (the file system says what is left: through the folder's path while it is the held one;
            # once it is not, no status says an item went: each is `not checked` (critic H1), or, its
            # batch refused (125, or not even taken), `not deleted`)
            if [[ -n $__fvm_hf ]] && ! tjob.held "$__fvm_d" "$__fvm_hf"; then __fvm_fs=0; fi
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]}
                if (( ! __fvm_fs )); then
                    __fvm_w='not checked: its folder moved during the delete'
                    if [[ -z ${__fvm_bi[__fvm_k]-} ]] || [ "${TJOB_STATUS[${__fvm_bi[__fvm_k]}]-}" = 125 ]; then __fvm_w='not deleted: its folder is no longer the one it was asked in'; fi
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
# Yes answers) closed, and the Retry hook's Yes fields emptied (/dev/fd/FD would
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

# fv.fm._delEt PATH — the row of PATH without a tool's message: the message
# that names `./NAME` (a pinned batch's operand) taken (fv.fm.errAdd's rule)
fv.fm._delEt() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i=${__FV_FM_EPX[k$1]-} __fvm_n=./${1##*/} __fvm_j
    if [[ -z $__fvm_i || -n ${__FV_FM_ET[__fvm_i]} ]]; then return 0; fi
    __fvm_n=${__fvm_n//[[:cntrl:]]/?}
    __fvm_j=${__FV_FM_EX[k$__fvm_n]-}
    if [[ -n $__fvm_j ]]; then __FV_FM_ET[__fvm_i]=${TJOB_LINES[__fvm_j]##*': '}; fi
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
                    if tjob.heldPath "$__fvm_f" "$__fvmd_ref"; then __fvm_fe[k$__fvm_f]=1; fi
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
            # (the file a plugin stands on, and what leads to it)
            if [[ -z $__fvm_w ]] && fv.fm._srcHit "$__fvm_p"; then __fvm_w=$REPLY; fi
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
        isopen) REPLY='refused: a panel has this file open' ;;
        leads) REPLY='refused: it leads to a file that a panel has open' ;;
        hasopen) REPLY='refused: it holds a file that a panel has open' ;;
        mayopen) REPLY='refused: kfm cannot tell whether it holds a file that a panel has open' ;;
        topen) REPLY='refused: a panel has the file of that name in the target open' ;;
        tleads) REPLY='refused: what the target has under that name leads to a file that a panel has open' ;;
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
    # (out of a plugin: there is no source to look at)
    if [[ -n ${__fvmc_un-} ]]; then
        if [ "$1" = went ] || [ "$1" = moved ]; then REPLY='not copied: what the plugin gave has gone from the temporary folder'
        elif [ "$1" = both ] || [ "$1" = bothf ]; then REPLY='perhaps cut short: look at what the target has under its name'
        elif [ "$1" = nohold ]; then REPLY='not copied: the temporary folder cannot be held open'
        elif [[ -n ${__fvmc_ug-} ]]; then
            if [ "$1" = topen ]; then REPLY='refused: the file of that name in the target is an archive to unpack, or a panel has it open'
            elif [ "$1" = tleads ]; then REPLY='refused: what the target has under that name leads to an archive to unpack, or to a file that a panel has open'; fi
        fi
    fi
    fv.fm._cpTxt '' "$REPLY"
}

# fv.fm._delRetry REF (PATH KIND YES)… LIST — the Retry hook (errRetry;
# stage 16's contract), never weaker than the first run: the paths of LIST
# whose triple has a KIND (`''`, d, e, l, f) are deleted again by
# fv.fm.delItems with REF, their KINDS and their YES (/dev/fd/FD: the Yes holds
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

# fv.fm._delRx [VAR] — the rm flags (JRX, JRP) and, where find has no -printf
# (tjob.findPrints), the stat that reads a device (JSD), probed once a session, before the
# job, never in a poll: in a folder of kfm's own (`.kfm-rx-PID-K`, made by
# mkdir without -p in TMPDIR — an absolute folder — else /tmp, and held
# open, tjob.hold: only that very folder is removed at the end — rm -rf,
# else find -depth -delete —, whatever the probe ended with, while it holds
# the mark kfm put in it (`.kfm-id-…`: where the hold is by physical path,
# tjob.heldTells, a folder swapped in at that path has none); one made but not held
# is removed at once by rmdir: none left behind — but one someone else moved
# away, which kfm cannot find), each tool run as a
# batch runs it (tjob.tool: env, never a shell function; the fds closed;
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
    local __fvm_t=${TMPDIR-} __fvm_p='' __fvm_i __fvm_f __fvm_r __fvm_n=0 __fvm_h='' __fvm_x=0 __fvm_v __fvm_w __fvm_m=.kfm-id-$RANDOM$RANDOM$RANDOM __fvm_pf=0 RESULT=''
    if tjob.findPrints; then __fvm_pf=1; fi
    if [[ -z $__FV_FM_JRX ]]; then __fvm_x=1; fi
    if (( ! __fvm_x )) && { (( __fvm_pf )) || [[ -n $__fvm_dv ]]; }; then [[ $__FV_FM_JRX != '?' ]]; return; fi
    if ! [[ $__fvm_t == /* && -d $__fvm_t ]]; then __fvm_t=/tmp; fi
    for (( __fvm_i = 0; __fvm_i < 16; __fvm_i++ )); do
        if ! [[ -d $__fvm_t ]]; then break; fi
        __FV_FM_NK=$(( __FV_FM_NK + 1 ))
        fv.fm._join "$__fvm_t" ".kfm-rx-$BASHPID-$__FV_FM_NK"
        __fvm_p=$REPLY
        if [[ -e $__fvm_p || -L $__fvm_p ]]; then __fvm_p=''; continue; fi
        if tjob.tool /dev/null mkdir -- "$__fvm_p" && [[ -d $__fvm_p && ! -L $__fvm_p ]]; then
            tjob.hold "$__fvm_p" || :
            __fvm_h=$RESULT
            # (made but not held: removed again — rmdir: an empty folder only, never through a link)
            if [[ -z $__fvm_h ]]; then tjob.tool /dev/null rmdir -- "$__fvm_p" || :; fi
            # (a mark of its own inside: where the hold is by physical path — tjob.heldTells — another folder put at that path has none)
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
            if tjob.tool "$__fvm_p/d$__fvm_i" stat "$__fvm_f" %d -- "$__fvm_p" \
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
        if ! { tjob.tool /dev/null mkdir -- "$__fvm_p/s" && : > "$__fvm_p/s/f"; } 2>/dev/null; then break; fi
        __fvm_r=0 __fvm_n=$(( __fvm_n + 1 ))
        if [ "$__fvm_f" = --preserve-root=all ] && [[ $__FV_FM_JRX != - ]]; then
            tjob.tool "$__fvm_p/o$__fvm_n" rm -rf "$__FV_FM_JRX" "$__fvm_f" -- "$__fvm_p/s" || __fvm_r=$?
        else tjob.tool "$__fvm_p/o$__fvm_n" rm -rf "$__fvm_f" -- "$__fvm_p/s" || __fvm_r=$?; fi
        if (( ! __fvm_r )) && ! [[ -e $__fvm_p/s || -L $__fvm_p/s || -s $__fvm_p/o$__fvm_n ]]; then
            if [ "$__fvm_f" = --preserve-root=all ]; then __FV_FM_JRP=$__fvm_f; else __FV_FM_JRX=$__fvm_f; fi
        else tjob.tool /dev/null rm -rf -- "$__fvm_p/s" || :; fi
    done
    if (( __fvm_x )); then
        if [[ -z $__FV_FM_JRX ]]; then __FV_FM_JRX='?'; fi
        if [[ -z $__FV_FM_JRP ]]; then __FV_FM_JRP=-; fi
    fi
    if [[ ${__fvm_p##*/} == .kfm-rx-* && -d $__fvm_p && ! -L $__fvm_p && -f $__fvm_p/$__fvm_m && ! -L $__fvm_p/$__fvm_m ]] && tjob.held "$__fvm_p" "$__fvm_h"; then tjob.tool /dev/null rm -rf -- "$__fvm_p" || tjob.tool /dev/null find -P "$__fvm_p" -depth -delete || :; fi
    exec {__fvm_h}<&-
    [[ $__FV_FM_JRX != '?' ]]
}

# fv.fm._cdw N TEXT — rc 0 when TEXT (blanks around it ignored) is a lone
# `cd` (Q2: it moves the panel, a child's cd would not): REPLY = the folder
# for panel N, absolute (fv.fm._abs), or '' (`cd -` before any change:
# nothing), or the word itself, as it is, when it begins with a plugin's `NAME:`
# (fv.fm._plName: a place, not a folder; `./NAME:x` is the folder). The words
# after `cd` are split and quote-removed first (as bash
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
        # (before `\` is turned, CDPATH and the panel's folder)
        if fv.fm._plName "$__fvm_w"; then REPLY=$__fvm_w; return 0; fi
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
    fv.fm._base "$1"
    __fvm_d=${REPLY%/}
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
#                also as NAME. REF: /dev/fd/FD, the fd that holds T (a Retry's).
#                POLICY, for a name T has: '' ask (no application: listed),
#                all overwrite, skip, older (overwrite where the source is
#                newer), each ask one by one
#
# 1. T is held open for the whole copy (tjob.hold; every batch first goes
#    to T and runs there only when that is the held folder: tjob.add -c), then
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
# 3. jobStage T (S), tjob.scan (display), batches `cp -R -P -p -v -- ITEMS… S/`
#    (`… ITEM S/NAME`). On the Windows runtimes -v is dropped above CVM (50)
#    scanned entries: they read a pipe line by line, measured with 300 small
#    files at 10 to 110 lines a second, 3 to 50 s of -v around 0.3 to 3 s of
#    cp. The box then shows the batch's items (BTX) and moves by batch.
# 4. What came out (FM-N3: the tool's words decide nothing). A batch of
#    status 0 without a message: its items are complete. Every other's are compared
#    with their staged copies (fv.fm._cpVerify: ttreecmp.read, ttreecmp.compare): a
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
#    Targets are read with find's %l, NUL-ended (ttreecmp.findPrints). The folders 4. and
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
# Out of a plugin's panel (F5 there): "out of a plugin" below. Its items go by
# fv.fm.moveItems, and __fvmc_un, set by its caller alone, makes that speak of a copy.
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
    local __fvm_own=0 __fvm_r=0 __fvm_k __fvm_p __fvm_n __fvm_w='' RESULT=''
    local -a __fvmc_it=() __fvmc_nm=() __fvmc_ok=() __fvm_hk=() __fvmc_mg=() __fvmc_rt=()
    local __fvm_hf=fv.fm._cpRetry __fvm_v=Copied
    if (( __fvmc_mv )); then __fvm_hf=fv.fm._mvRetry; if [[ -z ${__fvmc_un-} ]]; then __fvm_v=Moved; fi; fi
    local -A __fvmc_rf=() __fvm_sn=()
    if ! fv.fm._mname "${1-}" || tjob.isOpen || ! [[ $__fvmc_po =~ ^(all|skip|older|each)?$ ]]; then return 2; fi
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
        tjob.heldNum "$4" || return 2
        __fvmc_fd=$RESULT
    elif [[ -d $__fvmc_t ]] && tjob.hold "$__fvmc_t"; then __fvmc_fd=$RESULT __fvm_own=1; fi
    fv.fm._cpTw
    __fvm_w=$REPLY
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
    # (what a plugin did not give; a Retry has these rows from the hook)
    __fvm_n=$(( ${#__fvmc_it[@]} - __fvmc_sn ))
    if [[ -n ${__fvmc_un-} ]] && (( ! __FV_FM_EIN )); then
        fv.fm._unRows
        __fvm_n=$(( __fvm_n + ${#__fvmc_ua[@]} ))
        for __fvm_p in ${__fvmc_ua[@]+"${__fvmc_ua[@]}"}; do __fvmc_rf[k$__fvm_p]=${__fvmc_uw[k$__fvm_p]}; done
    fi
    # (the hook: per row '' to run again, or `x` and its reason)
    for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
        __fvm_w=${__fvmc_rf[k$__fvm_p]-}
        __fvm_hk+=("$__fvm_p" "${__fvm_w:+x}" "$__fvm_w")
    done
    # (a Retry asks again: what is there by then nobody was asked about; only `skip`, which replaces nothing, goes on)
    if ! [ "$__fvmc_po" = skip ]; then __fvmc_po=''; fi
    if [[ -n $__fvmc_fd ]]; then tjob.heldRef "$__fvmc_fd"; fv.fm.errRetry "$__fvm_hf" "$__fvmc_t" "$RESULT" "$__fvmc_n" "$__fvmc_po" ${__fvm_hk[@]+"${__fvm_hk[@]}"} || :; fi
    if [[ -n ${__fvmc_un-} ]]; then fv.fm._unMarks
    else for __fvm_k in 0 1; do if [[ -n ${__FV_FM_D[__fvm_k]-} ]]; then fv.fm._reread "$__fvm_k"; fi; done; fi
    # (Alt+F9 gathers: what it has to know is handed back)
    if [[ -n ${__fvmc_ug-} ]]; then
        __fvmc_us=$(( __fvmc_us + __fvmc_sn ))
        if (( __fvmc_cx || __fvmc_no || __fvm_r == 3 )); then __fvmc_ux=1; fi
    else
        if [[ -n ${__fvmu_mv-} ]] && (( __fvmc_cx || __fvmc_no || __fvm_r == 3 )); then __fvmu_x=cancelled; fi
        fv.fm._cpNotes
    fi
    # (Cancel or Esc in a question and nothing else to tell: no box, as in MC; the list is kept)
    if (( ! __fvmc_no )); then fv.fm.errEnd "$__fvm_v" "$__fvm_n"; fi
    if (( __fvm_own )); then
        exec {__fvmc_fd}<&-
        if [ "${__FV_FM_EH[0]-}" = "$__fvm_hf" ]; then __FV_FM_EH=(); fi
    fi
    return "$__fvm_r"
}

# fv.fm._cpNotes — the notes of the finish (CPN) in one box, when there are any
fv.fm._cpNotes() {
    local __fvm_w=''
    if (( ! ${#__FV_FM_CPN[@]} )) || ! fv.fm._ui; then return 0; fi
    if (( ${#__FV_FM_CPN[@]} > 1 )); then __fvm_w=" (and $(( ${#__FV_FM_CPN[@]} - 1 )) more)"; fi
    fv.fm._msg '%s%s' "${__FV_FM_CPN[0]}" "$__fvm_w"
}

# fv.fm._cpTw — REPLY = why nothing may be copied into T, held by _fd ('' it may)
fv.fm._cpTw() {
    if ! [[ $__fvmc_t == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $__fvmc_t == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/* ) ]]; then REPLY='refused: the target is not an absolute path'
    elif ! [[ -d $__fvmc_t ]]; then REPLY='the target folder is no longer there'
    elif ! fv.fm._jailD "$__fvmc_t"; then
        case $REPLY in
            outside) REPLY='refused: the target folder is outside the jail (KFM_JAIL)' ;;
            jail) REPLY='refused: KFM_JAIL is not an absolute path of a folder' ;;
            *) REPLY='refused: the target folder cannot be checked' ;;
        esac
    elif [[ -n $__fvmc_fd ]] && ! tjob.held "$__fvmc_t" "$__fvmc_fd"; then REPLY='refused: the target folder is no longer the one it was asked for'
    else REPLY=''; fi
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
# (tjob.folder), to try names in. rc 1: none
fv.fm._cpProbe() {
    local RESULT=''
    tjob.folder || return 1
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    REPLY=$RESULT/n-$__FV_FM_NK
    mkdir -- "$REPLY" </dev/null 2>/dev/null
}

# fv.fm._cpGnu — rc 0: cp is GNU coreutils' (its --version; asked once a
# session, CPG): it creates every file of a folder it made exclusively, so
# two names that are one there are an error of the second
fv.fm._cpGnu() {
    local RESULT=''
    local -a __fvm_l=()
    if [[ -z $__FV_FM_CPG ]]; then
        tjob.sink || return 1
        tjob.tool "$RESULT" cp --version || :
        { mapfile -t -n 1 __fvm_l < "$RESULT"; } 2>/dev/null || :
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
    local __fvm_k __fvmw_cf=1 __fvmw_ph=0 __fvmw_j=0 __fvmw_i=0
    local __fvmw_p=0 __fvmw_d='' __fvm_w='not copied: the names in it could not all be checked'
    local -a __fvm_o=() __fvmw_it=() __fvmw_sk=() __fvmw_bn=() __fvmw_e=() __fvmw_y=() __fvmw_q=() __fvmw_l=()
    local -A __fvmw_se=() __fvmw_mb=() __fvmw_mt=() __fvmw_su=()
    # (does T fold case? The staging folder's name is the one tried. Only rc 1
    # says no: not known, 2 and 3, is taken for yes)
    local RESULT='' __fvm_r=0 __fvm_s
    local -a __fvm_sg=()
    tjob.get stage
    __fvm_s=$RESULT
    __fvm_sg=("${__fvm_s##*/}")
    tdirectory.foldsCase "${__fvm_s%/*}/" __fvm_sg || __fvm_r=$?
    if (( __fvm_r == 1 )); then __fvmw_cf=0; fi
    if (( ! __fvmw_cf )) && ! [[ $OSTYPE == darwin* ]]; then return 0; fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} != [rs] && -d ${__fvmc_it[__fvm_k]} && ! -L ${__fvmc_it[__fvm_k]} ]]; then __fvmw_it+=("$__fvm_k"); __fvmw_y[__fvm_k]=$__fvm_w; fi
    done
    if (( ! ${#__fvmw_it[@]} )) || fv.fm._cpGnu; then return 0; fi
    # (each item's file and its batch's number; where one could not be made the rest keeps its reason)
    for __fvm_k in "${__fvmw_it[@]}"; do
        tjob.sink || break
        __fvm_s=$RESULT
        tjob.add -i -w 0 -o "$__fvm_s" -- find -P "${__fvmc_it[__fvm_k]}" -print0 || break
        __fvmw_sk+=("$__fvm_s") __fvmw_bn+=("$RESULT")
    done
    if (( ${#__fvmw_sk[@]} )); then
        fv.fm.jobRun || return 1
        tjob.work fv.fm._cpNw || return 1
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        if [[ -z ${__fvmw_y[__fvm_k]-} ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        if [ "${__fvmw_y[__fvm_k]}" = "$__fvm_w" ] && ! fv.fm._cpHere; then fv.fm._delWhy away; __fvmw_y[__fvm_k]=$REPLY; fi
        fv.fm._cpErr "$__fvm_k" "${__fvmw_y[__fvm_k]}"
    done
    __fvmc_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._cpNw — fv.fm._cpNames' work (tjob.work's contract), 256 names a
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
            if [ "${TJOB_STATUS[__fvmw_bn[__fvmw_j]]-}" = 0 ]; then { mapfile -t -d '' __fvmw_e < "${__fvmw_sk[__fvmw_j]}"; } 2>/dev/null || :; fi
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
# is the held folder (tjob.add -c), its operands as they are (-k); without an
# fd as it is. REPLY = its number. rc 1, REPLY '': refused, nothing will run
fv.fm._cpAdd() {
    local RESULT=''
    if [[ -n $__fvmc_fd ]]; then tjob.add -w "$1" -c "$__fvmc_t" "$__fvmc_fd" -k -- "${@:2}" || :
    else tjob.add -w "$1" -- "${@:2}" || :; fi
    REPLY=$RESULT
    [[ -n $REPLY ]]
}

# fv.fm._cpMode MODE ARR — chmod MODE of the paths of the array ARR (by name)
fv.fm._cpMode() {
    local -n __fvm_ma=$2
    local __fvm_j RESULT=''
    if (( ! ${#__fvm_ma[@]} )); then return 0; fi
    tjob.split "$2"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        if ! tjob.tool /dev/null chmod -- "$1" "${__fvm_ma[@]:TJOB_SPLIT[__fvm_j]:TJOB_SPLIT[__fvm_j + 1] - TJOB_SPLIT[__fvm_j]}" && [[ -n ${__fvmu_mv-} ]]; then __fvmu_x='the rights of a folder could not be set'; fi
    done
}

# fv.fm._cpSay PATH… — REPLY = the tool's message (its last `: ` part) that
# names the first PATH any does (fv.fm._eidx), __fvm_i (the caller's) the
# line's number in TJOB_LINES. rc 1, '': none
fv.fm._cpSay() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p
    fv.fm._eidx
    REPLY=''
    for __fvm_p; do
        __fvm_p=${__FV_FM_EX[k${__fvm_p//[[:cntrl:]]/?}]-}
        if [[ -n $__fvm_p ]]; then __fvm_i=$__fvm_p REPLY=${TJOB_LINES[__fvm_p]##*': '}; return 0; fi
    done
    return 1
}

# fv.fm._cpTxt K TEXT — REPLY = the copy's TEXT as a move says it (_mv 1; K the
# item, '' none): an item that is copied, not renamed, keeps its source. Out of a plugin: the TEXT
fv.fm._cpTxt() {
    REPLY=$2
    if (( ! ${__fvmc_mv:-0} )) || [[ -n ${__fvmc_un-} ]]; then return 0; fi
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
    local __fvm_k __fvm_j __fvm_y __fvm_w __fvm_rs='' __fvm_cx=0 __fvm_mv='' __fvm_n __fvmc_pf='' __fvmc_fin=0 __fvm_sr=0 __fvm_tx RESULT=''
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
    if (( __fvmc_mv )) && [[ -z ${__fvmc_un-} ]]; then if (( ${#__fvmc_ok[@]} <= 64 )); then __fvm_sr=''; fi; fv.fm._delRx __fvm_sr || :; fi
    fv.fm.jobNew "${__fvmc_w^}" || return 2
    if ! fv.fm.jobStage "$__fvmc_t"; then
        for __fvm_k in "${__fvmc_ok[@]}"; do fv.fm._cpErr "$__fvm_k" 'not copied: the target folder cannot be written'; done
        fv.fm.jobEnd || :
        return 1
    fi
    __fvmc_s=$REPLY __fvmc_q=$REPLY
    if [[ -n $__fvmc_fd ]]; then __fvmc_q=./${__fvmc_s##*/}; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do __fvmc_src+=("${__fvmc_it[__fvm_k]}"); done
    tjob.scan -d "$__fvm_sr" __fvmc_src || __fvm_cx=1
    if (( ! __fvm_cx )); then
        for __fvm_j in "${!__fvmc_ok[@]}"; do __fvm_je[__fvmc_ok[__fvm_j]]=${TJOB_ENTRIES[__fvm_j]:-1} __fvmc_jx[__fvmc_ok[__fvm_j]]=${TJOB_MOUNTS[__fvm_j]-}; done
        fv.fm._cpChk
        { { (( ! __fvmc_mv )) || fv.fm._mvRoute; } && fv.fm._cpNames && fv.fm._cfAll && { (( ! __fvmc_mv )) || [[ -n ${__fvmc_un-} ]] || fv.fm._mvBase; }; } || __fvm_cx=1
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
    tjob.get ents
    __fvm_n=${RESULT:-0}
    if tjob.sink; then
        __fvm_rs=$RESULT __fvm_y=$(( __fvm_n / 8 + 8 ))
        if (( __fvm_y > 1024 )); then __fvm_y=1024; fi
        printf -v __fvm_w '%*s' 4096 ''
        { for (( __fvm_j = 0; __fvm_j < __fvm_y; __fvm_j++ )); do printf '%s' "$__fvm_w" || break; done; } > "$__fvm_rs" 2>/dev/null || :
    fi
    if ! [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || (( __fvm_n <= __FV_FM_CVM )); then __fvm_cp+=(-v); fi
    __fvmc_src=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} != [rs] ]]; then __fvm_ci+=("$__fvm_k") __fvmc_src+=("${__fvmc_it[__fvm_k]}"); fi
    done
    tjob.split __fvmc_src
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        __fvm_a=() __fvm_w=0
        for (( __fvm_y = TJOB_SPLIT[__fvm_j]; __fvm_y < TJOB_SPLIT[__fvm_j + 1]; __fvm_y++ )); do
            __fvm_k=${__fvm_ci[__fvm_y]}
            __fvm_a+=("${__fvmc_it[__fvm_k]}") __fvm_w=$(( __fvm_w + __fvm_je[__fvm_k] ))
        done
        fv.fm._nm "${__fvm_a[0]##*/}" 44
        __fvm_tx=$REPLY
        if (( ${#__fvm_a[@]} > 1 )); then __fvm_tx+=" and $(( ${#__fvm_a[@]} - 1 )) more"; fi
        # (S/. where no fd holds T: a cp of one folder would make an `S/` that is not there)
        if [[ -n $__fvmc_n ]]; then __fvm_a+=("$__fvmc_q/$__fvmc_n"); elif [[ -n $__fvmc_fd ]]; then __fvm_a+=("$__fvmc_q/"); else __fvm_a+=("$__fvmc_q/."); fi
        # (what is noted of the batch, by its number; the items of one that was refused have none in _b: not copied)
        fv.fm._cpAdd "$__fvm_w" "${__fvm_cp[@]}" -- "${__fvm_a[@]}" || continue
        __fvm_n=$REPLY __FV_FM_BTX[REPLY]=$__fvm_tx
        for (( __fvm_y = TJOB_SPLIT[__fvm_j]; __fvm_y < TJOB_SPLIT[__fvm_j + 1]; __fvm_y++ )); do __fvmc_b[__fvm_ci[__fvm_y]]=$__fvm_n; done
        if [ "${__fvm_cp[${#__fvm_cp[@]} - 1]}" = -v ]; then tjob.live "$__fvm_n" || :; fi
    done
    __fvm_w=0
    fv.fm.jobRun || __fvm_w=$?
    if (( __fvm_w == 1 )); then __fvm_cx=1; fi
    if ! fv.fm._cpHere; then __fvm_mv='not copied: the target folder moved during the copy'; fi
    if (( ! __fvm_cx )) && [[ -z $__fvm_mv ]]; then
        # (a batch of status 0 that said something too: BSD's `X is a socket (not copied).`)
        for __fvm_j in ${TJOB_LINES_BATCH[@]+"${TJOB_LINES_BATCH[@]}"}; do __fvm_ml[k$__fvm_j]=1; done
        tjob.get lost
        for __fvm_k in ${__fvm_ci[@]+"${__fvm_ci[@]}"}; do
            if [[ -z ${__fvmc_b[__fvm_k]-} ]] || ! [ "${TJOB_STATUS[__fvmc_b[__fvm_k]]-}" = 0 ] || [[ -n ${__fvm_ml[k${__fvmc_b[__fvm_k]}]-} ]] || (( RESULT )); then __fvmc_v+=("$__fvm_k"); fi
        done
        # (S replaced by another's: tjob.folder refuses it, so nothing is compared, removed or made there)
        if (( ${#__fvmc_v[@]} )); then
            if [[ -n $__fvm_rs && -f $__fvm_rs ]]; then { : > "$__fvm_rs"; } 2>/dev/null || :; fi
            { fv.fm._cpVerify && fv.fm._cpFix; } || __fvm_cx=1
        fi
        # (the finish of a merge needs that room too)
        if [[ -n $__fvm_rs && -f $__fvm_rs && ! -L $__fvm_rs ]]; then { : > "$__fvm_rs"; } 2>/dev/null || :; fi
        if (( ! __fvm_cx )); then fv.fm._cpFinish || __fvm_cx=1; fi
        if (( __fvmc_mv )) && [[ -z ${__fvmc_un-} ]]; then fv.fm._mvDel "$__fvm_cx" || __fvm_cx=1; fi
        if ! fv.fm._cpHere; then
            __fvm_mv='not copied: the target folder moved during the copy'
            if (( __fvmc_fin )); then __fvm_mv='perhaps not copied: the target folder moved in the last step; check it'; fi
        fi
    fi
    # (T moved: where it is now, if its fd tells — S is removed there)
    if [[ -n $__fvm_mv ]]; then
        if fv.fm._cpFind; then
            tjob.moved "$REPLY" || :
            fv.fm._nm "$REPLY" 100
            __FV_FM_CPN+=("The target folder moved during the $__fvmc_w. It is now $REPLY")
        else __FV_FM_CPN+=("The target folder moved during the $__fvmc_w"); fi
    fi
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [ "${__fvmc_pl[__fvm_k]-}" = 1 ]; then
            if [[ -z ${__fvmc_xn[__fvm_k]-}${__fvmc_xu[__fvm_k]-} ]]; then
                if [[ -n ${__fvmc_un-} ]]; then __fvm_w=${__fvmc_uw[k${__fvmc_it[__fvm_k]}]-}; else __fvm_w=${__fvmc_kp[__fvm_k]-}; fi
                if [[ -n $__fvm_w ]]; then
                    fv.fm._cpErr "$__fvm_k" "$__fvm_w"
                    # (placed as it is: nothing for a Retry)
                    if [[ -n ${__fvmc_un-} ]]; then __fvmc_rf[k${__fvmc_it[__fvm_k]}]=$__fvm_w; fi
                elif [[ -z ${__fvmc_sk[__fvm_k]-} ]]; then fv.fm._cpUnmark "$__fvm_k"; fi
                continue
            fi
            __fvm_y=${__fvmc_xn[__fvm_k]:-0} __fvm_w=''
            if (( __fvm_y )); then
                __fvm_w="copied without $__fvm_y entries: ${__fvmc_xt[__fvm_k]}"
                if (( __fvm_y == 1 )); then __fvm_w=${__fvm_w/entries/entry}; elif (( __fvm_y > 5 )); then __fvm_w+=", $__FV_FM_ELL"; fi
            fi
            if [[ -n ${__fvmc_xu[__fvm_k]-} ]]; then __fvm_w+="${__fvm_w:+; }copied without what a folder in it holds that cannot be read"; fi
            if [[ -n ${__fvmc_un-} && -n ${__fvmc_uw[k${__fvmc_it[__fvm_k]}]-} ]]; then __fvm_w+="; ${__fvmc_uw[k${__fvmc_it[__fvm_k]}]}"; fi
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
    local __fvm_s RESULT=''
    if ! fv.fm._cpHere && fv.fm._cpFind; then tjob.moved "$REPLY" || :; fi
    # (the end of the job forgets it)
    tjob.get stage
    __fvm_s=${RESULT:-$__fvmc_s}
    if ! fv.fm.jobEnd; then
        fv.fm._nm "$__fvm_s" 100
        __FV_FM_CPN+=("The $__fvmc_w's staging folder could not be removed: $REPLY")
    fi
    return 0
}

# fv.fm._cpHere — rc 0: T's path is still the held folder, and S (while the
# job has one) is in it: where no fd tells folders apart (tjob.heldTells), another one
# put at T's path has none. REPLY and RESULT kept
fv.fm._cpHere() {
    local RESULT=''
    if [[ -n $__fvmc_fd ]] && ! tjob.held "$__fvmc_t" "$__fvmc_fd"; then return 1; fi
    tjob.get stage
    [[ -z $RESULT || -d $__fvmc_s ]]
}

# fv.fm._cpFind — REPLY = where the held T is now, its path no longer it: the
# physical path of its fd (Linux), else (the Windows runtimes keep the path
# it was opened by; no tjob.heldTells: no path) the folder beside it that holds this
# job's S (with its own folder in it, once made), and is the held one where an fd tells.
# rc 1: not found (T moved to another folder), or outside the jail: S stays
fv.fm._cpFind() {
    local -
    local __fvm_f __fvm_s='' __fvm_r='' __fvm_d=${__fvmc_t%/*}/ __fvm_h=/dev/null/none __fvm_m=${__fvmc_s##*/} __fvm_n=0 RESULT=''
    # (without an fd: a path that no folder has, so nothing is the held one)
    if [[ -n $__fvmc_fd ]]; then tjob.heldRef "$__fvmc_fd"; __fvm_h=$RESULT; fi
    if tjob.heldTells; then __fvm_n=1; fi
    set +f
    if (( __fvm_n )) && tpath.getPhysicalPath "$__fvm_h" >/dev/null && [[ $RESULT != /dev/* && $RESULT -ef $__fvm_h ]]; then __fvm_r=$RESULT __fvm_d=''; fi
    # (of a job that has ended it is in another folder)
    tjob.get mfd
    if [[ $RESULT == "$__fvmc_s"/* ]]; then __fvm_m+=/${RESULT##*/}; fi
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
    # (F6 out of a plugin: the entry goes from there, if it came into place by renames alone and nothing of it is left behind)
    if [[ -n ${__fvmu_mv-} ]]; then
        if [[ ${__fvmc_rt[$1]-} == s && -z ${__fvmc_kp[$1]-}${__fvmc_sk[$1]-}${__fvmc_uw[k${__fvmc_it[$1]}]-} ]] && ! fv.fm._cfIs "${__fvmc_it[$1]}" 0; then __fvmu_ok[k$__fvm_n]=1
        else
            REPLY='copied; it stays in the archive: kfm cannot tell here whether all of it is in its place'
            __fvmc_rf[k${__fvmc_it[$1]}]=$REPLY
            fv.fm.errAdd "${__fvmc_it[$1]}" "$REPLY"
            return 0
        fi
    fi
    if [[ -z ${__fvmc_pn-} ]]; then return 0; fi
    # (out of a plugin its rows are the names; drawn by fv.fm._unMarks)
    if [[ -z ${__fvmc_un-} ]]; then
        fv.fm._join "${__FV_FM_D[__fvmc_pn]}" "$__fvm_n"
        if ! [ "$REPLY" = "${__fvmc_it[$1]}" ]; then return 0; fi
        fv.fm._lgCut "$__fvm_n"
        __fvm_n=$REPLY
    fi
    local -n __fvm_mk=__FMFV_${__fvmc_pn}_marks
    if [[ -n ${__fvm_mk[$__fvm_n]-} ]]; then __fvm_mk["$__fvm_n"]=''; fi
}

# fv.fm._cpNote — cp batches that failed (S10: a status is never hidden)
# though nothing they copied is missing: into CPN the message about an item
# placed whole, else, for a batch none of whose items is listed, its first
# line or its status. The lines about links made since (_tl) are no problem
# any more: a batch that said nothing else is not told; nor is one whose
# status bash lost (254) and that said nothing
fv.fm._cpNote() {
    local __fvm_b __fvm_k __fvm_j __fvm_i
    local -A __fvm_t=() __fvm_l=() __fvm_r=()
    for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do
        __fvm_b=k${TJOB_LINES_BATCH[__fvm_j]}
        if [[ -n ${__fvmc_tl[k$__fvm_j]+x} ]]; then __fvm_r[$__fvm_b]=1
        elif [[ -z ${__fvm_l[$__fvm_b]+x} ]]; then __fvm_l[$__fvm_b]=${TJOB_LINES[__fvm_j]}; fi
    done
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ -z ${__fvmc_b[__fvm_k]-} ]]; then continue; fi
        __fvm_b=k${__fvmc_b[__fvm_k]}
        if [ "${TJOB_STATUS[${__fvm_b#k}]-}" = 0 ] || { [ "${TJOB_STATUS[${__fvm_b#k}]-}" = 254 ] && [[ -z ${__fvm_l[$__fvm_b]-} ]]; }; then continue; fi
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
        fv.fm._unTx "${__fvm_l[$__fvm_b]-status ${TJOB_STATUS[${__fvm_b#k}]-}}"
        fv.fm._nm "$REPLY" 150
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
    local __fvm_k __fvm_j __fvm_i __fvm_r __fvm_w __fvm_p RESULT=''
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
        ttreecmp.read fmcp_a fmcp_am || __fvm_r=$?
        if (( ! __fvm_r )); then ttreecmp.read fmcp_b fmcp_bm || __fvm_r=$?; fi
        if (( ! __fvm_r )); then ttreecmp.compare -a 0 fmcp_am fmcp_bm fmcp_p || __fvm_r=$?; fi
        if (( __fvm_r == 1 )); then return 1; fi
        for __fvm_j in "${!__fvm_ky[@]}"; do
            __fvm_k=${__fvm_ky[__fvm_j]} __fvm_w=" ${TTREECMP_VERDICT[__fvm_j]-} "
            if (( __fvm_r )); then __fvmc_bad[__fvm_k]='not copied: its copy could not be checked'; continue; fi
            if [[ $__fvm_w == *' copy-unreadable '* || $__fvm_w == *' alias '* || $__fvm_w == *' gone '* ]]; then
                ttreecmp.why "$__fvm_j" || :
                __fvmc_bad[__fvm_k]="not copied: $RESULT" __fvm_sk[__fvm_j]=1
            elif [[ $__fvm_w == *' error '* || $__fvm_w == *' copy-error '* ]]; then __fvm_ag+=("$__fvm_k") __fvm_sk[__fvm_j]=1
            elif [[ $__fvm_w == *' unreadable '* ]]; then __fvmc_xu[__fvm_k]=1; fi
        done
        if (( __fvm_r )); then return 0; fi
        for __fvm_i in "${!TTREECMP_DIFF_ITEM[@]}"; do
            __fvm_j=${TTREECMP_DIFF_ITEM[__fvm_i]} __fvm_p=${TTREECMP_DIFF_PATH[__fvm_i]}
            __fvm_k=${__fvm_ky[__fvm_j]}
            if [[ -n ${__fvm_sk[__fvm_j]-} ]]; then continue; fi
            if [[ -z $__fvm_p ]]; then __fvmc_bad[__fvm_k]='not copied whole'; continue; fi
            case ${TTREECMP_DIFF_KIND[__fvm_i]} in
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
    local __fvm_v=0 RESULT=''
    local -a __fvm_rp=() __fvm_ll=() __fvm_lb=() __fvm_un=() __fvm_a=() __fvm_m=() __fvm_g=() __fvm_ps=() __fvm_pd=() __fvm_t=() __fvm_o=() __fvm_sk=() __fvm_bn=() __fvm_ix=()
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
    if (( ${#__fvm_g[@]} )) && ttreecmp.findPrints; then
        tjob.split __fvm_g
        __fvm_ix=("${TJOB_SPLIT[@]}")
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_ix[@]}; __fvm_j++ )); do
            tjob.sink || break
            __fvm_f=$RESULT
            tjob.add -i -w 0 -o "$__fvm_f" -- find -P "${__fvm_g[@]:__fvm_ix[__fvm_j]:__fvm_ix[__fvm_j + 1] - __fvm_ix[__fvm_j]}" -maxdepth 0 -printf '%l\0' || break
            __fvm_sk+=("$__fvm_f") __fvm_bn+=("$RESULT")
        done
        fv.fm.jobRun || return 1
        for __fvm_j in "${!__fvm_sk[@]}"; do
            __fvm_a=()
            { mapfile -t -d '' __fvm_a < "${__fvm_sk[__fvm_j]}"; } 2>/dev/null || :
            if ! [ "${TJOB_STATUS[__fvm_bn[__fvm_j]]-}" = 0 ] || (( ${#__fvm_a[@]} != __fvm_ix[__fvm_j + 1] - __fvm_ix[__fvm_j] )); then continue; fi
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
                if fv.fm._cpAdd 0 ln -s -n -- "${__fvm_t[__fvm_y]}" "$__fvmc_q/$__fvm_p"; then __fvm_lb[__fvm_y]=$REPLY __fvm_ll[__fvm_y]=$REPLY; fi
            fi
        done
        fv.fm.jobRun || return 1
        for __fvm_y in ${__fvm_lb[@]+"${!__fvm_lb[@]}"}; do
            if [ "${TJOB_STATUS[${__fvm_lb[__fvm_y]}]-}" = 254 ]; then __fvm_c=1; fi
            if [[ -L $__fvmc_s/${__fvm_rp[__fvm_y]} ]]; then __fvm_a+=("$__fvmc_q/${__fvm_rp[__fvm_y]}"); fi
        done
        if (( __fvm_c && __fvm_v < 2 )); then
            __fvm_v=$(( __fvm_v + 1 ))
            fv.fm._cpRm || return 1
            continue
        fi
        for __fvm_y in "${__fvm_ix[@]}"; do
            __fvm_p=${__fvm_rp[__fvm_y]}
            if [[ -z ${__fvm_lb[__fvm_y]-} || ! -L $__fvmc_s/$__fvm_p ]] || ! [ "${TJOB_STATUS[${__fvm_lb[__fvm_y]}]-}" = 0 ]; then __fvm_o+=("$__fvm_y")
            elif fv.fm._cpSay "$__fvmc_q/$__fvm_p" "$__fvmc_s/$__fvm_p"; then __fvmc_tl[k$__fvm_i]=1; fi
        done
        if (( ${#__fvm_o[@]} == ${#__fvm_ix[@]} )); then break; fi
        __fvm_ix=(${__fvm_o[@]+"${__fvm_o[@]}"})
    done
    # (why one is not made: what its last ln said; cp's words only where no ln was run)
    if (( ${#__fvm_ix[@]} )); then
        for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do __fvm_ms[k${TJOB_LINES_BATCH[__fvm_j]}]=${TJOB_LINES[__fvm_j]##*': '}; done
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
        if [[ -d $__fvmc_s/$__fvm_p && ! -L $__fvmc_s/$__fvm_p ]]; then fv.fm._cpAdd 0 touch -c -r "${__fvm_ps[__fvm_j]}" -- "$__fvmc_q/$__fvm_p" || :; fi
    done
    fv.fm.jobRun || return 1
    fv.fm._cpMode u-w __fvm_un
}

# fv.fm._cpRm — in fv.fm._cpFix: the staged paths of its __fvm_a removed. rc 1
# cancelled
fv.fm._cpRm() {
    local __fvm_j RESULT=''
    if (( ! ${#__fvm_a[@]} )); then return 0; fi
    tjob.split __fvm_a
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        # (one refused: what it would have removed is still there, and the caller looks)
        fv.fm._cpAdd 0 rm -rf -- "${__fvm_a[@]:TJOB_SPLIT[__fvm_j]:TJOB_SPLIT[__fvm_j + 1] - TJOB_SPLIT[__fvm_j]}" || :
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
# why. From here (_fin 1) a cancel leaves S to fv.fm.jobEnd (tjob.keep). Between the
# look at T/NAME and the rename mv's -n is what keeps an entry made in T
# (BSD's mv takes a link to nothing for none: a known limit). rc 1 cancelled
fv.fm._cpFinish() {
    local __fvm_k __fvm_j __fvm_p __fvm_r=0 __fvm_t=0 __fvm_w=0 __fvmw_i=0 __fvmw_g=0 __fvmw_ph=0 __fvmw_nc=0
    local -a __fvm_a=() __fvm_rw=() __fvm_m=() __fvm_ms=() __fvm_mm=() __fvm_dn=() __fvm_cu=() __fvm_md=() __fvmw_dl=()
    local -a __fvmw_pe=() __fvmw_nx=() __fvmw_go=() __fvmw_gl=() __fvmw_bf=() __fvmw_bd=() __fvmw_rp=() __fvmw_rd=() __fvmw_bb=()
    local -A __fvmw_gr=() __fvmw_ch=() __fvmw_rl=()
    if ! tjob.isStage "$__fvmc_s"; then return 0; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_w=1; fi
    tjob.keep 1
    __fvmc_fin=1
    fv.fm._jbsay "Placing$__FV_FM_DOTS"
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do if [[ ${__fvmc_rt[__fvm_k]-} == r ]]; then fv.fm._mvRen "$__fvm_k" || return 1; fi; done
    fv.fm._cfWalk f || return 1
    fv.fm._cpMode u+w __fvm_m
    __fvmw_pe=(${__fvmc_yp[@]+"${!__fvmc_yp[@]}"})
    while (( ${#__fvmw_pe[@]} )); do
        __fvmw_ph=0 __fvmw_i=0 __fvmw_nc=0 __fvmw_go=() __fvmw_gl=() __fvmw_bf=() __fvmw_bd=() __fvmw_gr=() __fvmw_bb=()
        tjob.work fv.fm._cfB || __fvm_r=1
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
        tjob.work fv.fm._cfR || { __fvm_r=1; while fv.fm._cfR; do :; done; }
        if (( ${#__fvmw_rp[@]} )); then fv.fm._cfStat __fvmw_rp __fvmw_rd || { __fvm_r=1; fv.fm._cfStat __fvmw_rp __fvmw_rd || :; }; fi
        __fvmw_i=0 __fvmw_nx=() __fvmw_rl=()
        tjob.work fv.fm._cfV || { __fvm_r=1; while fv.fm._cfV; do :; done; }
        __fvmw_pe=(${__fvmw_nx[@]+"${__fvmw_nx[@]}"}) __fvm_t=$(( __fvm_t + 1 ))
        # (Windows renames no folder while a program has a file in it open: a scanner looks at each new one
        # for a moment; what is not placed yet is tried again, 4 times, half a second apart. Elsewhere again
        # only when the file to be replaced is gone)
        if (( __fvm_r || __fvm_t > 4 || ! (__fvm_w || __fvmw_nc) )); then break; fi
        if (( __fvm_w && ${#__fvmw_pe[@]} )); then
            fv.fm._cpAdd 0 sleep 0.5 || :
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
    local __fvm_an __fvm_e __fvm_x __fvmc_pn __fvmc_to='' __fvmc_as='' __fvm_v=move RESULT=''
    local -a __fvm_tg=() fmcp_it=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    if [ "$1" = ren ] && [[ -n ${__FV_FM_PL[__fvm_an]-} ]]; then fv.fm._plRename "$__fvm_an"; return 0; fi
    __fvmc_pn=$__fvm_an
    if [ "$1" = copy ]; then __fvm_v=copy; fv.fm._targets "$__fvm_an" __fvm_tg all || return 0
    else
        # (in a plugin's panel no entry is one that kfm keeps)
        if [ "$1" = mv ]; then fv.fm._targets "$__fvm_an" __fvm_tg ${__FV_FM_PL[__fvm_an]:+all} || :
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
        # (one target a plugin stands on: one box, no question, no hold)
        if (( ${#__fvm_tg[@]} == 1 )) && fv.fm._srcStop "$__fvm_an" "${__fvm_tg[@]}" "$__fvm_v"; then return 0; fi
        if [[ -z ${__FV_FM_PL[__fvm_an]-} ]] && tjob.hold "${__FV_FM_D[__fvm_an]}"; then __fvmc_sh[k${__FV_FM_D[__fvm_an]}]=$RESULT; fi
    fi
    if [[ -n ${__FV_FM_PL[__fvm_an]-} ]]; then
        # (a plugin's entries are names, not paths)
        local -n __fvm_yn=__FMFV_${__fvm_an}_name
        for __fvm_e in "${__fvm_tg[@]}"; do fmcp_it+=("${__fvm_yn[__fvm_e]}"); done
    else
        fv.fm._lgNames "$__fvm_an" __fvm_tg
        for __fvm_e in ${__fvm_tg[@]+"${__fvm_tg[@]}"}; do if fv.fm._lgPath "$__fvm_an" "$__fvm_e"; then fmcp_it+=("$REPLY"); fi; done
    fi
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
        local __fvm_lb="${__fvm_v^} $REPLY to:" __fvm_o=$(( 1 - __fvm_an )) __fvm_nt='' __fvm_pi=''
        local __fvm_to=${__FV_FM_D[__fvm_o]-}
        # (into a plugin: the panel's title stands for its place when kfm can do that, else no target and why. After the
        # label: fv.fm._can answers in REPLY)
        if [[ -n ${__FV_FM_PL[__fvm_o]-} ]]; then
            if fv.fm._can "$__fvm_o" "${__fvm_v}in"; then __fvm_pi=1 REPLY='copy it to a folder first'; fi
            if [[ -n $__fvm_pi && -z ${__FV_FM_PL[__fvm_an]-} ]]; then __fvm_to=${__FV_FM_PT[__fvm_o]}
            else __fvm_pi='' __fvm_to='' __fvm_nt=${REPLY:+"Not into ${__FV_FM_PL[__fvm_o]}: $REPLY"}; fi
        fi
        fv.fm._cpDlg "$__fvm_lb" "$__fvm_to" "${__fvm_v^}" "$__fvm_nt" || return 0
        __fvm_x=$REPLY
        if [[ -n $__fvm_pi ]] && [ "$__fvm_x" = "$__fvm_to" ]; then
            if [ "$1" = mv ]; then fv.fm._plMove "$__fvm_o" "$__fvm_an"; else fv.fm._plPut "$__fvm_o" "$__fvm_an"; fi
            return 0
        fi
        if ! fv.fm._cpTo "$__fvm_an" "$__fvm_x" "${#fmcp_it[@]}"; then
            fv.fm._msg "Cannot $__fvm_v to %s: %s" "$__fvm_x" "$REPLY"
            return 0
        fi
    fi
    fv.fm._did "$__fvm_an"
    # (F5 / F6 into the folder the other panel shows: done there too)
    __fvm_x=$(( 1 - __fvm_an ))
    if ! [ "$1" = ren ] && [[ $__fvmc_to -ef ${__FV_FM_D[__fvm_x]-} ]]; then fv.fm._did "$__fvm_x"; fi
    if [[ -n ${__FV_FM_PL[__fvm_an]-} ]]; then fv.fm._unOut "$__fvm_an" fmcp_it "$__fvmc_to" "$__fvmc_as" "${__fvm_v#copy}"; return 0; fi
    if [ "$1" = copy ]; then fv.fm.copyItems fmcp_it "$__fvmc_to" "$__fvmc_as" || :; return 0; fi
    fv.fm.moveItems fmcp_it "$__fvmc_to" "$__fvmc_as" || :
    # (renamed: the focus on the new name)
    if [[ -n $__fvmc_as && $__fvmc_to -ef ${__FV_FM_D[__fvm_an]} ]]; then
        # (rc 1, the old name is not listed any more: only then)
        local __fvm_r=0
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
# list). A plugin's place (`NAME:...`, the text as it came) is never a file
# name: `./NAME:...` is one. rc 1, REPLY why not
fv.fm._cpTo() {
    local __fvm_p=$2 __fvm_d __fvm_c __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_a=0
    __fvmc_to='' __fvmc_as=''
    if fv.fm._plName "$2"; then REPLY="a plugin's place is not typed here: show it in the other panel; ./ before it makes it a file name"; return 1; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_p=${__fvm_p//\\//}
        if [[ $__fvm_p == ["$__fvm_l"]: || $__fvm_p == ["$__fvm_l"]:/* ]]; then __fvm_a=1
        elif [[ $__fvm_p == ["$__fvm_l"]:* ]]; then REPLY="a drive's path needs a / after its colon"; return 1; fi
    fi
    if (( ! __fvm_a )) && ! [[ $__fvm_p == /* ]]; then fv.fm._base "$1"; fv.fm._join "$REPLY" "$__fvm_p"; __fvm_p=$REPLY; fi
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

# fv.fm._cpDlg LABEL DIR [TITLE [NOTE [CHECK]]] — F5's box (TITLE Copy; F6's; Shift+F6's
# Rename and Alt+F5's Pack: no history) (64 wide at most, 9 high; fv.fm._msg's
# frame): LABEL over an input line that holds DIR, all selected, with a
# history (list HLC: Down on the line; OK records it), [OK] (the default) and
# [Cancel]. rc 0, REPLY = the text; 1: Cancel, Esc, Ctrl+C, nothing in the
# line, no box. The line shows no control character and has an end: left as
# it came it is DIR itself (then without a history: it would keep the path
# shown, not the real one). NOTE: a row under the line, cut with `…` to less
# than the row (a full one would be wrapped, and the rest not seen). CHECK: a row more, the
# text of a check box, on when the caller's __fvmc_own is 1, which is its state on OK. A plain
# name, not a reserved one: as fvfmhist
fv.fm._cpDlg() {
    local __fvm_w __fvm_x __fvm_y __fvm_d=fvfmcopy __fvm_i __fvm_s __fvm_r __fvm_t='' __fvm_c='' __fvm_b=5 __fvm_sw __fvm_sh
    fv.fm._scr
    if [[ -n ${5-} ]]; then __fvm_b=6; fi
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw )) __fvm_y=$(( (__fvm_sh - 4 - __fvm_b) / 2 ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    REPLY=''
    TDialog.new "$__fvm_d" "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 4 + __fvm_b ))" "${3:-Copy}" || return 1
    [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]] || return 1
    fv.views._newReserved "$__fvm_d" label TStaticText 3 2 "$(( __fvm_w - 2 ))" 3 "$1" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" input TInputLine 3 3 "$(( __fvm_w - 6 ))" 4 1024 || :
    __fvm_i=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_i" || :
    fv.dialogs.setText "$__fvm_i" "$2" || :
    fv.dialogs.getText "$__fvm_i" || :
    __fvm_s=$RESULT
    if [ "$__fvm_s" = "$2" ] && ! [ "${3-}" = Rename ] && ! [ "${3-}" = Pack ]; then
        fv.views._newReserved "$__fvm_d" hist THistory "$(( __fvm_w - 6 ))" 3 "$(( __fvm_w - 3 ))" 4 "$__fvm_i" "$__FV_FM_HLC" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    fi
    if [[ -n ${4-} ]]; then
        fv.fm._nm "$4" "$(( __fvm_w - 6 ))"
        fv.views._newReserved "$__fvm_d" note TStaticText 3 4 "$(( __fvm_w - 2 ))" 5 "$REPLY" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
        REPLY=''
    fi
    if [[ -n ${5-} ]]; then
        fv.views._newReserved "$__fvm_d" check TCheckBoxes 2 5 "$(( __fvm_w - 2 ))" 6 "$5" || :
        __fvm_c=$RESULT
        printf -v "${__fvm_c}_data[Value]" '%s' "$__fvmc_own"
        fv.views.insert "$__fvm_d" "$__fvm_c" || :
    fi
    __fvm_x=$(( (__fvm_w - 22) / 2 ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" "$__fvm_b" "$(( __fvm_x + 10 ))" "$(( __fvm_b + 2 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton "$(( __fvm_x + 12 ))" "$__fvm_b" "$(( __fvm_x + 22 ))" "$(( __fvm_b + 2 ))" Cancel cmCancel "$FV_BF_NORMAL" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_r=${RESULT-}
    if [ "$__fvm_r" = cmOK ] && fv.dialogs.getText "$__fvm_i"; then __fvm_t=$RESULT; fi
    if [[ -n $__fvm_c && -n ${__FV_VW_LIVE[$__fvm_c]-} ]]; then
        local -n __fvm_cd=${__fvm_c}_data
        __fvmc_own=$(( ${__fvm_cd[Value]:-0} & 1 ))
    fi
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
    fv.fm._lgCmd __fvml_c at "${1%/*}/" "${1##*/}" && tjob.tool /dev/null "${__fvml_c[@]}"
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
    local __fvm_k __fvm_s __fvm_cx=0 RESULT=''
    local -a __fvm_q=()
    fv.fm.jobRun || { if (( $? == 1 )); then __fvm_cx=1; fi; }
    for __fvm_k in "${__fvml_k[@]}"; do
        if [[ -z ${__fvml_b[__fvm_k]-} ]]; then continue; fi
        __fvm_s=${TJOB_STATUS[${__fvml_b[__fvm_k]}]-}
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
        __fvml_b[__fvm_k]=''
        # (no command, or a refused one: nothing of the source is deleted)
        if ! fv.fm._lgCmd __fvml_c src "${__fvm_s%/*}/" "${__fvm_s##*/}" "$__fvmc_t" "${__fvmc_nm[__fvm_k]}" "$__fvmc_s" "l$__fvm_k" || ! tjob.add "${__fvml_c[@]}"; then
            fv.fm.errAdd "$__fvm_s" 'copied;'' source kept'
            continue
        fi
        __fvml_b[__fvm_k]=$RESULT
        fv.fm._nm "${__fvm_s##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
    done
    fv.fm.jobRun || { if (( $? == 1 )); then __fvm_cx=1; fi; }
    for __fvm_k in "${__fvm_q[@]}"; do
        if [[ -z ${__fvml_b[__fvm_k]} ]]; then continue; fi
        __fvm_s=${TJOB_STATUS[${__fvml_b[__fvm_k]}]-}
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
    local __fvm_k __fvm_p __fvm_r=0 RESULT=''
    local -a __fvml_b=() __fvml_p=() __fvml_ok=() __fvml_c=()
    fv.fm.jobNew Delete || return 0
    for __fvm_k in "${__fvml_k[@]}"; do
        __fvm_p=${__fvmd_it[__fvm_k]} __fvml_p[__fvm_k]=${__fvmd_it[__fvm_k]}
        if [[ -n $__fvmd_ref ]] && ! tjob.heldPath "${__fvm_p%/*}/" "$__fvmd_ref"; then
            fv.fm._delWhy moved
            __fvmd_rf[k$__fvm_p]=$REPLY
            fv.fm.errAdd "$__fvm_p" "$REPLY"
            continue
        fi
        if ! fv.fm._lgCmd __fvml_c del "${__fvmd_kd[__fvm_k]:-f}" "${__fvm_p%/*}/" "${__fvm_p##*/}" || ! tjob.add "${__fvml_c[@]}"; then fv.fm.errAdd "$__fvm_p" "$__FV_FM_LONGNM"; continue; fi
        __fvml_b[__fvm_k]=$RESULT
        fv.fm._nm "${__fvm_p##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
    done
    fv.fm._lgRun deleted || __fvm_r=1
    fv.fm.jobEnd || :
    return "$__fvm_r"
}

# fv.fm._lgCp — fv.fm._cpItems' items __fvml_k, into T. rc 0; 1 no staging folder; 3 cancelled
fv.fm._lgCp() {
    local __fvm_k __fvm_p __fvm_n __fvm_w __fvm_d __fvm_r=0 __fvm_j='' __fvm_o=cp __fvm_v=copied RESULT=''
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
            if [[ -n ${__fvmc_sh[k$REPLY]-} ]] && ! tjob.held "$REPLY" "${__fvmc_sh[k$REPLY]}"; then __fvm_w=moved; fi
        fi
        if [[ -n $__fvm_w ]]; then fv.fm._delWhy "$__fvm_w"
        elif [[ -n $__fvmc_n && ( $__fvm_n == *[\"\*:\<\>\?\|\\[:cntrl:]]* || $__fvm_n == *[.\ ] ) ]]; then __fvm_w=name REPLY='refused: Windows allows no such name'
        elif ! fv.fm._lgCmd __fvml_c "$__fvm_o" "$__fvm_d" "${__fvm_p##*/}" "$__fvmc_t" "$__fvm_n" "$__fvmc_s" "l$__fvm_k" || ! tjob.add "${__fvml_c[@]}"; then __fvm_w=tool REPLY=$__FV_FM_LONGNM; fi
        if [[ -n $__fvm_w ]]; then
            __fvmc_rf[k$__fvm_p]=$REPLY
            fv.fm.errAdd "$__fvm_p" "$REPLY"
            continue
        fi
        __fvml_b[__fvm_k]=$RESULT
        fv.fm._nm "${__fvm_p##*/}" 44
        __FV_FM_BTX[__fvml_b[__fvm_k]]=$REPLY
    done
    fv.fm._lgRun "$__fvm_v" || __fvm_r=3
    for __fvm_k in ${__fvml_ok[@]+"${!__fvml_ok[@]}"}; do fv.fm._cpUnmark "$__fvm_k"; done
    fv.fm._cpEnd
    __fvmc_s=''
    return "$__fvm_r"
}

# fv.fm._vwDir — REPLY = a new folder of kfm's own for what F3 shows, which nobody else may
# read (the caller removes it); rc 1: none can be made
fv.fm._vwDir() {
    local __fvm_t=${TMPDIR-} RESULT=''
    if ! [[ $__fvm_t == /* && -d $__fvm_t ]]; then __fvm_t=/tmp; fi
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    REPLY=${__fvm_t%/}/.kfm-vw-$BASHPID-$__FV_FM_NK
    # (mkdir -m fails on Git-bash's mounts without ACLs)
    ( umask 077; tjob.tool /dev/null mkdir -- "$REPLY" )
}

# fv.fm._plView N NAME KIND — F3 on the row NAME of panel N, a plugin's: REPLY = the path of the
# plugin's copy of the file in a new folder (fv.fm._vwDir; the caller removes it). rc 1: none, a box says why; no
# box after an Esc. A link is not followed: the box says where it leads, when the plugin knows
fv.fm._plView() {
    local __fvm_d='' __fvm_s=0 __fvm_w='' RESULT=''
    local -a fmvw_nm=() fmvw_why=()
    fmvw_nm=("$2")
    if [ "$3" = l ]; then
        fv.fm._plCall "${__FV_FM_PO[$1]}" Enter "${__FV_FM_PD[$1]-}" "$2" view || __fvm_s=$?
        if (( __fvm_s == 1 )); then __fvm_w=$RESULT; fi
        __fvm_w=${__fvm_w:-it is a link}
    elif ! fv.fm._vwDir; then __fvm_w='no temporary folder can be made'
    else
        __fvm_d=$REPLY
        fv.fm._plCall "${__FV_FM_PO[$1]}" Get "${__FV_FM_PD[$1]-}" fmvw_nm "$__fvm_d" fmvw_why || __fvm_s=$?
        if (( __fvm_s == 1 )); then __fvm_w=${RESULT:-no reason given}
        elif (( ! __fvm_s )); then
            __fvm_w=${fmvw_why[0]-}
            if [[ -z $__fvm_w ]]; then
                REPLY=$__fvm_d/$2
                if [[ -f $REPLY && ! -L $REPLY ]]; then return 0; fi
                __fvm_w='the plugin gave no file'
            fi
        fi
        tjob.tool /dev/null rm -rf -- "$__fvm_d" || :
    fi
    if [[ -n $__fvm_w ]] && (( __fvm_s != 2 )); then
        fv.fm._nm "$2" 300
        __fvm_d=${__fvm_w:0:1000}
        fv.fm._msg 'Cannot view %s: %s' "$REPLY" "${__fvm_d//[[:cntrl:]]/?}"
    fi
    return 1
}

# fv.fm._lgView DIR NAME — a copy of the file for F3: REPLY = its path, `long-name` and
# the file's extension in a new folder of kfm's own (the caller removes that). rc 1: none, a box says why
fv.fm._lgView() {
    local __fvm_t __fvm_x=${2##*.} __fvm_s='' __fvm_b RESULT=''
    local -a __fvml_c=()
    if [[ $2 != *.* || -z $__fvm_x || $__fvm_x == *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789]* ]] || (( ${#__fvm_x} > 10 )); then __fvm_x=''; else __fvm_x=.$__fvm_x; fi
    if fv.fm._vwDir; then
        __fvm_t=$REPLY
        if fv.fm._lgCmd __fvml_c get "$1" "$2" "$__fvm_t" "long-name$__fvm_x" && fv.fm.jobNew View; then
            fv.fm._jblate 300000
            tjob.add "${__fvml_c[@]}" || :
            __fvm_b=$RESULT
            if [[ -n $__fvm_b ]]; then fv.fm._nm "$2" 44; __FV_FM_BTX[__fvm_b]=$REPLY; fi
            fv.fm.jobRun || { if (( $? == 1 )); then __fvm_s=cancel; fi; }
            if [[ -z $__fvm_s && -n $__fvm_b ]]; then __fvm_s=${TJOB_STATUS[__fvm_b]-}; fi
            fv.fm.jobEnd || :
        fi
        REPLY=$__fvm_t/long-name$__fvm_x
        if [ "$__fvm_s" = 0 ] && [[ -f $REPLY ]]; then return 0; fi
        tjob.tool /dev/null rm -rf -- "$__fvm_t" || :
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
#    entries (ttreecmp.read) and asks T's file system about each T/P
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
    local __fvmw_md=$1 __fvmw_i=0 __fvmw_g=0 __fvmw_gd='' __fvm_k __fvm_j __fvm_n __fvm_r=0 RESULT=''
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
        ttreecmp.read fmcf_i fmcf_m || __fvm_r=$?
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
    tjob.work fv.fm._cfW || return 1
    if [ "$__fvmw_md" = q ]; then __fvmc_ek=(${__fvmw_ei[@]+"${__fvmw_ei[@]}"}) __fvmc_er=(${__fvmw_ep[@]+"${__fvmw_ep[@]}"}); return 0; fi
    __fvmw_i=0
    if (( ${#__fvmw_mk[@]} )); then tjob.work fv.fm._cfGone; fi
}

# fv.fm._cfGone — after the finish's walk, 256 a call: what the question's walk
# met in a merged folder (_ek, _er: replaced or new, below a new folder too) and
# S holds no more (_hs) though cp said nothing of it (_ms): its copy went (a
# virus scanner). Listed, once for a folder. One that is gone from
# the source too was not there to be copied: told only where T's was to be replaced
fv.fm._cfGone() {
    local __fvm_q=0 __fvm_k __fvm_r __fvm_p __fvm_a
    tjob.progress "$__fvmw_i" "${#__fvmc_ek[@]}"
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

# fv.fm._cfW — fv.fm._cfWalk's work (tjob.work's contract), 256 entries or
# 1024 names of a listing a call. The entries come in find's order: a folder
# before what is in it (_in: the folders entered)
fv.fm._cfW() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_k __fvm_r __fvm_p __fvm_d __fvm_s __fvm_w __fvm_a __fvm_n
    tjob.progress "$__fvmw_i" "${#__fvmw_ei[@]}"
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
                # (a move's own source folder: its mode is not touched to move out of it; a plugin gave a copy)
                if [[ -n ${__fvmc_un-} && ${__fvmc_rt[__fvm_k]-} == s ]]; then
                    if ! [[ -w $__fvm_s ]]; then __fvm_m+=("$__fvm_s"); fi
                    # (one that cannot be removed then still holds something: fv.fm._cpUnmark)
                    if [[ -n ${__fvmu_mv-} ]]; then __fvm_md+=("$__fvm_s"); fi
                elif [[ ${__fvmc_rt[__fvm_k]-} == s ]]; then
                    if ! [[ -w $__fvm_s ]]; then fv.fm._delWhy rosrc; fv.fm._cfNo "$__fvm_k" "$__fvm_r" "$REPLY"; continue; fi
                    __fvm_md+=("$__fvm_s")
                elif ! [[ -w $__fvm_s ]]; then __fvm_m+=("$__fvm_s"); fi
                __fvmw_in[k$__fvm_p]=1
                continue ;;
            conflicto) __fvm_a=f ;;
            conflicts)
                __fvmc_sk[__fvm_k]=1
                if [[ -n ${__fvmc_ug-} ]]; then __fvmc_us=1; fi
                continue ;;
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

# fv.fm._cfPr — JIF probed, once a session, as ttreecmp does its tools: the first
# whose very call writes, of a file of the job's own (4 bytes), that one line
# and status 0 (a find may take -printf, but not all of this format). A find that
# gives whole seconds (FreeBSD's: a write in the same second, the same size, is
# not seen then) comes last, after both stats. rc 1:
# no file made, nothing probed
fv.fm._cfPr() {
    local __fvm_f __fvm_j __fvm_v __fvm_w __fvm_l=0 RESULT=''
    local -a __fvm_o=() __fvm_cc=()
    for __fvm_j in 0 1 2 3; do tjob.sink || return 1; __fvm_o+=("$RESULT"); done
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
    local __fvm_j __fvm_n __fvm_d=0 __fvm_f __fvmw_i RESULT=''
    local -a __fvms_p=() __fvms_x=() __fvms_np=() __fvms_nx=() __fvmw_sk=() __fvmw_sx=() __fvm_cc=()
    __fvms_p=(${__fvms_a[@]+"${__fvms_a[@]}"}) __fvms_x=(${__fvms_a[@]+"${!__fvms_a[@]}"})
    __fvms_o=()
    if [[ -z $__FV_FM_JIF ]]; then fv.fm._cfPr || return 0; fi
    if tjob.isCancelled && (( ${__fvmc_fin:-0} )); then __fvm_d=1; fi
    for __fvm_n in 1 2; do
        if (( ! ${#__fvms_p[@]} )); then break; fi
        tjob.split __fvms_p
        __fvmw_sx=("${TJOB_SPLIT[@]}") __fvmw_sk=() __fvmw_i=0 __fvms_np=() __fvms_nx=()
        for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvmw_sx[@]}; __fvm_j++ )); do
            fv.fm._cfCmd "${__fvms_p[@]:__fvmw_sx[__fvm_j]:__fvmw_sx[__fvm_j + 1] - __fvmw_sx[__fvm_j]}" && tjob.sink || break
            __fvm_f=$RESULT
            __fvmw_sk+=("$__fvm_f")
            # (a batch that was refused leaves its file empty: not known)
            if (( __fvm_d )); then env LC_ALL=C "${__fvm_cc[@]}" </dev/null > "$__fvm_f" 2>/dev/null || :
            else tjob.add -i -w 0 -o "$__fvm_f" -- "${__fvm_cc[@]}" || :; fi
        done
        if (( ! __fvm_d )); then fv.fm.jobRun || return 1; fi
        tjob.work fv.fm._cfSt || return 1
        __fvms_p=(${__fvms_np[@]+"${__fvms_np[@]}"}) __fvms_x=(${__fvms_nx[@]+"${__fvms_nx[@]}"})
    done
}

# fv.fm._cfSt — fv.fm._cfStat's work (tjob.work's contract), a batch a
# call: its lines into OUT, or its paths still there into _np / _nx
fv.fm._cfSt() {
    local __fvm_i __fvm_a
    local -a __fvm_l=()
    tjob.progress "$__fvmw_i" "${#__fvmw_sk[@]}"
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
        tjob.work fv.fm._cfQ || return 1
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
        # (a plugin's file in the target: never replaced, and never asked about)
        if (( __fvm_j >= 0 )) && fv.fm._srcHit "$__fvmc_d$__fvm_p"; then
            __fvm_w=$REPLY
            if [[ $__fvm_w == isopen ]]; then __fvm_w=topen; elif [[ $__fvm_w == leads ]]; then __fvm_w=tleads; fi
            fv.fm._delWhy "$__fvm_w"; __fvmc_an[k$__fvm_p]=!$REPLY; continue
        fi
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
    local __fvm_y=$__fvmc_po __fvm_n=${#__fvmw_q[@]} __fvm_j __fvm_k __fvm_p __fvm_a __fvm_i=0 __fvm_t __fvm_w __fvm_c='' __fvm_all=0 RESULT=''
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
        tjob.get sm
        if [ "$RESULT" = 1 ]; then
            tjob.get ents
            __fvm_a=${RESULT:-0}
            tjob.get dirs
            __fvm_a=$(( __fvm_a - ${RESULT:-0} ))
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

# fv.fm._cfB — the batches over the plan's numbers __fvmw_pe (tjob.work's
# contract: they run after it): grouped by kind and folder of T, 256 a call,
# then a batch a call: `mv -n|-f -- ../…S/P… ./`, in that folder of T
# (BTF) — without an fd that holds T, where nothing but new items comes, in
# paths. _bb the batch of a plan's number to be replaced (of any, of an item that is renamed: stage 20's
# batches, fv.fm._mvAdd, a group a source folder too). BLF: the file for fv.fm._jcdin's look at what an `mv -f` replaces
fv.fm._cfB() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -
    local __fvm_q=0 __fvm_i __fvm_p __fvm_g __fvm_u __fvm_z=0 __fvm_b __fvm_f='' __fvm_d __fvm_s='' __fvm_n=./ __fvm_mv=0 RESULT='' IFS=' '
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
        tjob.sink || return 0
        __fvm_f=${__fvmc_s##*/}${RESULT#"$__fvmc_s"}
        __fvmw_bf+=("$RESULT") __fvmw_bd+=("$__fvm_d")
    fi
    # (what is noted of a batch, by the number it has got; one refused ends this work, and its numbers have none)
    if (( __fvm_mv )); then
        fv.fm._mvAdd "${__fvm_g:0:1}" "$__fvm_d" "$__fvm_f" "$__fvm_s" "$__fvm_n" "${__fvm_a[@]}" || return 1
        __fvm_b=$REPLY
    elif [[ -z $__fvmc_fd ]]; then
        tjob.add -w 0 -- mv -n -- "${__fvm_a[@]}" "$__fvmc_d" || return 1
        __fvm_b=$RESULT
    else
        tjob.add -w 0 -c "$__fvmc_t" "$__fvmc_fd" -k -q fv.fm._jcdin -- mv "-${__fvm_g:0:1}" -- "${__fvm_a[@]}" ./ || return 1
        __fvm_b=$RESULT
        __FV_FM_BTF[__fvm_b]=${__fvm_g:1} __FV_FM_BLF[__fvm_b]=$__fvm_f
    fi
    if (( __fvm_mv )) || [[ $__fvm_g == f* ]]; then for __fvm_i in "${__fvm_ix[@]}"; do __fvmw_bb[__fvm_i]=$__fvm_b; done; fi
}

# fv.fm._cfUp D — REPLY = S as a batch in the folder D of T names it
fv.fm._cfUp() {
    local __fvm_d=$1
    REPLY=$__fvmc_q
    if [[ -z $__fvm_d ]]; then return 0; fi
    REPLY=../${__fvmc_s##*/}
    while [[ $__fvm_d == */* ]]; do __fvm_d=${__fvm_d%/*} REPLY=../$REPLY; done
}

# fv.fm._jcdin B ARGV FD — the -q of batch B (tjob.add; fv.fm._cfB's and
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
    local RESULT=''
    tjob.get stage
    __fvm_s=${RESULT##*/}
    tjob.heldAt "$3"
    __fvm_h=$RESULT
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
        if [[ -n $__fvm_b ]] && [ "${TJOB_STATUS[__fvm_b]-}" = 0 ]; then continue; fi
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
#    step up compared), then into T's (tjob.add -c). On Linux the operands are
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
# _sh is there, _rt, _jx the scan's TJOB_MOUNTS, _kp why the source is kept, _mk the c
# items with a manifest (fmmv_am), _sd[k PATH] the identity lines, _dp the folders
# among them (_dk their items), _pd those the items are in, _si an item's device and inode.
fv.fm.moveItems() {
    local __fvmc_mv=1 __fvmc_w=move __fvm_r=0
    if [[ -n ${__fvmc_un-} ]]; then __fvmc_w=copy; fi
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
fv.fm._mvRetry() { local __fvmc_mv=1 __fvmc_w=move; if [[ -n ${__fvmc_un-} ]]; then __fvmc_w=copy; fi; fv.fm._cpRetry "$@"; }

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
    local __fvm_f __fvm_d __fvm_r=0 RESULT=''
    if [[ -z $__fvmc_fd ]]; then REPLY=nofd; return 0; fi
    tpath.isRoot "$1" || __fvm_r=$?
    if (( __fvm_r != 1 )); then REPLY=keep; return 0; fi
    if [[ -d $1 && ! -L $1 ]]; then
        if ! [ "${__fvm_ds-}" = 0 ]; then REPLY=keep; return 0; fi
        for __fvm_f in ${__fvm_dr[@]+"${__fvm_dr[@]}"} /; do if [[ $1 -ef $__fvm_f ]]; then REPLY=keep; return 0; fi; done
    fi
    # (the file a plugin stands on: asked before fv.fm._cpChk tells another spelling of the name)
    if fv.fm._srcHit "$1"; then return 0; fi
    fv.fm._mvDir "${1%/*}"
    __fvm_d=$REPLY
    if [[ -z ${__fvmc_sh[k$__fvm_d]-} ]]; then
        RESULT=''
        if (( ${#__fvmc_sh[@]} < 64 )); then tjob.hold "$__fvm_d" || :; fi
        if [[ -z $RESULT ]]; then REPLY=nohold; return 0; fi
        __fvmc_sh[k$__fvm_d]=$RESULT
    fi
    REPLY=''
    if ! tjob.held "$__fvm_d" "${__fvmc_sh[k$__fvm_d]}"; then REPLY=moved
    elif ! [[ -w $__fvm_d && -x $__fvm_d ]]; then REPLY=rosrc; fi
}

# fv.fm._mvFl — by the very calls, once a session: MVN, whether mv takes
# --no-copy (no copy where a rename is refused); for an item with a new name also
# MVT and MVL: by -T (GNU, busybox) or -h (the BSDs) the target is a name, not a
# folder to go into. MVL 1: a link to a folder is replaced itself (busybox' -T
# refuses one, -h goes into a real folder: fv.fm._mvNew)
fv.fm._mvFl() {
    local __fvm_f __fvm_p RESULT=''
    if [[ -z $__FV_FM_MVN ]]; then
        tjob.sink || return 0
        __fvm_p=$RESULT __FV_FM_MVN=0
        if tjob.tool /dev/null mv -n --no-copy -- "$__fvm_p" "$__fvm_p-x" && [[ -f $__fvm_p-x && ! -e $__fvm_p ]]; then __FV_FM_MVN=1; fi
    fi
    if [[ -n $__FV_FM_MVT || -z $__fvmc_n ]]; then return 0; fi
    __FV_FM_MVT=none __FV_FM_MVL=0
    for __fvm_f in -T -h; do
        tjob.sink || { __FV_FM_MVT=''; return 0; }
        __fvm_p=$RESULT
        if ! { tjob.tool /dev/null mv -n "$__fvm_f" -- "$__fvm_p" "$__fvm_p-x" && [[ -f $__fvm_p-x && ! -e $__fvm_p ]]; }; then continue; fi
        if [ "$__FV_FM_MVT" = none ]; then __FV_FM_MVT=$__fvm_f; fi
        tjob.tool /dev/null mkdir -- "$__fvm_p-d" && tjob.tool /dev/null ln -s -- "${__fvm_p##*/}-d" "$__fvm_p-l" || continue
        if [[ -L $__fvm_p-l && -d $__fvm_p-l ]] && tjob.tool /dev/null mv -f "$__fvm_f" -- "$__fvm_p-x" "$__fvm_p-l" \
            && [[ -f $__fvm_p-l && ! -L $__fvm_p-l && ! -e $__fvm_p-d/${__fvm_p##*/}-x ]]; then __FV_FM_MVT=$__fvm_f __FV_FM_MVL=1; return 0; fi
    done
}

# fv.fm._mvProbe DIR — rc 0: a file made in DIR (`.kfm-mv-PID-K`, exclusively)
# was renamed into the staging folder: the inode it had. rc 1 not, or not
# known. None of it stays
fv.fm._mvProbe() {
    local -
    local __fvm_f __fvm_p __fvm_r=1 RESULT=''
    local -a __fvmw_x=() __fvmw_o=() __fvmw_q=()
    tjob.folder || return 1
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    __fvm_p=$RESULT/p-$__FV_FM_NK __fvm_f=${1%/}/.kfm-mv-$BASHPID-$__FV_FM_NK
    set -C
    if [[ -e $__fvm_f || -L $__fvm_f ]] || ! { : > "$__fvm_f"; } 2>/dev/null; then return 1; fi
    __fvmw_x=("$__fvm_f")
    if fv.fm._cfStat __fvmw_x __fvmw_o && tjob.tool /dev/null mv -n -- "$__fvm_f" "$__fvm_p"; then
        __fvmw_x=("$__fvm_p")
        fv.fm._cfStat __fvmw_x __fvmw_q || :
        __fvm_p=${__fvmw_o[0]-} __fvm_p=${__fvm_p%"${__fvm_p#* * }"}
        if [[ -n $__fvm_p && ${__fvmw_q[0]-} == "$__fvm_p"* ]]; then __fvm_r=0; fi
    fi
    if [[ -f $__fvm_f && ! -L $__fvm_f && ! -s $__fvm_f ]]; then tjob.tool /dev/null rm -f -- "$__fvm_f" || :; fi
    return "$__fvm_r"
}

# fv.fm._mvRoute — 2. above over __fvmc_ok: _rt, and _kp, why the source of
# one that is copied will be kept. rc 1 cancelled
fv.fm._mvRoute() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k __fvm_p __fvm_d __fvm_t __fvm_w __fvm_u __fvm_n=${#__fvmc_it[@]} __fvm_ov=0 __fvm_fo=0 RESULT=''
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
    if (( __fvm_fo )) && [[ $OSTYPE == linux* && -z ${__fvmc_un-} ]]; then
        if tjob.sink; then
            tjob.tool "$RESULT" stat -f -c %t -- "$__fvmc_d." || :
            { mapfile -t -n 1 __fvm_m < "$RESULT"; } 2>/dev/null || :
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
                elif tjob.isCancelled; then return 1; fi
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
        # (out of a plugin: the folder was made here and just now, so none of that)
        if [[ -d $__fvm_p && ! -L $__fvm_p && -z ${__fvmc_un-} ]]; then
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
# `./NEW` with one NAME. FILE as fv.fm._cfB's BLF. REPLY = its number; rc 1, REPLY '': refused
fv.fm._mvAdd() {
    local __fvm_rt __fvm_rl RESULT=''
    local -a __fvm_a=()
    __fvm_a=(mv "-$1")
    if [ "$__FV_FM_MVN" = 1 ]; then __fvm_a+=(--no-copy); fi
    if [[ $__FV_FM_MVT == -* ]] && ! [ "$5" = ./ ]; then __fvm_a+=("$__FV_FM_MVT"); fi
    fv.fm._mvRoot "$4"
    REPLY=''
    tjob.add -w 0 -c "$__fvmc_t" "$__fvmc_fd" -k -P fv.fm._jmsrc -p fv.fm._jmsrd -q fv.fm._jcdin -- "${__fvm_a[@]}" -- "${@:6}" "$5" || return 1
    REPLY=$RESULT
    __FV_FM_BTF[REPLY]=$2 __FV_FM_BLF[REPLY]=$3 __FV_FM_BSH[REPLY]=$__fvm_rt __FV_FM_BSF[REPLY]=$__fvm_rl
}

# fv.fm._jmsrc B — the -P of a move's batch B (tjob.add), in its process, all fds
# still open: into its source folder (BSH, BSF), from the folder its fd holds (__fvmc_sh,
# the move's own local: the process has it from the function that runs the job), no link
# on the way (fv.fm._jup). rc 1 refused, a batch without a source folder too
fv.fm._jmsrc() {
    local __fvm_u=. __fvm_h RESULT=''
    local __fvm_l=${__FV_FM_BSF[$1]-} __fvm_d=${__FV_FM_BSH[$1]-}
    __fvm_h=${__fvmc_sh[k$__fvm_d]-}
    if [[ -n $__fvm_h ]] && { cd -P -- "$__fvm_d" && tjob.isHere "$__fvm_h" && { [[ -z $__fvm_l ]] || cd -P -- "./$__fvm_l"; }; } 2>/dev/null \
        && fv.fm._jup "$__fvm_l" && tjob.heldAt "$__fvm_h" && [[ $__fvm_u -ef $RESULT ]]; then return 0; fi
    printf '%s\n' 'kfm: the source folder is no longer the one it was: nothing run'
    return 1
}

# fv.fm._jmsrd B ARGV — the -p of a move's batch B (tjob.add), after its
# fv.fm._jmsrc and the fds' end. mv: BSP = the source
# folder as its operands are to name it once the process is in T: an fd of it
# (Linux: that folder whatever becomes of its path), else its physical path.
# rmdir: an operand that is or goes through a link left out. rm: each file must still
# be the one of _sd (fv.fm._cfCmd's line, read here): else left out; on
# the Windows runtimes, where `./NAME` goes by the folder's path, its files are held
# open first (as the runner's, tjob.add -c), those that cannot be go first; and its placed copy
# (_tp, BTF) must still be there. rc 1: nothing left
fv.fm._jmsrd() {
    local __fvm_h='' __fvm_o=0 __fvm_x __fvm_c __fvm_n RESULT=''
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_ia=$2
    local -a __fvm_op=() __fvm_hd=() __fvm_ls=() __fvm_cc=()
    if [ "${__fvm_ia[0]}" = mv ]; then
        __FV_FM_BSP=${PWD%/}/
        if [[ $OSTYPE == linux* ]] && { exec {__fvm_h}<.; } 2>/dev/null && tjob.heldRef "$__fvm_h" && [[ $RESULT/. -ef . ]]; then __FV_FM_BSP=$RESULT/; fi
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
            # (fv.fm._plGone: in an archive)
            __fvm_h=${__fvmw_ar:-$__fvm_h}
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
    elif [[ -n ${__fvmc_un-} ]]; then __fvmc_bad[$1]='copied, but what has the new name now is another file: look for it'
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
            tjob.tool /dev/null "${__fvm_a[@]}" -- "$__fvmc_d$__fvm_t" "$__fvmc_d$__fvm_o" || :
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
    if [[ ${__fvmc_rt[${__fvmc_yk[$1]}]-} != s || $__FV_FM_MVN == 1 || -z $__fvm_b ]] || [[ ${TJOB_STATUS[__fvm_b]-0} == 0 || ${TJOB_STATUS[__fvm_b]} == 125 ]]; then return 1; fi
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
    for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do
        if [ "${TJOB_LINES_BATCH[__fvm_j]}" = "$__fvm_b" ] && [[ ${TJOB_LINES[__fvm_j]} == 'kfm: '* || ${TJOB_LINES[__fvm_j]} == */"$__fvm_n"[\'\ :]* ]]; then REPLY+=": ${TJOB_LINES[__fvm_j]##*': '}"; return 0; fi
    done
}

# fv.fm._mvBase — 5.: before cp, the c items' manifest (fmmv_am) and the identity
# line of every entry (_sd), of the folders for fv.fm._mvFold too (_dp, _dk their
# item; _pd[k DIR] the source folder DIR's own). An entry of another device
# than its item: a mount point is in it. A file with more names here than one:
# its ctime left out (each name removed changes it). rc 1 cancelled
fv.fm._mvBase() {
    local __fvm_k __fvm_r=0 __fvmw_i=0 __fvmw_ph=0 RESULT=''
    local -a __fvmw_x=() __fvmw_o=() __fvmw_dv=()
    local -A __fvmw_in=()
    for __fvm_k in ${__fvmc_ok[@]+"${__fvmc_ok[@]}"}; do
        if [[ ${__fvmc_rt[__fvm_k]-} == c && -z ${__fvmc_kp[__fvm_k]-} ]]; then __fvmc_mk+=("$__fvm_k") fmmv_a+=("${__fvmc_it[__fvm_k]}"); fi
    done
    if (( ! ${#fmmv_a[@]} )); then return 0; fi
    ttreecmp.read fmmv_a fmmv_am || __fvm_r=$?
    if (( __fvm_r == 1 )); then return 1; fi
    if (( __fvm_r )); then
        for __fvm_k in "${__fvmc_mk[@]}"; do __fvmc_kp[__fvm_k]='what it holds could not be listed'; done
        __fvmc_mk=()
        return 0
    fi
    for __fvm_k in "${__fvmc_mk[@]}"; do fv.fm._mvDir "${__fvmc_it[__fvm_k]%/*}"; __fvmc_pd[k$REPLY]=''; done
    tjob.work fv.fm._mvBw || return 1
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvm_k=${__fvm_k:1}; __fvmw_x+=("${__fvm_k%/}/."); done
    fv.fm._cfStat __fvmw_x __fvmw_o || return 1
    __fvm_r=${#fmmv_am_i[@]}
    for __fvm_k in "${!__fvmc_pd[@]}"; do __fvmc_pd[$__fvm_k]=${__fvmw_o[__fvm_r]-} __fvm_r=$(( __fvm_r + 1 )); done
    __fvmw_i=0 __fvmw_ph=1
    tjob.work fv.fm._mvBw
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
    tjob.work fv.fm._mvFw || return 1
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

# fv.fm._mvFw — fv.fm._mvFold's work (tjob.work's contract), 256 a call
fv.fm._mvFw() {
    local __fvm_q=0
    for (( ; __fvmw_i < ${#__fvmc_dp[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
        if ! [ "${__fvmc_sd[k${__fvmc_dp[__fvmw_i]}]-}" = "${__fvmw_o[__fvmw_i]-}" ]; then __fvmw_bd[i${__fvmc_dk[__fvmw_i]}]=1; fi
    done
    (( __fvmw_i < ${#__fvmc_dp[@]} ))
}

# fv.fm._mvBw — fv.fm._mvBase's work (tjob.work's contract), 256 a call
fv.fm._mvBw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_p __fvm_l __fvm_n __fvm_k
    tjob.progress "$__fvmw_i" "${#fmmv_am_i[@]}"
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
    local __fvm_k __fvm_j __fvm_r=0 __fvm_w __fvm_g='' __fvmw_i=0 __fvmw_ph=0 __fvmw_g=0 RESULT=''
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
        elif [[ -z $__fvm_w ]] && ! fv.fm._mvCpOk "${__fvmc_b[__fvm_k]-}"; then __fvm_w='cp reported a problem with it, or with one copied along'; fi
        __fvmw_tp[k${__fvmc_it[__fvm_k]}]=$__fvmc_d${__fvmc_nm[__fvm_k]}
        fmmv_b+=("$__fvmc_d${__fvmc_nm[__fvm_k]}") fmmv_p_i+=("$__fvm_j") fmmv_p_p+=(.)
        if [[ -n $__fvm_w ]]; then __fvmc_kp[__fvm_k]=$__fvm_w fmmv_am_x[__fvm_j]=error
        else __fvm_ix+=("$__fvm_j") __fvmc_kp[__fvm_k]='its copy could not be checked'; fi
    done
    if (( ${#__fvm_ix[@]} )); then
        fv.fm._jbsay "Deleting the source$__FV_FM_DOTS"
        ttreecmp.read fmmv_b fmmv_bm || __fvm_r=$?
        if (( ! __fvm_r )); then fv.fm._mvFold || __fvm_r=1; fi
        if (( ! __fvm_r )); then ttreecmp.compare -a -1 fmmv_am fmmv_bm fmmv_p || __fvm_r=$?; fi
        if (( ! __fvm_r )); then
            for __fvm_j in "${__fvm_ix[@]}"; do if [[ -n ${TTREECMP_VERDICT[__fvm_j]-} && ${__fvmc_kp[__fvmc_mk[__fvm_j]]} == 'its copy'* ]]; then ttreecmp.why "$__fvm_j" || :; __fvmc_kp[__fvmc_mk[__fvm_j]]=$RESULT; fi; done
            __fvmw_dl=(${TTREECMP_FOLDERS[@]+"${TTREECMP_FOLDERS[@]}"})
            { tjob.work fv.fm._mvDw && fv.fm._mvRmd; } || __fvm_r=1
            # (what the source folder holds now decides)
            for __fvm_j in "${__fvm_ix[@]}"; do
                if [[ -n ${TTREECMP_VERDICT[__fvm_j]-} ]]; then continue; fi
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
# (_tl), or bash lost its status and it said nothing (the compare saw both whole). B '', a
# batch that was refused: rc 1
fv.fm._mvCpOk() {
    if [[ -z $1 ]]; then return 1; fi
    local __fvm_j __fvm_n=0 __fvm_s=${TJOB_STATUS[$1]-} RESULT=''
    if [ "$__fvm_s" = 0 ]; then return 0; fi
    tjob.get lost
    if (( RESULT )) || [[ $__fvm_s != 1 && $__fvm_s != 254 ]]; then return 1; fi
    for __fvm_j in ${TJOB_LINES_BATCH[@]+"${!TJOB_LINES_BATCH[@]}"}; do
        if ! [ "${TJOB_LINES_BATCH[__fvm_j]}" = "$1" ]; then continue; fi
        if [[ -z ${__fvmc_tl[k$__fvm_j]+x} ]]; then return 1; fi
        __fvm_n=1
    done
    (( __fvm_n )) || [ "$__fvm_s" = 254 ]
}

# fv.fm._mvDw — fv.fm._mvDel's work (tjob.work's contract): the verified
# files (TTREECMP_FILES) by folder, 256 a call, then a batch of `rm` a call
fv.fm._mvDw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_q=0 __fvm_g __fvm_p __fvm_o __fvm_z=0 __fvm_rt __fvm_rl __fvm_b __fvm_f RESULT='' IFS=' '
    local -a __fvm_a=()
    if (( ! __fvmw_ph )); then
        for (( ; __fvmw_i < ${#TTREECMP_FILES[@]} && __fvm_q < 256; __fvmw_i++, __fvm_q++ )); do
            __fvm_g=k${TTREECMP_FILES[__fvmw_i]%/*}
            if [[ -z ${__fvmw_gr[$__fvm_g]+x} ]]; then __fvmw_go+=("$__fvm_g"); fi
            __fvmw_gr[$__fvm_g]+=" $__fvmw_i"
        done
        if (( __fvmw_i >= ${#TTREECMP_FILES[@]} )); then __fvmw_ph=1 __fvmw_i=0; fi
        return 0
    fi
    if (( __fvmw_i >= ${#__fvmw_go[@]} )); then return 1; fi
    __fvm_g=${__fvmw_go[__fvmw_i]}
    __fvm_o=${__fvm_g:1}
    if (( ! ${#__fvmw_gl[@]} )); then __fvmw_gl=(${__fvmw_gr[$__fvm_g]}) __fvmw_g=0; fi
    for (( ; __fvmw_g < ${#__fvmw_gl[@]} && ${#__fvm_a[@]} < __FV_FM_BMN; __fvmw_g++ )); do
        __fvm_p=./${TTREECMP_FILES[__fvmw_gl[__fvmw_g]]##*/}
        __fvm_z=$(( __fvm_z + ${#__fvm_p} + 1 ))
        if (( ${#__fvm_a[@]} && __fvm_z > __FV_FM_BMB )); then break; fi
        __fvm_a+=("$__fvm_p")
    done
    if (( __fvmw_g >= ${#__fvmw_gl[@]} )); then __fvmw_i=$(( __fvmw_i + 1 )) __fvmw_gl=(); fi
    # (no file for the identities: nothing more is deleted)
    tjob.sink || return 1
    __fvm_f=$RESULT
    # (where the copies of what is in this folder are)
    __fvm_p=${__fvm_g:1} __fvm_g=''
    while [[ -z ${__fvmw_tp[k$__fvm_p]-} && $__fvm_p == */* ]]; do __fvm_g=/${__fvm_p##*/}$__fvm_g __fvm_p=${__fvm_p%/*}; done
    __fvm_p=${__fvmw_tp[k$__fvm_p]-}
    fv.fm._mvRoot "$__fvm_o"
    tjob.add -w 0 -P fv.fm._jmsrc -p fv.fm._jmsrd -- rm -f -- "${__fvm_a[@]}" || return 1
    __fvm_b=$RESULT
    __FV_FM_BTF[__fvm_b]=${__fvm_p:+$__fvm_p$__fvm_g} __FV_FM_BLF[__fvm_b]=$__fvm_f __FV_FM_BSH[__fvm_b]=$__fvm_rt __FV_FM_BSF[__fvm_b]=$__fvm_rl
}

# fv.fm._mvRmd — the source folders of the caller's __fvmw_dl (the deepest first)
# removed where they are empty: `rmdir -- ./REL…` in the held source folder.
# rc 1 cancelled
fv.fm._mvRmd() {
    local __fvmw_i=0
    tjob.work fv.fm._mvRw
}

# fv.fm._mvRw — fv.fm._mvRmd's work (tjob.work's contract): a batch a call
fv.fm._mvRw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_rt __fvm_rl __fvm_s='' __fvm_z=0 __fvm_p __fvm_b RESULT=''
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
    tjob.add -w 0 -P fv.fm._jmsrc -p fv.fm._jmsrd -- rmdir -- "${__fvm_a[@]}" || return 1
    __fvm_b=$RESULT
    __FV_FM_BSH[__fvm_b]=$__fvm_s __FV_FM_BSF[__fvm_b]=''
    (( __fvmw_i < ${#__fvmw_dl[@]} ))
}

# ---- out of a plugin (archives KA2, docs/dev/fm/archives/KA_CARD.md "F5") -------------------------
# F5 in a plugin's panel: fv.fm._cpKey's box and target line, then fv.fm._unOut:
#
# 1. U, a new folder `.kfm-un-PID-K` in the target folder T, for nobody else, held open like
#    T, with an empty folder `new` in it; `Get` puts the entries there. So the device is T's, and
#    a file goes to its place by a rename.
# 2. fv.fm._unSort: what is not in U/new, and a file or a link that has a WHY, is not placed; for the
#    folders whose WHY begins with a `?` one question, before any other.
# 3. The placing is fv.fm.moveItems of U/new/NAME: its questions, merges, errors and Retry.
#    By dynamic scope it knows: _un U/new, '' or not set in every other copy and move; _ut the text
#    that stands for it on the screen, the panel's title (fv.fm._unTx); _uw[k PATH] the WHY of an item;
#    _ua the paths of those not placed. It speaks of a copy then, looks after no
#    source (no manifest, nothing deleted, no word that it is kept), may change the mode of a
#    folder in U, and leaves the panels' reading to fv.fm._unOut, for U is in T.
# 4. A WHY is a row of the error list, which a Retry only lists again. The mark goes from what was placed
#    whole and without a WHY.
# 5. U is removed once the error box is closed (a Retry takes from it). A kfm that ends before that: by
#    fv.fm._unDog, a process of its own (the job's watchdog lives as long as one job).
# 6. F6 (fv.fm._unOut's `move`): the same, `Get` and `Remove` know that it is one, and then fv.fm._unGone: one `Remove` of the
#    entries that are whole in T (_ok[k NAME], by fv.fm._cpUnmark: those whose mark goes), and nothing else. _mv: it is a move, _x why
#    nothing is removed.

# fv.fm._unTx TEXT — REPLY = TEXT, with the plugin's place in the place of U/new
fv.fm._unTx() {
    REPLY=$1
    if [[ -n ${__fvmc_un-} ]]; then REPLY=${REPLY//"$__fvmc_un"/"$__fvmc_ut"}; fi
}

# fv.fm._unOut N NAMES T [NAME [move]] — the entries of panel N, a plugin's, whose names the array
# NAMES holds, copied into the folder T, one also as NAME; move: moved
fv.fm._unOut() {
    # (fv.fm.moveItems lets go of the folders it holds: U could not be removed on Windows)
    local __fvmc_so='' __fvmu_mv=${5-} __fvmu_x=''
    local -A __fvmu_ok=()
    local __fvmc_t=$3 __fvmc_fd='' __fvmc_s='' __fvmc_un='' __fvmc_ut=${__FV_FM_PT[$1]-} __fvm_uf='' __fvm_ud='' __fvm_w __fvm_c=0 __fvm_p RESULT='' REPLY=''
    local -n __fvm_in=$2
    local -a fmun_nm=() fmun_why=() fmun_it=() __fvmc_ua=()
    local -A __fvmc_uw=()
    if tjob.isOpen; then return 0; fi
    fmun_nm=("${__fvm_in[@]}")
    fv.fm._unBeg
    if [[ -n $__fvm_w ]]; then fv.fm._unNone "$__fvm_w"
    else
        __fvmc_un=$__fvmc_s/new
        fv.fm._plCall "${__FV_FM_PO[$1]}" Get "${__FV_FM_PD[$1]-}" fmun_nm "$__fvmc_un" fmun_why ${5:+move} || __fvm_c=$?
        if (( __fvm_c == 1 )); then __fvm_w=${RESULT:-no reason given}
        elif (( ! __fvm_c )); then fv.fm._unPut "${4-}" || :; fi
        if [ "${__FV_FM_EH[0]-}" = fv.fm._mvRetry ]; then __FV_FM_EH=(); fi
        fv.fm._unRm
        # (no panel is read before that: the plugin has to have what `Get` read)
        if (( ! ${#__fvmu_ok[@]} )) || ! fv.fm._unGone "$1" "${4-}"; then
            for __fvm_c in 0 1; do if [[ -n ${__FV_FM_D[__fvm_c]-} ]]; then fv.fm._reread "$__fvm_c"; fi; done
        fi
        if [[ -n $__fvm_w ]]; then fv.fm._msg 'Cannot %s from %s: %s' "${5:-copy}" "${__FV_FM_PL[$1]}" "${__fvm_w//[[:cntrl:]]/?}"; fi
    fi
    if [[ -n $__fvmc_fd ]]; then exec {__fvmc_fd}<&-; fi
}

# fv.fm._unGone N [NAME] — in fv.fm._unOut, all is placed: the entries of _ok, each of them there in T (one as NAME), removed from
# panel N's place. rc 0: they are, and the panels are read again. rc 1: none is, and a box says why
fv.fm._unGone() {
    local __fvm_p __fvm_s=0 __fvm_x=$__fvmu_x RESULT='' REPLY=''
    local -a fmpd_n=()
    if [[ -z $__fvm_x ]]; then fv.fm._cpTw; __fvm_x=$REPLY; fi
    for __fvm_p in "${fmun_nm[@]}"; do
        if [[ -z ${__fvmu_ok[k$__fvm_p]-} ]]; then continue; fi
        fmpd_n+=("$__fvm_p")
        __fvm_p=${2:-$__fvm_p}
        fv.fm._join "$__fvmc_t" "$__fvm_p"
        if [[ -n $__fvm_x || -e $REPLY || -L $REPLY ]]; then continue; fi
        fv.fm._nm "$__fvm_p" 60
        __fvm_x="$REPLY is not in the target any more"
    done
    if [[ -z $__fvm_x ]]; then
        fv.fm._plCall "${__FV_FM_PO[$1]}" Remove "${__FV_FM_PD[$1]-}" fmpd_n moved || __fvm_s=$?
        if (( ! __fvm_s )) || { (( __fvm_s == 2 )) && [ "$__FV_FM_PLR" = 0 ]; }; then
            fv.fm._did "$1"
            fv.fm._plDone "$1"
            return 0
        fi
        __fvm_x=${RESULT:-no reason given}
        if (( __fvm_s == 2 )); then __fvm_x=cancelled; fi
    fi
    fv.fm._msg 'The files are copied. They are still in the archive: %s' "${__fvm_x//[[:cntrl:]]/?}"
    return 1
}

# fv.fm._unBeg — the caller's T (_t) held (_fd) and looked at, U in it made; the error list and the notes emptied.
# __fvm_w = why it cannot be ('' it is)
fv.fm._unBeg() {
    local RESULT='' REPLY=''
    fv.fm.errNew
    __FV_FM_CPN=()
    if [[ -d $__fvmc_t ]] && tjob.hold "$__fvmc_t"; then __fvmc_fd=$RESULT; fi
    fv.fm._cpTw
    __fvm_w=$REPLY
    if [[ -z $__fvm_w && -z $__fvmc_fd ]]; then fv.fm._delWhy nofd; __fvm_w=$REPLY
    elif [[ -z $__fvm_w ]] && ! fv.fm._unNew; then __fvm_w='not copied: the target folder cannot be written'; fi
}

# fv.fm._unPut [NAME] — what `Get` has put into the caller's _un (its names fmun_nm, their WHY fmun_why) placed in T,
# one also as NAME; the error box. rc 1: Esc in the question of fv.fm._unSort
fv.fm._unPut() {
    local RESULT='' REPLY=''
    fv.fm._cpTw
    if [[ -n $REPLY ]]; then fv.fm._unNone "$REPLY"; return 0; fi
    fv.fm._unSort || return 1
    if (( ${#fmun_it[@]} )); then
        tjob.heldRef "$__fvmc_fd"
        fv.fm.moveItems fmun_it "$__fvmc_t" "${1-}" "$RESULT" || :
    else
        fv.fm._unRows
        fv.fm.errEnd Copied "${#fmun_nm[@]}"
    fi
}

# fv.fm._unNone WHY — nothing can be copied, the box says it of each entry
fv.fm._unNone() {
    local __fvm_p
    for __fvm_p in "${fmun_nm[@]}"; do fv.fm.errAdd "$__fvmc_ut/$__fvm_p" "$1"; done
    fv.fm.errEnd Copied "${#fmun_nm[@]}"
}

# fv.fm._unNew — in fv.fm._unBeg: U made (_s), held (__fvm_uf), its watchdog started (__fvm_ud the
# end of its pipe). Both words for the mode: as tjob.stage's. rc 1: it cannot be
fv.fm._unNew() {
    local RESULT=''
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    fv.fm._join "$__fvmc_t" ".kfm-un-$BASHPID-$__FV_FM_NK"
    # (one that is there is not kfm's: mkdir fails)
    ( umask 077; tjob.tool /dev/null mkdir -m 700 -- "$REPLY" "$REPLY/new" ) || return 1
    __fvmc_s=$REPLY
    if ! tjob.hold "$__fvmc_s"; then
        tjob.tool /dev/null rmdir -- "$__fvmc_s/new" "$__fvmc_s" || :
        return 1
    fi
    __fvm_uf=$RESULT
    # (none: kfm removes U itself all the same)
    { exec {__fvm_ud}>| >(fv.fm._unDog "$__fvmc_s" "$__fvm_uf"); } 2>/dev/null || __fvm_ud=''
}

# fv.fm._unDog U FD — U's watchdog: at the end of its input, which kfm alone holds open, U is gone, or
# kfm is. Then: a second for the job's own watchdog to end the tools, and U removed, a few tries
fv.fm._unDog() {
    set +efuvx +o pipefail; trap - ERR DEBUG RETURN
    trap '' INT TERM HUP QUIT TSTP WINCH PIPE
    exec 1>/dev/null 2>/dev/null
    kproc.closeFds "$2"
    local __fvm_l
    local -a __fvm_x
    # (nothing is ever written there: it waits for the end)
    mapfile -t __fvm_x
    for __fvm_l in 1 2 3 4 5 6; do
        if [[ ! -e $1 && ! -L $1 ]] || ! tjob.held "$1" "$2"; then break; fi
        tjob.tool /dev/null sleep 1 || :
        if fv.fm._unDel "$1" "$2"; then break; fi
    done
    exit 0
}

# fv.fm._unDel U FD — U and all that is in it removed, while it is the folder FD holds and, for
# where a hold is by the path (tjob.heldTells), has kfm's `new` in it: never another one's that has its name. What an archive
# gave may be folders without `w` and, on a Mac, files with a flag. rc 1: something is there still
fv.fm._unDel() {
    if [[ ! -e $1 && ! -L $1 ]]; then return 0; fi
    if [[ -L $1 || -L $1/new || ! -d $1/new ]] || ! tjob.held "$1" "$2"; then return 1; fi
    tjob.tool /dev/null rm -rf -- "$1" || :
    if [[ -d $1 && ! -L $1 ]] && tjob.held "$1" "$2"; then
        if type -P chflags >/dev/null; then tjob.tool /dev/null chflags -R -- nouchg,nouappnd,noschg,nosappnd "$1" || :; fi
        tjob.tool /dev/null chmod -R -- u+rwx "$1" || :
        tjob.tool /dev/null rm -rf -- "$1" || :
        if [[ -d $1 && ! -L $1 ]] && tjob.held "$1" "$2"; then fv.fm._jonrm "$1"; fi
    fi
    [[ ! -e $1 && ! -L $1 ]]
}

# fv.fm._unRm — at the end: U removed, where T is now (fv.fm._cpFind), and let go; a
# box when it stays. The watchdog ends by itself, its input closed after that
fv.fm._unRm() {
    local __fvm_u=$__fvmc_s
    if ! tjob.held "$__fvmc_t" "$__fvmc_fd" && fv.fm._cpFind; then fv.fm._join "$REPLY" "${__fvmc_s##*/}"; __fvm_u=$REPLY; fi
    if ! fv.fm._unDel "$__fvm_u" "$__fvm_uf"; then
        fv.fm._nmid "$__fvm_u" 100
        fv.fm._msg "The copy's temporary folder could not be removed: %s" "$REPLY"
    fi
    exec {__fvm_uf}<&-
    if [[ -n $__fvm_ud ]]; then exec {__fvm_ud}>&-; fi
}

# fv.fm._unSort — in fv.fm._unPut: what `Get` has left in _un told by the disk and its WHY: the items to
# place into fmun_it, the others into _ua, each WHY into _uw. The question for the `?` folders: No, they are
# not placed. rc 1: Esc there, nothing is
fv.fm._unSort() {
    local __fvm_i __fvm_p __fvm_w __fvm_n=0 __fvm_l='' __fvm_a=0
    for __fvm_i in "${!fmun_nm[@]}"; do
        __fvm_p=$__fvmc_un/${fmun_nm[__fvm_i]} __fvm_w=${fmun_why[__fvm_i]-}
        if [[ $__fvm_w == '?'* && -d $__fvm_p && ! -L $__fvm_p ]]; then
            if (( ! __fvm_n )); then __fvm_l=${__fvm_w:1}; fi
            __fvm_n=$(( __fvm_n + 1 ))
        fi
    done
    if (( __fvm_n )); then
        fv.fm._unTx "${__fvm_l:-no reason given}"
        fv.fm._nm "$REPLY" 300
        __fvm_l="$__fvm_n folders: ${REPLY%.}. Copy them all the same?"
        if (( __fvm_n == 1 )); then __fvm_l="1 folder: ${REPLY%.}. Copy it all the same?"; fi
        # (Alt+F9: which archive it is)
        __fvm_w=Copy
        if [[ -n ${__fvmc_ug-} ]]; then fv.fm._nm "${__fvmc_ut##*/}" 40; __fvm_w="Unpack $REPLY"; fi
        fv.fm._ask "$__fvm_w" "The tool reported an error for $__fvm_l" || __fvm_a=$?
        if (( __fvm_a > 1 )); then return 1; fi
    fi
    for __fvm_i in "${!fmun_nm[@]}"; do
        __fvm_p=$__fvmc_un/${fmun_nm[__fvm_i]} __fvm_w=${fmun_why[__fvm_i]-}
        if [[ -e $__fvm_p || -L $__fvm_p ]] && { [[ -z $__fvm_w ]] || { [[ -d $__fvm_p && ! -L $__fvm_p ]] && { [[ $__fvm_w != '?'* ]] || (( ! __fvm_a )); }; }; }; then fmun_it+=("$__fvm_p")
        else __fvmc_ua+=("$__fvm_p") __fvm_w=${__fvm_w:-the plugin did not give it}; fi
        if [[ $__fvm_w == '?'* ]]; then __fvm_w=${__fvm_w:1} __fvm_w=${__fvm_w:-no reason given}; fi
        if [[ -n $__fvm_w ]]; then __fvmc_uw[k$__fvm_p]=${__fvm_w:0:1000}; fi
    done
}

# fv.fm._unRows — the entries that are not placed (_ua) listed, each with its WHY
fv.fm._unRows() {
    local __fvm_p __fvm_e
    for __fvm_p in ${__fvmc_ua[@]+"${__fvmc_ua[@]}"}; do
        fv.fm.errAdd "$__fvm_p" "${__fvmc_uw[k$__fvm_p]}"
        # (no tool's line in its place)
        __fvm_e=${__FV_FM_EPX[k$__fvm_p]}
        __FV_FM_ET[__fvm_e]=''
    done
}

# fv.fm._unMarks — the marks that fv.fm._cpUnmark has taken from the plugin's panel, off its rows
fv.fm._unMarks() {
    local __fvm_n=${__fvmc_pn-} RESULT=''
    if [[ -z $__fvm_n ]] || (( ! ${__FV_FM_MCN[__fvm_n]:-0} )); then return 0; fi
    fv.fm._pull "$__fvm_n"
    fv.fm._view "$__fvm_n"
    fv.fm._push "$__fvm_n"
}

# ---- whole archives (archives KA3, docs/dev/fm/archives/KA_CARD.md "Alt+F9") ------------------------
# Alt+F9 and `File`, `Unpack...` in a folder's panel (fv.fm._unpack; in a plugin's the gate refuses it): the marked
# files, else the focused one, each opened by an object of a plugin that no panel shows (fv.fm._ufOne, also for "the test"
# below), and all that is in it placed as F5 out of a plugin's panel does it ("out of a plugin" above), one archive after the other:
#
# 1. One U for all. An archive K has U/new/K, which is the _un of its placing, and _ut its path. Into a folder of its
#    own: `Get` fills U/new/K/NAME, and that folder is the one item; what is not whole in it is
#    its WHY with a `?`, so it is asked about.
# 2. The rows of all go into one error box at the end. __fvmc_ug, set by fv.fm._ufPut and _ufRetry alone, makes the engine
#    show none: fv.fm.errEnd leaves its total there; _us not 0: something was skipped, an item or what is in a merged folder, _ux 1 the user
#    ended it, which ends all. fmuf_p _m _t the rows gathered (as EP EM ET), _k[k PATH] _w[k PATH] KIND
#    and WHY for a Retry (as fv.fm._cpRetry has them), _po[K] its policy, _n the total.
# 3. A row with the archive's own path (or one below it) is one for all of it (it cannot be opened, or lacks what no panel shows); a
#    Retry only lists it again.
# 4. While this runs no entry of any archive replaces one of the archives (rows of SRP, the object `fmunpack`).
# 5. The mark goes from an archive of which all was placed: no row, no skip (fmuf_bad[K], fmuf_ok[K]).

# fv.fm._unpack — Alt+F9 in the active panel
fv.fm._unpack() {
    local __fvm_an __fvm_e __fvm_o __fvm_lb __fvm_nt='' __fvmc_to='' __fvmc_as='' __fvmc_own=0 RESULT='' REPLY=''
    local -a fmuf_it=() fmuf_nm=()
    fv.fm._act
    if [[ -z $__fvm_an || -n ${__FV_FM_PL[$__fvm_an]-} ]]; then return 0; fi
    fv.fm._ufSel "$__fvm_an" unpack || return 0
    if (( ${#fmuf_it[@]} > 1 )); then __fvmc_own=1; fi
    __fvm_o=$(( 1 - __fvm_an ))
    __fvm_e=${__FV_FM_D[__fvm_o]-}
    if [[ -n ${__FV_FM_PL[__fvm_o]-} ]]; then __fvm_e='' __fvm_nt="Not into ${__FV_FM_PL[__fvm_o]}: only into a folder"; fi
    fv.fm._cpDlg "Unpack $__fvm_lb to:" "$__fvm_e" Unpack "$__fvm_nt" 'Each into a folder of its ~o~wn' || return 0
    __fvm_e=$REPLY
    # (2: a name that is not there is no new name for an archive)
    if ! fv.fm._cpTo "$__fvm_an" "$__fvm_e" 2; then fv.fm._msg 'Cannot unpack to %s: %s' "$__fvm_e" "$REPLY"; return 0; fi
    fv.fm._did "$__fvm_an"
    if [[ $__fvmc_to -ef ${__FV_FM_D[__fvm_o]-} ]]; then fv.fm._did "$__fvm_o"; fi
    fv.fm._ufAll "$__fvm_an" "$__fvmc_to"
}

# fv.fm._ufSel N VERB — the caller's fmuf_it = the paths of the marked entries of panel N, a folder's, else of the focused one,
# fmuf_nm their names there, __fvm_lb what a box calls them. rc 1: none, or one that is no file (a box: `Cannot VERB`)
fv.fm._ufSel() {
    local __fvm_e __fvm_sw __fvm_sh
    local -a __fvm_tg=() __fvml_fn=() __fvml_du=()
    fv.fm._targets "$1" __fvm_tg all || return 1
    local -n __fvm_yn=__FMFV_${1}_name
    fv.fm._lgNames "$1" __fvm_tg
    for __fvm_e in "${__fvm_tg[@]}"; do
        if fv.fm._lgPath "$1" "$__fvm_e"; then fmuf_it+=("$REPLY") fmuf_nm+=("${__fvm_yn[__fvm_e]}"); fi
    done
    if (( ! ${#fmuf_it[@]} )); then return 1; fi
    __fvm_lb="${#fmuf_it[@]} archives"
    if (( ${#fmuf_it[@]} > 1 )); then return 0; fi
    fv.fm._scr
    fv.fm._nm "${fmuf_nm[0]}" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 17 ))"
    __fvm_lb=$REPLY
    if ! [[ -f ${fmuf_it[0]} ]]; then fv.fm._msg 'Cannot %s %s: it is not a file' "$2" "$__fvm_lb"; return 1; fi
}

# fv.fm._ufAll N T — in fv.fm._unpack: the archives fmuf_it (their names in panel N: fmuf_nm) into the folder T
fv.fm._ufAll() {
    local __fvmc_t=$2 __fvmc_fd='' __fvmc_s='' __fvmc_un='' __fvmc_ut='' __fvm_uf='' __fvm_ud='' __fvmc_pn='' __fvm_w='' __fvm_k __fvm_p
    local __fvmc_ug='' __fvmc_us=0 __fvmc_ux=0 fmuf_n=0
    local -a fmuf_p=() fmuf_m=() fmuf_t=() fmuf_po=() fmuf_bad=() fmuf_ok=() fmuf_cpn=() __fvmc_ua=()
    local -A fmuf_k=() fmuf_w=() __fvmc_uw=()
    if tjob.isOpen; then return 0; fi
    fv.fm._unBeg
    if [[ -n $__fvm_w ]]; then
        for __fvm_p in "${fmuf_it[@]}"; do fv.fm.errAdd "$__fvm_p" "$__fvm_w"; done
        fv.fm.errEnd Unpacked "${#fmuf_it[@]}"
    else
        for __fvm_p in "${fmuf_it[@]}"; do fv.fm._srcRow "$__fvm_p" f fmunpack; done
        for __fvm_k in "${!fmuf_it[@]}"; do fv.fm._ufOne "$__fvm_k" || break; done
        fv.fm._ufNote
        fv.fm._ufList
        fv.fm.errEnd Unpacked "$fmuf_n"
        for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
            if [[ $__fvm_p == "$__fvmc_s/new/"* ]]; then __fvm_p=${__fvm_p#"$__fvmc_s/new/"}; fmuf_bad[${__fvm_p%%/*}]=1; fi
        done
        local -n __fvm_mk=__FMFV_${1}_marks
        for __fvm_k in ${fmuf_ok[@]+"${!fmuf_ok[@]}"}; do
            __fvm_p=${fmuf_nm[__fvm_k]}
            if [[ -z ${fmuf_bad[__fvm_k]-} && -n ${__fvm_mk[$__fvm_p]-} ]]; then __fvm_mk["$__fvm_p"]=''; fi
        done
        fv.fm._srcDrop fmunpack
        if [ "${__FV_FM_EH[0]-}" = fv.fm._ufRetry ]; then __FV_FM_EH=(); fi
        fv.fm._unRm
        for __fvm_k in 0 1; do if [[ -n ${__FV_FM_D[__fvm_k]-} ]]; then fv.fm._reread "$__fvm_k"; fi; done
    fi
    if [[ -n $__fvmc_fd ]]; then exec {__fvmc_fd}<&-; fi
}

# fv.fm._ufOne K [test] — the archive K: opened, unpacked and placed (test: tested), closed. rc 1: the user's Esc
fv.fm._ufOne() {
    local __fvm_f=${fmuf_it[$1]} __fvm_g __fvm_o='' __fvm_pl='' __fvm_b='' __fvm_s=0 RESULT='' REPLY=''
    local __kk_return_silent=1
    if [[ -z ${2-} ]]; then
        __fvmc_un=$__fvmc_s/new/$1 __fvmc_ut=$__fvm_f __fvmc_ua=()
        fv.fm._cpTw
        if [[ -n $REPLY ]]; then fv.fm._ufRow "$1" "$REPLY"; return 0; fi
    fi
    if ! [[ -f $__fvm_f ]]; then fv.fm._ufRow "$1" 'it is not a file'; return 0; fi
    if ! fv.fm._plOf "${__fvm_f##*/}" 1 && ! fv.fm._plOf '' 0; then fv.fm._ufRow "$1" 'no plugin opens it'; return 0; fi
    __fvm_g=$REPLY
    if ! fv.fm._plLoad "$__fvm_g" quiet; then fv.fm._ufRow "$1" "its plugin cannot be loaded: $__fvm_g"; return 0; fi
    fv.fm._plNew "$__fvm_g" "$__fvm_f" || __fvm_s=$?
    if (( __fvm_s == 2 )); then return 1; fi
    if (( __fvm_s )); then fv.fm._ufRow "$1" "$REPLY"; return 0; fi
    if [[ -n ${2-} ]]; then fv.fm._ufTest "$1" "$__fvm_o" "$__fvm_pl" || __fvm_s=1
    else fv.fm._ufGet "$1" || __fvm_s=1; fi
    fv.fm._plClose "$__fvm_o"
    return "$__fvm_s"
}

# fv.fm._ufGet K — in fv.fm._ufOne, its object _o open at the place _pl: all that is in it unpacked and placed. rc as there
fv.fm._ufGet() {
    local __fvm_s=0 __fvm_d=$__fvmc_un __fvm_n=''
    local -a fmun_nm=() fmun_why=() fmun_it=() fmuf_all=() __fvm_dd=()
    fv.fm._plCall "$__fvm_o" Can copyout "$__fvm_pl" || __fvm_s=$?
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${RESULT:-the plugin cannot do this}"; return 0; fi
    if (( ! __fvm_s )); then fv.fm._plRead "$__fvm_o" "$__fvm_pl" || __fvm_s=$?; fi
    fmun_nm=(${__FMPL_name[@]+"${__FMPL_name[@]}"})
    unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${REPLY:-no reason given}"; return 0; fi
    if (( __fvm_s )); then return 1; fi
    __fvm_dd=("$__fvmc_un")
    if (( __fvmc_own )); then fv.fm._ufOwn "${__fvm_f##*/}"; __fvm_n=$REPLY __fvm_d+=/$REPLY; __fvm_dd+=("$__fvm_d"); fi
    # (by the user's own umask: the second one is what the target gets)
    if ! tjob.tool /dev/null mkdir -- "${__fvm_dd[@]}"; then fv.fm._ufRow "$1" 'no temporary folder can be made'; return 0; fi
    fv.fm._plCall "$__fvm_o" Get "$__fvm_pl" fmuf_all "$__fvm_d" fmun_why || __fvm_s=$?
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${RESULT:-no reason given}"; return 0; fi
    if (( __fvm_s )); then return 1; fi
    if [[ -n $__fvm_n ]]; then
        fv.fm._ufWhy
        fmun_nm=("$__fvm_n") fmun_why=()
        if [[ -n $REPLY ]]; then
            fmuf_bad[$1]=1 fmun_why[0]="?$REPLY"
            # (nothing came out of it: no empty folder in its place, and no question)
            if fv.fm._mt "$__fvm_d"; then tjob.tool /dev/null rmdir -- "$__fvm_d" || :; fi
        fi
    elif [[ -n ${fmun_why[${#fmun_nm[@]}]-} ]]; then
        __fvm_d=${fmun_why[${#fmun_nm[@]}]}
        fv.fm._ufRow "$1" "${__fvm_d#'?'}"
    fi
    if (( ${#fmun_nm[@]} )); then fv.fm._ufPut "$1" || return 1; fi
    fmuf_ok[$1]=1
}

# fv.fm._ufPut K — in fv.fm._ufGet: what is unpacked placed, the engine's rows gathered. rc 1: the user's Esc
fv.fm._ufPut() {
    fv.fm._cpTw
    if [[ -n $REPLY ]]; then fv.fm._ufRow "$1" "$REPLY"; return 0; fi
    __fvmc_ug=- __fvmc_us=0 __fvmc_ux=0
    fv.fm.errNew
    __FV_FM_CPN=()
    fv.fm._unPut '' || __fvmc_ux=1
    # (Esc in a question: nothing is placed, and nothing is told)
    if ! [ "$__fvmc_ug" = - ]; then fmuf_n=$(( fmuf_n + __fvmc_ug )); fv.fm._ufTake "$1"; fi
    __fvmc_ug=''
    if (( __fvmc_us )); then fmuf_bad[$1]=1; fi
    (( ! __fvmc_ux ))
}

# fv.fm._ufTake K — the engine's rows (EP EM ET, its hook EH) and notes (CPN) more in fmuf_…: the archive's
# path for _un in the texts, and its name before them when there are more archives than one
fv.fm._ufTake() {
    local __fvm_i __fvm_p __fvm_a='' REPLY
    if (( ${#fmuf_it[@]} > 1 && ! __fvmc_own )); then __fvm_a="${__fvmc_ut##*/}: "; fi
    fmuf_cpn+=(${__FV_FM_CPN[@]+"${__FV_FM_CPN[@]}"})
    __FV_FM_CPN=()
    fmuf_po[$1]=${__FV_FM_EH[4]-}
    for (( __fvm_i = 5; __fvm_i + 2 < ${#__FV_FM_EH[@]}; __fvm_i += 3 )); do
        fmuf_k[k${__FV_FM_EH[__fvm_i]}]=${__FV_FM_EH[__fvm_i + 1]} fmuf_w[k${__FV_FM_EH[__fvm_i]}]=${__FV_FM_EH[__fvm_i + 2]}
    done
    for __fvm_i in "${!__FV_FM_EP[@]}"; do
        __fvm_p=${__FV_FM_EP[__fvm_i]}
        fmuf_p+=("$__fvm_p")
        # (no hook: nothing of it could be placed)
        if (( ! ${#__FV_FM_EH[@]} )); then fmuf_k[k$__fvm_p]=x fmuf_w[k$__fvm_p]=${__FV_FM_EM[__fvm_i]} fmuf_bad[$1]=1; fi
        fv.fm._unTx "${__FV_FM_EM[__fvm_i]:-failed}"
        fmuf_m+=("$__fvm_a$REPLY")
        fv.fm._unTx "${__FV_FM_ET[__fvm_i]}"
        fmuf_t+=("${REPLY:+$__fvm_a$REPLY}")
    done
}

# fv.fm._ufRow K WHY — a row for the archive K itself
fv.fm._ufRow() {
    local __fvm_p=${fmuf_it[$1]}
    fmuf_p+=("$__fvm_p") fmuf_m+=("$2") fmuf_t+=('') fmuf_k[k$__fvm_p]=x fmuf_w[k$__fvm_p]=$2 fmuf_bad[$1]=1
    fmuf_n=$(( fmuf_n + 1 ))
}

# fv.fm._ufList — the error list = the rows gathered; the hook when one of them can be tried again
fv.fm._ufList() {
    local __fvm_i
    fv.fm.errNew
    for __fvm_i in ${fmuf_p[@]+"${!fmuf_p[@]}"}; do
        __FV_FM_EPX[k${fmuf_p[__fvm_i]}]=$__fvm_i
        if [[ -z ${fmuf_k[k${fmuf_p[__fvm_i]}]-} ]]; then __FV_FM_EH=(fv.fm._ufRetry); fi
    done
    __FV_FM_EP=(${fmuf_p[@]+"${fmuf_p[@]}"}) __FV_FM_EM=(${fmuf_m[@]+"${fmuf_m[@]}"}) __FV_FM_ET=(${fmuf_t[@]+"${fmuf_t[@]}"})
}

# fv.fm._ufRetry LIST — the Retry hook: archive by archive, the rows of its own path listed again, the others by
# fv.fm._mvRetry, from U. rc 1: the user's Esc (what is not listed by then comes back: fv.fm._eretry)
fv.fm._ufRetry() {
    local __fvm_k __fvm_p __fvm_f __fvm_r=0 RESULT=''
    local -n __fvm_li=$1
    local -a fmuf_sub=() __fvm_h=()
    fmuf_p=() fmuf_m=() fmuf_t=()
    tjob.heldRef "$__fvmc_fd"
    __fvm_f=$RESULT
    for __fvm_k in "${!fmuf_it[@]}"; do
        fmuf_sub=() __fvm_h=() __fvmc_un=$__fvmc_s/new/$__fvm_k __fvmc_ut=${fmuf_it[__fvm_k]}
        for __fvm_p in "${__fvm_li[@]}"; do
            if [[ $__fvm_p/ == "$__fvmc_ut"/* ]]; then fmuf_p+=("$__fvm_p") fmuf_m+=("${fmuf_w[k$__fvm_p]}") fmuf_t+=('')
            elif [[ $__fvm_p == "$__fvmc_un"/* ]]; then fmuf_sub+=("$__fvm_p") __fvm_h+=("$__fvm_p" "${fmuf_k[k$__fvm_p]-}" "${fmuf_w[k$__fvm_p]-}"); fi
        done
        if (( ! ${#fmuf_sub[@]} )); then continue; fi
        __fvmc_ug=- __fvmc_us=0 __fvmc_ux=0
        fv.fm.errNew
        fv.fm._mvRetry "$__fvmc_t" "$__fvm_f" '' "${fmuf_po[__fvm_k]-}" "${__fvm_h[@]}" fmuf_sub || __fvm_r=1
        fv.fm._ufTake "$__fvm_k"
        __fvmc_ug=''
        if (( __fvmc_us )); then fmuf_bad[__fvm_k]=1; fi
        if (( __fvmc_ux )); then __fvm_r=1; break; fi
    done
    fv.fm._ufNote
    fv.fm._ufList
    return "$__fvm_r"
}

# fv.fm._ufNote — the engine's notes of all archives (CPN: a time not kept, ...) in one box
fv.fm._ufNote() {
    __FV_FM_CPN=(${fmuf_cpn[@]+"${fmuf_cpn[@]}"})
    fmuf_cpn=()
    fv.fm._cpNotes
}

# fv.fm._ufOwn NAME — REPLY = the folder of its own of an archive NAME: without the longest ending that a plugin has;
# none, or nothing left: NAME.unpacked
fv.fm._ufOwn() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_g __fvm_x __fvm_n=${1,,} __fvm_l=0 IFS=' '
    for __fvm_g in "${!__FV_FM_PLE[@]}"; do
        for __fvm_x in ${__FV_FM_PLE[$__fvm_g]}; do
            if [[ $__fvm_n == *"$__fvm_x" ]] && (( ${#__fvm_x} > __fvm_l )); then __fvm_l=${#__fvm_x}; fi
        done
    done
    REPLY=${1:0:${#1} - __fvm_l}
    if (( ! __fvm_l )) || [[ -z $REPLY || $REPLY == . || $REPLY == .. ]]; then REPLY=$1.unpacked; fi
}

# fv.fm._ufWhy — in fv.fm._ufGet: REPLY = what `Get` says against the entries fmun_nm, in one text ('' nothing)
fv.fm._ufWhy() {
    local __fvm_i __fvm_n=0 __fvm_t='' __fvm_w
    for __fvm_i in "${!fmun_why[@]}"; do
        __fvm_w=${fmun_why[__fvm_i]#'?'}
        if [[ -z ${fmun_why[__fvm_i]} ]]; then continue; fi
        __fvm_n=$(( __fvm_n + 1 ))
        if (( __fvm_n <= 5 )); then __fvm_t+="${__fvm_t:+; }${fmun_nm[__fvm_i]+${fmun_nm[__fvm_i]}: }${__fvm_w:-no reason given}"; fi
    done
    if (( __fvm_n > 5 )); then __fvm_t+="; and $(( __fvm_n - 5 )) more"; fi
    REPLY=$__fvm_t
}

# ---- a new archive (archives KB3, docs/dev/fm/archives/KB_CARD.md "Alt+F5") ----------------------------
# Alt+F5 and `File`, `Pack...` in a folder's panel (in a plugin's the gate refuses it): the marked entries, else the focused one, by
# the member Pack of an object that no panel shows. The ending of the typed name says which plugin, and to it which format.

# fv.fm._pack — Alt+F5 in the active panel
fv.fm._pack() {
    local __fvm_an __fvm_e __fvm_o __fvm_n __fvm_lb __fvm_x __fvm_sw __fvm_sh __fvmc_to='' __fvmc_as='' RESULT='' REPLY='' IFS=$' \t\n'
    local __kk_return_silent=1
    local -a __fvm_tg=() fmcp_it=() fmpd_n=() fmpk_x=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an || -n ${__FV_FM_PL[$__fvm_an]-} ]] || tjob.isOpen; then return 0; fi
    fv.fm._targets "$__fvm_an" __fvm_tg all || return 0
    fv.fm._lgNames "$__fvm_an" __fvm_tg
    for __fvm_e in "${__fvm_tg[@]}"; do if fv.fm._lgPath "$__fvm_an" "$__fvm_e"; then fmcp_it+=("$REPLY"); fi; done
    if (( ! ${#fmcp_it[@]} )); then return 0; fi
    if ! fv.fm._pkEnds; then fv.fm._msg 'Cannot pack: %s' "$REPLY"; return 0; fi
    # (the offer: the entry's name, of several that of their folder)
    __fvm_n=${__FV_FM_D[$__fvm_an]} __fvm_x=$__fvm_n
    if [[ -n ${__FV_FM_D[1 - __fvm_an]-} && -z ${__FV_FM_PL[1 - __fvm_an]-} ]]; then __fvm_x=${__FV_FM_D[1 - __fvm_an]}; fi
    __fvm_n=${__fvm_n%"${__fvm_n##*[!/]}"} __fvm_n=${__fvm_n##*/} __fvm_lb="${#fmcp_it[@]} entries"
    if [[ -z $__fvm_n || $__fvm_n == [A-Za-z]: ]]; then __fvm_n=archive; fi
    if (( ${#fmcp_it[@]} == 1 )); then
        __fvm_n=${fmcp_it[0]##*/}
        fv.fm._scr
        fv.fm._nm "$__fvm_n" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 15 ))"
        __fvm_lb=$REPLY
    fi
    fv.fm._join "$__fvm_x" "$__fvm_n${fmpk_x[0]}"
    fv.fm._cpDlg "Pack $__fvm_lb to:" "$REPLY" Pack "Endings: ${fmpk_x[*]}" || return 0
    __fvm_x=$REPLY
    if fv.fm._cpTo "$__fvm_an" "$__fvm_x" 1; then
        REPLY='it is a folder, and the name of a new archive is wanted'
        if [[ -n $__fvmc_as ]]; then
            REPLY="its ending has to say the format: ${fmpk_x[*]}"
            if fv.fm._plOf "$__fvmc_as" 1; then __fvm_n=$REPLY; fv.fm._join "$__fvmc_to" "$__fvmc_as"; fv.fm._pkTo "$__fvm_n" "$REPLY" || return 0; fi
        fi
    fi
    if [[ -n $REPLY ]]; then
        __fvm_lb=$REPLY
        fv.fm._nm "$__fvm_x" 300
        fv.fm._msg 'Cannot pack to %s: %s' "$REPLY" "$__fvm_lb"
        return 0
    fi
    fv.fm._did "$__fvm_an"
    if [[ $__fvmc_to -ef ${__FV_FM_D[1 - __fvm_an]-} ]]; then fv.fm._did "$(( 1 - __fvm_an ))"; fi
    fv.fm._plTaken "$__fvm_an"
    fv.fm._reread 0
    fv.fm._reread 1
}

# fv.fm._pkEnds — the caller's fmpk_x = the endings of the archives that can be made here, the one to offer first. rc 1: none, REPLY = why
fv.fm._pkEnds() {
    local __fvm_g __fvm_o __fvm_w='no plugin does it' __fvm_s __fvm_y
    for __fvm_g in "${!__FV_FM_PLE[@]}"; do
        fv.fm._plLoad "$__fvm_g" quiet || { __fvm_w="its plugin cannot be loaded: $__fvm_g"; continue; }
        fv.fm._plMake "$__fvm_g" || { __fvm_w=$REPLY; continue; }
        __fvm_s=0
        fv.fm._plCall "$__fvm_o" Can pack '' || __fvm_s=$?
        if (( __fvm_s )); then __fvm_w=${RESULT:-the plugin cannot do this}
        else
            fv.fm._nm "$RESULT" 300
            # (a word each; no split by bash, which would expand a `*`)
            __fvm_y=$REPLY
            while [[ -n $__fvm_y ]]; do
                if [[ $__fvm_y != ' '* ]]; then fmpk_x+=("${__fvm_y%% *}") __fvm_y=${__fvm_y#"${__fvm_y%% *}"}; fi
                __fvm_y=${__fvm_y# }
            done
        fi
        fv.fm._plDo "$__fvm_o.delete" || :
    done
    REPLY=$__fvm_w
    (( ${#fmpk_x[@]} ))
}

# fv.fm._pkTo NAME FILE — in fv.fm._pack: FILE made by the plugin NAME. rc 0: REPLY = the reason why not, '' it is; rc 1: a box
# has said why not, or the user has said No or Esc
fv.fm._pkTo() {
    local __fvm_o __fvm_i __fvm_s=0
    local -a __fvm_r=()
    for __fvm_i in "${!__FV_FM_SRP[@]}"; do
        if [[ ${__FV_FM_SRK[__fvm_i]} == f && $2 -ef ${__FV_FM_SRP[__fvm_i]} ]]; then REPLY='a panel has this file open'; return 0; fi
    done
    fv.fm._plSrcs || return 1
    fv.fm._plMake "$1" || return 0
    fv.fm._plCall "$__fvm_o" Can pack "$2" || __fvm_s=$?
    if (( ! __fvm_s )); then
        while :; do
            __fvm_s=0
            fv.fm._plCall "$__fvm_o" Pack "$2" "${__FV_FM_D[__fvm_an]}" fmpd_n ${__fvm_r[@]+"${__fvm_r[@]}"} || __fvm_s=$?
            if (( __fvm_s != 3 )); then break; fi
            __fvm_r=(replace "$REPLY")
            fv.fm._nm "${2##*/}" 48
            fv.fm._ask Pack "$REPLY is there already. Replace it?" || { __fvm_s=4; break; }
        done
    fi
    __fvm_i=$RESULT
    fv.fm._plDo "$__fvm_o.delete" || :
    REPLY=''
    if (( __fvm_s == 1 )); then REPLY=${__fvm_i:-no reason given}; return 0; fi
    # (an Esc, and the member says that it is done all the same)
    (( ! __fvm_s )) || { (( __fvm_s == 2 )) && [ "$__FV_FM_PLR" = 0 ]; }
}

# ---- the test (archives KA4, KA_CARD.md "The test") -------------------------------------------------
# `File`, `Test archive`, no key: in a folder's panel the files of Alt+F9, one after the other by fv.fm._ufOne; in a
# plugin's what it stands on, by the panel's object (the gate has asked `Can test`). One box at the end: whole, or a row
# with the reason for each that is not, or could not be tested. Esc ends it without a box. Nothing is
# written, no mark changes. `Whole` is said only after rc 0 of each `Test`.

# fv.fm._test — `Test archive` in the active panel
fv.fm._test() {
    local __fvm_an __fvm_lb='' __fvm_k __fvm_sw __fvm_sh fmuf_n=0 RESULT='' REPLY=''
    local -a fmuf_it=() fmuf_nm=() fmuf_p=() fmuf_m=() fmuf_t=() fmuf_bad=()
    local -A fmuf_k=() fmuf_w=()
    fv.fm._act
    if [[ -z $__fvm_an ]] || tjob.isOpen; then return 0; fi
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then
        __fvm_k=${__FV_FM_PO[$__fvm_an]}
        fv.fm._plCall "$__fvm_k" Source || RESULT=''
        fmuf_it=("${RESULT:-${__FV_FM_PT[$__fvm_an]}}")
        fv.fm._scr
        fv.fm._nm "${fmuf_it[0]##*/}" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 17 ))"
        __fvm_lb=$REPLY
        fv.fm._ufTest 0 "$__fvm_k" || return 0
    else
        fv.fm._ufSel "$__fvm_an" test || return 0
        for __fvm_k in "${!fmuf_it[@]}"; do fv.fm._ufOne "$__fvm_k" test || return 0; done
    fi
    if (( ${#fmuf_p[@]} )); then
        fv.fm._ufList
        fv.fm.errEnd Whole: "${#fmuf_it[@]}"
    elif (( ${#fmuf_it[@]} == 1 )); then fv.fm._msg -i 64 '%s is whole.' "$__fvm_lb"
    else fv.fm._msg -i 64 '%s are whole.' "$__fvm_lb"; fi
}

# fv.fm._ufTest K OBJECT [PLACE] — the archive K tested by its OBJECT, open; with PLACE `Can test` is asked before. A row
# when it is not whole. rc 1: the user's Esc
fv.fm._ufTest() {
    local __fvm_s=0
    if [[ -n ${3-} ]]; then fv.fm._plCall "$2" Can test "$3" || __fvm_s=$?; fi
    if (( ! __fvm_s )); then fv.fm._plCall "$2" Test || __fvm_s=$?; fi
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${RESULT:-no reason given}"; fi
    (( __fvm_s < 2 ))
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
    if (( __fvm_av >= 20 )); then __fvm_fl=(line); fi
    if (( __fvm_av >= 13 )); then __fvm_cl=(line); fi
    local -a __fvm_in=(item 'Insert ~n~ame' 'Ctrl+X p' '' cmFmNamesp ''
        item 'Insert mar~k~ed names' 'Ctrl+X t' '' cmFmNamest ''
        item "$__fvm_on" 'Ctrl+X Ctrl+P' '' cmFmOtherp ''
        item "$__fvm_im" 'Ctrl+X Ctrl+T' '' cmFmOthert '')
    if (( __fvm_av < 12 )); then __fvm_in=(sub '~I~nsert' "${__fvm_in[@]}" end); fi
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
    if (( __fvm_av >= 18 )); then
        __fvm_l+=(item 'Ne~w~ file' Shift+F4 kbShiftF4 cmFmNew '')
    fi
    __fvm_l+=(item '~C~opy' F5 kbF5 cmFmCopy ''
            item '~R~ename or move' F6 kbF6 cmFmRenMov '')
    if (( __fvm_av >= 18 )); then
        __fvm_l+=(item 'Re~n~ame' Shift+F6 kbShiftF6 cmFmRename ''
            item 'New ~f~older' F7 kbF7 cmFmMkdir ''
            item '~D~elete' F8 kbF8 cmFmDelete ''
            item 'Pac~k~...' Alt+F5 kbAltF5 cmFmPack ''
            item 'Un~p~ack...' Alt+F9 kbAltF9 cmFmUnpack ''
            item 'Test arc~h~ive' '' '' cmFmTest ''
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
                item 'Pac~k~...' Alt+F5 kbAltF5 cmFmPack ''
                item 'Un~p~ack...' Alt+F9 kbAltF9 cmFmUnpack ''
                item 'Test arc~h~ive' '' '' cmFmTest ''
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
            item '~P~laces shown before' Alt+Down '' cmFmPlaces ''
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
        cmFmRead[01]) fv.fm._again "${2: -1}" ;;
        cmFmDrive[01]) fv.fm._drive "${2: -1}" || : ;;
        cmFmSel[01i]) fv.fm._sel "$__fvm_an" "${2: -1}" ;;
        cmFmStat) fv.fm._stats "$__fvm_an" ;;
        cmFmTest) fv.fm._test ;;
        cmFmSwap) fv.fm._swap ;;
        cmFmSearch)
            # (the search's own start, as the key makes it)
            local FV_EV_WHAT=evKeyDown FV_EV_KEY=kbCtrlS FV_EV_CHAR=''
            fv.fm._qs "$1" ;;
        cmFmScreen) fv.app.showMainScreen || : ;;
        cmFmPlaces) fv.fm._recents "$__fvm_an" places ;;
        cmFmHist) fv.fm._recents "$__fvm_an" cmds ;;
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
        '  Enter                   into a folder or an archive; run a program'
        '  Ctrl+PgDn               into a folder, or an archive by its content'
        '  Ctrl+PgUp               up one folder'
        '  Backspace               up one folder (empty command line)'
        '  Ctrl+R                  read the folder again'
        '  Ctrl+U                  swap the panels'
        '  Ctrl+D                  the bookmarks: go to one, add this folder'
        '  Alt+Down                the places shown before: go to one'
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
        '  Alt+F5                  pack the entry, or the marked ones'
        '  Alt+F9                  unpack the archive, or the marked ones'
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
        '  Alt+H                   the commands typed (Tab: the next list)'
        ''
        'Menu and other'
        '  F1                      this list'
        '  F2                      the user menu (there is none yet)'
        '  F9                      the menu'
        '  Ctrl+O                  the main screen, until any key'
        '  F10, Alt+X              quit'
        ''
        'Good to know'
        '  A file named like an archive (.zip, .tar.gz ...) is never run by'
        '  Enter. Ctrl+PgDn on a file that is no archive: a box says so.'
        '  In an archive F3, F5 to F8 and Shift+F6 work, F4 does not yet.'
        '  F5 and F6 in a folder go into the archive of the other panel.'
        '  File, Test archive in the menu checks one.'
        '  mintty may not send Alt+F5 and Alt+F9: the menu File has them.'
        '  A copy of a hard-linked file is a separate file.'
        '  Delete is permanent.'
        '  A move to another disk compares names, kinds and sizes, not the'
        '  contents, before the originals are deleted.'
        '  F3 and F4 run the programs set in the menu Options, else'
        '  $PAGER or less, and $VISUAL, $EDITOR or vi.'
        "  The settings and the last folders are kept in"
        '  ~/.config/kfm/settings ($XDG_CONFIG_HOME/kfm/settings, or the'
        '  file KFM_SETTINGS names), the bookmarks in a second file beside'
        '  it, with the same name and .bookmarks after it. The folders each'
        '  panel has shown are in two more, .places.a and .places.b.')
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
    if ! tjob.isRunning && fv.fm._modal; then __fvm_e='Esc closes the box'; fi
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
    if tjob.isRunning; then __fvm_jr=1; fi
    fv.fm._cover
    fv.fm._appRead "$@" || return
    if (( ! __FV_FM_COVER )); then return 0; fi
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        if [ "$FV_EV_KEY" = kbF10 ] || [ "$FV_EV_KEY" = kbCtrlC ]; then __fvm_q=1; fi
    elif ! [[ $FV_EV_WHAT == evMouse* || ( $FV_EV_WHAT == evCommand && $FV_EV_COMMAND == cmPasteText ) ]]; then return 0; fi
    if (( __fvm_jr )) || tjob.isRunning; then __fvm_q=''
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
    if [ "$__fvm_m" != again ]; then __FV_FM_KF=('' '') __FV_FM_KA='' __FV_FM_KP=('' ''); fi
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
        if [ "${__fvm_k#*.}" = places ]; then
            if [ "$__fvm_m" != again ] && { [ "$__fvm_v" = a ] || [ "$__fvm_v" = b ]; }; then __FV_FM_KP[__fvm_n]=$__fvm_v; fi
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
    fv.fm._base 0
    fv.fm._cfgEnc "$REPLY"
    __fvm_t+=$__fvm_lt"left.folder=$REPLY"$'\n'"left.places=${__FV_FM_RCK[0]}"$'\n'
    fv.fm._base 1
    fv.fm._cfgEnc "$REPLY"
    __fvm_t+=$__fvm_rt"right.folder=$REPLY"$'\n'"right.places=${__FV_FM_RCK[1]}"$'\n'
    # (the header, the two folders, the two lists' letters and `active=` are six more lines)
    __fvm_c=$(( 256 - 6 - __fvm_c ))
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
    local REPLY __fvm_l __fvm_r
    fv.fm._base 0
    __fvm_l=$REPLY
    fv.fm._base 1
    __fvm_r=$REPLY
    fv.fm._kpFirst
    if [[ -z $__fvm_p ]] && [ "${__FV_FM_KF[0]}" = "$__fvm_l" ] && [ "${__FV_FM_KF[1]}" = "$__fvm_r" ] && [ "$__FV_FM_KA" = "$__fvm_w" ] && [ "$REPLY" = "${__FV_FM_RCK[0]}" ]; then return 0; fi
    fv.fm._cfgSave quiet || :
}

# fv.fm._kpFirst — REPLY = the letter of the left panel's list by the file's two
# (KP): b when they say b and a, else a (no key, a pair that makes no sense)
fv.fm._kpFirst() {
    REPLY=a
    if [ "${__FV_FM_KP[0]}" = b ] && [ "${__FV_FM_KP[1]}" = a ]; then REPLY=b; fi
}

# ---- bookmarks (stage B4, plan docs/dev/fm/bookmarks/PLAN.md §4) ------------------------
# fv.fm._place N — REPLY = panel N's place as text: its folder's path, in a
# plugin's panel `NAME:PLACE`. This and
# fv.fm._goPlace are all that a list of places (bookmarks, a history) knows of a
# panel
fv.fm._place() {
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then REPLY=${__FV_FM_PL[$1]}:${__FV_FM_PD[$1]-}; else REPLY=${__FV_FM_D[$1]}; fi
}

# fv.fm._goPlace N TEXT [ENTRY] — panel N goes to a place, the focus on ENTRY
# when it is shown there (also where the panel is already). `NAME:DATA` of a
# plugin in the registry (fv.fm._plName, on TEXT as it came): the panel's own
# object shows DATA when it serves it (Has, fv.fm._plGo), else a new one is
# opened (fv.fm._plOpen). `NAME:...` of a name no plugin has: a message that
# says so. Else an absolute path only (on the Windows runtimes
# `\` counts as `/`), any other text is a message. rc 1: the panel stays as it
# was, REPLY = why: `text` no full path, no such plugin, or DATA not one line of
# text, `plugin`
# the plugin did not come there (it said why; also the user's Esc), `gone` no
# folder there and its nearest parent that exists can be listed, `denied` every
# other case
fv.fm._goPlace() {
    local __fvm_p=$2 __fvm_e=${3-} __fvm_d __fvm_w=denied
    if fv.fm._plName "$2"; then
        __fvm_w=$REPLY __fvm_d=${2#*:}
        if ! fv.fm._plLine "$__fvm_d"; then
            fv.fm._msg 'Cannot go to %s: its place is not one line of text' "$__fvm_w"
            REPLY=text
            return 1
        fi
        fv.fm._place "$1"
        if [ "$2" = "$REPLY" ]; then
            if [[ -n $__fvm_e ]]; then fv.fm._pull "$1"; fv.fm._focus "$1" "$__fvm_e" || :; fi
            return 0
        fi
        local __fvm_h=1
        if [ "${__FV_FM_PL[$1]-}" = "$__fvm_w" ]; then
            __fvm_h=0
            fv.fm._plCall "${__FV_FM_PO[$1]}" Has "$__fvm_d" || __fvm_h=$?
        fi
        # (2, the user's Esc: nothing is opened)
        if (( __fvm_h == 2 )); then REPLY=plugin; return 1; fi
        if (( ! __fvm_h )); then
            fv.fm._plGo "$1" "$__fvm_d" "$__fvm_e" && return 0
        else
            fv.fm._plOpen "$1" "$__fvm_w" "$__fvm_d" "$__fvm_e" && return 0
        fi
        REPLY=plugin
        return 1
    fi
    # (a place written by a kfm that had the plugin; a drive is one letter)
    if [[ $2 == *:* ]] && fv.fm._nameOk "${2%%:*}"; then
        fv.fm._msg 'Cannot go to %s: this kfm has no plugin %s' "$2" "${2%%:*}"
        REPLY=text
        return 1
    fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_p=${__fvm_p//\\//}; fi
    if ! fv.fm._isAbs "$__fvm_p"; then
        fv.fm._msg 'Cannot go to %s: this is not the full path of a folder' "$2"
        REPLY=text
        return 1
    fi
    fv.fm._abs "$__fvm_p"
    __fvm_p=$REPLY
    fv.fm._place "$1"
    if [ "$__fvm_p" = "$REPLY" ] && [[ -d $__fvm_p ]]; then
        if [[ -n $__fvm_e ]]; then fv.fm._pull "$1"; fv.fm._focus "$1" "$__fvm_e" || :; fi
        return 0
    fi
    fv.fm._go "$1" "$__fvm_p" "$__fvm_e" && return 0
    if ! [[ -d $__fvm_p ]] && ! fv.fm._tooLong "$__fvm_p"; then
        __fvm_d=$__fvm_p
        until tpath.isRoot "$__fvm_d"; do
            __fvm_d=${__fvm_d%/*}
            fv.fm._abs "${__fvm_d:-/}"
            __fvm_d=$REPLY
            if [[ -e $__fvm_d ]]; then
                if [[ -d $__fvm_d && -r $__fvm_d && -x $__fvm_d ]]; then __fvm_w=gone; fi
                break
            fi
        done
    fi
    REPLY=$__fvm_w
    return 1
}

# fv.fm._isAbs PATH — rc 0: an absolute path (Windows runtimes: `C:/...` too)
fv.fm._isAbs() {
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    [[ $1 == /* || ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $1 == ["$__fvm_l"]:/* ]]
}

# fv.fm._beside SUFFIX — RESULT = the settings' name + SUFFIX, a file of kfm's
# beside them; '' while no session runs, with the settings off, and when they are
# no regular file (/dev/null)
fv.fm._beside() {
    RESULT=''
    if [[ -z $__FV_FM_CFG || -e $__FV_FM_CFG && ! -f $__FV_FM_CFG ]]; then return 0; fi
    RESULT=$__FV_FM_CFG$1
}

# fv.fm._nameOk [NAME] — rc 0: no NAME, or one that is a small letter and small
# letters or digits after it
fv.fm._nameOk() {
    local __fvm_l=abcdefghijklmnopqrstuvwxyz
    (( $# <= 1 )) || return 1
    (( $# )) || return 0
    # (`${1,,}`: under nocasematch the letters match capitals too)
    [[ $1 == ["$__fvm_l"]?* && $1 != *[!"$__fvm_l"0123456789]* ]] && [ "${1,,}" = "$1" ]
}

# fv.fm.bookmarkFile [NAME] — RESULT = the file of kfm's bookmarks, beside the
# settings: `SETTINGS.bookmarks`; of the list NAME (a plugin's own):
# `SETTINGS.bookmarks.NAME`. '' (a list for this session only) while no session
# runs, with the settings off, and when they are no regular file (/dev/null).
# rc 2: NAME is not a small letter and small letters or digits after it
fv.fm.bookmarkFile() {
    RESULT=''
    if ! fv.fm._nameOk "$@"; then
        kk.debug "Error: fv.fm.bookmarkFile: [NAME], NAME = [a-z][a-z0-9]+"
        return 2
    fi
    fv.fm._beside ".bookmarks${1+.$1}"
}

# fv.fm.recentFile NAME — RESULT = the file of a plugin's own list of recent
# things, `SETTINGS.recent.NAME`; '' and rc 2 as fv.fm.bookmarkFile. REPLY =
# `readonly` when the settings are read only, else '': a plugin makes its
# TRecentList so, as kfm its own (a member that answers in REPLY calls this
# before it sets REPLY)
fv.fm.recentFile() {
    RESULT='' REPLY=''
    if (( $# != 1 )) || ! fv.fm._nameOk "$1"; then
        kk.debug "Error: fv.fm.recentFile: NAME, NAME = [a-z][a-z0-9]+"
        return 2
    fi
    if [[ -n $__FV_FM_CFGRO ]]; then REPLY=readonly; fi
    fv.fm._beside ".recent.$1"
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
    # (a plugin's place is called by its title)
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then __fvm_t=${__FV_FM_PT[$1]-}
    elif tpath.isRoot "$__fvm_p"; then __fvm_t=$__fvm_p; fi
    local -n __fvm_d=${__fvm_w}_data
    "$__FV_FM_BK.Execute" "$FV_DESKTOP" "$(( __fvm_d[OriginX] + 1 ))" "$(( __fvm_d[OriginY] + 1 ))" "$__fvm_p" "$__fvm_t" || __fvm_s=$?
    if (( __fvm_s )); then return 0; fi
    fv.fm._goPlace "$1" "$RESULT" || :
}

# ---- places (stage H2, plan docs/dev/fm/plugins/PLAN.md §6) -----------------------------
# Each panel keeps the places it has shown: a TRecentList (kcl/trecentlist) by a
# letter, `a` or `b`, in a file beside the settings, `SETTINGS.places.a` / `.b`;
# Ctrl+U takes the letter with the folder. Alt+Down shows them (below). A place is
# recorded when it is left (fv.fm._go: fv.fm._rcLeft, thinned), at the first
# thing done in it (fv.fm._did: a mark, a command, F3 / F4, a job of F5 to F8)
# and at the session's end (fv.fm._rcEnd). A record is the place's text, with
# the entry that had the focus as its extra; a plugin's place has its title as
# the label

# fv.fm._rcObj N — REPLY = the object of panel N's list, made at the first need
# (read only settings: a read only list). rc 1: no session, or it cannot be made
# (then not tried again)
fv.fm._rcObj() {
    local __fvm_k=${__FV_FM_RCK[$1]} RESULT='' IFS=$' \t\n'
    local __kk_return_silent=1   # (kklass prints a method's RESULT in a subshell)
    REPLY=''
    [[ -n $__FV_FM_APP ]] || return 1
    if [ "${__FV_FM_RCO[$__fvm_k]}" = - ]; then return 1; fi
    if [[ -z ${__FV_FM_RCO[$__fvm_k]} ]]; then
        fv.fm._beside ".places.$__fvm_k"
        if ! fv.views._newReserved '' "fmplaces$__fvm_k" TRecentList "$RESULT" ${__FV_FM_CFGRO:+readonly} >/dev/null 2>&1; then
            __FV_FM_RCO[$__fvm_k]=-
            return 1
        fi
        __FV_FM_RCO[$__fvm_k]=$RESULT
    fi
    REPLY=${__FV_FM_RCO[$__fvm_k]}
}

# fv.fm._rcAdd N TEXT ENTRY [LABEL] — the place TEXT, its focus on ENTRY, is the
# newest of panel N's list, shown as LABEL: cut to 200 characters, and by bytes
# so far that place, label and entry fit the class's record (the class would drop
# the entry first); where place and entry alone do not fit, so far that place and
# label do. What keeps a list from its file is not told here
fv.fm._rcAdd() {
    local __fvm_al=${4-} RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    fv.fm._rcObj "$1" || return 0
    local __fvm_o=$REPLY
    __fvm_al=${__fvm_al:0:200}
    # (a label equal to the place is written empty: nothing to cut)
    if [[ -n $__fvm_al ]] && ! [ "$__fvm_al" = "$2" ]; then
        fv.fm._rcCut "$2" "$__fvm_al" "$3"
        __fvm_al=$REPLY
    fi
    "$__fvm_o.Add" "$2" "$__fvm_al" "$3" >/dev/null 2>&1 || :
}

# fv.fm._rcBytes TEXT — RESULT = the bytes TEXT takes in a list's file
# (tlinefile's escapes). printf's width counts bytes in every locale, a readonly
# LC_ALL too; a text of 4000 bytes or more: 4000
fv.fm._rcBytes() {
    local __fvm_p
    tlinefile._enc "$1"
    printf -v __fvm_p '%4000s' "$REPLY"
    RESULT=$(( 4000 - ${#__fvm_p} + ${#REPLY} ))
}

# fv.fm._rcCut VALUE LABEL ENTRY — REPLY = LABEL cut at its end, by whole
# characters, to what a record of TRecentList has room for
fv.fm._rcCut() {
    local __fvm_l=$2 __fvm_room __fvm_v __fvm_k __fvm_two=$'\xc3\xa9' RESULT=''
    # (the record between its two LFs, less its two TABs)
    fv.fm._rcBytes "$1"
    __fvm_v=$RESULT
    fv.fm._rcBytes "$3"
    __fvm_room=$(( ${__TRL_LEN:-900} - 4 - __fvm_v - RESULT ))
    if (( __fvm_room < 0 )); then __fvm_room=$(( ${__TRL_LEN:-900} - 4 - __fvm_v )); fi
    while [[ -n $__fvm_l ]]; do
        fv.fm._rcBytes "$__fvm_l"
        if (( RESULT <= __fvm_room )); then break; fi
        # (no character takes more than 4 bytes, so this is never too many)
        __fvm_k=$(( ${#__fvm_l} - (RESULT - __fvm_room + 3) / 4 ))
        if (( __fvm_k < 0 )); then __fvm_k=0; fi
        # (a shell that counts bytes: not inside a character)
        if (( ${#__fvm_two} == 2 )); then
            while (( __fvm_k > 0 )) && [[ ${__fvm_l:__fvm_k:1} == [$'\x80'-$'\xbf'] ]]; do
                __fvm_k=$(( __fvm_k - 1 ))
            done
        fi
        __fvm_l=${__fvm_l:0:__fvm_k}
    done
    REPLY=$__fvm_l
}

# fv.fm._rcAt N — REPLY = the name in panel N's focused row, '' for `..` and
# for no row
fv.fm._rcAt() {
    local -n __fvm_ro=__FMFV_${1}_ord __fvm_rn=__FMFV_${1}_dn
    local __fvm_f __fvm_e
    fv.fm._pull "$1"
    REPLY=''
    __fvm_f=$(( ${__FV_FM_FOC[$1]:-0} ))
    __fvm_e=${__fvm_ro[__fvm_f]-}
    if [[ -n $__fvm_e ]] && ! fv.fm._isUp "$1" "$__fvm_e"; then REPLY=${__fvm_rn[__fvm_f]-}; fi
}

# fv.fm._did N — something is done in the place panel N shows: at the first
# time it is recorded at once, a plugin's place with its title. Not without a
# session, nor for a folder that could not be listed
fv.fm._did() {
    if [ "${__FV_FM_RCD[$1]}" = 1 ] || [[ -z $__FV_FM_APP ]] || [ "${__FV_FM_INC[$1]-}" = 2 ]; then return 0; fi
    __FV_FM_RCD[$1]=1
    local __fvm_e REPLY
    fv.fm._rcAt "$1"
    __fvm_e=$REPLY
    fv.fm._place "$1"
    fv.fm._rcAdd "$1" "$REPLY" "$__fvm_e" "${__FV_FM_PT[$1]-}"
}

# fv.fm._rcBelow A B — rc 0: the place B lies below the place A, by the two
# texts, letter for letter (on the Windows runtimes `//host/x` is not below `/`)
fv.fm._rcBelow() {
    local __fvm_p=${1%/}/
    (( ${#2} > ${#__fvm_p} )) && [ "${2:0:${#__fvm_p}}" = "$__fvm_p" ] || return 1
    if [[ $__fvm_p == / && $2 == //* && ( $OSTYPE == cygwin* || $OSTYPE == msys* ) ]]; then return 1; fi
}

# fv.fm._rcWay OLD NEW — REPLY = the way from the place OLD to NEW: down, up,
# else jump
fv.fm._rcWay() {
    REPLY=jump
    if fv.fm._rcBelow "$1" "$2"; then REPLY=down
    elif fv.fm._rcBelow "$2" "$1"; then REPLY=up; fi
}

# fv.fm._rcLeft N OLD ENTRY [LABEL [WAY]] — panel N has left OLD, its focus on
# ENTRY and LABEL its title ('' for a folder), for the place it shows now, by WAY
# (down, up, jump; '': told by the two texts, fv.fm._rcWay, as for folders). OLD
# is recorded when something was done there, or it is left by a jump, or left
# upwards after the panel came to it by `down` or `jump` (PLAN §6.2); in every
# case it is held for the first row
fv.fm._rcLeft() {
    local REPLY=${5-}
    if [[ -z $REPLY ]]; then
        fv.fm._place "$1"
        fv.fm._rcWay "$2" "$REPLY"
    fi
    if [ "${__FV_FM_RCD[$1]}" = 1 ] || [ "$REPLY" = jump ] || { [ "$REPLY" = up ] && ! [ "${__FV_FM_RCW[$1]}" = up ]; }; then
        fv.fm._rcAdd "$1" "$2" "$3" "${4-}"
    fi
    __FV_FM_RCP[$1]=$2 __FV_FM_RCE[$1]=$3 __FV_FM_RCL[$1]=${4-} __FV_FM_RCW[$1]=$REPLY __FV_FM_RCD[$1]=''
}

# fv.fm._rcRows N ARRAY — ARRAY = value, label, extra of each row of panel N's
# places, RESULT = the rows: the place shown just before, then the list without
# it; the place shown now is never a row. A row's label is its text, a plugin's
# place (`NAME:...`, whether kfm has that plugin or not) its title: a label of
# the file counts for no other value. rc 0 also without a list
fv.fm._rcRows() {
    local -n __fvm_ra=$2
    local __fvm_c __fvm_h __fvm_i __fvm_j=0 __fvm_t REPLY IFS=$' \t\n' __kk_return_silent=1
    local -a __fvm_rl=()
    __fvm_ra=()
    fv.fm._place "$1"
    __fvm_c=$REPLY __fvm_h=${__FV_FM_RCP[$1]}
    if [[ -n $__fvm_h ]] && ! [ "$__fvm_h" = "$__fvm_c" ]; then
        __fvm_ra[0]=$__fvm_h
        __fvm_ra[1]=${__FV_FM_RCL[$1]:-$__fvm_h}
        __fvm_ra[2]=${__FV_FM_RCE[$1]}
        __fvm_j=3
    fi
    if fv.fm._rcObj "$1"; then "$REPLY.List" __fvm_rl >/dev/null 2>&1 || :; fi
    for (( __fvm_i = 0; __fvm_i + 2 < ${#__fvm_rl[@]}; __fvm_i += 3 )); do
        if [ "${__fvm_rl[__fvm_i]}" = "$__fvm_c" ] || [ "${__fvm_rl[__fvm_i]}" = "$__fvm_h" ]; then continue; fi
        __fvm_t=${__fvm_rl[__fvm_i]}
        __fvm_ra[__fvm_j]=$__fvm_t
        __fvm_ra[__fvm_j + 1]=$__fvm_t
        if [[ $__fvm_t == *:* ]] && fv.fm._nameOk "${__fvm_t%%:*}"; then __fvm_ra[__fvm_j + 1]=${__fvm_rl[__fvm_i + 1]}; fi
        __fvm_ra[__fvm_j + 2]=${__fvm_rl[__fvm_i + 2]}
        __fvm_j=$(( __fvm_j + 3 ))
    done
    RESULT=$(( __fvm_j / 3 ))
}

# fv.fm._rcEnd — the session's end: each panel's place recorded, unless the
# lists have no file or are read only; the lists closed
fv.fm._rcEnd() {
    local __fvm_i __fvm_e __fvm_o RESULT='' REPLY IFS=$' \t\n' __kk_return_silent=1
    fv.fm._beside .places
    if [[ -n $RESULT && -z $__FV_FM_CFGRO ]]; then
        for __fvm_i in 0 1; do
            fv.fm._rcAt "$__fvm_i"
            __fvm_e=$REPLY
            fv.fm._place "$__fvm_i"
            fv.fm._rcAdd "$__fvm_i" "$REPLY" "$__fvm_e" "${__FV_FM_PT[__fvm_i]-}"
        done
    fi
    for __fvm_i in a b; do
        __fvm_o=${__FV_FM_RCO[$__fvm_i]}
        if [[ -n $__fvm_o ]] && ! [ "$__fvm_o" = - ]; then "$__fvm_o.Close" >/dev/null 2>&1 || :; fi
    done
}

# ---- the window of the places and of the commands (stage H3, PLAN §6.3) ----------------
# fv.fm._rcWhy N — REPLY = one line on why panel N's places are not kept, ''
# when they are or when the user asked for that (read only settings, settings
# off). The list is loaded by this; its `reason` is looked at before and after,
# for the first load forgets what an Add before it has found
fv.fm._rcWhy() {
    local __fvm_o __fvm_b __fvm_a RESULT='' IFS=$' \t\n' __kk_return_silent=1
    local -a __fvm_rl=()
    fv.fm._rcObj "$1" || { REPLY=''; return 0; }
    __fvm_o=$REPLY
    local -n __fvm_od=${__fvm_o}_data
    __fvm_b=${__fvm_od[reason]-}
    "$__fvm_o.List" __fvm_rl >/dev/null 2>&1 || :
    __fvm_a=${__fvm_od[reason]-}
    fv.fm._rcNote "$__fvm_b" "$__fvm_a"
}

# fv.fm._rcNote BEFORE AFTER — REPLY = the line under a list for a TRecentList's
# `reason`, as it was before its List and after it; '' when there is nothing to
# say. Nothing is called
fv.fm._rcNote() {
    local __fvm_a=${2-}
    if [ "$__fvm_a" = none ]; then __fvm_a=${1-}; fi
    case $__fvm_a in
        foreign) REPLY='the file is not a list of kfm' ;;
        unreadable) REPLY='the file cannot be read' ;;
        notfile) REPLY='not a regular file' ;;
        readonly) REPLY='the file is read only'
            if [[ -n $__FV_FM_CFGRO ]]; then REPLY=''; fi ;;
        folder) REPLY='its folder cannot be made' ;;
        write) REPLY='the file cannot be written' ;;
        *) REPLY='' ;;
    esac
    if [[ -n $REPLY ]]; then REPLY="Not saved: $REPLY"; fi
}

# fv.fm._rcForget N PLACE — PLACE goes out of panel N's list, and is not held
# for the first row any more
fv.fm._rcForget() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    if [ "${__FV_FM_RCP[$1]}" = "$2" ]; then __FV_FM_RCP[$1]='' __FV_FM_RCE[$1]='' __FV_FM_RCL[$1]=''; fi
    fv.fm._rcObj "$1" || return 0
    "$REPLY.Remove" "$2" >/dev/null 2>&1 || :
}

# fv.fm._cmForget TEXT — TEXT goes out of the commands (Alt+P starts again at
# the newest: the numbers have moved)
fv.fm._cmForget() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    __FV_FM_HI=-1
    [[ -n $__FV_FM_CH ]] || return 0
    "$__FV_FM_CH.Remove" "$1" >/dev/null 2>&1 || :
}

# fv.fm._plLists N — the lists of its own that the plugin of panel N has (its
# `Lists`), into the caller's array __fvm_ls: NAME OBJECT ...; files: none, no
# call. The member fills a global of kfm's, so that no local of kfm's stands
# before its nameref. A pair is taken when the name is one line and not empty,
# no pair before it has that name, and OBJECT is a name whose List and Remove are
# functions; others are left out, an odd last element too. An error in the
# plugin (rc not 0): none, and no box, for the key has to open the places
fv.fm._plLists() {
    __fvm_ls=()
    [[ -n ${__FV_FM_PL[$1]-} ]] || return 0
    local -
    set +u
    local __fvm_s=0 __fvm_i __fvm_k __fvm_g __fvm_o RESULT='' REPLY='' IFS=$' \t\n'
    local __kk_return_silent=1
    local __fvm_abc=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_
    local -a __fvm_a=() __fvm_seen=()
    unset __FMPL_lists
    declare -ga __FMPL_lists=()
    fv.fm._plCall "${__FV_FM_PO[$1]}" Lists __FMPL_lists || __fvm_s=$?
    if (( ! __fvm_s )); then __fvm_a=("${__FMPL_lists[@]}"); fi
    unset __FMPL_lists
    __fvm_ls=()
    for (( __fvm_i = 0; __fvm_i + 1 < ${#__fvm_a[@]}; __fvm_i += 2 )); do
        __fvm_g=${__fvm_a[__fvm_i]} __fvm_o=${__fvm_a[__fvm_i + 1]}
        for __fvm_k in "${__fvm_seen[@]}"; do
            if [ "$__fvm_k" = "$__fvm_g" ]; then continue 2; fi
        done
        __fvm_seen+=("$__fvm_g")
        [[ -n $__fvm_g ]] && fv.fm._plLine "$__fvm_g" || continue
        [[ $__fvm_o == ["$__fvm_abc"]* && $__fvm_o != *[!"$__fvm_abc"0123456789]* ]] || continue
        declare -F -- "$__fvm_o.List" >/dev/null && declare -F -- "$__fvm_o.Remove" >/dev/null || continue
        __fvm_ls+=("$__fvm_g" "$__fvm_o")
    done
    return 0
}

# fv.fm._plRows OBJECT — the caller's __fvm_rw = the rows of OBJECT's List (value,
# label, extra each), by one call through fv.fm._plCall into a global of kfm's;
# none when it fails, or gives an array with holes or no whole number of rows
fv.fm._plRows() {
    local -
    set +u
    local __fvm_s=0 RESULT='' REPLY='' IFS=$' \t\n'
    local __kk_return_silent=1
    unset __FMPL_rows
    declare -ga __FMPL_rows=()
    fv.fm._plCall "$1" List __FMPL_rows || __fvm_s=$?
    local __fvm_c=${#__FMPL_rows[@]} __fvm_k="${!__FMPL_rows[*]}"
    __fvm_rw=()
    if (( ! __fvm_s && __fvm_c && __fvm_c % 3 == 0 )) && [[ ${__fvm_k##* } == "$(( __fvm_c - 1 ))" ]]; then
        __fvm_rw=("${__FMPL_rows[@]}")
    fi
    unset __FMPL_rows
}

# fv.fm._plReason OBJECT — REPLY = OBJECT's `reason` (a TRecentList's), '' when it
# has none. rc 0. Only an associative array is read: of any other variable
# `reason` would be arithmetic, which runs what a variable of that name holds
fv.fm._plReason() {
    local -
    set +u
    local -n __fvm_od=${1}_data
    REPLY=''
    if [[ ${__fvm_od[@]@a} == A* ]]; then REPLY=${__fvm_od[reason]-}; fi
}

# fv.fm._plForget OBJECT VALUE — Del in a plugin's list: the record goes, by
# OBJECT's Remove; rc 0 always
fv.fm._plForget() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    fv.fm._plCall "$1" Remove "$2" || :
}

# fv.fm._recents N WHAT — the window over panel N with a list, and Tab to the
# next one, round: the lists of the panel's plugin (fv.fm._plLists, asked once),
# the places, the commands. WHAT `places` begins at the first of these, `cmds` at
# the commands. A place is gone to, the focus on the entry it was left on; one
# that is gone can be taken out of the list. A command is put on the line, not
# run. A row of a plugin's list goes to the plugin (Pick), the window closed
fv.fm._recents() {
    local __fvm_n=$1 __fvm_i=0 __fvm_k __fvm_s __fvm_v __fvm_e __fvm_o __fvm_b __fvm_rcut __fvm_sw __fvm_sh RESULT='' REPLY=''
    local -a __fvm_rdel=() __fvm_ls=()
    local -a __fvm_rw=()
    fv.fm._plLists "$__fvm_n"
    # (the round: the plugin's lists 0 ... k-1, the places k, the commands k+1)
    __fvm_k=$(( ${#__fvm_ls[@]} / 2 ))
    if [ "$2" = cmds ]; then __fvm_i=$(( __fvm_k + 1 )); fi
    while :; do
        __fvm_s=0
        if (( __fvm_i < __fvm_k )); then
            __fvm_o=${__fvm_ls[2 * __fvm_i + 1]}
            fv.fm._plReason "$__fvm_o"
            __fvm_b=$REPLY
            fv.fm._plRows "$__fvm_o"
            fv.fm._plReason "$__fvm_o"
            fv.fm._rcNote "$__fvm_b" "$REPLY"
            __fvm_rcut=fv.fm._nm __fvm_rdel=(fv.fm._plForget "$__fvm_o")
            fv.fm._rbox "$__fvm_n" "${__fvm_ls[2 * __fvm_i]}" 'No entries yet' __fvm_rw "$REPLY" || __fvm_s=$?
        elif (( __fvm_i == __fvm_k )); then
            fv.fm._rcWhy "$__fvm_n"
            __fvm_e=$REPLY
            fv.fm._rcRows "$__fvm_n" __fvm_rw
            __fvm_rcut=fv.fm._nmid __fvm_rdel=(fv.fm._rcForget "$__fvm_n")
            fv.fm._rbox "$__fvm_n" Places 'No places yet' __fvm_rw "$__fvm_e" || __fvm_s=$?
        else
            fv.fm._cmRows __fvm_rw
            __fvm_rcut=fv.fm._nm __fvm_rdel=(fv.fm._cmForget)
            fv.fm._rbox "$__fvm_n" Commands 'No commands yet' __fvm_rw || __fvm_s=$?
        fi
        if (( __fvm_s != 3 )); then break; fi
        __fvm_i=$(( (__fvm_i + 1) % (__fvm_k + 2) ))
    done
    if (( __fvm_s )); then return 0; fi
    __fvm_v=${__fvm_rw[3 * RESULT]} __fvm_e=${__fvm_rw[3 * RESULT + 2]}
    if (( __fvm_i < __fvm_k )); then
        __fvm_s=0
        # (Pick may leave the panel: the name is gone then)
        __fvm_b=${__FV_FM_PL[__fvm_n]}
        fv.fm._plCall "${__FV_FM_PO[__fvm_n]}" Pick "${__fvm_ls[2 * __fvm_i]}" "$__fvm_v" || __fvm_s=$?
        if (( __fvm_s == 1 )) && [[ -n $RESULT ]]; then
            fv.fm._msg 'Cannot use this entry in %s: %s' "$__fvm_b" "$RESULT"
        fi
        return 0
    fi
    if (( __fvm_i > __fvm_k )); then
        __FV_FM_HI=-1
        fv.fm._clSet "$__fvm_v"
        return 0
    fi
    REPLY=''
    fv.fm._goPlace "$__fvm_n" "$__fvm_v" "$__fvm_e" && return 0
    if ! [ "$REPLY" = gone ]; then return 0; fi
    fv.fm._scr
    fv.fm._nmid "$__fvm_v" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 14 ))"
    if fv.fm._ask Places "Remove $REPLY from the list?"; then fv.fm._rcForget "$__fvm_n" "$__fvm_v"; fi
}

# fv.fm._rbox N TITLE EMPTY ROWS [NOTE] — a list to choose from, over panel N:
# under its window's title row, as wide as it (38 cells at least, moved left
# where that does not fit), 1 to 16 rows. ROWS: an array of value, label, extra;
# a row shows the label, cut by the function __fvm_rcut of the caller (unset:
# fv.fm._nm). Typed text: only the rows whose label holds it, case apart. Del:
# the row goes, its value given to the caller's command __fvm_rdel[] (unset or
# empty: Del does nothing). NOTE: one row under the list. rc 0: RESULT = the chosen record's index; 1: nothing
# chosen; 3: Tab, the next list
fv.fm._rbox() {
    local -n __fvm_rx=$4
    local __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y __fvm_h __fvm_d __fvm_b __fvm_i __fvm_l __fvm_t
    local __fvm_rn=$1 __fvm_rt=$2 __fvm_re=$3 __fvm_rq='' __fvm_rv='' __fvm_o=0 __fvm_c=${__fvm_rcut:-fv.fm._nm}
    local -a __fvm_rs=() __fvm_rk=() __fvm_rm=()
    fv.fm._scr
    local -n __fvm_wd=${__FV_FM_W[__fvm_rn]}_data
    __fvm_x=${__fvm_wd[OriginX]:-0} __fvm_y=$(( ${__fvm_wd[OriginY]:-0} + 1 )) __fvm_w=${__fvm_wd[SizeX]:-0}
    if (( __fvm_w < 38 )); then __fvm_w=38; fi
    if (( __fvm_w > __fvm_sw )); then __fvm_w=$__fvm_sw; fi
    if (( __fvm_x + __fvm_w > __fvm_sw )); then __fvm_x=$(( __fvm_sw - __fvm_w )); fi
    __fvm_h=$(( ${#__fvm_rx[@]} / 3 ))
    if (( __fvm_h < 1 )); then __fvm_h=1; elif (( __fvm_h > 16 )); then __fvm_h=16; fi
    __fvm_l=0
    if [[ -n ${5-} ]]; then __fvm_l=1; fi
    __fvm_h=$(( __fvm_h + 2 + __fvm_l ))
    if (( __fvm_y + __fvm_h > __fvm_sh )); then __fvm_h=$(( __fvm_sh - __fvm_y )); fi
    # (each row's text and its label for the search, made once)
    for (( __fvm_i = 0; __fvm_i + 2 < ${#__fvm_rx[@]}; __fvm_i += 3 )); do
        __fvm_t=${__fvm_rx[__fvm_i + 1]}
        "$__fvm_c" "$__fvm_t" "$(( __fvm_w - 3 ))"
        __fvm_rs+=("$REPLY")
        __fvm_rk+=("${__fvm_t,,}")
    done
    fv.fm._rbFill
    fv.views._newReserved "$FV_DESKTOP" fmrec TFmRecent "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_rt" || return 1
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" bar TScrollBar "$(( __fvm_w - 1 ))" 1 "$__fvm_w" "$(( __fvm_h - 1 - __fvm_l ))" || :
    __fvm_b=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fv.views._newReserved "$__fvm_d" list TListBox 1 1 "$(( __fvm_w - 1 ))" "$(( __fvm_h - 1 - __fvm_l ))" 1 "$__fvm_b" || :
    __fvm_rv=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_rv" || :
    fv.dialogs.newList "$__fvm_rv" __FMFV_rb || :
    if (( __fvm_l )); then
        fv.fm._nm "$5" "$(( __fvm_w - 5 ))"
        fv.views._newReserved "$__fvm_d" note TStaticText 2 "$(( __fvm_h - 2 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_h - 1 ))" "$REPLY" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    fi
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_t=${RESULT-}
    # (the row chosen in the list shown, then the record it stands for)
    if [ "$__fvm_t" = cmOK ]; then
        local -n __fvm_vd=${__fvm_rv}_data
        __fvm_o=${__fvm_rm[${__fvm_vd[Focused]:-0}]}
    fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    case $__fvm_t in
        cmOK) RESULT=$__fvm_o; return 0 ;;
        cmFmNext) return 3 ;;
    esac
    return 1
}

# fv.fm._rbFill — the box's list, __FMFV_rb, for the typed text __fvm_rq; rm
# takes a row to its record. No record holds the text: rc 1, the list as it was
# (no record at all: the line EMPTY)
fv.fm._rbFill() {
    local __fvm_i __fvm_q=${__fvm_rq,,}
    local -a __fvm_a=() __fvm_m=()
    for __fvm_i in ${__fvm_rs[@]+"${!__fvm_rs[@]}"}; do
        [[ ${__fvm_rk[__fvm_i]} == *"$__fvm_q"* ]] || continue
        __fvm_a+=("${__fvm_rs[__fvm_i]}")
        __fvm_m+=("$__fvm_i")
    done
    if (( ! ${#__fvm_m[@]} )); then
        if (( ${#__fvm_rs[@]} )) || [[ -n $__fvm_q ]]; then return 1; fi
        __fvm_a=("$__fvm_re")
    fi
    __FMFV_rb=(${__fvm_a[@]+"${__fvm_a[@]}"})
    __fvm_rm=(${__fvm_m[@]+"${__fvm_m[@]}"})
}

# fv.fm._rbText D TEXT — the typed text becomes TEXT, unless no row holds it:
# the focus on the first row
fv.fm._rbText() {
    local __fvm_o=$__fvm_rq
    __fvm_rq=$2
    if ! fv.fm._rbFill; then __fvm_rq=$__fvm_o; return 0; fi
    fv.fm._rbShow "$1" 0 0
}

# fv.fm._rbDel D — Del: the record of the row goes, the focus on the next one
# (the last row: the one before). No row left that holds the typed text: the
# text goes too, the other rows come back
fv.fm._rbDel() {
    local -n __fvm_ld=${__fvm_rv}_data
    local __fvm_f=${__fvm_ld[Focused]:-0} __fvm_p=${__fvm_ld[TopItem]:-0} __fvm_o
    if (( ! ${#__fvm_rm[@]} )) || [[ -z ${__fvm_rdel[*]-} ]]; then return 0; fi
    __fvm_o=${__fvm_rm[__fvm_f]}
    "${__fvm_rdel[@]}" "${__fvm_rx[3 * __fvm_o]}"
    unset "__fvm_rs[$__fvm_o]" "__fvm_rk[$__fvm_o]"
    if (( ! ${#__fvm_rs[@]} )); then __fvm_rq=''; fi
    if ! fv.fm._rbFill; then __fvm_rq='' __fvm_f=0 __fvm_p=0; fv.fm._rbFill || :; fi
    if (( __fvm_f >= ${#__FMFV_rb[@]} )); then __fvm_f=$(( ${#__FMFV_rb[@]} - 1 )); fi
    fv.fm._rbShow "$1" "$__fvm_f" "$__fvm_p"
}

# fv.fm._rbShow D FOCUSED TOP — the box drawn with the list as it is now; the
# title `Places: TEXT` (too long: its end)
fv.fm._rbShow() {
    local __fvm_t=$__fvm_rt
    local -n __fvm_dd=${1}_data __fvm_ld=${__fvm_rv}_data
    if [[ -n $__fvm_rq ]]; then __fvm_t+=": $__fvm_rq"; fi
    fv.fm._lcut "$__fvm_t" "$(( ${__fvm_dd[SizeX]:-0} - 16 ))"
    __fvm_dd[Title]=$REPLY
    __fvm_ld[Focused]=$2 __fvm_ld[TopItem]=$3
    fv.views._lvSetRange "$__fvm_rv" "${#__FMFV_rb[@]}"
    fv.views.drawView "$1" || :
}

# TFmRecent.HandleEvent — the window's keys before its list gets them: a
# character and Backspace change the typed text, Enter and a double click take
# the row, Del forgets it, Tab the next list, Esc and Ctrl+C nothing; the cursor keys are the
# list's, every other key does nothing
fv.fm._rbEvent() {
    local __fvm_c=''
    local -n __fvm_ld=${__fvm_rv}_data
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        case $FV_EV_KEY in
            kbUp) fv.dialogs._dlgEvent "$@"; return ;;
            kbDown) fv.dialogs._dlgEvent "$@"; return ;;
            kbPgUp) fv.dialogs._dlgEvent "$@"; return ;;
            kbPgDn) fv.dialogs._dlgEvent "$@"; return ;;
            kbHome) fv.dialogs._dlgEvent "$@"; return ;;
            kbEnd) fv.dialogs._dlgEvent "$@"; return ;;
            kbEnter) __fvm_c=cmOK ;;
            kbTab) __fvm_c=cmFmNext ;;
            kbEsc) __fvm_c=cmCancel ;;
            kbCtrlC) __fvm_c=cmCancel ;;
            kbChar) fv.fm._rbText "$1" "$__fvm_rq$FV_EV_CHAR" ;;
            kbBack) if [[ -n $__fvm_rq ]]; then fv.fm._rbText "$1" "${__fvm_rq%?}"; fi ;;
            kbDel) fv.fm._rbDel "$1" ;;
        esac
        fv.views.clearEvent "$1"
    elif [ "$FV_EV_WHAT" = evBroadcast ] && [ "${FV_EV_COMMAND-}" = cmListItemSelected ]; then
        __fvm_c=cmOK
        fv.views.clearEvent "$1"
    else
        # (a double click below the last row is none on a row: TListViewer would
        # take the last one)
        if [ "$FV_EV_WHAT" = evMouseDown ] && [ "${FV_EV_MOUSE_DOUBLE:-0}" = 1 ]; then
            # (the cell of the press inside the list)
            local __fvm_x=$(( FV_EV_MOUSE_X - __FV_VW_AX[$__fvm_rv] )) __fvm_y=$(( FV_EV_MOUSE_Y - __FV_VW_AY[$__fvm_rv] ))
            if (( __fvm_x >= 0 )) && (( __fvm_x < __fvm_ld[SizeX] )) && (( __fvm_y < __fvm_ld[SizeY] )) && (( __fvm_y >= __fvm_ld[Range] - __fvm_ld[TopItem] )); then
                fv.views.clearEvent "$1"
                return 0
            fi
        fi
        fv.dialogs._dlgEvent "$@"
        return
    fi
    if [[ -n $__fvm_c ]]; then
        # (the line EMPTY is no row to take)
        if [ "$__fvm_c" = cmOK ] && (( ! ${#__fvm_rm[@]} )); then __fvm_c=cmCancel; fi
        fv.views._virt "$1" EndModal "$__fvm_c" || :
    fi
    return 0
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
    __FV_FM_COVER=0 __FV_FM_CVK='' __FV_FM_MOFF=0 __FV_FM_IDL=0 __FV_FM_BK='' __FV_FM_CH='' __FV_FM_PRV='' __FV_FM_PRC='' __FV_FM_PRW=''
    fv.fm._kpFirst
    __FV_FM_RCK=(a b) __FV_FM_RCW=(jump jump) __FV_FM_RCD=('' '') __FV_FM_RCP=('' '') __FV_FM_RCE=('' '') __FV_FM_RCL=('' '') __FV_FM_RCO=([a]='' [b]='')
    if [ "$REPLY" = b ]; then __FV_FM_RCK=(b a); fi
    __FV_FM_PL=('' '') __FV_FM_PO=('' '') __FV_FM_PD=('' '') __FV_FM_PT=('' '') __FV_FM_BASE=('' '')
    __FV_FM_SRP=() __FV_FM_SRK=() __FV_FM_SRO=()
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
            fv.fm._rcEnd
            fv.fm._cfgEnd
        elif (( ! __fvm_rc )); then
            if [[ -n $__FV_FM_PRM ]]; then "$__FV_FM_PRM.delete" || :; fi
            fv.fm._say 'cannot build the panels'
            __fvm_rc=255
        fi
        # (the plugins' objects, after the places and the settings are written: both
        # ask for what a panel shows)
        for __fvm_t in ${__FV_FM_PLO[@]+"${!__FV_FM_PLO[@]}"}; do fv.fm._plClose "$__fvm_t"; done
        if [[ -n $__FV_FM_BK ]]; then local IFS=$' \t\n'; "$__FV_FM_BK.delete" || :; fi
        if [[ -n $__FV_FM_CH ]]; then local IFS=$' \t\n'; "$__FV_FM_CH.delete" || :; fi
        for __fvm_t in a b; do
            __fvm_v=${__FV_FM_RCO[$__fvm_t]}
            if [[ -n $__fvm_v ]] && ! [ "$__fvm_v" = - ]; then local IFS=$' \t\n'; "$__fvm_v.delete" || :; fi
        done
        __FV_FM_RCO=([a]='' [b]='')
        "$__FV_FM_APP.delete" || :
        if (( __fvm_rc == 254 )); then fv.fm._say "cannot write the cwd file '$__FV_FM_CWF'"; __fvm_rc=255; fi
        if (( __fvm_eof && ! __fvm_rc )); then __fvm_rc=255; fi
    else
        fv.fm._say "no terminal (${FV_TTY:-/dev/tty})"
        __fvm_rc=255
    fi
    __FV_FM_APP='' __FV_FM_CMD='' __FV_FM_PRM='' __FV_FM_PK='' __FV_FM_CWF='' __FV_FM_CFG='' __FV_FM_BK='' __FV_FM_CH='' __FV_FM_PRV='' __FV_FM_W=() __FV_FM_P=() __FV_FM_H=() __FV_FM_S=()
    __FV_FM_PL=('' '') __FV_FM_PO=('' '') __FV_FM_PD=('' '') __FV_FM_PT=('' '') __FV_FM_BASE=('' '')
    if [[ -n $__fvm_kfd ]]; then exec {__fvm_kfd}<&- {__fvm_ofd}>&-; fi
    if [[ -n $__FV_FM_TF ]]; then fv.fm._tmark exit; __FV_FM_TF=''; fi
    return "$__fvm_rc"
}
