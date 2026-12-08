# Owner live checks: P5 L1 (fvserve) and P4 4b-L (fvdlg)

Two checks that need a real terminal window. Each takes about 15-20 minutes. Run them whenever
convenient, in any order. Write the result of each numbered step as **OK** or what you saw (a
screenshot is welcome for anything odd), and send the list back.

Before you start, in a Git-bash window:

```
cd /c/projects/kkbot/kbool
git log -1 --oneline        # expect c5cb14b or later
```

The three windows used below:

* **WT** — Windows Terminal: Start menu → *Terminal*; for Git-bash pick the *Git Bash* profile in
  the tab drop-down (˅); for a plain console pick *Command Prompt*.
* **conhost** — the classic console: Win+R → `conhost.exe` → Enter.
* **mintty** — Git-bash's own window: Start menu → *Git Bash*.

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

## Automatic run

`livedrive.ps1` (next to this file) drives steps 1-27 itself. It types with SendInput through
autodrive's guarded wrapper (`tools/termcheck/autodrive.ps1`, dot-sourced), clicks the computed
cells, takes screenshots and judges each step from the files the typed lines write. Step 28 is
always SKIP. Run it from the repo root in pwsh 7:

```
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1                          # dry run (default): the plan, no window, no input
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 1-10 -Terminals wt -MaxMinutes 8
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 27 -Terminals conhost -Term xterm-256color
pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Restore kcl\docs\dev\fv\live\runs\STAMP   # after a crash
pwsh -NoProfile -File kcl\docs\dev\fv\live\livedrive.Tests.ps1         # tests of the pure parts
```

* `-Steps` takes a list or ranges (`8,14`, `16-26`). `-Terminals` is any of `wt,conhost,mintty`;
  steps whose window is left out are SKIP. `-MaxMinutes` caps the run (default 20; short runs per
  part are better).
* `-Term NAME` sets TERM in every shell window first (`set` in cmd, `export` in bash). It is not
  part of the checklist: use it only for a labelled second pass. The windows get a desktop-like
  environment: autodrive's `Invoke-WithScrubbedEnv` removes TERM, NO_COLOR and the variables
  the calling session added.
* Do a dry run before each live run. **Hands off** the mouse and keyboard while it runs: a mouse
  move, a held key, or **Right Shift + Right Ctrl** aborts the run (exit 3). The layout, NumLock /
  CapsLock and the clipboard are put back, and the windows it opened are closed.
* Step 14 stops only the l1_client python it started, by pid. Step 26 needs the Russian layout
  (otherwise SKIP).
* Results go to `runs/STAMP/results.md` (not committed), with the screenshots and `driver.log`.
  "needs a look" lists the PNGs to judge by eye (15, 22, 23, 24). The L1 rows for P5_DESIGN.md
  §3.2 come at the end. The first full run is [RESULTS_2026-12-08.md](RESULTS_2026-12-08.md).

---

## What happens with the results

Part 1 fills the table in P5_DESIGN.md §3.2 ("which python reaches the terminal") and decides the
Windows note of the python example (stage 5c-2). Part 2 closes P4's stage 4b-L. Anything that
does not work becomes a fix before the examples are written.
