# probe A: the raw bytes bash gets for injected mouse records in a real conhost (no SendInput,
# no focus). Ends by itself: raw.sh stops on 'q' or after 60 s; the conhost is stopped by pid.
param([int]$Clicks = 30, [int]$GapMs = 15, [string]$Mode = 'mouse', [int]$Load = 0)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. 'C:\projects\kkbot\kbool\tools\termcheck\autodrive.ps1' -LibraryOnly
Add-Type -Path (Join-Path $here 'ConProbe.cs')
$out = Join-Path $here "out_raw_$Mode$($Load ? "_load$Load" : '')"
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item "$out\*" -ErrorAction SilentlyContinue
$log = Join-Path $out 'bytes.txt'; $ready = Join-Path $out 'ready.txt'
$ps = { param($p) $p -replace '\\', '/' }
$cmd = "conhost.exe C:\bin\Git\bin\bash.exe $(& $ps (Join-Path $here 'raw.sh')) $(& $ps $log) $(& $ps $ready)"
$loadP = @(); for ($j = 0; $j -lt $Load; $j++) { $loadP += Start-Process -FilePath 'C:\bin\Git\usr\bin\bash.exe' -ArgumentList "$(& $ps (Join-Path $here 'load.sh')) 40" -WindowStyle Hidden -PassThru }
if ($Load) { "load: $Load busy bash loops, pids $(($loadP | ForEach-Object Id) -join ' ')"; Start-Sleep -Milliseconds 500 }
$t0 = Get-Date
$hostPid = Invoke-WithScrubbedEnv $null { [ConProbe]::Start($cmd, 'C:\projects\kkbot\kbool') }
"conhost pid $hostPid"
try {
    $client = $null
    for ($i = 0; $i -lt 50 -and -not $client; $i++) { Start-Sleep -Milliseconds 100; $client = Get-CimInstance Win32_Process -Filter "ParentProcessId=$hostPid" | Where-Object Name -ne 'conhost.exe' | Select-Object -First 1 }
    if (-not $client) { throw 'no client process under the conhost' }
    for ($i = 0; $i -lt 100 -and -not (Test-Path $ready); $i++) { Start-Sleep -Milliseconds 100 }
    "ready: $(Get-Content $ready)"
    [ConProbe]::Attach([int]$client.ProcessId)
    Start-Sleep -Milliseconds 300
    "console input mode after mouse on: 0x{0:X}" -f [ConProbe]::InputMode()
    $top = 0; [void][ConProbe]::Screen([ref]$top)
    $sent = [System.Collections.Generic.List[string]]::new()
    for ($k = 1; $k -le $Clicks; $k++) {
        $x = [int16](10 + $k); $y = [int16](5)
        $sent.Add(('{0:F6} click {1},{2}' -f ([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0), $x, $y))
        if ($Mode -eq 'mouse') { [ConProbe]::Click($x, [int16]($top + $y), $GapMs) }
        else {
            # conhost's own VT mouse translation: the SGR press and release as key events
            [ConProbe]::KeysOneWrite(("`e[<0;{0};{1}M" -f ($x + 1), ($y + 1)))
            Start-Sleep -Milliseconds $GapMs
            [ConProbe]::KeysOneWrite(("`e[<0;{0};{1}m" -f ($x + 1), ($y + 1)))
        }
        Start-Sleep -Milliseconds 250
    }
    Start-Sleep -Milliseconds 500
    [ConProbe]::Keys('q')
    [ConProbe]::Detach()
    for ($i = 0; $i -lt 50 -and (Get-Process -Id $hostPid -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 100 }
} finally {
    [ConProbe]::Detach()
    foreach ($lp in $loadP) { if (Get-Process -Id $lp.Id -ErrorAction SilentlyContinue) { Stop-Process -Id $lp.Id -Force } }
    # the conhost's client tree first (Git's bash.exe wrapper -> usr/bin/bash): a stopped conhost
    # alone left raw.sh running without its console (2026-12-09)
    foreach ($c in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$hostPid")) {
        foreach ($g in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($c.ProcessId)")) { Stop-Process -Id $g.ProcessId -Force -ErrorAction SilentlyContinue }
        Stop-Process -Id $c.ProcessId -Force -ErrorAction SilentlyContinue
    }
    if (Get-Process -Id $hostPid -ErrorAction SilentlyContinue) { Stop-Process -Id $hostPid -Force; "stopped conhost $hostPid" }
}
$sent | Set-Content (Join-Path $out 'sent.txt')
# reports: ESC starts one; gaps between consecutive bytes inside a report
$b = @(Get-Content $log | ForEach-Object { $p = $_ -split ' '; [pscustomobject]@{ T = [double]($p[0] -replace ',', '.'); B = [int]$p[1] } })
$reports = [System.Collections.Generic.List[object]]::new(); $cur = $null
foreach ($e in $b) {
    if ($e.B -eq 113) { break }; if ($e.B -eq 27) { if ($null -ne $cur) { $reports.Add($cur) }; $cur = [System.Collections.Generic.List[object]]::new() }
    if ($null -ne $cur) { $cur.Add($e) }
}
if ($null -ne $cur) { $reports.Add($cur) }
$rows = foreach ($r in $reports) {
    $txt = -join ($r | Select-Object -Skip 1 | ForEach-Object { [char]$_.B })
    $gaps = @(for ($i = 1; $i -lt $r.Count; $i++) { [int](1000000 * ($r[$i].T - $r[$i - 1].T)) })
    [pscustomobject]@{ Seq = "ESC$txt"; EscToNextUs = ($gaps.Count ? $gaps[0] : -1); MaxGapUs = ($gaps | Measure-Object -Maximum).Maximum }
}
"bytes $($b.Count), reports $($reports.Count) (expected $(2 * $Clicks))"
"ESC -> next byte, microseconds: $((@($rows | ForEach-Object EscToNextUs)) -join ' ')"
"max gap inside a report, microseconds: $((@($rows | ForEach-Object MaxGapUs)) -join ' ')"
"reports with a gap > 20000 us (FV_ESC_TIMEOUT 0.02): $(@($rows | Where-Object { $_.MaxGapUs -gt 20000 }).Count)"
"first reports: $((@($rows | Select-Object -First 4 | ForEach-Object Seq)) -join ' | ')"
$rows | Export-Csv (Join-Path $out 'reports.csv') -NoTypeInformation
"took $([int]((Get-Date) - $t0).TotalSeconds) s"
