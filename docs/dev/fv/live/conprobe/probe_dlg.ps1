# probe B: fvdlg --msgbox N times in a real conhost (desktop-like env, minimized, not activated);
# each dialog is closed by a mouse click on OK delivered as conhost's own VT translation delivers it
# (SGR press + release as key events, WriteConsoleInputW). Records the time to draw (the screen
# read through the attached console), the rc, and whether Enter had to close it. Ends by itself.
param([string]$EscTimeout = '', [int]$N = 10, [int]$Load = 0, [int]$Trace = 0, [string]$Tag = 'dlg', [ValidateSet('click', 'enter')][string]$Close = 'click',
    [switch]$Interactive, [switch]$Show)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. 'C:\projects\kkbot\kbool\tools\termcheck\autodrive.ps1' -LibraryOnly
Add-Type -Path (Join-Path $here 'ConProbe.cs')
$out = Join-Path $here "out_$Tag"
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item "$out\*" -ErrorAction SilentlyContinue
$log = Join-Path $out 'calls.txt'
$ps = { param($p) $p -replace '\\', '/' }
$now = { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0 }
$loadP = @(); for ($j = 0; $j -lt $Load; $j++) { $loadP += Start-Process -FilePath 'C:\bin\Git\usr\bin\bash.exe' -ArgumentList "$(& $ps (Join-Path $here 'load.sh')) 240" -WindowStyle Hidden -PassThru }
$cmd = "conhost.exe C:\bin\Git\bin\bash.exe $(& $ps (Join-Path $here 'dlg.sh')) $(& $ps $log) $N $Trace $EscTimeout"
$deadline = (Get-Date).AddMinutes(4)
# -Interactive: the live check's path: conhost -> cmd -> Git's bin\bash.exe typed at the prompt,
# then the loop line typed into that interactive bash (all typing by WriteConsoleInputW)
if ($Interactive) { $cmd = 'conhost.exe cmd.exe /k title LD-probe' }
$hostPid = Invoke-WithScrubbedEnv $null { [ConProbe]::Start($cmd, 'C:\projects\kkbot\kbool', [int16]($Show ? 4 : 7)) }
$res = [System.Collections.Generic.List[object]]::new()
try {
    $client = $null
    for ($i = 0; $i -lt 50 -and -not $client; $i++) { Start-Sleep -Milliseconds 100; $client = Get-CimInstance Win32_Process -Filter "ParentProcessId=$hostPid" | Where-Object Name -ne 'conhost.exe' | Select-Object -First 1 }
    if (-not $client) { throw 'no client process under the conhost' }
    [ConProbe]::Attach([int]$client.ProcessId)
    if ($Interactive) {
        Start-Sleep -Milliseconds 800
        [ConProbe]::Keys("C:\bin\Git\bin\bash.exe`r")
        Start-Sleep -Milliseconds 2500
        $pl = & $ps $log
        [ConProbe]::Keys("cd /c/projects/kkbot/kbool; echo `"TERM=[`$TERM] NO_COLOR=[`${NO_COLOR-unset}]`" > $pl.env; for (( i = 1; i <= $N; i++ )); do echo `"s `$i `$EPOCHREALTIME`" >> $pl; bin/fvdlg --msgbox `"Call `$i`" 8 30 2>> $pl.err; echo `"e `$i `$? `$EPOCHREALTIME`" >> $pl; done; exit`r")
    }
    for ($k = 1; $k -le $N -and (Get-Date) -lt $deadline; $k++) {
        $seen = $null; $okAt = $null; $top = 0
        while ((Get-Date) -lt $deadline -and -not $seen) {
            $rows = [ConProbe]::Screen([ref]$top)
            $r = [array]::FindIndex($rows, [Predicate[string]] { param($s) $s.Contains("Call $k") })
            if ($r -ge 0) {
                for ($q = $r + 1; $q -lt $rows.Count; $q++) { $c = $rows[$q].IndexOf('OK'); if ($c -ge 0) { $okAt = @($c, $q); break } }
                if ($okAt) { $seen = & $now }
            }
            if (-not $seen) { Start-Sleep -Milliseconds 10 }
        }
        if (-not $seen) { break }
        Start-Sleep -Milliseconds 150
        if ($Close -eq 'click') {
            [ConProbe]::KeysOneWrite(("`e[<0;{0};{1}M" -f ($okAt[0] + 1), ($okAt[1] + 1)))
            Start-Sleep -Milliseconds 60
            [ConProbe]::KeysOneWrite(("`e[<0;{0};{1}m" -f ($okAt[0] + 1), ($okAt[1] + 1)))
        } else { [ConProbe]::Keys("`r") }
        $ended = $false; $w = (Get-Date).AddSeconds(4)
        while ((Get-Date) -lt $w) { if (Test-Path $log) { if (Select-String -Path $log -Pattern "^e $k " -Quiet) { $ended = $true; break } }; Start-Sleep -Milliseconds 20 }
        $enter = $false
        if (-not $ended) { [ConProbe]::Keys("`r"); $enter = $true; $w = (Get-Date).AddSeconds(4); while ((Get-Date) -lt $w -and -not (Select-String -Path $log -Pattern "^e $k " -Quiet)) { Start-Sleep -Milliseconds 20 } }
        $res.Add([pscustomobject]@{ I = $k; Seen = $seen; Enter = $enter })
    }
    if ($Interactive) { Start-Sleep -Milliseconds 800; [ConProbe]::Keys("exit`r") }
    for ($i = 0; $i -lt 50 -and (Get-Process -Id $hostPid -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 100 }
} finally {
    [ConProbe]::Detach()
    foreach ($lp in $loadP) { if (Get-Process -Id $lp.Id -ErrorAction SilentlyContinue) { Stop-Process -Id $lp.Id -Force } }
    # the conhost's client tree first (Git's bash.exe wrapper -> usr/bin/bash): a stopped conhost
    # alone can leave the script running without its console (2026-12-09)
    foreach ($c in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$hostPid")) {
        foreach ($g in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($c.ProcessId)")) { Stop-Process -Id $g.ProcessId -Force -ErrorAction SilentlyContinue }
        Stop-Process -Id $c.ProcessId -Force -ErrorAction SilentlyContinue
    }
    if (Get-Process -Id $hostPid -ErrorAction SilentlyContinue) { Stop-Process -Id $hostPid -Force; "stopped conhost $hostPid" }
}
"env: $(Get-Content "$log.env" -ErrorAction SilentlyContinue)"
$calls = @{}
foreach ($l in (Get-Content $log)) {
    if ($l -match '^s (\d+) ([\d.,]+)') { $calls[[int]$Matches[1]] = @{ S = [double]($Matches[2] -replace ',', '.') } }
    if ($l -match '^e (\d+) (\d+) ([\d.,]+)') { $calls[[int]$Matches[1]].Rc = [int]$Matches[2]; $calls[[int]$Matches[1]].E = [double]($Matches[3] -replace ',', '.') }
}
$tab = foreach ($r in $res) {
    $c = $calls[$r.I]
    [pscustomobject]@{ I = $r.I; DrawMs = [int](1000 * ($r.Seen - $c.S)); Rc = $c['Rc']; Closed = ($r.Enter ? 'Enter (click missed)' : $Close) }
}
$tab | Format-Table -AutoSize | Out-String -Width 200
"rc 255 (Esc): $(@($tab | Where-Object Rc -eq 255).Count); clicks missed: $(@($tab | Where-Object Closed -like 'Enter*').Count); of $($tab.Count)"
$err = Get-Content "$log.err" -Raw -ErrorAction SilentlyContinue
if ($err) { "stderr: $($err.Substring(0, [math]::Min(400, $err.Length)))" }
