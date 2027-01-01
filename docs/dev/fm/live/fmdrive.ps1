<#
.SYNOPSIS
    fmdrive.ps1 -- drives LIVE_FM.md's checks in one real terminal window: a plain list of
    actions (fmdrive\*.txt) is typed / clicked, and every "shot" is saved as a PNG for a person to judge.

.DESCRIPTION
    Built on ..\..\fv\live\livedrive.ps1 (and so on tools\termcheck\autodrive.ps1): the same SendInput
    wrapper and rails (the target window in front before every batch, abort when the mouse is moved or
    a modifier is held by hand, mouse points only over the window), the same start and cleanup. Default
    is a dry run. A live run first waits until nobody has touched the computer for -IdleSeconds.

    pwsh -File kcl\docs\dev\fm\live\fmdrive.ps1 -Terminal wt -Script part1 -OutDir DIR [-Live]

    Actions, one per line (# = a comment):
      cmd TEXT       a shell command line (waits for a quiet screen first), Enter
      type TEXT      typed characters          line TEXT   the same, then Enter
      key K [K ...]  keys: Enter Esc F1 Ctrl+S Alt+. Shift+F6 Ctrl+PgDn ...; K*N = N times
      hold K MS      K repeated every 33 ms    wait MS
      shot NAME      wait until the screen holds still (<= 6 s), save NAME.png
      now NAME       save NAME.png at once
      file NAME S    wait up to S seconds for $R/NAME (a cmd writes it), log its text; none = the unit fails
      click C R [right|dbl]    wheel C R N    (cells from 0; N notches, + = up); zoom N = Ctrl + wheel
      click @NAME [right|dbl]  the cell that SCRIPT.cells gives for this window's size
      lang ru|us     the window's keyboard layout (keys keep their names: the physical ones)
      toggle K       K, and once more when the window's size changed (Alt+Enter = full screen)
      mkfile / rmfile NAME   in the test folder's left, from outside kfm
      resize DC DR   by cells        px W H   the window's outer size in pixels       size0  as at the start

    -Terminal vscode: a VS Code of its own (a profile and an extensions folder in the run folder, so nobody's
    window or settings are touched), Git Bash in a terminal in the editor area, VS Code's default keys. The cells for
    the mouse are measured: the terminal is filled with one colour for a moment.
#>
[CmdletBinding()]
param(
    [ValidateSet('wt', 'conhost', 'mintty', 'msys2', 'cygwin', 'vscode')][string]$Terminal = 'wt',
    [Parameter(Mandatory)][string]$Script,
    [Parameter(Mandatory)][string]$OutDir,
    [int]$IdleSeconds = 20,
    [int]$MaxMinutes = 15,
    [switch]$Live
)
$script:FM = @{ Terminal = $Terminal; Script = $Script; Idle = $IdleSeconds; Live = [bool]$Live; Dir = $PSScriptRoot }
. (Join-Path $PSScriptRoot '..\..\fv\live\livedrive.ps1') -LibraryOnly -Live:$Live -OutDir $OutDir -MaxMinutes $MaxMinutes -Steps '1' -Terminals 'wt'

if (-not ('FmLive.Idle' -as [type])) {
    Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
namespace FmLive { public static class Idle {
    [StructLayout(LayoutKind.Sequential)] struct LII { public uint cb; public uint t; }
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LII i);
    public static double Seconds() { var i = new LII(); i.cb = 8; GetLastInputInfo(ref i); return unchecked((uint)Environment.TickCount - i.t) / 1000.0; }
} }
'@
}

# Windows lets a program in the background put a window in front only while it shares the input state of the
# window that is there now: done for the driver's own window, before the first key only
if (-not ('FmLive.Front' -as [type])) {
    Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Threading;
namespace FmLive { public static class Front {
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool on);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    public static bool To(IntPtr h) {
        SetForegroundWindow(h); Thread.Sleep(200);
        if (GetForegroundWindow() == h) return true;
        uint p, me = GetCurrentThreadId(), fg = GetWindowThreadProcessId(GetForegroundWindow(), out p);
        bool on = fg != 0 && fg != me && AttachThreadInput(me, fg, true);
        try { BringWindowToTop(h); SetForegroundWindow(h); } finally { if (on) AttachThreadInput(me, fg, false); }
        Thread.Sleep(200);
        return GetForegroundWindow() == h;
    }
} }
'@
}
# (the window takes the other one's keyboard layout then: US asked for again)
[TcAuto.Inj]::BringToFront = [Func[IntPtr, bool]] {
    param($h)
    if (-not [FmLive.Front]::To($h)) { return $false }
    [void](Set-TargetLayout $h (Get-UsHkl))
    Start-Sleep -Milliseconds 300
    $true
}

# ---- keys -----------------------------------------------------------------------------------------
$script:FmKeyName = @{ '.' = 'O_Period'; '0' = 'D_0'; '+' = 'O_Equal'; '=' = 'O_Equal'; '-' = 'O_Minus' }
$script:FmPlain = @('Enter', 'Tab', 'Esc', 'Space', 'Backspace', 'Up', 'Down', 'Left', 'Right', 'Home', 'End', 'PgUp', 'PgDn', 'Ins', 'Del') + (1..10 | ForEach-Object { "F$_" })
$script:FmCombos = @{
    LCtrl  = @('L_C', 'L_D', 'L_S', 'L_O', 'L_U', 'L_R', 'L_X', 'PgUp', 'PgDn', 'D_0', 'O_Equal', 'O_Minus')
    LAlt   = @('L_X', 'L_P', 'L_N', 'L_H', 'L_O', 'Down', 'O_Period', 'Enter', 'F5', 'F9')
}
function Get-NamedKeyBatch([string]$name) {
    $mods = @(); $k = $name
    while ($k -match '^(Ctrl|Alt|Shift)\+(.+)$') { $mods += $script:ModMap[$Matches[1]]; $k = $Matches[2] }
    if ($k -match '^[A-Za-z]$') { $k = "L_$($k.ToUpperInvariant())" } elseif ($script:FmKeyName.ContainsKey($k)) { $k = $script:FmKeyName[$k] }
    if (-not $script:KeyDefs.ContainsKey($k)) { throw "no key '$name'" }
    New-KeyBatch $mods $k
}
function Use-LdAllowList([string]$which) {
    $names = @($script:CharMap.Values | ForEach-Object { $_.Key }) + $script:FmPlain + @('LShift', 'LCtrl', 'LAlt', 'CapsLock')
    [TcAuto.Inj]::SetAllowed([uint16[]]@($names | ForEach-Object { $script:KeyDefs[$_][0] } | Sort-Object -Unique))
}
Use-LdAllowList 'fm'
function Send-LdBatch($batch) {
    $downs = @($batch | Where-Object { $_.Kind -eq 'key' -and -not $_.Up })
    foreach ($m in 'LCtrl', 'LAlt') {
        $vk = $script:KeyDefs[$m][0]
        if (-not @($downs | Where-Object { $_.Vk -eq $vk }).Count) { continue }
        $others = @($downs | Where-Object { $_.Vk -ne $vk })
        if ($others.Count -eq 0 -and $m -eq 'LCtrl' -and @($batch | Where-Object { $_.Kind -eq 'wheel' }).Count) { continue }
        if ($others.Count -ne 1 -or $script:FmCombos[$m] -notcontains $others[0].Name) { throw "refused: $m with $(($others | ForEach-Object { $_.Name }) -join ' ')" }
    }
    [TcAuto.Inj]::Send($batch)
    Sync-InjLog
}

# ---- the window -----------------------------------------------------------------------------------
$script:GridTerm['cygwin'] = 'cygwin'; $script:GridTerm['vscode'] = 'wt'
$cls = @{ wt = 'CASCADIA_HOSTING_WINDOW_CLASS'; conhost = 'ConsoleWindowClass'; mintty = 'mintty'; msys2 = 'mintty'; cygwin = 'mintty'; vscode = 'Chrome_WidgetWin_1' }
$script:SessionSpecs = @{ fm = @{ Terminal = $Terminal; Shell = 'bash'; Dir = $script:TcRepo; Class = $cls[$Terminal]; Inner = $null; What = "$Terminal, bash"; Remote = $false } }
function Get-SessionLaunch([string]$name, [string]$nonce) {
    $title = "LD-$nonce"; $sh = "-h never -t $title -e /usr/bin/bash --login -i"
    switch ($script:FM.Terminal) {
        'wt' { return @{ Exe = 'wt.exe'; Args = "-w new new-tab -p `"$script:WtGitBashProfile`" --title $title --suppressApplicationTitle -d `"$script:TcRepo`""; Msystem = $null } }
        'conhost' { return @{ Exe = 'conhost.exe'; Args = 'C:\bin\Git\bin\bash.exe'; Msystem = $null } }
        'mintty' { return @{ Exe = 'C:\bin\Git\usr\bin\mintty.exe'; Args = $sh; Msystem = 'UCRT64' } }
        'msys2' { return @{ Exe = 'C:\bin\msys64\usr\bin\mintty.exe'; Args = $sh; Msystem = 'MSYS' } }
        'cygwin' { return @{ Exe = 'C:\bin\cygwin64\bin\mintty.exe'; Args = $sh; Msystem = $null } }
        'vscode' {
            $u = Join-Path $script:RunDir 'vscode'
            if ($script:FM.Live) {
                New-Item -ItemType Directory -Force -Path "$u\user\User", "$u\ext", "$u\empty" | Out-Null
                Write-LfFile "$u\user\User\settings.json" (@{
                    'window.title' = $title; 'window.restoreWindows' = 'none'; 'window.newWindowDimensions' = 'default'; 'workbench.startupEditor' = 'terminal'
                    'workbench.activityBar.location' = 'hidden'; 'workbench.secondarySideBar.defaultVisibility' = 'hidden'; 'chat.disableAIFeatures' = $true
                    'workbench.tips.enabled' = $false; 'security.workspace.trust.enabled' = $false; 'telemetry.telemetryLevel' = 'off'; 'update.mode' = 'none'
                    'extensions.autoUpdate' = $false; 'extensions.ignoreRecommendations' = $true; 'terminal.integrated.defaultProfile.windows' = 'gb'
                    'terminal.integrated.profiles.windows' = @{ gb = @{ path = 'C:\bin\Git\bin\bash.exe'; args = @('--login', '-i') } }
                } | ConvertTo-Json -Depth 5)
            }
            return @{ Exe = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\Code.exe'
                Args = "--new-window --skip-release-notes --disable-updates --user-data-dir `"$u\user`" --extensions-dir `"$u\ext`""; Msystem = $null }
        }
    }
}
if ($Terminal -eq 'vscode') {
    # its window: by the title only (other programs have windows of this class); then the time its terminal needs
    function Find-NewWindow([string]$cls, $before, [string]$title, [int]$timeoutSec) {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt $timeoutSec) {
            $t = @([TcLive.Wins]::OfClass($cls) | Where-Object { [TcAuto.W]::Text($_) -eq $title })
            if ($t.Count -eq 1) { Start-Sleep -Seconds 9; [void](Get-ClientShot $t[0] (Join-Path $script:RunDir 'opened.png')); return $t[0] }
            Start-Sleep -Milliseconds 200
        }
        [IntPtr]::Zero
    }
    function Get-CellPoint($client, [int]$cols, [int]$rows, [string]$terminal, [double]$scale, [int]$col, [int]$row) {
        $g = $script:FM.Grid ?? @(0, 0, ($cols * 9), ($rows * 18))
        $cw = $g[2] / $cols; $ch = $g[3] / $rows
        @{ X = [int]($client.Left + $g[0] + ($col + 0.5) * $cw); Y = [int]($client.Top + $g[1] + ($row + 0.5) * $ch); Cw = $cw; Ch = $ch }
    }
}
# the terminal's cells in the window's picture: x, y, width, height of what one colour fills
function Measure-Grid($ctx) {
    Invoke-Type $ctx "printf '\e[48;2;255;0;254m'; for ((i = 1; i <= LINES; i++)); do printf '\e[%d;1H\e[K' `$i; done; sleep 3; printf '\e[0m'; clear" $true $false $true
    Wait-Ms $ctx 1500
    $s = Get-ClientShot $ctx.Session.Win.Hwnd (Join-Path $ctx.RunDir 'grid.png')
    $x0 = $s.W; $y0 = $s.H; $x1 = -1; $y1 = -1; $st = $s.W * 4; $a = $s.Bytes
    for ($y = 0; $y -lt $s.H; $y += 1) { for ($x = 0; $x -lt $s.W; $x += 3) { $i = $y * $st + $x * 4
        if ($a[$i] -ge 250 -and $a[$i + 1] -le 5 -and $a[$i + 2] -ge 250) { if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }; if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y } } } }
    if ($x1 -lt 0) { throw 'the terminal was not found in the window' }
    $script:FM.Grid = @($x0, $y0, ($x1 - $x0 + 1), ($y1 - $y0 + 1))
    Write-DLog "grid: x $x0 y $y0 $($x1 - $x0 + 1)x$($y1 - $y0 + 1) px of $($s.W)x$($s.H)"
    Wait-Ms $ctx 2500
}
# a new console may miss the first request: ask again; a conhost that never reports the change goes on
# (the ready file proves the typing: with another layout the setup line cannot write it)
function Set-TargetLayout([IntPtr]$hwnd, [IntPtr]$hkl) {
    for ($k = 0; $k -lt 30; $k++) {
        if ($k % 5 -eq 0) { [void][TcAuto.W]::PostMessage($hwnd, 0x0050, [IntPtr]::Zero, $hkl) }
        Start-Sleep -Milliseconds 100
        if ((Format-Hkl (Get-TargetHkl $hwnd)) -eq (Format-Hkl $hkl)) { return $true }
    }
    Write-DLog "NOTE the layout reads $(Format-Hkl (Get-TargetHkl $hwnd)) after 6 requests"
    $script:FM.Terminal -eq 'conhost'
}
# the checklist's session block (T, KFM_JAIL, KFM_SETTINGS), a plain prompt, R = the run folder
function Get-SetupLines([string]$name, [string]$runDir, [string]$term = '') {
    $env = @("PS1='$ '; unset PROMPT_COMMAND; cd `"`$(cygpath -u '$script:TcRepo')`"", "R=`"`$(cygpath -u '$runDir')`"",
        "T=`"`$(cygpath -u `"`$LOCALAPPDATA`")/Temp/kfmlive`"; export KFM_JAIL=`"`$T`" KFM_SETTINGS=`"`$T/settings`"", 'clear',
        "echo `"TERM=[`$TERM] `$BASH_VERSION `$OSTYPE size=`$(stty size) ED=[`${EDITOR-}] jail=`$KFM_JAIL`" > `"`$R/env.txt`"; echo READY > `"`$R/ready_$name.txt`"") -join "`n"
    if ($script:FM.Live) { Write-LfFile (Join-Path $runDir 'env.sh') "$env`n" }
    , @(". `"`$(cygpath -u '$runDir')/env.sh`"")
}

# what the window shows at the end, or when the unit fails: last.png
$script:LdCloseSession = ${function:Close-Session}
function Close-Session($ctx, [bool]$typeExit = $true) {
    if ($ctx.Live -and $ctx.Session -and $ctx.Session.Win -and [TcAuto.W]::IsWindow($ctx.Session.Win.Hwnd)) { try { [void](Get-ClientShot $ctx.Session.Win.Hwnd (Join-Path $ctx.RunDir 'last.png')) } catch { } }
    & $script:LdCloseSession $ctx $typeExit
}

# ---- the actions ----------------------------------------------------------------------------------
function ConvertFrom-StepSpec([string]$spec) { , [int[]]@(1) }
function Get-Units { @{ fm = @{ Steps = @(1); Session = 'fm'; Keys = 'fm' } } }
function Select-Units($units, [int[]]$steps, [string[]]$terms) { @{ Run = @('fm'); Skip = [ordered]@{} } }
function Get-UnitActions([string]$id) {
    $f = (Test-Path $script:FM.Script) ? $script:FM.Script : (Join-Path $script:FM.Dir "fmdrive\$($script:FM.Script).txt")
    @('*size') + @(Get-Content -LiteralPath $f -Encoding utf8 | Where-Object { $_ -and $_ -notmatch '^\s*#' })
}
function Send-One($ctx, $batch, [string]$what) {
    Send-LdBatch $batch
    if ($ctx.Live) { [TcAuto.Inj]::AllowFrontRecovery = $false } else { Add-Plan $ctx "  $what"; [TcAuto.Inj]::Plan.Clear() }
}
function Save-Shot($ctx, [string]$name, [int]$ms) {
    if (-not $ctx.Live) { Add-Plan $ctx "  shot $name"; return }
    $prev = $null; $sw = [System.Diagnostics.Stopwatch]::StartNew(); $same = 0
    while ($sw.ElapsedMilliseconds -lt $ms -and $same -lt 3) {
        Wait-Ms $ctx 130
        $s = Get-ClientShot $ctx.Session.Win.Hwnd
        if ($prev -and $s -and [TcLive.Pix]::Diff($prev.Bytes, $s.Bytes) -lt 0.0015) { $same++ } else { $same = 0 }
        $prev = $s
    }
    [void](Get-ClientShot $ctx.Session.Win.Hwnd (Join-Path $ctx.RunDir "$name.png"))
    Write-DLog "shot $name ($($sw.ElapsedMilliseconds) ms$($ms -and $same -lt 3 ? ', never still' : ''))"
}
# @NAME: a line "COLSxROWS NAME C R" of the scenario's table (part8b.txt: part8b.cells, else part8.cells)
function Get-NamedCell($ctx, [string]$name) {
    $b = [System.IO.Path]::GetFileNameWithoutExtension($script:FM.Script)
    $f = @("$b.cells", "$($b -replace '[a-z]$').cells") | ForEach-Object { Join-Path $script:FM.Dir "fmdrive\$_" } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $f) { throw "no table of cells for $b" }
    $size = $ctx.Live ? "$($ctx.Cols)x$($ctx.Rows)" : '120x30'
    foreach ($l in Get-Content -LiteralPath $f -Encoding utf8) { $w = @($l -split ' +'); if ($w.Count -eq 4 -and $w[0] -eq $size -and $w[1] -eq $name) { return @($w[2], $w[3]) } }
    throw "no cell $name for a window of $size in $f"
}
function Move-To($ctx, [int]$c, [int]$r) {
    $g = Get-ClickGeometry $ctx
    $pt = Get-CellPoint $g.Client $ctx.Cols $ctx.Rows $g.Terminal $g.Scale $c $r
    Send-One $ctx @((New-MouseEv move $pt.X $pt.Y)) "move $c,$r"
    Wait-Ms $ctx 60
}
function Set-Outer($ctx, [int]$w, [int]$h) {
    if (-not $ctx.Live) { Add-Plan $ctx "  size ${w}x$h"; return }
    [void][TcAuto.W]::SetWindowPos($ctx.Session.Win.Hwnd, [IntPtr]::Zero, 0, 0, $w, $h, 0x0016)
    Write-DLog "window ${w}x$h px"
}
function Get-Outer($ctx) { $r = [TcAuto.RECT]::new(); [void][TcAuto.W]::GetWindowRect($ctx.Session.Win.Hwnd, [ref]$r); @(($r.Right - $r.Left), ($r.Bottom - $r.Top)) }
function Invoke-LdAction($ctx, $line) {
    $op, $rest = $line.Trim() -split ' ', 2
    $a = @(($rest ?? '') -split ' ' | Where-Object { $_ })
    if ($ctx.Live) { Write-DLog "> $line" }
    if ($op -eq 'click' -and $a[0] -match '^@(.+)$') { $a = @(Get-NamedCell $ctx $Matches[1]) + @($a | Select-Object -Skip 1) }
    switch ($op) {
        '*size' {
            if (-not $ctx.Live) { break }
            $t = Get-RunText $ctx 'env.txt'; Write-DLog $t
            if ($t -match 'size=(\d+) (\d+)') { $ctx.Rows = [int]$Matches[1]; $ctx.Cols = [int]$Matches[2] }
            $script:FM.Outer = Get-Outer $ctx
            if ($script:FM.Terminal -eq 'vscode') { Measure-Grid $ctx }
            $g = Get-ClickGeometry $ctx; $p = Get-CellPoint $g.Client $ctx.Cols $ctx.Rows $g.Terminal $g.Scale 0 0
            $script:FM.Cell = @($p.Cw, $p.Ch)
        }
        'cmd' { Invoke-Type $ctx $rest $true $false $true }
        'type' { Invoke-Type $ctx $rest $false }
        'line' { Invoke-Type $ctx $rest $true }
        'key' {
            foreach ($k in $a) {
                $n = 1; if ($k -match '^(.+)\*(\d+)$') { $k = $Matches[1]; $n = [int]$Matches[2] }
                for ($i = 0; $i -lt $n; $i++) {
                    Send-One $ctx (Get-NamedKeyBatch $k) "key $k"
                    Wait-Ms $ctx 120
                    if ($ctx.Live -and $k -match '^Alt|F10$' -and [TcAuto.W]::InMenuMode($ctx.Session.Win.Hwnd)) {
                        Write-DLog "NOTE the window went into its menu mode after $k; Esc"
                        Send-LdBatch (New-KeyBatch @() 'Esc'); Start-Sleep -Milliseconds 150
                    }
                }
            }
        }
        'hold' { for ($i = 0; $i -lt [int]$a[1] / 33; $i++) { Send-One $ctx (Get-NamedKeyBatch $a[0]) "key $($a[0])"; Wait-Ms $ctx 33 } }
        'wait' { Wait-Ms $ctx ([int]$a[0]) }
        'shot' { Save-Shot $ctx $a[0] 6000 }
        'now' { Save-Shot $ctx $a[0] 0 }
        'file' {
            if (-not $ctx.Live) { Add-Plan $ctx "  file $($a[0])"; break }
            $f = Join-Path $ctx.RunDir $a[0]
            if (-not (Wait-Until $ctx ([double]$a[1]) { Test-FileMatch $f '\S' })) { throw "no $($a[0]) within $($a[1]) s" }
            Write-DLog "file $($a[0]): $((Get-RunText $ctx $a[0]).Trim())"
        }
        'click' {
            Move-To $ctx ([int]$a[0]) ([int]$a[1])
            $how = $a.Count -gt 2 ? $a[2] : 'left'; $b = $how -eq 'right' ? 2 : 1
            for ($i = 0; $i -lt ($how -eq 'dbl' ? 2 : 1); $i++) { Send-One $ctx @((New-MouseEv down $b), (New-MouseEv up $b)) "click $how"; Wait-Ms $ctx 80 }
        }
        'wheel' {
            Move-To $ctx ([int]$a[0]) ([int]$a[1]); $n = [int]$a[2]
            for ($i = 0; $i -lt [math]::Abs($n); $i++) { Send-One $ctx @((New-MouseEv wheel (120 * [math]::Sign($n)))) 'wheel'; Wait-Ms $ctx 60 }
        }
        'zoom' {
            Move-To $ctx 5 5; $n = [int]$a[0]
            for ($i = 0; $i -lt [math]::Abs($n); $i++) { Send-One $ctx @((New-KeyEv 'LCtrl' $false), (New-MouseEv wheel (120 * [math]::Sign($n))), (New-KeyEv 'LCtrl' $true)) 'ctrl+wheel'; Wait-Ms $ctx 250 }
        }
        'lang' {
            if ($a[0] -notin 'ru', 'us') { throw "unknown layout: $line" }
            if (-not $ctx.Live) { Add-Plan $ctx "  $line"; break }
            $hkl = $a[0] -eq 'ru' ? $ctx.RuHkl : $ctx.UsHkl
            if ($hkl -eq [IntPtr]::Zero -or -not (Set-TargetLayout $ctx.Session.Win.Hwnd $hkl)) { throw "the layout did not switch to $($a[0])" }
            Wait-Ms $ctx 300
            Write-DLog "layout $($a[0]): $(Format-Hkl (Get-TargetHkl $ctx.Session.Win.Hwnd))"
        }
        'toggle' {     # a key a terminal may take for full screen: sent again when the window's size changed
            $o = $ctx.Live ? (Get-Outer $ctx) -join 'x' : ''
            Send-One $ctx (Get-NamedKeyBatch $a[0]) "key $($a[0])"; Wait-Ms $ctx 1500
            if ($ctx.Live -and ((Get-Outer $ctx) -join 'x') -ne $o) { Write-DLog "NOTE $($a[0]) changed the window ($o -> $((Get-Outer $ctx) -join 'x')); sent again"; Send-LdBatch (Get-NamedKeyBatch $a[0]); Wait-Ms $ctx 1500 }
        }
        { $_ -in 'mkfile', 'rmfile' } {     # a file made / removed from outside, in the test folder only
            $f = Join-Path $env:LOCALAPPDATA "Temp\kfmlive\left\$([System.IO.Path]::GetFileName($a[0]))"
            if (-not $ctx.Live) { Add-Plan $ctx "  $line" } elseif ($op -eq 'mkfile') { [System.IO.File]::WriteAllText($f, 'x') } else { Remove-Item -LiteralPath $f }
        }
        'resize' { if ($ctx.Live) { $o = Get-Outer $ctx; Set-Outer $ctx ([int]($o[0] + [int]$a[0] * $script:FM.Cell[0])) ([int]($o[1] + [int]$a[1] * $script:FM.Cell[1])) } else { Add-Plan $ctx "  $line" } }
        'px' { Set-Outer $ctx ([int]$a[0]) ([int]$a[1]) }
        'size0' { if ($ctx.Live) { Set-Outer $ctx $script:FM.Outer[0] $script:FM.Outer[1] } }
        default { throw "unknown action: $line" }
    }
}
function Get-StepResults($ctx, [int[]]$steps, $skip) { if ($ctx.UnitErrors.Count) { "UNIT FAILED: $($ctx.UnitErrors['fm'])" } else { 'unit done' } }
function Write-LdResults($ctx, $res, [string]$path, [string[]]$head) { Write-LfFile $path (($head + $res) -join "`n") }

if ($script:FM.Live) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ([FmLive.Idle]::Seconds() -lt $script:FM.Idle) {
        if ($sw.Elapsed.TotalMinutes -gt 5) { Write-Output "NOT STARTED: the computer is in use (no $($script:FM.Idle) s without input in 5 minutes)"; exit 4 }
        Start-Sleep -Seconds 1
    }
}
Invoke-LdMain
