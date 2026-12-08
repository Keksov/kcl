<#
.SYNOPSIS
    livedrive.ps1 -- runs the owner live checks of LIVE_CHECKS.md (Part 1 = P5 L1, fvserve
    under native Windows python; Part 2 = P4 4b-L, fvdlg by hand) in real terminal windows
    with real keyboard and mouse input, and writes the results in the checklist's numbering.
    LIVE_CHECKS.md, section "Automatic run".

.DESCRIPTION
    Default is a DRY RUN: no window is opened and no input is sent; the plan (windows, typed
    lines, keys, clicks on a made-up 120x30 screen, waits, evidence files) is printed, and
    every key batch has passed the injection wrapper's checks. -Live does it for real.

    The Win32 layer is tools/termcheck/autodrive.ps1, dot-sourced with -LibraryOnly: its one
    SendInput wrapper (TcAuto.Inj.Send) with every rail -- allow-list of VK codes (set here to
    the US-layout typing keys, Enter, Tab, Esc, Space, the arrows, Left Shift, Left Ctrl and
    CapsLock: no Alt, no Win, no function key), forbidden combinations refused, the target window
    must be in front (brought to front once, only before the first key of each window), abort
    when the mouse is moved by hand, a key is held by hand or Right Shift + Right Ctrl are held,
    mouse points only inside the client area; NumLock / CapsLock, the keyboard layout and the
    clipboard saved (state.json) and put back (-Restore RUNDIR after a crash), the emergency
    release on Ctrl+C / process exit. On top of it this driver refuses Ctrl with any key but C.

    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1                          # dry run, steps 1-28
    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Steps 1-8,16-20         # dry run, some steps
    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 16-26       # the real run
    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Restore RUNDIR          # put back locks, layout, clipboard

    Results: kcl\docs\dev\fv\live\runs\<stamp>\results.md (step -> OK / FAIL / SKIP / needs a
    look), driver.log, the PNG screenshots and the evidence files (l1_*.out, step*_events.log,
    rc_*.txt, dlg_*.err, echo_*.txt). runs/ is not committed.
#>
[CmdletBinding()]
param(
    [string]$Steps = '1-28',
    # wt, conhost, mintty: a step whose window is not listed is skipped
    [string[]]$Terminals = @('wt', 'conhost', 'mintty'),
    [ValidateRange(1, 60)][int]$MaxMinutes = 20,
    [string]$OutDir = '',
    [string]$Restore = '',
    # a TERM exported in every bash window (the checklist sets none; for a second pass when the
    # terminal gives bash no TERM: fvdlg refuses to start without one)
    [string]$Term = '',
    [switch]$Live,
    [switch]$LibraryOnly
)

# autodrive's param block runs when it is dot-sourced and sets $Terminals, $MaxMinutes, $Live,
# $OutDir, $Restore, $LibraryOnly in this scope: this driver reads its own values from $script:LD
$script:LD = @{ Steps = $Steps; Term = $Term; Terminals = @($Terminals); MaxMinutes = $MaxMinutes; OutDir = $OutDir; Restore = $Restore; Live = [bool]$Live; LibraryOnly = [bool]$LibraryOnly }
$script:LiveDir = $PSScriptRoot
$script:AutoDrivePath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..\..\tools\termcheck\autodrive.ps1')).Path
. $script:AutoDrivePath -LibraryOnly
Set-StrictMode -Version 3.0
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing
if (-not ('TcLive.Pix' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace TcLive {

// screen comparisons on 32bpp BGRA buffers (no input, no window change)
public static class Pix {
    // the share of pixels where a channel differs by more than 24; buffers of other sizes: 1
    public static double Diff(byte[] a, byte[] b) {
        if (a == null || b == null || a.Length != b.Length || a.Length < 4) return 1.0;
        int n = 0;
        for (int i = 0; i + 3 < a.Length; i += 4)
            if (Math.Abs(a[i] - b[i]) > 24 || Math.Abs(a[i + 1] - b[i + 1]) > 24 || Math.Abs(a[i + 2] - b[i + 2]) > 24) n++;
        return n / (a.Length / 4.0);
    }
    // the share of bright pixels (a channel above 96) from byte FROM on (FROM skips Windows
    // Terminal's tab row): a text screen on a dark background is low, an fv desktop (a pattern
    // on a coloured or grey background) is high
    public static double Ink(byte[] a, int from) {
        if (a == null || a.Length - from < 4) return 0;
        int n = 0;
        for (int i = from; i + 3 < a.Length; i += 4) {
            int m = Math.Max(a[i], Math.Max(a[i + 1], a[i + 2]));
            if (m > 96) n++;
        }
        return n / ((a.Length - from) / 4.0);
    }
    // the share of coloured pixels (max - min channel above 48, max above 64): 0 on a monochrome screen
    public static double Sat(byte[] a, int from) {
        if (a == null || a.Length - from < 4) return 0;
        int n = 0;
        for (int i = from; i + 3 < a.Length; i += 4) {
            int mx = Math.Max(a[i], Math.Max(a[i + 1], a[i + 2])), mn = Math.Min(a[i], Math.Min(a[i + 1], a[i + 2]));
            if (mx - mn > 48 && mx > 64) n++;
        }
        return n / ((a.Length - from) / 4.0);
    }
}

// the visible top-level windows of a class (to find the window a launch opened)
public static class Wins {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    public static List<IntPtr> OfClass(string cls) {
        var found = new List<IntPtr>();
        EnumWindows((h, l) => {
            if (!IsWindowVisible(h)) return true;
            var s = new StringBuilder(256); GetClassName(h, s, 256);
            if (s.ToString() == cls) found.Add(h);
            return true;
        }, IntPtr.Zero);
        return found;
    }
}
}
'@
}

# ---- keys: the US layout's typing keys -----------------------------------------------------------
# KeyDefs (autodrive's table: VK, scan code, extended flag) gets L_A..L_Z, D_0..D_9 and the OEM keys;
# CharMap: character -> @{ Key; Shift }. Typing goes through these only (the layout is switched to
# US for the run, as autodrive does); a character outside them needs -Uni (KEYEVENTF_UNICODE).
function Initialize-CharMap {
    $m = [System.Collections.Generic.Dictionary[char, object]]::new()
    $letters = [ordered]@{ A = 0x1E; B = 0x30; C = 0x2E; D = 0x20; E = 0x12; F = 0x21; G = 0x22; H = 0x23; I = 0x17; J = 0x24; K = 0x25; L = 0x26; M = 0x32
        N = 0x31; O = 0x18; P = 0x19; Q = 0x10; R = 0x13; S = 0x1F; T = 0x14; U = 0x16; V = 0x2F; W = 0x11; X = 0x2D; Y = 0x15; Z = 0x2C }
    foreach ($l in $letters.Keys) {
        $name = "L_$l"
        $script:KeyDefs[$name] = @([int][char]$l, $letters[$l], 0)
        $m[[char]$l.ToLowerInvariant()] = @{ Key = $name; Shift = $false }
        $m[[char]$l] = @{ Key = $name; Shift = $true }
    }
    $shifted = ')!@#$%^&*('
    for ($d = 0; $d -le 9; $d++) {
        $name = "D_$d"
        $script:KeyDefs[$name] = @((0x30 + $d), ($d -eq 0 ? 0x0B : 1 + $d), 0)
        $m[[char](48 + $d)] = @{ Key = $name; Shift = $false }
        $m[$shifted[$d]] = @{ Key = $name; Shift = $true }
    }
    $oem = @(
        @('O_Minus', 0xBD, 0x0C, '-', '_'), @('O_Equal', 0xBB, 0x0D, '=', '+'), @('O_LBr', 0xDB, 0x1A, '[', '{'),
        @('O_RBr', 0xDD, 0x1B, ']', '}'), @('O_BSlash', 0xDC, 0x2B, '\', '|'), @('O_Semi', 0xBA, 0x27, ';', ':'),
        @('O_Quote', 0xDE, 0x28, "'", '"'), @('O_Grave', 0xC0, 0x29, '`', '~'), @('O_Comma', 0xBC, 0x33, ',', '<'),
        @('O_Period', 0xBE, 0x34, '.', '>'), @('O_Slash', 0xBF, 0x35, '/', '?'))
    foreach ($o in $oem) {
        $script:KeyDefs[$o[0]] = @($o[1], $o[2], 0)
        $m[[char]$o[3]] = @{ Key = $o[0]; Shift = $false }
        $m[[char]$o[4]] = @{ Key = $o[0]; Shift = $true }
    }
    $m[[char]' '] = @{ Key = 'Space'; Shift = $false }
    $script:CharMap = $m
}
Initialize-CharMap

# the keys the steps press by name (PhysY = the physical Y key: 'н' with the Russian layout)
$script:NamedKeys = @{
    Enter = @{ Mods = @(); Key = 'Enter' }; Tab = @{ Mods = @(); Key = 'Tab' }; Esc = @{ Mods = @(); Key = 'Esc' }
    Space = @{ Mods = @(); Key = 'Space' }; Down = @{ Mods = @(); Key = 'Down' }; Up = @{ Mods = @(); Key = 'Up' }
    'Ctrl+C' = @{ Mods = @('LCtrl'); Key = 'L_C' }; PhysY = @{ Mods = @(); Key = 'L_Y' }
}

function Get-NamedKeyBatch([string]$name) {
    $d = $script:NamedKeys[$name]
    if (-not $d) { throw "no named key '$name'" }
    New-KeyBatch $d.Mods $d.Key
}

# ConvertTo-KeyBatches TEXT [UNI]: one SendInput batch per character (Left Shift around the
# shifted ones); with UNI a non-ASCII character goes as KEYEVENTF_UNICODE, else it is refused
function ConvertTo-KeyBatches([string]$text, [bool]$uni = $false) {
    $out = [System.Collections.Generic.List[object]]::new()
    foreach ($ch in $text.ToCharArray()) {
        if ($script:CharMap.ContainsKey($ch)) {
            $k = $script:CharMap[$ch]
            $out.Add((New-KeyBatch ($k.Shift ? @('LShift') : @()) $k.Key))
        } elseif ($uni -and [int]$ch -ge 0x80) {
            $out.Add((New-UniBatch ([int]$ch)))
        } else {
            throw ("cannot type U+{0:X4} with the US layout keys" -f [int]$ch)
        }
    }
    , $out.ToArray()
}

# the wrapper's allow-list for this driver: the typing keys, the named keys, Left Shift, Left Ctrl
# and CapsLock (turned off for the run). No Alt, no Win, no function key, no NumLock.
function Get-LdAllowedVks {
    $names = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($v in $script:CharMap.Values) { [void]$names.Add($v.Key) }
    foreach ($v in $script:NamedKeys.Values) { [void]$names.Add($v.Key); foreach ($m in $v.Mods) { [void]$names.Add($m) } }
    foreach ($n in 'LShift', 'LCtrl', 'CapsLock') { [void]$names.Add($n) }
    , [uint16[]]@($names | ForEach-Object { $script:KeyDefs[$_][0] } | Sort-Object -Unique)
}
[TcAuto.Inj]::SetAllowed((Get-LdAllowedVks))

# every batch goes through here: Ctrl only with C (the one Ctrl combination the checklist
# needs), then the shared wrapper (its checks; in live mode its guard before the batch)
function Send-LdBatch($batch) {
    $downs = @($batch | Where-Object { $_.Kind -eq 'key' -and -not $_.Up })
    if (@($downs | Where-Object { $_.Vk -eq 0xA2 }).Count) {
        $others = @($downs | Where-Object { $_.Vk -ne 0xA2 })
        if ($others.Count -ne 1 -or $others[0].Vk -ne 0x43) { throw 'refused: Left Ctrl with a key other than C' }
    }
    [TcAuto.Inj]::Send($batch)
    Sync-InjLog
}

# ---- steps, terminals, geometry (pure) ------------------------------------------------------------
# ConvertFrom-StepSpec '1-8,16-20' -> sorted unique step numbers (1..28)
function ConvertFrom-StepSpec([string]$spec) {
    $set = [System.Collections.Generic.SortedSet[int]]::new()
    foreach ($p in ($spec -split '[,\s]+')) {
        if (-not $p) { continue }
        if ($p -match '^(\d+)-(\d+)$') {
            $a = [int]$Matches[1]; $b = [int]$Matches[2]
            if ($a -gt $b) { throw "-Steps: '$p' runs backwards" }
            for ($i = $a; $i -le $b; $i++) { [void]$set.Add($i) }
        } elseif ($p -match '^\d+$') { [void]$set.Add([int]$p) }
        else { throw "-Steps: '$p' is not N or N-M" }
    }
    foreach ($i in $set) { if ($i -lt 1 -or $i -gt 28) { throw "-Steps: $i is outside 1-28" } }
    if ($set.Count -eq 0) { throw '-Steps: no step given' }
    , [int[]]@($set)
}

$script:AllLdTerminals = @('wt', 'conhost', 'mintty')

# the L1 client's dialog (l1_client.py): 46x10 centred on the desktop; a control's X / Y are inside
# the frame (fvserve adds 1): the input line at (2,3) w 40, OK at (2,6) w 12. Cells to click:
# the field's third cell, the button's sixth (checked against fvserve --fv-headless: the tests)
function Get-L1Cells([int]$w, [int]$h) {
    $dx = [int][math]::Floor(($w - 46) / 2); $dy = [int][math]::Floor(($h - 10) / 2)
    @{ Field = @(($dx + 5), ($dy + 4)); Ok = @(($dx + 8), ($dy + 7)) }
}

# fvdlg --menu 'Pick one:' 15 50 5 1 One 2 Two 3 Three: the box 50x15 centred; the text on row 1,
# the list from row 3 (item 2 on row 4, from column 2), the buttons centred on row H-3 = 12
# (OK 10 cells from column 14). Cells: item 2's 'Two', OK's middle (checked headless: the tests)
function Get-MenuCells([int]$w, [int]$h) {
    $x0 = [int][math]::Floor(($w - 50) / 2); $y0 = [int][math]::Floor(($h - 15) / 2)
    @{ Item2 = @(($x0 + 6), ($y0 + 4)); Ok = @(($x0 + 18), ($y0 + 12)) }
}

# a cell's screen pixel: autodrive's first-guess grid (client rectangle, the terminal's padding,
# the screen size in cells); its termcheck runs found it within 0.5 px of the calibrated grid
$script:GridTerm = @{ wt = 'wt'; conhost = 'conhost'; mintty = 'mintty-git' }
function Get-CellPoint($client, [int]$cols, [int]$rows, [string]$terminal, [double]$scale, [int]$col, [int]$row) {
    $g = Get-InitialGrids $client $cols $rows $script:GridTerm[$terminal] $scale
    @{ X = (Get-Pixel $g.X $col); Y = (Get-Pixel $g.Y $row); Cw = $g.X.Cell; Ch = $g.Y.Cell }
}

# the window growth in pixels for DC columns and DR rows (whole cells: Windows Terminal then
# fits them exactly)
function Get-ResizePixels([double]$cw, [double]$ch, [int]$dc, [int]$dr) {
    @([int][math]::Round($dc * $cw), [int][math]::Round($dr * $ch))
}

# ---- the windows ("sessions") --------------------------------------------------------------------
function Get-SessionSpecs {
    $repo = $script:TcRepo
    $live = $script:LiveDir
    @{
        'wt-cmd'       = @{ Terminal = 'wt'; Shell = 'cmd'; Dir = $live; Class = 'CASCADIA_HOSTING_WINDOW_CLASS'; Inner = $null; What = 'Windows Terminal, Command Prompt tab' }
        'wt-bash'      = @{ Terminal = 'wt'; Shell = 'bash'; Dir = $repo; Class = 'CASCADIA_HOSTING_WINDOW_CLASS'; Inner = $null; What = 'Windows Terminal, Git Bash tab' }
        'conhost-cmd'  = @{ Terminal = 'conhost'; Shell = 'cmd'; Dir = $live; Class = 'ConsoleWindowClass'; Inner = $null; What = 'conhost, cmd' }
        'conhost-bash' = @{ Terminal = 'conhost'; Shell = 'bash'; Dir = $repo; Class = 'ConsoleWindowClass'; Inner = 'C:\bin\Git\bin\bash.exe'; What = 'conhost, cmd, then C:\bin\Git\bin\bash.exe' }
        'mintty-live'  = @{ Terminal = 'mintty'; Shell = 'bash'; Dir = $live; Class = 'mintty'; Inner = $null; What = 'mintty (Git Bash window)' }
        'mintty-repo'  = @{ Terminal = 'mintty'; Shell = 'bash'; Dir = $repo; Class = 'mintty'; Inner = $null; What = 'mintty (Git Bash window)' }
    }
}
$script:SessionSpecs = Get-SessionSpecs

# Get-SessionLaunch NAME NONCE -> @{ Exe; Args; Msystem } (wt.exe: no ';' in the arguments)
function Get-SessionLaunch([string]$name, [string]$nonce) {
    $s = $script:SessionSpecs[$name]
    $title = "LD-$nonce"
    switch ($s.Terminal) {
        'wt' {
            # the profiles the checklist names, by their GUIDs (names are localised): Command Prompt
            # (WT's built-in cmd.exe profile) and Git Bash (Git's fragment: "C:/bin/Git/bin/bash.exe" -i -l)
            $wtProfile = $s.Shell -eq 'cmd' ? $script:WtCmdProfile : $script:WtGitBashProfile
            return @{ Exe = 'wt.exe'; Args = "-w new new-tab -p `"$wtProfile`" --title $title --suppressApplicationTitle -d `"$script:TcRepo`""; Msystem = $null }
        }
        'conhost' { return @{ Exe = 'conhost.exe'; Args = "cmd.exe /k title $title"; Msystem = $null } }
        'mintty' { return @{ Exe = 'C:\bin\Git\usr\bin\mintty.exe'; Args = "-h never -t $title -e /usr/bin/bash --login -i"; Msystem = 'UCRT64' } }
    }
    throw "no launch for session '$name'"
}
$script:WtCmdProfile = '{0caa0dad-35be-5f56-a8ff-afceeeaa6101}'
$script:WtGitBashProfile = '{2ece5bfe-50ed-5f3a-ab87-5cd4baafed2b}'

# the lines typed when a window opens: (conhost-bash: bash first) bash gets a plain prompt
# (PS1='$ ', no PROMPT_COMMAND: Git's prompt runs git.exe after every command, and keys typed
# meanwhile were garbled under ConPTY: a first 's' arrived as 'is'), cd, R = the run folder,
# TERM recorded (env_NAME.txt), with -Term set first (set / export), then a ready file
function Get-SetupLines([string]$name, [string]$runDir, [string]$term = '') {
    $s = $script:SessionSpecs[$name]
    $lines = [System.Collections.Generic.List[string]]::new()
    if ($s.Inner) { $lines.Add($s.Inner) }
    if ($s.Shell -eq 'cmd') {
        $lines.Add("cd /d $($s.Dir)")
        $lines.Add("set R=$runDir")
        if ($term) { $lines.Add("set TERM=$term") }
        $lines.Add("echo TERM=[%TERM%] > %R%\env_$name.txt")
        $lines.Add("echo READY > %R%\ready_$name.txt")
    } else {
        $exp = $term ? "export TERM=$term; " : ''
        $lines.Add("PS1='`$ '; unset PROMPT_COMMAND; cd $(ConvertTo-PosixPath $s.Dir '/'); R=$(ConvertTo-PosixPath $runDir '/'); ${exp}echo `"TERM=[`$TERM] MSYSTEM=[`$MSYSTEM]`" > `$R/env_$name.txt; echo READY > `$R/ready_$name.txt")
    }
    , $lines.ToArray()
}

# a run-folder file as the shell spells it (the shell's R variable holds the folder)
function Get-TypedPath([string]$shell, [string]$name) { $shell -eq 'cmd' ? "%R%\$name" : "`$R/$name" }
function Get-RunPath([string]$name) { Join-Path $script:RunDir $name }

# ---- the units: what is driven (one unit can answer several steps) -------------------------------
function Get-Units {
    $u = [ordered]@{}
    $add = { param($id, $steps, $session) $u[$id] = @{ Id = $id; Steps = @($steps); Session = $session; Terminal = $script:SessionSpecs[$session].Terminal } }
    & $add '02' @(1, 2, 3, 4, 5, 6) 'wt-cmd'
    & $add '07' @(7) 'wt-cmd'
    & $add '08' @(8) 'wt-cmd'
    & $add '09' @(9) 'wt-cmd'
    & $add '10' @(10) 'wt-cmd'
    & $add '11' @(11) 'conhost-cmd'
    & $add '12' @(12) 'mintty-live'
    & $add '13' @(13) 'mintty-live'
    & $add '14' @(14) 'wt-cmd'
    & $add '15' @(15) 'wt-cmd'
    foreach ($n in 16..26) { & $add ([string]$n) @($n) 'wt-bash' }
    & $add '27m' @(27) 'mintty-repo'
    & $add '27c' @(27) 'conhost-bash'
    $u
}

# the reason a unit cannot run here ($null: it can)
function Get-UnitPrecheck([string]$id) {
    switch ($id) {
        '13' { if (-not (Test-Path -LiteralPath 'C:\bin\msys64\usr\bin\python3.exe')) { return 'no MSYS2 python3 (C:\bin\msys64\usr\bin\python3.exe)' } }
        '26' { if ((Get-LayoutHkl 0x0419) -eq [IntPtr]::Zero) { return 'no Russian keyboard layout installed' } }
    }
    $null
}

# Select-Units UNITS STEPS TERMINALS -> @{ Run = unit ids in order; Skip = @{ step = reason } }
function Select-Units($units, [int[]]$steps, [string[]]$terms) {
    $run = [System.Collections.Generic.List[string]]::new()
    $skip = [System.Collections.Generic.SortedDictionary[int, object]]::new()
    foreach ($id in $units.Keys) {
        $un = $units[$id]
        if (-not @($un.Steps | Where-Object { $steps -contains $_ }).Count) { continue }
        if ($terms -notcontains $un.Terminal) { continue }
        $why = Get-UnitPrecheck $id
        if ($why) { foreach ($s in $un.Steps) { if ($steps -contains $s) { $skip[$s] = $why } }; continue }
        $run.Add($id)
    }
    foreach ($s in $steps) {
        if ($s -eq 28) { $skip[28] = 'optional (a Linux terminal over ssh): not automated'; continue }
        if ($skip.ContainsKey($s)) { continue }
        $has = $false
        foreach ($id in $run) { if ($units[$id].Steps -contains $s) { $has = $true } }
        if (-not $has) { $skip[$s] = "its window is not in -Terminals ($($terms -join ','))" }
    }
    @{ Run = $run.ToArray(); Skip = $skip }
}

# ---- the actions of a unit (pure: built from the run folder only) ---------------------------------
# an action: @{ Op; Tag; If = flags that must be set ('!x': must not be) ; ...op fields }
# every field an action may carry, $null when not given (strict mode: a missing key is an error)
$script:ActionFields = @('If', 'Text', 'Enter', 'Uni', 'Press', 'Ms', 'Path', 'Pattern', 'Timeout', 'OnTimeout', 'Out', 'Name', 'Target', 'Cols', 'Rows', 'From', 'To', 'Shell', 'Cmd', 'Stop')
function A([string]$op, [string]$tag, [hashtable]$f = @{}) {
    $a = @{ Op = $op; Tag = $tag }
    foreach ($k in $script:ActionFields) { $a[$k] = $null }
    foreach ($k in $f.PSBase.Keys) {
        if ($script:ActionFields -notcontains $k) { throw "action '$op': unknown field '$k'" }
        $a[$k] = $f[$k]
    }
    $a
}

$script:L1Log = Join-Path $PSScriptRoot 'l1_events.log'

# the L1 client run of steps 1-6 (VARIANT click), 7 (enter), 8 (ctrlc): start, the dialog, the
# keys / clicks, the exit line, the screen after, the echo probe, the log shown and copied
function New-L1Actions([string]$tag, [string]$shell, [string]$launch, [string]$variant, [bool]$errFile = $false) {
    $l = [System.Collections.Generic.List[object]]::new()
    $out = Get-RunPath "l1_$tag.out"
    $typed = "$launch > $(Get-TypedPath $shell "l1_$tag.out")"
    if ($errFile) { $typed += " 2> $(Get-TypedPath $shell "l1_$tag.err")" }
    $l.Add((A reset $tag))
    $l.Add((A rm $tag @{ Path = $script:L1Log }))
    $l.Add((A rm $tag @{ Path = $out }))
    $l.Add((A l1-snap $tag))
    $l.Add((A type $tag @{ Text = $typed; Enter = $false; Cmd = $true }))
    $l.Add((A baseline $tag))
    $l.Add((A keys $tag @{ Press = @('Enter') }))
    $l.Add((A wait-l1 $tag @{ Out = $out; Timeout = 40 }))
    $l.Add((A wait-up $tag @{ If = @('dialog'); Timeout = 15 }))
    $l.Add((A shot $tag @{ If = @('dialog'); Name = "step${tag}_dialog" }))
    switch ($variant) {
        'click' {
            $l.Add((A type $tag @{ If = @('dialog'); Text = 'hello'; Enter = $false }))
            $l.Add((A sleep $tag @{ If = @('dialog'); Ms = 600 }))
            $l.Add((A shot $tag @{ If = @('dialog'); Name = "step${tag}_typed" }))
            $l.Add((A copy $tag @{ If = @('dialog'); From = $script:L1Log; To = "step${tag}_typed.log" }))
            $l.Add((A click $tag @{ If = @('dialog'); Target = 'l1.field' }))
            $l.Add((A sleep $tag @{ If = @('dialog'); Ms = 300 }))
            $l.Add((A click $tag @{ If = @('dialog'); Target = 'l1.ok' }))
            $l.Add((A wait-file $tag @{ If = @('dialog'); Path = $out; Pattern = 'fvserve exit'; Timeout = 5; OnTimeout = 'clickmissed' }))
            $l.Add((A keys $tag @{ If = @('clickmissed'); Press = @('Enter') }))
        }
        'enter' { $l.Add((A sleep $tag @{ If = @('dialog'); Ms = 300 })); $l.Add((A keys $tag @{ If = @('dialog'); Press = @('Enter') })) }
        'ctrlc' { $l.Add((A sleep $tag @{ If = @('dialog'); Ms = 300 })); $l.Add((A keys $tag @{ If = @('dialog'); Press = @('Ctrl+C') })) }
        default { throw "no L1 variant '$variant'" }
    }
    $l.Add((A wait-file $tag @{ Path = $out; Pattern = 'fvserve exit'; Timeout = 15; OnTimeout = 'hung' }))
    $l.Add((A kill-l1 $tag @{ If = @('hung') }))
    $l.Add((A sleep $tag @{ Ms = 500 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after" }))
    $l.Add((A probe $tag @{ Shell = $shell }))
    $l.Add((A type $tag @{ If = @('!noprobe'); Text = ($shell -eq 'cmd' ? 'type l1_events.log' : 'cat l1_events.log'); Enter = $true; Cmd = $true }))
    $l.Add((A sleep $tag @{ Ms = 700 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_log" }))
    $l.Add((A copy $tag @{ From = $script:L1Log; To = "step${tag}_events.log" }))
    , $l.ToArray()
}

# step 14: the dialog up, the l1_client python killed by its pid (never by image name), the
# terminal checked after 1 s, the server's bash children must end
function New-LifetimeActions {
    $tag = '14'
    $l = [System.Collections.Generic.List[object]]::new()
    $out = Get-RunPath "l1_$tag.out"
    $l.Add((A reset $tag)); $l.Add((A rm $tag @{ Path = $script:L1Log })); $l.Add((A rm $tag @{ Path = $out }))
    $l.Add((A l1-snap $tag))
    $l.Add((A type $tag @{ Text = "python l1_client.py > $(Get-TypedPath 'cmd' "l1_$tag.out")"; Enter = $false; Cmd = $true }))
    $l.Add((A baseline $tag)); $l.Add((A keys $tag @{ Press = @('Enter') }))
    $l.Add((A wait-l1 $tag @{ Out = $out; Timeout = 40 }))
    $l.Add((A wait-up $tag @{ If = @('dialog'); Timeout = 15 }))
    $l.Add((A shot $tag @{ If = @('dialog'); Name = "step${tag}_dialog" }))
    $l.Add((A kill-l1 $tag @{ If = @('dialog') }))
    $l.Add((A sleep $tag @{ Ms = 1000 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after1s" }))
    $l.Add((A probe $tag @{ Shell = 'cmd' }))
    $l.Add((A wait-gone $tag @{ Timeout = 8 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after" }))
    $l.Add((A copy $tag @{ From = $script:L1Log; To = "step${tag}_events.log" }))
    , $l.ToArray()
}

# step 15: the window grown by 3 columns and 2 rows while the dialog is up, OK clicked where the
# re-centred dialog is, the log must hold a resize line; the window is put back afterwards
function New-ResizeL1Actions {
    $tag = '15'
    $l = [System.Collections.Generic.List[object]]::new()
    $out = Get-RunPath "l1_$tag.out"
    $l.Add((A reset $tag)); $l.Add((A rm $tag @{ Path = $script:L1Log })); $l.Add((A rm $tag @{ Path = $out }))
    $l.Add((A l1-snap $tag))
    $l.Add((A type $tag @{ Text = "python l1_client.py > $(Get-TypedPath 'cmd' "l1_$tag.out")"; Enter = $false; Cmd = $true }))
    $l.Add((A baseline $tag)); $l.Add((A keys $tag @{ Press = @('Enter') }))
    $l.Add((A wait-l1 $tag @{ Out = $out; Timeout = 40 }))
    $l.Add((A wait-up $tag @{ If = @('dialog'); Timeout = 15 }))
    $l.Add((A shot $tag @{ If = @('dialog'); Name = "step${tag}_dialog" }))
    $l.Add((A resize $tag @{ If = @('dialog'); Cols = 3; Rows = 2 }))
    $l.Add((A wait-log $tag @{ If = @('dialog'); Pattern = "(?m)^resize\t(\d+)\t(\d+)"; Timeout = 6; OnTimeout = 'noresize' }))
    $l.Add((A sleep $tag @{ If = @('dialog'); Ms = 800 }))
    $l.Add((A shot $tag @{ If = @('dialog'); Name = "step${tag}_resized" }))
    $l.Add((A click $tag @{ If = @('dialog'); Target = 'l1.ok' }))
    $l.Add((A wait-file $tag @{ If = @('dialog'); Path = $out; Pattern = 'fvserve exit'; Timeout = 5; OnTimeout = 'clickmissed' }))
    $l.Add((A keys $tag @{ If = @('clickmissed'); Press = @('Enter') }))
    $l.Add((A wait-file $tag @{ Path = $out; Pattern = 'fvserve exit'; Timeout = 15; OnTimeout = 'hung' }))
    $l.Add((A kill-l1 $tag @{ If = @('hung') }))
    $l.Add((A sleep $tag @{ Ms = 500 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after" }))
    $l.Add((A probe $tag @{ Shell = 'cmd' }))
    $l.Add((A type $tag @{ If = @('!noprobe'); Text = 'type l1_events.log'; Enter = $true; Cmd = $true }))
    $l.Add((A sleep $tag @{ Ms = 700 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_log" }))
    $l.Add((A copy $tag @{ From = $script:L1Log; To = "step${tag}_events.log" }))
    $l.Add((A resize $tag @{ If = @('resized'); Cols = -3; Rows = -2 }))
    , $l.ToArray()
}

# one fvdlg call (Part 2): the typed line records the screen size (stty size), fvdlg's stderr and
# its status in the run folder; MIDDLE = the actions while the dialog is up. NoUp: no dialog to
# wait for (the infobox returns at once).
function New-DlgActions([string]$tag, [string]$shell, [string]$cmd, $middle, [switch]$NoUp, [switch]$Uni, [string]$Line = '', [switch]$PromptRc) {
    $l = [System.Collections.Generic.List[object]]::new()
    $size = Get-RunPath "size_$tag.txt"; $rc = Get-RunPath "rc_$tag.txt"
    $typed = $Line ? $Line : "stty size > $(Get-TypedPath $shell "size_$tag.txt"); $cmd 2> $(Get-TypedPath $shell "dlg_$tag.err"); echo `"rc=`$?`" > $(Get-TypedPath $shell "rc_$tag.txt")"
    # -PromptRc (Ctrl+C): an interactive bash drops the rest of the line when its command dies of
    # SIGINT, so '; echo rc' never runs; PROMPT_COMMAND still sees $? (130) before the next prompt
    if ($PromptRc) { $typed = "PROMPT_COMMAND='echo `"rc=`$?`" > $(Get-TypedPath $shell "rc_$tag.txt"); unset PROMPT_COMMAND'; stty size > $(Get-TypedPath $shell "size_$tag.txt"); $cmd 2> $(Get-TypedPath $shell "dlg_$tag.err")" }
    $l.Add((A reset $tag))
    foreach ($f in "size_$tag.txt", "rc_$tag.txt", "dlg_$tag.err", "loop_$tag.txt") { $l.Add((A rm $tag @{ Path = (Get-RunPath $f) })) }
    # a clean screen first: an infobox (24) stays painted, and the next shots would judge it
    $l.Add((A type $tag @{ Text = 'clear'; Enter = $true; Cmd = $true }))
    $l.Add((A type $tag @{ Text = $typed; Enter = $false; Uni = [bool]$Uni; Cmd = $true }))
    $l.Add((A baseline $tag))
    $l.Add((A keys $tag @{ Press = @('Enter') }))
    if (-not $NoUp) {
        $l.Add((A wait-file $tag @{ Path = $size; Pattern = '\d+ \d+'; Timeout = 15; OnTimeout = 'nosize'; Stop = $rc }))
        $l.Add((A size $tag @{ Path = $size }))
        $l.Add((A wait-up $tag @{ If = @('!ended'); Timeout = 20; Stop = $rc }))
        $l.Add((A shot $tag @{ Name = "step${tag}_dialog" }))
    }
    foreach ($m in @($middle)) { if ($m) { $m.Tag = $tag; $m.If = @(@($m.If | Where-Object { $_ }) + '!ended'); $l.Add($m) } }
    $l.Add((A wait-file $tag @{ Path = $rc; Pattern = 'rc='; Timeout = 15; OnTimeout = 'hung' }))
    $l.Add((A keys $tag @{ If = @('hung'); Press = @('Ctrl+C') }))
    $l.Add((A wait-file $tag @{ If = @('hung'); Path = $rc; Pattern = 'rc='; Timeout = 6; OnTimeout = 'broken' }))
    $l.Add((A sleep $tag @{ Ms = 500 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after" }))
    $l.Add((A probe $tag @{ If = @('!broken'); Shell = $shell }))
    , $l.ToArray()
}

function K([string[]]$press) { A keys '' @{ Press = $press } }

# step 23: five msgboxes in a loop; the loop writes 's I TIME' before and 'e I RC TIME' after each
# call; Enter is pressed once each dialog is on the screen
function New-LoopActions([string]$tag, [string]$shell) {
    $lf = "loop_$tag.txt"
    $typed = "for i in 1 2 3 4 5; do echo `"s `$i `$EPOCHREALTIME`" >> $(Get-TypedPath $shell $lf); bin/fvdlg --msgbox `"Call `$i`" 8 30 2>> $(Get-TypedPath $shell "dlg_$tag.err"); echo `"e `$i `$? `$EPOCHREALTIME`" >> $(Get-TypedPath $shell $lf); done; echo `"rc=`$?`" > $(Get-TypedPath $shell "rc_$tag.txt")"
    $m = [System.Collections.Generic.List[object]]::new()
    foreach ($i in 1..5) {
        $m.Add((A wait-file $tag @{ Path = (Get-RunPath $lf); Pattern = "(?m)^s $i "; Timeout = 20; OnTimeout = "nos$i" }))
        $m.Add((A wait-up $tag @{ Timeout = 15 }))
        $m.Add((A shot $tag @{ Name = "step${tag}_call$i" }))
        $m.Add((A keys $tag @{ Press = @('Enter') }))
        $m.Add((A wait-file $tag @{ Path = (Get-RunPath $lf); Pattern = "(?m)^e $i "; Timeout = 15; OnTimeout = "noe$i" }))
    }
    New-DlgActions $tag $shell '' $m.ToArray() -NoUp -Line $typed
}

# Get-UnitActions ID -> the unit's actions (needs $script:RunDir)
function Get-UnitActions([string]$id) {
    $py = 'python l1_client.py'
    switch -Regex ($id) {
        '^02$' { return New-L1Actions '02' 'cmd' $py 'click' }
        '^07$' { return New-L1Actions '07' 'cmd' $py 'enter' }
        '^08$' { return New-L1Actions '08' 'cmd' $py 'ctrlc' }
        '^09$' { return New-L1Actions '09' 'cmd' "$py C:\bin\msys64\usr\bin\bash.exe" 'click' }
        '^10$' { return New-L1Actions '10' 'cmd' "$py C:\bin\cygwin64\bin\bash.exe" 'click' }
        '^11$' { return New-L1Actions '11' 'cmd' $py 'click' }
        '^12$' { return New-L1Actions '12' 'bash' $py 'click' $true }
        '^13$' { return New-L1Actions '13' 'bash' '/c/bin/msys64/usr/bin/python3 l1_client.py /c/bin/msys64/usr/bin/bash.exe' 'click' }
        '^14$' { return New-LifetimeActions }
        '^15$' { return New-ResizeL1Actions }
        '^27([mc])$' { return New-RepeatActions $Matches[1] }
        default { return New-Part2Actions $id 'bash' $id }
    }
}

# Part 2's steps 16-26 (TAG = the file tag; 27 reuses 16, 17, 21, 23 with its own tags)
function New-Part2Actions([string]$step, [string]$shell, [string]$tag) {
    $l = [System.Collections.Generic.List[object]]::new()
    $add = { param($acts) foreach ($x in @($acts)) { $l.Add($x) } }
    switch ($step) {
        '16' { & $add (New-DlgActions $tag $shell "bin/fvdlg --msgbox 'Hello from fvdlg' 8 40" @((A sleep '' @{ Ms = 300 }), (K 'Enter'))) }
        '17' {
            & $add (New-DlgActions "${tag}a" $shell "bin/fvdlg --yesno 'Continue?' 8 40" @((A sleep '' @{ Ms = 300 }), (K 'Esc')))
            & $add (New-DlgActions "${tag}b" $shell "bin/fvdlg --yesno 'Continue?' 8 40" @((A sleep '' @{ Ms = 300 }), (K 'Tab'), (K 'Enter')))
            & $add (New-DlgActions "${tag}c" $shell "bin/fvdlg --yesno 'Continue?' 8 40" @((A sleep '' @{ Ms = 300 }), (K 'Enter')))
        }
        '18' { & $add (New-DlgActions $tag $shell "bin/fvdlg --inputbox 'Name:' 8 40 bob" @((A sleep '' @{ Ms = 300 }), (A type '' @{ Text = 'alice'; Enter = $false }), (A sleep '' @{ Ms = 300 }), (A shot '' @{ Name = "step${tag}_typed" }), (K 'Enter'))) }
        '19' { & $add (New-DlgActions $tag $shell "bin/fvdlg --checklist 'Pick:' 15 50 6 a Apple on b Banana off c Cherry off" @((A sleep '' @{ Ms = 300 }), (K 'Down'), (K 'Space'), (A sleep '' @{ Ms = 300 }), (A shot '' @{ Name = "step${tag}_marked" }), (K 'Enter'))) }
        '20' {
            & $add (New-DlgActions $tag $shell "bin/fvdlg --menu 'Pick one:' 15 50 5 1 One 2 Two 3 Three" @(
                    (A sleep '' @{ Ms = 300 }), (A click '' @{ Target = 'menu.item2' }), (A sleep '' @{ Ms = 400 }), (A shot '' @{ Name = "step${tag}_clicked" }),
                    (A click '' @{ Target = 'menu.ok' }),
                    (A wait-file '' @{ Path = (Get-RunPath "rc_$tag.txt"); Pattern = 'rc='; Timeout = 5; OnTimeout = 'clickmissed' }),
                    (A keys '' @{ If = @('clickmissed'); Press = @('Enter') })))
        }
        '21' { & $add (New-DlgActions $tag $shell "bin/fvdlg --msgbox 'Hello from fvdlg' 8 40" @((A sleep '' @{ Ms = 400 }), (K 'Ctrl+C')) -PromptRc) }
        '22' {
            & $add (New-DlgActions $tag $shell "bin/fvdlg --msgbox 'Hello from fvdlg' 8 40" @(
                    (A resize '' @{ Cols = 3; Rows = 2 }), (A sleep '' @{ Ms = 1500 }), (A shot '' @{ Name = "step${tag}_resized" }), (K 'Enter')))
            $l.Add((A resize $tag @{ If = @('resized'); Cols = -3; Rows = -2 }))
        }
        '23' { & $add (New-LoopActions $tag $shell) }
        '24' { & $add (New-DlgActions $tag $shell '' @() -NoUp -Uni -Line "bin/fvdlg --infobox 'Working$([char]0x2026)' 6 30 2> $(Get-TypedPath $shell "dlg_$tag.err"); r=`$?; echo after; echo `"rc=`$r`" > $(Get-TypedPath $shell "rc_$tag.txt")") }
        '25' { & $add (New-DlgActions $tag $shell "NO_COLOR=1 bin/fvdlg --msgbox 'No colour' 8 40" @((A sleep '' @{ Ms = 300 }), (K 'Enter'))) }
        '26' {
            & $add (New-DlgActions $tag $shell "bin/fvdlg --yesno 'Continue?' 8 40" @(
                    (A layout '' @{ To = 'ru' }), (A keys '' @{ If = @('!nolayout'); Press = @('PhysY') }), (A layout '' @{ To = 'us' }),
                    (A wait-file '' @{ Path = (Get-RunPath "rc_$tag.txt"); Pattern = 'rc='; Timeout = 4; OnTimeout = 'noanswer' }),
                    (A keys '' @{ If = @('noanswer'); Press = @('Esc') })))
        }
        default { throw "no actions for step '$step'" }
    }
    , $l.ToArray()
}

# step 27: 16, 17, 21 and 23 again in mintty (m) / conhost (c)
function New-RepeatActions([string]$which) {
    $l = [System.Collections.Generic.List[object]]::new()
    foreach ($s in '16', '17', '21', '23') { foreach ($x in (New-Part2Actions $s 'bash' "27$which-$s")) { $l.Add($x) } }
    , $l.ToArray()
}

# ---- the run context and the executor --------------------------------------------------------------
function New-Rec { @{ Flags = [System.Collections.Generic.HashSet[string]]::new(); Notes = [System.Collections.Generic.List[string]]::new(); Shots = [ordered]@{}; Data = @{ Pre = @(); Since = $null; Desc = @(); KillAt = $null; GoneMs = $null; Size = $null } } }

function New-LdContext([bool]$live, [string]$runDir, [int]$maxMinutes) {
    @{ Live = $live; RunDir = $runDir; Session = $null; Cols = 120; Rows = 30; Rec = [ordered]@{}; Base = $null
        Deadline = [DateTime]::UtcNow.AddMinutes($maxMinutes); Opened = [System.Collections.Generic.List[object]]::new()
        UnitErrors = [ordered]@{}; Plan = [System.Collections.Generic.List[string]]::new(); Sent = [System.Collections.Generic.List[string]]::new()
        UsHkl = [IntPtr]::Zero; RuHkl = [IntPtr]::Zero }
}

function Add-Plan($ctx, [string]$s) { $ctx.Plan.Add($s) }

# the If of an action against the unit's flags
function Test-ActionIf($rec, $cond) {
    foreach ($c in @($cond)) {
        if (-not $c) { continue }
        $neg = $c.StartsWith('!'); $f = $c.TrimStart('!')
        $has = $rec -and $rec.Flags.Contains($f)
        if ($neg -eq $has) { return $false }
    }
    $true
}

# the time cap, and in live mode the owner checks of the wrapper (mouse moved, key held, abort keys)
function Test-Owner($ctx) {
    if ([DateTime]::UtcNow -gt $ctx.Deadline) { throw [TcAuto.AbortException]::new("the run is over -MaxMinutes $($script:LD.MaxMinutes)") }
    if (-not $ctx.Live -or [TcAuto.Inj]::Target -eq [IntPtr]::Zero) { return }
    if (-not [TcAuto.W]::IsWindow([TcAuto.Inj]::Target)) {
        if ($ctx.Session) { $ctx.Session.Broken = $true }
        [TcAuto.Inj]::Target = [IntPtr]::Zero
        throw 'LD-WINDOW-GONE: the terminal window closed'
    }
    $why = [TcAuto.Inj]::Idle()
    if ($why) {
        [TcAuto.Inj]::Note("ABORT: $why"); [TcAuto.Inj]::Aborted = $true; [TcAuto.Inj]::ReleaseAll(); Sync-InjLog
        throw [TcAuto.AbortException]::new($why)
    }
}

function Wait-Ms($ctx, [int]$ms) {
    if (-not $ctx.Live) { return }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $ms) { Test-Owner $ctx; Start-Sleep -Milliseconds ([math]::Min(50, [math]::Max(1, $ms - $sw.ElapsedMilliseconds))) }
}

# Wait-Until CTX SECONDS COND: COND polled every 100 ms (owner checks between); $true when it held
function Wait-Until($ctx, [double]$seconds, [scriptblock]$cond) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($true) {
        if (& $cond) { return $true }
        if ($sw.Elapsed.TotalSeconds -ge $seconds) { return $false }
        Test-Owner $ctx
        Start-Sleep -Milliseconds 100
    }
}

# a file another process holds open for writing (python's log): read shared; $null when missing
function Read-Shared([string]$path) {
    if (-not [System.IO.File]::Exists($path)) { return $null }
    try {
        $fs = [System.IO.FileStream]::new($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete)
        try { $sr = [System.IO.StreamReader]::new($fs, [System.Text.Encoding]::UTF8); return $sr.ReadToEnd() } finally { $fs.Dispose() }
    } catch { return $null }
}

function Test-FileMatch([string]$path, [string]$pattern) {
    $t = Read-Shared $path
    if ($null -eq $t) { return $false }
    if (-not $pattern) { return $true }
    $t -match $pattern
}

# the client area of a window as 32bpp pixels; SAVEPATH: also written as PNG
function Get-ClientShot([IntPtr]$hwnd, [string]$savePath = '') {
    $c = [TcAuto.W]::Client($hwnd)
    $w = $c.Right - $c.Left; $h = $c.Bottom - $c.Top
    if ($w -le 0 -or $h -le 0) { return $null }
    $fmt = [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
    $bmp = [System.Drawing.Bitmap]::new($w, $h, $fmt)
    try {
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try { $g.CopyFromScreen($c.Left, $c.Top, 0, 0, [System.Drawing.Size]::new($w, $h)) } finally { $g.Dispose() }
        $d = $bmp.LockBits([System.Drawing.Rectangle]::new(0, 0, $w, $h), [System.Drawing.Imaging.ImageLockMode]::ReadOnly, $fmt)
        $buf = [byte[]]::new($d.Stride * $h)
        [System.Runtime.InteropServices.Marshal]::Copy($d.Scan0, $buf, 0, $buf.Length)
        $bmp.UnlockBits($d)
        if ($savePath) { $bmp.Save($savePath, [System.Drawing.Imaging.ImageFormat]::Png) }
        @{ Bytes = $buf; W = $w; H = $h }
    } finally { $bmp.Dispose() }
}

# the byte offset of the text area in a client capture (W x H, 32bpp rows): the rows above it
# (Windows Terminal's tab row: autodrive's padding table) are left out of the ink / colour shares
function Get-TextAreaOffset([string]$terminal, [double]$scale, [int]$w, [int]$h) {
    $p = $script:Padding[$script:GridTerm[$terminal]]
    $rows = [int][math]::Min([math]::Max(0, [math]::Round($p[1] * $scale)), [math]::Max(0, $h - 1))
    $rows * $w * 4
}

# before a new command line: 250 ms, then (at most 2 s) until two captures 120 ms apart are the
# same (the prompt drawn; keys typed while the shell still works were garbled under ConPTY)
function Wait-Quiet($ctx) {
    Wait-Ms $ctx 250
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $prev = $null
    while ($sw.ElapsedMilliseconds -lt 2000) {
        Test-Owner $ctx
        $s = Get-ClientShot $ctx.Session.Win.Hwnd
        if ($prev -and $s -and [TcLive.Pix]::Diff($prev.Bytes, $s.Bytes) -lt 0.003) { return }
        $prev = $s
        Start-Sleep -Milliseconds 120
    }
}

# the screen changed from the baseline by more than MIN and holds still (two captures 120 ms apart
# within 0.5 %: a blinking cursor is one cell); STOP: a file whose appearance ends the wait
function Wait-ScreenUp($ctx, [int]$timeoutSec, [double]$min = 0.10, [string]$stop = '') {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $prev = $null; $d = 0.0
    while ($sw.Elapsed.TotalSeconds -lt $timeoutSec) {
        Test-Owner $ctx
        if ($stop -and [System.IO.File]::Exists($stop)) { return @{ Ok = $false; Stopped = $true; Ms = $sw.ElapsedMilliseconds; Diff = $d } }
        $s = Get-ClientShot $ctx.Session.Win.Hwnd
        if ($s) {
            $d = $ctx.Base ? [TcLive.Pix]::Diff($ctx.Base.Bytes, $s.Bytes) : 1.0
            if ($prev -and $d -gt $min -and [TcLive.Pix]::Diff($prev.Bytes, $s.Bytes) -lt 0.005) { return @{ Ok = $true; Stopped = $false; Ms = $sw.ElapsedMilliseconds; Diff = $d } }
            $prev = $s
        }
        Start-Sleep -Milliseconds 120
    }
    @{ Ok = $false; Stopped = $false; Ms = $sw.ElapsedMilliseconds; Diff = $d }
}

function Get-LayoutHkl([int]$lang) {
    $n = [TcAuto.W]::GetKeyboardLayoutList(0, $null)
    $list = [IntPtr[]]::new($n)
    [void][TcAuto.W]::GetKeyboardLayoutList($n, $list)
    foreach ($h in $list) { if (($h.ToInt64() -band 0xFFFF) -eq $lang) { return $h } }
    [IntPtr]::Zero
}

# the python processes running l1_client.py (native or MSYS2), from one Win32_Process snapshot
function Get-L1Pythons($all) {
    @($all | Where-Object { $_.Name -match '^python[\d.]*\.exe$' -and $_.CommandLine -and $_.CommandLine -like '*l1_client.py*' })
}
function Get-Descendants($all, [int]$root) {
    $out = [System.Collections.Generic.List[object]]::new()
    $queue = [System.Collections.Generic.Queue[int]]::new(); $queue.Enqueue($root)
    while ($queue.Count) {
        $p = $queue.Dequeue()
        foreach ($c in @($all | Where-Object { $_.ParentProcessId -eq $p -and $_.ProcessId -ne $root })) {
            if (@($out | Where-Object { $_.ProcessId -eq $c.ProcessId }).Count) { continue }
            $out.Add($c); $queue.Enqueue([int]$c.ProcessId)
        }
    }
    , $out.ToArray()
}

# a recorded process still alive and still the same one (pid, image name, start time)
function Test-SameProcess($rec) {
    $p = Get-Process -Id $rec.Pid -ErrorAction SilentlyContinue
    if (-not $p) { return $false }
    try { return ($p.ProcessName -eq $rec.Name -and $p.StartTime -eq $rec.Start) } catch { return $false }
}
function ConvertTo-ProcRec($cim) {
    $p = Get-Process -Id $cim.ProcessId -ErrorAction SilentlyContinue
    if (-not $p) { return $null }
    $st = $null; try { $st = $p.StartTime } catch { }
    @{ Pid = [int]$cim.ProcessId; Name = $p.ProcessName; Start = $st; Cmd = $cim.CommandLine }
}

function Invoke-Type($ctx, [string]$text, [bool]$enter, [bool]$uni = $false, [bool]$cmd = $false) {
    $batches = [System.Collections.Generic.List[object]]::new()
    foreach ($b in (ConvertTo-KeyBatches $text $uni)) { $batches.Add($b) }
    if ($enter) { $batches.Add((Get-NamedKeyBatch 'Enter')) }
    if (-not $ctx.Live) {
        $n0 = [TcAuto.Inj]::Plan.Count
        foreach ($b in $batches) { Send-LdBatch $b }
        foreach ($p in [TcAuto.Inj]::Plan) { $ctx.Sent.Add($p) }
        Add-Plan $ctx ("  type '$text'" + ($enter ? ' + Enter' : '') + " -> $([TcAuto.Inj]::Plan.Count - $n0) SendInput batches")
        [TcAuto.Inj]::Plan.Clear()
        return
    }
    if ($cmd) { Wait-Quiet $ctx }     # a new command line: the prompt first
    Write-DLog ("type '$text'" + ($enter ? ' + Enter' : ''))
    foreach ($b in $batches) {
        Send-LdBatch $b
        [TcAuto.Inj]::AllowFrontRecovery = $false     # from now on a lost foreground aborts
        Wait-Ms $ctx 12
    }
}

function Invoke-Key($ctx, [string]$name) {
    $b = Get-NamedKeyBatch $name
    if (-not $ctx.Live) {
        Send-LdBatch $b
        foreach ($p in [TcAuto.Inj]::Plan) { $ctx.Sent.Add($p) }
        Add-Plan $ctx "  key ${name}: $([TcAuto.Inj]::Describe($b))"
        [TcAuto.Inj]::Plan.Clear()
        return
    }
    Write-DLog "key $name"
    Send-LdBatch $b
    [TcAuto.Inj]::AllowFrontRecovery = $false
}

# the client rectangle, scale and terminal of the window (dry: a made-up 120x30 screen of 9x18 cells)
function Get-ClickGeometry($ctx) {
    $t = $ctx.Session.Spec.Terminal
    if ($ctx.Live) { return @{ Client = [TcAuto.W]::Client($ctx.Session.Win.Hwnd); Scale = (Get-Scale $ctx.Session.Win.Hwnd); Terminal = $t } }
    $p = $script:Padding[$script:GridTerm[$t]]
    $fake = [TcAuto.RECT]@{ Left = 100; Top = 100; Right = 100 + $ctx.Cols * 9 + $p[0] + $p[2]; Bottom = 100 + $ctx.Rows * 18 + $p[1] + $p[3] }
    @{ Client = $fake; Scale = 1.0; Terminal = $t }
}

function Invoke-Click($ctx, $rec, [string]$target) {
    $cells = switch ($target) {
        'l1.field' { (Get-L1Cells $ctx.Cols $ctx.Rows).Field }
        'l1.ok' { (Get-L1Cells $ctx.Cols $ctx.Rows).Ok }
        'menu.item2' { (Get-MenuCells $ctx.Cols $ctx.Rows).Item2 }
        'menu.ok' { (Get-MenuCells $ctx.Cols $ctx.Rows).Ok }
        default { throw "no click target '$target'" }
    }
    $g = Get-ClickGeometry $ctx
    $pt = Get-CellPoint $g.Client $ctx.Cols $ctx.Rows $g.Terminal $g.Scale $cells[0] $cells[1]
    $what = "click $target cell $($cells[0]),$($cells[1]) of $($ctx.Cols)x$($ctx.Rows) -> pixel $($pt.X),$($pt.Y)"
    if ($rec) { $rec.Notes.Add($what) }
    $move = @((New-MouseEv move $pt.X $pt.Y))
    $click = @((New-MouseEv down 1), (New-MouseEv up 1))
    if (-not $ctx.Live) {
        Send-LdBatch $move; Send-LdBatch $click
        foreach ($p in [TcAuto.Inj]::Plan) { $ctx.Sent.Add($p) }
        Add-Plan $ctx "  $what"
        [TcAuto.Inj]::Plan.Clear()
        return
    }
    Write-DLog $what
    Send-LdBatch $move
    Wait-Ms $ctx 60
    Send-LdBatch $click
}

function Invoke-Resize($ctx, $rec, [int]$dc, [int]$dr) {
    if (-not $ctx.Live) { Add-Plan $ctx "  resize the window by $dc columns, $dr rows (SetWindowPos, no input)"; if ($rec -and $dc -gt 0) { [void]$rec.Flags.Add('resized') }; return }
    $h = $ctx.Session.Win.Hwnd
    $g = Get-ClickGeometry $ctx
    $pt = Get-CellPoint $g.Client $ctx.Cols $ctx.Rows $g.Terminal $g.Scale 0 0
    $px = Get-ResizePixels $pt.Cw $pt.Ch $dc $dr
    $r = [TcAuto.RECT]::new()
    [void][TcAuto.W]::GetWindowRect($h, [ref]$r)
    $w = ($r.Right - $r.Left) + $px[0]; $hh = ($r.Bottom - $r.Top) + $px[1]
    $ok = [TcAuto.W]::SetWindowPos($h, [IntPtr]::Zero, 0, 0, $w, $hh, 0x0016)   # NOMOVE|NOZORDER|NOACTIVATE
    Write-DLog "resize by $dc,$dr cells ($($px[0]),$($px[1]) px): SetWindowPos ${w}x$hh = $ok"
    if ($rec) {
        $rec.Notes.Add("window resized by $dc columns, $dr rows ($($px[0])x$($px[1]) px)")
        if ($dc -gt 0) { [void]$rec.Flags.Add('resized') }
    }
    $ctx.Cols += $dc; $ctx.Rows += $dr      # until the program reports the new size
}

function Invoke-LdAction($ctx, $a) {
    $rec = $a.Tag ? $ctx.Rec[$a.Tag] : $null
    if ($a.Op -ne 'reset' -and $a.If -and -not (Test-ActionIf $rec $a.If)) { return }
    $live = $ctx.Live
    $leaf = { param($p) Split-Path -Leaf $p }
    switch ($a.Op) {
        'reset' { $ctx.Rec[$a.Tag] = New-Rec; if (-not $live) { Add-Plan $ctx "-- [$($a.Tag)]" } }
        'type' { Invoke-Type $ctx $a.Text ([bool]$a.Enter) ([bool]$a.Uni) ([bool]$a.Cmd) }
        'keys' { foreach ($k in $a.Press) { Invoke-Key $ctx $k; Wait-Ms $ctx 150 } }
        'sleep' { Wait-Ms $ctx $a.Ms }
        'rm' { if ($live) { Remove-Item -LiteralPath $a.Path -ErrorAction SilentlyContinue } }
        'baseline' { if ($live) { $ctx.Base = Get-ClientShot $ctx.Session.Win.Hwnd } else { Add-Plan $ctx '  (screen baseline captured)' } }
        'wait-file' {
            if (-not $live) { Add-Plan $ctx "  wait for $(& $leaf $a.Path)$($a.Pattern ? " matching /$($a.Pattern)/" : '') (<= $($a.Timeout) s$($a.OnTimeout ? ", else flag $($a.OnTimeout)" : ''))"; return }
            $p = $a.Path; $pat = $a.Pattern; $stop = $a.Stop
            $ok = Wait-Until $ctx $a.Timeout { (Test-FileMatch $p $pat) -or ($stop -and [System.IO.File]::Exists($stop)) }
            if ($ok -and -not (Test-FileMatch $p $pat)) {
                [void]$rec.Flags.Add('ended'); $rec.Notes.Add("$(& $leaf $stop) came before $(& $leaf $p): the program ended at once")
                Write-DLog "[$($a.Tag)] $(& $leaf $stop) came before $(& $leaf $p)"
            } elseif (-not $ok) {
                if ($a.OnTimeout) { [void]$rec.Flags.Add($a.OnTimeout) }
                $rec.Notes.Add("no $(& $leaf $p) within $($a.Timeout) s")
                Write-DLog "[$($a.Tag)] timeout: no $(& $leaf $p)$($pat ? " matching /$pat/" : '') within $($a.Timeout) s"
            }
        }
        'wait-l1' {
            if (-not $live) { Add-Plan $ctx "  wait for the hello line in l1_events.log or 'fvserve exit' in $(& $leaf $a.Out) (<= $($a.Timeout) s)"; [void]$rec.Flags.Add('dialog'); return }
            $out = $a.Out; $log = $script:L1Log
            $state = @{ V = $null }
            $ok = Wait-Until $ctx $a.Timeout {
                $t = Read-Shared $log
                if ($t -and $t -match "(?m)^hello\tfvserve\t\d+\t(\d+)\t(\d+)") { $state.V = @('dialog', [int]$Matches[1], [int]$Matches[2]); return $true }
                if (Test-FileMatch $out 'fvserve exit') { $state.V = @('ended'); return $true }
                $false
            }
            if ($ok) {
                [void]$rec.Flags.Add($state.V[0])
                if ($state.V[0] -eq 'dialog') { $ctx.Cols = $state.V[1]; $ctx.Rows = $state.V[2]; $rec.Data.Size = "$($ctx.Cols)x$($ctx.Rows)" }
                Write-DLog "[$($a.Tag)] l1: $($state.V -join ' ')"
            } else {
                [void]$rec.Flags.Add('timeout'); $rec.Notes.Add("neither a hello line nor the exit line within $($a.Timeout) s")
                Write-DLog "[$($a.Tag)] l1: timeout"
            }
        }
        'wait-up' {
            if (-not $live) { Add-Plan $ctx "  wait until the screen changed from the baseline and holds still (<= $($a.Timeout) s)"; return }
            $r = Wait-ScreenUp $ctx $a.Timeout 0.10 ($a.Stop ?? '')
            $rec.Data["up$($rec.Data.Count)"] = $r.Ms
            if ($r.Stopped) { [void]$rec.Flags.Add('ended'); $rec.Notes.Add('the program ended before its dialog was seen'); Write-DLog "[$($a.Tag)] ended before the screen changed" }
            elseif ($r.Ok) { Write-DLog ("[$($a.Tag)] screen up after {0} ms (changed {1:P0})" -f $r.Ms, $r.Diff) }
            else { [void]$rec.Flags.Add('noup'); $rec.Notes.Add(("the screen did not change and settle within {0} s (changed {1:P0})" -f $a.Timeout, $r.Diff)); Write-DLog "[$($a.Tag)] screen not up" }
        }
        'size' {
            if (-not $live) { Add-Plan $ctx "  screen size from $(& $leaf $a.Path)"; return }
            $t = Read-Shared $a.Path
            if ($t -and $t -match '(\d+)\s+(\d+)') { $ctx.Rows = [int]$Matches[1]; $ctx.Cols = [int]$Matches[2]; $rec.Data.Size = "$($ctx.Cols)x$($ctx.Rows)" }
        }
        'shot' {
            if (-not $live) { Add-Plan $ctx "  screenshot $($a.Name).png"; return }
            $path = Get-RunPath "$($a.Name).png"
            $s = Get-ClientShot $ctx.Session.Win.Hwnd $path
            if ($s) {
                $from = Get-TextAreaOffset $ctx.Session.Spec.Terminal (Get-Scale $ctx.Session.Win.Hwnd) $s.W $s.H
                $rec.Shots[$a.Name] = @{ File = "$($a.Name).png"; Ink = [TcLive.Pix]::Ink($s.Bytes, $from); Sat = [TcLive.Pix]::Sat($s.Bytes, $from) }
                Write-DLog ("[$($a.Tag)] screenshot $($a.Name).png (ink {0:P0}, colour {1:P1})" -f $rec.Shots[$a.Name].Ink, $rec.Shots[$a.Name].Sat)
            }
        }
        'click' { Invoke-Click $ctx $rec $a.Target }
        'resize' { Invoke-Resize $ctx $rec $a.Cols $a.Rows }
        'wait-log' {
            if (-not $live) { Add-Plan $ctx "  wait for /$($a.Pattern)/ in l1_events.log (<= $($a.Timeout) s)"; return }
            $log = $script:L1Log; $pat = $a.Pattern
            $state = @{ M = $null }
            $ok = Wait-Until $ctx $a.Timeout { $t = Read-Shared $log; if ($t -and $t -match $pat) { $state.M = $Matches; return $true }; $false }
            if ($ok) {
                if ($state.M.Count -ge 3) { $ctx.Cols = [int]$state.M[1]; $ctx.Rows = [int]$state.M[2] }
                $rec.Notes.Add("log: $($state.M[0])")
            } else {
                if ($a.OnTimeout) { [void]$rec.Flags.Add($a.OnTimeout) }
                $rec.Notes.Add("no /$pat/ in the log within $($a.Timeout) s")
            }
        }
        'l1-snap' {
            if (-not $live) { Add-Plan $ctx '  (note the l1_client pythons already running: never touched)'; return }
            $rec.Data.Pre = @((Get-L1Pythons (Get-CimInstance Win32_Process)) | ForEach-Object { [int]$_.ProcessId })
            $rec.Data.Since = (Get-Date).AddSeconds(-2)
        }
        'kill-l1' {
            if (-not $live) { Add-Plan $ctx '  stop the l1_client python started by this step (by its pid, never by image name)'; return }
            $all = @(Get-CimInstance Win32_Process)
            $pre = @($rec.Data.Pre); $since = $rec.Data.Since
            $mine = @(Get-L1Pythons $all | Where-Object { $pre -notcontains [int]$_.ProcessId -and $_.CreationDate -ge $since })
            if ($mine.Count -eq 0) { [void]$rec.Flags.Add('pygone') }
            if ($mine.Count -ne 1) { $rec.Notes.Add("kill: $($mine.Count) l1_client pythons of this step found; none stopped"); Write-DLog "[$($a.Tag)] kill: $($mine.Count) candidates, nothing stopped"; return }
            $py = ConvertTo-ProcRec $mine[0]
            $desc = @((Get-Descendants $all ([int]$mine[0].ProcessId)) | ForEach-Object { ConvertTo-ProcRec $_ } | Where-Object { $_ })
            $rec.Data.Desc = $desc
            if ($py -and (Test-SameProcess $py)) {
                Stop-Process -Id $py.Pid -Force
                $rec.Data.KillAt = [DateTime]::UtcNow
                [void]$rec.Flags.Add('killed')
                $rec.Notes.Add("stopped python pid $($py.Pid); its children: $(($desc | ForEach-Object { "$($_.Name) $($_.Pid)" }) -join ', ')")
                Write-DLog "[$($a.Tag)] stopped python pid $($py.Pid) ($($py.Cmd)); children $(($desc | ForEach-Object { "$($_.Name):$($_.Pid)" }) -join ' ')"
            }
        }
        'wait-gone' {
            if (-not $live) { Add-Plan $ctx "  wait until the python's children (fvserve's bash) have ended (<= $($a.Timeout) s; then they are stopped by their recorded pid)"; return }
            $desc = @($rec.Data.Desc)
            if (-not $desc.Count) { return }
            $ok = Wait-Until $ctx $a.Timeout { @($desc | Where-Object { Test-SameProcess $_ }).Count -eq 0 }
            $ms = $rec.Data.KillAt ? [int]([DateTime]::UtcNow - $rec.Data.KillAt).TotalMilliseconds : -1
            if ($ok) { $rec.Data.GoneMs = $ms; $rec.Notes.Add("the children ended within $ms ms of the kill") }
            else {
                [void]$rec.Flags.Add('lingered')
                $left = @($desc | Where-Object { Test-SameProcess $_ })
                $rec.Notes.Add("still running $($a.Timeout) s after the kill: $(($left | ForEach-Object { "$($_.Name) $($_.Pid)" }) -join ', '); stopped by pid")
                foreach ($p in $left) { Stop-Process -Id $p.Pid -Force -ErrorAction SilentlyContinue }
            }
        }
        'layout' {
            $hkl = $a.To -eq 'ru' ? $ctx.RuHkl : $ctx.UsHkl
            if (-not $live) { Add-Plan $ctx "  keyboard layout of the window -> $($a.To) (WM_INPUTLANGCHANGEREQUEST, no input)"; return }
            if ($hkl -eq [IntPtr]::Zero -or -not (Set-TargetLayout $ctx.Session.Win.Hwnd $hkl)) {
                [void]$rec.Flags.Add('nolayout'); $rec.Notes.Add("the layout did not switch to $($a.To)")
            } else { $rec.Notes.Add("layout $($a.To) ($(Format-Hkl $hkl))") }
            Write-DLog "[$($a.Tag)] layout -> $($a.To): $(Format-Hkl (Get-TargetHkl $ctx.Session.Win.Hwnd))"
        }
        'copy' {
            if (-not $live) { Add-Plan $ctx "  copy $(& $leaf $a.From) -> $($a.To)"; return }
            $t = Read-Shared $a.From
            if ($null -ne $t) { Write-LfFile (Get-RunPath $a.To) $t }
        }
        'probe' {
            $tag = $a.Tag
            $f = "echo_$tag.txt"
            $text = "echo ECHO_OK_$tag > $(Get-TypedPath $a.Shell $f)"
            if (-not $live) { Invoke-Type $ctx $text $true; Add-Plan $ctx "  wait for $f (<= 8 s): the shell reads lines again"; return }
            Remove-Item -LiteralPath (Get-RunPath $f) -ErrorAction SilentlyContinue
            Invoke-Type $ctx $text $true $false $true
            $p = Get-RunPath $f
            $ok = Wait-Until $ctx 8 { Test-FileMatch $p "ECHO_OK_$tag" }
            if ($ok) { [void]$rec.Flags.Add('probe') }
            else { [void]$rec.Flags.Add('noprobe'); $rec.Notes.Add('the echo probe did not arrive within 8 s'); if ($ctx.Session) { $ctx.Session.Broken = $true } }
        }
        default { throw "unknown action '$($a.Op)'" }
    }
}

# ---- opening and closing the windows ---------------------------------------------------------------
function Find-NewWindow([string]$cls, $before, [string]$title, [int]$timeoutSec) {
    $old = [System.Collections.Generic.HashSet[long]]::new()
    foreach ($h in $before) { [void]$old.Add($h.ToInt64()) }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $timeoutSec) {
        $new = @([TcLive.Wins]::OfClass($cls) | Where-Object { -not $old.Contains($_.ToInt64()) })
        if ($new.Count -eq 1) { return $new[0] }
        if ($new.Count -gt 1) {
            $t = @($new | Where-Object { [TcAuto.W]::TitleMatches([TcAuto.W]::Text($_), $title) })
            if ($t.Count -eq 1) { return $t[0] }
        }
        Start-Sleep -Milliseconds 200
    }
    [IntPtr]::Zero
}

function Open-Session($ctx, [string]$name) {
    $spec = $script:SessionSpecs[$name]
    $nonce = $ctx.Live ? [guid]::NewGuid().ToString('N').Substring(0, 10) : 'NONCE'
    $cmd = Get-SessionLaunch $name $nonce
    $s = @{ Name = $name; Spec = $spec; Nonce = $nonce; Win = $null; Proc = $null; Broken = $false }
    $ctx.Session = $s
    $setup = Get-SetupLines $name $ctx.RunDir $script:LD.Term
    if (-not $ctx.Live) {
        Add-Plan $ctx "== open $name ($($spec.What)): $($cmd.Exe) $($cmd.Args)"
        Add-Plan $ctx "  window: the one new visible window of class $($spec.Class) (title LD-NONCE); US layout, CapsLock off"
        foreach ($line in $setup) { Invoke-Type $ctx $line $true }
        Add-Plan $ctx "  wait for ready_$name.txt (<= 30 s)"
        return
    }
    $before = [TcLive.Wins]::OfClass($spec.Class)
    Write-DLog "=== open ${name}: $($cmd.Exe) $($cmd.Args)"
    $proc = Invoke-WithScrubbedEnv $cmd.Msystem { Start-Process -FilePath $cmd.Exe -ArgumentList $cmd.Args -WorkingDirectory $script:TcRepo -PassThru }
    $s.Proc = $proc
    $hwnd = Find-NewWindow $spec.Class $before "LD-$nonce" 30
    if ($hwnd -eq [IntPtr]::Zero) { $s.Broken = $true; throw "LD-NO-WINDOW: no new $($spec.Class) window within 30 s" }
    $s.Win = @{ Hwnd = $hwnd; Class = [TcAuto.W]::Cls($hwnd); Pid = [TcAuto.W]::Pid($hwnd) }
    $ctx.Opened.Add(@{ Name = $name; Hwnd = $hwnd; Class = $s.Win.Class; Pid = $s.Win.Pid })
    Write-DLog ("${name}: window 0x{0:X} class {1} pid {2} title '{3}'" -f $hwnd.ToInt64(), $s.Win.Class, $s.Win.Pid, [TcAuto.W]::Text($hwnd))
    [TcAuto.Inj]::Target = $hwnd
    [TcAuto.Inj]::AllowFrontRecovery = $true          # until the first key only
    # a fresh console window's thread can report no layout (00000000) for a while: wait, then
    # just request US (the layout is global here); the ready file below proves the typing
    for ($k = 0; $k -lt 20 -and (Get-TargetHkl $hwnd) -eq [IntPtr]::Zero; $k++) { Wait-Ms $ctx 100 }
    if ((Get-TargetHkl $hwnd) -eq [IntPtr]::Zero) {
        if ($ctx.UsHkl -ne [IntPtr]::Zero) { [void][TcAuto.W]::PostMessage($hwnd, 0x0050, [IntPtr]::Zero, $ctx.UsHkl) }
        Write-DLog "${name}: the window reports no layout (00000000); US requested, the ready file checks the typing"
    } elseif ((Format-Hkl (Get-TargetHkl $hwnd)) -ne '04090409') {
        if ($ctx.UsHkl -eq [IntPtr]::Zero) { throw [TcAuto.AbortException]::new('the US keyboard layout (00000409) is not installed') }
        if (-not (Set-TargetLayout $hwnd $ctx.UsHkl)) { throw [TcAuto.AbortException]::new("the window did not switch to the US layout (still $(Format-Hkl (Get-TargetHkl $hwnd)))") }
        Write-DLog "${name}: layout switched to 04090409"
    }
    Wait-Ms $ctx ($spec.Shell -eq 'bash' ? 2500 : 1200)
    if ([TcAuto.W]::LockOn(0x14)) {
        Send-LdBatch (New-KeyBatch @() 'CapsLock'); Start-Sleep -Milliseconds 100
        [TcAuto.Inj]::AllowFrontRecovery = $false
        if ([TcAuto.W]::LockOn(0x14)) { throw [TcAuto.AbortException]::new('CapsLock did not turn off') }
        Write-DLog "${name}: CapsLock turned off"
    }
    $k = 0
    foreach ($line in $setup) {
        Invoke-Type $ctx $line $true $false $true
        if ($k -eq 0 -and $spec.Inner) { Wait-Ms $ctx 2500 }      # conhost: bash starts first
        $k++
    }
    $ready = Get-RunPath "ready_$name.txt"
    if (-not (Wait-Until $ctx 30 { Test-FileMatch $ready 'READY' })) { $s.Broken = $true; throw "LD-NOT-READY: the shell of $name did not write ready_$name.txt within 30 s" }
    Write-DLog "${name}: ready"
}

# the window ends: 'exit 0' typed (bash in conhost: twice) when it is healthy, else / then WM_CLOSE
# to the same window (handle, class, pid re-checked); mintty / conhost windows that stay are
# stopped by the window's own pid; never Windows Terminal's shared process
function Close-Session($ctx, [bool]$typeExit = $true) {
    $s = $ctx.Session
    if (-not $s) { return }
    if (-not $ctx.Live) { Add-Plan $ctx "== close $($s.Name): type 'exit 0'$($s.Spec.Inner ? ' (twice)' : ''), then WM_CLOSE if the window stays"; Invoke-Type $ctx 'exit 0' $true; $ctx.Session = $null; return }
    $pending = $null
    try {
        if (-not $s.Win) { return }
        $h = $s.Win.Hwnd
        $gone = { -not [TcAuto.W]::IsWindow($h) }
        if ($typeExit -and -not $s.Broken -and -not (& $gone) -and -not [TcAuto.Inj]::Aborted) {
            # (an abort while typing: the window is still closed below, without input; then rethrown)
            try {
                $n = $s.Spec.Inner ? 2 : 1
                for ($k = 0; $k -lt $n -and -not (& $gone); $k++) {
                    Invoke-Type $ctx 'exit 0' $true $false $true
                    for ($j = 0; $j -lt 25 -and -not (& $gone); $j++) { Start-Sleep -Milliseconds 200 }
                }
            } catch { if ($_.Exception.Message -notmatch 'LD-WINDOW-GONE') { $pending = $_ } }
        }
        [TcAuto.Inj]::Target = [IntPtr]::Zero
        if (& $gone) { Write-DLog "$($s.Name): window closed"; return }
        $same = [TcAuto.W]::IsWindow($h) -and [TcAuto.W]::Cls($h) -eq $s.Win.Class -and [TcAuto.W]::Pid($h) -eq $s.Win.Pid
        if (-not $same) { Write-DLog "WARN $($s.Name): the handle no longer matches the opened window; not closed"; return }
        Write-DLog "$($s.Name): WM_CLOSE to 0x$($h.ToString('X'))"
        [void][TcAuto.W]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
        for ($j = 0; $j -lt 30 -and -not (& $gone); $j++) { Start-Sleep -Milliseconds 200 }
        if (& $gone) { Write-DLog "$($s.Name): window closed"; return }
        if ($s.Spec.Terminal -ne 'wt') {
            $p = Get-Process -Id $s.Win.Pid -ErrorAction SilentlyContinue
            if ($p -and $p.ProcessName -in 'mintty', 'conhost', 'OpenConsole') { Stop-Process -Id $p.Id -Force; Write-DLog "$($s.Name): stopped the window's process $($p.ProcessName) $($p.Id)"; return }
        }
        Write-DLog "WARN $($s.Name): the window stays open; no key is sent to it"
    } finally {
        $ctx.Session = $null
        [TcAuto.Inj]::Target = [IntPtr]::Zero
        if ($pending) { throw $pending }
    }
}

# one unit: its window (opened / switched), its actions; window trouble fails the unit only
function Invoke-Unit($ctx, [string]$id, $units) {
    $un = $units[$id]
    if (-not $ctx.Live) { Add-Plan $ctx ""; Add-Plan $ctx "=== unit $id (steps $($un.Steps -join ',')) in $($un.Session)" }
    try {
        if ($ctx.Session -and ($ctx.Session.Name -ne $un.Session -or $ctx.Session.Broken)) { Close-Session $ctx (-not $ctx.Session.Broken) }
        if (-not $ctx.Session) { Open-Session $ctx $un.Session }
        $before = @($ctx.Rec.Keys)
        foreach ($a in (Get-UnitActions $id)) { Invoke-LdAction $ctx $a }
        # only this unit's records: an earlier broken window was already replaced
        foreach ($k in @($ctx.Rec.Keys)) { if ($before -notcontains $k -and $ctx.Rec[$k].Flags.Contains('broken')) { $ctx.Session.Broken = $true } }
    } catch {
        $ex = $_.Exception
        while ($ex -and -not ($ex -is [TcAuto.AbortException])) { $ex = $ex.InnerException }
        if ($ex) { throw $ex }
        $msg = $_.Exception.Message
        $ctx.UnitErrors[$id] = $msg
        Write-DLog "unit ${id}: $msg$($msg -match '^LD-' ? '' : " at $($_.InvocationInfo.PositionMessage)")"
        if ($ctx.Session) { $ctx.Session.Broken = $true; Close-Session $ctx $false }
    }
}

# ---- judging ------------------------------------------------------------------------------------
function New-Res([string]$status, [string]$seen) { @{ Status = $status; Seen = $seen } }
function Get-RunText($ctx, [string]$name) { Read-Shared (Join-Path $ctx.RunDir $name) }
function Get-Rc($ctx, [string]$tag) { $t = Get-RunText $ctx "rc_$tag.txt"; if ($t -and $t -match 'rc=(\d+)') { [int]$Matches[1] } else { $null } }
function Format-Shot($rec, [string]$name) {
    if (-not $rec -or -not $rec.Shots.Contains($name)) { return "$name.png (missing)" }
    $s = $rec.Shots[$name]
    "runs/$((Split-Path -Leaf $script:RunDir))/$($s.File) (ink {0:P0})" -f $s.Ink
}
function Get-Ink($rec, [string]$name) { if ($rec -and $rec.Shots.Contains($name)) { $rec.Shots[$name].Ink } else { $null } }

$script:CleanInk = 0.20     # a screen with less ink holds no fv desktop (the dialog is gone)

# the sub-results of one L1 client run: Dialog, Typed, Mouse, Clean, Log (+ Exit, Out, Err)
function Get-L1Judgement($ctx, [string]$tag) {
    $r = $ctx.Rec[$tag]
    if (-not $r) { return $null }
    $out = (Get-RunText $ctx "l1_$tag.out") ?? ''
    $err = (Get-RunText $ctx "l1_$tag.err") ?? ''
    $exit = if ($out -match 'fvserve exit: (.+?) - events') { $Matches[1] } elseif ($out -match 'fvserve exit: (\S+)') { $Matches[1] } else { $null }
    $log = (Get-RunText $ctx "step${tag}_events.log") ?? ''
    $typed = (Get-RunText $ctx "step${tag}_typed.log") ?? ''
    $lines = @($log -split "`n" | ForEach-Object { $_.TrimEnd("`r") } | Where-Object { $_ })
    $j = [ordered]@{ Exit = $exit; Out = $out.Trim(); Err = $err.Trim(); Lines = $lines; Flags = $r.Flags; Notes = @($r.Notes) }
    $dialog = $r.Flags.Contains('dialog')
    $hello = @($lines | Where-Object { $_ -like "hello`t*" } | Select-Object -First 1)
    $j.Dialog = $dialog ? (New-Res 'OK' "dialog drawn ($($hello -join '' -replace "`t", ' '), $(Format-Shot $r "step${tag}_dialog"))") :
        (New-Res 'FAIL' ("no dialog: fvserve exit $($exit ?? '?')" + ($err ? "; stderr: $err" : '') + "; $(Format-Shot $r "step${tag}_after")" + ($r.Flags.Contains('timeout') ? '; no hello and no exit line within 40 s' : '')))
    if ($dialog) {
        $tl = @($typed -split "`n" | ForEach-Object { $_.TrimEnd("`r") } | Where-Object { $_ -like "changed`t*" })
        $j.Typed = (@($lines + $tl) -contains "changed`td`ti`thello") ? (New-Res 'OK' "the field shows hello; log 'changed d i hello' ($(Format-Shot $r "step${tag}_typed"))") : (New-Res 'FAIL' "no 'changed d i hello' in the log ($(($tl | Select-Object -Last 1) -replace "`t", ' '))")
        $cm = $lines -contains "command`td`tcmOK`tok"
        $j.Mouse = ($cm -and -not $r.Flags.Contains('clickmissed')) ? (New-Res 'OK' "the clicks into the field and on OK ended the dialog ('command d cmOK ok'); $(@($r.Notes | Where-Object { $_ -like 'click *' }) -join '; ')") :
            (New-Res 'FAIL' ("the click on OK did not end the dialog within 5 s (ended by Enter: $cm); " + (@($r.Notes | Where-Object { $_ -like 'click *' }) -join '; ')))
    }
    $ink = Get-Ink $r "step${tag}_after"
    $cleanOk = $exit -eq '0' -and $r.Flags.Contains('probe') -and $null -ne $ink -and $ink -lt $script:CleanInk
    $j.Clean = $cleanOk ? (New-Res 'OK' "fvserve exit: 0; the prompt reads lines again (echo probe); no dialog left ($(Format-Shot $r "step${tag}_after"))") :
        (New-Res 'FAIL' "exit $($exit ?? '?'), echo probe $($r.Flags.Contains('probe') ? 'ok' : 'missing'), $(Format-Shot $r "step${tag}_after")")
    $want = @("^hello`tfvserve`t", "^changed`td`ti`thello$", "^command`td`tcmOK`tok$", "^values`td`ti`thello$", "^sync`tend$", "^bye`tquit$")
    $missing = @(); $pos = 0
    foreach ($w in $want) {
        $k = -1
        for ($i = $pos; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $w) { $k = $i; break } }
        if ($k -lt 0) { $missing += ($w -replace '[\^\$]', '' -replace "`t", ' ') } else { $pos = $k + 1 }
    }
    $j.Log = $missing.Count ? (New-Res 'FAIL' "missing (in order): $($missing -join ' | '); the log: $(($lines -join ' | ') -replace "`t", ' ')") :
        (New-Res 'OK' "all six lines in order: $(($lines -join ' | ') -replace "`t", ' ')")
    $j
}

function Join-Sub($j, [string[]]$keys) {
    $bad = @($keys | Where-Object { $j[$_] -and $j[$_].Status -ne 'OK' })
    $st = $bad.Count ? 'FAIL' : 'OK'
    $seen = ($keys | Where-Object { $j[$_] } | ForEach-Object { "$($_): $($j[$_].Status)" + ($j[$_].Status -ne 'OK' ? " ($($j[$_].Seen))" : '') }) -join '; '
    New-Res $st $seen
}

function Get-L1Row($ctx, [string]$tag) {
    $j = Get-L1Judgement $ctx $tag
    if (-not $j) { return 'not run' }
    if ($j.Flags.Contains('dialog') -and $j.Exit -eq '0') { return 'works (dialog, keys, mouse, exit 0)' }
    if ($j.Flags.Contains('dialog')) { return "dialog drawn, exit $($j.Exit)" }
    if ($j.Exit -eq '255') { return '"no terminal" (fvserve exit 255' + ($j.Err ? ": $($j.Err -replace '\s+', ' ')" : '') + ')' }
    "other: exit $($j.Exit ?? '?')"
}

function Get-DlgCheck($ctx, [string]$tag, [int]$wantRc, [string]$wantErr = $null) {
    $r = $ctx.Rec[$tag]
    if (-not $r) { return New-Res 'FAIL' "[$tag] not run" }
    $rc = Get-Rc $ctx $tag
    $err = (Get-RunText $ctx "dlg_$tag.err") ?? ''
    $ink = Get-Ink $r "step${tag}_after"
    $bad = @()
    if ($rc -ne $wantRc) { $bad += "rc=$($rc ?? 'none') (want $wantRc)" }
    if ($null -ne $wantErr -and $err -ne $wantErr) { $bad += "stderr [$err] (want [$wantErr])" }
    if (-not $r.Flags.Contains('probe')) { $bad += 'no echo probe (the shell did not read the next line)' }
    if ($null -ne $ink -and $ink -ge $script:CleanInk) { $bad += ("screen after {0:P0} ink (a dialog left?)" -f $ink) }
    if ($r.Flags.Contains('noup')) { $bad += 'the dialog was not seen on the screen' }
    if ($r.Flags.Contains('ended')) { $bad += 'fvdlg ended at once (no dialog)' }
    if ($r.Flags.Contains('clickmissed')) { $bad += 'the click on OK did not end the dialog (ended by Enter)' }
    $notes = @($r.Notes | Where-Object { $_ -like 'click *' -or $_ -like 'window resized*' -or $_ -like 'layout*' })
    $info = "rc=$rc" + ($err ? ", stderr [$err]" : '') + ($notes.Count ? "; $($notes -join '; ')" : '') + "; $(Format-Shot $r "step${tag}_dialog"), $(Format-Shot $r "step${tag}_after")"
    $bad.Count ? (New-Res 'FAIL' "$($bad -join '; '); $info") : (New-Res 'OK' $info)
}

function Get-LoopCheck($ctx, [string]$tag) {
    $r = $ctx.Rec[$tag]
    if (-not $r) { return New-Res 'FAIL' "[$tag] not run" }
    $lf = (Get-RunText $ctx "loop_$tag.txt") ?? ''
    $s = @{}; $e = @{}; $rcs = @()
    foreach ($ln in ($lf -split "`n")) {
        if ($ln -match '^s (\d) ([\d.,]+)') { $s[[int]$Matches[1]] = [double]($Matches[2] -replace ',', '.') }
        if ($ln -match '^e (\d) (\d+) ([\d.,]+)') { $e[[int]$Matches[1]] = [double]($Matches[3] -replace ',', '.'); $rcs += [int]$Matches[2] }
    }
    $gaps = @(); for ($i = 2; $i -le 5; $i++) { if ($e.ContainsKey($i - 1) -and $s.ContainsKey($i)) { $gaps += [int](1000 * ($s[$i] - $e[$i - 1])) } }
    $durs = @(); for ($i = 1; $i -le 5; $i++) { if ($s.ContainsKey($i) -and $e.ContainsKey($i)) { $durs += [int](1000 * ($e[$i] - $s[$i])) } }
    $shots = (1..5 | ForEach-Object { Format-Shot $r "step${tag}_call$_" }) -join ', '
    $ok = $e.Count -eq 5 -and @($rcs | Where-Object { $_ -ne 0 }).Count -eq 0 -and $r.Flags.Contains('probe')
    $txt = "calls ended: $($e.Count)/5, rc $($rcs -join ' '); each call (start to end, includes the driver's wait and Enter) ms: $($durs -join ' '); between calls ms: $($gaps -join ' '); needs a look: $shots"
    $ok ? (New-Res 'LOOK' $txt) : (New-Res 'FAIL' "$txt; notes: $(@($r.Notes) -join '; ')")
}

function Get-StepResults($ctx, [int[]]$steps, $skip) {
    $res = [System.Collections.Generic.SortedDictionary[int, object]]::new()
    $err = { param($id) $ctx.UnitErrors.Contains($id) ? " (driver: $($ctx.UnitErrors[$id]))" : '' }
    foreach ($n in $steps) {
        if ($skip.ContainsKey($n)) { $res[$n] = New-Res 'SKIP' $skip[$n]; continue }
        # a judge bug fails its own step only (the run's files stay for a look)
        try { $res[$n] = Get-StepResult $ctx $n $err }
        catch { $res[$n] = New-Res 'FAIL' "driver: judge error: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
    }
    $res
}

function Get-StepResult($ctx, [int]$n, $err) {
    switch ($n) {
        1 { $ctx.Rec.Contains('02') ? (New-Res 'OK' 'Windows Terminal, Command Prompt tab opened; cd /d typed; python l1_client.py started (stdout to runs/.../l1_02.out)') : (New-Res 'FAIL' "not run$(& $err '02')") }
        { $_ -in 2, 3, 4, 5, 6 } {
            $j = Get-L1Judgement $ctx '02'
            if (-not $j) { New-Res 'FAIL' "not run$(& $err '02')"; break }
            $key = @{ 2 = 'Dialog'; 3 = 'Typed'; 4 = 'Mouse'; 5 = 'Clean'; 6 = 'Log' }[$n]
            if ($j[$key]) { $j[$key] } else { New-Res 'FAIL' 'no dialog (step 2)' }
        }
        7 {
            $j = Get-L1Judgement $ctx '07'
            if (-not $j) { New-Res 'FAIL' "not run$(& $err '07')"; break }
            $okk = $j.Flags.Contains('dialog') -and ($j.Lines -contains "command`td`tcmOK`tok") -and ($j.Lines -contains "bye`tquit") -and $j.Clean.Status -eq 'OK'
            New-Res ($okk ? 'OK' : 'FAIL') ("Enter: $(@($j.Lines | Where-Object { $_ -like 'command*' -or $_ -like 'values*' -or $_ -like 'bye*' }) -join ' | ' -replace "`t", ' '); exit $($j.Exit); $($j.Clean.Seen)")
        }
        8 {
            $j = Get-L1Judgement $ctx '08'
            if (-not $j) { New-Res 'FAIL' "not run$(& $err '08')"; break }
            $r = $ctx.Rec['08']
            $ink = Get-Ink $r 'step08_after'
            # the question is the terminal; python's own end (the console's Ctrl+C reaches it too) is reported
            $okk = $j.Flags.Contains('dialog') -and $r.Flags.Contains('probe') -and $null -ne $ink -and $ink -lt $script:CleanInk -and -not ($r.Flags.Contains('hung') -and -not $r.Flags.Contains('pygone'))
            $last = @($j.Out -split "`n" | Where-Object { $_.Trim() }) | Select-Object -Last 1
            New-Res ($okk ? 'OK' : 'FAIL') ("Ctrl+C: terminal $($r.Flags.Contains('probe') ? 'restored (echo probe)' : 'NOT restored') ; python's stdout: '$last' (its stderr is on the screen: see the PNG); log ends: $((@($j.Lines) | Select-Object -Last 2) -join ' | ' -replace "`t", ' ')$($r.Flags.Contains('hung') ? ($r.Flags.Contains('pygone') ? '; python ended without its exit line' : '; python did not end within 15 s (stopped by pid)') : ''); $(Format-Shot $r 'step08_after')")
        }
        { $_ -in 9, 10, 11, 13 } {
            $tag = '{0:D2}' -f $n
            $j = Get-L1Judgement $ctx $tag
            if (-not $j) { New-Res 'FAIL' "not run$(& $err $tag)"; break }
            if (-not $j.Flags.Contains('dialog')) { $j.Dialog; break }
            Join-Sub $j @('Dialog', 'Typed', 'Mouse', 'Clean', 'Log')
        }
        12 {
            $j = Get-L1Judgement $ctx '12'
            if (-not $j) { New-Res 'FAIL' "not run$(& $err '12')"; break }
            if ($j.Flags.Contains('dialog')) { $x = Join-Sub $j @('Dialog', 'Typed', 'Mouse', 'Clean', 'Log'); New-Res $x.Status "the dialog WORKS here (the design expected no terminal): $($x.Seen)"; break }
            $asDesigned = $j.Exit -eq '255' -and $j.Err -match 'no terminal'
            New-Res ($asDesigned -and $ctx.Rec['12'].Flags.Contains('probe') ? 'OK' : 'FAIL') ("as designed: " * [int]$asDesigned + "stderr: '$($j.Err -replace '\s+', ' ')'; '$($j.Out)'; $(Format-Shot $ctx.Rec['12'] 'step12_after')")
        }
        14 {
            $r = $ctx.Rec['14']
            if (-not $r) { New-Res 'FAIL' "not run$(& $err '14')"; break }
            $ink1 = Get-Ink $r 'step14_after1s'
            $okk = $r.Flags.Contains('dialog') -and $r.Flags.Contains('killed') -and $r.Flags.Contains('probe') -and -not $r.Flags.Contains('lingered') -and $null -ne $ink1 -and $ink1 -lt $script:CleanInk
            New-Res ($okk ? 'OK' : 'FAIL') ("$(@($r.Notes) -join '; '); 1 s after the kill: $(Format-Shot $r 'step14_after1s'); echo probe $($r.Flags.Contains('probe') ? 'ok' : 'MISSING'); $(Format-Shot $r 'step14_after')")
        }
        15 {
            $j = Get-L1Judgement $ctx '15'
            if (-not $j) { New-Res 'FAIL' "not run$(& $err '15')"; break }
            $rz = @($j.Lines | Where-Object { $_ -like "resize`t*" })
            $r = $ctx.Rec['15']
            $base = "resize lines: $(($rz -join ' | ') -replace "`t", ' '); dialog ended by $($r.Flags.Contains('clickmissed') ? 'Enter (the click missed)' : 'the click on OK at the new place'); $(@($r.Notes | Where-Object { $_ -like 'click *' }) -join '; ')"
            if (-not $rz.Count -or -not $j.Flags.Contains('dialog') -or $j.Exit -ne '0') { New-Res 'FAIL' "$base; exit $($j.Exit)"; break }
            New-Res 'LOOK' "$base; needs a look (centred, clean redraw): $(Format-Shot $r 'step15_dialog') -> $(Format-Shot $r 'step15_resized')"
        }
        16 { Get-DlgCheck $ctx '16' 0 }
        17 {
            $a = Get-DlgCheck $ctx '17a' 255; $b = Get-DlgCheck $ctx '17b' 1; $c = Get-DlgCheck $ctx '17c' 0
            $st = @(@($a, $b, $c) | Where-Object { $_.Status -ne 'OK' }).Count ? 'FAIL' : 'OK'
            New-Res $st "Esc: $($a.Status) ($($a.Seen)); Tab Enter: $($b.Status) ($($b.Seen)); Enter: $($c.Status) ($($c.Seen))"
        }
        18 { Get-DlgCheck $ctx '18' 0 'alice' }
        19 { Get-DlgCheck $ctx '19' 0 '"a" "b"' }
        20 { Get-DlgCheck $ctx '20' 0 '2' }
        21 { Get-DlgCheck $ctx '21' 130 }
        22 {
            $x = Get-DlgCheck $ctx '22' 0
            if ($x.Status -ne 'OK') { $x; break }
            New-Res 'LOOK' "$($x.Seen); needs a look (clean redraw): $(Format-Shot $ctx.Rec['22'] 'step22_dialog') -> $(Format-Shot $ctx.Rec['22'] 'step22_resized')"
        }
        23 { Get-LoopCheck $ctx '23' }
        24 {
            $r = $ctx.Rec['24']
            if (-not $r) { New-Res 'FAIL' "not run$(& $err '24')"; break }
            $rc = Get-Rc $ctx '24'
            $okk = $rc -eq 0 -and $r.Flags.Contains('probe')
            New-Res ($okk ? 'LOOK' : 'FAIL') ("rc=$rc; needs a look (the box stays, 'after' below it): $(Format-Shot $r 'step24_after')")
        }
        25 {
            $x = Get-DlgCheck $ctx '25' 0
            $r = $ctx.Rec['25']
            $sat = ($r -and $r.Shots.Contains('step25_dialog')) ? $r.Shots['step25_dialog'].Sat : $null
            $ref = ($ctx.Rec.Contains('16') -and $ctx.Rec['16'].Shots.Contains('step16_dialog')) ? $ctx.Rec['16'].Shots['step16_dialog'].Sat : $null
            $mono = $null -ne $sat -and $sat -lt 0.01
            $txt = "coloured pixels: NO_COLOR {0} vs step 16 {1}; $($x.Seen)" -f ($null -ne $sat ? ('{0:P1}' -f $sat) : '?'), ($null -ne $ref ? ('{0:P1}' -f $ref) : 'not run')
            New-Res (($x.Status -eq 'OK' -and $mono) ? 'OK' : 'FAIL') ($mono ? "monochrome: $txt" : "NOT monochrome: $txt")
        }
        26 {
            $x = Get-DlgCheck $ctx '26' 0
            New-Res $x.Status "physical Y with the Russian layout ('н'): $($x.Seen)"
        }
        27 {
            $parts = @()
            $st = 'OK'
            foreach ($w in @(@('27m', 'mintty'), @('27c', 'conhost'))) {
                if (-not $ctx.Rec.Contains("$($w[0])-16") -and -not $ctx.UnitErrors.Contains($w[0])) { $parts += "$($w[1]): not run"; continue }
                if ($ctx.UnitErrors.Contains($w[0]) -and -not $ctx.Rec.Contains("$($w[0])-16")) { $parts += "$($w[1]): FAIL$(& $err $w[0])"; $st = 'FAIL'; continue }
                $p = $w[0]
                $c16 = Get-DlgCheck $ctx "$p-16" 0
                $c17 = @((Get-DlgCheck $ctx "$p-17a" 255), (Get-DlgCheck $ctx "$p-17b" 1), (Get-DlgCheck $ctx "$p-17c" 0))
                $c21 = Get-DlgCheck $ctx "$p-21" 130
                $c23 = Get-LoopCheck $ctx "$p-23"
                $bad = @(@($c16) + $c17 + @($c21) | Where-Object { $_.Status -ne 'OK' })
                if ($c23.Status -eq 'FAIL') { $bad += $c23 }
                if ($bad.Count) { $st = 'FAIL' } elseif ($st -eq 'OK') { $st = 'LOOK' }
                $parts += "$($w[1]): 16 $($c16.Status), 17 $(($c17 | ForEach-Object Status) -join '/'), 21 $($c21.Status), 23 $($c23.Status)" + ($bad.Count ? " -- $(($bad | ForEach-Object Seen) -join ' || ')" : '') + "; 23: $($c23.Seen)"
            }
            New-Res $st ($parts -join ' ### ')
        }
    }
}

function Write-LdResults($ctx, $res, [string]$path, [string[]]$head) {
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($h in $head) { $lines.Add($h) }
    $lines.Add('')
    $lines.Add('| step | result | what was seen / evidence |')
    $lines.Add('|---|---|---|')
    foreach ($n in $res.Keys) {
        $st = @{ OK = 'OK'; FAIL = '**FAIL**'; SKIP = 'SKIP'; LOOK = 'needs a look' }[$res[$n].Status]
        $lines.Add("| $n | $st | $(($res[$n].Seen -replace '\|', '/') -replace "`r?`n", ' ') |")
    }
    $lines.Add('')
    $lines.Add('L1 rows for P5_DESIGN.md section 3.2 (python -> bash, terminal):')
    $lines.Add('')
    $lines.Add('| python -> bash | terminal | the non-headless server |')
    $lines.Add('|---|---|---|')
    foreach ($row in @(
            @('02', 'native Windows python 3.13 -> Git-bash', 'Windows Terminal, Command Prompt tab (ConPTY)'),
            @('09', 'native Windows python 3.13 -> MSYS2 bash', 'Windows Terminal, Command Prompt tab'),
            @('10', 'native Windows python 3.13 -> Cygwin bash', 'Windows Terminal, Command Prompt tab'),
            @('11', 'native Windows python 3.13 -> Git-bash', 'conhost, cmd'),
            @('12', 'native Windows python 3.13 -> Git-bash', 'mintty (Git Bash window, a pty)'),
            @('13', 'MSYS2 python3 -> MSYS2 bash', 'mintty (Git Bash window: the Git runtime''s pty)'))) {
        if ($ctx.Rec.Contains($row[0])) { $lines.Add("| $($row[1]) | $($row[2]) | $(Get-L1Row $ctx $row[0]) |") }
    }
    $other = @($ctx.UnitErrors.Keys)
    if ($other.Count) { $lines.Add(''); $lines.Add('Driver errors: ' + (($other | ForEach-Object { "unit ${_}: $($ctx.UnitErrors[$_])" }) -join '; ')) }
    Write-LfFile $path (($lines -join "`n") + "`n")
}

# ---- main ------------------------------------------------------------------------------------------
function Invoke-LdMain {
    if ($script:LD.Restore) {
        if ($script:LD.Live) { throw '-Restore and -Live together: choose one' }
        Invoke-Restore $script:LD.Restore
        return
    }
    $steps = ConvertFrom-StepSpec $script:LD.Steps
    if ($script:LD.Term -and $script:LD.Term -notmatch '^[A-Za-z0-9.-]+$') { throw "-Term: '$($script:LD.Term)' is not a terminal name" }
    $terms = ConvertTo-ListParam $script:LD.Terminals $script:AllLdTerminals 'Terminals'
    if ($terms.Count -eq 0) { throw '-Terminals: none given' }
    $units = Get-Units
    $sel = Select-Units $units $steps $terms
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $root = $script:LD.OutDir ? [System.IO.Path]::GetFullPath($script:LD.OutDir) : (Join-Path $script:LiveDir "runs\$stamp")
    $script:RunDir = $root
    $live = $script:LD.Live
    $ctx = New-LdContext $live $root $script:LD.MaxMinutes
    $ctx.UsHkl = Get-UsHkl; $ctx.RuHkl = Get-LayoutHkl 0x0419

    if (-not $live) {
        [TcAuto.Inj]::Live = $false
        Add-Plan $ctx "livedrive DRY RUN: no window is opened and no input is sent. Steps $($steps -join ','); terminals $($terms -join ',')$($script:LD.Term ? "; TERM=$($script:LD.Term) set in every shell" : ''); results would go to $root"
        foreach ($k in $sel.Skip.Keys) { Add-Plan $ctx "step ${k}: SKIP ($($sel.Skip[$k]))" }
        foreach ($id in $sel.Run) { Invoke-Unit $ctx $id $units; if ($ctx.UnitErrors.Contains($id)) { throw "dry run: unit ${id}: $($ctx.UnitErrors[$id])" } }
        Close-Session $ctx
        Add-Plan $ctx ''
        Add-Plan $ctx "dry run done: $($sel.Run.Count) units, $($ctx.Sent.Count) SendInput batches, all passed the wrapper's checks"
        if ($script:LD.OutDir) { New-Item -ItemType Directory -Force -Path $root | Out-Null; Write-LfFile (Join-Path $root 'plan.txt') ((@($ctx.Plan) + '' + '# every SendInput batch:' + @($ctx.Sent)) -join "`n") }
        $ctx.Plan | ForEach-Object { Write-Output $_ }
        return
    }

    # ---- live (the skeleton of autodrive's live run) ----
    if (-not [TcAuto.W]::EnsurePerMonitorV2()) { throw 'the process is not per-monitor-v2 DPI aware; mouse pixels would be wrong (nothing was sent)' }
    $mutex = [System.Threading.Mutex]::new($false, 'Local\kbool-termcheck-autodrive')     # one input driver at a time
    if (-not $mutex.WaitOne(0)) { throw 'another autodrive.ps1 / livedrive.ps1 is running' }
    New-Item -ItemType Directory -Force -Path $root | Out-Null
    $script:DriverLog = Join-Path $root 'driver.log'
    $clip = $null; $clipSaved = $false; $abortMsg = $null
    $t0 = [DateTime]::Now
    try {
        if ([TcAuto.W]::GetForegroundWindow() -eq [IntPtr]::Zero -or -not [Environment]::UserInteractive) { throw [TcAuto.AbortException]::new('no interactive desktop (no foreground window)') }
        Write-DLog "livedrive LIVE: steps $($steps -join ','), terminals $($terms -join ',')$($script:LD.Term ? ", TERM=$($script:LD.Term) set in every shell" : ''), cap $($script:LD.MaxMinutes) min, results in $root"
        Write-DLog 'abort: move the mouse, or hold Right Shift + Right Ctrl'
        foreach ($k in $sel.Skip.Keys) { Write-DLog "step ${k}: SKIP ($($sel.Skip[$k]))" }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($true) {
            $down = @(0x10, 0x11, 0x12, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0x5B, 0x5C | Where-Object { ([TcAuto.W]::GetAsyncKeyState($_) -band 0x8000) -ne 0 })
            if ($down.Count -eq 0) { break }
            if ($sw.Elapsed.TotalSeconds -gt 5) { throw [TcAuto.AbortException]::new('modifier keys stay pressed (5 s); release them and start again') }
            Start-Sleep -Milliseconds 100
        }
        $locks = Get-LockState
        $hkl0 = Get-ForegroundHkl
        [TcAuto.Inj]::InitialNumLock = $locks.NumLock; [TcAuto.Inj]::InitialCaps = $locks.Caps; [TcAuto.Inj]::HaveInitial = $true
        [TcAuto.Inj]::OriginalHkl = $hkl0
        Write-DLog "initial: NumLock $($locks.NumLock) CapsLock $($locks.Caps) layout(foreground) $(Format-Hkl $hkl0)"
        try { $clip = Get-Clipboard -Raw; $clipSaved = $true } catch { Write-DLog "WARN clipboard not readable: $_" }
        Save-RunState $root $locks $hkl0 $clip $clipSaved
        [TcAuto.Inj]::InstallHandlers()
        [TcAuto.Inj]::Live = $true
        [TcAuto.Inj]::ResetCursorRef()
        foreach ($id in $sel.Run) { Invoke-Unit $ctx $id $units }
        if ($ctx.Session) { Close-Session $ctx $true }
    } catch {
        $ex = $_.Exception
        while ($ex -and -not ($ex -is [TcAuto.AbortException])) { $ex = $ex.InnerException }
        $abortMsg = $ex ? "ABORTED: $($ex.Message)" : "ABORTED on an error: $($_.Exception.Message) at $($_.InvocationInfo.PositionMessage)"
        try { Write-DLog $abortMsg } catch { }
    } finally {
        $failed = Invoke-Cleanup @(
            , @('release keys and buttons', { [TcAuto.Inj]::Aborted = $true; [TcAuto.Inj]::ReleaseAll() })
            , @('lock keys', { [TcAuto.Inj]::RestoreLocks() })
            , @('driver log', { Sync-InjLog })
            , @('close the window', { if ($ctx.Session) { Close-Session $ctx $false } })
            , @('keyboard layout', { $script:LayoutOk = Restore-Layout ([TcAuto.Inj]::OriginalHkl) })
            , @('stop injecting', { [TcAuto.Inj]::Live = $false; [TcAuto.Inj]::Target = [IntPtr]::Zero })
            , @('clipboard', { if ($clipSaved) { if ($null -ne $clip -and $clip -ne '') { Set-Clipboard -Value $clip } else { Set-Clipboard -Value '' } } })
            , @('final state', { $l = Get-LockState; Write-DLog "final: NumLock $($l.NumLock) CapsLock $($l.Caps) layout(foreground) $(Format-Hkl (Get-ForegroundHkl))" })
            , @('opened windows', {
                    foreach ($w in $ctx.Opened) {
                        if (-not ([TcAuto.W]::IsWindow($w.Hwnd) -and [TcAuto.W]::Cls($w.Hwnd) -eq $w.Class -and [TcAuto.W]::Pid($w.Hwnd) -eq $w.Pid)) { continue }
                        Write-DLog "WARN window of $($w.Name) 0x$($w.Hwnd.ToString('X')) is still open: WM_CLOSE"
                        [void][TcAuto.W]::PostMessage($w.Hwnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
                        for ($j = 0; $j -lt 25 -and [TcAuto.W]::IsWindow($w.Hwnd); $j++) { Start-Sleep -Milliseconds 200 }
                        if ([TcAuto.W]::IsWindow($w.Hwnd)) { Write-DLog "WARN window of $($w.Name) stays open" }
                    }
                })
            , @('mutex', { $mutex.ReleaseMutex(); $mutex.Dispose() })
        )
        $layoutOk = $script:LayoutOk -and ($failed -notcontains 'keyboard layout')
        if ($layoutOk -and $failed.Count -eq 0) { Remove-Item -LiteralPath (Join-Path $root 'state.json') -ErrorAction SilentlyContinue }
        elseif ($failed.Count) { Write-DLog "cleanup steps failed: $($failed -join ', '); state.json kept: pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Restore `"$root`"" }
    }
    $mins = ([DateTime]::Now - $t0).TotalMinutes
    $res = Get-StepResults $ctx $steps $sel.Skip
    $head = @("# livedrive run $(Split-Path -Leaf $root)", '',
        "steps $($steps -join ','), terminals $($terms -join ',')$($script:LD.Term ? ", TERM=$($script:LD.Term) set in every shell window (not in the checklist)" : ''), $('{0:N1}' -f $mins) min, $($abortMsg ?? 'completed')$($layoutOk ? '' : '; KEYBOARD LAYOUT NOT RESTORED (Win+Space)')")
    Write-LdResults $ctx $res (Join-Path $root 'results.md') $head
    Write-DLog "results: $(Join-Path $root 'results.md')"
    Get-Content -LiteralPath (Join-Path $root 'results.md') | ForEach-Object { Write-Output $_ }
    if (-not $layoutOk) { Write-Host '!!! keyboard layout not restored - press Win+Space !!!' -ForegroundColor Red }
    if ($abortMsg) { exit 3 }
}
$script:LayoutOk = $true
$script:RunDir = Join-Path $script:LiveDir 'runs\NOSTAMP'

if (-not $script:LD.LibraryOnly) { Invoke-LdMain }
