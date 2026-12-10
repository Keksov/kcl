<#
.SYNOPSIS
    livedrive.ps1 -- runs the owner live checks of LIVE_CHECKS.md (Part 1 = P5 L1, fvserve
    under native Windows python; Part 2 = P4 4b-L, fvdlg by hand; Part 3 = P5 5-L, the examples
    form.sh / form.py and the 5-L client l5_client.sh) in real terminal windows with real
    keyboard and mouse input, and writes the results in the checklist's numbering.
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
    Part 3's client units (steps 41-47, the menus and the status line) widen the allow-list for
    their own run only: Left Alt (with H or X only: this driver refuses any other Alt key), F2
    and F10; after F10 / Alt the window's menu mode is checked and left with Esc.

    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1                          # dry run, steps 1-48
    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Steps 1-8,16-20         # dry run, some steps
    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Live -Steps 16-26       # the real run
    pwsh -File kcl\docs\dev\fv\live\livedrive.ps1 -Restore RUNDIR          # put back locks, layout, clipboard

    Results: kcl\docs\dev\fv\live\runs\<stamp>\results.md (step -> OK / FAIL / SKIP / needs a
    look), driver.log, the PNG screenshots and the evidence files (l1_*.out, step*_events.log,
    rc_*.txt, dlg_*.err, echo_*.txt, form_*.out, l5_*.log). runs/ is not committed.

    -Terminals ssh (step 48: steps 29-33 and 41-47 on a Linux terminal over ssh): a Windows
    Terminal tab running the ssh vmlab.sh uses (tools/vmlab: the lab VM kb-ubuntu, which must be
    up and synced: vmlab.sh up / sync kb-ubuntu). The remote shell writes the evidence files into
    ~/ldrun/<stamp>; ld_remote.sh (next to this file, run over separate ssh calls with the same
    options) hands them to the local run folder while a step waits and once when the tab closes,
    and does step 33's kill "from another window".
#>
[CmdletBinding()]
param(
    [string]$Steps = '1-48',
    # wt, conhost, mintty (Git's), msys2 (MSYS2's own mintty), ssh (a WT tab with ssh to the lab VM
    # kb-ubuntu; not in the default: it needs the VM up): a step whose window is not listed is skipped
    [string[]]$Terminals = @('wt', 'conhost', 'mintty', 'msys2'),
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
    Left = @{ Mods = @(); Key = 'Left' }; Right = @{ Mods = @(); Key = 'Right' }
}
# the keys of Part 3's client units only (allowed while such a unit runs: Use-LdAllowList l5)
$script:L5Keys = @{
    F2 = @{ Mods = @(); Key = 'F2' }; F10 = @{ Mods = @(); Key = 'F10' }
    'Alt+H' = @{ Mods = @('LAlt'); Key = 'L_H' }; 'Alt+X' = @{ Mods = @('LAlt'); Key = 'L_X' }
}

function Get-NamedKeyBatch([string]$name) {
    $d = $script:NamedKeys[$name] ?? $script:L5Keys[$name]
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
# and CapsLock (turned off for the run). No Alt, no Win, no function key, no NumLock. -L5 (Part 3's
# client units only): also Left Alt, F2 and F10 (Send-LdBatch lets Alt pass with H or X only)
function Get-LdAllowedVks([switch]$L5) {
    $names = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($v in $script:CharMap.Values) { [void]$names.Add($v.Key) }
    foreach ($v in $script:NamedKeys.Values) { [void]$names.Add($v.Key); foreach ($m in $v.Mods) { [void]$names.Add($m) } }
    foreach ($n in 'LShift', 'LCtrl', 'CapsLock') { [void]$names.Add($n) }
    if ($L5) { foreach ($v in $script:L5Keys.Values) { [void]$names.Add($v.Key); foreach ($m in $v.Mods) { [void]$names.Add($m) } } }
    , [uint16[]]@($names | ForEach-Object { $script:KeyDefs[$_][0] } | Sort-Object -Unique)
}
# Use-LdAllowList base|l5: the allow-list of the wrapper for what runs next
function Use-LdAllowList([string]$which) {
    $script:LdAllow = $which
    [TcAuto.Inj]::SetAllowed(($which -eq 'l5' ? (Get-LdAllowedVks -L5) : (Get-LdAllowedVks)))
}
Use-LdAllowList 'base'

# every batch goes through here: Ctrl only with C (the one Ctrl combination the checklist
# needs), Alt only with H or X (the client's Help menu and its Quit key), then the shared wrapper
# (its checks: Alt+Tab, Alt+Esc, Alt+Space, Alt+F4 refused; in live mode its guard before the batch)
function Send-LdBatch($batch) {
    $downs = @($batch | Where-Object { $_.Kind -eq 'key' -and -not $_.Up })
    if (@($downs | Where-Object { $_.Vk -eq 0xA2 }).Count) {
        $others = @($downs | Where-Object { $_.Vk -ne 0xA2 })
        if ($others.Count -ne 1 -or $others[0].Vk -ne 0x43) { throw 'refused: Left Ctrl with a key other than C' }
    }
    if (@($downs | Where-Object { $_.Vk -eq 0xA4 }).Count) {
        $others = @($downs | Where-Object { $_.Vk -ne 0xA4 })
        if ($others.Count -ne 1 -or $others[0].Vk -notin 0x48, 0x58) { throw 'refused: Left Alt with a key other than H or X' }
    }
    [TcAuto.Inj]::Send($batch)
    Sync-InjLog
}

# ---- steps, terminals, geometry (pure) ------------------------------------------------------------
$script:LastStep = 48
# ConvertFrom-StepSpec '1-8,16-20' -> sorted unique step numbers (1..48)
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
    foreach ($i in $set) { if ($i -lt 1 -or $i -gt $script:LastStep) { throw "-Steps: $i is outside 1-$script:LastStep" } }
    if ($set.Count -eq 0) { throw '-Steps: no step given' }
    , [int[]]@($set)
}

$script:AllLdTerminals = @('wt', 'conhost', 'mintty', 'msys2', 'ssh')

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

# examples/form.sh and form.py: the dialog 48x15 centred on the desktop (no bar, no status line);
# a control's X / Y are inside the frame (fvserve adds 1): the name at (13,1), the password (13,3),
# the radio at (13,5) (Admin its second row), the check box (13,9), OK (13,11) w 10. Cells to click:
# Admin's third cell, the check box's third, OK's sixth (checked headless: the tests)
function Get-FormCells([int]$w, [int]$h) {
    $dx = [int][math]::Floor(($w - 48) / 2); $dy = [int][math]::Floor(($h - 15) / 2)
    @{ Name = @(($dx + 15), ($dy + 2)); Admin = @(($dx + 16), ($dy + 7)); Check = @(($dx + 16), ($dy + 10)); Ok = @(($dx + 19), ($dy + 12)) }
}

# l5_client.sh: the bar on row 0 (' File  Help': File from column 1), File's box below it (New on
# row 2), the status line on the last row (' F2 Save  F5 Mark  ...': F5 Mark columns 10-16), the
# window w1 at screen 6,4 (40x9: its title row 4, in2's field from column 17 on row 9). The drag
# takes the title at column 26 and moves it by 12 columns, 4 rows: w1 at 18,8, in2 at row 13.
# Only the status row depends on the screen size (checked headless: the tests).
$script:L5Drag = @(12, 4)
function Get-L5Cells([int]$w, [int]$h) {
    @{ File = @(2, 0); New = @(4, 2); Mark = @(13, ($h - 1)); Title = @(26, 4); DragTo = @((26 + $script:L5Drag[0]), (4 + $script:L5Drag[1]))
        In2 = @(20, 9); In2Moved = @((20 + $script:L5Drag[0]), (9 + $script:L5Drag[1])); Win = @(6, 4); WinMoved = @((6 + $script:L5Drag[0]), (4 + $script:L5Drag[1])) }
}

# Get-DragPath FROM TO N: the cells of a drag, FROM, N-1 cells between, TO (rounded, in order)
function Get-DragPath($from, $to, [int]$n) {
    $out = [System.Collections.Generic.List[object]]::new()
    for ($k = 0; $k -le $n; $k++) {
        $out.Add(@([int][math]::Round($from[0] + ($to[0] - $from[0]) * $k / $n), [int][math]::Round($from[1] + ($to[1] - $from[1]) * $k / $n)))
    }
    , $out.ToArray()
}

# a cell's screen pixel: autodrive's first-guess grid (client rectangle, the terminal's padding,
# the screen size in cells); its termcheck runs found it within 0.5 px of the calibrated grid
$script:GridTerm = @{ wt = 'wt'; conhost = 'conhost'; mintty = 'mintty-git'; msys2 = 'msys2'; ssh = 'wt' }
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
    $specs = @{
        'wt-cmd'     = @{ Terminal = 'wt'; Shell = 'cmd'; Dir = $live; Class = 'CASCADIA_HOSTING_WINDOW_CLASS'; Inner = $null; What = 'Windows Terminal, Command Prompt tab' }
        'wt-bash'      = @{ Terminal = 'wt'; Shell = 'bash'; Dir = $repo; Class = 'CASCADIA_HOSTING_WINDOW_CLASS'; Inner = $null; What = 'Windows Terminal, Git Bash tab' }
        'conhost-cmd'  = @{ Terminal = 'conhost'; Shell = 'cmd'; Dir = $live; Class = 'ConsoleWindowClass'; Inner = $null; What = 'conhost, cmd' }
        'conhost-bash' = @{ Terminal = 'conhost'; Shell = 'bash'; Dir = $repo; Class = 'ConsoleWindowClass'; Inner = 'C:\bin\Git\bin\bash.exe'; What = 'conhost, cmd, then C:\bin\Git\bin\bash.exe' }
        'mintty-live'  = @{ Terminal = 'mintty'; Shell = 'bash'; Dir = $live; Class = 'mintty'; Inner = $null; What = 'mintty (Git Bash window)' }
        'mintty-repo'  = @{ Terminal = 'mintty'; Shell = 'bash'; Dir = $repo; Class = 'mintty'; Inner = $null; What = 'mintty (Git Bash window)' }
        'msys2-repo'   = @{ Terminal = 'msys2'; Shell = 'bash'; Dir = $repo; Class = 'mintty'; Inner = $null; What = 'MSYS2''s own mintty (MSYS2 bash)' }
        # the remote shell: bash in the lab VM, in ~/kbool (vmlab.sh sync), its files in ~/ldrun/<stamp>
        'wt-ssh'       = @{ Terminal = 'ssh'; Shell = 'bash'; Dir = '~/kbool'; Class = 'CASCADIA_HOSTING_WINDOW_CLASS'; Inner = $null; What = "Windows Terminal tab running ssh to the lab VM $script:LdVm (Linux bash)" }
    }
    foreach ($k in @($specs.Keys)) { $specs[$k].Remote = $specs[$k].Terminal -eq 'ssh' }
    $specs
}

# the lab VM of the ssh units and the ssh vmlab.sh runs (rssh / build_ssh: the same key, known
# hosts file and options; Windows' OpenSSH, the ssh on Git-bash's PATH)
$script:LdVm = 'kb-ubuntu'
$script:VmlabDir = Join-Path $script:TcRepo 'tools\vmlab'
function Get-LdSsh {
    $port = $null; $user = $null
    $conf = Join-Path $script:VmlabDir 'vms.conf'
    if (Test-Path -LiteralPath $conf) {
        foreach ($ln in (Get-Content -LiteralPath $conf)) { $f = $ln -split "`t"; if ($f[0] -eq $script:LdVm -and $f.Count -ge 8) { $port = $f[2]; $user = $f[7].TrimEnd("`r") } }
    }
    $sshExe = Join-Path $env:SystemRoot 'System32\OpenSSH\ssh.exe'
    @{ Exe = $sshExe; Port = $port; User = $user
        Key = ($env:VMLAB_KEY ? $env:VMLAB_KEY : (Join-Path $HOME '.ssh\kbool_vmlab'))
        Known = ($env:VMLAB_KNOWN_HOSTS ? $env:VMLAB_KNOWN_HOSTS : (Join-Path $HOME '.ssh\kbool_vmlab_known_hosts')) }
}
$script:LdSshCfg = Get-LdSsh
# the ssh arguments (TTY: -t, for the tab; else -n, for a command), then the remote command line
function Get-LdSshArgs([switch]$Tty, [string]$remoteCmd = '') {
    $c = $script:LdSshCfg
    $a = [System.Collections.Generic.List[string]]::new()
    $a.Add(($Tty ? '-t' : '-n'))
    foreach ($x in @('-i', $c.Key, '-p', $c.Port, '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10', '-o', 'StrictHostKeyChecking=accept-new', '-o', "UserKnownHostsFile=$($c.Known)", "$($c.User)@127.0.0.1")) { $a.Add([string]$x) }
    if ($remoteCmd) { $a.Add($remoteCmd) }
    , $a.ToArray()
}
# the remote run folder of a run (its stamp under ~/ldrun) and the helper (synced with the tree)
function Get-RemoteRunDir([string]$runDir) {
    $leaf = Split-Path -Leaf $runDir
    if ($leaf -notmatch '^[A-Za-z0-9._-]+$') { throw "the run folder's name '$leaf' is not usable as a remote folder name" }
    "~/ldrun/$leaf"
}
$script:LdRemoteHelper = '~/kbool/kcl/docs/dev/fv/live/ld_remote.sh'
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
        'msys2' { return @{ Exe = 'C:\bin\msys64\usr\bin\mintty.exe'; Args = "-h never -t $title -e /usr/bin/bash --login -i"; Msystem = 'MSYS' } }
        'ssh' {
            # the Git Bash profile's look, its command line replaced by the ssh (-t: a pty; the
            # remote login shell is bash); TERM: what Windows' ssh sends from this tab
            $q = { param($x) $x -match '\s' ? "`"$x`"" : $x }
            $cmdline = (@($script:LdSshCfg.Exe) + (Get-LdSshArgs -Tty) | ForEach-Object { & $q $_ }) -join ' '
            return @{ Exe = 'wt.exe'; Args = "-w new new-tab -p `"$script:WtGitBashProfile`" --title $title --suppressApplicationTitle -d `"$script:TcRepo`" $cmdline"; Msystem = $null }
        }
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
    } elseif ($s.Remote) {
        # the remote shell: R is the remote run folder; its pid for step 33's kill (ld_remote.sh)
        $exp = $term ? "export TERM=$term; " : ''
        $lines.Add("PS1='`$ '; unset PROMPT_COMMAND; cd $($s.Dir); R=$(Get-RemoteRunDir $runDir); mkdir -p `$R; echo `$`$ > `$R/shell.pid; ${exp}echo `"TERM=[`$TERM] BASH=[`$BASH_VERSION] LANG=[`$LANG] LC_ALL=[`${LC_ALL-}]`" > `$R/env_$name.txt; echo READY > `$R/ready_$name.txt")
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
    $add = { param($id, $steps, $session, $keys = 'base') $u[$id] = @{ Id = $id; Steps = @($steps); Session = $session; Terminal = $script:SessionSpecs[$session].Terminal; Keys = $keys } }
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
    # Part 3 (5-L), grouped by window: F = form.sh (29-33), P = form.py (34-38; 39 native python in
    # Git's mintty; 40 MSYS2's python3 in MSYS2's mintty), C = the client (41-47); w / c / m / s =
    # Windows Terminal, conhost, Git's mintty, MSYS2's mintty
    & $add 'F29w' @(29, 30, 31, 32, 33) 'wt-bash'
    & $add 'C41w' @(41, 42, 43, 44, 45, 46, 47) 'wt-bash' 'l5'
    & $add 'P34w' @(34, 35, 36, 37, 38) 'wt-cmd'
    & $add 'F29c' @(29, 30, 31, 32, 33) 'conhost-bash'
    & $add 'C41c' @(41, 42, 43, 44, 45, 46, 47) 'conhost-bash' 'l5'
    & $add 'P34c' @(34, 35, 36, 37, 38) 'conhost-cmd'
    & $add 'F29m' @(29, 30, 31, 32, 33) 'mintty-repo'
    & $add 'P39m' @(39) 'mintty-repo'
    & $add 'C41m' @(41, 42, 43, 44, 45, 46, 47) 'mintty-repo' 'l5'
    & $add 'P40s' @(40) 'msys2-repo'
    # step 48: form.sh and the client again on a Linux terminal over ssh (a WT tab, the lab VM);
    # they answer 29-33 / 41-47 for that terminal, and 48 sums them up
    & $add 'F29s' @(29, 30, 31, 32, 33, 48) 'wt-ssh'
    & $add 'C41s' @(41, 42, 43, 44, 45, 46, 47, 48) 'wt-ssh' 'l5'
    $u
}
$script:SshUnits = @('F29s', 'C41s')

# Test-LdStep N UNIT: is step N's part to be built in UNIT (the ssh units build all theirs for 48)
function Test-LdStep([int]$n, [string]$unit = '') { ($script:SelSteps -contains $n) -or ($script:SshUnits -contains $unit -and $script:SelSteps -contains 48) }

# the reason a unit cannot run here ($null: it can)
function Get-UnitPrecheck([string]$id) {
    switch ($id) {
        '13' { if (-not (Test-Path -LiteralPath 'C:\bin\msys64\usr\bin\python3.exe')) { return 'no MSYS2 python3 (C:\bin\msys64\usr\bin\python3.exe)' } }
        'P40s' { foreach ($f in 'C:\bin\msys64\usr\bin\python3.exe', 'C:\bin\msys64\usr\bin\mintty.exe') { if (-not (Test-Path -LiteralPath $f)) { return "no $f" } } }
        '26' { if ((Get-LayoutHkl 0x0419) -eq [IntPtr]::Zero) { return 'no Russian keyboard layout installed' } }
        { $_ -in $script:SshUnits } {
            $c = $script:LdSshCfg
            if (-not $c.Port -or -not $c.User) { return "no row $script:LdVm in tools\vmlab\vms.conf" }
            foreach ($f in $c.Exe, $c.Key) { if (-not (Test-Path -LiteralPath $f)) { return "no $f (the ssh vmlab.sh uses)" } }
        }
    }
    $null
}

# Select-Units UNITS STEPS TERMINALS -> @{ Run = unit ids in order; Skip = @{ step = reason } }
function Select-Units($units, [int[]]$steps, [string[]]$terms) {
    $run = [System.Collections.Generic.List[string]]::new()
    $skip = [System.Collections.Generic.SortedDictionary[int, object]]::new()
    $whyNot = @{}      # step -> the precheck reason of a unit that cannot run (when no other unit answers the step)
    foreach ($id in $units.Keys) {
        $un = $units[$id]
        if (-not @($un.Steps | Where-Object { $steps -contains $_ }).Count) { continue }
        if ($terms -notcontains $un.Terminal) { continue }
        $why = Get-UnitPrecheck $id
        if ($why) { foreach ($s in $un.Steps) { if ($steps -contains $s) { $whyNot[$s] = $why } }; continue }
        $run.Add($id)
    }
    foreach ($s in $steps) {
        if ($s -eq 28) { $skip[$s] = 'optional (a Linux terminal over ssh): not automated'; continue }
        $has = $false
        foreach ($id in $run) { if ($units[$id].Steps -contains $s) { $has = $true } }
        if ($has) { continue }
        if ($whyNot.ContainsKey($s)) { $skip[$s] = $whyNot[$s] }
        elseif ($s -eq 48) { $skip[$s] = "optional (a Linux terminal over ssh): -Terminals ssh runs it (the lab VM $script:LdVm up and synced)" }
        else { $skip[$s] = "its window is not in -Terminals ($($terms -join ','))" }
    }
    @{ Run = $run.ToArray(); Skip = $skip }
}

# ---- the actions of a unit (pure: built from the run folder only) ---------------------------------
# an action: @{ Op; Tag; If = flags that must be set ('!x': must not be) ; ...op fields }
# every field an action may carry, $null when not given (strict mode: a missing key is an error)
$script:ActionFields = @('If', 'Text', 'Enter', 'Uni', 'Press', 'Ms', 'Path', 'Pattern', 'Timeout', 'OnTimeout', 'Out', 'Name', 'Target', 'Cols', 'Rows', 'From', 'To', 'Shell', 'Cmd', 'Stop', 'Keep')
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
        '^F29[wcms]$' { return New-FormUnitActions $id 'sh' 'bash' 29 }
        '^P34w$' { return New-FormUnitActions $id 'py-cmd' 'cmd' 34 }
        '^P34c$' { return New-FormUnitActions $id 'py-cmd' 'cmd' 34 }
        '^P39m$' { return New-FormActions "$id-nohello" 'py-native' 'bash' 'nohello' }
        '^P40s$' { return New-FormActions "$id-main" 'py-msys2' 'bash' 'main' }
        '^C41[wcms]$' { return New-ClientActions $id }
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

# ---- Part 3 (5-L): the examples' form and the client --------------------------------------------
$script:SelSteps = @(1..48)        # the steps of this run (Invoke-LdMain): a unit builds only theirs
$script:FormVariants = @('main', 'esc', 'resize', 'ctrlc', 'kill')     # steps FIRST .. FIRST+4
$script:FormLine = @{ main = 'user=bob role=admin mail=yes password=6 chars'; resize = 'user=amy role=user mail=no password=0 chars'; esc = 'cancelled' }
$script:FormPy = '..\..\..\..\fv.serve\examples\form.py'        # from the live folder (cmd windows)

# the form runs of a unit: one per selected step FIRST .. FIRST+4
function New-FormUnitActions([string]$unit, [string]$kind, [string]$shell, [int]$first) {
    $l = [System.Collections.Generic.List[object]]::new()
    for ($k = 0; $k -lt $script:FormVariants.Count; $k++) {
        if (-not (Test-LdStep ($first + $k) $unit)) { continue }
        foreach ($x in (New-FormActions "$unit-$($script:FormVariants[$k])" $kind $shell $script:FormVariants[$k])) { $l.Add($x) }
    }
    , $l.ToArray()
}

# one run of the form (KIND sh = bash form.sh; py-cmd = native python in cmd; py-native = native
# python in a bash window; py-msys2 = MSYS2's python3) and what is done while it is up (VARIANT):
#   main    Enter with the name empty (the message box), Enter, bob, Tab, s3cret (masked), a click
#           on Admin, Tab, Space (the check box), Enter (OK) -> the line, rc 0
#   esc     Esc -> cancelled, rc 1
#   resize  the window grown by 3 columns, 2 rows; amy typed; a click on OK at its new place -> rc 0
#   ctrlc   Ctrl+C -> the terminal restored, rc 130
#   kill    the client process stopped by its pid -> fvserve ends, the terminal restored
#   nohello no form expected (native python in mintty): rc 255, "no terminal" on stderr
# Evidence: size_T.txt, form_T.out / .err, rc_T.txt, the screenshots stepT_*.png, echo_T.txt.
function New-FormActions([string]$tag, [string]$kind, [string]$shell, [string]$variant) {
    $l = [System.Collections.Generic.List[object]]::new()
    $tp = { param($n) Get-TypedPath $shell $n }
    $size = Get-RunPath "size_$tag.txt"; $rc = Get-RunPath "rc_$tag.txt"
    $isCmd = $shell -eq 'cmd'
    $pat = $kind -eq 'sh' ? 'form\.sh' : 'form\.py'
    $up = @('!ended', '!noup')
    $add = { param($op, $f = @{}) if (-not $f.ContainsKey('If')) { $f.If = $up }; $l.Add((A $op $tag $f)) }
    $l.Add((A reset $tag))
    foreach ($f in "size_$tag.txt", "rc_$tag.txt", "form_$tag.out", "form_$tag.err") { $l.Add((A rm $tag @{ Path = (Get-RunPath $f) })) }
    $l.Add((A type $tag @{ Text = ($isCmd ? 'cls' : 'clear'); Enter = $true; Cmd = $true }))
    $l.Add((A snap $tag @{ Pattern = $pat }))
    # native python in cmd: stderr stays on the console. It is the one console handle fvserve's bash
    # inherits (stdin / stdout are python's pipes); with 2> FILE the MSYS runtime finds no terminal
    # (exit 255 "no terminal": RESULTS_2026-12-10.md finding C)
    $redir = $kind -eq 'py-cmd' ? "> $(& $tp "form_$tag.out")" : "> $(& $tp "form_$tag.out") 2> $(& $tp "form_$tag.err")"
    $prog = switch ($kind) {
        'sh' { 'bash kcl/fv.serve/examples/form.sh' }
        'py-native' { 'python -I kcl/fv.serve/examples/form.py' }
        'py-msys2' { '/usr/bin/python3 kcl/fv.serve/examples/form.py' }
        'py-cmd' { "python -I $script:FormPy" }
        default { throw "no form kind '$kind'" }
    }
    if ($isCmd) {
        # cmd has no stty: l5_size.py writes the console window's size; the status comes after
        # python has ended (cmd expands %errorlevel% when it reads the line)
        $l.Add((A type $tag @{ Text = "python -I l5_size.py $(& $tp "size_$tag.txt")"; Enter = $true; Cmd = $true }))
        $l.Add((A wait-file $tag @{ Path = $size; Pattern = '\d+ \d+'; Timeout = 15; OnTimeout = 'nosize' }))
        $l.Add((A type $tag @{ Text = "$prog $redir"; Enter = $false; Cmd = $true }))
    } elseif ($variant -eq 'ctrlc') {
        # an interactive bash drops the rest of a line whose command died of SIGINT: PROMPT_COMMAND
        $l.Add((A type $tag @{ Text = "PROMPT_COMMAND='echo `"rc=`$?`" > $(& $tp "rc_$tag.txt"); unset PROMPT_COMMAND'; stty size > $(& $tp "size_$tag.txt"); $prog $redir"; Enter = $false; Cmd = $true }))
    } else {
        $l.Add((A type $tag @{ Text = "stty size > $(& $tp "size_$tag.txt"); $prog $redir; echo `"rc=`$?`" > $(& $tp "rc_$tag.txt")"; Enter = $false; Cmd = $true }))
    }
    $l.Add((A baseline $tag))
    $l.Add((A keys $tag @{ Press = @('Enter') }))
    if (-not $isCmd) { $l.Add((A wait-file $tag @{ Path = $size; Pattern = '\d+ \d+'; Timeout = 15; OnTimeout = 'nosize'; Stop = $rc })) }
    $l.Add((A size $tag @{ Path = $size }))
    if ($variant -eq 'nohello') {
        $l.Add((A wait-file $tag @{ Path = $rc; Pattern = 'rc='; Timeout = 30; OnTimeout = 'hung' }))
    } else {
        $l.Add((A wait-up $tag @{ Timeout = 25; Stop = ($isCmd ? $null : $rc) }))
        & $add shot @{ Name = "step${tag}_form"; Keep = $true }
        switch ($variant) {
            'main' {
                & $add sleep @{ Ms = 400 }
                & $add keys @{ Press = @('Enter') }                   # OK with the name empty
                & $add sleep @{ Ms = 1200 }
                & $add shot @{ Name = "step${tag}_msgbox"; Keep = $true }
                & $add diff @{ From = "step${tag}_form"; To = "step${tag}_msgbox" }
                & $add keys @{ Press = @('Enter') }                   # the message box closed
                & $add sleep @{ Ms = 1000 }
                & $add type @{ Text = 'bob'; Enter = $false }
                & $add keys @{ Press = @('Tab') }
                & $add type @{ Text = 's3cret'; Enter = $false }
                & $add sleep @{ Ms = 600 }
                & $add shot @{ Name = "step${tag}_typed" }
                & $add click @{ Target = 'form.admin' }
                & $add sleep @{ Ms = 600 }
                & $add shot @{ Name = "step${tag}_admin" }
                & $add keys @{ Press = @('Tab', 'Space') }
                & $add sleep @{ Ms = 600 }
                & $add shot @{ Name = "step${tag}_checked" }
                & $add keys @{ Press = @('Enter') }
            }
            'esc' { & $add sleep @{ Ms = 500 }; & $add keys @{ Press = @('Esc') } }
            'resize' {
                & $add resize @{ Cols = 3; Rows = 2 }
                & $add sleep @{ Ms = 1800 }
                & $add shot @{ Name = "step${tag}_resized" }
                & $add type @{ Text = 'amy'; Enter = $false }
                & $add sleep @{ Ms = 500 }
                & $add click @{ Target = 'form.ok' }
                if ($isCmd) { & $add wait-end @{ Pattern = $pat; Timeout = 6; OnTimeout = 'clickmissed' } }
                else { & $add wait-file @{ Path = $rc; Pattern = 'rc='; Timeout = 6; OnTimeout = 'clickmissed' } }
                & $add keys @{ If = @('clickmissed'); Press = @('Enter') }
            }
            'ctrlc' { & $add sleep @{ Ms = 600 }; & $add keys @{ Press = @('Ctrl+C') } }
            'kill' {
                & $add sleep @{ Ms = 600 }
                & $add kill-client @{ Pattern = $pat }
                & $add sleep @{ If = @('killed'); Ms = 1000 }
                & $add shot @{ If = @('killed'); Name = "step${tag}_after1s" }
                & $add wait-gone @{ If = @('killed'); Timeout = 8 }
                if ($isCmd) {
                    # one bare Enter first: a fresh cmd prompt, or the window closing on the first input (finding E)
                    & $add keys @{ If = @('killed'); Press = @('Enter') }
                    & $add sleep @{ If = @('killed'); Ms = 800 }
                    & $add shot @{ If = @('killed'); Name = "step${tag}_enter" }
                }
            }
            default { throw "no form variant '$variant'" }
        }
        if ($isCmd) {
            $l.Add((A wait-end $tag @{ Pattern = $pat; Timeout = 20; OnTimeout = 'hung' }))
            $l.Add((A kill-client $tag @{ If = @('hung'); Pattern = $pat }))
            $l.Add((A wait-end $tag @{ If = @('hung'); Pattern = $pat; Timeout = 8; OnTimeout = 'broken' }))
            $l.Add((A type $tag @{ If = @('!broken'); Text = "echo rc=%errorlevel% > $(& $tp "rc_$tag.txt")"; Enter = $true; Cmd = $true }))
            $l.Add((A wait-file $tag @{ If = @('!broken'); Path = $rc; Pattern = 'rc='; Timeout = 6; OnTimeout = 'norc' }))
        } else {
            $l.Add((A wait-file $tag @{ Path = $rc; Pattern = 'rc='; Timeout = 20; OnTimeout = 'hung' }))
            $l.Add((A keys $tag @{ If = @('hung'); Press = @('Ctrl+C') }))
            $l.Add((A wait-file $tag @{ If = @('hung'); Path = $rc; Pattern = 'rc='; Timeout = 6; OnTimeout = 'broken' }))
        }
    }
    $l.Add((A sleep $tag @{ Ms = 600 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after" }))
    $l.Add((A probe $tag @{ If = @('!broken'); Shell = $shell }))
    if ($variant -eq 'resize') { $l.Add((A resize $tag @{ If = @('resized'); Cols = -3; Rows = -2 })) }
    , $l.ToArray()
}

# the 5-L client (l5_client.sh) in a bash window: started with its log in the run folder, then one
# part per selected step 41-46, then Alt+X (step 47: always, it ends the client). Each part waits
# for its event in the log (l5_T.log); a menu left open after a missed part is closed with Esc.
#   41 F10, Right, Left, Down (File's box), Down (Open), Enter -> command \- cmOpen \-
#   42 Alt+H (Help's box), Enter (About)                       -> command \- cmAbout \-
#   43 a click on File in the bar, a click on New in its box   -> command \- cmNew \-
#   44 F2 (the status line's key)                              -> command \- cmSave \-
#   45 a click on 'F5 Mark' in the status line                 -> command \- cmMark \-
#   46 w1 dragged by its title (12 columns, 4 rows), a click on in2 at its new place, 'moved'
#      typed -> changed w1 in2 moved, and the dump after it shows w1 at its new place
#   47 Alt+X -> command \- cmQuit \-, bye quit, rc 0, the terminal clean
function New-ClientActions([string]$tag) {
    $l = [System.Collections.Generic.List[object]]::new()
    $shell = 'bash'
    $tp = { param($n) Get-TypedPath $shell $n }
    $log = Get-RunPath "l5_$tag.log"; $rc = Get-RunPath "rc_$tag.txt"
    $on = @('!nohello')
    $add = { param($op, $f = @{}) if (-not $f.ContainsKey('If')) { $f.If = $on }; $l.Add((A $op $tag $f)) }
    $cmdWait = { param($cm, $step) & $add wait-log @{ Path = $log; Pattern = "(?m)^command`t\\-`t$cm`t"; Timeout = 6; OnTimeout = "no$step" }; & $add keys @{ If = @('!nohello', "no$step"); Press = @('Esc', 'Esc') } }
    $l.Add((A reset $tag))
    foreach ($f in "l5_$tag.log", "l5_$tag.out", "l5_$tag.err", "rc_$tag.txt") { $l.Add((A rm $tag @{ Path = (Get-RunPath $f) })) }
    $l.Add((A type $tag @{ Text = 'clear'; Enter = $true; Cmd = $true }))
    $l.Add((A type $tag @{ Text = "L5_LOG=$(& $tp "l5_$tag.log") bash kcl/docs/dev/fv/live/l5_client.sh > $(& $tp "l5_$tag.out") 2> $(& $tp "l5_$tag.err"); echo `"rc=`$?`" > $(& $tp "rc_$tag.txt")"; Enter = $false; Cmd = $true }))
    $l.Add((A baseline $tag))
    $l.Add((A keys $tag @{ Press = @('Enter') }))
    $l.Add((A wait-log $tag @{ Path = $log; Pattern = "(?m)^hello`tfvserve`t\d+`t(\d+)`t(\d+)"; Timeout = 30; OnTimeout = 'nohello'; Stop = $rc }))
    & $add wait-log @{ Path = $log; Pattern = "(?m)^dump`tend"; Timeout = 10; OnTimeout = 'nodump' }
    & $add sleep @{ Ms = 800 }
    & $add shot @{ Name = "step${tag}_start" }
    $sel = { param($n) Test-LdStep $n $tag }
    if (& $sel 41) {
        & $add mark @{ Name = '41' }
        & $add keys @{ Press = @('F10') }
        & $add sleep @{ Ms = 400 }
        & $add shot @{ Name = "step${tag}_41bar" }
        & $add keys @{ Press = @('Right', 'Left', 'Down') }
        & $add sleep @{ Ms = 500 }
        & $add shot @{ Name = "step${tag}_41box" }
        & $add keys @{ Press = @('Down', 'Enter') }
        & $cmdWait 'cmOpen' 41
    }
    if (& $sel 42) {
        & $add mark @{ Name = '42' }
        & $add keys @{ Press = @('Alt+H') }
        & $add sleep @{ Ms = 500 }
        & $add shot @{ Name = "step${tag}_42help" }
        & $add keys @{ Press = @('Enter') }
        & $cmdWait 'cmAbout' 42
    }
    if (& $sel 43) {
        & $add mark @{ Name = '43' }
        & $add click @{ Target = 'l5.file' }
        & $add sleep @{ Ms = 600 }
        & $add shot @{ Name = "step${tag}_43file" }
        & $add click @{ Target = 'l5.new' }
        & $cmdWait 'cmNew' 43
    }
    if (& $sel 44) { & $add mark @{ Name = '44' }; & $add keys @{ Press = @('F2') }; & $cmdWait 'cmSave' 44 }
    if (& $sel 45) { & $add mark @{ Name = '45' }; & $add click @{ Target = 'l5.mark' }; & $cmdWait 'cmMark' 45 }
    if (& $sel 46) {
        & $add mark @{ Name = '46' }
        & $add drag @{ From = 'l5.title'; To = 'l5.dragto' }
        & $add sleep @{ Ms = 800 }
        & $add shot @{ Name = "step${tag}_46moved" }
        & $add click @{ Target = 'l5.in2moved' }
        & $add sleep @{ Ms = 400 }
        & $add type @{ Text = 'moved'; Enter = $false }
        & $add wait-log @{ Path = $log; Pattern = "(?m)^changed`tw1`t\w+`tmoved$"; Timeout = 6; OnTimeout = 'no46' }
        & $add sleep @{ Ms = 1200 }                     # the client's dump after that event
        & $add shot @{ Name = "step${tag}_46typed" }
    }
    & $add mark @{ Name = '47' }
    & $add keys @{ Press = @('Alt+X') }
    $l.Add((A wait-file $tag @{ Path = $rc; Pattern = 'rc='; Timeout = 15; OnTimeout = 'hung' }))
    $l.Add((A keys $tag @{ If = @('hung'); Press = @('Ctrl+C') }))
    $l.Add((A wait-file $tag @{ If = @('hung'); Path = $rc; Pattern = 'rc='; Timeout = 6; OnTimeout = 'broken' }))
    $l.Add((A sleep $tag @{ Ms = 600 }))
    $l.Add((A shot $tag @{ Name = "step${tag}_after" }))
    $l.Add((A probe $tag @{ If = @('!broken'); Shell = $shell }))
    , $l.ToArray()
}

# ---- the run context and the executor --------------------------------------------------------------
function New-Rec { @{ Flags = [System.Collections.Generic.HashSet[string]]::new(); Notes = [System.Collections.Generic.List[string]]::new(); Shots = [ordered]@{}; Data = @{ Pre = @(); Since = $null; Desc = @(); KillAt = $null; GoneMs = $null; Size = $null } } }

function New-LdContext([bool]$live, [string]$runDir, [int]$maxMinutes) {
    @{ Live = $live; RunDir = $runDir; Session = $null; Cols = 120; Rows = 30; Rec = [ordered]@{}; Base = $null
        Deadline = [DateTime]::UtcNow.AddMinutes($maxMinutes); Opened = [System.Collections.Generic.List[object]]::new()
        UnitErrors = [ordered]@{}; Plan = [System.Collections.Generic.List[string]]::new(); Sent = [System.Collections.Generic.List[string]]::new()
        UsHkl = [IntPtr]::Zero; RuHkl = [IntPtr]::Zero; UnitErrTag = @{}; CurTag = $null }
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

# ---- the remote run folder (ssh units): ld_remote.sh over ssh, mirrored into the local one ---------
# While an ssh tab is open ($script:LdRemote.Active), every read of a run-folder file first
# refreshes the mirror: one ssh call (about 0.2 s) running `ld_remote.sh dump`, at most every
# 250 ms; files are only added / overwritten (the screenshots and logs here stay). A step's rm
# goes to the remote folder with the next dump, which is forced before the next command line is
# typed. The tab's close does a last dump; the judges then read local files only.
$script:LdRemote = $null
$script:LdRemoteProcs = [System.Collections.Generic.List[object]]::new()
function New-LdRemote([string]$dir) {
    @{ Dir = $dir; Active = $true; Last = $null; Rm = [System.Collections.Generic.List[string]]::new(); Have = @{}; Calls = 0; Ms = 0; Fails = 0 }
}
function Get-RemoteDumpCmd([string]$dir, [string[]]$rm = @()) { (@("bash $script:LdRemoteHelper dump $dir") + @($rm | Where-Object { $_ })) -join ' ' }
function Get-RemoteKillCmd([string]$dir, [string]$tag, [string]$pattern) { "bash $script:LdRemoteHelper kill $dir $tag '$pattern'" }

function New-LdSshProcess([string]$remoteCmd) {
    $psi = [System.Diagnostics.ProcessStartInfo]::new($script:LdSshCfg.Exe)
    foreach ($x in (Get-LdSshArgs -remoteCmd $remoteCmd)) { $psi.ArgumentList.Add($x) }
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $p.StandardInput.Close()
    @{ P = $p; Out = $p.StandardOutput.ReadToEndAsync(); Err = $p.StandardError.ReadToEndAsync(); Cmd = $remoteCmd }
}
# Invoke-LdSsh CMD [SECS] -> @{ Rc; Out; Err } (a call over its time is stopped: Rc $null)
function Invoke-LdSsh([string]$remoteCmd, [int]$timeoutSec = 15) {
    $h = New-LdSshProcess $remoteCmd
    if (-not $h.P.WaitForExit($timeoutSec * 1000)) { try { $h.P.Kill($true) } catch { }; $h.P.Dispose(); return @{ Rc = $null; Out = ''; Err = "ssh: no answer within $timeoutSec s" } }
    $h.P.WaitForExit()
    $r = @{ Rc = $h.P.ExitCode; Out = $h.Out.Result; Err = $h.Err.Result }
    $h.P.Dispose()
    $r
}
# a background ssh call (step 33's kill): it ends by itself; the run's cleanup waits for it
function Start-LdSsh([string]$remoteCmd) { $h = New-LdSshProcess $remoteCmd; $script:LdRemoteProcs.Add($h); $h }
function Stop-LdSshProcs([int]$waitSec = 15) {
    foreach ($h in @($script:LdRemoteProcs)) {
        if (-not $h.P.WaitForExit($waitSec * 1000)) { try { $h.P.Kill($true); Write-DLog "WARN background ssh '$($h.Cmd)' stopped" } catch { } }
        $h.P.Dispose()
    }
    $script:LdRemoteProcs.Clear()
}

# the dump's text -> @{ name = bytes } ($null: incomplete, no END line)
function ConvertFrom-RemoteDump([string]$text) {
    $lines = @(($text ?? '') -split "`n" | ForEach-Object { $_.TrimEnd("`r") })
    if ($lines -contains 'NODIR') { return @{} }
    if ($lines -notcontains 'END') { return $null }
    $files = [ordered]@{}
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^F ([A-Za-z0-9._-]+)$' -and $i + 1 -lt $lines.Count) {
            $name = $Matches[1]; $i++
            try { $files[$name] = [Convert]::FromBase64String($lines[$i]) } catch { }
        }
    }
    $files
}

# Update-RemoteMirror [-Force]: one dump (pending rm first), changed files written to the run folder
function Update-RemoteMirror([switch]$Force) {
    $m = $script:LdRemote
    if (-not $m -or -not $m.Active) { return }
    if (-not $Force -and $m.Last -and $m.Last.ElapsedMilliseconds -lt 250) { return }
    $rm = @($m.Rm); $m.Rm.Clear()
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-LdSsh (Get-RemoteDumpCmd $m.Dir $rm) 20
    $m.Calls++; $m.Ms += $sw.ElapsedMilliseconds
    $m.Last = [System.Diagnostics.Stopwatch]::StartNew()
    $files = $r.Rc -eq 0 ? (ConvertFrom-RemoteDump $r.Out) : $null
    if ($null -eq $files) {
        $m.Fails++
        foreach ($n in $rm) { $m.Rm.Add($n) }      # tried again with the next dump
        if ($m.Fails -le 5 -or $m.Fails % 20 -eq 0) { Write-DLog "WARN remote dump failed (rc $($r.Rc)): $(($r.Err ?? '').Trim())" }
        return
    }
    foreach ($n in $files.Keys) {
        $b64 = [Convert]::ToBase64String($files[$n])
        if ($m.Have.ContainsKey($n) -and $m.Have[$n] -eq $b64) { continue }
        [System.IO.File]::WriteAllBytes((Join-Path $script:RunDir $n), $files[$n])
        $m.Have[$n] = $b64
    }
}
function Test-InRunDir([string]$path) { $path -and $path.StartsWith($script:RunDir + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase) }
# a run-folder file exists (the mirror refreshed first while an ssh tab is open)
function Test-RunFile([string]$path) {
    if ($script:LdRemote -and $script:LdRemote.Active -and (Test-InRunDir $path)) { Update-RemoteMirror }
    [System.IO.File]::Exists($path)
}
# a step's old evidence removed: here, and (ssh tab) in the remote folder with the next dump
function Remove-RunFile([string]$path) {
    Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue
    $m = $script:LdRemote
    if ($m -and $m.Active -and (Test-InRunDir $path)) { $n = Split-Path -Leaf $path; $m.Rm.Add($n); [void]$m.Have.Remove($n) }
}

# a file another process holds open for writing (python's log): read shared; $null when missing
function Read-Shared([string]$path) {
    if ($script:LdRemote -and $script:LdRemote.Active -and (Test-InRunDir $path)) { Update-RemoteMirror }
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
        if ($stop -and (Test-RunFile $stop)) { return @{ Ok = $false; Stopped = $true; Ms = $sw.ElapsedMilliseconds; Diff = $d } }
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
    # (ssh tab) the step's rm reach the remote folder before its command line can write anew
    if ($cmd -and $script:LdRemote -and $script:LdRemote.Active -and $script:LdRemote.Rm.Count) {
        Update-RemoteMirror -Force
        if ($script:LdRemote.Rm.Count) { Update-RemoteMirror -Force }
        if ($script:LdRemote.Rm.Count) { throw "LD-REMOTE: the remote rm of $($script:LdRemote.Rm -join ', ') failed twice" }
    }
    if ($cmd) { Wait-Quiet $ctx }     # a new command line: the prompt first
    Write-DLog ("type '$text'" + ($enter ? ' + Enter' : ''))
    foreach ($b in $batches) {
        Send-LdBatch $b
        [TcAuto.Inj]::AllowFrontRecovery = $false     # from now on a lost foreground aborts
        Wait-Ms $ctx 12
    }
}

function Invoke-Key($ctx, [string]$name, $rec = $null) {
    $b = Get-NamedKeyBatch $name
    if (-not $ctx.Live) {
        Send-LdBatch $b
        foreach ($p in [TcAuto.Inj]::Plan) { $ctx.Sent.Add($p) }
        Add-Plan $ctx "  key ${name}: $([TcAuto.Inj]::Describe($b))"
        if ($script:L5Keys.ContainsKey($name)) { Add-Plan $ctx '  (the window''s menu mode checked: left with Esc when it is on)' }
        [TcAuto.Inj]::Plan.Clear()
        return
    }
    Write-DLog "key $name"
    Send-LdBatch $b
    [TcAuto.Inj]::AllowFrontRecovery = $false
    # F10 / Alt can put a Win32 window into its menu mode: then the key went to the window, not the
    # program; Esc leaves it (at most twice), the part is marked
    if ($script:L5Keys.ContainsKey($name)) {
        Start-Sleep -Milliseconds 200
        $h = $ctx.Session.Win.Hwnd
        for ($k = 0; $k -lt 2 -and [TcAuto.W]::InMenuMode($h); $k++) {
            Write-DLog "the window is in menu mode after $name; Esc"
            if ($rec) { [void]$rec.Flags.Add("menumode-$($rec.Data.Part)"); $rec.Notes.Add("the window went into its menu mode after $name (left with Esc)") }
            Send-LdBatch (New-KeyBatch @() 'Esc')
            Start-Sleep -Milliseconds 150
        }
        if ([TcAuto.W]::InMenuMode($h)) { throw [TcAuto.AbortException]::new("the window stays in menu mode after $name") }
    }
}

# the client processes of a step: matching PATTERN (command line), started since the snapshot and
# not running before it, from one Win32_Process snapshot
function Get-StepClients($all, $rec, [string]$pattern) {
    $pre = @($rec.Data.Pre); $since = $rec.Data.Since
    @($all | Where-Object { $_.CommandLine -and $_.CommandLine -match $pattern -and $pre -notcontains [int]$_.ProcessId -and $_.CreationDate -ge $since })
}

# the root of the step's client processes (its parent is not one of them): the client a user would
# start; @{ Root; Parent (text); Why } (Why set when there is not exactly one, or its parent is a
# running process other than a shell this run started). A parent that is gone is accepted: the
# Cygwin-family runtimes start an exec'd program from a forked process that then ends (the root is
# still one this step started: matching, new since the snapshot)
function Find-StepClientRoot($all, $rec, [string]$pattern) {
    $mine = Get-StepClients $all $rec $pattern
    $ids = @($mine | ForEach-Object { [int]$_.ProcessId })
    $roots = @($mine | Where-Object { $ids -notcontains [int]$_.ParentProcessId })
    if ($roots.Count -ne 1) { return @{ Root = $null; Parent = $null; Why = "$($roots.Count) client processes of this step match /$pattern/ ($(($mine | ForEach-Object { "$($_.Name) $($_.ProcessId)" }) -join ', '))" } }
    $root = $roots[0]
    $par = @($all | Where-Object { $_.ProcessId -eq $root.ParentProcessId })
    if ($par.Count -eq 0) { return @{ Root = $root; Parent = "pid $($root.ParentProcessId), gone"; Why = $null } }
    if ($par[0].Name -notmatch '^(bash|cmd)\.exe$' -or $par[0].CreationDate -lt $script:RunT0) {
        return @{ Root = $null; Parent = $null; Why = "the parent of $($root.Name) $($root.ProcessId) is $($par[0].Name) $($par[0].ProcessId) (started $($par[0].CreationDate.ToString('HH:mm:ss'))): not a shell this run started" }
    }
    @{ Root = $root; Parent = "$($par[0].Name) $($par[0].ProcessId)"; ParentRec = (ConvertTo-ProcRec $par[0]); Why = $null }
}
$script:RunT0 = [DateTime]::MaxValue
$script:ServerPattern = 'bin[/\\]fvserve'

# Invoke-Drag: the left button down on FROM, the moves (each a batch of its own: the wrapper checks
# every point is over the client area), up on TO
function Invoke-Drag($ctx, $rec, [string]$from, [string]$to) {
    $a = Get-TargetCell $ctx $from; $b = Get-TargetCell $ctx $to
    $path = Get-DragPath $a $b 3
    $g = Get-ClickGeometry $ctx
    $pts = @($path | ForEach-Object { Get-CellPoint $g.Client $ctx.Cols $ctx.Rows $g.Terminal $g.Scale $_[0] $_[1] })
    $what = "drag $from cell $($a[0]),$($a[1]) -> $to cell $($b[0]),$($b[1]) of $($ctx.Cols)x$($ctx.Rows) via $(($path | ForEach-Object { "$($_[0]),$($_[1])" }) -join ' ') (pixels $(($pts | ForEach-Object { "$($_.X),$($_.Y)" }) -join ' '))"
    if ($rec) { $rec.Notes.Add($what) }
    $batches = [System.Collections.Generic.List[object]]::new()
    $batches.Add(@((New-MouseEv move $pts[0].X $pts[0].Y)))
    $batches.Add(@((New-MouseEv down 1)))
    for ($k = 1; $k -lt $pts.Count; $k++) { $batches.Add(@((New-MouseEv move $pts[$k].X $pts[$k].Y))) }
    $batches.Add(@((New-MouseEv up 1)))
    if (-not $ctx.Live) {
        foreach ($bt in $batches) { Send-LdBatch $bt }
        foreach ($p in [TcAuto.Inj]::Plan) { $ctx.Sent.Add($p) }
        Add-Plan $ctx "  $what"
        [TcAuto.Inj]::Plan.Clear()
        return
    }
    Write-DLog $what
    foreach ($bt in $batches) { Send-LdBatch $bt; Wait-Ms $ctx 150 }
}

# the client rectangle, scale and terminal of the window (dry: a made-up 120x30 screen of 9x18 cells)
function Get-ClickGeometry($ctx) {
    $t = $ctx.Session.Spec.Terminal
    if ($ctx.Live) { return @{ Client = [TcAuto.W]::Client($ctx.Session.Win.Hwnd); Scale = (Get-Scale $ctx.Session.Win.Hwnd); Terminal = $t } }
    $p = $script:Padding[$script:GridTerm[$t]]
    $fake = [TcAuto.RECT]@{ Left = 100; Top = 100; Right = 100 + $ctx.Cols * 9 + $p[0] + $p[2]; Bottom = 100 + $ctx.Rows * 18 + $p[1] + $p[3] }
    @{ Client = $fake; Scale = 1.0; Terminal = $t }
}

# a click target -> its cell on the current screen size
function Get-TargetCell($ctx, [string]$target) {
    switch ($target) {
        'l1.field' { return (Get-L1Cells $ctx.Cols $ctx.Rows).Field }
        'l1.ok' { return (Get-L1Cells $ctx.Cols $ctx.Rows).Ok }
        'menu.item2' { return (Get-MenuCells $ctx.Cols $ctx.Rows).Item2 }
        'menu.ok' { return (Get-MenuCells $ctx.Cols $ctx.Rows).Ok }
        'form.admin' { return (Get-FormCells $ctx.Cols $ctx.Rows).Admin }
        'form.ok' { return (Get-FormCells $ctx.Cols $ctx.Rows).Ok }
        'l5.file' { return (Get-L5Cells $ctx.Cols $ctx.Rows).File }
        'l5.new' { return (Get-L5Cells $ctx.Cols $ctx.Rows).New }
        'l5.mark' { return (Get-L5Cells $ctx.Cols $ctx.Rows).Mark }
        'l5.title' { return (Get-L5Cells $ctx.Cols $ctx.Rows).Title }
        'l5.dragto' { return (Get-L5Cells $ctx.Cols $ctx.Rows).DragTo }
        'l5.in2moved' { return (Get-L5Cells $ctx.Cols $ctx.Rows).In2Moved }
    }
    throw "no click target '$target'"
}

function Invoke-Click($ctx, $rec, [string]$target) {
    $cells = Get-TargetCell $ctx $target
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

# step 33 over ssh, "from another window": a second ssh (in the background) runs ld_remote.sh kill:
# the one child of the tab's shell matching PATTERN gets `kill PID` (SIGTERM; form.sh traps
# none), then the script watches its descendants and the shell and writes kill_TAG.txt. Here: wait
# (<= 8 s) until it says killed / nokill; Wait-RemoteGone reads the rest.
function Invoke-RemoteKill($ctx, $rec, $a) {
    $tag = $a.Tag
    $cmd = Get-RemoteKillCmd (Get-RemoteRunDir $ctx.RunDir) $tag $a.Pattern
    if (-not $ctx.Live) { Add-Plan $ctx "  stop the client over a second ssh (another window): $cmd (the one child of the tab's shell matching /$($a.Pattern)/, kill PID = SIGTERM; it watches the children end and the shell live on, into kill_$tag.txt)"; return }
    $f = Get-RunPath "kill_$tag.txt"
    Remove-RunFile $f
    Update-RemoteMirror -Force
    [void](Start-LdSsh $cmd)
    Write-DLog "[$tag] remote kill: $cmd"
    $ok = Wait-Until $ctx 8 { Test-FileMatch $f '(?m)^(killed|nokill)' }
    $t = (Read-Shared $f) ?? ''
    if ($t -match '(?m)^killed') {
        $rec.Data.KillAt = [DateTime]::UtcNow
        [void]$rec.Flags.Add('killed')
        $cl = ($t -match '(?m)^client (\d+) (.*)$') ? "$($Matches[1]) ($($Matches[2].Trim()))" : '?'
        $desc = ($t -match '(?m)^desc ?(.*)$') ? @($Matches[1].Trim() -split '\s+' | Where-Object { $_ }) : @()
        $rec.Data.Desc = @($desc | ForEach-Object { @{ Pid = [int]$_; Name = 'remote'; Start = $null; Cmd = '' } })
        $rec.Notes.Add("stopped the remote client pid $cl with kill (SIGTERM) from a second ssh; its children: $($desc -join ', ')")
        Write-DLog "[$tag] remote kill: client $cl, children $($desc -join ' ')"
    } else {
        $why = ($t -match '(?m)^nokill (.*)$') ? $Matches[1] : ($ok ? '?' : "no answer in kill_$tag.txt within 8 s")
        $rec.Notes.Add("kill: $why; nothing stopped"); Write-DLog "[$tag] remote kill: $why"
    }
}
function Wait-RemoteGone($ctx, $rec, $a) {
    $tag = $a.Tag
    if (-not $ctx.Live) { Add-Plan $ctx "  wait (<= $($a.Timeout + 6) s) for kill_$tag.txt to tell the children's end (gone MS / lingered) and the shell's life 4 s on"; return }
    if (-not $rec.Flags.Contains('killed')) { return }
    $f = Get-RunPath "kill_$tag.txt"
    $ok = Wait-Until $ctx ($a.Timeout + 6) { Test-FileMatch $f '(?m)^shell ' }
    $t = (Read-Shared $f) ?? ''
    if ($t -match '(?m)^gone (\d+)') { $rec.Data.GoneMs = [int]$Matches[1]; $rec.Notes.Add("the children ended within $($Matches[1]) ms of the kill") }
    if ($t -match '(?m)^lingered (.*)$') { [void]$rec.Flags.Add('lingered'); $rec.Notes.Add("still running $($a.Timeout) s after the kill: $($Matches[1]); stopped by pid (SIGKILL)") }
    if ($t -match '(?m)^shell alive (\d+)') { $rec.Notes.Add("the window's shell bash $($Matches[1]) still runs 4 s on") }
    if ($t -match '(?m)^shell gone (\d+)') { [void]$rec.Flags.Add('shellgone'); $rec.Notes.Add("the window's shell ENDED by itself $($Matches[1]) ms after the kill, before any input") }
    if (-not $ok) { $rec.Notes.Add("kill_$tag.txt incomplete after $($a.Timeout + 6) s") }
}

function Invoke-LdAction($ctx, $a) {
    $rec = $a.Tag ? $ctx.Rec[$a.Tag] : $null
    if ($a.Op -ne 'reset' -and $a.If -and -not (Test-ActionIf $rec $a.If)) { return }
    $live = $ctx.Live
    $leaf = { param($p) Split-Path -Leaf $p }
    switch ($a.Op) {
        'reset' { $ctx.Rec[$a.Tag] = New-Rec; $ctx.CurTag = $a.Tag; if (-not $live) { Add-Plan $ctx "-- [$($a.Tag)]" } }
        'type' { Invoke-Type $ctx $a.Text ([bool]$a.Enter) ([bool]$a.Uni) ([bool]$a.Cmd) }
        'keys' { foreach ($k in $a.Press) { Invoke-Key $ctx $k $rec; Wait-Ms $ctx 150 } }
        'mark' { $rec.Data.Part = $a.Name; if (-not $live) { Add-Plan $ctx "  -- part: step $($a.Name)" } else { Write-DLog "[$($a.Tag)] step $($a.Name)" } }
        'drag' { Invoke-Drag $ctx $rec $a.From $a.To }
        'diff' {
            if (-not $live) { Add-Plan $ctx "  compare the screenshots $($a.From) and $($a.To)"; return }
            $x = $rec.Data["px:$($a.From)"]; $y = $rec.Data["px:$($a.To)"]
            if ($x -and $y) { $rec.Data["diff:$($a.To)"] = [TcLive.Pix]::Diff($x, $y); Write-DLog ("[$($a.Tag)] $($a.From) -> $($a.To): {0:P1} changed" -f $rec.Data["diff:$($a.To)"]) }
            $rec.Data.Remove("px:$($a.From)"); $rec.Data.Remove("px:$($a.To)")
        }
        'snap' {
            # (ssh tab) the remote kill takes the one child of the window's shell that matches: no snapshot
            if ($ctx.Session.Spec.Remote) { if (-not $live) { Add-Plan $ctx "  (remote: the client will be the one child of the tab's shell matching /$($a.Pattern)/)" }; return }
            if (-not $live) { Add-Plan $ctx "  (note the processes matching /$($a.Pattern)/ already running: never touched)"; return }
            $all = @(Get-CimInstance Win32_Process)
            $rec.Data.Pre = @($all | Where-Object { $_.CommandLine -and $_.CommandLine -match $a.Pattern } | ForEach-Object { [int]$_.ProcessId })
            $rec.Data.PreSrv = @($all | Where-Object { $_.CommandLine -and $_.CommandLine -match $script:ServerPattern } | ForEach-Object { [int]$_.ProcessId })
            $rec.Data.Since = (Get-Date).AddSeconds(-2)
        }
        'kill-client' {
            if ($ctx.Session.Spec.Remote) { Invoke-RemoteKill $ctx $rec $a; return }
            if (-not $live) { Add-Plan $ctx "  stop the client this step started (/$($a.Pattern)/, the root of its processes, its parent a shell of this run) by its pid; never by image name"; return }
            $all = @(Get-CimInstance Win32_Process)
            $f = Find-StepClientRoot $all $rec $a.Pattern
            if (-not $f.Root) { $rec.Notes.Add("kill: $($f.Why); nothing stopped"); Write-DLog "[$($a.Tag)] kill: $($f.Why); nothing stopped"; return }
            $cl = ConvertTo-ProcRec $f.Root
            # its Windows descendants, and the fvserve processes this step started (on the
            # Cygwin-family runtimes a coproc's exec'd program is no Windows child of the client)
            $srv = @($all | Where-Object { $_.CommandLine -and $_.CommandLine -match $script:ServerPattern -and @($rec.Data.PreSrv) -notcontains [int]$_.ProcessId -and $_.CreationDate -ge $rec.Data.Since })
            $tree = @{}
            foreach ($p in @((Get-Descendants $all ([int]$f.Root.ProcessId)) | ForEach-Object { $_ }) + $srv) { $tree[[int]$p.ProcessId] = $p }
            $desc = @($tree.Values | ForEach-Object { ConvertTo-ProcRec $_ } | Where-Object { $_ })
            $rec.Data.Desc = $desc
            $rec.Data.Shell = $f.ContainsKey('ParentRec') ? $f.ParentRec : $null     # checked after (wait-gone): the window's shell must live on
            if ($cl -and (Test-SameProcess $cl)) {
                Stop-Process -Id $cl.Pid -Force
                $rec.Data.KillAt = [DateTime]::UtcNow
                [void]$rec.Flags.Add('killed')
                $rec.Notes.Add("stopped $($cl.Name) pid $($cl.Pid) (parent $($f.Parent)); its children: $(($desc | ForEach-Object { "$($_.Name) $($_.Pid)" }) -join ', ')")
                Write-DLog "[$($a.Tag)] stopped $($cl.Name) pid $($cl.Pid) ($($cl.Cmd)); children $(($desc | ForEach-Object { "$($_.Name):$($_.Pid)" }) -join ' ')"
            }
        }
        'wait-end' {
            if (-not $live) { Add-Plan $ctx "  wait until the step's client (/$($a.Pattern)/) has ended (<= $($a.Timeout) s$($a.OnTimeout ? ", else flag $($a.OnTimeout)" : ''))"; return }
            $pat = $a.Pattern; $r0 = $rec
            $ok = Wait-Until $ctx $a.Timeout { @(Get-StepClients @(Get-CimInstance Win32_Process) $r0 $pat).Count -eq 0 }
            if (-not $ok) { if ($a.OnTimeout) { [void]$rec.Flags.Add($a.OnTimeout) }; $rec.Notes.Add("the client /$pat/ still ran after $($a.Timeout) s"); Write-DLog "[$($a.Tag)] the client still runs after $($a.Timeout) s" }
        }
        'sleep' { Wait-Ms $ctx $a.Ms }
        'rm' { if ($live) { Remove-RunFile $a.Path } }
        'baseline' { if ($live) { $ctx.Base = Get-ClientShot $ctx.Session.Win.Hwnd } else { Add-Plan $ctx '  (screen baseline captured)' } }
        'wait-file' {
            if (-not $live) { Add-Plan $ctx "  wait for $(& $leaf $a.Path)$($a.Pattern ? " matching /$($a.Pattern)/" : '') (<= $($a.Timeout) s$($a.OnTimeout ? ", else flag $($a.OnTimeout)" : ''))"; return }
            $p = $a.Path; $pat = $a.Pattern; $stop = $a.Stop
            $ok = Wait-Until $ctx $a.Timeout { (Test-FileMatch $p $pat) -or ($stop -and (Test-RunFile $stop)) }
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
                if ($a.Keep) { $rec.Data["px:$($a.Name)"] = $s.Bytes }      # for a later diff (then dropped)
                Write-DLog ("[$($a.Tag)] screenshot $($a.Name).png (ink {0:P0}, colour {1:P1})" -f $rec.Shots[$a.Name].Ink, $rec.Shots[$a.Name].Sat)
            }
        }
        'click' { Invoke-Click $ctx $rec $a.Target }
        'resize' { Invoke-Resize $ctx $rec $a.Cols $a.Rows }
        'wait-log' {
            $log = $a.Path ? $a.Path : $script:L1Log; $pat = $a.Pattern; $stop = $a.Stop
            if (-not $live) { Add-Plan $ctx "  wait for /$($a.Pattern)/ in $(& $leaf $log) (<= $($a.Timeout) s$($a.OnTimeout ? ", else flag $($a.OnTimeout)" : ''))"; return }
            $state = @{ M = $null; Stopped = $false }
            $ok = Wait-Until $ctx $a.Timeout {
                $t = Read-Shared $log; if ($t -and $t -match $pat) { $state.M = $Matches; return $true }
                if ($stop -and (Test-RunFile $stop)) { $state.Stopped = $true; return $true }
                $false
            }
            if ($ok -and $state.Stopped) { $ok = $false; $rec.Notes.Add("$(& $leaf $stop) came before /$pat/: the program ended") }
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
            if ($ctx.Session.Spec.Remote) { Wait-RemoteGone $ctx $rec $a; return }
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
            $sh = $rec.Data.Contains('Shell') ? $rec.Data.Shell : $null
            if ($sh) {
                # watch the shell for 4 s with no input, so an end on its own is told apart from one the next typed line causes
                $died = Wait-Until $ctx 4 { -not (Test-SameProcess $sh) }
                $ms = $rec.Data.KillAt ? [int]([DateTime]::UtcNow - $rec.Data.KillAt).TotalMilliseconds : -1
                if (-not $died) { $rec.Notes.Add("the window's shell $($sh.Name) $($sh.Pid) still runs 4 s on") }
                else { [void]$rec.Flags.Add('shellgone'); $rec.Notes.Add("the window's shell $($sh.Name) $($sh.Pid) ENDED by itself $ms ms after the kill, before any input"); Write-DLog "[$($a.Tag)] the shell $($sh.Name) $($sh.Pid) ended $ms ms after the kill (no input sent)" }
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
            Remove-RunFile (Get-RunPath $f)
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
        if ($spec.Remote) {
            $rd = Get-RemoteRunDir $ctx.RunDir
            Add-Plan $ctx "  first: ssh $script:LdVm (no window): test -r $script:LdRemoteHelper && mkdir -p $rd (else the unit fails: vmlab.sh up / sync $script:LdVm)"
            Add-Plan $ctx "  the evidence files: written in $rd; fetched into the run folder by $($script:LdSshCfg.Exe) $((Get-LdSshArgs -remoteCmd (Get-RemoteDumpCmd $rd)) -join ' ') (at most every 250 ms while a step reads one, forced before a command line after a step's rm, once when the tab closes)"
        }
        foreach ($line in $setup) { Invoke-Type $ctx $line $true }
        Add-Plan $ctx "  wait for ready_$name.txt (<= 30 s)"
        return
    }
    if ($spec.Remote) {
        # the VM must answer and hold the synced tree before a window opens
        $rd = Get-RemoteRunDir $ctx.RunDir
        $chk = Invoke-LdSsh "test -r $script:LdRemoteHelper && mkdir -p $rd && echo LD-OK" 25
        if ($chk.Out -notmatch 'LD-OK') { $s.Broken = $true; throw "LD-NO-VM: ssh to $script:LdVm gave rc $($chk.Rc) [$(($chk.Err ?? '').Trim())]: bash tools/vmlab/vmlab.sh up $script:LdVm, then sync $script:LdVm" }
        $script:LdRemote = New-LdRemote $rd
        Write-DLog "${name}: $script:LdVm answers; remote run folder $rd"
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
    Wait-Ms $ctx ($spec.Remote ? 4500 : ($spec.Shell -eq 'bash' ? 2500 : 1200))     # ssh: the connection and the remote login first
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
        # (ssh tab) the last dump: every evidence file is local before the judges read them
        if ($s.Spec.Remote -and $script:LdRemote -and $script:LdRemote.Active) {
            try { Update-RemoteMirror -Force; Write-DLog "$($s.Name): remote files fetched ($($script:LdRemote.Calls) dumps, $($script:LdRemote.Ms) ms in all, $($script:LdRemote.Fails) failed)" } catch { Write-DLog "WARN $($s.Name): the last remote dump failed: $($_.Exception.Message)" }
        }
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
        if ($s.Spec.Terminal -notin 'wt', 'ssh') {
            $p = Get-Process -Id $s.Win.Pid -ErrorAction SilentlyContinue
            if ($p -and $p.ProcessName -in 'mintty', 'conhost', 'OpenConsole') { Stop-Process -Id $p.Id -Force; Write-DLog "$($s.Name): stopped the window's process $($p.ProcessName) $($p.Id)"; return }
        }
        Write-DLog "WARN $($s.Name): the window stays open; no key is sent to it"
    } finally {
        if ($s.Spec.Remote -and $script:LdRemote) { $script:LdRemote.Active = $false }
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
        # Part 3's client units: Left Alt, F2, F10 allowed for this unit only
        try {
            Use-LdAllowList $un.Keys
            if ($un.Keys -ne 'base' -and -not $ctx.Live) { Add-Plan $ctx "  (allow-list: + Left Alt (with H or X only), F2, F10 for this unit)" }
            foreach ($a in (Get-UnitActions $id)) { Invoke-LdAction $ctx $a }
        } finally { Use-LdAllowList 'base' }
        # only this unit's records: an earlier broken window was already replaced
        foreach ($k in @($ctx.Rec.Keys)) { if ($before -notcontains $k -and $ctx.Rec[$k].Flags.Contains('broken')) { $ctx.Session.Broken = $true } }
    } catch {
        $ex = $_.Exception
        while ($ex -and -not ($ex -is [TcAuto.AbortException])) { $ex = $ex.InnerException }
        if ($ex) { throw $ex }
        $msg = $_.Exception.Message
        $ctx.UnitErrors[$id] = $msg
        $ctx.UnitErrTag[$id] = $ctx.CurTag
        Write-DLog "unit ${id}: $msg$($msg -match '^LD-' ? '' : " at $($_.InvocationInfo.PositionMessage)")"
        if ($ctx.Session) { $ctx.Session.Broken = $true; Close-Session $ctx $false }
    }
}

# ---- judging ------------------------------------------------------------------------------------
function New-Res([string]$status, [string]$seen) { @{ Status = $status; Seen = $seen } }
function Get-RunText($ctx, [string]$name) { Read-Shared (Join-Path $ctx.RunDir $name) }
function Get-Rc($ctx, [string]$tag) { $t = Get-RunText $ctx "rc_$tag.txt"; if ($t -and $t -match 'rc=(-?\d+)') { [int]$Matches[1] } else { $null } }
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
        { $_ -ge 29 -and $_ -le 33 } { Join-Terminals $ctx @('F29w', 'F29c', 'F29m', 'F29s') $script:FormVariants[$n - 29] $err }
        { $_ -ge 34 -and $_ -le 38 } { Join-Terminals $ctx @('P34w', 'P34c') $script:FormVariants[$n - 34] $err }
        39 { Join-Terminals $ctx @('P39m') 'nohello' $err }
        40 { Join-Terminals $ctx @('P40s') 'main' $err }
        { $_ -ge 41 -and $_ -le 47 } { Join-Terminals $ctx @('C41w', 'C41c', 'C41m', 'C41s') ([string]$n) $err }
        48 { Get-SshSummary $ctx $err }
    }
}

# ---- Part 3's judges ------------------------------------------------------------------------------
$script:UnitLabel = @{ w = 'WT'; c = 'conhost'; m = 'mintty'; s = 'MSYS2 mintty' }
$script:UnitLabelById = @{ F29s = 'ssh (WT, Linux bash)'; C41s = 'ssh (WT, Linux bash)' }
function Get-UnitLabel([string]$u) { $script:UnitLabelById.ContainsKey($u) ? $script:UnitLabelById[$u] : $script:UnitLabel[[string]$u[-1]] }

# step 48: 29-33 and 41-47 on the ssh tab, one part per step (FAIL if one failed, else needs a
# look if one does)
function Get-SshSummary($ctx, $err) {
    $parts = @(); $sts = @()
    foreach ($n in @(29..33) + @(41..47)) {
        $u = $n -le 33 ? 'F29s' : 'C41s'
        $what = $n -le 33 ? $script:FormVariants[$n - 29] : [string]$n
        $tag = $n -le 33 ? "$u-$what" : $u
        if (-not $ctx.Rec.Contains($tag) -and -not $ctx.UnitErrors.Contains($u)) { continue }
        $x = Join-Terminals $ctx @($u) $what $err
        $sts += $x.Status
        $parts += "${n}: $($x.Status) ($($x.Seen -replace '^ssh \(WT, Linux bash\): (OK|FAIL|LOOK) \((.*)\)$', '$2'))"
    }
    if (-not $parts.Count) { return New-Res 'FAIL' "not run$(& $err 'F29s')$(& $err 'C41s')" }
    $st = ($sts -contains 'FAIL') ? 'FAIL' : (($sts -contains 'LOOK') ? 'LOOK' : 'OK')
    New-Res $st ("ssh to $script:LdVm (WT tab): " + ($parts -join ' ### '))
}

# one row from the units of several terminals (the ones that ran): FAIL if one failed, else needs a
# look if one does, else OK; the seen text per terminal
function Join-Terminals($ctx, [string[]]$units, [string]$what, $err) {
    $parts = @(); $sts = @()
    foreach ($u in $units) {
        $tag = $u -like 'C41*' ? $u : "$u-$what"
        $ran = $ctx.Rec.Contains($tag) -or $ctx.UnitErrors.Contains($u)
        if (-not $ran) { continue }
        $x = if ($ctx.Rec.Contains($tag)) {
            try { ($u -like 'C41*') ? (Get-ClientCheck $ctx $u ([int]$what)) : (Get-FormCheck $ctx $tag $what) }
            catch { New-Res 'FAIL' "driver: judge error: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
        } else { New-Res 'FAIL' "not run$(& $err $u)" }
        # a driver error fails the run it happened in (and the ones never reached), not the runs before it
        if ($ctx.UnitErrors.Contains($u) -and ($u -like 'C41*' -or $ctx.UnitErrTag[$u] -eq $tag) -and $x.Seen -notmatch '\(driver: ') { $x = New-Res 'FAIL' "$($x.Seen)$(& $err $u)" }
        $sts += $x.Status
        $parts += "$(Get-UnitLabel $u): $($x.Status) ($($x.Seen))"
    }
    if (-not $parts.Count) { return New-Res 'FAIL' 'not run' }
    $st = ($sts -contains 'FAIL') ? 'FAIL' : (($sts -contains 'LOOK') ? 'LOOK' : 'OK')
    New-Res $st ($parts -join ' ### ')
}

# one run of the form (New-FormActions) against what its variant wants
function Get-FormCheck($ctx, [string]$tag, [string]$variant) {
    $r = $ctx.Rec[$tag]
    $out = ((Get-RunText $ctx "form_$tag.out") ?? '').Trim()
    $err = ((Get-RunText $ctx "form_$tag.err") ?? '').Trim() -replace '\s+', ' '
    $rc = Get-Rc $ctx $tag
    $ink = Get-Ink $r "step${tag}_after"
    $bad = @(); $info = @()
    if ($r.Flags.Contains('noup')) { $bad += 'the form was not seen on the screen' }
    if ($r.Flags.Contains('ended')) { $bad += 'the form ended at once' }
    if ($r.Flags.Contains('hung')) { $bad += 'it did not end by itself (Ctrl+C / a kill ended it)' }
    switch ($variant) {
        'main' {
            if ($out -ne $script:FormLine.main) { $bad += "stdout [$out] (want [$($script:FormLine.main)])" }
            if ($rc -ne 0) { $bad += "rc=$($rc ?? 'none') (want 0)" }
            $md = $r.Data["diff:step${tag}_msgbox"]
            if ($null -ne $md) { $info += ("the message box changed {0:P1} of the screen" -f $md); if ($md -lt 0.01) { $bad += 'no message box seen after Enter with the name empty' } }
            $info += "needs a look (the password masked, Admin and the check box marked): $(Format-Shot $r "step${tag}_msgbox"), $(Format-Shot $r "step${tag}_typed"), $(Format-Shot $r "step${tag}_checked")"
        }
        'esc' {
            if ($out -ne 'cancelled') { $bad += "stdout [$out] (want [cancelled])" }
            if ($rc -ne 1) { $bad += "rc=$($rc ?? 'none') (want 1)" }
        }
        'resize' {
            if ($out -ne $script:FormLine.resize) { $bad += "stdout [$out] (want [$($script:FormLine.resize)])" }
            if ($rc -ne 0) { $bad += "rc=$($rc ?? 'none') (want 0)" }
            if ($r.Flags.Contains('clickmissed')) { $bad += 'the click on OK at its new place did not end the form (Enter did)' }
            $info += "needs a look (a clean redraw): $(Format-Shot $r "step${tag}_form") -> $(Format-Shot $r "step${tag}_resized")"
        }
        'ctrlc' {
            if ($rc -ne 130) { $bad += "rc=$($rc ?? 'none') (want 130)" }
            if ($out) { $info += "stdout [$out]" }
        }
        'kill' {
            if (-not $r.Flags.Contains('killed')) { $bad += 'the client was not stopped' }
            if ($r.Flags.Contains('lingered')) { $bad += 'processes of the client lingered (stopped by pid)' }
            if ($r.Flags.Contains('killed') -and -not @($r.Data.Desc).Count) { $bad += 'no fvserve process of this step was found to watch' }
            if ($r.Flags.Contains('shellgone')) { $bad += 'the window''s shell ended too (the window closed)' }
            $ink1 = Get-Ink $r "step${tag}_after1s"
            if ($null -ne $ink1 -and $ink1 -ge $script:CleanInk) { $bad += ("1 s after the kill the screen still had {0:P0} ink" -f $ink1) }
            $info += "rc=$($rc ?? 'none')"
            if ($null -ne $r.Data.GoneMs) { $info += "its processes ended within $($r.Data.GoneMs) ms" }
            $info += "1 s after: $(Format-Shot $r "step${tag}_after1s")"
        }
        'nohello' {
            if ($rc -ne 255) { $bad += "rc=$($rc ?? 'none') (want 255)" }
            if ($err -notmatch 'no terminal') { $bad += "stderr without 'no terminal'" }
        }
    }
    if (-not $r.Flags.Contains('probe')) { $bad += 'no echo probe (the shell did not read the next line)' }
    if ($null -ne $ink -and $ink -ge $script:CleanInk) { $bad += ("the screen after had {0:P0} ink (the form left?)" -f $ink) }
    $notes = @($r.Notes | Where-Object { $_ -like 'click *' -or $_ -like 'window resized*' -or $_ -like 'stopped *' -or $_ -like 'kill:*' -or $_ -like 'still running*' -or $_ -like "the window's shell*" })
    $txt = "stdout [$out], rc=$($rc ?? 'none')" + ($err ? ", stderr [$($err.Substring(0, [math]::Min(200, $err.Length)))]" : '') + ($info.Count ? "; $($info -join '; ')" : '') + ($notes.Count ? "; $($notes -join '; ')" : '') + "; $(Format-Shot $r "step${tag}_after")"
    if ($bad.Count) { return New-Res 'FAIL' "$($bad -join '; '); $txt" }
    New-Res ($variant -in 'main', 'resize' ? 'LOOK' : 'OK') $txt
}

# the client's log: its lines (CR and empty lines dropped)
function Get-L5Lines([string]$text) { @(($text ?? '') -split "`n" | ForEach-Object { $_.TrimEnd("`r") } | Where-Object { $_ }) }

# the dump the client asked for after the last line matching PATTERN: row number -> text ($null: none)
function Get-L5DumpAfter($lines, [string]$pattern) {
    $i = -1
    for ($k = 0; $k -lt $lines.Count; $k++) { if ($lines[$k] -match $pattern) { $i = $k } }
    if ($i -lt 0) { return $null }
    $rows = @{}
    for ($k = $i + 1; $k -lt $lines.Count; $k++) {
        if ($lines[$k] -match "^row`t(\d+)`t(.*)$") { $rows[[int]$Matches[1]] = $Matches[2]; continue }
        if ($lines[$k] -match "^dump`tend") { if ($rows.Count) { return $rows } }
    }
    $null
}

# where w1 is in a dump: @(X, Y) of its top-left corner (the row with its title), $null when not there
function Get-L5WindowPos($rows) {
    if (-not $rows) { return $null }
    foreach ($y in ($rows.Keys | Sort-Object)) {
        $t = $rows[$y]
        if ($t.Contains('Drag me')) { $x = $t.IndexOf([char]0x2554); if ($x -ge 0) { return @($x, [int]$y) } }
    }
    $null
}

# one step of the client unit UNIT from its log, flags and shots
function Get-ClientCheck($ctx, [string]$unit, [int]$step) {
    $r = $ctx.Rec[$unit]
    $lines = Get-L5Lines (Get-RunText $ctx "l5_$unit.log")
    $hello = @($lines | Where-Object { $_ -like "hello`t*" } | Select-Object -First 1)
    if (-not $hello) {
        $e = ((Get-RunText $ctx "l5_$unit.err") ?? '').Trim() -replace '\s+', ' '
        return New-Res 'FAIL' "the client did not start: rc=$((Get-Rc $ctx $unit) ?? 'none'), stderr [$e]; $(Format-Shot $r "step${unit}_after")"
    }
    $has = { param($cm) @($lines | Where-Object { $_ -match "^command`t\\-`t$cm`t" }).Count -gt 0 }
    $mm = $r.Flags.Contains("menumode-$step")
    $one = {
        param($cm, $how, $shots)
        $ok = (& $has $cm) -and -not $mm -and -not $r.Flags.Contains("no$step")
        $clicks = @($r.Notes | Where-Object { $_ -like 'click *' -and (($step -eq 43 -and ($_ -like '*l5.file*' -or $_ -like '*l5.new*')) -or ($step -eq 45 -and $_ -like '*l5.mark*')) })
        $txt = "$how -> " + ((& $has $cm) ? "command \- $cm \-" : "no 'command \- $cm' in the log") + ($mm ? '; the WINDOW went into its menu mode (left with Esc)' : '') + (($clicks.Count -and ($step -in @(43, 45))) ? "; $($clicks -join '; ')" : '') + ($shots ? "; $shots" : '')
        New-Res ($ok ? 'OK' : 'FAIL') $txt
    }
    switch ($step) {
        41 { return & $one 'cmOpen' 'F10, Right, Left, Down, Down, Enter' "$(Format-Shot $r "step${unit}_41bar"), $(Format-Shot $r "step${unit}_41box")" }
        42 { return & $one 'cmAbout' 'Alt+H, Enter' (Format-Shot $r "step${unit}_42help") }
        43 { return & $one 'cmNew' 'a click on File, a click on New' (Format-Shot $r "step${unit}_43file") }
        44 { return & $one 'cmSave' 'F2' '' }
        45 { return & $one 'cmMark' "a click on 'F5 Mark'" '' }
        46 {
            $cells = Get-L5Cells 80 24
            $before = Get-L5WindowPos (Get-L5DumpAfter $lines "^hello`t")
            $ch = @($lines | Where-Object { $_ -match "^changed`tw1`t\w+`t" })
            $last = $ch.Count ? $ch[-1] : $null
            $after = Get-L5WindowPos (Get-L5DumpAfter $lines "^changed`tw1`t")
            $drag = @($r.Notes | Where-Object { $_ -like 'drag *' }) -join '; '
            $txt = "w1 before $(($before ?? @('?')) -join ','), after $(($after ?? @('?')) -join ',') (want $($cells.WinMoved -join ',')); last changed: $(($last ?? 'none') -replace "`t", ' '); $drag; $(Format-Shot $r "step${unit}_46moved")"
            $ok = $before -and $after -and ($after -join ',') -eq ($cells.WinMoved -join ',') -and ($before -join ',') -eq ($cells.Win -join ',') -and $last -eq "changed`tw1`tin2`tmoved"
            return New-Res ($ok ? 'OK' : 'FAIL') $txt
        }
        47 {
            $rc = Get-Rc $ctx $unit
            $out = ((Get-RunText $ctx "l5_$unit.out") ?? '').Trim()
            $ink = Get-Ink $r "step${unit}_after"
            $bye = @($lines | Where-Object { $_ -like "bye`t*" }) -join ' '
            $ok = (& $has 'cmQuit') -and $bye -eq "bye`tquit" -and $rc -eq 0 -and $r.Flags.Contains('probe') -and $null -ne $ink -and $ink -lt $script:CleanInk -and -not $r.Flags.Contains('hung')
            return New-Res ($ok ? 'OK' : 'FAIL') ("Alt+X -> $((& $has 'cmQuit') ? 'command \- cmQuit \-' : 'no cmQuit'), $($bye -replace "`t", ' '), rc=$($rc ?? 'none'), stdout [$out], echo probe $($r.Flags.Contains('probe') ? 'ok' : 'MISSING')$($r.Flags.Contains('menumode-47') ? '; the WINDOW went into its menu mode' : ''); $(Format-Shot $r "step${unit}_after")")
        }
    }
    New-Res 'FAIL' "no judge for step $step"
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
    $script:SelSteps = $steps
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
        $script:RunT0 = [DateTime]::Now.AddSeconds(-2)     # a client's parent shell must be younger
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
            , @('background ssh calls', { Stop-LdSshProcs 15 })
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
