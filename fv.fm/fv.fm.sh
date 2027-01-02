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
# The unit is this file and five parts, which it loads below; a part is a unit
# for the loader only, the functions are `fv.fm.*` in all of them:
#   fv.fm.sh        the state, the classes, the panels, the screen, fv.fm.main
#   fv.fm.panel.sh  the panel model, details, the painter, navigation,
#                   selection, counting, quick search, the command line, F3 / F4
#   fv.fm.ops.sh    path checks, F7 and F8's questions, the jobs, verify and
#                   errors, delete
#   fv.fm.copy.sh   copy, long names, conflicts, move and rename
#   fv.fm.plug.sh   plugins, the gate (the panel's keys and the menu's commands
#                   go through it: fv.fm._pAct), F5 out of a plugin, whole
#                   archives
#   fv.fm.box.sh    the menu, the key list, the settings, bookmarks, places
# `"delete" below` in a comment is the section of that title, here or in a part.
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
# (fv.fm._press); for a plugin's secret (fv.fm._plWipe, fv.fm._plAskOk)
# fv.keyboard's _inC, __FV_KB_BUF, _POS and _NULP, fv.video's
# _tcclear, __FV_VS_CC and __FV_VS_V, fv.views' __FV_VW_OWNER.

# (tjob: the job runner; ttreecmp: is a copy whole)
kk.uses kklass_pascal fv.app fv.msgbox fv.dialogs fv.histlist tdirectory tpath tformat tjob ttreecmp trecentlist || return
# (the parts of this unit, each in a file of its own: see its head)
kk.uses fv.fm.panel fv.fm.ops fv.fm.copy fv.fm.plug fv.fm.box || return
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
# file by its content; PLN[NAME] the text, with its hot letter, of the menu's item for a plugin that has Connect,
# as `~C~onnect to a server...`. PLO[OBJECT] = NAME, the open objects: from a good Open to its Close; PLK
# counts the objects made
declare -gA __FV_FM_PLU=([arc]=fv.fmarc [sftp]=fv.fmsftp) __FV_FM_PLC=([arc]=TFmArchive [sftp]=TFmSftp) __FV_FM_PLO=()
declare -gA __FV_FM_PLE=([arc]='.zip .7z .rar .tar .tar.gz .tgz .tar.bz2 .tbz2 .tbz .tar.xz .txz .tar.zst .tzst')
declare -gA __FV_FM_PLN=([sftp]='~C~onnect to a server...')
declare -g __FV_FM_PLK=0 __FV_FM_PLA=arc
# (a plugin's job: PLL the microseconds before its box comes (tests set it);
# PLX 1 when the user has cancelled such a job in the call of fv.fm._plCall that
# runs; PLR what the call that has just ended says of it: '' no cancel, `0` the
# member returned 0, `1` it did not; JSEQ counts kfm's jobs, PLJ the number of the
# running call's: TJOB_* are its own while the two are equal; PLM the member that runs, '' none)
declare -g __FV_FM_PLL=300000 __FV_FM_PLX='' __FV_FM_PLJ='' __FV_FM_PLR='' __FV_FM_JSEQ=0 __FV_FM_PLM=''
# (PLW: fv.fm._plRead's `away`; AHD 1 while a plugin's question drops what was typed before it: fv.fm._ahead)
declare -g __FV_FM_PLW='' __FV_FM_AHD=''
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
# of Open, Read, Count, Get, Test, Remove, MakeDir, Rename, Put, Pack and Connect: the user pressed Esc (after an Esc in a job's box kfm takes the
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
#                Default: rc 1. The word `away` in REPLY with rc 1: the other end is not reached, which says nothing
#                about PLACE. kfm does not look for a place above it then: rows, marks and place stay, a box says the reason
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
#                on a folder, Ctrl+L; F8 before its question). By a job of its own (Job) when the object does not hold the answer;
#                Space waits for it, so a plugin that can answers without one. rc 1 and a reason
#                (the default); rc 2 Esc: no sum, nothing said, a mark of Space stays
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
#   Connect      (Ctrl+F, and the menu's item) what is to be opened, asked of the user by boxes of the plugin's own, AskSecret and
#                Ask among them; no job. rc 0: RESULT = the DATA, one line, no password in it; the panel goes there as by
#                `cd NAME:DATA`. rc 1 and a reason: a box; rc 1 without one, and rc 2: nothing. Its object is made for this, not
#                opened, and deleted after it without a Close. Only a plugin with a row in PLN is asked. Default: rc 1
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
#   Ask TEXT [TITLE]  not to be overridden: a box over the panels with Yes and No, No the default. rc 0: Yes; rc 1: No, Esc, the end of kfm, or
#                no box: a job is open (end it first; a Job may follow), the user has pressed Esc in a job of this call, or the
#                member is none of Open, Read, Get, Test, Remove, MakeDir, Rename, Put, Pack, Count, Pick and Connect. TEXT
#                may be a server's: its lines stay lines, a control character is a `?`, a long line is wrapped. What does not
#                fit goes with a `…`: first the ends of lines of more than 3 rows, then the lines in the middle; so a fingerprint stands in
#                a line of its own, near the beginning or the end. TITLE (`Question`) is cut to the box
#   AskSecret TEXT [TITLE]  not to be overridden: the same with a line to type in, a star for each character, OK and
#                Cancel. rc 0: RESULT = what was typed, up to 1000 characters, '' too (control characters of a paste are not in
#                it); rc 1 and RESULT '': Esc, Cancel, or no box, as with Ask. kfm keeps it nowhere else. The plugin never puts it into a file, a
#                variable that is exported, a tool's words or a reason, and empties RESULT
#   Job [TITLE]  not to be overridden: a job of kfm's for Open, Read, Get, Test, Remove, MakeDir, Rename, Put, Pack and Count, with its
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
        nofields func Connect
        nofields proc Lists
        nofields proc Pick
        nofields proc Close
        nofields proc Ask
        nofields func AskSecret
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
TFmPlugin.Connect() { kk._return 'the plugin cannot do this'; return 1; }
TFmPlugin.Lists() { local -n __fvmpl_a=$1; __fvmpl_a=(); }
TFmPlugin.Pick() { :; }
TFmPlugin.Close() { :; }
# (the member's own IFS and set options are not kfm's: as in fv.fm._jonw)
TFmPlugin.Ask() {
    local RESULT='' REPLY='' IFS=$' \t\n'
    local -
    set +e +u +f +C +a +o pipefail +o posix
    fv.fm._plAskOk && fv.fm._plYes "${1-}" "${2-}" || return 1
}
TFmPlugin.AskSecret() {
    local REPLY='' IFS=$' \t\n' __fvm_x='' __fvm_s=1
    local -
    set +e +u +f +C +a +o pipefail +o posix
    if fv.fm._plAskOk && fv.fm._plSecret "${1-}" "${2-}"; then __fvm_s=0; fi
    # (a RESULT that came with the environment would be in that of every program)
    export -n RESULT
    kk._return "$__fvm_x"
    return "$__fvm_s"
}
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
    __FV_FM_AHD='' __FV_FM_PLM='' __FV_FM_PLW=''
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
