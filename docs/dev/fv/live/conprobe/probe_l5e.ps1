# probe L5-E: conhost -> cmd -> native python (form.py / a sleeper / the stand-in), python stopped
# by its pid; the console's state sampled through the attached console (modes, buffer, attached
# pids, visible text) before, while up and after the kill; then one Enter (WriteConsoleInputW) and
# cmd's exit code. conhost minimized and never activated; no SendInput, no screen capture. Ends by
# itself (deadline 3.5 min) and stops everything it started.
#   a  form.py (step 38's line)          b  a python that only sleeps
#   c  python -> Git bash l5e_alt.sh     c2 the same with a blocking tty reader in bash
#   d  as a, the console modes put back to the "before" values once fvserve is gone, then Enter
param([ValidateSet('a', 'b', 'c', 'c2', 'c3', 'd', 'e', 'e0')][string]$Variant = 'a', [string]$Tag = '', [double]$EnterAt = 4.5)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$liveDir = Split-Path $here -Parent
if (-not $Tag) { $Tag = "l5e_$Variant" }
. 'C:\projects\kkbot\kbool\tools\termcheck\autodrive.ps1' -LibraryOnly
Add-Type -Path (Join-Path $here 'ConProbe.cs')
Add-Type -Path (Join-Path $here 'ConState.cs')
$out = Join-Path $here "out_$Tag"
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item "$out\*" -ErrorAction SilentlyContinue
$tl = Join-Path $out 'timeline.txt'; $scr = Join-Path $out 'screens.txt'
$deadline = (Get-Date).AddMinutes(3.5)
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$t0 = $null
$names = @{}
$script:lastIn = 0; $script:lastOut = 0
$cmdH = [IntPtr]::Zero; $script:hostH = [IntPtr]::Zero
function Get-PName([uint32]$id) {
    if (-not $names.ContainsKey($id)) { $p = Get-Process -Id $id -ErrorAction SilentlyContinue; $names[$id] = $p ? $p.ProcessName : '?' }
    $names[$id]
}
function Assert-NotForeground([string]$where) {
    if ([ConState]::IsForeground()) { Add-Content $tl "ABORT ($where): the probe's conhost window is the foreground window"; throw "conhost window in the foreground ($where)" }
}
function Get-Joined { $rows = [string[]]@(); [uint32]$im = 0; [uint32]$om = 0; [void][ConState]::Line([ref]$rows, [ref]$im, [ref]$om); ($rows | ForEach-Object { $_.PadRight(120) }) -join '' }
function Write-Sample([string]$label) {
    Assert-NotForeground $label
    $rows = [string[]]@(); [uint32]$im = 0; [uint32]$om = 0
    $line = [ConState]::Line([ref]$rows, [ref]$im, [ref]$om)
    $script:lastIn = $im; $script:lastOut = $om
    $line = [regex]::Replace($line, 'pids=([\d,]+)', { param($m) 'pids=' + (($m.Groups[1].Value -split ',' | ForEach-Object { "$_`:$(Get-PName ([uint32]$_))" }) -join ',') })
    $rel = $t0 ? ('{0,6:F2}' -f (($sw.Elapsed.TotalSeconds) - $t0)) : '   pre'
    $ec = [ConState]::ExitCode($cmdH)
    $hc = [ConState]::ExitCode($script:hostH)
    $row = "t=$rel [$label] cmd=$($ec -eq 259 ? 'alive' : "EXITED($ec)") $line conhost=$($hc -eq 259 ? "alive" : ("EXITED(0x{0:X8})" -f $hc)) $([ConState]::Old())"
    Add-Content -Path $tl -Value $row
    $nonEmpty = @(for ($i = 0; $i -lt $rows.Count; $i++) { if ($rows[$i]) { '{0,3}| {1}' -f $i, $rows[$i] } })
    Add-Content -Path $scr -Value (@("==== t=$rel [$label]") + $nonEmpty)
    $row
}
function Wait-Rel([double]$s) { while ((($sw.Elapsed.TotalSeconds) - $t0) -lt $s -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 10 } }
function Get-Desc([int]$root) {
    $all = @(Get-CimInstance Win32_Process)
    $acc = @(); $front = @($root)
    while ($front.Count) {
        $next = @()
        foreach ($f in $front) { foreach ($c in @($all | Where-Object ParentProcessId -eq $f)) { $acc += $c; $next += [int]$c.ProcessId } }
        $front = $next
    }
    $acc
}

$script:hdesk = [IntPtr]::Zero; $hostPid = Invoke-WithScrubbedEnv $null { $hd = [IntPtr]::Zero; $p = [ConState]::StartOnDesktop('conhost.exe cmd.exe /k title L5E-probe', $liveDir, "L5EProbe$PID", [ref]$hd); $script:hdesk = $hd; $p }
$desc = @(); $py = $null; $cmdPid = $null
try {
    $client = $null
    for ($i = 0; $i -lt 50 -and -not $client; $i++) { Start-Sleep -Milliseconds 100; $client = Get-CimInstance Win32_Process -Filter "ParentProcessId=$hostPid" | Where-Object Name -ne 'conhost.exe' | Select-Object -First 1 }
    if (-not $client) { throw 'no client process under the conhost' }
    $cmdPid = [int]$client.ProcessId
    $cmdH = [ConState]::Hold($cmdPid); $script:hostH = [ConState]::Hold($hostPid)
    Add-Content $tl "variant $Variant; conhost $hostPid; cmd $cmdPid; probe (this pwsh) $PID"
    [ConProbe]::Attach($cmdPid); [ConState]::HoldOld()
    Start-Sleep -Milliseconds 900
    Write-Sample 'idle-before' | Out-Null
    $beforeIn = $script:lastIn; $beforeOut = $script:lastOut
    $line = switch -Regex ($Variant) {
        '^[ad]$' { "python -I ..\..\..\..\fv.serve\examples\form.py > $out\form.out" }
        '^b$' { 'python -I conprobe\l5e_sleep.py' }
        '^c$' { "python -I conprobe\l5e_stand.py > $out\stand.out" }
        '^c2$' { "python -I conprobe\l5e_stand.py reader > $out\stand.out" }
        '^c3$' { "python -I conprobe\l5e_stand.py noalt > $out\stand.out" }
        '^e0?$' { 'python -I conprobe\l5e_altpy.py' }
    }
    Add-Content $tl "line typed: $line"
    $j = Get-Joined
    if ($j -notmatch '\\live>\s*$' -and $j.TrimEnd() -notlike '*\live>') { Add-Content $tl "ABORT: the prompt line is not clean before typing: [$($j.Trim())]"; throw 'prompt not clean' }
    Assert-NotForeground 'before typing'
    [ConProbe]::Keys($line)
    Start-Sleep -Milliseconds 300
    $j = Get-Joined
    if (-not $j.Contains("live>$line")) { [ConProbe]::Keys("`e"); Add-Content $tl "ABORT: the typed line differs on screen: [$($j.Trim())]"; throw 'typed line differs' }
    Assert-NotForeground 'before Enter'
    [ConProbe]::Keys("`r")
    for ($i = 0; $i -lt 100 -and -not $py; $i++) { Start-Sleep -Milliseconds 100; $py = Get-CimInstance Win32_Process -Filter "ParentProcessId=$cmdPid AND Name='python.exe'" | Select-Object -First 1 }
    if (-not $py) { throw 'python did not start' }
    # up: form.py / stand-in = a bash attached and the alternate screen (buffer height = window
    # height); the sleeper: 1 s
    $up = $false
    for ($i = 0; $i -lt 150 -and -not $up; $i++) {
        Start-Sleep -Milliseconds 100
        if ($Variant -match '^(b|e0?)$') { $up = $i -ge 10; continue }
        $pn = @([ConState]::Pids() | ForEach-Object { Get-PName $_ })
        $rows = [string[]]@(); [uint32]$im = 0; [uint32]$om = 0
        $l = [ConState]::Line([ref]$rows, [ref]$im, [ref]$om)
        if ($pn -contains 'bash' -and $l -match 'buf=(\d+)x(\d+) win=\d+,(\d+)-\d+,(\d+)' -and ([int]$Matches[2] -eq ([int]$Matches[4] - [int]$Matches[3] + 1))) { $up = $true }
    }
    Start-Sleep -Milliseconds 600
    $desc = @(Get-Desc ([int]$py.ProcessId))
    Add-Content $tl "python $($py.ProcessId) ($($py.CommandLine)); its descendants: $(($desc | ForEach-Object { "$($_.Name):$($_.ProcessId)" }) -join ' '); up=$up"
    Write-Sample 'up' | Out-Null
    # the kill (step 38: Stop-Process -Force by pid)
    Stop-Process -Id ([int]$py.ProcessId) -Force
    $t0 = $sw.Elapsed.TotalSeconds
    Add-Content $tl "killed python $($py.ProcessId) at t=0"
    $reset = $false; $goneAt = $null
    foreach ($s in 0.05, 0.1, 0.2, 0.35, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0, 4.0) {
        Wait-Rel $s
        $alive = @($desc | Where-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
        Write-Sample ("kill+{0}s desc-alive={1}" -f $s, (($alive | ForEach-Object { "$($_.Name):$($_.ProcessId)" }) -join ' ')) | Out-Null
        if (-not $alive.Count -and $null -eq $goneAt) { $goneAt = $s }
        if ($Variant -eq 'd' -and -not $reset -and $null -ne $goneAt) {
            $ok = [ConState]::SetModes($beforeIn, $beforeOut)
            Add-Content $tl ("SET modes back to before: in={0} out={1} ok={2}" -f [ConState]::DecodeIn($beforeIn), [ConState]::DecodeOut($beforeOut), $ok)
            $reset = $true
            Write-Sample 'after-reset' | Out-Null
        }
        # e: the probe leaves the alternate screen (cmd's prompt and read already in it), as
        # fvserve's restore does; e0 leaves it up
        if ($Variant -eq 'e' -and $s -eq 1.0) {
            $wr = [ConState]::WriteOut("`e[?1049l")
            Add-Content $tl "probe wrote ESC[?1049l to CONOUT`$: $wr"
            Write-Sample 'after-alt-leave' | Out-Null
        }
    }
    Wait-Rel $EnterAt
    Write-Sample 'pre-enter' | Out-Null
    $te = ($sw.Elapsed.TotalSeconds) - $t0
    $kr = [ConState]::KeysFresh("`r"); Add-Content $tl "Enter via a fresh CONIN`$: $kr"
    Add-Content $tl ("ENTER sent at t={0:F2}" -f $te)
    foreach ($s in 0.1, 0.3, 0.6, 1.0, 2.0) { Wait-Rel ($te + $s); Write-Sample ("enter+{0}s" -f $s) | Out-Null }
    if ([ConState]::ExitCode($cmdH) -eq 259) {
        [void][ConState]::KeysFresh("echo L5E-ALIVE`r")
        Add-Content $tl 'typed: echo L5E-ALIVE'
        $te2 = ($sw.Elapsed.TotalSeconds) - $t0
        foreach ($s in 0.5, 1.5) { Wait-Rel ($te2 + $s); Write-Sample ("echo+{0}s" -f $s) | Out-Null }
    }
    Add-Content $tl ("RESULT cmd exit code: {0}; conhost exit code: 0x{2:X8} (259 = 0x103 = still running); fvserve tree gone by t={1}" -f [ConState]::ExitCode($cmdH), $goneAt, [ConState]::ExitCode($script:hostH))
} catch { Add-Content $tl "PROBE ERROR: $($_.Exception.Message) at $($_.InvocationInfo.ScriptLineNumber)" } finally {
    [ConProbe]::Detach()
    foreach ($d in $desc) { Stop-Process -Id $d.ProcessId -Force -ErrorAction SilentlyContinue }
    if ($py) { Stop-Process -Id $py.ProcessId -Force -ErrorAction SilentlyContinue }
    foreach ($c in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$hostPid")) {
        foreach ($g in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($c.ProcessId)")) { Stop-Process -Id $g.ProcessId -Force -ErrorAction SilentlyContinue }
        Stop-Process -Id $c.ProcessId -Force -ErrorAction SilentlyContinue
    }
    if (Get-Process -Id $hostPid -ErrorAction SilentlyContinue) { Stop-Process -Id $hostPid -Force -ErrorAction SilentlyContinue; Add-Content $tl "stopped conhost $hostPid" }
    [ConState]::ReleaseOld(); [ConState]::Release($cmdH); [ConState]::Release($script:hostH); [ConState]::FreeDesktop($script:hdesk)
}
Get-Content $tl
