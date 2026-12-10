# Owner live checks: P5 L1 (fvserve), P4 4b-L (fvdlg) and P5 5-L (the examples, the client)

Three checks that need a real terminal window. Each takes about 15-20 minutes. Run them whenever
convenient, in any order. Write the result of each numbered step as **OK** or what you saw (a
screenshot is welcome for anything odd), and send the list back.

Before you start, in a Git-bash window:

```
cd /c/projects/kkbot/kbool
git log -1 --oneline        # expect c5cb14b or later
```

The windows used below:

* **WT** — Windows Terminal: Start menu → *Terminal*; for Git-bash pick the *Git Bash* profile in
  the tab drop-down (˅); for a plain console pick *Command Prompt*.
* **conhost** — the classic console: Win+R → `conhost.exe` → Enter.
* **mintty** — Git-bash's own window: Start menu → *Git Bash*.
* **MSYS2 mintty** — MSYS2's own window (Part 3 only): Win+R →
  `C:\bin\msys64\msys2_shell.cmd -msys` → Enter.

---

## Part 1 — L1: fvserve driven by native Windows python

The question: does `fvserve` work when a **native Windows python** starts it from a console? (The
design could only probe ptys, where it does not: P5_DESIGN.md §3.2.) The client script is
`kcl\docs\dev\fv\live\l1_client.py`: it shows a dialog with an input line and an OK button, and
writes everything the server sends to `l1_events.log` in the same folder.

### 1.1 Windows Terminal, Command Prompt tab

1. Open **WT**, a *Command Prompt* tab. Type:
   ```
   cd /d C:\projects\kkbot\kbool\kcl\docs\dev\fv\live
   python l1_client.py
   ```
2. A dialog "L1 check" should appear in the middle of the window. **Does it?** (If instead the
   prompt comes back with a line like `fvserve: no terminal …`, write that line down and skip to
   1.2.)
3. Type `hello` (the input line has the cursor). **Do the letters appear in the field?**
4. Click into the field with the mouse, then click the **OK** button. **Does the dialog react to
   the mouse?** (Clicking OK ends the dialog.)
5. The window should return to the prompt and print `fvserve exit: 0 - events in …`. **Is the
   screen clean** (no leftover dialog, the prompt where it was, typing echoes normally)?
6. Type `type l1_events.log`. **Does it list** `hello…`, `changed d i hello`, `command d cmOK ok`,
   `values d i hello`, `sync end`, `bye quit`? (TABs between the words.)
7. Run `python l1_client.py` again; this time press **Enter** instead of clicking OK.
   **Same result?**
8. Run it once more and press **Ctrl+C** while the dialog is up. **Is the terminal restored**
   (prompt back, typing echoes)? What does the last line say?

### 1.2 The same with other bashes (WT, Command Prompt tab)

Repeat steps 1-6 with each line below instead of `python l1_client.py`:

9. `python l1_client.py C:\bin\msys64\usr\bin\bash.exe` (MSYS2's bash)
10. `python l1_client.py C:\bin\cygwin64\bin\bash.exe` (Cygwin's bash)

### 1.3 conhost

11. Open **conhost**, then repeat steps 1-6 there (`cd /d …` and `python l1_client.py`).

### 1.4 mintty (expected NOT to work)

12. Open **mintty** (Git Bash window) and type:
    ```
    cd /c/projects/kkbot/kbool/kcl/docs/dev/fv/live
    python l1_client.py
    ```
    The design expects `fvserve: no terminal …` and `fvserve exit: 255` (native python cannot hand
    mintty's terminal to bash). **What happens?**
13. In the same mintty window, if MSYS2's python is installed (`/c/bin/msys64/usr/bin/python3`
    exists): `/c/bin/msys64/usr/bin/python3 l1_client.py /c/bin/msys64/usr/bin/bash.exe` —
    **does the dialog work here** (steps 2-6)?

### 1.5 Lifetime (WT, Git Bash tab)

14. Open a second WT tab (Git Bash). In the first tab start `python l1_client.py` (Command Prompt
    tab) and leave the dialog up. In the second tab type
    `taskkill /F /IM python.exe` — careful: this stops **every** native python on the machine; skip
    the step if other python programs are running. **Is the first tab's terminal restored within
    about a second** (prompt back, typing echoes)?
15. Start `python l1_client.py` again and resize the WT window with the mouse while the dialog is
    up. **Does the dialog stay centred / redraw cleanly?** Finish with OK, then
    `type l1_events.log`: **is there a line starting with `resize`?**

---

## Part 2 — 4b-L: fvdlg (the dialog command) by hand

Open a **Git Bash** tab in **WT** and type `cd /c/projects/kkbot/kbool`. Each command below shows
one dialog; after it ends, `echo "rc=$?"` shows the exit status.

16. `bin/fvdlg --msgbox 'Hello from fvdlg' 8 40; echo "rc=$?"` — press **Enter**. rc=0?
17. `bin/fvdlg --yesno 'Continue?' 8 40; echo "rc=$?"` — press **Esc**: rc=255? Run it again,
    press **Tab** (to No) and **Enter**: rc=1? Once more with just **Enter** (Yes): rc=0?
18. `bin/fvdlg --inputbox 'Name:' 8 40 bob; echo "rc=$?"` — type a new name (the first key
    replaces `bob`), press Enter. **Is the typed text printed** after the dialog closes (fvdlg
    prints results on stderr, as dialog does)?
19. `bin/fvdlg --checklist 'Pick:' 15 50 6 a Apple on b Banana off c Cherry off; echo "rc=$?"` —
    Space toggles, arrows move, Enter ends. **Are the chosen tags printed?**
20. `bin/fvdlg --menu 'Pick one:' 15 50 5 1 One 2 Two 3 Three; echo "rc=$?"` — click an item with
    the mouse, then OK. **Does the mouse work?**
21. Any of the above, but press **Ctrl+C** while it is up: **is the terminal restored**, rc=130?
22. Resize the window while a `--msgbox` is up: **does it redraw cleanly?**
23. A loop of five: `for i in 1 2 3 4 5; do bin/fvdlg --msgbox "Call $i" 8 30; done` — press Enter
    five times. **Any flicker, garbage or slowness between the calls?**
24. `bin/fvdlg --infobox 'Working…' 6 30; echo after` — **does `after` print below the box**
    (the box stays on screen, the output does not overwrite it)?
25. `NO_COLOR=1 bin/fvdlg --msgbox 'No colour' 8 40` — **monochrome?**
26. Switch the keyboard to Russian (Win+Space) and run
    `bin/fvdlg --yesno 'Continue?' 8 40; echo "rc=$?"` — press the key where **Y** is (it types
    «н»). **Does it answer Yes** (rc=0)?
27. Repeat 16, 17, 21 and 23 in **mintty** and in **conhost** (in conhost first type
    `C:\bin\Git\bin\bash.exe` to get a bash prompt, then `cd /c/projects/kkbot/kbool`).
    **Any difference?**
28. (Optional, when convenient) the same on a Linux terminal over ssh.

---

## Part 3 — 5-L: the examples and a small client, live

The examples `kcl/fv.serve/examples/form.sh` and `form.py` show one form, "New user": **Name**
(an input line), **Password** (masked with `*`), **Role** (radio buttons User / Admin / Guest),
the check box **Send a welcome mail**, and the buttons **OK** and **Cancel**. OK with the name
empty shows a message box "Please enter a name." (the form is hidden while it is up and comes
back after it). On OK the example prints one line such as
`user=bob role=admin mail=yes password=6 chars` and ends with rc 0; Esc or Cancel prints
`cancelled`, rc 1.

The 5-L client `kcl/docs/dev/fv/live/l5_client.sh` shows a menu bar (**File**: New, Open F3,
Quit Alt-X; **Help**: About), a status line (**F2 Save**, **F5 Mark**, **F10 Menu**,
**Alt-X Quit**) and a blue dialog **Drag me** (modeless; Esc on it gives `command … cmCancel`) with two input lines, *First* and *Second*. It writes
every line the server sends to `l5_events.log` next to itself and ends on Quit.

To stop a client "from another window" (steps 33 and 38): open a second WT tab with the
*Windows PowerShell* profile and list the client with its pid:

```
Get-CimInstance Win32_Process | ? CommandLine -match 'form\.(sh|py)' | select ProcessId,Name,CommandLine
Stop-Process -Id <the ProcessId of the bash.exe / python.exe line> -Force
```

Stop only that pid (never `taskkill /IM`).

### 3.1 form.sh — WT (Git Bash tab), then conhost, then mintty

Open a **Git Bash** tab in **WT** and type `cd /c/projects/kkbot/kbool`.

29. Type `bash kcl/fv.serve/examples/form.sh; echo "rc=$?"` and press Enter. The form appears in
    the middle of the window with the cursor in Name.
    1. Press **Enter** (OK with the name empty). **Does the message box "Please enter a name."
       appear?** Press **Enter** to close it; the form comes back.
    2. Type `bob`, press **Tab**, type `s3cret`. **Is the password shown as `******`?**
    3. Click **Admin** with the mouse. **Does `(*)` move to Admin?**
    4. Press **Tab** (to the check box) and **Space**. **Does it show `[X]`?**
    5. Press **Enter** (OK). **Is the screen clean** and does it print
       `user=bob role=admin mail=yes password=6 chars` and `rc=0`?
30. Run the same line again and press **Esc**. **`cancelled` and `rc=1`?**
31. Run it again and, while the form is up, make the window a little larger with the mouse
    (drag its lower-right corner). **Does the form stay centred and redraw cleanly?** Type `amy`
    and click **OK** at its new place. **`user=amy role=user mail=no password=0 chars`, `rc=0`?**
32. Run `bash kcl/fv.serve/examples/form.sh` (without the echo: bash drops the rest of a line
    after Ctrl+C) and press **Ctrl+C** while the form is up. **Is the terminal restored** (prompt
    back, typing echoes)? Then type `echo "rc=$?"`: **rc=130?** (P5_DESIGN.md, the lifetime
    table.)
33. Run `bash kcl/fv.serve/examples/form.sh; echo "rc=$?"`, leave the form up and stop its
    `bash.exe` by pid from the PowerShell tab (above). **Is the first tab's terminal restored
    within about a second, with `fvserve: the event output is gone (a write failed)` on the
    screen?** (The rc printed is not meaningful here: a stopped Windows process reports 0 to
    Git's bash.)

Repeat 29-33 in **conhost** (first type `C:\bin\Git\bin\bash.exe`, then
`cd /c/projects/kkbot/kbool`) and in **mintty**. **Any difference?**

### 3.2 form.py — native python (WT Command Prompt tab, then conhost)

Open a **Command Prompt** tab in **WT** and type `cd /d C:\projects\kkbot\kbool`. Type the
`python` line and the `echo` line one after the other (cmd expands `%errorlevel%` when it reads
a line). **Do not redirect stderr** (`2> file`): stderr is the only console handle fvserve's bash
inherits from native python (its stdin and stdout are python's pipes); without it fvserve says
`no terminal` (RESULTS_2026-12-10.md, finding C).

34. `python kcl\fv.serve\examples\form.py`, then the sub-steps of 29 (message box, `bob`, Tab,
    `s3cret` masked, a click on Admin, Tab, Space, Enter). Then `echo rc=%errorlevel%`.
    **The same line as in 29, rc=0?**
35. As 30 (Esc): **`cancelled`, rc=1?**
36. As 31 (resize, `amy`, a click on OK): **a clean redraw, the amy line, rc=0?**
37. As 32 (Ctrl+C): **the terminal restored, rc=130?**
38. As 33, stopping the `python.exe` by pid: **the terminal restored within a second?** Then
    press **Enter** once: **does a cmd prompt come back** (and the window stays open)?

Repeat 34-38 in **conhost** (`cd /d C:\projects\kkbot\kbool` first). **Any difference?**

### 3.3 python in the mintty windows

39. In **mintty** (Git Bash window): `cd /c/projects/kkbot/kbool`, then
    `python kcl/fv.serve/examples/form.py; echo "rc=$?"`. Native python is expected to fail:
    **`fvserve: no terminal (/dev/tty)`, a `form.py: …` line and `rc=255`?**
40. In **MSYS2 mintty**: `cd /c/projects/kkbot/kbool`, then
    `/usr/bin/python3 kcl/fv.serve/examples/form.py; echo "rc=$?"`. This is the main path for
    python under mintty: do the sub-steps of 29. **The bob line and rc=0?**

### 3.4 The 5-L client (WT Git Bash tab, then conhost and mintty)

In a **Git Bash** tab of **WT** (`cd /c/projects/kkbot/kbool`):
`bash kcl/docs/dev/fv/live/l5_client.sh; echo "rc=$?"`. After each step,
`l5_events.log` (in `kcl/docs/dev/fv/live/`) gets the line given in the step; check it at the end
with `cat kcl/docs/dev/fv/live/l5_events.log` (TABs between the fields; `\-` is an empty field).

41. Menus by keyboard: press **F10** (File lights up), **Right** (Help), **Left** (File),
    **Down** (File's box opens), **Down** (Open), **Enter**. **`command \- cmOpen \-`?**
42. Press **Alt+H** (Help's box opens), then **Enter** (About). **`command \- cmAbout \-`?**
43. Menus by mouse: click **File** in the menu bar, then **New** in its box.
    **`command \- cmNew \-`?**
44. A status key by keyboard: press **F2**. **`command \- cmSave \-`?**
45. A status key by mouse: click **F5 Mark** in the status line. **`command \- cmMark \-`?**
46. Drag the window **Drag me** by its title bar 12 columns right and 4 rows down, click into
    *Second* at its new place and type `moved`. **Does the window follow the mouse and redraw
    cleanly?** The log: **`changed w1 in2 moved`**, and the `dump` after it shows w1 at its new
    place.
47. Press **Alt+X** (or File → Quit). **`command \- cmQuit \-`, `bye quit`, the screen clean,
    `l5_client: fvserve exit 0` and `rc=0`?**

Repeat 41-47 in **conhost** (via `C:\bin\Git\bin\bash.exe`) and in **mintty**.

48. (Optional) 29-33 and 41-47 on a Linux terminal over ssh. (`livedrive.ps1 -Terminals ssh`
    drives it against the lab VM: "Automatic run" below.)

---

## Automatic run

`livedrive.ps1` (next to this file) drives steps 1-27 and 29-48 itself. It types with SendInput
through autodrive's guarded wrapper (`tools/termcheck/autodrive.ps1`, dot-sourced), clicks the
computed cells, takes screenshots and judges each step from the files the typed lines write.
Step 28 is always SKIP; step 48 runs only with `-Terminals ssh` (below). Run it from the repo
root in pwsh 7:

```
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1                          # dry run (default): the plan, no window, no input
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 1-10 -Terminals wt -MaxMinutes 8
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 27 -Terminals conhost -Term xterm-256color
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 41-47 -Terminals mintty -MaxMinutes 6
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 40 -Terminals msys2 -MaxMinutes 4
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 29-33,41-47 -Terminals ssh -MaxMinutes 5   # step 48
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Restore kcl\docs\dev\fv\live\runs\STAMP   # after a crash
pwsh -NoProfile -File kcl\docs\dev\fv\live\livedrive.Tests.ps1         # tests of the pure parts
```

* `-Steps` takes a list or ranges (`8,14`, `16-26`), within 1-48. `-Terminals` is any of
  `wt,conhost,mintty,msys2` (msys2 = MSYS2's own mintty, step 40 only; it needs
  `C:\bin\msys64\usr\bin\python3.exe`); steps whose window is left out are SKIP. `-MaxMinutes`
  caps the run (default 20; short runs per part are better).
* `-Terminals ssh` (not in the default list) is step 48: steps 29-33 (unit `F29s`) and 41-47
  (`C41s`) in a Windows Terminal tab that runs the ssh `tools/vmlab/vmlab.sh` uses (Windows'
  OpenSSH, `-t`, the lab key and known-hosts file, `BatchMode=yes`) to the lab VM `kb-ubuntu`.
  It needs the VM up and the working tree synced first:
  `bash tools/vmlab/vmlab.sh up kb-ubuntu` and `bash tools/vmlab/vmlab.sh sync kb-ubuntu`
  (`down kb-ubuntu` afterwards). Before the tab opens, one ssh call checks that the VM answers
  and has the tree; otherwise the units fail with `LD-NO-VM`. The remote shell (bash in
  `~/kbool`, TERM as Windows' ssh sends it from WT: `xterm-256color`) writes the evidence into
  `~/ldrun/STAMP`. `ld_remote.sh` (next to this file, run over separate ssh calls) copies the
  files into the local run folder. That happens while a step waits on a file (at most every
  250 ms, about 0.2 s a call) and once when the tab closes. Step 31's resize reaches the remote
  pty through ssh. Step 33's "other window" is a second ssh that sends `kill PID` (SIGTERM) to
  the one child of the tab's shell matching `form\.sh`, then watches its children end and the
  shell live on. `-Steps 48 -Terminals ssh` runs both units and sums them up in row 48.
* The key allow-list has no Alt and no function key. Only Part 3's client units (41-47, one per
  terminal) widen it for their own run: Left Alt (with H or X only), F2 and F10; after F10 / Alt
  the window's menu mode is checked and left with Esc. Steps 1-40 send neither.
* `-Term NAME` sets TERM in every shell window first (`set` in cmd, `export` in bash). It is not
  part of the checklist: use it only for a labelled second pass. The windows get a desktop-like
  environment: autodrive's `Invoke-WithScrubbedEnv` removes TERM, NO_COLOR and the variables
  the calling session added.
* Do a dry run before each live run. **Hands off** the mouse and keyboard while it runs: a mouse
  move, a held key, or **Right Shift + Right Ctrl** aborts the run (exit 3). The layout, NumLock /
  CapsLock and the clipboard are put back, and the windows it opened are closed.
* Step 14 stops only the l1_client python it started, by pid. Step 26 needs the Russian layout
  (otherwise SKIP). Steps 33 and 38 stop only the form.sh bash / form.py python of their own
  window, found as a new process whose parent is the window's shell (or gone), by pid; then
  they watch fvserve's processes end and the window's shell live on for 4 s.
* Results go to `runs/STAMP/results.md` (not committed), with the screenshots and `driver.log`.
  "needs a look" lists the PNGs to judge by eye (15, 22, 23, 24; 29, 31, 34, 36, 40). The L1
  rows for P5_DESIGN.md §3.2 come at the end. The first full runs are
  [RESULTS_2026-12-08.md](RESULTS_2026-12-08.md) (1-27) and
  [RESULTS_2026-12-10.md](RESULTS_2026-12-10.md) (29-48).

---

## What happens with the results

Part 1 fills the table in P5_DESIGN.md §3.2 ("which python reaches the terminal") and decides the
Windows note of the python example (stage 5c-2). Part 2 closes P4's stage 4b-L. Part 3 closes
P5's stage 5-L. Anything that does not work becomes a fix (or a documented limit).
